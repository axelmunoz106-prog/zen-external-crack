import zipfile, plistlib, glob, os, re

OUT = "work"
app = glob.glob(f"{OUT}/Payload/*.app")[0]
info = plistlib.load(open(f"{app}/Info.plist", "rb"))
print("== PLIST ==")
for k in sorted(info):
    if any(x in k.lower() for x in ["url", "bundle", "name", "version", "scheme", "server", "auth", "key", "zen", "api"]):
        print("  ", k, "=", str(info[k])[:400])

print("== CONFIG FILES ==")
for root, dirs, files in os.walk(app):
    for f in files:
        if f.endswith((".plist", ".json", ".txt", ".cfg", ".conf", ".ini", ".yaml", ".yml")) and f != "Info.plist":
            p = os.path.join(root, f)
            print("FILE", os.path.relpath(p, OUT), os.path.getsize(p))

print("== URLS IN BUNDLE ==")
url_re = re.compile(rb"https?://[A-Za-z0-9._~:/?#\[\]@!$&'()*+,;=%-]{4,}")
seen = set()
for root, dirs, files in os.walk(app):
    for f in files:
        p = os.path.join(root, f)
        try:
            data = open(p, "rb").read()
        except Exception:
            continue
        for u in url_re.findall(data):
            t = u.decode("latin1")
            if t not in seen:
                seen.add(t)
                print("URL", os.path.relpath(p, OUT), t[:300])

print("== TEXT OF CONFIG FILES ==")
for root, dirs, files in os.walk(app):
    for f in files:
        if f.endswith((".plist", ".json", ".txt", ".cfg", ".conf", ".ini", ".yaml", ".yml")) and f != "Info.plist":
            p = os.path.join(root, f)
            data = open(p, "rb").read()
            print("---", os.path.relpath(p, OUT), "---")
            print(data[:3000].decode("utf-8", "replace"))
