"""Raw 8N1 transfer utility. No framing or status text on the data channel."""
import argparse
from pathlib import Path
from zlib import crc32

GRAY = 512 * 512
EDGES = GRAY // 8


def send(port, data):
    view = memoryview(data)
    while view:
        count = port.write(view[:1024])
        if not count:
            raise TimeoutError(f"TX stopped after {len(data)-len(view)} bytes")
        view = view[count:]
    port.flush()
    print(f"TX {len(data)} bytes CRC32={crc32(data):08X}")


def receive(port, size):
    data = bytearray()
    while len(data) < size:
        block = port.read(min(1024, size - len(data)))
        if not block:
            raise TimeoutError(f"RX timeout after {len(data)}/{size} bytes")
        data.extend(block)
    print(f"RX {size} bytes CRC32={crc32(data):08X}")
    return bytes(data)


def loopback(port):
    pattern = bytes(range(256))
    send(port, pattern)
    actual = receive(port, len(pattern))
    for offset, (expected, got) in enumerate(zip(pattern, actual)):
        if expected != got:
            raise ValueError(f"offset {offset}: expected {expected:02X}, got {got:02X}")
    print("PASS loopback")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("port", help="COM5 or /dev/ttyUSB0")
    parser.add_argument("--baud", type=int, default=115200)
    parser.add_argument("--timeout", type=float, default=3, help="seconds per I/O call")
    modes = parser.add_subparsers(dest="mode", required=True)
    modes.add_parser("loopback")
    for mode in ("send", "receive", "exchange"):
        sub = modes.add_parser(mode)
        if mode != "receive":
            sub.add_argument("gray", type=Path)
        if mode != "send":
            sub.add_argument("edges", type=Path)
    args = parser.parse_args()
    if args.baud <= 0 or not 0 < args.timeout < float("inf"):
        parser.error("baud and timeout must be positive and finite")
    try:
        import serial
    except ImportError:
        parser.error("install pyserial with python -m pip install pyserial")
    try:
        if hasattr(args, "edges") and args.edges.exists():
            parser.error("output already exists")
        if hasattr(args, "gray"):
            data = args.gray.read_bytes()
            if len(data) != GRAY:
                parser.error(f"expected {GRAY} bytes, got {len(data)}")
        with serial.serial_for_url(args.port, baudrate=args.baud, timeout=args.timeout,
                                   write_timeout=args.timeout) as port:
            if args.mode == "loopback":
                loopback(port)
                return
            if hasattr(args, "gray"):
                send(port, data)
            if hasattr(args, "edges"):
                result = receive(port, EDGES)
                with args.edges.open("xb") as output:
                    output.write(result)
    except (OSError, ValueError) as error:
        parser.error(str(error))


if __name__ == "__main__":
    main()
