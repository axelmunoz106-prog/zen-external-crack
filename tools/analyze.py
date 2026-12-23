import zipfile, plistlib, glob, os, re, sys

ZIP = "ipa/Zen-v1.2.ipa"
OUT = "work"
if not os.path.isdir(OUT):
    os.makedirs(OUT)
    with zipfile.ZipFile(ZIP) as z:
        z.extractall(OUT)

apps = glob.glob(f"{OUT}/Payload/*.app")
print("APPS:", apps)
app = apps[0]
info = plistlib.load(open(os.path.join(app, "Info.plist"), "rb"))
for k in ["CFBundleIdentifier", "CFBundleExecutable", "CFBundleDisplayName",
          "CFBundleShortVersionString", "CFBundleVersion", "MinimumOSVersion"]:
    print("PLIST", k, "=", info.get(k))

exe = os.path.join(app, info["CFBundleExecutable"])
print("EXE:", exe)

for root, dirs, files in os.walk(app):
    for f in files:
        p = os.path.join(root, f)
        print("FILE", os.path.relpath(p, OUT), os.path.getsize(p))

kw = re.compile(rb"(?i)(licen|expir|trial|activat|freefire|\bkey\b|key_|_key|apikey|password|serial|token|udid|valid|verif|bypass|crack|hack|premium|vip|http://|https://|/api|deviceid|identifierforserver|paywall|purchase|storekit|subscri)")

MAGICS = [b"\xcf\xfa\xed\xfe", b"\xce\xfa\xed\xfe", b"\xca\xfe\xba\xbe", b"\xbe\xba\xfe\xca"]

binaries = [exe]
for root, dirs, files in os.walk(app):
    for f in files:
        p = os.path.join(root, f)
        if p == exe:
            continue
        if f.endswith(".dylib"):
            binaries.append(p)
            continue
        try:
            with open(p, "rb") as fh:
                head = fh.read(4)
            if head in MAGICS:
                binaries.append(p)
        except Exception:
            pass

print("BINARIES:", len(binaries))
for b in binaries:
    print("BIN", os.path.relpath(b, OUT))

with open("report.txt", "w") as rep:
    rep.write(f"exe: {exe}\n")
    for b in binaries:
        data = open(b, "rb").read()
        strs = re.findall(rb"[\x20-\x7e]{4,}", data)
        hits = [s.decode("latin1") for s in strs if kw.search(s)]
        rep.write(f"\n=== {os.path.relpath(b, OUT)} ({len(data)} bytes) hits={len(hits)}\n")
        seen = set()
        for s in hits:
            if s in seen:
                continue
            seen.add(s)
            rep.write("  " + s + "\n")

print("=== REPORT ===")
txt = open("report.txt").read()
print(txt[:50000])
