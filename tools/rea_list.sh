#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

rm -rf work && mkdir -p work
unzip -q ipa/Zen-v1.2.ipa -d work
APP=$(ls -d work/Payload/*.app | head -1)
EXE_NAME=$(python3 -c "import plistlib;print(plistlib.load(open('$APP/Info.plist','rb'))['CFBundleExecutable'])")
EXE="$APP/$EXE_NAME"

REA="$REA_CMD"
echo "== commands =="
$REA --help 2>&1 | grep -iE 'procedure|function|xref|decompile|search|list' | head -60 || true

echo "== install ghidra =="
GHIDRA_URL=$(curl -sL https://api.github.com/repos/NationalSecurityAgency/ghidra/releases/latest | grep -oE '"browser_download_url": *"[^"]+"' | grep -iE 'ghidra_[^/]*_PUBLIC_[^/]*\.zip' | head -1 | sed 's/.*"\(http[^"]*\)"/\1/')
curl -sL -o /tmp/ghidra.zip "$GHIDRA_URL"
unzip -q /tmp/ghidra.zip -d "$HOME/ghidra"
ANALYZE_HEADLESS=$(find "$HOME/ghidra" -name analyzeHeadless | head -1)
GHIDRA_INSTALL_DIR=$(dirname "$(dirname "$ANALYZE_HEADLESS")")
export GHIDRA_INSTALL_DIR

echo "== analyze =="
$REA analyze "$EXE" --provider ghidra --json > rea_analyze.json 2> rea_analyze.err || true
head -c 1000 rea_analyze.err || true

echo "== list-procedures =="
$REA list-procedures "$EXE" --provider ghidra --json > p.json 2> p.err || true
head -c 1000 p.err || true
python3 - <<'PY'
import json
try:
    d = json.load(open('p.json'))
except Exception as e:
    print("NO JSON:", e, open('p.json').read()[:1000])
    raise SystemExit
nr = d.get('normalized_result', d)
if isinstance(d, dict) and 'code' in d and 'normalized_result' not in d:
    print("ERR", d.get('code'), str(d.get('message'))[:300])
    print(json.dumps(d.get('details'))[:1000])
    raise SystemExit
print("type", type(nr).__name__)
if isinstance(nr, list):
    print("count", len(nr))
    print("sample", json.dumps(nr[:3])[:1000])
    names = []
    for it in nr:
        s = json.dumps(it)
        if any(k in s for k in ["ZEN", "zen", "verify", "Verify", "activate", "Activate", "license", "License"]):
            names.append(s[:400])
    print("MATCHES", len(names))
    for n in names[:120]:
        print("  ", n)
else:
    print(json.dumps(nr)[:3000])
PY
