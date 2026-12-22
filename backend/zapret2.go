package main

import (
	"os"
	"path/filepath"
	"strings"
)

func zapretBinary(folder string) string {
	if info, err := os.Stat(filepath.Join(folder, "bin", "winws2.exe")); err == nil && info.Mode().IsRegular() {
		return "winws2.exe"
	}
	return "winws.exe"
}

func validZapretLua(folder, arg string) bool {
	if arg == "zero256=string.rep(string.char(0),256)" {
		return true
	}
	if !strings.HasPrefix(arg, "@") {
		return false
	}
	file := arg[1:]
	switch filepath.Base(file) {
	case "blobs.lua", "zapret-lib.lua", "zapret-antidpi.lua", "quic-upgrade.lua", "wssize-compensate.lua", "wssize-retry.lua":
	default:
		return false
	}
	if filepath.Join(folder, "lua", filepath.Base(file)) != file {
		return false
	}
	stat, err := os.Lstat(file)
	return err == nil && stat.Mode().IsRegular() && stat.Size() > 0
}

func zapretOptions(folder, name string) map[string]string {
	opts := map[string]string{}
	b, err := os.ReadFile(filepath.Join(folder, "utils", name+".enabled"))
	if err != nil || len(b) > 4096 {
		return opts
	}
	for _, line := range strings.Split(strings.ToLower(string(b)), "\n") {
		key, value, hasValue := strings.Cut(strings.TrimSpace(line), "=")
		if !hasValue && (key == "tcp" || key == "udp" || key == "all") {
			opts["mode"] = key
			continue
		}
		opts[key] = value
	}
	return opts
}

func zapret2Variables(folder string, vars map[string]string) error {
	lua := filepath.Join(folder, "lua") + string(os.PathSeparator)
	vars["%LUA%"] = lua
	game := zapretOptions(folder, "game_filter")
	for _, proto := range []string{"tcp", "udp"} {
		ports := "12"
		if game["mode"] == "all" || game["mode"] == proto {
			ports = "1024-65535"
			if raw := game[proto]; raw != "" {
				valid, _, _, err := hysteriaPorts(strings.ReplaceAll(raw, " ", ""))
				if err != nil {
					return fail(400, "Некорректный диапазон портов Game Filter")
				}
				ports = valid
			}
		}
		vars["%GameFilter"+strings.ToUpper(proto)+"%"] = ports
	}
	vars["%YoutubeWSOptions%"] = ""
	vars["%YoutubeWSProfile%"] = ""
	mode := zapretOptions(folder, "youtube_ws")["mode"]
	if mode == "disabled" {
		return nil
	}
	opts := "--wf-tcp-empty=1 --ipcache-hostname=1 --lua-init=@\"" + lua + "wssize-compensate.lua\" --lua-init=@\"" + lua + "wssize-retry.lua\""
	action := "--lua-desync=multidisorder:pos=1,midsld-1:ip_id=zero"
	switch mode {
	case "", "ws-disorder":
	case "ws-disorder2":
		action = "--lua-desync=multidisorder:pos=1,sld+2,midsld+2,endhost-3:ip_id=zero"
	case "ws-fake":
		action = "--lua-desync=fake:blob=gz:tcp_seq=-10000:tcp_ack=-66000:ip_id=zero:repeats=5 --lua-desync=multidisorder:pos=1,midsld:ip_id=zero"
		opts += " --blob=gz:0x00000000"
	default:
		return fail(400, "Неизвестный режим YouTube WS")
	}
	vars["%YoutubeWSOptions%"] = opts
	vars["%YoutubeWSProfile%"] = "--name=GooglevideoWS --filter-tcp=443 --hostlist-domains=googlevideo.com --payload=all --in-range=-s1 --lua-desync=wssize_first_retry --lua-desync=wssize_compensate --in-range=x --lua-desync=wssize:wsize=1:scale=1 --payload=tls_client_hello " + action + " --new"
	return nil
}
