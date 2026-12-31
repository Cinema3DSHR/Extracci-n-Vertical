# Mapas y modos (0.99.10 · 26/12/2026)

> **Desde la 0.99.10 el único mapa es MERIDIANO** (`docs/MERIDIANO.md`): la extracción es el edificio entero y las partidas rápidas se juegan en pedazos cerrados de él (las arenas, `mer_<x>`). Los siete mapas de abajo
> **ya no se ofrecen ni se publican** (`RETIRADOS` en `tools/mapas/catalogo_menu.py`, la lista de `build.yml`); el juego los borra del teléfono solo (`paquetes.gd _retirar`, unos 80 MB). Sus archivos quedan en el repositorio y algunas pruebas los usan.
> Reglamento de las partidas rápidas: `docs/REGLAMENTO_MAPAS.md`.

## 1. Qué se investigó y qué se aplicó

| Regla | De dónde sale | Cómo quedó |
|---|---|---|
| Tres carriles legibles, con cruces entre ellos | [GamesRadar: cómo se hace un gran mapa de CoD](https://www.gamesradar.com/how-to-build-a-great-call-of-duty-multiplayer-map-according-to-the-players-that-know-the-game-best), [Game Developer: análisis de trazados](https://gamedeveloper.com/design/analyzing-level-layouts-to-improve-level-design-in-competitive-fps) | Rutas que no se pisan entre las dos bases, contadas por el validador (`rutas_min`): 4 en represa, petrolera, barco y hospital; 3 en PATIO 9; 2 en el tren (adentro y techos) |
| Que el recorrido fluya en círculo, sin callejones | [Deathmatch Map Design: The Architecture of Flow](https://www.gamedeveloper.com/design/deathmatch-map-design-the-architecture-of-flow) | A todos los ambientes se llega desde las dos bases, sin rincones encerrados |
| Cuellos de botella pocos y con rodeo | [GameDev.net: choke and capture points](https://gamedev.net/blogs/entry/1825626-mechanics-2-choke-and-capture-points) | Si un paso está tomado hay otro: nunca una única puerta entre los dos equipos |
| Un punto que se recuerda y ordena el mapa | [80.lv: multijugador de The Last of Us](https://80.lv/articles/the-last-of-us-multiplayer-level-design-process/) | Grúa, torre de perforación, casa del barco, patio del hospital, cascada, locomotora |
| El peso de un arma es animación + sonido + cámara | [PC Gamer: el combate de Tölva](https://www.pcgamer.com/the-secret-to-the-signal-from-tlvas-punchy-combat), [What makes a good game gun](https://pcgamer.com/what-makes-a-good-game-gun), [Weapon feel](https://www.wayline.io/blog/weapon-feel-indie-games) | Retroceso que se queda, arma que patea, cámara, casquillo, eco lejano |
| El tirador debe poder aprender el arma | [EA: gunplay de Battlefield V](https://www.ea.com/games/battlefield/news/gunplay-weapons-improvements-features-battlefield-5) | Los primeros tiros van a la mira; correr, girar de golpe y la ráfaga larga los abren, y se recupera sola |

## 2. Los mapas de antes (retirados)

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

Dieciséis modos contra bots más PRÁCTICA. Metas, minutos, reaparición y todo lo que se puede elegir están en el JSON (`reglas`); **ningún modo nombra un mapa**, salvo TOMA (`solo`: el avión).

| Grupo | Modos |
|---|---|
| Por equipos | DUELO · BAJA CONFIRMADA · CONQUISTA (tres zonas) · REY DE LA COLINA · CUARTEL GENERAL · CONQUISTA DE VAGONES · EXTRACCIÓN DEL MALETÍN · FRANCOTIRADORES |
| Ataque y defensa | TOMA (0.99.39, sólo en OPERACIONES) |
| Rondas a una vida | BOMBA · ELIMINACIÓN POR RONDAS · 1 VS 1 · 2 VS 2 |
| Cada uno por su cuenta | TODOS CONTRA TODOS · JUEGO DE ARMAS · LOCALIZÁ Y DESTRUÍ («caza») |

- **Los modos nuevos** son una clase chica cada uno en `systems/modes/reglas/` (`chapas`, `cuartel`, `escalera`, `rondas`), sobre `regla.gd`. Para sumar otro: heredar de ahí, anotarlo en `partida.REGLAS` y en `data/modos.json`.
- **Volver a entrar** (`systems/modes/aparicion.gd`, reglas R11 a R16): arma solo su lista de lugares con la red de caminos; nunca a la vista de un rival ni a menos de 10 m si hay otro lugar; no repite; por equipos,
  detrás de los propios. Si en ese momento todo está a la vista, espera un ratito: 1,5 s como mucho el jugador y 2,5 s los demás. La torre no lo usa.
- **Orden parejo:** en cada cuadro los participantes se procesan del derecho o del revés, para que el equipo 1 no tire siempre primero.
- **Final:** por meta o por reloj; empatados, muerte súbita (90 s). Las rondas sin definir abren un PUNTO FINAL en el medio.
- Al terminar, `premios.gd` paga experiencia y créditos y anota los contratos del día (`data/economy.json`: bajas, victorias, tiros a la cabeza, ganar en un mapa o en un modo).

**Bots** (`systems/ai/bot_tactico.gd`): caminan por la red de cada mapa (`nav_mapa.gd`), oyen los tiros, miran por turnos, reaccionan con demora
humana, tiran ráfagas, se cubren para recargar y no atraviesan paredes con la vista. Lejos del jugador se simulan con cuentas simples: por eso
entran 12. En duelo cada equipo empuja hacia el medio por caminos distintos.

### TOMA (0.99.39, `systems/modes/reglas/toma.gd`)
Un bando ataca y el otro defiende; se elige en REGLAS. Los sectores se toman en orden (A → B → C → cabina) y lo tomado no se recupera.
- **Atacantes:** vuelven mientras queden refuerzos; cada sector tomado suma refuerzos y tiempo. **Defensores:** vuelven mientras conserven C; caído C, los que quedan se juegan la cabina con una sola vida.
- **Se gana** atacando: tomar la cabina o bajar al último defensor sin reaparición. Defendiendo: dejarlos sin refuerzos y sin gente, o que se acabe el tiempo (con un atacante adentro del sector hay prórroga).
- Entre sector y sector hay una pausa (`ABRE`) para que la defensa se acomode. Cada bando vuelve de su lado (`vale_lugar`).
- **Prueba:** `tests/toma.tscn` (orden, reaparición, refuerzos y las cuatro maneras de terminar).

### Cómo se elige la partida (0.99.9, `systems/ui/elegir_partida.gd`)
**Desde la 0.99.39 primero se elige el mundo:** MERIDIANO (pedazos de la torre), OPERACIONES (mapas propios con misión: atacar, defender, poner la bomba; hoy el avión) o EXTRA (mapas genéricos sin misión: el baldío; si no hay ninguno en la lista, no se muestra). Sale de `grupo` en `data/mapas.json`; cada mundo muestra sólo sus mapas y sus modos.

Después, siempre en este orden (`docs/REGLAMENTO_MAPAS.md` §2): **MODO → MAPA → REGLAS → JUGAR**. Los cuatro pasos quedan arriba con lo elegido; tocar uno hecho vuelve a él, y ATRÁS (el de la pantalla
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
| | EXTRACCIÓN (la torre) | PARTIDAS RÁPIDAS (los demás modos) |
|---|---|---|
| Dónde se prepara | contrato → PREPARAR EQUIPO → LISTO → avisos | la misma pantalla, desde MI EQUIPO → JUGAR (0.99.35) |
| Armas, piezas y protección | los tuyos, y si no salís se pierden | los mismos, nunca se pierden ni se gastan; el M4A1 y la M1911 de fábrica están siempre |
| Chaleco o casco gastado | se sigue gastando | entra como está y vuelve a eso en cada vida |
| Bala común | se compra y va en los cargadores | gratis: el cargador vacío o a medias entra lleno |
| Balas especiales | se compran y se gastan | se compran y se gastan al tirarlas; las de repuesto van en la mochila y los cargadores se llenan solos de ahí. Al terminarse, sigue solo con la común (0.99.36) |
| Cargadores | los del chaleco y el cinturón | los mismos, en cada vida; si no llevás ninguno, 2 prestados |
| Granadas y jeringas | las del alijo | las de la bolsa de las rápidas, aparte del alijo |
| Al morir | terminó la incursión | volvés con los mismos cargadores, llenos |
| Reponer | revisando muebles y cuerpos | pasando por encima de un caído: 25 % de lo que entra en tus cargadores, una vez por cuerpo |

**La bolsa** (`Profile.selected.rap`, `data/economy.json` › `rapidas`): de bienvenida, 100 jeringas, 20 granadas, 10 de humo, 10 aturdidoras y 5 incendiarias. Por vida entran 3 jeringas, 2 granadas y 1 de
cada otra. Sólo se descuenta lo usado. PRÁCTICA no gasta nada. La jeringa devuelve 50 de vida en un segundo.

Escopetas de tubo y revólveres: tus cartucheras y, hasta el tope (escopeta 40, pistola 48), comunes gratis. En ESCALERA el arma y las balas las pone el modo. La especialidad CARGA suma cargadores.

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

## 3 bis. Qué tiene que traer un mapa (o una arena)

Los modos, las apariciones y la herramienta de medir andan con cualquier mapa que traiga esto. **Una arena puede ser un pedazo de un mapa más grande:** se anota como un tamaño, `tamanos.<nombre>`, con sus propios límites, cierres,
bases, zonas y sitios; el nombre es libre y puede haber muchas en el mismo mapa. Comprobado con un mapa pelado (sólo bases y red de caminos) y con una arena inventada adentro de otro mapa (`tests/medir_partidas`, `tests/apariciones`): anduvieron todos los modos menos VAGONES (una partida de cada uno, sin errores).

**Siempre** (`assets/mapas/<id>/mapa.json` → `juego.json`; coordenadas en metros, `[x, z]`, y la altura aparte en `y`):

| Campo | Forma | Para qué |
|---|---|---|
| `nav.json` | `p` puntos, `e` uniones, `c` reparo; lo escribe `tools/mapas/validar.py` | Por dónde caminan los bots, dónde se vuelve a entrar, coberturas. Sin esto no hay partida |
| `equipos.A` y `equipos.B` | `{"yaw", "y", "puntos": [[x, z], …]}` | Dónde arranca cada equipo. Un punto por jugador del equipo, a 1,1 m o más entre sí. Es también la base donde se entrega el maletín. **La base A es siempre la que ataca en BOMBA** |
| `inicio`, `inicio_y` | `[x, z]`, altura | Dónde se para el que recorre el mapa; las partidas casi no lo usan |
| `rect`, `niveles`, `pisos`, `rampas`, `partes`, `accesos`, `zonas` | los del validador y el horneado | Choques, plano del visor e imagen |

**Si el modo lo pide, y opcionales:**

| Campo | Forma | Sin él |
|---|---|---|
| `captura` | `[{"id", "n", "rect": [x0, z0, x1, z1], "y"}]` | No hay conquista, colina, cuartel ni vagones. Las rondas arman solas su punto final de 6 × 6 m a mitad de camino |
| `bombas` | dos: `[{"id": "A", "c": [x, z], "y"}, {"id": "B", …}]` | No hay bomba |
| `juego` | `{"conquista": [3 ids], "colina": [ids en orden], "vagones": [ids de A a B]}` | Conquista: la primera, la del medio y la última yendo de A a B. Colina y cuartel: todas |
| `centro` | id de una zona | El maletín y el punto final van a la zona más pareja entre las dos bases |
| `reaparecer` | `[[x, z, y], …]` (ojo: la altura va al final) | Los lugares salen solos de la red de caminos: hasta 110 |
| `tamanos.<nombre>` | `{"n", "rect", "cierres", "max"}` y, si son propios, `equipos`, `captura` (ids), `bombas`, `juego`, `centro` | El mapa se juega entero. Vale sólo el pedazo más grande al que se llega caminando con los cierres puestos |
| `jugadores` | `[mín, máx]` en total | `ficha.py` prueba de 4 a 12 |

**Mínimos por modo.** Los exige `ficha.py` antes de jugar nada (números en `UMBRALES`); «igual» = lo de la primera fila. Todavía no hay un mínimo de metros cuadrados: lo decide la medición.

| Modo | Zonas y sitios | Terreno |
|---|---|---|
| Todos los de equipos | — | Dos caminos distintos entre las bases, y que desde una base no se vea la otra |
| CONQUISTA | 3 zonas; dos entradas o más cada una | igual |
| COLINA · CUARTEL | 3 zonas o más (la partida las va recorriendo); dos entradas o más | igual |
| VAGONES | Zonas en fila, impar, de A a B; el modo lleva `solo` con el id del mapa en `data/modos.json` | Por adentro y por arriba, o dos pasillos |
| BOMBA | 2 sitios a 12 m o más entre sí (o en otro piso), dos entradas o más, más cerca de B que de A | igual |
| MALETÍN | Un centro (o lo busca solo) | igual |
| RONDAS · 1 VS 1 · 2 VS 2 | Nada (o una zona en el medio) | igual. Lo que dure la ronda se ve jugando |
| FRANCOTIRADORES | Nada | 10 % o más de las líneas de tiro de más de 35 m, y tres caminos para rodear al que tiene la línea |
| TODOS · ARMAS · CAZA | Nada | Dos caminos. Son los que más lugares escondidos piden: con seis, en 533 m² de pasillos abiertos (hospital chico), no siempre había uno libre |

**Referencia medida (DUELO de 3 contra 3, 20 partidas cada uno, aprobados):** de 315 a 577 m² caminables (52 a 96 por jugador), de 29 a 42 m caminando entre las bases, tres a cinco caminos y de 44 a 77 lugares para volver.
Son cuatro mapas que se van a retirar: sirve de punto de partida, y **cada arena se mide igual**.

### Medir un mapa nuevo
1. `python3 tools/mapas/validar.py <id>` y, si se tocó el mapa, `python3 tools/mapas/juego_rapidas.py <id>`.
2. Anotar el mapa en `docs/mapas/descripciones.json` (número de ficha, tema, tipos, rasgos).
3. `python3 tools/mapas/ficha.py medir <carpeta> <id>` → `juntar <carpeta> [versión]` → `escribir`. Unos 7 s por partida; se puede cortar y seguir. Escribe `data/fichas.json` y la tabla de abajo.
4. `tools/run_tests.sh fichas`, `tests/modos.tscn` (reglas y modos) y `tests/apariciones.tscn -- <id> [tamaño|-]`.

Para mirar de cerca: `tests/medir_mapa.tscn` (terreno: caminos, líneas de tiro, entradas) y `tests/medir_partidas.tscn` (partidas). En esta última, **para comparar lados se usa sólo «cuentas»** y semillas con `x` (mismo mapa, lados cambiados);
los otros modos de medir le dan ayudas al jugador y el equipo 1 gana casi siempre.

### Mapas y modos aprobados
<!-- fichas:desde -->
| Modo | represa | petrolera | tren | barco | hospital | laboratorio | contenedores | mer_galeria | mer_estacion | mer_cocheras | mer_super | mer_deposito | mer_muelles | mer_banco | mer_laboratorio | mer_electronica | mer_cine | mer_bolera | mer_pileta | mer_gimnasio | mer_tecnica | mer_armeria | mer_terraza | mer_piso | mer_expreso | avion | tren_carga |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TOMA | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — | 2 a 8 (21) | 4 vagones 2 a 8<br>5 vagones 2 a 8<br>6 vagones 2 a 8<br>7 vagones 3 a 8<br>8 vagones 3 a 8 (99) |
| CONFLICTO | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — | 10 vagones 4 a 8 (15) |
| DUELO | grande 1 a 6<br>chico 3 (20) | grande 1 a 6<br>chico 3 (20) | 5 vagones 1 a 6<br>7 vagones 1 a 6<br>9 vagones 1 a 6<br>11 vagones 1 a 6 | grande 1 a 6<br>chico 3 (20) | grande 1 a 6<br>chico 3 (20) | 1 a 6 | 1 a 4 (2) | 4 a 6 (9) | 4 a 6 (9) | 2 a 5 (12) | 2 a 3 (6) | 2 a 3 (6) | 2 a 4 (9) | 2 a 3 (6) | 2 a 3 (6) | 2 (6) | 2 a 3 (6) | 2 a 3 (6) | 2 a 3 (6) | 2 a 3 (6) | 2 a 3 (6) | 2 a 3 (6) | 4 a 6 (9) | 2 a 4 (9) | 4 a 6 (9) | — | 4 vagones 2 a 8<br>5 vagones 2 a 8<br>6 vagones 2 a 8<br>7 vagones 4 a 8<br>8 vagones 4 a 8 (93) |
| CONFIRMADA | grande 2 a 6<br>chico 2 a 3 | grande 2 a 6<br>chico 2 a 3 | 5 vagones 2 a 6<br>7 vagones 2 a 6<br>9 vagones 2 a 6<br>11 vagones 2 a 6 | grande 2 a 6<br>chico 2 a 3 | grande 2 a 6<br>chico 2 a 4 | 2 a 6 | 2 a 4 | 4 a 6 (9) | 4 a 6 (9) | 2 a 5 (12) | 2 a 3 (6) | 2 a 3 (6) | 2 a 4 (9) | 2 a 3 (6) | 2 a 3 (6) | 2 (6) | 2 a 3 (6) | 2 a 3 (6) | 2 a 3 (6) | 2 a 3 (6) | 2 a 3 (6) | 2 a 3 (6) | 4 a 6 (9) | 2 a 4 (9) | 4 a 6 (9) | — | — |
| CONQUISTA | grande 2 a 6<br>chico 2 a 3 | grande 2 a 6<br>chico 2 a 3 | no | 2 a 6 | grande 2 a 6<br>chico 2 a 4 | 2 a 6 | 2 a 4 | a medias (9) | 4 a 6 (9) | 2 a 5 (12) | 2 a 3 (6) | 2 a 3 (6) | 2 a 4 (9) | 2 a 3 (6) | 2 a 3 (6) | a medias (6) | 2 a 3 (6) | no | 2 a 3 (6) | 2 a 3 (6) | 2 a 3 (6) | 2 a 3 (6) | a medias (9) | 2 a 4 (9) | no | — | — |
| COLINA | grande 2 a 6<br>chico 2 a 3 | grande 2 a 6<br>chico 2 a 3 | no | 2 a 6 | grande 2 a 6<br>chico 2 a 4 | 2 a 6 | 2 a 4 | a medias (9) | 4 a 6 (9) | 2 a 5 (12) | 2 a 3 (6) | 2 a 3 (6) | 2 a 4 (9) | 2 a 3 (6) | 2 a 3 (6) | 2 a 3 (6) | 2 a 3 (6) | no | 2 a 3 (6) | 2 a 3 (6) | 2 a 3 (6) | 2 a 3 (6) | a medias (9) | 2 a 4 (9) | no | — | — |
| CUARTEL | grande 2 a 6<br>chico 2 a 3 | grande 2 a 6<br>chico 2 a 3 | no | 2 a 6 | grande 2 a 6<br>chico 2 a 4 | 2 a 6 | 2 a 4 | 5 (9) | 2 a 6 (2) | a medias (12) | 2 a 3 (6) | 2 a 3 (6) | 2 a 4 (9) | 2 a 3 (6) | 2 a 3 (6) | 3 (6) | 2 a 3 (6) | no | 2 a 3 (6) | 2 a 3 (6) | 2 a 3 (6) | 2 a 3 (6) | a medias (9) | 2 a 4 (9) | no | — | — |
| VAGONES | — | — | 5 vagones 2 a 6<br>7 vagones 2 a 6<br>9 vagones 2 a 6<br>11 vagones 2 a 6 | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — | 4 a 6 (9) | — | 5 vagones 2 a 8<br>7 vagones 4 a 8 (36) |
| BOMBA | grande 2 a 6<br>chico 2 a 3 | grande 2 a 6<br>chico 2 a 3 | no | 2 a 6 | grande 2 a 6<br>chico 2 a 4 | 2 a 6 | 2 a 4 | a medias (9) | a medias (6) | a medias (12) | a medias (6) | a medias (6) | a medias (9) | no | 2 (6) | a medias (6) | no | 2 a 3 (6) | a medias (6) | a medias (6) | a medias (6) | a medias (6) | a medias (9) | 2 a 4 (9) | no | — | — |
| ELIMINACIÓN | grande 2 a 6<br>chico 2 a 3 | grande 2 a 6<br>chico 2 a 3 | 5 vagones 2 a 6<br>7 vagones 2 a 6<br>9 vagones 2 a 6<br>11 vagones 2 a 6 | grande 2 a 6<br>chico 2 a 3 | grande 2 a 6<br>chico 2 a 4 | 2 a 6 | 2 a 4 | 4 a 6 (9) | 4 a 6 (9) | a medias (12) | a medias (6) | a medias (6) | a medias (9) | a medias (6) | a medias (6) | a medias (6) | a medias (6) | a medias (6) | a medias (6) | a medias (6) | a medias (6) | a medias (6) | 4 a 6 (9) | 3 a 4 (9) | 4 a 6 (9) | — | — |
| MALETÍN | grande 2 a 6<br>chico 2 a 3 | grande 2 a 6<br>chico 2 a 3 | 5 vagones 2 a 6<br>7 vagones 2 a 6<br>9 vagones 2 a 6<br>11 vagones 2 a 6 | grande 2 a 6<br>chico 2 a 3 | grande 2 a 6<br>chico 2 a 4 | 2 a 6 | 2 a 4 | 4 a 6 (9) | 4 a 6 (9) | 2 a 5 (12) | 2 a 3 (6) | 2 a 3 (6) | 2 a 4 (9) | 2 a 3 (6) | 2 a 3 (6) | a medias (6) | 2 a 3 (6) | 2 a 3 (6) | 2 a 3 (6) | 3 (6) | 2 a 3 (6) | 2 a 3 (6) | 4 a 6 (9) | 2 a 4 (9) | 4 a 6 (9) | — | — |
| ARMAS | grande 1 a 6<br>chico 1 a 3 | grande 1 a 6<br>chico 1 a 3 | 5 vagones 1 a 6<br>7 vagones 1 a 6<br>9 vagones 1 a 6<br>11 vagones 1 a 6 | grande 1 a 6<br>chico 1 a 3 | grande 1 a 6<br>chico 1 a 4 | 1 a 6 | 1 a 4 | a medias (9) | a medias (9) | a medias (12) | a medias (6) | a medias (6) | a medias (9) | 2 (6) | 2 (6) | 2 (6) | a medias (6) | a medias (6) | a medias (6) | a medias (6) | 3 (6) | a medias (6) | a medias (9) | 2 (9) | a medias (9) | — | — |
| TODOS | grande 1 a 6<br>chico 1 a 3 | grande 1 a 6<br>chico 1 a 3 | 5 vagones 1 a 6<br>7 vagones 1 a 6<br>9 vagones 1 a 6<br>11 vagones 1 a 6 | grande 1 a 6<br>chico 1 a 3 | grande 1 a 6<br>chico 1 a 4 | 1 a 6 | 1 a 4 | a medias (9) | a medias (9) | a medias (12) | a medias (6) | 2 (6) | a medias (9) | 1 a 3 (2) | 2 (6) | a medias (6) | 2 (6) | 2 (6) | 2 (6) | a medias (6) | a medias (6) | a medias (6) | a medias (9) | 2 (9) | a medias (9) | — | — |
| CAZA | grande 1 a 6<br>chico 1 a 3 | grande 1 a 6<br>chico 1 a 3 | 5 vagones 1 a 6<br>7 vagones 1 a 6<br>9 vagones 1 a 6<br>11 vagones 1 a 6 | grande 1 a 6<br>chico 1 a 3 | grande 1 a 6<br>chico 1 a 4 | 1 a 6 | 1 a 4 | a medias (9) | a medias (9) | a medias (12) | a medias (6) | a medias (6) | a medias (9) | 2 (6) | 2 (6) | a medias (6) | a medias (6) | a medias (6) | a medias (6) | a medias (6) | 2 (6) | a medias (6) | a medias (9) | 2 (9) | a medias (9) | — | — |
| 1 VS 1 | grande 1<br>chico 1 | grande 1<br>chico 1 | 5 vagones 1<br>7 vagones 1<br>9 vagones 1<br>11 vagones 1 | grande 1<br>chico 1 | grande 1<br>chico 1 | 1 | 1 | 1 (3) | 1 (3) | 1 (3) | 1 (3) | 1 (3) | 1 (3) | 1 (3) | 1 (3) | 1 (3) | 1 (3) | a medias (3) | 1 (3) | 1 (3) | 1 (3) | 1 (3) | 1 (3) | 1 (3) | 1 (3) | — | — |
| 2 VS 2 | grande 2<br>chico 2 | grande 2<br>chico 2 | 5 vagones 2<br>7 vagones 2<br>9 vagones 2<br>11 vagones 2 | grande 2<br>chico 2 | grande 2<br>chico 2 | 2 | 2 | 2 (3) | 2 (3) | 2 (3) | 2 (3) | 2 (3) | 2 (3) | 2 (3) | 2 (3) | 2 (3) | 2 (3) | 2 (3) | 2 (3) | 2 (3) | 2 (3) | 2 (3) | 2 (3) | 2 (3) | 2 (3) | — | — |
| FRANCOS | 2 a 6 | no | no | no | no | no | no | no | no | no | no | no | no | no | no | no | no | no | no | no | no | no | 4 a 6 (9) | no | no | — | — |
| PRÁCTICA | grande 1 a 6<br>chico 1 a 3 | grande 1 a 6<br>chico 1 a 3 | 5 vagones 1 a 6<br>7 vagones 1 a 6<br>9 vagones 1 a 6<br>11 vagones 1 a 6 | grande 1 a 6<br>chico 1 a 3 | grande 1 a 6<br>chico 1 a 4 | 1 a 6 | 1 a 4 | 1 a 6 | 1 a 6 | 1 a 5 | 1 a 3 | 1 a 3 | 1 a 4 | 1 a 3 | 1 a 3 | 1 a 3 | 1 a 3 | 1 a 3 | 1 a 3 | 1 a 3 | 1 a 3 | 1 a 3 | 1 a 6 | 1 a 4 | 1 a 6 | — | — |

Los números son jugadores por equipo aprobados (en los modos sin equipos, la mitad del total). Entre paréntesis, las partidas en que se apoya.

**Por qué no, o a medias:**

- `represa`: FRANCOS — CHICO: no tiene líneas largas.
- `petrolera`: FRANCOS — No tiene líneas largas.
- `tren`: CONQUISTA — Las zonas están en fila: para eso está la conquista de vagones. COLINA — Las zonas están en fila: para eso está la conquista de vagones. CUARTEL — Las zonas están en fila: para eso está la conquista de vagones. BOMBA — Los dos sitios quedan en el mismo pasillo. FRANCOS — A las líneas largas no hay por dónde rodearlas.
- `barco`: CONQUISTA — CHICO: entran 2 zonas y hacen falta 3. COLINA — CHICO: entran 2 zonas y hacen falta 3. CUARTEL — CHICO: entran 2 zonas y hacen falta 3. BOMBA — CHICO: un sitio queda más cerca del que ataca. FRANCOS — No tiene líneas largas.
- `hospital`: FRANCOS — No tiene líneas largas.
- `laboratorio`: FRANCOS — No tiene líneas largas.
- `contenedores`: FRANCOS — No tiene líneas largas.
- `mer_galeria`: CONQUISTA — Las zonas casi no se pelean (0 % del tiempo). COLINA — Las zonas casi no se pelean (10 % del tiempo). BOMBA — El que ataca gana el 83 %. ARMAS — 10 % cae antes de los 5 s de volver. TODOS — 12 % cae antes de los 5 s de volver. CAZA — 10 % cae antes de los 5 s de volver. FRANCOS — A las líneas largas no hay por dónde rodearlas.
- `mer_estacion`: BOMBA — La bomba casi nunca se planta. ARMAS — Se arranca con un rival a la vista. TODOS — Se arranca con un rival a la vista. CAZA — Se arranca con un rival a la vista. FRANCOS — A las líneas largas no hay por dónde rodearlas.
- `mer_cocheras`: CUARTEL — 9 % cae antes de los 5 s de volver. BOMBA — Las rondas duran 15 s. ELIMINACIÓN — Las rondas duran 15 s. ARMAS — 12 % cae antes de los 5 s de volver. TODOS — 20 % cae antes de los 5 s de volver. CAZA — 17 % cae antes de los 5 s de volver. FRANCOS — A las líneas largas no hay por dónde rodearlas.
- `mer_super`: BOMBA — Las rondas duran 11 s. ELIMINACIÓN — Las rondas duran 11 s. ARMAS — Se arranca con un rival a la vista. TODOS — Se arranca con un rival a la vista. CAZA — Se arranca con un rival a la vista. FRANCOS — No tiene líneas largas.
- `mer_deposito`: BOMBA — Las rondas duran 15 s. ELIMINACIÓN — Las rondas duran 13 s. ARMAS — Se arranca con un rival a la vista. CAZA — Se arranca con un rival a la vista. FRANCOS — No tiene líneas largas.
- `mer_muelles`: BOMBA — Las rondas duran 16 s. ELIMINACIÓN — Las rondas duran 15 s. ARMAS — 5 % vuelve a la vista de un rival. TODOS — 4 % vuelve a la vista de un rival. CAZA — 5 % vuelve a la vista de un rival. FRANCOS — No tiene líneas largas.
- `mer_banco`: BOMBA — No hay dos sitios para plantar. ELIMINACIÓN — Las rondas duran 11 s. FRANCOS — A las líneas largas no hay por dónde rodearlas.
- `mer_laboratorio`: ELIMINACIÓN — Las rondas duran 11 s. FRANCOS — No tiene líneas largas.
- `mer_electronica`: CONQUISTA — 9 % cae antes de los 5 s de volver. BOMBA — Las rondas duran 16 s. ELIMINACIÓN — Las rondas duran 12 s. MALETÍN — 11 % cae antes de los 5 s de volver. TODOS — Se arranca con un rival a la vista. CAZA — Se arranca con un rival a la vista. FRANCOS — No tiene líneas largas.
- `mer_cine`: BOMBA — No hay dos sitios para plantar. ELIMINACIÓN — Las rondas duran 10 s. ARMAS — Se arranca con un rival a la vista. CAZA — Se arranca con un rival a la vista. FRANCOS — A las líneas largas no hay por dónde rodearlas.
- `mer_bolera`: CONQUISTA — Entran 2 zonas y hacen falta 3. COLINA — Entran 2 zonas y hacen falta 3. CUARTEL — Entran 2 zonas y hacen falta 3. ELIMINACIÓN — Las rondas duran 9 s. ARMAS — Se arranca con un rival a la vista. CAZA — 4 % vuelve a la vista de un rival. 1 VS 1 — Las rondas duran 7 s. FRANCOS — A las líneas largas no hay por dónde rodearlas.
- `mer_pileta`: BOMBA — Las rondas duran 18 s. ELIMINACIÓN — Las rondas duran 9 s. ARMAS — Se arranca con un rival a la vista. CAZA — Se arranca con un rival a la vista. FRANCOS — A las líneas largas no hay por dónde rodearlas.
- `mer_gimnasio`: BOMBA — Las rondas duran 17 s. ELIMINACIÓN — Las rondas duran 11 s. ARMAS — Se arranca con un rival a la vista. TODOS — Se arranca con un rival a la vista. CAZA — Se arranca con un rival a la vista. FRANCOS — No tiene líneas largas.
- `mer_tecnica`: BOMBA — Las rondas duran 16 s. ELIMINACIÓN — Las rondas duran 13 s. TODOS — Se arranca con un rival a la vista. FRANCOS — No tiene líneas largas.
- `mer_armeria`: BOMBA — Las rondas duran 16 s. ELIMINACIÓN — Las rondas duran 10 s. ARMAS — Se arranca con un rival a la vista. TODOS — Se arranca con un rival a la vista. CAZA — Se arranca con un rival a la vista. FRANCOS — A las líneas largas no hay por dónde rodearlas.
- `mer_terraza`: CONQUISTA — Las zonas casi no se pelean (0 % del tiempo). COLINA — Las zonas casi no se pelean (2 % del tiempo). CUARTEL — Las zonas casi no se pelean (6 % del tiempo). BOMBA — El que ataca gana el 94 %. ARMAS — 12 % cae antes de los 5 s de volver. TODOS — 13 % cae antes de los 5 s de volver. CAZA — 11 % cae antes de los 5 s de volver.
- `mer_piso`: FRANCOS — A las líneas largas no hay por dónde rodearlas.
- `mer_expreso`: CONQUISTA — Las zonas están en fila: para eso está la conquista de vagones. COLINA — Las zonas están en fila: para eso está la conquista de vagones. CUARTEL — Las zonas están en fila: para eso está la conquista de vagones. BOMBA — Los dos sitios quedan en el mismo pasillo. ARMAS — Se arranca con un rival a la vista. TODOS — Se arranca con un rival a la vista. CAZA — Se arranca con un rival a la vista. FRANCOS — No tiene líneas largas.
- `tren_carga`: TOMA — 10 VAGONES: ese largo es para otro modo. CONFLICTO — 4 VAGONES, 5 VAGONES, 6 VAGONES, 7 VAGONES, 8 VAGONES: ese largo es para otro modo. DUELO — 10 VAGONES: ese largo es para otro modo. VAGONES — 4 VAGONES, 6 VAGONES, 8 VAGONES, 10 VAGONES: ese largo es para otro modo.
<!-- fichas:hasta -->

### Antes y después (26/12/2026, todo en la computadora)
Mismos mapas, modos y semilla, con la cabeza de un bot llevando al jugador: 17 partidas antes (código `cda76b6`) y las mismas 17 después (`4282595`): represa y petrolera grandes (7 cada una) y barco grande (3).

| 17 partidas | Antes | Después |
|---|---|---|
| Vuelve a la vista de un rival | 24 de 767 (3,1 %) | 10 de 1.115 (0,9 %) |
| Vuelve a menos de 10 m de un rival | 15 (2,0 %) | 0 |
| Vuelve donde ya había aparecido o caído | 12,4 % | 5,3 % |
| Arranca con un rival a la vista | 29 de 240 | 2 de 240 (los dos en TODOS, represa) |
| **Cae antes de los 5 s de volver** | 20 (2,6 %) | **55 (4,9 %): empeoró** |
| Conquista, cuánto dura (3 partidas) | 86, 74 y 93 s | más de 240 s las tres (se cortaron ahí) |

- **Por qué se cae antes:** en estos tres mapas grandes ahora se vuelve a pelear antes (de 7,4 a 6,2 s, la mediana de las partidas); es la explicación más probable, no está probada. Por mapa quedó en 4,9 % (represa), 6,1 % (petrolera) y 2,0 % (barco), dentro del tope de 8 %. TODOS (9,3 %) y CAZA (8,7 %) lo pasan.
- **Todo junto, el 4,9 % está pegado al tope de 5 %:** con esta cantidad de partidas no alcanza para asegurar que se cumple.

Con «cuentas» (todos iguales), DUELO de 3 contra 3 en los tamaños chicos, 82 partidas y 7.645 vueltas: cae antes de los 5 s el 3,5 %; a la vista, 0,3 %; arranques con un rival a la vista, 0; invulnerables pasados los 2 s, 0.

**Lados** (las mismas 82, mitad con los lados cambiados): el equipo 1 ganó 48 (59 %, entre 48 y 69 con el margen de error) con el 50,7 % de las bajas; la base A ganó 42 (51 %, entre 41 y 62). No alcanza para decir que haya ventaja, ni para descartar una chica.

| Mapa (chico) | Partidas | Ganó la base A | Margen del 95 % |
|---|---|---|---|
| represa | 20 | 35 % | 18 a 57 |
| petrolera | 20 | 60 % | 39 a 78 |
| barco | 20 | 55 % | 34 a 74 |
| hospital | 20 | 50 % | 30 a 70 |

**Después de esas partidas** se corrigió otra cosa en las apariciones: cuando había que esperar, miraba siempre los mismos primeros lugares y podía rendirse habiendo otros libres (lo encontró `tools/run_tests.sh reaparecer`). Los números de arriba son de antes de esa corrección; repetidas las 20 de hospital chico con el código final, cae antes de los 5 s el 6,0 % (antes 5,8 %) y vuelve a la vista el 0,9 % (antes 0,8 %): igual.

## 4. Cómo se hace un mapa

1. **Trazado:** `tools/mapas/<id>.py` (usa `kit.py`, `piezas.py`, `catalogo.py`) escribe `assets/mapas/<id>/mapa.json`: una sola descripción para
   Godot (colisiones, pisos, zonas, bases) y para Blender (geometría, materiales, luces).
2. **Validador:** `python3 tools/mapas/validar.py <id>` debe dar **0 fallas**: escaleras con huella y altura reales, 1,95 m libres, puertas de
   1,0 × 2,05 m, nada encerrado, cupo por ambiente, rutas independientes entre bases, barandas en los bordes. Escribe también `nav.json`.
3. **Horneado (Cinema3DSHR, 60 máquinas):** `tools/mapas/enviar.sh`; flujo `hornear_mapas.yml`. Cada zona sale con su malla y un atlas a
   **70 px/m, igual que el laboratorio**. Sólo se hornea lo que un jugador puede ver. Exteriores: atlas de 2048² como máximo, lo lejano a 1 px/m
   con textura de detalle repetida; el cielo es una imagen chica y el agua es un shader liviano (idea del agua de Black Veil), no horneada.
   **Repartir parejo antes de lanzar** (dueño, 30/12/2026; en el avión un solo pedazo de 376 m² tuvo a todos esperando más de dos horas): medir cada zona con `hornear.py … revisar`
   (m² «a plena densidad») y partir las pesadas hasta que ninguna pase de unos 100 m². Pueden ser más de 60 trabajos (hasta 256): los que sobran entran en las máquinas que se van
   liberando. Alcanza con 100 px/m de origen (`PPM_K` 1.0) para sacar 50 en el juego.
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

El lanzador de la APK baja sólo lo imprescindible (código, personajes, sonidos, equipo). MERIDIANO es el paquete `mapa_nightfall`, con `required: false`, y trae las 18 arenas:
el menú lo baja solo (`systems/core/paquetes.gd`) por partes de 16 MB que se retoman si se corta. Viaja comprimido (`.pckz`, `tools/comprimir_pck.py`; en el manifiesto, `abierto` = tamaño
y SHA-256 del paquete ya abierto) y en el teléfono queda como un `.pck` común. Prueba local: `tools/test_mapas.sh nightfall`.
El avión es el paquete `mapa_avion`, aparte: se baja desde su tarjeta.

## 6. Medido y no medido

En el contenedor (no en el teléfono): ver `docs/CHANGELOG.md` 0.94 y «Partidas rápidas más fluidas» (0.99.9). **Ningún mapa nuevo se probó todavía en el Z2356.**
