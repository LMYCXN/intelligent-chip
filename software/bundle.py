"""Collect the exact routed image, offline test vectors and portable host client."""
from pathlib import Path
from hashlib import sha256
import shutil
import zipfile
import struct
import io
import sys
import json

base = Path(__file__).resolve().parent
build = base/"build"
out = build/"ready"
out.mkdir(exist_ok=True)
files = []


def add(source, dest=None):
    target = out/(dest or source.name)
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(source, target)
    files.append(target)


for filename in ("canny_25k.fs", "canny.hex", "canny.cst", "timing.json",
                 "route.log", "uart-check.log", "pin-check.log"):
    add(build/filename)
for filename in ("canny.py", "acceptance.py"):
    add(base.parent/"pc"/filename)
add(base/"BOARD.md")
add(base.parent/"baseline/LICENSE", "E203-LICENSE")
add(base.parent/"baseline/gowin_prj/e04_tang_primer_25k.sdc")
lib = build/"host-lib"
for path in sorted(lib.rglob("*")):
    if path.is_file() and (path.suffix==".py" or path.name.startswith("LICENSE")):
        add(path, path.relative_to(build))
if not any(p.name.startswith("LICENSE") for p in files):
    raise SystemExit("missing pyserial license")
for name in ("step", "noise", "photo"):
    for ext, size in (("gray",262144), ("edges",32768)):
        f = build/f"{name}.{ext}"
        if f.stat().st_size != size:
            raise SystemExit(f"bad vector {f}")
        add(f)
if (out/"canny_25k.fs").stat().st_size < 100000:
    raise SystemExit("unexpected bitstream size")

# Reuse the real host exchange code with the captured UART reply. Check both
# directions byte-for-byte without opening any port.
sys.path.insert(0, str(out))
from acceptance import compare
from canny import exchange
pins = build/"pins/build"
response = io.BytesIO(bytes.fromhex((pins/"reply.hex").read_text()))
sent = io.BytesIO()
edges, cycles = exchange(response, sent, (out/"noise.gray").read_bytes())
if response.read() or sent.getvalue()!=bytes.fromhex((pins/"request.hex").read_text()):
    raise SystemExit("wire replay failed")
compare(edges, cycles, (out/"noise.edges").read_bytes())
manifest = out/"SHA256SUMS"
manifest.write_text("".join(
    f"{sha256(path.read_bytes()).hexdigest()}  {path.relative_to(out).as_posix()}\n"
    for path in sorted(files)), encoding="utf8")
with zipfile.ZipFile(build/"canny_25k.zip","w",zipfile.ZIP_DEFLATED) as archive:
    for path in files+[manifest]:
        archive.write(path, "canny_25k/"+path.relative_to(out).as_posix())
with zipfile.ZipFile(build/"canny_25k.zip") as archive:
    bad = archive.testzip()
    if bad:
        raise SystemExit(f"bad archive entry {bad}")
