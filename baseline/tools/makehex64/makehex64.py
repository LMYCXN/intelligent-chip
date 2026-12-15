#!/usr/bin/env python3
#
# This is free and unencumbered software released into the public domain.
#
# Anyone is free to copy, modify, publish, use, compile, sell, or
# distribute this software, either in source code form or as a compiled
# binary, for any purpose, commercial or non-commercial, and by any
# means.

from argparse import ArgumentParser
from pathlib import Path


def main():
    parser = ArgumentParser(description="Convert a binary to little-endian 64-bit RAM words.")
    parser.add_argument("binary", type=Path)
    parser.add_argument("output", type=Path, nargs="?", default=Path("ram.hex"))
    parser.add_argument("--depth", type=int, help="Pad to this many 64-bit words")
    args = parser.parse_args()

    data = args.binary.read_bytes()
    word_count = (len(data) + 7) // 8
    if not word_count:
        parser.error("the firmware binary is empty")
    if args.depth is not None and not 0 < word_count <= args.depth:
        parser.error(f"firmware requires {word_count} words, RAM has {args.depth}")

    with args.output.open("w", encoding="ascii", newline="\n") as output:
        for offset in range(0, len(data), 8):
            output.write(f"{int.from_bytes(data[offset:offset + 8], 'little'):016x}\n")
        if args.depth is not None:
            output.write("0000000000000000\n" * (args.depth - word_count))


if __name__ == "__main__":
    main()
