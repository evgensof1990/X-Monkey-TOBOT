#!/usr/bin/env python3
"""Создаёт текстуры для предметов (ящики, бомбы): дерево, железо, карты нормалей.
Запуск: python3 tools/make_textures.py  (нужны numpy и Pillow). Файлы — в assets/textures/."""
import os
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "textures")
N = 512
rng = np.random.default_rng(7)


def noise(n, scale, octaves=4):
    """Плавный шум: сумма увеличенных случайных сеток."""
    out = np.zeros((n, n))
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        s = max(2, int(scale * 2 ** o))
        g = rng.random((s + 1, s + 1))
        img = Image.fromarray((g * 255).astype(np.uint8)).resize((n, n), Image.BICUBIC)
        out += np.asarray(img, dtype=np.float32) / 255.0 * amp
        tot += amp
        amp *= 0.5
    return out / tot


def normal_from_height(h, strength=4.0):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    nz = np.ones_like(h)
    l = np.sqrt(gx ** 2 + gy ** 2 + nz ** 2)
    n = np.stack([-gx / l, gy / l, nz / l], -1)   # OpenGL-нормали (как ждёт Godot)
    return ((n * 0.5 + 0.5) * 255).astype(np.uint8)


def save(name, arr):
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray(arr).save(os.path.join(OUT, name + ".png"))


def streaks(n, rows, cols):
    """Шум, вытянутый вдоль X: так выглядят древесные волокна."""
    g = rng.random((rows, cols))
    img = Image.fromarray((g * 255).astype(np.uint8)).resize((n, n), Image.BICUBIC)
    return np.asarray(img, dtype=np.float32) / 255.0


def wood():
    """Доски: волокна вдоль оси X, четыре доски с тёмными щелями, сучки."""
    y, x = np.mgrid[0:N, 0:N] / N
    warp = noise(N, 3) * 0.05
    fibers = streaks(N, 220, 10) * 0.5 + streaks(N, 90, 5) * 0.3 + streaks(N, 400, 24) * 0.2
    grain = np.sin((y + warp) * 300 + fibers * 9.0) * 0.5 + 0.5
    grain = grain * 0.35 + fibers * 0.65
    rings = noise(N, 2, 3)
    board = np.floor(y * 4)
    tone = 0.85 + 0.15 * np.sin(board * 2.3 + 1.0)
    h = grain * 0.35 + rings * 0.4 + noise(N, 24, 2) * 0.25
    # сучки
    for _ in range(5):
        cx, cy = rng.random(2)
        d = np.sqrt(((x - cx) * 0.6) ** 2 + (y - cy) ** 2)
        h -= np.exp(-(d / 0.018) ** 2) * 0.5
    gap = np.abs((y * 4) % 1.0 - 0.5) > 0.485
    base = np.array([150, 102, 58]) / 255.0
    dark = np.array([84, 52, 26]) / 255.0
    col = dark + (base - dark) * np.clip(h, 0, 1)[..., None]
    col *= tone[..., None]
    col[gap] *= 0.35
    save("wood_albedo", (np.clip(col, 0, 1) * 255).astype(np.uint8))
    hh = h.copy()
    hh[gap] -= 0.8
    save("wood_normal", normal_from_height(hh, 3.0))


def iron():
    """Старое чёрное железо с потёртостями (для бомб)."""
    h = noise(N, 8) * 0.6 + noise(N, 40, 2) * 0.4
    scratches = np.zeros((N, N))
    for _ in range(60):
        x0, y0 = rng.integers(0, N, 2)
        ln = rng.integers(20, 90)
        a = rng.random() * np.pi
        for t in range(ln):
            xx = int(x0 + np.cos(a) * t) % N
            yy = int(y0 + np.sin(a) * t) % N
            scratches[yy, xx] = 0.5
    c = 0.09 + h[..., None] * np.array([0.08, 0.08, 0.09]) + scratches[..., None] * 0.25
    save("iron_albedo", (np.clip(c, 0, 1) * 255).astype(np.uint8))
    save("iron_normal", normal_from_height(h * 0.6 - scratches * 0.3, 2.0))
    rough = np.clip(0.35 + h * 0.35 - scratches * 0.2, 0, 1)
    # roughness в зелёном канале, metallic в синем (как в glTF)
    orm = np.stack([np.ones_like(rough), rough, np.full_like(rough, 0.85)], -1)
    save("iron_orm", (orm * 255).astype(np.uint8))


def metal_plate():
    """Крашеный металл с потёртыми краями (уголки ящика, ручки)."""
    h = noise(N, 10) * 0.5 + noise(N, 60, 2) * 0.5
    c = np.array([0.32, 0.34, 0.38]) * (0.8 + h[..., None] * 0.4)
    save("metal_albedo", (np.clip(c, 0, 1) * 255).astype(np.uint8))
    save("metal_normal", normal_from_height(h * 0.4, 2.0))


if __name__ == "__main__":
    wood()
    iron()
    metal_plate()
    print("готово:", sorted(os.listdir(OUT)))
