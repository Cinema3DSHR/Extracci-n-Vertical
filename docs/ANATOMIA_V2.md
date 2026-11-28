# Anatomía liviana (v2) — en construcción

Reemplazo de la anatomía de Z-Anatomy (1,81 M de triángulos por personaje, 216 MB en los 6 `.scn`) por piezas separadas
y livianas. **Todavía no está conectada al juego**: los modelos están en `assets/anatomy_v2/` y se probaron sólo en
capturas (ver `docs/CHANGELOG.md`). Mismo plano de juego, mismo esqueleto de personaje: la idea es pegarlas con
`tools/anatomy/fit_anatomy.gd` igual que la anatomía actual.

## Piezas (cada una es un GLB aparte; unos 249 000 triángulos en total, 6,5 MB en archivos)

| Pieza | Archivo | Triángulos | Origen |
|---|---|---|---|
| Esqueleto (98 piezas sueltas `tripo_part_N`, sin nombres todavía) | `esqueleto.glb` | 39 440 | Tripo3D (hecho por el dueño) |
| Músculo (una sola malla con textura; se saca para dejar ver el interior) | `musculo.glb` | 38 318 | Tripo3D (dueño); ojos quitados con `tools/anatomy_v2/musculo_sin_ojos.py` |
| Corazón con grandes vasos | `corazon.glb` | 9 976 | Tripo3D (imagen → 3D, 30 créditos) |
| Cerebro con cerebelo y tronco | `cerebro.glb` | 12 000 | Tripo3D |
| Ojos (par) | `ojos.glb` | 7 960 | Tripo3D (los generados por Tripo; no se usan los de Z-Anatomy) |
| Pulmones con tráquea y bronquios | `pulmones.glb` | 11 978 | Tripo3D |
| Intestinos | `intestinos.glb` | 11 954 | Tripo3D |
| Riñones con uréteres | `rinones.glb` | 7 993 | Tripo3D |
| Hígado, estómago, páncreas y vesícula (4 objetos con nombre) | `digestivo.glb` | 14 284 | Z-Anatomy (la del juego), simplificada |
| Arterias y venas: aorta, cuello, brazo, antebrazo, muslo, rodilla, pierna, pelvis (ambos lados) | `vasos.glb` | 79 686 | Z-Anatomy (la del juego) |
| Testículos, epidídimos, glande, cuerpos cavernoso y esponjoso, glándulas seminales, vejiga, próstata, uretra | `reproductor.glb` | 11 326 | Z-Anatomy (la del juego) |
| Tiroides y esófago | `tiroides_esofago.glb` | 4 016 | Z-Anatomy (la del juego) |

Las piezas de Z-Anatomy se pasan por `tools/anatomy_v2/importar_anatomia_juego.py`, que las deforma (correspondencia
lineal por tramos en Y y corrimiento en Z) para que calcen sobre el esqueleto nuevo. Sin sistema nervioso (decisión del
dueño: sólo cerebro y ojos). Se descartaron: el modelo de órganos completo de Tripo (más grande que el esqueleto), las
arterias hechas a mano en Blender y el grupo hígado/estómago de Tripo (páncreas enorme, una sola malla soldada).

## Cómo encajan (coordenadas de Godot, persona de 1,75 m de pie, X horizontal, Y arriba, frente = +Z)

Los GLB de Tripo salen girados: para mirar de frente hace falta yaw 270° (corazón 180°). Tamaños y centros usados en las
capturas (`ancho × alto × fondo`, centro):

| Pieza | Tamaño (m) | Centro (m) |
|---|---|---|
| Pulmones | 0,27 × 0,36 × 0,18 | (0, 1,30, −0,055) |
| Intestinos | 0,27 × 0,24 × 0,14 | (0, 0,975, −0,02) |
| Riñones | 0,19 × 0,28 × 0,05 | (0, 1,02, −0,10) |
| Corazón (inclinado 35°) | 0,10 × 0,14 × 0,075 | (0,03, 1,25, 0,005) |
| Cerebro | 0,14 × 0,115 × 0,17 | (0, 1,675, −0,045) |
| Ojos (par) | 0,075 × 0,026 × 0,026 | (0, 1,615, 0,05) |

Las piezas de Z-Anatomy ya vienen en su sitio (`importar_anatomia_juego.py`). Medido contra la caja torácica del esqueleto (y 1,116–1,473 m, z hasta +0,048): los pulmones llegan a y 1,48 (la tráquea sube por el cuello a propósito) y z +0,035; el corazón a z +0,042; ninguna otra pieza del tórax sobrepasa las costillas. El modelo de órganos «completo»
que el dueño pasó primero se descartó: era más grande que el esqueleto y no entraba en la caja torácica.

## Pendiente

* Ponerle nombre a cada hueso (costillas, vértebras, falanges…) y fracturarlos con la misma regla (`fracture_bones.py`).
* Cerrar los cortes de las piezas del esqueleto (sólo 2 de 98 son sólidos cerrados).
* Bazo (Z-Anatomy no lo trae) y glándulas suprarrenales (vienen dentro de los riñones de Z-Anatomy). Pegar todo a los 6 personajes con pesos de piel y probar en las 8 poses.
* Costilla rota que pincha un órgano: el órgano se perfora y pierde líquido (reutilizar `Injuries` / `anatomy_damage.json`).
* Ventana de rayos X sobre el músculo: prototipo de shader con esfera y borde quemado (`discard` dentro del radio).

## Costos de Tripo3D (`docs/tripo/ledger.jsonl`)

Imagen 5 créditos · imagen → 3D con textura 30 · imagen → 3D con piezas separadas 40. Una imagen del aparato reproductor
fue rechazada por la política de contenido de Tripo (no cobró): se usa el de Z-Anatomy. Los vasos (80 000 triángulos) son lo
más pesado después del esqueleto y el músculo: se pueden simplificar más si hace falta.

## Peso (medido sobre los archivos de `assets/anatomy_v2/`)

| | Actual (Z-Anatomy, 6 personajes) | Nueva |
|---|---|---|
| Triángulos por personaje | 1 810 468 (1 023 293 sin los fragmentos de huesos) | 248 931 |
| Mallas en memoria (posición, normal, UV, índices) | — | 7,6 MB (una vez) |
| Texturas en el teléfono (comprimidas, con mipmaps) | casi ninguna (colores por material) | 12,6 MB a 1024 px (eran 50 MB a 2048 px) |
| Disco | 216 MB | 6,5 MB las piezas + ≈ 30 MB al pegarlas a los 6 personajes |

La cifra de «≈ 30 MB» sale de la proporción medida en los `.scn` actuales (216 MB / (6 × 1,81 M triángulos) ≈ 20 bytes por
triángulo, con pesos de piel) aplicada a 249 000 triángulos × 6 personajes. Es una estimación: se mide de verdad cuando
se ajusten con `fit_anatomy.gd`. Las texturas de los órganos y del músculo se bajaron de 2048 a 1024 píxeles con
`tools/anatomy_v2/bajar_texturas.py`.

## Notas para pegarla a los personajes

* El esqueleto nuevo tiene las **palmas hacia adelante** (supinadas): al ajustarlo al personaje (palmas hacia el cuerpo)
  hay que girar antebrazo y mano 90° sobre su eje.
* Los personajes llevan casco y chaleco: la ventana de rayos X tiene que abrirse también sobre esa ropa.
* Referencias de ubicación de órganos y vasos: tres láminas de anatomía que pasó el dueño (corazón entre los pulmones,
  hígado a la derecha bajo el diafragma, estómago a la izquierda, intestinos en el abdomen, riñones atrás y arriba).
