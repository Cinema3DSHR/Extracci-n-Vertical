# Guía para un chat nuevo (estado al 30/12/2026, versión 0.99.34)

Leer en este orden: **esta guía** → `README.md` → `docs/MERIDIANO.md` (el mapa único) → `docs/NIGHTFALL.md` (cómo se juega la extracción) → `docs/MAPAS_Y_MODOS.md` → `docs/ARQUITECTURA.md` → `docs/CHANGELOG.md` (lo último). Hablar con el
dueño en **español rioplatense**. Lo anterior a la 0.90 (torre de costado, francotirador, rayos X, anatomía, C90, Hacienda) se borró: si un documento
viejo lo nombra, es historia. La versión larga de esta guía está en el historial de Git (commit `af89e04`).

## 1. Qué es el juego hoy
Shooter táctico en 1.ª y 3.ª persona para Android (Godot 4.7.2, GDScript, GL Compatibility, Jolt). Un solo mapa prerenderizado en Blender, MERIDIANO (extracción y 18 partidas rápidas adentro), y quince modos más contra
bots, 1.ª persona y cámara al hombro (se apunta con el láser que se compra o con una marca chica), sin cámara lenta ni anatomía. Teléfono del dueño: ZTE Blade V60 (Z2356, Mali-G57).

* **Motor de la partida:** `systems/core/c90_game.gd` (el prefijo `c90_` es histórico) + `systems/modes/partida.gd` (modos) + `systems/ai/bot_tactico.gd`.
* **Vistas:** `systems/camera/c90_camera.gd` (las dos) y `systems/actor/brazos_1p.gd` (brazos de la 1.ª).
* **Mapas:** `systems/map/laboratorio_map.gd` (LAB-02) y `systems/map/mapa_horneado.gd` (los seis nuevos, `assets/mapas/<id>/`).
* **NIGHTFALL (la torre, modo principal):** `systems/torre/` (edificio), `systems/modes/incursion.gd`, `sucesos.gd` y `dia.gd`, `systems/ai/bot_humano.gd` y `rivales.gd`, `systems/inventory/rejilla.gd`, `systems/actor/{equipo,proteccion,curar,piezas}.gd`, `data/{torre,piezas,montajes,camuflajes,gear}.json`. Todo en `docs/NIGHTFALL.md`.
* **Munición y humo:** `systems/actor/piezas.gd` (cifras del arma según bala y piezas; `bala_dice` = lo que muestra la tienda), `systems/map/c90_shots.gd` (qué hace cada bala al pegar), `systems/fx/humo.gd` (estela, bocanada y niebla roja en los cuerpos), `systems/fx/granadas.gd` (humo, aturdidora e incendiaria). Prueba: `tests/municion.tscn` (`--fixed-fps 60`).
* **MERIDIANO (0.99.10):** centro comercial, torre de 30 niveles y estación EXPRESO 47 en un solo edificio. El plano es un dato (`tools/mundo/plano.py` → `data/mundo.json`); lo arma `systems/torre/mundo_map.gd`; las salidas son `systems/modes/salidas.gd` + `systems/torre/{salida,auto_escape}.gd`. Las partidas rápidas salen de cerrar sectores: `tools/mundo/arenas.py` → `systems/torre/arena_map.gd` (ids `mer_<x>`). Pruebas: `tests/mundo`, `tests/puntos -- <semilla>`, `tests/salidas -- <salida>`, `tests/autos`, `tests/apariciones -- mer_<x>`. Lámina del edificio cortado: `tests/corte.tscn` + `tools/mundo/corte.py`.
* **Una sola preparación (0.99.35):** `stash_screen.gd` (PREPARAR EQUIPO) sirve para la extracción y, con `rapida = true`, para las partidas rápidas: mismas armas, protección y cargadores (`Profile.equipped/worn/contents`); sólo cambia el botón final. Las reglas de las rápidas están en `systems/modes/dotacion.gd` (el equipo no se pierde; la estándar gratis; las balas especiales SE GASTAN al tirarlas, primero las de la mochila, y al terminarse sigue solo con la estándar); jeringas y granadas de rápidas, en la bolsa `Profile.selected.rap` (`bolsa_ui.gd`). No volver a separar las pantallas. Pruebas: `tests/rapidas`, `tests/preparar`, `tests/flujo`.
* **Cómo está dibujada la torre (0.99.20):** caras planas con la foto del render, un solo mapa para todo: `docs/MERIDIANO_LIVIANO.md` (`tools/mapas/liviano.py` y `liviano_control.py`).
* **Nada se fabrica ni se lee en plena partida (0.99.20):** un modelo, material o sombreador nuevo se carga y se dibuja una vez en `ui/cargando.gd`; si no, tirón. Se mira con `tests/tirones.tscn` (sola). `docs/RENDIMIENTO.md`.
* **Qué se dibuja de la torre (0.99.9):** `systems/torre/torre_visibles.gd` (cuartos que se alcanzan por los vanos) + `torre_map._recortar`; `por_puertas = false` lo apaga. `systems/core/medir.gd` compara en el teléfono. Pruebas: `tests/visibles_torre.tscn -- <piso> <vistas> <semilla>` y `tests/visibles_gente.tscn`; en las escaleras, `tests/escaleras_vista.tscn -- mer_galeria`.
* **Evolución de la IA (0.99.32):** va por fases y cada una la aprueba el dueño. Hechas la 0 (medir y diagnosticar: `docs/IA_DIAGNOSTICO_FASE0.md`) y la 1 (memoria de cada rival: `docs/IA_FASE1_MEMORIA.md`). Pruebas: `tests/memoria_ia.tscn -- <semilla>`, `tests/ia_limites.tscn`, `tests/medir_ia.tscn` y `tools/ia/comparar.py`.
* **Director de la extracción (0.99.33):** `systems/modes/director.gd` (actividades, cruces, peleas lejanas, agenda) y `systems/ai/padron.gd` (los rivales fijos). Todo, con cómo apagarlo y volver atrás: `docs/DIRECTOR.md`. Pruebas: `tests/director.tscn` (aceptación),
  `tests/duelo.tscn` (con cuerpos contra cuentas), `tests/director_mide.tscn` (una incursión entera) y `tests/director_costo.tscn` (cuánto cuesta cada uno). **No cambiar las cuentas de `_da_en` sin volver a correr los duelos.**
* **Servidor (0.99.34):** `docs/SERVIDOR.md`: cuentas, libro de plata y equipo, incursiones, rivales de todos, ranking y eventos. Del lado del juego, `systems/net/en_linea.gd`. **Todo lo que se compra, se vende o aparece sale de `data/*.json`: después de tocar un precio o agregar algo,
  `tests/catalogo.tscn -- escribir` y `tools/online/servidor.py catalogo` ANTES de publicar**, o el servidor le rechaza la compra a la gente. Si se cambia cómo se gana plata o equipo, correr `tests/libro.tscn` contra la base local. Las órdenes del dueño (acreditar, precio, evento) son de `servidor.py`.
* **Falta, y sólo con orden del dueño:** la fase 2 (pizarrón de escuadra): `docs/DIRECTOR.md` §7.
* **Tráiler (0.99.30):** `tests/trailer.tscn` graba a la IA jugando y `tools/trailer/` lo monta (README ahí). Los videos no van al repositorio.
* **Qué se dibuja en los mapas rápidos (0.99.9):** `systems/map/ver_celdas.gd` consulta `h/ve*.bin` (`tools/mapas/ver_rapidas.py`). Si se mueve o agrega una pieza hay que rehacerlo: orden completo en `docs/MAPAS_Y_MODOS.md`. Pruebas: `tests/visibles_rapidas.tscn` y `tests/apariciones.tscn`.
* **Rivales de la torre (0.99.9):** `systems/ai/bot_humano.gd` (qué hace) + `escuadra.gd` (en grupo) + `riesgo.gd` (si le conviene) + `equipado.gd` (qué trae). Pruebas: `tests/escuadras.tscn -- <semilla>` y `tests/grados.tscn`.
* **Encargos, refugio, prestado e informe de muerte (0.99.15):** `systems/modes/{encargos,refugio,prestado,informe}.gd` y `docs/NIGHTFALL.md` §13; se prueban con `tests/encargos.tscn`. La venda no sube la vida.
* **Costo de cada rival (0.99.14):** `segun_distancia.gd` elige la versión del cuerpo, el contorno del arma y cada cuánto se calcula la pose; se mide con `tests/costo_gente`. Si se cambia una pieza de Oliver hay que correr los tres pasos de `tools/oliver/lejos.py`. No usar `generate_lods` para ropa: borra partes.
* **Al actualizarse sin reinstalar, los guiones congelados ya leyeron los datos de la APK vieja (0.99.13):** `systems/core/al_dia.gd` los relee; si un guion congelado cachea otro archivo de `data/`, sumarlo ahí. Antes de publicar, probar también con la APK anterior y los paquetes nuevos.
* **Un solo operador, Oliver, vestido por piezas (0.99.12):** `docs/EQUIPO_OLIVER.md`. Pieza nueva = `data/gear.json` + `data/items.json` (`eq_<id>`) + su malla en `assets/equipo/oliver/`; `tests/llevar` avisa si falta algo.
* **Botín, clase NEGRA, cuello y segunda mira (0.99.12):** pedido en `docs/PEDIDO_BOTIN.md`, reglas en `docs/NIGHTFALL.md` §7 y §8, prueba `tests/saqueo`. Una pieza va en `assets/equipo` **o** en `assets/piezas`, nunca en las dos: si está en ambas, se usa la de `equipo`.
* **Rieles (0.99.25):** `systems/actor/rieles.gd` (reglas y cuentas) y `docs/NIGHTFALL.md` §8. Arma larga nueva = correr `tools/piezas/montajes.py`, que mide también los rieles. Una pieza nueva pasa siempre por `tools/armas/` (menos triángulos y versiones para lejos), también si es chica.
* **Mallas de las armas y accesorios (0.99.19):** están rehechas con `tools/armas/` (cuatro pasos en su README). Cada arma lleva la meta `partes` (qué triángulos son mira de fábrica, kit, cargador o corredera, en cada versión para lejos): si se cambia una malla hay que repetir los cuatro pasos. Antes de publicar, `tests/laser_shots.tscn`. Bajan en el paquete `armas`, que se monta antes que `personajes` y le gana.
* **Texturas de las armas:** se retocan siempre desde las horneadas (Release `armas-texturas-v3` de Cinema3DSHR) con `tools/objetos/mallas_armas.gd` + `retoque_armas.py`; pasarlo dos veces sobre lo ya retocado lo arruina. Piezas: `tools/objetos/importar.py` lo hace solo.
* **Agarre de pistolas en 3.ª persona (0.99.9):** `systems/actor/agarre_op.gd` + `data/agarres_op.json`, por operador y arma. Arma corta o cuerpo nuevo = correr `tools/agarre/` (exportar_manos → preparar_manos → resolver_operador → juntar_operador). La colisión existe sólo ahí.
* **Medallas (0.99.8, sólo partidas rápidas):** `systems/modes/medallas.gd` (cuál toca) + `systems/ui/medallas_ui.gd` (fila y cuadro del final); imagen `systems/ui/medallas.webp`, hecha por `tools/medallas/medallas.py`. Prueba: `tests/medallas.tscn`.
* **Cargadores:** `systems/inventory/cargadores.gd`. Objeto `carg:<calibre>:<clase>:<tipo>`, uno por casilla. En el alijo sólo hay balas sueltas. Chaleco y cinturón = reserva del arma; mochila y caja = no recarga.
* **Piezas por arma:** `Profile.selected["pzt:<arma>"]` es la lista de piezas de esa arma (`systems/inventory/tienda.gd`: `comprar_para`, `montar`, `desmontar`, `perder`). Ninguna otra arma las usa.
* **Progreso del operador (0.99.17):** `Actor.mej` (clase `Efecto` de `systems/actor/habilidades.gd`) junta habilidades + especialidad y es lo único que lee el motor; lo tienen el jugador y los rivales. Especialidades y su experiencia:
  `especialidades.gd` (`usar`, `tic`, `gana`, `bot`). Promedios y nivel de los rivales: `systems/modes/datos.gd`. Todo se guarda en `Profile.selected`. Prueba: `tests/habilidades.tscn`. Iconos nuevos: agregar el svg y correr `tools/ui/lamina_hud.gd`.
* **Estilo y Armería (0.99.16):** esquinas cortadas y resplandor salen de `systems/ui/kit_ui.gd` (`caja`, `placa`, `recorte`, `barra`); `operador_portada.gd` (operador de la portada), `visor_arma.gd` (arma sola con sus partes, en Armería y banco), `por_la_mira.gd` (la 1.ª persona real en un polígono), `armory.gd` (tocar una parte → sus piezas → DE FÁBRICA / CON MEJORAS).
* **Menú:** `systems/ui/menu_principal.gd` (portada y extracción) y `systems/ui/elegir_partida.gd` (PARTIDAS RÁPIDAS: modo → mapa → reglas → jugar, todo desde los datos; `docs/MAPAS_Y_MODOS.md`), piezas comunes en `systems/ui/kit_ui.gd` (letra, colores, íconos), datos en `data/mapas.json`.
* **Menús de equipo (0.99.22):** se toca lo que se quiere cambiar y ahí está todo lo de eso; no volver a poner solapas ni accesos repetidos. Arma = `banco_armas.gd` (los dos modos) con `cargadores_ui.gd` adentro; prenda = lista + `colores_ui.gd`. **Todo botón que
  gaste o cobre abre `comprar_ui.gd`** (cantidad, total, confirmar). **En PREPARAR EQUIPO nada flota encima de las casillas** (0.99.24): lo elegido va al lado de la mochila y lo que frena, en el renglón del título. Pruebas: `tests/equiparse`, `tests/preparar`, `tests/flujo`; fotos: `tests/equipo_shots.tscn`. Miras: `tests/miras_shots.tscn -- <carpeta> [arma] [metros] nada,micro,…` (la primera foto sale negra).
* **Protección (0.99.23):** `systems/actor/proteccion.gd` decide todo (`CLASE`, `CALIBRE`, `PUNTA`); la tienda lee la misma cuenta. Lo que frena no hiere. **No poner escudos ni marcas en pantalla cuando algo frena: se oye y se siente** (dueño). Pieza nueva = su clase ahí +
  `gear.json` + `items.json`. Pruebas: `tests/proteccion.tscn` (con el nombre de un arma mide sólo esa) y `tests/grados.tscn`. `docs/NIGHTFALL.md` §6.
* **Paquetes:** el lanzador de la APK está congelado; los mapas grandes los baja `systems/core/paquetes.gd` desde el menú.
* **29 scripts congelados** en la APK (`python3 tools/closure.py --list`): no editarlos ni borrarlos; `--sig` tiene que seguir igual o hay que
  reinstalar. Los scripts nuevos van sin `class_name`.

## 2. Método de trabajo (obligatorio)
1. Leer los documentos de arriba **antes** de tocar código. Cambio mínimo en el sistema que corresponde; balance en `data/*.json` o constantes de cada clase.
2. **Probar de verdad:** `tools/run_tests.sh` (24 pruebas, 0 fallas y sin `SCRIPT ERROR`), `tools/test_cliente_liviano.sh`, `tests/flujo.tscn` (menú → partida → resultado), `tests/alcance.tscn` (los tiros pegan de lejos; con `--fixed-fps 60`), `tests/puertas.tscn -- 120 <semilla>` (nadie ni ninguna bala cruza una hoja cerrada; `--fixed-fps 30`), `tests/pasos.tscn` y una partida sola con `tests/partida_prueba.tscn`. Para mirar: `tests/menu_shots.tscn`, `tests/hud_shots.tscn`, `tests/mapa_shots.tscn` con `xvfb-run`. Tirones: `tests/pico.tscn` mide qué tarda la primera vez.
3. Una prueba nueva debe **fallar sin el arreglo** (comprobarlo, como se hizo con el alcance de la bala).
4. Actualizar la documentación del sistema tocado y `docs/CHANGELOG.md` en el mismo cambio.
5. Reglas del proyecto (`CLAUDE.md`): `Actor.aim_dir` nunca lo cambia el movimiento; no destruir estructura (losas, paredes); efectos siempre desde los grupos fijos de `Fx`; nada de luces de Godot en los mapas.
6. **Publicación:** desarrollar en la rama indicada por la sesión. Subir a `main` publica APK + paquetes (`.github/workflows/build.yml`) y es una acción hacia afuera. **Dueño, 28/12/2026: las actualizaciones que se bajan solas (misma firma de `closure.py --sig`) se publican sin preguntar, apenas pasan todas las pruebas.** Si obliga a instalar otra APK, gasta créditos o borra algo: preguntar antes. Una subida a la rama sólo corre las pruebas (~2 min); los cambios de solo documentación no disparan nada; dos subidas seguidas cancelan la corrida anterior. Para ahorrar Actions: juntar varios cambios y subir a `main` sólo cuando haya una tanda lista para probar en el celu.
7. GitHub: sólo `gh api` (REST); no existe `gh pr`/`gh release list`. El link de la APK es `https://github.com/webmaletin-art/Extracci-n-Vertical/releases/download/v<N>/ExtraccionVertical.apk`.
8. Commits con las líneas de atribución que indique la sesión. No abrir PR salvo pedido.

## 3. Reglas de licencias, seguridad y recursos
* **Tripo3D:** la clave sólo por credencial del proxy (nunca en chat ni repo); comprobar el costo antes de operaciones pagas; anotar cada gasto en `docs/tripo/ledger.jsonl` (el saldo después de las mochilas quedó en ~65 créditos).
* **ElevenLabs:** `tools/sfx/elevenlabs_sfx.py` anota cada gasto en `docs/audio/elevenlabs_ledger.jsonl`; la credencial la inyecta el proxy.
* **Pedirle sonidos a ElevenLabs:** frases cortas que nombran la escena y grabaciones largas que después se cortan (`tomas_eleven.py` → `pasos.py`, `tiros.py`). No se puede escuchar desde el contenedor: se elige midiendo y con YAMNet, y se dice así.
* **Mapa nuevo o cambiado:** `python3 tools/mapas/materiales.py` (de qué es cada choque, para los impactos) y `tests/impactos.tscn -- <mapa>`.
* No modificar `mixamo-respaldo` ni Operación Nexus (sólo leer recursos). Anotar procedencia en `docs/RECURSOS.md`. Ningún secreto en el repo.

## 4. Preferencias y decisiones del dueño (no re-litigar)
* Mapas prerenderizados: nunca luces, sombras, niebla ni brillo de Godot. Si algo se ve mal, se corrige en Blender.
* No hornear lo que un jugador no puede ver; 70 px/m como el laboratorio (la torre, 50); exteriores más livianos; cielo y agua livianos.
* Nada tapa una puerta o un paso salvo que sea a propósito; todo a escala real; se llega a todos lados desde las dos bases (reglas del 14/12).
* Dos vistas: 1.ª persona (de fábrica, `docs/PRIMERA_PERSONA.md`) y 3.ª al hombro. Los clips de caminar no se tocan (0.95: «los pies se ven horribles»); para la izquierda se reflejan enteros. Sin cámara lenta. Sin rayos X. Muerte de trapo, con pasos hacia atrás. El láser se compra o se gana, uno por tipo de arma, nunca en los de precisión ni en los revólveres; sin láser, un puntito que se elige en Ajustes (0.99.3).
* **Extracción y partidas rápidas son mundos aparte** (0.99.7): cada una con su menú. En las rápidas nada se pierde salvo jeringas, granadas y balas especiales, que salen de una bolsa propia; siempre hay un arma de fábrica. En la extracción se prepara el equipo paso a paso y el aviso de los cargadores en la mochila sale en todas las partidas.
* **La extracción es realista: sin medallas, carteles de puntos ni rellenos** (0.99.8). Las medallas son de las partidas rápidas.
* Una sola moneda (CR) para los dos mundos. Con dinero real se compran créditos (sin cobro todavía) y aspecto.
* Sin desmembramiento (0.99.20). Las heridas se pintan en la ropa (`systems/actor/heridas_ropa.gd`).
* Ajustes sin deslizadores: botones − y + («en el celu se movían solos»). Pocos y sólo los que el jugador necesita; lo que ayuda viene encendido y él lo apaga; el retroceso no se elige (0.98).
* **Puntería:** el tiro sale por la línea del cañón. Prohibido un imán al centro del cuerpo.
* **Nunca** dibujar en una pantalla aparte y traer la imagen (`get_image`) mientras se juega ni en el menú: el juego se cerró en el Z2356 las tres veces que lo hacía (0.99.1).
* Los renders se hacen en Cinema3DSHR (Actions), nunca en el contenedor de la sesión.
* No hacer cambios que no pidió; si algo es dudoso, proponer. Las ideas van a `docs/PENDIENTES.md`.

## 5. Qué falta
1. **Medir en el Z2356** las miras con aumento (0.99.2: segunda cámara mientras se apunta), NIGHTFALL (0.99), la 1.ª persona (0.96) y los seis mapas (memoria, cuadros por segundo, zonas en baja al girar), la bajada desde el menú y el peso nuevo del arma.
2. Multijugador real: sólo hay diseño (`docs/MULTIJUGADOR.md`); hoy son bots.
3. Poses que todavía marca el auditor (`tests/anim_audit.tscn`): patada a la puerta (7,5 cm), golpe con la pistola (6,5 cm), recarga de pistola (5 cm).
4. Propuestas sin respuesta del dueño: normales más livianas en armas largas, archivar documentos viejos, puntos P5–P8 de `docs/AUDITORIA_LIMPIEZA.md`.
5. **El barco y la petrolera** se aligeraron en la 0.99.9 (tabla en `docs/CHANGELOG.md`); falta medirlos en el Z2356 con 12 bots: el dueño los había sentido pesados.
6. **Cobrar créditos con dinero real:** la tienda los muestra; falta la cuenta de comercio, Google Play Billing y verificar la compra en el servidor (`docs/ECONOMIA_Y_PROGRESION.md` §10).
7. **Día de la torre por servidor:** falta aplicar `supabase/migrations/20261225000000_nightfall_dia.sql`; el proyecto del juego está pausado (ver `docs/ONLINE.md`).
8. **Hornear de nuevo** las zonas con ambulancias (HOSPITAL) y con ruedas de tren (EXPRESO 47): les faltan por la falla corregida en la 0.99.1 (`hornear.py`, tornos en eje z).
9. Tráiler de la incursión y jugar en línea: el dueño los nombró para después.
