# Economía, progresión y tienda (0.37, 05/12/2026)

Números en `data/economy.json` (balance), lógica en `systems/core/progression.gd` (`Progression`), estado guardado en `Profile`
(`xp`, `history`, `contracts`, `kit_t`, `premium`). Pruebas: `economia` y `rapida` en `tests/run_tests.gd`.
Capturas: `tests/tienda_fotos.tscn -- <carpeta>`.

## 1. Auditoría: el recorrido de un jugador nuevo, paso a paso

| Paso | Qué pasaba antes | Problema | Qué se hizo |
|---|---|---|---|
| Abre el juego por primera vez | 6000 CR, M4A1 + M1911, 180 balas 5,56 y 96 .45 en el depósito, **contenedores vacíos** | Si tocaba JUGAR salía con 30 balas y sin vendas (la munición estaba en el depósito, no encima) | El perfil nuevo arranca con los contenedores cargados (`Profile.reset → auto_fill`) y, si salís con los contenedores vacíos, se avisa con 3 opciones: cargar automático, salir así o ir al depósito (`main._go_raid`) |
| Mira el menú (1280×720) | 15 botones en una columna | **La mitad de los botones (Práctica, Especialidad, Configuración, Historia, Salir) quedaban fuera de la pantalla** | Menú reorganizado: todo entra en 720 px; nivel, XP y créditos arriba; TIENDA destacada; contratos del día a la derecha |
| Juega y extrae | Cobraba sólo el «botín» (monedas a 1 CR, tornillos a 10) | El resumen decía «Botín $45» aunque se llevara armas que valían 3000: no se entendía qué ganaba | Pantalla de RESULTADO con cada ingreso (botín, armas al depósito, armas usadas cobradas, contratos, premio de nivel, total y saldo) y **JUGAR OTRA** |
| Encuentra un arma que ya tiene | Desaparecía sin pagar nada | Pérdida silenciosa | Se cobra como «arma usada» (25 % del precio) |
| Extrae con el depósito lleno y una pistola de repuesto | Se cobraba dos veces (en el botín y como venta) | Créditos fabricados | Se cobra una sola vez (prueba `economia`, que falla con el código viejo) |
| Abre cajas | ~90 % del valor de una caja eran armas (las de metal soltaban fusiles de 3000 CR muy seguido) | La Armería no servía después de 3 partidas; los objetos de valor no valían nada | Armas al ~35 % de su peso; componentes, billetes y discos valen más (ver §3) |
| Muere varias veces | Perdía munición y curas; si llegaba a 0 CR sin munición quedaba con un cargador por partida | Bancarrota posible: se va el jugador | **Kit de reposición** gratis (2 cajas de munición estándar + 2 vendas) una vez cada 20 h si no tiene créditos ni munición |
| Casco y chaleco se gastan | No había forma de repararlos | Había que comprar otro entero | **Reparar** en TIENDA → EQUIPO (45 % del precio × lo gastado) |
| Sube de nivel | No existía nivel; los rivales subían sólo con la cantidad de partidas | Un jugador que pierde seguido tenía rivales cada vez más duros | **Nivel por experiencia** y **destreza**: los rivales siguen tu nivel y se aflojan si venís perdiendo (§2) |
| Quiere jugar 5 minutos | Sólo extracción con riesgo | No hay partida corta | **PARTIDA RÁPIDA** (§4) |
| Toca HISTORIA | Botón deshabilitado | — | Pantalla con 8 capítulos (1–3 gratis), «próximamente» (§6) |

Lo que **se mantiene a propósito**: al morir NO se pierden las armas equipadas, el casco ni el chaleco (sólo lo que llevabas en
chaleco/cinturón/mochila y lo saqueado). Para el celular es más amable y el riesgo sigue siendo real (munición, curas, botín).
Si más adelante se quiere un modo «duro» (se pierde todo), es una opción aparte.

## 2. Progresión: nivel, destreza y rivales «casi humanos»

* **XP por partida:** extracción 150 + 40 por baja + botín/20; muerte 30 + 40 por baja; abandono 0. Partida rápida: 20 + 30 por baja + 100 si ganás.
  Contratos: 120–260 XP.
* **Nivel:** pasar del nivel n al n+1 pide 400 + 150·(n−1) XP (nivel 2 = 400, nivel 10 ≈ 9000 en total). Hasta el 50. Cada nivel paga
  200 + 50·nivel CR.
* **Destreza (0–1)** con las últimas 10 partidas: 50 % tasa de extracción + 30 % bajas por partida (tope 3) + 20 % partidas sin morir.
* **Nivel de los rivales** = 1 + (nivel − 1)/3 ± 2 según la destreza (con menos de 3 partidas no se mueve). Ejemplo: nivel 13 → base 5;
  si venís extrayendo y matando, rivales 6–7; si venís muriendo, 3–4. Así el juego «mejora con tu nivel y tu destreza» pero nunca te
  hunde. Los parámetros de cada nivel (reflejos, puntería, vista, oído, vida, saqueo, recorrido de pisos) están en `BotLevel.params`
  y `docs/IA_ENEMIGOS.md`.
* **Equipo por nivel:** se compra el equipo de nivel 2 desde el nivel 3 de jugador, el 3 desde el 6 y el 4 desde el 10. Lo que ya tenés
  se usa igual. Da metas claras («al nivel 10 desbloqueás el portaplacas pesado») y evita que un jugador nuevo con suerte compre lo mejor.

## 3. Créditos: de dónde salen y adónde van

Valor esperado por contenedor (con los números nuevos; armas a 25 %, munición a 50 %):

| Contenedor | Antes | Ahora | De qué |
|---|---|---|---|
| Caja de madera | 241 (211 armas) | ~130 | curas, munición, componentes |
| Caja de metal | 1137 (1086 armas) | ~470 | componentes, curas, algún arma |
| Valija | 1138 | ~510 | billetes, memoria USB |
| Maletín de laboratorio | 1933 | ~1050 | discos cifrados, USB, munición pesada |

**Ingresos por partida** (Torre Alfa, abriendo ~60 % de los contenedores y extrayendo): ~1800–3000 CR de botín + 0–2 armas
(25–40 %) + contratos (300–800) + premio de nivel cada tanto.

**Gasto por partida** («kit estándar»): 5 cargadores de 5,56 (≈850 CR), 3 vendas (90), 1 botiquín (120), 1 inyección (120) ≈ **1200 CR**,
más el desgaste de casco/chaleco (reparación 50–300).

**Relación:** una extracción buena deja ~1,5–2,5 veces el kit; morir cuesta ~1 kit. Con una tasa de extracción de 55–65 % el jugador
progresa despacio pero siempre; con 30 % se estanca, la destreza baja a los rivales y la PARTIDA RÁPIDA y los contratos lo sostienen.
Nadie queda sin poder jugar (kit de reposición + cargador puesto gratis + partida rápida sin riesgo).

**Sumideros** (para que los créditos sigan valiendo): munición y curas, reparación, ampliación del depósito, equipo de nivel alto,
cargadores mejorados, armas de la Armería. **No hay** forma de cambiar créditos por dinero. Comprar créditos con dinero: §10.

## 4. PARTIDA RÁPIDA (ciclo corto)

* 5 minutos contra la misma IA (mismo nivel), mapa al azar. Equipo **prestado**: tus armas equipadas con 5 cargadores, 2 vendas,
  1 botiquín y 1 granada; casco y chaleco son copias (su desgaste no se guarda). No sale nada del depósito ni vuelve nada.
* Cada 25 s los rivales escuchan dónde estás (ruido grande en tu posición): te vienen a buscar.
* Ganás si eliminás a todos o llegás al final con vida. Llegar a la extracción termina la partida sin el premio de ganar.
* Premio: 20 CR + 60 por baja + 150 si ganás (ej.: 5 bajas y ganar = 470 CR). Suma XP, cuenta para la destreza y para los contratos
  «abatí N rivales» y «ganá N partidas rápidas». Lo que se encuentra se usa pero **no se cobra** (no rompe la economía).
* No se informa al ranking (el ranking es de extracciones; el servidor sólo acepta `extraido/muerto/abandono`).

## 5. Consumibles: análisis de precios, justicia y venta

| Consumible | Precio | Qué hace | Cuándo conviene | Comentario de balance |
|---|---|---|---|---|
| Venda | 30 | 1,5 puntos en hasta 3 heridas leves, entablilla | Siempre (3 encima) | Barata a propósito: nadie debería salir sin vendas |
| Botiquín | 120 | 3,5 puntos en hasta 4 heridas, no órganos | 1 por partida | El «seguro» básico |
| Kit quirúrgico | 280 | órganos (2, 3 puntos) | Pisos altos / jugadores que pelean mucho | Caro porque salva partidas que estaban perdidas |
| Inyección de vida | 120 | +50 de vida en 1 s | Emergencia en combate | Única cura instantánea: precio igual al botiquín |
| Adrenalina | 90 | velocidad 15 s | Escapar a la extracción | Táctica, no cura |
| Granadas | 50–90 | área | Desalojar | Se ganan en cajas también |

Reglas para que sea **justo y se venda**:
1. **Todo lo que da poder se gana jugando.** Precios en créditos de una partida: el kit estándar cuesta ~1/2 de una extracción buena.
2. **Se vende al 50 %** (armas y equipo al 40 %): no hay arbitraje comprar-vender, pero recuperás algo si te sobra.
3. **Lo que no usás vuelve** al extraer; una unidad a medio usar no vuelve entera (anti-trampa ya probada).
4. **Ofertas del día** (3 artículos −15/−20/−30 %, iguales para todos) y **paquetes** (−10 %: médico, cirujano, asalto): dan un
   motivo para entrar a la tienda cada día sin regalar.
5. **El cofre de la caja**: las cajas sueltan curas, así que comprar es comodidad, no obligación. El jugador que saquea bien gasta menos.
6. ~~Nunca se venden créditos por dinero real.~~ **Cambiado por el dueño el 25/12/2026:** se pueden comprar créditos con dinero (§10). Curas, munición, armas y protección siguen comprándose sólo con créditos.

## 6. Dinero real (sin pay to win) y campaña

**Qué se puede vender con dinero real** (TIENDA → PREMIUM, preparado con precios de referencia y botón «próximamente»):
* **Desbloqueo de campaña** (US$ 3,99; de lanzamiento 2,99).
* **Pieles de operador / de arma** (US$ 1,99 la serie): sólo aspecto. Con el estilo de líneas son baratas de hacer (paletas de color).
* **Paquete de apoyo** (US$ 4,99): insignia de fundador en el ranking + pieles. Sin ventajas.
* Más adelante: **pase de temporada sólo cosmético** (recompensas de aspecto por jugar).

**Campaña: ¿pago por capítulo o desbloqueo único? → Recomendado: capítulos 1–3 gratis + un solo «Desbloqueo de campaña».**
* Un solo producto «no consumible» en Google Play es lo más simple de integrar y de restaurar (cambio de teléfono, reinstalación).
* Convierte mejor: el que terminó 3 capítulos y quiere seguir paga una vez; pagar capítulo por capítulo genera fricción en cada corte
  y sensación de «me están sacando plata de a poco».
* Permite agregar capítulos nuevos después «incluidos para quien ya compró» (buena reseña) o vender una segunda temporada aparte.
* Cuándo convendría por capítulo: si los capítulos salen muy espaciados en el tiempo (episódico). Si es así, ofrecer ambos: capítulo
  suelto a US$ 0,99 y el pase completo con descuento. Para el lanzamiento, uno solo.
* Falta para cobrar: integrar Google Play Billing (plugin oficial de Godot para Android), validar la compra en el servidor (Supabase:
  tabla de compras + función que verifica el token con la API de Google Play) y guardar `Profile.premium` desde el servidor.

## 7. Servidor (Supabase) y tiempo real

* Hoy: Supabase **Free** alcanza (cuentas, ranking, partes de resultado, nube del progreso; sin tiempo real). Ver `docs/COSTOS_Y_DATOS.md`.
* Al publicar: **Pro (US$ 25/mes) con tope de gasto encendido** (el Free pausa el proyecto tras una semana sin uso y sólo 2 correos/h).
* Tiempo real humano contra humano: **apagado** (`app_config.realtime_enabled=false`) hasta tener jugadores e ingresos; Pro aguanta
  ~100 simultáneos con salas de 10. Si se pasa de eso, evaluar un servidor de juego propio (autoritativo) y dejar Supabase como base de
  datos, ranking y cuentas.
* Pendiente de seguridad: los créditos y las compras con créditos se calculan en el teléfono. Antes de abrir el tiempo real o vender
  algo, pasar al servidor al menos el saldo y las compras premium.

## 8. Próximos pasos sugeridos
1. Probar el ciclo en el teléfono: 5 extracciones + 5 partidas rápidas; anotar créditos al final de cada una para ajustar `economy.json`.
2. Facturación de Google Play para PREMIUM (campaña y pieles) y validación en el servidor.
3. Pieles (cosméticos) usando las paletas del estilo de líneas.
4. Contratos semanales y una temporada de ranking con recompensas de aspecto.
5. Contenido de la campaña (lo define el dueño).

## 9. NIGHTFALL (0.99)
* **Qué se arriesga:** lo que llevás puesto y cargado. La pantalla de preparación muestra cuánto vale antes de entrar. Al caer se salvan el cinturón y la caja de seguridad.
* **De dónde sale la plata:** el dinero se cobra al extraer; el resto va al alijo y se vende o se cambia (`data/trueques.json`, `systems/inventory/tienda.gd`). Los contratos más altos multiplican el botín (×1,0 a ×2,5).
* **Pedido del día:** un comprador paga entre 1,5 y 3 veces por algo puntual; se cobra al extraer con lo pedido encima (`systems/modes/dia.gd`).
* **Sin medir todavía:** cuánto gana un jugador real por incursión. En las simulaciones los rivales salen con $ 7.000–25.000 en los contratos chicos y medianos; hay que ajustarlo con partidas del dueño.

## 10. Dos mundos y una moneda (0.99.7)
* **Una sola moneda (CR)** en los dos mundos: se gana en las partidas rápidas y en la extracción, y sirve en las dos tiendas. Lo que se compra para la extracción (armas, piezas, protección) también se usa en las rápidas,
* **Las armas se compran armadas** (`banco_armas.gd` con `nueva`, `tienda.gd` › `comprar_asi`, `precio_asi`, `recomendada`): el banco abre un arma sin comprar, las piezas suman al total y se paga junto. Una pieza que ya era de esa arma, o suelta en el alijo, no se cobra. La que se compra queda puesta en el mundo desde donde se abrió la ARMERÍA (`armory.gd` › `rapida`, `ambas`).
  y si se pierde en la extracción se deja de tener en las dos. Dos monedas obligarían a comprar dos veces la misma arma.
* **Las rápidas gastan sólo consumibles**, de una bolsa propia (`data/economy.json` › `rapidas`): jeringas (5 por 150, 20 por 500, 50 por 1.100), granadas, humo, aturdidoras, incendiarias y balas especiales. Cinco kits con
  15 a 30 % de descuento. Nadie se queda afuera: el arma de fábrica y la bala común no se acaban.
* **Créditos con dinero real** (`creditos.packs`): cinco paquetes de US$ 0,99 a 19,99, precios tentativos. **Preparado, sin cobro**: el botón avisa que todavía no está. Falta la cuenta de comercio en Google Play, el
  complemento de cobro y que el servidor verifique la compra y lleve el saldo (hoy el saldo se calcula en el teléfono).
* **Sin medir:** cuántas jeringas gasta de verdad un jugador por partida. La bienvenida de 100 alcanza para 33 vidas usando las tres.
