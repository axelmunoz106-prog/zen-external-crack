#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

echo "== node =="; node -v

rm -rf work && mkdir -p work
unzip -q ipa/Zen-v1.2.ipa -d work
APP=$(ls -d work/Payload/*.app | head -1)
EXE_NAME=$(python3 -c "import plistlib;print(plistlib.load(open('$APP/Info.plist','rb'))['CFBundleExecutable'])")
EXE="$APP/$EXE_NAME"
echo "APP=$APP EXE=$EXE"
file "$EXE"

python3 tools/config_scan.py | head -400

REA="$REA_CMD"
echo "== install ghidra =="
GHIDRA_URL=$(curl -sL https://api.github.com/repos/NationalSecurityAgency/ghidra/releases/latest | grep -oE '"browser_download_url": *"[^"]+"' | grep -iE 'ghidra_[^/]*_PUBLIC_[^/]*\.zip' | head -1 | sed 's/.*"\(http[^"]*\)"/\1/')
echo "GHIDRA_URL=$GHIDRA_URL"
curl -sL -o /tmp/ghidra.zip "$GHIDRA_URL"
unzip -q /tmp/ghidra.zip -d "$HOME/ghidra"
ANALYZE_HEADLESS=$(find "$HOME/ghidra" -name analyzeHeadless | head -1)
GHIDRA_INSTALL_DIR=$(dirname "$(dirname "$ANALYZE_HEADLESS")")
export GHIDRA_INSTALL_DIR
echo "GHIDRA_INSTALL_DIR=$GHIDRA_INSTALL_DIR"

echo "== analyze =="
SNAP="$PWD/rea_snapshot.json"
$REA analyze "$EXE" --provider ghidra --snapshot "$SNAP" --json > rea_analyze.json 2> rea_analyze.err || true
head -c 1500 rea_analyze.err || true

echo "== decompile help =="
$REA decompile --help 2>&1 | head -60 || true

for sym in '-[ZENAuthVC activate]' '-[ZENInjectorVC verifySavedKeyDuringLoading:]' '-[ZENInjectorVC showAuth]' '-[ZENInjectorVC showMain]' '-[ZENInjectorVC showFilesGate]' '-[ZENInjectorVC showBlockingGateWithTitle:message:canRetry:]' '-[ZENMainVC copyLicenseKeyTap:]'; do
  echo "== decompile $sym =="
  $REA decompile "$EXE" --procedure="$sym" --provider ghidra --snapshot "$SNAP" --json > d.json 2> d.err || true
  head -c 800 d.err || true
  python3 - <<'PY'
import json
try:
    d = json.load(open('d.json'))
except Exception as e:
    print("NO JSON:", e, open('d.json').read()[:1000])
    raise SystemExit
if 'code' in d and 'normalized_result' not in d:
    print("ERR", d.get('code'), str(d.get('message'))[:300])
    print(json.dumps(d.get('details'))[:1200])
    raise SystemExit
def walk(o, path=""):
    if isinstance(o, dict):
        for k, v in o.items():
            walk(v, path + "." + k)
    elif isinstance(o, list):
        for i, v in enumerate(o):
            walk(v, path + f"[{i}]")
    elif isinstance(o, str) and len(o) > 300:
        print("FIELD", path, len(o))
        print(o[:16000])
walk(d.get('normalized_result', d))
PY
done

echo "== search verify?key =="
$REA search "$EXE" "verify?key" --provider ghidra --snapshot "$SNAP" --json > s.json 2> s.err || true
head -c 800 s.err || true
python3 - <<'PY'
import json
try:
    d = json.load(open('s.json'))
except Exception as e:
    print("NO JSON:", e, open('s.json').read()[:1000])
    raise SystemExit
nr = d.get('normalized_result')
print("type", type(nr).__name__)
print(json.dumps(nr)[:4000])
PY
