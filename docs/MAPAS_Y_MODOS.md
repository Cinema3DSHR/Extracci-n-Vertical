# Mapas y modos (0.94 · 24/12/2026)

> El modo principal desde la 0.99 es **NIGHTFALL**, la torre de extracción: está en `docs/NIGHTFALL.md`. Acá siguen los otros siete mapas y sus nueve modos.

Siete mapas prerenderizados y nueve modos, todos jugables contra bots. Pedido del dueño (23/12): seis mapas nuevos con el estilo y la compresión
del laboratorio, «frenéticos, muy intuitivos, con varias opciones», sin trabas ni lugares inaccesibles; modos de juego; menú con fotos.

## 1. Qué se investigó y qué se aplicó

| Regla | De dónde sale | Cómo quedó |
|---|---|---|
| Tres carriles legibles, con cruces entre ellos | [GamesRadar: cómo se hace un gran mapa de CoD](https://www.gamesradar.com/how-to-build-a-great-call-of-duty-multiplayer-map-according-to-the-players-that-know-the-game-best), [Game Developer: análisis de trazados](https://gamedeveloper.com/design/analyzing-level-layouts-to-improve-level-design-in-competitive-fps) | Rutas que no se pisan entre las dos bases, contadas por el validador (`rutas_min`): 4 en represa, petrolera, barco y hospital; 3 en PATIO 9; 2 en el tren (adentro y techos) |
| Que el recorrido fluya en círculo, sin callejones | [Deathmatch Map Design: The Architecture of Flow](https://www.gamedeveloper.com/design/deathmatch-map-design-the-architecture-of-flow) | A todos los ambientes se llega desde las dos bases, sin rincones encerrados |
| Cuellos de botella pocos y con rodeo | [GameDev.net: choke and capture points](https://gamedev.net/blogs/entry/1825626-mechanics-2-choke-and-capture-points) | Si un paso está tomado hay otro: nunca una única puerta entre los dos equipos |
| Un punto que se recuerda y ordena el mapa | [80.lv: multijugador de The Last of Us](https://80.lv/articles/the-last-of-us-multiplayer-level-design-process/) | Grúa, torre de perforación, casa del barco, patio del hospital, cascada, locomotora |
| El peso de un arma es animación + sonido + cámara | [PC Gamer: el combate de Tölva](https://www.pcgamer.com/the-secret-to-the-signal-from-tlvas-punchy-combat), [What makes a good game gun](https://pcgamer.com/what-makes-a-good-game-gun), [Weapon feel](https://www.wayline.io/blog/weapon-feel-indie-games) | Retroceso que se queda, arma que patea, cámara, casquillo, eco lejano |
| El tirador debe poder aprender el arma | [EA: gunplay de Battlefield V](https://www.ea.com/games/battlefield/news/gunplay-weapons-improvements-features-battlefield-5) | Los primeros tiros van a la mira; correr, girar de golpe y la ráfaga larga los abren, y se recupera sola |

## 2. Los mapas

| Id | Nombre | Ambientes / niveles | Jugadores | Lo que se aprende jugándolo | Chico |
|---|---|---|---|---|---|
| `represa` | LA REPRESA | 32 / 3 | 4–12 | Arriba se ve todo pero no hay dónde esconderse; abajo, las turbinas tapan los pasos | Sólo la central (6) |
| `petrolera` | PLATAFORMA TIFÓN | 20 / 3 | 4–12 | El que tiene la torre manda; la rejilla de abajo es la respuesta | Sólo la torre (6) |
| `tren` | EXPRESO 47 | 12 / 2 | 4–12 | Por adentro o por los techos: siempre hay dos maneras de llegar | Vagones: 5, 7, 9 u 11 |
| `barco` | EL AUSTRAL | 23 / 3 | 4–12 | El que sube y baja manda sobre el que espera | Casa y máquinas (6) |
| `hospital` | HOSPITAL SAN TELMO | 27 / 2 | 4–12 | Las alas claras son rápidas, las oscuras son tuyas | Patio y alas (8) |
| `laboratorio` | LAB-02 | 49 / 3 | 4–12 | Galería, puente o túnel: tres caminos que se cruzan en el núcleo | — |
| `contenedores` | PATIO 9 | 6 / 2 | 2–8 | Volvés a entrar y ya estás peleando | — |

«Chico» cierra pasos con cosas del lugar (`tamanos.chico` del mapa) y achica la pelea: mismo mapa, menos gente. Vale sólo la parte a la que se llega
caminando con los cierres puestos: el rectángulo solo no alcanza (en la represa dejaba adentro las dos puntas del coronamiento, del otro lado de las persianas). El tren es modular: los
vagones se repiten con variantes y hay una versión del mapa y de la red de caminos por largo (`mapa_5.json`, `nav_5.json`…).

## 3. Los modos (`data/modos.json`, `systems/modes/partida.gd`)

DUELO por equipos · CONQUISTA de zonas · VAGONES (sólo el tren) · REY DE LA COLINA · BOMBA · EXTRACCIÓN DEL MALETÍN · LOCALIZÁ Y DESTRUÍ («caza»)
· TODOS CONTRA TODOS · PRÁCTICA. Metas, minutos y tiempo de reaparición están en el JSON. Al terminar, `premios.gd` paga experiencia y créditos y
anota los contratos del día (`data/economy.json`: bajas, victorias, tiros a la cabeza, ganar en un mapa o en un modo).

**Bots** (`systems/ai/bot_tactico.gd`): caminan por la red de cada mapa (`nav_mapa.gd`), oyen los tiros, miran por turnos, reaccionan con demora
humana, tiran ráfagas, se cubren para recargar y no atraviesan paredes con la vista. Lejos del jugador se simulan con cuentas simples: por eso
entran 12. En duelo cada equipo empuja hacia el medio por caminos distintos.

### Cómo se elige la partida (0.99.9, `systems/ui/elegir_partida.gd`)
Siempre en este orden (`docs/REGLAMENTO_MAPAS.md` §2): **MODO → MAPA → REGLAS → JUGAR**. Los cuatro pasos quedan arriba con lo elegido; tocar uno hecho vuelve a él, y ATRÁS (el de la pantalla
o el del teléfono) desanda un paso sin perder nada. Desde REGLAS ya se puede jugar; el último paso es el resumen con MI EQUIPO. **AL AZAR**, en la portada y en el primer paso, arranca de un toque.

**La pantalla no conoce ningún modo ni ningún mapa: dibuja lo que dicen los datos.** Lo que falta (medidas, barras de distancia, rasgos) no se muestra.

| Archivo | Qué toma de ahí |
|---|---|
| `data/modos.json` | orden, nombre, icono, descripción y `reglas`: cada una es una fila de botones con el texto de sus opciones. El valor (número, negativo o texto) llega a la partida tal cual, en `reglas` |
| `data/fichas.json` | qué mapa está APROBADO para cada modo, con qué tamaño, largo y cantidades; temática, medidas, distancias y rasgos |
| `data/mapas.json` | nombre, lugar, fotos y plano |

- **Un modo sin ningún mapa APROBADO no aparece**, y un mapa que no está aprobado para ese modo tampoco. Las cantidades son sólo las aprobadas; si se cambia el tamaño y la elegida no vale, va a la más cercana y avisa.
- **Mapa sin bajar:** se baja desde su tarjeta o se elige igual: donde iría JUGAR dice cuánto pesa, lo baja y muestra el avance (`systems/ui/boton_mapa.gd`, el mismo de la extracción). AL AZAR usa sólo mapas bajados.
- **Mapa sin foto:** el color de su tema (`color` en la ficha, si se quiere elegir) y un icono. La portada se busca en `systems/ui/fotos/<id>_portada.webp` y después en `assets/mapas/<id>/portada.webp`: si llega con el paquete del mapa, aparece sola.
- **Se acuerda** de lo último de cada modo (`user://menu.cfg`, sección `rapidas`; `systems/ui/opciones_partida.gd`). Lo que ya no existe o dejó de estar aprobado cae en lo recomendado.
- **Campos opcionales en `modos.json`:** `gente` (texto fijo en lugar de la cantidad de jugadores) y `zonas` (marcarlas en el plano).
- **Medidas** (pantalla de 1600×720): lo que se lee, 18 o más; lo secundario, 16. Lo que se toca, 48 o más de alto y 8 o más de separación.
- **Prueba:** `tests/flujo.tscn` toca los botones de verdad en todos los modos y mide lo anterior (`-- menu`: sólo estas pantallas, unos segundos; `-- menu <carpeta>/`: con los tres archivos de esa carpeta, para probar
  datos antes de ponerlos). Fotos: `tests/menu_shots.tscn -- <salida> rapidas [carpeta/] [corto]`.

### Con qué se entra (0.99.7, `systems/modes/dotacion.gd`)
| | EXTRACCIÓN (la torre) | PARTIDAS RÁPIDAS (los otros nueve modos) |
|---|---|---|
| Dónde se prepara | contrato → PREPARAR EQUIPO → LISTO → avisos | MI EQUIPO, sin alijo ni mochila |
| Armas, piezas y protección | los tuyos, y si no salís se pierden | los mismos, nunca se pierden ni se gastan; el M4A1 y la M1911 de fábrica están siempre |
| Chaleco o casco gastado | se sigue gastando | entra como está y vuelve a eso en cada vida |
| Bala común | en cargadores que cargás antes de salir | no se acaba; tope por vida |
| Balas especiales, granadas y jeringas | las del alijo | las de la bolsa de las rápidas, aparte del alijo |
| Al morir | terminó la incursión | volvés con todo repuesto de la bolsa |
| Reponer | revisando muebles y cuerpos | pasando por encima de un caído: 25 % del tope de balas, una vez por cuerpo |

**La bolsa** (`Profile.selected.rap`, `data/economy.json` › `rapidas`): de bienvenida, 100 jeringas, 20 granadas, 10 de humo, 10 aturdidoras y 5 incendiarias. Por vida entran 3 jeringas, 2 granadas y 1 de
cada otra. Sólo se descuenta lo usado. PRÁCTICA no gasta nada. La jeringa devuelve 50 de vida en un segundo.

Topes de munición común: fusil y subfusil 120, tirador 60, precisión 30, escopeta 40, pistola 48. La especial, menos: flor e incendiaria 75 %, perforante 50 %; en escopeta, balón y dardos 60 %,
aliento de dragón 50 %, balón perforante 40 %, explosiva 20 %.

### Medallas (0.99.8, `systems/modes/medallas.gd`)
Sólo en las partidas rápidas; en la extracción no hay (regla del dueño: es más realista). Si una baja vale por varias cosas sale la de más galones; en el resumen se cuentan todas.

| Galones | Medalla | Cómo se gana |
|---|---|---|
| 1 | KILL | cualquier baja |
| 2 | HEADSHOT · QUEMARROPA · TIRO LEJANO | bala a la cabeza · a menos de 3 m · a más de 35 m |
| 2 | GRANADA · FUEGO | onda o esquirlas · quemado o con bala incendiaria |
| 2 | SILENCIOSO | con cuchillo o a golpes, o a quien llevaba 6 s sin ver a nadie y no llegó a verte |
| 2 | TRASPASADO | la bala cruzó una pared, un mueble o una puerta |
| 2 · 3 · 4 | DOBLE · TRIPLE · MULTI KILL | dos, tres y cuatro seguidas, con menos de 4 s entre una y otra |
| 3 | PRIMERA SANGRE · VENGANZA | la primera baja de la partida · al último que te eliminó |
| 4 | RACHA DE 5 · RACHA DE 10 | sin morir (la de 10, cada diez) |
| 4 | COLATERAL | dos con la misma bala |

## 4. Cómo se hace un mapa

1. **Trazado:** `tools/mapas/<id>.py` (usa `kit.py`, `piezas.py`, `catalogo.py`) escribe `assets/mapas/<id>/mapa.json`: una sola descripción para
   Godot (colisiones, pisos, zonas, bases) y para Blender (geometría, materiales, luces).
2. **Validador:** `python3 tools/mapas/validar.py <id>` debe dar **0 fallas**: escaleras con huella y altura reales, 1,95 m libres, puertas de
   1,0 × 2,05 m, nada encerrado, cupo por ambiente, rutas independientes entre bases, barandas en los bordes. Escribe también `nav.json`.
3. **Horneado (Cinema3DSHR, 60 máquinas):** `tools/mapas/enviar.sh`; flujo `hornear_mapas.yml`. Cada zona sale con su malla y un atlas a
   **70 px/m, igual que el laboratorio**. Sólo se hornea lo que un jugador puede ver. Exteriores: atlas de 2048² como máximo, lo lejano a 1 px/m
   con textura de detalle repetida; el cielo es una imagen chica y el agua es un shader liviano (idea del agua de Black Veil), no horneada.
4. **Integrar:** `python3 tools/mapas/preparar.py <id> <mapa.tar>` (también limpia franjas negras y juntas con `coplanares.py`: 1 a 2 min por mapa) (y `--fotos` para el menú) → `godot --headless --path . --import` →
   `python3 tools/mapas/catalogo_menu.py` (plano y datos del menú, `data/mapas.json`).
5. **Aligerar (partidas rápidas, 0.99.9), en este orden, y otra vez `--import` al final:**
   - `python3 tools/mapas/ver_rapidas.py <id> recortar`: saca los triángulos que no se ven desde ningún lugar donde pueda estar la cámara.
   - `python3 tools/mapas/reempaquetar.py <id>`: junta las islas de cada atlas y tira lo vacío. Una sola vez por horneado (vuelve a comprimir la imagen).
   - `python3 tools/mapas/ver_rapidas.py <id> celdas`: qué se ve desde cada celda, por tamaño y por variante (4 a 8 min cada una). **Si se mueve, agrega o parte
     una pieza hay que rehacerlo.** (`cerrar` es sólo el último paso, sobre lo ya calculado.)
   - `python3 tools/mapas/juego_rapidas.py`: `mapa*.json` → `juego*.json`, lo único que entra al paquete. **Después de tocar un `mapa*.json`, siempre**
     (`tools/run_tests.sh datos` avisa si quedó viejo).
   - `tests/visibles_rapidas.tscn` (MAPA, TAM, VAR): compara dibujar todo con dibujar lo que se ve, punto por punto, y cuenta dibujos y triángulos.
   - `tests/apariciones.tscn -- <id> [chico|-] [_variante]`: en todos los modos, todos aparecen adentro de los límites y donde se llega caminando.
6. **Mirar y jugar:** `tests/mapa_shots.tscn` (fotos) y `tests/partida_prueba.tscn -- <mapa> <modo> <segundos> - <por equipo> [chico|-] [_variante]`
   (partida sola: bajas por minuto, trabados, fuera del mapa, cuadros lentos).

En el juego los carga `systems/map/mapa_horneado.gd` (hereda de `laboratorio_map.gd`): nada de luces, sombras ni niebla de Godot.

## 5. Descarga

El lanzador de la APK baja sólo lo imprescindible (código, personajes, laboratorio, PATIO 9 y la torre NIGHTFALL). Los otros mapas son paquetes `mapa_<id>` con
`required: false`: se bajan de a uno desde el menú (`systems/core/paquetes.gd`), por partes de 16 MB que se retoman si se corta, con verificación
SHA-256. Prueba local: `tools/test_mapas.sh <id>`.

## 6. Medido y no medido

En el contenedor (no en el teléfono): ver `docs/CHANGELOG.md` 0.94 y «Partidas rápidas más fluidas» (0.99.9). **Ningún mapa nuevo se probó todavía en el Z2356.**
