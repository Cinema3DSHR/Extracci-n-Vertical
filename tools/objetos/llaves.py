"""Dibuja las llaves de los autos para escapar (assets/equipo/ic_llave_<id>.webp): control negro, hoja de acero y chapita del color del auto con su patente.
   python3 tools/objetos/llaves.py"""
import json, os
from PIL import Image, ImageDraw, ImageFilter, ImageFont
R = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")); L = 320; K = 4
F = lambda n: ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", n * K)
for id, P in json.load(open(os.path.join(R, "tools", "autos", "autos.json"))).items():
    A = json.load(open(os.path.join(R, "assets", "mapas", "nf_auto_" + id, "mapa.json")))["auto"]; im = Image.new("RGBA", (L * K, L * K), (0, 0, 0, 0)); d = ImageDraw.Draw(im); b = lambda *a: [v * K for v in a]; col = tuple(A["color"])
    osc = lambda c, k: tuple(int(v * k) for v in c); d.rounded_rectangle(b(146, 18, 172, 128), 4 * K, (188, 192, 198)); d.rectangle(b(152, 26, 156, 120), (120, 124, 130))          # la hoja
    for i in range(6): d.polygon(b(172, 28 + i * 15, 178 + (i * 5) % 7, 34 + i * 15, 172, 41 + i * 15), (168, 172, 178))
    d.rounded_rectangle(b(108, 112, 210, 256), 24 * K, (24, 26, 30)); d.rounded_rectangle(b(114, 118, 204, 250), 20 * K, (42, 45, 51)); d.rounded_rectangle(b(118, 122, 200, 180), 16 * K, (54, 58, 65))
    for i, y in enumerate((136, 170, 204)): d.rounded_rectangle(b(132, y, 186, y + 26), 9 * K, (22, 24, 28)); d.ellipse(b(152, y + 6, 166, y + 20), (150, 156, 164) if i else (226, 74, 58))
    d.arc(b(186, 232, 226, 272), 0, 360, (176, 180, 186), 5 * K)
    q = Image.new("RGBA", (L * K, L * K), (0, 0, 0, 0)); e = ImageDraw.Draw(q); e.rounded_rectangle(b(196, 236, 306, 300), 12 * K, osc(col, 0.55)); e.rounded_rectangle(b(199, 239, 303, 297), 10 * K, col); e.ellipse(b(202, 262, 214, 274), (20, 20, 22)); claro = sum(col) > 380; f = F(17)
    e.text((258 * K, 268 * K), A["patente"], font=f, fill=(24, 24, 26) if claro else (244, 244, 240), anchor="mm"); q = q.rotate(-14, Image.BICUBIC, center=(208 * K, 250 * K)); im.alpha_composite(q)
    s = im.filter(ImageFilter.GaussianBlur(5 * K)).getchannel("A").point(lambda v: int(v * 0.45)); fondo = Image.new("RGBA", im.size, (0, 0, 0, 0)); fondo.paste((0, 0, 0, 255), (0, 4 * K), s); fondo.alpha_composite(im); im = fondo.resize((L, L), Image.LANCZOS); im.save(os.path.join(R, "assets", "equipo", "ic_llave_%s.webp" % id), "WEBP", quality=92)
