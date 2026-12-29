package main

import (
	"encoding/base64"
	"encoding/json"
	"errors"
	"net"
	"net/netip"
	"net/url"
	"strconv"
	"strings"
)

func validWGKey(key string) bool {
	b, err := base64.StdEncoding.DecodeString(key)
	return err == nil && len(b) == 32 && len(key) == 44
}

func parseSpecialURI(u *url.URL, port int) (ServerConfig, error) {
	q := u.Query()
	password := u.User.Username()
	if _, hasPass := u.User.Password(); hasPass || password == "" {
		return ServerConfig{}, errors.New("неверные учётные данные")
	}
	if u.Scheme == "anytls" {
		if defaultString(q.Get("security"), "tls") != "tls" || defaultString(q.Get("type"), "tcp") != "tcp" || defaultString(q.Get("headerType"), "none") != "none" {
			return ServerConfig{}, errors.New("AnyTLS требует TCP и TLS")
		}
		s := object{"address": u.Hostname(), "port": port, "password": password, "sni": defaultString(q.Get("sni"), q.Get("serverName")), "fingerprint": q.Get("fp")}
		for _, key := range []string{"insecure", "allowInsecure"} {
			if q.Get(key) == "1" || strings.EqualFold(q.Get(key), "true") {
				s["insecure"] = true
			}
		}
		if a := q.Get("alpn"); a != "" {
			s["alpn"] = strings.Split(a, ",")
		}
		return specialServer(u.Fragment, object{"protocol": "anytls", "settings": s})
	}
	key := func(keys ...string) string {
		for _, k := range keys {
			if v := q.Get(k); v != "" {
				return strings.ReplaceAll(v, " ", "+")
			}
		}
		return ""
	}
	peer := object{"endpoint": u.Host, "publicKey": key("publickey", "publicKey", "public_key"), "allowedIPs": []string{"0.0.0.0/0", "::/0"}}
	if psk := key("presharedkey", "preSharedKey", "pre_shared_key"); psk != "" {
		peer["preSharedKey"] = psk
	}
	s := object{"secretKey": password, "peers": []any{peer}, "noKernelTun": true}
	var addresses []string
	for _, a := range strings.Split(q.Get("address"), ",") {
		a = strings.TrimSpace(a)
		if ip, err := netip.ParseAddr(a); err == nil {
			a = netip.PrefixFrom(ip, ip.BitLen()).String()
		}
		addresses = append(addresses, a)
	}
	s["address"] = addresses
	if m := q.Get("mtu"); m != "" {
		s["mtu"] = number(m)
	}
	if value := q.Get("reserved"); value != "" {
		var reserved []int
		for _, part := range strings.Split(value, ",") {
			n, err := strconv.ParseUint(strings.TrimSpace(part), 10, 8)
			if err != nil {
				return ServerConfig{}, errors.New("неверное поле reserved WireGuard")
			}
			reserved = append(reserved, int(n))
		}
		s["reserved"] = reserved
	}
	return specialServer(u.Fragment, object{"protocol": "wireguard", "settings": s})
}

func specialServer(name string, out object) (ServerConfig, error) {
	invalid := errors.New("некорректная конфигурация AnyTLS или WireGuard")
	if nativeKeys(out, "protocol", "tag", "settings") != nil {
		return ServerConfig{}, invalid
	}
	source := object{"protocol": out["protocol"], "tag": "proxy", "settings": out["settings"]}
	raw, err := json.Marshal(source)
	out = nil
	if err != nil || json.Unmarshal(raw, &out) != nil {
		return ServerConfig{}, invalid
	}
	s := obj(out["settings"])
	info := ServerInfo{ID: digest(string(raw))[:24], Protocol: str(out["protocol"]), Name: name}
	switch info.Protocol {
	case "anytls":
		if nativeKeys(s, "address", "port", "password", "sni", "insecure", "fingerprint", "alpn") != nil || nativeStringFields(s, "address", "password", "sni", "fingerprint") != nil || str(s["password"]) == "" {
			return ServerConfig{}, invalid
		}
		if v, ok := s["insecure"]; ok {
			if _, ok := v.(bool); !ok {
				return ServerConfig{}, invalid
			}
		}
		if v, ok := s["alpn"]; ok {
			if _, err := nativeProfileStrings(v, "alpn"); err != nil {
				return ServerConfig{}, invalid
			}
		}
		info.Address, info.Port, info.Network, info.Security = str(s["address"]), number(s["port"]), "tcp", "tls"
	case "wireguard":
		peer, err := nativeOne(s["peers"], "WireGuard")
		if err != nil || nativeKeys(s, "address", "secretKey", "peers", "mtu", "reserved", "noKernelTun") != nil || nativeKeys(peer, "endpoint", "publicKey", "preSharedKey", "allowedIPs") != nil || s["noKernelTun"] != true || !validWGKey(str(s["secretKey"])) || !validWGKey(str(peer["publicKey"])) || (peer["preSharedKey"] != nil && !validWGKey(str(peer["preSharedKey"]))) {
			return ServerConfig{}, invalid
		}
		host, port, err := net.SplitHostPort(str(peer["endpoint"]))
		if err != nil {
			return ServerConfig{}, invalid
		}
		info.Address, info.Port, info.Network, info.Security = host, number(port), "udp", "wireguard"
		if mtu := number(s["mtu"]); s["mtu"] != nil && (mtu < 576 || mtu > 9000) {
			return ServerConfig{}, invalid
		}
		if v, ok := s["reserved"]; ok {
			bytes, _ := v.([]any)
			if len(bytes) != 3 {
				return ServerConfig{}, invalid
			}
			for _, b := range bytes {
				if _, err := strconv.ParseUint(str(b), 10, 8); err != nil {
					return ServerConfig{}, invalid
				}
			}
		}
		addresses, err := nativeProfileStrings(s["address"], "address")
		if err != nil || len(addresses) == 0 {
			return ServerConfig{}, invalid
		}
		used := map[int]bool{}
		for _, a := range addresses {
			prefix, err := netip.ParsePrefix(a)
			if err != nil || used[prefix.Addr().BitLen()] {
				return ServerConfig{}, invalid
			}
			used[prefix.Addr().BitLen()] = true
		}
		allowed, err := nativeProfileStrings(peer["allowedIPs"], "allowedIPs")
		if err != nil || len(allowed) != 2 || allowed[0] != "0.0.0.0/0" || allowed[1] != "::/0" {
			return ServerConfig{}, invalid
		}
	default:
		return ServerConfig{}, invalid
	}
	if info.Address == "" || info.Port < 1 || info.Port > 65535 {
		return ServerConfig{}, invalid
	}
	if name == "" {
		info.Name = net.JoinHostPort(info.Address, strconv.Itoa(info.Port))
	}
	return ServerConfig{ServerInfo: info, Outbound: raw}, nil
}

func nativeSpecialConfig(id string, out object, sp, hp int) ([]byte, error) {
	server, err := specialServer("", out)
	if err != nil {
		return nil, fail(422, err.Error())
	}
	config := nativeProfileBase(id, sp, hp)
	s := obj(out["settings"])
	mh := id == "mihomo"
	node := object{"type": server.Protocol, "server": server.Address}
	if mh {
		node["name"], node["port"], node["udp"] = "proxy", server.Port, true
		config["proxies"], config["rules"] = []any{node}, []string{"MATCH,proxy"}
	} else {
		node["tag"], node["server_port"] = "proxy", server.Port
		config["route"] = object{"final": "proxy"}
		config["outbounds"] = []any{node}
	}
	if server.Protocol == "anytls" {
		node["password"] = s["password"]
		if mh {
			node["sni"], node["skip-cert-verify"] = str(s["sni"]), s["insecure"] == true
			if s["alpn"] != nil {
				node["alpn"] = s["alpn"]
			}
			if fp := str(s["fingerprint"]); fp != "" {
				node["client-fingerprint"] = fp
			}
		} else {
			tls := object{"enabled": true, "server_name": str(s["sni"]), "insecure": s["insecure"] == true}
			if s["alpn"] != nil {
				tls["alpn"] = s["alpn"]
			}
			if fp := str(s["fingerprint"]); fp != "" {
				tls["utls"] = object{"enabled": true, "fingerprint": fp}
			}
			node["tls"] = tls
		}
	} else {
		peer := firstObject(s["peers"])
		if mh {
			addresses, _ := nativeProfileStrings(s["address"], "address")
			for _, a := range addresses {
				prefix, _ := netip.ParsePrefix(a)
				k := "ip"
				if prefix.Addr().Is6() {
					k = "ipv6"
				}
				node[k] = prefix.Addr().String()
			}
			node["private-key"], node["public-key"] = s["secretKey"], peer["publicKey"]
			if peer["preSharedKey"] != nil {
				node["pre-shared-key"] = peer["preSharedKey"]
			}
			if s["reserved"] != nil {
				node["reserved"] = s["reserved"]
			}
		} else {
			delete(config, "outbounds")
			p := object{"address": server.Address, "port": server.Port, "public_key": peer["publicKey"], "allowed_ips": peer["allowedIPs"]}
			if peer["preSharedKey"] != nil {
				p["pre_shared_key"] = peer["preSharedKey"]
			}
			if s["reserved"] != nil {
				p["reserved"] = s["reserved"]
			}
			node = object{"type": "wireguard", "tag": "proxy", "address": s["address"], "private_key": s["secretKey"], "peers": []any{p}}
			config["endpoints"] = []any{node}
		}
		if s["mtu"] != nil {
			node["mtu"] = s["mtu"]
		}
	}
	return json.Marshal(config)
}
