#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

echo "== node =="
node -v
npm -v

echo "== unzip =="
rm -rf work && mkdir -p work
unzip -q ipa/Zen-v1.2.ipa -d work
APP=$(ls -d work/Payload/*.app | head -1)
echo "APP=$APP"
EXE_NAME=$(python3 -c "import plistlib;print(plistlib.load(open('$APP/Info.plist','rb'))['CFBundleExecutable'])")
echo "EXE_NAME=$EXE_NAME"
EXE="$APP/$EXE_NAME"
find work -maxdepth 4 | head -200
file "$EXE"

echo "== plist =="
python3 - <<PY
import plistlib
d = plistlib.load(open("$APP/Info.plist","rb"))
for k in sorted(d):
    v = d[k]
    s = str(v)
    print(k, "=", s[:300])
PY

REA="$REA_CMD"
echo "== version =="
$REA --version || true

echo "== commands =="
$REA --help 2>&1 | grep -iE 'string|search|function|decompile|inspect|analy' | head -80 || true

echo "== inspect-artifact =="
$REA inspect-artifact ipa/Zen-v1.2.ipa --detail summary --json > rea_inspect.json || true
python3 - <<'PY'
import json
try:
    d = json.load(open('rea_inspect.json'))
except Exception as e:
    print("NO JSON inspect:", e)
    print(open('rea_inspect.json').read()[:5000])
    raise SystemExit
print("TOP:", list(d.keys()))
nr = d.get('normalized_result', d)
if isinstance(nr, dict):
    print("NR KEYS:", list(nr.keys()))
    for k in nr:
        v = nr[k]
        if isinstance(v, list):
            print("LIST", k, "len", len(v), str(v[:5])[:1500])
        elif isinstance(v, dict):
            print("DICT", k, "keys", list(v.keys())[:30])
        else:
            print("VAL", k, "=", str(v)[:500])
PY

echo "== install ghidra =="
GHIDRA_URL=$(curl -sL https://api.github.com/repos/NationalSecurityAgency/ghidra/releases/latest | grep -oE '"browser_download_url": *"[^"]+"' | grep -iE 'ghidra_[^/]*_PUBLIC_[^/]*\.zip' | head -1 | sed 's/.*"\(http[^"]*\)"/\1/')
echo "GHIDRA_URL=$GHIDRA_URL"
curl -sL -o /tmp/ghidra.zip "$GHIDRA_URL"
unzip -q /tmp/ghidra.zip -d "$HOME/ghidra"
ANALYZE_HEADLESS=$(find "$HOME/ghidra" -name analyzeHeadless | head -1)
GHIDRA_INSTALL_DIR=$(dirname "$(dirname "$ANALYZE_HEADLESS")")
export GHIDRA_INSTALL_DIR
echo "GHIDRA_INSTALL_DIR=$GHIDRA_INSTALL_DIR"
ls "$GHIDRA_INSTALL_DIR" | head -20
find "$GHIDRA_INSTALL_DIR" -name decompose -o -name decompile | head -20 || true

echo "== doctor ghidra =="
$REA doctor --provider ghidra --json > rea_doctor.json || true
head -c 12000 rea_doctor.json; echo

echo "== analyze help =="
$REA analyze --help 2>&1 | head -120 || true

echo "== analyze =="
$REA analyze "$EXE" --provider ghidra --json > rea_analyze.json 2> rea_analyze.err || true
echo "-- stderr --"; head -c 4000 rea_analyze.err || true; echo
python3 - <<'PY'
import json
try:
    d = json.load(open('rea_analyze.json'))
except Exception as e:
    print("NO JSON analyze:", e)
    print(open('rea_analyze.json').read()[:5000])
    raise SystemExit
print("TOP:", list(d.keys()))
print("CODE:", d.get('code'), "MSG:", str(d.get('message'))[:500])
nr = d.get('normalized_result', d)
if isinstance(nr, dict):
    print("NR KEYS:", list(nr.keys()))
    for k in nr:
        v = nr[k]
        if isinstance(v, list):
            print("LIST", k, "len", len(v), str(v[:3])[:2500])
        elif isinstance(v, dict):
            print("DICT", k, "keys", list(v.keys())[:30])
        else:
            print("VAL", k, "=", str(v)[:500])
PY

for term in licen key expir freefire udid http valid; do
  echo "== search '$term' =="
  $REA search "$EXE" "$term" --provider ghidra --json > "rea_search_$term.json" 2> "rea_search_$term.err" || true
  python3 - "$term" <<'PY'
import json, sys
term = sys.argv[1]
try:
    d = json.load(open(f'rea_search_{term}.json'))
except Exception as e:
    print("NO JSON:", e)
    print(open(f'rea_search_{term}.json').read()[:2000])
    print(open(f'rea_search_{term}.err').read()[:1000])
    raise SystemExit
nr = d.get('normalized_result', d)
print("top", list(d.keys()), "ok", d.get('ok'))
if isinstance(nr, dict):
    print("nr keys", list(nr.keys()))
    for k in nr:
        v = nr[k]
        if isinstance(v, list):
            print("LIST", k, "len", len(v))
            for it in v[:15]:
                print("   ", str(it)[:600])
        else:
            print("VAL", k, str(v)[:500])
PY
done
