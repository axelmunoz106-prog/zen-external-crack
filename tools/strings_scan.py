import zipfile, plistlib, glob, os, re

ZIP = "ipa/Zen-v1.2.ipa"
OUT = "work"
if not os.path.isdir(OUT):
    os.makedirs(OUT)
    with zipfile.ZipFile(ZIP) as z:
        z.extractall(OUT)

apps = glob.glob(f"{OUT}/Payload/*.app")
print("APPS:", apps)
app = apps[0]
info = plistlib.load(open(f"{app}/Info.plist", "rb"))
print("== PLIST ==")
for k, v in sorted(info.items()):
    print("  ", k, "=", str(v)[:400])

print("== FILES ==")
binaries = []
MAGICS = [b"\xcf\xfa\xed\xfe", b"\xce\xfa\xed\xfe", b"\xca\xfe\xba\xbe", b"\xbe\xba\xfe\xca"]
for root, dirs, files in os.walk(app):
    for f in files:
        p = os.path.join(root, f)
        size = os.path.getsize(p)
        rel = os.path.relpath(p, OUT)
        print("  ", rel, size)
        if size > 32:
            with open(p, "rb") as fh:
                head = fh.read(4)
            if head in MAGICS or f.endswith((".dylib", ".bundle")):
                binaries.append(p)

print("== BINARIES ==", len(binaries))
for b in binaries:
    print("  ", os.path.relpath(b, OUT))

kw = re.compile(rb'(?i)(licen|expir|trial|activat|freefire|apikey|api_key|api key|password|serial|token|udid|valid|verif|bypass|crack|premium|vip|http://|https://|/api|deviceid|device_id|paywall|purchase|storekit|subscri|sign_in|signin|redeem|promo|cheat|inject)')

url_re = re.compile(rb"https?://[A-Za-z0-9._~:/?#\[\]@!$&'()*+,;=%-]{4,}")

for b in binaries:
    data = open(b, "rb").read()
    rel = os.path.relpath(b, OUT)
    strs = re.findall(rb"[ -~]{4,}", data)
    hits = []
    seen = set()
    for s in strs:
        if kw.search(s):
            t = s.decode("latin1")
            if t not in seen:
                seen.add(t)
                hits.append(t)
    urls = sorted({u.decode("latin1") for u in url_re.findall(data)})
    print(f"\n=== {rel} ({len(data)} bytes) strings={len(strs)} hits={len(hits)} urls={len(urls)}")
    for u in urls[:80]:
        print("  URL", u[:300])
    for h in hits[:400]:
        print("  STR", h[:300])
