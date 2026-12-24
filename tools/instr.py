import os, re, json, subprocess

EXE = "work/Payload/ZENInjector.app/ZENInjector"
REA = os.environ.get("REA_CMD", "npx -y rea-agents@latest").split()
OUT = "out"
os.makedirs(OUT, exist_ok=True)

TARGETS = {
    "activate2": ("0x100054204", "___21-[ZENAuthVC activate]_block_invoke_2"),
    "saved2": ("0x100087000", "___45-[ZENInjectorVC verifySavedKeyDuringLoading:]_block_invoke_2"),
}


def run(args):
    return subprocess.run(REA + args, capture_output=True, text=True)


for short, (addr, sym) in TARGETS.items():
    if os.path.exists(os.path.join(OUT, f"instr_{short}.txt")):
        print("skip existing instr", short, flush=True)
        continue
    print("== instructions", short, addr, sym, flush=True)
    p = run(["instructions", EXE, addr, "--provider", "ghidra", "--json"])
    if p.returncode != 0:
        print("ERR rc", p.returncode, p.stdout[:500], p.stderr[:500], flush=True)
    try:
        d = json.loads(p.stdout)
    except Exception as e:
        print("NO JSON", e, p.stdout[:800], flush=True)
        continue
    nr = d.get("normalized_result", d)
    rows = None
    if isinstance(nr, dict):
        for k in ("instructions", "items", "rows", "procedures"):
            if isinstance(nr.get(k), list):
                rows = nr[k]
                break
        if rows is None:
            print("KEYS", list(nr.keys())[:30], flush=True)
            print(json.dumps(nr)[:1000], flush=True)
            continue
    elif isinstance(nr, list):
        rows = nr
    if rows is None:
        print("NO ROWS", str(d)[:500], flush=True)
        continue
    lines = []
    for r in rows:
        if isinstance(r, dict):
            addr = r.get("address") or r.get("addr")
            text = r.get("disassembly") or r.get("text") or r.get("instruction") or r.get("mnemonic")
            by = r.get("bytes") or r.get("raw_bytes")
            lines.append(f"{addr}  {by}  {text}")
        else:
            lines.append(str(r))
    data = "\n".join(lines)
    fn = os.path.join(OUT, f"instr_{short}.txt")
    with open(fn, "w") as f:
        f.write(data + "\n")
    print("wrote", fn, len(rows), flush=True)
    print(data[:20000], flush=True)

print("== search server ip ==", flush=True)
p = run(["search", EXE, "160.236.59.84", "--provider", "ghidra", "--json"])
print(p.stdout[:2000], flush=True)
addrs = []
try:
    d = json.loads(p.stdout)
    nr = d.get("normalized_result")
    if isinstance(nr, list):
        for it in nr:
            if isinstance(it, dict) and it.get("address"):
                addrs.append(it["address"])
except Exception as e:
    print("parse err", e, flush=True)

for a in addrs:
    print("== xrefs", a, "==", flush=True)
    p = run(["xrefs", EXE, a, "--provider", "ghidra", "--json"])
    print(p.stdout[:6000], flush=True)

for pat in ["localConfig.json", "Documents/contentcache", "Compulsory/ios/gameassetbundles"]:
    print("== search", pat, "==", flush=True)
    p = run(["search", EXE, pat, "--provider", "ghidra", "--json"])
    xs = []
    try:
        d = json.loads(p.stdout)
        for it in d.get("normalized_result") or []:
            if isinstance(it, dict) and it.get("address"):
                xs.append(it["address"])
    except Exception as e:
        print("parse err", e, p.stdout[:400], flush=True)
    for a in xs[:1]:
        print("  match", a, flush=True)
        q = run(["xrefs", EXE, a, "--provider", "ghidra", "--json"])
        try:
            d2 = json.loads(q.stdout)
            refs = d2.get("normalized_result") or []
        except Exception:
            refs = []
        print("  refs", refs, flush=True)
        for r in refs[:1]:
            if isinstance(r, str):
                dd = run(["decompile", EXE, r, "--provider", "ghidra", "--detail", "complete", "--json"])
                print("  ---- pseudo", r, flush=True)
                print(dd.stdout[:16000], flush=True)


