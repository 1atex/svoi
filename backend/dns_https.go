package main

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net"
	"net/http"
	"net/url"
	"strings"
)

var dohCandidates = []dnsCandidate{
	{Name: "Cloudflare · DoH", Address: "https://cloudflare-dns.com/dns-query"},
	{Name: "Google · DoH", Address: "https://dns.google/resolve"},
}

func isDoH(address string) bool {
	for _, c := range dohCandidates {
		if c.Address == address {
			return true
		}
	}
	return false
}

func dohLookup(ctx context.Context, client *http.Client, address, name string) error {
	if !isDoH(address) {
		return errors.New("неизвестный сервер DoH")
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, address+"?type=A&name="+url.QueryEscape(name), nil)
	if err != nil {
		return err
	}
	req.Header.Set("Accept", "application/dns-json")
	res, err := client.Do(req)
	if err != nil {
		return err
	}
	defer res.Body.Close()
	if res.StatusCode != http.StatusOK {
		return fmt.Errorf("DoH HTTP %d", res.StatusCode)
	}
	data, err := io.ReadAll(io.LimitReader(res.Body, 65537))
	if err != nil {
		return err
	}
	var answer struct {
		Status   *int
		TC       bool
		Question []struct {
			Name string
			Type int
		}
		Answer []struct {
			Name string
			Type int
			Data string
		}
	}
	invalid := errors.New("нет корректного ответа DoH на запрос A")
	if len(data) > 65536 || json.Unmarshal(data, &answer) != nil || answer.Status == nil || *answer.Status != 0 || answer.TC || len(answer.Question) != 1 || answer.Question[0].Type != 1 {
		return invalid
	}
	normalize := func(n string) string { return strings.ToLower(strings.TrimSuffix(n, ".")) }
	target := normalize(name)
	if normalize(answer.Question[0].Name) != target {
		return invalid
	}
	aliases := map[string]string{}
	records := map[string]bool{}
	for _, r := range answer.Answer {
		if r.Type == 1 && net.ParseIP(r.Data).To4() != nil {
			records[normalize(r.Name)] = true
		}
		if r.Type == 5 {
			aliases[normalize(r.Name)] = normalize(r.Data)
		}
	}
	for i := 0; i <= len(aliases) && target != ""; i++ {
		if records[target] {
			return nil
		}
		target = aliases[target]
	}
	return invalid
}
