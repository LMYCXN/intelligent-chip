"""Offline frame preparation and unpacking for the 25K project."""
from argparse import ArgumentParser
from pathlib import Path
from zlib import crc32
from PIL import Image, ImageOps

SIDE = 512
SIZE = (SIDE, SIDE)


def encode(path):
    with Image.open(path) as source:
        gray = ImageOps.exif_transpose(source).convert("L")
        return ImageOps.fit(gray, SIZE, method=Image.Resampling.LANCZOS).tobytes()


def decode(data, packed):
    expected = SIDE * SIDE // (8 if packed else 1)
    if len(data) != expected:
        raise ValueError(f"expected {expected} bytes, got {len(data)}")
    return Image.frombytes("1" if packed else "L", SIZE, data).convert("L")


def main():
    parser = ArgumentParser()
    parser.add_argument("mode", choices=["prepare", "gray", "edges"])
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    if args.output.exists():
        parser.error("output already exists")
    if args.mode == "prepare":
        data = encode(args.source)
        with args.output.open("xb") as out:
            out.write(data)
    else:
        data = args.source.read_bytes()
        decode(data, args.mode == "edges").save(args.output, format="PNG")
    print(f"{len(data)} bytes CRC32={crc32(data):08X}")


if __name__ == "__main__":
    main()
