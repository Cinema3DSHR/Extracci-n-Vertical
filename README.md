# EXTRACCIÓN VERTICAL

Shooter táctico de extracción en 1.ª y 3.ª persona para Android: **un solo mapa, MERIDIANO** (centro comercial abajo, torre de 30 niveles arriba y una estación de tren en el subsuelo): la extracción contra rivales que juegan como personas, y 18 partidas rápidas en pedazos cerrados del mismo edificio, todo prerenderizado en Blender. Motor **Godot 4.7.2**
(GL Compatibility, para teléfonos de gama baja), física **Jolt**.

> **Chat nuevo: empezá por `docs/GUIA_PARA_OTRO_CHAT.md`.** La historia completa está en `docs/CHANGELOG.md`; lo que describía este archivo antes de
> la 0.94 (torre de costado, rayos X, anatomía, C90, Hacienda) se borró del juego y queda en el historial de Git.

## Estado (0.99.34)
**Tres maneras de jugar y un servidor propio:** registrarse, invitado o sin conexión; plata, compras, equipo, rivales, botín, eventos y ranking mundial los controla el servidor (`docs/SERVIDOR.md`).
**Los rivales de extracción son siempre los mismos y viven su propia incursión:** entre 60 y 180 fijos con nivel, bajas e historial, que saquean, se arman, se cruzan y pelean entre ellos aunque nadie los vea (`docs/DIRECTOR.md`).
**Los rivales de extracción recuerdan:** cada uno guarda lo que vio, oyó y le pegaron, con una duda que crece sola; del que no ven ya no saben nada, y a un tiro reaccionan siempre (`docs/IA_FASE1_MEMORIA.md`).
**Cada cargador es una pieza de verdad:** se compra por tamaño, se llena con la bala que quieras, se vacía sin perderse y se le saca o se le pone al fusil, en el menú y en la torre (`docs/NIGHTFALL.md` §5).
**Rieles en las 54 armas largas:** se elige el riel, qué poner y a qué distancia, con reglas de verdad, y una segunda mira que se usa inclinando el fusil o cambiando de hombro (`docs/NIGHTFALL.md` §8).

### Antes (0.99.23)
**La protección frena balas de verdad:** casco, careta, cuello, chaleco y cubre ingle, según calibre, punta y distancia; lo que frenan duele pero no hiere, y la bala se desvía (`docs/NIGHTFALL.md` §6). Los rivales se equipan mejor a medida que exploran.

### Antes (0.99.22)
**Toda la torre se dibuja con caras planas y la foto del render** (`docs/MERIDIANO_LIVIANO.md`), sin tirones cuando aparecen rivales (`docs/RENDIMIENTO.md`), heridas que se abren en la ropa y manchan de a poco, sin desmembramiento, y un APK que se
instala desde Android 6, también en teléfonos de 32 bits (`docs/CLIENTE_LIVIANO.md`).

### Antes (0.99.19)
Armas, láser y accesorios rehechos con menos triángulos sin cambiar cómo se ven (`tools/armas/README.md`), paquete de descarga propio para las armas y HUD que se redibuja sólo cuando cambia algo.

### Antes (0.99.18)
Menús con estilo nuevo, tu operador en la portada, Armería con el arma sola (tocás una parte y salen sus mejoras) y POR LA MIRA para verla apuntando sin ir a jugar. Detalle: `docs/CHANGELOG.md`.

Puntos de habilidad que se ganan al subir de nivel. AJUSTES › IMAGEN › MEDIR usa siempre los mismos rivales y dice qué es lo que frena en el teléfono (`systems/core/medir.gd`).

### Antes (0.99.15)
Encargos con cinco personas, refugio que se mejora con el botín, entrada con equipo prestado e informe de muerte; la venda corta el sangrado y no sube la vida. Detalle: `docs/CHANGELOG.md` y `docs/NIGHTFALL.md` §7 y §13.

### Antes (0.99.14)

| Parte | Cómo está | Dónde |
|---|---|---|
| **MERIDIANO** | el mapa: 103 sectores en 30 niveles y azotea, amueblados cuarto por cuarto; seis maneras de salir (helicóptero, tren, autos con llave…), botín, tarjetas, cajas fuertes, sucesos | `docs/MERIDIANO.md`, `docs/NIGHTFALL.md` (cómo se juega la extracción), `systems/torre/`, `systems/modes/incursion.gd` |
| Inventario y equipo | casillas, alijo, tienda, 33 piezas de armas, protección por lado del cuerpo, curación, 16 telas | `docs/NIGHTFALL.md` §5–8 |
| Partidas rápidas | 18 arenas dentro de MERIDIANO (galería, estación, EXPRESO 47, cocheras, banco, súper, cine, terraza…), sin descarga aparte. Los siete mapas anteriores salieron del menú (sus archivos siguen en el repositorio) | `docs/MAPAS_Y_MODOS.md`, `systems/torre/arena_map.gd` |
| Modos | duelo, conquista, vagones, colina, bomba, maletín, caza, todos contra todos y práctica; equipo propio que no se pierde, una bolsa de jeringas y granadas aparte y medallas por baja | `data/modos.json`, `systems/modes/partida.gd`, `dotacion.gd`, `medallas.gd` |
| Bots | red de caminos por mapa, vista y oído, ráfagas, cobertura; los lejanos se simulan casi gratis. En la torre: escuadras de 1 a 4, cuenta del riesgo, equipo de la tienda por nivel | `systems/ai/`, `docs/NIGHTFALL.md` §3 |
| Qué se dibuja | la torre, sólo lo que se alcanza por las puertas; los mapas rápidos, sólo lo que se puede ver desde cada lugar | `systems/torre/torre_visibles.gd`, `systems/map/ver_celdas.gd` |
| 1.ª persona | brazos y manos propios, agarre con colisión en las 71 armas, miras, recargas | `docs/PRIMERA_PERSONA.md`, `systems/actor/brazos_1p.gd` |
| Operador (3.ª persona) | cámara táctica al hombro, pistolas a dos manos con agarre resuelto por operador y arma, inclinarse y cambiar de lado en espejo, tenderse, recargas por arma | `docs/ANIMACIONES_OPERADOR.md` |
| Tiro | láser que se compra (o una marca chica), munición que hace lo que dice (`docs/NIGHTFALL.md` §8), humo en remolino en vez de fuego, retroceso y dispersión que se aprenden, supresión, peso por arma, heridas por zona | `systems/actor/c90_actor.gd`, `systems/map/c90_shots.gd` |
| Muerte | animación según el tiro y después cuerpo flojo | `systems/actor/c90_trapo.gd` |
| Progreso del operador (0.99.17) | árbol de 16 habilidades × 10 pasos con puntos que se ganan al subir de nivel (0.99.18), 8 especialidades que suben con su uso, promedio por modo; los rivales tienen lo mismo y su nivel sale de tu promedio (`habilidades.gd`, `especialidades.gd`, `datos.gd`) |
| Menú | portada con la torre y tu operador equipado (0.99.16), dos puertas: PARTIDAS RÁPIDAS (modo → mapa → reglas → jugar, AL AZAR y MI EQUIPO) y EXTRACCIÓN (contrato y PREPARAR EQUIPO); Armería, Tienda, Ranking, Cuenta, Ajustes | `systems/ui/` |
| Actualizaciones | APK liviana + paquetes; los mapas grandes se bajan desde el menú | `docs/CLIENTE_LIVIANO.md`, `systems/core/paquetes.gd` |

## Probar

* `tools/run_tests.sh` (23 pruebas) · `tools/test_cliente_liviano.sh` (actualización y modo seguro) · `tools/test_mapas.sh <id>` (bajar un mapa).
* Una partida sola: `godot --headless --path . --fixed-fps 30 tests/partida_prueba.tscn -- <mapa|lab> <modo> <segundos> - <por equipo>`.
* Una incursión entera: `godot --headless --path . --fixed-fps 30 tests/incursion.tscn -- <plantas> <segundos> <quieto|juega> <semilla>`.
* Recorrido completo del menú: `godot --headless --path . --fixed-fps 60 tests/flujo.tscn` · fotos del menú: `tests/menu_shots.tscn`, del HUD:
  `tests/hud_shots.tscn`, de un mapa: `tests/mapa_shots.tscn` (con `xvfb-run` y `--rendering-driver opengl3`).
* **APK:** la publica GitHub Actions al subir a `main` (Releases del repositorio).

## Créditos y licencias

Animaciones: **Mixamo** (Adobe). Armas, munición y parte de los sonidos: **Operación Nexus / BLACK VEIL** (mismo autor). Texturas, cielos y algunos
objetos de los mapas: **Poly Haven** (CC0). Letra: **Barlow** (SIL OFL 1.1). Íconos: propios. Efectos de sonido nuevos: **ElevenLabs**
(`docs/audio/elevenlabs_ledger.jsonl`). Decorado antiguo: Sweet Home 3D (`assets/props/CREDITOS_SH3D.txt`). Detalle: `docs/RECURSOS.md`.
