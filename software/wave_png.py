"""Lossless XWD screen capture to PNG, no trace drawing or resampling."""
from pathlib import Path
import struct
from PIL import Image
here=Path(__file__).resolve().parent
output=here.parent/'results/waveforms/screens'
output.mkdir(exist_ok=True)
for src in (here/'build/trace').glob('*.xwd'):
    raw=src.read_bytes()
    h=struct.unpack_from('>25I',raw)
    assert h[1:4]==(7,2,24) and h[7]==0 and h[11]==32 and h[14]==0xff0000,h
    pos=h[0]+12*h[19]
    im=Image.frombytes("RGB",(h[4],h[5]),raw[pos:],"raw","BGRX",h[12])
    im.save(output/(src.stem+'.png'))
