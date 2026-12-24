#!/usr/bin/env bash
set -uo pipefail

echo "=== IPA listing ==="
python3 - <<'PY'
import zipfile
z = zipfile.ZipFile("ipa/Zen-v1.2.ipa")
for i in z.infolist():
    print(f"{i.file_size:9d} {i.filename}")
PY

echo "=== text resources ==="
python3 - <<'PY'
import zipfile, re
z = zipfile.ZipFile("ipa/Zen-v1.2.ipa")
for i in z.infolist():
    if i.file_size == 0 or i.file_size > 600000:
        continue
    low = i.filename.lower()
    if low.endswith((".png", ".jpg", ".jpeg", ".mp3", ".wav", ".car", ".nib", ".tbd", ".a")):
        continue
    d = z.read(i.filename)
    if b"\x00" in d[:200]:
        continue
    print("----", i.filename, len(d))
    print(d[:3000].decode("utf-8", "replace"))
PY

echo "=== aim-ish strings in every file ==="
python3 - <<'PY'
import zipfile, re
z = zipfile.ZipFile("ipa/Zen-v1.2.ipa")
kw = re.compile(rb"(?i)(aim|slot|contentcache|ffth|ffmax|subpath|directpath|selectaim|v2|pack|cheat|mod|json)")
for i in z.infolist():
    if i.file_size == 0 or i.file_size > 4000000:
        continue
    d = z.read(i.filename)
    hits = []
    seen = set()
    for m in re.findall(rb"[ -~]{4,}", d):
        s = m.decode("latin1")
        if kw.search(m) and s not in seen:
            seen.add(s)
            hits.append(s)
    print(f"=== {i.filename} hits={len(hits)}")
    for h in hits[:250]:
        print("  ", h[:240])
PY
