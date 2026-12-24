> **24/12/2026:** los modos que existen hoy están en `docs/MAPAS_Y_MODOS.md`. Lo que sigue es la propuesta original, para los mapas de costado que ya no están.

# Modos de juego (propuesta de diseño)

Base: shooter 2.5D de costado en edificios verticales. Mapas del online: **Torre Alfa** y **Abismo Vertical**. Regla de oro: **los bots rellenan lo que falta** (jugadores que no llegan, desconectados, guardias de objetivo) con perfiles de IA.

## A. Campaña cooperativa: «Guía de escuadra» (offline / coop)

Jugás como **operador** dentro del edificio (como ahora) **o como francotirador** en otro edificio, mirando la fachada del primero a través del hueco entre torres (siempre en el plano z = 0).
* Un **escuadrón de bots** avanza con sigilo por `MapGraph`. No hacés todas las muertes: ellos limpian en silencio, vos abrís paso.
* **Órdenes** por toque en el mapa: *marcar objetivo*, *esperar*, *avanzar*, *cubrir escalera*. El francotirador además **marca** enemigos para que el escuadrón los vea.
* **Muertes de oportunidad** (con rayos X en la cámara de muerte, como premio): cortar el **cable del ascensor** cuando baja gente y aplastarlos; disparar el **tablero eléctrico** (apagón + enemigos con linterna), la **válvula de gas**, el **barril** junto al grupo, el **contrapeso** de una grúa, el **extintor**, una **lámpara colgante**, la **llave del agua** sobre un charco con cable pelado.
* Puntaje por **sigilo** (alarmas sin activar), **asistencias** al escuadrón y muertes de oportunidad. Si el escuadrón es descubierto, pasa a combate abierto y vos cubrís.
* Capítulos por mapa; los pisos son tramos (`MapGraph` ya conecta escaleras, escalera de mano y ascensor).

## B. Online (10–20 jugadores + bots)

**1. Extracción (modo principal).** Todos arrancan abajo, dispersos y sin armas; carrera hacia arriba saqueando, matándose y llegando al helicóptero de la azotea. Tarjetas, bóvedas, ascensor como punto caliente. El loot empuja a pelear. Bots como guardias y *scavs* para que ningún piso esté vacío.

**2. Deathmatch** (todos contra todos) y **Muerte por equipos**: partidas cortas por piso o por mapa entero, rondas de 5–8 min, reaparición en puntos del piso.

**3. «La Presa» (localiza y destruye).** El servidor marca a un jugador al azar: aparece en el radar de todos con un círculo grande (no un punto exacto, se achica con el tiempo). La presa debe **sobrevivir** y **escapar**; todos la cazan. Quien la mata **pasa a ser la presa**. Gana quien acumula **más tiempo de presa** sin morir. Bonus de XP por tiempo y por cazar. Si no hay jugadores, los bots también pueden ser presa.

**4. «Conquista Vertical» (rey de la colina por bloques).** Un equipo arranca **abajo** y otro **arriba**. El edificio se divide en **pisos** y cada piso en **bloques A/B** (o por **habitaciones**: Torre Alfa tiene 26 sectores, Abismo 8 pisos × 2 bloques). Un bloque es tuyo si hay un jugador tuyo adentro y ningún enemigo; se captura al ocupar unos segundos; se puede perder. Los de abajo empujan hacia arriba y los de arriba hacia abajo. **Los reaparecidos salen del bloque propio más cercano al frente**; cuando un equipo pierde todos sus bloques ya no reaparece y gana el otro. Los bots toman bloques vacíos, y los jugadores que se unen tarde entran por el piso más débil.

## C. Ideas nuevas (mías)

1. **«Marea» (supervivencia vertical).** En Abismo, el agua (o gas/fuego) **sube piso por piso** cada pocos minutos; el último piso seco es el de extracción. Todos suben, se cruzan en las escaleras y el ascensor. Hay un puñado de supervivientes al final.
2. **«Caja negra» (llevar el maletín).** Un maletín aparece en un piso al azar; quien lo lleva va **más lento**, se ve en el radar y debe llegar a la azotea. Todos persiguen al portador. Se puede pasar el maletín a un compañero.
3. **«Bomba de piso» (plantar/desactivar).** Los atacantes plantan una carga en 2 de 4 sectores marcados; los defensores la desactivan. Se juega por rondas con intercambio de lados y bots de apoyo.
4. **«El ascensor» (escolta).** Una plataforma sube con un equipo; cada parada abre un sector que hay que mantener unos segundos. El otro equipo corta cables, bloquea puertas y dispara desde otros pisos.
5. **«Apagón».** Cada tanto salta la energía: sólo se ve con **linterna/láser** y por el ruido. Hay que reconectar un tablero; ideal con sigilo y cuchillo.
6. **«Infiltración asimétrica».** Pocos jugadores sigilosos (cámaras, alarmas, cuchillo) contra muchos guardias bot; si saltan las alarmas llegan refuerzos. Sirve de puente entre campaña y online.

## D. Orden sugerido para construirlo

1. Red mínima: servidor autoritativo + visibilidad por rayos (`ANALISIS_VISION_BALAS_ONLINE.md`) + cámara de muerte online sin cámara lenta.
2. Extracción 10–20 con bots de relleno.
3. Deathmatch / muerte por equipos (reutiliza todo).
4. Conquista Vertical (zonas por bloque en `MapGraph`).
5. La Presa y Caja negra (sólo reglas y radar).
6. Campaña «Guía de escuadra» (necesita órdenes a bots, mapas de cobertura y eventos de oportunidad).

Nada de esto está implementado: es la propuesta para decidir qué se hace primero.
