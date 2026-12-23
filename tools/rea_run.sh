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
ls -la "$APP" | head -100
file "$EXE"

REA="$REA_CMD"
echo "== version =="
$REA --version || true
echo "== help =="
$REA --help || true

echo "== inspect-artifact =="
$REA inspect-artifact ipa/Zen-v1.2.ipa --detail summary --json > rea_inspect.json || true
head -c 20000 rea_inspect.json; echo

echo "== setup hopper =="
$REA setup --yes --install-hopper --client claude_code || true

echo "== doctor =="
$REA doctor --provider hopper --json > rea_doctor.json || true
head -c 20000 rea_doctor.json; echo

echo "== analyze =="
$REA analyze "$EXE" --provider hopper --detail summary --json > rea_analyze.json || true
python3 - <<'PY'
import json
try:
    d = json.load(open('rea_analyze.json'))
except Exception as e:
    print("NO JSON:", e)
    print(open('rea_analyze.json').read()[:30000])
    raise SystemExit
print("TOP KEYS:", list(d.keys())[:60])
print(json.dumps(d, indent=1)[:40000])
PY

echo "== search 'licen' =="
$REA search "$EXE" "licen" --provider hopper --json > rea_search_licen.json 2>rea_search_licen.err || true
head -c 20000 rea_search_licen.json || true
head -c 4000 rea_search_licen.err || true

echo "== search 'key' =="
$REA search "$EXE" "key" --provider hopper --json > rea_search_key.json 2>rea_search_key.err || true
head -c 20000 rea_search_key.json || true
head -c 4000 rea_search_key.err || true
