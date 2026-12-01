# Diseño: mercado, mejoras, protección y espacio de botín (propuesta, 02/12/2026)

Hecho: **Mercado** (inyecciones, consumibles, granadas), **cobro de extracciones en créditos**, consumibles nuevos y panel del operador (ver `CHANGELOG.md` 0.26). Lo de abajo es propuesta, nada implementado.

## Mejoras de armas (recomendado: números primero, lo visual sólo donde ya existe la pieza)
* 4 valores por arma, 3 niveles cada uno, comprados con créditos en la Armería: **puntería** (menos dispersión), **estabilidad** (menos retroceso), **alcance** (menos caída de daño) y **cargador** (+capacidad). Se aplican como multiplicadores sobre `Firearm.all_stats()` con tope (como `PlayerAttributes.factor`), sin cambiar la física.
* Visual sólo con piezas que ya se dibujan en la mira/cañón: silenciador, láser, mira (`data/sights.json`). Una mejora visible por arma, el resto números.
* El precio sube por nivel y por clase de arma.

## Estado (02/12/2026)
Hecho: espacios de carga, equipo (mochila/chaleco/cinturón), cargador mejorable, barra de uso rápido, mercado y objetos 3D. Siguen siendo propuesta: mejoras de puntería/estabilidad/alcance, blindaje del chaleco y casco, ranuras rápidas con teclas.

## Casco y chaleco
* 4 niveles. **Chaleco**: absorbe un % del daño al torso y baja la probabilidad de órganos dañados (menos kits quirúrgicos); tiene durabilidad que se gasta con cada impacto. **Casco**: baja el multiplicador de cabeza (`ZONE_MULT.head` 3,5 → hasta 2,0) y la conmoción; también se gasta.
* Los niveles altos aguantan fusil pero no francotirador/perforante (la munición perforante ignora parte de la armadura).

## Espacio para lootear (recomendado: ranuras, sin peso)
* Mochila con **ranuras**: cada objeto ocupa 1; monedas, munición y vendas se apilan. Base 8; mochila chica +4; grande +8 (se compran en el Mercado). Armas no cuentan: van en sus puestos.
* Con la mochila llena hay que elegir qué llevar (tensión de extracción) y se puede tirar algo para hacer lugar.
* El chaleco táctico podría sumar 2 ranuras rápidas para consumibles (uso directo sin abrir el panel).

## Panel del operador (siguiente paso)
* Hoy: silueta en pose A dibujada por código con las zonas marcadas y botones de uso. Falta: ilustración PNG del operador en pose A y vista de rayos X al abrir el panel; tocar la zona dañada usa el consumible directo.
