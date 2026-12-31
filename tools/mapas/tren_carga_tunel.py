#!/usr/bin/env python3
"""La pared del túnel del TREN DE CARGA: una sola tira de 24 m (de lámpara a lámpara) ya borrosa por la velocidad. A lo ancho corre el túnel; a lo alto, la vuelta del arco (0 = vía, 1 = clave).
El juego la desplaza (systems/map/tunel.gd): sin luces ni cuentas. Hormigón de Poly Haven (CC0), de Cinema3DSHR/prerender/mapas/recursos.  Sale assets/mapas/tren_carga/h/tunel.webp"""
import os, sys
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, gaussian_filter1d
import liviano as L
C = os.path.join(L.BASE, "../../../Cinema3DSHR/prerender/mapas/recursos/tex/concrete_slab_wall/diff.jpg"); W, H = 1024, 512
t = np.asarray(Image.open(C).convert("RGB").resize((512, 512), Image.LANCZOS), np.float32) / 255; t = t / t.mean() * 0.16; a = np.concatenate([t, t], 1)
x = np.arange(W) / W * 24.0; y = np.arange(H) / H                                          # m a lo largo; 0…1 de la vía a la clave
a *= (0.80 + 0.20 * np.clip(np.abs((x / 6) % 1 - .5) * 12 - .6, 0, 1))[None, :, None]       # juntas de los anillos cada 6 m
for k in range(5): a *= (1 - 0.7 * np.exp(-((y - (.30 + .022 * k)) / .0045) ** 2))[:, None, None]; a += (0.05 * np.exp(-((y - (.306 + .022 * k)) / .003) ** 2))[:, None, None]      # los cables, con su filo de luz
a += (np.exp(-((y - .20) / .012) ** 4))[:, None, None] * np.array([.16, .11, .01])          # la línea amarilla
a = np.roll(a, W // 2, 1); dx = np.minimum(x, 24 - x)[None]; dy = (y[:, None] - .52) * 14.0
a *= (0.22 + 4.2 * np.exp(-dx ** 2 * .045 - dy ** 2 * .05))[..., None]
a = gaussian_filter1d(a, 26, axis=1, mode="wrap")                                          # el barrido de la velocidad
la = np.exp(-(dx / 1.5) ** 4) * np.exp(-((y[:, None] - .52) / .018) ** 4); ha = np.exp(-dx ** 2 * .16 - dy ** 2 * .7)
a += gaussian_filter1d(la, 12, axis=1, mode="wrap")[..., None] * np.array([2.2, 1.75, 1.15]) + ha[..., None] * np.array([.30, .20, .10])
a[: H // 9] *= np.linspace(.25, 1, H // 9)[:, None, None]; a = np.clip(a * (2.51 * a + .03) / (a * (2.43 * a + .59) + .14), 0, 1) ** (1 / 2.2)
o = os.path.join(L.BASE, "tren_carga/h/tunel.webp"); os.makedirs(os.path.dirname(o), exist_ok=True); Image.fromarray(np.uint8(a[::-1] * 255)).save(o, "WEBP", quality=88, method=6); L.importar(o, 2); print(os.path.getsize(o) // 1024, "KB")
