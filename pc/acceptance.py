"""Verify an offline bundle by default. Only --port starts hardware I/O."""
import argparse
import hashlib
import json
from datetime import datetime
from pathlib import Path
import sys
from zlib import crc32

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT / "host-lib"))
from canny import exchange


def verify():
    for line in (ROOT / "SHA256SUMS").read_text(encoding="utf8").splitlines():
        digest, name = line.split("  ", 1)
        if hashlib.sha256((ROOT / name).read_bytes()).hexdigest() != digest:
            raise ValueError(f"checksum failed: {name}")
    import serial
    print(f"PASS checksums, pyserial {serial.VERSION}")
    return serial


def compare(data, cycles, expected):
    if len(data) != 32768 or not cycles:
        raise ValueError("bad size or counter")
    errors = sum(bin(x ^ y).count("1") for x, y in zip(data, expected))
    print(f"cycles={cycles} submit_ms={cycles/25000:.4f} pixel_errors={errors}")
    if errors:
        raise ValueError("image comparison failed")
    if cycles > 1000000:
        raise ValueError("submit time exceeds 40 ms at 25 MHz")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port", help="explicit serial port for later hardware acceptance")
    parser.add_argument("--case", choices=("noise", "photo", "step", "all"), default="noise")
    args = parser.parse_args()
    serial = verify()
    if not args.port:
        print("Offline verification only. No port opened.")
        return
    folder = ROOT / "runs" / datetime.now().strftime("%Y%m%d-%H%M%S-%f")
    folder.mkdir(parents=True)
    with serial.Serial(args.port, 115200, timeout=5, write_timeout=5) as port:
        for name in (("noise", "step", "photo") if args.case=="all" else (args.case,)):
            src = (ROOT / (name+".gray")).read_bytes()
            expected = (ROOT / (name+".edges")).read_bytes()
            print(f"{name}: transmitting 32 blocks")
            edges, cycles = exchange(port, port, src)
            (folder/(name+".edges")).write_bytes(edges)
            (folder/(name+".pbm")).write_bytes(b"P4\n512 512\n"+bytes(v ^ 255 for v in edges))
            info = dict(port=args.port, cycles=cycles, submit_ms=cycles/25000,
                        input_crc32=f"{crc32(src):08X}", output_crc32=f"{crc32(edges):08X}",
                        matches=edges==expected, bitstream_sha256=hashlib.sha256(
                            (ROOT/"canny_25k.fs").read_bytes()).hexdigest())
            (folder/(name+".json")).write_text(json.dumps(info,indent=2),encoding="utf8")
            compare(edges, cycles, expected)
    print(f"PASS {folder}")


if __name__=="__main__":
    main()
