import unittest
from pathlib import Path
from tempfile import TemporaryDirectory
from PIL import Image
from frame import SIZE, encode, decode


class FrameTest(unittest.TestCase):
    def test_gray(self):
        with TemporaryDirectory() as folder:
            path = Path(folder) / "input.png"
            data = bytes(range(256)) * 1024
            Image.frombytes("L", SIZE, data).save(path)
            self.assertEqual(encode(path), data)
            self.assertEqual(decode(data, False).tobytes(), data)

    def test_color(self):
        with TemporaryDirectory() as folder:
            path = Path(folder) / "input.png"
            Image.new("RGB", (600, 400), (80, 80, 80)).save(path)
            self.assertEqual(encode(path), bytes([80]) * 262144)

    def test_bit_order(self):
        payload = bytearray(32768)
        payload[0], payload[64], payload[-1] = 128, 64, 1
        img = decode(bytes(payload), True)
        self.assertEqual(img.histogram()[255], 3)
        for xy in [(0, 0), (1, 1), (511, 511)]:
            self.assertEqual(img.getpixel(xy), 255)

    def test_invalid(self):
        for packed, n in [(True, 32768), (False, 262144)]:
            for size in (n - 1, n + 1):
                with self.assertRaises(ValueError):
                    decode(bytes(size), packed)
