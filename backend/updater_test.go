package main

import (
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

func TestUpdateVersionOrder(t *testing.T) {
	for _, pair := range [][2]string{{"9.1.0-prebeta.1", "0.4.0-prebeta.1"}, {"0.4.0-beta.1", "0.4.0-prebeta.9"}, {"0.4.0-rc.1", "0.4.0-beta.9"}, {"v0.4.0", "0.4.0-rc.9"}, {"0.5.0-prebeta.1", "0.4.0"}, {"0.6.0-beta.1", "0.5.0-beta.15"}, {"0.6.0-beta.1", "0.5.0-beta.99"}} {
		if !newerVersion(pair[0], pair[1]) || newerVersion(pair[1], pair[0]) || newerVersion(pair[0], pair[0]) {
			t.Fatal(pair)
		}
	}
	for _, bad := range []string{"garbage", "0.4.0/evil", "0.4.0-prebeta", "999999999999999999999999999.0.0"} {
		if newerVersion(bad, appVersion) {
			t.Fatal(bad)
		}
	}
}
func updateFixture(body string) releaseAsset {
	sum := sha256.Sum256([]byte(body))
	name := "SVOI-9.1.0-prebeta.1-windows-x64-setup.exe"
	return releaseAsset{Name: name, URL: "https://github.com/" + releaseRepository + "/releases/download/v9.1.0-prebeta.1/" + name, Digest: "sha256:" + hex.EncodeToString(sum[:]), Size: int64(len(body))}
}
func TestUpdateAssetTrust(t *testing.T) {
	good := updateFixture("installer")
	if !validUpdateAsset(good) {
		t.Fatal("valid asset rejected")
	}
	for _, url := range []string{"http://github.com/" + releaseRepository + "/releases/download/v1/a", "https://github.com/other/repo/releases/download/v1/a", "https://github.com.evil.test/" + releaseRepository + "/releases/download/v1/a", "https://evil@github.com/" + releaseRepository + "/releases/download/v1/a"} {
		bad := good
		bad.URL = url
		if validUpdateAsset(bad) {
			t.Fatal(url)
		}
	}
	for _, name := range []string{"../setup.exe", `C:\setup.exe`, "setup.exe"} {
		bad := good
		bad.Name = name
		if validUpdateAsset(bad) {
			t.Fatal(name)
		}
	}
	bad := good
	bad.Digest = "sha256:abc"
	if validUpdateAsset(bad) {
		t.Fatal("invalid hash accepted")
	}
}

func TestFlutterUpdateChannelRejectsWebViewInstaller(t *testing.T) {
	previous := releaseAssetPrefix
	releaseAssetPrefix = "SVOI-Flutter"
	t.Cleanup(func() { releaseAssetPrefix = previous })
	asset := updateFixture("flutter installer")
	if validUpdateAsset(asset) {
		t.Fatal("Flutter accepted a WebView installer")
	}
	asset.Name = strings.Replace(asset.Name, "SVOI-", "SVOI-Flutter-", 1)
	asset.URL = strings.Replace(asset.URL, "/SVOI-", "/SVOI-Flutter-", 1)
	if !validUpdateAsset(asset) {
		t.Fatal("Flutter installer was rejected")
	}
}
func TestUpdateDownloadIntegrityAndCache(t *testing.T) {
	for _, body := range []string{"installer", "corrupted", "installer-extra"} {
		t.Run(body, func(t *testing.T) {
			u := newUpdater(newTestApp(t))
			u.asset = updateFixture("installer")
			calls := 0
			u.client = &http.Client{Transport: transportFunc(func(r *http.Request) (*http.Response, error) { calls++; return fakeResponse(200, body), nil })}
			err := u.download()
			if body != "installer" {
				if err == nil || u.path != "" {
					t.Fatal("corrupt update accepted")
				}
				files, _ := os.ReadDir(u.dir)
				if len(files) != 0 {
					t.Fatal("temporary file left behind")
				}
				return
			}
			if err != nil {
				t.Fatal(err)
			}
			b, err := os.ReadFile(u.path)
			if err != nil || string(b) != body || u.Status().State != "ready" {
				t.Fatal("update not staged")
			}
			if err = u.download(); err != nil || calls != 1 {
				t.Fatal("cached update downloaded again", err, calls)
			}
			os.WriteFile(u.path, []byte("bad"), 0600)
			if err = u.download(); err != nil || calls != 2 {
				t.Fatal("corrupt cache not replaced", err, calls)
			}
		})
	}
}
func TestUpdateCheckSelectsNewestUsableRelease(t *testing.T) {
	a := newTestApp(t)
	a.settings.AutoDownload = false
	u := newUpdater(a)
	releases := []githubRelease{{Tag: "v9.1.0-prebeta.1", Assets: []releaseAsset{updateFixture("installer")}}, {Tag: "v9.0.0", Draft: true, Assets: []releaseAsset{updateFixture("installer")}}, {Tag: "v0.1.0", Assets: []releaseAsset{updateFixture("installer")}}}
	data, _ := json.Marshal(releaseFeed{1, releaseRepository, time.Now(), releases[:1]})
	u.client = &http.Client{Transport: transportFunc(func(r *http.Request) (*http.Response, error) {
		if r.URL.String() != siteFeed || r.Header.Get("x-hwid") != "" || r.Header.Get("Authorization") != "" {
			t.Fatal("unexpected request")
		}
		return fakeResponse(200, string(data)), nil
	})}
	if err := u.check(); err != nil {
		t.Fatal(err)
	}
	if s := u.Status(); s.State != "available" || s.Version != "9.1.0-prebeta.1" {
		t.Fatal(s)
	}
	if files, _ := filepath.Glob(filepath.Join(u.dir, "*")); len(files) != 0 {
		t.Fatal("download preference ignored")
	}
	for _, host := range []string{"https://evil.test/file", "http://github.com/file"} {
		r, _ := http.NewRequest("GET", host, nil)
		if newUpdater(a).client.CheckRedirect(r, nil) == nil {
			t.Fatal(host)
		}
	}
	if !strings.Contains(u.Status().Repository, "svoi") {
		t.Fatal("wrong repo")
	}
}

func TestSiteFeedFallback(t *testing.T) {
	asset := updateFixture("installer")
	good := releaseFeed{1, releaseRepository, time.Now(), []githubRelease{{Tag: "v9.1.0-prebeta.1", Assets: []releaseAsset{asset}}}}
	encoded, _ := json.Marshal(good)
	github, _ := json.Marshal(good.Windows)
	for _, bad := range []string{"{", "null", string(encoded) + "x", strings.Repeat(" ", 128<<10) + string(encoded), strings.Replace(string(encoded), "github.com", "other.example", 1), strings.Replace(string(encoded), "1atex/svoi", "another/repo", 1), strings.Replace(string(encoded), good.Generated.Format(time.RFC3339Nano), time.Now().Add(-3*time.Hour).Format(time.RFC3339), 1)} {
		a := newTestApp(t)
		a.settings.AutoDownload = false
		u := newUpdater(a)
		calls := 0
		u.client.Transport = transportFunc(func(r *http.Request) (*http.Response, error) {
			calls++
			if calls == 1 && r.URL.String() == siteFeed {
				return fakeResponse(200, bad), nil
			}
			if calls == 2 && r.URL.Host == "api.github.com" {
				return fakeResponse(200, string(github)), nil
			}
			t.Fatalf("unexpected network call %s", r.URL)
			return nil, nil
		})
		if err := u.check(); err != nil || calls != 2 || u.Status().Version != "9.1.0-prebeta.1" {
			t.Fatal(err, calls, u.Status())
		}
	}
}
