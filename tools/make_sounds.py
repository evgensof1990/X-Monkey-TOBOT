#!/usr/bin/env python3
"""Создаёт звуковые эффекты для игры (музыку делает tools/make_music.py).
Запуск: python3 tools/make_sounds.py  (нужен только Python 3, без библиотек).
Файлы появляются в assets/sfx/."""
import math, os, random, struct, wave

RATE = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sfx")
random.seed(42)


def save(name, samples, rate=RATE):
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s)) * 30000)) for s in samples))


def env(i, n, a=0.01, r=1.0):
    t = i / RATE
    att = min(1.0, t / a) if a > 0 else 1.0
    return att * (1 - i / n) ** r


def tone(f0, f1, dur, kind="sq", vol=0.6, r=1.5, noise=0.0):
    n = int(dur * RATE)
    out, ph = [], 0.0
    for i in range(n):
        f = f0 + (f1 - f0) * i / n
        ph += f / RATE
        if kind == "sq":
            s = 1.0 if (ph % 1) < 0.5 else -1.0
        elif kind == "tri":
            s = 4 * abs((ph % 1) - 0.5) - 1
        elif kind == "saw":
            s = 2 * (ph % 1) - 1
        else:
            s = math.sin(2 * math.pi * ph)
        if noise:
            s = s * (1 - noise) + random.uniform(-1, 1) * noise
        out.append(s * vol * env(i, n, 0.003, r))
    return out


def noise(dur, vol=0.6, r=2.0, lp=0.5):
    n = int(dur * RATE)
    out, prev = [], 0.0
    for i in range(n):
        prev = prev * lp + random.uniform(-1, 1) * (1 - lp)
        out.append(prev * vol * 2 * env(i, n, 0.002, r))
    return out


def mix(*parts):
    n = max(len(p) for p in parts)
    return [sum(p[i] for p in parts if i < len(p)) for i in range(n)]


def make_sfx():
    save("punch", mix(noise(0.12, 0.7, 3, 0.6), tone(220, 80, 0.1, "sin", 0.6)))
    save("punch2", mix(noise(0.14, 0.6, 3, 0.7), tone(180, 60, 0.12, "sin", 0.6)))
    save("kick", mix(noise(0.18, 0.7, 2.5, 0.75), tone(140, 45, 0.18, "sin", 0.8)))
    save("hit", mix(noise(0.1, 0.8, 2, 0.3), tone(600, 200, 0.08, "sq", 0.25)))
    save("jump", tone(250, 700, 0.18, "sq", 0.3, 1.0))
    save("land", mix(noise(0.08, 0.4, 3, 0.85), tone(90, 50, 0.08, "sin", 0.5)))
    save("transform", tone(300, 1200, 0.12, "sq", 0.25, 0.5) + tone(1200, 600, 0.06, "sq", 0.2) + tone(600, 1500, 0.14, "tri", 0.3))
    save("engine", tone(70, 85, 0.35, "saw", 0.35, 0.3, noise=0.2))
    save("super", tone(200, 1600, 0.5, "sq", 0.3, 0.3) + tone(1600, 1600, 0.2, "tri", 0.35, 2))
    save("energy", tone(400, 900, 0.6, "saw", 0.25, 0.6, noise=0.15))
    save("whoosh", noise(0.3, 0.5, 1.2, 0.9))
    save("boom", mix(noise(0.6, 0.9, 2.5, 0.92), tone(110, 30, 0.5, "sin", 0.9)))
    save("ko", tone(500, 120, 0.5, "sq", 0.35, 1.2))
    save("monkey", tone(900, 1400, 0.07, "sq", 0.25, 0.5) + tone(1400, 800, 0.07, "sq", 0.25) + tone(1000, 1500, 0.09, "sq", 0.25))
    save("roar", mix(tone(90, 60, 1.0, "saw", 0.5, 1.2, noise=0.45), noise(1.0, 0.4, 1.5, 0.8)))
    save("select", tone(880, 880, 0.05, "sq", 0.2))
    save("confirm", tone(660, 660, 0.06, "sq", 0.25) + tone(990, 990, 0.1, "sq", 0.25))
    save("hurt", tone(300, 150, 0.15, "sq", 0.3, 1.0, noise=0.3))
    laugh = []
    for k in range(6):
        laugh += tone(700 + k * 30, 500, 0.08, "sq", 0.22) + [0.0] * 600
    save("tickle", laugh)
    win = []
    for f in [523, 659, 784, 1046, 784, 1046]:
        win += tone(f, f, 0.13, "sq", 0.25, 0.7)
    save("win", win)
    save("spawn", tone(200, 400, 0.15, "tri", 0.3))


def make_skid():
    """Визг шин при заносе: дрожащий свист + шипение."""
    n = int(0.4 * RATE)
    rnd = random.Random(7)
    out, ph, prev = [], 0.0, 0.0
    for i in range(n):
        t = i / RATE
        f = 980 + 60 * math.sin(2 * math.pi * 23 * t) + 40 * math.sin(2 * math.pi * 7 * t)
        ph += f / RATE
        prev = prev * 0.3 + rnd.uniform(-1, 1) * 0.7
        e = min(1.0, t / 0.03) * min(1.0, (n - i) / (0.12 * RATE))
        out.append((math.sin(2 * math.pi * ph) * 0.22 + prev * 0.18) * e)
    save("skid", out)


if __name__ == "__main__":
    make_sfx()
    make_skid()
    print("готово:", sorted(os.listdir(OUT)))
