# IA de los rivales (BotBrain + BotLevel)

Los rivales usan el mismo `ActorInput` que un jugador. Estados: PATRULLA → ALERTA → COMBATE → BÚSQUEDA, y desde 0.35 **SAQUEO** (va a la caja u objeto sin tocar más cercano del piso, la abre como un jugador —con el cuchillo o forzándola, con su ruido— y se queda con el botín) y **RECORRIDO** (si no quedan cajas en el piso, toma una escalera de mano hacia un piso con botín). Si oye un ruido o ve al jugador, abandona lo que hacía. Si una meta no se alcanza (se traba 4 s sin avanzar o pasan 40 s) la descarta 90 s. Al morir dejan en el piso lo que habían saqueado («sus créditos») además de su arma.

## Nivel (1 a 10, `BotLevel`)
**Desde 0.99.17** el nivel medio sale del promedio de bajas del jugador en ese modo (`systems/modes/datos.gd`, últimas doce partidas) y `DATOS.reparte` le da a cada rival el suyo, con bastante variación. Con el nivel vienen sus habilidades
(`habilidades.gd de_bot`) y su especialidad (`especialidades.gd de_bot`, que mira qué les viene funcionando: `rivales.gd aprende`). Lo que sigue es la regla anterior, que queda para la escala de cada nivel.

Nivel (desde 0.37) = 1 + (nivel del jugador − 1)/3, ± 2 según la destreza de las últimas 10 partidas (`Progression.bot_level`, ver `docs/ECONOMIA_Y_PROGRESION.md`): si venís extrayendo y matando aprietan, si venís muriendo aflojan. Todos los rivales de la partida usan ese nivel. En la PARTIDA RÁPIDA, cada 25 s escuchan dónde está el jugador y lo van a buscar.
| Nivel | Reacción | Error de puntería (al verte → 3 s) | Vista | Vida | Ganas de saquear | Recorre pisos |
|---|---|---|---|---|---|---|
| 1 | 0,85 s | 0,55 → 0,12 | 12 m | ×0,8 | 30 % | no |
| 5 | 0,60 s | 0,40 → 0,08 | 16 m | ×1,02 | 57 % | sí |
| 10 | 0,28 s | 0,22 → 0,03 | 20 m | ×1,3 | 90 % | sí |
Pendientes de la IA: usar escaleras inclinadas y el ascensor, puertas con llave, granadas, curarse, extraer, pedir refuerzo.
