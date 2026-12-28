#!/usr/bin/env python3
"""CARETAS, CUBRECUELLOS y FALDÓN de Oliver, traídos de Black Veil (Operación Nexus, rama claude/nexus-1-infiltration-mission-gpzymj, 28/12/2026). Mismo dueño, mismo cuerpo.
   python3 tools/oliver/blindaje.py <recursos/equipo de nightfall_lab>        pone sus dibujos en las láminas que ya hay, sin agrandarlas:
     la 31 (era del protector de cuello viejo) = cuellos y faldón · los tres cuartos vacíos de la 15 (bolsas) = las tres caretas
   godot --headless --path . -s tools/oliver/blindaje.gd -- saca <recursos/equipo> <carpeta>   ·   python3 -I tools/oliver/lejos.py <carpeta>   ·   godot … blindaje.gd -- junta <carpeta>"""
import sys, os
from PIL import Image
Image.MAX_IMAGE_PIXELS = None
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/equipo/oliver/")
for hoja, que, lado in (("dibujo", "_dibujo.png", 1024), ("relieve", "_relieve.png", 512)):
    h = Image.open(D + hoja + ".webp").convert("RGB")
    h.paste(Image.open(sys.argv[1] + "/cuellos" + que).convert("RGB").resize((lado, lado), Image.LANCZOS), (31 % 8 * lado, 31 // 8 * lado))
    c = Image.open(sys.argv[1] + "/caretas" + que).convert("RGB").resize((lado, lado), Image.LANCZOS); m = lado // 2
    x, y = 15 % 8 * lado, 15 // 8 * lado
    for de, a in (((0, 0), (m, 0)), ((m, 0), (0, m)), ((0, m), (m, m))):          # perfil, yunque, cúpula (blindaje.gd › CORRE)
        h.paste(c.crop((*de, de[0] + m, de[1] + m)), (x + a[0], y + a[1]))
    h.save(D + hoja + ".webp", lossless=True, method=4)
    print(hoja, h.size, os.path.getsize(D + hoja + ".webp") // 1024, "KB")
