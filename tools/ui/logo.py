#!/usr/bin/env python3
"""El logo de la portada (V de pincel ámbar + EXTRACCIÓN VERTICAL): se dibuja en una página con la letra del juego, se saca con Chromium y queda en
systems/ui/fotos/logo.webp con fondo transparente. Uso: python3 tools/ui/logo.py   (necesita node con playwright y Pillow)"""
import base64, os, random, subprocess, tempfile
from PIL import Image
R = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
f = {p: base64.b64encode(open(f"{R}/systems/ui/fuentes/barlow_{p}.woff2", "rb").read()).decode() for p in (600, 800)}
random.seed(7)
def pincel(a, b, w0, w1, n=26):
    """Trazo de brocha de a a b: bordes mordidos y cerdas sueltas en la punta."""
    dx, dy = b[0]-a[0], b[1]-a[1]; l = (dx*dx+dy*dy)**.5; nx, ny = -dy/l, dx/l
    iz, de = [], []
    for i in range(n+1):
        t = i/n; w = (w0+(w1-w0)*t)/2
        for lado, s in ((iz, 1), (de, -1)):
            q = w+random.uniform(-1.6, 1.2)
            lado.append((a[0]+dx*t+nx*q*s, a[1]+dy*t+ny*q*s))
    p = "M"+" L".join(f"{x:.1f},{y:.1f}" for x, y in iz+de[::-1])+"Z"
    for _ in range(7):
        o = random.uniform(-.5, .5)*w1; e = random.uniform(4, 16)
        x, y = b[0]+nx*o, b[1]+ny*o; g = random.uniform(.6, 1.7)
        p += f" M{x-nx*g:.1f},{y-ny*g:.1f} L{x+dx/l*e:.1f},{y+dy/l*e:.1f} L{x+nx*g:.1f},{y+ny*g:.1f}Z"
    return p
gotas = "".join(f'<circle cx="{random.uniform(20,430):.0f}" cy="{random.uniform(112,136):.0f}" r="{random.uniform(.4,1.5):.1f}"/>' for _ in range(30))
html = f"""<style>@font-face{{font-family:B;font-weight:600;src:url(data:font/woff2;base64,{f[600]})}}@font-face{{font-family:B;font-weight:800;src:url(data:font/woff2;base64,{f[800]})}}
body{{margin:0;background:transparent}}</style><svg width="440" height="140" viewBox="0 0 440 140" xmlns="http://www.w3.org/2000/svg">
<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffc04a"/><stop offset="1" stop-color="#f58a10"/></linearGradient>
<filter id="r" x="-5%" y="-10%" width="110%" height="120%"><feTurbulence type="fractalNoise" baseFrequency=".09 .5" numOctaves="2" seed="4"/><feDisplacementMap in="SourceGraphic" scale="2.4"/></filter>
<filter id="d" x="-5%" y="-10%" width="110%" height="120%"><feTurbulence type="fractalNoise" baseFrequency=".5" numOctaves="2" seed="9" result="n"/><feColorMatrix in="n" values="0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 -9 7.7"/><feComposite in="SourceGraphic" operator="in"/></filter></defs>
<g fill="url(#g)" filter="url(#r)"><path d="{pincel((18,34),(44,124),27,15)}"/><path d="{pincel((38,126),(84,8),15,13)}"/><path d="{pincel((74,124),(425,117),6,3,60)}"/><path d="{pincel((120,131),(330,126),2.4,1.2,40)}"/>{gotas}</g>
<g transform="skewX(-9)" filter="url(#d)" fill="#f2f5f8" font-family="B"><text x="107" y="46" font-size="41" font-weight="600" textLength="196" lengthAdjust="spacingAndGlyphs">EXTRACCIÓN</text>
<text x="111" y="110" font-size="82" font-weight="800" textLength="306" lengthAdjust="spacingAndGlyphs">VERTICAL</text></g></svg>"""
with tempfile.TemporaryDirectory() as d:
    open(d+"/l.html", "w").write(html)
    js = f"const{{chromium}}=require('playwright');(async()=>{{const b=await chromium.launch();const p=await b.newPage({{viewport:{{width:440,height:140}},deviceScaleFactor:2}});await p.goto('file://{d}/l.html');await p.waitForTimeout(300);await p.screenshot({{path:'{d}/l.png',omitBackground:true}});await b.close()}})()"
    subprocess.run(["node", "-e", js], check=True)
    Image.open(d+"/l.png").save(f"{R}/systems/ui/fotos/logo.webp", quality=92, method=6)
