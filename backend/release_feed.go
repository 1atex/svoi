package main

import (
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"strings"
	"time"
)

const siteFeed = "https://svoi.space/updates.json"

type releaseFeed struct {
	Schema     int             `json:"schema"`
	Repository string          `json:"repository"`
	Generated  time.Time       `json:"generatedAt"`
	Windows    []githubRelease `json:"windows"`
}

func (u *Updater) readReleases(ctx context.Context, endpoint, accept string, result any) error {
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, endpoint, nil)
	if err != nil {
		return err
	}
	req.Header.Set("Accept", accept)
	req.Header.Set("User-Agent", "SVOI/"+appVersion)
	resp, err := u.client.Do(req)
	if err != nil {
		return err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return fmt.Errorf("HTTP %d", resp.StatusCode)
	}
	limit := int64(2 << 20)
	if endpoint == siteFeed {
		limit = 128 << 10
	}
	body, err := io.ReadAll(io.LimitReader(resp.Body, limit+1))
	if err != nil {
		return err
	}
	if int64(len(body)) > limit {
		return fmt.Errorf("слишком большой ответ")
	}
	return json.Unmarshal(body, result)
}

func (f releaseFeed) usable() bool {
	age := time.Since(f.Generated)
	if f.Schema != 1 || f.Repository != releaseRepository || age > 2*time.Hour || age < -10*time.Minute || len(f.Windows) == 0 {
		return false
	}
	for _, r := range f.Windows {
		if r.Draft || !strings.HasPrefix(r.Tag, "v") || !versionRE.MatchString(r.Tag) {
			return false
		}
		version := r.Tag[1:]
		setup := releaseAssetPrefix + "-" + version + "-windows-x64-setup.exe"
		found := false
		for _, a := range r.Assets {
			if a.Name == setup && a.URL == "https://github.com/"+releaseRepository+"/releases/download/"+r.Tag+"/"+setup && validUpdateAsset(a) && !found {
				found = true
				continue
			}
			if !validUpdateManifestAsset(a, version, r.Tag) {
				return false
			}
		}
		if !found {
			return false
		}
	}
	return true
}

func (u *Updater) publishedReleases(ctx context.Context) ([]githubRelease, error) {
	if releaseRepository == "1atex/svoi" && releaseAssetPrefix == "SVOI" {
		short, cancel := context.WithTimeout(ctx, 5*time.Second)
		var feed releaseFeed
		err := u.readReleases(short, siteFeed, "application/json", &feed)
		cancel()
		if err == nil && feed.usable() {
			return feed.Windows, nil
		}
	}
	var releases []githubRelease
	err := u.readReleases(ctx, "https://api.github.com/repos/"+releaseRepository+"/releases?per_page=30", "application/vnd.github+json", &releases)
	if err != nil {
		return nil, fmt.Errorf("Не удалось проверить обновления. Повторите позже (%w)", err)
	}
	if len(releases) == 0 {
		return nil, fmt.Errorf("Нет данных о выпусках SVOI")
	}
	return releases, nil
}
