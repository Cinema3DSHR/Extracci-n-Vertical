# Inventario de recursos (FASE 1 — auditoría)

Regla: reutilizar lo que hay, comprobar que funciona, no tocar los repositorios originales y anotar de dónde sale cada cosa.

## Repositorios revisados

| Fuente | Qué hay | Formato | Cantidad | Esqueleto | Compatibilidad | Licencia |
|---|---|---|---|---|---|---|
| `mixamo-respaldo` | Todas las animaciones de Mixamo clasificadas (18 categorías, 38 packs) | FBX binario 7.7, 30 fps, **sin piel** (la malla está en `personajes/ybot_tpose.fbx`) | 3099 archivos / 2446 únicas + 2 packs GLB extra (personas y perro, no Mixamo) | Mixamo (`mixamorig:*`, 65 huesos con dedos) | ✅ directa: mismos nombres de hueso que los personajes de Nexus | Términos de Mixamo (uso en juegos permitido) |
| `Operaci-n-Nexus-1` (BLACK VEIL) | 15 personajes rigeados, 15 armas procesadas con marcadores, munición 3D, íconos, 723 modelos de decorado, sonidos de armas y ambiente, IK de brazos | GLB (personajes ~20 k triángulos), `.scn` + texturas webp (armas), OGG/WAV | ver abajo | Mixamo (rig de Tripo3D, el esqueleto viene girado a +X: lo corrige `CharacterModel`) | ✅ | Propio (mismo autor); decorado: bibliotecas de Sweet Home 3D (FAL / CC0 / CC BY) |
| Subida «Extracción Vertical» (anatomía) — **se usa Z-Anatomy** (completa: músculos de todo el cuerpo, pulmones, nervios) | BodyParts3D por sistemas (huesos 244, órganos 276, vasos 623, músculos 53, nervios 52, ligamentos 8, piel 2) + Z-Anatomy y Z-Biomechanics (`.blend`) | GLB 83 MB (3,1 M triángulos) · Blend 300 MB | 1258 piezas | ninguno (piezas sueltas, posición anatómica) | ✅ tras reducir y asignar a huesos (`tools/anatomy`) | BodyParts3D: **CC BY 4.0**; Z-Anatomy: CC BY-SA 4.0 (sólo para trabajar en Blender, no entra al juego) |

## Usado en el juego

### Personajes (de Nexus, `data/characters.json`)

| id | rol | triángulos | uso |
|---|---|---|---|
| alfa | Asalto | 19 946 | jugador |
| zapador, mortero, fantasma, vigia, doc | enemigos | 18 968 – 19 890 | bots |

Problemas encontrados: los GLB de Tripo3D miran a +X y tienen otra rotación de reposo por hueso → `CharacterModel`
calcula una corrección por personaje (una vez, en memoria). La referencia de reposo se guardó en
`assets/anims/ref_skeleton.json` para no cargar el FBX del operador (13 MB) en el teléfono.

### Colores reales de armas y personajes (0.72)
Los colores de las 71 armas salen de los materiales de los modelos originales (GLB que vivían en `assets/weapons/`, borrados en `4f3fc99`;
se recuperan del historial con `git archive 4f3fc99^ assets/weapons assets/characters | tar -x -C _orig`). Los personajes usan los colores de
su textura original ya guardados en los vértices. Herramientas: `tools/weapon_skin/color_real.gd` (export/build) y `tools/weapon_skin/decimar_real.py`.

### Armas (de Nexus, «de a poco»)

| id | nombre | tipo | cómo aparece |
|---|---|---|---|
| am4 | AR-15 AM4 | fusil | inicial |
| browning | Browning HP | pistola | inicial |
| mp5 | MP5 | subfusil | botín / enemigos (P2–P4) |
| remington | Remington 31 | escopeta (8 perdigones) | botín / enemigos |
| awm | AWM | francotirador **sin mira** (decisión de diseño) | P4 (botín) |

Pendientes para sumar con los mismos datos: browning ya está; `m24`, `mac10`, `stevens`, `subfusil`, `tambor`, `z15`,
`service`, `sr14`, `m79` (lanzagranadas). Sin modelo todavía: **bate, hacha, arco** (las animaciones existen:
`Pro_Melee_Axe_Pack`, `Longbow_*`, `Baseball_*`); el cuchillo es procedural hasta tener un GLB.

### Animaciones elegidas (65, `tools/anim_builder/anims.json`)

| Grupo | Fuente (mixamo-respaldo) |
|---|---|
| Locomoción con fusil (idle, apuntando, caminar/correr/sprint adelante y atrás, agachado) | `packs/Pro_Rifle_Pack` (*_inplace) |
| Pistola | `packs/Pistol_Handgun_Locomotion_Pack` |
| Salto (subida, aire, caída) | `Pro_Rifle_Pack/jump_*` |
| Escalera de mano: subir (ciclo de 0,77 s), empezar, salir arriba | `saltos_parkour/Climbing_Ladder`, `Start_Climbing_Ladder`, `Climbing_To_Top` |
| Bordes: agarrarse, colgado, trepar, soltarse; subir a cajas; pendiente | `Braced_Hang`, `Hanging_Idle`, `Braced_Hang_To_Crouch`, `Braced_Hang_Drop_2`, `Climbing_6`, `Climbing_4` |
| Golpes: jab, cross, gancho, patada frontal y lateral | `combate_pelea/Punching*`, `Kicking_2`, `Mma_Kick` |
| Cuchillo: guardia, puñalada, puñalada invertida | `Knife_Idle`, `Stabbing`, `Stabbing_3` |
| Reacciones: leve, cabeza (2), estómago (2), gancho, tiro en el vientre; derribo y levantarse | `Basic_Shooter_Pack/hit_reaction`, `Head_Hit_*`, `Stomach_Hit`, `Big_Stomach_Hit`, `Receive_Uppercut_To_The_Face`, `Pro_Melee_Axe_Pack/standing_react_large_gut`, `Knocked_Down`, `Getting_Up_3` |
| Muertes (6) | `Pro_Rifle_Pack/death_*`, `caidas_muertes/Falling_*_Death`, `Dying_Backwards` |
| Caídas: en el aire, aterrizaje duro, rodar, de cara | `Action_Adventure_Pack/falling_idle`, `hard_landing`, `falling_to_roll`, `Falling_Flat_Impact` |
| Herido (pierna rota): quieto, caminar adelante/atrás, correr | `packs/Male_Injured_Pack` |
| Interacción: arrodillado trabajando (forzar caja), revolver, botón, levantar, lanzar granada | `Kneeling_Inspecting`, `Rummaging`, `Button_Pushing`, `Picking_Up_Object`, `Basic_Shooter_Pack/toss_grenade` |

Buscadas y disponibles para la próxima etapa: apuntar arriba/abajo (no hace falta: lo hace la IK), bate
(`Baseball_*`), hacha (`Pro_Melee_Axe_Pack`, 30 clips), arco (`Longbow_Aiming_Pack`, `Pro_Longbow_Pack`),
cobertura (`Action_Adventure_Pack/*cover*`), cuerdas (`Climbing_A_Rope*`).

### Acciones del operador (0.50, `lab_a_*`, 26 clips de mixamo-respaldo, sólo lectura)
Qué hace cada una y dónde se conecta: `docs/ANIMACIONES_OPERADOR.md`. Recortes y cadera fija se aplican al construir (`tools/anim_builder/build.gd`):
el original no se toca. Las recargas, el cambio de hombro, sacar/guardar el arma, la puerta a mano, la mochila y el arrastre son **procedurales** (IK, `systems/actor/c90_moves.gd`), sin recurso externo.

| Clip | Fuente (mixamo-respaldo) | Ajuste |
|---|---|---|
| `lab_a_kick_door` | `animaciones/armas_shooter/Rifle_Turn_And_Kick.fbx` | recorte 1.0–2.7 s, cadera fija 0.0 |
| `lab_a_kick_door_full` | `animaciones/armas_shooter/Rifle_Turn_And_Kick.fbx` |  |
| `lab_a_cpr` | `animaciones/otras/Administering_Cpr.fbx` |  |
| `lab_a_cpr_receive` | `animaciones/interaccion/Receiving_Cpr.fbx` |  |
| `lab_a_open_lid` | `animaciones/interaccion/Opening_A_Lid.fbx` |  |
| `lab_a_vault` | `animaciones/saltos_parkour/Vault_Over_Box.fbx` | recorte 0.25–1.9 s, cadera fija 0.0 |
| `lab_a_rifle_butt` | `animaciones/armas_shooter/Rifle_Punch.fbx` | cadera fija 0.2 |
| `lab_a_pistol_whip` | `animaciones/armas_shooter/Pistol_Whip.fbx` | cadera fija 0.2 |
| `lab_a_machete_h` | `packs/Pro_Melee_Axe_Pack/standing_melee_attack_horizontal.fbx` | cadera fija 0.2 |
| `lab_a_machete_down` | `packs/Pro_Melee_Axe_Pack/standing_melee_attack_downward.fbx` | cadera fija 0.2 |
| `lab_a_machete_back` | `packs/Pro_Melee_Axe_Pack/standing_melee_attack_backhand.fbx` | cadera fija 0.2 |
| `lab_a_machete_idle` | `packs/Pro_Melee_Axe_Pack/standing_idle.fbx` |  |
| `lab_a_sword_draw` | `packs/Lite_Sword_and_Shield_Pack/draw_sword_1.fbx` |  |
| `lab_a_sword_sheath` | `packs/Lite_Sword_and_Shield_Pack/sheath_sword_1.fbx` |  |
| `lab_a_sword_slash` | `packs/Great_Sword_Pack/great_sword_slash.fbx` | cadera fija 0.2 |
| `lab_a_choke` | `animaciones/caminar_correr/Strangling.fbx` | recorte 6.8–14.5 s, cadera fija 0.0 |
| `lab_a_react_left` | `packs/Pro_Melee_Axe_Pack/standing_react_large_from_left.fbx` | cadera fija 0.3 |
| `lab_a_react_right` | `packs/Pro_Melee_Axe_Pack/standing_react_large_from_right.fbx` | cadera fija 0.3 |
| `lab_a_react_head` | `packs/Pro_Longbow_Pack/standing_react_small_from_headshot.fbx` | cadera fija 0.3 |
| `lab_a_carry` | `animaciones/trabajo_acciones/Carrying.fbx` |  |
| `lab_a_carry_walk` | `animaciones/caminar_correr/Walking_16.fbx` |  |
| `lab_a_door_in` | `animaciones/interaccion/Opening_Door_Inwards.fbx` |  |
| `lab_a_door_out` | `animaciones/interaccion/Open_Door_Outwards.fbx` |  |
| `lab_a_search` | `animaciones/trabajo_acciones/Searching_Pockets.fbx` | cadera fija 0.0 |
| `lab_a_climb_through` | `animaciones/saltos_parkour/Climbing_Down_2.fbx` | cadera fija 0.0 |
| `lab_a_inspect_rifle` | `animaciones/trabajo_acciones/Inspecting.fbx` |  |

### Anatomía (rayos X) — reemplazada en 0.2 por Z-Anatomy completa (ver docs/ANATOMIA.md)

`tools/anatomy/build_anatomy.py` toma huesos, órganos (sin cámaras ni conductos chicos), cerebro y 141 vasos
principales, los reduce a **~63 000 triángulos** repartidos por importancia (huesos largos y cráneo con más detalle) y
los agrupa en 71 regiones asignadas a huesos Mixamo → `assets/anatomy/anatomy.glb` (1,5 MB) + `anatomy.json`.
Limitaciones de BodyParts3D: no trae pulmones (sí tráquea y bronquios) y casi no tiene músculos de brazos y piernas.

### Sonidos

* De Nexus (`assets/sounds`): disparos y recargas grabados de BLACK VEIL (`bv_*`), pasos por material, impactos,
  granadas, explosión, recargas, ambiente (generador, viento, lluvia), interfaz.
* Nuevos con ElevenLabs (29): puñetazos, patadas, golpe al aire, cuchillo, abrir cajas (madera, metal, cerradura,
  tapa), madera y vidrio rompiéndose, chapa cayendo, escalón de escalera, ascensor (arranque, marcha, frenada), botón,
  acceso denegado, aturdidora, humo, fuego, vapor, latido y bala en cámara lenta. Registro con el texto de cada uno y los
  créditos: `docs/audio/elevenlabs_ledger.jsonl` (≈300 créditos en total).
* HISTORIA (ElevenLabs): efectos `car_alarm`, `heli_rotor`, `chain_snap`, `heavy_crash`, `vault_dial`, `vault_open`,
  `radio_click`, `cine_intro`, `cine_win` y 42 frases de radio en `assets/audio/story/` (texto a voz, voces de la
  biblioteca Miguel, George y El Faraón; filtro de radio con ffmpeg). Gasto anotado en el mismo registro.

### Decorado (galería de Nexus / Sweet Home 3D)

30 modelos industriales y de laboratorio (`assets/props/props.json`): cajas, barriles, palets, contenedor, montacargas,
estanterías, bancos de trabajo, armarios, consolas y equipos de laboratorio, luces, rejas. Licencias en
`assets/props/CREDITOS_SH3D.txt`.

### Alfa Full (mapa realista)
* Texturas PBR de **Poly Haven** (CC0, dominio público): `assets/alfa_full/tex/` — lista y procedencia en
  `assets/alfa_full/tex/procedencia.json` (`concrete_wall_008`, `concrete_slab_wall`, `concrete_floor_worn_001`,
  `garage_floor`, `corrugated_iron_02`, `metal_plate`, `rusty_painted_metal`, `rusty_metal_02`, `metal_grate_rusty`,
  `concrete_debris`, `painted_concrete`, `plywood`), 1k. Franjas de peligro y carteles: propios (`tools/alfa_full/make_textures.py`).
* Modelos con sus texturas originales: copia de `Operaci-n-Nexus-1/game/assets/sh3d/models` (galería Sweet Home 3D,
  mismos créditos que `assets/props/CREDITOS_SH3D.txt`) en `assets/alfa_full/props/`. Nexus no se modificó.

### HISTORIA · árboles y arbustos «papercraft» (propios, procedurales)
* `assets/textures/campaign/{tree_round,tree_round_lima,tree_poplar,tree_pine,tree_autumn,bush_flor,bush_lima}.png`: dibujados
  hoja por hoja por `tools/art/papercraft_trees.py` (PIL; sin imágenes de terceros). En el juego son dos láminas cruzadas en
  X (`CampaignExterior._papercraft`). El decorado del patio (contenedores, palés, tambores, cajas, bolsas de arena, barreras,
  carretes, generador, garita, postes) es geometría del código; autoelevador, reja, cajas plásticas, carro y contenedor de
  basura son modelos de la galería ya usados en la torre.

## Anatomía liviana (v2) — `assets/anatomy_v2/`

Esqueleto y músculo: Tripo3D, generados por el dueño (propio). Corazón, cerebro, ojos, pulmones, hígado/estómago, intestinos y riñones: Tripo3D (imagen → 3D, `flux.1_kontext_pro` para la imagen), gasto en `docs/tripo/ledger.jsonl`. Hígado, estómago, páncreas, vesícula, vasos, aparato reproductor, tiroides y esófago: de Z-Anatomy (CC BY-SA 4.0, ver `assets/anatomy/CREDITOS.md`), pasados por `tools/anatomy_v2/importar_anatomia_juego.py`. Detalle en `docs/ANATOMIA_V2.md`.

## Anatomía v3 (esqueleto y órganos de un paquete comprado)
Paquete 3D de anatomía comprado por el dueño (€1). Licencia, según el dueño (releída el 28/11/2026): **se puede usar en un juego, en una página, en un visor, en videos y como material educativo; NO se pueden vender ni facturar los archivos ni hacerlos pasar por propios.** El repo es
público y los archivos sueltos quedarían descargables por cualquiera, así que (criterio prudente, no una obligación confirmada) sólo se sube el resultado final ajustado a los personajes (`assets/anatomy/fit_v3/*.scn`); nunca los OBJ/GLB
originales ni intermedios (`fuentes_privadas/` ignorada). Completado con corazón, cerebro y ojos de Tripo3D y vasos de Z-Anatomy.


### Alfa Full prerenderizado
* Mosaicos `assets/alfa_full/bake/` renderizados en Blender (Cycles) con las mismas texturas Poly Haven CC0 y el decorado de arriba;
  flujo y escenas en Cinema3DSHR `prerender/alfa_full/` (release `mapa-alfa-full-v1`).

## Hacienda La Roca (14/12/2026)
* Plano: imagen del dueño (14/12/2026). Texturas PBR de **Poly Haven** (CC0), 1k, bajadas por `Cinema3DSHR/prerender/hacienda/bajar_texturas.py`
  (lista completa ahí: las 13 de C90 + garage_floor, concrete_wall_008, stone_tiles_02, marble_01, dry_ground_01, gravel_floor_02,
  cobblestone_floor_08, wood_floor_deck, medieval_blocks_02, rock_face_03, rock_wall_08, dirt_floor, weathered_brown_planks, rough_wood,
  rusty_metal_02, aerial_rocks_02, forrest_ground_01, brick_wall_10). Modelos: piezas simples generadas por código (sin recursos externos).
* v2 (15/12/2026): `assets/hacienda/<estilo>/` (orto_k.webp, luz.webp) = render propio de Cinema3DSHR (Release `hacienda-estilos-v1`,
  flujo `fotos_hacienda.yml`) con las mismas texturas CC0. Las referencias de ambiente que mandó el dueño se usaron sólo como ejemplo, sin copiarlas.

## LAB-02 · Complejo táctico (18/12/2026)
- Referencia de diseño: `LAB02_Complejo_Tactico_3_Rutas_CORREGIDO.html`, que pasó el dueño por el chat (no se sube al repo). La geometría se genera entera con `tools/laboratorio/layout.py` (formas simples propias, sin modelos externos).
- Animaciones de escalera (mixamo-respaldo, sólo lectura): `animaciones/caminar_correr/Walking_Up_The_Stairs.fbx`, `Descending_Stairs.fbx` y `Running_Up_Stairs_inplace.fbx` → `stairs_up`, `stairs_down` y `stairs_run_up` (tools/anim_builder/anims.json).
- Pasos: `assets/sounds/step_*.wav`, idénticos a los de Black Veil (`Operaci-n-Nexus-1/game/assets/sounds`, que los tomó de Extraction Tactical). Ya estaban en el repositorio; ahora los usan los mapas cenitales.

### Tripo3D · prueba de texturas del M4 (18/12/2026, autorizada por el dueño)
Retexturizado (`POST openapi.tripo3d.ai/v3/models/texture`, entrada = `_orig/assets/weapons/m4a1.glb` subido, texto «M4A1 negro anodizado…», PBR, delight):
estándar 0,10 USD (texturas 2048/1024 px) y HD 0,20 USD (4096/2048 px). Resultado: oscurece y da brillo de metal pero no agrega detalle; el
límite es la forma del modelo. Archivos sólo en `fotos_hacienda/tripo_m4/` (no entran al juego). Saldo después: 205 créditos. Las armas originales
(71 GLB) no traen texturas de imagen: sólo colores por material.

## M4A1 · texturas propias (0.83)
- `assets/weapons_tex/m4a1_{color,normal,orm}.webp` y la malla de `assets/lined/weapons_skin/m4a1.scn`: horneadas por nosotros en
  Cinema3DSHR (`prerender/armas/texturizar_arma.py`, materiales procedurales de Blender, sin texturas de terceros) a partir del GLB
  original del juego (commit `af6443c`, `assets/weapons/m4a1.glb`). Release `armas-texturas-v2` de Cinema3DSHR. Costo: 0 (Actions).

## Las 71 armas · texturas propias (0.85)
- `assets/weapons_tex/<id>_{color,normal,orm}.webp` y las pieles `assets/lined/weapons_skin/<id>.scn`: horneadas por nosotros en Cinema3DSHR
  (`prerender/armas/texturizar_arma.py`, materiales procedurales, sin texturas de terceros) a partir de los GLB originales del juego
  (commit `af6443c`). Release `armas-texturas-v3` de Cinema3DSHR. Costo: 0 (Actions).

### Personajes retopologizados y texturizados (20/12/2026) — retirados en la 0.99.12
Originales: los 6 GLB de Tripo3D + rig Mixamo (historial, commit `af6443c`, `assets/characters/<id>/<id>.glb`). Manos: `game/assets/characters/operator.fbx` de Operación Nexus (Black Veil), personaje Mixamo «Ch18», tomado sólo para leer (no se modificó ese repositorio). Rehechos y horneados en Cinema3DSHR (`prerender/personajes/`, Release `personajes-tex-v2`). En el juego: `assets/lined/characters/<id>.scn` + `assets/characters_tex/`.

### Agarre y cargadores por arma (20/12/2026)
`data/agarres.json`: datos derivados, calculados en el contenedor con `tools/agarre/ajustar_agarre.gd` a partir de las mallas de armas y personajes que ya están en el juego. Sin recursos externos nuevos, costo 0.

## Seis mapas nuevos, menú y modos (0.94 · 24/12/2026)
- **Mapas** (`assets/mapas/<id>/`): trazado y piezas propias (`tools/mapas/*.py`), nombres y carteles inventados. Horneados por nosotros en Cinema3DSHR
  (`prerender/mapas/`, flujo `hornear_mapas.yml`, Releases `mapas-<n>`). Costo: 0 (Actions).
- **Texturas, cielos y objetos** (sillas de ruedas, camas, barriles, cajas…): **Poly Haven**, licencia CC0; lista exacta de modelos en `tools/mapas/modelos.json`.
  Los originales quedan en Cinema3DSHR (`prerender/mapas/recursos/`); al juego sólo entra lo horneado y las texturas de detalle de 512 px.
- **Agua:** shader propio y liviano, con la misma idea que el de Black Veil (Operación Nexus); ese repositorio sólo se leyó.
- **Letra Barlow Condensed** (`systems/ui/fuentes/`): SIL Open Font License 1.1 (texto de la licencia al lado).
- **Íconos** (`systems/ui/iconos/*.svg`): propios, los genera `tools/ui/iconos.py`. **Fotos de armas** (`systems/ui/armas/`): capturas de nuestros modelos (`tools/ui/iconos_armas.gd`).
- **Fotos del menú** (`systems/ui/fotos/`): renders propios de los mapas (Cinema3DSHR) y capturas del laboratorio en el juego. Sin sonidos nuevos ni gasto de ElevenLabs o Tripo3D.

## Brazos de la 1.ª persona (0.96 · 24/12/2026)
- **Malla base de la mano y el antebrazo:** cuerpo base de **MakeHuman**, licencia **CC0** (`tools/brazos_1p/brazo_base.npz`, recortado con `extraer_base.py`).
- **Guante, manga, costuras, huesos y texturas:** propios, hechos por código (`tools/brazos_1p/crear_brazos.py`, `pintar_brazos.py`). Costo 0; sin Tripo3D ni ElevenLabs.
- **Agarres** (`data/agarres_1p.json`): calculados contra las mallas de armas que ya estaban en el juego (`resolver_agarre.py`, `resolver_objetos.py`).

## Sonidos (0.97 · 24/12/2026)
- **Todos de ElevenLabs** (efectos de sonido; autorizado por el dueño ese día): `assets/sonidos/`, 119 efectos y 5 ambientes. Pedidos en `tools/sfx/tomas_eleven.py` (varias tomas por sonido); selección, limpieza de graves y nivel en `tools/sfx/procesar_tomas.py`. Se eligieron por mediciones, no de oído.
- Reemplazan a los de `assets/sounds` con el mismo nombre (`systems/audio/c90_sonidos.gd`). Los viejos siguen dentro del paquete `personajes`: sacarlos obligaría a volver a bajar 178 MB.
- Gasto: `docs/audio/elevenlabs_ledger.jsonl`.

## NIGHTFALL (0.99 · 25/12/2026)
- **Edificio, muebles, plantas, autos y helicóptero:** propios, hechos por código (`tools/mapas/torre*.py`, `muebles.py`, `kit.py`) más modelos CC0 de Poly Haven anotados en `tools/mapas/modelos.json`. Horneado en Cinema3DSHR.
- **Piezas de armas, curación, granadas y objetos de valor:** propios (`tools/objetos/objetos.py`, `tools/objetos/piezas.py`; las siete miras y el láser de la 0.99.2, según fotos del dueño, sin copiar marcas). Telas: `tools/equipo/camuflajes.py`.
- **Cascos, chalecos, cinturones y mochilas de esa versión:** retirados en la 0.99.12 (`docs/EQUIPO_OLIVER.md`).
- **Sonidos `nf_*`:** ElevenLabs, 40 pedidos y 2312 créditos (`docs/audio/elevenlabs_ledger.jsonl`). Elegidos por mediciones, no de oído.
- **Pasos `paso_*` (0.99.3):** ElevenLabs, sesiones largas cortadas paso por paso (`tools/sfx/tomas_eleven.py` → `pasos.py`); 14.640 créditos entre lo usado y lo descartado, anotados en `docs/audio/elevenlabs_ledger.jsonl`. Elegidos con YAMNet (reconoce sonidos), no de oído. Los `step_*` de Nexus quedan en `assets/sounds` sólo como respaldo si falta el paquete de sonidos.
- **Disparos, impactos, cuerpos, balas que pasan y rebotes (0.99.4):** ElevenLabs, 6.684 créditos entre lo usado y lo descartado (`docs/audio/elevenlabs_ledger.jsonl`; quedaban 8.382). Pedidos en `tools/sfx/tomas_eleven.py`; mezcla en `tools/sfx/tiros.py`. Reemplazan a `tiro_*` (menos `tiro_lejos`), `impact_*` y `bullet_whoosh`. Los silenciados salen de los tiros sin silenciador. Elegidos con mediciones y YAMNet, no de oído.
- **Humo de impactos (0.99.5):** propio, simulado por código (`tools/fx/humo.py` → `assets/piezas/humo.png`; la niebla de sangre, 0.99.6, `humo.py sangre` → `niebla.png`; el humo espeso de la granada, 0.99.7, `humo.py nube` → `nube.png`). La idea de la estela en dos hebras viene de BLACK VEIL (`bv_vapor_trail.gd`, mismo autor), escrita de nuevo.
- **Medallas (0.99.8):** propias, hechas por código (`tools/medallas/medallas.py` → `systems/ui/medallas.webp`); el operador, la escopeta y la granada son normales sacadas de nuestros modelos (`tools/medallas/rel/`). Letra Barlow (OFL).
- **Láseres de escopeta y pistola (0.99.3):** propios (`tools/objetos/piezas.py`).
- **Dibujar por las puertas (0.99.9):** técnica y parche del dueño, de su PRUEBA NIGHTFALL en Operación Nexus (`docs/NIGHTFALL_TECNICAS_PARA_EV.md` de ese repositorio); acá está en `systems/torre/torre_visibles.gd`. No se modificó ese repositorio.
- **Torre amueblada (0.99.9):** muebles y objetos propios, hechos por código (`tools/mapas/vida.py`, `vestir.py` y `recetas.py`); la idea de qué lleva cada cuarto sale de mirar el EDIFICIO 01 y la PRUEBA NIGHTFALL del dueño en Operación Nexus (sólo lectura: no se copió ninguna malla ni imagen de ahí).
- **Agarre de pistolas (0.99.9):** poses propias, calculadas con colisión (`tools/agarre/`); las ocho fotos del dueño se usaron sólo para mirar.
- **MERIDIANO (0.99.10):** edificio, locales, estación y muebles propios, hechos por código (`tools/mapas/sectores.py`, `cochera.py`, `vida.py`, `torre_portada.py`) con los mismos modelos CC0 de Poly Haven de `tools/mapas/modelos.json`. Reusa las piezas de la torre, del EXPRESO 47 y de los otros mapas. Horneado en Cinema3DSHR.
- **Autos para escapar (0.99.10):** cinco modelos que entregó el dueño (dice que son mods suyos); al juego va sólo una versión rehecha, liviana y sin logos ni marcas. Los archivos originales y sus texturas no se suben a ningún repositorio porque adentro tienen piezas con nombres de otros juegos.
- **Motor de los autos (0.99.10):** sonido sintético, hecho por código en SimCars-Extreme del dueño (`tools/godot/make_engine_audio.py`); no se modificó ese repositorio.

## Oliver y su equipo (0.99.12 · 26/12/2026)
- **Operador, camisa, equipo, animaciones de cura y tiras de los guilli:** de Operación Nexus (`game/nightfall_lab` y `game/blackveil/tienda`, rama `claude/nexus-1-infiltration-mission-gpzymj`), del mismo dueño y a su pedido. Ese repositorio sólo se leyó.
- **Texturas de tela de esas piezas:** fotos de ambientCG (CC0), ya horneadas allá.
- **Mochila de Asalto y Travesía:** propias (`tools/oliver/mochilas.py`), armadas con el taller de Nexus; tejidos hechos por código. Horneadas en Cinema3DSHR. Costo: 0.
- **Cargadores de los bolsillos:** sacados de las armas de este juego (`tools/oliver/cargadores.gd`).
- **Botín y piezas del 27/12/2026:** cascos, protector de cuello, mochilas, 19 piezas de arma, camuflajes, íconos y sonido de alarma, propios y hechos por código. Retoque de texturas de armas: propio, sobre las horneadas.
