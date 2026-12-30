# Cómo se comporta la IA de los bots

Al 30/12/2026, versión 0.99.33. Todo lo de acá sale de leer el código; las cifras son las que están escritas en él.

## 1. ¿Es la misma en extracción y en partidas rápidas?

**Comparten la base, pero no es la misma.** Hay dos cerebros:

* **Partidas rápidas** → `systems/ai/bot_tactico.gd`. Es un combatiente: va a donde manda el modo, ve, oye, apunta, tira y se cubre.
* **Extracción** → `systems/ai/bot_humano.gd`. Está construido **encima** del anterior: hereda la puntería, las ráfagas y el caminar, y le agrega lo de una persona que vino a robar y quiere salir viva (personalidad, saqueo, escuadra, miedo, curarse, emboscar, irse).

Un cambio en la puntería o en las ráfagas se nota en los dos. Un cambio en saqueo, escuadras o miedo se nota sólo en extracción.

| | Partidas rápidas | Extracción |
|---|---|---|
| Archivo | `bot_tactico.gd` | `bot_humano.gd` (hereda de `bot_tactico.gd`) |
| Puntería, ráfagas, reacción | Sí | La misma |
| Nivel de 1 a 10 según tu promedio de bajas | Sí, con el promedio de rápidas | Sí, con el promedio de extracción, más el contrato y el equipo de cada uno |
| Especialidades (radar, trampas, médico…) | Sí, cualquiera | Sí, según su personalidad |
| Qué lo mueve | La orden del modo (zona, bomba, maletín, chapa…) | Lo que él decide: robar, buscar, esperar, irse |
| Personalidad | No tiene | Ocho, y cada uno con su variación |
| Grupo | Dos equipos fijos; se avisan entre cercanos | Solos o escuadras de 2 a 4, con jefe y estilo |
| La oscuridad y el camuflaje lo afectan | No | Sí |
| Linterna | No | Sí |
| Cortar el pastel, apilarse en la puerta | No | Sí |
| Tirar asomado de una esquina | No | Sí |
| Dar la vuelta para rodear | No | Sí |
| Granadas | No tira | Fragmentación, aturdidora y humo |
| Curarse | Sólo si le tocó la especialidad MÉDICO | Sí, con lo que lleva |
| Medir si le conviene pelear y retirarse | No | Sí |
| Saquear y cambiarse el equipo | No | Sí |
| Recordar varios ruidos, tiros y lugares a la vez, cada uno con su duda | No: sólo lo último | Sí |
| Reaccionar a un tiro aunque no sepa quién fue | Sólo le tiembla el arma si la placa lo frenó | Suelta lo que hacía y se cubre o se va |
| Si muere | Reaparece, si el modo lo permite | Queda el cuerpo con lo que llevaba; más tarde entra otra gente |

## 2. Lo que hacen los dos

### Ver
* Miran hacia adelante, unos 75° para cada lado; si están alertados, unos 100°. No ven a través de paredes ni del humo.
* Revisan sólo a los tres rivales más cercanos. Una aturdidora los deja ciegos.

### Oír
* Escuchan tiros, pasos y puertas según la fuerza del ruido y la distancia.
* En rápidas van a ver si estaban patrullando. En extracción, cada losa de por medio tapa como cinco metros, y el lugar que creen oír tiene error: más de lejos, o si el arma llevaba silenciador o apagallamas.

### Apuntar y tirar
* No tiran apenas te ven: primero pasa su tiempo de reacción.
* El error es grande al principio y se achica en 1,8 segundos de tenerte a la vista. Moverte vos, o que se mueva él, lo agranda.
* **Contra vos apuntan peor que entre ellos**, a propósito, para que se pueda pelear.
* Tiran en ráfagas con pausas: más cortas de lejos, más largas de cerca.
* Apuntan al pecho. Desde el nivel 4, si ven que la placa les frena los tiros, bajan a las piernas; los mejores, a veces, a la cara.
* Si la placa los salva, igual les duele: cortan la ráfaga y se les corre la mira.

| Nivel | Reacción | Error al verte | Error a los 1,8 s | Hasta dónde ve | Cuánto peor te apunta a vos | Tiros frenados hasta cambiar de blanco |
|---|---|---|---|---|---|---|
| 1 | 0,62 s | 0,085 | 0,024 | 26 m | ×2,1 | no se da cuenta |
| 5 | 0,44 s | 0,063 | 0,017 | 34 m | ×1,7 | 4 |
| 10 | 0,22 s | 0,035 | 0,008 | 44 m | ×1,15 | 2 |

A la reacción se le suma una variación propia de cada bot (entre 15 % menos y 20 % más). El error es un factor en radianes: más alto, más erra. En FRANCOTIRADORES todos ven hasta 80 m.

### Moverse en la pelea
* Van de costado, se acercan si están lejos, retroceden si te tienen encima o se agachan. Cambian cada 0,7 a 1,6 segundos.
* Se cubren para recargar. En rápidas, también a veces con menos del 35 % de vida.
* Si se están quemando, salen del fuego antes que nada.
* No se quedan sin munición de reserva: cuando se les acaba, se les repone.

### Dificultad que se acomoda
* El nivel sale de tus últimas doce partidas **de ese modo**: si venís bien, son mejores; si venís mal, más flojos. Dentro de una partida hay peores y mejores que ese nivel.
* La especialidad con la que te bajan sube de nivel y la del que bajás vos, baja. Eso es compartido entre los dos modos.

### Los que no ves
* Cerca tuyo o a la vista, el bot usa el cuerpo de verdad y tira balas de verdad. Hay hasta siete cuerpos así a la vez.
* Lejos y sin verse, se mueve y pelea con cuentas simples, para no gastar teléfono. Ahí un tiro acierta por probabilidad: cuanto más lejos, menos.

## 3. Sólo en partidas rápidas

* **Zonas** (conquista, colina, cuartel, vagones): se reparten las zonas; con dos propios adentro, el resto cubre los accesos. Uno de cada tres se queda cuidando lo que ya es suyo.
* **Bomba:** uno va a plantar o a desactivar y los demás lo cubren. Pasado un rato, parte del ataque aprieta el otro sitio.
* **Maletín:** uno lo busca y los demás lo cubren; si un compañero lo lleva, lo escoltan alrededor.
* **Baja confirmada:** van a levantar chapas; a veces niegan la de un compañero.
* **Localizá y destruí:** la presa huye al lugar más alejado; el resto la caza sabiendo dónde está, igual que vos.
* **Duelo, todos contra todos, rondas:** patrullan hacia donde hay pelea, cada uno por un camino distinto.
* **Juego de armas, último escalón:** corren al cuchillo.
* Tus compañeros y los rivales usan el mismo cerebro y la misma escala de nivel.
* **Ventaja que tienen:** al elegir a dónde patrullar pesa más el lugar que tiene un rival cerca, aunque no lo hayan visto. No les da tu posición exacta, pero los empuja hacia la acción.

## 4. Sólo en extracción

### Personalidades
Cada rasgo va de 0 a 1 y cada bot lo tiene con una variación propia.

| | Caza | Codicia | Sigilo | Huye | Granada | Espera |
|---|---|---|---|---|---|---|
| Agresivo | 0,95 | 0,35 | 0,12 | 0,08 | 0,40 | 0,08 |
| Táctico | 0,60 | 0,60 | 0,60 | 0,30 | 0,40 | 0,35 |
| Prudente | 0,20 | 0,75 | 0,75 | 0,70 | 0,20 | 0,45 |
| Oculto | 0,28 | 0,45 | 0,95 | 0,35 | 0,25 | 0,95 |
| Saqueador | 0,12 | 1,00 | 0,40 | 0,80 | 0,10 | 0,10 |
| Fantasma | 0,50 | 0,50 | 0,80 | 0,55 | 1,00 | 0,35 |
| Emboscador | 0,40 | 0,35 | 0,85 | 0,30 | 0,45 | 1,00 |
| Corredor | 0,35 | 0,60 | 0,05 | 0,60 | 0,20 | 0,00 |

### Escuadras
Entran solos (32 %), de a dos (30 %), de a tres (21 %) o de a cuatro (17 %). Manda uno; si cae, manda el que sigue.

* **A saco:** patada o granada y todos adentro; al que ven, lo aprietan entre todos.
* **Táctica:** cortan el pastel, entran cruzados a su esquina y el último cuida la espalda. Al pelear, uno fija y otro rodea.
* **Emboscada:** se reparten en un cuarto para cruzar el fuego y no tiran hasta que estás adentro.
* **Saqueo:** revisan todos a la vez; si se pone feo, se van cubriéndose.

Los grupos pelean también entre ellos, no sólo contra vos.

### Equipo
Cinco grados: recién empieza, principiante, normal, veterano y chetado. El grado cambia arma, piezas, balas, protección, curas, granadas y también la puntería. Siempre hay uno que recién empieza. Lo que visten sale de la tienda.

### Qué hace mientras no pelea
1. Revisa los muebles que más prometen, cuarto por cuarto, sin abrir los que ya tomó un compañero.
2. Se queda con lo que más vale por lugar. Si encuentra mejor arma, protección, mochila, balas o piezas, se las pone.
3. Cambia de piso por escalera o ascensor. Al que le falta equipo, va primero a cajas de armas, cajas militares y cuerpos.
4. Se va cuando juntó lo que quería, si queda poco tiempo, o si está mal herido y sin curas. Elige la salida que le conviene o un auto si tiene la llave.

### Qué hace si oye algo
Sortea entre **ir a ver, esperar escondido, irse o seguir en lo suyo**. Pesan su personalidad, la vida, lo que lleva en la mochila, el piso del ruido y el estilo del grupo.

### Entrar a un cuarto
Frena en el umbral, mira las esquinas y entra. Si sospecha, corta el pastel: rodea el marco desde afuera, inclinado, descubriendo el cuarto por tajadas. Si sabe que hay alguien, puede tirar primero una aturdidora o una granada. El que recién empieza casi nunca lo hace.

### Verte
A oscuras y quieto cuesta mucho más que te vean. Te delatan moverte, la linterna y el fogonazo; agacharte y el camuflaje del color del lugar ayudan. Si le alumbrás la cara de cerca, apunta casi el doble de mal.

### Pelear o irse
Cada segundo y pico calcula su chance: arma y distancia, protección, vida, balas, cuántos son de cada lado y si vos todavía no lo viste. Según eso **aprieta, aguanta o se va**. Con la mochila llena arriesga menos. Si lo tenés encima y mirándolo, casi siempre pelea igual.

Cuando te pierde de vista elige una sola cosa: perseguirte, dar la vuelta, buscarte cuarto por cuarto, esperarte escondido o irse.

### Que la partida no se apague
* Cada 22 a 42 segundos, el Director (`director.gd`, `docs/DIRECTOR.md`) elige a lo sumo un grupo libre y lo manda a un **lugar**: donde otro grupo fue a hacer lo suyo, a la franja con más gente, o al último sitio donde alguien te vio, te oyó o vio parar tu ascensor. **Nunca a donde estás.** Después de una pelea tuya hay unos 110 segundos sin mandar a nadie a tu piso ni a los de al lado.
* Cada grupo tiene una **actividad** (saquear, armarse, dar un golpe, patrullar, disputar un lugar, salir) y al terminarla empieza otra. Antes subían a un piso al azar.
* Si quedan pocos rivales, entra gente nueva.
* Si una clase de rival te viene matando, aparece menos; si perdés seguido, todos aflojan; si extraés, vuelven a apretar.

## 5. Lo que hoy no hacen

* En rápidas no tiran granadas, no se curan (salvo el MÉDICO), no se asoman de costado, no rodean y no se retiran.
* En rápidas no les importa la oscuridad.
* En ninguno de los dos gastan munición de verdad.
* Hay un detalle por corregir en los dos: si te pelean más de siete a la vez, los que quedan fuera de ese cupo te tiran con la cuenta simple, y ahí no se aplica el «contra vos apuntan peor».
* No hay compañeros bots tuyos en extracción: jugás solo contra todos.

## 6. Dónde está cada cosa

| Archivo | Qué hace |
|---|---|
| `systems/ai/bot_tactico.gd` | Cerebro base y de partidas rápidas |
| `systems/ai/bot_humano.gd` | Cerebro de extracción |
| `systems/ai/escuadra.gd` | Grupo, puertas, maniobras y retirada |
| `systems/ai/rivales.gd` | Personalidades, estilos, nombres y aprendizaje |
| `systems/ai/riesgo.gd` | Cuenta de «¿le gano?» (con lo que ve o con lo que recuerda, nunca con lo que no puede saber) |
| `systems/ai/memoria.gd` | Lo que recuerda cada rival de extracción: `docs/IA_FASE1_MEMORIA.md` |
| `systems/ai/salas.gd` | Cuartos: puertas, esquinas, corte de pastel, emboscadas |
| `systems/ai/equipado.gd` | Con qué entra cada uno |
| `systems/ai/nav_mapa.gd` · `systems/torre/torre_nav.gd` | Caminos y coberturas: rápidas · extracción |
| `systems/modes/partida.gd` · `systems/modes/reglas/` | Órdenes de los modos rápidos |
| `systems/modes/incursion.gd` · `systems/modes/director.gd` · `systems/ai/padron.gd` | En extracción: cuerpos y bajas · actividades, cruces, peleas lejanas y agenda · los rivales fijos |
| `systems/modes/datos.gd` · `systems/actor/especialidades.gd` | Nivel según tu promedio · especialidades |
