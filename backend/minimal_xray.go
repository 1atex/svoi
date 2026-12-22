package main

import "strings"

func cleanOutboundList(config object, entries []any) bool {
	if len(config) != 1 || len(entries) == 0 {
		return false
	}
	for _, raw := range entries {
		out := obj(raw)
		if out["tag"] != nil || out["proxySettings"] != nil || out["sendThrough"] != nil || serviceOutbound(str(out["protocol"])) || out["settings"] == nil {
			return false
		}
	}
	return true
}

func cleanFields(m object, fields ...string) object {
	out := object{}
	for _, k := range fields {
		if v := m[k]; v != nil && v != "" {
			out[k] = v
		}
	}
	return out
}

func compactSettings(protocol string, settings object) object {
	endpoint, user := settings, settings
	for _, key := range []string{"servers", "vnext"} {
		if entries, ok := settings[key].([]any); ok {
			if len(entries) != 1 {
				return nil
			}
			endpoint = obj(entries[0])
			user = endpoint
			if users, ok := endpoint["users"].([]any); ok {
				if len(users) != 1 {
					return nil
				}
				user = obj(users[0])
			}
		}
	}
	result := cleanFields(endpoint, "address", "port")
	var auth object
	switch protocol {
	case "vless":
		auth = cleanFields(user, "id", "encryption", "flow")
	case "vmess":
		auth = cleanFields(user, "id", "security", "alterId")
		if str(auth["security"]) == "auto" {
			delete(auth, "security")
		}
		if str(auth["alterId"]) == "0" {
			delete(auth, "alterId")
		}
	case "trojan":
		auth = cleanFields(user, "password", "flow")
	case "shadowsocks":
		auth = cleanFields(user, "method", "password", "uot", "uotVersion", "ivCheck")
	case "hysteria":
		auth = cleanFields(user, "version")
	case "socks", "http":
		auth = cleanFields(user, "user", "pass")
		for _, source := range []object{settings, endpoint} {
			for k, v := range cleanFields(source, "headers", "version") {
				auth[k] = v
			}
		}
	default:
		return settings
	}
	for k, v := range auth {
		result[k] = v
	}
	return result
}

func minimalOutbound(out object) object {
	protocol := str(out["protocol"])
	result := object{"protocol": protocol, "settings": compactSettings(protocol, obj(out["settings"]))}
	stream := obj(out["streamSettings"])
	net := strings.ToLower(defaultString(str(stream["method"]), str(stream["network"])))
	sec := strings.ToLower(str(stream["security"]))
	transport := cleanFields(stream, "finalmask", "finalMask")
	if net != "" && net != "tcp" && net != "raw" {
		transport["network"] = net
	}
	if sec != "" && sec != "none" {
		transport["security"] = sec
		key := sec + "Settings"
		opts := obj(stream[key])
		delete(opts, "show")
		if sec == "reality" && opts["publicKey"] == nil && str(opts["password"]) != "" {
			opts["publicKey"] = opts["password"]
			delete(opts, "password")
		}
		for _, field := range []string{"allowInsecure", "disableSystemRoot"} {
			if opts[field] == false {
				delete(opts, field)
			}
		}
		for _, field := range []string{"serverName", "spiderX", "shortId", "fingerprint", "remarks", "tag"} {
			if opts[field] == "" || field == "remarks" || field == "tag" {
				delete(opts, field)
			}
		}
		if len(opts) > 0 {
			transport[key] = opts
		}
	}
	keys := []string{net + "Settings"}
	switch net {
	case "", "tcp", "raw":
		keys = []string{"tcpSettings", "rawSettings"}
	case "xhttp", "splithttp":
		keys = []string{"xhttpSettings", "splithttpSettings"}
	case "httpupgrade":
		keys = []string{"httpupgradeSettings", "httpUpgradeSettings"}
	case "h2", "http":
		keys = []string{"httpSettings"}
	case "mkcp":
		keys = []string{"kcpSettings"}
	}
	for _, key := range keys {
		opts := obj(stream[key])
		if str(obj(opts["header"])["type"]) == "none" {
			delete(opts, "header")
		}
		if key == "wsSettings" && str(opts["host"]) != "" && obj(opts["headers"])["Host"] == nil {
			headers := obj(opts["headers"])
			headers["Host"] = opts["host"]
			opts["headers"] = headers
			delete(opts, "host")
		}
		if key == "grpcSettings" && opts["multiMode"] == false {
			delete(opts, "multiMode")
		}
		for _, field := range []string{"serviceName", "host", "authority"} {
			if opts[field] == "" {
				delete(opts, field)
			}
		}
		delete(opts, "remarks")
		delete(opts, "tag")
		if len(opts) > 0 {
			transport[key] = opts
		}
	}
	if len(transport) > 0 {
		result["streamSettings"] = transport
	}
	return result
}
