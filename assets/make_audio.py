"""Synthesize original mono PCM ambience and game cues; no sound samples used."""
from pathlib import Path
import math
import random
import wave
import struct

DST = Path(__file__).resolve().parents[1] / "game/audio"
RATE = 22050
for name, duration in (("bridge",8),("open_water",8),("stroke",.65),("arrival",1.3)):
    rng = random.Random(name)
    frames = bytearray()
    breeze = 0.0
    for i in range(int(RATE * duration)):
        t = i / RATE
        breeze = breeze*.94 + rng.uniform(-1,1)*.06
        if name in ("bridge","open_water"):
            flow = .52 + .16*math.cos(2*math.pi*t/4) + .1*math.sin(2*math.pi*t)
            signal = breeze * flow
            if name == "bridge":
                traffic = math.sin(math.pi*t/8)**6
                signal += traffic*(.049*math.sin(2*math.pi*69*t)+.028*math.sin(2*math.pi*104*t))
            else:
                bird = math.exp(-((t-5.3)/.1)**2)
                signal += .035*bird*math.sin(2*math.pi*(1740*t + 37*math.sin(4*t)))
        elif name == "stroke":
            signal = (breeze*2 + .08*math.sin(2*math.pi*(135*t-50*t*t)))*math.sin(math.pi*t/duration)**2
        else:
            signal = sum(.11*math.exp(-5*(t-k*.24))*math.sin(2*math.pi*f*(t-k*.24))
                         for k,f in enumerate((523.25,659.25,783.99)) if t>=k*.24)
        fade = min(1,i/120,(duration-t)*RATE/150)
        frames.extend(struct.pack('<h', int(32767 * max(-1,min(1,signal*fade)))))
    with wave.open(str(DST/(name+".wav")),'wb') as sound:
        sound.setparams((1,2,RATE,0,'NONE','not compressed'))
        sound.writeframes(frames)
