#!/usr/bin/env python3
"""Бесшовные звуки моторов, гудков и ударов для «Транспорта». Нужен numpy."""
import os, wave
import numpy as np

R = 32000
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "sfx")
rng = np.random.default_rng(3)


def save(n, x, vol=0.8):
    x = x / (np.abs(x).max() + 1e-9) * vol
    with wave.open(f"{OUT}/{n}.wav", "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R)
        w.writeframes((x * 32000).astype("<i2").tobytes())


def pnoise(n, lo, hi, slope=0.5):
    """Периодический шум в полосе частот (зацикливается без щелчка)."""
    f = np.fft.rfftfreq(n, 1 / R)
    a = np.where((f > lo) & (f < hi), 1 / np.maximum(f, 20) ** slope, 0)
    x = np.fft.irfft(a * np.exp(2j * np.pi * rng.random(len(f))), n)
    return x / np.abs(x).max()


def motor(name, base, cyl, harm, noise, dur=1.0, rough=0.15, slope=1.0):
    n = int(R * dur)
    t = np.arange(n) / R
    k0 = round(base * dur) / dur           # целое число циклов — без шва
    x = np.zeros(n)
    for h in range(1, harm):
        sub = 1.0 if h % cyl == 0 else 0.35
        x += sub / h ** slope * np.sin(2 * np.pi * k0 * h * t + rng.random() * 6.28)
    am = 1 + rough * np.sin(2 * np.pi * k0 * t) + rough * 0.6 * pnoise(n, 2, 30)
    x = np.tanh(x * am * 1.3)
    x += noise * pnoise(n, 60, 3000) * (0.6 + 0.4 * np.abs(np.sin(np.pi * k0 * t)))
    save(name, x)


motor("car", 46, 2, 26, 0.35)
motor("diesel", 27, 3, 40, 0.6, 1.2, 0.35, 0.9)
motor("boat", 38, 2, 30, 0.7, 1.0, 0.3)
n = R; t = np.arange(n) / R
save("electric", np.sin(2*np.pi*310*t) + .5*np.sin(2*np.pi*620*t) + .3*np.sin(2*np.pi*934*t) + .25*pnoise(n, 100, 1500), .5)
n = 2 * R; t = np.arange(n) / R
save("jet", pnoise(n, 80, 5000, .6) + .22*np.sin(2*np.pi*1180*t) + .12*np.sin(2*np.pi*1770*t) + .5*pnoise(n, 30, 200))
blade = np.abs(np.sin(2*np.pi*34*t/2)) ** 6
save("prop", pnoise(n, 60, 2500)*(.4+blade) + sum(np.sin(2*np.pi*34*h*t)/h for h in range(1, 14)) * .5)
chop = np.maximum(0, np.sin(2*np.pi*11*t)) ** 5
save("rotor", pnoise(n, 40, 900) * (.18 + 1.6*chop) + .25*pnoise(n, 600, 4000, .2) + .3*chop*np.sin(2*np.pi*66*t))
n = R // 2; t = np.arange(n) / R
save("beep", np.tanh(2.5*(np.sin(2*np.pi*420*t) + np.sin(2*np.pi*528*t) + .4*np.sin(2*np.pi*840*t))), .6)
n = R; t = np.arange(n) / R
save("bighorn", np.tanh(3*(np.sin(2*np.pi*110*t) + .8*np.sin(2*np.pi*138*t) + .6*np.sin(2*np.pi*220*t))) + .1*pnoise(n, 200, 3000), .8)
save("trainhorn", np.tanh(1.6*sum(np.sin(2*np.pi*f*t + f) + .5*np.sin(4*np.pi*f*t) for f in (311, 370, 415, 494))) + .12*pnoise(n, 500, 4000), .8)
n = 2 * R; t = np.arange(n) / R
ph = 2*np.pi*np.cumsum(700 + 350*np.sin(2*np.pi*.5*t)) / R
ph *= round(ph[-1]/(2*np.pi)) * 2*np.pi / ph[-1]
save("siren", np.tanh(2*np.sin(ph)) + .2*np.sin(2*ph), .55)
# удар: хруст металла, звон, бьющееся стекло
n = int(1.3 * R); t = np.arange(n) / R
x = pnoise(n, 40, 2500, .7) * np.exp(-t*9) * 1.5 + np.sin(2*np.pi*62*t) * np.exp(-t*14)
for _ in range(16):
    f = rng.uniform(300, 2600); s = int(rng.uniform(0, .22) * R)
    e = np.exp(-(t[:n-s]) * rng.uniform(9, 28))
    x[s:] += .16 * np.sin(2*np.pi*f*t[:n-s]) * e
for _ in range(60):
    f = rng.uniform(3000, 9000); s = int(rng.uniform(.04, .8) * R)
    x[s:] += .05 * np.sin(2*np.pi*f*t[:n-s]) * np.exp(-t[:n-s]*60)
save("crash", x * np.minimum(1, t*900), .95)
n = int(1.4 * R); t = np.arange(n) / R
save("servo", (np.sin(2*np.pi*(95*t + 30*t*t)) + .5*np.sin(4*np.pi*(95*t+30*t*t)) + .6*pnoise(n, 200, 2500)) * np.minimum(1, t*8) * np.minimum(1, (1.4-t)*6), .55)
