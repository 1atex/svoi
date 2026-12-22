package main

import (
	"context"
	"encoding/json"
	"net/netip"
	"sort"
	"strings"
	"sync"
	"time"
)

type addressRecord struct {
	Host  string    `json:"host"`
	IP    string    `json:"ip"`
	First time.Time `json:"first"`
	Last  time.Time `json:"last"`
	Seen  int       `json:"seen"`
}

func subscriptionHosts(server ServerConfig, add func(string)) {
	var profile object
	if len(server.Profile) == 0 && len(server.Outbound) == 0 {
		add(server.Address)
		return
	}
	var entries []any
	if len(server.Profile) > 0 {
		if json.Unmarshal(server.Profile, &profile) != nil {
			return
		}
		key := "outbounds"
		if server.SourceProfileCore == "mihomo" {
			key = "proxies"
		}
		entries, _ = profile[key].([]any)
	} else if json.Unmarshal(server.Outbound, &profile) == nil {
		entries = []any{profile}
	}
	for _, raw := range entries {
		entry := obj(raw)
		if server.SourceProfileCore != "" {
			if !nativeProviderService(nativeProviderProtocol(str(entry["type"]))) {
				add(str(entry["server"]))
			}
			continue
		}
		if serviceOutbound(str(entry["protocol"])) {
			continue
		}
		settings := obj(entry["settings"])
		add(str(settings["address"]))
		for _, key := range []string{"vnext", "servers"} {
			endpoints, _ := settings[key].([]any)
			for _, endpoint := range endpoints {
				add(str(obj(endpoint)["address"]))
			}
		}
	}
}

func literalAddresses(servers []ServerConfig) []addressRecord {
	return collectAddresses(context.Background(), map[string]subscriptionVariantResult{"local": {Parsed: ParsedSubscription{Servers: servers}}}, false, nil)
}

type historyLookup func(context.Context, string, string) ([]netip.Addr, error)

func collectAddresses(ctx context.Context, results map[string]subscriptionVariantResult, resolve bool, lookup historyLookup) []addressRecord {
	records := []addressRecord{}
	names := map[string]bool{}
	add := func(raw string) {
		host := strings.ToLower(strings.TrimSuffix(strings.TrimSpace(raw), "."))
		if host == "" || names[host] {
			return
		}
		if ip, err := netip.ParseAddr(strings.Trim(host, "[]")); err == nil && ip.Zone() == "" {
			names[host] = true
			host = ip.Unmap().String()
			records = append(records, addressRecord{Host: host, IP: host})
		} else if resolve && !strings.Contains(host, "*") {
			if _, err := normalizeDirectDomains([]string{host}); err == nil {
				names[host] = true
			}
		}
	}
	for _, result := range results {
		if result.Err == nil {
			for _, server := range result.Parsed.Servers {
				subscriptionHosts(server, add)
			}
		}
	}
	if !resolve || lookup == nil {
		return records
	}
	ctx, cancel := context.WithTimeout(ctx, 2*time.Second)
	defer cancel()
	queue := make(chan string, len(names))
	for host := range names {
		if _, err := netip.ParseAddr(strings.Trim(host, "[]")); err != nil {
			queue <- host
		}
	}
	close(queue)
	var mu sync.Mutex
	var workers sync.WaitGroup
	for range min(6, len(queue)) {
		workers.Go(func() {
			for host := range queue {
				if ctx.Err() != nil {
					return
				}
				ips, err := lookup(ctx, "ip", host+".")
				if err != nil {
					continue
				}
				mu.Lock()
				for _, ip := range ips {
					if ip.IsValid() && ip.Zone() == "" {
						records = append(records, addressRecord{Host: host, IP: ip.Unmap().String()})
					}
				}
				mu.Unlock()
			}
		})
	}
	workers.Wait()
	return records
}

func (s *Subscription) mergeHistory(records []addressRecord, now time.Time) {
	if len(records) == 0 {
		return
	}
	if now.IsZero() {
		now = time.Now().UTC()
	}
	type key struct{ host, ip string }
	byKey := map[key]addressRecord{}
	for _, row := range s.History {
		byKey[key{row.Host, row.IP}] = row
	}
	if len(s.History) > 0 && !now.After(s.History[0].Last) {
		now = s.History[0].Last.Add(time.Nanosecond)
	}
	for _, row := range records {
		k := key{row.Host, row.IP}
		existing := byKey[k]
		if existing.Seen == 0 {
			existing = row
			existing.First = now
		}
		if !existing.Last.Equal(now) {
			existing.Seen++
			existing.Last = now
		}
		byKey[k] = existing
	}
	s.History = make([]addressRecord, 0, len(byKey))
	for _, row := range byKey {
		s.History = append(s.History, row)
	}
	sort.Slice(s.History, func(i, j int) bool {
		a, b := s.History[i], s.History[j]
		if !a.Last.Equal(b.Last) {
			return a.Last.After(b.Last)
		}
		if a.Host != b.Host {
			return a.Host < b.Host
		}
		return a.IP < b.IP
	})
	s.History = s.History[:min(10000, len(s.History))]
}
