#!/usr/bin/env python3
"""Бесшовные PBR-текстуры для игры «Транспорт»: процедурный шум -> цвет, шероховатость, нормали.

Запуск: python3 tools/make_textures.py   (нужны numpy, scipy, pillow)
<имя>_a.png — цвет (RGB) и шероховатость (A), <имя>_n.png — карта нормалей.
"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.spatial import cKDTree

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "tex")
os.makedirs(OUT, exist_ok=True)
N = 1024
rng = np.random.default_rng(7)


def fbm(beta=2.0, lo=1, hi=400, n=N):
    """Периодический шум через спектр: amp ~ 1/f^(beta/2)."""
    f = np.fft.fftfreq(n) * n
    r = np.hypot(f[:, None], f[None, :])
    amp = np.where((r >= lo) & (r <= hi), 1.0 / np.maximum(r, 1) ** (beta / 2), 0)
    s = amp * np.exp(2j * np.pi * rng.random((n, n)))
    h = np.real(np.fft.ifft2(s))
    a, b = np.percentile(h, [0.5, 99.5])
    return np.clip((h - a) / (b - a), 0, 1)


def worley(count, n=N):
    """Клетки камешков: расстояние до центра, до края и номер клетки (бесшовно)."""
    p = rng.random((count, 2)) * n
    q = np.concatenate([p + [i * n, j * n] for i in (-1, 0, 1) for j in (-1, 0, 1)])
    y, x = np.mgrid[0:n, 0:n]
    d, i = cKDTree(q).query(np.stack([y.ravel(), x.ravel()], 1), k=2, workers=-1)
    return d[:, 0].reshape(n, n), (d[:, 1] - d[:, 0]).reshape(n, n), (i[:, 0] % count).reshape(n, n)


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def normal(h, k):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k
    z = np.ones_like(h)
    l = np.sqrt(dx * dx + dy * dy + 1)
    return np.stack([-dx / l, dy / l, z / l], -1) * 0.5 + 0.5


def save(name, rgb, rough, h, k):
    a = np.concatenate([np.clip(rgb, 0, 1), np.clip(rough, 0.02, 1)[..., None]], -1)
    Image.fromarray((a * 255).astype(np.uint8), "RGBA").save(f"{OUT}/{name}_a.png")
    Image.fromarray((normal(h, k) * 255).astype(np.uint8), "RGB").save(f"{OUT}/{name}_n.png")
    print(name)


def col(*c):
    return np.array(c, float)[None, None, :]


def stones(count, base, var, gap, k, name, rough=0.85, tone=None):
    d, e, i = worley(count)
    r = np.sqrt(N * N / count)
    t = rng.random(count)[i]
    dome = ss(0, 0.35 * r, e) * (0.55 + 0.45 * t)
    low = fbm(2.4, 1, 60)
    c = base * (1 + var * (t[..., None] - 0.5) * 2)
    if tone is not None:
        w = (rng.random(count)[i] > 0.7)[..., None]
        c = np.where(w, c * tone, c)
    c = c * (0.8 + 0.4 * low[..., None]) * (gap + (1 - gap) * ss(0, 0.22 * r, e)[..., None])
    c = c * (0.92 + 0.16 * fbm(1.0, 20, 500)[..., None])
    save(name, c, rough + 0.12 * (low - 0.5) - 0.1 * t, dome + 0.15 * fbm(1.2, 30, 500), k)


def asphalt():
    d, e, i = worley(26000)
    t = rng.random(26000)[i]
    low = fbm(2.6, 1, 40)
    mid = fbm(1.8, 6, 200)
    c = 0.17 + 0.10 * (t - 0.5) + 0.05 * (low - 0.5) + 0.05 * (mid - 0.5)
    c = np.where(t > 0.96, c + 0.12, c) * (0.72 + 0.28 * ss(0, 2.2, e))
    rgb = c[..., None] * col(1.0, 1.0, 1.03)
    h = ss(0, 2.5, e) * (0.4 + 0.6 * t) + 0.5 * mid
    save("asphalt", rgb, 0.80 - 0.18 * ss(0.5, 0.8, low) + 0.08 * (t - 0.5), h, 1.1)


def concrete():
    low, mid, hi = fbm(2.6, 1, 60), fbm(1.6, 8, 300), fbm(0.6, 60, 512)
    pits = ss(0.80, 0.9, fbm(0.8, 30, 160))
    c = 0.52 + 0.13 * (low - 0.5) + 0.07 * (mid - 0.5) + 0.05 * (hi - 0.5) - 0.12 * pits
    save("concrete", c[..., None] * col(1.0, 0.98, 0.94), 0.82 + 0.1 * (mid - 0.5), 0.4 * mid + 0.15 * hi - 0.5 * pits, 2.0)


def sand():
    low, hi = fbm(2.5, 1, 40), fbm(0.5, 80, 512)
    y = np.mgrid[0:N, 0:N][0] / N
    rip = 0.5 + 0.5 * np.sin(2 * np.pi * (y * 22 + 1.6 * low + 0.5 * fbm(2.2, 2, 20)))
    c = (0.9 + 0.16 * (low - 0.5) + 0.14 * (hi - 0.5) + 0.06 * (rip - 0.5))[..., None] * col(0.72, 0.60, 0.43)
    save("sand", c, 0.92 - 0.1 * (hi > 0.93), 1.6 * rip * (0.4 + 0.6 * low) + 0.25 * hi, 2.2)


def rock():
    a = 1 - np.abs(fbm(2.2, 1, 300) * 2 - 1)
    b = 1 - np.abs(fbm(1.9, 4, 400) * 2 - 1)
    h = 0.7 * a ** 2 + 0.5 * b ** 2 + 0.2 * fbm(1, 30, 500)
    t = fbm(2.4, 1, 30)
    c = (0.55 + 0.6 * h)[..., None] * (col(0.36, 0.34, 0.32) * (1 - t[..., None]) + col(0.46, 0.41, 0.35) * t[..., None])
    save("rock", c * 0.85, 0.9 - 0.15 * b, h, 7.0)


def blades(name, base, layers, soil, w, lmin, lmax, k):
    """Трава или хвоя сверху: десятки тысяч штрихов от тёмных нижних к светлым верхним."""
    S = 2
    im = Image.new("RGB", (N * S, N * S), tuple(int(255 * v) for v in soil))
    hm = Image.new("L", (N * S, N * S), 0)
    d, dh = ImageDraw.Draw(im), ImageDraw.Draw(hm)
    patch = fbm(2.6, 1, 16)
    for li, (cnt, bright) in enumerate(layers):
        P = rng.random((cnt, 2)) * N
        A = rng.random(cnt) * 2 * np.pi
        L = lmin + rng.random(cnt) * (lmax - lmin)
        V = rng.random((cnt, 3))
        for p, a, l, v in zip(P, A, L, V):
            pt = patch[int(p[1]) % N, int(p[0]) % N]
            c = np.array(base[0]) * (1 - v[0]) + np.array(base[1]) * v[0]
            c = c * (1 - 0.35 * pt) + np.array(base[2]) * 0.35 * pt
            if v[2] > 0.93:
                c = np.array(base[2])
            c = c * bright * (0.8 + 0.4 * v[1])
            x1, y1 = p[0] + np.cos(a) * l, p[1] + np.sin(a) * l
            xm, ym = (p[0] + x1) / 2 + np.sin(a) * l * 0.15, (p[1] + y1) / 2 - np.cos(a) * l * 0.15
            f = tuple(int(255 * min(1, max(0, q))) for q in c)
            g = int(255 * (li + 0.5 + 0.5 * v[1]) / (len(layers) + 1))
            for ox in ((0, N, -N) if p[0] < lmax or p[0] > N - lmax else (0,)):
                for oy in ((0, N, -N) if p[1] < lmax or p[1] > N - lmax else (0,)):
                    pts = [((q[0] + ox) * S, (q[1] + oy) * S) for q in ((p[0], p[1]), (xm, ym), (x1, y1))]
                    d.line(pts, fill=f, width=w)
                    dh.line(pts, fill=g, width=w)
    rgb = np.asarray(im.resize((N, N), Image.LANCZOS)) / 255.0
    h = np.asarray(hm.resize((N, N), Image.LANCZOS)) / 255.0
    save(name, rgb, 0.85 - 0.15 * h, h, k)


def leaf_card(name, needle):
    """Веточка с прозрачностью: листья или еловая лапа."""
    S, n = 2, 512
    im = Image.new("RGBA", (n * S, n * S), (60, 80, 35, 0) if not needle else (38, 58, 34, 0))
    d = ImageDraw.Draw(im)
    if needle:
        def twig(x, y, a, L, w):
            m = max(4, int(L / 5))
            for q in range(m):
                t = q / m
                px, py = x + np.cos(a) * L * t, y + np.sin(a) * L * t
                for s in (-1, 1):
                    for _ in range(3):
                        b = a + s * (0.5 + rng.random() * 0.55)
                        l = (22 + 16 * rng.random()) * (1.1 - 0.5 * t)
                        g = 0.55 + 0.6 * rng.random() + 0.25 * t
                        c = (int(44 * g), int(74 * g), int(40 * g), 255)
                        d.line([(px * S, py * S), ((px + np.cos(b) * l) * S, (py + np.sin(b) * l) * S)], fill=c, width=5)
            d.line([(x * S, y * S), ((x + np.cos(a) * L) * S, (y + np.sin(a) * L) * S)], fill=(70, 52, 36, 255), width=int(w * S))
        for q in range(13):
            t = q / 13
            for s in (-1, 1):
                twig(n / 2, n - 12 - t * (n - 90), -np.pi / 2 + s * (0.95 - 0.25 * t), (1 - t) ** 0.75 * n * 0.47 + 16, 2)
        twig(n / 2, n - 4, -np.pi / 2, n - 50, 4)
    else:
        for q in range(800):
            r = np.sqrt(rng.random()) * n * 0.41
            a0 = rng.random() * 2 * np.pi
            x, y = n / 2 + np.cos(a0) * r, n / 2 + np.sin(a0) * r
            a, L = rng.random() * 2 * np.pi, 26 + 20 * rng.random()
            g = (0.45 + 0.75 * q / 800) * (0.85 + 0.3 * rng.random())
            warm = rng.random()
            c = (int((78 + 38 * warm) * g), int((112 + 8 * warm) * g), int(44 * g), 255)
            pts = []
            for t in np.linspace(0, 1, 9):
                pts.append((t * L, np.sin(np.pi * t) ** 0.8 * L * 0.27))
            pts += [(px, -py) for px, py in reversed(pts)]
            poly = [((x + px * np.cos(a) - py * np.sin(a)) * S, (y + px * np.sin(a) + py * np.cos(a)) * S) for px, py in pts]
            d.polygon(poly, fill=c)
            d.line([(x * S, y * S), ((x + np.cos(a) * L) * S, (y + np.sin(a) * L) * S)], fill=(int(c[0] * .75), int(c[1] * .78), int(c[2] * .7), 255), width=2)
    im = im.resize((n, n), Image.LANCZOS)
    a = np.asarray(im).copy()
    # цвет под прозрачным краем, чтобы не было тёмной каймы
    m = a[..., 3] > 128
    mean = a[m][:, :3].mean(0)
    a[~m, :3] = mean
    Image.fromarray(a).save(f"{OUT}/{name}.png")
    print(name)


def bark():
    x = np.mgrid[0:N, 0:N][1] / N
    w = fbm(2.0, 1, 80)
    r = np.abs(np.sin(2 * np.pi * (x * 9 + 0.9 * np.repeat(w[::4], 4, 0)[:N])))
    h = r * 0.8 + 0.4 * fbm(1.2, 10, 400)
    save("bark", (0.35 + 0.75 * h)[..., None] * col(0.30, 0.23, 0.17), 0.92 + 0 * h, h, 6.0)


def noise_pack():
    """R — крупный шум, G — средний, B — мелкий, A — гребни. Для пятен, грязи и волн."""
    a = np.stack([fbm(2.6, 1, 12), fbm(2.0, 3, 80), fbm(1.0, 20, 512), 1 - np.abs(fbm(2.0, 2, 200) * 2 - 1)], -1)
    Image.fromarray((a * 255).astype(np.uint8), "RGBA").save(f"{OUT}/noise.png")
    h = fbm(2.3, 3, 90)
    Image.fromarray((normal(h, 14.0) * 255).astype(np.uint8), "RGB").save(f"{OUT}/waves_n.png")


if __name__ == "__main__":
    noise_pack()
    asphalt()
    concrete()
    sand()
    rock()
    bark()
    stones(2600, col(0.40, 0.37, 0.34), 0.35, 0.18, 4.0, "gravel", 0.85, col(0.75, 0.68, 0.62))
    blades("dirt", [(0.27, 0.20, 0.13), (0.36, 0.27, 0.17), (0.30, 0.31, 0.16)],
           [(16000, 0.5), (14000, 0.75), (8000, 1.0)], (0.13, 0.095, 0.06), 4, 6, 20, 2.5)
    blades("grass", [(0.20, 0.31, 0.09), (0.34, 0.43, 0.15), (0.52, 0.50, 0.25)],
           [(22000, 0.45), (22000, 0.7), (16000, 0.95), (7000, 1.15)], (0.10, 0.09, 0.05), 5, 14, 34, 3.0)
    leaf_card("leaves", False)
    leaf_card("spruce", True)
