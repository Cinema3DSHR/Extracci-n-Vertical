# Registro de cambios

## 0.99.49 Oscuridad de verdad, seis voces y miras con carga (31/12/2026)
Dueño: «cuando apagamos la luz se ve muy claro, es al pedo usar visión nocturna», «el nivel 3 para los lugares más oscuros y el nivel 2 para los que tienen un poco de luz» y «en las partidas rápidas la térmica se descarga y hay que esperar que cargue».
- **Oscuridad**: sin corriente, nivel 3 (sólo se adivinan los bultos); un cuarto apagado o con luz de emergencia, nivel 2; lo prendido, igual. Sale del color de «apagado» que ya leía el sombreado (`torre_map.gd › APAGADO, EMERGENCIA, NEGRO`): sin render y sin costo. La sangre y el vidrio de la mira ya no brillan a oscuras.
- **Miras térmica y nocturna en partidas rápidas**: 20 s de uso y 30 s para llenarse; vacías, son una mira con aumento común (`c90_vista.gd › USO, CARGA`). En la campaña y en la extracción no se gastan.
- **Mercenarios de México, Brasil y Chile**: 122 grabaciones y 72 avisos con lugar. La escena del brasileño y el argentino, en la puerta del archivo.
- Contenedor: 24 pruebas generales, campaña y `tests/pila.tscn`, 0 fallas. Sin medir en el teléfono.

## 0.99.48 Alex va con vos, voces nuevas y menú de campaña (31/12/2026)
Dueño: «no únicamente él me siga, sino que él vaya conmigo… él debe buscar ocultarse, si él ve enemigo, él me informa», «insultos… a lo lejos también», «poné un menú mejorcito» y «ellos bajan saltando con los dos pies».
- **Alex avanza a la par**, de reparo en reparo, y se mueve más sereno. Informa sólo lo que ve. Si para juntarse tiene que cruzar a la vista, te pide que lo cubras.
- **Se reparten**: «¿Izquierda o derecha?», tomás uno y él va por el otro. Si errás, él baja al suyo igual.
- **Puertas con gente**: «¿Entramos o lo dejamos?». Te arrimás o te alejás.
- **222 grabaciones nuevas y 108 avisos con lugar** (4.442 créditos con las muestras). Insultos de España y Argentina, charlas de a dos, apodos. La voz va con el que habla y se corta si cae.
- **Menú de la campaña**: capítulos y pasos con foto, volver a entrar por cualquier paso al que llegaste y tu mejor vez.
- **Avión**: bajan la rampa caminando. Era la animación de escalera.
- **Voces más livianas**: las mismas grabaciones pesan 34 % menos (`docs/VOCES_CAMPANIA.md`).
- Contenedor: 24 pruebas generales y los modos de la campaña, 0 fallas. Sin medir en el teléfono.

## 0.99.47 Alex te sigue el ritmo (31/12/2026)
Dueño: «es muy torpe… tengo que esperar porque él decide ir lento siempre… debe seguirme mi ritmo como se hace en CQB».
- **El ritmo lo ponés vos**: Alex corre si corrés, camina si caminás y se agacha sólo si te agachás, siempre un paso atrás.
- **Puertas**: abrís cuando querés, sin esperarlo; entra detrás y toma el otro costado. Si le apuntás a una puerta de lejos, la abre él. No se queda parado en el marco.
- Mira lo que vos no mirás, se inclina en las esquinas y dejó de pedirte que esperes o vayas despacio.
- Contenedor: a la velocidad del jugador en los cinco ritmos, entre 1,3 y 3,0 m (`docs/CAMPANIA.md`). Sin medir en el teléfono.

## 0.99.46 TREN DE CARGA y CONFLICTO (31/12/2026)
Dueño: «un tren que se mueve… grande, ancho, con obstáculos y modular… jugable cientos de veces», «reducilo y renderizalo con una sola imagen» y «metería 10 vagones para este modo. A los caídos se les puede revivir, hay médicos y se puede elegir… botón de pedir médico… hay quienes dan municiones».
- **TREN DE CARGA XL** en OPERACIONES: ocho tipos de vagón, 30 formaciones que se sortean, de 4 a 10 vagones, una sola imagen para todo (`docs/mapas/TREN_CARGA.md`).
- **Túnel en movimiento** y lámparas que barren los vagones de luz, sin luces del motor.
- **Modo CONFLICTO** (10 vagones): los dos equipos atacan, el frente avanza, se elige el vagón donde volver viendo rojos y azules, se levanta a los caídos y se pide médico o balas.
- Contenedor: 12,8 mil triángulos el tren de 8 vagones, una imagen de 4096 × 4064, descarga de 11,6 MB. 243 partidas entre bots (`docs/MAPAS_Y_MODOS.md`). Sin medir en el teléfono.
- El tren también se juega en TOMA (4 a 8 vagones), VAGONES (5 y 7) y DUELO. En TOMA, con más de cinco sectores, la defensa arranca adelantada.

## 0.99.45 Sección EXTRA (31/12/2026)
Dueño: «el terreno baldío no es operaciones porque no tiene nada que ver con una operación… debería estar en extra. Operaciones van a ser mapas temáticos y que se necesite hacer algo: atacar, defender, meter la bomba».
- PARTIDAS RÁPIDAS tiene un tercer mundo, **EXTRA**, para los mapas genéricos: hoy, TERRENO BALDÍO. Si no hay ninguno en la lista, no se muestra. No hace falta volver a bajar el mapa.
- **OPERACIONES** queda sólo para mapas con misión. El mundo sale de `grupo` en los datos del mapa; un mapa suelto sin `grupo` cae en EXTRA.

## 0.99.44 Terreno baldío con foto real (31/12/2026)
Dueño: «va muy bien ese mapa… ¿podríamos hacer una textura más real sin subir su consumo?».
- **Cerco, pilas y suelo renderizados en Blender** (Cinema3DSHR, 96 caras entre 60 máquinas, `prerender/baldio`): bloques con junta, verdín y salitre; tablones de pino con listones y zunchos; tierra con la sombra del pasto. Todo en un atlas de 4096 × 3600: una malla de 192 triángulos y un solo material.
- **Pasto con fotos de hojas de verdad** (`h/hoja.webp`, Poly Haven, CC0), opacas, sobre los mismos triángulos: 45 la mata cercana (15 hojas de 3) y 5 la lejana (5 manojos de 1).
- `mapa_armado.gd` lee «caras» + «foto»; `pastizal.gd` lee «hoja». El mapa pide `"motor": 2`: los juegos sin actualizar no lo muestran.
- Los mapas sueltos viajan comprimidos (`.pckz`), como MERIDIANO.
- Contenedor, sin placa: 112–130 mil triángulos (antes 111–129) y 56–69 ms por cuadro (antes 50–58; varía según la corrida). Sin medir en el teléfono.

## 0.99.43 Terreno baldío y mapas sueltos (31/12/2026)
Dueño: «cerramos un terreno baldío… con pastizales altos… que oculte a los operadores», «¿es buena idea hacer unas partes bajas hasta la cintura?» y «tenés que dejar armado para meter mapas sin tocar el código ni esperar que GitHub lance todo de nuevo».
- **Mapas sueltos** (`docs/MAPAS_SUELTOS.md`): el juego lee `mapas_sueltos/lista.json` del repositorio al abrirse y al entrar a PARTIDAS RÁPIDAS. Lo que esté ahí aparece en OPERACIONES con su foto y su botón BAJAR MAPA. Un mapa nuevo ya no pide código, APK ni Actions.
- **TERRENO BALDÍO**, el primero: 36 × 24 m, cerco de bloques, 10 pilas finas de tablones atravesadas a las bases, pasto más alto que el operador y claros a la cintura.
- **Pastizal** (`systems/map/pastizal.gd`): una mata repetida por instancias; se abre por donde pasa cada uno, vuelve sola en unos 2 s y suena al rozarla (sonido hecho con cuentas, sin gastar créditos).
- **El pasto también tapa a los rivales:** no ven un cuerpo a través de más de 3,2 m de pasto (un poco más si se mueve), y las reapariciones lo cuentan como reparo.
- Verificado en el contenedor (`tools/test_sueltos.sh`, partidas de `ficha.py`). Sin medir en el teléfono.

## 0.99.42 Mira térmica en la campaña (30/12/2026)
Dueño: «estaría faltando que metas la mira térmica, es muy buena esa».
- **El fusil de la misión lleva la térmica 3×** (la misma `mira_term` de la tienda) con el punto rojo encima. El botón 2.ª MIRA cambia entre las dos.
- **Con una térmica o una nocturna, el punto rojo entra solo recién a menos de 4,5 m** (antes 11: en los cuartos no se llegaba a usar). Vale en todo el juego (`piezas.gd › CERCA_VE`).
- **Puertas a oscuras:** se veían blancas, como iluminadas; ahora siguen la luz del cuarto. Con el visor se tiñen de verde.
- **Con el visor puesto,** los brazos y el arma propia también se ven en verde.
- **La actualización ya no se pierde.** Dueño: «se bajaron los 20 MB y no hay nada, inclusive desapareció OPERACIONES». Si el teléfono mataba el juego en los primeros 15 s, el lanzador descartaba el código nuevo y volvía al de la APK. Ahora se da por bueno con el menú 2 s a la vista (`main.gd › _dar_por_buena`), y si alguna vez se descarta uno, el menú dice por qué con lo que guardó Android. Reproducido con la APK 511 y los paquetes publicados; qué cerró el juego en su teléfono no se sabe.
- **Queda en el lanzador (pide APK nueva):** una marca vieja descarta también una actualización recién bajada (`boot.gd › _go`).
- Fotos: `tests/campania_shots.tscn -- <carpeta> 2` (7 y 8). Verificado en el contenedor; sin medir en el teléfono.

## 0.99.41 CAMPAÑA: capítulo 1, La estación (30/12/2026)
Dueño: «te lo voy a dejar libertad creativa… debe haber muchos guardias… que sea difícil pasarlo, pero que se pueda»; «el jugador va a querer hacer algo y el npc anticipa y nos calma». Todo en `docs/CAMPANIA.md`.
- **Misión guiada y callada** en MERIDIANO, con seis puntos de control: estación, cocheras, tablero de la luz, sala de datos, armería y muelles. Puerta nueva en la portada.
- **Alex** va con vos: se cubre, hace el relevo en las puertas, se adelanta a lo que estás por hacer («No. Espera», «Ahora»), y si son dos elige al otro y tira cuando tirás vos. Se levantan uno al otro.
- **Mercenarios por tramos** (15 cuerpos, 7 animados): sospechan de a poco, charlan, investigan, encuentran cuerpos y extrañan al que no contesta. Si uno termina de gritar, vienen refuerzos.
- **Apertura en el avión:** Bruno y Dante caminan a la rampa y saltan. Se saltea tocando.
- **Láser infrarrojo** que se ve sólo con el visor, botín en los cuerpos, tren que tapa el tiro y zumbido de tensión.
- **300 frases** (ElevenLabs, 5.176 créditos) en un paquete propio, «voces» (unos 7 MB).
- Se entra con equipo de la misión; lo del jugador queda guardado y vuelve igual.
- **Verificado en el contenedor:** ver la lista en `docs/CAMPANIA.md › Probar`. Sin medir en el teléfono.

## 0.99.40 Avión con luz nueva y TREPAR arreglado (30/12/2026)
- **Avión:** segundo horneado (tanda 44: relleno 0,25, exposición 1,6, 86 zonas a 100 px/m, 8 rebotes). Se ven las chapas del piso, el techo y los cajones; mismo atlas único y mismos 3.499 triángulos. Fotos del menú nuevas. Verificado: las nubes corren hacia la cola.
- **TREPAR ya no hunde al operador en el piso** (captura del dueño, EXPRESO 47): `c90_actor.gd › vault_window` caía siempre a la altura de salida, y desde las vías (1,4 m más abajo) quedaba adentro del andén. Ahora busca el piso real del otro lado, sube primero y pasa después, y si el cuerpo no entra parado no trepa. Prueba nueva `tests/trepar.tscn`: antes 20 hundidas de 60 en EXPRESO 47.

## 0.99.39 Avión de carga: atacar y defender en pleno vuelo, dos mundos en el menú y música (30/12/2026)
Dueño: «quiero separar mis mapas contra los mapas de la torre… un avión de carga súper grande… un grupo ataca, toma punto A, B, C y ahí puede tomar la cabina… se puede jugar como atacante o como defensores… que se vea para abajo, se vea el cielo, se vean nubes, como que estamos volando… poner ruido de un avión, y que las luces rojas titilen… o giren».
- **Menú:** PARTIDAS RÁPIDAS empieza por dos mundos: OPERACIONES (mapas propios; hoy el avión) y MERIDIANO (los 18 de la torre, como siempre). `elegir_partida.gd`, `opciones_partida.gd › mundos`.
- **Mapa AVIÓN DE CARGA:** bodega de 46 × 18 m, rampa abierta y cabina. Horneado en 54 zonas a 150 px/m con 8 rebotes y pasado a **un solo atlas a 50 px/m**: 3.499 triángulos, unos 10 MB en la placa (ETC2). Se baja aparte (paquete `mapa_avion`, desde su tarjeta).
- **Modo TOMA** (`reglas/toma.gd`): sectores en orden, refuerzos para el que ataca, reaparición por sectores; se elige bando, de 2 a 8 por equipo. Reglas completas en `docs/MAPAS_Y_MODOS.md`.
- **En vuelo** (`systems/map/vuelo.gd`): mar de nubes que corre hacia la cola, motores, viento de la rampa y crujidos. Las luces rojas barren el casco mezclando dos fotos del horneado, sin luces del motor.
- **Música de los menús** (`systems/ui/musica.gd`, elegida por el dueño entre dos): entra y sale con fundido, se calla en la partida y obedece el volumen de ambiente.
- **Tono oscuro, a propósito de esta versión:** el horneado (tanda 42) salió muy oscuro y se aclaró al armar el atlas (`avion_liviano.py`); en el piso quedan partes planas, sin detalle. El dueño pidió probarlo así. Hay otro horneado más claro en camino (tanda 44).
- **Verificado en el contenedor:** `run_tests` (24), `flujo`, `toma` (17), `modos`, `rapidas`, `anuncio`, `preparar`, `catalogo`, `test_cliente_liviano` y la descarga del paquete. Sin medir en el teléfono.

## 0.99.38 Especialidades con foto, curarse de verdad y moverse mientras te inyectás (30/12/2026)
Dueño: «según la especialidad que yo use, agregale una imagen… no lo dejes así como en letras vacías… todo bien lindito… La animación de curarse es horrible: agarra el botiquín y lo tiene enfrente… él gira la venda en el brazo…» y «fijate que me permita moverme mientras me estoy inyectando… si me muevo, me corta la inyección».
- **Una foto en cada especialidad (8) y en cada habilidad (16)**, sacada del juego: el operador de verdad, con sus armas, en MERIDIANO. Va en la tarjeta y, más grande, en la ficha (`systems/ui/operador_ui.gd`). Se rehacen con `tests/operador_fotos.tscn` y `tools/ui/fotos_operador.sh`. 24 fotos, 336 KB.
- **Curarse en 1.ª persona, nuevo** (`systems/actor/cura_1p.gd`): se ve la herida que se está curando. **Brazo:** la otra mano gira la venda y las vueltas se van sumando. **Torso:** las manos pasan la venda por el pecho. **Pierna:** las dos manos trabajan abajo. **Torniquete:** se pone la correa y se gira la varilla. **Inyección:** se destapa y va al muslo. **Botiquín:** limpia y venda. **Kit quirúrgico:** limpia, cose y venda. Con la herida del lado derecho todo se da vuelta.
- **Moverse no corta la cura.** La cortaba el joystick a más del 86 %, o sea caminar normal. Ahora la inyección y las pastillas no frenan nada: se camina y se corre. La venda y el torniquete dejan caminar (la pierna, más despacio). Botiquín, kit quirúrgico y placa siguen siendo de rodillas, y se cortan sólo si soltás el joystick y lo volvés a empujar. El gatillo corta siempre.
- **Verificado en el contenedor:** `run_tests` (24), `curar` (camina y corre en 1.ª y 3.ª), `operador_ui_shots`, `saqueo`, `incursion`, `habilidades`, `preparar`, `flujo`, `rapidas`, `modos`, `anuncio`, `catalogo`, `escuadras`, `equiparse`, `llevar`, `torre`, `salidas`, `asomarse`, `municion`, `puertas`, `sucesos`, `grados`, `vidrios` y `test_cliente_liviano` sin fallas; `director` falló 2 de 71 en una corrida (las balas de un rival elegido al azar) y dio 71 de 71 en las dos siguientes. **Sin probar en el Z2356.** Se actualiza solo.

## 0.99.37 Cámara que nunca entra en nada, a cubierto contra la pared y el lugar del día (30/12/2026)
Dueño: «hoy equipo negro… en el casino, por ejemplo, o planta tanto… justo yo entro en el juego, me sale tipo una pantallita que yo lo puedo cerrar… no ese texto que aparece arriba… Y te voy a pasar un video, si podés hacer que se vea así en tercera persona, para que sea mucho más táctico… si hay la animación de meterse contra una pared y agacharse… y evitamos que la cámara entre en paredes y objetos. Nunca puede entrar».
- **Cámara de 3.ª persona** (`systems/camera/c90_camera.gd`): más cerca, a la altura de la cabeza y con el operador a un costado; contra una pared pasa sola al lado de afuera. Va desde la cabeza al hombro y de ahí para atrás como una bolita de 17 cm, con la patada y las sacudidas adentro de la cuenta. Ahora también la frenan las puertas abiertas, los cielorrasos, las rejas y los vidrios, y lo que se dibuja sin choque: sillas, plantas, caños (`data/camara_cajas.json`, sólo para ella; `tools/mapas/camara_cajas.sh`).
- **A cubierto** (`systems/actor/cubierta.gd`): pegado a una pared, agachado o quieto de pie, el operador le da la espalda, baja el arma y camina de costado. Las animaciones ya estaban (`sneak_l/r`, `lab_crouched_sneak_l/r`). Se despega solo al apuntar, tirar, correr o inclinarse. Sin botón nuevo. Sólo cambia el dibujo: lo que apunta el jugador no se mueve.
- **El lugar del día** (`dia.gd › LUGARES`): una clase de equipo (negro, nivel 4, fusiles armados, piezas nivel 5, munición perforante) en uno de veinte lugares del edificio. Está de verdad, en muebles sin tarjeta. Con cuenta, lo de nivel 5 para arriba lo pone el servidor. Los rivales también lo saben y ese piso los atrae un poco más.
- **La tarjeta al entrar** (`systems/ui/anuncio.gd`): una vez por día, en la portada, con X. Se vuelve a ver desde la campana y sale también en la ficha HOY. Los regalos van en esa tarjeta. Los demás carteles van abajo, de a uno, 3 segundos, y se van al tocarlos.
- **Correr a fondo es el joystick** (dueño: «si yo lo estiro más, él corre rápido… y se cansa y ahí empieza a correr normal»): pasado del borde aparece un anillo y corre 25 % más rápido, unos 8 s (4,5 muy cargado). Sin aire sigue corriendo normal y con un tercio recuperado puede de nuevo. Correr normal ya no cansa. En los dos modos.
- **RADAR, corregido:** salteaba a los rivales que la cámara no veía (los escondidos para no dibujarlos), o sea a casi todos. Ahora marca en el mapa chico, en rojo, la zona de cada uno que haya a menos de 12–18 m en tu piso, quieto o no, y dice cuántos son.
- **TRAMPA, corregida:** tenía la misma falla: si no estabas mirando, no explotaba. Además se acomoda sola cruzada en la puerta que tengas adelante, y los rivales la esquivan menos.
- **VELOZ:** ya no tiene botón; aguanta corriendo a fondo de 35 a 90 % más y recupera el aire antes. **TIRADOR:** bajado (25–40 % más preciso con el botón, antes 40–60 %).
- **Mapa chico de las partidas rápidas, corregido:** salía sin cuartos ni puertas desde que son pedazos de MERIDIANO.
- **Equipo premium regulado:** en los muebles comunes lo bueno sale bastante menos y nada de nivel 5 para arriba; queda para los rivales que bajás, las cajas de armas, fuertes y bóvedas, y el lugar del día. Lo que reparte el servidor bajó más o menos a la mitad.

## 0.99.36 Partidas rápidas: las balas de pago se gastan (30/12/2026)
Dueño: «esas municiones son de pago. Si quiero que me dure toda la partida, tengo que llevar 500 o 1000 en la mochila. Pero si gasto las 90 perforantes que compré, listo, se terminaron: el juego automáticamente me da las estándar».
- **Tiro que hacés con una bala especial, tiro que ya no tenés.** Antes volvían gratis en cada vida. La estándar sigue siendo gratis.
- **Mochila en las rápidas:** en cada bala especial, el botón REPUESTO lleva las que tengas guardadas o compra las cajas que quieras. En la partida los cargadores se llenan solos de ahí.
- **Cuando se terminan,** los cargadores vuelven con estándar, sin tocar nada, y así quedan en las vidas siguientes.
- Lo que se junta de un caído es siempre estándar. En PRÁCTICA no se gasta nada. Al terminar, la tabla dice cuántas gastaste y cuántas quedan.
- **Verificado en el contenedor:** `run_tests`, `rapidas`, `municion`, `preparar`, `flujo`, `equiparse`, `llevar`, `modos`, `habilidades`, `curar`, `libro` (base local) y `test_cliente_liviano` sin fallas. **Sin probar en el Z2356.** Se actualiza solo.

## 0.99.35 Una sola preparación para los dos modos y cargadores fáciles de llenar (30/12/2026)
Dueño: «el llenado de munición en los cargadores es muy torpe… hacé que los dos sean lo mismo, pero uno me manda a extracción y el otro a partida rápida… en partida rápida la estándar es gratis… quitale los cartelitos que tienen arriba del arma».
- **La misma pantalla** (`stash_screen.gd`) para EXTRACCIÓN (LISTO) y PARTIDAS RÁPIDAS (JUGAR), con las mismas armas, protección y cargadores. Se borró `preparar_rapida.gd`; lo suyo que seguía sirviendo está en `bolsa_ui.gd`.
- **Cargadores, todo en la hoja del arma:** una fila con el del arma, los que llevás y AGREGAR. AGREGAR → ponerse uno guardado o comprar varios de una vez, que van derecho al chaleco. A la derecha, con qué bala llenarlos: si faltan, el botón dice COMPRAR Y LLENAR con el precio. Sin tocar ninguno llena todos; tocando uno, sólo ése.
- **Rápidas:** nada de lo que llevás se gasta ni se pierde. La estándar es gratis. Las otras se pagan una vez, van en el cargador y vuelven en cada vida. Llevás 2 cargadores → 2 en cada vida; 6 → 6. Sin ninguno, 2 prestados.
- **Extracción:** toda bala se compra, también la estándar.
- **Sin cartelitos encima del arma,** ni acá ni en la ARMERÍA. Tocar una parte del arma sigue abriendo sus piezas.
- **Se dejaron de vender** las balas sueltas para rápidas y el KIT PERFORANTE. Las que quedaban en la bolsa vuelven en créditos (65 %).
- **Corregido:** en las armas que cargan de a un cartucho, un cartucho ya tirado podía volver a aparecer al recargar la otra arma.
- **Verificado en el contenedor:** `run_tests` 24 pruebas y 0 fallas; `rapidas`, `municion`, `preparar`, `flujo`, `equiparse`, `llevar`, `encargos`, `habilidades`, `curar`, `piezas`, `modos`, `catalogo`, `libro` (contra una base local) y `test_cliente_liviano` sin fallas. **Sin probar en el Z2356.** Se actualiza solo.

## 0.99.34 Registrarse, invitado o sin conexión; ranking mundial y todo controlado por el servidor (30/12/2026)
Dueño: «correo y contraseña nomás, y el nick… que deje lista su base para cuando agreguemos nuevo equipo… es únicamente cargarlo, agregar el precio… si hay dos empatados, el que tiene prioridad es el humano… agregar algunos eventos en pantalla… no damos premio». Detalle: `docs/SERVIDOR.md`.
- **Al abrir el juego se elige cómo jugar:** REGISTRARSE (correo, contraseña y nick), JUGAR COMO INVITADO (sólo el nick; el correo se le pone después y se queda con todo) o SIN CONEXIÓN (lo que ya había en ese teléfono, aparte). Con cuenta se empieza de cero.
- **La plata, las compras, las balas y el equipo los cuenta el servidor.** Lo que no se compró, no se trajo de una incursión abierta por él o no se ganó, no queda.
- **La extracción la abre el servidor:** manda los rivales (45 prestados de 1.000 que son los mismos para todos), cuántos entran según cómo jugás (7 a 18), lo mejor que hay en el edificio y, a veces, un evento. Si se corta la red, el resultado sale cuando vuelve.
- **RANKING mundial:** jugadores y rivales en la misma tabla. Con los mismos puntos va primero la persona, en cualquier puesto.
- **Eventos:** siete. Se ven al cargar («ESTA VEZ») y, si es uno para todos, en la portada con lo que le queda.
- **Carteles** arriba de cualquier pantalla: lo que te acreditaron, un logro, algo que el servidor no aceptó.
- **Agregar cosas:** un arma, un chaleco o una pieza se carga con su precio y el servidor la toma sola. Una inyección nueva es una línea de datos: precio, a cuál se parece y qué hace.
- **Corregido:** en MI CUENTA el nombre no se leía (letra clara sobre blanco).
- **Corregido:** si se cerraba el juego antes de los 15 segundos de haber bajado una actualización, el lanzador la descartaba. Ahora salir a propósito (o ir a buscar el correo) no cuenta como falla.
- **No cambia** cómo se juegan las partidas rápidas. El cartel de rivales queda como estaba y no hay contador de conectados.
- **Pruebas nuevas:** `en_linea` y `en_linea_juego` (en vivo), `libro`, `catalogo`, `botin_tope`, `entrada_shots`. Se borró `online_live`, que probaba lo anterior.

## 0.99.33 El Director: los rivales son siempre los mismos y viven su propia incursión (30/12/2026)
Dueño: «Autorizo comenzar con el Director de Extracción… reutilizá los rivales, simulación, saqueo, cadáveres y actividades existentes… Prioridad: ampliar lo que ya tenemos, no reconstruirlo». Sólo extracción; las partidas rápidas no cambian. Todo el detalle, con las cifras: `docs/DIRECTOR.md`.
- **Rivales fijos** (`systems/ai/padron.gd`): de 60 a 180 en tu teléfono, con nombre, nivel, experiencia, bajas, muertes, personalidad e historial. El que cae no vuelve en esa incursión, pero sí en otra. Al morir ves quién fue, su nivel y cuántas veces te bajó.
- **Hacen una cosa atrás de la otra** (`systems/modes/director.gd`, era `ritmo.gd`): saquear, armarse, dar un golpe, patrullar, disputar un lugar, salir. Antes subían a un piso al azar.
- **Ya no saben dónde estás.** Los cruces van a lugares: donde otro grupo tiene lo suyo, o al último sitio donde alguien te vio, te oyó, encontró un mueble recién abierto o leyó en el cartel dónde paró tu ascensor (por la escalera no se entera nadie).
- **Las peleas que no ves son en serio:** el arma, las balas del cargador, las placas y las heridas de verdad, bala por bala, ajustadas a duelos hechos con cuerpos. El que sobrevive te lo encontrás herido y con las balas que le quedan.
- **Los que están lejos se calculan de 1 a 8 veces por segundo** y no en todos los cuadros.
- **Corregido:** un rival que entraba con la incursión empezada podía llegar con la vida en negativo y caer con el primer rasguño (pasaba desde antes).
- **Corregido:** el botón SIN ARRIESGAR LO TUYO: EQUIPO PRESTADO no hacía nada al tocarlo (llamaba a algo que se sacó con el mapa liviano). `tests/encargos.tscn` ahora lo toca siempre.
- **Pruebas nuevas:** `tests/director.tscn`, `tests/duelo.tscn`, `tests/director_mide.tscn`, `tests/director_costo.tscn`.
- **Se nota jugando:** te cruzás con más o menos la mitad de gente que antes si vas callado; con ruido, van. Los lejanos cuestan de 6 a 14 veces menos (0,52 → 0,06 milésimas por cuadro con 15).
- **Verificado en el contenedor:** `run_tests` 24 pruebas y 0 fallas; `director` 71 comprobaciones y 0 fallas; `memoria_ia`, `sucesos`, `saqueo`, `encargos`, `incursion`, `rapidas`, `modos` y `test_cliente_liviano` sin fallas. `escuadras` falla a veces, igual que en la 0.99.32. **Sin probar en el Z2356.** Se actualiza solo.

## 0.99.32 IA de los rivales, fase 1: cada uno recuerda lo suyo (29/12/2026)
Dueño: «implementar una memoria individual para cada rival en el modo EXTRACCIÓN… corregir D1, D2, D6 y D8». Sólo extracción; las partidas rápidas no cambian. Detalle, pruebas y cifras: `docs/IA_FASE1_MEMORIA.md`.
- **Si te escondés, dejan de saber de vos:** miden el riesgo, te persiguen y se cubren con lo último que vieron, no con lo que hacés de verdad.
- **Si les pegás, reaccionan** aunque la placa frene la bala y aunque estén saqueando, caminando, investigando o esperando: sienten de qué lado vino (no quién fue) y se cubren o se van, según su personalidad.
- **Recuerdan hasta ocho cosas** (lo visto, tiros, pasos, golpes, lugares revisados), con una confianza que baja sola. Un paso lejano ya no borra un tiro cercano, y si no encuentran a nadie algunos siguen con la otra pista.
- **`systems/ai/memoria.gd`** nuevo; cambios en `bot_humano.gd`, `riesgo.gd` y una línea en `incursion.gd`. `tests/memoria_ia.tscn` nueva; `tools/ia/comparar.py` compara también a igual cantidad de rivales cerca.
- **Verificado en el contenedor:** `memoria_ia` 36 comprobaciones y 0 fallas con tres semillas; `ia_limites`, los cuatro puntos de la fase cerrados; `run_tests`, `saqueo`, `grados`, `incursion` y `test_cliente_liviano` sin fallas; IA p95 con tres grupos encima 2,53 → 2,51 milésimas. **Sin probar en el Z2356.** Se actualiza solo.

## 0.99.31 IA de los rivales, fase 0: medir antes de tocar (29/12/2026)
Dueño: «comienza exclusivamente con la FASE 0. Audita el código real… prepara la instrumentación y presenta el diagnóstico. No implementes todavía las fases posteriores». **Los rivales juegan igual que en la 0.99.30.**
- **MEDIR** (AJUSTES) suma, al final, **LO QUE PIENSAN LOS RIVALES**: 20 s cada uno en lo suyo y 20 s con tres grupos encima tuyo, con lo normal, el p95 y lo peor en milésimas por cuadro, y cuánto es de cada parte. Tarda 5 minutos en vez de 4.
- **`systems/ai/medidor.gd`:** el reloj. Hereda de las cabezas de siempre y sólo cuenta; en una partida normal no se usa.
- **Pruebas nuevas:** `tests/medir_ia.tscn` (línea de base en `tests/base/ia_fase0.jsonl`, se compara con `tools/ia/comparar.py`) y `tests/ia_limites.tscn` (ocho cosas que los rivales saben de más o no registran).
- **Diagnóstico y propuesta por fases:** `docs/IA_DIAGNOSTICO_FASE0.md`.
- **Verificado en el contenedor:** `run_tests` 24 pruebas, 0 fallas; `test_cliente_liviano` bien; MEDIR entero, con foto de la pantalla final. **Sin probar en el Z2356.** Se actualiza solo.

## 0.99.30 Ni pisos que parpadean ni huecos blancos (29/12/2026)
Defectos encontrados al filmar el tráiler con la IA jugando.
- **Shopping, escalera mecánica:** al bajar, el piso de abajo quedaba negro unos 5 cuadros. La cuenta de qué se ve buscaba la cámara sólo en los ambientes con piso y no en el aire de las dobles alturas (`torre_visibles.gd › armar`).
- **Subte, escalera del COMANDO:** desde arriba faltaba lo que se ve por las puertas de la planta baja. El hueco de una escalera adentro de un sector ahora une las dos plantas.
- **Subte, andenes:** mirando por arriba de un vagón aparecía un hueco blanco: el vagón (2,7 m) contaba como pared entera en un andén de 5,7 m. Ahora tapa sólo hasta su altura (`_borde`).
- **Cuadro del TRAJE en blanco** en PREPARAR EQUIPO y en las compras: el dibujo de la tela se soltaba antes de pintarse. Ahora se guarda (`equipo.gd › dibujo`).
- Prueba nueva: `tests/escaleras_vista.tscn` recorre las escaleras y compara la imagen recortada con la completa. Shopping, subte, banco y cine: 0 diferencias. En `tests/visibles_torre.tscn` quedan dos vistas de 160 con 31 y 361 puntos distintos (de 288.000), que ya estaban. Dibujos por cuadro: iguales, salvo 22,3 → 22,4 en el subte.
- **Tráiler:** `tests/trailer.tscn` y `tools/trailer/` (la IA juega, Godot graba, sin render). El video no va al repositorio.
- **Se actualiza solo.** **Verificado en el contenedor. Sin probar en el Z2356.**

## 0.99.29 Cada cargador es una pieza de verdad, con su bala a la vista (29/12/2026)
Dueño: «al poner vaciar un cargador ese desaparece, el cargador es una pieza más del arma… quiero poder descargar y quitar el cargador del fusil también… no es un número ficticio, debe ser una pieza más grande… cada arma tiene su cargador y sus tipos»; «¿podés meter las balas reales en los cargadores?».
- **El cargador existe siempre** (`cargadores.gd`, `mis_cargadores.gd`): vaciarlo devuelve las balas al alijo y **queda vacío donde estaba**. Lleva la cantidad que tenga (40 en uno de 60) y se puede llenar o vaciar entero o de a 5, con la bala que elijas; una sola clase por cargador.
- **Se le saca y se le pone al fusil**, en PREPARAR EQUIPO y en la torre. Sin cargador, el arma se ve con el hueco vacío (menú, 1.ª y 3.ª persona) y RECARGAR le pone uno. Recargar cambia uno por otro: si entra uno de 30, el fusil pasa a cargar 30 y el de 60 vuelve al bolsillo con lo que le quedaba.
- **Los tamaños son objetos** (`data/cargadores.json`): común, con tirador (se cambia más rápido), ampliado y tambor, cada uno con lo que entra en esa arma. Se compran por unidad, vienen vacíos y sólo entran en su arma.
  Salieron la mejora «cargadores reforzados» (sumaba balas sin ninguna pieza) y el resorte. Las escopetas de tubo y los revólveres siguen cargándose de a un cartucho.
- **La bala de verdad en el dibujo** (`cargador_dib.gd`, `assets/equipo/balas.webp`): parada al costado y asomada arriba, sacada del mismo modelo 3D que se ve en el alijo: 19 calibres × 6 tipos en una lámina (`tools/objetos/iconos.tscn -- - balas`). El vacío no muestra ninguna. A medias dice «41/75».
- **Todo lo que tocaba cargadores se revisó:** hoja del arma (EN EL ARMA · CHALECO · MOCHILA · ALIJO), ARMERÍA, TIENDA → PIEZAS → CARGAD., alijo (arrastrar un cargador al arma o balas a un cargador), CARGAR SOLO, COMPRAR LO QUE FALTA, avisos de salida, trueque, venta, encargos con equipo prestado, kit de reposición, botín, cuerpos y vuelta de la torre.
- **Lo que tenías se convierte solo la primera vez:** el tambor o el ampliado que habías comprado pasa a ser el puesto y tres más, los niveles de la mejora vieja se cambian por ampliados o se devuelven en créditos, cada arma recibe sus comunes, y el alijo crece lo que ocupan.
- Prueba: `tests/llevar.tscn` (parte `_piezas_de_verdad`); fotos: `tests/equipo_shots.tscn -- <carpeta> ext_lleno,ext_cargs,ext_sinc,ext_carg`, `tests/bolsa.tscn -- <carpeta> cargs`.
- **Se actualiza solo.** **Verificado en el contenedor. Sin probar en el Z2356.**

## 0.99.28 Azotea: el helicóptero viene solo y el ascensor ya no muestra el edificio desde el vacío (29/12/2026)
Dueño: «el helicóptero viene con el piso junto… mirás para arriba y el piso se te cae»; «salís apenas del ascensor y mirás y el piso desaparece… se ve todo el edificio cayendo para abajo».
- **Helicóptero sin la losa.** El modelo se horneó apoyado sobre un pedazo de pista de 18 × 18 m con sus luces, y ese pedazo volaba con él y tapaba el helipuerto al posarse. `helicoptero.gd › _sin_losa` lo saca al armarlo; el archivo del mapa no cambia, así que no hay que volver a bajarlo.
- **Panza cerrada.** El horneado había sacado las caras de abajo (la losa las tapaba) y sin la losa se veía el cielo a través: se arma con la misma curva del modelo (`_panza`), un dibujo de unos 290 triángulos.
- **Ascensor.** La subida es un salto de hasta 100 m en un paso y la cámara se enteraba tarde: durante un cuadro (medido: 85 m más abajo) miraba el edificio desde afuera. Ahora llega junto con el jugador (`ascensor.gd › _llegar`, `c90_camera.gd`). Vale para cualquier salto de lugar.
  Sólo aparecía cuando los cuadros van desfasados de la física (47 por segundo, como en el teléfono); a 30 no se veía.
- **La azotea se dibuja entera mientras estás en ella** (`torre_map.gd › _recortar`): son 12 piezas al aire libre. **Es una precaución:** que el piso falte al girar **no se pudo reproducir** en el contenedor (más de 2.000 vistas, el viaje real y 40 paseos al azar).
- Prueba: `--fixed-fps 47 tests/azotea.tscn -- <1|3>`; fotos: `tests/azotea_shots.tscn -- <hoja.png>`.
- **Se actualiza solo.** **Verificado en el contenedor. Sin probar en el Z2356.**

## 0.99.27 El arma ya no se da vuelta en el hombro izquierdo; en 3.ª persona, sólo la mira principal (29/12/2026)
Dueño: «cuando me inclino para la izquierda, él se cambia… todos los aparatos de puntería se invierten… queda fijo ahí»; «en tercera persona siempre se usa el láser… tiene que quedar únicamente la primera mira».
- **1.ª persona, hombro izquierdo: se reflejan la postura y los brazos, no el arma** (`brazos_1p.gd › _derecha`). Perillas de la mira, ventana, palanca, letras, láser, linterna y placa a 45° quedan en su costado de verdad, también con el cargador en la mano. Reemplaza al
  arreglo pieza por pieza que tenían el láser y la linterna (`costado`, `laser_i`), que se sacó.
- **De paso se corrigió el zoom:** con el arma en el hombro izquierdo, la imagen adentro de la lente salía espejada (lo de la izquierda se veía a la derecha) y el telémetro con los números al revés.
- **La vaina salta siempre por la derecha del arma** y **la palanca del cerrojo la mueve la mano derecha** aunque el fusil esté en el hombro izquierdo.
- **3.ª persona: sin segunda mira.** No sale el botón 2.ª MIRA, el fusil no se inclina a 45° y, al inclinarte a la izquierda, cambia de hombro y la cámara acompaña. En 1.ª todo sigue como en la 0.99.26.
- Prueba: `tests/rieles.tscn`; fotos: `tests/rieles_ui_shots.tscn -- <carpeta> lados`.
- **Se actualiza solo.** **Verificado en el contenedor. Sin probar en el Z2356.**

## 0.99.26 La segunda mira no se pierde al inclinarte (29/12/2026)
Dueño: «si activo la segunda mira no me deja inclinarme a la izquierda… me deja pero se cambia. Yo creo que se debería usar como quieras».
- **Con la mira de 45° en uso te inclinás para los dos lados y seguís mirando por ella.** Antes, inclinarse para el otro lado pasaba el fusil de hombro y volvía a la principal. Ahora manda la mira (`c90_actor.gd › lado_mira`).
- **Si ya estás inclinado, 2.ª MIRA la trae igual**; HOMBRO la suelta y cambia de lado. Con la mira principal todo sigue como antes.
- **De frente el cuerpo se asoma de verdad para los dos lados** (`CONTRA`): sin eso, hacia el lado contrario al hombro quedaba casi derecho.
- Prueba: `tests/rieles.tscn`; fotos: `tests/rieles_ui_shots.tscn -- <carpeta> inclina`.
- **Se actualiza solo.** **Verificado en el contenedor. Sin probar en el Z2356.**

## 0.99.25 Rieles: elegís dónde va cada cosa en el arma (29/12/2026)
Dueño: «primero me hace elegir rieles arriba, abajo y a los costados, y luego qué cosa quiero meter en cada riel… debe ser un sistema lógico»; «debe ser liviana como todas las demás piezas».
- **Primero el riel, después la pieza, después el lugar.** En ARMERÍA y en la hoja del arma, las 54 armas largas muestran sus rieles: ARRIBA, SOBRE LA MIRA (sólo si la mira lo trae), 45° DERECHA, 45° IZQUIERDA, COSTADO IZQ., COSTADO DER. y ABAJO.
  Al tocar uno, el arma gira para mostrarlo; se elige qué poner, y con ADELANTE y ATRÁS se corre de a un centímetro sobre una regla de puntos.
- **Reglas** (`systems/actor/rieles.gd`): las miras van arriba, encima de otra con aumento o a 45°, nunca abajo ni a los costados. La linterna, abajo o a un costado. Una cosa por riel: si la linterna está de un lado, el láser va del otro o abajo.
  Lo que alumbra queda siempre por delante de la mano y con el haz libre. Donde algo no va, la tarjeta dice ACÁ NO y por qué.
- **Dónde hay apoyo se midió sobre la malla de cada arma** (`tools/piezas/rieles.py`), con el guardamanos de fábrica y con el de la conversión VEIL. La linterna abajo entra en 31 de las 54; en las demás no hay lugar delante de la mano.
- **Segunda mira que se usa de verdad.** Botón 2.ª MIRA al apuntar: con la de 45° a la derecha se inclina el fusil a la izquierda sin soltarlo; con la de 45° a la izquierda se cambia de hombro. En 1.ª y en 3.ª persona, y en POR LA MIRA para verla antes.
- **Mover y sacar es gratis; se paga sólo lo que no tenés.** Lo que ya tenías puesto sigue donde estaba.
- **Dos piezas nuevas, con el proceso de todas** (`tools/armas`): el tramo de riel, 256 triángulos, y la placa a 45°, 420 (una mira tiene entre 336 y 1.967). Cinco versiones según la distancia, una sola lámina para las dos, y en los rivales no se dibujan a más de 24 m.
- Pistolas y revólveres siguen como estaban.
- **Se actualiza solo.** **Verificado en el contenedor** (`tests/rieles.tscn`: todas las armas, rieles y topes; 8.636 pares de piezas sin encimarse; las 24 pruebas, láser, protección, compras, partidas rápidas, una extracción de 11 rivales y la actualización desde el APK instalado). **Sin probar en el Z2356.**

## 0.99.24 PREPARAR EQUIPO: nada tapa las casillas (28/12/2026)
Dueño (con foto): «ese cartel no me deja tocar los objetos que están detrás, ponelo arriba. ¿Y dónde se saca el guilli?».
- **El cartel de qué frena lo que llevás puesto pasó arriba**, al renglón del título. Tapaba NOCHE, GUILLI, INGLE y MOCHILA: la casilla para sacarse el guilli existía, pero no se podía tocar.
- **Lo que tocás se explica al lado de la mochila**, donde no hay nada para tocar; si no entra, se corre con el dedo y los botones quedan a la vista.
- **Para sacarse algo:** se toca en el operador y sale SACARSE (o dos toques). La ayuda de la pantalla lo dice.
- El operador queda parado en el medio de sus casillas.
- `tests/equiparse.tscn` ahora toca de verdad cada casilla, en 1600 y en 1280 de ancho, y se saca el guilli; con la 0.99.23 falla.
- **Se actualiza solo.** **Verificado en el contenedor. Sin probar en el Z2356.**

## 0.99.23 La protección frena balas de verdad (28/12/2026)
Dueño: «la bala hace daño en el casco y se desvía… si va a la cabeza y pega en el casco te salva, lo mismo el chaleco»; «el sombrero no»; «no pongas escuditos ni nada: si pega en el casco se va a escuchar… mi cuerpo reacciona, la pantalla se ve roja pero no me hace heridas»; «en extracción ellos se van a ir equipando y la IA debe ir buscando lo mejor».
- **Cada pieza frena ciertas balas y otras no** (`proteccion.gd`): la bala tiene una fuerza (calibre, punta y distancia) y la pieza una clase y una vida. Lo que le queda grande la pasa; lo que es apenas más, una pieza sana lo frena **una vez** y queda rota o en las últimas. Las cifras y los balazos medidos: `docs/NIGHTFALL.md` §6.
- **Lo que se frena no lastima:** sin sangre ni hueso, un poco de vida menos, dolor, y nunca mata. En lo duro la bala sale desviada: se ve la estela partir para otro lado, suena el rebote y marca la pared. En la tela queda adentro. Los sombreros no frenan nada.
- **Sin marcas en pantalla.** Se oye distinto según dónde pegó (casco, placa, tela o placa que se rompe), el cuerpo acusa el golpe y a vos se te pone roja la orilla de la pantalla, también cuando te salvó.
- **Piezas nuevas:** caretas Perfil, Yunque, Cúpula y OBSIDIANA (van con un casco de rieles), Collarín, Gola y Gola Muralla para el cuello, y el Faldón, que baja hasta medio muslo. Quedan sin nada los ojos, las axilas, los brazos y las piernas: ahí se busca.
- **Los rivales juegan con las mismas cuentas:** se visten mejor cuanto más saben; si les frenás varios tiros te apuntan a las piernas o a la cara; al que le frenan uno lo siente y se cubre.
- **Se equipan mientras exploran:** siguen queriendo algo mejor aunque ya tengan, van más a los cuerpos cuando les falta, y aparece más protección en roperos, casilleros y baúles (4 → 10 %) y en cajas de armas y militares (7 y 12 → 12 y 16 %). En tres partidas de 7 minutos se cambiaron a algo mejor 10, 8 y 3 veces (antes, entre 1 y 5).
- **Antes de comprar se lee qué frena:** la ficha y MI EQUIPO dicen, contra cada bala, si la frena, desde cuántos metros, si salva de un solo tiro o si pasa. Sale de la misma cuenta que usa el tiro.
- **Rivales clavados en el subte (error viejo):** una de las llegadas del entrepiso daba al aire y el grupo que entraba por ahí flotaba toda la partida sobre los molinetes. Ahora sólo se usan llegadas con suelo, y la prueba de extracción las revisa todas.
- **Se actualiza solo:** no hace falta instalar otra APK.
- **Verificado en el contenedor. Sin probar en el Z2356.** Los sonidos se eligieron por mediciones, no de oído.

## 0.99.22 Un solo lugar para cada cosa en los menús, miras claras y rivales más livianos (28/12/2026)
Dueño: «el menú tiene cosas confusas… no que si quiero cambiar munición tengo que adivinar de abajo y de arriba», «que me salga el monto y cuántas quiero», «puedo llevarme un casco blanco y un chaleco gris», y dos fotos de POR LA MIRA que no dejaban ver.
- **Se toca lo que se quiere cambiar y ahí está todo lo de eso.** Fuera las cuatro solapas de PREPARAR EQUIPO (EQUIPO, CARGADORES, ARMAS, TELAS) y los botoncitos de bala y PIEZAS de MI EQUIPO.
  - **El arma** abre su hoja (`banco_armas.gd`), la misma en la extracción y en las partidas rápidas: MUNICIÓN y PIEZAS. También desde el contrato.
  - **Cabeza, chaleco, cinturón, traje…**: lo que tenés, lo que se compra y, debajo de lo puesto, los colores **de esa prenda sola** (`colores_ui.gd`). Una tela que no es tuya se ve puesta antes de comprarla. ESTE COLOR EN TODO pinta el resto.
- **Cargadores simples** (`cargadores_ui.gd`): EN EL ARMA (sale lleno), EN EL CHALECO y EN LA MOCHILA. Tocar un vacío lo llena con la bala elegida; tocar uno lleno deja pasarlo o vaciarlo; LLENAR LOS VACÍOS hace todo.
- **Nada se compra de un toque:** la tarjeta (`comprar_ui.gd`) dice qué es, deja elegir cuántas (1 a 10 y más, hasta donde alcance), el TOTAL y cuánto te queda. Pasan por ahí tienda, armería, munición, piezas, telas, reparaciones, refugio, habilidades, alijo y ventas.
- **Miras:** la Micro alta tenía un disco macizo donde va el vidrio, y el aumento 3× abatible quedaba tapado por su propio vidrio detrás de cualquier punto rojo u holográfica. Las 15 miras de riel, fotografiadas a 10 y 50 m (`tests/miras_shots.tscn`).
- **Con muchos rivales:** menos cuentas por rival (dedos, piso y poses que se rehacían en cada cuadro) y menos consultas de puertas. Medido en el contenedor: duelo 5 contra 5 en la galería, 4,7 → 3,9 ms de cuentas por cuadro (−17 %). `docs/RENDIMIENTO.md`.
- **Verificado en el contenedor. Sin probar en el Z2356.**

## 0.99.21 MERIDIANO entero con caras planas (28/12/2026)
Dueño: «seguí con las 10 partes que faltan del mapa».
- **Los 45 módulos convertidos** (en la 0.99.20 iban 29): se suman azotea, banco, club, datos, depósito, obra, estación de subte, penthouse, presidencia, clínica y las seis variantes de los pisos altos. La torre completa pasa de 1.583.000 a 528.000 triángulos.
- **Detalles que la simplificación arruinaba, corregidos en el generador y rehechos donde se ven:** el apoyapiés de las banquetas era un plato macizo; los postes de soga, escobas; las estatuas perdían la cabeza si tenían una planta al lado; los tanques y mostradores redondos perdían los bordes.
- **Descarga del mapa:** 234 MB (238 la publicada). Sólo cambia el paquete del mapa: no hace falta instalar otra APK.
- **Verificado en el contenedor:** control de los 45 (0 fallas, salvo una falsa alarma en la máquina de peluches de la galería, mirada contra el original), importación sin errores, 24 pruebas, flujo, rápidas, encargos, habilidades, muertes, extracción con cuatro semillas, descarga del mapa, cliente liviano, y visibilidad por puertas en los pisos 3, 16 y 27 sin una sola imagen distinta. **Sin probar en el Z2356.**

## 0.99.20 Sin tirones, la torre más liviana y para teléfonos viejos (28/12/2026)
Dueño: «cuando aparecen los enemigos baja a 20–25 y después se estabiliza», «hay cosas que no deberían estar ni siquiera desactivadas», «vamos a suspender el desmembramiento», «¿podés hacer que se instale en androids más viejos?», «ya podemos hacer el mapa completo».
- **Los tirones.** La causa principal: cada rival que reaparecía sorteaba ropa nueva, y el teléfono fabricaba un cuerpo entero en ese instante. Ahora conserva la suya. También se leían del disco las armas al aparecer, cada recarga rehacía el chaleco, la granada compilaba
  su efecto en cada explosión, y cada marca de bala y mancha de sangre era un dibujo aparte (hasta 248; ahora 3). La lista entera, con lo medido: `docs/RENDIMIENTO.md`.
- **Un golpe cuerpo a cuerpo de cualquiera frenaba el juego 45 a 60 ms a propósito.** Sacado.
- **Cuerpos con la mitad de puntos** (20.576 → 10.273 de cerca), la misma textura y la misma silueta. Lo que lleva encima (torniquetes, inyecciones, venda, pistolera) va en esa única malla.
- **Heridas nuevas, traídas de BLACK VEIL:** cada balazo abre un agujero en la ropa y la sangre se extiende sola durante unos 7 segundos; también en el casco y en los caídos. Es una textura chica por cuerpo, sin mallas ni capas (`systems/actor/heridas_ropa.gd`).
- **Fuera del juego:** desmembramiento, anatomía, rayos X, cámaras de arriba y de costado, estilos blanco, neutro y tenue, y las mecánicas que ya no se alcanzaban. No quedan apagadas: se borraron, con sus pruebas (29 → 23; hoy 24, con una nueva para la luz de las armas).
- **MERIDIANO con caras planas y la foto del render**, el método que ganó en el Z2356 en las tres mediciones. Un solo mapa para la extracción y las partidas rápidas; el interruptor MAPA COMPLETO / MAPA LIVIANO se fue. Van 29 de los 45 módulos (galería, estacionamientos, cine, bowling, súper, hotel, oficinas, restaurante, escaleras…): 977 mil → 335 mil triángulos. Los otros 16 siguen con el dibujo de antes, que se juega igual, y pasan a medida que la nube termina de hornearlos. (`docs/MERIDIANO_LIVIANO.md`).
- **Las armas de los rivales vuelven a tomar la luz del lugar:** brillaban a oscuras. Y en placas viejas el fusil propio salía negro; corregido (`docs/CLIENTE_LIVIANO.md`).
- **MEDIR:** nueve lugares de la torre, qué frena, y al lado lo que dio la vez anterior.
- **Android 6 en adelante y teléfonos de 32 bits.** Hasta ahora el APK pedía Android 7 y 64 bits: por eso no se instalaba en otros teléfonos. Probado en la nube en tres teléfonos virtuales de 32 bits (Android 6 con 1 y 2 GB, Android 7 con 2 GB): instala, baja todo, entra y juega sin cerrarse; en uno, hasta el resultado. **Sin probar en un teléfono viejo de verdad**, que va a ir más lento. Con poca memoria o placa vieja arranca con la imagen más liviana. Cómo se hace: `docs/CLIENTE_LIVIANO.md`.
- **La pantalla de descarga** es la misma torre de la portada, con botón para bajar el APK nuevo cuando haga falta. La vieja todavía era blanca y con el muñeco de anatomía.
- **Descarga:** los paquetes viajan comprimidos. Lo obligatorio baja de 265 a 167 MB. El mapa queda en 238 MB (antes 261, con el liviano aparte). El APK sube de 35 a 60 MB porque lleva dos procesadores. Quien ya jugaba baja 86 MB, el mapa y el APK.
- **La familia M4 no se rehízo:** se probó liberarla de su textura en pedacitos y sólo bajaba un 2 %; sus triángulos son detalle modelado. De lejos usa versiones de 1.500 o menos.
- **Hay que instalar este APK a mano una vez**; después se sigue actualizando solo.
- **Publicada (v511, 28/12/2026).** Verificado en el contenedor. Sin probar en el Z2356.

## 0.99.19 Armas, láser y accesorios rehechos con menos triángulos (28/12/2026)
Dueño: «revisá las armas, el láser y los accesorios; si algo está de más, ajustarlo, hacer retopología en todo lo que se pueda».
- **Retopología de las 71 armas y de 77 accesorios y objetos** (miras, láseres, silenciadores, caños, empuñaduras, cargadores, culatas, botiquines): 327.302 → 224.990 triángulos, con la misma textura. Armas solas: 227.047 → 151.533. Se sacó lo que no se ve
  desde ningún lado y se juntaron puntos sin que la forma se corra más de medio milímetro. Cómo se hace: `tools/armas/README.md`.

| Arma | Antes | Ahora | | Arma | Antes | Ahora |
|---|---|---|---|---|---|---|
| SCAR‑H | 11.478 | 4.083 | | M16 | 12.204 | 5.432 |
| Vector | 15.971 | 6.932 | | G36C | 8.816 | 3.408 |
| AUG | 15.999 | 8.633 | | MP5 | 6.043 | 2.704 |
| AK‑47 | 5.452 | 2.469 | | M1911 | 5.046 | 1.838 |

- **Las que casi no bajan:** la familia M4 (M4 con silenciador 10.888 → 10.036, M4 de tirador 11.463 → 9.241, M4A1 9.279 → 7.178) y las tres bullpup simples. Su textura está cortada en pedacitos y juntar puntos la correría; para bajarlas más habría que rehacerles la textura.
- **El arma de los rivales es liviana también con mira o cargador especial.** Al ponerle una mira, el arma perdía sus versiones para lejos y se dibujaba entera a cualquier distancia (`piezas.gd › parte`).
- **Láser:** el haz nace a menos de 8 mm del aparato en las 57 armas que lo llevan, de los dos lados, y no se despega al girar, caminar ni correr en 1.ª ni en 3.ª persona. La prueba `tests/laser_shots.tscn` medía mal (contra la boca del caño y con el signo al revés) y no fallaba nunca; ahora falla sola.
- **Botones y textos:** vida, balas, reloj, piso y plata se vuelven a dibujar sólo cuando cambian; en cada cuadro queda la cruz, el arco de la granada y las marcas del mapa (`hud.gd`, `hud_incursion.gd`).
- **MEDIR › SIN BRAZOS NI ARMA** no apagaba nada; ahora sí.
- **Descarga:** paquete propio para las armas (`armas`, 4,6 MB): el de personajes (163 MB) no se vuelve a bajar.
- **Medido en el contenedor**, detalle 50 %, misma oficina con tres rivales y SCAR‑H: 119.624 → 106.831 triángulos en pantalla; brazos y arma, 20.602 → 13.207; un rival a 3 m, 38.408 → 25.308; a 20 m, 9.057 → 4.824. **Sin probar en el teléfono.**

## 0.99.18 Puntos de habilidad (27/12/2026)
Dueño: «¿se paga con experiencia y te las quita? No debería; esos puntos se obtienen subiendo experiencia, obvio».
- El árbol se paga con **puntos de habilidad**, que se ganan al subir de nivel: 1 por nivel hasta el 10, 2 hasta el 20… 5 hasta el 50 (149 en total), y después uno cada 1.500 XP. La experiencia no se gasta. Cada paso cuesta 1, 1, 1, 2, 2, 2, 3, 3, 3 y 4
  (22 una habilidad entera) y sigue pidiendo nivel. Lo que ya se subió con la 0.99.17 queda.
- TU OPERADOR dice cuántos puntos hay y cuánta experiencia falta para los próximos; el final de la partida avisa los ganados.
- **Verificado en el contenedor. Sin probar en el teléfono.**
- **MEDIR (AJUSTES › IMAGEN) ahora se puede comparar de un día para otro.** El dueño lo corrió dos veces en el Z2356 (nativa y 720) y la segunda tenía 41 mil triángulos más: los tres rivales de la medición salían del reparto de la partida, que mira lo guardado, y eran otra gente con otro equipo. Ahora llevan siempre lo mismo (`medir.gd › _fijos`). Además estaban congelados con los brazos abiertos: al cambiar de piso la partida los dormía.
- **MEDIR dice QUÉ FRENA:** en la misma oficina apaga una cosa por vez (rivales, mapa, brazos y arma, botones, cuentas del juego, resolución) y muestra cuadros por segundo, milésimas y triángulos de cada una. Tarda un minuto más.
- **Equipo prestado:** si el arma que te prestaba el armero no era tuya (MP5 del «PASILLERO»), al arrancar se le vaciaban los cargadores: entrabas con los 2 de cortesía en vez de 5 y las balas quedaban en tu alijo. `rejilla.gd › _a_cargadores` ahora también cuenta lo que llevás puesto. La prueba (`tests/encargos`) recorre los cinco equipos; antes sólo veía el del día.
- Verificado en el contenedor: dos mediciones con datos guardados distintos dan los mismos triángulos (diferencia máxima, 8). Falta correrlo en el teléfono.

## 0.99.17 Tu operador mejora: habilidades, especialidades y rivales según tu promedio (27/12/2026)
Dueño: «¿hay un árbol de mejora? ¿y funcionan las especialidades?… realistas como el radar, trampas, uno que escucha mejor, el rápido, el que tiene un espacio más pero va más lento… si uso más radar gano más exp para eso… los bots
lo mismo aprenden y mejoran… ir variando según mi promedio de kill… el de extracción y el de partidas rápidas en mis estadísticas».
- **TU OPERADOR** (`systems/ui/operador_ui.gd`, botón MEJORAR en la portada): HABILIDADES, ESPECIALIDADES y TUS DATOS.
- **Árbol de habilidades** (`systems/actor/habilidades.gd`): 16 en cuatro ramas, de 10 pasos. Se pagan con la experiencia del operador (gastarla no baja el nivel), cada paso cuesta más (300 → 10.500 XP, 39.000 una entera) y pide nivel
  (1 → 30); la de abajo se abre con la de arriba en 3. Puntería: apuntado, puntería, control, sangre fría. Manos: recarga, cambio de arma, cambio de hombro, manos rápidas. Movimiento: paso apuntando, agachado, fondo físico, espalda.
  Sentidos: oído, paso sigiloso, perfil bajo, aguante. Valen en extracción y en partidas rápidas.
- **Ocho especialidades** (`systems/actor/especialidades.gd`): RADAR (marca al que se mueve, no al quieto), TRAMPERO (cable con carga: agachado se pasa por arriba), ESCUCHA (oye más lejos que con auriculares y ve de dónde viene), VELOZ, CARGA (1 a 4
  casillas más, más lento), MÉDICO, TIRADOR y FANTASMA. Cada una tiene algo fijo y un botón. **La experiencia va a la que usás y sólo por usarla bien**; nivel 10 con 9.500. Las casillas de CARGA están en la bolsa; al dejarla, lo que no entra va al alijo.
- **TUS DATOS** (`systems/modes/datos.gd`): promedio (bajas por muerte) separado de extracción y rápidas, con las últimas doce partidas. También en la portada, en CUENTA y al terminar cada partida. Cuenta desde esta versión.
- **Rivales**: su nivel medio sale de tu promedio reciente en ese modo y cada uno varía. Llevan las mismas habilidades y especialidades, las usan, y eligen más seguido las que les vienen funcionando contra vos (`rivales.gd`).
- **Arreglado:** la adrenalina no se terminaba nunca (el que la usaba quedaba 1,5 veces más rápido hasta el final), y el dibujo del botón RECARGAR estaba cortado.
- `systems/ui/noise_overlay.gd` ya no se usa, pero no se puede borrar sin APK nueva (tiene `class_name` y entra en la firma).
- Prueba nueva: `tests/habilidades.tscn` (con una carpeta, saca fotos).
- **Verificado en el contenedor. Sin probar en el teléfono.**

## 0.99.16 Menús nuevos, tu operador en la portada y la Armería con el arma sola (27/12/2026)
Dueño, con una imagen de cómo lo quiere: «meter este estilo; al fondo sigue la torre nada más, y sobre el piso nuestro operador equipado como lo tenemos»; «ver sólo el arma, la doy vuelta, y que se vea cómo se mira por la mira sin
ir a probar»; «si toco el cañón, abajo deberían salir los cañones… y debería salir comprar así con mejoras y de fábrica»; «¿por qué se siguen viendo las balas feas?».
- **Estilo de todos los menús** (`kit_ui.gd`, `ui_theme.gd`): esquinas cortadas, y resplandor en las tarjetas que importan. Sale de `K.caja`, `K.placa`, `K.recorte` y `K.barra`; ninguna pantalla lo hace por su cuenta. Logo nuevo (`tools/ui/logo.py`).
- **Portada**: la torre de fondo, siempre y entera (cartel y piso), y **tu operador parado adelante** con lo que lleva a la extracción, su arma y su reflejo (`operador_portada.gd`); tocarlo abre PREPARAR EQUIPO. Barra de arriba con su cara, nombre,
  nivel y créditos; campana con avisos de verdad (refugio, encargo listo, sin arma). Las fotos que rotaban salieron. El sobre de la imagen del dueño no se puso: no hay correo en el juego.
- **MI EQUIPO de las partidas rápidas** ya existía pero sólo se veía en el último paso: ahora está en la portada y arriba en los cuatro pasos. Se entra con lo que tenés y con lo que compres, y no se pierde.
- **Armería: el arma sola** (`visor_arma.gd`): se gira para cualquier lado, se acerca hasta seis veces y cada parte dice qué lleva. **Tocar una parte muestra abajo todo lo que va ahí**: la de fábrica, las tuyas y las que se venden. Tocar una la prueba
  puesta, con las cifras comparadas. Un arma nueva se compra DE FÁBRICA o CON MEJORAS; a una tuya se le compran sólo las mejoras elegidas. Lista MIS ARMAS. Salieron ARMAR Y COMPRAR y CAMBIAR PIEZAS.
- **POR LA MIRA** (`por_la_mira.gd`): los mismos brazos, arma y lente de la partida en un polígono, con un rival a 10, 25, 50 o 100 m. Sirve con piezas sin comprar, y también está en el banco de piezas. Necesita el paquete de 1.ª persona.
- **Balas**: la Armería usa las mismas fotos de la tienda. Se borraron los 76 cartuchos de tono plano (`assets/ammo/cartridges`, 2,9 MB) y su generador.
- Prueba: `tests/flujo.tscn` compra tocando las partes del arma, de fábrica, con mejoras y para una propia.
- **Verificado en el contenedor. Sin probar en el teléfono** (falta medir cuánto cuesta la portada con el operador en 3D).

## 0.99.15 Encargos, refugio, equipo prestado, informe de muerte y curaciones (27/12/2026)
Dueño: «me gustaron la 1, la 2, la 3 y la 5… un cartel nomás que diga médico… que sea así atractivo»; «la venda es para evitar que yo me muera, no para curarme».
- **ENCARGOS** (`systems/modes/encargos.gd`, `systems/ui/encargos_ui.gd`, `data/encargos.json`): cinco personas y 29 encargos con premio en plata, experiencia y equipo. Los cinco del CONTACTO enseñan el juego y presentan
  al MÉDICO y al ARMERO (con 2 y 3 cumplidos), al CONTRABANDISTA (4) y al INFORMANTE (5). No hay que aceptar nada: cuentan todos a la vez y uno se sigue en pantalla. Seis objetos propios (`enc_…`) se esconden en su sector
  sólo mientras alguien los pide, siempre en un mueble que no necesita llave. Lo que se junta queda aunque te bajen; traer algo o salir de cierta manera, sólo si salís. Las personas son una placa con su oficio: sin retrato todavía.
- **TU REFUGIO** (`refugio.gd`, `refugio_ui.gd`, `data/refugio.json`): taller (reparar 20, 40 y 60 % más barato, mejor préstamo, y el casco y el chaleco vuelven al 70 %), enfermería (cosas gratis una vez por día y curarse 10, 20 y
  30 % más rápido) y depósito (hasta 80 casillas más y lo valioso se vende hasta 15 % mejor). Se mejoran con lo que se trae. La ficha de cada objeto dice quién lo pide y «vender lo de valor» aparta lo que falta para la próxima mejora.
- **EQUIPO PRESTADO** (`prestado.gd`): botón debajo de PREPARAR EQUIPO. El armero presta un equipo que cambia cada día; lo propio queda guardado y vuelve igual al salir, al caer, al abandonar o si el juego se cierra. Lo juntado se vende y
  te queda el 50 % (60 % con el depósito completo). Sólo en RECONOCIMIENTO; los encargos cuentan.
- **INFORME DE MUERTE** (`informe.gd`, `informe_muerte.gd`): quién, con qué arma y bala, a qué distancia y de qué lado, cuánta vida le quedaba, los últimos seis golpes con lo que hizo cada protección, cómo quedó cada placa y un consejo.
  Si te desangraste, dice de quién fue el último tiro.
- **CURACIONES revisadas** (`curar.gd`, `c90_heridas.gd`): **la venda deja la vida quieta y ya no la sube** (cierra todos los sangrados menos el cuello, que sigue goteando hasta operarlo). El torniquete corta el peor de un brazo o una
  pierna y ese miembro no vuelve a sangrar hasta operarlo. Suben la vida la inyección, el botiquín y el kit quirúrgico. Los rivales siguen las mismas reglas y a veces sólo se vendan. Textos corregidos.
- Portada: ENCARGOS, REFUGIO, ARMERÍA y TIENDA en cuatro botones; RANKING pasó a la fila de abajo.
- Prueba nueva: `tests/encargos.tscn` (con una carpeta, saca fotos; `solo:datos|prestamo|jugar|muerte`; `liviano`).
- **Verificado en el contenedor. Sin probar en el teléfono.**

## 0.99.14 Cada rival cuesta según cuánto se lo ve (27/12/2026)
Dueño: «al haber varios rivales en un mapa baja mucho los fps… hasta 22. ¿Tenemos calidad baja, media y alta según distancia?».
- **`systems/actor/segun_distancia.gd`:** cuatro versiones del rival (0–6, 6–12, 12–22 y más de 22 m). Las de lejos son mallas aparte con menos puntos: el teléfono mueve con los huesos todos los puntos de la malla aunque dibuje pocos triángulos, y con los LOD del motor eso no bajaba nunca. Con una mira con aumento la distancia se divide por el aumento.
- **El contorno del arma ajena sólo se dibuja de cerca** (era dibujarla dos veces) y de lejos usa antes su versión liviana.
- **De lejos o fuera de la vista la pose se calcula 25, 15 o 10 veces por segundo;** la posición y los disparos siguen en todos los cuadros. Al morir, todo vuelve a la versión entera.
- **Versiones para lejos rehechas** (`tools/oliver/lejos.py` → `assets/piezas/lejos.res`, 0,4 MB): el reductor del motor borraba partes. La gorra de patrulla quedaba con el 46 % de su superficie y la versión más lejana del cuerpo, sin cabeza ni manos.
- **El control «brazo dentro del torso»** (`c90_arm_clear.gd`) mide el torso una vez por cuadro y no por cada punto: mismo resultado, menos cuenta. También rige para el jugador.
- Medido en el contenedor con ocho rivales (`tests/costo_gente`), por rival:

| Distancia | Dibujos antes → ahora | Triángulos antes → ahora | Puntos con huesos antes → ahora |
|---|---|---|---|
| 3 m | 9 → 9 | 38.685 → 38.408 | ≈ 20.000 → 19.857 |
| 12 m | 9 → 7 | 27.992 → 14.065 | ≈ 20.000 → 10.668 |
| 20 m | 9 → 7 | 19.756 → 9.057 | ≈ 20.000 → 6.450 |
| 32 m | 7 → 5 | 15.032 → 3.331 | ≈ 20.000 → 4.235 |

- **Sin probar en el teléfono:** falta saber cuántos cuadros por segundo recupera.

## 0.99.13 Equipo a la vista, la mano en la empuñadura y el AK VEIL (27/12/2026)
Dueño: «si agregó ese accesorio debe agarrar de ahí; y si lo saco, del guardamanos. Debe ser dinámico».
- **La mano de apoyo toma la empuñadura delantera** que tenga puesta el arma (vertical, corta, panal, con patas y angular), en 1.ª y 3.ª persona, en los dos hombros, y también los rivales. Se pone, se cambia o se saca en el momento y la mano se acomoda sola; sin empuñadura, vuelve al guardamanos. Con el **tope de mano** se sigue tomando el guardamanos, detrás de la cuña: es como se usa.
- La toma se resuelve una vez por pieza, con colisión contra su malla (`tools/agarre/resolver_manoplas.py` → `data/agarres_manopla.json`); el juego sólo aplica la pose (`agarre_op.manopla`, `c90_arm_ik._con_manopla`, `brazos_1p._tomar_arma`).
- **En 18 armas largas la empuñadura colgaba más adelante de lo que llega el brazo:** se corrió hacia atrás sobre el guardamanos (`data/montajes.json`, `abajo`), y si falta un poco el hombro se adelanta. En tres con el guardamanos muy adelante el arma se arrima al hombro 1 a 3 cm (`atras`).
- **El índice de la mano de apoyo se cierra en todas las empuñaduras** (en algunas quedaba apuntando hacia adelante); el de la derecha, siempre en el gatillo.
- **Nadie salía equipado al actualizar sin reinstalar (dueño: «los enemigos no van equipados, ni yo»).** Al abrir, `Profile` leía `data/gear.json` y los demás catálogos antes de que se montara la actualización, y quedaba el de la APK instalada: sin modelos, ni el operador ni los rivales llevaban nada, y los lugares del inventario salían vacíos. `systems/core/al_dia.gd` los vuelve a leer al entrar a la pantalla principal. Reproducido con la APK 0.99.11 y los paquetes publicados de la 0.99.12. `tools/test_cliente_liviano.sh` lo cubre (1a) con una APK de catálogo viejo. **Todo catálogo nuevo que lea un guion congelado va en `al_dia.gd`.**
- **Cada arma admite lo que le queda y le sirve** (`piezas.gd`): fusiles de precisión y tiradores sin empuñadura ni linterna (sólo bípode); subfusiles y escopetas sin miras de mucho aumento; escopetas sin apagallamas ni compensador. Lo que ya estaba puesto y no va más vuelve al alijo.
- **Conversión VEIL (AKV-47):** lugar nuevo CONVERSIÓN. Cambia de una vez guardamanos, riel, culata, empuñaduras y freno del AK-47, con su silueta y las empuñaduras color baquelita. Nivel V, $ 12.500; también en el botín, raro. Reemplaza unos 2.800 triángulos del arma por 2.700.
- **Equiparse tocando el cuerpo:** en PREPARAR EQUIPO, tocar un lugar (o CABEZA, CHALECO… en el contrato) abre qué ponerse ahí: lo puesto, lo del alijo y lo de la tienda, con un botón. La tienda se filtra por parte del cuerpo. La protección de nivel 2 se vende desde el nivel 1.
- Fotos del equipo hechas de antemano (`tools/oliver/fotos_equipo.tscn`): ya no dependen de que el teléfono las dibuje.
- Pruebas nuevas: `tests/manopla`, `tests/equiparse`. **Sin probar en el teléfono.**

## 0.99.12 Un solo operador, vestido por piezas (27/12/2026)
Pedido del dueño (26/12/2026): traer el equipo de Operación Nexus y usar un solo personaje. Todo en `docs/EQUIPO_OLIVER.md`.
- **Oliver reemplaza a los operadores anteriores**, para el jugador y los rivales. Se borraron los modelos, cascos, chalecos y mochilas viejos.
- **Siempre lleva chaleco, cinturón y bolsa reglamentarios.** El resto se compra o se encuentra, cada pieza con su color.
- **31 piezas** en diez lugares del cuerpo, más seis camuflajes guilli. Chaleco, cinturón, bolsa y algunos cubre ingle dan espacios.
- **Cargadores del fusil propio en los bolsillos**, tantos como quedan; la recarga los saca de ahí y el usado va a la bolsa.
- **Curas nuevas:** jeringa en el muslo, venda que queda puesta, torniquete con las dos manos y el fusil a la espalda. El torniquete pasa de 1,7 a 3 segundos.
- **Dos mochilas propias**, Asalto y Travesía, del mismo estilo que las de Nexus.
- **Guilli:** esconden según la luz del lugar; pierden parte de la ventaja al caminar y toda al correr.
- **Botín:** las piezas aparecen al azar en MERIDIANO y las llevan los rivales.
- **Partidas rápidas:** mochila y visión nocturna sólo pesan.
- **Lo que se había comprado y ya no existe se devuelve en créditos**, con un aviso en PREPARAR EQUIPO. Ya no hay hombreras; los costados, sólo con el Muralla.
- **Verificado en el contenedor:** 29 pruebas generales y 19 propias con 0 fallas; incursión en MERIDIANO con 0 fallas; descarga de código y de los dos mapas bien. La incursión en la torre vieja (fuera del menú) sigue dejando 5 rivales trabados, igual que en la 0.99.11.
- **Descarga:** unos 92 MB (personajes y equipo).

### Botín, armas y heridas (27/12/2026)
Pedido del dueño, entero en `docs/PEDIDO_BOTIN.md`.
- **Cargadores:** cada arma usa el suyo, se encuentran, se les sacan a los caídos y se les meten balas sueltas. Uno puede ir puesto en el fusil. En la rejilla se ve la foto del cargador real de cada arma (`tools/objetos/fotos_cargadores.py`) con la bala asomada y la punta del color de su tipo; la ficha dice en qué armas va.
- **Tambor de 60 rehecho como una sola pieza:** la carcasa sube y se afina hasta el brocal, con las costillas del cargador. Antes parecía pegado. El juego tenía dos copias y usaba la vieja: quedó una.
- **Lo que se agarra desaparece:** el arma tirada al lado del caído, y también el casco, el chaleco o la mochila que tenía puestos (`incursion._desnudar`, `tests/saqueo`).
- **Clase NEGRA (VI):** casco, chaleco, protector de cuello y mochila OBSIDIANA, armas de edición negra, diamante y moneda. No se compran: se encuentran, o se le sacan a uno de los pocos rivales que los llevan.
- **Fichas:** clase, rareza, munición con el color de la punta, lo que hace y lo que cuesta cada una.
- **19 piezas de arma nuevas** (51 en total): segunda mira en el riel (lupa detrás de la holográfica, réflex de respaldo arriba del aumento), silenciadores, frenos, caño ventilado, empuñaduras, culatas y base de tirón para el cargador.
- **Equipo:** cuatro cascos, cuatro lentes, auriculares Eco, protector de cuello, cuatro mochilas; Travesía sin el rollo. Seis camuflajes nuevos para edificios; se retiraron ladrillo, azulejo y hormigón (al que los tenía se le cambian por otro).
- **Cuello:** un tiro ahí sangra siempre y sólo lo cierra el kit quirúrgico; la venda apenas lo frena. Brazos y piernas, con torniquete o venda. Hasta curarse se deja rastro de gotas, y los lentes azules lo hacen ver.
- **Inyección de estamina**, en botiquines, cajas militares y tienda.
- **Autos con alarma:** algunos suenan al abrirlos y se oyen en medio edificio.
- **Armas con contornos y detalle:** filos gastados, juntas oscuras, ranura de contorno con relieve, tono por paño y grabado del modelo y el calibre en las 71; las piezas llevan el mismo tratamiento. Se pintó sobre las texturas horneadas (`tools/objetos/retoque_armas.py`): mismo tamaño de imagen y mismos triángulos. En disco pasan de 14 a 23 MB.
- **Verificado en el contenedor:** 29 pruebas generales, las propias (con `tests/saqueo`, nueva), incursión completa y descarga de código y mapas, con 0 fallas.
- **Sin probar en el teléfono.**

## 0.99.11 MERIDIANO LIVIANO, el mismo edificio con caras planas (26/12/2026)
Pedido del dueño (26/12/2026): probar en MERIDIANO el método de «mapas livianos» de Operación Nexus, sólo en EXTRACCIÓN, para compararlo con el de siempre. Todo en `docs/MERIDIANO_LIVIANO.md`.
- **EXTRACCIÓN › MAPA COMPLETO / MAPA LIVIANO.** Mismo plano, botín, puertas, rivales y salidas; cambia sólo lo que se dibuja. Es un paquete aparte y se baja sólo si se lo elige. Las partidas rápidas van con el completo.
- **Cada mueble es una caja o un prisma de pocos lados**; cajones, manijas, teclas, platos, cuadros y zócalos quedan en la imagen. Las bolas del bowling siguen redondas. Entre 20 y 35 % de los triángulos en casi todos los sectores.
- **Por ahora, prueba con cuatro sectores** (oficinas, restaurante, bowling y banco); el resto se ve como siempre.
- **Control nuevo** (`tools/mapas/liviano_control.py`): nada que frene puede ser invisible.
- **Imagen nueva, horneada en Blender al doble de definición**, con cantos biselados en la luz y reflejos en pisos, metales y maderas.
- **MEDIR compara las dos versiones** en el teléfono, sólo en lugares ya convertidos, y prueba también dibujar un solo lado de cada cara. Los rivales de la medición son los mismos en todas las pasadas.
- **Horneado:** las caras que caían en el mismo plano salían negras; ahora se separan 0,3 mm.
- **Sin probar en el teléfono.**

## 0.99.10 MERIDIANO, el mapa único, y partidas rápidas por modo
### MERIDIANO: plano del mapa nuevo
Pedido del dueño (26/12/2026, `docs/PEDIDO_COMPLEJO.md`): un solo mapa, nuevo, del que salgan también las partidas rápidas. La Fábrica de Vidrio Blindado se canceló.
- Plano general con 103 sectores (30 niveles, tres de ellos bajo tierra, y azotea; 65.040 m²), sus puertas, escaleras y salidas en `data/mundo.json` (`tools/mundo/plano.py`); lámina en `docs/meridiano/`; reglas y estado de obra en `docs/MERIDIANO.md`.
- **Trece sectores anchos nuevos:** supermercado y su depósito, banco, bowling, pileta, cine, gimnasio, laboratorio, electrónica, muelles, sala de máquinas, armería y terraza. Más la estación del EXPRESO 47 bajo la torre, el estacionamiento y la galería de dos pisos.
- **EXTRACCIÓN ya es MERIDIANO:** el edificio entero en los seis contratos; cambian los rivales (9 a 18), el tiempo y lo que vale el botín.
- **Seis salidas:** helicóptero, tren (hay que darle paso), auto (con su llave; de uno a tres por partida), portón de los muelles, persiana de la entrada y tirolesa. Los rivales usan las mismas. Un botón muestra cómo está cada una y guía hasta la elegida.
- **Llave general de la luz** en la sala de máquinas: deja el edificio a oscuras dos minutos y medio.
- **Puntos de interés:** 82 cajas fuertes, 23 cajeros, 16 vitrinas de joyas, 100 registradoras, 66 obras de arte. Forzar un cajero o romper una vitrina se oye lejos.
- **Arreglado:** las tarjetas de la bóveda y del búnker no se escondían en el mapa nuevo; el botín de los cajeros era el de una caja registradora.
- **Partidas rápidas dentro de MERIDIANO:** 17 arenas (`docs/MERIDIANO.md`), pedazos cerrados del mismo edificio, sin nada nuevo para bajar.
- **MEDIR** ahora recorre MERIDIANO (galería, estación, cocheras, hotel y terraza).
- **Sin probar en el teléfono.**

### La gente se cruza (ritmo de la incursión)

Jugada entera con bots (22 minutos, 16 rivales), en MERIDIANO casi no había peleas: **2 bajas y 5 extracciones**, porque son treinta niveles. `systems/modes/ritmo.gd`:
cada partida tiene una **franja caliente** de siete pisos con más gente (y donde cae más plata), y cada 16 a 30 s un grupo que está sano y sin apuro **oye a otro** y va a mirar
ese piso, por las escaleras de siempre y con error. Contra vos hay freno: un grupo por vez, y calma de 80 a 150 s después de cada pelea. Con la misma prueba: **10 bajas y 8
extracciones** (semilla 31); a donde espera el jugador fueron 6 veces en los 22 minutos. Las peleas que nadie ve cortan un poco menos (× 0,6). Medido en el contenedor.

### Restaurante y penthouse propios

`nf_restaurante` (recepción, salón con vista, barra, cocina, cava con caja fuerte atrás de las botellas) y `nf_penthouse` (la casa del dueño del edificio, con un cuarto seguro
que tiene dos puertas: una blindada desde el vestidor y otra que da al lavadero). Antes esos pisos repetían otros.

### La descarga: el juego abre enseguida y MERIDIANO se baja solo
- **El lanzador ya no espera por el mapa.** Baja lo chico, abre el menú y ahí MERIDIANO se baja solo, con BAJANDO e INSTALANDO en su botón (`paquetes.gd`). Hasta la 0.99.9 había que esperar 333 MB de mapas antes de ver el menú.
- **Viaja comprimido** (`tools/comprimir_pck.py`, `.pckz`: tramos de 16 MB con Zstandard): son 238 MB de descarga y 475 en el teléfono, con todos los mapas adentro. Ahí queda como un paquete común, así que cargar un piso cuesta lo mismo. Se verifica lo bajado y lo abierto, en otro hilo.
- **Lo nuevo no se monta en medio de una partida** (`ocupado`). El edificio de la 0.99.9 no se confunde con MERIDIANO: si es lo único que hay, pide bajar.
- **Arreglado:** si faltaba el mapa, BAJAR en una partida rápida no encontraba qué bajar (las arenas `mer_*` vienen adentro de MERIDIANO: `paquetes.de`).
- **Imágenes sin huecos** (`tools/mapas/reempaquetar.py`, lo llama `preparar_torre.py`): dos piezas del subte ocupaban 4096 × 4096 y 3584 × 3584 con más del 80 % vacío por un caño que cruza toda la estación. Se reacomodan sin tocar un píxel de lo que se ve:
  el subte baja de 49 a 34 MB en la placa, cada cochera de 9–10 a 7 y los autos para escapar a un tercio.
- **Fotos del menú:** 23 → 2,4 MB en el paquete de código (se guardaban sin pérdida). La portada muestra el edificio y ocho de sus lugares.
- Pruebas en el contenedor: `tools/test_mapas.sh` (baja, corte, instalación, archivo dañado) 3 de 3. Falta medir en el teléfono cuánto tarda INSTALANDO.

### Se ve todo lo que hay que ver (30 niveles comparados punto por punto)
- **Pasos entre sectores:** cada sector trae su pared de medio metro y el paso queda como un túnel de 1 m; `torre_visibles.gd` sólo reconocía pasos de hasta 35 cm y del otro lado se veía vacío. Ahora reconoce hasta 1,1 m, y parado adentro del túnel se ven los dos lados.
- **Puerta cerrada que da a otro sector:** el marco es del vecino y se dibuja (sólo la pieza que lo tiene, no el ambiente entero). **Caños y vigas largas:** cada pieza sabe todos los ambientes que tiene al frente. Las dos cosas las calcula una vez `tools/mapas/alcance.py` (lo llama `preparar_torre.py`) y viajan en `h/indice.json`.
- **Espacios sin ambiente propio** (la vía delante y detrás del tren, las esquinas de la azotea, el aire a los costados de la torre): lista `vista` de `tools/mapas/torre_juego.py`.
- **Más barato:** no se vuelve a mirar por donde ya se miró y cada hueco se proyecta una vez por cuadro.
- **Contado en el contenedor** (`tests/visibles_torre.tscn`, 18 a 24 vistas por nivel, sin rivales; promedio): estación 23 → 17 dibujos; subsuelo 65 → 19; planta baja 86 → 22; primer piso 138 → 26 (182 mil → 40 mil triángulos); terraza 44 → 22. Diferencias: ninguna de más de 20 puntos. Con cinco rivales cerca (`tests/visibles_gente.tscn`): 0 diferencias. Falta medir en el Z2356.

### El techo del shopping desde las ventanas
- Desde los pisos altos se veía la calle donde está el shopping, y la terraza parecía flotar. Ahora se ve el techo con sus equipos y la terraza entera (`techos.webp`, 59 KB, una foto desde arriba de lo ya horneado: `tools/mundo/techos.tscn` y `techos.py`). Un dibujo y 48 triángulos (`mundo_map.gd`, `_hacer_ciudad`). La ciudad se dibuja más lejos (230 m), así nada de la terraza queda tapado por ella.

### Un solo mapa en el menú
- **Se retiran los siete mapas de antes** (represa, petrolera, tren, barco, hospital, laboratorio y contenedores): no salen en el menú, no se publican y el juego los borra del teléfono al leer la lista nueva (`paquetes.gd _retirar`; unos 80 MB menos). Los archivos siguen en el repositorio.
- **Las partidas rápidas son 18 arenas de MERIDIANO** y vienen con él: no hay nada más para bajar. CONQUISTA DE VAGONES se juega ahora en el túnel (EXPRESO 47: `mer_expreso`), con el tren parado en el medio y bases en las dos puntas.
- Contratos del día de mapas nuevos, y uno por salir con vida de MERIDIANO (`data/economy.json`).
- **Nadie aparece adentro de un ascensor cerrado** (PISO 14) y el fondo de la pileta vacía cuenta como su piso (antes los caminos desde ahí no llegaban a ningún lado). Pruebas: `tests/apariciones` en las 18 arenas y `tests/mundo`, 0 fallas.

### Partidas rápidas: primero el modo
Pedido del dueño (26/12/2026): «Hacé ese nuevo menú partida rápida: elijo el modo y se despliega el mapa y sus configuraciones, yo elijo cuál y qué van a aparecer. Si es 5 V 5 o Bomba o lo que sea.» Sigue `docs/REGLAMENTO_MAPAS.md` §2.
- **Cuatro pasos siempre a la vista: MODO → MAPA → REGLAS → JUGAR** (`systems/ui/elegir_partida.gd`). Cada modo muestra sólo sus mapas aprobados, y cada mapa sólo las cantidades que admite (de 1 VS 1 a 6 VS 6). Las reglas vienen puestas en lo
  recomendado: se tocan o se juega directo. RECOMENDADO las devuelve.
- **Lo que se elige llega a la partida:** bajas o puntos para ganar, duración, volver a entrar, fuego amigo y lo que cada modo agregue en `data/modos.json`. Vale también para OTRA VEZ y se lee en la pantalla de carga.
- **Se acuerda** de lo último de cada modo, también al volver de una partida. ATRÁS no pierde nada. Los guardados de antes siguen sirviendo.
- **AL AZAR** en la portada: un toque y a jugar, sólo con modos aprobados y mapas ya bajados.
- **Mapa sin bajar:** se baja desde su tarjeta o después de elegirlo, sin perder lo elegido. **Sin foto:** color de su tema e icono, hasta que llegue la portada.
- **Para el dedo y el ojo:** letra de 16 o más (18 lo que se lee) y botones de 48 o más, con 8 de separación, en la pantalla de 1600×720. Lo mide `tests/flujo.tscn`.
- **La pantalla lee los datos** (`docs/MAPAS_Y_MODOS.md`): un modo, un mapa o una regla nueva no toca el menú. La extracción sigue igual.
- **Sin probar en el teléfono:** todo lo anterior se verificó en el contenedor.

### Reglamento de mapas y modos
Pedido del dueño (26/12/2026): «Acá va un reglamento para los mapas de partidas rápidas. Aplicalos porque en los otros mapas algunos modos no convencen, se vuelve frustrante». Norma: `docs/REGLAMENTO_MAPAS.md`.
- **Qué frustraba** (medido con bots): se volvía a la vista de un rival o en el mismo lugar donde uno había caído; muchos rivales lejanos seguían invulnerables al encontrarlos; las zonas casi no se peleaban y la conquista duraba un minuto y medio;
  en CAZA, cada tiro a la cabeza valía 25 segundos de presa.
- **Volver a entrar, de nuevo** (`systems/modes/aparicion.gd`): busca solo los lugares del mapa, evita los que alguien ve, casi no repite y espera un ratito si todo está a la vista. La torre no cambia.
- **Siete modos nuevos:** BAJA CONFIRMADA, CUARTEL GENERAL, JUEGO DE ARMAS, ELIMINACIÓN POR RONDAS, 1 VS 1, 2 VS 2 y FRANCOTIRADORES, cada uno con su icono, su marca en pantalla y sus órdenes para los bots.
- **Reglas que se eligen:** meta, minutos, volver a entrar (o por oleadas), armas permitidas y fuego amigo.
- **Los de siempre:** la conquista es de tres zonas y dura más; los bots van de a dos y defienden lo suyo; en la bomba avisan y rotan; el maletín pesa y se escolta; empatados, muerte súbita.
- **Orden parejo:** el equipo 1 ya no se procesa siempre primero.
- **Ningún modo nombra un mapa:** alcanza con bases y red de caminos; zonas y sitios, según el modo. Una arena puede ser un pedazo de un mapa grande (`docs/MAPAS_Y_MODOS.md` §3 bis).
- **Fichas con lo medido** (`tools/mapas/ficha.py`): los números, antes y después, y lo que quedó sin medir, en `docs/MAPAS_Y_MODOS.md`. Con la vara del reglamento aprueban DUELO en cuatro tamaños chicos y PRÁCTICA.
- **Los mapas viejos son de paso** (`DE_PASO` en `ficha.py`): mientras no estén las arenas de MERIDIANO también ofrecen los modos que su terreno permite aunque no lleguen a la vara o falte medirlos, marcados `"sin_medir"`. Lo que no puede jugarse ahí por falta de lugar no aparece.
- **Lo que empeoró o no llega a la vara:** caer a menos de 5 segundos de volver pasó de 2,6 % a 4,9 %; TODOS (9,3 %) y CAZA (8,7 %) pasan el tope de 8 %. Queda para las arenas nuevas.
- **Pruebas:** `tests/modos.tscn` (reglas y modos) y `tools/run_tests.sh fichas`. **Sin probar en el teléfono.**

## 0.99.9 Torre amueblada, rivales que juegan de verdad, mapas más fluidos y pistolas bien tomadas
### La torre dibuja sólo lo que se ve por las puertas
Pedido del dueño (25/12/2026): «analizá y aplicá para nuestra torre y quiero saber si ganamos algo… si ganamos, ¿podríamos tener una torre con más detalles y objetos?», con el informe `NIGHTFALL_TECNICAS_PARA_EV.md` de Operación Nexus. Se aplicó el paso 1 (`torre_por_puertas.patch`); los demás no se tocaron.
- **Por las puertas** (`systems/torre/torre_visibles.gd`): desde el cuarto donde está la cámara se pasa de cuarto en cuarto por puertas abiertas, vidrios y pasos; lo que no se alcanza no se dibuja. En la escalera, afuera del edificio o muerto se dibuja el piso entero, como antes.
- **Agregado sobre el parche:** si nada cambió no se vuelve a repartir (`_rehacer`, `_corte_ve`), y **un rival a menos de 7 m en un cuarto que no se ve** tampoco se dibuja (`puede_verse` en `c90_game._update_vision`); aparece en el mismo cuadro en que su cuarto entra en la vista. Antes, de cerca se dibujaba siempre: un rival son unos 30.000 triángulos, más que todo el piso.
- **Puertas:** se sacó el pedazo de piso de la sala de horneado que arrastraba cada hoja y, cerradas, ya no dejan ver por la rendija.
- **MEDIR** (`systems/core/medir.gd`, AJUSTES › IMAGEN, desde el menú): recorre sola cinco lugares de una torre fija y compara antes, ahora y «el doble» (cada pieza dibujada dos veces). Tres minutos, no usa ni toca lo guardado. Es una herramienta: se saca cuando no haga falta.

| Contado en el contenedor (dibujos por cuadro) | Antes | Ahora |
|---|---|---|
| Sólo el piso, 56 vistas en 4 pisos | 29,8 | 13,9 |
| Partida con arma y botones, sin rivales cerca: pisos 3 y 6 | 59 | 41 |
| Igual, cocheras | 47 | 42 |
| Cinco rivales a menos de 7 m: pisos 3, 6 y 12 | 108 (241 mil triángulos) | 64 (163 mil) |

- **La imagen no cambia:** 112 vistas comparadas punto por punto, con y sin rivales; la peor difiere en 11 puntos de 288.000.
- **Peso de la torre:** 146 MB; 132 son imágenes y 5 las formas. Cada m² de superficie pesa 2,9 KB. Los muebles suman unos 10.400 m²: duplicarlos serían unos 30 MB. (La torre amueblada de abajo pesa 158,6 MB.)
- **Densidad:** nuestras oficinas tienen 45 triángulos por m² y el hotel 32; la oficina de PRUEBA NIGHTFALL, 117. Es lo que el dueño ve vacío.
- **Sin medir en el teléfono:** los FPS los tiene que decir MEDIR en el Z2356.

### La torre amueblada
Pedido del dueño (25/12/2026): «es un edificio muy vacío; viste cómo eran las oficinas y habitaciones en el edificio anterior, muchos detalles y muy lindas»; «que al ingresar me den ganas de explorar»; «cuartos de humanos reales, los muebles básicos al igual en oficinas»; «no vayas a llenar de rastros».
- **Los 15 módulos vueltos a hornear** (Cinema3DSHR, Release `mapas-20`) con cuartos completos: cada oficina, habitación, baño, cocina, sala y depósito tiene los muebles que tendría en la vida real, con cosas arriba y en las paredes. Las ideas salen del Edificio 01 y de la PRUEBA NIGHTFALL; las piezas son propias (`tools/mapas/vida.py`, `vestir.py`, `recetas.py`). **Sin rastros en el piso.**
- **Peso:** 146,4 → 158,6 MB. **Forma:** 312.034 → 623.703 triángulos en toda la torre; en pantalla sólo entra lo que se ve por las puertas.
- **Con el doble de muebles se dibuja menos que antes** (contado en el contenedor, 14 vistas por piso, sólo el piso, publicado 0.99.8 → 0.99.9 amueblada): piso 3, de 31 dibujos y 29 mil triángulos a 12 y 37 mil; piso 6, de 26 y 19 mil a 10 y 23 mil; cocheras, de 18 y 17 mil a 13 y 28 mil. Falta medirla en el Z2356.
- **Planos de trabajo afuera de los paquetes:** los `nf_*` viajaban sin usarse en los siete paquetes de mapas. Al salir, esos siete se vuelven a bajar una vez, un poco más chicos.
- **Sin tirón al entrar a un piso:** el lugar donde se para quien revisa cada mueble ya viene calculado en los datos (`botines[].p`): ahorra hasta 50 ms por módulo.
- **Escalera:** la búsqueda de caminos mandaba los últimos escalones al piso de arriba (`torre_nav.cerca`): uno de cada 300 caminos no llegaba.

### Los rivales juegan de verdad
Pedidos del dueño (25 y 26/12/2026): «ellos son los que van a limpiar el mapa… deben medir los riesgos, defenderse, correr si ven que no pueden, usar corte de pastel, sigilo, curarse, cambiar de armas»; «grupos de 2, 3 o 4 al azar»; «hay quienes van a saco o los tácticos que hacen emboscadas»; «un bot más pro usa equipo acorde y combinado; un noob… que vaya mejorando su equipo a medida que lootea».
- **Escuadras** (`systems/ai/escuadra.gd`): solos o de a 2, 3 y 4 al azar. Las que van **a saco** entran rápido y todas juntas; las **tácticas** se apilan en la puerta, cortan el pastel, se reparten las esquinas y se cubren; otras **emboscan** en la escalera o al que vuelve cargado.
- **Miden el riesgo** (`systems/ai/riesgo.gd`): cuántos son, qué arma y protección tienen, cuánta vida y balas les quedan y cuánto llevan encima. Con eso pelean, rodean, esperan o se van corriendo. Al que lleva mucho le conviene más irse.
- **Limpian la torre:** más rivales por contrato (7, 10, 13, 15, 17 y 18), entran de a poco hasta el final, revisan más muebles y salen a extraerse. Dejando al jugador quieto (tres partidas de cada una), en la torre de 4 plantas pasaron de vaciar el 15 % de los muebles a entre 53 y 70 %; en la de 8, del 12 % a entre 41 y 48 %; en la de 12, del 18 % a entre 38 y 47 %. En cada partida se extraen entre 0 y 10 rivales y caen entre 1 y 11. Cuando queda poco para el último helicóptero corren todos, también el que cierra el grupo. Dos compañeros ya no quedan uno dentro del otro: el que está libre se corre, y nadie va a revisar un mueble en la esquina que ya tomó otro.
- **Equipo de la tienda, por nivel** (`systems/ai/equipado.gd`): nuevo, principiante, normal, veterano y chetado. Cada uno trae arma, piezas, balas, placas, casco, mochila, cinturón y remedios que combinan con lo que gasta y con cómo juega. **Siempre hay un nuevo**, que entra con lo puesto y se va armando con lo que encuentra: busca donde suele haber armas, cambia la suya por una mejor, le pasa las piezas, se pone el casco o el chaleco que encuentra y carga mejores balas. Ejemplo de una partida: entró con una escopeta de $950 y terminó con un subfusil de $7.450.
- **Pruebas:** `tests/escuadras.tscn` (juntarse, puerta, esquinas, emboscada), `tests/grados.tscn` (240 rivales por nivel: todo se vende, combina y vale más cuanto más alto) y el resumen de equipo en `tests/incursion.tscn`.

### Pistolas y revólveres bien tomados
Pedido del dueño (26/12/2026): «al camuflado con pistola se le mete el hombro en el torso»; ocho fotos de referencia; «usá colisión para hacer que agarre bien, luego quitala»; «primero la mano hábil, con el dedo ya metido dentro del guardamonte, y luego la otra mano, y como queda naturalmente el brazo».
- **Qué pasaba en 3.ª persona:** el pecho quedaba de costado como con un fusil y la pistola se sostenía por fuera del hombro derecho; el brazo izquierdo cruzaba el pecho y el hombro se hundía en el chaleco. Además las manos usaban una pose genérica y quedaban debajo del arma.
- **Las manos se resolvieron con colisión, afuera del juego** (`tools/agarre/resolver_operador.py`, el programa de los guantes de 1.ª persona): primero la derecha en la empuñadura con el índice en el gatillo, después la izquierda contra el arma y contra la derecha. Una por una para los 5 cuerpos y las 15 armas cortas, porque cada cuerpo tiene los huesos de la mano distintos. **Al juego va sólo la pose** (`data/agarres_op.json`, `agarre_op.gd`): no hay colisiones ni costo en el teléfono.
- **El cuerpo** (`c90_arm_ik._pistola`, `c90_moves.pistola_xf`): pecho de frente, brazos casi estirados, pistola al centro y a la altura del mentón. El arma va en la mano también caminando, corriendo y al guardarla. La recarga se hace delante de la cara, con el cargador entrando por el eje de la empuñadura.
- **El índice va siempre adentro del guardamonte** con pistola, en las dos vistas, y **los dos pulgares van adelante, del lado izquierdo**: el cálculo dejaba cruzar el de apoyo por atrás de la corredera.
- **Dos pistolas estaban cargadas como fusiles** (`flat_pistol_c` y `flat_pistol_f`, `hold` en `data/weapons.json`): se sostenían como un fusil y ocupaban el lugar del arma larga. Ahora son arma secundaria. El que tenga una puesta de principal la conserva ahí hasta que la cambie.
- **Revólveres en 1.ª persona:** la mano trepaba por el lomo hasta el martillo y tapaba la mira; ahora se corta antes (`resolver_agarre.sube`).

### Partidas rápidas más fluidas
Pedido del dueño (25/12/2026): «¿nuestros mapas de partidas rápidas ya usan las técnicas para que vayan más fluidos?… que audite objetos que no se ven y se están dibujando, como la coraza del barco»; «que revise el respawn en la represa: cuando achicó el mapa me deja fuera de los límites».
- **Ya cargaban por cuadrantes, pero dibujaban también lo que tapan las paredes.** Como son mapas quietos, ahora viene calculado qué se puede ver desde cada lugar (`tools/mapas/ver_rapidas.py` → `h/ve*.bin`, celdas de medio metro) y el juego sólo lo consulta (`systems/map/ver_celdas.gd`). Un rival cercano en un cuarto que no se ve tampoco se dibuja.
- **Lo que nadie puede ver se sacó del mapa:** 54.551 de los 238.953 triángulos de LAB-02 (23 %), cerca del 28 % del EXPRESO 47 y 2.196 de LA REPRESA. **La coraza del barco no era un desperdicio:** son 232 triángulos y se ve desde la cubierta; de EL AUSTRAL sobraban 1.152 de 84.018.
- **Memoria de imágenes en la placa** (atlas reacomodados, `reempaquetar.py`): LAB-02 197 → 150 MB, petrolera 78 → 54, barco 56 → 41, hospital 61 → 55, tren 22 → 19, represa 51 → 49.
- **LA REPRESA chica:** el tamaño chico se medía con un rectángulo, y adentro quedaban las dos puntas del coronamiento, del otro lado de las persianas. El que aparecía ahí quedaba afuera de la partida. Ahora vale sólo la parte que se recorre caminando (`nav_mapa._una_sola_zona`), en todos los mapas y modos; la petrolera chica, además, tenía un paso sin cerrar.

| Contado en el contenedor, sin rivales (promedio de las mismas 72 vistas) | Dibujos: 0.99.8 → 0.99.9 | Miles de triángulos |
|---|---|---|
| LAB-02 | 27 → 7 | 67 → 14 |
| HOSPITAL SAN TELMO | 26 → 14 | 42 → 21 |
| EL AUSTRAL (barco) | 23 → 17 | 55 → 35 |
| LA REPRESA | 27 → 22 | 47 → 31 |
| EXPRESO 47 (7 vagones) | 13 → 19 | 129 → 87 |
| PLATAFORMA TIFÓN (petrolera) | 24 → 24 | 51 → 43 |
| PATIO 9 | 15 → 18 | 24 → 22 |

- En los tres mapas abiertos se ve casi todo desde cualquier lado: bajan los triángulos, no los dibujos (lo de afuera va en cuatro trozos). Falta ver en el Z2356 si ahí se nota.
- **La imagen no cambia:** punto por punto contra dibujar todo. La primera pasada encontró una vista del hospital con un cuarto negro por una ventanita; se corrigió (`ver_rapidas.cerrar`) y con los datos finales las 14 combinaciones de mapa, tamaño y largo dan 0 vistas distintas (864 vistas).
- **Pruebas:** `tests/visibles_rapidas.tscn` (dibujos, triángulos y comparación) y `tests/apariciones.tscn` (3.200 apariciones por mapa en todos los modos: 0 fuera de lugar).
- **Dos errores de las partidas rápidas** (salieron de medir 98 partidas simuladas para aplicar el reglamento de mapas): (1) un rival recién aparecido y lejos del jugador no perdía nunca la protección de 1,8 s, porque su reloj estaba detenido: llegaba protegido y los primeros tiros no le hacían nada; (2) en LOCALIZÁ Y DESTRUÍ cada tiro a la cabeza contaba como 25 segundos de presa y la partida se terminaba sola. Los comprueba `tests/rapidas.tscn`.
- Los siete paquetes de mapas se vuelven a bajar una vez.

### Las piezas del arma, donde se compra
Pedido del dueño (25/12/2026): «no puedo modificar mis piezas apenas termino de comprar el arma… si o sí tengo que ir a extracción a cambiar, es muy engorroso»; «hay una pantalla que dice piezas de esta arma, sale ahí en negro»; «revisá cómo hace Black Veil para comprar armas equipadas en el momento».
- **La pantalla negra** (falla desde la 0.99.7): MI EQUIPO › PIEZAS Y BALAS abría el banco sin llenarlo, y quedaban los dos marcos vacíos. El banco ahora se llena solo al abrirse, lo abra quien lo abra (`banco_armas.gd › _ready`).
- **Armar antes de comprar**, como el taller de Black Veil: ARMERÍA › ARMAR Y COMPRAR abre el banco con un arma que todavía no es tuya. Cada pieza que se toca se ve puesta y suma al total (arma + piezas); se paga todo junto con COMPRAR ASÍ, o COMPRAR SOLA. RECOMENDADA pone lo que le conviene a ese tipo de arma y te alcanza. Las piezas que ya eran de esa arma, o sueltas en el alijo, no se cobran.
- **Comprada, queda puesta** y el banco sigue abierto con sus piezas y balas. Desde MI EQUIPO se pone en las rápidas; desde la extracción, en la extracción; desde la portada, en las dos.
- **CAMBIAR PIEZAS** en la ARMERÍA para las armas que ya tenés, y **PIEZAS** en la esquina de cada arma en MI EQUIPO.
- **La munición de la ARMERÍA** es la del lado de donde venís: entrando desde MI EQUIPO compraba balas para el alijo de la extracción, que en las rápidas no sirven.
- **Verificado en el contenedor:** `tests/flujo.tscn` compra desde los tres lados (sola y armada), controla lo que cobra, qué piezas quedan y dónde queda puesta. Las pantallas se vieron en foto. Sin probar en el teléfono.

## 0.99.8 Medallas en las partidas rápidas
Pedido del dueño (25/12/2026): «hago una kill y se va agregando abajo… liviana y bonita, y si no hacés otra eliminación desaparece en un momento»; eligió el estilo Placa entre tres; «sólo partidas rápidas; extracción es más realista y no van estos rellenos».
- **16 medallas** (`systems/modes/medallas.gd` decide cuál, `systems/ui/medallas_ui.gd` la dibuja): placa de blindaje con esmalte y relieve hecha por código (`tools/medallas/medallas.py lamina`), con el operador, la escopeta y la granada del juego. Todas en una imagen.
- **Una baja, una medalla:** sale la de más galones y un renglón dice a quién y cómo. La última va más grande; con más de cinco, las viejas quedan en un número. A los 4 s sin otra baja se van. Reemplazan el cartel «+100 ABATIDO».
- **Cómo se gana cada una:** tabla en `docs/MAPAS_Y_MODOS.md`. El colateral y el tiro a través de una pared salen de la bala real (`c90_shots.fire` anota número de bala y paredes cruzadas).
- **Resumen final:** TUS MEDALLAS (las tres mejores, el resto contado) con bajas, a la cabeza, mejor racha y daño.
- **Extracción sin nada de esto:** ni medallas, ni cuadro en el resultado, ni el «+100 ABATIDO», que también salía ahí. Queda la lista chica de la derecha con a quién bajaste.
- **Tamaño:** la primera versión medía el doble; el dueño la vio en foto y pidió la mitad (48 px de 720, la última 62). El cuadro del final quedó como estaba. Los carteles suben mientras hay medallas, para no pisarse.
- **Verificado en el contenedor:** prueba nueva `tests/medallas.tscn` (cada medalla, tanda, racha, venganza, dos cabezas con una bala y una pared con tiros de verdad, resumen y extracción sin medallas), batería completa y fotos. Costo medido ahí: tres dibujos más mientras se ven (109 → 112 en PATIO 9) y ninguno cuando se van; 265 KB en el paquete y 3 MB de memoria de imagen. **Sin medir en el teléfono.**

## 0.99.7 Dos mundos separados: EXTRACCIÓN y PARTIDAS RÁPIDAS; preparar equipo, cargadores y tienda nueva
Pedido del dueño (25/12/2026): «separar extracción de los otros modos, es un mundo aparte»; «el menú para prepararme para una partida normal, un menú distinto»; jeringas «unas 100 de bienvenida, esas se gastan sólo en partidas rápidas»; «que yo cargue los cargadores… 5, 6, 7 cargadores… si los tengo en el cinturón o en el chaleco anda el botón de recargar, si lo tengo en la mochila no»; «elijo la extracción, preparo el equipo, le doy a OK, si tengo errores corrijo y después me deja pasar»; «bien vistosa la tienda».
- **La portada tiene dos puertas.** PARTIDAS RÁPIDAS (mapas y modos) y EXTRACCIÓN (la torre). Cada una con su preparación; no se mezclan.
- **MI EQUIPO, para las rápidas** (`preparar_rapida.gd`): operador, armas, casco, chaleco, placas, camuflaje y consumibles, sin alijo ni mochila. Se elige entre lo que tenés para la extracción, y el M4A1 y la M1911 de fábrica están siempre. Se puede ir sin nada. Un chaleco a la mitad entra a la mitad y en cada vida vuelve a la mitad. Lo que perdés en la extracción deja de estar acá.
- **Bolsa de las rápidas** (`dotacion.gd`, `data/economy.json` › `rapidas`), aparte del alijo: 100 jeringas, 20 granadas, 10 de humo, 10 aturdidoras y 5 incendiarias de bienvenida. Por vida entran 3 jeringas, 2 granadas y 1 de cada otra. Sólo se descuenta lo que se usó, y al terminar la partida se ve cuánto se gastó y cuánto queda. Las balas especiales también salen de la bolsa; la común no se acaba.
- **Botón JERINGA** en las rápidas y botón para cambiar de granada en todos los modos. Humo, aturdidora e incendiaria funcionan de verdad (`systems/fx/granadas.gd`): el humo tapa la vista de rivales y jugador, sin luces del motor.
- **PREPARAR EQUIPO, para la extracción** (`stash_screen.gd`): contrato → PREPARAR EQUIPO → LISTO → avisos → adentro. Los avisos (`avisos_salida.gd`) traen un botón que corrige cada cosa; el de los cargadores en la mochila sale en todas las partidas. OTRA VEZ vuelve a la preparación.
- **Cargadores de verdad** (`cargadores.gd`, `cargadores_ui.gd`): uno por casilla, cada uno de su calibre y de su clase de arma (el de un fusil 5,56 no entra en un subfusil ni en un 7,62), con el tipo de bala elegido. En el chaleco o el cinturón, RECARGAR los usa; en la mochila no, y el juego lo dice. Se pasan de un lado al otro desde la mochila, también adentro de la torre. En pantalla, una rayita por cargador a mano y el número en RECARGAR. El chaleco liviano pasó de 4 a 6 casillas.
- **Tienda nueva** (`market.gd`): dos mostradores, uno por mundo, con vitrinas, cinco kits con descuento y créditos. **Una sola moneda** (CR), que se gana en los dos mundos. La compra de créditos con dinero real está dibujada pero **no cobra**: falta la cuenta de comercio y verificar la compra en el servidor.
- **Auditoría del equipo** con tiros de verdad hasta la muerte: casco, chaleco, laterales, cuello, hombreras y cubre ingle cumplen, igual para el jugador que para los rivales. Tabla en `docs/NIGHTFALL.md` §6.
- **Errores encontrados al probar:** la aturdidora y el fuego no les hacían nada a los rivales que no se estaban dibujando (atrás de una pared o fuera de cuadro); y en la extracción el muñeco de heridas tapaba el botón de curarse.
- **Verificado en el contenedor:** pruebas nuevas `tests/rapidas.tscn` (bolsa, topes, reaparición, protección, jeringa, granadas) y `tests/preparar.tscn` (todo el recorrido de la extracción), `tests/flujo.tscn` ampliada con MI EQUIPO y la tienda, batería completa en 0 fallas y fotos de cada pantalla. **Sin probar en el teléfono**: falta ver ahí cuánto cuestan el humo y el fuego en un tiroteo.

## 0.99.6 Estela en una sola línea, la mitad de humo y niebla roja en los cuerpos
Pedido del dueño (25/12/2026) después de probar la 0.99.5: «hay que hacer más juntas esas dos líneas… se debe ver como una línea de humo que deja la bala; juntalas más que la apertura de la boca del cañón que sea»; «bajá a la mitad el efecto de humo»; «te faltó la de impactos al cuerpo… como fumigación… lo mismo que humo pero rojo, como que la bala levanta el polvo de sangre».
- **Estela** (`estela.gdshader`): una línea con el remolino adentro. Las dos hebras van a 0,84 del diámetro de la bala (4,8 mm en un 5,56; antes se abrían hasta 12 cm) y se funden en una. El ancho sale del calibre real de cada arma (`SHOTS.de_arma` → `cal`). Es una cinta en vez de dos: menos de la mitad de los triángulos.
- **Humo de impacto a la mitad** (`LADO` y `TAPA` en `humo.gd`): nubes 22 % más chicas y 20 % más transparentes; superficie × opacidad = 0,49 de antes.
- **Niebla roja** (`HUMO.sangre`, lámina propia `assets/piezas/niebla.png`, `tools/fx/humo.py sangre`): el balazo en un cuerpo pulveriza la sangre hacia el que tiró y, si lo atraviesa, otra nube más larga por atrás. Reemplaza las gotas del impacto. Si la placa o el casco frenan la bala no sale: ahí hay humo gris. Las manchas en piso y pared y lo que gotea una herida siguen igual. Hasta dos por cuadro y 18 a la vez, en un solo dibujo.
- **Verificado en el contenedor:** `tests/municion.tscn` comprueba las 71 armas, la niebla sin gotas y la placa sin sangre; fotos en LAB-02 de frente y de costado. **Sin probar en el teléfono.**

## 0.99.5 Munición que hace lo que dice, humo en remolino, piezas de cada arma y munición gratis fuera de la extracción
Pedido del dueño (25/12/2026): «Las escopetas no tiran el cartucho que dicen… ¿Todos esos tipos de municiones que tienen los fusiles hacen lo que dicen? auditá eso»; «en vez de ver fuegos de las balas… como un humo… Black Veil… hacen un remolino atrás de cada munición»; en las otras partidas «no se paga munición… hay un tope… si morís se reinicia»; «cada arma lleva sus elementos. Otra arma no la ocupa».

**Auditoría: qué era cierto antes de esta versión**

| Lo que decía | Lo que pasaba |
|---|---|
| Elegir la munición | Sólo valía en la incursión: en los otros nueve modos todas las armas salían con la común |
| Cartuchos de escopeta | Las ocho escopetas tenían el mismo daño (14 por posta); el balón tenía el alcance de las postas y menos fuerza contra un chaleco que una sola; el balón perforante no vencía ni un chaleco liviano; explosivo no había |
| Perforante «atraviesa paredes» | Falso: ninguna bala atravesaba nada |
| Trazante | Se veía igual que las demás |
| Incendiaria | No quemaba |
| Punta hueca y flor | Cierto |
| Cambiar de tipo en la mochila | Convertía gratis las balas ya cargadas |

- **Cada bala hace lo suyo** (`piezas.cifras`, `c90_shots.fire`): la perforante atraviesa según material y espesor y pierde fuerza; la incendiaria y el aliento de dragón dejan al herido quemándose; la explosiva revienta con radio; la trazante deja su línea roja. La tabla está en `docs/NIGHTFALL.md` §8 y la tienda muestra las cifras reales del arma elegida.
- **Ocho escopetas distintas** en daño, postas, alcance, apertura y cartuchos. La recortada, la semiautomática y la plana automática ya no hacen ruido de bomba. La vaina que salta y la que se carga tienen el color de su cartucho.
- **Humo en vez de fuego** (`systems/fx/humo.gd`): dos hebras que giran detrás de cada bala y se deshacen en 0,75 s, y donde pega una bocanada del color del material con pedacitos, sin chispas. Toma la luz del lugar: a oscuras no brilla. El fogonazo del caño sigue, chico; fuego sólo en el aliento de dragón, la explosiva y lo que se quema.
- **Fuera de la incursión, munición gratis con tope por vida** (`systems/modes/dotacion.gd`): se entra con las armas, piezas y protección propias sin arriesgarlas. Topes y reposición en `docs/MAPAS_Y_MODOS.md` §3.
- **Las piezas son de cada arma** (`tienda.gd`, clave `pzt:<arma>`). Las que ya estaban puestas quedan en el arma que las tenía; las del alijo siguen sueltas hasta que se pongan en una.
- **Dos errores encontrados al auditar:** un rival que gastaba toda su munición no volvía a tirar nunca (la recarga se escribía en otro lado); y, revisando un mueble con algo tirado al lado, a veces se abría el mueble en vez de lo tirado.
- **Verificado en el contenedor:** `tests/municion.tscn` (nueva): munición por modo, topes, vuelta al morir, protección, doce casos de pared, puerta blindada, fuego, explosión, 300 tiros sin crear nodos y piezas por arma. Batería completa, siete mapas y torre en 0 fallas. El humo se miró en fotos (LAB-02 y torre). **No se probó en el teléfono**: falta ver cómo queda ahí y cuánto cuesta en un tiroteo con varios.

## 0.99.4 Sonidos de combate: cada calibre, cada material, los cuerpos y las balas que pasan; láser rojo o verde
Pedido del dueño (25/12/2026): «¿pusiste que los fusiles llevan láser sólo verde? ¿O puedo meterle rojo si quiero? ¿Tenemos sonidos de las armas con silenciadores y sin, por tipo de arma? ¿Y los disparos que pasan cerca? ¿Los impactos en pared, madera, chapas, suelo, cuerpos? … hacelos bien, algunas armas usan los mismos sonidos así que podés reutilizar».
- **Lo que había:** un solo sonido con silenciador para todas las armas; toda bala sonaba a hormigón, pegara donde pegara (los archivos de madera, metal y tierra estaban y nadie los usaba); un solo sonido para los cuerpos y uno para las que pasan. YAMNet (un analizador de sonido) tomaba los disparos de 5,56, 9 mm, pistola y magnum por «batería electrónica».
- **Disparos por calibre real** (`c90_sonidos.familia`): 12 sonidos de 3 a 5 variantes — pistola, .45, subfusil 9 mm, 4,6/5,7, 5,56, 7,62×39, 7,62×51, magnum, escopeta, precisión y .50 — repartidos entre las 71 armas; las que tiran lo mismo comparten grabación y cada una la suena en su propio tono (±5 %). AR 1, 2 y 3 sonaban a 7,62 y son 5,56: corregido.
- **Con silenciador, seis sonidos:** pistola, subfusil, 5,56, 7,62, precisión y escopeta. Están armados con los tiros de verdad: el golpe corto y opaco, el gas y el cierre; en los fusiles queda el chasquido de la bala, que sigue siendo más rápida que el sonido. De lejos ya no se oyen a más de 55 m.
- **Impactos por material** (`systems/audio/impactos.gd`): hormigón, yeso, madera, chapa, acero, cerámica, tierra, tela y vidrio, en los siete mapas y en la torre. `data/materiales.json` dice de qué es cada pared, mueble y auto; sale de las piezas que se ven (`tools/mapas/materiales.py`), sin tocar los paquetes de los mapas. Al agregar o cambiar un mapa hay que volver a correrlo. También cambian las chispas, astillas o polvo. Contra algo duro y muy de costado, la bala **rebota** silbando.
- **Cuerpos:** cabeza, torso y brazos o piernas suenan distinto; el chaleco blando tiene el suyo.
- **Balas que pasan:** chasquido las rápidas y silbido las lentas (.45, .380, .38, perdigones y las de pistola con silenciador), hasta 6 m de la cabeza y más fuerte cuanto más cerca (antes sólo a menos de 1,4 m).
- Todo eso sale del lugar donde pasa, tapado si hay una pared en el medio, y con reproductores propios: un tiroteo no corta los pasos.
- **Láser rojo o verde, a elección:** en el banco de armas, lugar LÁSER, botones ROJO y VERDE. Gratis, para cada arma, y se cambia cuando uno quiera.
- **Puertas blindadas:** quedaba un caso sin tapar. Los rivales que están lejos del jugador se mueven en modo liviano, sin física, y uno sin la tarjeta igual cruzaba la del búnker o la de la bóveda. Ahora se queda de ese lado y busca otra cosa (`bot_humano.lejos`, `torre_map.cruza_puerta`; lo comprueba `tests/puertas.tscn`).
- **Verificado en el contenedor:** `tests/impactos.tscn` tiró 7.192 balas en los siete mapas y la torre y todas sonaron a lo que pegaron. En ráfaga a ritmo real, YAMNet reconoce ametralladora o disparo en 5,56, 7,62, 9 mm y 5,56 con silenciador (0,67 a 0,94) y la mezcla no satura. **Elegidos con mediciones, no a oído; falta escucharlo en el teléfono.**

## 0.99.3 Puertas que frenan de verdad, láser que se compra y pasos nuevos
Pedido del dueño (25/12/2026) después de jugar la 0.99.2: lo mataron a través de una puerta cerrada, su tiro a la misma puerta no mató a nadie y un rival salió sin abrirla; el láser cambiaba de lado con el hombro; los pasos «se escuchan horribles»; y «el láser debería ser un elemento de compra».
- **Puertas.** Para ahorrar, las que estaban a más de 21 m se dormían, y una puerta dormida **deja de existir para la física**: rivales y balas la cruzaban, y la que se estaba abriendo quedaba congelada. Ahora ninguna se duerme. Además, el que está pegado a una puerta ya no dispara con el caño del otro lado, y los rivales lejanos que se simulan abren la hoja de verdad. Prueba nueva `tests/puertas.tscn` (vigila a cada persona y cada bala contra todas las hojas): antes hasta 22 cruces en 150 s; ahora 0 en cuatro semillas.
- **Láser: una pieza que se compra o se encuentra.** Lugar propio en el arma (LÁSER, aparte de LUZ) y uno por tipo: fusil (verde, 1.700), subfusil (rojo, 1.300), escopeta (verde, 1.400) y pistola (rojo, 950). Los fusiles de precisión y los revólveres no llevan. Se fue el de fábrica y la linterna de pistola es sólo linterna. Lo que el jugador ya tenía se acomoda solo: el láser verde pasa a su lugar nuevo y el que estaba en un arma que no lleva vuelve al alijo.
- **Sin láser, una marca** donde va a pegar el tiro. AJUSTES › CÁMARA: PUNTO (de fábrica), CÍRCULO, CRUZ o NADA. El botón LÁSER sale sólo con el láser puesto; apagado, vuelve la marca.
- **El láser no cambia de lado** al cambiar de hombro ni al inclinarse: el aparato y el rayo quedan del lado real donde está atornillado (`costado`, `laser_i` en `piezas.gd`).
- **Pasos nuevos** (ElevenLabs, `tools/sfx/pasos.py`): 120 sonidos, siete pisos (concreto, cerámica, madera, metal, asfalto, tierra y alfombra) × caminar y correr, 8 variantes cada uno, y agachado en piso duro. Salen de grabaciones largas de una misma bota cortadas paso por paso, no de golpes sueltos; nunca se repite el anterior.
- **El paso suena cuando el pie apoya:** `data/pisadas.json` tiene los momentos de cada animación, medidos en el esqueleto (`tools/pisadas/medir.tscn`), y el arma en 1.ª persona baja con ese mismo pie. Prueba nueva `tests/pasos.tscn`.
- **Revisado con un analizador, no a oído:** YAMNet reconocía los pasos de antes como pasos con 0,00–0,28 de seguridad; los nuevos, 0,35–0,84. Los más flojos: correr en asfalto y en alfombra.

## 0.99.2 Miras vistas desde el arma, siete miras nuevas y el láser saliendo de su aparato
Pedido del dueño (25/12/2026) con fotos: el zoom a pantalla completa «debe ser para el sniper nomás»; las demás «de lejos y viendo por su agujero con su zoom»; «faltan más miras», sin repetir y livianas; «el láser saliendo de su láser, no de la boca del cañón».
- **El aumento va adentro de la lente** (`systems/actor/lente.gd`, `systems/render/lente_1p.gdshader`): una segunda cámara dibuja sólo lo que entra en el vidrio (como mucho 512 px, con las mallas livianas y sólo mientras se apunta). Prismática 4×, variable 1-6×, nocturna, térmica, doble 3× y balística 5×. Alrededor se sigue viendo todo. La visión nocturna y la térmica ya no tiñen la pantalla: están en la lente.
- **Pantalla completa sólo en los nueve de precisión:** su mira de fábrica y la larga, que ya no entra en fusiles (la que estaba puesta vuelve sola al alijo). Los de precisión también admiten holográfica, puntos rojos y todas las demás.
- **Siete miras nuevas**, cada una con su modelo y su retículo: mecánicas (alza y guion), compacta 25 mm, micro solar (aro verde, entra en pistolas), reflex abierta 33 mm (cruz roja), panorámica HUD (visor de avión, verde), doble 3× con punto rojo arriba (elige sola según la distancia al empezar a apuntar) y balística 5× (mide la distancia y la muestra en la lente). Total: 15 miras y 30 piezas.
- **Láser de fábrica** (`laser_r`): un aparato chico en las 71 armas, para el jugador y los bots; el rayo nace en su vidrio. El lugar se midió en la malla de cada arma (`tools/piezas/laser.py` → `montajes.json`, campo `laser`): apoyado y con el frente libre. En los fusiles, a la izquierda; en las pistolas, abajo. Con el láser verde o la linterna con láser, sale de ésos.
- Con la lente puesta el dedo mueve más despacio (`c90_mirar._aumento`). El shader y la imagen de la lente se preparan detrás de la pantalla de carga.
- Paquete nuevo `piezas` (`assets/piezas`, 1,5 MB): `equipo` queda igual y no se vuelve a bajar.
- **Medido en el contenedor, no en el teléfono:** LAB-02 con tres rivales a la vista, apuntando: 105 dibujos sin lente → 150 con lente; NIGHTFALL, garaje: 199 → 205–212.

## 0.99.1 Cierres, tirones de la carga, interfaz liviana y ajustes de imagen
Pedido del dueño (25/12/2026) después de probar la 0.99 en el Z2356: el juego se cerró al abrir un baúl, al revisar un cuerpo y al comprar una mira; manchas negras al empezar; tirón en la carga; autos sin ruedas; no se veían los FPS.
- **Cierres.** Las tres veces el juego estaba haciendo lo mismo: armar el arma con sus piezas, dibujarla en una pantalla aparte y traer esa imagen de la placa para el icono (`weapon_icons.gd`). Eso se sacó: va la foto de fábrica con los iconos de las piezas encima. **Es la causa más probable, no está probada**: en el contenedor nunca se cerró. No volver a sacar fotos en el teléfono.
- **Rastro** (`systems/core/rastro.gd`): mientras se juega queda anotado qué se estaba haciendo, FPS, dibujos y memoria. Si el juego se cierra de golpe, el menú lo muestra la próxima vez, con el motivo que guardó Android (sin memoria, error del motor, no respondía). La lectura del motivo sólo existe en Android: sin probar.
- **Interfaz en una sola lámina** (`systems/ui/lamina.*`, la hace `tools/ui/lamina_hud.gd`): figuras e iconos salen de una textura y los textos van juntos. Interfaz en partida con botones: **282 → 18 dibujos**. Vale para todos los mapas.
- **La carga se arma en varios cuadros** (`por_partes` en `c90_game` y en los mapas; `respiro()`): la barra se mueve. NIGHTFALL sin placa: de un bloque de 2,3 s a un peor cuadro de 0,4 s.
- **Manchas negras:** era el humo que se dibujaba detrás de la foto de carga para preparar su shader y duraba 6 s. Ya no se emite, y lo demás se vacía antes de que la foto se vaya.
- **AJUSTES › IMAGEN:** resolución del juego (360 a nativa; de fábrica 720), detalle de personajes y equipo (25 a 100 %), suavizado de bordes, dónde se ven los FPS (arriba, izquierda, derecha, abajo) y la explicación de «todo el mapa en alta calidad».
- **Versiones con menos polígonos** de operadores, brazos y equipo (`data/detalle.json`, `tools/detalle`, `systems/render/detalle.gd`): sólo índices de triángulos, sin tocar los modelos. De lejos se usan solas también al 100 %.
- **Ruedas de los autos:** el horneado descartaba las piezas torneadas acostadas porque quedaban con las caras hacia adentro (`hornear.py`, eje z). Corregido, con llanta y guardabarros nuevos; también la trompa, que se veía hueca entre los faros (la cara tenía el centro y las puntas detrás de otras piezas y el horneado la descartaba). Estacionamiento horneado otra vez (Release `mapas-18`). Las ambulancias del HOSPITAL y las ruedas del EXPRESO 47 tienen la misma falla: falta hornearlas.
- **Sin luces del motor:** contadas en plena incursión y con dos explosiones, 0 prendidas; la del fuego de las explosiones, que estaba muda, ahora también se oculta.
- **Línea de puntitos negros** en dinteles y techos: caras enterradas dentro de las paredes, horneadas en negro, que asomaban por la unión. `tools/mapas/enterradas.py` las saca al pasar el horneado al juego (17 módulos, sin volver a hornear).
- **Pistola flotando en 1.ª persona:** la copia de la funda se volvía a prender después de esconder el cuerpo y se veía al mirar para abajo. Lo colgado y lo de la mano del cuerpo van ahora con el cuerpo.
- **En todos los mapas y modos** (comprobado en los siete, no sólo en la torre): se asoma solo de costado (48 de 48 pasos; de frente nunca), piezas de armas, casco y chaleco que protegen por lado, granadas de verdad, brazos propios. Sólo de la incursión: mochila y botín, heridas que se vendan, rivales con personalidad, luces que se apagan, vidrios que se rompen y helicóptero.
- **Medido en el contenedor** (12 personas; NIGHTFALL 8), dibujos 3D típico/peor · triángulos típico/peor: LAB-02 56/157 · 150 mil/377 mil; PATIO 9 43/163 · 117/349; REPRESA 61/196 · 131/353; HOSPITAL 59/171 · 137/362; AUSTRAL 63/192 · 141/392; TIFÓN 68/177 · 170/384; EXPRESO 47 30/184 · 192/436; **NIGHTFALL 37/97 · 66/137**. Lo que tenía de más NIGHTFALL era la interfaz.
- Verificado en el contenedor: 27 pruebas y 0 fallas; flujo; las once de Nightfall; dos incursiones; cliente liviano (4 OK). **Falta probarlo en el Z2356.**
- El banco de armas avisa cuando una pieza no entra en el depósito (antes el botón no hacía nada).

## 0.99 NIGHTFALL: la torre de extracción contra rivales que juegan como personas
Pedido del dueño (24 y 25/12/2026): edificio modular nocturno, botín, helicóptero, bots humanos, inventario por casillas, piezas, munición, protección y curación reales. Todo explicado en `docs/NIGHTFALL.md`.
- **Mapa nuevo NIGHTFALL**, el principal: 17 módulos horneados a 50 px/m que se apilan de 4 a 30 plantas, con estacionamiento, búnker, bóveda, dos ascensores, escaleras y azotea con helicóptero. Se dibuja sólo el piso propio. Seis contratos por nivel.
- **Rivales con comportamiento humano:** ocho personalidades, parejas, revisan, cambian de arma, se curan, escuchan otros pisos, se esconden en lo oscuro, tienden emboscadas y se extraen. Los que no se ven se simulan. La dificultad se acomoda a cómo te va y los nombres no se repiten.
- **Riesgo y tentación:** valijas que todos ven, alarmas, cortes, ascensor fuera de servicio, «la voz se corre» según lo que cargás, día de la torre y pedido del día (servidor o fecha).
- **Vidrios** que se rajan, se rompen y crujen al pisarlos. Tiros de otros pisos apagados por la losa. Pasos y puertas se oyen desde su lugar y según lo que haya en el medio.
- **Inventario por casillas**: cinturón, chaleco, mochila, caja de seguridad y alijo; tienda por rubros con trueque y reparación.
- **Protección real por lado del cuerpo** (casco, placas delantera, trasera y laterales, cuello, hombreras, cubre ingle), con las mismas cuentas para vos y para ellos. **Curación** por herida con ocho objetos.
- **23 piezas de armas** puestas en las 71 armas con el tono de cada una; el tambor reemplaza al cargador. Miras nocturna y térmica. Munición por niveles.
- **Equipo nuevo** a la vista: cuatro cascos, cuatro mochilas, chalecos, cinturones y pistolera enganchada al cinturón y al muslo; 16 telas para traje y equipo, siete pensadas para edificios. Objetos modelados y sus fotos en el inventario.
- **Granadas** con modelo real que salen de la mano cuando la animación la suelta.
- **Se asoma solo** al ir despacio de costado.
- Los otros mapas usan lo nuevo que corresponde: protección, piezas, equipo a la vista, granadas, asomarse y sonidos con lugar.
- Verificado en el contenedor: 27 pruebas, 0 fallas; flujo, cliente liviano (4 OK), descarga de la torre (3 OK) y once pruebas propias de Nightfall con 0 fallas; incursiones enteras de 4, 8, 12 y 20 plantas con distintas semillas. **Falta probarlo en el Z2356.** La tabla del servidor para el día de la torre no está aplicada: el proyecto de Supabase del juego está pausado.

## 0.98 Primero la animación de muerte y después el cuerpo flojo · ajustes más cortos · sin laboratorio de animaciones
Pedido del dueño (24/12/2026), con tres fotos de AJUSTES.
- **Muerte** (dueño: «cae muy de golpe, los brazos se le entrecruzan con las piernas»). Antes se aflojaba todo en el instante del tiro. Ahora arranca la animación que corresponde y el cuerpo se afloja recién cuando la cadera se viene abajo (`systems/actor/c90_trapo.gd`):
  - De frente cae para atrás, de atrás para adelante, de costado para ese lado; al vientre se agarra el estómago; cabeza, explosión, agachado, tendido y corriendo tienen las suyas. Son 30 entradas (28 clips distintos), con azar para que no se repitan y sin elegir una que caiga contra una pared si hay otra (`c90_anim_set.DEATHS` y `pick_death`; tabla en `docs/ANIMACIONES_OPERADOR.md`). Los clips ya estaban en el teléfono: no se baja nada nuevo de personajes.
  - Ya flojo, la pose del clip tira un poco y cada vez menos hasta que se asienta: da la forma, no lo sostiene (cae con su peso). Brazos y piernas no se atraviesan. Si choca con una pared, pierde una pierna o le siguen tirando, se afloja antes.
  - Medido en el contenedor con `tests/muertes` (58 muertes en 12 situaciones): miembros cruzados **0** (antes 2 por cuerpo, 64 en 32 muertes con la misma cuenta), ninguno metido en una pared, cadera en el piso entre 0,3 y 1,5 s, 0,2–0,6 ms por cuadro por cuerpo (como antes). Escalera, sin piernas y muerte del jugador: `tests/muerte_shots`.
- **Error viejo corregido:** el que reaparecía seguía marcado como «tirado en el piso»: casi no acusaba los tiros en el torso y daba saltitos. Pasaba desde que los cuerpos se reutilizan.
- **Ajustes.** Cámara quedó en tres renglones: vista, campo visual en 1.ª persona y láser del arma. Ya no se eligen (valores fijos en `c90_options.gd`, lo guardado antes no se lee): campo visual, distancia y corrida de la 3.ª persona, velocidad de marcha, luz de los personajes, láser de los rivales (apagado) y **el retroceso con su sacudida, que son parte del juego**. La vibración del disparo va con «Vibración del teléfono», sin renglón propio.
- **Encendido de fábrica:** segundo botón de disparo y levantar la mira al disparar, además de nombres, vibración y láser. A quien ya tenía el juego se le encienden una sola vez; si después los apaga, quedan apagados.
- **Laboratorio de animaciones:** fuera del juego (botón ANIMACIONES de la portada). El archivo quedó en `tests/anim_lab.gd`, que no va en la APK ni en los paquetes, porque lo usa el auditor de poses.
- Verificado en el contenedor: 27 pruebas, 0 fallas (nuevas: `opciones`, `muertes`); flujo 0 fallas; partidas de bots en PATIO 9, La Represa y Hospital sin trabados ni caídos del mapa; cliente liviano 4 OK. **Falta probarlo en el Z2356.**

## 0.97 Disparo con peso · cambio de hombro de verdad · sonidos nuevos · miras con punto · reaparición repartida
Pedido del dueño (24/12/2026), con dos fotos del teléfono (AUG en PATIO 9 y M4A1 en EXPRESO 47).
- **Inclinarse:** la imagen rotaba para el lado contrario (inclinado a la izquierda parecía caer a la derecha), en las dos vistas. Corregido (`c90_camera.gd`).
- **Miras:** el arma se alineaba por el borde de arriba del visor, así que el marco tapaba el punto de impacto. Ahora se alinea por el centro del visor o del anillo en las 16 armas que lo necesitaban (`mira_d` en `data/agarres_1p.json`). AUG, M4A1 y CQB M4 llevan **punto rojo con aro**, que no depende del láser.
- **Botón LÁSER** en la pantalla: se prende y se apaga jugando, también con la mira puesta.
- **Segundo botón de disparo:** es un botón más; se mueve y se agranda en Ajustes → Controles → EDITAR. Antes sólo se corría con + y −, y de fábrica quedaba encima de GRANADA.
- **Disparar y girar con el mismo dedo** (con toques simulados la 0.96 ya giraba, así que la falla del teléfono no se pudo reproducir): anda con los dos botones de disparo y con MIRA, con su propia sensibilidad («mientras disparás»).
- **Opciones nuevas (Controles):** el botón de disparo también levanta la mira; sensibilidad al apuntar con la mira (además ahora se descuenta solo el aumento de la mira).
- **Sonidos nuevos, hechos con ElevenLabs** (124 archivos, paquete `sonidos` de 2,1 MB): disparos por tipo de arma, silenciado y lejano, impactos por material, vainas, recarga por partes al ritmo de la animación, pisadas, puertas, granada, interfaz y ambiente por mapa. El ruido «a vidrio» eran la vaina y el impacto en concreto viejos (67–70 % de su energía arriba de 4 kHz).
- **Los disparos ya no se cortan:** todos los sonidos del juego compartían 28 voces y con el tiroteo encima se pisaban. Ahora cada operador tiene su propia voz de arma (`systems/audio/c90_sonidos.gd`).
- **Reaparecer** (`partida._lugar`): lejos de los rivales, donde nadie tenga línea de tiro y nunca donde se acaba de caer o de aparecer. Todos contra todos usa todo el mapa y no sólo los puntos marcados. Recién aparecido no se recibe daño por 1,8 s o hasta que se tire.
- **Disparo con peso** (dueño: «el arma es muy rígida»). Cada tiro empuja el arma contra el hombro y la hace saltar y ladearse, para un lado y para el otro; en ráfaga la masa del arma se va hundiendo y al soltar vuelve sola. Medido con `tests/retroceso` (M4A1, ráfaga de 0,7 s): se va para atrás hasta 4,5 cm (antes 0,9), la boca sube 2,7° (antes 1,0°). Apuntando, 2,5 cm y 0,5°: la mira no se pierde. La subida de la mira es la misma (2,5°), pero llega en unos 50 ms y no de golpe en un cuadro. La cámara acompaña con un salto de 0,3°. El teléfono vibra con cada tiro (Ajustes → «Vibrar con cada disparo»).
- **Cuerpo en el sonido del disparo:** a cada disparo se le sumó un golpe grave y una cola corta (`tools/sfx/cuerpo.py`). En la mezcla de un tiroteo, la franja de 120 a 400 Hz pasó del 8 al 21 % de la energía, con los agudos y el volumen iguales.
- **Cambio de hombro de verdad** (dueño: «las manos siguen agarrando los mismos lados, es irreal»). En 1.ª persona el arma cruza el pecho, la mano del gatillo pasa al guardamanos y la otra toma la empuñadura; queda como un tirador zurdo (`_hombro` y `_manos_cambio` en `brazos_1p.gd`). En 3.ª persona, recargando, bombeando o moviendo el cerrojo en el hombro izquierdo, las manos volvían a ser de diestro: ahora todo se hace de zurdo (`c90_moves.zurda`).
- **Armas con empuñadura vertical adelante** (M4A1, CQB M4, AUG, P90, los dos bullpup y el subfusil 3): el antebrazo quedaba escondido debajo del arma y en la M4A1 la mano no tomaba el grip marrón. Se resolvió de nuevo el agarre de las siete: la mano rodea el grip y el brazo entra por el costado. En el subfusil C la mano va más abajo, porque el pulgar tapaba la mira. Al enderezarse, el arma vuelve al hombro elegido.
- **Verificado en el contenedor:** 25 pruebas, 0 fallas (nuevas: `tactil`, con toques simulados y control de que las manos cambian en el hombro izquierdo; `reaparecer`; `sonido`). Reaparición en todos contra todos, 12 corridas de 24 vueltas con los rivales quietos: antes, 1 solo lugar y 264 de 288 a la vista de alguien; ahora, 7 a 10 lugares y 8 de 288. Ráfagas de 30 y 40 balas grabadas (`tests/mezcla_sonido`): suenan todas, también con los bots tirando. Cliente liviano OK, misma firma de APK. **Los sonidos se eligieron por mediciones, no de oído. Nada de esto se probó en el Z2356.**

## 0.96 Vista en 1.ª persona con brazos propios · postura en espejo · se ve la parte del rival que asoma
Pedido del dueño (24/12/2026), con cuatro fotos de referencia. Vuelve la 1.ª persona (0.91 la había sacado); la 3.ª sigue igual y se cambia con el botón **VISTA** (tecla T) o en Ajustes → Cámara. Arranca en 1.ª.
- **Brazos y manos nuevos** (`systems/actor/brazos_1p.gd`, `assets/brazos/`): guante táctico y manga con los colores de cada operador, dibujados con su propio campo visual y su propia franja de profundidad: el arma no se mete en las paredes ni la cámara en el arma. Sólo los ve el jugador; los demás ven el cuerpo entero de siempre.
- **Agarre con colisión, arma por arma** (71): `tools/brazos_1p/resolver_agarre.py` cierra cada dedo hasta tocar la malla del arma (hundimiento visible: 2,6 mm de mediana, 5,4 el peor). Datos en `data/agarres_1p.json`. En el hombro izquierdo, todo en espejo.
- **Animado por código:** mira al ojo con el aparato de cada arma, retroceso, corredera y cerrojo, vainas, recarga con cambio de cargador a la vista (con y sin bala en recámara), cartucho por cartucho en las escopetas, correr, inclinarse, culatazo, puños, cuchillo y granada.
- El tiro sale del centro de la vista y la trazante de la boca del arma. Al morir se mira el cuerpo desde afuera; al reaparecer vuelven los brazos.
- **Postura en espejo** (3.ª persona; dueño: «que el pie que estaba adelante lo cambie por el que estaba atrás»): al inclinarse a la izquierda, o al desplazarse de costado hacia la izquierda, cambia los pies en dos pasos, pasa el fusil al hombro izquierdo y recién ahí se inclina. Es la misma animación reflejada (`c90_arm_ik._espejar`), así que la izquierda queda idéntica a la derecha, de pie, agachado y caminando. Reemplaza el arreglo de cadera de la 0.95. No cambia de lado mientras se tira o se apunta con la mira. Se puede apagar en Ajustes → Controles.
- **Rivales tapados a medias** (dueño: «si es una parte del enemigo debo ver igual»): un solo rayo al pecho prendía o apagaba el cuerpo entero, así que en una esquina o detrás de una pared baja desaparecía aunque asomara la cabeza. Ahora se dibuja si la cámara ve cualquier parte del contorno y la pared lo recorta píxel por píxel (`c90_game._update_vision`). El mapa chico sigue sin mostrar a nadie a través de las paredes. Se quitaron las opciones `vision` y `cono`, que ya no hacían falta.
- **Pistola guardada:** iba colgada delante de la pierna; ahora queda en la funda, siguiendo el muslo.
- **Paquete nuevo `brazos`** (8,2 MB, lo baja el lanzador). Si falta, se juega en 3.ª persona.
- **Verificado en el contenedor:** 22 pruebas, 0 fallas (nuevas: `vista`, `asoma`); la cámara nunca queda a menos de 3,7 cm de ninguna de las 71 armas (`tests/primera … medir`); M4A1 apuntando a 8–65 m: 95–100 % en las dos vistas (`tests/alcance`); recorrido del menú, 0 fallas; partidas de bots en cinco mapas, 0 trabados y 0 fuera del mapa; cliente liviano OK; misma firma de APK. **No probado en el Z2356:** falta medir los cuadros por segundo en 1.ª persona.

## 0.95 Los tiros llegan lejos · la caminata vuelve a ser la de antes
- **Los tiros de lejos ahora pegan** (dueño: «los disparos no llegan lejos, no les hace nada a los enemigos»). El ahorro de cuerpos lejanos (`partida._lod`) duerme a los bots que no están cerca, y Godot saca de la física las zonas de impacto de un nodo dormido: la bala los atravesaba **a cualquier distancia**. Ahora las zonas de impacto quedan siempre activas, un cuerpo dormido se despierta al recibir el tiro y los rivales a la vista tienen prioridad para estar despiertos. Alcance de la bala y del láser: 130 m (antes 70 y 40).
- **Dispersión:** con la mira el tiro va adonde apunta el láser; de cadera sigue abriéndose con la distancia.
- Medido en el contenedor con `tests/alcance` (nuevo: 20 tiros de cadera y 20 apuntando a un rival quieto, M4A1): antes, 0 % a todas las distancias con el rival dormido; ahora, a 8 / 25 / 50 / 65 m pega 100 / 100 / 100 / 95 % apuntando y 80 / 60 / 40 / 25 % de cadera.
- **Caminata y postura: vuelven a ser las de la 0.93** (dueño: «los pies se ven horribles con la nueva forma de caminar»). Se quitó la postura «casi de frente» de la 0.94, que reacomodaba piernas y pies encima de la animación. `tests/postura` y fotos comparadas: mismas poses que la 0.93.
- **Inclinarse a la izquierda:** el fusil pasa al hombro izquierdo pero la cadera quedaba girada para el otro lado y parecía que se caía. Ahora la cadera acompaña al pecho y el tronco dobla un poco menos (26°); los pies quedan donde los pone la animación (`c90_arm_ik._cadera`). A la derecha, igual que antes.
- Verificado en el contenedor: 20 pruebas, 0 fallas; auditor de poses igual a la 0.93 (sin poses nuevas con problemas); 8 partidas de bots en los siete mapas, 0 trabados y 0 fuera del mapa. **No probado en el Z2356.**

## 0.94 Seis mapas nuevos · nueve modos contra bots · disparo con peso · menú nuevo
Pedido del dueño (23/12/2026). Detalle de mapas y modos, con las fuentes de la investigación: `docs/MAPAS_Y_MODOS.md`.
- **Seis mapas prerenderizados en Blender** con el método del laboratorio (zonas horneadas a 70 px/m, sin luces de Godot): LA REPRESA, PLATAFORMA TIFÓN, EXPRESO 47 (tren modular de 5, 7, 9 u 11 vagones, en marcha), EL AUSTRAL (barco), HOSPITAL SAN TELMO (alas claras y en penumbra) y PATIO 9 (chico, encuentros rápidos). Cuatro tienen además un **tamaño chico** con pasos cerrados. Todos pasan el validador con 0 fallas.
- **Nueve modos contra bots** en los siete mapas: duelo por equipos, conquista de zonas, conquista de vagones (tren), rey de la colina, bomba, extracción del maletín, localizá y destruí, todos contra todos y práctica. Hasta 12 operadores. Al terminar se cobran experiencia, créditos y contratos.
- **Bots tácticos nuevos** (`systems/ai/bot_tactico.gd`): red de caminos por mapa, vista y oído, reacción con demora humana, ráfagas y cobertura para recargar.
- **Disparo con peso** (`c90_actor.gd`): el arma patea y sube la mira, la ráfaga larga se abre y se cierra al soltar; correr o girar de golpe abren los tiros; cada clase de arma pesa distinto (fusil 9 % más lento que pistola, francotirador 21 %); se arranca y se frena con inercia; una bala que pasa cerca silba y sacude la vista.
- **Impactos** (`golpes_hud.gd`): marca en el punto exacto donde pegó (blanca cuerpo, ámbar cabeza, roja abatido) con su sonido, arco que señala de dónde te tiraron, latido con poca vida.
- **Daño corregido:** al sacar la anatomía (0.91) se había perdido la mitad del daño y un enemigo aguantaba 7 balas de fusil en el pecho. Vuelve a 4 en el pecho y 1 en la cabeza (`c90_heridas.gd`).
- **Postura del operador:** apunta casi de frente (antes quedaba muy de costado) e inclinarse dobla el torso con los pies plantados, sin parecer que se cae. El golpe con el arma ya no mete el brazo en el cuerpo.
- **Cámara:** ya no se mete en una pared pegada al hombro ni sale por una ventana que quedó a la espalda; sin lugar para el hombro, mira por encima del casco.
- **Menú nuevo** con fotos renderizadas de cada mapa, plano con las zonas, elección de modo, tamaño y nivel; Armería, Depósito, Tienda, Ranking, Cuenta y Ajustes con el mismo estilo; 71 fotos de armas. **Botones de la partida** chicos, con íconos propios y letra Barlow. Ajustes con − y +, sin deslizadores.
- **Mapas que se bajan aparte:** PATIO 9 y LAB-02 vienen con el juego; los otros cinco, desde el menú (`systems/core/paquetes.gd`), con retoma si se corta y verificación. Pesan (paquete / memoria de la placa con todo cargado): PATIO 9 20 MB / 17 MB, EXPRESO 47 27 / 22, LA REPRESA 56 / 51, EL AUSTRAL 60 / 56, HOSPITAL SAN TELMO 65 / 61, PLATAFORMA TIFÓN 82 / 78. Referencia: LAB-02, 234 / 197.
- **Arreglos encontrados al probar:** **chocar casi de frente contra un canto (marco, columna, borde de un contenedor) dejaba al operador clavado** aunque siguiera caminando: ahora siempre resbala y, si el canto es finito, se corre al lado libre (`tests/cantos`: de 7 clavados en 9 intentos a 0); tirón de 110–220 ms en la primera herida (las manchas se dibujaban en el momento; también estaba en la 0.93), ahora se prepara en la pantalla de carga; dos operadores en el mismo punto exacto salían despedidos fuera del mapa (`tests/encimados`); enemigos en el mapa chico del piso sólo si alguien del equipo los ve o disparan.
- **Paredes limpias** (`tools/mapas/coplanares.py`, sin volver a hornear): donde una pared se mete en otra quedaban franjas negras y un rayado; ahora se detectan y se rellenan con la textura del mismo material. Las caras vecinas se solapan 1 mm (se veían puntitos blancos en las juntas) y el zócalo de piso sigue por debajo de las ventanas.
- **Cámara:** el plano cercano vuelve a 0,25 m (más precisión de profundidad, contra el titileo en el Mali) y baja a 0,12 sólo con una pared a menos de medio metro.
- **Medido en el contenedor** (sin pantalla de teléfono): suite de 20 pruebas con 0 fallas; flujo menú → partida → menú con 0 fallas; descarga de un mapa grande con corte en el medio y con archivo dañado, OK; 20 partidas de bots de 60 s y 8 más de 40 s sobre la versión final (los siete mapas, los ocho modos con puntaje, tamaños chico y completo, trenes de 5, 9 y 11 vagones): 0 operadores trabados y 0 fuera del mapa. `docs/AUDITORIA_POSES.md` queda desactualizado en los clips que cambiaron de postura. **Nada de esto se probó todavía en el Z2356.**

## 0.93 Muerte de trapo · las heridas ya no se ven a través de las paredes
Pedido del dueño (23/12/2026): «el cuerpo queda flácido, como que se desconecta del cerebro, y se desvanece».
- **Sin clips de muerte.** Al morir se apagan los músculos y el cuerpo se desploma con física propia (`c90_trapo.gd`: 16 puntos, huesos de largo fijo, topes de rodillas, codos, cadera y cuello) desde la pose que tenía. Cabeza y brazos se aflojan al instante; las piernas aguantan ~1,15 s: se tambalea, **da pasos hacia atrás** con cada tiro y se le doblan las rodillas. **Tiro a la cabeza o explosión: cae de golpe.** Choca contra pisos, escaleras, paredes y muebles; en el piso los tiros lo siguen sacudiendo; quieto, se duerme (sin costo).
- Se quitó la muerte por animación de 0.91/0.92 (clip lento, caída sin piernas aparte): ahora todo sale de la física.
- **Heridas a través de las paredes:** las marcas rojas sobre el cuerpo se dibujaban por encima de todo, así que un cuerpo detrás de una mesada las dejaba flotando sobre ella (muy probablemente lo de la captura del 22/12; la 0.92 no lo había corregido). Ahora las paredes y los muebles las tapan.
- El cono de visión usa dónde quedó tendido el cuerpo, no dónde estaba parado.
- Medido en el contenedor (`tests/muerte_shots`): cadera en el piso a 1,1 s (un tiro), 2,0 s (disparándole), 0,4 s (cabeza); retrocede 1,8–2,2 m con tiro al pecho; 0 heridas visibles a través de paredes; la física cuesta 0,46 ms por cuadro por cada cuerpo en movimiento. 20 pruebas, 0 fallas; cliente liviano OK; 49 scripts congelados de 64, misma firma. **No probado en el teléfono.**

## 0.92 Los cuerpos reaccionan a cada impacto · la sangre ya no queda en el aire
Pedido del dueño (con captura): manchas rojas flotando sobre las mesadas y cuerpos que se quedaban fijos al seguir disparándoles.
- **Por qué se quedaban fijos:** la línea agregada en 0.91 que apoya en el piso al operador sin piernas pisaba en cada cuadro el único sacudón que tenía el cuerpo muerto.
- **Reacción física nueva (`c90_golpes.gd`, modificador del esqueleto, encima de la animación):** cada bala gira el hueso que la recibe y los que arrastra (torso con latigazo de cabeza, cabeza, brazos, rodillas), en la dirección del disparo, y vuelve como un resorte; un tiro descentrado en el pecho además lo hace girar. Vale vivo, cayendo y **ya en el piso** (ahí además el cuerpo pega un saltito). El cuerpo retrocede con cada impacto respetando paredes y muebles.
- **«Algunos vuelven»:** el enemigo abatido reaparecía a los 6 s en el mismo lugar. Ahora el cuerpo queda 40 s y el relevo entra a los 20 s, sólo si el jugador está a más de 9 m y no ve el punto.
- **Sangre (`c90_blood.gd`, `c90_sangre_lab.gd`):** una mancha sólo se dibuja si entra entera sobre una superficie real (piso del nivel que corresponde o muro); si no entra se achica y si tampoco, no se dibuja. Antes: piso siempre a altura 0 (mal en subsuelo y piso de arriba), paredes pegadas a las cajas de colisión de los muebles (quedaban en el aire) y charco puesto donde estaba parado. Ahora el charco se forma debajo del cuerpo caído.
- Medido en el contenedor (`tests/muerte_shots`): con el cuerpo en el piso, un tiro mueve entre 5 cm (cabeza) y 33 cm; 0 de 146 manchas de piso en el aire. 20 pruebas, 0 fallas; cliente liviano OK; 49 scripts congelados de 64, misma firma (no hace falta reinstalar). **No probado en el teléfono.**

## 0.91 Sólo 3.ª persona con cámara táctica · muerte pesada sin cámara lenta · sin anatomía
- **Cámara táctica en 3.ª persona (única vista).** Se borró la 1.ª persona (arma pegada a la cámara, cabeza achicada, botón VISTA, `c90_personaje_1p.gdshader`, prueba `fp_arma`/`mira_shots`) y lo que quedaba de la cámara cenital (`c90_niebla.gd`, cámara que gira, opciones de altura, inclinación, adelanto y estilos de visión). `c90_camera.gd` reescrita: la cámara va del lado del hombro del fusil y se pasa al otro con HOMBRO (o al inclinarse); **APUNTAR** (botón o clic derecho) la acerca al hombro (1,05 m) y cierra el campo visual (×1,4 fusiles, ×1,2 pistola, ×2,6 con mira telescópica); inclinarse la asoma con la cabeza; el paso lateral despacio corre la vista; nunca atraviesa paredes. Hombro por defecto 0,62 m (antes 0,45: el cuerpo tapaba el blanco). Los valores de cámara guardados antes no se leen (`c90.cfg` versión 2).
- **Muerte pesada sin cámara lenta.** Al abatir ya no hay cámara lenta, acercamiento ni rayos X: el juego sigue a velocidad normal (sólo un sacudón corto). La animación de muerte va lenta: queda colgado 0,3 s a 0,3× y sigue a la velocidad justa para tocar el piso a los ~2,2 s (antes, a velocidad normal, entre 0,5 y 4 s según el clip; las de pie 0,7–1,5 s); ya en el piso vuelve a velocidad normal. **Cada tiro que entra mientras cae lo vuelve a frenar 0,12 s**: se nota que le seguís pegando y hay tiempo de seguir tirando (sangre y desmembramiento igual que siempre). Medido en el contenedor (`tests/muerte_shots`, tiempo de juego): cadera en el piso a 1,6 s con un tiro, 1,8 s disparándole cada 0,25 s; velocidad del juego 1,00 todo el tiempo.
- **Sin las dos piernas cae al piso.** Antes quedaba parado en el aire. Ahora cae con gravedad hasta apoyar la cadera y el clip pasa a velocidad normal (`c90_actor._sin_piernas_y`): en la prueba, cadera a 0,14 m del piso a los 0,5 s.
- **Sin anatomía.** Se borraron las 6 anatomías ajustadas (`assets/anatomy/fit_v3`, 113,6 MB del paquete «personajes») y sus herramientas (`tools/anatomy*`). El daño, la sangre y el desmembramiento siguen andando (los scripts congelados ya contemplaban que falte). Rayos X apagados (`Settings.xray = 0`) y sus opciones fuera de los Ajustes. **El paquete «personajes» pasa de 292 a ~178 MB y el teléfono lo vuelve a bajar una vez.**
- 20 pruebas, 0 fallas (nuevas: al abatir el juego no entra en cámara lenta y el clip arranca lento; APUNTAR pone la cámara en modo apuntar); cliente liviano OK; 49 scripts congelados de 64, firma de la APK sin cambios. **No probado en el teléfono.**

## 0.90 Limpieza: se borran C90 y la Hacienda; el laboratorio es el punto de partida
- **Único mapa: el laboratorio LAB-02.** Menú: «JUGAR · LABORATORIO LAB-02». Se borraron el mapa C90 y la Hacienda: imágenes horneadas (`assets/c90`, `assets/hacienda`), descripciones (`data/maps/c90.json`, `hacienda.json`), scripts propios (`hacienda_map`, `hacienda_luz`, `hacienda_door`, `c90_haces`), herramientas (`tools/c90`, `tools/hacienda`), 13 pruebas de imagen, sus paquetes y dos configuraciones muertas de Alfa Full. `c90_map.gd` queda como base liviana del laboratorio.
- **Descarga:** instalación nueva de ~1.160 MB a ~526 MB (−634 MB: C90 337,9 MB + Hacienda 295,3 MB). En el teléfono, el código nuevo borra esos dos paquetes viejos al abrir el menú (el cargador de la APK no borra nada). APK sin cambios (misma firma): no hace falta reinstalar.
- Pruebas adaptadas al laboratorio (`mapa`, `mirar`, `balistica`): 20 pruebas, 0 fallas, 0 SCRIPT ERROR; cliente liviano OK. **No probado en el teléfono.**
- Informe de tamaños (armas 139,5 MB, anatomía 113,6 MB, laboratorio 202,5 MB…) y propuesta de limpieza pendiente de OK: `docs/AUDITORIA_LIMPIEZA.md`.

## 0.89 Láser pegado al cañón y vista táctica al desplazarse de costado
- **Láser:** se separaba del arma al girar, caminar o correr. Causas: (1) se dibujaba antes de que el IK ubicara el arma (salía de donde estaba el cuadro anterior); (2) el modelo del jugador se movía en cada cuadro pero se dibujaba interpolado entre pasos de física, atrasado respecto de la cámara (el arma «nadaba» hasta ~5 cm en 1.ª persona). Arreglo: el láser se vuelve a dibujar cuando el esqueleto ya ubicó el arma (`skeleton_updated`); el modelo del jugador no se interpola por su cuenta (el operador sí) y en 1.ª persona el IK compensa la interpolación (`c90_arm_ik.view_fix`): arma y manos quedan fijas a la cámara. Además el haz sólo se ve si el cañón apunta hacia el punto (al correr o recargar no hay un láser torcido saliendo del costado), y de cadera arranca en la boca. Medido en el contenedor (`tests/laser_shots`): distancia en pantalla entre la boca y el haz ≤ 4 px en 1.ª persona y 0 px en 3.ª, girando, caminando de costado y corriendo (antes hasta 33 y 78 px).
- **Paso lateral táctico:** al desplazarse de costado despacio (sigilo o paso táctico, no corriendo ni inclinado) la vista se corre hacia ese lado para ver más allá: 13 cm en 1.ª persona (queda dentro de la cápsula, no atraviesa paredes), 42 cm en 3.ª (con rayo contra paredes). El apuntado no cambia: el láser marca dónde pega. Entra en ~0,6 s (`c90_camera._paso_lateral`).
- 20 pruebas, 0 fallas; 49 scripts congelados de 64 (APK sin cambios, sólo paquete de código). **No probado en el teléfono.**

## 0.88 Dedos y agarre por arma, cambio de cargador visible, inclinación de torso, cambio de hombro y 1.ª persona
- **Agarre por arma** (`data/agarres.json`, calculado con `tools/agarre/ajustar_agarre.gd` sobre la malla de cada una de las 71 armas): se mide la silueta lateral, se encuentra la empuñadura real y el cargador, y se cierra cada falange hasta tocar el arma (primer contacto, con un mínimo por dedo). En 60 armas el marcador de la mano estaba 2–10 cm por encima o por delante de la empuñadura y se corrigió; las otras 11 conservan el original. Se aplica al recibir el arma (`c90_actor.ajustar_arma`) sin tocar el paquete «personajes» (no hay descarga grande nueva).
- **Índice en el gatillo:** fuera del gatillo cuando se camina; al disparar (y 0,4 s después) o al apuntar en 1.ª persona el índice entra al gatillo (`c90_arm_ik`, perfiles `r`/`r_gatillo`/`l`).
- **Cambio de cargador visible:** el cargador vacío se ve salir y cae con su forma real (copia de la malla, rayo al piso), el arma queda sin cargador durante el cambio y la mano trae el nuevo hasta encajarlo. Hecho con recorte por caja en el shader (`c90_arma_textura_clip`, `c90_arma_color_clip`, contorno). 22 armas con caja de cargador detectada; escopetas, pistolas, francotiradores y 8 armas de forma dudosa usan el cargador genérico de antes.
- **Inclinación:** ahora gira sólo el torso (32°) y la cabeza; el cuerpo ya no se desliza de costado. El ojo y los tiros salen 0,3 m al costado.
- **Cambio de hombro:** más pausado (0,5 s) y en espejo con los perfiles de dedos de cada mano.
- **1.ª persona:** el arma va pegada a la cámara (no se ve el interior al correr o caminar: se descarta lo que queda a menos de 30 cm de la cámara y el cuerpo propio oculta la zona de la cabeza), mira alineada con el centro de la pantalla (M4 punto rojo, AK alza y guion), enfoque por aumento sin efectos (rifle 1,25×, pistola 1,12×, francotirador/DMR 4×), recarga encuadrada delante de la cámara y pose de carrera de pistola corregida.
- Pruebas nuevas de imagen: `tests/fp_arma`, `tests/cuerpo_shots`, `tests/cargadores_shots`. 20 pruebas, 0 fallas; 49 scripts congelados de 64 (APK sin cambios). Verificado en el contenedor. **No probado en el teléfono.**

## 0.87 Personajes retopologizados y texturizados (los 6) + arreglo del teléfono (sin laboratorio, C90 se cerraba)
- **Personajes nuevos REEMPLAZAN a los viejos** (pedido del dueño: sin réplicas). Cada uno: malla rehecha (~16.200 triángulos, antes ~19.500 con piel reducida a ~4.900 y color plano), manos del operador de Black Veil cortadas en la muñeca con guante táctico pintado (2.400 triángulos por mano), texturas horneadas en Cinema3DSHR (Release `personajes-tex-v2`: color con oclusión, normales con costuras y trama de tela) y uniforme propio (doc en gris carbón). Una sola copia por personaje: `assets/lined/characters/<id>.scn` (cuerpo + guante, 2 superficies, LOD automático ~16k → 5,7k → 2,8k → 1,4k). Se borraron `assets/lined/characters_skin/` (pieles viejas de color plano), `tools/character_skin/build_skin.gd`, la rama «characters» de `tools/bake_lined.gd` (habría pisado los nuevos) y `tests/personajes_color`.
- Texturas en `assets/characters_tex/` (webp → ETC2 con mipmaps): cuerpo 1024 color + 512 normales, guante 512 + 512. Sin ORM (la oclusión ya está en el color). Archivos: texturas 2,6 MB + mallas 5,0 MB = 7,6 MB (antes 8,2 MB entre personajes y pieles). Las de 2048 quedan en la Release para una futura pantalla de selección.
- Mismo esqueleto y la misma piel (Skin) de antes: animaciones, ajuste de huesos y desmembramiento sin cambios. El material va en cada superficie: el miembro cortado conserva manga y guante con textura (verificado en el contenedor, `tests/killcam_shots`). Color de vértice tomado de la textura para los rayos X de la cámara de muerte.
- Herramientas: `tools/character_skin/importar_texturas.py` (Release → webp + `.import`) y `tools/character_skin/textura_real.gd`; shader `assets/lined/s/personaje_textura.gdshader` (luz fija, sin luces del motor).
- **Arreglo teléfono:** los shaders que usan las armas y personajes nuevos (`arma_textura`, `arma_color`, `personaje_textura`) estaban en `systems/render/` (viajan con el código). Si el teléfono corre el código viejo de la APK (el «modo seguro» descarta el paquete de código después de un cierre en los primeros 15 s, y el código viejo no tiene el laboratorio), las armas nuevas no encontraban su shader → C90 se cerraba al crear las armas. Ahora están en `assets/lined/s/` dentro del paquete «personajes» (misma longitud de ruta: las escenas se parcharon sin rehacerlas). Además, al cambiar el código se publica un paquete de código nuevo que el teléfono vuelve a bajar. **No probado en el teléfono.**
- Desmembramiento: ya ocurre sólo con el tiro que mata o sobre el cuerpo que está cayendo/muerto (`Actor.take_damage`); con el enemigo vivo no se corta nada.
- Pendiente: la red de luz de la Hacienda nocturna no tiñe todavía a los personajes texturizados (quedan con su luz fija).

## 0.86 Arreglo: las armas nuevas no aparecían en el teléfono
- Causa: el juego monta los paquetes en orden alfabético sin reemplazar archivos (`boot.gd`, `load_resource_pack(..., false)`): gana el primero. El paquete «mapa_torre_alfa» (v222) traía por error copias viejas de `assets/lined` (las pieles de las 71 armas) y, al montarse antes que «personajes», tapaba las nuevas (también el M4 de 0.83).
- Un solo juego de armas: se borraron las copias que sobraban, `assets/lined/weapons/` (71 mallas viejas «en línea», 12 MB, sólo se usaban si faltaba la piel) y las herramientas viejas que rehacían las pieles de colores (`color_real.gd`, `build_skin.gd`, `decimar*.py`: habrían pisado las armas buenas). Quedan sólo las 71 texturizadas (`assets/lined/weapons_skin` + `assets/weapons_tex`); son las mismas que muestran la armería, el mercado y el inventario (todos usan `Firearm.create`). Los originales siguen en el historial (commit `af6443c`).
- Arreglo: el preset de Torre Alfa excluye `assets/lined`, `assets/weapons_tex` y `assets/audio`; los mapas prerenderizados excluyen `assets/weapons_tex`; `build/paquete_torre_alfa.txt` obliga a rehacer ese paquete; la versión de «personajes» ahora incluye `assets/weapons_tex` (un cambio sólo de texturas también se publica). Verificado en el contenedor: el paquete nuevo de Torre Alfa no tiene ningún archivo de armas ni comparte archivos con «personajes». **No probado en el teléfono.**

## 0.85 Las 71 armas con texturas propias + versión liviana
- Horneado en Cinema3DSHR (Release `armas-texturas-v3`, corrida 50424031677: una máquina por arma, 60 a la vez, 71/71 OK). Cada material del original se clasifica en metal, polímero, madera (con vetas), vidrio, FDE, anodizado o punto rojo y conserva su color; desgaste en aristas, rayones, polvo, bordes redondeados en el relieve. El M4 entra con los ajustes v3 (FDE más oscuro, punto más brillante, desgaste más en los bordes).
- Cada arma: forma completa de cerca + versiones livianas para la distancia (LOD automático) y texturas comprimidas ETC2 por tamaño (largas 1536/1024/512, cortas 1024/512/256). Texturas de las 71: **127 MB** medidos en el contenedor (archivos importados); en memoria de video sólo las armas en uso (~1–2,5 MB cada una).
- Misma forma y marcadores que antes (cajas iguales; mp5_2 y revolver_1 difieren 3–4 mm). Importador: `tools/weapon_skin/importar_texturas.py`. 20 pruebas, 0 fallas. **No medido en el teléfono.**

## 0.84 M4 con versión liviana para la distancia y texturas comprimidas
- Versiones livianas (LOD) generadas con el simplificador de Godot sobre los mismos vértices y UV: M4 9279 → ~4600 → ~630 triángulos; el motor elige sola según el tamaño en pantalla (en 1.ª persona, la completa).
- Texturas achicadas por tamaño de arma (largas: color 1536, normales 1024, ORM 512; cortas: 1024/512/256) y comprimidas ETC2: el M4 pasa de ~6 MB a ~2,4 MB, en 1.ª persona prácticamente igual.
- `tools/weapon_skin/importar_texturas.py`: mete las 71 armas del horneado `armas-texturas-v3` (en curso en Cinema3DSHR). Verificado en el contenedor (20 pruebas, 0 fallas). **No medido en el teléfono.**

## 0.83 M4 con texturas propias (horneadas en 64 máquinas)
- El M4A1 usa la malla y las texturas horneadas en Cinema3DSHR (flujo `texturizar_armas.yml`, Release `armas-texturas-v2`, 8×8 mosaicos en 64 máquinas): color con desgaste en aristas, rayones y polvo, mapa de normales (aristas redondeadas, grano) y ORM. Misma forma y mismo marco que antes (caja 0,081 × 0,316 × 0,84 m igual a la piel anterior), mismos marcadores; 9279 triángulos.
- Shader `systems/render/arma_textura.gdshader`: sin luces del motor (luz fija dentro del shader, como `arma_color`) más un brillo leve en el metal gastado; contorno de siempre. Texturas en `assets/weapons_tex/` importadas comprimidas para la placa (ETC2 en Android): color y normales 2048, ORM 1024 (≈ 7 MB de memoria de video con mipmaps).
- Herramienta: `tools/weapon_skin/textura_real.gd -- <id> <arma_real.glb>` (reemplaza la piel conservando marcadores y metadatos). Las demás armas siguen con la piel de colores.
- Fusil a la espalda (con la pistola en la mano) más vertical: ~20° en vez de ~30°, la culata asoma menos al costado.
- Verificado en el contenedor (fotos 1.ª/3.ª persona, 20 pruebas, 0 fallas). **No medido en el teléfono.**

## 0.82 LAB-02 todo en alta (sin tirones) + controles redondos + inclinarse de verdad
- Mapa: las 89 zonas en ALTA (70 px/m) importadas comprimidas para la placa (ETC2 en Android, 188 MB en vez de ~1500 MB descomprimidas). Al entrar se cargan las 14 más urgentes y el resto llega de a una por cuadro; nunca se suelta ninguna: no hay más cambios de calidad mientras se juega. Opción «Todo el mapa en alta» (desactivable: vuelve al modo cercanía/campo visual). Paquete del mapa ≈ 195 MB. Teléfono: ZTE Blade V60 (Z2356), Unisoc T616, Mali-G57, 8 GB de RAM. **No medido en el teléfono.**
- Vidrio grande opaco espejado (por el vidrio no se ve el fondo; antes se veían NPC y mapa «en rayos X»). Además deja de ser una capa transparente.
- Botones de inclinarse / tenderse / hombro / mochila / volar / reanimar: redondos con aro de color, arriba a la izquierda (no pisan el botón de disparo).
- Inclinarse: un toque = del todo hacia ese lado (~0,15 s); otro toque o RECTO = vuelve. La cámara acompaña (se corre 38 cm y rota 9°) en 1.ª y 3.ª persona.
- Láser en 1.ª persona: se ve el haz (arranca 35 cm adelante de la boca, más fino) y el punto es opaco (con suma no se veía sobre las paredes blancas).
- Menú de opciones sin nada de cámara cenital: cámara 1.ª/3.ª, sensibilidades, invertir Y, campo visual, distancia/hombro 3.ª, láser, controles, mapa.
- Prueba de texturas Tripo3D en el M4 (fuera del juego, no integrada): estándar 0,10 USD y HD 0,20 USD; ver docs/RECURSOS.md. Escalera con abertura lateral: pendiente (pedido del dueño: después del fusil).
- Pruebas: 20, 0 fallas (la de laboratorio suma «todo en alta»: 89 zonas cargadas y ninguna soltada al moverse).

## 0.81 LAB-02: puertas libres, más luz abajo, todo dibujado y menú de 1.ª/3.ª persona
- Puertas: ningún objeto delante (pizarra, trajes amarillos, coberturas, macetas): `despejar_puertas()` en `tools/laboratorio/layout.py` quita el mueble entero si pisa 1,4 m delante/detrás de una puerta. El validador ahora revisa también coberturas y objetos no sólidos, y suma la regla «pasos angostos» (no quedar trabado entre dos objetos). 0 fallas.
- Luz: la escalera tiene panel y aplique en todos los tramos (subsuelo incluido); `luz_minima()` agrega plafones en los ambientes oscuros (34). Horneado v4 parcial (71 zonas nuevas, 18 reutilizadas).
- Dibujo: todas las zonas en memoria con textura chica; se dibuja lo visible por el grafo hasta 7 saltos (nada negro al fondo) y se pasa a 70 px/m lo cercano y lo del cono de la cámara, una textura por cuadro (menos tirones). Mallas binarias leídas en paralelo (`preparar_horneado.py`). Cámara persona: lejano 95 m.
- Menú de opciones reordenado para 1.ª/3.ª persona: sensibilidad H/V, invertir Y, campo de visión 1.ª y 3.ª, distancia y hombro de 3.ª, láser, segundo disparo, zonas en alta. Lo cenital queda aparte, sólo en los mapas de ejemplo.

## 0.80 Mirar libre en todas las direcciones (apuntado vertical)
- Arrastrar arriba / abajo en la mitad derecha levanta o baja la mira (−60° a +70°; sensibilidad vertical de los ajustes). Vale también con el dedo del botón de disparo.
- `c90_actor.pitch`: el disparo, el láser y el arma (IK) siguen el apuntado vertical; el tronco y la cabeza acompañan. Sólo en 1.ª/3.ª persona; en la cenital queda en 0 (disparo horizontal).
- Cámara: 3.ª persona orbita detrás (baja al mirar arriba); 1.ª persona gira el ojo alrededor del hombro para que el fusil quede en su lugar de la pantalla.
- Prueba `mirar` amplía: arrastrar arriba levanta mira, disparo y cámara; en la cenital el disparo vuelve a ser horizontal. 20 pruebas, 0 fallas.

## 0.79 Mirar libre táctil (1.ª/3.ª persona) + segundo botón de disparo + animaciones de escalera
- `systems/core/c90_mirar.gd` (paquete de código, sin tocar Hud ni PlayerController): se quita el joystick derecho; arrastrar en cualquier parte libre de la mitad derecha gira la vista.
  El botón de disparo de fábrica pasa a la izquierda, arriba del joystick de movimiento (movible en el editor de controles). Quien aprieta disparo y arrastra el mismo dedo dispara y gira a la vez.
- Segundo botón de disparo opcional (panel de opciones: casilla + posición X/Y; `Opt.fire2*`), también dispara y gira al arrastrar. En la cenital vuelve el joystick derecho.
- Escaleras: `stairs_up` / `stairs_run_up` / `stairs_down` (mixamo-respaldo) al pisar una rampa del laboratorio (`c90_pasos.escalera`).
- Sólo gira en horizontal: el apuntado vertical no existe en el juego (los disparos son horizontales).
- Pruebas: `mirar` (toques simulados) y detección de escalera. 20 pruebas, 0 fallas.

## 0.78 LAB-02 jugable: carga de zonas por cercanía y por campo visual (1.ª / 3.ª persona)
- `systems/map/laboratorio_map.gd` (paquete de código, sin class_name): 89 zonas horneadas (`assets/laboratorio/horneado/`, paquete propio `laboratorio_prerender`, ~29 MB importadas como WebP con pérdida).
  **Cercanía:** mismo nivel a `radius` m; otro nivel sólo lo pegado (7 m). **Campo visual:** cono de la cámara (fov/2 + 14°, hasta 34 m) pero sólo zonas a ≤ 3 saltos del grafo
  de zonas (puertas + cajas de escalera): lo que queda tras una pared no se carga. Histéresis (cono +30°, radio +5 m, vida mínima 2 s), tope de 18 zonas, 2 pedidos al hilo a la vez.
- Altura de piso multinivel: `c90_pasos.altura()` (pisos + rampas de escalera); `c90_actor` ya no fuerza y = 0 en mapas con `niveles`. NPC con `y`.
- Vidrio grande (`vidrio_lab`, `vidrio_ext`) dibujado aparte en una sola malla translúcida; colisiones en su altura real.
- Menú: «LABORATORIO LAB-02 · 1.ª / 3.ª PERSONA (prueba)»; el botón de vista alterna sólo 1.ª/3.ª (sin cenital). Arranque directo: `-- --laboratorio`.
- Prueba `laboratorio` en `tests/run_tests.gd` (89 zonas, grafo conexo, cercanía, campo visual, alturas) y `tests/lab_juego.tscn` (fotos en juego). 19 pruebas, 0 fallas.
- Pendiente: animaciones de escalera en el actor, bases/NPC por equipo, modos de juego, medir en el Z2356.

## 0.77 LAB-02: carril libre + coberturas a los costados de los pasillos
- Corrección del pedido del dueño: «liberar los caminos, no quitar las cubiertas». Ahora cada pasillo tiene un **carril central libre** (2–3,6 m) y las **coberturas pegadas a las paredes**, alternadas y con huecos: galería (barreras), puente (barreras y cajas), túnel (cajones, palets, vagonetas), distribuidores, esclusa, antesala y andén. Código: `limpiar_caminos()` + `cubiertas_de_pasillos()` en `tools/laboratorio/layout.py`. El validador sigue en 0 fallas (ninguna puerta tapada, todo se alcanza desde las dos bases).
- Horneado v3 lanzado en Cinema3DSHR con el mapa corregido.

## 0.76 LAB-02: caminos limpios y horneado en marcha; pasos por superficie; animaciones de escalera
- **Caminos limpios** (pedido del dueño): las rutas, los distribuidores, los pasillos y los pasos que cruzan las salas de transición quedan sin muebles ni coberturas a la altura del cuerpo; las coberturas quedan sólo dentro de las salas. Esto se hace en `tools/laboratorio/layout.py` → `limpiar_caminos()`. Se sacaron 89 piezas; los rieles y las marcas del piso se conservan. El validador da 0 fallas, y la escalera de planta baja y planta 1 ya tienen ambiente propio (49 ambientes).
- **Horneado LAB-02** lanzado en Cinema3DSHR (`hornear_laboratorio.yml`): 89 zonas en hasta 60 máquinas, 70 px/m, luces ×8, con techo, texturas Poly Haven, líneas en las aristas, salida WebP. Resultado en la Release `lab02-horneado-v2`: 89 zonas que pesan 15 MB en WebP, a 70 px/m o más, con 237 mil triángulos. Se revisan en Godot con `tools/laboratorio/horneado.tscn`, sin luces del motor.
- **Pasos** en los mapas cenitales (C90, Hacienda, LAB-02): el operador y los NPC ahora suenan según el piso que pisan (`systems/audio/c90_pasos.gd`), con los sonidos de Black Veil que vienen de Extraction Tactical (`step_concrete/tile/dirt/wood/grass/asphalt`; el metal usa `fs_metal`; agachado o en sigilo, `fs_sneak`). Cada paso avisa su ruido a la IA. Antes, en estos mapas no sonaban pasos.
- **Animaciones de escalera** desde mixamo-respaldo: `stairs_up`, `stairs_down` y `stairs_run_up`, en la biblioteca `player_anims.res` (232 clips; los otros 229 no cambiaron). Se conectan al integrar el LAB-02, cuando el operador siga la altura del piso.
- Verificado en el contenedor: 18 pruebas sin fallas, y el piso correcto según la zona (vestíbulo → baldosa, puente → metal, túnel → tierra). **No probado en el Z2356.**

## 0.75 LAB-02: laboratorio de dos torres (vista previa sin render)
- Mapa nuevo **interior** a escala real según el HTML del dueño: dos torres de tres niveles unidas por **puente elevado**, **galería de planta media** y **túnel de servicio**, con escaleras, 45 ambientes temáticos, coberturas y luz baja (`docs/LABORATORIO.md`).
- `tools/laboratorio/layout.py` genera `data/maps/laboratorio.json`; `tools/laboratorio/validar.py` es el validador nuevo de **varios niveles**: 0 fallas. El validador encontró dos puertas que daban al hueco de la escalera (servidores y control), y ya se movieron.
- Vista previa en Godot (`tools/laboratorio/vista.tscn`) con luces sólo de vista previa. **No se horneó** y todavía no está en el juego. Verificado en el contenedor; no probado en el Z2356.

## 0.74 Cámara de muerte con anatomía; miembros cortados con los colores del personaje
- **Cámara de muerte (C90 y Hacienda):** además de la cámara lenta, ahora se encienden los rayos X de la anatomía (lo mismo que la toma de Black Veil: `AnatomyBody.show_killcam`): la ropa se abre alrededor de la herida principal (y hasta 3 más) y se ven huesos, órganos y vasos rotos; al terminar la toma (2 s) se apagan. La ropa que queda alrededor del corte conserva los colores del personaje (el material de rayos X leía una textura que los personajes ya no tienen) y no usa luces del motor.
- **Miembros cortados:** salían blancos porque la piel del personaje guarda debajo el material «papel» del dibujo técnico y el corte copiaba ése. Ahora el miembro suelto usa el color real de los vértices, con el mismo estilo que el resto del cuerpo (red de luz de la Hacienda).
- Todo en el código del paquete (`systems/core/c90_game.gd`); no cambia ningún script congelado en la APK.
- Verificado en el contenedor (`tests/killcam_shots`): toma con costillas, órganos y columna visibles; brazo cortado verde oliva con la mano en color piel. **No probado en el Z2356.**

## 0.73 Primera persona: APUNTAR por los aparatos de puntería; armería con los colores nuevos
- **Primera persona sin apuntar:** el ojo a la altura de la cabeza mirando derecho; el fusil al hombro queda abajo a la derecha y se dispara igual (fuego desde la cadera).
- **APUNTAR** (botón en pantalla que se fija con un toque, o botón derecho del mouse; sólo en 1.ª persona): la cámara pasa en 0,2 s a los aparatos de puntería del arma que sostienen las manos: el ojo detrás del marcador «Sight» de cada arma (`assets/weapons/models.json`; 9 cm, pistolas 12 cm), mirando por el eje del cañón. Alza, guion y punto rojo quedan en el centro. Campo visual 52° (francotiradores y tiradores selectos 24°). Sólo entra cuando el arma está arriba apuntando (`apunta_ok`): corriendo o en una acción, vuelve a la vista normal.
- La cabeza propia se achica en 1.ª persona (no tapa la cámara ni la mira); su zona de impacto conserva el tamaño real (verificado: escala neta 1,0).
- Verificado en el contenedor (`tests/mira_shots`): M4A1 punto rojo centrado, AK alza y guion alineados al centro, M1911 alineada (se ve grande). **No probado en el Z2356**; el francotirador no se revisó en imagen.
- **Armería:** ya usa las mismas armas y el mismo operador que la partida (piel nueva con colores reales): `tests/armeria_shots`.

## 0.72 Armas y personajes con sus COLORES REALES y armas con mejor forma (en todo el juego)
- **Armas (las 71):** la «piel» de cada arma se rehízo con `tools/weapon_skin/color_real.gd` + `decimar_real.py` (Blender sólo para geometría, sin render):
  * **Color:** cada pieza toma el color del material del modelo original (en el historial de git, antes de `4f3fc99`; se extrae a `_orig/`, que no se sube). El metal se oscurece según su «metallic» (sin reflejos se veía plateado) y el negro puro pasa a gris carbón para que se vea el volumen. Desgaste leve en los colores de vértice: aristas vivas más claras (metal gastado) y mugre desparejo. Shader nuevo `systems/render/arma_color.gdshader` (sin luces ni texturas, tono suave por cara).
  * **Forma:** la piel anterior se había simplificado sin unir los vértices de las aristas vivas: Blender separaba las caras y quedaban picos y piezas deformadas. Ahora: **cerca** (< ~3 m: el arma en la mano, 1.ª/3.ª persona, mirar por la mira) la forma completa sin pérdida (sólo se unen vértices y se sacan caras coplanares; las miras, alzas y punto rojo quedan enteros); **lejos** la versión simplificada bien hecha con la MISMA cantidad de triángulos que la piel anterior, como LOD que el motor elige solo.
  * **Números (verificado en el contenedor):** cerca 253–15.878 triángulos por arma (M4A1 8.385; referencia Black Veil: fusil armado 15–17 mil); lejos igual que antes (M4A1 3.284 contra 3.290) — `tests/arma_lod`: el M4A1 dibuja 8.385 hasta 2 m y 3.284 desde 4 m. Una superficie y un contorno por arma (antes 3–5 superficies, 3–5 contornos y la malla de aristas): la Hacienda en 1.ª persona baja de 225 a 217 dibujos. Archivos: `assets/lined/weapons_skin` pesa 8,0 MB (antes 9,7 MB; vértices unidos y comprimidos). **No medido en el Z2356.**
  * Se quitaron las aristas negras («Lineas») de las armas. Hoja de contacto: `tests/armas_color`.
- **Personajes (los 6):** `tech_color_vc.gdshader` ya no aplana el color en 5 niveles ni lo aclara un 30 % hacia el blanco (se veía gris lavado y en manchas): muestra el color real de la textura original guardado en los vértices, con un tono suave por cara. Misma malla, sin texturas nuevas: igual peso y costo. También la red de luz de la Hacienda (`hacienda_luz.gd`) y el estilo de C90 (`c90_style.gd`) dejan de aplanar. Comparación: `tests/personajes_color`.
- Hacienda: el arma toma la luz del render sólo un 20 % en el equipo propio y un 75 % en el rival (para que no brille en lo oscuro).

## 0.71 Armas en la Hacienda: color con volumen, sin rayas (dueño: «se ven lineales y colores tenues»)
- **Causa:** las armas son la «piel» simplificada (`assets/lined/weapons_skin`, paleta gris pálida por pieza + malla «Lineas» de aristas negras + contorno), y en la Hacienda la red de luz les quitaba además el tono por cara (quedaban planas) y las oscurecía/azulaba con la luz de noche. El modelo original con color (M4 negro con piezas arena/bronce) no está en el repo: sólo existen la piel y la versión de líneas.
- **Cambio (sólo con la red de luz):** `hacienda_luz.gd` detecta las mallas del arma (dentro de un `Firearm` o la copia guardada con meta `wid`) y les pone `arma = 1`: color sin aplanar, más contraste (metal oscuro, `pow(c,2)·1,35`) y algo más de saturación, tono por cara de 4 niveles (1 / 0,87 / 0,75 / 0,62) y la luz del render sólo tiñe un 20 %. Se oculta la malla «Lineas» del arma. El fusil/pistola guardados (espalda/funda) toman el mismo estilo. Cuerpo y NPC: igual que antes.
- **Costo (verificado en el contenedor, `tests/arma_luz`, render por software):** mismo shader para todos (no se compila ninguno nuevo), mismos materiales; llamadas de dibujo 227→225 (1.ª persona) y 239→236 (3.ª) por ocultar las aristas; el shader suma ≈ 12 operaciones por píxel de personaje y ninguna lectura de textura. Tiempo de cuadro: diferencias de −13 % a +7 % según la ronda, dentro del ruido del contenedor (el mismo modo varía 120–150 ms entre corridas). **No medido en el Z2356.**

## 0.70 Cámaras de PRIMERA y TERCERA PERSONA (prueba; referencia: Black Veil)
- Opción en partida: botón «VISTA» arriba al centro (cenital → 3.ª persona → 1.ª persona) y «Cámara: …» en el panel ☰ (`Opt.vista`, se guarda).
- **3.ª persona:** sobre el hombro derecho (0,45 m al costado, 2,4 m atrás, ojos de la postura), se acerca sola si hay una pared detrás (rayo contra el mundo). **1.ª persona:** a la altura de los ojos (de pie 1,62 / agachado 1,12 / tendido 0,42 m, con transición suave), 0,22 m adelante de la cabeza para no ver adentro de ella; del láser sólo queda el punto.
- **Controles:** el stick izquierdo camina respecto de hacia dónde mira la cámara; el stick derecho GIRA la vista (izquierda/derecha, con la misma curva, sensibilidad y suavizado del apuntado) en vez de señalar una dirección.
- **Sin saltos ni vibración:** la cámara toma la posición INTERPOLADA del operador (la que se dibuja) y se suaviza en tiempo real; la cámara, el láser y el fusil guardado ya no usan la interpolación de física (se mueven en `_process` desde la posición interpolada). Antes el láser y el fusil en la espalda se dibujaban con la posición del último tick de física (hasta ~5 cm de desfase al caminar). Afecta también a la vista cenital.
- En 1.ª/3.ª persona se apaga la visión limitada vista desde arriba (la propia cámara ya limita lo que se ve). La Hacienda tiene cielo de noche (antes gris).
- Verificado en el contenedor: capturas de las dos cámaras (`tests/vista_shots`), 18 pruebas con 0 fallas. **No medido en el Z2356**: la suavidad del arma al caminar hay que verla en el teléfono (el contenedor renderiza por software y no sirve para juzgar vibración).

## 0.69 Hacienda v3: titileo en cruces de paredes y papeles; sin mochila cuadrada (fotos del dueño, v299: 45–57 FPS)
- **FPS (v299, medido por el dueño en el Z2356):** 57 en el patio, 45–47 en la casa, 30 en el Gran salón con 436 dibujos (antes 18–21). Mejoró con los NPC lejanos dormidos.
- **Titileo:** donde dos paredes se cruzan en T (una pasa un poco de más) y entre papeles apilados hay caras coplanares de objetos distintos que se pelean en el buffer de profundidad. Horneado v3 (`hb-nocturno-v3`): cada objeto se infla hacia afuera un escalón distinto (3, 9, 15, 21 o 27 mm según su índice) en vez de 2 mm para todos. Sin verificar en el teléfono.
- **Mochila cuadrada fuera:** en reposo ya no se dibuja (sólo durante la acción MOCHILA) y el fusil guardado va pegado a la espalda (se quitó el corrimiento de 0,2 m que existía por la mochila).

## 0.68 Hacienda: FPS en el centro de la casa y rayitas entre mosaicos (fotos del dueño, v297)
- **Dato del dueño:** 56 FPS afuera (228 dibujos) y 21 FPS en el Gran salón (327 dibujos); «¿es luz real?». **No hay luz real:** toda luz de los dos mapas está en la textura horneada y el motor apaga cualquier `Light3D`. Medido en el contenedor (software, sólo cuenta de dibujos): casa 121 contra patio 90; sacar los NPC del salón baja sólo 12 dibujos, así que el mapa de la casa pesa más en dibujos pero no por la luz.
- Lo que sí cambia en esa zona: ahí viven los NPC (Gran salón, Living, Comedor, Billar…): 8 despiertos a menos de 20 m contra 1 en el patio. Cada NPC son 73 nodos con 18 hitbox en huesos y 2 modificadores de esqueleto. Antes: costo de script ≈ 7 ms por cuadro con 16 NPC (contenedor, ≈ 4–6 veces más en el Z2356). Ahora los NPC se duermen a más de 15 m (antes 24). **No medido en el Z2356.**
- **Rayitas blancas entre mosaicos:** el material tenía `texture_repeat` activo, así que en el borde de cada región la textura se mezclaba con el lado opuesto. Ahora es `false` (`c90_map._material`; afecta también a C90). Sin verificar en el teléfono.
- Pendiente: manchitas negras sueltas en esquinas de pared (no identificadas) y los 18–21 FPS si persisten: medir con BVDiag.

## 0.67 Hacienda v2: manchas negras, titileo y FPS (fotos del dueño en el Z2356: 18–36 FPS)
- **Medido por el dueño en el teléfono (v295):** 35–36 FPS al aire libre, 29 en la mina, 25 en el patio de adoquín, 18–20 dentro de la casa (≈ 310 dibujos). Los FPS caen más en el centro (casa) que en los bordes.
- **Manchas negras en la roca** (reproducidas en el contenedor): eran triángulos del horneado (la roca irregular se sombreaba a sí misma con su propia copia inflada 2 mm, y la base a ras de suelo quedaba negra). `hornear.py` (Cinema3DSHR): la copia de cada trozo de roca reemplaza al original y se descartan las caras a ras de suelo o bajo tierra; los negros por región pasaron de 29 a 5 (región 14,6). Además las sombras profundas se levantan unos 10/255 (negro → azul oscuro) para que no se lean como agujeros. Release `hb-nocturno-v2` (mismo tamaño).
- **Titileo:** la cámara tenía near 0,1 / far 120 (buffer de profundidad poco preciso en el Mali, caras casi coplanares que se disputan). Ahora near 1,0 / far 64 (`c90_camera.gd`); afecta también a C90. **No verificado en el teléfono** (no hay forma de reproducir el titileo en el contenedor).
- **FPS:** las puertas vivas lejanas (> 30 m) también se duermen, junto a los NPC lejanos. La causa de los 18 FPS dentro de la casa no está identificada (los dibujos casi no cambian; sospecha: GPU / profundidad de escena); hace falta BVDiag en el Z2356.

## 0.65 Hacienda NOCTURNA horneada en cajas 3D + patio relleno (17/12/2026)
- **Patio relleno** (`tools/hacienda/layout.py`): sendas de adoquín, losa de balanza, huellas de grava de los camiones, pastos, murallitas de piedra, pilas de bloques y tablones, rocas sueltas, fogatas en tachos y faroles (con luz en el render). Validador: 0 fallas · 69 accesos · 39 ambientes.
- **Estilo `nocturno`** (Blender, Cinema3DSHR `prerender/hacienda/escena.py`): luna fuerte de costado (lados claros y oscuros), lámparas cálidas, fogatas y faroles; la baliza roja queda sólo como acento. Sin niebla.
- **Horneado** (Cinema3DSHR `hornear_hacienda.yml`, `prerender/hacienda/hornear.py`): 378 regiones de 4 m (piso 96 px/m + caras de objetos 96 px/m, WebP con pérdida q90) + red de luz `luz.webp`, hecho en la nube (190 trabajos). Release `hb-nocturno-v1`, 32,7 MB. Se importa con `tools/hacienda/importar_horneado.py` a `assets/hacienda/horneado/` (36 MB con los `.import`).
- **Juego:** `c90_map.gd` ahora es parametrizable (`data_path`, `pref`, `fixed_dir`); `hacienda_map.gd` es una subclase delgada (ya no usa las 4 franjas ortogonales, que se borraron). Menú: «HACIENDA · NOCTURNA (mapa de prueba)» + C90 como ejemplo; `--hacienda` entra directo. Paquete nuevo `hacienda_prerender` en `build.yml` y `export_presets.cfg` (preset 7).
- Verificado en el contenedor: `run_tests.sh` 18 pruebas, 0 fallas; `tests/hacienda_prueba nocturno` fallas=0 con imagen (se ven las cajas, la luz y las puertas vivas). **No medido en el Z2356** (FPS, carga y tamaño de memoria sin probar en el teléfono). Sin NPC ni puntos todavía (orden del dueño: después).
- Costuras: hay un leve corte de nitidez en algún borde de región (visible en el patio); a revisar en el teléfono.

## 0.64 Se retiran los mapas y modos de COSTADO (orden del dueño, 17/12/2026)
- Todo el juego pasa a mapas **cenitales prerenderizados** (como C90). C90 queda sólo como ejemplo/prueba; cuando la Hacienda esté lista se borra y la Hacienda entra en PARTIDA RÁPIDA y EXTRACCIÓN. Por ahora **no hay partidas**.
- **Borrado (sigue en el historial de git):** Torre Alfa, Abismo Vertical, Alfa Full (`assets/alfa_full` 57 MB, `tools/alfa_full`), `Game`, `PracticeGame`, `TowerBuilder`, `MapGraph`, la Historia/campaña del francotirador (`CampaignGame`, `Chapter1`, `Sniper*`, `Trap`, `BulletFx`…), el ascensor, `OperatorBots`, `MatchmakingScreen`, la portada con la torre, el captador de rendimiento de la torre, `data/modes.json` y 24 pruebas/escenas que dependían de eso.
- **Menú:** sólo C90 (mapa de prueba), laboratorio de animaciones, depósito, tienda, armería, ranking, cuenta, ajustes. «PARTIDAS EN LÍNEA» aparece apagado hasta que esté la Hacienda.
- **Se conservó** lo compartido: `SideCamera` (es la clase base de la cámara de C90), `Ballistics`, `Ladder`, `Radio`, `NetMesh`/`RemoteGhost`/`InterestGrid` (librería de tiempo real, sin uso hasta que haya partidas), `ResultScreen`, la economía y el perfil.
- **Pruebas:** `tools/run_tests.sh` pasa de 41 a **18** pruebas, 0 fallas y sin `SCRIPT ERROR`; el mundo de pruebas ahora es C90. **Sacadas por depender del plano z = 0 de la torre y a rehacer sobre la Hacienda:** apuntado fino, mochila, curación, destrucción de cajas, lesiones por caída, bots/saqueo, cuerpo muerto e impactos de anatomía. `tests/hacienda_prueba` (C90) pasa con 0 fallas.
- **APK nueva obligatoria:** borrar clases con `class_name` cambia la firma de cierre (`tools/closure.py --sig`: de `901f5e9f60278d9f` a `6310e8cac8b95aea`). El próximo Release exige reinstalar el APK. `.github/workflows/build.yml` ya no arma los paquetes de Alfa Full; los presets «Paquete mapa Alfa Full» y «Paquete Alfa Full prerender» de `export_presets.cfg` quedaron sin uso (pendiente sacarlos).
- Sin publicar: sólo en la rama.

## 0.63 Hacienda v3: galpón de cantera + circuito cerrado + objetivo «Carga de cantera» (PLANO; falta hornear)
- Pedido del dueño: ampliar el mapa con el galpón y que sea un **loop** para partidas online. Todo en `tools/hacienda/layout.py` (mismo generador, la casa NO cambió: se comparó contra la versión anterior, sólo difiere el extremo sur de la mina).
- **Mapa 84 × 72 m** (antes 84 × 48; `FONDO`, `Z_MINA = 48` es el borde sur de casa y roca). Galpón en una sola planta, x 44–83,7 · z 48–69: **nave oeste** (taller con camioneta), **nave este** (dos filas de contenedores, vía de rieles en U con tren de vagonetas, puente grúa decorativo), **oficina** con ventana a la nave, **depósito**, playa de carga con grava, autos y parapetos en el patio. Coberturas con `a_proposito`; pasos ≥ 2 m; medianera con 3 pasos.
- **Circuito:** patio sur (base A) → puerta norte o portón oeste → galpón → Galería oeste o **Rampa de carga** (reemplaza «Salida este», que moría en el borde) → mina → túnel de acero → casa → patio. Sin el túnel de la casa, A llega a B por el galpón (88 m); sin los accesos mina↔galpón, por la casa (81 m).
- **Objetivo** (`objetivo` en `hacienda.json`; el modo de juego todavía NO existe): carga en la nave este, a ≈ 50 m caminando de cada base (A 50,4 / B 52,1); extracción A en el portón del galpón, B en el cargadero del Anillo norte (≈ 40 m desde la carga y ≈ 15 m desde su base). Portador más lento, arma baja, la carga cae al morir; ciclo: gana el primero a 3, la carga vuelve a su lugar.
- `tools/hacienda/circuito.py` (nuevo): comprueba el anillo con bloqueos y mide distancias caminando (Dijkstra sobre la grilla del validador); `validar.py` ahora controla que carga y extracciones estén en suelo libre y alcanzables desde las dos bases. Resultado: **0 fallas · 69 accesos · 39 ambientes**.
- `vista3d`: marcadores de carga/extracción/bases y vistas del galpón. Sin hornear: el fondo visual del galpón se produce con Cinema3DSHR (Blender) después de que el dueño apruebe el plano; hasta entonces el sector nuevo no tiene imagen en el juego y **no se publica**.
- Verificado en el contenedor (`tools/run_tests.sh`: 41 pruebas, 0 fallas; firma de cierre sin cambios). No medido en el Z2356.

## 0.62 Hacienda: vista 3D de inspección sin render
- `tools/hacienda/vista3d.gd/.tscn`: arma cajas simples desde `data/maps/hacienda.json` (pisos, paredes, muebles, follaje, galerías con rocas de colisión, durmientes y rieles) y saca capturas oblicuas y cenitales (finca, casa, mina). Es una herramienta de revisión del plano, no el mapa del juego; usa luz del motor porque no es un mapa prerenderizado. Las rocas 4 × 4 m del macizo (`roca`) no se dibujan: las galerías se ven por las cajas de colisión.

## 0.61 C90: cámara que gira con el apuntado (prueba, opción del panel; por defecto FIJA)
- El mapa horneado son cajas 3D reales con la luz de Cycles en sus texturas (`hornear.py`), no fotos desde un ángulo: la cámara puede girar sin romper paredes ni sombras.
- `c90_camera.gd`: rumbo `_yaw` que sigue (suave, 2,4 /s) hacia donde apunta el operador; la posición orbita (`−f·retroceso`) y el «arriba» de la cámara es `f`; la cámara de muerte también respeta el rumbo. Al apagar la opción vuelve suave al norte.
- Sticks relativos a la pantalla: `c90_actor._stick()` rota `inp.move` e `inp.aim` por `cam_yaw` (lo pone `c90_camrot.gd`); con la cámara fija no hay cambio. Se aplica en el actor y no en el PlayerController (congelado) para no depender del orden de procesamiento.
- Efecto de diseño a evaluar: mantener el stick de apuntado a un lado hace girar al operador y a la cámara de forma continua (como un «giro»).
- Panel: «Cámara que GIRA con el apuntado (prueba…)» (`Opt.camrot`), incluida en «restaurar valores por defecto». Prueba: `R_rotada_este` / `R_fija`, y «stick arriba camina hacia donde mira la cámara». Verificado en el contenedor; sin probar con el dedo en el Z2356.

## 0.60 C90: panel de opciones usable en el celu
- El panel ahora se desplaza (ScrollContainer con la altura de la pantalla, barra a la derecha); antes crecía con las opciones y se salía de la pantalla.
- Los deslizadores se reemplazaron por botones − / + (paso fijo): tocar o desplazar ya no mueve la altura de la cámara, la inclinación, etc.
- Botón «RESTAURAR VALORES POR DEFECTO» arriba del panel (`Opt.reset()`): vuelve cámara, velocidad, cono, estilo de visión, haces, etc. a su valor de fábrica y guarda.
- Prueba: `tests/hacienda_prueba.gd` c90 (`P_panel`, restaurar). Verificado en el contenedor; no probado con el dedo en el Z2356.

## 0.59 C90: haces de luz APAGADOS por defecto, visión humana en cono, linterna sin capa negra (pedido del dueño tras probar v284)
- **Haces de luz en el aire** (`c90_haces.gd`): apagados por defecto y, si están apagados, ni siquiera se crea el nodo (costo cero). Clave guardada nueva (`haces2`) para pisar el «activo» que quedó guardado en el celu. Se pueden prender en el panel (aviso de que baja los FPS). Motivo: el dueño midió caída fuerte de FPS con la v284; se separa para confirmar si era eso.
- **Visión humana**: ya no es un círculo borroso alrededor del operador. Ahora hay un cono NÍTIDO hacia donde apunta (±15° = 30° totales) y el desenfoque + oscurecido crece hacia los costados (nítido del todo sólo dentro del cono y de un radio chico alrededor del operador). La dirección sale de proyectar el apuntado a pantalla.
- **Linterna y demás estilos con capa**: los personajes ya no proyectan «sombra de visión» (los rayos sólo chocan con paredes y hojas de puerta, máscara 1). Antes el rayo frenaba en la cápsula del rival y la franja oscura le caía encima. Prueba: `V_linterna_rival`.
- La red de luz que tiñe a los personajes según donde estén (la primera, ligera) NO se toca.
- Verificado en el contenedor. Nada medido en el Z2356.

## 0.58 C90: marcos de paredes en lo oculto + corrección de fogonazos
- **Marcos de paredes** (`Opt.marcos`, panel «Ver marcos de paredes en lo oculto», activo por defecto): en los estilos con capa oscura se dibuja el borde superior de cada pared (azul tenue, sin profundidad) sobre lo oculto, para saber qué habitaciones hay sin mostrar a nadie. No aplica a «sombra fría» (el mapa ya se ve) ni a «visión humana».
- **Fogonazos fuera de la boca del arma** (captura del dueño en el Z2356): causa probable = interpolación de física (`physics_interpolation=true`) sobre los emisores reutilizados de `Fx` (fogonazos, polvo, chispas, marcas) que se colocan a mano: al reusarse el mismo emisor lejos de donde estuvo, se dibuja «viajando» desde el punto anterior. `c90_game._fx_sin_interpolacion()` les apaga la interpolación (sin tocar `fx.gd`, congelado) y las manchas de `c90_blood.gd` también. NO se pudo reproducir en el contenedor (60 Hz estable): arreglo por diagnóstico, a confirmar en el celu; si persiste, mandar captura/video.

## 0.57 C90: estilos de visión elegibles (`c90_niebla.gd`) + memoria de lo explorado
- Panel → «Visión limitada» + selector de estilo (`Opt.vmodo`, por defecto «rivales» = lo de siempre): negro duro · penumbra suave · sombra fría · linterna · 360° solo línea de visión · **adrenalina** (línea central nítida, degradé lateral hasta oscuro total, se apaga a lo lejos) · **visión humana** (centro nítido, borde desenfocado y oscurecido).
- Las variantes con capa usan un abanico de 180 rayos (paredes, hojas de puerta, personajes) y una malla plana oscura; el cono de cada estilo también manda sobre qué rivales se ocultan.
- «Recordar lo explorado» (`Opt.memoria`): un SubViewport cenital (16 px/m) acumula el abanico visible sin borrar y la capa se aclara donde ya se pasó.
- «Visión humana» NO es oclusión: es desenfoque con mipmaps de la pantalla (shader de canvas, capa 0 bajo el HUD). Es la más pesada para el Mali-G57: SIN medir.
- Verificado en el contenedor (capturas `V_*` de `tests/hacienda_prueba.gd` c90). Nada medido en el Z2356.

## 0.56 C90: haces de luz en el aire con sombra (prueba pedida por el dueño)
- Nuevo `systems/map/c90_haces.gd` (sin class_name, paquete de código): abanicos planos con degradé, sin luces/sombras/niebla del motor (suma de luz, sin iluminación). Los vértices salen de rayos de colisión (paredes, hojas de puerta, personajes), así el haz se corta donde algo se interpone y queda la silueta («sombra en el aire»), y sale por las puertas que se abren.
- Datos en `haces[]` de `data/maps/c90.json` (generado por `tools/c90/layout.py`): 7 radiales rojos (uno por baliza) + 4 paralelos azules (luna por ventanas). Rayos: 96 por radial + 5 por personaje cercano, 20 Hz, sólo los haces a menos de radio+14 m del operador.
- v2 (misma ronda): radiales radio 7 m, a 0,36 (con 0,22 el haz por la puerta casi no se veía; con 0,5 saturaba el cuarto). Prueba con puerta abierta: `H_A_estudio`, `H_B_exterior` (con/sin).
- Opción «Haces de luz en el aire» en el panel (`Opt.haces`, activa por defecto, sólo con emergencia roja). Prueba: `tests/hacienda_prueba.gd` c90 → `9_haces` / `9b_sin_haces`.
- Ojo: el render horneado ya trae la luz roja en el piso, así que el haz se suma encima (posible luz doble). Costo en el Z2356: SIN medir. Si gusta, el próximo mapa se hornea ya preparado (sin luz en el aire horneada).

## 0.55 C90 roja v3 (con contraste) + impactos y sangre en paredes + cámara de muerte inclinada
- **Look** (Release `c90r-v2`): focos rojos tipo baliza por ambiente (charco de luz con zonas oscuras entre focos) + relleno frío suave para que ningún ambiente quede ilegible; baño y estudio con la baliza apagada. Reemplaza al `c90r-v1` (rojo parejo, sin oscuros) en `assets/c90/horneado_roja/`.
- **Impactos en paredes** (`c90_shots.gd`): con mapa horneado y cámara inclinada (< 88°) la marca y el polvo van en el punto REAL del impacto sobre la cara de la pared; antes se forzaban al pie (y = 0,02). Con cámara cenital 90° queda como antes.
- **Sangre en paredes** (`c90_blood.gd`): `wall_spray` busca la pared detrás de la herida y deja manchas verticales pegadas a su cara (anillo de 60); sólo con cámara inclinada.
- **Cámara de muerte** (`c90_camera.gd`): con mapa horneado baja a 5,4 m y se inclina a 55° durante la cámara lenta, y vuelve suave; sin horneado sigue recta. La anatomía (huesos, amputaciones, sangre) es la del `Actor` y ya estaba conectada.
- Prueba: `tests/hacienda_prueba.gd` (modo `c90`) suma «8_impactos_pared». Verificado en el contenedor (41 pruebas, 0 fallas, firma de cierre sin cambios); NO medido en el Z2356.

## 0.54 C90 en EMERGENCIA ROJA (pedido del dueño: «emergencia roja me gusta, hacelo en C90 así lo probamos ahí»)
- **Render** (Cinema3DSHR `prerender/c90`, `ESTILO=roja`, Release `c90r-v1`): baliza roja en el techo de cada ambiente (se ve desde arriba) + relleno rojo tenue + luna fría por el patio + dos velas; lámparas apagadas. **Ningún ambiente queda negro.** Horneado igual que antes (piso 192 px/m, objetos 160 px/m) y **sin hojas de puerta pintadas**. `assets/c90/horneado_roja/` (39 MB) + `luz.webp` (red de luz, 224 × 160 px).
- **Red de luz** en C90: los personajes y las hojas de puerta toman la luz del render según dónde están (`hacienda_luz.gd`; el tono se tiñe 60 % y la claridad sigue a la luz: en el patio oscuro se ven más oscuros, bajo una baliza más claros). Sin luces, sombras ni niebla del motor. Jugador y equipo nunca bajan del 35 %; el rival, del 10 %.
- **Puertas vivas en C90** (`data/maps/c90.json` → `puertas[]`, 11 puertas; 3 exteriores cerradas, 3 entornadas): `hacienda_door.gd` (inercia, empuje del cuerpo, patada con rebote, se traba al cerrar, sombra que lee la red de luz).
- **Opción** «Ambiente: EMERGENCIA ROJA» en el panel (`Opt.ambiente`, 1 por defecto; 0 = C90 de día de siempre, con hojas pintadas; se aplica al reiniciar el mapa). Fuera del mapa, negro.
- `c90_map.gd`: `dir_h`, `luz_ok`, `doors`; `c90_game.gd` usa `hacienda_luz` como estilo de personajes cuando hay red de luz. `tools/c90/importar_horneado.py <carpeta> <tag> horneado_roja`.
- `tests/hacienda_prueba.tscn -- <carpeta> c90`: 4 operadores en fila contra la puerta principal de C90 (4/4 pasan), patada con rebote, cierre, y fotos bajo la luz y en lo oscuro. 41 pruebas, 0 fallas; firma de la APK sin cambios (`901f5e9f60278d9f`). **Verificado sólo en el contenedor; no probado en el teléfono.**

## 0.53 Hacienda v2: plano abierto, casa abandonada de noche (4 estilos), red de luz, puertas vivas y prueba con operadores
- **Plano** (`tools/hacienda/layout.py`): 20 px = 1 m → 84 × 48 m; habitaciones angostas unidas con su vecina, sin tiras; sin escalera en el gran salón (eran las «4 tablas paradas»); sin árboles adentro; entradas liberadas (entrada principal doble de 2 m). Validador con lado mínimo 2,2 m y sin vegetación adentro: **0 fallas** (35 ambientes, 57 accesos).
- **Casa abandonada:** muebles ralos, objetos caídos, escombros, manchas, autos quemados, tachos con fuego, ventanas tapiadas; luces con tipo (lámpara, emergencia, vela, fuego, farol) y estado de cada puerta en `puertas[]`.
- **Estilos en Blender** (Cinema3DSHR `prerender/hacienda/escena.py`, `ESTILO`): luna, roja, fuego, amanecer; niebla en una caja de 10 m sobre el mapa.
- **Red de luz** (`systems/map/hacienda_luz.gd`): la lámina de luz del render a 1 m (8 px/m) tiñe por vértice a operadores y hojas de puerta según dónde están. Sin luces, sombras ni niebla del motor.
- **Puertas vivas con inercia** (`systems/interaction/hacienda_door.gd`, hereda de `c90_door.gd`): el cuerpo las empuja según velocidad y palanca, la mano las abre ~90°, la patada rebota contra el tope de 105°, al cerrar se traban; mancha de sombra que gira con la hoja y lee la red de luz.
- **Mapa en Godot** (`systems/map/hacienda_map.gd`) con la misma interfaz que `c90_map`; `c90_game.gd` acepta `map_script`, `map_estilo`, `style_script` y `style_always` (C90 sigue igual por defecto).
- Render `hacienda-estilos-v2` importado (`assets/hacienda/<estilo>/`, 170–424 KB por estilo). Mínimo de luz: 35 % para el jugador y su equipo, 6 % para el rival.
- **Prueba con 4 operadores** `tests/hacienda_prueba.tscn` (empujar, entrar en fila, patear, cerrar, luz/oscuridad). Importador `tools/hacienda/importar_estilos.py`.
- 41 pruebas, 0 fallas; firma de la APK sin cambios (`901f5e9f60278d9f`). **Verificado sólo en el contenedor; no probado en el teléfono.**

## 0.52 Mapa «HACIENDA LA ROCA»: instalación grande + mina en la roca (primera versión para revisar)
- `tools/hacienda/layout.py` → `data/maps/hacienda.json`, medido sobre el plano del dueño (25 px = 1 m): 41 ambientes con puertas de 1 m o más para entrar de a 4, patios, autos, y 12 galerías de mina con rieles, entibado, faroles y vagonetas dentro de un macizo de roca.
- Imagen en Cinema3DSHR (`prerender/hacienda/`, flujo `fotos_hacienda.yml`): fotos con la cámara inclinada por cuadrantes de 12 × 10 m. Detalle: `docs/MAPA_HACIENDA.md`.
- **Reglas del dueño para combate por equipos** (regla permanente en `CLAUDE.md`): acomodador de muebles (nada tapa puertas, sin rincones encerrados), puertas ≥ 1 m, galerías de 3,2 m, bases A/B de 6, y validador `tools/hacienda/validar.py` (cupo 6/4/2 por tamaño de ambiente). La primera versión tenía 97 fallas; ahora 0.
- El juego todavía no carga este mapa (no se tocó código ni la firma de la APK).

## 0.51 Auditoría de poses: brazos fuera del torso y el fusil sólo en las manos cuando la animación lo permite
- **Auditor** (`tests/anim_audit.tscn` + `tests/anim_audit_probe.gd`, capturas con `tests/anim_audit_shot.tscn`): mide en cada cuadro de los 129 clips y 22 procedimientos cuánto entran el brazo en el torso y el arma en el cuerpo (torso medido sobre la malla con chaleco). Informe y método: `docs/AUDITORIA_POSES.md`.
- **Causa del brazo dentro del torso:** el esqueleto del operador está girado 90° (eje lateral Z) y el polo del codo del IK congelado apuntaba un codo atrás. `c90_arm_ik.chest_pole` lo calcula en el marco del pecho. Con el fusil al hombro, el tronco se endereza si se encorva más de 11°.
- **`c90_arm_clear.gd`** (nuevo, después del IK): si un brazo entra en el torso, gira el hombro hacia afuera; si la mano sostiene el arma, gira el codo alrededor de la línea hombro–mano y la mano no se mueve.
- **Modo de arma por clip** (`c90_anim_set.ARMA`, columna «Arma» en `docs/ANIMACIONES_OPERADOR.md`): apunta / al_hombro / en_mano / espalda / suelta. Se apunta sólo si el clip lo permite. Si las manos hacen otra cosa, **primero el fusil va a la espalda y después empieza la acción** (el clip espera en su primer cuadro, 0,6 s). Granada, RCP, mochila, arrastre, revisar, trepar y golpes sin arma: fusil a la espalda.
- Camino a la espalda rehecho: gira alrededor de la empuñadura, la culata sale primero hacia adelante y la empuñadura pasa por fuera del hombro derecho; camino propio para tendido.
- **Culatazo** procedural corregido: antes el fusil quedaba a un metro de las manos; ahora las dos manos lo sostienen y la culata barre delante del hombro.
- **Arrastre** con las dos manos en la manija del chaleco, con el fusil en la espalda. Pasar a tendido y volver: «al_hombro», el IK sostiene el fusil adelante.
- Resultado medido de a uno: antes 95 de 130 casos con más de 2 cm; ahora 28 de 129, 12 con más de 5 cm. Las 36 muertes, la locomoción y las acciones con el fusil a la espalda quedan en 2 cm o menos. Pendientes en `docs/AUDITORIA_POSES.md` §3: patada a la puerta, inicio del culatazo, golpe con pistola, paso lateral agachado y recargas.
- 41 pruebas, 0 fallas; firma de la APK sin cambios (`901f5e9f60278d9f`). **Verificado sólo en el contenedor; no probado en el teléfono.**

## 0.50 Operador táctico: animaciones conectadas al juego (C90), CQB, recargas, puertas, mochila, arrastre
- **Registro único** `systems/actor/c90_anim_set.gd`: cada papel (58) dice qué clip usa, a qué velocidad, qué hace, para qué sirve y DÓNDE está conectado; más 36 muertes con su dirección de caída medida y la recarga por clase de arma.
  `docs/ANIMACIONES_OPERADOR.md` se genera de ahí (`godot --headless --path . --script tools/anim_analisis/doc_animaciones.gd`).
- **Reglas CQB** (manuales FM 3-06.11 / ATP 3-06.11, MCRP 12-10B.1, TC 3-22.9, TCCC) y cómo las cumple el operador: `docs/CQB_REGLAS.md`.
- **Locomoción:** joystick poco = paso táctico lento (un pie por vez, lateral «paso grande, paso chico», atrás); medio = caminar; a fondo = trotar; agachado; **tendido** (TENDERSE, tecla Z) con transiciones y arrastre; pistola con su caminar/correr.
- **Cambio de hombro** (`systems/actor/c90_arm_ik.gd`, hereda de ArmIK sin tocarlo): inclinarse a la izquierda pasa el fusil al hombro izquierdo (manos cruzadas por encima y por debajo del arma, torso en espejo, cabeza en la mira); botón HOMBRO (tecla X) y opción «automático» en el panel.
- **Procedurales con IK** (`systems/actor/c90_moves.gd`): recarga rápida/táctica de fusil (cargador que cae o se guarda, retén del cerrojo), pistola (corredera), escopeta (cartucho por cartucho + bombeo), cerrojo; bombeo/cerrojo después de cada tiro; guardar el fusil por encima del hombro a la espalda y la pistola en la funda del muslo; fusil colgado al pecho cuando las manos trabajan.
- **Puertas vivas** (`systems/interaction/c90_door.gd`): abrir con la mano de apoyo sin bajar el arma, patear (clip recortado tras el giro), escopetazo a la cerradura y voladura con C4 (aturde/daña a quien está detrás). En el mapa C90 las hojas están pintadas en el render: hace falta un render nuevo sin hojas para ponerlas ahí.
- **Acciones:** mochila (se la saca por el hombro, la abre, revisa y se la cuelga; botón MOCHILA, tecla B), saltar ventana, revisar/loot, RCP, arrastrar a un compañero caído (botones ARRASTRAR/SOLTAR y REANIMAR de contexto), culatazo, golpe con pistola, machete y espada (arma blanca elegible en el panel).
- **Impactos:** sacudón procedural que desvía el arma y vuelve; reacciones grandes por lado, vientre, cabeza y tendido; **la muerte cae hacia donde empuja el disparo** según postura, cabeza, carrera, ráfaga o explosión.
- Constructor de animaciones: recorte `t0`/`t1` y **cadera fija** `pin` para acciones (el salto de ventana y el culatazo sacaban el modelo de la cápsula hasta 1,2 m). 229 clips, `player_anims.res` 9,4 MB.
- Laboratorio: grupo **EN EL JUEGO · CONECTADAS** (sale del registro) y **PROCEDURALES** (recargas, hombro, puertas, mochila, tendido, ventana, arrastre, muertes por dirección). Capturas: `tests/anim_lab_shot.tscn`.
- Agarres medidos en el contenedor (metros que le faltan a la mano para llegar): hombro izquierdo 0,05–0,08 (derecha) · recargas 0 · tendido 0,008 · puerta 0,11 · mochila ≤ 0,04 · arrastre ≤ 0,03.
- Prueba `c90` amplía: TENDERSE/PARARSE, HOMBRO y MOCHILA. 41 pruebas, 0 fallas; firma de la APK sin cambios (`901f5e9f60278d9f`). **Verificado sólo en el contenedor; no probado en el teléfono.**

## 0.49 Clasificación de animaciones medida sobre el esqueleto, espejo y 44 clips nuevos en el laboratorio
- **Corrección del dueño:** «Agachado con rifle (1)/(2)» eran en realidad el **paso táctico lento** (un paso a la vez, apuntando); el laboratorio los pasa a «De pie · paso táctico lento». Agachado = torso baja; «Arrodillado fijo» = postura quieta.
- **Espejo en el constructor de animaciones:** `"mirror_of": "<id>"` en `tools/anim_builder/anims.json` (intercambia Left/Right y refleja la rotación global respecto del reposo). Primer uso: `lab_rifle_crouch_2_izq`.
- **Analizador sobre el esqueleto** (`tools/anim_analisis/`): mide 821 clips de mixamo-respaldo (cadera, pies, apoyos, torso, manos, pose final); datos en `datos/analisis_clips.json` y tablas en `datos/clasificacion_auto.md`.
- **+44 clips en `player_anims.res` (167 en total, ~5,9 MB):** pasos de a uno, heridos, gateo/tendido y 22 muertes/derribos agrupadas por pose final (boca arriba/abajo/costado/sentado/tendido con cabeza levantada).
- Documento de traspaso para un modelo más potente: `docs/ANIMACIONES_CLASIFICACION.md` (integración en el actor y muertes por zona de impacto **pendientes**).
- Ronda 3b: +29 clips de arma y posturas (`lab_t_*`: sacar/guardar, bajar/subir, cubierta, arrodillarse/tenderse, paso lateral con rifle) y sección 6 de `docs/ANIMACIONES_CLASIFICACION.md` (modelo de movimiento táctico, reglas de verificación, investigación CQB pendiente).
- Ronda 3c: +7 clips de recarga y manejo de armas en el laboratorio (fusil de pie/agachado/caminando/corriendo/tendido, sacar pistola) y sección 7 de `docs/ANIMACIONES_CLASIFICACION.md`: no hay recarga propia de pistola (sólo en un GLB de otro esqueleto), subfusil, escopeta ni francotirador.
- Verificado en el contenedor: construcción de animaciones, carga del laboratorio y capturas de clips nuevos. No probado en el teléfono.

## 0.48 C90 horneado en cajas, cámara inclinable
- Nuevo render por **horneado** (Cinema3DSHR `hornear_c90.yml` + `prerender/c90/hornear.py`): el piso (192 px/m) y las caras VISIBLES de cada objeto (≈160 px/m; sin bases ni caras pegadas) con toda la luz de Cycles, por región de 4 m.
  35 regiones en paralelo (3–25 min cada una, ~37 min en total). Peso en WebP sin pérdida: piso 14,3 MB + objetos 25,6 MB + mallas JSON 3,9 MB ≈ 44 MB. 18 543 caras visibles (8 223 descartadas por ocultas o bases).
- Godot (`c90_map.gd`): si existe `assets/c90/horneado/manifiesto.json` arma cada región como dos mallas (piso y objetos) con textura sin luces, cargadas en círculo; los personajes quedan tapados por las paredes de verdad.
- **Cámara inclinable** (`c90_camera.gd`, panel ☰ «Inclinación de la cámara», 55°–90°, 75° por defecto): sólo con el mapa horneado; sin él sigue recta hacia abajo.
- Se conserva por ahora el prerender anterior (`assets/c90/bake`) como respaldo (el paquete lleva ambos). Importar un horneado nuevo: `python3 tools/c90/importar_horneado.py <carpeta> <tag>` y `godot --headless --import`.

## 0.47 Laboratorio de animaciones
- Menú → **LABORATORIO DE ANIMACIONES** (`systems/core/anim_lab.gd`): el operador queda en el lugar con fusil o pistola y los brazos apuntando; lista de TODAS las formas de caminar (táctico, sigilo, agachado, correr, herido, pistola)
  y de morir (6 del juego + 18 nuevas), velocidad regulable, inclinación del tronco, cámara libre (arrastrar, vistas arriba/costado/frente/espalda/3/4, zoom, girar). 36 clips nuevos `lab_*` en `player_anims.res` (122 clips).
- Sirve para que el dueño elija cuáles usar; la próxima etapa son muertes que dependan de la zona y de los últimos impactos.

## 0.46 C90 ronda 2 (marcha táctica, de costado, asomarse, visión, cámara de muerte cenital)
- **Tres marchas según el joystick (ronda 3):** despacito = SIGILO (0,25–0,85 m/s, silueta baja, apuntando, clips `sneak_*`: ninja forward + cover-sneak con rifle de lado; de espaldas usa el paso corto normal); medio = paso táctico (hasta 1,7 m/s); a fondo = CORRE (2,2–3,6 m/s, clips `run_*` en 8 direcciones). Agacharse sigue siendo aparte (cwalk_*).
- **Marcha táctica:** velocidad máxima 1,7 m/s (opción 0,8–4), de costado y de espaldas más lenta; animaciones nuevas de caminar de costado y en diagonal, de pie y agachado
  (`walk_l/r/fl/fr/bl/br`, `cwalk_*`, del pack Pro Rifle de mixamo-respaldo; `tools/anim_builder/anims.json` → `assets/anims/player_anims.res`, 77 clips). El cuerpo mira siempre hacia donde apunta (joystick derecho) y el movimiento no cambia la mira.
- **Inclinar el tronco** (botones ◀ INCLINAR / RECTO / INCLINAR ▶ o teclas Q / E): se mantiene apretado y el TRONCO se inclina de a poco (hasta 30°, `ik.spine_roll`); al soltar queda donde está. Los pies y el cuerpo no se mueven; el disparo sale desde el arma inclinada.
- **Visión limitada:** cono (130° por defecto) centrado en la mira, con línea de visión: los NPC fuera del cono o tras una pared/puerta se ocultan.
- **Cámara de muerte cenital:** sólo hace ZOOM sobre la víctima, siempre recta hacia abajo (sin inclinar ni girar), en cámara lenta.
- **Impactos:** en paredes la marca va sobre el borde superior (a ras del dibujo del render), no a 1 m de altura; la sangre son manchas planas en el piso (`c90_blood.gd`), nunca en paredes.
- **Colisiones:** las hojas de las puertas ahora frenan; cápsula del operador más ancha (0,36 m) y el fusil no atraviesa paredes (el cuerpo se echa hacia atrás).
- **Personajes con la luz del render** (`c90_style.gd`, opción del panel, activada): conserva el color y lo tiñe con la luz del sol del render; sin luces del motor.
- Ningún script congelado cambió (firma `901f5e9f60278d9f`). Las animaciones nuevas viajan en el paquete de personajes.

## 0.45 Mapa C90 (casa CQB, cámara cenital 90°)
- Nuevo mapa de prueba con cámara recta hacia abajo: `systems/map/c90_map.gd` (colisiones + mosaicos en círculo), `systems/actor/c90_actor.gd` (operador cenital con láser),
  `systems/map/c90_shots.gd` (disparos 3D), `systems/camera/c90_camera.gd` (cenital + cámara de muerte), `systems/core/c90_game.gd` (partida, NPC estáticos, panel de cámara).
- Descripción única `data/maps/c90.json` (`tools/c90/layout.py`) para Godot y Blender; render en `Cinema3DSHR/prerender/c90`. Detalle: `docs/MAPA_C90.md`.
- Mosaicos prerenderizados incluidos (release `c90-v1`, 35 × 768 px, paquete `c90_prerender`). Paredes 2,6 m, techo simulado. Se publica junto con el retiro del Alfa Full 3D (0.44).
- Prueba `c90` en `tests/run_tests.gd` (41 pruebas). Ningún script congelado cambió (firma de cierre `901f5e9f60278d9f`): no pide APK nueva.

## 0.44 Alfa Full 3D retirado del juego
- Pedido del dueño: «borralo completo». El botón **ALFA FULL** abre ahora el mapa PRERENDERIZADO (`alfa_full_bake`); `map_id = "alfa_full"` se redirige a él y
  ya no existe el camino 3D con luces y sombras del motor (el prerenderizado nunca cae a 3D, aunque falten mosaicos). Se quitó el botón extra.
- El paquete `mapa_alfa_full` ya no lleva mapas de normales ni ARM (sólo los usaba el shader PBR 3D): baja considerablemente.
- Se CONSERVA fuera del juego (no se puede jugar) el generador `AlfaFullBuilder` con `AlfaFullDetail` y `alfa_surface.gdshader`: es la fuente que
  `tools/alfa_full/exportar_glb.gd` manda a Blender para volver a renderizar los mosaicos. Borrarlo impediría re-renderizar el mapa.

## 0.43 Prerender: opción «sin sombreado ni luces del motor» (activada por defecto)
- Configuración → Imagen → **Mapa prerenderizado: sin sombreado ni luces del motor** (`systems/map/bake_options.gd`, se guarda en
  `user://prerender.cfg`). Activada: personajes y objetos sin el sombreado de 4 tonos (`tech_shade` = 0, eran las «sombras» extra), sin sombra
  circular, ninguna luz real activa (las del juego quedan con máscara de corte 0), sin destello global de disparos. Desactivada: vuelve todo.
  Se restaura el sombreado al salir del mapa. Todo vive en archivos que viajan por el paquete de código (no cambia la APK).
- Saltos grandes de cámara (ascensor, reaparición) esperan a los mosaicos para no mostrar el fondo vacío.

## 0.42 Alfa Full prerenderizado liviano (carga por cuadrantes, sin luces)
- Los mosaicos se cargan SÓLO alrededor de la cámara (hilo de carga, ±15 m × ±9 m; se liberan a ±23 m × ±14 m): ~20 de 72 en memoria en vez de
  los 72 de golpe. Sin luces direccionales, sombras, niebla ni brillo: sólo luz ambiente. Filtro trilineal sin anisotrópico (una lectura de
  textura por píxel). Lo vivo (cajas, puertas, ascensor, plataformas) usa un material común en vez del shader PBR (`_cheapen_live_materials`).
- **Corregido:** los mosaicos `alfa_1_4` y `alfa_9_3` habían quedado con importación inválida (`valid=false`) y no entraron al paquete (huecos en el
  mapa en el APK 234). Reimportados; ahora los 72 tienen ruta ASTC.
- `tests/perf_mapa.gd`: milisegundos por cuadro y recursos de dibujo por mapa (sólo comparativo, llvmpipe). En el contenedor, mismo punto:
  487 → 252 ms/cuadro por la carga por cuadrantes (el resto es decodificación BPTC en software, que en el teléfono es ASTC por hardware).
  **No medido en el Z2356.** Para medir allá: CONFIGURACIÓN → mostrar FPS.

## 0.41 Alfa Full PRERENDERIZADO y cliente liviano (código por paquete)
- **Alfa Full prerenderizado** (técnica «opción A» de Operación Nexus): Blender/Cycles dibuja todo lo estático (72 mosaicos de 6 m,
  144 px/m, cámara ortográfica con cabeceo 10°, 512 muestras, OIDN) en Cinema3DSHR (60 máquinas en paralelo) y Godot sólo dibuja lo
  vivo. `AlfaFullBuilder.baked` arma TODAS las colisiones igual que la Torre pero ninguna malla estática; `alfa_full_bake.gd` pega los
  mosaicos en z = 0. Prueba nueva `alfa_full_horneado` (colisiones idénticas, ninguna malla estática). Menú: **NUEVO · ALFA FULL
  PRERENDERIZADO**. Mosaicos en WebP SIN pérdida (idéntico al PNG, verificado), importados ASTC alta calidad con mipmaps.
- En el contenedor: 174 llamadas de dibujo y 2.160 triángulos contra 963 y 63.856 de la versión 3D. **No medido en el teléfono.**
- Exportador `tools/alfa_full/exportar_glb.gd` (mapa completo → GLB + `escena.json`); escenas de Blender en Cinema3DSHR
  `prerender/alfa_full/` y flujo `prerender_alfa_full.yml`.
- **Cliente liviano:** paquete `codigo` (systems/ scenes/ data/, ≈ 1 MB) que el lanzador baja y monta ÚLTIMO pisando los scripts de la
  APK; modo seguro (código roto → se descarta y no se vuelve a bajar); `min_apk` automático por la firma de `tools/closure.py`.
  Detalle en `docs/CLIENTE_LIVIANO.md`. Prueba: `tools/test_cliente_liviano.sh` (también en CI).
- Paquetes nuevos: `alfa_full_prerender` (mosaicos) y `codigo`; `mapa_alfa_full` ya no incluye los mosaicos.

## 0.40 Mapa «Alfa Full»: la Torre Alfa con imagen realista (mismas medidas y colisiones)
- Mapa nuevo **Alfa Full** (`AlfaFull`, `AlfaFullBuilder`, `AlfaFullDetail`, `alfa_surface.gdshader`): la Torre Alfa con
  texturas PBR CC0 (Poly Haven), focos con sombra, sol sólo en el exterior, cielo, niebla y brillo, y una capa de detalle
  sólo visual (columnas, vigas abulonadas, caños con bridas, bandejas, zócalos, extintores, tableros, carteles, barandas,
  escalera con largueros, hierros del cráter, equipos en la azotea). Detalle en `docs/MAPA_ALFA_FULL.md`.
- Mismo mapa garantizado por la prueba nueva **`alfa_full`**: compara cada colisión de los dos mapas (falla si se corre una
  pared 0,5 m). 39 de 39 pruebas.
- Menú: botón **ALFA FULL** (sin red). Resumen: nombre del mapa. Paquete de contenido nuevo `mapa_alfa_full` (≈ 44 MB).
- Cambios mínimos en código existente: `BoxBatcher.plain` (Alfa Full no pasa por el estilo en línea; mallas con tangentes y
  sombra), `Game` elige el armador según `map_id`. La Torre Alfa y el Abismo no cambian.
- No medido en el Z2356.

## 0.39.1 Arreglo: pantalla negra tras la descarga
- `CampaignScreen` tenía una variable `n` repetida (error de compilación): `main.gd` no cargaba y, al terminar la descarga de paquetes, el juego se quedaba en negro. Corregido (`chapter`). Ninguna prueba abría esa pantalla, así que nada lo detectó.
- Prueba nueva `scripts` (`t_scripts`): carga todos los `.gd` de `systems/`, `scenes/` y `boot/`; un error de compilación hace fallar la suite (`run_tests.sh` ya trata `SCRIPT ERROR` como fallo).

## 0.39 HISTORIA · Francotirador realista a 300 m: balística, penetración con bala deformada, onda de choque, mira nueva y patio de carga
- **Balística real** (`Sniper`): la bala es un proyectil (850 m/s, arrastre, gravedad, cero a 100 m, viento cruzado con ráfagas) que vuela en vivo a **300 m** (`Chapter1.SNIPER_POS`): cae ~0,5 m y el viento la corre; hay que compensar (marcas en milésimas o torreta AJUSTAR) y adelantar al que camina.
- **Penetración real**: si la bala sale de un cuerpo (`Injuries.process` → `exit`, `Actor.last_hit_info.bullet_exit`) sigue desde el orificio de salida, más lenta y **deformada y desviada si tocó hueso**, y le pega al de atrás; atraviesa madera (troncos, palés, cajas), rebota en ángulo rasante en hormigón/metal. Guardias con **carriles de profundidad** (`lane` → `Actor.plane_shift`): parejas uno detrás del otro y patrullas que se cruzan. Los tiros de frente recorren la anatomía en 3D y la toma por dentro usa la bala deformada (`BulletTime`).
- **Toma de la bala** (`BulletFx`): onda de choque con el ángulo de Mach real (distorsión del fondo), anillos de aire y estela caliente; reemplaza la línea de trayectoria. Se activa ~0,11 s antes del impacto en un cuerpo; al errar, nada de cámara lenta.
- **Mira nueva** (`CampaignHud`, `SniperCamera`): aumento continuo ×3…×20 con **regla graduada** (deslizar hacia arriba acerca), retícula en milésimas en el primer plano focal, telémetro, viento, torreta de elevación y corrección en mil; botones redondos con íconos dibujados; cartuchos; lente con viñeta. En NORMAL, conteniendo la respiración se marca el impacto.
- **Exterior** (`CampaignExterior`): árboles y arbustos **papercraft** (láminas cruzadas dibujadas hoja por hoja, `tools/art/papercraft_trees.py`) que se mecen; patio de carga en colores sólidos con aristas (contenedores apilados, palés, tambores, cajas, bolsas de arena, barreras, carretes, generador, garita, autoelevador, postes); sin auto: **tambores vacíos** como distracción; calle, ciudad de fondo y el edificio de Sombra. Apertura que arranca detrás de Sombra en su azotea.
- El contorno de personajes y objetos se achica con el zoom (`tech_outline*.gdshader`; igual que antes con el campo normal): de lejos ya no se ven como manchas.
- Pruebas: `campana` reescrita (caída a 300 m, torreta, viento, disparo errado sin cámara lenta, toma en vuelo, dos de un tiro con bala deformada y más lenta, trampa).

## 0.38 HISTORIA · Capítulo 1 jugable: francotirador, Lobo por radio, bala en cámara lenta y apertura de película
- **Modo campaña** (`systems/campaign/`, `docs/CAMPANA_CAP1.md`): la vista es siempre la **mira** del francotirador desde el edificio de enfrente (`SniperCamera`); guías a **Lobo** con MARCAR / AVANZAR / ALTO / SIGILO (`OperatorBrain`: sube y baja escaleras solo, se defiende si lo ven). Exterior con árboles y arbustos que tapan la vista, auto con alarma, edificio de 4 pisos con puerta de entrada, caja fuerte y helicóptero en la azotea. 17 guardias con **rutinas** (parejas que charlan y se separan, patrullas que se cruzan, centinelas que giran) y **cuerpos descubiertos**.
- **Bala espectacular** (`Sniper`): en cada impacto, la bala aparece en vuelo girando, se frena al llegar y sigue por dentro del cuerpo con rayos X (también si no mata). Al errar, nada de cámara lenta. **Dos de un tiro** con parejas alineadas. **Trampas** con cadena (reflector, carga colgada, lámpara), barriles.
- **Radio** con 42 frases en español latino neutro (ElevenLabs, voces Miguel / George / El Faraón) y subtítulos; apertura con franjas de cine, placa de título y planos de cámara; final con el helicóptero despegando. Efectos nuevos: alarma, rotor, cadena, golpe pesado, caja fuerte, clic de radio, apertura y victoria.
- Cambios mínimos en sistemas existentes: `TowerBuilder` (puerta de entrada a la izquierda, mapa sin ascensor), `BotBrain` (rutinas, `alert_at`, coberturas de vista en la capa 128), `BulletTime.sniper_mode`.
- Pruebas: 37 de 37 (`campana` nueva). Capturas: `tests/campana_shots.tscn`.

## 0.37 Ciclo de juego: nivel, destreza, contratos, partida rápida, tienda nueva y resumen con JUGAR OTRA
- **Auditoría del recorrido del jugador** (`docs/ECONOMIA_Y_PROGRESION.md` §1). Arreglos: el menú tenía la mitad de los botones **fuera de la pantalla** a 720 px; un jugador nuevo salía **sin munición de repuesto** (contenedores vacíos): ahora arranca cargado y se avisa si salís vacío (cargar automático / salir así / ir al depósito); el **arma repetida encontrada desaparecía** (ahora se cobra al 25 %); una pistola de repuesto con el depósito lleno **se cobraba dos veces** (prueba que falla con el código viejo).
- **Nivel de jugador por XP** con premio en créditos, **destreza** de las últimas 10 partidas y **rivales que siguen tu nivel ± tu destreza** (`Progression.bot_level`; reemplaza la fórmula por cantidad de partidas). Equipo de nivel 2/3/4 se compra desde el nivel 3/6/10.
- **Contratos diarios** (3, iguales para todos el mismo día; se cobran solos): extraer, abatir, botín mínimo, mapa, partidas rápidas. A la vista en el menú y en el resumen.
- **PARTIDA RÁPIDA** (`Game.mode = "rapida"`): 5 min contra la misma IA, equipo prestado, sin riesgo; los rivales te buscan cada 25 s; premio 20 + 60 por baja + 150 por ganar. No toca el depósito ni cobra lo encontrado.
- **Pantalla de resultado** (`ResultScreen`): créditos por rubro (botín, armas al depósito, armas usadas, contratos, nivel), XP y nivel, contratos, nivel de los rivales de la próxima y **JUGAR OTRA**.
- **TIENDA** (antes Mercado, `Market`): tarjetas con ícono y precio en pestañas OFERTAS (3 descuentos del día + paquetes −10 %), MEDICINA, GRANADAS, EQUIPO (con **reparación** de casco/chaleco), DEPÓSITO, **VENDER** y **PREMIUM** (sólo aspecto y campaña; precios de referencia, «próximamente»: falta la facturación de Google Play). Botón destacado en el menú.
- **Kit de reposición** gratis cada 20 h si te quedás sin créditos ni munición (nadie queda sin poder jugar).
- **HISTORIA** (`CampaignScreen`): 8 capítulos, 1–3 gratis y el resto con un único Desbloqueo de campaña (recomendación en el documento); todos «próximamente».
- **Botín rebalanceado** (`data/loot_tables.json`, `data/items.json`): las armas pesan ~35 % de antes (eran ~90 % del valor de una caja); componentes, billetes y discos valen más.
- Datos de balance en `data/economy.json`. Pruebas: 36 de 36 (`economia`, `rapida` nuevas; `inventario`, `deposito` y `flujo` ajustadas a los valores nuevos). Capturas: `tests/economia_shots.tscn`.

## 0.36 Cuenta lista para publicar: borrar cuenta, recuperar contraseña, nombres filtrados, SQL probado
- **Borrar la cuenta** (`delete_my_account`, botón BORRAR MI CUENTA con confirmación escribiendo BORRAR): borra usuario, perfil, ranking, partidas, logros, salas y progreso en la nube. Páginas para Google Play: `docs/eliminar_cuenta.html` y `docs/privacidad.html` (borrador: revisarlo antes de publicar y publicarlo con GitHub Pages).
- **Recuperar contraseña** (`Online.request_recovery/reset_password`, pantalla CUENTA → «¿Olvidaste tu contraseña?»): código por correo + contraseña nueva, sin salir del juego. **Falta del dueño:** con el correo por defecto de Supabase (Free) la plantilla no se puede cambiar (llega un enlace, no un código) y sólo salen 2 correos por hora: hace falta un SMTP propio (Resend/Brevo, plan gratis) y después poner la plantilla con `{{ .Token }}` (`mailer_templates_recovery_content`).
- **Nombres filtrados en el servidor** (`name_is_clean`: tildes, «leet», separadores; palabras fuertes por contenido y comunes sólo si el nombre ES la palabra, para no rechazar «Computadora»). Si el nombre se rechaza al crear la cuenta, no queda un usuario sin perfil.
- **Cuentas suspendidas** (`account_bans`): cortan el tiempo real, el ranking y los partes. **Verosimilitud** en `submit_result` (bajas ≤ 1 cada 10 s + 2; botín ≤ 3000 + 4000 por minuto).
- **SQL como migraciones** (`supabase/migrations/`, en orden) con prueba automática: `tools/online/sql_test.sh` y el flujo «SQL · prueba de migraciones» (Postgres temporal, todas las migraciones dos veces, `sql_test.sql`).
- **Tiempo real más barato:** ritmo adaptativo de la posición rápida (`pos_period(moving, near)`: 40 / (k·(k+1)) mensajes por s entre 1 y 5; quieto, 1 cada 3 s) y envío inmediato al cambiar de postura o de sentido.
- `tools/online/supabase_usage.py`: uso real del proyecto, sólo lectura.
- Pruebas: SQL (`SQL_TEST OK`) y en vivo (nombre prohibido rechazado, cuenta borrada).

## 0.35 Partida a prueba de cierres y cortes, rivales que saquean y suben de nivel, sin tiempo real por ahora
- **Cierre del juego / pérdida de conexión** (`Profile`, `Online`, `Game`): el perfil se escribe de forma atómica con copia `.bak`; «partida abierta» queda anotada al salir (con lo que sale del depósito, en un solo guardado) y, si el juego se cierra, al volver se pierde lo que se llevaba y cuenta como abandono (`recover_raid`); la extracción es un solo guardado; los partes de resultado van a una cola en disco que reintenta sola y el servidor cuenta una vez (`uid`, `supabase/migrations/20261202000000_idempotencia_y_config.sql`); las subidas a la nube se reintentan; la partida se pausa al perder el foco. Una unidad a medio usar (venda, botiquín) ya no vuelve entera al depósito.
- **Rivales** (`BotLevel`, `BotBrain`): nivel 1–10 según el progreso del jugador (reflejos, puntería, vista, oído, vida), saquean cajas y objetos, cambian de piso por escalera de mano y dejan su botín al morir. `docs/IA_ENEMIGOS.md`.
- **Sin tiempo real y sin número ficticio** por defecto (`app_config.realtime_enabled=false`, `fake_online_enabled=false`; función `client_config`): BUSCAR PARTIDA crea la sala y juega contra la IA; sólo se informa el resultado. Se enciende por SQL. `ping_online` y `room_ping` ya no se mandan.
- `docs/COSTOS_Y_DATOS.md` + `tools/online_usage.py`: inventario de llamadas y estimación de gasto.
- Pruebas: 34 de 34 (`cierre`, `bots` nuevas).

## 0.34 Cuentas, ID de jugador, salas de 10 y BUSCAR PARTIDA
- **Cuentas con correo y contraseña** (`Online.sign_up/sign_in`, pantalla CUENTA): usuario único + **ID de jugador** correlativo desde 10001 (`profiles.player_no`). Inicio anónimo desactivado. Progreso (créditos, depósito, equipo) en la nube (`get_save/put_save` con revisión; se sube 15 s después de guardar) y **logros** en la cuenta (`data/achievements.json`, `unlock_achievements`).
- **BUSCAR PARTIDA** (`MatchmakingScreen`, `find_match`): modos en `data/modes.json` (Extracción con Torre y Abismo; el resto «próximamente»). El servidor llena la sala más llena con lugar (10 personas, ventana de 240 s) o crea otra con mapa al azar. Los botones SIN CONEXIÓN siguen.
- **Relleno** (`OperatorBots`): los lugares sin humano los ocupan operadores con apodo verosímil (`NameGen`), que toman el lugar de enemigos existentes y se retiran a medida que entran humanos. En ningún texto se los llama bots.
- **Jugadores en línea ficticios** (`app_config`: `fake_online_enabled`, `fake_online_target`=180, `bots_enabled`, `capacity`=10): sólo los cambia el dueño por SQL; el número real los reemplaza de a poco.
- HISTORIA: botón deshabilitado (en una tarea aparte).
- Pruebas: 32 de 32 (`relleno`, `malla`, `red`); en vivo `tests/online_live.tscn`: cuenta, nube, logros, sala, ranking y Realtime por canales privados (canal ajeno denegado).

## 0.33 En línea: perfil, ranking y tiempo real por cuadrantes (Supabase)
- **Servidor** (proyecto `dultoruyzkitfbyucoyi`, `supabase/migrations/20261201000000_base_online.sql`): perfiles anónimos, ranking por temporada, historial de partidas, funciones con límites (`submit_result`, `top_players`, `my_rank`, `ensure_profile`, `set_name`), RLS y políticas de canales privados de Realtime. Inicio de sesión anónimo habilitado, sólo canales privados, 20 canales por cliente.
- **Cliente** (`systems/net/`): `Online` (autoload; sesión, perfil, ranking), `SupabaseApi`, `PhoenixSocket` (Realtime), `InterestGrid` (celdas de 12 m por piso: latido global lento, latido de celda, posición rápida sólo con alguien cerca), `NetMesh` (canales y publicación), `RemoteGhost` (otros jugadores: pasos y ruido calculados desde su posición). `Game` los usa si `Settings.online` (apagado por defecto) y manda el resultado al terminar. Pantalla **RANKING** en el menú; opción «Modo en línea» en Configuración.
- `tools/online_cost.py`: cuánto cuestan los mensajes (≈19 veces menos que sin cuadrantes). `docs/ONLINE.md` con el diseño, el gasto y qué falta probar.
- Pruebas: `red` y `malla` (sin red) y `tests/online_live.tscn` (en vivo). 31 de 31 sin fallas. **El WebSocket de Realtime no se pudo probar desde el entorno de desarrollo.**

## 0.32 Auditoría previa al APK
- **Munición que volvía de más:** el cargador con el que se sale (gratis) se devolvía al depósito al extraer, fabricando munición en cada partida; ahora sólo vuelve la reserva (`Profile.store_weapon`).
- **Reserva en cero al salir:** con munición estándar la reserva se pisaba con 0 al cargar el arma (`Profile.load_weapon` / `Firearm.set_ammo`): el arma salía con 30 | 0. Corregido.
- **Armas encontradas** (en la mano, en la espalda o pistolas de repuesto) pasan al depósito al extraer, o se venden si no hay lugar (`Profile.keep_found_weapons`). **Vender** desde el depósito (arrastrar a «Vender»: `Profile.sell`, armas y equipo 40 %, resto 50 %) para liberar celdas. Comprar munición exige celdas libres.
- El desgaste del casco y del chaleco se guarda aunque se muera.
- **Listas desplazables** (`SafeScroll`): deslizar el dedo con un gesto rápido y vertical mueve la lista y NO aprieta los botones; un toque corto sí; mantener y mover arrastra el objeto de una celda. Aplicado a Armería, Mercado, Configuración, Práctica, Depósito e Inventario. `tests/scroll_probe.tscn` (con pantalla) lo comprueba con eventos de mouse.
- **La IA ve con 3 rayos** (cabeza, pecho y pelvis; agachado, más bajos): una caja de 1 m tapa a quien se agacha detrás pero no a quien asoma.
- La grilla del depósito se acomoda al ancho (1280 o 1600 px); descripciones del Mercado con la regla de puntos. `docs/ARQUITECTURA.md` con el bloque de depósito/equipo/inventario. Prueba `flujo` (depósito → partida → extracción sin perder ni inventar nada).

## 0.31.3 Las armas largas no van en la mochila
- Sólo hay tres lugares para armas: **en la mano, un costado de la mochila (principal) y el otro (espalda)**, más la **pistola**. Las armas largas ya no se guardan como objeto en la mochila: con los dos costados ocupados no se puede levantar otra («Ya llevás dos armas largas: soltá una»); queda en el piso/caja.
- Una **pistola de repuesto sí va a la mochila** (ocupa un espacio) y se cambia por la de la funda con doble toque.
- **Soltar un arma** (`Carry.drop_weapon`): arrastrar su puesto a «Tirar» en el inventario la deja en el piso y libera el costado; su munición de reserva se pierde. Prueba `dos_largas` ajustada. La prueba `lesiones` ya no depende de las hemorragias de la caída.

## 0.31.2 Segunda arma larga en la espalda y cambio de armas desde el inventario
- **Puesto «espalda»** (`Actor.weapons["back"]`): una segunda arma larga cuelga del otro costado de la mochila. Al recoger un arma larga va al puesto principal si está libre, si no a la espalda; con los dos ocupados reemplaza a la que NO tiene en la mano y la vieja queda como objeto en la mochila (`Inventory._long_slot`). El botón de cambiar arma recorre principal → espalda → pistola → cuchillo → manos.
- **En el inventario** (`RaidInventory`): tres puestos —principal, espalda y pistola—; tocar uno elige cuál se empuña al cerrar (el operador sigue con el arma guardada mientras tanto) y doble toque sobre un arma guardada en la mochila la cambia con la del puesto. Prueba `dos_largas`.
- La munición sigue siendo de cada arma (se gasta al recargar y los espacios se achican solos); ver dudas en `docs/PENDIENTES.md`.

## 0.31.1 Curación que se conserva, inventario limpio y arma guardada
- **Curación interrumpida:** si te movés a mitad de la curación, lo aplicado se mantiene y el consumible conserva lo que no se gastó (`Actor.charge`: «Botiquín 40 %» en el inventario); se retoma con el próximo uso. Un consumible sólo gasta lo que la herida necesita (una herida chica deja el botiquín a medio usar) y una herida grande gasta más de uno. La unidad sólo sale del inventario cuando se agota. Prueba `curacion` ampliada (parcial, retomar, interrumpir).
- **Inventario limpio:** al abrirlo el operador guarda el arma (cuelga de la mochila) y se oculta todo el texto del HUD (objetivo, «recoger…», munición, avisos). Al cerrar vuelve a empuñar el arma elegida (tocar un arma del panel elige cuál).
- **Mochila con dos costados** (`BackGear`): la primera arma larga cuelga de un lado y, si hay otra, del otro.

## 0.31 Inventario sobre el mapa y curación por puntos
- **Inventario en el mismo mapa** (`RaidInventory`): ya no pausa ni cambia de pantalla; el juego sigue, la cámara (`SideCamera.override_target`) se acerca y muestra al operador de frente con su fusil y su mochila, y queda quieto. Paneles transparentes: a la izquierda lesiones y curación; a la derecha armas (tocar para empuñar) y espacios de cinturón, chaleco y mochila (reacomodar arrastrando, TIRAR para descartar). Los controles táctiles, el minimapa y la barra rápida se esconden mientras está abierto.
- **Lesiones:** cada una con su gravedad (LEVE / MODERADA / GRAVE / MORTAL por la sangre que pierde) y un botón **CURAR** directo (sin arrastrar); si falta el consumible el botón dice «No tenés venda». Tocar el nombre acerca la cámara a esa zona y abre los rayos X sobre el operador real con su daño real; «Ver lesiones (rayos X)» muestra todas.
- **Curación por puntos** (`Injuries.plan/apply_plan`, `Actor.use_medical/heal_wound/quick_heal`): cada consumible quita puntos de gravedad empezando por lo más grave y se va aplicando mientras dura la curación (los segundos dependen de la herida): venda 1,5 puntos en hasta 3 heridas, botiquín 3,5 en hasta 4, kit quirúrgico 3,0 en hasta 2 órganos; una herida muy grande queda reducida y hay que usar otro. Las heridas ya no son todo-o-nada: las no mortales ralentizan (`Injuries.speed_mult`). Prueba `curacion`.
- **Curación rápida** (botón ✚ en la partida): trata automáticamente la herida más grave que se pueda con lo que lleva; el botón **late en rojo** cuando hay algo grave (sugerencia).
- **Suministros:** las cajas sueltan más vendas, botiquines, kits quirúrgicos e inyecciones (`data/loot_tables.json`).
- Pruebas: 27 de 27 sin fallas.

## 0.30.1 Rayos X con el daño real en el inventario
- Tocar una lesión acerca la cámara a esa zona y abre los rayos X sólo ahí (`RaidInventory._focus_zone`), con el daño real de la anatomía del juego: costillas partidas, astillas que perforan órganos, pulmón e hígado heridos, vasos y hemorragias. Arriba, el texto de lo que pasó (el registro de `Injuries`, p. ej. «Astilla de costillas izq 07 perforó hígado izquierdo»). «Ver todo el cuerpo» vuelve a la vista general.
- La lista de lesiones pasó al panel derecho (con desplazamiento) para que el operador se vea grande; de cerca sólo se marca la zona elegida.

## 0.30 Inventario de la partida con operador y rayos X, acomodo en contenedores, sólo armas largas en la mochila
- **Inventario** (`RaidInventory`, botón ▤ / tecla I; la pausa quedó con sus botones): el operador real con su salud y el sangrado, **rayos X en las zonas dañadas** (se copian las heridas y huesos rotos de su anatomía a la vista: `AnatomyBody.show_xray`), un punto rojo en cada zona y una lista de lesiones. Tocar una zona (o arrastrarle un consumible) la cura con el consumible que corresponde. Debajo/derecha, los espacios de cinturón, chaleco y mochila: se arrastra para reacomodar o juntar apilados, y a «TIRAR» para descartar (los objetos quedan en el piso); doble toque usa un consumible o elige la granada.
- **Acomodo** (`Carry.sync_layout`, `Actor.layout`): lo que lleva el operador (inventario, granadas, minas y munición de sus armas) se reparte en los espacios; el contenido real manda y el acomodo elegido se conserva. La barra de uso rápido ahora muestra los espacios de cinturón y chaleco tal como están. Prueba `acomodo`.
- **Mochila:** sólo las armas largas cuelgan de su costado (la pistola queda en la funda del muslo). Se quitó el panel viejo de silueta (`OperatorPanel`).
- Pruebas: 26 de 26 sin fallas.

## 0.29 Mochila en la espalda durante la partida, armas colgadas, íconos de munición propios
- **Mochila liviana** (`BackGear`, `Actor.pack_id`): en la partida el operador lleva SÓLO la mochila (modelos `pack_N_lp.glb` de 270–490 triángulos, colores opacos y apagados, contorno por silueta). El casco, el chaleco y el cinturón no se dibujan sobre el personaje (sólo en el depósito: `GearVisual`). Los enemigos llevan una mochila variada (pack_1–3).
- **Armas colgadas:** a cada costado de la mochila cuelga el arma que no está en la mano (principal de un lado, secundaria del otro), detrás del cuerpo y de los brazos. Prueba `mochila` (aparece, es liviana, cuelga la que corresponde, desaparece sin mochila).
- Mochilas del depósito re-renderizadas en colores opacos; chaleco con espalda.
- **Íconos de munición propios:** los 114 cartuchos de `assets/ammo/cartridges` se renderizaron a `assets/icons/ammo/<calibre>_<tipo>.png` (punta hueca, trazante, perforante, flor, incendiaria…) y `data/items.json` los usa. Se borraron los íconos genéricos viejos (`ammo_556_common`, `ammo_9mm_common`, `ammo_127_ap`, `ammo_shotgun_buckshot`, `assault_rifle`, `bandage_roll`, `medkit_basic_bag`).
- Pruebas: 25 de 25 sin fallas.

## 0.28 Depósito y equipo estilo extracción, equipo con protección y vida útil, objetos casi realistas
- **Pantalla DEPÓSITO Y EQUIPO** (`StashScreen`, `OperatorStage`, `WeaponIcons`): a la izquierda el depósito con celdas limitadas (30, ampliable de a 6 hasta 54 en el Mercado); en el centro el operador 3D parado con sus puestos (casco, chaleco, cinturón, mochila, principal y secundaria; el arma principal la empuña como en la Armería); a la derecha el detalle de lo tocado (protección, vida útil, espacios con sus apilados, mejora de cargador). Se arrastra del depósito al puesto o al espacio de un contenedor y de vuelta; doble toque equipa o guarda solo. «Equipar automático» arma un equipo razonable.
- **Modelo de datos** (`Profile`): `stash_cap`, `gear` (piezas sin vestir), `worn` (casco/chaleco/cinturón/mochila vestidos), `contents` (espacios de chaleco, cinturón y mochila), `put/take/move_slot/put_auto/wear/unwear/unequip`, `deploy/undeploy` (lo guardado sale con el operador y lo no usado vuelve). Se reemplazó el sistema de niveles de la 0.27 y el plan de EQUIPO. Los puestos de arma pueden quedar vacíos.
- **Equipo** (`data/gear.json`, `Gear`): cascos 1–4 (15/30/45/60 % de protección), chalecos 1–4 (+3/5/7/9 espacios), cinturones 1–3 (2/3/4), mochilas 1–4 (6/9/12/16); cada pieza protectora tiene vida útil que baja con los golpes (`Actor._armor_absorb`): el casco frena daño a la cabeza, el chaleco al torso y con probabilidad evita el daño interno; la munición perforante ignora la mitad; destruido no protege. La partida arranca con lo guardado en los contenedores y sin granadas ni minas regaladas.
- **Mercado:** compra de cada pieza (van al depósito) y ampliación del depósito; sin depósito libre no se compra.
- **Objetos nuevos en Blender** (`tools/items/build_items.py`): inyectores, venda tipo israelí, IFAK, maletín quirúrgico, 4 cascos, 4 portaplacas con MOLLE y cinturón de combate de 3 niveles, 4 mochilas de la pequeña a la de expedición; paleta apagada (coyote, oliva, negro), trabillas, hebillas y costuras con línea fina.
- Pruebas: `deposito` (equipar, contenedores, ida y vuelta, depósito lleno, protección y vida útil); 24 de 24 sin fallas.

## 0.27 Espacios de carga (mochila, chaleco, cinturón), barra de uso rápido, equipo y objetos en 3D
- **Espacios** (`Carry`, `Profile`): el operador lleva chaleco (3/5/7 espacios), cinturón (2/3/4) y mochila (6/9/12/16) según su nivel. Cada espacio guarda un apilado de un solo tipo: munición 100 cartuchos por tipo (cada 100 ocupan otro espacio), inyecciones 2, vendas 3, botiquín y kit quirúrgico 1, granadas y minas 2, componentes 5, billetes 500. Las armas equipadas no ocupan. Lo que no entra queda en el piso (cajas) o en el depósito (partida nueva). Prueba `carga`.
- **Barra de uso rápido** (`Hud._qb_*`, abajo al centro): muestra los espacios del chaleco y el cinturón con íconos 3D de los consumibles y granadas; tocar uno lo usa (granadas: lo deja elegido).
- **EQUIPO** (`Loadout`, menú principal): principal y secundaria (◀ ▶), mejora de cargador (+20 % por nivel, hasta nivel 3: `Profile.mag_lvl`, `Firearm.mag_mult`), los tres contenedores con sus espacios y lo que va en cada uno, y el depósito con − / + para elegir cuánto llevar (`Profile.plan`).
- **Mercado:** íconos 3D y mejoras de mochila (nivel 2–4), chaleco (2–3) y cinturón (2–3).
- **Objetos en Blender** (`tools/items/build_items.py`, bpy): inyección de vida y de adrenalina, venda, botiquín, kit quirúrgico, 4 mochilas (de chica a grande), 3 chalecos y 3 cinturones; GLB en `assets/props/items/` e íconos con contorno en `assets/icons/`.
- Pruebas: 23 de 23 sin fallas.

## 0.26 Mercado, consumibles, panel del operador, cajas de cobertura
- **Cobro de extracción:** el botín extraído ahora se suma a los créditos (antes sólo se mostraba). Si se muere se pierde.
- **Mercado** (`Market`, menú principal): inyección de vida (120 CR), adrenalina (90), venda (30), botiquín (120), kit quirúrgico (280) y granadas. Lo comprado queda en `Profile.supplies`, sale con el operador (`take_supplies`) y lo no usado vuelve al extraer (`return_supplies`).
- **Consumibles:** inyección de vida (+50), adrenalina (+velocidad 15 s), kit quirúrgico (órganos: pulmón, hígado, riñón, páncreas, bazo, estómago, intestinos, vejiga, vesícula, esófago; `treat: "surgical"` en `anatomy_damage.json`). El botiquín ya no cura órganos. `Actor.use_medical(id)`, `Injuries.zones()`. Prueba `consumibles`.
- **Panel del operador** (`OperatorPanel`, en la pausa): silueta en pose A con zonas dañadas y botón de consumible por lesión.
- **Cajas de cobertura** a 1,0 m de alto (tapan a quien se agacha); la de madera aguanta 140 de daño (antes 60). Montacargas de Torre Alfa movido a x = 28,5 (ya no estorba la escalera).
- Diseño de mejoras de armas, casco, chaleco y mochila en `docs/DISENO_PROGRESION.md`.

## 0.25 Escalera elevada, velo sólo arriba, minimapa de corte, luces apagables, cartuchos de color
- **Escaleras diagonales** (`TowerBuilder._build_stairs`, `STAIR_LIFT` = 0,9 m): el arranque queda elevado y la superficie es de una sola cara; caminando se pasa por debajo (no se sube sola), saltando se sube. Prueba nueva `escalera_elevada`.
- **Velo:** sólo se tapa (panel opaco) el piso de arriba del jugador; su piso y los de abajo quedan sin nada (`update_covers`). Opción «Tapar el piso de arriba».
- **Minimapa** (`Hud._mm_paint`): corte del edificio que sigue al jugador, con piso actual resaltado, sectores descubiertos, losas, escaleras, escalas, ascensor, salidas, etiquetas de piso y flecha de dirección. Zoom cerca/medio/edificio con botones + y − (o tocando el mapa).
- **Configuración:** «Luces pintadas en los focos» (`Settings.paint_lights`, `LinedBake.set_lights`) apaga el brillo y deja las bandas de color. `Settings.apply` ya no vuelve la física a 60 Hz (pisaba `_smooth_motion`).
- **Cartuchos de la Armería** con color sólido (latón, cobre, punta) manteniendo el contorno (`ink_line.gdshader` + `tint`).
- Pruebas: 21 de 21 sin fallas.

## 0.24 Mapa pintado: colores vivos, luz sólo en focos reales, líneas en franjas
- Estilo «E» y material pintado (`tech_paint`) por defecto: paredes con zócalo y franja amarilla **con línea dibujada en sus bordes**; el brillo de luz y el reflejo en el piso salen **sólo de los focos reales** (`LinedBake.set_lamps` con las posiciones por piso de los datos del mapa, antes eran periódicas).
- Se quitó el velo gris traslúcido de los sectores no visitados: ahora es un panel liso opaco, y al visitar un sector queda a la vista sin velo.
- Montacargas pintado por partes (`LinedBake.PROP_PARTS`): carrocería amarilla, mástil/horquilla gris metal, ruedas y asiento oscuros. El montacargas de x = 13 es cobertura a propósito.
- Pruebas: 20 de 20 sin fallas. Costo en el teléfono sin medir (estimado 3–8 % peor caso).
- Pendientes restaurados y anotado el de la escalera diagonal (`docs/PENDIENTES.md`).

## Guía para otro chat
- `docs/GUIA_PARA_OTRO_CHAT.md`: estado actual, método de trabajo, reglas de licencias y publicación, decisiones del dueño, pendientes y mecánicas nuevas. `README.md` y `CLAUDE.md` apuntan a ella.

## Alcance máximo de la bala y precalentado de shaders
- **Alcance máximo:** cada bala desaparece al recorrer 2× el alcance de su arma (`Ballistics.MAX_RANGE_MULT`, ya con el daño al mínimo). Escopeta 16–50 m, pistola 36–110 m, subfusil 48–100 m, fusil 100–240 m, DMR 300–440 m, francotirador 460–800 m. Antes volaba hasta 2,5 s (500–1.400 m). Fragmentos y balas sin alcance declarado no cambian. Prueba en `g_balistica` (verificada: falla si el tope se quita).
- **Precalentado:** al aparecer el primer personaje se dibujan una vez, diminutos y delante de la cámara, los shaders de los rayos X (`AnatomyBody._warm_shaders`) para que el primer disparo no pague la compilación (≈ 190 ms medidos en el teléfono). No se mide en el equipo de escritorio: falta confirmarlo en el próximo informe.
- Sin cambios de altura de cajas ni de la vista de los bots: queda pendiente (el salto/trepado de cajas usa 0,35–1,3 m y habría que probarlo antes).

## Una sola anatomía (v3) y ajustes de rendimiento
- Se conserva únicamente la v3 (hombre africano + mejoras). Se sacó el selector «Anatomía de los rayos X», `Settings.anatomy`, `FIT_DIR_V1/V2`, el código de texturas de la v2 y la prueba `menu_anatomia`; se borraron `assets/anatomy/fit`, `fit_v2`, `assets/anatomy_v2` y los GLB grandes de Z-Anatomy / v2 (recuperables del historial; ver `docs/ANATOMIA_V2.md`). El paquete de personajes ya no incluye `assets/anatomy_v2`.
- Rendimiento (sin bajar calidad): el borde irregular del corte (`zone_rag`) sólo se calcula en la ropa y sólo cerca del borde (antes se calculaba en cada fragmento de la anatomía de adentro); los parámetros del shader de decenas de materiales ya no se reescriben cada cuadro si nada cambió (`_params_dirty`); el analizador mide cuánto cuesta abrir la ropa (`skin_mode`: «sin abrir la ropa» y «ropa sin contorno»).
- Pruebas: 20 de 20 sin fallas; capturas del tórax iguales a las de antes.

## Pendientes anotados (sólo documentación)
- Esquemas de control a probar («Clásico», «Apuntado rápido» y «Versión 3» con franja de apuntado) en `docs/PENDIENTES.md`; cámara de muerte online sin cámara lenta pero con rayos X en cada impacto (`docs/ANALISIS_VISION_BALAS_ONLINE.md` §5).

## Análisis de cajas/visión/balas y diseño de modos (sólo documentación)
- `docs/ANALISIS_VISION_BALAS_ONLINE.md`: capas de colisión, vista de los bots (un rayo al pecho), láser, alcance real de la bala (cruza todo el mapa en z = 0), visibilidad servidor-autoritativa y cámara de muerte online sin cámara lenta.
- `docs/MODOS_DE_JUEGO.md`: campaña cooperativa «Guía de escuadra», modos online y orden de construcción. Torre Alfa y Abismo Vertical anotados como mapas del online (`docs/ATLAS_MAPAS.md`, `docs/PENDIENTES.md`).

## Puntería: el disparo va adonde apunta el cañón
- **Causa del «todo al pecho»:** `Actor._center_assist` corregía cada disparo hacia el centro del torso (y = 1,15 m) de cualquier enemigo a menos de 0,7 m de la línea, hasta un 85 %. Apuntando al ojo, la cabeza o las piernas el tiro igual terminaba en el pecho. Se eliminó: el tiro sale por la línea del cañón, con el error propio del arma (`spread`) que ya se abre corriendo o con la mira sin asentar (`chaos`).
- La esfera de la cabeza pasó de 13 a 17 cm de radio (igual que el modo práctica): la cabeza del modelo queda ~10 cm fuera del plano z = 0 y con 13 cm el blanco en el plano era de sólo ~8 cm.
- Prueba: `tests/punteria_quieto.tscn` (tirador quieto con los dos fusiles de precisión, 6 tiros a la cabeza y 6 a la pierna sobre blancos vivos). Antes del cambio: 0 de 30 a la cabeza (todo al torso); ahora 6/6 y 6/6.

## Forma de la ventana de rayos X (ajuste para probar)
- Ajustes → «Forma de los rayos X»: **Corte estilo Sniper Elite** (por defecto) · **Círculo**. La banda de 4 cm se probó y se descartó (no gustó).
- Corte estilo Sniper Elite: es la ventana de siempre pero 25 % más chica (`SNIPER_SCALE`), con borde irregular como ropa desgarrada (ruido en `zone_d`, uniform `zone_rag`) y un borde quemado/ensangrentado más ancho. Muestra las piezas enteras de la anatomía dentro del corte.
- Círculo: circular perfecto, radio 11 cm en destello y 14 cm al morir (`CIRCLE_FLASH_R`, `CIRCLE_KILL_R`).
- El recorte de grupos (`tight_cull`) se agranda con la irregularidad del borde. `tests/anatomia_shots` acepta la variable `XSHAPE` (0/1) para sacar las capturas.

## Corrección: el juego abortaba al cerrar (código 134)
- Las tareas de fondo que arman los árboles de colisión de la anatomía no se esperaban al salir y Godot abortaba (rompía el CI de la rama). Ahora cada tarea se espera al terminar y `Settings._exit_tree` llama a `AnatomyBody.finish_threads()`. Reproducido en local (134) y corregido (0) con anatomías 1 y 3.

## Sin versión — analizador de rendimiento de la anatomía y fin de la traba del primer disparo

* Modo práctica → ANALIZAR RENDIMIENTO (anatomía) (`AnatomyPerf`, `Prof`). Los árboles de triángulos de la bala se arman en hilos de fondo al aparecer el personaje (el daño del primer disparo baja de 303 a ≈ 5 ms). Recorte ajustado de lo que se dibuja en los rayos X (`AnatomyBody.tight_cull`, verificado igual a la vista). Prueba `anatomia`: elige un enemigo vivo (dependía del orden). `ANATOMY=1|2|3`: 20 pruebas, 0 fallas. Detalle en `docs/RENDIMIENTO.md`.

## Sin versión — orificios rojos pegados al cuerpo

* El orificio de bala (y su mancha) va en el punto REAL donde la bala entra / sale del cuerpo según la anatomía (centro del tórax = centro del tórax), a la altura del músculo, pegado al hueso que tocó; siempre de cara a la cámara. Se corrigió un error de fondo: el anclaje recién creado estaba en el origen y el orificio aparecía corrido, flotando. Sin recorrido anatómico, va al hueso más cercano a la trayectoria y no se inventa salida. `tests/heridas_shots.tscn`. 20 pruebas, 0 fallas (v1 y v3).

## Sin versión — fracturas, boca, órganos y cráneo en las tres anatomías

* Cráneo sin abollar y órganos dentro de las costillas (piezas rígidas), fracturas con fragmentos para v2 y v3 (dientes que saltan), esquirlas según munición, tiros a la boca, profundidad de tiro al torso, trazado de bala exacto con triángulos chicos, sangre pulsátil en más arterias. `tests/anatomia_disparos.tscn`. `ANATOMY=1|2|3 tools/run_tests.sh`: 20 pruebas, 0 fallas en las tres. Detalle en `docs/ANATOMIA_V2.md`.

## Sin versión — colores lisos por órgano en la anatomía v3

* La v3 (hombre africano + mejoras) se pinta con un color propio y tranquilo por órgano (corazón, cerebro, intestinos, pulmones, hígado, etc.), sin texturas (livianas para el teléfono) y casi opacos. `calm` en el shader de `AnatomyBody`, `ORGAN_COLOR` completo. 20 pruebas, 0 fallas.

## Sin versión — selector de anatomía en Configuración

* Configuración → Efectos → «Anatomía de los rayos X»: Z-Anatomy (la de siempre, por defecto) · liviana de Tripo3D · paquete comprado. Se guarda en `Settings.anatomy` y se aplica en la próxima partida. 20 pruebas, 0 fallas.

## Sin versión — anatomía v3 (opcional, apagada por defecto)

* `AnatomyBody.use_version(3)`: esqueleto y órganos separados de un paquete comprado (costillas una por una, dedos, bazo, vejiga…), huesos rígidos, corazón/cerebro/ojos de Tripo3D y vasos principales. `assets/anatomy/fit_v3/` (51 MB). Sin archivos sueltos del paquete en el repo (licencia). 20 pruebas, 0 fallas.

## Sin versión — anatomía v2 dentro del juego (opcional, apagada por defecto)

* `AnatomyBody.use_v2()` elige `assets/anatomy/fit_v2/` (28 MB para los 6 personajes) en vez de `assets/anatomy/fit/` (216 MB). Texturas de los órganos de Tripo en los rayos X. Herramientas en `tools/anatomy_v2/`. `tests/anatomia_shots.tscn` compara v1 y v2. 20 pruebas, 0 fallas.

## Sin versión — anatomía liviana (v2), sólo recursos

* Piezas ensambladas y corregidas contra el músculo (`tools/anatomy_v2/ensamblar_v2.py`): cráneo, ojos, cadera, clavículas, vasos y genitales ajustados.
* Nuevos modelos separados en `assets/anatomy_v2/` (≈249 000 triángulos, 6,5 MB de archivos, texturas a 2048 px (sin bajar), contra 1,81 M y 216 MB de la anatomía actual): esqueleto de 98 piezas, músculo sin ojos, corazón, cerebro, ojos, pulmones, intestinos y riñones (Tripo3D); hígado, estómago, páncreas, vesícula, arterias y venas, aparato reproductor, tiroides y esófago (de la anatomía actual, acomodados al esqueleto nuevo). Todavía no están conectados al juego; ver `docs/ANATOMIA_V2.md`.

## 0.4.0 — escenario liviano (según el informe del Mali-G57)

* Pisos y paredes con shader sin luces reales y luz pintada; tuberías y cables pintados; pool de 0 / 2 / 4 luces reales;
  resolución 3D relativa a 720p; sombras simples; sin niebla ni brillo; pisos más cortos; 507 → 196 dibujos en ALTA.

## 0.3.1 — huesos más lindos

* Sombreado suave (los colores por cara facetaban todo), huesos con 72 000 triángulos (cráneo ≈ 29 000), cráneo en 9
  placas con cortes menos serruchados, poros y tono marfil en el shader; el hueso entero es la unión de sus fragmentos
  (mismo peso por personaje). Trayectorias probadas fragmento por fragmento.

## 0.3.0 — huesos rotos de verdad y rayos X como Sniper Elite

* Huesos partidos en Blender (301 fragmentos de 41 huesos) y ajustados a cada personaje; los cercanos al impacto se
  desprenden y vuelan (trozos con física simple, reutilizables).
* Bala que se desvía en huesos densos, que queda aplastada en hongo adentro, rebotes en metal y piso que hieren más.
* Rayos X localizados: la ropa queda, la zona de la herida se abre y muestra huesos, órganos, vasos, ojos, orejas y
  músculos; cámara de muerte que sigue la herida.
* Anatomía: orejas, dedos de la mano y ojos izquierdo / derecho como grupos propios.

## 0.2.1 — sangre líquida

* Sangre líquida (gotas con gravedad, manchas en piso y paredes, charco); chorro arterial pulsátil que sigue al cuerpo;
  sangre oscura de vísceras; se corta con venda / botiquín.

## 0.2.0 — anatomía completa y daño interno

* Anatomía completa de Z-Anatomy (huesos, músculos, órganos, arterias y venas, encéfalo, médula, nervios) ajustada DENTRO
  de cada personaje con sus mismos pesos de piel (se deforma con cualquier animación).
* Daño interno real: trayectorias por dentro del cuerpo, fracturas, perforaciones, astillas de hueso hacia órganos,
  esquirlas alojadas, onda expansiva (pulmones, tímpanos), lanzado contra paredes, caídas por altura, efecto y
  hemorragia por órgano (`data/anatomy_damage.json`); puñetazos sólo quitan vida.
* Cámara lenta con acercamiento sólo en las muertes; destello rápido de las heridas graves en el juego.
* Escalera: el personaje queda de espaldas a la cámara.
* Zonas de impacto de manos y pies; balas que atraviesan cabeza y miembros.

## 0.1.0 — primer entregable (vertical slice)

* Proyecto nuevo en Godot 4.7.2 (GL Compatibility, Jolt).
* Torre Alfa (P0–P4 + azotea) con escaleras de mano, escalera inclinada, ascensor, cráter escalable, conducto,
  plataforma móvil, puerta con tarjeta, ruta secreta, zona de vapor y dos extracciones; esquema comprobado sin
  sectores inaccesibles.
* Personaje (Nexus) con 65 animaciones de Mixamo, movimiento progresivo, apuntado persistente, láser, parkour.
* Armas de Nexus con balística física; cuchillo, puños y patadas; 5 tipos de granada; destrucción; saqueo con cuchillo.
* Rayos X con anatomía BodyParts3D, fracturas y perforaciones, bullet time; lesiones con efecto en el juego.
* IA con oído y vista; sonidos de Nexus + 29 efectos de ElevenLabs.
* Configuración gráfica BAJA/MEDIA/ALTA y captador de rendimiento.
* 12 pruebas automáticas, workflow de APK.

## 0.5.0 — Práctica, menús y controles
- **Modo práctica** (ver `MODO_PRACTICA.md`): maniquí, armas y municiones, tiro dirigido a ojo / estómago / testículos, tomas de cerca, grabación de cuadros.
- Anatomía: nuevo grupo **testículos** (antes dentro de «vejiga»), daño específico y textos detallados para ojo, estómago, intestinos y testículos (`data/anatomy_damage.json`, campos `text` y `stun`); el disparo de frente puede darle al globo ocular.
- Rayos X: músculos con haces de fibras, fascia y tendones; vísceras húmedas; ojo con iris y venas.
- **HUD táctil**: joystick de apuntar bien a la derecha, botones de acción entre los joysticks; **editor de controles** (mover, tamaño por botón, transparencia, modo zurdo), distancia de cámara y vibración en Configuración.
- **Menú principal** con la Torre Alfa en corte girando (`MenuTower`) y **Configuración** rediseñada con navegación lateral (`UiTheme`).
- Prueba de anatomía: hasta 8 intentos (la bala puede desviarse en el hueso por azar; falló una vez en CI).

## 0.6.0 — Anatomía de calidad máxima, la bala por dentro, menú de la torre
- **Rayos X sólo en la muerte**: las heridas que no matan ya no muestran destello ni textos en pantalla (quedan en
  `Game.injury_stats`). En el modo práctica se puede ver la toma de cada herida.
- **Anatomía de calidad máxima** en todos los personajes (huesos sin reducir: ~430 000 triángulos; órganos ~250 000;
  vasos ~200 000; nervios/ojos/cerebro ~105 000) y **sin músculos** en los rayos X (como Sniper Elite).
- **Huesos enteros hasta el impacto**: se guarda el hueso entero y sus fragmentos de Blender; recién al romperse se ven los
  fragmentos, abiertos sólo cerca del impacto (hueso esponjoso con sangre). Fractura por pieza suelta (cada costilla,
  vértebra, hueso del cráneo), con superficie irregular y sin costuras; agujeros de la malla cerrados antes del corte.
- **Esqueleto continuo**: sin recorte esférico; la ropa desaparece en la zona y el resto del esqueleto sigue debajo.
  El cerebro sólo se ve si se rompe el cráneo; partes blandas y nervios sólo si están dañados.
- **La bala por dentro** (repetición de 4 s en cámara lenta): recorrido real calculado por `Injuries`, bala de Blender
  (`tools/ammo/make_bullets.py`: 7,62 mm con camisa de cobre y base de plomo, y versión en hongo), gira sobre su eje, se
  aplasta en hueso duro, da vueltas si se desvía; cada daño aparece cuando la bala llega; gotas finas; salpicadura en la
  entrada, chorro en la salida y goteo al piso.
- Lo que tapa la herida principal se vuelve transparente durante la toma; sin láser en la toma; viñeta de foco.
- Arreglo: el modelo de la bala en vuelo tenía el origen corrido ~0,9 m.
- **Menú**: Torre Alfa de noche bajo la lluvia (pisos B0-B4 iluminados, escaleras, portón, antena con baliza, piso mojado
  con reflejo, valla con alambre de púas, cartel TORRE ALFA A, farol, torres con luces rojas).
- Rendimiento: la anatomía se prepara en segundo plano al cargar la partida (`AnatomyBody.warm`).

## 0.7.0 — Fase 2 del plan maestro, armas nuevas y sangre
- 13 armas nuevas (Blender, tamaño real, marcadores de manos) → 18 en total, clasificadas con precio, alcance, nivel y
  mejoras (`docs/ARMAS.md`); daño que baja pasado el alcance; supresor más silencioso.
- Cámara de muerte breve (sin cámara lenta extrema); práctica usa la misma cámara que la partida.
- Apuntado rehecho (sensibilidad H/V, zona muerta, curva, freno de precisión, suavizado) y arreglo de la deriva.
- Cámara configurable y compartida entre práctica y partida; panel de práctica con GUARDAR / RESTABLECER / VOLVER.
- Fusil a la espalda / pistola en la funda en escaleras, colgado y trepando.
- Sangre visible: gotas y manchas más grandes y sin depender de la luz, más manchas por impacto, charco más rápido.
- Auditoría y plan por fases: `docs/PLAN_MAESTRO.md`; atlas de mapas: `docs/ATLAS_MAPAS.md`.

## 0.8.0 — Experimento: visualización técnica 3D
- Autoload `TechView` (reversible, no guarda nada): A filtro de pantalla, B materiales técnicos + contorno, C híbrido;
  rayos X realista / técnico gris / técnico con colores; parámetros en vivo. Se activa en Modo práctica y sigue
  activo al ir a la Torre en la misma sesión. Informe y mediciones: `docs/VISUAL_TECNICO.md`.

## 0.9.0 — Modo D «Plano dibujado» y daño por potencia

* Estilo D: sin texturas, luces ni sombras; tonos planos y líneas de tinta en bordes (agrupadas por tramos del mapa);
  grosor ajustable; láser negro; explosión como onda de líneas. Reversible desde Modo práctica.
* Test de rendimiento de estilos en Modo práctica (≈1 min, con disparos y granada, informe copiable).
* Daño por potencia: sangre y orificio de herida según el daño; escopeta rompe más huesos de cerca.
* Impactos visibles durante la cámara de muerte; rebotes corregidos (umbrales por material).

## 0.9.1 — estilo D por defecto y calidad sólo de anatomía

* El estilo «D · Plano dibujado» arranca activado (Modo práctica permite volver al original).
* La calidad gráfica (BAJA / MEDIA / ALTA) sólo cambia anatomía y daño: rayos X y sangre / fragmentos. Resolución 720p,
  sombras, luces, MSAA, decorado, humo y explosiones quedan fijos (`Settings.LOCKED`); se quitaron sus opciones del menú.
* Medición en el Z2356 (1600×720): original 41,4 FPS · A 24,2 · B 51,1 · C 37,1 · D 50,9.

## 0.9.2 — el cuerpo muerto sigue recibiendo impactos

* Al morir, las zonas de impacto del cuerpo siguen activas: los disparos que siguen (rayos X incluido) hieren, rompen
  huesos, salpican sangre y sacuden el cuerpo. Prueba nueva `cuerpo_muerto`.
* Cámara de muerte: si muere otro enemigo en plena toma, la toma pasa a ese cuerpo (antes no se encendía el rayos X);
  el radio de la ventana se conserva con los impactos siguientes.
* Estilo plano: las mallas nuevas (enemigos que aparecen) se convierten en el acto, sin cuadros con los colores originales.

## 0.10.0 — desmembramiento

* Sólo en cuerpos que ya murieron o que mueren con el tiro (un cuerpo vivo no pierde miembros). El daño se acumula por
  miembro: pistola ≈ 3 tiros, fusil ≈ 2, calibre grueso 1; la escopeta de cerca suma todos los perdigones y arranca
  varios miembros. Cuello (cabeza) sólo con arma potente.
* Cortes en articulaciones: hombro, codo, muñeca, cadera, rodilla, tobillo y nuca. El hueso se achica a casi cero
  (`LimbCutter`, modificador del esqueleto), así desaparece el miembro con traje, huesos y vasos; queda un muñón con corte
  de carne y hueso y un chorro arterial a latidos (~9 s).
* El miembro suelto (`Limb`, cuerpo rígido en el plano) sale despedido, gira, cae y sangra; mientras se ve la ventana
  de rayos X de ese cuerpo se muestra su versión de huesos y vasos; después, la normal.
* Pendiente: cortes a mitad de hueso (hoy sólo en articulaciones).

## 0.10.1 — orificios pegados al cuerpo y controles visibles

* Los orificios de bala se meten hacia el hueso (el punto de impacto está en el borde de la zona de impacto, más grande
  que el cuerpo), con la profundidad de la piel según la zona; siempre visibles sobre la ropa y ocultos en la toma de rayos X.
* Botones y joysticks táctiles: fondo oscuro, aro negro + aro de color y letra con borde (se leen sobre fondo blanco);
  botones de acción más cerca del joystick derecho.

## 0.11.1 — se recuperan las armas de Nexus

* Se deshace el cambio de 0.11.0: `am4`, `mp5` y `browning` vuelven a sus modelos de Operación Nexus (con texturas). Los modelos livianos (M4A1, MP5_1 y M1911 Táctica) se pueden volver a generar con `tools/weapons/convert_fbx.py -- <FBX> <salida> <markers.json> am4 mp5 browning`.

## 0.12.0 — las 21 armas subidas

* El juego tiene exactamente las 21 armas subidas (13 ya convertidas + 8 variantes: M1911 B, M1911 Táctica, M16 B, MP5 A / B, SCAR, M4A1, M4A1 B), todas livianas. Se quitan los modelos pesados de Operación Nexus (`browning`, `am4`, `mp5`, `remington`, `awm`) y se actualizan el mapa, el botín, los enemigos, el arma inicial (M1911 + M4A1), los objetos y las escenas de trailer. Sin escopeta ni .50 por ahora.

## 0.13.0 — 61 armas clasificadas por tipo y poder

* Se suman las 40 armas del pack *Ultimate Gun Pack* (Quaternius): 6 pistolas, 5 revólveres, 5 subfusiles, 9 fusiles / carabinas, 3 bullpup, 6 escopetas, 2 tiradores y 4 francotiradores / .50. Modelos de ≈ 700-1 900 triángulos.
* Cada una con calibre, daño por calibre, cadencia, cargador, recarga, alcance, dispersión y retroceso simulados a partir de armas reales (`tools/weapons/gen_roster.py`); precio y nivel salen de su poder (DPS y alcance). `docs/ARMAS.md` las lista por tipo con DPS y tiros para matar.
* Escopetas y rifle .50 BMG vuelven al juego. El modo práctica muestra las capacidades del arma elegida (calibre, daño, cadencia, DPS, alcance, cargador, recarga).
* Todas las armas se pueden encontrar en cajas y maletines y vender (`w_<id>`); munición por calibre.

## 0.14.0 — munición por tipo, Armería y menú blanco lineal

* **Munición:** 6 tipos por arma (estándar, trazante, punta hueca, perforante, incendiaria, punta de flor) en 19 calibres; las
  pistolas del mismo calibre comparten munición. Datos en `data/ammo.json` (generado por `tools/ammo/gen_ammo.py`), 114 cartuchos
  modelados en Blender (`tools/ammo/make_cartridges.py`). Precio por caja según energía × tipo: más potencia, más caro.
* **Efecto real por tipo:** daño, penetración, rebote, dispersión y ruido; además hueso (`bone`), tamaño de herida (`wound`),
  sangre (`blood`) y órganos (`organ`). La incendiaria revienta órganos al entrar; la punta de flor es la de mayor daño.
  Las heridas no letales dejan una mancha de sangre que se expande sobre la ropa/cuerpo bajo el orificio.
* **Cambio en partida:** botón «MUN» del HUD (`Actor.cycle_ammo`); `Firearm.reserves` guarda las balas por tipo.
* **Perfil** (autoload `Profile`): créditos, armas propias y equipadas, stock de munición; se guarda en `user://perfil.json`;
  se lleva al combate y se devuelve al extraer (morir pierde lo cargado). La munición sólo se compra con el arma en propiedad.
* **Armería** (`systems/ui/armory.gd`, botón en el menú): operador con el arma bien empuñada y cámara libre (arrastrar, rueda o
  pellizco, «VER EL ARMA»), cartel con datos (daño, cadencia, DPS, alcance, cargador, recarga, control, precisión) y, abajo, los
  cartuchos en 3D (parados y tumbados) con «USAR» y «COMPRAR».
* **Menú blanco con líneas:** `UiTheme` claro (tinta sobre blanco) y la torre de la portada pasa por el modo «Plano dibujado».
* Prueba nueva `municion` (tipos, precios, compra sólo con el arma). 17 pruebas, 0 fallas.

## 0.15.0 — Abismo Vertical y mecánicas nuevas

* **Mapa Abismo Vertical** (8 pisos, 120 m, 2 extracciones: túnel fijo y helicóptero a los 4 min). Ver `docs/ABISMO_VERTICAL.md`. Menú: «JUGAR · Abismo Vertical».
* Puertas de oficina (patada o disparos), vidrios y tabiques finos que se rompen con ruido; puertas con tarjeta de varios colores; persianas con palanca; trampa de gas.
* Minas de proximidad, indicador de ruido direccional, especialidades (radar, paramédico, velocista, escudo, cohete, demoledor).
* Helicóptero con hélice girando; menú con la Torre real en línea y el operador de espaldas; Armería con datos flotantes y cartuchos en línea; agarre de pistola corregido (hombros).
* Pruebas nuevas `abismo` y `mecanicas`: 19 pruebas, 0 fallas.

## 0.15.1 — pack «Flat Guns East»

* 10 armas planas nuevas (`flat_*`): 2 pistolas, 2 subfusiles (uno compacto tipo MAC), 2 fusiles, 2 escopetas y 2 francotiradores (uno .50 antimaterial). Conversión con `tools/weapons/convert_fbx.py` (ahora conserva `models.json` al convertir ids sueltos). 71 armas en total.

## 0.15.2 — correcciones tras la prueba

* Práctica: ya no queda la Torre dibujada de fondo (TechView borra las líneas agrupadas al cambiar de escena); placas de rebote opcionales (apagadas por defecto, no estorban); la munición de escopeta usa sus propios cartuchos.
* Heridas más chicas, pegadas a la piel y centradas en el cuerpo (no en el borde de la silueta).
* Puntería: la mira asentada y quieta corrige hacia el centro del torso; corriendo o disparando de inmediato la dispersión crece hasta ×3 y el tiro puede ir a cualquier parte.
* Munición: la incendiaria es una llama diminuta pero revienta órganos; la punta hueca desgarra; la perforante deja orificio de salida que sangra; la escopeta de cerca destroza huesos y órganos.
* Desmembramiento: la pierna entera sale por la ingle con un tiro potente o al morir.
* Armería: cada tipo de munición muestra un cartucho parado y otro tumbado con la punta de frente.
* Agarre: los hombros se abren un poco hacia afuera al apuntar.

## 0.15.3

* Abismo Vertical: sin paredes que romper, puertas para patear ni vidrios (el código queda apagado); más obstáculos (coberturas) en todos los pisos.
* Agarre: la clavícula acompaña al brazo y la torsión del antebrazo se reparte (menos «caramelo» en la muñeca y hombro hundido). `tests/grip_shots.tscn` con `NATURAL=1` saca la captura en colores reales.
* TechView convierte las mallas nuevas antes de dibujar el cuadro: no se ve más el color real por un instante.
* Práctica: usa la configuración del juego (sin forzar la toma de cerca) y tiene el botón «CONFIGURACIÓN DEL JUEGO»; sombras según la calidad elegida.
* Fx: no falla si el grupo de efectos quedó de un mapa anterior.

## 0.15.4

* Los personajes (jugador y enemigos) se ven de perfil exacto (90°), sin giro hacia la cámara; la culata del fusil apoya en el frente del hombro.
* Apuntado con joystick: al pasar de un lado al otro la mira se espeja de golpe (conserva la altura) en vez de recorrer el arco por arriba o por abajo.
* Pistola: brazos más estirados (semiflexionados) y más bajos, lejos de la cara; probado con alfa, vigia y doc.
* Pistola: el brazo sale del hombro por fuera del chaleco (antes salía del pecho): mira por fuera del hombro de tiro, codo hacia afuera, sin adelantar la clavícula; a la altura del pecho y más estirado. Probado en colores reales con alfa y vigia.

## 0.15.5 — empuñaduras reales en las 71 armas

* Nuevos marcadores de manos para TODAS las armas (`tools/weapons/fix_grips.py`): la derecha en la empuñadura de pistola (antes varias agarraban el cargador o el guardamonte), la izquierda en el guardamanos, en la corredera de la escopeta o en la empuñadura vertical delantera. Pistolas y revólveres se calculan solos de la silueta; fusiles, subfusiles, escopetas y francotiradores están marcados a mano (`tools/weapons/grips_manual.py`) mirando el perfil de cada modelo. Hoja de control: `docs/img_empunaduras.png` (rojo = mano derecha, azul = izquierda).
* Empuñadura vertical delantera: la mano izquierda la rodea (marco propio `VGRIP_LEFT`), no se apoya con la palma arriba.
* Subfusiles y armas sin culata (smg_1, smg_4, ar_1, ar_3, ar2_3, escopetas recortada y de culata corta): se sostienen adelante con los dos brazos estirados en vez de apoyarse en el hombro (`stockless` en models.json). Los subfusiles compactos con culata (MP5 y otros) se apoyan un poco más adelante para no tocar la cara.

## 0.16.0 — modelos «en línea» horneados (etapa 1: armas y props)

* `tools/bake_lined.gd` (`godot --headless --script tools/bake_lined.gd -- weapons|props|all`) genera `assets/lined/`: cada modelo sin texturas ni colores originales, con tono plano por pieza (armas: `tech_surface` + contorno) o relleno plano + aristas ya calculadas (props: `tech_flat` + malla `Lineas`). Se marca `no_tech`: TechView no lo convierte. `LinedBake` (`systems/render/lined_bake.gd`) comparte la extracción de aristas con TechView.
* Cargan la versión en línea si existe: `Firearm.create` (71 armas), `TowerBuilder._prop` y `Destructible.setup` (cajas y objetos). Si falta el archivo se usa el modelo original con el filtro.
* Anatomía: no se toca (queda tal cual). Pendiente de las próximas etapas: personajes (esqueleto), arquitectura del mapa y munición.

## 0.16.1 — personajes en línea horneados (etapa 2)

* Los 6 personajes (`assets/lined/characters/`): sin texturas; el color de la textura se hornea en los vértices (`COLOR`) y se dibuja con `tech_surface_vc.gdshader` (mismo estilo y contorno que antes). `CharacterModel.instantiate` carga la versión en línea y la marca `no_tech`. Esqueleto, animaciones, armas en la mano, anatomía y desmembramiento no cambian (6 pruebas de juego siguen en verde).
* Pendiente: arquitectura del mapa (paredes, pisos, escaleras), munición, y borrar los originales cuando todo esté convertido.

## 0.16.2 — arquitectura del mapa en línea de fábrica (etapa 3)

* `BoxBatcher.commit` arma pisos, paredes, escaleras, tarimas y escombros directamente con relleno plano (`tech_flat`) + aristas dibujadas (`Lineas`), marcados `no_tech`: TechView ya no los convierte al vuelo. Carga del mapa ≈ 1,9 s contra 2,9 s y 109 objetos convertidos al vuelo en lugar de 270 (medido en escritorio). En pruebas sin pantalla se mantiene el camino anterior.
* La sangre, las heridas y los efectos no cambian (siguen rojos, fuera del estilo en línea).

## 0.16.3

* Práctica: elegir un arma desde el menú cerraba el juego (la lista de munición se capturaba vacía). Corregido; prueba nueva `practica_armas` (20 pruebas).
* Bullet time / rayos X: el cuerpo conserva el contorno de tinta mientras la ropa se abre (casco invertido que respeta la ventana), y los miembros que salen volando conservan el material en línea de fábrica (con contorno).

## 0.17.0 — se eliminan los modelos pesados originales

* Borrados: los modelos y texturas originales de personajes (`assets/characters/`, 14 MB), props (`assets/props/*.glb` y sus texturas, 19 MB incluido el helicóptero de 16 MB) y armas (`assets/weapons/*.glb`, 12 MB). El juego usa sólo las versiones en línea de `assets/lined/` (sin texturas, autocontenidas: sólo dependen de los shaders).
* El helicóptero ahora se arma con piezas simples (≈ 300 triángulos; rotores que giran): ya no hay modelo.
* El horneado (`tools/bake_lined.gd`) sigue en el repositorio, pero necesita los originales: están en el historial de git (commit `d5e9464` y anteriores). Un arma nueva: `tools/weapons/convert_fbx.py` → `bake_lined.gd -- weapons` → borrar el GLB.
* La compilación empaqueta `assets/lined` en lugar de `assets/characters`; `boot.gd` comprueba el contenido con el personaje en línea.

## 0.18.0 — se quita el filtro de pantalla: todo nace en línea

* `TechView` ya no convierte nada al vuelo (de 442 a ~50 líneas): sólo guarda los parámetros globales de línea (grosor, intensidad, contraste, sombreado), el láser en tinta y la onda expansiva. Se eliminaron los estilos A/B/C/original, la pasada de pantalla (`tech_post`), el test de rendimiento de estilos, el selector de estilo y de rayos X de la práctica y las pruebas `tech_*`.
* Lo armado por código (rieles, escaleras de mano, ascensor, lámparas, cajas, objetos sueltos, granadas, minas, cohete, arena de práctica, plataforma de la Armería) se pinta al crearlo con `LinedBake.style_tree`. Conservan su color: anatomía (rayos X), sangre, heridas, fogonazo, láser, luz roja de alarma y de las puertas.
* Sin luces ni sombras de escenario: fondo de papel blanco; se quitaron la luna, el grupo de 4 luces, la luz del ascensor y la de la zona de extracción. Los velos de sectores son gris claro.

## 0.19.0 — portada con escena en cámara lenta, pantalla de carga y sangre

* **Escena de la portada** (`MenuScene`): letrero «EXTRACCIÓN EXTREME VERTICAL» y municiones (entera, perforante, deformada en «hongo» con esquirlas, casquillo, fogonazo, anillos de velocidad) modelados en Blender (`tools/menu_scene/make_scene.py`, fuentes `tools/menu_scene/*.glb`) y horneados en línea (`tools/bake_lined.gd -- menu`). Un tirador y un blanco, movimiento lentísimo en bucle. En el menú queda a la derecha del edificio: se gira arrastrando y se acerca con la rueda o el pellizco.
* **Pantalla de carga** (`boot/boot.gd`): imagen de la misma escena (`boot/carga.png`) con el estado y la barra abajo. Sin logo de Godot (`boot_splash/show_image=false`, fondo claro).
* **Sangre:** las gotas vuelan sólo en el plano del juego (no caían por delante del piso) y las manchas no se pegan en el borde delantero del piso.

## 0.19.1 — imagen de la pantalla de carga: impacto con rayos X

* `boot/carga.png` (1920×1080) ahora es una captura real del juego (práctica, fusil con munición perforante, rayos X y toma de muerte) justo cuando el impacto atraviesa el cuerpo: cráneo, costillas y pelvis visibles, sangre saliendo por delante y por detrás. Sólo cambia la pantalla de carga; la portada y el letrero no se tocaron.

## 0.19.2 — pantalla de carga: letrero y dos tiradores enfrentados

* `boot/carga.png` rehecha con la escena de la portada (`MenuScene`): letrero «EXTRACCIÓN EXTREME VERTICAL», un tirador disparando y el otro recibiendo con toda la anatomía a la vista (rayos X en cráneo, costillas, órganos y pelvis). Reemplaza la captura de práctica de 0.19.1.
* `MenuScene`: las balas ahora van en el plano del cuerpo (antes pasaban por delante del pecho): una entera saliendo del arma, la perforante frente al blanco y la deformada en «hongo» con esquirlas ya del otro lado.

## 0.20.0 — Torre explorable (prueba): primera y tercera persona

* **Modo nuevo «TORRE EXPLORABLE (PRUEBA)»** en el menú (`--explorar` por línea de comandos): piso S2 «Conexión / Mina» de Torre Alfa según el plano, 15 habitaciones con sentido (taller, bombas, eléctrico, almacén, túnel, núcleo, depósito, mantenimiento, vestuarios, control, seguridad, escaleras, ascensor), puertas corredizas con luz de estado (las bloqueadas, en amarillo/rojo: salidas a S3 y S1, escaleras a P1 y ascensor), mobiliario simple y luminarias sin luz real. Todo en superficie lisa de color sólido tenue con aristas dibujadas. Código en `systems/explore/`.
* **Controles:** joystick izquierdo (más estirado = más rápido), mira libre arrastrando a la derecha, botones de fuego, saltar, agacharse, mirar por la mira, recargar y cambio 1.ª/3.ª persona; teclado/mouse en PC. Mira de punto, sin láser. Los disparos salen de la boca del arma hacia el punto que marca la mira (converge en ambas cámaras).
* `ExplorePlayer` (hereda de `Actor`, sin el plano z = 0): reutiliza modelo, animaciones, brazos con IK, arma, heridas y anatomía. `ExploreCamera` (hereda de `SideCamera`) presta la cámara a `BulletTime`. `Actor.free_world` y `Ballistics.free_world` desactivan el plano z = 0 sólo en este modo; Torre Alfa y Abismo siguen igual.
* **Piel del M4A1** (`assets/lined/weapons_skin/m4a1.scn`, `tools/weapon_skin/`): cáscara simplificada al 35 % (3.290 triángulos contra 9.348), contorno y aristas, un color por pieza. `Firearm.create` la usa si existe.
* Prueba nueva `explorable` (21 pruebas, 0 fallas). Documentos: `docs/DIRECCION_LINEAS_Y_EDIFICIOS.md`, `docs/PLAN_EDIFICIO_EXPLORABLE.md`; `docs/PENDIENTES.md` depurado (se quitaron los pendientes del juego lateral).

## 0.20.1 — personajes de colores sólidos tenues, cámara de muerte rápida

* **Piel de personajes** (`assets/lined/characters_skin/`, `tools/character_skin/build_skin.gd`, shaders `tech_color_vc` y `tech_outline_char`): los 6 personajes bajan de ~19.500 a ~4.900 triángulos (LOD de Godot, conserva esqueleto y pesos), se pintan con color sólido tenue (colores de los vértices aplanados en 5 niveles, aclarados 30 % hacia el papel) y llevan contorno. `CharacterModel.instantiate` la usa si existe. El material va como `material_override` de la instancia (como material de la superficie con esqueleto salía blanco). Los vértices no se redujeron (sólo los triángulos).
* **Rayos X:** la ropa que queda alrededor de la ventana ya no es blanca sino del mismo color tenue (`AnatomyBody._zshader`), y los miembros cortados conservan el color de los vértices (`Dismember`).
* **Cámara de muerte del modo explorable:** rápida, sin cámara lenta. Al morir un enemigo la cámara pasa 1,5 s a verlo de frente (3 m) con los rayos X abiertos (impactos, huesos, sangre), vuelve al jugador y reaparece otro enemigo a los 5 s. Se quitó `BulletTime` del modo explorable.

## 0.20.2 — mirar por la mira (ADS), pieles del AK-47 y la M1911

* **ADS en primera persona** (`ExploreCamera.ads_off`): al apuntar, la cámara sube a la línea de puntería del arma (sobre el riel, detrás de la culata) y el campo de visión se cierra; se ve el riel y el alza alineados con la mira de punto. Pistolas: la cámara se coloca sobre la corredera. Se afinó probando seis posiciones.
* **Pieles** (35 % + contorno + color por pieza) del **AK-47** (acero oscuro y madera) y de la **M1911** (acero, negro y empuñadura marrón): el enemigo ya lleva su arma en el mismo estilo. `tools/weapon_skin/` (paletas en `build_skin.gd`).
* Comparativa de peso en `docs/RENDIMIENTO.md` (sección «Piel contra original»).

## 0.20.3 — apuntar de verdad por la mira (ADS) en primera persona

* Al apuntar, **el arma se lleva al ojo** (`ExplorePlayer._update_ads_pose` + `ArmIK.ads_override`): la mira real del arma queda sobre la línea de la vista y la culata hacia el hombro. Antes sólo se acercaba la cámara y se veía el cañón.
* Tres tipos de mira (`data/sights.json`, `systems/weapons/sights.gd`, marcador `Sight` de `models.json`):
  * **holo** (M4A1): se ve el marco de la mira holográfica a distancia y el punto rojo con su aro en el centro.
  * **iron** (AK-47 y el resto de fusiles): alza y guión alineados; no se superpone nada.
  * **scope** (francotiradores): el arma desaparece y se ve un visor circular con retícula, marcas de distancia y punto rojo, con zoom (FOV 14°).
* Al apuntar en primera persona se recorta la cabeza del propio jugador (`head_cut` en `tech_color_vc` / `tech_outline_char`). Pistolas: por ahora sólo mira de punto y zoom (sin llevar el arma al ojo).

## 0.21.0 — Torre explorable completa (dos pisos, IA, objetos, pausa y ajustes)

* **Mapa:** Torre Alfa a escala real (58 × 34 m, 4,2 m de alto, puertas de 1,7 × 2,7 m). Piso **S2** (subsuelo) y piso **P1** «Depósitos / Suministros» arriba, unidos por dos escaleras (la rampa sube de verdad) con barandas alrededor del hueco; ascensor sin energía y salidas bloqueadas. Cada cuarto tiene su función y su ambientación (tanques y tuberías, tableros, estantes, bancos, escritorios con pantallas y sillas bien orientadas, casilleros, mesas de reunión, comedor, baños, plantas, carteles, luminarias modeladas sin luz) y un color de piso propio. Las puertas se achican hacia un lado al abrirse (ya no se ven dentro de la pared).
* **Carga por celdas:** cada cuarto es una celda; sólo se dibuja la del jugador y las vecinas por puertas y escaleras (`ExploreMap.update_cells`).
* **IA** (`ExploreBot`, `ExploreNav`): 18 enemigos (9 por piso) y 2 amigos que siguen al jugador. Ven por rayos (campo de visión + línea de tiro), oyen pasos y disparos (NoiseBus), patrullan, persiguen, buscan y disparan en ráfagas con puntería imperfecta; caminan por una grilla A* de 0,5 m por piso y suben escaleras. Los amigos y el jugador no se lastiman entre sí. La anatomía de cada bot se prepara de a uno al acercarse.
* **Objetos:** 8 cajas de suministros (USAR: se abren y dejan munición, botiquín, granadas o un arma), armas, botiquines, munición y granadas en el suelo; botón USAR contextual con el nombre del objeto. Granada en 3D que sale cuando la animación suelta la mano.
* **Controles:** botón de FUEGO a la izquierda arriba del joystick y a la derecha; arrastrar el dedo desde cualquier botón de fuego mueve la mira mientras se dispara. Corregido: los botones 1.ª/3.ª persona y MIRA no respondían (el toque se duplicaba con el mouse emulado y se anulaba). Corregido el temblor de cámara y arma (la cámara usa la posición interpolada del jugador). En primera persona se recorta el cuerpo propio (cabeza y torso). Muestra FPS, vida, sector, enemigos y bajas.
* **Pausa y configuración** (`ExplorePause`, también en el menú principal): continuar, reiniciar, salir, gráficos baja/media/alta, resolución 3D, distancia de dibujo, contornos, FPS, sensibilidad, campo de visión, invertir eje, tamaño y opacidad de botones, volumen, y **registro de rendimiento de 20 s** (FPS medio, 1 % peor, cuadros largos, triángulos, dibujos, memoria; se guarda en `user://rendimiento_explorable.txt`).
* **Sonido (ElevenLabs, `tools/sfx/elevenlabs_sfx.py`, anotado en el registro):** pasos de bota en concreto, baldosa, rejilla metálica y sigilo; salto y caídas; puertas corredizas; recoger munición, botiquín y armas; lanzar granada; recargas de fusil y de pistola; quejidos; y ambientes en bucle (subsuelo, oficinas, tuberías). El jugador y los bots hacen ruido según cómo se mueven.
* **Armas:** las 71 armas ahora tienen piel al 35 % con contorno y colores tenues (`tools/weapon_skin`, paleta por arma o por familia).
* **Menú y Armería** con colores tenues (pisos gris azulado, paredes crema, acento azul). Los dos mapas laterales (Torre Alfa y Abismo Vertical) quedan ocultos del menú (el código sigue).
* Prueba `explorable` ampliada (armado, caminar sin atravesar paredes, escalera, IA, disparo en 3D, granada, pausa, rendimiento).

## 0.22.0 — vuelta a los mapas laterales (con las mejoras gráficas) y movimiento sin vibraciones

* **Menú:** vuelven JUGAR · Torre Alfa, JUGAR · Abismo Vertical, Armería, Especialidad, Modo práctica, Configuración y Analizar rendimiento. La Torre explorable en 1.ª / 3.ª persona queda como «PRUEBA» al final del menú (el código sigue).
* **Se mantienen las mejoras gráficas:** armas al 35 % con colores tenues, personajes con color sólido tenue y contorno (malla al 50 %, antes 25 %: se conserva mejor la forma al animar; contorno más fino), menú y Armería con colores, sonidos nuevos de ElevenLabs.
* **Movimiento parejo:** la física corre a 120 Hz (90 si la pantalla es de 90 Hz) y se apaga la interpolación de la física (`Main._smooth_motion`). La interpolación se confundía con lo que se mueve cuadro a cuadro (esqueleto, brazos con IK, arma, mira), que «vibraba» y se veía por debajo de los FPS.
* **Línea de mira:** salía del cañón en z ≈ 0,09 y pasaba de largo por la cabeza del blanco (el hitbox de la cabeza está en z ≈ −0,11, y las balas vuelan en z = 0). Ahora la línea también va en el plano z = 0 y se detiene en el blanco como las balas.

## 0.23.0 — se quita la 1.ª / 3.ª persona; estilos de color para el mapa vertical

* **Se elimina por completo la Torre explorable** (`systems/explore/`, sus pruebas, `Sights`, el ADS, los recortes de cuerpo en primera persona y las banderas `free_world` de Actor, Ballistics y Grenade). El juego es sólo el lateral vertical.
* **Se conservan:** armas al 35 % con colores, personajes de color con contorno, menú y Armería con color, pasos / salto / puertas / recoger / granada / recarga con los sonidos nuevos de ElevenLabs (los pasos del Actor ahora usan `fs_concrete`, `fs_tile` y `fs_sneak`).
* **Color del mapa vertical:** antes sólo variaba por la orientación de cada cara (pisos azulados, paredes crema). Ahora cada tipo de pieza de la arquitectura (piso, concreto, acero, chapa, peligro, amarillo, escombros) y cada familia de objetos (ciencia ficción, cajas, estantes, mesas, montacargas…) tiene su propio color sólido tenue, en 4 estilos (`LinedBake.STYLES`: A industrial sobrio, B cálido arena y terracota, C laboratorio claro menta, D militar oliva). Es sólo un parámetro del shader sin luces: el costo de dibujo no cambia. `LinedBake.set_style("A".."D")` cambia el estilo en vivo; hoy queda el A.

## 0.23.1 — prototipo de luz y sombra pintadas (sin activar)

* `tech_paint.gdshader` (+ `LinedBake.painted`, estilo «E» de colores más fuertes): zócalo azul acero con franja amarilla en las paredes, charco de luz cálida bajo cada lámpara, sombra de contacto contra pisos y techos y reflejo suave en el piso, todo dibujado en el shader (sin luces reales, texturas ni pasadas extra). Apagado por defecto (`LinedBake.painted = false`); falta medir en el teléfono antes de activarlo.
