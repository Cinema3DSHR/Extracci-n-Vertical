# Evolución de la IA de los rivales · FASE 1: memoria de cada uno

29/12/2026, versión 0.99.32. Sólo rivales de **extracción**. Cómo leer las cifras: **[contenedor]** = medido en la computadora de la sesión; **[Z2356]** = medido en el teléfono. De esta fase **todavía no hay cifras del teléfono**.

## 1. Qué cambia al jugar
- **Si te escondés, dejan de saber de vos.** Se quedan con el último lugar donde te vieron, para dónde ibas, qué arma llevabas y si los mirabas. Con eso miden si les conviene seguir.
- **Si les pegás, se enteran**, aunque la placa frene la bala: sueltan lo que tenían en las manos, se dan vuelta hacia el lado de donde vino y se cubren o se van, según su personalidad. No saben quién fue ni a qué distancia.
- **Un ruido nuevo no borra el anterior.** Un tiro al lado pesa más que doce pasos lejanos que suenen después.
- **Si van a un lugar y no hay nadie**, algunos siguen con la otra pista que recuerdan: el agresivo casi siempre; el saqueador, el prudente y el oculto, no.
- **Si alguien cae donde no lo ven, no se enteran**: lo siguen buscando hasta que se cansan.

## 2. Cómo está hecho (`systems/ai/memoria.gd`)
Cada rival tiene **ocho recuerdos fijos**, sólo suyos. Se reservan una vez y se reusan: recordar no crea nada, y no corre por cuadro.

| Dato | Qué es |
|---|---|
| tipo | enemigo visto (ahora), última posición, amenaza (le pegaron), disparo, movimiento, ruido, habitación investigada |
| lugar | exacto si lo vio; con el error de oído si lo oyó; a unos 8 m hacia el lado del tiro si le pegaron |
| hacia | para dónde iba, o de qué lado vino la bala |
| confianza inicial y hora | la de ahora se calcula recién cuando alguien la pregunta |
| fuente y testigo | lo vio, lo oyó, se lo pegaron, se lo dijeron (y quién) |
| quién, arma, aguante, me miraba | sólo del que vio; en los demás, «no sé quién fue» |

**Confianza:** `inicial × exp(−edad ÷ tau)`. La inicial no se toca nunca, así que preguntarla mil veces no la gasta. Al verlo vale 1; un ruido, entre 0,3 y 0,9 según qué tan cerca sonó; un golpe, 0,75; un aviso, 0,4 a 0,7.

**Tres preguntas distintas:** ¿recuerdo el lugar? (`confianza`) · ¿creo que sigue ahí? (`sigue`, baja mucho más rápido) · ¿lo estoy viendo? (tipo *enemigo visto*).

**Cuando se llena,** sale el que menos pesa hoy: tipo × confianza ÷ cercanía. Si lo nuevo pesa menos que todo lo que ya tiene, no entra. Dos ruidos iguales a menos de 4 m y de 4 s son el mismo.

**Los cuartos revisados** siguen en `_vistas`, donde ya estaban; la memoria guarda sólo el lugar al que fue a buscar a alguien y no había nadie.

**Personalidad:** ningún valor de `rivales.gd` cambió. La paciencia y el sigilo alargan los recuerdos (de ×0,86 a ×1,18); la caza decide con qué pista floja se conforma; la cautela, si bajo fuego se va o se cubre.

## 3. De dónde salen los tiempos [contenedor]
Seis partidas de 170 s con 18 rivales: cuántos seguían a menos de 5 m del lugar donde se los vio o se los oyó. Las de «perdido» son de tres de ellas, sin contar al jugador (24 casos: pocos; tomarlo como orden de magnitud).

| Segundos después | 2 | 4 | 9 | 13 | 18 | 25 |
|---|---|---|---|---|---|---|
| Lo perdió de vista | 73 % | 39 % | 44 % | 22 % | 14 % | 0 % |
| Oyó un paso | 61 a 62 % | 55 a 60 % | 47 a 56 % | 40 a 58 % | 39 a 52 % | 38 a 47 % |
| Oyó un tiro | 89 a 100 % | 89 a 92 % | 80 a 87 % | 82 % | 74 a 83 % | 82 a 100 % |

De ahí: creer que **sigue ahí** baja a un tercio en 9 s; un paso, en 25 s; un tiro, en 35 s (el que tira suele quedarse peleando). El lugar donde lo vio se recuerda 20 s, pero ya con la duda.

## 4. Los cuatro puntos
| | Antes | Ahora |
|---|---|---|
| **D1** | La cuenta del riesgo usaba lugar, mirada, arma y placas reales del que ya no veía | Usa lo que recuerda (`riesgo.chance`). Del que nunca vio supone uno parecido a él, a 8 m |
| **D2** | Leía su velocidad real 0,7 s después, y al quedarse sin balas se cubría del lugar real | Usa el rumbo de la última vez que lo vio y se cubre de donde lo recuerda. La puntería tampoco usa ya la velocidad del que no ve |
| **D6** | Un solo ruido | Ocho recuerdos con prioridad |
| **D8** | Con cuerpo no se enteraba; simulado sabía el lugar exacto del que tiró | Los dos sienten el lado, con error de unos 9 grados. Si hace menos de 1,5 s oyó un tiro de ese lado, los une |

**Lo urgente** pasa por encima de la espera de 6 a 12 s: un golpe siempre, y un tiro a menos de 10 m como mucho cada 3 s. Sirve para cuidarse, no para ir corriendo. Con eso **D7 mejora pero no se cierra** (de 40 de 40 veces a 9 de 40): lo que falta es de la fase 3.

**Un error de esta fase, encontrado y corregido antes de publicar:** al principio, el que oía un tiro cerca volvía a decidir y muchas veces elegía ir. Cada tiroteo juntaba gente y los rivales se bajaban entre ellos el doble (5,6 contra 2,4 en 4 minutos), con lo que te quedaba menos gente para cruzarte. Ahora son 2,4 contra 2,6 (10 partidas de 4 minutos de cada versión, 18 rivales). [contenedor]

## 5. Pruebas [contenedor]
`tests/memoria_ia.tscn -- <semilla>`: 36 comprobaciones, 0 fallas en las semillas 7, 31 y 32.

| | Qué se prueba | Resultado |
|---|---|---|
| **A** (D1) | Lo ve, lo pierde; el otro se va, se da vuelta y se pone placas | Queda el último lugar; el riesgo no se mueve |
| **B** (D2) | La misma situación tres veces, con el jugador escondido en tres lugares y corriendo para tres lados | Decide exactamente lo mismo las tres: 12 de 12 situaciones, 12 pensamientos cada una. Sin balas, 8 de 8 |
| **C** (D6) | Un tiro al lado y después doce ruidos | Sigue pesando el tiro, y los demás quedan. Si fue y no había nadie, pasa a la siguiente |
| **D** (D8) | Le pegan sin que vea a nadie, con y sin placa | Alerta, con el lado aproximado (hasta unos 20 grados de error) y sin saber quién. Da lo mismo si le tiraron de 5 o de 60 m |
| **E** | Confianza | 0,80 recién oído, 0,29 a los 25 s; preguntarla 500 veces no la cambia; a los 5 minutos no queda nada |
| **F** | 60 ruidos seguidos | Nunca más de 8; no se pierden el tiro cercano ni el que vio; lo que no importa no entra |
| **G** | Las ocho personalidades | Bajo fuego se van: agresivo y táctico 0 %, prudente y saqueador 30 a 51 %. Siguen una pista floja: agresivo 81 %, saqueador 0 % |
| **H** | Un golpe mientras saquea, camina, investiga, espera, cambia de cuarto o se mueve lejos | Lo deja en menos de 0,05 s |
| **I** | Rendimiento | §6 |
| **J** | Compatibilidad | `run_tests` 24 pruebas, `saqueo`, `grados`, `incursion` y `test_cliente_liviano`: 0 fallas |

- **`tests/ia_limites.tscn`:** los cuatro puntos de esta fase pasan de «PENDIENTE» a «YA ESTÁ»; quedan los otros cuatro. La prueba de D6 preguntaba si existía una variable llamada `memoria`; ahora exige que los dos ruidos estén, cada uno en su lugar, con hora, fuente y confianza.
- **`tests/escuadras.tscn` ya fallaba a veces antes de esta fase** (juega escenas al azar) y sigue igual: con las mismas cinco semillas (5 a 9), 3, 6, 0, 2 y 0 fallas antes; 4, 2, 0, 2 y 0 con la memoria. Eso se midió antes del último ajuste (§4); con el código final, semillas 7, 9 y 11: 0 fallas.
- **Lo que no se pudo probar acá:** el teléfono, y si se siente mejor al jugar.

## 6. Rendimiento, antes y después [contenedor]
Las dos versiones corriendo a la vez en la misma máquina, 60 s por partida, mismas semillas. Milésimas por cuadro. Datos: `tests/base/ia_fase1_antes.jsonl` y `ia_fase1.jsonl`.

| Escenario | partidas | IA p50 | IA p95 |
|---|---|---|---|
| **18 rivales, tres grupos encima** | 8 | 1,24 → 1,25 | **2,53 → 2,51 (−1 %)** |
| · sólo los cuadros con 6 cerca | | 1,21 → 1,34 | 2,50 → 2,57 (+3 %) |
| 18 rivales, todos lejos | 3 | 0,89 → 0,84 | 1,71 → 1,78 (+5 %) |
| 9 rivales, todos lejos | 5 | 0,46 → 0,46 | 0,95 → 0,93 (−1 %) |
| Partidas rápidas (duelo y conquista) | 2 | 0,19 → 0,19 | 0,45 → 0,44 |

- El tope era +10 % en el p95 con 6 cerca y 10 lejos: **se cumple**. Dos partidas iguales ya varían 10 a 15 % entre sí, así que esto dice «no se nota», no «mejoró».
- **Por partes** (18 encima, media): decidir 0,118 → 0,120 · oír 0,056 → 0,045 · mirar 0,212 → 0,184 · lejanos 0,592 → 0,621 · cuerpos 0,301 → 0,309. Oír no sube porque una ráfaga se piensa una vez cada 0,35 s y no treinta.
- **El peor cuadro** sigue siendo el primer cruce de un sector (D9): 10 a 62 antes, 18 a 71 ahora, según a dónde les toque ir. Esta fase no lo toca.
- Memoria: ocho recuerdos por rival; el pico del juego no cambió (562 y 538 MB).

## 7. Partidas rápidas
Duelo 5 contra 5 en el banco, cuatro partidas de cada versión [contenedor]: bajas por minuto 34,9 a 36,9 antes y 33,2 a 34,9 ahora; primer cruce a los 4,2 s en las dos. Cae dentro de lo que varía sola una partida, porque el código que corre es el mismo.

No cambian: `bot_tactico.gd`, `partida.gd` y los archivos que van adentro del APK están intactos. `riesgo.gd` sólo lo usa extracción. El aviso del golpe se conecta en `incursion.gd`.

## 8. Lo que queda
- **D3** (fase 2): al compañero todavía le llega el lugar exacto. Ahora queda anotado que es un aviso y quién lo dijo, que es lo que esa fase necesita.
- **D5, D7** (fase 3), **D4** (fase 6). **D9** (tirón la primera vez que alguien cruza un sector) y **D10** (el octavo rival apunta mejor) siguen igual, sin autorizar.
- **Medir en el Z2356:** AJUSTES › MEDIR y comparar con `docs/IA_DIAGNOSTICO_FASE0.md` §6 bis.
- **Volver atrás:** publicar de nuevo la 0.99.31; se baja sola, sin instalar nada. En la fase 0 se había propuesto un interruptor en el código. No se hizo: obligaba a dejar viva la parte que lee datos que el rival no puede saber.
