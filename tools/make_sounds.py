#!/usr/bin/env python3
"""Vygeneruje zvuky robota a ambient (WAV, 22 kHz, mono).

Spustenie z koreňa projektu:  python tools/make_sounds.py
Potrebuje:                    pip install numpy
Robotický charakter dáva bitcrush (zníženie bitov a vzorkovania), ako navrhuje analýza.
"""
import os
import wave

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SFX = os.path.join(ROOT, "audio", "sfx")
MUSIC = os.path.join(ROOT, "audio", "music")
RATE = 22050
rng = np.random.default_rng(101)


def t_axis(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def envelope(n, attack=0.005, power=2.0):
    t = np.linspace(0, 1, n)
    env = (1 - t) ** power
    a = max(1, int(attack * RATE))
    env[:a] *= np.linspace(0, 1, a)
    return env


def sweep(seconds, f0, f1, shape="sine"):
    t = t_axis(seconds)
    freq = np.linspace(f0, f1, t.size)
    phase = np.cumsum(freq) / RATE
    if shape == "square":
        return np.sign(np.sin(2 * np.pi * phase))
    if shape == "saw":
        return 2 * (phase % 1) - 1
    return np.sin(2 * np.pi * phase)


def noise(seconds):
    return rng.uniform(-1, 1, int(seconds * RATE))


def bitcrush(x, bits=5, hold=3):
    steps = 2 ** bits
    x = np.round(x * steps) / steps
    return np.repeat(x[::hold], hold)[: x.size]


def echo(x, delay=0.09, decay=0.35, repeats=3):
    d = int(delay * RATE)
    out = np.zeros(x.size + d * repeats)
    out[: x.size] += x
    for r in range(1, repeats + 1):
        out[d * r: d * r + x.size] += x * decay ** r
    return out


def pad(x, seconds):
    return np.concatenate([x, np.zeros(int(seconds * RATE))])


def save(name, x, folder=SFX):
    x = np.asarray(x, dtype=float)
    peak = np.max(np.abs(x)) or 1.0
    x = np.clip(x / peak * 0.85, -1, 1)
    with wave.open(os.path.join(folder, name + ".wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((x * 32000).astype("<i2").tobytes())


def beeps(freqs, length=0.06, gap=0.02):
    """Robotický "hlas": krátke pípnutia s bitcrushom."""
    parts = []
    for f in freqs:
        tone = sweep(length, f, f * 1.05, "square") * envelope(int(length * RATE), power=0.6) * 0.5
        parts += [tone, np.zeros(int(gap * RATE))]
    return bitcrush(np.concatenate(parts), 4, 4)


def ambient(seconds, base, pulse=0.0):
    """Temný hukot stanice. Frekvencie sú celé násobky dĺžky, takže slučka nemá šev."""
    t = t_axis(seconds)
    out = np.zeros(t.size)
    for mult, gain, lfo in ((1, 1.0, 1), (1.5, 0.4, 2), (2.01, 0.25, 3), (3, 0.12, 1)):
        f = round(base * mult * seconds) / seconds
        out += np.sin(2 * np.pi * f * t) * gain * (0.65 + 0.35 * np.sin(2 * np.pi * lfo * t / seconds))
    hiss = np.convolve(noise(seconds), np.ones(40) / 40, mode="same") * 0.5
    out += hiss
    if pulse:
        beat = (t * pulse) % 1
        out *= 0.75 + 0.5 * np.clip(1 - beat * 5, 0, 1)
    return out


def main():
    os.makedirs(SFX, exist_ok=True)
    os.makedirs(MUSIC, exist_ok=True)

    shot = sweep(0.22, 1400, 160, "saw") * envelope(int(0.22 * RATE)) + noise(0.22) * envelope(int(0.22 * RATE), power=6) * 0.5
    save("shot", echo(bitcrush(shot, 6, 2)))

    buzz = sweep(0.45, 92, 70, "saw") * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 31 * t_axis(0.45))))
    save("bzzt", bitcrush(buzz * envelope(buzz.size, power=0.8), 4, 3))

    crackle = noise(0.35) * (rng.uniform(0, 1, int(0.35 * RATE)) > 0.93) * envelope(int(0.35 * RATE), power=1.5)
    save("spark", echo(crackle, 0.05, 0.3, 2))

    save("enemy_break", echo(bitcrush(sweep(0.5, 900, 40, "square") * envelope(int(0.5 * RATE), power=1.2) + noise(0.5) * 0.3 * envelope(int(0.5 * RATE), power=3), 4, 3)))
    save("enemy_glitch", bitcrush(np.concatenate([sweep(0.07, f, f * 0.7, "square") for f in (300, 900, 200, 1200, 500)]), 3, 5))
    save("enemy_step", sweep(0.08, 140, 60) * envelope(int(0.08 * RATE)) + noise(0.08) * 0.2 * envelope(int(0.08 * RATE), power=4))
    save("step", sweep(0.07, 110, 55) * envelope(int(0.07 * RATE)) * 0.7)

    charge = sweep(0.7, 120, 1600, "saw") * np.linspace(0.2, 1, int(0.7 * RATE))
    save("ult_charge", bitcrush(charge, 6, 2))
    blast = sweep(1.1, 600, 30, "saw") * envelope(int(1.1 * RATE), power=1.2) + noise(1.1) * envelope(int(1.1 * RATE), power=2.5)
    save("ult_blast", echo(blast, 0.12, 0.4, 3))
    save("ult_ready", beeps([660, 880, 1320], 0.07, 0.03))

    save("key", sweep(0.02, 1800, 1500, "square") * envelope(int(0.02 * RATE)) * 0.4)
    save("ui_move", beeps([520], 0.04))
    save("ui_select", beeps([520, 780], 0.05))
    save("voice", beeps([440, 660, 330, 550, 440], 0.05, 0.015))
    save("correct", beeps([700, 1050], 0.05, 0.01))
    save("win", echo(beeps([392, 523, 659, 784, 1046], 0.12, 0.02)))
    save("lose", echo(bitcrush(sweep(1.2, 440, 40, "square") * envelope(int(1.2 * RATE), power=0.7), 3, 6)))

    save("menu", ambient(12.0, 55.0), MUSIC)
    save("level", ambient(12.0, 41.2), MUSIC)

    # Koniec levelu: dvere, výťah a hodnotenie (na konci, aby sa nezmenili staršie zvuky).
    hiss = noise(0.7) * envelope(int(0.7 * RATE), power=1.4) * 0.35
    clank = pad(sweep(0.18, 160, 50, "square") * envelope(int(0.18 * RATE), power=1.5), 0.6)[:hiss.size]
    save("door", bitcrush(hiss + np.roll(clank, int(0.5 * RATE)), 6, 2))
    n = int(2.6 * RATE)
    rumble = sweep(2.6, 46, 38, "saw") * 0.6 + noise(2.6) * 0.18
    save("lift", bitcrush(rumble * np.minimum(1, np.minimum(np.linspace(0, 6, n), np.linspace(4, 0, n))), 5, 3))
    save("tick", beeps([1250], 0.03))
    save("rank", echo(bitcrush(sweep(0.45, 260, 50, "square") * envelope(int(0.45 * RATE), power=0.9) + noise(0.45) * envelope(int(0.45 * RATE), power=3) * 0.5, 5, 2), 0.1, 0.4, 2))
    print("Zvuky vygenerované.")


if __name__ == "__main__":
    main()
