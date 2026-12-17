# Mapa «HACIENDA LA ROCA» (instalación grande + mina en la roca)

Pedido del dueño (14/12/2026): copiar tal cual el plano que mandó (casa grande, patios, autos y, atrás, una mina tallada en una roca
grande con pasillos y rieles), con ambientes por los que entren **hasta 4 operadores** para practicar CQB en equipo, texturas y colores
reales, y fotos de todo por cuadrantes con la cámara inclinada (como C90). Estado: **v2 para revisar** (15/12): plano abierto, casa
abandonada de noche en 4 estilos, red de luz, puertas vivas y prueba con 4 operadores en Godot (`tests/hacienda_prueba.tscn`).

## Cómo está hecho
* `tools/hacienda/layout.py` → `data/maps/hacienda.json`: misma descripción única que C90 (Godot = colisiones/NPC; Blender = imagen).
  Medido sobre la imagen del dueño (1672 × 941 px) a **25 px = 1 m** → 66,9 × 37,6 m (rect 68 × 40 m).
* **Casa (41 ambientes):** cada habitación es una lista de rectángulos; las paredes salen solas de los bordes entre ambientes
  (exteriores 0,30 m, interiores 0,15 m), con dintel a 2,1 m. Puertas de **1,0 m o más** (pasillos y arcos de 1,2–2,4 m para que entre
  un equipo de 4 en fila), puertas dobles, portón del garaje y puerta de acero a la mina; ventanas automáticas en las paredes exteriores.
  Muebles: catálogo de C90 + autos, camioneta, fuente, escaleras del gran salón, lockers, armeros, racks, consolas, billar, vagonetas, barriles.
* **Mina:** 12 galerías (línea central + ancho de 2,2–3,8 m) dentro de un macizo de roca de 3,4 m: túnel de acceso con baranda, caverna
  central, anillo norte, pozo norte hasta la boca, galería sur, rampa diagonal, galerías oeste/este/del fondo y salida este; camino de
  la cantera a cielo abierto. Rieles con durmientes, postes y vigas de entibado, tablones (cortados en los cruces), faroles y vagonetas.
  La roca se describe en `mina` (galerías, zonas, alto, variación) y en piezas `"s": "roca"` de 4 × 4 m; la colisión de la roca son
  cajas invisibles de 0,5 m (`"invis": true`).
* **Arranque:** `inicios` = 4 puntos para el equipo (sur, frente a la entrada); 16 NPC repartidos por casa y mina.

## Reglas del dueño y cómo se cumplen (14/12/2026)
«Nada debe interrumpir una puerta o acceso a menos que sea a propósito; todo proporcional al personaje; en habitaciones grandes
hasta 6, medianas 3 o 4, chicas 2; tiene que funcionar para muerte por equipos.»
* **Acomodador** (en `layout.py`, con `tools/hacienda/rejilla.py`, celdas de 10 cm): cada mueble se prueba en su lugar; si pisa la
  zona libre de una puerta (ancho del vano + 0,2 m × 1,3 m de cada lado), la hoja abierta, una pared u otro mueble, se corre hasta 2,4 m
  (y se puede girar) dentro del mismo ambiente; si no entra, se saca. Después se buscan **rincones encerrados** (≥ 1 m² libre al que no se
  llega) y se saca el mueble más chico de ese ambiente que lo cierra. El generador imprime qué corrió y qué sacó.
* **Escala:** operador = cápsula del juego (radio 0,28 m, alto 1,74 m); puertas ≥ 1,0 m de ancho y 2,05 m de alto; galerías de la mina con
  rieles de 3,2 m (una vagoneta deja paso a los costados).
* **Validador** `python3 tools/hacienda/validar.py [--imagen x.png]`: puertas libres de los dos lados, se pasa caminando por todas,
  hojas que no chocan, bases A y B conectadas, cada ambiente alcanzable, sin rincones encerrados, galerías alcanzables y **cupo**
  (operadores parados con el fusil, círculos de 0,8 m sin tocarse en el lugar alcanzable): grande (≥ 24 m²) ≥ 6, mediano (9–24 m²) ≥ 4, chico ≥ 2.
  Estado: **0 fallas** (62 accesos, 41 ambientes). Verificado en el contenedor sobre la geometría; no probado jugando.
* **Bases por equipo** (`equipos`): A = patio sur frente a la entrada (6 puntos), B = camino de la cantera al noreste (6 puntos): B entra por la
  mina o por el norte, A por la casa.

## Imagen (Cinema3DSHR)
`prerender/hacienda/`: `escena.py` (arma el .blend; techos y bóvedas de la mina invisibles para la cámara: adentro alumbran los
faroles), `fotos.py` (cámara inclinada 60°, cuadrantes de 12 × 10 m + foto general), `bajar_texturas.py` (Poly Haven CC0, 31 texturas).
Flujo `fotos_hacienda.yml` (se dispara con `orden_fotos.json`; 25 trabajos en paralelo; Release `hacienda-fotos-v<N>`).
El horneado por caras (como `hornear.py` de C90) viene después de aprobar la imagen: las cajas ya sirven tal cual; para la roca
(malla de altura, no cajas) hay que sumar su atlas propio.

## v2 (15/12/2026): plano abierto + casa abandonada + red de luz + puertas vivas
Pedido del dueño: «habitaciones súper finas, el operador entra directo y sale»; casa desolada estilo apocalipsis zombi (luces bajas,
oscuro, alguna luz roja); 3–5 estilos tomando las referencias como ejemplo sin copiarlas; una capa PNG de luces y sombras que aclare u
oscurezca al personaje («una red tendida sobre la pantalla»), liviana y sin nada del motor; liberar el mapa y las entradas; sacar las
«4 tablas paradas» del centro y los árboles de adentro; puertas que se abran y cierren, reaccionen a cómo se las abre y mantengan
su sombra prerenderizada; probar siempre con operadores.

* **Plano más grande y abierto:** 20 px = 1 m (antes 25) → rect 84 × 48 m. Se juntaron las habitaciones angostas con su vecina
  (vestuario → garaje, servicio → comedor, escalera de servicio → cocina, depósitos → baño/estar, baño norte → oficina) y se sacaron
  las tiras. El validador ahora exige **lado mínimo 2,2 m** (pasillos, entrada y antesala 1,8 m) y **ningún árbol ni arbusto adentro**.
  Puertas comunes ≥ 1,0 m, exteriores 1,2 m, entrada principal doble de 2,0 m. 35 ambientes, 57 accesos, **0 fallas**.
* **Gran salón:** las «4 tablas paradas» eran las barandas de la escalera; la escalera se sacó. En su lugar: la araña caída en el piso,
  bolsas de arena y una mesa volcada como coberturas **a propósito** (`"a_proposito": true`).
* **Casa abandonada:** catálogo nuevo (sillas caídas, mesas volcadas, escombros, papeles, manchas de agua/aceite/sangre seca,
  colchones, cuadros caídos, autos quemados, neumáticos, tachos con fuego, plantas secas) y muebles más ralos; 40 % de las ventanas
  tapiadas con tablas; suciedad por ruido en espacio de mundo sobre todas las texturas, menos saturación.
* **Luces con tipo** (`luces[].tipo`): `lampara` (una por ambiente, con `azar` para prenderla o no según el estilo), `emergencia`
  (pasillos, cada ~6 m, con baliza), `vela` (45 % de los ambientes), `fuego` (tachos), `farol` (mina).
* **Estilos** (`ESTILO` en `prerender/hacienda/escena.py`): **luna** (luna fría, 12 % de las lámparas, velas, niebla azul),
  **roja** (casi negra, sólo balizas de emergencia rojas y algunos faroles), **fuego** (tachos y velas, humo naranja),
  **amanecer** (sol bajo gris, niebla espesa, todo apagado; adentro de la casa queda negro: es el más flojo).
  v1 → v2: la mina estaba demasiado clara (faroles 900 W → 6–10 %), luna y fuego salían casi iguales (luna 1,1 que entra por
  las ventanas; fuego sin luna, fuegos ×3 y más humo) y el amanecer salía negro. La niebla es una caja de 10 m de alto sobre el mapa (no del mundo:
  con niebla de mundo el amanecer salió negro).
* **Red de luz** (`fotos.py luz`): lámina blanca gris 0,8 a 1,0 m de altura que sólo ve la cámara, iluminada por todo, vista desde arriba
  a 8 px/m (672 × 384). En el juego `systems/map/hacienda_luz.gd` la lee **por vértice** según la posición XZ y multiplica el color del
  operador (y de las hojas de puerta): bajo una lámpara se aclara, en un pasillo negro casi desaparece (mínimo 5 %), junto al fuego se
  tiñe de naranja, bajo la baliza de rojo. Es una lectura de textura por vértice: sin luces, sombras ni niebla del motor.
  Mínimo de luz: 35 % para el jugador y su equipo (uno siempre se ve a sí mismo y a los suyos), 6 % para el rival (se pierde en lo negro).
  Tiñe también las pieles de línea (vienen marcadas `no_tech` y con `material_override`).
* **Fondo del juego:** vista cenital ortográfica del mismo render en 4 franjas de 21 × 48 m a 40 px/m (`orto_k`), sin hojas de puerta.
  `tools/hacienda/importar_estilos.py <carpeta>` → `assets/hacienda/<estilo>/orto_k.webp`, `luz.webp`, `manifiesto.json`
  (render `hacienda-estilos-v2`: 170–424 KB por estilo con las 4 franjas y la red de luz). Fuera del mapa, piso negro.
* **Puertas vivas** (`systems/interaction/hacienda_door.gd`, hereda de `c90_door.gd`): salen de `puertas[]` (estado cerrada /
  entreabierta / abierta / arrancada, ángulo, lado, madera o acero; doble hoja = dos hojas con bisagra en cada extremo). La hoja tiene
  **inercia**: caminar contra ella la abre según la velocidad y la palanca (empujar cerca del picaporte abre más fácil), con la mano se
  abre ~90° y se queda, la patada la manda contra el tope de 105° y rebota, al cerrarla se traba sola en el marco. Debajo lleva una
  mancha de sombra suave que gira con la hoja; la mancha y la hoja leen la red de luz, así la sombra sólo se nota donde hay luz.
* **Mapa en Godot** (`systems/map/hacienda_map.gd`): misma interfaz que `c90_map` (c90_game lo usa con `map_script`, `map_estilo`,
  `style_script = hacienda_luz`, `style_always`). Colisiones de las partes sólidas (menos hojas y dinteles), bordes del mapa, franjas
  del fondo y puertas vivas.
* **Prueba con operadores** (`tests/hacienda_prueba.tscn -- <carpeta> <estilo>`): 4 operadores en fila contra una puerta cerrada, el
  primero la empuja caminando (comprueba que se abre y que se aleja de él), entra la fila, otro patea una segunda puerta (tope y rebote),
  se cierra (se traba), y fotos de un operador bajo la luz más fuerte y en el lugar más oscuro.
* **Rocas en triángulos:** la roca ya es una malla de altura (cuadrícula de 0,25 m) que se puede partir en triángulos planos; para el
  horneado por caras va a su propio atlas (las cajas de la casa usan el de C90). Las curvas no hacen falta: con caras de 25 cm a 40 px/m
  el render ya se ve curvo.

## Pendiente
Elección del dueño entre los estilos → horneado por caras (cámara inclinable) → partida jugable con bases A/B.

## C90 en emergencia roja (15/12/2026)
El dueño eligió «emergencia roja» y pidió probarla primero en C90 (el mapa chico). Detalle y archivos en `docs/CHANGELOG.md` 0.54. Para llevarla a la
Hacienda grande: subir la luz mínima de los ambientes (en C90 cada ambiente lleva su baliza + relleno; en la Hacienda `roja` sólo había balizas en
pasillos y salían habitaciones negras), usar `puertas[]` ya existente y la misma red de luz. Pendiente hasta que el dueño pruebe C90 en el teléfono.

## v3 · Galpón de cantera y circuito (17/12/2026)
Mapa 84 × 72 m. Sector nuevo al sur (galpón + playa de carga) que cierra el circuito para partidas online y trae el objetivo «Carga de cantera».
Detalle, distancias y archivos: `docs/CHANGELOG.md` 0.63. Comandos: `python3 tools/hacienda/layout.py` (regenera `hacienda.json`),
`python3 tools/hacienda/validar.py` (reglas del dueño, 0 fallas), `python3 tools/hacienda/circuito.py` (anillo y equilibrio de distancias),
`tools/hacienda/vista3d.tscn` (revisión 3D sin render). Pendiente: aprobación del plano → hornear el sector con Cinema3DSHR → modo de juego de la carga.
