package main

import (
	"context"
	"encoding/base64"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"sync/atomic"
	"testing"
	"time"
)

func TestPairedProbeTLS(t *testing.T) {
	for _, tc := range []struct {
		name   string
		status int
		stall  bool
	}{{"double", 204, false}, {"failure", 502, false}, {"deadline", 0, true}} {
		t.Run(tc.name, func(t *testing.T) {
			var hits atomic.Int32
			srv := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
				if hits.Add(1) == 1 {
					time.Sleep(45 * time.Millisecond)
					w.WriteHeader(200)
					w.Write([]byte("small body"))
					return
				}
				if tc.stall {
					<-r.Context().Done()
					return
				}
				w.WriteHeader(tc.status)
			}))
			defer srv.Close()
			ctx, cancel := context.WithTimeout(context.Background(), 600*time.Millisecond)
			defer cancel()
			req, _ := http.NewRequestWithContext(ctx, "GET", srv.URL, nil)
			var got probeTimings
			elapsed, err := measureGET(srv.Client(), req, &got)
			if err != nil || hits.Load() != 2 || got.FirstLatency < 40 || got.ConnectLatency == nil || *got.ConnectLatency > got.FirstLatency || got.Latency != elapsed.Milliseconds() {
				t.Fatalf("first response not kept: %+v %v", got, err)
			}
			if tc.status == 204 {
				if !got.Reused || got.SecondLatency == nil || got.Latency != min(got.FirstLatency, *got.SecondLatency) {
					t.Fatalf("incorrect minimum: %+v", got)
				}
			} else if got.SecondLatency != nil || got.Latency != got.FirstLatency {
				t.Fatalf("bad fallback: %+v", got)
			}
		})
	}
}

func TestProbeDoesNotReportLocalProxyDialAsTLS(t *testing.T) {
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) { w.WriteHeader(204) }))
	defer srv.Close()
	req, _ := http.NewRequest("GET", srv.URL, nil)
	var got probeTimings
	if _, err := measureGET(srv.Client(), req, &got); err != nil || got.ConnectLatency != nil || got.SecondLatency == nil {
		t.Fatalf("invalid HTTP details: %+v %v", got, err)
	}
}

func TestVMessWebSocketServerNameAtRuntime(t *testing.T) {
	for _, tc := range []struct{ host, explicit, want string }{
		{"Edge.Example:8443", "", "edge.example"},
		{"relay.example", "origin.example", "origin.example"},
		{"127.0.0.1", "", ""},
		{"invalid.example:0", "", ""},
		{"user@invalid.example", "", ""},
		{"bad.example\r\nHost: test.example", "", ""},
	} {
		body, _ := json.Marshal(object{"add": "192.0.2.1", "port": "443", "id": nativeTestUUID, "net": "ws", "host": tc.host, "sni": tc.explicit, "tls": "tls", "path": "/echo", "scy": "none"})
		server, err := parseServerURI("vmess://" + base64.StdEncoding.EncodeToString(body))
		if err != nil {
			t.Fatal(err)
		}
		before := string(server.Outbound)
		for _, core := range []string{"xray", "sing-box", "mihomo"} {
			b, err := buildCoreConfig(core, server, 2100, 2101, "local")
			if err != nil {
				t.Fatal(err)
			}
			var cfg object
			if err = json.Unmarshal(b, &cfg); err != nil {
				t.Fatal(err)
			}
			out := firstObject(cfg["outbounds"])
			var name string
			switch core {
			case "xray":
				name = str(obj(obj(out["streamSettings"])["tlsSettings"])["serverName"])
			case "sing-box":
				name = str(obj(out["tls"])["server_name"])
			case "mihomo":
				name = str(firstObject(cfg["proxies"])["servername"])
			}
			if name != tc.want || before != string(server.Outbound) {
				t.Fatalf("%s: host %q got %q want %q", core, tc.host, name, tc.want)
			}
		}
	}
}
