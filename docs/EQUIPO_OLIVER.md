# OLIVER: un solo operador, vestido por piezas

Pedido del dueño (26/12/2026): traer el sistema de equipo de Operación Nexus (NIGHTFALL LAB), con un solo personaje para el jugador y los rivales. Nunca se lo ve sin chaleco, cinturón y bolsa.

## Qué se lleva
| Lugar | Piezas |
| --- | --- |
| Siempre puesto (de entrada, gratis) | Chaleco, cinturón y bolsa reglamentarios |
| Chaleco | Reglamentario 6 espacios · Sombra 8 · Asalto 10 · Muralla 12 · OBSIDIANA (negro) |
| Cuello (se abrocha al chaleco) | Collarín · Gola · Gola Muralla · OBSIDIANA (negro) |
| Careta (se engancha a los rieles del casco) | Perfil · Yunque · Cúpula · OBSIDIANA (negro) |
| Cinturón | Reglamentario 4 · Liviano 5 · Asalto 6 (el único que aguanta las bolsas grandes) |
| Bolsa de cargadores usados | Gota 4 · Red 5 · Buche 6 · Faena 8 · Rastro 10 |
| Cubre ingle | Básico · Porte 1 · Morral 4 · Alas · Faldón |
| Cabeza, cara, ojos, oídos | 6 cascos (uno negro), 3 sombreros, 3 balaclavas, 5 lentes, 2 auriculares, visión nocturna (cascos con riel). Lentes: comunes y ahumados contra aturdidora y linterna, amarillos para lo oscuro, ámbar para despegar a la gente, azules para ver la sangre |
| Mochila | Mini 16 · Sanitaria 20 · Asalto 30 · Travesía 36 · Recta · Portafusil · Carguera · OBSIDIANA (negra) |
| Guilli | Capa, Escombro, Monte, Hojarasca, Médano, Ventisca |

Cada pieza lleva su color: id `eq_<pieza>@<desgaste>@<color>`. Todo pesa. Las cifras están en `data/gear.json`.

## Archivos del juego
* `systems/actor/ropa.gd`: junta el cuerpo y las piezas en una malla por combinación. Una pieza no dibuja lo que otra le tapa.
* `systems/actor/equipo.gd`: qué se puede poner con qué, colores, cargadores en los bolsillos, fotos para las pantallas, guilli y ventaja para esconderse.
* `systems/ai/equipado.gd`: con qué aparece cada rival.
* `systems/actor/gesto.gd` y `curar.gd`: las curas. La jeringa va al muslo; el torniquete y todo lo del brazo, con las dos manos y el fusil a la espalda; la venda queda puesta.
* `assets/equipo/oliver/`: cuerpo, piezas y texturas. `data/oliver.json`: bolsillos, pistolera, bocas y huecos.

## Cargadores
Los bolsillos llevan el cargador del fusil que se usa, uno por cada uno que queda. La recarga lo saca de ahí y deja el usado en la bolsa.

## Partidas rápidas
La mochila y la visión nocturna se pueden llevar, pero sólo pesan: no funcionan.

## Cómo se rehace (`tools/oliver/`)
1. `python3 tools/oliver/laminas.py <recursos de nightfall_lab> <telas de Nexus>`: láminas de dibujo y relieve, y colores.
2. `godot --headless --path . -s tools/oliver/traer.gd -- <recursos>`: cuerpo y piezas.
3. `tools/oliver/mochilas.py` (Blender, alta y `MODO=juego`) → `atlas.py` de Nexus → horneado en Cinema3DSHR (`hornear_mochilas.yml`, Release `mochilas-ev-v2`) → `mochilas_a_juego.py` → `mochilas.gd`. Las imágenes quedan en `tools/oliver/mochilas/` y las junta el paso 1.
4. `godot --path . tools/oliver/cargadores.tscn`: los cargadores de las armas propias.
5. `godot --headless --path . -s tools/oliver/gestos.gd -- <recursos>`: animaciones de las curas.
6. `godot --headless --path . -s tools/oliver/guilli.gd` y después `tools/oliver/guilli_foto.tscn`: tiras y sus fotos.

El nodo del esqueleto de `oliver.scn` tiene que quedar sin giro: si no, los brazos salen para atrás (lo controla `tests/g_apuntado`).
