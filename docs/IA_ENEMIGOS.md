# IA de los rivales (BotBrain + BotLevel)

Los rivales usan el mismo `ActorInput` que un jugador. Estados: PATRULLA → ALERTA → COMBATE → BÚSQUEDA, y desde 0.35 **SAQUEO** (va a la caja u objeto sin tocar más cercano del piso, la abre como un jugador —con el cuchillo o forzándola, con su ruido— y se queda con el botín) y **RECORRIDO** (si no quedan cajas en el piso, toma una escalera de mano hacia un piso con botín). Si oye un ruido o ve al jugador, abandona lo que hacía. Si una meta no se alcanza (se traba 4 s sin avanzar o pasan 40 s) la descarta 90 s. Al morir dejan en el piso lo que habían saqueado («sus créditos») además de su arma.

## Nivel (1 a 10, `BotLevel`)
Nivel = 1 + extracciones + partidas/3 (tope 10), guardado en el perfil (`raids`, `extractions`). Todos los rivales de la partida usan ese nivel.
| Nivel | Reacción | Error de puntería (al verte → 3 s) | Vista | Vida | Ganas de saquear | Recorre pisos |
|---|---|---|---|---|---|---|
| 1 | 0,85 s | 0,55 → 0,12 | 12 m | ×0,8 | 30 % | no |
| 5 | 0,60 s | 0,40 → 0,08 | 16 m | ×1,02 | 57 % | sí |
| 10 | 0,28 s | 0,22 → 0,03 | 20 m | ×1,3 | 90 % | sí |
Pendientes de la IA: usar escaleras inclinadas y el ascensor, puertas con llave, granadas, curarse, extraer, pedir refuerzo.
