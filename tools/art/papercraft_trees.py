#!/usr/bin/env python3
"""Árboles y arbustos «papercraft» de la HISTORIA (cap. 1): cada uno es una lámina recortada (fondo transparente) que en
el juego se cruza en X con otra (CampaignExterior._papercraft). Se dibujan hoja por hoja (forma de hoja real con nervadura,
contorno de tinta y tres tonos de verde vivo), con tronco y ramas entintados. Procedural: no usa imágenes de terceros.

Uso: python3 tools/art/papercraft_trees.py   →   assets/textures/campaign/{tree_*,bush_*}.png
"""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "textures", "campaign")
INK = (24, 38, 22, 255)
BARK_INK = (38, 24, 14, 255)

PALETTES = {
	"verde": [(46, 140, 52), (72, 172, 58), (112, 196, 64), (160, 214, 74), (34, 108, 48)],
	"lima": [(78, 160, 44), (118, 190, 52), (164, 212, 66), (204, 226, 88), (56, 128, 40)],
	"otono": [(206, 120, 34), (232, 160, 44), (240, 196, 70), (180, 80, 30), (150, 110, 36)],
	"oscuro": [(28, 110, 70), (40, 140, 82), (70, 170, 92), (118, 196, 110), (20, 86, 58)],
}


def leaf(draw, cx, cy, length, ang, col, ink_w):
	"""Hoja lanceolada: dos arcos que se juntan en punta, contorno de tinta y nervadura central."""
	pts_l, pts_r = [], []
	n = 9
	for i in range(n + 1):
		t = i / n
		w = math.sin(math.pi * t) ** 0.8 * length * 0.32
		x = (t - 0.5) * length
		pts_l.append((x, -w))
		pts_r.append((x, w))
	poly = pts_l + pts_r[::-1]
	ca, sa = math.cos(ang), math.sin(ang)
	tp = [(cx + x * ca - y * sa, cy + x * sa + y * ca) for x, y in poly]
	draw.polygon(tp, fill=col + (255,), outline=INK)
	if ink_w > 1:
		draw.line(tp + [tp[0]], fill=INK, width=ink_w)
	a = (cx - 0.5 * length * ca * 0.9, cy - 0.5 * length * sa * 0.9)
	b = (cx + 0.5 * length * ca * 0.8, cy + 0.5 * length * sa * 0.8)
	draw.line([a, b], fill=tuple(int(c * 0.62) for c in col) + (255,), width=max(1, ink_w - 1))


def shade(col, k):
	return tuple(max(0, min(255, int(c * k))) for c in col)


def branch(draw, x0, y0, x1, y1, w0, w1):
	"""Rama/tronco: cuadrilátero que se afina, relleno de corteza y contorno de tinta."""
	dx, dy = x1 - x0, y1 - y0
	L = math.hypot(dx, dy) or 1.0
	nx, ny = -dy / L, dx / L
	poly = [(x0 + nx * w0, y0 + ny * w0), (x1 + nx * w1, y1 + ny * w1), (x1 - nx * w1, y1 - ny * w1), (x0 - nx * w0, y0 - ny * w0)]
	draw.polygon(poly, fill=(120, 78, 44, 255))
	# vetas de la corteza
	for k in range(int(L / 14)):
		t = (k + 0.5) / max(1, int(L / 14))
		cx, cy = x0 + dx * t, y0 + dy * t
		w = w0 + (w1 - w0) * t
		draw.line([(cx - nx * w * 0.6, cy - ny * w * 0.6 + 3), (cx + nx * w * 0.2, cy + ny * w * 0.2 - 2)], fill=(84, 52, 28, 255), width=2)
	draw.line(poly + [poly[0]], fill=BARK_INK, width=3)


def canopy_points(rng, shape, w, h, n):
	pts = []
	# copa redonda = varios racimos (no una bola): uno grande al centro y otros alrededor
	clumps = [(0.0, -0.05, 0.62)] + [(math.cos(a) * 0.5, math.sin(a) * 0.48, rng.uniform(0.36, 0.48))
		for a in [rng.uniform(0, math.tau) + k * math.tau / 7 for k in range(7)]]
	while len(pts) < n:
		x, y = rng.uniform(-1, 1), rng.uniform(-1, 1)
		if shape == "round":
			ok = any((x - cx) ** 2 + (y - cy) ** 2 < r * r for cx, cy, r in clumps)
		elif shape == "poplar":
			ok = (x / (0.55 + 0.45 * (1 - abs(y)) ** 0.5)) ** 2 + y * y < 0.95
			ok = ok and abs(x) < 0.85 * (1.0 - (y + 1) * 0.18)
		elif shape == "pine":
			ok = abs(x) < (y + 1.0) * 0.5 * (0.85 + 0.15 * math.sin(y * 14)) and y > -1.0
		else:  # bush: semicírculo ancho
			ok = x * x + (y * 1.6) ** 2 < 1.0 and y > -0.62
		if ok:
			pts.append((x, y))
	return pts


def make_tree(name, shape, palette, seed, size=(512, 768)):
	rng = random.Random(seed)
	W, H = size
	img = Image.new("RGBA", size, (0, 0, 0, 0))
	d = ImageDraw.Draw(img)
	pal = PALETTES[palette]
	base_x = W * 0.5
	ground = H - 10
	if shape == "pine":
		cx, cy, rx, ry = W * 0.5, H * 0.44, W * 0.46, H * 0.42
		trunk_top = H * 0.22
	elif shape == "poplar":
		cx, cy, rx, ry = W * 0.5, H * 0.38, W * 0.34, H * 0.36
		trunk_top = H * 0.25
	else:
		cx, cy, rx, ry = W * 0.5, H * 0.36, W * 0.47, H * 0.32
		trunk_top = H * 0.4
	# tronco y ramas principales (lo que asoma entre las hojas)
	tw = W * 0.045
	branch(d, base_x, ground, base_x + rng.uniform(-8, 8), trunk_top, tw, tw * 0.45)
	# raíces
	for s in (-1, 1):
		branch(d, base_x + s * tw * 0.4, ground - 18, base_x + s * tw * 2.4, ground + 2, tw * 0.45, tw * 0.15)
	if shape != "pine":
		for k in range(5):
			by = trunk_top + (ground - trunk_top) * rng.uniform(0.0, 0.12)
			s = -1 if k % 2 == 0 else 1
			ex = base_x + s * rx * rng.uniform(0.25, 0.45)
			ey = by - ry * rng.uniform(0.3, 0.55)
			branch(d, base_x, by, ex, ey, tw * 0.42, tw * 0.12)
	# follaje: de atrás (oscuro, abajo a la derecha) hacia adelante (claro, arriba a la izquierda)
	n = {"round": 1500, "poplar": 1250, "pine": 1400, "bush": 900}[shape]
	pts = canopy_points(rng, shape, rx, ry, n)
	pts.sort(key=lambda p: (p[0] - p[1]) * 0.5 + rng.uniform(-0.25, 0.25), reverse=True)
	for i, (x, y) in enumerate(pts):
		px, py = cx + x * rx, cy + y * ry
		light = (-x * 0.5 - y * 0.8) * 0.5 + 0.5 + rng.uniform(-0.18, 0.18)   # luz de arriba a la izquierda
		order = i / len(pts)
		if light < 0.25:
			col = pal[4]
		elif light < 0.5:
			col = pal[0]
		elif light < 0.72:
			col = pal[1]
		elif light < 0.9:
			col = pal[2]
		else:
			col = pal[3]
		col = shade(col, 0.82 + 0.25 * order)
		if shape == "pine":
			# agujas: hojas finas y largas, inclinadas hacia abajo desde el eje
			ang = math.pi * 0.5 + (0.9 if x > 0 else -0.9) * (-1) + rng.uniform(-0.3, 0.3)
			ang = math.atan2(0.55, 1.0 if x > 0 else -1.0) + rng.uniform(-0.25, 0.25)
			leaf(d, px, py, rng.uniform(22, 34), ang, col, 2)
		else:
			leaf(d, px, py, rng.uniform(24, 38) * (0.8 if shape == "bush" else 1.0), rng.uniform(0, math.tau), col, 2)
	# contorno exterior de tinta un poco más grueso: dilatar el alfa y pintar el borde
	a = img.split()[3]
	edge = a.filter(ImageFilter.MaxFilter(5))
	outline = Image.new("RGBA", size, INK)
	outline.putalpha(edge)
	outline.alpha_composite(img)
	outline.save(os.path.join(OUT, name + ".png"))
	print("ok", name)


def make_bush(name, palette, seed):
	rng = random.Random(seed)
	W, H = 512, 300
	img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
	d = ImageDraw.Draw(img)
	pal = PALETTES[palette]
	cx, cy, rx, ry = W * 0.5, H * 0.62, W * 0.47, H * 0.7
	pts = canopy_points(rng, "bush", rx, ry, 900)
	pts.sort(key=lambda p: (p[0] - p[1]) * 0.5 + rng.uniform(-0.25, 0.25), reverse=True)
	for i, (x, y) in enumerate(pts):
		px, py = cx + x * rx, cy + y * ry
		if py > H - 6:
			continue
		light = (-x * 0.4 - y * 0.9) * 0.5 + 0.5 + rng.uniform(-0.2, 0.2)
		col = pal[4] if light < 0.25 else pal[0] if light < 0.5 else pal[1] if light < 0.75 else pal[2] if light < 0.92 else pal[3]
		leaf(d, px, py, rng.uniform(20, 30), rng.uniform(0, math.tau), shade(col, 0.85 + 0.2 * i / len(pts)), 2)
	# flores pequeñas en algunos
	if palette == "verde":
		for k in range(26):
			x, y = rng.uniform(-0.8, 0.8), rng.uniform(-0.5, 0.1)
			px, py = cx + x * rx, cy + y * ry
			if img.getpixel((int(px), int(py)))[3] > 0:
				for p in range(5):
					a = p / 5 * math.tau
					d.ellipse([px + math.cos(a) * 5 - 4, py + math.sin(a) * 5 - 4, px + math.cos(a) * 5 + 4, py + math.sin(a) * 5 + 4],
						fill=(250, 246, 236, 255), outline=INK)
				d.ellipse([px - 3, py - 3, px + 3, py + 3], fill=(250, 196, 40, 255))
	a = img.split()[3]
	edge = a.filter(ImageFilter.MaxFilter(5))
	out = Image.new("RGBA", (W, H), INK)
	out.putalpha(edge)
	out.alpha_composite(img)
	out.save(os.path.join(OUT, name + ".png"))
	print("ok", name)


if __name__ == "__main__":
	os.makedirs(OUT, exist_ok=True)
	make_tree("tree_round", "round", "verde", 11)
	make_tree("tree_round_lima", "round", "lima", 23)
	make_tree("tree_poplar", "poplar", "oscuro", 37)
	make_tree("tree_pine", "pine", "oscuro", 41)
	make_tree("tree_autumn", "round", "otono", 53)
	make_bush("bush_flor", "verde", 61)
	make_bush("bush_lima", "lima", 67)
