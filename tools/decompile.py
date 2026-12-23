import struct, os, sys, re, json, subprocess

EXE = "work/Payload/ZENInjector.app/ZENInjector"
REA = os.environ.get("REA_CMD", "npx -y rea-agents@latest").split()
OUT = "out"
os.makedirs(OUT, exist_ok=True)

data = open(EXE, "rb").read()


def slices(d):
    magic = struct.unpack_from("<I", d, 0)[0]
    if magic == 0xcafebabe:
        n = struct.unpack_from(">I", d, 4)[0]
        for i in range(n):
            cputype, cpusubtype, off, size, align = struct.unpack_from(">iiIII", d, 8 + i * 20)
            yield d[off:off + size]
    else:
        yield d


def syms(d):
    magic = struct.unpack_from("<I", d, 0)[0]
    if magic not in (0xfeedfacf, 0xfeedface):
        return
    ncmds = struct.unpack_from("<I", d, 16)[0]
    hdr = 32 if magic == 0xfeedfacf else 28
    off = hdr
    symtab = None
    for i in range(ncmds):
        cmd, size = struct.unpack_from("<II", d, off)
        if cmd == 0x2:
            symtab = struct.unpack_from("<IIII", d, off + 8)
        off += size
    if not symtab:
        return
    symoff, nsyms, stroff, strsize = symtab
    for i in range(nsyms):
        n_strx, n_type, n_sect, n_desc, n_value = struct.unpack_from("<IBBHQ", d, symoff + i * 16)
        if n_strx >= strsize:
            continue
        end = d.find(b"\x00", stroff + n_strx)
        if end < 0:
            continue
        name = d[stroff + n_strx:end].decode("utf-8", "replace")
        yield name, n_value


S = None
for s in slices(data):
    S = list(syms(s))
    break

print("SYMBOLS:", len(S))
zen = [(n, v) for n, v in S if "ZEN" in n]
print("ZEN SYMBOLS:", len(zen))
with open(os.path.join(OUT, "syms_zen.txt"), "w") as f:
    for n, v in zen:
        f.write(f"{v:#x} {n}\n")
        print(f"{v:#x} {n}")

wanted = []
targets = [
    "-[ZENAuthVC activate]",
    "-[ZENInjectorVC verifySavedKeyDuringLoading:]",
    "-[ZENInjectorVC showAuth]",
    "-[ZENInjectorVC showMain]",
    "-[ZENInjectorVC showFilesGate]",
    "-[ZENInjectorVC showBlockingGateWithTitle:message:canRetry:]",
    "-[ZENMainVC copyLicenseKeyTap:]",
    "___21-[ZENAuthVC activate]_block_invoke",
    "___21-[ZENAuthVC activate]_block_invoke_2",
    "___21-[ZENAuthVC activate]_block_invoke_3",
    "___45-[ZENInjectorVC verifySavedKeyDuringLoading:]_block_invoke",
    "___45-[ZENInjectorVC verifySavedKeyDuringLoading:]_block_invoke_2",
    "_ZENVerifyContainerMatchesGame",
    "_ZENSignRequest",
    "-[ZENMainVC loadConfig]",
    "-[ZENInjectorVC viewDidLoad]",
    "-[ZENInjectorVC showLoadingScreen]",
    "+[ZENConfig fetch:]",
    "___19+[ZENConfig fetch:]_block_invoke",
    "___19+[ZENConfig fetch:]_block_invoke_2",
    "___19+[ZENConfig fetch:]_block_invoke_3",
    "___23-[ZENMainVC loadConfig]_block_invoke",
    "-[ZENMainVC currentSlots]",
    "-[ZENMainVC tableView:numberOfRowsInSection:]",
    "-[ZENMainVC applyOptionLocks]",
    "+[ZENConfig slotFrom:]",
    "-[ZENMainVC refreshAimNote]",
    "-[ZENMainVC doInject:dir:optNum:ip:]",
    "-[ZENSlotCell configure:idx:]",
    "-[ZENSlotCell injectTap:]",
    "___36-[ZENMainVC doInject:dir:optNum:ip:]_block_invoke",
    "___36-[ZENMainVC doInject:dir:optNum:ip:]_block_invoke.1630",
    "___36-[ZENMainVC doInject:dir:optNum:ip:]_block_invoke_2",
    "___36-[ZENMainVC doInject:dir:optNum:ip:]_block_invoke.1593",
    "___36-[ZENMainVC doInject:dir:optNum:ip:]_block_invoke_2.1614",
    "___36-[ZENMainVC doInject:dir:optNum:ip:]_block_invoke_3",
    "_ZENExtractZipFileWithBackup",
    "_ZENWriteDataToTarget",
    "_ZENBackupOriginalFileIfNeeded",
    "-[ZENMainVC targetPathForSubPath:gameMode:]",
    "-[ZENMainVC tableView:cellForRowAtIndexPath:]",
    "_ZENDecryptPayload",
    "___45-[ZENMainVC tableView:cellForRowAtIndexPath:]_block_invoke.1697",
]
by_name = {n: v for n, v in S}
for t in targets:
    if t in by_name:
        wanted.append((t, by_name[t]))
    else:
        print("MISSING TARGET:", t, flush=True)

print("WANTED:", len(wanted), flush=True)


def run(args):
    return subprocess.run(REA + args, capture_output=True, text=True)


def largest_string(o, best=None):
    if best is None:
        best = [None]
    if isinstance(o, dict):
        for v in o.values():
            largest_string(v, best)
    elif isinstance(o, list):
        for v in o:
            largest_string(v, best)
    elif isinstance(o, str):
        if best[0] is None or len(o) > len(best[0]):
            best[0] = o
    return best[0]


for n, v in wanted:
    addr = f"{v:#x}"
    safe = re.sub(r"[^A-Za-z0-9_.-]+", "_", n)[:120]
    fn = os.path.join(OUT, f"{addr}_{safe}.json")
    if os.path.exists(fn):
        continue
    print("== decompile", addr, n, flush=True)
    args = ["decompile", EXE, addr, "--provider", "ghidra", "--json"]
    if n.startswith("___36-[ZENMainVC doInject") or n in (
        "-[ZENInjectorVC showLoadingScreen]", "-[ZENMainVC doInject:dir:optNum:ip:]",
        "_ZENExtractZipFileWithBackup", "_ZENWriteDataToTarget", "_ZENBackupOriginalFileIfNeeded",
        "-[ZENMainVC targetPathForSubPath:gameMode:]", "-[ZENMainVC tableView:cellForRowAtIndexPath:]",
        "_ZENDecryptPayload", "___45-[ZENMainVC tableView:cellForRowAtIndexPath:]_block_invoke.1697",
    ):
        args += ["--detail", "complete"]
    p = run(args)
    try:
        d = json.loads(p.stdout)
    except Exception as e:
        print("  NO JSON", e, p.stdout[:500], p.stderr[:500], flush=True)
        continue
    if isinstance(d, dict) and d.get("code") and "normalized_result" not in d:
        print("  ERR", d.get("code"), str(d.get("message"))[:200], flush=True)
        continue
    with open(fn, "w") as f:
        json.dump(d, f)
    code = d.get("normalized_result")
    if not isinstance(code, str):
        code = largest_string(d.get("normalized_result", d)) or ""
    with open(fn.replace(".json", ".txt"), "w") as f:
        f.write(code)
    print(f"  saved {fn} len={len(code)}", flush=True)
    subprocess.run(["git", "add", "out"], capture_output=True)
    subprocess.run(["git", "commit", "-m", "Add REA decompilation output [skip ci]"], capture_output=True)
    subprocess.run(["git", "push"], capture_output=True)
