import zipfile, os, shutil, sys, struct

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

# Base URL constant (NSString "http://160.236.59.84:5000" at 0x10008ded7).
# Its descriptor lives at 0x1000a6310: [ptr encoded][length][flags][isa?].
# We move the string into zero padding at 0x1000a1080 and update ptr+length.
OLD_STR = 0x10008DED7
PTR_FIELD = 0x1000A6310
LEN_FIELD = 0x1000A6318
NEW_STR = 0x1000A1080
NEW_BASE_URL = "https://raw.githubusercontent.com/axelmunoz106-prog/zen-external-crack/main/zen"
HIGH_BIAS = 0x20000000000000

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

BASE = 0x100000000
ptr_off = PTR_FIELD - BASE
len_off = LEN_FIELD - BASE
old_ptr = struct.unpack_from("<Q", data, ptr_off)[0]
old_len = struct.unpack_from("<Q", data, len_off)[0]
old_cstr = bytes(data[OLD_STR - BASE:OLD_STR - BASE + old_len])
print("base url old:", old_cstr, "ptr", hex(old_ptr), "len", old_len)
expected_ptr = OLD_STR + HIGH_BIAS
if old_ptr != expected_ptr or old_cstr != b"http://160.236.59.84:5000":
    print("base url check failed: expected ptr", hex(expected_ptr))
    sys.exit(1)

new_bytes = NEW_BASE_URL.encode() + b"\0"
cave_off = NEW_STR - BASE
if any(data[cave_off:cave_off + len(new_bytes)]):
    print("cave not zero at", hex(cave_off))
    sys.exit(1)
data[cave_off:cave_off + len(new_bytes)] = new_bytes
new_ptr = NEW_STR + HIGH_BIAS
struct.pack_into("<Q", data, ptr_off, new_ptr)
struct.pack_into("<Q", data, len_off, len(NEW_BASE_URL))
print("base url new:", NEW_BASE_URL, "ptr", hex(new_ptr), "len", len(NEW_BASE_URL))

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
