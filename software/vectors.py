import sys
from pathlib import Path
from zlib import crc32
from struct import pack, unpack, unpack_from, iter_unpack

root = Path("build")
if sys.argv[1] == "prepare":
    raw = Path(sys.argv[2]).read_bytes()
    assert len(raw) == 262144
    request = bytearray(b"CNY1")
    for i in range(32):
        msg = bytes([i]) + raw[i*8192:(i+1)*8192]
        request += msg + pack("<I", crc32(msg))
    (root/"request.hex").write_text("".join(f"{v:02x}\n" for v in request))
    for name, data in (("gray", raw), ("expected", Path(sys.argv[3]).read_bytes())):
        assert len(data) == (262144 if name=="gray" else 32768)
        (root/(name+".hex")).write_text("".join(f"{v:08x}\n" for v, in iter_unpack("<I", data)))
else:
    reply = bytes.fromhex((root/"reply.hex").read_text())
    assert len(reply) == 32841
    assert reply[:65] == b"R"+b"".join(b"A"+bytes([i]) for i in range(32))
    assert crc32(reply[65:-4]) == unpack("<I",reply[-4:])[0]
    assert reply[69:-4] == Path(sys.argv[2]).read_bytes()
    (root/"soc.edges").write_bytes(reply[69:-4])
    print("PASS E203 32 blocks CRC32, 262144 pixels, submit cycles", unpack_from("<I",reply,65)[0])
