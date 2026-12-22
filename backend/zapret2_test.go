package main

import (
	"context"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestZapret2Strategy(t *testing.T) {
	files := zapretFixtureFiles()
	delete(files, "bin/winws.exe")
	for _, file := range []string{"bin/winws2.exe", "bin/cygwin1.dll", "lua/blobs.lua", "lua/zapret-antidpi.lua", "lua/zapret-lib.lua", "lua/wssize-compensate.lua", "lua/wssize-retry.lua"} {
		files[file] = "fixture"
	}
	files["general.bat"] = "start \"test\" \"%BIN%winws2.exe\" --wf-tcp-out=443,%GameFilterTCP% %YoutubeWSOptions% ^\r\n\r\n--lua-init=@\"%LUA%blobs.lua\" ^\r\n\r\n%YoutubeWSProfile% ^\r\n--name=\"Domain TLS\" --new"
	root, err := extractZapretZIP(context.Background(), writeZapretZIP(t, files), filepath.Join(t.TempDir(), "with spaces"))
	if err != nil {
		t.Fatal(err)
	}
	args, err := parseZapretStrategy(root, "general.bat")
	if err != nil || args[0] != "--wf-tcp-out=443,12" || args[len(args)-2] != "--name=Domain TLS" || !strings.Contains(strings.Join(args, " "), "GooglevideoWS") {
		t.Fatal(err, args)
	}
	for _, bad := range []string{"--lua-init=@../test.lua", "--lua-init=other()", "& cmd.exe", "%Unknown%"} {
		os.WriteFile(filepath.Join(root, "general.bat"), []byte(files["general.bat"]+" "+bad), 0600)
		if _, err := parseZapretStrategy(root, "general.bat"); err == nil {
			t.Fatal(bad)
		}
	}
}
func TestZapret2Archive(t *testing.T) {
	file := os.Getenv("SVOI_TEST_ZAPRET2_ZIP")
	if file == "" {
		t.Skip("no Flowseal archive")
	}
	root, err := extractZapretZIP(context.Background(), file, t.TempDir())
	if err != nil {
		t.Fatal(err)
	}
	strategies := zapretStrategies(root)
	for _, name := range strategies {
		args, err := parseZapretStrategy(root, name)
		if err != nil || len(args) < 20 || !strings.Contains(strings.Join(args, " "), "--lua-desync=") {
			t.Fatal(name, err)
		}
	}
	t.Log("Flowseal strategies", len(strategies))
}
