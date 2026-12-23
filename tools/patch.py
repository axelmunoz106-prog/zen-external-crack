import zipfile, os, shutil, sys

SRC = "ipa/Zen-v1.2.ipa"
DST = "ipa/Zen-v1.2-FREEFIRE.ipa"
WORK = "patchwork"
EXE_REL = "Payload/ZENInjector.app/ZENInjector"

NOP = bytes.fromhex("1f2003d5")

PATCHES = [
    # file offset, expected original instruction bytes, label
    (0x5436C, bytes.fromhex("f8030034"), "activate: cbz w24, denied -> NOP (valid=true)"),
    (0x870AC, bytes.fromhex("f6030034"), "verifySavedKey: cbz w22, failed -> NOP (valid=true)"),
]

if os.path.isdir(WORK):
    shutil.rmtree(WORK)
os.makedirs(WORK)
with zipfile.ZipFile(SRC) as z:
    z.extractall(WORK)

exe = os.path.join(WORK, EXE_REL)
data = bytearray(open(exe, "rb").read())
print("exe size", len(data))
for off, expected, label in PATCHES:
    cur = bytes(data[off:off + 4])
    print(f"{off:#x}: current={cur.hex()} expected={expected.hex()}  {label}")
    if cur != expected:
        print("MISMATCH at", hex(off), "aborting")
        sys.exit(1)
    data[off:off + 4] = NOP
open(exe, "wb").write(data)
print("patched OK")

with zipfile.ZipFile(DST, "w", zipfile.ZIP_DEFLATED) as z:
    for root, dirs, files in os.walk(WORK):
        for f in sorted(files):
            p = os.path.join(root, f)
            arc = os.path.relpath(p, WORK)
            zi = zipfile.ZipInfo(arc, date_time=(2026, 12, 23, 8, 0, 0))
            zi.compress_type = zipfile.ZIP_DEFLATED
            zi.create_system = 3
            mode = os.stat(p).st_mode & 0o777
            zi.external_attr = (0o100000 | mode) << 16
            with open(p, "rb") as fh:
                z.writestr(zi, fh.read())
rel = os.path.relpath(DST)
print("wrote", DST, os.path.getsize(DST), "bytes")
