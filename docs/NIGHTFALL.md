# NIGHTFALL · la torre de extracción (0.99.9 · 26/12/2026)

El modo principal del juego: una torre nocturna de 4 a 30 plantas, contra rivales que hacen lo mismo que vos. Entrás por el estacionamiento, revisás, juntás dinero
y oro, y para quedártelo subís a la azotea y te vas en helicóptero. Si te bajan perdés lo que llevabas, salvo la caja de seguridad y el cinturón.

**Verificado** en este documento quiere decir *en el contenedor* (pruebas automáticas y fotos). **Nada de esto se midió todavía en el Z2356.**

## 1. La torre
* **Módulos, no pisos dibujados uno por uno.** Tres núcleos (escaleras, ascensores, hall, baños), diez alas (depósito, obra, club, clínica, oficinas, departamentos,
  hotel, datos, banco, presidencia), estacionamiento con búnker y azotea con helipuerto. `systems/torre/plan.gd` arma el edificio con una semilla: la misma semilla da
  siempre el mismo edificio (sirve para jugar en línea después).
* **Medidas:** 60 × 26 m por planta; 3,6 m de piso a piso; ala de 24 × 26 m. Un pasillo del núcleo une las dos alas: por ahí mismo se le puede enchufar otro edificio.
* **Se dibuja sólo tu piso** y la escalera que uses; en memoria están el tuyo, el de arriba y el de abajo. 30 plantas cuestan lo mismo que 4. Horneado a 50 px/m, WebP para
* **Y del piso, sólo lo que se alcanza a ver por las puertas** (0.99.9, `systems/torre/torre_visibles.gd`): desde el cuarto de la cámara se pasa de cuarto en cuarto por puertas abiertas, vidrios y pasos; el resto no se dibuja, ni los rivales a menos de 7 m que estén ahí. En el contenedor baja los dibujos del piso de 29,8 a 13,9 sin cambiar la imagen. Con una puerta viva nueva no hay que hacer nada: sale de `vivas` y `accesos` del módulo. **Medir en el teléfono:** AJUSTES › IMAGEN › MEDIR LA TORRE (`systems/core/medir.gd`).
  la descarga y textura comprimida para la GPU. Sin luces ni sombras de Godot. Afuera, una mini ciudad liviana: dos imágenes (pisos bajos y altos).
* **Luz:** cada ambiente está horneado prendido y apagado; el juego elige y mezcla. Llaves de luz en las paredes, tubos que fallan, cortes, luz de emergencia. Lo vivo (personas,
  armas, puertas, cosas del piso) toma el color del ambiente en el que está (`luz_viva.gd`): **a oscuras te ven menos de verdad**, y vos a ellos.
* **Ascensor** rápido pero delata (campana al llegar, que oyen todos); escalera más lenta y callada. **Vidrios** (`vidrios.gd`): se rajan, se rompen con tiros, culatazos o explosiones, y los
  pedazos crujen al pisarlos. Roto un vidrio interior, se salta por el hueco. Las ventanas a la calle nunca dejan salir.
* **Dos cuartos con tarjeta:** la bóveda del banco y el búnker del estacionamiento. La tarjeta aparece en un mueble de otro piso: hay que decidir si vale la pena volver a bajar.

## 2. Contratos (`plan.gd CONTRATOS`)
| Nivel | Contrato | Plantas | Rivales | Minutos | Botín |
|---|---|---|---|---|---|
| 1 | RECONOCIMIENTO | 4 | 7 | 12 | ×1,0 |
| 5 | INCURSIÓN | 8 | 10 | 16 | ×1,25 |
| 10 | ASALTO | 12 | 13 | 20 | ×1,5 |
| 15 | TORRE MEDIA | 18 | 15 | 24 | ×1,8 |
| 20 | TORRE ALTA | 24 | 17 | 28 | ×2,1 |
| 25 | NIGHTFALL TOTAL | 30 | 18 | 34 | ×2,5 |

Los rivales no entran todos juntos: algo más de la mitad ya anda adentro, otros entran con vos por la otra punta y el resto llega repartido. A medida que se van o caen entra gente nueva, hasta otro tanto en total.

## 3. Los rivales (`systems/ai/bot_humano.gd`, `systems/ai/rivales.gd`)
* **Hacen lo que harías vos:** revisan muebles, se llevan lo que vale, cambian el arma si encuentran una mejor, se curan, llaman el ascensor, prenden y apagan luces, escuchan pasos y puertas de
  su piso y de los de al lado, y cuando les alcanza lo que juntaron suben y se extraen.
* **Ocho personalidades** (agresivo, táctico, prudente, oculto, saqueador, fantasma, emboscador, corredor) con desvío propio: dos agresivos no juegan igual. 
* **Escuadras** (`escuadra.gd`): solos o de a 2, 3 y 4 al azar, con un jefe. Estilos: a saco (rápido y juntos), táctica (se apilan en la puerta, cortan el pastel, cada uno a su esquina, uno cubre mientras otro
  revisa) y emboscada (esperan en la escalera o al que vuelve cargado). Si el jefe cae, manda otro.
* **Riesgo** (`riesgo.gd`): comparan gente, armas, protección, vida, balas y lo que llevan encima; con eso pelean, rodean, esperan o se van corriendo.
* **Niveles de equipo** (`equipado.gd`): nuevo, principiante, normal, veterano y chetado, siempre con cosas de la tienda y combinadas entre sí. El nivel cambia también la puntería, el ojo para el riesgo y la técnica (el nuevo
  entra a los cuartos sin cortar el pastel). Siempre hay un nuevo, que se va armando con lo que encuentra. Los contratos altos traen más veteranos. `PESO`, `G` y `ROL` son las tablas para balancear.
* **Pelean con esquina:** se agachan, asoman el cuerpo, tiran y se esconden; se retiran, escuchan un momento y siguen; el fantasma tira una granada y desaparece.
* **Emboscador en la azotea:** a lo sumo uno por incursión y sólo desde los contratos de 8 plantas.
* **Los que no ves se simulan** (caminan, revisan, pelean y se extraen sin costo de dibujo, y se calculan de 1 a 8 veces por segundo según lo cerca que estén). Al acercarte ya están donde tenían que estar, con lo que juntaron, sus heridas y las balas que les quedan.
* **Son siempre los mismos** (`systems/ai/padron.gd`): entre 60 y 180 rivales fijos en tu teléfono, con nombre, nivel, experiencia, bajas, muertes e historial. El que cae no vuelve en esa incursión, pero sí en otra. Al morir ves quién fue, su nivel y cuántas veces te bajó.
* **El Director** (`systems/modes/director.gd`, `docs/DIRECTOR.md`) reparte grupos, actividades y cruces sin usar dónde estás.
* **Dificultad que se acomoda:** si una clase de rival te mata seguido, aparece menos y con menos filo; si extraés, vuelve de a poco. Nunca se te avisa.
* **Nombres:** apodos armados con 14 estilos; cada uno queda para siempre en la ficha de su dueño y no se repite.

## 4. Botín y tentación
* 32 clases de mueble revisables (`data/torre.json`), con su tiempo, su sonido y sus probabilidades según la altura. Los pisos altos y los contratos grandes traen mejores cosas.
* **Sucesos** (`systems/modes/sucesos.gd`), nunca dos partidas iguales: valijas con dinero que todos ven caer, alarmas, ascensor fuera de servicio, cortes de luz, teléfonos.
* **La voz se corre:** tres marcas al lado del dinero. Cuanto más vale lo que llevás, más seguido alguien sabe por dónde andás. A oscuras, agachado y en silencio, te pierden.
* **El día de la torre y el pedido del día** (`systems/modes/dia.gd`): diez días distintos y quince pedidos. Los puede mandar el servidor; sin red salen de la fecha (`docs/ONLINE.md`).
* **El lugar del día** (`dia.gd › LUGARES`, `DONDE`; `botin.gd › destacar`): qué clase de equipo hay hoy y en qué parte. Lo dice la tarjeta al entrar (`systems/ui/anuncio.gd`). Un lugar nuevo = su id en `DONDE` y su foto en `anuncio.gd › FOTO`; después, `tests/catalogo.tscn -- escribir` y subir el catálogo. Prueba: `tests/anuncio.tscn`.
* **Lo premium está en los rivales** (0.99.37), no en los cajones: en los muebles comunes la suerte vale un tercio y no sale nada de nivel 5 para arriba. Lo bueno, en caídos, cajas de armas, fuertes, militares, bóvedas y el lugar del día.

## 5. Lo que llevás (`systems/inventory/rejilla.gd`, `systems/torre/llevar.gd`)
* **Se prepara antes de entrar** (0.99.7): contrato → PREPARAR EQUIPO (se toca el arma o la prenda y ahí está todo lo de eso) → LISTO → avisos con botón para corregir → adentro. `stash_screen.gd`, `cargadores_ui.gd`, `avisos_salida.gd`.
* **Cargadores** (`cargadores.gd`, `mis_cargadores.gd`; 0.99.29): cada uno es un objeto de una casilla, `carg:<calibre>:<arma>:<bala>[:a|t|r]` (ampliado, tambor, con tirador), con las balas que tenga; vacío sigue existiendo. El puesto en el arma también es uno: se saca, se vacía y se cambia, y él dice cuántos tiros carga.
  **Todo se hace en la hoja del arma** (0.99.35): AGREGAR (ponerse uno guardado o comprar varios, que van derecho al chaleco) → a la derecha, con qué bala llenarlos; si faltan balas, el mismo botón las compra y los llena. Sin tocar ninguno, a todos; tocando uno, a ése.
  **En el chaleco o el cinturón, RECARGAR los usa; en la mochila no.** Al llenarlos, las balas salen del alijo (o de las sueltas, en la torre) y al vaciarlos vuelven. Escopetas de tubo y revólveres llevan cartucheras de 12 y cargan de a uno.
* Rejilla con tamaños reales: fusil 3×2, pistola y piezas más chicas, casco 2×2, maletín 3×2. **Cinturón** 4/5/6 casillas (curación y granadas), **chaleco** 6/8/10/12, **mochila** 16/20/30/36,
  **caja de seguridad** 2×2 (cualquier cosa menos armas y equipo; no se pierde nunca). No se puede salir con todas las armas del edificio: ocupan.
* Lo del cinturón y el chaleco se usa enseguida; lo de la mochila tarda 1,2 s más. Lo que se saca del alijo se arriesga; lo que se extrae va al alijo, se vende o se cambia (trueque).

## 6. Protección real por lado del cuerpo (`systems/actor/proteccion.gd`, 0.99.23)
**Una cuenta para vos y para ellos.** La bala tiene una **fuerza** (calibre + punta, más a quemarropa y menos cuanto más lejos) y la pieza una **clase** y una vida:
* fuerza ≤ clase → **la frena**;
* hasta 1,35 más → una pieza sana (60 % de su vida o más) la frena **una vez** y queda rota o en las últimas;
* más que eso, o la pieza ya gastada → **pasa**.

**Lo que frena** duele, saca unos puntos de vida y nunca mata ni abre herida. En lo duro la bala sale desviada (`c90_shots._desvia`: estela, rebote y marca en la pared; no lastima a otros); en la tela queda adentro.
**No va ninguna marca ni escudo en la pantalla** (dueño, 28/12/2026): se oye en qué pegó, el cuerpo reacciona y al jugador se le enrojece la orilla (`golpes_hud.gd`).

| Pieza | Qué cubre | Qué queda afuera |
|---|---|---|
| Casco | la copa; el de asalto, la mandíbula; el Fortaleza, la cara con su visera | la cara. Los sombreros y pasamontañas no frenan nada |
| Careta (casco de rieles) | de la nariz para abajo; la Cúpula, también los ojos, con un vidrio más flojo | los ojos |
| Cuello | toda la vuelta; el Collarín deja la nuca | |
| Chaleco | placa delantera y trasera, cada una con su vida; la panza menos que el pecho | costados (sólo tela, salvo Muralla y OBSIDIANA) y axilas |
| Cubre ingle | la pelvis de frente; Alas, el arranque de los muslos; Faldón, hasta medio muslo | brazos y piernas |

**Medido (0.99.23): balazos hasta caer**, con tiros de verdad en el contenedor (`tests/proteccion.tscn`); los medios son promedios.
«Básico» = casco y chaleco de nivel 1 y 2 (`helmet_1`, `vest_2`). «Completo» = casco táctico, careta Yunque, Gola Muralla, chaleco Muralla y Faldón.

| Sin nada / básico / completo | Pecho | Cabeza | Boca | Cuello | Panza | Ingle |
|---|---|---|---|---|---|---|
| .45 a 8 m | 3 / 8,5 / 12 | 1 / 4 / 6 | 1 / 1 / 4,5 | 1 / 1 / 6 | 3 / 3 / 8 | 3 / 3 / 8 |
| M4 a 6 m | 3 / 5 / 10 | 1 / 2 / 2 | 1 / 1 / 2,5 | 1 / 1 / 4 | 3 / 3 / 5 | 3 / 3 / 5 |
| AK-47 a 10 m | 3 / 4 / 8 | 1 / 2 / 2 | 1 / 1 / 2 | 1 / 1 / 3 | 3 / 3 / 4 | 3 / 3 / 4 |
| SCAR-H a 15 m | 2 / 3,5 / 5 | 1 / 1 / 2 | 1 / 1 / 2 | 1 / 1 / 2 | 2 / 2 / 3 | 2 / 2 / 3 |
| Francotirador a 40 m | 2 / 3 / 4 | 1 / 1 / 2 | 1 / 1 / 2 | 1 / 1 / 2 | 2 / 2 / 3 | 2 / 2 / 3 |

De lejos rinde más: M4 a 40 m contra el equipo completo, 11 al pecho, 3 a la cabeza y 4 a la boca. A los ojos, uno siempre alcanza, salvo con la Cúpula o la visera.

**Qué dice la tienda** (`frena_ui.gd`): por cada bala, FRENA, FRENA desde tantos metros, UN TIRO o PASA; sale de `proteccion.contra`, la misma cuenta del disparo (la prueba lo compara).

**Los rivales** (`equipado.gd`, `bot_tactico.gd`, `bot_humano.gd`): entran con protección según su nivel; `falta()` los hace seguir buscando algo mejor en muebles y cuerpos; al que le frenan de 2 a 6 tiros se aviva y apunta a las piernas o a la cara (`_adonde`).

## 7. Curarse (`systems/actor/curar.gd`)
**Frenan la pérdida y dejan la vida donde está:** venda (todos los sangrados menos el cuello) y torniquete (el peor de un brazo o una pierna; ese miembro no vuelve a sangrar hasta operarlo).
**Suben la vida:** inyección de vida, botiquín (100 puntos: sangrados y vida) y kit quirúrgico (también huesos y cuello). Aparte: analgésico (60 s sin renguear),
adrenalina, estamina y placa de repuesto. **El cuello** sangra siempre y sólo lo cierra el kit quirúrgico: sin operar, menos de un minuto; con una venda apretada, unos dos y medio. Cada uno tarda lo suyo.
**Moverse** (0.99.38): inyección y pastillas no frenan; con venda o torniquete se camina (la pierna, a 0,8 m/s; el resto, a 2); botiquín, kit quirúrgico y placa son de rodillas y se cortan soltando y empujando el joystick. El gatillo corta todo.
**En 1.ª persona** se ve la herida que se cura (`systems/actor/cura_1p.gd`): brazo, pecho o pierna, cada una con sus movimientos.

## 8. Armas, piezas y munición
* **Rieles** (0.99.25, armas largas; reglas en `systems/actor/rieles.gd`, medidas en `montajes.json › rl`): primero se elige el riel y después qué va.

| Riel | Qué entra | Cómo se usa |
|---|---|---|
| ARRIBA | cualquier mira; la lupa detrás de una sin aumento | apuntando |
| SOBRE LA MIRA (la trae la mira con aumento) | mira chica o láser chico | botón 2.ª MIRA |
| 45° DERECHA | mira chica en placa | 2.ª MIRA: el fusil se inclina a la izquierda |
| 45° IZQUIERDA | mira chica en placa | 2.ª MIRA: cambia al hombro izquierdo |
| COSTADO IZQ. · COSTADO DER. | láser o linterna | botones LÁSER y LINTERNA |
| ABAJO | manopla; delante de la mano, láser o linterna | ídem |

  Con una mira de 45° en uso el hombro queda fijo: te inclinás a los dos lados sin perderla (0.99.26). La segunda mira es sólo de la 1.ª persona: en 3.ª se apunta siempre con la principal y el láser (0.99.27).
  Una sola segunda mira, una cosa por costado, y lo que alumbra siempre delante de la mano y con el haz libre. El lugar viaja en la pieza como `rieles = "lugar.riel.paso,…"` (paso en centímetros, negativo adelante); sin eso, va donde fue siempre.
  **Quien recorra las piezas de un arma usa `PZ.puestas(pz)`**, que saltea ese campo. Interfaz: `systems/ui/rieles_ui.gd`. Prueba: `tests/rieles`; fotos: `tests/rieles_ui_shots.tscn -- <carpeta> armeria|hoja|mira|juego1|juego3 [arma]`.
* **Clase NEGRA (nivel 6):** no se vende. `botin.negro()` decide cuándo cae; un rival de los más equipados la lleva cada tanto (`equipado.gd`).
* **50 piezas y la edición negra** (`data/piezas.json`): 17 miras y 2 segundas miras (abajo); 8 de boca, 3 cañones, 7 de abajo, 4 láseres, 2 linternas,
  4 culatas y, como objetos aparte, el cargador ampliado, el tambor y el de tirador. El lugar en cada una de las 71 armas se midió sobre la malla (`data/montajes.json`) y toman el tono del metal de esa arma. El tambor **reemplaza** al cargador.
* **Miras** (campos en el `_doc` de `piezas.json`; cómo se dibujan, `docs/PRIMERA_PERSONA.md`): sin aumento — mecánicas, mini RMR, tubo, compacta 25 mm, micro solar, reflex abierta, holográfica, panorámica HUD;
  con el aumento en la lente — prismática 4×, variable 1-6×, doble 3× con punto rojo, balística 5× con telémetro, nocturna y térmica; a pantalla completa — la larga, sólo en los nueve de precisión.
* **Láser** (0.99.3): se compra o se encuentra, uno por tipo de arma — fusil, subfusil, escopeta y pistola —, con el rayo rojo o verde a elección (0.99.4). Los de precisión y los revólveres no llevan. Sale del aparato, no del caño, y no cambia de lado con el hombro. Sin láser, una marca chica que se elige en AJUSTES › CÁMARA.
* **Cada arma tiene sus piezas** (0.99.5). La que se compra o se pone en un arma queda de esa arma: se saca y se vuelve a poner gratis, pero otra no la usa. Una pieza encontrada llega suelta y se elige en qué arma se pone, una sola vez. Vender o perder el arma se lleva las suyas (perderla en la torre, sólo las que tenía puestas).
* **Munición de fusil, pistola y subfusil** (daño contra la estándar): trazante ×1, trazo rojo; punta hueca ×1,3, más sangrado, floja contra placa; flor ×1,55, quiebra hueso, peor contra placa; incendiaria ×1,1 y quema 15 en 3 s; perforante ×1,12, vence placas y atraviesa puertas, madera, durlock y chapa (con fusil, paredes finas). Las puertas blindadas no las atraviesa ninguna.
* **Cartuchos del 12**, con la escopeta de corredera de ejemplo (cada una de las ocho tiene sus cifras):

  | Cartucho | Qué hace | Alcance |
  |---|---|---|
  | Postas | 8 bolas de 14; se abre | 15 m |
  | Balón | un plomo de 70 | 45 m |
  | Dardos | 20 de 5, juntos; pasan chaleco liviano y casco | 24 m |
  | Aliento de dragón | 8 de 8 y quema 36 en 4 s aunque haya chaleco | 10 m |
  | Balón perforante | un plomo de acero de 50; vence placas, atraviesa puertas y tabiques | 60 m |
  | Explosiva | 36 y revienta: hasta 62 a 2,2 m a la redonda, vos incluido | 45 m |
* **La munición se paga sólo acá.** En los otros modos es gratis y con tope por vida (`docs/MAPAS_Y_MODOS.md` §3).
* **Granadas:** salen de la mano en el cuadro en que la animación la suelta.
* **Telas:** 22 camuflajes, cada prenda con el suyo (se toca la prenda; `systems/ui/colores_ui.gd`), para traje, chaleco, casco, mochila y cinturón; algunos ayudan a que tarden más en verte en ciertos lugares.

## 9. Se asoma solo (`systems/core/c90_game.gd`)
Dos o tres pasos lentos de costado y el operador se inclina para ese lado; con una esquina al lado, con uno alcanza. No lo hace al avanzar ni corriendo. Se puede inclinar a mano como siempre.
**A cubierto** (3.ª persona, `systems/actor/cubierta.gd`): contra una pared, agachado o quieto de pie, le da la espalda y camina de costado con el arma baja; ahí sólo se inclina en una esquina. Fotos: `tests/cubierta_shots.tscn`.

## 10. Cómo se hace o se cambia un módulo
1. `cd tools/mapas && python3 torre.py [módulo…]` → `assets/mapas/nf_<módulo>/mapa.json`. Los muebles salen de `muebles.py`, `kit.py` y `modelos.json`.
2. `python3 tools/mapas/validar.py nf_<módulo> --nav` → 0 fallas (nada tapa un paso, escala real, cupo). `nf_puertas` y `nf_heli` no se caminan: 2 fallas esperadas en `nf_puertas`.
3. Copiar el `mapa.json` a `Cinema3DSHR/prerender/mapas/datos/`, anotarlo en `orden.json` y subir: `hornear_mapas.yml` deja una Release `mapas-<n>`. **Nunca Cycles en el contenedor.**
4. `cd tools/mapas && python3 torre_juego.py` (datos livianos) y `python3 tools/mapas/preparar_torre.py <carpeta con nf_*.tar> [módulo…]` (texturas y tonos).
5. `godot --headless --path . --import` y mirar: `tests/torre_shots.tscn -- <carpeta> <módulo>`.

**Antes de dar por bueno un módulo:** recorrerlo mirando de cerca los muebles nuevos. El horneado descarta lo que cree que nadie ve y se equivoca con (1) piezas con las caras hacia adentro (tornos acostados: ruedas) y
(2) caras grandes tapadas justo en el centro y las puntas (trompa del auto): darles una pieza propia en la parte que se ve. `preparar_torre.py` saca además las caras enterradas (`enterradas.py`).

## 11. Pruebas
`tests/torre` (edificio y caminos) · `tests/escuadras.tscn -- <semilla>` (juntarse, puerta, esquinas, emboscada; `--fixed-fps 30`) · `tests/grados` (qué equipo trae cada nivel) · `tests/incursion.tscn -- <plantas> <segundos> <quieto|juega> <semilla>` (una incursión entera) · `tests/sucesos` · `tests/vidrios` · `tests/llevar` · `tests/curar` ·
`tests/proteccion` · `tests/preparar` (contrato → equipo → avisos → adentro) · `tests/piezas` · `tests/granada` · `tests/asomarse` · `tools/test_mapas.sh nightfall` (la descarga). Fotos: `tests/torre_shots`, `tests/alijo`, `tests/tienda_fotos`, `tests/armeria_shots`.

## 12. Qué falta
Medir en el Z2356 (cuadros por segundo, memoria, carga entre pisos) · ajustar precios y botín con partidas reales · segundo edificio unido por
el pasillo · tráiler · jugar con gente de verdad.

## 13. Encargos, refugio, equipo prestado e informe
* **Encargos** (`data/encargos.json`): agregar uno es agregar un renglón. `pide`: revisar (que, n) · cuerpo · baja (clase, lejos, cabeza) · piso · lugar (en) · cura (que) · traer (id, n; con `en`, se esconde en esos sectores) ·
  salir (como, limpio, valor, contrato). Retrato de una persona, cuando lo haya: `systems/ui/fotos/<nombre>.webp` y `"foto": "<nombre>"` en `gente`.
* **Refugio** (`data/refugio.json` lo que cuesta y se lee; `refugio.gd` los números).
* **Prestado**: `Profile.selected["prestado"]` guarda lo propio; `prestado.gd › sacar` lo devuelve y se puede llamar siempre.
* **Informe**: `informe.gd › anotar` escucha `damaged` del jugador; `armar` elige un solo consejo.

## Habilidades, especialidades y promedio (0.99.17)
* **0.99.37:** correr a fondo es el joystick pasado del borde (`touch_stick.gd › pasado` → `c90_actor._cansa`); VELOZ no tiene botón. El RADAR se dibuja en el mapa chico (`sentidos_hud.gd › radar`). **Nunca preguntar `actor.visible` para saber si alguien está:** lo apaga la cámara con los que no ves. Prueba `tests/habilidades.tscn`; fotos `tests/especial_shots.tscn`. La foto de cada una (0.99.38): `systems/ui/fotos/op_*.webp`.
Lo que mejora el operador (`docs/CHANGELOG.md` 0.99.17) vale acá y en las partidas rápidas. En la extracción la especialidad MÉDICO cierra hemorragias pero no sube la vida, y CARGA da más experiencia por salir con la mochila llena. El nivel de los
rivales sale del promedio de bajas en extracción; el de las rápidas no lo toca.
