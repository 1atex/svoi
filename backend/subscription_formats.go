package main

import (
	"bytes"
	"encoding/base64"
	"encoding/json"
	"net"
	"net/url"
	"strconv"
	"strings"
)

func nodeURI(node ServerConfig, name bool) string {
	var out object
	if json.Unmarshal(node.Outbound, &out) != nil {
		return ""
	}
	stream := obj(out["streamSettings"])
	settings := obj(out["settings"])
	u := url.URL{Scheme: node.Protocol, Host: net.JoinHostPort(node.Address, strconv.Itoa(node.Port))}
	if name {
		u.Fragment = node.Name
	}
	q := url.Values{}
	add := func(key string, value any) {
		if s := str(value); s != "" {
			q.Set(key, s)
		}
	}
	sec := str(stream["security"])
	tls := obj(stream[sec+"Settings"])
	add("security", sec)
	add("sni", tls["serverName"])
	add("fp", tls["fingerprint"])
	if tls["allowInsecure"] == true {
		q.Set("allowInsecure", "1")
	}
	if alpn, ok := tls["alpn"].([]any); ok {
		values := []string{}
		for _, value := range alpn {
			values = append(values, str(value))
		}
		add("alpn", strings.Join(values, ","))
	}
	if sec == "reality" {
		add("pbk", tls["publicKey"])
		add("sid", tls["shortId"])
		add("spx", tls["spiderX"])
	}
	network := str(stream["network"])
	add("type", network)
	options := obj(stream[network+"Settings"])
	add("host", defaultString(str(options["host"]), str(obj(options["headers"])["Host"])))
	add("path", options["path"])
	add("serviceName", options["serviceName"])
	if options["multiMode"] == true {
		q.Set("mode", "multi")
	}
	add("mode", options["mode"])
	if options["extra"] != nil {
		extra, _ := json.Marshal(options["extra"])
		add("extra", string(extra))
	}
	var link string
	switch node.Protocol {
	case "wireguard":
		u.User = url.User(str(settings["secretKey"]))
		peer := firstObject(settings["peers"])
		add("publickey", peer["publicKey"])
		add("presharedkey", peer["preSharedKey"])
		add("mtu", settings["mtu"])
		addresses, _ := nativeProfileStrings(settings["address"], "address")
		add("address", strings.Join(addresses, ","))
		if reserved, ok := settings["reserved"].([]any); ok && len(reserved) == 3 {
			add("reserved", str(reserved[0])+","+str(reserved[1])+","+str(reserved[2]))
		}
	case "vless":
		u.User = url.User(str(settings["id"]))
		add("flow", settings["flow"])
		add("encryption", settings["encryption"])
	case "trojan":
		u.User = url.User(str(settings["password"]))
		if sec == "" {
			q.Set("security", "none")
		}
	case "socks", "http":
		u.User = url.UserPassword(str(settings["user"]), str(settings["pass"]))
	case "shadowsocks":
		u.Scheme = "ss"
		u.User = url.User(base64.RawURLEncoding.EncodeToString([]byte(str(settings["method"]) + ":" + str(settings["password"]))))
	case "hysteria2":
		u.User = url.User(str(options["auth"]))
		q.Del("type")
		q.Del("security")
		add("ech", tls["echConfigList"])
	case "vmess":
		vm := object{"v": "2", "add": node.Address, "port": node.Port, "id": settings["id"], "aid": defaultString(str(settings["alterId"]), "0"), "scy": defaultString(str(settings["security"]), "auto"), "net": node.Network, "tls": sec}
		if name {
			vm["ps"] = node.Name
		}
		for _, k := range []string{"host", "path", "sni", "fp", "alpn"} {
			if q.Has(k) {
				vm[k] = q.Get(k)
			}
		}
		if q.Has("serviceName") {
			vm["path"] = q.Get("serviceName")
		}
		data, _ := json.Marshal(vm)
		link = "vmess://" + base64.StdEncoding.EncodeToString(data)
	default:
		return ""
	}
	if link == "" {
		u.RawQuery = q.Encode()
		link = u.String()
	}
	parsed, err := parseServerURI(link)
	if err != nil {
		return ""
	}
	var back object
	if json.Unmarshal(parsed.Outbound, &back) != nil {
		return ""
	}
	var canonical []byte
	if node.Protocol == "wireguard" {
		delete(back, "tag")
		canonical, _ = json.Marshal(back)
	} else {
		canonical, _ = json.Marshal(minimalOutbound(back))
	}
	if !bytes.Equal(canonical, node.Outbound) {
		return ""
	}
	return link
}

type exportOptions struct {
	Format string   `json:"format"`
	Names  bool     `json:"names"`
	Nodes  []string `json:"nodes"`
}

func (l cleanList) render(opt exportOptions) ([]byte, error) {
	if opt.Format != "" && opt.Format != "json" && opt.Format != "uri" {
		return nil, fail(400, "Неизвестный формат")
	}
	allowed := map[string]bool{}
	for _, id := range opt.Nodes {
		allowed[id] = true
	}
	configs := []json.RawMessage{}
	profiles := []object{}
	links := []string{}
	for _, node := range l.configs {
		if opt.Nodes != nil && !allowed[node.ID] {
			continue
		}
		delete(allowed, node.ID)
		if opt.Format == "uri" {
			link := nodeURI(node, opt.Names)
			if link == "" {
				return nil, fail(422, "Параметры узла нельзя сохранить в ссылке. Выберите JSON")
			}
			links = append(links, link)
		} else if opt.Names {
			profiles = append(profiles, object{"remarks": node.Name, "outbounds": []json.RawMessage{node.Outbound}})
		} else {
			configs = append(configs, node.Outbound)
		}
	}
	if len(allowed) > 0 {
		return nil, fail(409, "Список узлов изменился")
	}
	if len(configs)+len(links)+len(profiles) == 0 {
		return nil, fail(422, "Выберите хотя бы один узел")
	}
	var data []byte
	var err error
	if len(links) > 0 {
		data = []byte(strings.Join(links, "\n") + "\n")
	} else if len(profiles) > 0 {
		data, err = json.MarshalIndent(profiles, "", "  ")
	} else {
		data, err = json.MarshalIndent(object{"outbounds": configs}, "", "  ")
	}
	if len(data) > nativeProviderMaxBytes {
		return nil, fail(413, "Экспорт превышает 4 МиБ")
	}
	return data, err
}

type importOptions struct {
	Clean        bool     `json:"clean"`
	OmitNames    bool     `json:"omitNames"`
	OmitMetadata bool     `json:"omitMetadata"`
	Protocols    []string `json:"protocols"`
}

func customizeImport(p *ParsedSubscription, opt importOptions) error {
	if opt.OmitMetadata {
		p.MetadataHeaders = nil
	}
	if !opt.Clean && !opt.OmitNames && opt.Protocols == nil {
		return nil
	}
	if opt.Clean || opt.Protocols != nil {
		candidates := make([]ServerConfig, 0, len(p.Servers))
		for _, server := range p.Servers {
			if server.Protocol == "anytls" && !server.FullProfile && server.SourceProfileCore == "" {
				continue
			}
			candidates = append(candidates, server)
		}
		if len(candidates) < len(p.Servers) {
			p.Warnings = append(p.Warnings, "В режиме очистки для Xray пропущены узлы AnyTLS. Для них импортируйте исходную подписку и выберите sing-box или Mihomo.")
		}
		list := cleanXrayNodes(candidates, "")
		if list.Skipped > 0 {
			return fail(422, "Есть зависимые или неподдерживаемые узлы. Импортируйте исходный профиль целиком")
		}
		p.Servers = list.configs
	}
	allowed := map[string]bool{}
	for _, protocol := range opt.Protocols {
		allowed[protocol] = true
	}
	nodes := []ServerConfig{}
	for _, server := range p.Servers {
		if server.SourceProfileCore != "" || server.FullProfile {
			return fail(422, "Для этого профиля сохраните исходные настройки и названия")
		}
		if opt.Protocols != nil && !allowed[server.Protocol] {
			continue
		}
		if opt.OmitNames {
			server.Name = net.JoinHostPort(server.Address, strconv.Itoa(server.Port))
		}
		nodes = append(nodes, server)
	}
	if len(nodes) == 0 {
		return fail(422, "Нет подходящих узлов Xray. Проверьте выбор протоколов или сохраните исходный профиль")
	}
	p.Servers = nodes
	return nil
}
