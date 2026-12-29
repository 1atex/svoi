package main

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"sync/atomic"
	"testing"
	"time"
)

const wgTestLink = "wg://AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8%3D@127.0.0.1:51820?address=10.6.1.1%2F32%2Cfd42%3A%3A1%2F128&publickey=AQIDBAUGBwgJCgsMDQ4PEBESExQVFhcYGRobHB0eHyA%3D&mtu=1280&reserved=1,2,3#WG"
const anyTestLink = "anytls://test%2Fpass@127.0.0.1:443?security=tls&sni=localhost&fp=chrome&alpn=h2%2Chttp%2F1.1#TLS"

func TestSpecialProtocolValidators(t *testing.T) {
	for _, link := range []string{wgTestLink, anyTestLink} {
		s, err := parseServerURI(link)
		if err != nil {
			t.Fatal(err)
		}
		for _, id := range []string{"xray", "mihomo", "sing-box"} {
			t.Run(id+"/"+s.Protocol, func(t *testing.T) {
				data, err := buildCoreConfig(id, s, 12121, 12122, "local")
				if s.Protocol == "anytls" && id == "xray" {
					if err == nil {
						t.Fatal("AnyTLS passed to Xray")
					}
					return
				}
				if err != nil {
					t.Fatal(err)
				}
				checkConfig(t, id, data)
			})
		}
	}
}
func checkConfig(t *testing.T, id string, data []byte) {
	t.Helper()
	dir := t.TempDir()
	path := filepath.Join(dir, "check.json")
	if err := os.WriteFile(path, data, 0600); err != nil {
		t.Fatal(err)
	}
	ctx, cancel := context.WithTimeout(context.Background(), 8*time.Second)
	defer cancel()
	cmd := exec.CommandContext(ctx, testNativeCore(t, id), coreArgs(id, "check", path, dir)...)
	hideCommand(cmd)
	if b, err := cmd.CombinedOutput(); err != nil {
		t.Fatalf("%v %s", err, b)
	}
}
func TestRepeatedLocalProbes(t *testing.T) {
	port, hits := nativeVLESSFixture(t)
	target := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) { w.WriteHeader(204) }))
	defer target.Close()
	s, err := parseServerURI(fmt.Sprintf("vless://%s@127.0.0.1:%d?type=tcp", nativeTestUUID, port))
	if err != nil {
		t.Fatal(err)
	}
	for _, core := range []string{"xray", "sing-box", "mihomo"} {
		t.Run(core, func(t *testing.T) {
			engine := nativeTestEngine(t, core)
			initial := hits.Load()
			for round := 0; round < 3; round++ {
				errs := make(chan error, 4)
				for i := 0; i < 4; i++ {
					go func() {
						timings, err := probeServer(context.Background(), engine, s, ProbeSettings{URL: target.URL, TimeoutSeconds: 3, Parallel: 4})
						if err == nil && (timings.SecondLatency == nil || !timings.Reused) {
							err = fmt.Errorf("HTTP connection not reused: %+v", timings)
						}
						errs <- err
					}()
				}
				for i := 0; i < 4; i++ {
					if err := <-errs; err != nil {
						t.Errorf("round %d: %v", round, err)
					}
				}
			}
			if n := hits.Load() - initial; n != 12 {
				t.Errorf("unexpected VLESS connection count %d", n)
			}
		})
	}
}
func TestLargeLinkList(t *testing.T) {
	var text strings.Builder
	for i := 1; i <= subscriptionNodeLimit+2; i++ {
		fmt.Fprintf(&text, "vless://%s@127.0.0.1:%d#server\n", nativeTestUUID, i)
		if i == 2501 || i == subscriptionNodeLimit || i == subscriptionNodeLimit+2 {
			p, e := parseSubscriptionWithFormat([]byte(text.String()), "auto")
			if e != nil || len(p.Servers) != min(i, subscriptionNodeLimit) || (len(p.Warnings) > 0) != (i > subscriptionNodeLimit) {
				t.Fatal(i, e, len(p.Servers), p.Warnings)
			}
		}
	}
}
func TestMihomoPlainListSelection(t *testing.T) {
	for _, prefix := range []string{"proxies:\n", ""} {
		p, e := parseSubscriptionWithFormat([]byte(prefix+"- {name: SVOI, type: anytls, server: 127.0.0.1, port: 4443, password: local}\n- {name: Second, type: vless, server: 127.0.0.1, port: 443, uuid: "+nativeTestUUID+"}\n"), "auto")
		if e != nil {
			t.Fatal(e)
		}
		views := providerServerViews(p.Servers[0])
		if len(views) != 3 || views[2].Security != "none" {
			t.Fatal("wrong node metadata or selector")
		}
		b, err := buildCoreConfig("mihomo", views[2], 10808, 10809, "local")
		if err != nil {
			t.Fatal(err)
		}
		var obj object
		if json.Unmarshal(b, &obj) != nil || providerPrimarySelector("mihomo", obj)["proxies"].([]any)[0] != "Second" {
			t.Fatal("wrong target")
		}
		checkConfig(t, "mihomo", b)
	}
}
func TestLargeMihomoListAndProbeIndex(t *testing.T) {
	var text strings.Builder
	text.WriteString("proxies:\n")
	for i := 1; i <= subscriptionNodeLimit+1; i++ {
		fmt.Fprintf(&text, "- {name: Test, type: anytls, server: 127.0.0.1, port: %d, password: local}\n", i)
	}
	p, err := parseSubscriptionWithFormat([]byte(text.String()), "auto")
	if err != nil || len(p.Warnings) != 1 || p.Servers[0].NodeCount != subscriptionNodeLimit {
		t.Fatal(err, p.Warnings)
	}
	g := Group{Servers: p.Servers}
	views := groupServerViews(&g)
	if len(views) != subscriptionNodeLimit+1 {
		t.Fatal(len(views))
	}
	for _, v := range views[1:] {
		s, ok := lookupServer(&g, v.ID, true)
		if !ok || s.NativeTarget != v.NativeTarget || len(s.Profile) > 512 || s.Port != v.Port {
			t.Fatal("wrong node or full list copied to probe")
		}
	}
	node, _ := lookupServer(&g, views[2].ID, true)
	if _, err := prepareProviderNodeProbe(node); err != nil {
		t.Fatal(err)
	}
	g.Servers[0].Profile = json.RawMessage("{\"proxies\":[]}")
	if _, ok := lookupServer(&g, views[1].ID, true); ok {
		t.Fatal("stale node after replacement")
	}
	text.WriteString("rules: [\"MATCH,Test\"]\n")
	if _, err := parseSubscriptionWithFormat([]byte(text.String()), "auto"); err == nil {
		t.Fatal("truncated a dependent profile")
	}
}
func TestMixedXrayCleanImport(t *testing.T) {
	p, err := parseSubscriptionWithFormat([]byte(wgTestLink+"\n"+anyTestLink), "auto")
	if err != nil {
		t.Fatal(err)
	}
	if err = customizeImport(&p, importOptions{Clean: true}); err != nil || len(p.Servers) != 1 || p.Servers[0].Protocol != "wireguard" || len(p.Warnings) != 1 {
		t.Fatal(err, p.Warnings)
	}
}
func TestLocalAnyTLSRoundTrip(t *testing.T) {
	cert, key := hysteriaTestCertificate(t)
	l, port, e := reservePort()
	if e != nil {
		t.Fatal(e)
	}
	dir := t.TempDir()
	inbound := object{"type": "anytls", "listen": "127.0.0.1", "listen_port": port, "users": []any{object{"name": "qa", "password": "loopback"}}, "tls": object{"enabled": true, "certificate": cert, "key": key}}
	data, _ := json.Marshal(object{"inbounds": []any{inbound}, "outbounds": []any{object{"type": "direct"}}})
	path := filepath.Join(dir, "server.json")
	if err := os.WriteFile(path, data, 0600); err != nil {
		t.Fatal(err)
	}
	cmd := exec.Command(testNativeCore(t, "sing-box"), coreArgs("sing-box", "run", path, dir)...)
	hideCommand(cmd)
	logs := &Engine{core: "sing-box"}
	cmd.Stdout = logs
	cmd.Stderr = logs
	l.Close()
	if err := cmd.Start(); err != nil {
		t.Fatal(err)
	}
	defer func() { cmd.Process.Kill(); cmd.Wait() }()
	deadline := time.Now().Add(5 * time.Second)
	for {
		logs.mu.Lock()
		ready := logs.coreStarted
		logs.mu.Unlock()
		if ready {
			break
		}
		if time.Now().After(deadline) {
			t.Fatal(logs.Status().Logs)
		}
		time.Sleep(25 * time.Millisecond)
	}
	target := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) { w.WriteHeader(204) }))
	defer target.Close()
	for _, core := range []string{"sing-box", "mihomo"} {
		t.Run(core, func(t *testing.T) {
			engine := nativeTestEngine(t, core)
			for _, password := range []string{"wrong", "loopback"} {
				s, err := parseServerURI(fmt.Sprintf("anytls://%s@127.0.0.1:%d?security=tls&sni=localhost&insecure=1", password, port))
				if err != nil {
					t.Fatal(err)
				}
				_, err = probeServer(context.Background(), engine, s, ProbeSettings{URL: target.URL, TimeoutSeconds: 3, Parallel: 1})
				if (password == "loopback") != (err == nil) {
					t.Fatalf("incorrect tunnel result: %v", err)
				}
			}
		})
	}
}
func TestImportedLinksFallbackAndTransfer(t *testing.T) {
	a, token, id := variantTestSubscription(t)
	a.client = &http.Client{Transport: transportFunc(func(r *http.Request) (*http.Response, error) {
		return fakeResponse(200, anyTestLink+"\n"+wgTestLink+"\n"+variantTestBody("xray", 1)), nil
	})}
	expect(t, call(a, "POST", "/api/subscription/refresh?id="+id, token, nil), 200)
	g := &a.state.Groups[0]
	if len(g.Servers) != 3 {
		t.Fatal("missing or duplicate links")
	}
	for _, s := range g.Servers {
		info := publicServerInfo(g, s)
		if len(info.CompatibleCores) < 2 {
			t.Fatal("missing capabilities", info.Protocol)
		}
		for _, core := range info.CompatibleCores {
			if s.Protocol == "anytls" && core == "xray" {
				t.Fatal("wrong AnyTLS binding")
			}
			bound := bindSubscriptionFallback(g, core, s)
			if _, err := buildCoreConfig(core, bound, 10808, 10809, "local"); err != nil {
				t.Fatal(err)
			}
		}
	}
	if len(cleanXrayNodes(g.Servers, id).Nodes) != 2 {
		t.Fatal("Xray-only export")
	}
	local := newTestApp(t)
	owner := create(t, local)
	expect(t, call(local, "POST", "/api/subscription/import", owner, object{"content": wgTestLink + "\n" + anyTestLink}), 200)
	code, err := encodeTransfer(&local.state.Groups[0])
	if err != nil {
		t.Fatal(err)
	}
	copy, err := decodeTransfer(code)
	if err != nil || len(copy.Servers) != 2 {
		t.Fatal(err)
	}
	for i, s := range copy.Servers {
		if string(s.Outbound) != string(local.state.Groups[0].Servers[i].Outbound) {
			t.Fatal("lost options")
		}
	}
	list := cleanXrayNodes(copy.Servers, copy.Servers[0].SubscriptionID)
	if len(list.Links) != 1 {
		t.Fatal("wireguard URI unavailable")
	}
}
func TestMihomoAutoResponseWithoutMurge(t *testing.T) {
	a, token, id := variantTestSubscription(t)
	a.client = &http.Client{Transport: transportFunc(func(r *http.Request) (*http.Response, error) {
		if variantTestCore(r) == "xray" {
			return fakeResponse(200, variantTestBody("mihomo", 1)), nil
		}
		return fakeResponse(404, ""), nil
	})}
	expect(t, call(a, "POST", "/api/subscription/refresh?id="+id, token, nil), 200)
	g := a.state.Groups[0]
	if len(g.Servers) != 1 || g.Servers[0].SubscriptionCore != "mihomo" || g.Subscriptions[0].Variants["xray"].State == "ready" {
		t.Fatal("lost native response")
	}
}
func TestProbeHeadersRetryAndTimeout(t *testing.T) {
	var attempts atomic.Int32
	target := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if attempts.Add(1) == 1 {
			w.WriteHeader(502)
			return
		}
		w.WriteHeader(200)
		w.(http.Flusher).Flush()
		<-r.Context().Done()
	}))
	defer target.Close()
	engine := &Engine{status: EngineStatus{State: "running", Mode: "tun"}, checkURL: target.URL}
	ctx, cancel := context.WithTimeout(context.Background(), 2*time.Second)
	defer cancel()
	if _, err := engine.measure(ctx, &probeTimings{}); err != nil || attempts.Load() != 2 {
		t.Fatalf("retry failed: %v", err)
	}
}
func TestDoHAnswersAndIsolation(t *testing.T) {
	a := newTestApp(t)
	h := &fakeDNSHost{admin: true}
	a.dnsHost = h
	if dnsCall(t, a, "/api/dns/apply", object{"address": dohCandidates[0].Address}) == nil || len(h.sets) > 0 {
		t.Fatal("DoH applied as IPv4")
	}
	if dnsCall(t, a, "/api/dns/benchmark", object{"address": "https://unknown.invalid/query"}) == nil {
		t.Fatal("unapproved DoH endpoint")
	}
	for _, provider := range dohCandidates {
		for _, data := range []string{
			`{"Status":0,"Question":[{"type":1,"name":"example.com."}],"Answer":[{"name":"example.com","type":5,"data":"alias.test."},{"name":"alias.test","type":1,"data":"192.0.2.1"}]}`,
			`{"Status":0,"Question":[{"type":1,"name":"example.com"}],"Answer":[{"type":1,"name":"wrong.test","data":"192.0.2.1"}]}`,
			`{"Status":3}`, `{}`, strings.Repeat("x", 70000),
		} {
			client := &http.Client{Transport: transportFunc(func(r *http.Request) (*http.Response, error) {
				if r.URL.Scheme != "https" || r.URL.Query().Get("type") != "A" || r.URL.Query().Get("name") != "example.com" || r.Header.Get("Accept") != "application/dns-json" {
					t.Error("wrong request")
				}
				return fakeResponse(200, data), nil
			})}
			err := dohLookup(context.Background(), client, provider.Address, "example.com")
			if (err == nil) != strings.Contains(data, "alias.test") {
				t.Fatal("wrong DNS validation", err)
			}
		}
	}
}
