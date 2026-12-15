#!/usr/bin/env python3
"""Музыка для X-Monkey & TOBOT: собственные мелодии, синтез на numpy.

Каждая дорожка: стерео, барабаны, бас, аккорды-пэд, арпеджио, ведущая мелодия,
эхо и реверберация. Дорожки зациклены без щелчка (реверберация «заворачивается»
в начало). Результат: assets/music/<имя>.ogg (нужен ffmpeg с libvorbis).

Запуск:  python3 tools/make_music.py
"""
import os
import subprocess
import tempfile
import wave

import numpy as np

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "music")
RNG = np.random.default_rng(7)

NOTE = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5, "F#": 6,
        "Gb": 6, "G": 7, "G#": 8, "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}


def midi(name):
    return NOTE[name[:-1]] + 12 * (int(name[-1]) + 1)


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def chord_notes(ch, octave=3):
    """'Am' -> midi-ноты трезвучия от корня в заданной октаве."""
    minor = ch.endswith("m")
    root = ch[:-1] if minor else ch
    r = NOTE[root] + 12 * (octave + 1)
    return [r, r + (3 if minor else 4), r + 7]


# ---------------------------------------------------------------- синтез

def osc(freq, n, kind="saw", cutoff=4000.0, kmax=48):
    """Аддитивный осциллятор с «фильтром»: гармоники выше cutoff затухают."""
    freq = np.broadcast_to(np.asarray(freq, dtype=np.float64), (n,))
    phase = 2 * np.pi * np.cumsum(freq) / SR
    f0 = float(freq.mean())
    cutoff = np.asarray(cutoff, dtype=np.float64)
    out = np.zeros(n)
    top = int(min(kmax, 16000 / max(f0, 20)))
    for k in range(1, max(top, 1) + 1):
        if kind == "sq" and k % 2 == 0:
            continue
        w = 1.0 / k
        lp = 1.0 / np.sqrt(1.0 + (k * f0 / cutoff) ** 4)
        if np.max(lp) < 0.003:
            break
        out += np.sin(k * phase) * w * lp
    return out


def adsr(n, a=0.005, d=0.1, s=0.7, r=0.05):
    t = np.arange(n) / SR
    dur = n / SR
    e = np.where(t < a, t / max(a, 1e-4), s + (1 - s) * np.exp(-(t - a) / max(d, 1e-4)))
    rel = np.clip((dur - t) / max(r, 1e-4), 0, 1)
    return e * rel


def bass(f, dur, bright=1.0):
    n = int(dur * SR)
    t = np.arange(n) / SR
    fc = 160 + 1700 * bright * np.exp(-t / 0.07)
    s = osc(f, n, "saw", fc, 40) * 0.8 + np.sin(2 * np.pi * f * t) * 0.6
    return np.tanh(s * 1.4) * adsr(n, 0.004, 0.15, 0.75, 0.03)


def pluck(f, dur, bright=1.0):
    n = int(min(dur, 0.6) * SR)
    t = np.arange(n) / SR
    fc = 400 + 5200 * bright * np.exp(-t / 0.045)
    return osc(f, n, "saw", fc, 36) * np.exp(-t / 0.22) * adsr(n, 0.002, 1, 1, 0.02)


def pad(f, dur, fc=1400.0):
    n = int(dur * SR)
    out = np.zeros(n)
    for cents in (-9, 0, 8):
        out += osc(f * 2 ** (cents / 1200), n, "saw", fc, 24)
    return out / 3 * adsr(n, 0.25, 0.6, 0.85, 0.35)


def lead(f, dur, kind="sq"):
    n = int(dur * SR)
    t = np.arange(n) / SR
    vib = 1 + 0.0045 * np.sin(2 * np.pi * 5.6 * t) * np.clip((t - 0.12) / 0.2, 0, 1)
    fc = 2600 + 2600 * np.exp(-t / 0.12)
    if kind == "soft":
        # мягкий «флейтовый» голос: мало гармоник, без резкой атаки
        a = osc(f * vib, n, "sq", 900 + 500 * np.exp(-t / 0.2), 12)
        b = osc(f * vib * 1.003, n, "sq", 700, 8)
        return (a * 0.65 + b * 0.35) * adsr(n, 0.03, 0.3, 0.75, 0.12)
    a = osc(f * vib, n, kind, fc, 30)
    b = osc(f * vib * 1.004, n, "saw", fc, 30)
    return (a * 0.6 + b * 0.4) * adsr(n, 0.006, 0.2, 0.8, 0.06)


def hp_noise(n, order=2):
    x = RNG.standard_normal(n + order)
    for _ in range(order):
        x = np.diff(x)
    return x[:n] / (2 ** order) * 2


def kick(gain=1.0):
    n = int(0.45 * SR)
    t = np.arange(n) / SR
    f = 44 + 120 * np.exp(-t / 0.028)
    s = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.3)
    s[: int(0.004 * SR)] += RNG.standard_normal(int(0.004 * SR)) * 0.4
    return np.tanh(s * 1.6) * gain


def snare(gain=1.0):
    n = int(0.3 * SR)
    t = np.arange(n) / SR
    nz = np.convolve(hp_noise(n, 1), np.ones(3) / 3, "same")
    body = np.sin(2 * np.pi * 185 * t) * np.exp(-t / 0.05)
    return (nz * np.exp(-t / 0.11) * 0.9 + body * 0.6) * gain


def hat(open_=False, gain=1.0):
    n = int((0.35 if open_ else 0.06) * SR)
    t = np.arange(n) / SR
    return hp_noise(n, 2) * np.exp(-t / (0.11 if open_ else 0.018)) * 0.5 * gain


def crash(gain=1.0):
    n = int(2.2 * SR)
    t = np.arange(n) / SR
    return hp_noise(n, 2) * np.exp(-t / 0.8) * 0.45 * gain


def clank(gain=1.0):
    """Металлический удар заводского цеха (для второго уровня)."""
    n = int(0.5 * SR)
    t = np.arange(n) / SR
    s = sum(np.sin(2 * np.pi * f * t) * np.exp(-t / d)
            for f, d in ((523, 0.25), (1187, 0.12), (1733, 0.08), (2851, 0.05)))
    return s * 0.25 * gain


def tom(f, gain=1.0):
    n = int(0.3 * SR)
    t = np.arange(n) / SR
    ff = f * (1 + 0.6 * np.exp(-t / 0.04))
    return np.sin(2 * np.pi * np.cumsum(ff) / SR) * np.exp(-t / 0.14) * gain


# ---------------------------------------------------------------- микшер

class Mix:
    def __init__(self, seconds):
        self.n = int(seconds * SR)
        self.dry = np.zeros((2, self.n))
        self.duck = np.zeros((2, self.n))   # бас и пэд «приседают» под бочку
        self.send = np.zeros((2, self.n))   # в реверберацию
        self.echo = np.zeros((2, self.n))   # в эхо
        self.kicks = []

    def put(self, sig, t0, pan=0.0, gain=1.0, bus="dry", rev=0.0, echo=0.0):
        i0 = int(t0 * SR) % self.n
        idx = (np.arange(len(sig)) + i0) % self.n          # хвосты заворачиваются: петля без щелчка
        l, r = np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)
        for c, g in ((0, l), (1, r)):
            v = sig * g * gain * 1.414
            np.add.at(getattr(self, bus)[c], idx, v)
            if rev:
                np.add.at(self.send[c], idx, v * rev)
            if echo:
                np.add.at(self.echo[c], idx, v * echo)

    def render(self, beat):
        # сайдчейн
        env = np.ones(self.n)
        t = np.arange(int(0.25 * SR)) / SR
        dip = 1 - 0.55 * np.exp(-t / 0.09)
        for k in self.kicks:
            i0 = int(k * SR) % self.n
            idx = (np.arange(len(dip)) + i0) % self.n
            env[idx] = np.minimum(env[idx], dip)
        out = self.dry + self.duck * env
        # эхо: пунктирная восьмая, пинг-понг
        d = int(beat * 0.75 * SR)
        e = np.zeros_like(self.echo)
        for i in range(1, 5):
            src = np.roll(self.echo[(i + 1) % 2], d * i, axis=0)
            e[i % 2] += src * 0.5 ** i
        out += e
        self.send += e * 0.4
        # реверберация: свёртка с затухающим шумом (круговая — для бесшовной петли)
        ln = int(2.4 * SR)
        tt = np.arange(ln) / SR
        for c in range(2):
            ir = np.zeros(self.n)
            noise = RNG.standard_normal(ln) * np.exp(-tt / 0.5)
            k = np.hanning(28)
            noise = np.convolve(noise, k / k.sum(), "same")    # тёплый, не шипящий хвост
            noise[: int(0.015 * SR)] = 0
            ir[:ln] = noise / np.sqrt(np.sum(noise ** 2))
            out[c] += np.fft.irfft(np.fft.rfft(self.send[c]) * np.fft.rfft(ir), self.n) * 0.55
        out /= np.max(np.abs(out)) / 1.1
        out = np.tanh(out)                                     # мягкий лимитер
        out /= np.max(np.abs(out)) / 0.85
        return out


# ---------------------------------------------------------------- сочинение

DRUMS = {
    # 16 шестнадцатых: k — бочка, s — малый, h — хэт, o — открытый хэт, c — лязг
    "half":  ("k......k..k.....", "........s.......", "h.h.h.h.h.h.h.h.", "................"),
    "rock":  ("k.......k.k.....", "....s.......s...", "h.h.h.h.h.h.h.h.", "..............o."),
    "drive": ("k...k...k...k...", "....s.......s...", "hhh.hhh.hhh.hhh.", "..o...o...o...o."),
    "fact":  ("k.....k.k.....k.", "....s.......s...", "h.hh..h.h.hh..h.", "...c.......c...."),
    "break": ("k..k..k...k.....", "....s.......s..s", "hhhhhhhhhhhhhhhh", "......o.......o."),
    "heavy": ("k.k.....k.kk....", "....s.......s...", "h.h.h.h.h.h.h.h.", "..o.......o....."),
    "groove": ("k.......k..k....", "....s.......s...", "..h...h...h...h.", "................"),
    "march": ("k.....k.k.......", "....s.......s...", "h...h...h...h...", "..........o....."),
}

BASSLINES = {
    "octave": [(0, 0), (2, 12), (4, 0), (6, 12), (8, 0), (10, 12), (12, 0), (14, 12)],
    "pump":   [(i, 0) for i in range(0, 16, 2)],
    "synco":  [(0, 0), (3, 0), (6, 12), (8, 0), (11, 0), (14, 7)],
    "gallop": [(0, 0), (2, 0), (3, 0), (4, 12), (6, 0), (7, 0), (8, 0), (10, 0), (11, 0), (12, 12), (14, 7), (15, 0)],
    "slow":   [(0, 0), (6, 0), (8, 7), (12, 12)],
}


def parse_melody(text, bars):
    out, pos = [], 0
    for tok in text.split():
        name, _, ln = tok.partition("-")
        ln = int(ln or 1)
        if name != "r":
            out.append((pos, midi(name), ln))
        pos += ln
    assert pos == bars * 8, (pos, bars * 8, text[:40])
    return out


SONGS = {
    "music_title": dict(
        bpm=112, drums="half", bass="slow", arp="up", lead="sq",
        chords="C G Am F C G F G Am F C G F G C C",
        melody="""
            G4 C5 E5-2 G5-3 E5   D5-2 B4 D5 G5-3 r   A4 C5 E5-2 A5-2 G5 E5   F5-4 E5-2 C5-2
            G4 C5 E5-2 G5-2 C6-2   B5-2 A5 G5 D5-4   C5 D5 F5-2 A5-2 G5 F5   G5-6 r-2
            E5-2 A5-2 C6-3 B5   A5-2 F5-2 C5-4   E5 G5 C6-2 E6-3 D6   D6-2 B5-2 G5-4
            A5 G5 F5 A5 C6-2 A5-2   B5 A5 G5 B5 D6-4   C6-4 G5-2 E5-2   C6-6 r-2"""),
    "music_level": dict(
        bpm=138, drums="rock", bass="octave", arp="updown", lead="sq",
        chords="Am F C G Am F C G Dm Am F E Dm Am F E",
        melody="""
            A4 r C5 E5 r A5 G5 E5   F5-2 E5 C5 r A4 C5 r   G4 r C5 E5 r G5 F5 E5   D5-3 B4 D5 G5-3
            A4 r C5 E5 r A5 B5 C6   C6-2 A5 F5 r C6 B5 A5   G5-2 E5 C5 r E5 G5 C6   B5-4 D6-2 B5-2
            D5-2 F5-2 A5-3 G5   E5-2 C5-2 A4-4   F5 E5 F5 A5 C6-2 A5-2   G#5-4 B5-2 E5-2
            D5 F5 A5 D6-2 C6 A5 F5   E5-2 A5-2 C6-2 B5 A5   A5 G5 F5 E5 D5 C5 B4 C5   E5-4 G#5-2 B5-2"""),
    # Уровень 2: спокойнее и разнообразнее — куплет, припев, «провал» без барабанов.
    "music_level2": dict(
        bpm=116, drums="groove", bass="slow", arp="8th", lead="soft", passes=3,
        form="iaagdbbagbbd",
        chords="Dm Bb F C Dm Bb Gm A Bb C Am Dm Gm C F A",
        melody="""
            A4-2 D5-2 F5-3 E5   D5-6 r-2   C5-2 F5-2 A5-3 G5   E5-4 G5-2 E5-2
            F5-2 E5-2 D5-2 A5-2   F5-6 D5-2   G5-2 Bb5-2 D6-2 C6 Bb5   A5-6 r-2
            r-2 F5 G5 Bb5-2 D6-2   C6-3 Bb5 A5-2 G5-2   E5-2 A5-2 C6-3 B5   A5-6 r-2
            G5 A5 Bb5-2 D6-2 Bb5-2   C6-2 E6-2 G5-4   A5-2 C6-2 F6-3 E6   C#6-4 E6-2 A5-2"""),
    "music_hover": dict(
        bpm=164, drums="break", bass="gallop", arp="updown", lead="saw",
        chords="Em C D B Em C D B C D Em Em C D B B",
        melody="""
            E5 G5 B5 E6-2 D6 B5 G5   E5-2 G5-2 C6-4   D6 C6 B5 A5 F#5-2 D5-2   D#5-4 F#5-2 B5-2
            E5 G5 B5 E6-2 F#6 G6 E6   G6-2 E6-2 C6-4   A5 B5 C6 D6 F#6-2 A6-2   B5-6 r-2
            G5-2 C6-2 E6-3 D6   F#6-2 D6-2 A5-4   B5 A5 G5 B5 E6-4   G6 F#6 E6 D6 B5-4
            C6-2 E6-2 G6-3 F#6   F#6-2 D6-2 A5-2 D6-2   D#6-2 F#6-2 B6-4   B6-4 F#6-2 D#6-2"""),
    # Уровень 3: эпичная, но не назойливая — длинные ноты, смена частей.
    "music_level3": dict(
        bpm=132, drums="march", bass="octave", arp="8th", lead="sq", passes=3,
        form="iabbgdabbgbd",
        chords="Em C G D Em C Am B C G D Em Am C B Em",
        melody="""
            E5-3 G5 B5-2 A5 G5   E5-4 r-2 C5 E5   D5-3 G5 B5-2 D6-2   A5-6 F#5-2
            E5-3 G5 B5-2 E6-2   D6 C6 B5 G5 E5-4   C6-2 B5-2 A5-2 E5-2   D#5-6 r-2
            r-2 C5 E5 G5-2 C6-2   B5-3 A5 G5-2 D5-2   F#5-2 A5-2 D6-3 C6   B5-6 r-2
            A5 B5 C6-2 E6-2 C6-2   G5-2 E5-2 C6-4   D#6-2 B5-2 F#5-2 A5-2   G5-4 E5-4"""),
    "music_boss": dict(
        bpm=150, drums="heavy", bass="gallop", arp="pulse", lead="saw",
        chords="Cm Cm Ab Bb Cm Cm Fm G Ab Bb Cm Cm Fm G Ab G",
        melody="""
            C5-2 C5 Eb5 r G5 F#5 G5   C6-3 Bb5 G5-4   Ab5-2 G5 Eb5 C5-2 Eb5 Ab5   Bb5-3 D6 F6-4
            C5-2 C5 Eb5 r G5 F#5 G5   Eb6-3 D6 C6-4   F5 Ab5 C6 F6-2 Eb6 C6 Ab5   B5-4 D6-2 G5-2
            C6 Eb6 C6 Ab5 Eb5-4   D6 F6 D6 Bb5 F5-4   G5 C6 Eb6 G6-2 F6 Eb6 D6   C6-6 r-2
            Ab5-2 F5-2 C6-2 Ab5-2   B5-2 G5-2 D6-2 B5-2   C6 Eb6 Ab6-2 G6 F6 Eb6 D6   B5-4 D6-2 G6-2"""),
    # Уровень 4: звёздная погоня — быстрая, светлая, «летящая».
    "music_level4": dict(
        bpm=146, drums="drive", bass="synco", arp="updown", lead="saw",
        chords="Em C G D Em C Am B C D G Em Am B C B",
        melody="""
            E5 G5 B5-2 E6-2 D6 B5   C6-3 B5 G5-4   D6 B5 G5 D5 G5-2 B5-2   A5-6 F#5-2
            E5 G5 B5-2 E6-2 G6 F#6   E6-2 C6-2 G5-4   A5 C6 E6-2 D6 C6 B5-2   D#6-4 B5-2 F#5-2
            G5-2 C6-2 E6-3 D6   F#6-2 D6-2 A5-4   B5 D6 G6-2 F#6 E6 D6-2   E6-6 r-2
            A5 B5 C6-2 E6-2 C6-2   B5-2 D#6-2 F#6-4   G6 F#6 E6 C6 E6-2 G6-2   F#6-4 D#6-2 B5-2"""),
    # Уровень 5: ледяная Антарктида — звонкая, прозрачная, с «провалами» без барабанов.
    "music_level5": dict(
        bpm=124, drums="groove", bass="slow", arp="8th", lead="sq", passes=3,
        form="iabbgdabbgbd",
        chords="Am F C G Am F Dm E F G Em Am Dm G E Am",
        melody="""
            A5-3 C6 E6-2 D6 C6   A5-4 r-2 E5 A5   G5-3 C6 E6-2 G6-2   D6-6 B5-2
            A5-3 C6 E6-2 A6-2   G6 F6 E6 C6 A5-4   F6-2 E6-2 D6-2 A5-2   G#5-6 r-2
            r-2 F5 A5 C6-2 F6-2   E6-3 D6 C6-2 G5-2   B5-2 E6-2 G6-3 F#6   E6-6 r-2
            D6 E6 F6-2 A6-2 F6-2   D6-2 B5-2 G5-4   G#5-2 B5-2 E6-2 D6 B5   A5-8"""),
    # Финальный босс: самая мощная и быстрая тема.
    "music_boss5": dict(
        bpm=156, drums="heavy", bass="gallop", arp="pulse", lead="saw",
        chords="Dm Dm Bb C Dm Dm Gm A Bb C Dm Dm Gm A Bb A",
        melody="""
            D5-2 D5 F5 r A5 G#5 A5   D6-3 C6 A5-4   Bb5-2 A5 F5 D5-2 F5 Bb5   C6-3 E6 G6-4
            D5-2 D5 F5 r A5 G#5 A5   F6-3 E6 D6-4   G5 Bb5 D6 G6-2 F6 D6 Bb5   C#6-4 E6-2 A5-2
            D6 F6 D6 Bb5 F5-4   E6 G6 E6 C6 G5-4   A5 D6 F6 A6-2 G6 F6 E6   D6-6 r-2
            Bb5-2 G5-2 D6-2 Bb5-2   C#6-2 A5-2 E6-2 C#6-2   D6 F6 Bb6-2 A6 G6 F6 E6   C#6-4 E6-2 A6-2"""),
    # Раунд 6: город Искроград — бодрая «уличная» тема.
    "music_level6": dict(
        bpm=128, drums="groove", bass="synco", arp="8th", lead="sq", passes=3,
        form="iabbgdabbgbd",
        chords="G Em C D G Em Am D C D Bm Em Am D G D",
        melody="""
            G5-2 B5 D6-2 B5 A5 G5   E5-3 G5 B5-4   C6-2 B5 A5 G5-2 E5-2   D5-4 F#5-2 A5-2
            G5-2 B5 D6-2 G6 F#6 E6   D6-3 B5 G5-4   A5 C6 E6-2 D6 C6 A5-2   F#5-4 A5-2 D6-2
            C6-2 E6-2 G6-3 E6   D6-2 B5-2 F#5-4   B5 D6 F#6-2 E6 D6 B5-2   E6-6 r-2
            A5 B5 C6-2 E6-2 C6-2   D6-2 F#6-2 A6-4   G6 F#6 E6 D6 B5-2 G5-2   A5-4 F#5-2 D5-2"""),
    # Босс раунда 6: кайдзю Громозавр.
    "music_boss6": dict(
        bpm=152, drums="heavy", bass="gallop", arp="pulse", lead="saw",
        chords="Em Em C D Em Em Am B C D Em Em Am B C B",
        melody="""
            E5-2 E5 G5 r B5 A#5 B5   E6-3 D6 B5-4   C6-2 B5 G5 E5-2 G5 C6   D6-3 F#6 A6-4
            E5-2 E5 G5 r B5 A#5 B5   G6-3 F#6 E6-4   A5 C6 E6 A6-2 G6 E6 C6   D#6-4 F#6-2 B5-2
            E6 G6 E6 C6 G5-4   F#6 A6 F#6 D6 A5-4   B5 E6 G6 B6-2 A6 G6 F#6   E6-6 r-2
            C6-2 A5-2 E6-2 C6-2   D#6-2 B5-2 F#6-2 D#6-2   E6 G6 C7-2 B6 A6 G6 F#6   D#6-4 F#6-2 B6-2"""),
    # Раунд 7: подводный мир — медленная, таинственная, «плывущая».
    "music_level7": dict(
        bpm=112, drums="groove", bass="slow", arp="updown", lead="sq", passes=3,
        form="iabbgdabbgbd",
        chords="Dm Bb F C Dm Bb Gm A Bb C Am Dm Gm C A Dm",
        melody="""
            D5-3 F5 A5-2 G5 F5   D5-4 r-2 A4 D5   C5-3 F5 A5-2 C6-2   G5-6 E5-2
            D5-3 F5 A5-2 D6-2   C6 Bb5 A5 F5 D5-4   Bb5-2 A5-2 G5-2 D5-2   C#5-6 r-2
            r-2 Bb4 D5 F5-2 Bb5-2   A5-3 G5 F5-2 C5-2   E5-2 A5-2 C6-3 B5   A5-6 r-2
            G5 A5 Bb5-2 D6-2 Bb5-2   G5-2 E5-2 C5-4   C#5-2 E5-2 A5-2 G5 E5   D5-8"""),
    # Финальный босс игры: Древний Глубинный Царь.
    "music_boss7": dict(
        bpm=160, drums="heavy", bass="gallop", arp="pulse", lead="saw",
        chords="Am Am F G Am Am Dm E F G Am Am Dm E F E",
        melody="""
            A4-2 A4 C5 r E5 D#5 E5   A5-3 G5 E5-4   F5-2 E5 C5 A4-2 C5 F5   G5-3 B5 D6-4
            A4-2 A4 C5 r E5 D#5 E5   C6-3 B5 A5-4   D5 F5 A5 D6-2 C6 A5 F5   G#5-4 B5-2 E5-2
            A5 C6 A5 F5 C5-4   B5 D6 B5 G5 D5-4   E5 A5 C6 E6-2 D6 C6 B5   A5-6 r-2
            F5-2 D5-2 A5-2 F5-2   G#5-2 E5-2 B5-2 G#5-2   A5 C6 F6-2 E6 D6 C6 B5   G#5-4 B5-2 E6-2"""),
}


def compose(name, song):
    beat = 60.0 / song["bpm"]
    six = beat / 4
    chords = song["chords"].split()
    bars = len(chords)
    bar = beat * 4
    passes = song.get("passes", 2)
    form = song.get("form", "")
    total = bars * bar * passes
    mx = Mix(total)
    mel = parse_melody(song["melody"], bars)
    kk, ss, hh, xx = DRUMS[song["drums"]]
    print(f"  {name}: {song['bpm']} bpm, {bars * passes} тактов, {total:.1f} c")

    for p in range(passes):
        for b, ch in enumerate(chords):
            t0 = (p * bars + b) * bar
            notes = chord_notes(ch, 3)
            intro = p == 0 and b < 2
            sec = form[(p * bars + b) // 4] if form else ("b" if p else "a")
            if form:
                intro = sec == "i"
            calm = sec == "d"                  # «провал»: без барабанов и арпеджио
            # барабаны
            if b % 8 == 0 and not intro and not calm:
                mx.put(crash(), t0, 0.3, 0.4, rev=0.3)
            fill = b % 8 == 7 and not calm
            if form and (p * bars + b) % 4 == 3 and sec != "d":
                nxt = form[min(len(form) - 1, (p * bars + b + 1) // 4)]
                fill = nxt != sec or b % 8 == 7
            for i in range(16):
                if calm:
                    break
                t = t0 + i * six
                if kk[i] == "k" and not (fill and i >= 12):
                    mx.put(kick(), t, 0, 0.95)
                    mx.kicks.append(t)
                if intro:
                    continue
                if ss[i] == "s":
                    mx.put(snare(), t, 0.05, 0.55, rev=0.25)
                if hh[i] == "h" and not fill:
                    mx.put(hat(False, 0.8 if i % 4 else 1.0), t, -0.35, 0.45)
                if xx[i] == "o":
                    mx.put(hat(True), t, 0.35, 0.35, rev=0.1)
                if xx[i] == "c":
                    mx.put(clank(), t, 0.5, 0.6, rev=0.4, echo=0.3)
            if fill and not intro and not calm:
                for i, f in zip(range(8, 16), (220, 220, 180, 180, 150, 150, 120, 120)):
                    if i >= 12:
                        mx.put(snare(0.8 if i % 2 else 1.0), t0 + i * six, 0.0, 0.45, rev=0.2)
                    else:
                        mx.put(tom(f), t0 + i * six, (i - 11) * 0.15, 0.5, rev=0.2)
            # бас
            root = notes[0] - 12 if notes[0] >= 52 else notes[0]
            line = BASSLINES[song["bass"]]
            if calm:
                line = [(0, 0), (8, 7)]
            for k, (i, off) in enumerate(line):
                nxt = line[k + 1][0] if k + 1 < len(line) else 16
                dur = (nxt - i) * six * 0.92
                mx.put(bass(hz(root - 12 + off), dur, 1.0 if p else 0.7), t0 + i * six, 0, 0.62, bus="duck")
            # пэд
            for j, m in enumerate(notes):
                mx.put(pad(hz(m + 12), bar * 1.02, 1100 if p == 0 else 1700), t0, (j - 1) * 0.6, 0.16,
                       bus="duck", rev=0.5)
            # арпеджио
            if not intro and not calm and not (form and sec == "a" and b % 2):
                ar = [m + 24 for m in notes] + [notes[0] + 36]
                if song["arp"] == "updown":
                    seq = ar + ar[-2:0:-1]
                elif song["arp"] == "pulse":
                    seq = [ar[0], ar[2], ar[1], ar[2]]
                else:
                    seq = ar
                for i in range(16):
                    if song["arp"] == "pulse" and i % 4 == 3:
                        continue
                    if song["arp"] == "8th" and i % 2:
                        continue
                    m = seq[i % len(seq)]
                    if song["arp"] == "8th":
                        m = ([m + 24 for m in notes] + [notes[0] + 36, notes[2] + 24])[(i // 2) % 5]
                    mx.put(pluck(hz(m), six * 2, 0.6 + 0.4 * min(p, 1)), t0 + i * six, -0.5 if i % 2 or i % 4 == 2 else 0.5,
                           0.1 if song["arp"] == "8th" else 0.15, rev=0.3, echo=0.15)
        # мелодия (во втором проходе — с октавным дублем)
        base = p * bars * bar
        for pos, m, ln in mel:
            if p == 0 and pos < 16:
                continue                      # первые два такта — вступление без мелодии
            s_ = form[(p * bars + pos // 8) // 4] if form else ("b" if p else "a")
            if s_ in "ig":
                continue                      # в «грув»-частях мелодия молчит — отдых для ушей
            t = base + pos * beat / 2
            dur = ln * beat / 2 * 0.95
            kind = "soft" if s_ == "d" else song["lead"]
            mx.put(lead(hz(m), dur, kind), t, 0.1, 0.24 if kind == "soft" else 0.27, rev=0.4, echo=0.25)
            if s_ == "b":
                mx.put(lead(hz(m - 12), dur, "soft"), t, -0.15, 0.14, rev=0.3)
    return mx.render(beat)


def save_ogg(name, data):
    os.makedirs(OUT, exist_ok=True)
    pcm = (np.clip(data.T, -1, 1) * 32767).astype("<i2")
    with tempfile.TemporaryDirectory() as tmp:
        wav = os.path.join(tmp, name + ".wav")
        with wave.open(wav, "wb") as w:
            w.setnchannels(2)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(pcm.tobytes())
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis",
                        "-q:a", "5", os.path.join(OUT, name + ".ogg")], check=True)


if __name__ == "__main__":
    import sys
    only = sys.argv[1:]
    for name, song in SONGS.items():
        if only and name not in only:
            continue
        save_ogg(name, compose(name, song))
    print("готово:", sorted(os.listdir(OUT)))
