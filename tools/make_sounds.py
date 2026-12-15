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


def make_weapons():
    """Оружие, бонусы и звуки раундов 6–7 (город и подводный мир)."""
    save("blaster", mix(tone(1400, 500, 0.11, "sq", 0.22, 1.2), noise(0.06, 0.2, 3, 0.4)))
    save("rocket", mix(noise(0.45, 0.45, 1.2, 0.8), tone(180, 420, 0.4, "saw", 0.18, 0.8)))
    save("laser", tone(2400, 900, 0.2, "sin", 0.35, 0.8) + tone(900, 1800, 0.08, "sin", 0.2))
    save("plasma", mix(tone(140, 520, 0.35, "saw", 0.3, 0.7, noise=0.1), tone(70, 260, 0.35, "sin", 0.4, 0.9)))
    save("freeze", mix(tone(3000, 2200, 0.35, "sin", 0.15, 0.6), tone(3600, 2600, 0.35, "tri", 0.1, 0.8), noise(0.35, 0.12, 1.5, 0.2)))
    save("bubble", tone(300, 900, 0.07, "sin", 0.4, 0.6) + tone(500, 1200, 0.06, "sin", 0.35, 0.6) + tone(400, 1000, 0.08, "sin", 0.3, 0.8))
    save("sonic", mix(tone(90, 40, 0.5, "sin", 0.6, 1.0), tone(400, 120, 0.4, "tri", 0.2, 1.2)))
    save("zap", mix(noise(0.25, 0.5, 1.5, 0.1), tone(1800, 600, 0.25, "sq", 0.15, 1.0, noise=0.5)))
    save("powerup", tone(400, 400, 0.06, "sq", 0.2) + tone(600, 600, 0.06, "sq", 0.2) + tone(800, 800, 0.06, "sq", 0.2) + tone(1200, 1200, 0.14, "tri", 0.28, 1.0))
    save("coin", tone(1320, 1320, 0.05, "sq", 0.18) + tone(1760, 1760, 0.14, "sq", 0.18, 1.6))
    save("horn", mix(tone(440, 440, 0.3, "saw", 0.18, 0.3), tone(554, 554, 0.3, "saw", 0.14, 0.3)))
    save("splash", mix(noise(0.5, 0.6, 1.5, 0.55), tone(600, 200, 0.2, "sin", 0.2)))
    save("sonar", tone(1500, 1500, 0.6, "sin", 0.35, 2.5))
    save("alarm", tone(700, 1000, 0.25, "sq", 0.18, 0.2) + tone(1000, 700, 0.25, "sq", 0.18, 0.2) + tone(700, 1000, 0.25, "sq", 0.18, 0.4))
    save("assemble", tone(120, 240, 0.25, "saw", 0.3, 0.3, noise=0.2) + mix(noise(0.15, 0.6, 2, 0.6), tone(80, 40, 0.15, "sin", 0.7))
         + tone(240, 480, 0.25, "saw", 0.3, 0.3, noise=0.2) + mix(noise(0.15, 0.6, 2, 0.6), tone(80, 40, 0.15, "sin", 0.7))
         + tone(300, 1800, 0.5, "sq", 0.25, 0.4) + tone(1800, 1800, 0.3, "tri", 0.3, 2))


if __name__ == "__main__":
    make_sfx()
    make_skid()
    make_weapons()
    print("готово:", sorted(os.listdir(OUT)))
