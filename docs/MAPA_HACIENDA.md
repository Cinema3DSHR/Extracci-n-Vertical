# Mapa «HACIENDA LA ROCA» (instalación grande + mina en la roca)

Pedido del dueño (14/12/2026): copiar tal cual el plano que mandó (casa grande, patios, autos y, atrás, una mina tallada en una roca
grande con pasillos y rieles), con ambientes por los que entren **hasta 4 operadores** para practicar CQB en equipo, texturas y colores
reales, y fotos de todo por cuadrantes con la cámara inclinada (como C90). Estado: **primera versión para revisar**; Godot todavía no lo carga.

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

## Pendiente
Correcciones del dueño sobre las fotos → horneado por caras → carga en Godot (colisiones de `partes` sólidas + roca invisible).
