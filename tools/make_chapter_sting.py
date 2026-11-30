"""Increment 35: the chapter card's sound, a low brass sting, made here (no
outside sound, so nothing to license). A minor chord swells in on a soft
sawtooth through a closing low-pass, then rings away.

    python3 tools/make_chapter_sting.py   ->  assets/audio/chapter_sting.wav
"""
import math, struct, wave

RATE = 44100
LENGTH = 2.6
# D2, A2, D3, F3: a low D minor
NOTES = [73.42, 110.0, 146.83, 174.61]
GAINS = [0.5, 0.36, 0.3, 0.2]


def saw(phase: float) -> float:
    return 2.0 * (phase - math.floor(phase + 0.5))


def main() -> None:
    n = int(RATE * LENGTH)
    out = []
    lp = 0.0
    for i in range(n):
        t = i / RATE
        # Swell in over 0.18 s, hold, ring away
        env = min(1.0, t / 0.18) * math.exp(-max(0.0, t - 0.35) * 1.6)
        v = 0.0
        for f, g in zip(NOTES, GAINS):
            vib = 1.0 + 0.003 * math.sin(2 * math.pi * 5.2 * t)
            v += g * (0.7 * saw(f * vib * t) + 0.3 * saw(f * 1.003 * t))
        # A low-pass that closes as it rings: brass going soft
        cutoff = 1800.0 * math.exp(-t * 1.1) + 260.0
        a = 1.0 - math.exp(-2 * math.pi * cutoff / RATE)
        lp += a * (v - lp)
        out.append(lp * env * 0.42)
    peak = max(abs(x) for x in out) or 1.0
    with wave.open("assets/audio/chapter_sting.wav", "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(x / peak * 0.8 * 32767)) for x in out))


if __name__ == "__main__":
    main()
