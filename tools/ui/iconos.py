#!/usr/bin/env python3
"""Iconos propios de la interfaz (líneas blancas, cuadrícula de 48): escribe systems/ui/iconos/<nombre>.svg. Se tiñen con modulate en el juego.
   python3 tools/ui/iconos.py"""
import os
D = os.path.join(os.path.dirname(__file__), "..", "..", "systems", "ui", "iconos"); os.makedirs(D, exist_ok=True)
def L(d, w=3): return f'<path d="{d}" stroke-width="{w}"/>'
def F(d): return f'<path d="{d}" fill="#fff" stroke="none"/>'
def C(x, y, r, w=3): return f'<circle cx="{x}" cy="{y}" r="{r}" stroke-width="{w}"/>'
def P(x, y, r): return f'<circle cx="{x}" cy="{y}" r="{r}" fill="#fff" stroke="none"/>'
FUSIL = "M2 19h9l3-2h5v-3h9v3h9v-3h2v3h7v2.500h-7V22h-9l-1 2h-3l2 11h-6l-2-11h-2l-2 7h-4l1-7h-3l-5 5H2z"
BALA = "M{0} {1}v-8c0-4 2-7 3.5-9 1.5 2 3.5 5 3.5 9v8z"
CAL = "M24 7c-9 0-15 6-15 14 0 5 2 8 5 10v5h20v-5c3-2 5-5 5-10 0-8-6-14-15-14z"
I = {
 # --- botones de la partida
 "disparo": F("M17 30V17c0-6 4-10 7-13 3 3 7 7 7 13v13z") + F("M17 33h14v4H17z") + F("M15.500 40h17v4h-17z"),
 "apuntar": C(24, 24, 14) + L("M24 4v11M24 33v11M4 24h11M33 24h11") + P(24, 24, 2.6),
 "saltar": P(18, 8, 4.400) + L("M18 16l-1 11M17 27l-7 4 2 8M17 27l7 3 0 8M18 17l-9 3M18 17l8 2", 3.600) + L("M37 34V12M30 19l7-7 7 7", 3.200) + L("M6 44h34", 2.400),
 "golpe": F("M43 5L20 25l4 4L44 9z") + L("M14 23l11 11", 4) + L("M18 30L8 40", 6),
 "granada": F("M24 18c-8 0-13 5-13 12.500S16.500 44 24 44s13-6 13-13.500S32 18 24 18z") + F("M19 10h9v7h-9z") + L("M28 12h6l4 9") + C(14, 10, 4.500, 2.6),
 "usar": L("M17 24V11a3 3 0 016 0v11M23 21V8a3 3 0 016 0v13M29 21v-9a3 3 0 016 0v16c0 9-5 15-12 15-6 0-9-3-11-7l-5-9c-1-3 3-5 5-3l5 5", 3),
 "recargar": L("M38 14A17.500 17.500 0 106 24M39 5v10H29M10 34a17.500 17.500 0 0032-10", 3.400) + F("M19 16h9l3 17-9 2z"),
 "cambiar": L("M8 17h29M30 9l8 8-8 8M40 32H11M18 24l-8 8 8 8", 3.6),
 "municion": F(BALA.format(8, 36)) + F(BALA.format(20.500, 36)) + F(BALA.format(33, 36)) + F("M8 38.500h7V42H8zM20.500 38.500h7V42h-7zM33 38.500h7V42h-7z"),
 "agachar": P(26, 13, 4.600) + L("M25 21l-6 9h11l-2 10M19 30l-7 2 1 8M25 22l7 5 6-3", 3.8) + L("M8 44h32", 2.4),
 "tender": P(39, 25, 4.400) + L("M34 30L18 33 5 32M30 31l5 6M22 33l-6-6-7 1", 3.800) + L("M4 41h40", 2.4),
 "parar": P(24, 8, 4.600) + L("M24 16v14M24 30l-5 13M24 30l5 13M24 18l-8 9M24 18l8 9", 3.800),
 "pausa": F("M14 10h7v28h-7zM27 10h7v28h-7z"),
 "curar": F("M19 7h10v12h12v10H29v12H19V29H7V19h12z"),
 "mochila": L("M12 20c0-7 5-11 12-11s12 4 12 11v20a3 3 0 01-3 3H15a3 3 0 01-3-3z") + L("M19 9V7a3 3 0 013-3h4a3 3 0 013 3v2M17 28h14v9H17zM17 20h14M12 26H8v10h4M36 26h4v10h-4", 2.8),
 "inclinar_i": P(16, 10, 4.400) + L("M18 17l6 13M24 30l-3 13M24 30l5 13", 3.800) + L("M42 12H29M34 6l-6 6 6 6", 3),
 "inclinar_d": P(32, 10, 4.400) + L("M30 17l-6 13M24 30l3 13M24 30l-5 13", 3.800) + L("M6 12h13M14 6l6 6-6 6", 3),
 "hombro": P(24, 11, 5) + L("M9 40v-6c0-8 6-12 15-12s15 4 15 12v6", 3.600) + L("M18 36h12M26 31l5 5-5 5M22 31l-5 5 5 5", 2.800),
 "volar": F("M10 20h24v20H10z") + L("M22 20v-6c0-4 3-6 7-6h3", 3) + L("M38 4v5M44 9h-5M42 14l-3-3", 2.600),
 "arrastrar": P(10, 34, 4.200) + L("M15 38h12l10 4M28 38l6-6", 3.600) + L("M44 20H22M29 12l-8 8 8 8", 3.200),
 "reanimar": L("M24 41S7 31 7 19c0-6 4-9 8.500-9 4 0 7 2 8.500 6 1.500-4 4.500-6 8.500-6C37 10 41 13 41 19c0 12-17 22-17 22z") + L("M12 24h7l3-6 4 11 3-5h7", 2.800),
 "soltar": L("M24 6v22M15 20l9 9 9-9M8 40h32", 3.600),
 "radar": C(24, 24, 17) + C(24, 24, 8, 2.4) + L("M24 24L36 12", 3.200) + P(33, 28, 2.600) + P(16, 17, 2.200),
 "mina": L("M8 34c0-7 7-12 16-12s16 5 16 12v4H8z") + P(24, 29, 3) + L("M24 22v-7M15 24l-4-6M33 24l4-6", 3),
 "escudo": L("M24 5l16 6v12c0 10-7 17-16 20C15 40 8 33 8 23V11z"),
 "rayo": F("M27 4L10 27h11l-3 17 19-24H26z"),
 # --- modos
 "duelo": L("M8 8l26 26M40 8L14 34M30 38l8-8M10 30l8 8M36 36l5 5M12 36l-5 5", 3.400),
 "bandera": L("M12 5v39", 3.600) + F("M14 7c8-4 14 4 24 0v18c-10 4-16-4-24 0z"),
 "vagon": L("M5 13h38v20H5zM5 24h38M17 13v20M31 13v20", 2.800) + P(13, 38, 3.600) + P(35, 38, 3.600) + L("M1 33h4M43 33h4", 2.800),
 "corona": F("M6 14l9 8 9-14 9 14 9-8-4 22H10z") + F("M10 39h28v4H10z"),
 "bomba": C(21, 28, 14, 3.200) + L("M30 17l5-5M35 12c3-4 7-3 8 0", 3) + L("M21 20v8l5 4", 3),
 "maletin": L("M5 15h38v25H5zM17 15v-4a3 3 0 013-3h8a3 3 0 013 3v4M5 26h38", 3) + F("M20 23h8v7h-8z"),
 "mira": C(24, 24, 16) + C(24, 24, 7, 2.600) + L("M24 3v9M24 36v9M3 24h9M36 24h9", 3),
 "calavera": L(CAL) + P(18, 22, 3.600) + P(30, 22, 3.600) + L("M24 28v3M19 36v6M24 36v6M29 36v6", 2.800),
 "practica": C(24, 24, 18, 2.800) + C(24, 24, 10, 2.800) + P(24, 24, 3.600) ,
 # --- menú
 "jugar": F("M13 7l27 17-27 17z"),
 "fusil": F(FUSIL),
 "caja": L("M6 15l18-9 18 9v19l-18 9-18-9zM6 15l18 9 18-9M24 24v19M15 10.500l18 9", 2.800),
 "tienda": L("M8 19v22h32V19M5 19l4-12h30l4 12c0 3-2 5-5 5s-5-2-5-5c0 3-2 5-4.500 5S24 22 24 19c0 3-2 5-4.500 5S15 22 15 19c0 3-2 5-5 5s-5-2-5-5zM19 41V31h10v10", 2.800),
 "trofeo": L("M14 7h20v12c0 7-4 11-10 11s-10-4-10-11zM14 11H6c0 8 3 11 9 12M34 11h8c0 8-3 11-9 12M24 30v7M15 42h18M19 37h10", 3),
 "usuario": C(24, 15, 8) + L("M8 42c0-9 6-14 16-14s16 5 16 14", 3),
 "ajustes": L("M8 13h16M34 13h6M8 24h4M22 24h18M8 35h18M36 35h4", 3) + C(29, 13, 4.600) + C(17, 24, 4.600) + C(31, 35, 4.600),
 "salir": L("M28 8H10v32h18M20 24h22M34 15l9 9-9 9", 3.200),
 "contrato": L("M11 6h20l7 7v29H11zM18 20h13M18 28h13M18 35h8", 2.800),
 "moneda": C(24, 24, 17) + L("M29 17c-1-2-3-3-5-3-3 0-5.500 2-5.500 4.500C18.500 25 30 22 30 29c0 3-3 5-6 5s-5-1-6-3M24 10v4M24 34v4", 2.800),
 "reloj": C(24, 24, 17) + L("M24 13v11l8 5", 3),
 "gente": C(17, 16, 6) + C(33, 18, 5, 2.600) + L("M5 39c0-8 4-12 12-12s12 4 12 12M32 28c7 0 11 3 11 10", 3),
 "bajar": L("M24 6v24M14 21l10 10 10-10M8 41h32", 3.400),
 "listo": L("M9 25l10 10L40 13", 4),
 "candado": L("M11 21h26v21H11zM16 21v-6a8 8 0 0116 0v6", 3) + P(24, 31, 3),
 "cerrar": L("M11 11l26 26M37 11L11 37", 3.800),
 "atras": L("M29 9L14 24l15 15", 4),
 "adelante": L("M19 9l15 15-15 15", 4),
 "mapa": L("M5 11l12-5 14 5 12-5v31l-12 5-14-5-12 5zM17 6v31M31 11v31", 2.800),
 "nube": L("M14 38a9 9 0 01-1-18 12 12 0 0123-2 10 10 0 01-1 20z", 3),
 "tamano": L("M7 18V7h11M41 18V7H30M7 30v11h11M41 30v11H30", 3.200),
 "persona": C(24, 9, 5) + F("M15 17h18l3 14h-5l-1 13H18l-1-13h-5z"),
 "chispa": L("M24 5v10M24 33v10M5 24h10M33 24h10M11 11l7 7M30 30l7 7M37 11l-7 7M18 30l-7 7", 3),
 "agua": F("M24 5c7 10 13 16 13 24a13 13 0 01-26 0c0-8 6-14 13-24z"),
}
for n, c in I.items():
    open(os.path.join(D, n + ".svg"), "w").write(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48" width="96" height="96"><g fill="none" stroke="#fff" stroke-linecap="round" stroke-linejoin="round">{c}</g></svg>\n')
print(len(I), "iconos")
