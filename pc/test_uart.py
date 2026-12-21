"""Run on Linux/WSL with pyserial. The peer only checks transport."""
import os
from pathlib import Path
from random import Random
from select import select
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest

SCRIPT = Path(__file__).with_name("uart.py")


@unittest.skipUnless(sys.platform.startswith("linux"), "requires Linux PTY")
class TransportTest(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.source = Path(temp.name) / "gray.bin"
        self.output = Path(temp.name) / "edges.bin"
        self.gray = Random(25).randbytes(262144)
        self.source.write_bytes(self.gray)
        self.master, slave = os.openpty()
        self.addCleanup(os.close, self.master)
        self.addCleanup(os.close, slave)
        self.command = [sys.executable, str(SCRIPT), os.ttyname(slave), "--timeout", "1"]

    def exchange(self, reply):
        process = subprocess.Popen(
            self.command + ["exchange", self.source, self.output],
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
        try:
            received = bytearray()
            while len(received) < len(self.gray):
                self.assertTrue(select([self.master], [], [], 3)[0], "TX stalled")
                received.extend(os.read(self.master, 719))
            self.assertEqual(received, self.gray)
            os.set_blocking(self.master, False)
            while reply:
                self.assertTrue(select([], [self.master], [], 3)[1], "RX stalled")
                reply = reply[os.write(self.master, reply[:317]):]
            out, err = process.communicate(timeout=5)
            return process.returncode, out + err
        finally:
            if process.poll() is None:
                process.kill()
                process.communicate()

    def test_exchange(self):
        reply = Random(203).randbytes(32768)
        code, log = self.exchange(reply)
        self.assertEqual(code, 0, log)
        self.assertEqual(self.output.read_bytes(), reply)

    def test_truncated(self):
        code, log = self.exchange(bytes(32767))
        self.assertNotEqual(code, 0)
        self.assertIn("32767/32768", log)
        self.assertFalse(self.output.exists())

    def test_existing_file(self):
        self.output.write_bytes(b"keep")
        result = subprocess.run(self.command + ["receive", self.output],
                                capture_output=True, text=True, timeout=5)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("output already exists", result.stderr)
        self.assertEqual(self.output.read_bytes(), b"keep")

    def test_invalid_source(self):
        self.source.write_bytes(bytes(262143))
        result = subprocess.run(self.command + ["send", self.source],
                                capture_output=True, text=True, timeout=5)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("expected 262144 bytes", result.stderr)


if __name__ == "__main__":
    unittest.main()
