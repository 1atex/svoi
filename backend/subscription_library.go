package main

import (
	"encoding/json"
	"fmt"
	"net"
	"net/http"
	"strings"
)

type cleanList struct {
	Links      []string     `json:"links"`
	Nodes      []ServerInfo `json:"nodes"`
	Skipped    int          `json:"skipped"`
	Duplicates int          `json:"duplicates"`
	Revision   string       `json:"revision"`
	Stale      bool         `json:"stale"`
	configs    []ServerConfig
}

func cleanXrayNodes(servers []ServerConfig, id string) cleanList {
	list := cleanList{Nodes: []ServerInfo{}}
	seen := map[string]bool{}
	var version strings.Builder
	for _, s := range servers {
		if s.SubscriptionID != id || subscriptionServerCore(s) != "xray" || s.SourceProfileCore != "" {
			continue
		}
		var outbounds []any
		if len(s.Profile) > 0 {
			var profile object
			if json.Unmarshal(s.Profile, &profile) != nil {
				list.Skipped++
				continue
			}
			outbounds, _ = profile["outbounds"].([]any)
		} else {
			var out object
			if json.Unmarshal(s.Outbound, &out) != nil {
				list.Skipped++
				continue
			}
			outbounds = []any{out}
		}
		for i, raw := range outbounds {
			out := obj(raw)
			if out["protocol"] == "anytls" {
				list.Skipped++
				continue
			}
			if serviceOutbound(str(out["protocol"])) {
				continue
			}
			sock := obj(obj(out["streamSettings"])["sockopt"])
			if str(sock["dialerProxy"]) != "" || str(sock["interface"]) != "" {
				list.Skipped++
				continue
			}
			name := s.Name
			if len(s.Profile) > 0 && s.NodeCount > 1 {
				name += " · " + defaultString(str(out["tag"]), fmt.Sprintf("Узел %d", i+1))
			}
			if out["proxySettings"] != nil || out["sendThrough"] != nil {
				list.Skipped++
				continue
			}
			minimal := minimalOutbound(out)
			if out["protocol"] == "wireguard" {
				minimal = out
			}
			if obj(minimal["settings"])["address"] == nil {
				list.Skipped++
				continue
			}
			node, err := serverFromOutbound(name, minimal)
			if err != nil {
				list.Skipped++
				continue
			}
			delete(minimal, "tag")
			node.Outbound, err = json.Marshal(minimal)
			if err != nil {
				list.Skipped++
				continue
			}
			if seen[node.ID] {
				list.Duplicates++
				continue
			}
			seen[node.ID] = true
			version.WriteString(node.ID)
			version.WriteString(digest(node.Name))
			if nodeURI(node, false) != "" {
				list.Links = append(list.Links, node.ID)
			}
			list.Nodes = append(list.Nodes, node.ServerInfo)
			list.configs = append(list.configs, node)
		}
	}
	list.Revision = digest(version.String())
	return list
}

func (l cleanList) export() ([]byte, error) {
	return l.render(exportOptions{})
}

func (a *App) libraryAPI(w http.ResponseWriter, r *http.Request) error {
	q := r.URL.Query()
	id := q.Get("id")
	a.mu.Lock()
	g, d, err := a.auth(r)
	if err != nil {
		a.mu.Unlock()
		return err
	}
	if !d.Device.Owner {
		a.mu.Unlock()
		return fail(403, "Доступно владельцу профиля")
	}
	sub := subscriptionByID(g, id)
	if id == "" || sub == nil {
		a.mu.Unlock()
		return fail(404, "Подписка не найдена")
	}
	if r.URL.Path == "/api/library/infra" && r.Method == "GET" {
		if !a.localSettings().DevMode {
			a.mu.Unlock()
			return fail(403, "Включите Dev Mode в настройках")
		}
		servers := append([]ServerConfig(nil), g.Servers...)
		snapshot := *sub
		a.mu.Unlock()
		writeJSON(w, 200, infraView(servers, snapshot))
		return nil
	}
	if r.URL.Path == "/api/library/history" {
		defer a.mu.Unlock()
		switch r.Method {
		case "GET":
		case "PUT", "DELETE":
			var in struct {
				Resolve *bool `json:"resolve"`
			}
			if r.Method == "PUT" && (json.NewDecoder(http.MaxBytesReader(w, r.Body, 256)).Decode(&in) != nil || in.Resolve == nil || sub.URL == "") {
				return fail(400, "Укажите режим DNS для удалённой подписки")
			}
			if err := a.transaction(func() error {
				if in.Resolve == nil {
					sub.History = nil
					sub.PreviousInfra = nil
					sub.HistoryInitialized = true
				} else {
					sub.ResolveHosts = *in.Resolve
				}
				return nil
			}); err != nil {
				return err
			}
			if a.subscriptionRefreshes != nil {
				a.subscriptionRefreshes[g.ID+"\x00"+id]++
			}
		default:
			return fail(405, "Метод не поддерживается")
		}
		writeJSON(w, 200, object{"entries": sub.History, "resolve": sub.ResolveHosts})
		return nil
	}
	if sub.clean == nil {
		snapshot := cleanXrayNodes(g.Servers, id)
		snapshot.Stale = sub.Variants["xray"].Stale
		sub.clean = &snapshot
	}
	list := sub.clean
	a.mu.Unlock()
	if len(list.Nodes) > subscriptionNodeLimit {
		return fail(413, fmt.Sprintf("В подписке больше %d отдельных узлов", subscriptionNodeLimit))
	}
	if r.URL.Path == "/api/library/xray" && r.Method == "GET" {
		writeJSON(w, 200, list)
		return nil
	}
	if q.Get("revision") != list.Revision {
		return fail(409, "Подписка изменилась. Откройте список заново")
	}
	if r.URL.Path == "/api/library/export" && (r.Method == "POST" || r.Method == "GET") {
		var options exportOptions
		if r.Method == "POST" && json.NewDecoder(http.MaxBytesReader(w, r.Body, 256<<10)).Decode(&options) != nil {
			return fail(400, "Проверьте параметры экспорта")
		}
		data, err := list.render(options)
		if err != nil {
			return err
		}
		w.Header().Set("Content-Type", "application/octet-stream")
		if options.Format == "uri" {
			w.Header().Set("Content-Disposition", `attachment; filename="svoi-xray.txt"`)
		} else {
			w.Header().Set("Content-Disposition", `attachment; filename="svoi-xray.json"`)
		}
		_, err = w.Write(data)
		return err
	}
	if r.URL.Path != "/api/library/probe" || r.Method != "POST" {
		return fail(404, "Метод подписки не найден")
	}
	host, _, _ := net.SplitHostPort(r.RemoteAddr)
	if a.engine == nil || !net.ParseIP(host).IsLoopback() {
		return fail(403, "Проверка доступна только в локальном приложении")
	}
	for _, node := range list.configs {
		if node.ID != q.Get("node") {
			continue
		}
		settings, ok := a.acquireProbeSlot()
		if !ok {
			return fail(429, "Все слоты проверки заняты")
		}
		defer func() { <-a.probeSlots }()
		base := a.engine.probeEngine(a.engine.dir)
		base.applyCore("xray")
		if !base.status.Available {
			return fail(503, "Ядро Xray недоступно")
		}
		timings, err := probeServer(r.Context(), base, node, settings)
		if err != nil {
			if ae, ok := err.(apiError); ok {
				if ae.status == 503 {
					return fail(422, "Xray не запустил этот узел")
				}
				return ae
			}
			return fail(502, "Нет ответа через Xray")
		}
		writeJSON(w, 200, timings)
		return nil
	}
	return fail(404, "Узел не найден")
}
