package main

import (
	"encoding/json"
	"strconv"
	"strings"
)

func independentMihomoList(profile object) bool {
	nodes, ok := profile["proxies"].([]any)
	if len(profile) != 1 || !ok || len(nodes) == 0 {
		return false
	}
	for _, raw := range nodes {
		node := obj(raw)
		if node["dialer-proxy"] != nil || nativeProviderService(nativeProviderProtocol(str(node["type"]))) || node["type"] == nil {
			return false
		}
	}
	return true
}

func completeMihomoList(profile object) {
	if mode := strings.ToLower(str(profile["mode"])); mode != "" && mode != "rule" {
		return
	}
	for _, key := range []string{"rules", "proxy-groups"} {
		if raw, ok := profile[key]; ok {
			items, valid := raw.([]any)
			if !valid || len(items) > 0 {
				return
			}
		}
	}
	if profile["proxy-providers"] != nil {
		return
	}
	nodes, _ := profile["proxies"].([]any)
	if len(nodes) == 0 {
		return
	}
	members := make([]any, 0, len(nodes))
	names := map[string]bool{}
	independent := independentMihomoList(profile)
	next := map[string]int{}
	for i, raw := range nodes {
		node := obj(raw)
		name := str(node["name"])
		if independent {
			if name == "" || len(name) > 480 {
				name = "Mihomo " + strconv.Itoa(i+1)
			}
			base := name
			for names[name] {
				next[base]++
				name = base + " (" + strconv.Itoa(next[base]+1) + ")"
			}
			node["name"] = name
		}
		if name == "" || names[name] || nativeProviderService(str(node["type"])) {
			return
		}
		names[name] = true
		members = append(members, name)
	}
	tag := "SVOI"
	for names[tag] {
		tag += "-group"
	}
	profile["proxy-groups"] = []any{object{"name": tag, "type": "select", "proxies": members}}
	profile["rules"] = []any{"MATCH," + tag}
}

func providerPrimarySelector(core string, profile object) object {
	key, tagKey, membersKey := "outbounds", "tag", "outbounds"
	target := str(obj(profile["route"])["final"])
	if core == "mihomo" {
		if mode := strings.ToLower(str(profile["mode"])); mode != "" && mode != "rule" {
			return nil
		}
		key, tagKey, membersKey = "proxy-groups", "name", "proxies"
		rules, _ := profile["rules"].([]any)
		for _, raw := range rules {
			parts := strings.Split(str(raw), ",")
			if len(parts) == 2 && strings.EqualFold(strings.TrimSpace(parts[0]), "MATCH") {
				target = strings.TrimSpace(parts[1])
				break
			}
		}
	}
	entries, _ := profile[key].([]any)
	if core == "sing-box" && target == "" && len(entries) > 0 {
		target = str(obj(entries[0])[tagKey])
	}
	if target == "" {
		return nil
	}
	var selector object
	for _, raw := range entries {
		entry := obj(raw)
		if str(entry[tagKey]) == target {
			if selector != nil {
				return nil
			}
			selector = entry
		}
	}
	if selector == nil {
		return nil
	}
	kind := str(selector["type"])
	if (core == "sing-box" && kind != "selector") || (core == "mihomo" && kind != "select") {
		return nil
	}
	if _, ok := selector[membersKey].([]any); !ok {
		return nil
	}
	return selector
}

func providerSelectableNodes(core string, profile object) []object {
	selector := providerPrimarySelector(core, profile)
	if selector == nil {
		return nil
	}
	key, tagKey, memberKey := "outbounds", "tag", "outbounds"
	if core == "mihomo" {
		key, tagKey, memberKey = "proxies", "name", "proxies"
	}
	members, _ := selector[memberKey].([]any)
	allowed := map[string]bool{}
	for _, member := range members {
		allowed[str(member)] = true
	}
	entries, _ := profile[key].([]any)
	counts := map[string]int{}
	for _, raw := range entries {
		counts[str(obj(raw)[tagKey])]++
	}
	nodes := []object{}
	for _, raw := range entries {
		node := obj(raw)
		tag := str(node[tagKey])
		if tag == "" || len(tag) > 512 || counts[tag] != 1 || !allowed[tag] || nativeProviderService(nativeProviderProtocol(str(node["type"]))) {
			continue
		}
		nodes = append(nodes, node)
	}
	return nodes
}

func applyProviderNodeSelection(core string, profile object, target string) error {
	if target == "" {
		return nil
	}
	tagKey, memberKey := "tag", "outbounds"
	if core == "mihomo" {
		tagKey, memberKey = "name", "proxies"
	}
	found := false
	for _, node := range providerSelectableNodes(core, profile) {
		if str(node[tagKey]) == target {
			found = true
			break
		}
	}
	if !found {
		return fail(422, "Выбранного сервера нет в основной группе профиля. Обновите подписку и выберите сервер заново.")
	}
	selector := providerPrimarySelector(core, profile)
	if core == "sing-box" {
		selector["default"] = target
		return nil
	}
	members, _ := selector[memberKey].([]any)
	ordered := []any{target}
	for _, member := range members {
		if str(member) != target {
			ordered = append(ordered, member)
		}
	}
	selector[memberKey] = ordered
	return nil
}

func providerServerViews(parent ServerConfig) []ServerConfig {
	return providerViews(parent, false)
}

func providerViews(parent ServerConfig, forProbe bool) []ServerConfig {
	if parent.SourceProfileCore == "" || parent.NativeTarget != "" {
		return []ServerConfig{parent}
	}
	var profile object
	if json.Unmarshal(parent.Profile, &profile) != nil {
		return []ServerConfig{parent}
	}
	standalone := forProbe && parent.SourceProfileCore == "mihomo" && independentMihomoList(profile)
	if parent.SourceProfileCore == "mihomo" {
		completeMihomoList(profile)
	}
	nodes := providerSelectableNodes(parent.SourceProfileCore, profile)
	if len(nodes) == 0 {
		return []ServerConfig{parent}
	}
	root := parent
	root.Name = "Профиль провайдера · выбор по умолчанию"
	views := []ServerConfig{root}
	for _, node := range nodes {
		tagKey, portKey := "tag", "server_port"
		if parent.SourceProfileCore == "mihomo" {
			tagKey, portKey = "name", "port"
		}
		tag := str(node[tagKey])
		view := parent
		if standalone {
			view.Profile, _ = json.Marshal(object{"proxies": []any{node}})
		}
		baseID := parent.ID
		if parent.SubscriptionID != "" && parent.SubscriptionCore == parent.SourceProfileCore {
			baseID = parent.SubscriptionID + "-" + parent.SourceProfileCore + "-node"
		}
		view.ID = baseID + "~" + digest(tag)[:16]
		view.NativeTarget, view.ProfileNode = tag, true
		view.Name = strings.TrimSpace(tag)
		view.Protocol = nativeProviderProtocol(str(node["type"]))
		view.Protocols = []string{view.Protocol}
		view.Address = str(node["server"])
		if port, ok := node[portKey].(float64); ok {
			view.Port = int(port)
		}
		view.Network, view.Security = "tcp", "none"
		if parent.SourceProfileCore == "mihomo" {
			if network := str(node["network"]); network != "" {
				view.Network = network
			}
			if node["tls"] == true {
				view.Security = "tls"
			}
			if len(obj(node["reality-opts"])) > 0 {
				view.Security = "reality"
			}
		} else {
			if network := str(obj(node["transport"])["type"]); network != "" {
				view.Network = network
			}
			if obj(node["tls"])["enabled"] == true {
				view.Security = "tls"
			}
			if obj(obj(node["tls"])["reality"])["enabled"] == true {
				view.Security = "reality"
			}
		}
		if view.Protocol == "wireguard" {
			view.Network = "udp"
		}
		if view.Protocol == "anytls" {
			view.Security = "tls"
		}
		if view.Protocol == "hysteria" || view.Protocol == "hysteria2" {
			view.Network, view.Security = "hysteria", "tls"
		}
		views = append(views, view)
	}
	return views
}

type providerNodeIndex struct {
	parentID string
	source   json.RawMessage
	nodes    map[string]ServerConfig
}

func lookupServer(g *Group, id string, forProbe bool) (ServerConfig, bool) {
	for i := range g.Servers {
		parent := &g.Servers[i]
		if parent.ID == id {
			return *parent, true
		}
		if parent.SourceProfileCore == "" || !strings.Contains(id, "~") {
			continue
		}
		if !forProbe || len(parent.Profile) == 0 {
			for _, node := range providerServerViews(*parent) {
				if node.ID == id {
					return node, true
				}
			}
			continue
		}
		index := parent.nodeIndex
		if index == nil || index.parentID != parent.ID || len(index.source) != len(parent.Profile) || &index.source[0] != &parent.Profile[0] {
			parent.nodeIndex = nil
			index = &providerNodeIndex{parentID: parent.ID, source: parent.Profile, nodes: map[string]ServerConfig{}}
			for _, node := range providerViews(*parent, true) {
				index.nodes[node.ID] = node
			}
			parent.nodeIndex = index
		}
		if node, ok := index.nodes[id]; ok {
			return node, true
		}
	}
	return ServerConfig{}, false
}

func groupServerViews(g *Group) []ServerConfig {
	views := make([]ServerConfig, 0, len(g.Servers))
	for _, server := range g.Servers {
		views = append(views, providerServerViews(server)...)
	}
	return views
}
