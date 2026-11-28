# Anatomía liviana (v2) — en construcción

Reemplazo de la anatomía de Z-Anatomy (1,81 M de triángulos por personaje, 216 MB en los 6 `.scn`) por piezas separadas
y livianas. **Todavía no está conectada al juego**: los modelos están en `assets/anatomy_v2/` y se probaron sólo en
capturas (ver `docs/CHANGELOG.md`). Mismo plano de juego, mismo esqueleto de personaje: la idea es pegarlas con
`tools/anatomy/fit_anatomy.gd` igual que la anatomía actual.

## Piezas (cada una es un GLB aparte; unos 158 000 triángulos en total, 14,3 MB)

| Pieza | Archivo | Triángulos | Origen |
|---|---|---|---|
| Esqueleto (98 piezas sueltas `tripo_part_N`, sin nombres todavía) | `esqueleto.glb` | 39 440 | Tripo3D (hecho por el dueño) |
| Músculo (una sola malla con textura; se saca para dejar ver el interior) | `musculo.glb` | 38 318 | Tripo3D (dueño); ojos quitados con `tools/anatomy_v2/musculo_sin_ojos.py` |
| Corazón con grandes vasos | `corazon.glb` | 9 976 | Tripo3D (imagen → 3D, 30 créditos) |
| Cerebro con cerebelo y tronco | `cerebro.glb` | 12 000 | Tripo3D |
| Ojos (par) | `ojos.glb` | 7 960 | Tripo3D |
| Pulmones con tráquea y bronquios | `pulmones.glb` | 11 978 | Tripo3D |
| Hígado, vesícula, estómago, páncreas, bazo (una malla) | `higado_estomago.glb` | 11 992 | Tripo3D |
| Intestinos | `intestinos.glb` | 11 954 | Tripo3D |
| Riñones con uréteres | `rinones.glb` | 7 993 | Tripo3D |
| Arterias principales (aorta, ilíacas, femorales, carótidas, subclavias, braquiales, radiales, tibiales) | `arterias.glb` | 4 756 | Blender, `tools/anatomy_v2/build_vasos.py` |
| Testículos, epidídimos, cordones y miembro | `aparato_reproductor.glb` | 1 940 | Blender, `tools/anatomy_v2/build_repro.py` |

Sin sistema nervioso (decisión del dueño: sólo cerebro y ojos).

## Cómo encajan (coordenadas de Godot, persona de 1,75 m de pie, X horizontal, Y arriba, frente = +Z)

Los GLB de Tripo salen girados: para mirar de frente hace falta yaw 270° (corazón 180°). Tamaños y centros usados en las
capturas (`ancho × alto × fondo`, centro):

| Pieza | Tamaño (m) | Centro (m) |
|---|---|---|
| Pulmones | 0,27 × 0,37 × 0,20 | (0, 1,31, −0,045) |
| Hígado y estómago | 0,28 × 0,20 × 0,14 | (0, 1,11, −0,02) |
| Intestinos | 0,27 × 0,24 × 0,14 | (0, 0,975, −0,02) |
| Riñones | 0,19 × 0,28 × 0,05 | (0, 1,02, −0,10) |
| Corazón (inclinado 35°) | 0,10 × 0,14 × 0,08 | (0,03, 1,25, 0,02) |
| Cerebro | 0,14 × 0,115 × 0,17 | (0, 1,675, −0,045) |
| Ojos (par) | 0,075 × 0,026 × 0,026 | (0, 1,615, 0,05) |

Ningún órgano sobresale por delante de las costillas (comprobado de frente y de perfil). El modelo de órganos «completo»
que el dueño pasó primero se descartó: era más grande que el esqueleto y no entraba en la caja torácica.

## Pendiente

* Ponerle nombre a cada hueso (costillas, vértebras, falanges…) y fracturarlos con la misma regla (`fracture_bones.py`).
* Cerrar los cortes de las piezas del esqueleto (sólo 2 de 98 son sólidos cerrados).
* Separar hígado / estómago / páncreas / bazo por color (hoy son una malla).
* Vejiga (los uréteres cuelgan libres). Pegar todo a los 6 personajes con pesos de piel y probar en las 8 poses.
* Costilla rota que pincha un órgano: el órgano se perfora y pierde líquido (reutilizar `Injuries` / `anatomy_damage.json`).
* Ventana de rayos X sobre el músculo: prototipo de shader con esfera y borde quemado (`discard` dentro del radio).

## Costos de Tripo3D (`docs/tripo/ledger.jsonl`)

Imagen 5 créditos · imagen → 3D con textura 30 · imagen → 3D con piezas separadas 40. Una imagen del aparato reproductor
fue rechazada por la política de contenido de Tripo (no cobró): se modeló en Blender.
