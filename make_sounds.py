"""Synthesises the desktop's weather sounds into ~/.config/quickshell/sounds/.

The loops are built in the frequency domain, so their end joins their start exactly.
"""
import os
import wave

import numpy as np

RATE = 44100
OUT = os.path.expanduser("~/.config/quickshell/sounds")
rng = np.random.default_rng(7)


def noise(seconds, shape):
    """Periodic noise whose spectrum is shape(frequency)."""
    n = int(RATE * seconds)
    f = np.fft.rfftfreq(n, 1 / RATE)
    spectrum = shape(np.maximum(f, 1)) * np.exp(2j * np.pi * rng.random(len(f)))
    spectrum[0] = 0
    x = np.fft.irfft(spectrum, n)
    return x / np.std(x)


def band(low, high, tilt=0.0):
    return lambda f: f ** -tilt / (1 + (low / f) ** 4) / (1 + (f / high) ** 4)


def save(name, x, peak):
    x = x / np.max(np.abs(x)) * peak
    with wave.open(f"{OUT}/{name}.wav", "wb") as w:
        w.setnchannels(x.ndim)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def rain():
    x = noise(12, band(500, 7000, 0.4)) * 0.8
    n = len(x)
    # single drops close by: tiny decaying pings, wrapped around the loop end
    for _ in range(900):
        length = int(RATE * rng.uniform(0.004, 0.018))
        t = np.arange(length) / RATE
        ping = np.sin(2 * np.pi * rng.uniform(900, 4200) * t) * np.exp(-t * rng.uniform(250, 600))
        at = (rng.integers(n) + np.arange(length)) % n
        x[at] += ping * rng.uniform(0.8, 3.5) ** 1.2
    return x


def thunder():
    x = noise(7, band(25, 160, 0.7))
    t = np.arange(len(x)) / RATE
    rolls = sum(a * np.exp(-((t - c) / w) ** 2) for a, c, w in
                [(1.0, 0.25, 0.18), (0.7, 1.1, 0.4), (0.5, 2.3, 0.7), (0.25, 4.0, 1.1)])
    crack = noise(7, band(200, 1800, 0.3)) * np.exp(-((t - 0.12) / 0.07) ** 2)
    fade = np.clip(t / 0.03, 0, 1) * np.clip((7 - t) / 1.5, 0, 1)
    return (x * rolls + 0.25 * crack) * fade


os.makedirs(OUT, exist_ok=True)
save("rain", rain(), 0.7)
save("thunder", thunder(), 0.9)
