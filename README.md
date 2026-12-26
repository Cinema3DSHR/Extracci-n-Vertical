# EXTRACCIÓN VERTICAL

Shooter táctico de extracción en 1.ª y 3.ª persona para Android: la torre NIGHTFALL (4 a 30 plantas, contra rivales que juegan como personas) y siete mapas más con quince modos contra bots, todo prerenderizado en Blender. Motor **Godot 4.7.2**
(GL Compatibility, para teléfonos de gama baja), física **Jolt**.

> **Chat nuevo: empezá por `docs/GUIA_PARA_OTRO_CHAT.md`.** La historia completa está en `docs/CHANGELOG.md`; lo que describía este archivo antes de
> la 0.94 (torre de costado, rayos X, anatomía, C90, Hacienda) se borró del juego y queda en el historial de Git.

## Estado (0.99.9)

| Parte | Cómo está | Dónde |
|---|---|---|
| **NIGHTFALL** | la torre de extracción, amueblada cuarto por cuarto: contratos por nivel, botín, tarjetas, sucesos, helicóptero | `docs/NIGHTFALL.md`, `systems/torre/`, `systems/modes/incursion.gd` |
| Inventario y equipo | casillas, alijo, tienda, 33 piezas de armas, protección por lado del cuerpo, curación, 16 telas | `docs/NIGHTFALL.md` §5–8 |
| Mapas | LA REPRESA, PLATAFORMA TIFÓN, EXPRESO 47 (tren de 5 a 11 vagones), EL AUSTRAL (barco), HOSPITAL SAN TELMO, LAB-02 y PATIO 9 (chico) | `docs/MAPAS_Y_MODOS.md`, `docs/LABORATORIO.md` |
| Modos | duelo, conquista, vagones, colina, bomba, maletín, caza, todos contra todos y práctica; equipo propio que no se pierde, una bolsa de jeringas y granadas aparte y medallas por baja | `data/modos.json`, `systems/modes/partida.gd`, `dotacion.gd`, `medallas.gd` |
| Bots | red de caminos por mapa, vista y oído, ráfagas, cobertura; los lejanos se simulan casi gratis. En la torre: escuadras de 1 a 4, cuenta del riesgo, equipo de la tienda por nivel | `systems/ai/`, `docs/NIGHTFALL.md` §3 |
| Qué se dibuja | la torre, sólo lo que se alcanza por las puertas; los mapas rápidos, sólo lo que se puede ver desde cada lugar | `systems/torre/torre_visibles.gd`, `systems/map/ver_celdas.gd` |
| 1.ª persona | brazos y manos propios, agarre con colisión en las 71 armas, miras, recargas | `docs/PRIMERA_PERSONA.md`, `systems/actor/brazos_1p.gd` |
| Operador (3.ª persona) | cámara táctica al hombro, pistolas a dos manos con agarre resuelto por operador y arma, inclinarse y cambiar de lado en espejo, tenderse, recargas por arma | `docs/ANIMACIONES_OPERADOR.md` |
| Tiro | láser que se compra (o una marca chica), munición que hace lo que dice (`docs/NIGHTFALL.md` §8), humo en remolino en vez de fuego, retroceso y dispersión que se aprenden, supresión, peso por arma, heridas por zona | `systems/actor/c90_actor.gd`, `systems/map/c90_shots.gd` |
| Muerte | animación según el tiro y después cuerpo flojo | `systems/actor/c90_trapo.gd` |
| Menú | portada con dos puertas: PARTIDAS RÁPIDAS (modo → mapa → reglas → jugar, AL AZAR y MI EQUIPO) y EXTRACCIÓN (contrato y PREPARAR EQUIPO); Armería, Tienda, Ranking, Cuenta, Ajustes | `systems/ui/` |
| Actualizaciones | APK liviana + paquetes; los mapas grandes se bajan desde el menú | `docs/CLIENTE_LIVIANO.md`, `systems/core/paquetes.gd` |

## Probar

* `tools/run_tests.sh` (29 pruebas) · `tools/test_cliente_liviano.sh` (actualización y modo seguro) · `tools/test_mapas.sh <id>` (bajar un mapa).
* Una partida sola: `godot --headless --path . --fixed-fps 30 tests/partida_prueba.tscn -- <mapa|lab> <modo> <segundos> - <por equipo>`.
* Una incursión entera: `godot --headless --path . --fixed-fps 30 tests/incursion.tscn -- <plantas> <segundos> <quieto|juega> <semilla>`.
* Recorrido completo del menú: `godot --headless --path . --fixed-fps 60 tests/flujo.tscn` · fotos del menú: `tests/menu_shots.tscn`, del HUD:
  `tests/hud_shots.tscn`, de un mapa: `tests/mapa_shots.tscn` (con `xvfb-run` y `--rendering-driver opengl3`).
* **APK:** la publica GitHub Actions al subir a `main` (Releases del repositorio).

## Créditos y licencias

Animaciones: **Mixamo** (Adobe). Armas, munición y parte de los sonidos: **Operación Nexus / BLACK VEIL** (mismo autor). Texturas, cielos y algunos
objetos de los mapas: **Poly Haven** (CC0). Letra: **Barlow** (SIL OFL 1.1). Íconos: propios. Efectos de sonido nuevos: **ElevenLabs**
(`docs/audio/elevenlabs_ledger.jsonl`). Decorado antiguo: Sweet Home 3D (`assets/props/CREDITOS_SH3D.txt`). Detalle: `docs/RECURSOS.md`.
