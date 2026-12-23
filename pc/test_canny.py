import io
from pathlib import Path
import random
import subprocess
import unittest
import sys

from canny import exchange, read_exact

BUILD = Path(__file__).resolve().parents[1] / "software" / "build"
MODEL = BUILD / "model"


class Client(unittest.TestCase):
    def test_short(self):
        with self.assertRaises(TimeoutError):
            read_exact(io.BytesIO(b"x"), 2)
        with self.assertRaises(ValueError):
            exchange(None, None, bytes(511))

    def test_bad_reply(self):
        acks = b"".join(b"A"+bytes([i]) for i in range(32))
        for reply in (b"RN", b"RA\x01", b"R"+acks+bytes(32776)):
            with self.assertRaises(ValueError):
                exchange(io.BytesIO(reply), io.BytesIO(), bytes(262144))


@unittest.skipUnless(MODEL.exists() and sys.platform == "linux",
                     "run bash software/build.sh and test under Linux")
class Model(unittest.TestCase):
    def test_sequence(self):
        with subprocess.Popen([MODEL], stdin=subprocess.PIPE,
                              stdout=subprocess.PIPE) as child:
            reader, writer = child.stdout, child.stdin
            writer.write(b"noiseCCNY1")
            writer.flush()
            self.assertEqual(reader.read(1), b"R")
            writer.write(bytes(8197))
            writer.flush()
            self.assertEqual(reader.read(1), b"N")
            # A strong vertical step continues as a weak step across 30 blocks.
            rows = [bytes(256)+bytes([max(30, 60-y)])*256 for y in range(512)]
            step = b"".join(rows)
            edges, cycles = exchange(reader, writer, step)
            self.assertEqual(cycles, 0)
            for y in range(36, 509):
                self.assertEqual(edges[y*64+31], 1, y)
            for value in (0, 255):
                self.assertEqual(exchange(reader, writer, bytes([value])*262144)[0],
                                 bytes(32768))
            noise = random.Random(25).randbytes(262144)
            abrupt = b"".join(bytes(256)+bytes([220 if y<20 else 30])*256
                              for y in range(512))
            for name, gray in (("step", step), ("noise", noise), ("abrupt", abrupt)):
                packed, _ = exchange(reader, writer, gray)
                (BUILD / (name+".gray")).write_bytes(gray)
                (BUILD / (name+".edges")).write_bytes(packed)
            writer.close()
            self.assertEqual(child.wait(timeout=5), 0)


if __name__ == "__main__":
    unittest.main()
