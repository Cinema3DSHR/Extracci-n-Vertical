#!/usr/bin/env python3
"""Genera datos/clasificacion_auto.md (tablas por categoría) a partir de datos/analisis_clips.json. Las reglas son heurísticas: ver docs/ANIMACIONES_CLASIFICACION.md."""
import json, os
HERE = os.path.dirname(os.path.abspath(__file__))
R = json.load(open(f"{HERE}/datos/analisis_clips.json"))
def v(r): return max(r['vel'], r['vel_raiz'])
def row(r):
    return (f"| `{r['ruta']}` | {r['dur']:.1f} | {r['alt_cadera']:.2f} | {v(r):.2f} | {r['dir']:.0f}/{r['dir_raiz']:.0f} | {r['cad']:.1f} | {r['paso']:.2f} | {r['ambos_apoyados']:.2f} | "
            f"{r['incl_torso_adelante']:.0f} | {r['manos_adelante']:.2f}/{r['manos_alt_vs_cadera']:.2f} | {(r['descripcion'] or '')[:46]} |")
HEAD = ("| clip | s | alt.cad | vel m/s | dir pies/raíz° | pasos/s | largo paso | 2 pies apoy. | inclin.° | manos adel/alt | descripción (traducción automática del índice) |\n"
        "|---|---|---|---|---|---|---|---|---|---|---|")
loc = [r for r in R if r['categoria'] in ('armas_shooter', 'caminar_correr') and r['dur'] > 0.5]
cats = [
 ("Paso táctico lento / paso y espera con arma al frente (de pie, silueta apenas baja)",
  lambda r: 0.74 <= r['alt_cadera'] <= 0.95 and 0.1 <= v(r) <= 1.0 and r['paso'] <= 0.36 and r['manos_adelante'] >= 0.15 and r['manos_alt_vs_cadera'] > -0.05 and r['cad'] < 2.6, loc),
 ("Agachado caminando (cadera 0,6–0,8)", lambda r: 0.6 <= r['alt_cadera'] < 0.8 and v(r) > 0.1 and r['manos_adelante'] >= 0.1, loc),
 ("Arrodillado / en cuclillas QUIETO (cadera < 0,58)", lambda r: 0.3 <= r['alt_cadera'] < 0.58 and v(r) < 0.1, [r for r in R if r['categoria'] in ('armas_shooter', 'caminar_correr', 'idle_parado')]),
 ("Gateo / a ras de suelo desplazándose (cadera < 0,45)", lambda r: r['alt_cadera'] < 0.45 and v(r) > 0.1 and r['categoria'] in ('caminar_correr', 'armas_shooter'), R),
 ("Heridos (nombre con injur/wound/limp/hurt/stagger)", lambda r: any(w in r['ruta'].lower() for w in ('injur', 'wound', 'limp', 'hurt', 'stagger')), R),
 ("Muertes / caídas que terminan BOCA ARRIBA", lambda r: r['categoria'] == 'caidas_muertes' and r['fin_alt_cadera'] < 0.3 and r['fin_pecho_mira_arriba'] > 0.6, R),
 ("Muertes / caídas que terminan BOCA ABAJO", lambda r: r['categoria'] == 'caidas_muertes' and r['fin_alt_cadera'] < 0.3 and r['fin_pecho_mira_arriba'] < -0.6, R),
 ("Muertes / caídas que terminan DE COSTADO u oblicuas", lambda r: r['categoria'] == 'caidas_muertes' and r['fin_alt_cadera'] < 0.3 and abs(r['fin_pecho_mira_arriba']) <= 0.6, R),
]
out = ["# Clasificación automática (medida sobre el esqueleto)\n", "Generado por `tools/anim_analisis/resumen.py` desde `datos/analisis_clips.json`. Las reglas son heurísticas; **verificar siempre mirando el clip en el laboratorio**.\n"]
for title, f, src in cats:
    rs = sorted([r for r in src if f(r)], key=lambda r: r['ruta'])
    out.append(f"\n## {title} — {len(rs)} clips\n\n{HEAD}")
    out += [row(r) for r in rs]
open(f"{HERE}/datos/clasificacion_auto.md", "w").write("\n".join(out) + "\n")
print("ok", sum(1 for _ in out))
