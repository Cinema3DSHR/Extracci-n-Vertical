# LAB-02 · Complejo táctico (laboratorio de dos torres)

Mapa **interior** para modos por equipos, que se juega sólo en 1.ª y 3.ª persona. La referencia es el HTML que pasó el dueño el 18/12/2026 (`LAB02_Complejo_Tactico_3_Rutas_CORREGIDO.html`).
Sólo se armaron las instalaciones; el patio exterior no se hizo.

## Estado
- **Caminos limpios** (18/12): ningún mueble ni cobertura en rutas, distribuidores, pasillos ni pasos de las salas de transición.
- **Horneado** (18/12, con el OK del dueño): Cinema3DSHR `prerender/laboratorio/hornear.py` + `hornear_laboratorio.yml`, 89 zonas a 70 px/m, luces ×8 y techo. Resultado: Release **`lab02-horneado-v2`** (la v1 no tenía el cielorraso de la planta 1). Son 89 atlas WebP que pesan 15 MB, todos a 70 px/m o más, con 237 mil triángulos en total. Se revisan con `tools/laboratorio/horneado.tscn`.
- **Modos que va a tener el mapa** (pedido del dueño): Duelo por equipos, Conquista de zonas, Bomba, Deathmatch, y «Localiza y destruye»: a un jugador le aparece una estrella sobre la cabeza que todos ven; quien lo mata pasa a llevarla, y gana más experiencia quien aguante más tiempo con la estrella. Todavía no está programado.
- Todavía no está integrado al juego. Falta un script del paquete que levante colisiones, pisos y rampas y haga que el operador siga la altura del piso: `c90_actor` hoy fija y = 0.

## Planta (a escala real)
- **Dos torres de 24 × 30 m** (A al oeste, B al este, espejo de A), con tres niveles cada una: subsuelo −4,6 m, planta baja 0 y planta 1 +4,6 m (4,3 m de pared y losa de 0,3 m).
- **Tres rutas entre las torres** (26 m de separación):
  1. **Puente elevado vidriado** (P1, al norte).
  2. **Galería de planta media** (PB), con el núcleo de descontaminación en el medio.
  3. **Túnel de servicio minero** (S, al sur), con rieles y vagonetas.
- **Núcleo de escalera** en cada torre (x 0–6, z 10–18): dos tramos por nivel, cada uno es una «rampa» en el JSON.
- **Bases:** equipo A en el Vestíbulo de seguridad A y equipo B en el de la torre B.
- **Ambientes:** 45 en total. Planta baja: vestíbulo, análisis, servidores, seguridad, esclusa y distribuidor. Planta 1: vestuario/descontaminación, genética, control, criogenia, reuniones y antesala del puente. Subsuelo: residuos, andén del túnel, tablero eléctrico, máquinas, bombas y pasillo técnico.
- **Coberturas** marcadas `"a_proposito": true`: bancos, cajas militares, barreras, palets, vagonetas y tanques.
- **Ambientación:** carteles temáticos (riesgo biológico, nombres de sala sobre cada puerta con lector de tarjeta, carteles de nivel y de ruta) y afiches. En paredes: lavaojos, gabinetes de incendio, tableros y caños. En techo: ductos, rociadores y cámaras de seguridad.
- **Luz:** pocas luces encendidas, así que el ambiente queda oscuro.

## Herramientas
| Archivo | Qué hace |
|---|---|
| `tools/laboratorio/layout.py` | Genera `data/maps/laboratorio.json` (una sola descripción: partes, pisos, rampas, accesos, ambientes, luces, equipos). |
| `tools/laboratorio/validar.py` | Valida las reglas del dueño en los tres niveles: puertas de 1,0 × 2,05 m o más, nada tapa un paso, se llega a todo desde las dos bases (las escaleras incluidas) y el cupo de cada ambiente. **Debe dar 0 fallas.** Con `--imagen <carpeta>` deja una imagen por nivel. |
| `tools/laboratorio/vista.tscn` | Vista previa sin render: cortes por nivel y tomas interiores. Las OmniLight son sólo de vista previa; en el juego la luz viene horneada. |

```
python3 tools/laboratorio/layout.py
python3 tools/laboratorio/validar.py
xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --resolution 1600x900 tools/laboratorio/vista.tscn -- fotos_hacienda/lab [toma ...]
```

## En el juego (0.82): todo en alta
Por defecto (`todo_alta`, opción del panel) las 89 zonas quedan en alta: atlas importados con `compress/mode=2` (VRAM: ETC2 en Android, S3TC en PC),
188 MB en total. Se cargan 14 al entrar y el resto de a una por cuadro; no se sueltan. El vidrio grande es opaco espejado.

## En el juego (0.81)
**Dibujo:** las 89 zonas quedan en memoria desde el arranque con un atlas chico (1/8, `lab_<id>_b.webp`); se dibuja todo lo que está a ≤ 7 saltos
del grafo (o a 6 m), así el fondo nunca queda negro. Las zonas que se ven de cerca o dentro del cono de la cámara cambian a la textura de 70 px/m
(`lab_<id>.webp`), una por cuadro, con tope `Opt.zonas_alta` (14). Las mallas van en binario (`lab_<id>.bin`, Variants de Godot) y se leen en paralelo.
Preparación: `python3 tools/laboratorio/preparar_horneado.py <carpeta del tar>`. Cámara persona: lejano 95 m.
**Mapa (validador, 0 fallas):** `despejar_puertas()` saca el mueble entero (grupo `g`) que pise 1,4 m delante o detrás de cada puerta; `luz_minima()` agrega
plafones en los ambientes oscuros (más en el subsuelo); escaleras con aplique por tramo; regla nueva «pasos angostos» (no quedar trabado entre dos muebles).

## En el juego (0.78)
Menú → «LABORATORIO LAB-02». Código: `systems/map/laboratorio_map.gd`. Las 89 zonas se cargan por **cercanía** (mismo nivel, `radius`) y por **campo visual**
(cono de la cámara, hasta 34 m, a ≤ 3 saltos de puerta/escalera); ver la cabecera del script. Foto en juego: `tests/lab_juego.tscn`.
Verificado en el contenedor (render por software); **no medido en el Z2356**: memoria (cada zona ≈ 2k² RGBA con mips) y FPS están por medir con BVDiag.
