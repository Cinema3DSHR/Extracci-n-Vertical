# Extracción Vertical — instrucciones para Claude Code

**Desde el 22/12/2026 el ÚNICO mapa es el laboratorio LAB-02 (prerenderizado, 3.ª persona): es el punto de partida del juego.** C90 y la Hacienda se borraron (estado y tamaños: `docs/AUDITORIA_LIMPIEZA.md`). El prefijo `c90_` de los scripts del motor (`c90_game`, `c90_actor`, `c90_map`…) es histórico: es el motor del laboratorio, no un mapa.
**Desde el 22/12/2026: sólo 3.ª persona (cámara táctica), sin cámara lenta al abatir y sin anatomía ni rayos X** (`docs/CHANGELOG.md` 0.91). **Desde el 23/12/2026 la muerte es física de trapo (`systems/actor/c90_trapo.gd`), sin clips de muerte** (0.93).

Shooter táctico de extracción 2.5D para Android: Godot 4.7.2, GDScript, GL Compatibility, Jolt a 60 Hz.

0. **Chat nuevo: empezar por `docs/GUIA_PARA_OTRO_CHAT.md`** (estado, método, reglas, pendientes). Hablar con el dueño en español rioplatense.
1. Leer `README.md` (estado) y `docs/ARQUITECTURA.md` (sistemas, dependencias, números fijos) antes de tocar código.
2. Cambio mínimo en el sistema que corresponde; datos de balance en `data/*.json` o en las constantes de cada clase.
3. Correr `tools/run_tests.sh` (debe terminar con 0 fallas y sin `SCRIPT ERROR`). Para revisar la imagen:
   `xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 tests/lab_juego.tscn -- <carpeta>` (o `tests/laser_shots.tscn`, `tests/cuerpo_shots.tscn`; la muerte: `godot --fixed-fps 60 … tests/muerte_shots.tscn`).
4. Actualizar la documentación del sistema tocado y `docs/CHANGELOG.md`.

Reglas: no inventar resultados de pruebas; plano de juego z = 0 (X horizontal, Y arriba); el apuntado (`Actor.aim_dir`)
nunca lo cambia el movimiento; no destruir estructura (losas, paredes); efectos siempre desde los grupos fijos de `Fx`.
Recursos: no modificar `mixamo-respaldo` ni Operación Nexus; anotar procedencia en `docs/RECURSOS.md`. ElevenLabs:
`tools/sfx/elevenlabs_sfx.py` anota cada gasto en `docs/audio/elevenlabs_ledger.jsonl`; nunca escribir claves en el repo.

## Regla permanente del dueño (13/12/2026): mapas PRERENDERIZADOS
Un mapa prerenderizado (p. ej. el laboratorio LAB-02) **nunca** usa efectos de Godot: ni luces, ni sombras, ni sombreado de 4 tonos, ni niebla, brillo ni
shaders PBR. La imagen ya trae toda la luz. Sólo hay imagen por cuadrantes (cargada alrededor del personaje), colisiones, velos de oclusión y lo vivo
(actores, cajas, puertas, ascensor) con materiales simples. Los efectos del motor sólo existen en los mapas lineales. Si un mapa prerenderizado
necesita algo del motor para verse bien, se corrige en el render de Blender, no sumando luces en Godot. No hace falta que el dueño lo repita.

## Regla permanente del dueño (14/12/2026): mapas para combate por EQUIPOS
Todo mapa nuevo tiene que servir para muerte por equipos y CQB: **nada tapa una puerta o un paso salvo que sea a propósito**
(coberturas marcadas `"a_proposito": true`); **todo a escala real del operador** (cápsula 0,28 × 1,74 m; puertas ≥ 1,0 m × 2,05 m);
**cupo**: ambientes grandes ≥ 6 operadores, medianos 3–4, chicos 2; se llega caminando a todos los ambientes desde las dos bases
y no quedan rincones encerrados por muebles. Se verifica con el validador del mapa (p. ej. `python3 tools/laboratorio/validar.py`, debe dar 0 fallas)
antes de sacar fotos o hornear. No hace falta que el dueño lo repita.
