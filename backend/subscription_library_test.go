package main

import (
	"context"
	"encoding/json"
	"net/http"
	"net/netip"
	"strings"
	"testing"
	"time"
)

func TestLibraryExport(t *testing.T) {
	a, owner, id := variantTestSubscription(t)
	member := join(t, a, owner)
	node, _ := parseServerURI("trojan://test-secret@192.0.2.1:443#First")
	other, _ := parseServerURI(variantTestBody("xray", 1))
	var chained object
	json.Unmarshal(other.Outbound, &chained)
	chained["proxySettings"] = object{"tag": "other"}
	profile := object{"remarks": "Multi", "dns": object{"servers": []string{"localhost"}}, "routing": object{"rules": []any{}}, "outbounds": []any{node.Outbound, other.Outbound, node.Outbound, chained, object{"protocol": "freedom"}}}
	data, _ := json.Marshal(profile)
	a.state.Groups[0].Servers = []ServerConfig{{ServerInfo: ServerInfo{SubscriptionID: id, NodeCount: 4, Name: "Multi"}, Profile: data}}
	path := "/api/library/xray?id=" + id
	expect(t, call(a, "GET", path, member, nil), 403)
	response := call(a, "GET", path, owner, nil)
	list := expect(t, response, 200)
	if strings.Contains(response.Body.String(), "test-secret") || len(list["nodes"].([]any)) != 2 || number(list["skipped"]) != 1 || number(list["duplicates"]) != 1 {
		t.Fatal("unsafe preview", list)
	}
	path = "/api/library/export?id=" + id + "&revision="
	expect(t, call(a, "GET", path+"invalid", owner, nil), 409)
	response = call(a, "GET", path+str(list["revision"]), owner, nil)
	expect(t, response, 200)
	for _, key := range []string{"private-token", "remarks", "tag", "vnext", "users", "routing", "dns", "freedom", "proxySettings", "identity"} {
		if strings.Contains(response.Body.String(), key) {
			t.Fatal(key)
		}
	}
	parsed, err := parseSubscriptionWithFormat(response.Body.Bytes(), "auto")
	if err != nil || len(parsed.Servers) != 2 || !strings.Contains(response.Body.String(), "test-secret") {
		t.Fatal(err)
	}
	if string(a.state.Groups[0].Servers[0].Profile) != string(data) {
		t.Fatal("mutated profile")
	}
}
func TestFamilyAddressAndHistory(t *testing.T) {
	a, owner, id := variantTestSubscription(t)
	member := join(t, a, owner)
	identity := a.state.Groups[0].Identity
	if headers(identity)["X-Remnawave-Real-IP"] != "" {
		t.Fatal("implicit IP")
	}
	identity.FamilyIP = "1.2.3.4\r\nX-Test: value"
	expect(t, call(a, "PUT", "/api/identity", owner, input{Identity: identity}), 400)
	identity.FamilyIP = "203.0.113.77"
	expect(t, call(a, "PUT", "/api/identity", owner, input{Identity: identity}), 200)
	gen := 1
	a.client = &http.Client{Transport: transportFunc(func(r *http.Request) (*http.Response, error) {
		if r.Header.Get("X-Remnawave-Real-IP") != identity.FamilyIP {
			t.Error("wrong IP")
		}
		core := variantTestCore(r)
		if gen == 3 {
			return fakeResponse(502, "error"), nil
		}
		host := "192.0.2.1"
		if gen == 2 {
			host = "192.0.2.2"
		}
		return fakeResponse(200, strings.NewReplacer("xray.invalid", host, "sb-1.invalid", host, "mh-1.invalid", host).Replace(variantTestBody(core, 1))), nil
	})}
	for _, token := range []string{owner, member, owner} {
		expect(t, call(a, "POST", "/api/subscription/refresh?id="+id, token, nil), 200)
		if token == member {
			gen = 2
		}
	}
	gen = 3
	if w := call(a, "POST", "/api/subscription/refresh?id="+id, owner, nil); w.Code == 200 {
		t.Fatal("bad upstream")
	}
	code, _ := encodeTransfer(&a.state.Groups[0])
	imported, err := decodeTransfer(code)
	if err != nil || imported.Identity.FamilyIP != identity.FamilyIP || len(imported.Subscriptions[0].History) != 0 {
		t.Fatal("transfer", err)
	}
	restored, err := openApp(a.path)
	if err != nil {
		t.Fatal(err)
	}
	history := restored.state.Groups[0].Subscriptions[0].History
	if len(history) != 2 || history[0].IP != "192.0.2.2" || history[1].Seen != 2 {
		t.Fatal(history)
	}
	path := "/api/library/history?id=" + id
	expect(t, call(restored, "DELETE", path, member, nil), 403)
	expect(t, call(restored, "DELETE", path, owner, nil), 200)
	restored, err = openApp(a.path)
	if err != nil || len(restored.state.Groups[0].Subscriptions[0].History) != 0 {
		t.Fatal("cleared history restored")
	}
}
func TestDistinctRefreshesWithSameClockTick(t *testing.T) {
	now := time.Unix(100, 0).UTC()
	a := addressRecord{Host: "example.invalid", IP: "192.0.2.1"}
	b := addressRecord{Host: a.Host, IP: "192.0.2.2"}
	sub := Subscription{}
	sub.mergeHistory([]addressRecord{a, a}, now)
	sub.mergeHistory([]addressRecord{a, a}, now)
	sub.mergeHistory([]addressRecord{b}, now)
	if len(sub.History) != 2 || sub.History[0].IP != b.IP || sub.History[0].Seen != 1 || sub.History[1].Seen != 2 {
		t.Fatal(sub.History)
	}
}

func TestHostDNSHistory(t *testing.T) {
	results := map[string]subscriptionVariantResult{}
	for _, core := range subscriptionVariantCores {
		parsed, err := parseSubscriptionWithFormat([]byte(variantTestBody(core, 1)), "auto")
		if err != nil {
			t.Fatal(err)
		}
		results[core] = subscriptionVariantResult{Parsed: parsed}
	}
	lookup := func(ctx context.Context, network, host string) ([]netip.Addr, error) {
		if !strings.HasSuffix(host, ".invalid.") {
			t.Error(host)
		}
		return []netip.Addr{netip.MustParseAddr("2001:db8::1"), netip.MustParseAddr("192.0.2.3")}, nil
	}
	sub := Subscription{}
	if len(collectAddresses(t.Context(), results, false, lookup)) != 0 {
		t.Fatal("implicit DNS")
	}
	sub.mergeHistory(collectAddresses(t.Context(), results, true, lookup), time.Now())
	if len(sub.History) != 6 {
		t.Fatal(sub.History)
	}
}
