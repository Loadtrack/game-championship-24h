"""Render the two-note departure bell to game/audio/departure.wav."""
import math
import struct
import wave
from pathlib import Path

RATE = 44_100
DURATION = 0.40


def bell(t, frequency):
    if t < 0:
        return 0.0
    attack = min(1.0, t / 0.007)
    phase = math.tau * frequency * t
    fundamental = math.sin(phase) * math.exp(-t / 0.086)
    overtone = 0.23 * math.sin(phase * 2.01) * math.exp(-t / 0.04)
    return attack * (fundamental + overtone)


def main():
    out = Path(__file__).resolve().parents[2] / "game/audio/departure.wav"
    samples = bytearray()
    for i in range(round(RATE * DURATION)):
        t = i / RATE
        notes = 0.38 * bell(t, 587.33) + 0.34 * bell(t - 0.112, 783.99)
        fade = min(1.0, (DURATION - t) / 0.025)
        samples.extend(struct.pack("<h", round(32767 * notes * fade)))
    with wave.open(str(out), "wb") as stream:
        stream.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        stream.writeframes(samples)


if __name__ == "__main__":
    main()
