#!/usr/bin/env bash
set -uo pipefail
BASE="http://160.236.59.84:5000"

echo "=== config plain ==="
curl -sS -m 20 "$BASE/config?device=TEST123&t=1700000000" | head -c 3000; echo

echo "=== config with auth headers ==="
curl -sS -m 20 -H "X-Auth-Key: FREEFIRE" -H "X-HWID: TEST123" -H "X-Session-Token: abc" -H "X-TS: 1700000000" -H "X-Sig: deadbeef" "$BASE/config?device=TEST123&t=1700000000" | head -c 3000; echo

echo "=== notifications / slot probes ==="
curl -sS -m 20 "$BASE/notifications" | head -c 2000; echo
curl -sS -m 15 -o /tmp/sf -w 'slot-file 1/1 -> %{http_code} %{size_download} %{content_type}\n' "$BASE/slot-file/1/1" || true
head -c 200 /tmp/sf 2>/dev/null; echo
curl -sS -m 15 -o /tmp/sc -w 'slot-cover 3/1 -> %{http_code} %{size_download} %{content_type}\n' "$BASE/slot-cover/3/1" || true
echo "config now:"
curl -sS -m 20 "$BASE/config?device=TEST123&t=$(date +%s)" | head -c 1200; echo

echo "=== config with X-Bin-Hash/UA ==="
curl -sS -m 20 -A "ZENInjectorApp/3.0" -H "X-Bin-Hash: " -H "X-Auth-Key: FREEFIRE" "$BASE/config?device=TEST123&t=$(date +%s)" | head -c 1500; echo

echo "=== slot-file header tests ==="
for u in "slot-file/1/1" "slot-file/1/2" "slot-file/2/1" "slot-cover/1/1" "slot-cover/3/1" "auto-replace/1/1?game=ffth" "restore/1"; do
  echo "-- $u plain:"
  curl -sS -m 15 -w '\n[%{http_code} %{size_download}]\n' "$BASE/$u" | head -c 300; echo
  echo "-- $u signed-headers:"
  curl -sS -m 15 -H "X-Auth-Key: FREEFIRE" -H "X-HWID: TEST123" -H "X-Session-Token: abc" -H "X-TS: $(date +%s)" -H "X-Sig: deadbeef" -w '\n[%{http_code} %{size_download}]\n' "$BASE/$u" | head -c 300; echo
  echo "-- $u bin-hash:"
  curl -sS -m 15 -H "X-Bin-Hash: abc" -A "ZENInjectorApp/3.0" -w '\n[%{http_code} %{size_download}]\n' "$BASE/$u" | head -c 300; echo
done

echo "=== paths ==="
for p in config slots aims options api/config api/slots api/options api/version api/usage/ping version health media; do
  code=$(curl -sS -m 10 -o /tmp/r -w '%{http_code}' "$BASE/$p" || true)
  echo "== /$p -> $code"
  head -c 400 /tmp/r 2>/dev/null; echo
done

echo "=== binary strings (endpoints/formats) ==="
python3 - <<'PY'
import re, zipfile
z = zipfile.ZipFile("ipa/Zen-v1.2.ipa")
data = z.read("Payload/ZENInjector.app/ZENInjector")
seen = set()
for m in re.findall(rb'[ -~]{4,}', data):
    s = m.decode('latin1')
    if s in seen:
        continue
    low = s.lower()
    if ('%@' in s and '/' in s) or '/api' in low or 'http' in low or 'endpoint' in low or 'slots' in low or 'option' in low and ('%' in s or 'name' in low):
        seen.add(s)
        print(s[:300])
PY
