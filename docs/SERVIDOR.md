# El servidor de Extracción Vertical (0.99.34)

Pedido del dueño (30/12/2026): «premios, ranking y compras controlados por el server para evitar fraude… que deje lista su base para cuando agreguemos nuevo equipo, nuevas inyecciones, nuevas armas: únicamente cargarlo y agregar el precio».
Proyecto propio de Supabase, organización «Extracción Vertical». **Los proyectos de BLACK VEIL no se tocan:** `tools/online/servidor.py` se niega a trabajar sobre cualquier proyecto que no sea de esa organización.

**No se dan premios ni plata real.** Lo que algún día se compre con dinero real se usa sólo dentro del juego.

## 1. Las tres maneras de jugar

| | Qué pide | Dónde vive el progreso | Ranking |
|---|---|---|---|
| **REGISTRARSE** | correo, contraseña y nick | en el servidor: te sigue a cualquier teléfono | sí |
| **INVITADO** | sólo el nick | en el servidor, atado a ese teléfono hasta que le ponga un correo (se queda con todo) | sí |
| **SIN CONEXIÓN** | nada | en el teléfono, aparte | no |

Con cuenta se empieza de cero, igual que todos. Lo de SIN CONEXIÓN no se mezcla: queda en `user://perfil_local.json` y vuelve al salir de la cuenta. Quién está jugando: `user://quien.json`. Código: `systems/net/en_linea.gd`
(amplía a `online.gd`, que está congelado en el APK) y `systems/ui/account_screen.gd`.

## 2. Agregar un arma, un chaleco, una inyección, una pieza…

1. **Cargarlo en los datos del juego con su precio**, como siempre: armas en `data/weapons.json`, equipo en `data/gear.json` + `data/items.json`, consumibles en `data/items.json`, piezas en `data/piezas.json`, balas en `data/ammo.json`.
   Una **inyección** (o cualquier cosa que cure) es una sola línea en `data/items.json`, sin código:
   `"inj_furia": {"name": "Inyección FURIA", "type": "medico", "value": 70, "precio": 150, "nivel": 5, "como": "inj_life", "da": {"vida": 30, "corre": 10}, "t": "Para qué sirve"}`
   · `como`: a cuál se parece (gesto, sonido, modelo y dibujo) mientras no tenga los suyos · `da`: `vida` puntos, `sangre` 1 = corta los sangrados, `corre`, `aire` y `dolor` en segundos.
   Para que además aparezca en los muebles se suma a la lista del mueble en `data/torre.json`.
2. `godot --headless --path . tests/catalogo.tscn -- escribir`: arma solo la lista de todo lo que existe (`supabase/catalogo.json`), con lo que cuesta, lo que rinde, desde qué nivel, qué trae y si puede aparecer en el edificio. También avisa si alguna
   vuelta de comprar, cambiar y vender deja ganancia.
3. `python3 tools/online/servidor.py catalogo`: lo sube. **Antes de publicar la versión**, así nadie compra algo que el servidor no conoce.
4. Publicar.

Probado con un arma, un chaleco y una inyección inventados: 3.284 partidas guardadas por jugadores simulados que los compran y los venden, ninguna rechazada. No hay que tocar ninguna función del servidor. Lo que se saca del juego deja de venderse y de aparecer; el que lo tiene, lo conserva.
**Con dinero real:** la fila lleva `usd`. Una cosa así no entra por ningún otro lado: el servidor la rechaza (`sin_compra`) si no vino por `acreditar`. La compra verificada con Google Play **no está hecha**.

## 3. Lo que hace el dueño (se lo pide a Claude)

| Orden | Qué hace |
|---|---|
| `servidor.py acreditar NICK 50000 w_ak47=1 eq_vest_4=1 --motivo "Para probar"` | dinero y cosas a una cuenta. Le llega al volver al menú, en la tarjeta de la portada. `XP=51000` suma experiencia (desde cero, nivel 25: todos los contratos abiertos) |
| `servidor.py nivel NICK 25` | cambia el nivel directo en la ficha, sin regalo. Lo ve al volver a abrir el juego |
| `servidor.py precio w_ak47 5000 --dias 3` · `precio w_ak47 -` | cambia un precio ya mismo, sin publicar · lo devuelve |
| `servidor.py evento banco 24` · `evento banco 0` | evento para todos durante 24 horas · lo corta |
| `servidor.py estado` | cuentas, incursiones, rivales y rechazos |

## 4. Cómo se controla la plata, las balas y el equipo

El teléfono manda la partida entera cada vez que guarda. El servidor **cuenta todo lo que hay** (el libro) y lo compara con la anterior. Lo que hay de más tuvo que:
comprarse al precio del catálogo (con el nivel que pide), traerse de una incursión que **el servidor abrió**, o venir de algo que él anota (subir de nivel, un contrato, un encargo, el comprador del día, un regalo).
Si no cierra, no se guarda: el teléfono vuelve a lo que dice el servidor, aparece un cartel y queda anotado en `rechazos`.

* **Partidas rápidas:** el servidor no las sigue tiro por tiro. Deja ganar, por el tiempo que pasó, hasta 4,5 CR y 9 de experiencia por segundo, con tope de 45.000 CR por día.
* **Incursión:** se abre en el servidor antes de cargar. Lo que llevás puesto queda anotado al entrar; si caés, abandonás o cerrás el juego, no puede seguir estando.
* **Lo que traés:** hasta 90.000 CR por el multiplicador del contrato, más 6.000 por cada rival que bajaste. Medido con `tests/botin_tope.tscn`: el edificio entero tiene 1,7 millones, la mejor carga posible vaciándolo todo vale 160.000 a 180.000 y un
  paseo por 40 muebles, 11.000 a 24.000. Desde la mitad del tope se acepta y queda anotado para mirar.
* **Lo mejor (nivel V y clase NEGRA)** lo reparte el servidor: manda la lista de lo que hay en ese edificio y no acepta otra cosa de ese nivel, salvo lo de los rivales que bajaste. Las salas cerradas (búnker y bóveda) siguen con su premio fijo.
* **Se corta la red** en el medio: seguís jugando y el resultado sale solo cuando vuelve. Si la respuesta se pierde, no se cobra dos veces.
* **Dos teléfonos con la misma cuenta:** vale lo último que se guardó.

Los números están en `supabase/limites.json`. Se cambian ahí, se corre el paso 2 y el 3 de la sección 2, y no hace falta publicar.

## 5. Los rivales y el ranking

* **1.000 personas** (`supabase/npc.json`) con nombre, personalidad, puntería, historial y puntos, las mismas para todos los jugadores.
* Al abrir una incursión, el servidor **presta 45**, cerca de tu nivel; mientras tanto nadie más puede tenerlos. Entran los que decida el contrato, más si salís a pelear y menos si vas callado, con algo de azar: **de 7 a 18**. Los demás esperan para los relevos.
* Al cerrar se devuelven con lo que hicieron (bajas, si salieron, qué juntaron, si te bajaron) y suman o restan puntos. Si nunca se cierra, el préstamo **vence solo** (los minutos del contrato + 25).
* **Una sola tabla** con jugadores y rivales. Puntos: salir con vida 100 + 5 por baja + 1 cada 100 CR de botín (hasta 300); caer −10 + 2 por baja; abandonar −15. Nunca baja de cero. **Con los mismos puntos va primero la persona**, en cualquier puesto.
* Las partidas rápidas no suman puntos.

## 6. Eventos

Siete, en `supabase/limites.json`: DOBLE EXPERIENCIA, CARGAMENTO NEGRO, LLUVIA DE VALIJAS, TODO A OSCURAS, CACERÍA, ARSENAL ABIERTO y EL BANCO MUDA EL ORO. Uno de cada tres edificios, más o menos, tiene uno al azar: se ve en la pantalla de carga («ESTA VEZ»). Si se
programa uno para todos, sale además en la portada con lo que le queda. Un evento nuevo es una fila más con datos que el juego ya entiende (`systems/modes/dia.gd › con_evento`).

**El lugar del día** sale solo de la fecha (`_dia()`, reglas `dias.lugares` y `dias.donde`). Para elegirlo a mano: una fila en `nightfall_dias` con `{"lugar": ["negro", "t04_e"]}`. Al abrir la incursión, lo prometido de nivel 5 para arriba va en `botin` marcado con «L».

## 7. Seguridad

* En el juego va sólo la clave **anon**, pública por diseño. La `service_role` no se guarda ni se muestra en ningún lado.
* Las tablas tienen seguridad por filas y **ninguna se escribe directo**: todo pasa por funciones que miran quién llama (`auth.uid()`), con `search_path` fijo.
* Préstamo con `FOR UPDATE SKIP LOCKED`, número de incursión, vencimiento y marca de cada guardado (repetirlo no hace nada).

## 8. Hasta dónde llega

* **El servidor no ve los tiros.** Sabe cuántos rivales había, cuánto duró y qué trajiste, y le pone techo; no puede saber si una baja puntual pasó. Alguien que modifique el juego puede informar una incursión perfecta, pero no más que eso.
* **El desgaste** del chaleco y el casco no entra en el libro: arreglarlo gratis se podría falsear.
* **Recuperar la contraseña por correo está apagado** (`"correos": false` en `data/online.json`): el correo que trae Supabase es de prueba y no llega a los jugadores. Hace falta un servidor de correo propio.
* **El plan gratis se pausa solo tras una semana sin uso.** Si pasa, el juego dice que no hay conexión y se puede jugar SIN CONEXIÓN; se despierta desde el panel.
* Los topes de las partidas rápidas son una estimación: si alguien jugando limpio recibe el cartel, se ve en `servidor.py estado` y se suben.
* **Jugadores contra jugadores no está activado.**

## 9. Pruebas

| | Qué |
|---|---|
| `tools/online/sql_test.sh` | las funciones, en un Postgres local: trampas, préstamos, empates, permisos, borrado (`LIBRO=archivo` agrega lo de abajo) |
| `tests/libro.tscn -- archivo` | jugadores que compran, venden, cambian y arman con el código del juego; lo mastica la base local: ninguna partida honesta puede ser rechazada |
| `tests/catalogo.tscn` | el catálogo está al día y no hay vueltas que dejen ganancia |
| `tests/en_linea.tscn` | **en vivo:** cuentas, compras, trampas, cortes de red, dos teléfonos, regalo, borrado |
| `tests/en_linea_juego.tscn -- extraido\|muerto\|prestado` | **en vivo:** una incursión con el juego entero y lo que manda el servidor |
| `tests/botin_tope.tscn` | cuánto vale lo que hay en MERIDIANO |
| `tests/entrada_shots.tscn` | fotos de las pantallas nuevas |

Después de las dos en vivo: `python3 tools/online/servidor.py limpiar` (borra las cuentas `Prueba######` y, si no hay nadie más, deja a los rivales de cero).
