package main

import (
	"encoding/base64"
	"encoding/json"
	"net/http"
	"strings"
	"testing"
)

func TestDevInfra(t *testing.T) {
	a, owner, id := variantTestSubscription(t)
	member := join(t, a, owner)
	path := "/api/library/infra?id=" + id
	expect(t, call(a, "GET", path, owner, nil), 403)
	a.settings.DevMode = true
	expect(t, call(a, "GET", path, member, nil), 403)
	gen := 1
	a.client = &http.Client{Transport: transportFunc(func(r *http.Request) (*http.Response, error) {
		core := variantTestCore(r)
		if gen == 3 && core == "mihomo" {
			return fakeResponse(502, "error"), nil
		}
		return fakeResponse(200, variantTestBody(core, gen)), nil
	})}
	for ; gen <= 3; gen++ {
		expect(t, call(a, "POST", "/api/subscription/refresh?id="+id, owner, nil), 200)
		response := call(a, "GET", path, owner, nil)
		view := expect(t, response, 200)
		if strings.Contains(response.Body.String(), "private") || strings.Contains(response.Body.String(), "90e3da82") || strings.Contains(response.Body.String(), "node") {
			t.Fatal("secret leaked")
		}
		if gen == 2 && (len(view["current"].([]any)) != 4 || len(view["previous"].([]any)) != 3) {
			t.Fatal(view)
		}
		if gen == 3 && len(view["stale"].([]any)) != 1 {
			t.Fatal(view)
		}
	}
}

func TestMinimalRoundTrip(t *testing.T) {
	const id = "90e3da82-374e-46ef-9099-761d39b86b82"
	vm, _ := json.Marshal(object{"add": "example.com", "port": 443, "id": id, "net": "ws", "path": "/socket", "host": "example.com", "tls": "tls", "sni": "example.com"})
	uris := []string{
		"vless://" + id + "@example.com:443#First",
		"vmess://" + base64.StdEncoding.EncodeToString(vm),
		"vless://" + id + "@[2001:db8::1]:443?security=reality&sni=example.com&fp=chrome&pbk=sample&sid=abcd&flow=xtls-rprx-vision#Reality",
		"trojan://p%40ss@example.com:443?security=tls&type=ws&path=%2Fa&host=example.com#WS",
		"hy2://test@demo.example.com:443?sni=example.com#QUIC",
		"ss://YWVzLTEyOC1nY206dGVzdA@example.com:443#SS",
		"socks://test:p%40ss@demo.example.com:80#Proxy",
		"http://test:p%40ss@demo.example.com:8080#HTTP",
	}
	p, err := parseSubscriptionWithFormat([]byte(strings.Join(uris, "\n")), "auto")
	if err != nil || len(p.Servers) != len(uris) {
		t.Fatal(err, p.Warnings)
	}
	l := cleanXrayNodes(p.Servers, "")
	data, err := l.export()
	if err != nil || !strings.Contains(string(data), "\n  \"outbounds\"") {
		t.Fatal(err, string(data))
	}
	var config object
	json.Unmarshal(data, &config)
	first := firstObject(config["outbounds"])
	if len(first) != 2 || len(obj(first["settings"])) != 4 {
		t.Fatal(first)
	}
	for _, names := range []bool{false, true} {
		for _, format := range []string{"json", "uri"} {
			data, err = l.render(exportOptions{Format: format, Names: names})
			if err != nil {
				t.Fatal(err, len(l.Links))
			}
			back, err := parseSubscriptionWithFormat(data, "auto")
			if err != nil || len(back.Servers) != len(uris) || strings.Contains(string(data), "First") != names {
				t.Fatal(format, err, len(back.Servers))
			}
			rebuilt := cleanXrayNodes(back.Servers, "")
			for i, n := range l.Nodes {
				if n.ID != rebuilt.Nodes[i].ID {
					t.Fatal(format, i)
				}
			}
		}
	}
	if err = customizeImport(&p, importOptions{Clean: true, OmitNames: true, Protocols: []string{"vless"}}); err != nil || len(p.Servers) != 2 || p.Servers[0].Name != "example.com:443" {
		t.Fatal(err)
	}
	var out object
	json.Unmarshal(l.configs[0].Outbound, &out)
	out["streamSettings"] = object{"network": "ws", "wsSettings": object{"headers": object{"Custom": "value"}}}
	l.configs[0].Outbound, _ = json.Marshal(out)
	if _, err = l.render(exportOptions{Format: "uri"}); err == nil {
		t.Fatal("silently lost custom header")
	}
}

func TestRemoteImportPreferences(t *testing.T) {
	a := newTestApp(t)
	owner := create(t, a)
	input := input{Name: "Custom", URL: "https://provider.invalid/custom", Options: &importOptions{Clean: true, OmitNames: true, OmitMetadata: true, Protocols: []string{"vless"}}}
	id := expect(t, call(a, "POST", "/api/subscriptions", owner, input), 201)["id"].(string)
	a.client = &http.Client{Transport: transportFunc(func(r *http.Request) (*http.Response, error) {
		return fakeResponse(200, variantTestBody(variantTestCore(r), 2)), nil
	})}
	code, err := encodeTransfer(&a.state.Groups[0])
	if err != nil {
		t.Fatal(err)
	}
	restored, err := decodeTransfer(code)
	if err != nil || restored.Subscriptions[0].Options == nil || !restored.Subscriptions[0].Options.Clean {
		t.Fatal("lost import choices", err)
	}
	for range 2 {
		expect(t, call(a, "POST", "/api/subscription/refresh?id="+id, owner, nil), 200)
		l := cleanXrayNodes(a.state.Groups[0].Servers, id)
		if len(l.Nodes) != 1 || l.Nodes[0].Name != "xray.invalid:443" {
			t.Fatal(l.Nodes)
		}
		for _, core := range []string{"sing-box", "mihomo"} {
			if _, err := buildNativeNodeConfig(core, l.configs[0], 10808, 10809, "local"); err != nil {
				t.Fatal(err)
			}
		}
	}
}
