"""CNY1 client for a native model or an E203 UART."""
import argparse
from pathlib import Path
import struct
import subprocess
from zlib import crc32


def read_exact(stream, count):
    data = bytearray()
    while len(data) < count:
        part = stream.read(count - len(data))
        if not part:
            raise TimeoutError(f"short response {len(data)}/{count}")
        data.extend(part)
    return bytes(data)


def exchange(reader, writer, gray):
    if len(gray) != 512 * 512:
        raise ValueError("expected 262144 grayscale bytes")

    def send(data):
        if writer.write(data) != len(data):
            raise OSError("short write")
        writer.flush()

    send(b"CNY1")
    if read_exact(reader, 1) != b"R":
        raise ValueError("device not ready")
    for index in range(32):
        chunk = bytes([index]) + gray[index*8192:(index+1)*8192]
        send(chunk + struct.pack("<I", crc32(chunk)))
        status = read_exact(reader, 1)
        if status != b"A" or read_exact(reader, 1)[0] != index:
            raise ValueError(f"block {index} failed, status {status!r}")
    response = read_exact(reader, 4 + 32768)
    if read_exact(reader, 4) != struct.pack("<I", crc32(response)):
        raise ValueError("result CRC mismatch")
    return response[4:], struct.unpack_from("<I", response)[0]


def simulate(model, gray):
    with subprocess.Popen([str(model)], stdin=subprocess.PIPE,
                          stdout=subprocess.PIPE) as child:
        try:
            return exchange(child.stdout, child.stdin, gray)[0]
        finally:
            child.stdin.close()
            child.stdout.close()
            child.wait(timeout=5)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--model", type=Path)
    mode.add_argument("--port")
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    if args.output.exists():
        parser.error("output exists")
    try:
        gray = args.source.read_bytes()
        if args.model:
            edges = simulate(args.model.resolve(), gray)
        else:
            import serial
            with serial.Serial(args.port, 115200, timeout=5, write_timeout=5) as port:
                edges, cycles = exchange(port, port, gray)
            print(f"sum of block calls: {cycles} cycles ({cycles/25000:.3f} ms at 25 MHz)")
        with args.output.open("xb") as out:
            out.write(edges)
        print(f"{len(edges)} bytes CRC32={crc32(edges):08X}")
    except (OSError, ValueError, subprocess.SubprocessError) as exc:
        parser.error(str(exc))


if __name__ == "__main__":
    main()
