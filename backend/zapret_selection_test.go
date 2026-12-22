package main

import (
	"context"
	"errors"
	"os"
	"path/filepath"
	"testing"
)

func TestZapretStrategyScore(t *testing.T) {
	good := func(host string, ms int64) CheckResult {
		return CheckResult{host: host, status: 200, Check: "TLS 1.3", State: "ok", Millis: ms}
	}
	a := scoreStrategy("a", []CheckResult{good("one", 2), good("one", 1), good("one", 4)})
	b := scoreStrategy("b", []CheckResult{good("one", 100), good("two", 160)})
	c := scoreStrategy("c", []CheckResult{good("one", 200), good("two", 500), good("two", 900)})
	d := scoreStrategy("d", []CheckResult{good("one", 4000), good("two", 50), good("one", 10)})
	if a.Sites != 1 || b.Median != 130 || d.Median != 50 || !b.betterThan(a, "a") || !c.betterThan(b, "b") || !d.betterThan(c, "c") {
		t.Fatal(a, b, c, d)
	}
	tie := d
	tie.Name = "preferred"
	if !tie.betterThan(d, "preferred") || d.betterThan(tie, "preferred") || tie.betterThan(d, "") {
		t.Fatal("unstable tie break")
	}
	bad := scoreStrategy("preferred", []CheckResult{
		{State: "ok", Check: "Ping", host: "one"},
		{State: "error", Check: "TLS 1.3", host: "two", status: 200},
		{State: "ok", Check: "HTTP/1.1", host: "three", status: 403},
		{State: "ok", Check: "HTTP/1.1", host: "four", status: 503},
	})
	if bad.betterThan(strategyScore{}, "preferred") || bad.Passed != 0 {
		t.Fatal(bad)
	}
}

func TestZapretSweepSelection(t *testing.T) {
	a := newTestApp(t)
	folder := t.TempDir()
	const prior = "general.bat"
	const next = "general ALT.bat"
	for _, name := range []string{prior, next} {
		if err := os.WriteFile(filepath.Join(folder, name), []byte("start \"zapret\" \"%BIN%winws.exe\" --wf-tcp=443"), 0600); err != nil {
			t.Fatal(err)
		}
	}
	a.settings.ZapretFolder = folder
	if err := a.rememberZapretStrategy(folder, prior); err != nil {
		t.Fatal(err)
	}
	z := &Zapret{app: a, strategy: "last tested"}
	best := strategyScore{Name: next, Sites: 2, Passed: 4, Median: 63}
	ctx, cancel := context.WithCancel(context.Background())
	cancel()
	if err := z.finishSweep(ctx, folder, folder, prior, false, best, nil); !errors.Is(err, context.Canceled) {
		t.Fatal(err)
	}
	if err := z.finishSweep(t.Context(), folder, folder, prior, false, strategyScore{}, nil); err != nil {
		t.Fatal(err)
	}
	if err := z.finishSweep(t.Context(), folder, folder, prior, false, strategyScore{Name: "general missing.bat", Sites: 1}, nil); err == nil {
		t.Fatal("accepted deleted strategy")
	}
	if err := z.saveWinner(t.Context(), folder, best, true); err == nil {
		t.Fatal("accepted failed start")
	}
	if a.localSettings().ZapretStrategy != prior || z.strategy != prior || z.job.Winner != "" {
		t.Fatal("selection changed on failure")
	}
	if err := z.finishSweep(t.Context(), folder, folder, prior, false, best, nil); err != nil {
		t.Fatal(err)
	}
	if z.job.Winner != next || z.strategy != next || z.running() {
		t.Fatal("wrong final state")
	}
	restored, err := openApp(a.path)
	if err != nil || restored.localSettings().ZapretStrategy != next {
		t.Fatal("not persisted", err)
	}
}
