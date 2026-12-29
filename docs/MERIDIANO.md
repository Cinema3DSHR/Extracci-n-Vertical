# MERIDIANO: el único mapa del juego

Pedido del dueño: `docs/PEDIDO_COMPLEJO.md`. Lámina: `docs/meridiano/plano_general.webp`. El plano es **datos**: `tools/mundo/plano.py` escribe `data/mundo.json`
(qué sector va en cada lugar, por qué puertas se comunican, salidas y partidas rápidas) y de ahí leen el juego, la lámina y los generadores. Si cambia el plano, se cambia ahí.

## La idea
Un edificio que creció hasta volverse una ciudad: abajo, ancho, el centro comercial MERIDIANO; en el medio, la torre; debajo de todo, la estación del subte donde quedó
varado el Expreso 47. Se hizo **de cero** y reutiliza los interiores, muebles, autos y materiales que ya sirven. Los mapas viejos salen del menú recién cuando esté terminado y validado.

| Nivel | Qué hay |
|---|---|
| −3 (dos alturas) | Estación y Expreso 47, con otro tren que pasa |
| −1 | Estacionamiento (2), cámaras frías, muelles, sala de máquinas, archivo, centro de datos, seguridad y armería |
| 0 | Galería central de doble altura (2), supermercado, banco, pileta, bowling, centro médico, club |
| 1 | Balcones de la galería, cine, gimnasio, laboratorios, electrónica, oficinas |
| 2 a 4 | Terraza jardín; departamentos, hotel, obra, dirección y presidencia |
| 5 | Azotea y helipuerto |

## Reglas de construcción
1. **Un sector = un módulo** de 30 × 26 m (24 × 26 los de la torre) que se genera, valida, fotografía y hornea solo. Si algo sale mal se rehace ese módulo y nada más.
2. **Las puertas entre sectores salen de `PASOS`** (`plano.huecos(id)`): los dos lados siempre coinciden. Lo mismo las escaleras que cruzan de piso (`CAJAS`).
3. **Pared propia:** cada módulo nuevo deja medio metro contra su borde; entre dos sectores queda una pared gruesa que tapa la vista y el ruido.
4. **Todo cerrado:** nunca más de unos 30 m de vista libre. En memoria, el sector donde estás y los de al lado; se dibuja sólo lo que se ve por las puertas.
5. Prerenderizado a 50 px por metro, caras planas, sin luces ni efectos del motor. Cada ambiente tiene su luz prendida y apagada.
6. Validador en 0 fallas y fotos sin hornear revisadas **antes** de gastar el horno.

## Entrar, buscar y salir
**Contratos** (`systems/torre/plan.gd`, `MERIDIANO`): siempre el edificio entero (30 niveles, tres de ellos bajo tierra, y azotea). Cambian los rivales (9 a 18), el tiempo (22 a 34 min) y lo que vale el botín (×1,0 a ×2,5).

**Seis salidas** (`systems/torre/salida.gd`, `systems/modes/salidas.gd`). El botón de la puerta, arriba a la derecha, dice cómo está cada una y lleva hasta la que elijas.
| Salida | Dónde | Qué pide |
|---|---|---|
| Helicóptero | Azotea (se dibuja entera, sin recorte por ambientes) | Llamarlo por radio y aguantar |
| Tren | Estación | Darle paso en la sala de señales; llega a los 24 s y para 25 |
| Auto | Cocheras | La llave de ese auto: hay de 1 a 3 por partida |
| Portón | Muelles | Que haya corriente; tarda 10 s, se oye lejos y queda abierto 60 |
| Persiana | Galería este | Abre sólo un rato por partida |
| Tirolesa | Terraza | Mochila a menos del 80 %; te ve toda la terraza |

Los rivales usan las mismas, según lo que les queda a mano y su manera de ser. **Llave general** en la sala de máquinas: corta la luz del edificio 150 s (y con ella el portón).

**Puntos de interés** (`data/torre.json`, `tests/puntos.tscn`): 82 cajas fuertes, 23 cajeros (forzarlos tarda 5,5 s y se oye a 24 m), 16 vitrinas de joyas (romperlas se oye a 22 m), 100 cajas registradoras, 66 obras de arte, 26 cajas de armas,
la bóveda del banco y el búnker de la armería. Cada una de esas dos se abre con su tarjeta, escondida en otro piso.

## Partidas rápidas: las arenas
Una arena es **un pedazo de MERIDIANO con las salidas cerradas**: mismos módulos e imágenes, nada nuevo para bajar. `tools/mundo/arenas.py` dice qué sectores usa cada una y calcula bases que no se ven entre sí (con dos caminos o más), zonas, bombas y centro;
escribe `assets/mapas/nightfall/mer_<id>/{mapa,juego,nav}.json`. En el juego: `systems/torre/arena_map.gd` monta sólo esos sectores, con todas las luces y las puertas de adentro abiertas; `systems/map/cual.gd` elige el cargador.
| Arena | Sectores | Hasta |
|---|---|---|
| LA GALERÍA · LA ESTACIÓN · LA TERRAZA | galería oeste y este · subte · terraza | 6 VS 6 |
| EXPRESO 47 (conquista de VAGONES) | subte: bases en las dos puntas y cinco puestos en fila, con el tren parado en el medio (`FIJAS` en `arenas.py`) | 6 VS 6 |
| LAS COCHERAS | estacionamiento oeste y este | 5 VS 5 |
| LOS MUELLES · PISO 14 | muelles · núcleo y dos alas de oficinas | 4 VS 4 |
| EL SÚPER · EL DEPÓSITO · EL BANCO · EL LABORATORIO · ELECTRÓNICA · EL CINE · LA BOLERA · LA PILETA · EL GIMNASIO · SALA TÉCNICA · LA ARMERÍA | uno cada una | 3 VS 3 |

Qué modo se juega en cada una lo decide lo medido: `docs/MAPAS_Y_MODOS.md` y `data/fichas.json`. Para sumar una: agregarla en `ARENAS`, correr el generador, medir y `tools/mapas/catalogo_menu.py`.

## Cómo está hecho en el juego
- `systems/torre/mundo_map.gd` lee `data/mundo.json` y arma los 103 sectores sobre el cargador de la torre (`torre_map.gd`). Un módulo que falta queda tapado con persianas (`_ver_tapones`), así nunca hay un hueco.
- En memoria, el sector donde estás y los que se ven por las puertas; se dibuja sólo lo que se ve (`torre_visibles.gd`).
- **Pisos que aparecen y se van** (el coche del tren): `tablados` en `torre_map.gd`; el que está arriba se apoya en ellos.

## Estado de los sectores
Generados y con el validador en 0 fallas: todos. Horneado: estación (n=24), cocheras (n=26), galerías (n=27 y n=29), autos (n=28), plantas bajas de la torre (n=29); los trece sectores anchos y el tren que pasa, en las tandas n=30 y n=31; foto de presentación, n=32.
Pruebas: `tests/mundo.tscn`, `tests/salidas.tscn`, `tests/puntos.tscn`, `tests/mundo_shots.tscn` (fotos dentro del juego). **Nada de esto se midió todavía en el Z2356.**

**Falta:** versiones propias de algunos pisos de la torre (hoy repiten la mejor versión de su tipo). Restaurante y penthouse ya tienen módulo propio.
