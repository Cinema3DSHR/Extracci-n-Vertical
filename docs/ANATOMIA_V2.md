# Estado actual: UNA sola anatomía (v3)

**Decisión del dueño (30/11/2026):** el juego conserva únicamente la **v3** (hombre africano comprado + corazón, cerebro y ojos de Tripo3D + vasos de Z-Anatomy). Se sacó el selector de anatomías y se borraron del árbol de trabajo:
`assets/anatomy/fit` (Z-Anatomy completa, 216 MB), `assets/anatomy/fit_v2` (liviana de Tripo3D), `assets/anatomy_v2` (GLB y texturas de Tripo3D), los GLB grandes de `tools/anatomy` y `tools/anatomy_v2/fuente`. **Todo sigue en el historial de git**: `git checkout 68d9786 -- <ruta>` lo recupera.
Se conservaron: los scripts de construcción, los JSON chicos y las fuentes de Tripo3D usadas por la v3 (`tools/anatomy_v3/fuentes_tripo/`: corazón, cerebro y ojos).

**Por si sirve más adelante (anotado, no usado hoy):**
* De Z-Anatomy: músculos de **todo el cuerpo** (20 grupos), **nervios** (23 grupos), orejas, y la malla completa de vasos y órganos. Si hace falta, el dueño vuelve a subir Z-Anatomy y se toma sólo eso.
* De Tripo3D (v2): órganos con **texturas realistas** (pulmones, riñones, intestinos, digestivo) y un músculo con mapas PBR (color, normal, rugosidad). Sirven si algún día se quiere mostrar color más real sin costo de geometría.
* Fracturas de hueso en Blender (`fracture_bones*.py`), trazado por triángulos finos y el recorte por zona ya están en el motor y no dependen de las otras anatomías.

---

# Anatomía liviana (v2) — primera versión dentro del juego (opcional)

**Dónde está cada cosa.** `assets/anatomy_v2/fuentes/` guarda las piezas tal como salieron de Tripo y de Z-Anatomy.
`assets/anatomy_v2/*.glb` son las piezas **ensambladas**: todas en metros, ya ubicadas y corregidas contra el músculo
(`tools/anatomy_v2/ensamblar_v2.py`, 12 s con Blender). Esas son las que se pegan a los personajes.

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

## Ajuste contra el músculo (qué se corrigió y cómo se midió)

El músculo (`musculo.glb`) es la referencia del volumen del cuerpo. Se midió, altura por altura (cada 10 cm), cuánto
sobresalía el esqueleto por atrás y por los costados, y se corrigió con `deform()` en `ensamblar_v2.py`:

* **Tronco y columna:** el esqueleto estaba 1–5 cm más atrás que el músculo (columna y sacro asomaban por la espalda).
  Se adelantó y se comprimió en profundidad por tramos (y 0,85–1,5 m). Ahora el borde de atrás queda dentro del músculo a todas
  las alturas (tope: y 1,1 m, a ras).
* **Cráneo:** era 5 cm más profundo que la cabeza del músculo y sus órbitas quedaban a ±4,6 cm y 1,6 cm más arriba que los ojos
  del músculo. Se lo achicó (x −14 %, z −25 %) y se lo bajó 1,7 cm.
* **Ojos:** cada globo (de Tripo) se separa del par por componentes conectados, se escala a 26 mm y se centra en su órbita
  (±3,6 cm, y 1,617, z 0,064), que coincide con las aberturas de los ojos del músculo. Los ojos de Z-Anatomy no se usan.
* **Cadera:** el esqueleto era más ancho que el músculo; la pelvis se angostó un 12 %.
* **Clavículas:** sobresalían 4–6 mm por arriba del músculo; se bajó el hombro 12 mm.
* **Antebrazo y mano:** el esqueleto asomaba por delante del músculo; se llevó 2 cm hacia atrás.
* **Vasos:** los de brazos y piernas se meten dentro del volumen del músculo (se limitan a su rango x,z por altura, con 7 mm de
  margen); antes las arterias del antebrazo quedaban por fuera.
* **Aparato reproductor:** los genitales externos (testículos, glande, cuerpos cavernosos) se adelantaron 2,5 cm para que salgan
  por delante de la pelvis y no queden junto al colon; vejiga y próstata quedan dentro de la pelvis.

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
| Texturas en el teléfono (comprimidas, con mipmaps) | casi ninguna (colores por material) | ≈ 50 MB: 9 texturas de 2048 px (6 órganos + 3 del músculo) |
| Disco | 216 MB | ≈ 15 MB las piezas ensambladas (más 15 MB de fuentes) |

**Las texturas NO se bajan por peso.** El dueño pidió explícitamente calidad máxima: sólo se reducirán si una medición real
de fluidez en el teléfono muestra que las texturas la afectan. (Una vez se bajaron a 1024 px por iniciativa propia, sin medir
nada; se revirtió.) La fluidez sólo se puede medir en un teléfono real: el render por software de este entorno no sirve.

## Notas para pegarla a los personajes

* El esqueleto nuevo tiene las **palmas hacia adelante** (supinadas): al ajustarlo al personaje (palmas hacia el cuerpo)
  hay que girar antebrazo y mano 90° sobre su eje.
* Los personajes llevan casco y chaleco: la ventana de rayos X tiene que abrirse también sobre esa ropa.
* Referencias de ubicación de órganos y vasos: tres láminas de anatomía que pasó el dueño (corazón entre los pulmones,
  hígado a la derecha bajo el diafragma, estómago a la izquierda, intestinos en el abdomen, riñones atrás y arriba).

## Dentro del juego (primera pasada)

* `AnatomyBody.use_v2(true)` (llamarlo antes de `Game.new()`) hace que el juego use `assets/anatomy/fit_v2/<id>.scn` en vez de
  `assets/anatomy/fit/<id>.scn`. Por defecto sigue la anatomía actual: **nada cambia hasta que se active**. Las dos conviven.
* Cadena de construcción (todo en Blender / Godot sin interfaz): `nombrar_huesos.py` (nombres y costillas separadas) →
  `construir_fuente_v2.py` (fuente con 145 grupos, UV y texturas, palmas giradas hacia el cuerpo) →
  `fit_anatomy_v2.gd` (mismo ajuste con pesos de piel que `fit_anatomy.gd`; ~37 s por personaje) → `assets/anatomy/fit_v2/`.
* Peso medido: **28 MB** los 6 personajes (v1: 216 MB). Texturas de los órganos: `assets/anatomy_v2/tex/*.jpg`, a 2048 px.
* Comparación en el juego: `xvfb-run -a godot --path . --rendering-driver opengl3 tests/anatomia_shots.tscn -- <carpeta> v1|v2`.
* Los órganos con textura (pulmones, intestinos, riñones, corazón, cerebro, ojos) usan su textura de Tripo en la ventana de
  rayos X (`albedo_tex` + `use_tex` en el shader de `AnatomyBody`); el resto, los colores por sistema de siempre.

### Estado y problemas conocidos de esta pasada

* Tórax, pelvis y cuello: se ven bien dentro del personaje (costillas separadas con nombre, órganos en su lugar).
* **Manos y antebrazos: mal.** El giro de 90° de las palmas y el «meter dentro de la piel» las deforman (se ven aplastadas).
* Los vasos de Z-Anatomy se ven como cintas planas en la pelvis y las piernas (se les perdió volumen al ajustarlos).
* No hay fragmentos de huesos (rotura realista) en v2 todavía: los huesos se rompen sólo como marca de herida.
* Las clavículas y el hombro necesitan otro ajuste dentro de la ropa del personaje (casco, chaleco).

## v3: esqueleto y órganos de un paquete comprado + lo que faltaba (`AnatomyBody.use_version(3)`)

* **Licencia del paquete (comprado por el dueño):** se puede usar, **no se puede vender ni distribuir suelto**. Por eso el
  repositorio (que es **público**) NO contiene los archivos del paquete ni mallas intermedias: `fuentes_privadas/` está en
  `.gitignore`. Sólo van las mallas ya ajustadas dentro de cada personaje (`assets/anatomy/fit_v3/<id>.scn`, el producto final
  del juego) y los scripts de `tools/anatomy_v3/`, que no incluyen el modelo.
* Contenido: 147 huesos separados (las 24 costillas una por una, 12 vértebras torácicas, 7 cervicales, 5 lumbares, dedos de
  manos y pies, etc.), 47 órganos separados (pulmones con bronquios, hígado, vesícula, estómago, páncreas, bazo, intestinos,
  riñones, vejiga, próstata, testículos, miembro, tiroides, esófago, laringe) + corazón, cerebro y ojos de Tripo3D + arterias y
  venas principales de Z-Anatomy (aorta, cuello, brazos, muslos, piernas, pelvis). Sin sistema nervioso ni músculos.
* **Huesos rígidos:** cada hueso va atado 100 % a un solo hueso del personaje (`rigid` en `fit_anatomy_v3.gd`): no se
  deforman con la animación. Los órganos y vasos sí acompañan al cuerpo.
* Construcción: `construir_fuente_v3.py` (Blender) → `fit_anatomy_v3.gd` (Godot, ~75 s por personaje). Peso: 51 MB los 6.
* Pendiente: texturas del paquete en los huesos (hoy marfil liso), fragmentos de rotura de huesos, músculo.

## Daño, fracturas y desmembramiento en las tres anatomías (28/11/2026)

Probado con `tests/anatomia_disparos.tscn` (sin cámara lenta; dos tandas: `-- <carpeta> <1|2|3> 0` y `... 5`) y con la suite
completa en cada versión: `ANATOMY=1|2|3 tools/run_tests.sh` → **20 pruebas, 0 fallas en las tres**.

* **Cráneo sin abollar:** en el ajuste a los personajes lo RÍGIDO (huesos y órganos atados a un solo hueso) ya no se aprieta
  vértice por vértice contra la piel / el casco (eso deformaba el cráneo y arrugaba costillas y columna en la v2). Queda con su forma.
* **Órganos dentro de la caja torácica:** pulmones, corazón, hígado, estómago, bazo, páncreas, riñones, cerebro y ojos van atados
  rígidos al mismo hueso que las costillas / el cráneo: al apuntar o agacharse ya no se salen (antes tomaban pesos del hombro).
  Medido en la fuente: pulmones y corazón 100 % dentro del casco de las costillas; lo que asoma (estómago, vesícula, tiroides)
  está debajo del borde costal o en el cuello, como en la realidad.
* **v3, manos y pies:** la mano del paquete venía con la palma hacia adelante (se gira 90°); los dedos de la mano acompañan con
  los pesos de los dedos del personaje; el pie se ajusta tobillo → punta del pie (antes asomaban hasta 6 cm; ahora ≤ 1,6 cm en reposo).
* **v3, corazón, cerebro y ojos:** había un error que tomaba otra malla del paquete en lugar de la de Tripo3D; corregido.
* **Fracturas:** fragmentos de Voronoi de Blender para v2 (659) y v3 (639) (`tools/anatomy_v3/fracture_bones_v3.py`); cada
  DIENTE es una pieza que puede saltar. Esquirlas que salen volando según la munición: pistola 1-2, fusil 2-3, francotirador /
  escopeta de cerca 4-5 (los dientes, más).
* **Trazado de la bala:** la intersección de Godot ignoraba triángulos chicos (1-2 mm: dientes, corazón): ahora se traza en una
  copia ×100 (`AnatomyBody.TM_SCALE`). Mejora también la anatomía de siempre.
* **Boca:** un tiro a la altura de la boca rompe las arcadas dentarias que cruza y sigue (maxilar / mandíbula, cráneo, columna).
* **Torso:** el tiro entra a una profundidad al azar dentro del ancho del pecho (±8 cm), no siempre por la línea media: así
  pega en costillas, pulmones y corazón. El desvío en hueso es de 10-30° y sigue 30 cm; lo pegado al punto de desvío (≤ 1,2 cm)
  también se rompe.
* **Sangre pulsátil:** también en arterias de antebrazo, rodilla y pierna (y cuando la arteria la perfora una astilla de hueso).
* `data/anatomy_damage.json`: bazo, miembro, dedos, muñeca, cartílago costal, discos, hioides, arterias de pierna y rodilla.
* **Pendiente / límites:** la v2 (prueba) todavía tiene manos y pies que asoman (no se le aplicaron los arreglos de la v3);
  los dientes de la anatomía de siempre (v1) no tienen fragmentos; el cráneo de la v3 asoma ≤ 16 mm en algunos puntos de la cara.
