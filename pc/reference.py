"""Independent NumPy comparison for CNY1 frames."""
import argparse
from pathlib import Path
from collections import deque

import numpy as np


def reference(data):
    image = np.frombuffer(data, dtype=np.uint8).reshape(512, 512).astype(np.int32)

    def filter3(src, kernel):
        windows = np.lib.stride_tricks.sliding_window_view(src, (3, 3))
        return np.einsum("ijkl,kl->ij", windows, kernel)

    smooth = (filter3(image, np.outer([1, 2, 1], [1, 2, 1])) + 8) // 16
    kernel = np.outer([1, 2, 1], [-1, 0, 1])
    gx, gy = filter3(smooth, kernel), filter3(smooth, kernel.T)
    x, y = abs(gx), abs(gy)
    strength = x + y
    bins = np.select([256*y <= 106*x, 256*x <= 106*y, gx*gy > 0],
                     [0, 1, 2], default=3)
    thin = np.zeros_like(image)
    for direction, delta in enumerate([(0, 1), (1, 0), (1, 1), (1, -1)]):
        before = np.roll(strength, delta, axis=(0, 1))
        after = np.roll(strength, tuple(-v for v in delta), axis=(0, 1))
        peaks = (bins == direction) & (strength > before) & (strength >= after)
        thin[3:-3, 3:-3] += (strength * peaks)[1:-1, 1:-1]
    connected = thin >= 140
    weak = (thin >= 60) & ~connected
    todo = deque(zip(*np.nonzero(connected)))
    while todo:
        row, col = todo.popleft()
        for dy, dx in zip(*np.nonzero(weak[row-1:row+2, col-1:col+2])):
            point = (row+dy-1, col+dx-1)
            weak[point] = False
            connected[point] = True
            todo.append(point)
    return np.packbits(connected).tobytes()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("gray", type=Path)
    parser.add_argument("edges", type=Path)
    args = parser.parse_args()
    expected = reference(args.gray.read_bytes())
    actual = args.edges.read_bytes()
    if len(actual) != len(expected):
        parser.error("expected 32768 packed bytes")
    errors = sum((a ^ b).bit_count() for a, b in zip(actual, expected))
    print(f"{errors} / 262144 pixels differ")
    raise SystemExit(int(errors != 0))
