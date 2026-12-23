import glob, json, os

for p in sorted(glob.glob("out/*.json")):
    try:
        d = json.load(open(p))
    except Exception as e:
        print("skip", p, e)
        continue
    nr = d.get("normalized_result")
    if isinstance(nr, str) and nr.strip():
        t = p[:-5] + ".txt"
        with open(t, "w") as f:
            f.write(nr)
        print("wrote", t, len(nr))
    else:
        print("no pseudocode string", p, type(nr).__name__, d.get("code"), str(d.get("message"))[:200])
