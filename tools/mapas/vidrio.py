#!/usr/bin/env python3
"""Dibujo de los vidrios de la torre (systems/torre/vidrios.gd): R = rajaduras alrededor del impacto, G = lo que queda en el marco, B = pedazos en el piso.
   python3 tools/mapas/vidrio.py   → assets/mapas/nightfall/vidrio.webp"""
import math, os, random
from PIL import Image, ImageDraw, ImageFilter
N, K = 512, 3
random.seed(11)
T = N * K

def capa(): return Image.new("L", (T, T), 0)

def rajas():
    im = capa(); d = ImageDraw.Draw(im); c = T / 2
    n = 19; ang = sorted((i + random.uniform(-.34, .34)) * math.tau / n for i in range(n))
    rad = [random.choice([.24, .34, .46, .62]) * T for _ in ang]
    pts = []
    for a, r in zip(ang, rad):
        x, y, q, l = c, c, a, [(c, c)]
        paso = T * .035
        while math.hypot(x - c, y - c) < r:
            q += random.uniform(-.10, .10); x += math.cos(q) * paso; y += math.sin(q) * paso; l.append((x, y))
        pts.append(l)
        for i in range(len(l) - 1):
            k = 1 - i / len(l)
            d.line([l[i], l[i + 1]], fill=int(70 + 185 * k), width=max(1, int(K * (0.7 + 1.3 * k))))
    for r in (.028, .062, .108, .17):                      # anillos quebrados de una raja a la otra
        for i in range(n):
            j = (i + 1) % n
            f = lambda l: l[min(range(len(l)), key=lambda q: abs(math.hypot(l[q][0] - c, l[q][1] - c) - r * T * random.uniform(.88, 1.12)))]
            if random.random() < .86 - r * 2.2:
                d.line([f(pts[i]), f(pts[j])], fill=int(235 - r * 700), width=K)
    d.ellipse([c - T * .011, c - T * .011, c + T * .011, c + T * .011], fill=255)
    return im.resize((N, N), Image.LANCZOS)

def marco():
    im = capa(); d = ImageDraw.Draw(im)
    for lado in range(4):
        u = 0.0
        while u < 1.0:
            w = random.uniform(.03, .13); esq = min(u, 1 - u)
            h = random.uniform(.02, .12) + max(0, .13 - esq) * random.uniform(.6, 1.7)
            if random.random() < .16: h = .012
            m = u + w * random.uniform(.2, .8)
            q = [(u, 0), (min(u + w, 1), 0), (m + random.uniform(-.02, .02), h), ((u + m) / 2, h * random.uniform(.45, .8))]
            t = random.randint(150, 255)
            f = {0: lambda x, y: (x, y), 1: lambda x, y: (x, 1 - y), 2: lambda x, y: (y, x), 3: lambda x, y: (1 - y, x)}[lado]
            d.polygon([tuple(v * T for v in f(*p)) for p in q], fill=t)
            u += w * random.uniform(.7, 1.0)
    return im.resize((N, N), Image.LANCZOS)

def piso():
    im = capa(); d = ImageDraw.Draw(im)
    for _ in range(520):
        x, y = random.uniform(.03, .97), min(abs(random.gauss(0, .36)) + .02, .97)
        r = random.choice([.004, .006, .008, .012, .020]) * (1.2 - y * .7); a = random.uniform(0, math.tau)
        q = [(x + math.cos(a + i * math.tau / 3 + random.uniform(-.5, .5)) * r, y + math.sin(a + i * math.tau / 3 + random.uniform(-.5, .5)) * r * 1.4) for i in range(3)]
        d.polygon([(p[0] * T, p[1] * T) for p in q], fill=random.randint(110, 255))
    return im.resize((N, N), Image.LANCZOS)

o = os.path.join(os.path.dirname(__file__), "../../assets/mapas/nightfall/vidrio.webp")
Image.merge("RGB", (rajas(), marco(), piso())).save(o, "WEBP", quality=88, method=6)
print(os.path.getsize(o) // 1024, "KB")
