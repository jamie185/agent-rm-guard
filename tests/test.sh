#!/usr/bin/env bash
# Self-test. Safe by design: protected paths are only ever checked with /bin/echo standing in for the real tool,
# or through the rule function. Real deletes only target a decoy that does not exist or a fresh temp folder.
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
pass=0; fail=0
ok()  { echo "PASS $1"; pass=$((pass+1)); }
bad() { echo "FAIL $1"; fail=$((fail+1)); }

T=$(mktemp -d); trap '/bin/rm -rf -- "$T"' EXIT
for t in rm chmod chown; do ln -s "$ROOT/bin/path-guard" "$T/$t"; done
RM=$T/rm; CHMOD=$T/chmod; CHOWN=$T/chown

refused_sh() { out=$(PATH_GUARD_REAL=/bin/echo "$@" 2>&1); [[ "$out" == *"path-guard refused"* ]] && ok "refused: $*" || bad "NOT refused: $* -> $out"; }
allowed_sh() { out=$(PATH_GUARD_REAL=/bin/echo "$@" 2>&1); [[ "$out" != *"refused"* ]] && ok "allowed: $*" || bad "wrongly refused: $* -> $out"; }

refused_sh $RM -rf /
refused_sh $RM -rf /opt /srv
refused_sh $RM -r -- /home
refused_sh $RM --recursive "$HOME"
refused_sh $RM -rf "$HOME/.ssh"
refused_sh $RM -rf /usr/bin
refused_sh $RM -rf /usr/local
refused_sh $RM -rf /opt/../opt
E=""; refused_sh $RM -rf "$E"/
RM_GUARD_PROTECT=/srv/data refused_sh $RM -rf /srv/data
RM_GUARD_PROTECT=/srv/data/live refused_sh $RM -rf /srv/data
allowed_sh $RM -rf /tmp/abc
allowed_sh $RM -rf /var/tmp/abc
allowed_sh $RM -rf "$HOME/project/build"
allowed_sh $RM /opt/file.txt
refused_sh $CHMOD 600 /bin /boot /etc
refused_sh $CHMOD -R 755 "$HOME"
refused_sh $CHOWN -R nobody "$HOME/.ssh"
allowed_sh $CHMOD 644 /opt/app/x.txt
allowed_sh $CHMOD -R u+rw "$HOME/project"
RM_GUARD_ALLOW=/usr/local allowed_sh $RM -rf /usr/local

# the real tool still runs end to end
D=$(mktemp -d); mkdir -p "$D/a/b"; touch "$D/a/b/f"
"$RM" -rf "$D" && [ ! -e "$D" ] && ok "real rm -rf of a temp folder" || bad "real rm -rf of a temp folder"
"$RM" -rf /rm-guard-decoy 2>/dev/null; [ $? -ne 0 ] && ok "real rm -rf of a top-level decoy refused" || bad "top-level decoy not refused"

out=$(PYTHONPATH="$ROOT" python3 - <<'EOF' 2>&1
import os, shutil, tempfile
import rm_guard as g
assert shutil.rmtree is g.rmtree, "rmtree not wrapped"
home = os.path.expanduser("~")
for p in ["/", "/opt", "/home", "/usr/bin", home, home + "/.ssh", "/opt/..", "/usr/local"]:
    assert g.refused(p), p
for p in ["/tmp/x", "/var/tmp/x", home + "/project/build", "/opt/app/cache"]:
    assert g.refused(p) is None, p
os.environ["RM_GUARD_PROTECT"] = "/srv/data/live"
assert g.refused("/srv/data") and g.refused("/srv/data/live") and g.refused("/srv/data/other") is None
try:
    shutil.rmtree("/rm-guard-decoy"); raise SystemExit("decoy not refused")
except PermissionError:
    pass
with tempfile.TemporaryDirectory() as d:
    os.makedirs(d + "/a/b")
assert not os.path.exists(d)
print("python-ok")
EOF
)
[[ "$out" == *python-ok* ]] && ok "python guard" || bad "python guard: $out"

if command -v node >/dev/null; then
  out=$(node --require="$ROOT/rm-guard.cjs" -e '
const fs=require("fs"), os=require("os"), path=require("path");
const r=fs.__rmGuardRefused; if(!r) throw new Error("guard not loaded");
for (const p of ["/","/opt","/home","/usr/bin",os.homedir(),os.homedir()+"/.ssh"]) if(!r(p)) throw new Error("not refused "+p);
for (const p of ["/tmp/x","/var/tmp/x",os.homedir()+"/project/build"]) if(r(p)) throw new Error("wrongly refused "+p);
try { fs.rmSync("/rm-guard-decoy",{recursive:true,force:true}); throw new Error("decoy not refused"); } catch(e){ if(e.code!=="EPERM") throw e; }
const d=fs.mkdtempSync(path.join(os.tmpdir(),"g-")); fs.mkdirSync(d+"/a/b",{recursive:true}); fs.rmSync(d,{recursive:true});
if (fs.existsSync(d)) throw new Error("temp not removed");
console.log("node-ok");' 2>&1)
  [[ "$out" == *node-ok* ]] && ok "node guard (cjs)" || bad "node guard (cjs): $out"
  out=$(node --require="$ROOT/rm-guard.cjs" --input-type=module -e '
import { rmSync } from "node:fs";
try { rmSync("/rm-guard-decoy",{recursive:true,force:true}); console.log("ESM NOT GUARDED"); } catch(e){ console.log(e.code==="EPERM"?"esm-ok":"other "+e.message); }' 2>&1)
  [[ "$out" == *esm-ok* ]] && ok "node guard (esm named import)" || bad "node guard (esm): $out"
fi

echo "passed=$pass failed=$fail"
[ $fail -eq 0 ]
