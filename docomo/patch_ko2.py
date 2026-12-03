import struct, sys

KO = sys.argv[1]
KS = sys.argv[2]
OUT = sys.argv[3]

SHN_UNDEF = 0
SHN_ABS = 0xfff1
SHT_SYMTAB = 2

live = {}
with open(KS, "r", errors="ignore") as f:
    for line in f:
        p = line.rstrip("\n").split(" ")
        if len(p) < 3:
            continue
        a = int(p[0], 16)
        if a == 0:
            continue
        n = " ".join(p[2:])
        if n not in live:
            live[n] = a

data = bytearray(open(KO, "rb").read())
e_shoff = struct.unpack_from("<Q", data, 40)[0]
e_shentsize = struct.unpack_from("<H", data, 58)[0]
e_shnum = struct.unpack_from("<H", data, 60)[0]

sym_off = sym_size = sym_ent = 0
str_off = 0
for i in range(e_shnum):
    sh = e_shoff + i * e_shentsize
    st = struct.unpack_from("<I", data, sh + 4)[0]
    if st == SHT_SYMTAB:
        sym_off = struct.unpack_from("<Q", data, sh + 24)[0]
        sym_size = struct.unpack_from("<Q", data, sh + 32)[0]
        sym_ent = struct.unpack_from("<Q", data, sh + 56)[0] or 24
        link = struct.unpack_from("<I", data, sh + 40)[0]
        str_off = struct.unpack_from("<Q", data, e_shoff + link * e_shentsize + 24)[0]

def name_of(idx):
    end = data.find(b"\x00", str_off + idx)
    return data[str_off + idx:end].decode("latin-1")

n = sym_size // sym_ent
resolved = 0
missing = []
for i in range(n):
    o = sym_off + i * sym_ent
    st_name, st_info, st_other, st_shndx, st_value, st_size = struct.unpack_from("<IBBHQQ", data, o)
    if st_name == 0:
        continue
    nm = name_of(st_name)
    if st_shndx == SHN_UNDEF or st_shndx == SHN_ABS:
        a = live.get(nm)
        if a is None:
            if st_shndx == SHN_UNDEF:
                missing.append(nm)
            continue
        struct.pack_into("<IBBHQQ", data, o, st_name, st_info, st_other, SHN_ABS, a, st_size)
        resolved += 1

open(OUT, "wb").write(data)
print(f"live={len(live)} resolved={resolved} missing={len(missing)}")
if missing:
    print("missing:", missing[:10])
