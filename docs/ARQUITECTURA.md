# Arquitectura técnica

## Convenciones

* GDScript con tabuladores, `class_name` en cada sistema reutilizable, tipado explícito, comentarios `##` y textos en
  español; identificadores en inglés.
* **Ejes:** Y = arriba; se juega en los tres ejes, en metros.
* **Capas de física:** 1 mundo · 2 cuerpos de personajes · 3 hitbox (zonas del cuerpo, `Area3D`) · 4 destructibles ·
  6 interacción (`Interactable`) · 7 escombros / granadas.
* Los balances viven en datos (`data/*.json`) y en constantes al principio de cada clase (`Actor.SPEED_CURVE`,
  `Actor.ZONE_MULT`, `Actor.MELEE`, `Elevator.speed`…).

## Flujo

`scenes/main.tscn` (menú, `scenes/main.gd`) → `systems/core/c90_game.gd` arma la partida: mapa (`map/cual.gd`: arena de MERIDIANO, torre entera o laboratorio) → jugador (`c90_actor`) y rivales (`systems/ai/`)
→ `c90_camera` → `c90_shots` (balas) → `Hud` → el modo (`systems/modes/partida.gd` o la extracción). Mientras tanto `ui/cargando.gd` dibuja una vez detrás de la foto todo lo que después va a aparecer.

## Sistemas

| Sistema | Responsabilidad | Depende de |
|---|---|---|
| `Actor` | Personaje (jugador y bots). Lee un `ActorInput` por cuadro: movimiento progresivo, **apuntado persistente en el mundo** (`aim_dir`, sólo lo cambia el joystick derecho/mouse), estados (suelo, aire, escalera, colgado, trepando, acción, caído, muerto), parkour, combate, daño por zonas, reacciones, láser, curación | `ActorInput`, `CharacterModel`, `ArmIK`, `Firearm`, `Injuries` |
| `ActorInput` | Intención de un cuadro (lo llena el jugador o la IA; en red, lo que manda cada cliente) | — |
| `CharacterModel` | Carga personajes de Nexus y adapta las animaciones a cada esqueleto (retarget por rotaciones de reposo) | `assets/anims/ref_skeleton.json` |
| `ArmIK` / `WeaponGrip` | (de Nexus) IK de dos huesos: el arma va hacia donde se apunta y las manos la siguen; flexión de columna y cabeza | — |
| `Injuries` | Qué se lastima con cada golpe (bala, esquirla, cuchillo, onda, caída, puño), sus efectos y hemorragias; venda, torniquete, botiquín y kit quirúrgico | — |
| `Firearm` | Arma en mano: modelo + marcadores, cargador, cadencia, recarga, ciclo de cerrojo. El modelo se lee del disco una sola vez y queda guardado | `data/weapons.json` |
| `Grenade` / `Explosion` | Granada con trayectoria real y espoleta; explosión con daño radial ocluido y onda. Humo, fuego y chispas: `fx/granadas.gd`, de grupos fijos | `data/explosives.json` |
| `Destructible` | Intacto → dañado → roto; fragmentos del grupo fijo; barriles explotan | `Fx`, `Explosion` |
| `NoiseBus` | Ruido para la IA: radio por acción, atenuado por paredes | — |
| `c90_sonidos` (paquete) | Sonidos (`assets/sonidos`), una voz de arma por operador, disparo por calibre con y sin silenciador (`familia`, `tono`), recarga por partes | `Sfx`, `Firearm` |
| `impactos` (paquete) | Qué suena y qué salta donde pega la bala: material de cada choque (`data/materiales.json`, meta `mat` del cuerpo: una letra por forma), piso, cuerpo por zona, rebote y la bala que pasa cerca | `espacio`, `c90_pasos`, `c90_shots` |
| `Sfx` / `Fx` | Sonido 3D con reverberación por lugar; partículas y fragmentos reutilizables escalados por calidad | `Settings` |
| `Settings` / `SettingsMenu` / `c90_options` | Calidad, sonido y controles. En un teléfono viejo (`c90_options.viejo()`) arranca en 480 de alto y detalle 25 % | — |
| `ropa` / `figura` (paquete) | Un rival = UNA malla con toda su ropa y equipo, con versiones para lejos. Cada uno conserva su ropa toda la partida: al reaparecer no se fabrica nada | `equipo`, `data/detalle.json` |
| `heridas_ropa` (paquete) | Agujeros de bala y sangre que se extiende, pintados en la misma ropa por el sombreador (hasta 6 por cuerpo): no suman dibujos | `ropa`, `oliver.gdshader` |
| `c90_camera` (paquete) | ÚNICA cámara, dos vistas (`Opt.vista`): 1.ª persona en los ojos (`_primera`) y táctica en 3.ª persona sobre el hombro del fusil (cambia de lado con HOMBRO), APUNTAR acerca y cierra el campo visual, asomarse e inclinarse, paso lateral. NUNCA entra en nada: bolita de 17 cm de la cabeza al hombro y de ahí para atrás, capas 1, 16 y 128 (128 = rejas, vidrios y `data/camara_cajas.json`: sólo la cámara), cielorraso por `mapa.ambiente`; prueba `tests/camara3p.tscn`. Sin cámara lenta ni cámara de muerte | `c90_game`, `c90_options` |
| `brazos_1p` (paquete) | Brazos, manos y arma de la 1.ª persona: agarres de `data/agarres_1p.json`, piezas móviles de `data/partes_1p.json`, todo animado por código; proyección propia (`vista_1p.gdshaderinc`). Detalle: `docs/PRIMERA_PERSONA.md` | `c90_camera`, `c90_actor`, paquete `brazos` |
| `cura_1p` (paquete) | Las manos al curarse en 1.ª persona: brazo, torso, pierna, torniquete, inyección, botiquín y kit quirúrgico (0.99.38) | `brazos_1p`, `curar` |
| `c90_game._update_vision` | Qué rivales se dibujan: rayos de la cámara a todo el contorno; con una parte libre alcanza (meta `asoma`) y la placa recorta contra la pared. De cerca, siempre | `partida._lod` |
| `c90_map` / `laboratorio_map` (paquete) | Base de mapa prerenderizado (colisiones, borde, material sin luz) y el laboratorio, LAB-02 (89 zonas horneadas, carga por cercanía y campo visual, multinivel). C90 y la Hacienda se borraron el 22/12/2026 (`docs/AUDITORIA_LIMPIEZA.md`) | `c90_game` |
| `c90_actor` (paquete, sin class_name) | Operador de C90: hereda `Actor`; posturas de pie/agachado/tendido, paso táctico lento, cambio de hombro, acciones procedurales (`_start_proc`), puertas, ventana, mochila, arrastre/RCP, reacciones y muertes por dirección | `c90_arm_ik`, `c90_moves`, `c90_anim_set` |
| `c90_arm_ik` (paquete) | Hereda `ArmIK` (congelado): postura en espejo para la izquierda (`_espejar`: el clip entero reflejado, cambio de pies en dos pasos), cambio de hombro (fusil al hombro izquierdo, manos cruzadas), modo títere (el código pone arma y manos en el mundo), `support_slide` (tendido); polo del codo en el marco del PECHO (`chest_pole`: el esqueleto del operador está girado 90°, su eje lateral es Z) y tronco más erguido al apuntar (`LEAN_MAX`) | `ArmIK`, `WeaponGrip` |
| Agarre por arma (paquete) | `data/agarres.json` (de `tools/agarre/ajustar_agarre.gd`): marcador de empuñadura corregido (`c90_actor.ajustar_arma` → `grip`, original en meta `grip0`), curvas de dedos por mano (`c90_arm_ik.perfil_r/perfil_l/perfil_gatillo`, índice al gatillo con `gatillo`) y caja del cargador (`mag_box`: recorte en shader `c90_arma_*_clip` para sacar y traer el cargador real) | `c90_actor`, `c90_arm_ik`, `c90_moves` |
| `c90_arm_clear` (paquete) | Último paso de los brazos (después del IK): si el húmero o el antebrazo entran en el torso (elipses medidas sobre la malla con chaleco), gira el hombro hacia afuera (brazo libre) o gira el codo alrededor de la línea hombro–mano (mano en el arma, que no se mueve). Sólo acepta la corrección si mejora | — |
| `c90_moves` (paquete) | Poses procedurales estáticas: recargas por clase, bombeo/cerrojo, guardar/sacar, fusil colgado, puerta a mano, mochila | `WeaponGrip`, `Firearm` |
| `c90_trapo` (paquete) | Muerte: sigue la animación elegida y al caer se afloja; 16 puntos con física Verlet (pisos, escaleras, paredes y muebles), miembros que no se atraviesan, reacciona a los tiros y se duerme. Modificador del esqueleto, antes de `c90_golpes` | `c90_blood` (superficies), `c90_pasos` |
| `c90_golpes` (paquete) | Sacudón por hueso en cada impacto, encima de la animación o del trapo | — |
| `c90_sangre_lab` (paquete) | `Blood` adaptada al laboratorio: gotas y charcos sólo sobre superficies reales; heridas que las paredes tapan | `c90_blood` |
| `c90_anim_set` (paquete) | Registro único de papeles → clip/velocidad/qué/para qué/dónde, muertes con dirección medida, recarga por clase (genera `docs/ANIMACIONES_OPERADOR.md`) | — |
| `c90_door` (paquete) | Puerta viva: bisagra y hoja con colisión; abrir, patear, escopetazo, C4 | `Interactable`, `Explosion` |

| `partida` (paquete, `systems/modes/`) | Los modos de las partidas rápidas: equipos, zonas, bomba, maletín, presa, puntaje y final. Dónde se vuelve a entrar está en `aparicion.gd`, y los modos nuevos, uno por archivo, en `reglas/`. No nombra ningún mapa: qué tiene que traer uno, `docs/MAPAS_Y_MODOS.md` §3 bis. Activa cerca del jugador hasta `MAX_ACTIVOS` bots completos; el resto se simula. `premios` paga XP, créditos y contratos | `c90_game`, `bot_tactico`, `data/modos.json` |
| `bot_tactico` / `nav_mapa` (paquete) | Cabeza de los bots y red de caminos del mapa (`nav.json`: puntos, conexiones y coberturas; A* propio) | `partida`, `c90_shots` |
| `vuelo` (paquete, `systems/map/vuelo.gd`) | Mapa en vuelo: mar de nubes que corre hacia la cola (un disco, un shader sin luces), motores, viento de la rampa y crujidos |
| `conflicto` (paquete, `systems/modes/reglas/conflicto.gd`) | Frente que se mueve vagón por vagón, elegir dónde volver, levantar caídos, pedidos (`docs/mapas/TREN_CARGA.md`) |
| `tunel` (paquete, `systems/map/tunel.gd`) | Pared del túnel que pasa y ruido de ruedas |
| `toma` (paquete, `systems/modes/reglas/toma.gd`) | Ataque y defensa por sectores (`docs/MAPAS_Y_MODOS.md`) |
| `mapa_horneado` (paquete) | Los seis mapas de Blender: zonas con atlas en alta/baja por cercanía, texturas de detalle, cielo, agua, nieve en movimiento (tren), tamaño chico y variantes. Lo de afuera, el paisaje y el mar van en cuatro trozos cada uno, para no dibujarlos enteros. Lee `juego*.json` (lo que se usa jugando), no `mapa*.json` | `laboratorio_map` |
| `ver_celdas` (paquete, `systems/map/`) | Partidas rápidas: qué piezas del mapa se ven desde cada celda de 0,5 × 1 × 0,5 m, ya calculado (`h/ve*.bin`). Se consulta con la cámara en su lugar (`laboratorio_map._ver_celda`); si no cambió de celda no hace nada. Sin archivo, o afuera de lo calculado, se dibuja todo. `puede_verse(p)` dice si un rival en `p` puede verse | `laboratorio_map`, `c90_game._update_vision`, `tools/mapas/ver_rapidas.py` |
| `torre/*` (paquete) | NIGHTFALL: `plan` (qué módulo va en cada piso), `modulo` (horneado compartido), `torre_map` (dibuja sólo tu piso, luces por ambiente), `torre_nav` (caminos entre pisos), `puerta`, `ascensor`, `vidrios`, `botin`, `llevar`, `helicoptero`, `mano`, `luz_viva` | `c90_game`, `data/torre.json` |
| `mundo_map` (paquete, `systems/torre/`) | MERIDIANO: sectores de cualquier tamaño según `data/mundo.json`, dobles alturas, pasos entre sectores, persianas donde no hay nada armado | `torre_map`, `modulo`, `torre_nav` |
| `arena_map` (paquete) | Partida rápida en un pedazo cerrado de MERIDIANO (`assets/mapas/nightfall/mer_<x>/{juego,nav}.json`): sólo arma sus sectores y baja las persianas | `mundo_map`, `partida` |
| `salidas`, `salida`, `auto_escape` (paquete) | Seis maneras de irse: helicóptero, tirolesa, persiana, portón, tren y autos con llave | `incursion`, `torre_map` |
| `incursion`, `sucesos`, `dia` (paquete, `systems/modes/`) | La incursión: contratos, entradas, relevos, riesgo, sucesos, día de la torre, extracción y pago | `partida`, `torre/*` |
| `bot_humano`, `rivales` (paquete) | Rival de incursión que hereda `bot_tactico`; personalidades, nombres y dificultad que se acomoda | `torre_nav`, `botin` |
| `memoria` (paquete, `systems/ai/`) | Lo que recuerda cada rival de extracción: ocho recuerdos fijos con lugar, confianza que baja sola, fuente y testigo (`docs/IA_FASE1_MEMORIA.md`) | `bot_humano`, `riesgo` |
| `padron` (paquete, `systems/ai/`) | Los rivales fijos de la extracción: ficha, nivel, bajas, historial y estado (`user://padron.json`) | `director`, `rivales` |
| `director` (paquete, `systems/modes/`) | Extracción: quién entra, actividades, cruces, peleas lejanas y agenda de los que no se ven (`docs/DIRECTOR.md`) | `incursion`, `bot_humano`, `padron` |
| `escuadra`, `riesgo`, `equipado` (paquete, `systems/ai/`) | Grupos de 1 a 4 con jefe y estilo; cuándo pelear, rodear o irse; qué equipo de la tienda trae cada nivel y cómo mejora con lo que encuentra | `bot_humano`, `incursion`, `tienda` |
| `agarre_op` (paquete, `systems/actor/`) | Pose ya resuelta de las dos manos en cada pistola o revólver, por cuerpo (`data/agarres_op.json`). La aplica `c90_arm_ik._pistola`; `c90_moves` toma de ahí el marco de cada mano | `c90_arm_ik`, `c90_moves` |
| `ropa`, `equipo`, `equipado`, `gesto`, `curar` (paquete) | Oliver vestido por piezas: una malla por combinación, colores, cargadores en los bolsillos, guilli, con qué aparece cada rival y curas (`docs/EQUIPO_OLIVER.md`) | `Gear`, `rejilla`, `c90_actor` |
| `rejilla`, `tienda`, `rejilla_ui`, `mochila_ui` (paquete) | Inventario por casillas, precios, trueque y sus pantallas | `Profile`, `Inventory` |
| `cargadores`, `cargador_dib`, `cargadores_ui`, `avisos_salida` (paquete) | Cargadores por calibre y clase de arma (a mano o en la mochila), su dibujo, la hoja para cargarlos y los avisos antes de entrar | `rejilla`, `llevar`, `stash_screen` |
| `comprar_ui` (paquete, `systems/ui/`) | La tarjeta de compra: qué, cuántas, total y cuánto queda. **Todo botón que gaste o cobre pasa por acá** | `tienda` |
| `banco_armas` (paquete, `systems/ui/`) | La hoja del arma en los dos modos: munición, cargadores y piezas | `cargadores_ui`, `tienda`, `dotacion` |
| `colores_ui` (paquete, `systems/ui/`) | Los colores de una prenda, debajo de la prenda | `equipo` |
| `bolsa_ui` (paquete, `systems/ui/`) | Jeringas y granadas de las rápidas (qué tenés, paquetes, kits) y el renglón de las listas de la preparación | `dotacion`, `comprar_ui` |
| `frena_ui` (paquete, `systems/ui/`) | Qué frena cada pieza contra cada bala, para la ficha y la preparación | `proteccion.contra` |
| `equipo`, `proteccion`, `curar`, `piezas` (paquete) | Equipo a la vista con su tela, protección por lado del cuerpo, curación por herida y piezas de armas | `data/{camuflajes,gear,piezas,montajes}.json` |
| `espacio` (paquete) | Sonido con lugar: libre, detrás de una pared o de otro piso. `sonar` para pasos, puertas y cajones; `golpe` para impactos, con reproductores aparte | `Sfx` |
| `humo` (paquete, `systems/fx/`) | Estela en una línea (el ancho sale del calibre), bocanada por material, niebla roja del balazo, pedacitos y llama corta: un MultiMesh por cosa, sin crear nodos. Los shaders no convierten color: en Compatibility un shader sin luz escribe ALBEDO tal cual en la pantalla | `c90_shots`, `c90_actor`, `c90_game` |
| `granadas` (paquete, `systems/fx/`) | Humo (doce copos que tapan la vista, `nube.gdshader`), aturdidora e incendiaria, sin luces del motor. `Grenade` congelada sólo la lanza | `humo`, `bot_tactico` |
| `dotacion` (paquete, `systems/modes/`) | Reglas de las partidas rápidas: equipo propio sin riesgo, arma de fábrica, topes por vida y la bolsa de jeringas, granadas y balas especiales | `partida`, `c90_game` |
| `torre_visibles` / `ultimo` (paquete, `systems/torre/`) | Qué cuartos del piso se ven desde la cámara por puertas, vidrios y pasos; `ultimo` lo llama al final del cuadro, con la cámara ya en su lugar | `torre_map._recortar`, `c90_game._update_vision` |
| `medidor` (paquete, `systems/ai/`) | Reloj de la IA: cuánto tarda cada parte de la cabeza de los rivales. Sólo para medir: sin `poner()` no corre | `medir`, `tests/medir_ia` |
| `medir` (paquete) | Medición de la torre en el teléfono (AJUSTES › IMAGEN): nueve lugares fijos con los mismos rivales, qué frena, y al lado la vez anterior | `main`, `settings_menu` |
| `medallas` / `medallas_ui` (paquete) | Medallas por baja de las partidas rápidas: `partida` llama a `medallas.baja()` y emite `medalla`; la fila y la Vitrina del final las dibuja `medallas_ui` con una sola textura y sólo mientras se ven. En la extracción `partida.medallas` es null | `partida`, `hud_partida`, `tools/medallas` |
| `rastro` (paquete) | Anota qué se estaba haciendo y con cuánta memoria; tras un cierre, el menú muestra lo último y el motivo de Android | `c90_game`, `main` |
| `lamina` / `kit_ui` (paquete) | Todas las figuras e iconos de la interfaz en una textura. En la interfaz de la partida usar `K.bloque/marco/disco/aro/figura`, nunca `draw_rect/draw_circle/draw_line` (cada uno es un dibujo aparte), y los textos al final | `tools/ui/lamina_hud.gd` |
| `lente` (paquete) | Miras con aumento vistas desde el arma: segunda cámara chica y su imagen en el vidrio (`docs/PRIMERA_PERSONA.md`) | `data/piezas.json` (`lente`) |
| `rieles` (paquete), `rieles_ui` | Rieles de las armas largas: qué va en cada uno, a qué distancia, qué tapa a qué, y dónde queda cada pieza (`docs/NIGHTFALL.md` §8) | `data/montajes.json` (`rl`), `piezas` |
| `detalle` (paquete) | Versiones con menos triángulos de operadores, brazos y equipo (`data/detalle.json`; las armas las llevan en su `.scn`, con `tools/armas`); el umbral lo pone AJUSTES › IMAGEN (`c90_options.imagen`) | `tools/detalle` |
| `paquetes` (paquete) | Baja MERIDIANO solo desde el menú (partes de 16 MB, retoma, SHA-256), abre lo comprimido (`.pckz`, `tools/comprimir_pck.py`) en otro hilo y lo monta sin reiniciar, nunca en medio de una partida | manifiesto de la Release |
| `opciones_partida`, `elegir_partida`, `boton_mapa` (paquete) | PARTIDAS RÁPIDAS en cuatro pasos: qué se puede jugar y qué se eligió, la pantalla, y el botón de jugar o bajar el mapa (también el de la extracción). No conocen ningún modo ni mapa: dibujan los datos | `data/modos.json`, `data/fichas.json`, `data/mapas.json` |
| `menu_principal`, `cargando`, `hud_partida`, `golpes_hud`, `kit_ui` (paquete) | Portada y contrato de la extracción, pantalla de carga (precarga sonidos y efectos), marcador y mapa chico, marcas de impacto, letra/colores/íconos comunes | `data/mapas.json` |

## Números fijos importantes

| Qué | Valor | Dónde |
|---|---|---|
| Multiplicador por zona (bala) | cabeza 3,5 · cuello 2,5 · torso 1 · pelvis 0,9 · brazo 0,55 · pierna 0,6 | `Actor.ZONE_MULT` |
| Daño de bots al jugador | ×0,6 (PvE) | `Actor.BOT_DAMAGE_TO_PLAYER` |
| Fragmentos físicos / marcas | 40 / 48 | `Fx.MAX_DEBRIS`, `MAX_MARKS` |

## Decisiones

* **Mapa horneado:** la luz viene pintada desde Blender; Godot no agrega luces, sombras ni niebla.
* **Apuntado persistente:** `aim_dir` es un vector del mundo; el cuerpo mira hacia donde se apunta y retrocede si se
  camina al revés. Sin arma de fuego (puños, cuchillo) el cuerpo mira hacia donde camina (el apuntado queda guardado).
* **Sin destrucción estructural:** paredes, losas y vigas no se rompen; sí cajas, barriles, vidrios y paneles.
* **Nada se crea en plena partida:** mallas, materiales, sombreadores y sonidos se cargan y se dibujan una vez en la pantalla de carga; los efectos salen de grupos fijos.
* **IA con las mismas reglas que el jugador** (llena un `ActorInput`): sirve igual en red.


## Depósito, equipo e inventario (0.26 – 0.32)
| Sistema | Archivos | Qué hace | Depende de |
|---|---|---|---|
| Perfil / depósito | `core/profile.gd` | Créditos, armas, munición y consumibles guardados en un **depósito de celdas limitadas** (`stash_cap` 30, +6 hasta 54), equipo vestido (`worn`) y lo guardado en chaleco, cinturón y mochila (`contents`). `deploy/undeploy` sacan y devuelven lo que se lleva a la partida; `keep_found_weapons`, `sell`, `buy_*`. | `Gear`, `Carry`, `Ammo` |
| Equipo | `data/gear.json`, `inventory/gear.gd` | Las piezas de Oliver: protección, vida útil, espacios, peso, precio y malla (`docs/EQUIPO_OLIVER.md`). | — |
| Espacios de carga | `inventory/carry.gd` | Un espacio = un apilado de un solo tipo (munición 100, vendas 3, botiquín 1…). `sync_layout` reparte lo que lleva el operador en cinturón/chaleco/mochila (`Actor.layout`), `discard`, `drop_weapon`, `quick_slots` (barra rápida). | `Profile`, `Inventory` |
| Armas largas | `actor.gd` (`weapons`: primary/back/secondary), `inventory.gd` (`_long_slot`) | Mano + un costado de la mochila cada una; la pistola va aparte y una pistola de repuesto sí cabe en la mochila. | `Carry` |
| Curación | `actor/injuries.gd` (`wounds/plan/apply_plan`), `actor.gd` (`use_medical/heal_wound/quick_heal/charge`) | Puntos de gravedad por consumible, de lo más grave a lo más leve; se interrumpe sin perder lo gastado (`charge`). | — |
| Pantallas | `ui/stash_screen.gd` (depósito y equipo), `ui/market.gd`, `ui/operator_stage.gd`, `ui/weapon_icons.gd`, `ui/safe_scroll.gd` | Arrastrar y soltar entre depósito, puestos y contenedores; listas con desplazamiento táctil que no aprietan botones. | `Profile`, `Carry`, `AnatomyBody` |
| En línea | `net/en_linea.gd` (amplía al `net/online.gd` congelado), `ui/account_screen.gd`, `ui/ranking_screen.gd`, `supabase/`, `tools/online/`, `data/online.json` | Cuentas, plata y equipo controlados por el servidor, incursiones, rivales de todos, ranking y eventos: `docs/SERVIDOR.md`. Tiempo real entre jugadores (`net/phoenix_socket.gd`): preparado, sin activar, `docs/ONLINE.md` |

## Progresión, economía y tienda (0.37)
* `Progression` (`systems/core/progression.gd`, estático) + `data/economy.json`: nivel por XP, destreza, nivel de los rivales, contratos diarios, ofertas del día, paquetes, kit de reposición, y catálogo premium. El estado vive en `Profile` (`xp`, `history`, `contracts`, `kit_t`, `premium`) y viaja a la nube con el resto.
* `Progression.record(r)` se llama UNA vez por partida dentro del guardado del resultado (`Game._on_extracted/_on_player_died/_end_quick`, abandono): reparte XP, contratos y premios en un solo guardado.
* `Game.mode`: `"extraccion"` (con riesgo, `Profile.begin_raid/deploy`) o `"rapida"` (equipo prestado, no toca el depósito). `ResultScreen` muestra el resumen y JUGAR OTRA; `Market` es la TIENDA con pestañas.
* Números fijos: armas repetidas 25 %, venta 40 % (armas/equipo) y 50 % (consumibles/munición), equipo por nivel 1/3/6/10.

## Campaña (0.99.41)
`systems/campania/` extiende la extracción sin duplicarla: `mision.gd` (de `incursion.gd`), `mapa_mision.gd` (de `mundo_map.gd`), `mercenario.gd` y `companero.gd` (de `bot_humano.gd`), `hud_mision.gd` (de `hud_incursion.gd`). `c90_game.edificio()` es verdadero en la extracción y en la campaña. Detalle: `docs/CAMPANIA.md`.
