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

echo "=== inspect const string ==="
python3 - <<'PY'
import zipfile, struct
z = zipfile.ZipFile("ipa/Zen-v1.2.ipa")
d = z.read("Payload/ZENInjector.app/ZENInjector")
base = 0x100000000
def dump(addr, n=64):
    off = addr - base
    b = d[off:off+n]
    print(hex(addr), b.hex())
    for i in range(0, n, 8):
        if i + 8 <= len(b):
            print("  +%02x: %#x" % (i, struct.unpack_from('<Q', b, i)[0]))
dump(0x1000a62f0, 0x40)
print("data@ded7:", d[0x8ded7:0x8ded7+40])
# zero-run search in pages around 0x1000a0000..0x1000b0000
for page in range(0xa0000, 0xb0000, 0x1000):
    seg = d[page:page+0x1000]
    if len(seg) < 0x1000: continue
    # find longest zero run
    best = (0, 0); cur = 0; start = 0
    for i, byte in enumerate(seg):
        if byte == 0:
            if cur == 0: start = i
            cur += 1
            if cur > best[0]: best = (cur, start)
        else:
            cur = 0
    if best[0] >= 64:
        print("zero run page off 0x%x: len %d at page+0x%x -> addr 0x%x" % (page, best[0], best[1], base + page + best[1]))
PY

echo "=== cfstring struct context ==="
python3 - <<'PY'
import zipfile, struct, re
z = zipfile.ZipFile("ipa/Zen-v1.2.ipa")
d = z.read("Payload/ZENInjector.app/ZENInjector")
base = 0x100000000
def q(addr):
    return struct.unpack_from('<Q', d, addr - base)[0]
for a in range(0x1000a62d0, 0x1000a6340, 8):
    print(hex(a), hex(q(a)))
print("str@0x10008de70:", d[0x10008de70-base:0x10008de70-base+64].split(b'\0')[0])
# symbol table: names with CFString or ConstantString
ncmds = struct.unpack_from('<I', d, 16)[0]
off = 32
sym = None
for i in range(ncmds):
    cmd, size = struct.unpack_from('<II', d, off)
    if cmd == 0x2:
        sym = struct.unpack_from('<IIII', d, off + 8)
    off += size
symoff, nsyms, stroff, strsize = sym
for i in range(nsyms):
    n_strx, n_type, n_sect, n_desc, n_value = struct.unpack_from('<IBBHQ', d, symoff + i * 16)
    end = d.find(b'\0', stroff + n_strx)
    name = d[stroff + n_strx:end].decode('utf-8', 'replace')
    if 'ConstantString' in name or 'CFString' in name or 'cfstring' in name.lower():
        print("SYM", hex(n_value), name)
PY

echo "=== raw query test ==="
curl -sS -m 20 -o /dev/null -w 'raw with query: %{http_code}\n' "https://raw.githubusercontent.com/axelmunoz106-prog/zen-external-crack/main/README.md?device=TEST&t=123"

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
