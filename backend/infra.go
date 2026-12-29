package main

import (
	"encoding/json"
	"net"
	"net/netip"
	"sort"
	"strings"
)

type infraEndpoint struct {
	Host     string `json:"host"`
	Port     int    `json:"port"`
	Core     string `json:"core"`
	Protocol string `json:"protocol"`
	Network  string `json:"network"`
	Security string `json:"security"`
	SNI      string `json:"sni,omitempty"`
}

type infraRow struct {
	infraEndpoint
	Count int `json:"count"`
}

func infraHost(value string) string {
	host := strings.TrimSuffix(strings.ToLower(strings.TrimSpace(value)), ".")
	if ip, err := netip.ParseAddr(strings.Trim(host, "[]")); err == nil && ip.Zone() == "" {
		return ip.Unmap().String()
	}
	if len(host) > 253 || host == "" || strings.ContainsAny(host, "/*?@#%:") {
		return ""
	}
	if _, err := normalizeDirectDomains([]string{host}); err != nil {
		return ""
	}
	return host
}

func infraRows(servers []ServerConfig, id string) []infraRow {
	counts := map[infraEndpoint]int{}
	rows := []infraRow{}
	for _, server := range servers {
		if server.SubscriptionID != id {
			continue
		}
		core := subscriptionServerCore(server)
		var root object
		var entries []any
		if len(server.Profile) > 0 {
			if json.Unmarshal(server.Profile, &root) != nil {
				continue
			}
			key := "outbounds"
			if server.SourceProfileCore == "mihomo" {
				key = "proxies"
			}
			entries, _ = root[key].([]any)
		} else if json.Unmarshal(server.Outbound, &root) == nil {
			entries = []any{root}
		}
		for _, raw := range entries {
			out := obj(raw)
			ep := infraEndpoint{Core: core}
			add := func(host, port any) {
				ep.Host = infraHost(str(host))
				ep.Port = number(port)
				if ep.Host == "" || ep.Port < 1 || ep.Port > 65535 {
					return
				}
				counts[ep]++
			}
			if server.SourceProfileCore != "" {
				ep.Protocol = nativeProviderProtocol(str(out["type"]))
				if nativeProviderService(ep.Protocol) {
					continue
				}
				tls := obj(out["tls"])
				transport := str(obj(out["transport"])["type"])
				if server.SourceProfileCore == "mihomo" {
					transport = str(out["network"])
				}
				ep.Network = infraTransport(transport, ep.Protocol)
				ep.Security = "none"
				if out["tls"] == true || tls["enabled"] == true || ep.Protocol == "anytls" || ep.Protocol == "trojan" || ep.Protocol == "hysteria2" || ep.Protocol == "tuic" {
					ep.Security = "tls"
				}
				if obj(tls["reality"])["enabled"] == true || len(obj(out["reality-opts"])) > 0 {
					ep.Security = "reality"
				}
				ep.SNI = infraHost(defaultString(str(tls["server_name"]), defaultString(str(out["servername"]), str(out["sni"]))))
				port := out["server_port"]
				if port == nil {
					port = out["port"]
				}
				add(out["server"], port)
				continue
			}
			ep.Protocol = nativeProviderProtocol(str(out["protocol"]))
			if serviceOutbound(ep.Protocol) {
				continue
			}
			settings := obj(out["settings"])
			if ep.Protocol == "hysteria" && number(settings["version"]) == 2 {
				ep.Protocol = "hysteria2"
			}
			stream := obj(out["streamSettings"])
			ep.Network = infraTransport(defaultString(str(stream["method"]), str(stream["network"])), ep.Protocol)
			ep.Security = nativeProviderProtocol(defaultString(str(stream["security"]), "none"))
			ep.SNI = infraHost(str(obj(stream[ep.Security+"Settings"])["serverName"]))
			if ep.Protocol == "wireguard" {
				ep.Security = "wireguard"
				if host, port, err := net.SplitHostPort(str(firstObject(settings["peers"])["endpoint"])); err == nil {
					add(host, port)
				}
				continue
			}
			if ep.Protocol == "anytls" {
				ep.Security = "tls"
				ep.SNI = infraHost(str(settings["sni"]))
			}
			add(settings["address"], settings["port"])
			for _, key := range []string{"servers", "vnext"} {
				endpoints, _ := settings[key].([]any)
				for _, v := range endpoints {
					endpoint := obj(v)
					add(endpoint["address"], endpoint["port"])
				}
			}
		}
	}
	for ep, count := range counts {
		rows = append(rows, infraRow{ep, count})
	}
	sort.Slice(rows, func(i, j int) bool {
		a, b := rows[i], rows[j]
		if a.Host != b.Host {
			return a.Host < b.Host
		}
		if a.Port != b.Port {
			return a.Port < b.Port
		}
		if a.Protocol != b.Protocol {
			return a.Protocol < b.Protocol
		}
		if a.Core != b.Core {
			return a.Core < b.Core
		}
		if a.Network != b.Network {
			return a.Network < b.Network
		}
		if a.Security != b.Security {
			return a.Security < b.Security
		}
		return a.SNI < b.SNI
	})
	return rows
}

func infraTransport(network, protocol string) string {
	switch protocol {
	case "tuic", "hysteria2", "hysteria":
		return "quic"
	case "wireguard":
		return "udp"
	}
	switch strings.ToLower(network) {
	case "", "raw":
		return "tcp"
	case "websocket":
		return "ws"
	}
	return nativeProviderProtocol(network)
}

func infraView(servers []ServerConfig, sub Subscription) object {
	current := infraRows(servers, sub.ID)
	stale := []string{}
	for _, core := range subscriptionVariantCores {
		if sub.Variants[core].Stale {
			stale = append(stale, core)
		}
	}
	return object{"current": current, "previous": sub.PreviousInfra, "stale": stale}
}
