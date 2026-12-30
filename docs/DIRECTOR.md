# El Director de la extracción

Autorizado por el dueño el 30/12/2026 («ampliar lo que ya tenemos en EXTRACCIÓN VERTICAL, no reconstruirlo»). Sólo extracción: **las partidas rápidas no cambian**. BLACK VEIL no se tocó
(se leyó cómo arma nombres y niveles, nada más).

El Director mira el edificio desde arriba y **reparte**: quién entra, a qué se dedica cada grupo, dónde se cruzan y cada cuánto se calcula al que nadie ve. **No decide por nadie**: ver, oír,
recordar, pelear, revisar y escaparse siguen siendo cosa de cada rival (`bot_humano.gd`, con la memoria de la FASE 1).

| Archivo | Qué hace |
|---|---|
| `systems/ai/padron.gd` (nuevo) | EL PADRÓN: la lista de rivales fijos en el disco (`user://padron.json`) |
| `systems/modes/director.gd` (era `ritmo.gd`) | personas, actividades, cruces, combates y agenda |
| `systems/ai/bot_humano.gd` | qué hace alguien lejos (`lejos`), el tiroteo por cuentas (`_tirotea_lejos`) y pedirle al Director la próxima actividad |
| `systems/modes/incursion.gd` | arma y presta los cuerpos; le avisa al Director quién entra, cae y sale |
| `systems/modes/sucesos.gd` | la voz que corre de boca en boca usa el último lugar donde te notaron, no dónde estás |

## 1. Diagnóstico: cómo era en la 0.99.32

1. **Cómo se crean.** `incursion.gd › armar`: todos los del contrato (9 a 18) durante la carga, con cuerpo, arma y equipo. Nunca se crea un cuerpo con la partida empezada.
2. **Cómo se destruyen.** No se destruyen: el cuerpo se duerme (`_dormir`) o se esconde, y `_relevos` se lo presta a otro. **Defecto encontrado:** se lo prestaba sin curarlo. El que entraba
   después de una muerte lejana llegaba con la vida en negativo (medido: −132) y caía con el primer rasguño. Corregido (`revivir`).
3. **Quién entra.** `RIV.escuadra` sorteaba personalidades y `RIV.nombres` un nombre. Gente nueva cada vez: nadie volvía a existir.
4. **Estados.** Dentro de la incursión: `vivo`, `afuera`, `activo`, `extrajo`. Entre incursiones, nada.
5. **Estadísticas.** De los rivales no se guardaba ninguna (sólo las tuyas, `datos.gd`).
6. **La IA.** `bot_tactico.gd` (la base, también de las rápidas) y `bot_humano.gd` (extracción), con memoria propia (`memoria.gd`), riesgo (`riesgo.gd`) y grupo (`escuadra.gd`). Se conserva entera.
7. **Percepción.** Vista por ángulo, distancia, luz y pared; oído por metros y pisos. Vale igual cerca y lejos. Se conserva.
8. **Rutas.** Grilla propia (`nav`), con escaleras, ascensor y puertas. Lejos camina por la misma ruta, sin física.
9. **Grupos.** `escuadra.gd`: el que manda decide, los demás acompañan. El defecto D3 (se enteran de todo al instante) es de la FASE 2 y sigue pendiente.
10. **Saqueo.** Cada uno abre muebles de verdad y se lleva objetos de verdad (`botin.gd`), hasta llenar la mochila. Se conserva.
11. **Muerte.** Con cuerpo (`_murio`) o por cuentas (`baja_lejos`).
12. **Cadáveres.** Un contenedor en el piso con su arma, su equipo y lo que juntó (`_dejar_cuerpo`), hasta el final de la incursión. Se conserva.
13. **CPU.** Hasta 7 con cuerpo despierto. En el Z2356: 7 cerca ≈ 13 ms por cuadro; los lejanos, 1,65 ms.
14. **Por cuadro.** Los de lejos (8 a 17) se calculaban **en todos los cuadros**, aunque el más cercano estuviera a 20 pisos.
15. **Qué puede ir por eventos.** Caminar, revisar, curarse, recargar y tirotearse sin que nadie los vea: todo tiene un «cuándo termina».
16. **Qué puede guardarse sin nodos.** Nombre, personalidad, experiencia, bajas, muertes, extracciones, plata, historial y con qué equipo puede venir.

Y tres cosas que no eran como un edificio con gente: el que terminaba de revisar **subía a un piso al azar**; el ritmo mandaba grupos **hacia tu posición real** (2 a 12 veces por incursión); y las peleas lejanas eran un dado
(26 a 58 de daño, sin mirar el arma ni gastar balas).

## 2. Arquitectura

```
        user://padron.json                       (nivel C: sólo una ficha; ni cuerpo ni cuentas)
               │ reservar / cerrar
               ▼
   ┌────────  DIRECTOR  ────────┐   personas · actividades · cruces · combates · agenda
   │                            │
   │ agenda: le toca a fulano   │ «y ahora, ¿qué hago?»
   ▼                            ▼
 bot_humano.lejos(dt)      bot_humano.sigue → director.sigue
 (nivel B: por cuentas,        │  se corta si pelea, si lo hieren o si se le acaba el tiempo
  de 8 a 1 vez por segundo)    │
   │        ▲                  │
   │ se acerca (≤ 13 m, a la vista, o peleando con vos)
   ▼        │ se aleja (más de 17 m, sin verse)
 bot_humano.tick(dt)       incursion._lod: hasta 7 con cuerpo
 (nivel A: cuerpo, física, animación, balas)
```

Es **la misma persona** en los tres niveles: el mismo objeto, con su vida, sus heridas, sus balas, su mochila y su memoria. Pasar de uno a otro no copia nada.

### El padrón
- **60 fichas al empezar, hasta 180.** No es un número de rivales en juego: en el edificio hay a lo sumo tantos como cuerpos tenga el contrato, y despiertos, hasta 7. Medido: por una incursión pasan entre 34 y 62 personas distintas,
  así que con 60 fijas se repetirían casi todas de una a la otra. Crece de a una y sólo cuando no hay ninguna parecida a la que hace falta; se estabiliza cerca de las 170 (100 incursiones por cuentas: 12 % repite de una a la siguiente).
- **Cada ficha:** número que no cambia, nombre y sigla de su gente, personalidad, experiencia y nivel (la misma tabla que vos), bajas, cabezas, muertes, incursiones, extracciones, plata sacada, veces que te bajó y que lo bajaste, y las últimas 6 incursiones.
  Todos arrancan en cero: **ningún historial es inventado**.
- **MANO** (qué tan bien juega, 1 a 10) no es el nivel: sube o baja con cada pelea según contra quién, como en el ajedrez. **BOLSILLO** (con qué equipo puede venir): extraerse lo sube, perder el equipo lo baja.
- **Estados:** DISPONIBLE → RESERVADO → EN_INCURSION → NO_DISPONIBLE → DISPONIBLE (y RETIRADO, reservado para la etapa en línea). El que cayó o se fue **no vuelve en la misma incursión**; al cerrarla vuelve a estar para la próxima. **No hay muerte permanente.**
- **Cerrar una incursión se puede repetir** sin que cuente dos veces, y otro resultado con el mismo número se rechaza. Los estados no se guardan: si el juego se cierra de golpe, nadie queda tomado y esa incursión no cuenta.
- **El archivo** (47 KB) se escribe al lado y se cambia al final; el anterior queda de respaldo.
- **Es local.** No está mezclado con el ranking del servidor.

### Actividades
`saqueo` · `armarse` (va a donde hay armas) · `golpe` (caja fuerte, cajero, joyería) · `patrulla` · `disputa` (va a un lugar donde otro grupo tiene lo suyo) · `salir`. Cada una tiene lugar, límite de tiempo y resultado («logrado», «en vano», «con bajas»,
«no había nadie», «lo dejó», «no pudo»…). La que sigue sale de cómo es el que manda, de lo que le falta y de cómo le fue. Una pelea la corta; si salen enteros, a veces la retoman. Lo que ya abrieron otros **no lo saben**: por eso muchas terminan «en vano».

### Cruces y ritmo
Cada 22 a 42 s, a lo sumo **un** grupo libre se va a un **lugar**: donde otro grupo fue a hacer lo suyo, a la franja caliente, o al último sitio donde alguien te notó. No se le dice quién hay ni dónde. Llega por las escaleras y las puertas de siempre; si no hay nadie, no hay nadie.
No se saca a un grupo que está entrando a un cuarto, ni al que hace menos de un minuto que empezó lo suyo.

**Tu posición no se usa para mandar a nadie.** Lo único tuyo que se sabe es lo que alguien pudo ver u oír:
- por dónde entraste;
- dónde te vieron;
- dónde hiciste un ruido que alguien oyó (un tiro, medio edificio; un paso, sólo si había gente cerca);
- un mueble que abriste hace menos de cuatro minutos, si alguien pasó al lado: el dato es el mueble, no vos;
- en qué piso paró tu ascensor, si justo había alguien en un hall: el cartel se ve en todos los pisos. **Por la escalera no se entera nadie.**

Se olvida a los 5 minutos. Van de a uno y a lo sumo dos; después, nadie más hasta que te vuelvan a notar.
Tu piso de verdad se mira para lo contrario: después de una pelea tuya, 110 s sin mandar gente ahí ni a los de al lado. Los sucesos corren la voz con el mismo dato, y a los 150 s se les olvida.

### Combate SIMULADO
Las mismas ráfagas, el mismo pulso, las balas del cargador, la recarga y **la misma cuenta de placas y heridas** que con cuerpo (`PROTE.absorbe`, `Injuries`), bala por bala. Lo único que no hay es el rayo: si pega sale de una cuenta (`_da_en`) **ajustada a tiros medidos con cuerpos**.
El herido sangra, se cura, se retira o cae; el cuerpo queda con lo suyo y lo pueden revisar otros. Un combate se anota una sola vez por par de grupos (`director.combates`, con `sim`). Si llega el jugador, sigue con balas de verdad desde donde estaba.

### Agenda
Al que está lejos se lo calcula cuando le toca: a un piso o menos, 8 veces por segundo; peleando o escapando, 4; alerta, 2,5; con las manos en algo, justo cuando termina; tranquilo, 1. Hay un tope de 1,5 milésimas por cuadro; lo que no entra, al siguiente. Un tiro o un golpe adelanta el turno.

### Gente que llega
Cuando quedan lugares (murieron o se fueron), el Director llama a un grupo del padrón, de a una persona por segundo, y entra por una boca del edificio donde no estás. Nunca hay más cuerpos que al empezar. Si no queda nadie disponible, no entra nadie y se anota.

## 3. Resultados
Todo **en el contenedor**; los milisegundos son de esa máquina, no del teléfono.

### Lo que cuesta (`tests/director_costo.tscn`, contrato 5, promedio de 2 pasadas de 8 a 12 s)
Cada casilla es antes → después, en milésimas por cuadro.

| Con cuerpo | Lejos | Los lejanos | Toda la IA | Cuadro entero | Memoria, MB |
|---|---|---|---|---|---|
| 0 | 15 | 0,52 → 0,06 | 0,69 → 0,20 | 2,7 → 2,0 | 485 → 488 |
| 1 | 14 | 0,47 → 0,05 | 0,69 → 0,37 | 2,8 → 2,4 | 478 → 488 |
| 2 | 13 | 0,46 → 0,04 | 0,79 → 0,36 | 3,8 → 3,4 | 487 → 499 |
| 3 | 12 | 0,42 → 0,05 | 0,80 → 0,46 | 3,8 → 3,2 | 487 → 492 |
| 4 | 11 | 0,42 → 0,03 | 0,92 → 0,60 | 4,4 → 4,1 | 481 → 498 |
| 6 | 9 | 0,29 → 0,05 | 0,89 → 0,77 | 5,1 → 5,1 | 498 → 490 |
| 0 | 10 | 0,34 → 0,03 | 0,43 → 0,11 | 2,2 → 1,8 | 456 → 460 |
| 0 | 25 | 0,83 → 0,09 | 1,12 → 0,38 | 3,3 → 2,2 | 522 → 512 |
| 0 | 50 | 1,62 → 0,28 | 2,38 → 1,02 | 5,5 → 3,4 | 603 → 568 |
| 0 | 100 | 1,63 → 0,57 | 3,06 → 2,38 | 6,6 → 5,7 | 680 → 664 |

- Los que están lejos cuestan entre 6 y 14 veces menos con hasta 15; con 100, tres veces menos.
- Con 6 cuerpos cerca el cuadro queda igual: ahí manda el cuerpo, no la cuenta.
- En esta prueba los 100 tienen cuerpo creado (dormido), por eso sube la memoria. Una ficha del padrón no tiene cuerpo: 180 fichas ocupan 47 KB en el disco.

### Una incursión entera (`tests/director_mide.tscn`, 9 incursiones de 28 a 34 minutos con las mismas semillas)
El jugador de la prueba no dispara primero: en 3 espera quieto en la entrada y en 6 revisa todo un piso antes de pasar al otro. Estas 9 se midieron antes de sumar la pista de los muebles abiertos; las 6 de más abajo, con todo.

| Promedio (mínimo a máximo) | 0.99.32 | Con el Director |
|---|---|---|
| Personas distintas | 48 (36 a 57) | 47 (34 a 62) |
| Salieron con lo suyo | 12 (4 a 16) | 10 (7 a 14) |
| Caídos (cuenta aproximada, la misma en las dos) | 26 (20 a 31) | 25 (11 a 37) |
| Pares de grupos que se cruzaron | 27 (21 a 33) | 28 (14 a 48) |
| Segundos con alguien peleando | 158 (103 a 243) | 104 (40 a 147) |
| Vivos adentro a la vez | 10,4 | 12,0 |
| Se curan / se retiran heridos | 83 / 71 | 22 / 39 |
| **Grupos que se cruzaron con el jugador** | 6 (2 a 13) | 3 (0 a 11) |
| **Rato más largo sin cruzarse con nadie** | 12 min (6 a 20) | 21 min (6 a 34) |
| Cuadro normal / p95 | 5,6 / 8,2 ms | 3,7 / 6,2 ms |

- **Combates entre rivales:** 33 por incursión, 30 de ellos por cuentas; en 7 no murió nadie. Las peleas lejanas son más cortas y se curan menos que antes: antes se tiraban un dado de daño chico muchas veces; ahora cada bala cuenta.
- **Actividades terminadas:** 1129 en las 9 incursiones. Los golpes salen bien 6 de cada 10 veces; armarse, casi nunca (4 %); a la mitad de los saqueos los corta el Director para mandarlos a otro lado; de las disputas, en 1 de cada 4 no había nadie.
- **Gente que llegó con la incursión empezada:** 24 grupos por incursión. Nunca se agotó el padrón: terminó con 78 fichas de promedio.
- **Costo de los lejanos:** 20 turnos por segundo, 0,30 ms cada uno; 5,7 ms por segundo de juego.

**Se cruzan menos con vos, y es a propósito.** Antes el ritmo mandaba gente a donde estabas de verdad y eso tapaba los silencios.

Con un jugador que recorre más (tres muebles por piso, 25 minutos, 6 incursiones por versión): antes 2, 3, 5, 5, 16 y 17 cruces; ahora 0, 2, 2, 3, 5 y 7. **Más o menos la mitad.**
Si te quedás quieto y callado, puede no aparecer nadie: en las 3 incursiones de espera, 0, 0 y 1 (antes 2, 2 y 7).

### El combate simulado contra el de verdad (`tests/duelo.tscn`, uno contra uno; gana el primero / no cae nadie / cuánto dura la mitad)
| Duelo | Con cuerpos | Por cuentas |
|---|---|---|
| Iguales, 4 m | 58 % / 2 % / 2,1 s | 39 a 56 % / 4 % / 2,2 s |
| Iguales, 9 m | 56 % / 7 % / 2,4 s | 49 % / 9 % / 2,4 s |
| Iguales, 16 m | 33 a 44 % / 5 a 36 % / 4,1 s | 46 % / 30 % / 3,8 s |
| Puntería 9 contra 2, 9 m | 47 a 57 % / — / 2,3 s | 45 a 63 % / — / 1,6 a 2,8 s |
| Fusil contra pistola, 9 m | 86 a 92 % / 34 a 46 % / 3,1 s | 76 a 87 % / 22 % / 2,6 s |
| Buen chaleco contra nada, 9 m | 89 a 100 % / 10 % / 2,3 s | 85 a 95 % / 3 % / 1,8 s |
| Escopeta contra subfusil, 4 m | 43 a 64 % / 7 % / 3,8 a 5,3 s | 65 % / 22 % / 5,0 s |
| Escopeta contra pistola, 4 m | 35 % / 6 % / 3,3 s | 44 % / 13 % / 2,4 s |
| Dos pistolas, 6 m | 50 % / 0 % / 4,0 s | 61 % / 13 % / 2,2 s |

Quién gana coincide; lo que dura, bastante, menos con pistolas (con cuerpos tardan casi el doble).

### Pruebas de aceptación
| | Qué se pidió | Estado | Cómo se probó |
|---|---|---|---|
| A · B · C · X | La misma persona al pasar de cuentas a cuerpo y al revés, con su vida, heridas y balas | Probado | `director` |
| D · U | Se mueven y se encuentran por escaleras, puertas y pasos de verdad | Probado | `director` (a lo sumo a 0,11 m del camino) |
| E | Peleando con vos no desaparece | Probado | `director` |
| F | Puede haber pisos vacíos | Probado | `director` |
| G · Y | El cuerpo deja su arma y lo que llevaba, nada más, y se puede revisar | Probado | `director`, `saqueo` |
| H · I | El que cayó no vuelve en esa incursión y sí en la siguiente | Probado | `director` |
| J | Nadie reservado dos veces | Probado con el padrón local; entre jugadores: pendiente (servidor) | `director` |
| K | Sin nadie disponible, no inventa gente y la incursión sigue | Probado | `director` |
| L | Sin conexión sigue igual | Probado: el Director no usa la red | — |
| M · N | Cerrar dos veces no cuenta dos veces; nada se duplica | Probado | `director` |
| O | Uno lejos cuesta menos que uno con cuerpo | Probado | `director_costo` |
| P | Partidas rápidas sin cambios | Probado | sus archivos no cambiaron; `rapidas`, `modos`, `run_tests` |
| Q | La memoria de la fase 1 funciona | Probado | `memoria_ia`, 36 bien, 0 fallas |
| R | Ranking único | Pendiente (servidor) | — |
| S | BLACK VEIL sin tocar | Probado: ningún archivo ni proyecto suyo se modificó | — |
| T | Termina una cosa y sigue con otra | Probado | `director`, `director_mide` |
| V | No todos los cruces terminan a los tiros ni con muertos | Probado | `director_mide`: de unos 33 combates por incursión, en 7 no murió nadie |
| W | Peleas simuladas con consecuencias | Probado contra duelos con cuerpos, con los límites de la tabla de arriba | `duelo`, `director` |
| Z · AA | Entra gente nueva sin repetir ni sumar cuerpos, y no sin parar | Probado | `director` |
| AB | Reparte, no fabrica hechos | Probado: ni disparos falsos, ni gente que aparece al lado, ni objetos creados | `director` |

### Otras pruebas
- `run_tests`: 24 pruebas, 0 fallas. `director`: 71 comprobaciones, 0 fallas. `memoria_ia`: 36, 0 fallas. `sucesos`, `saqueo`, `encargos`, `grados`, `llevar`, `autos`, `salidas`, `incursion`, `rapidas` y `modos`: 0 fallas.
- `escuadras` **es inestable desde antes**: con 12 semillas da 17 fallas en la 0.99.32 y 14 con el Director (entrar en equipo a veces no arranca). No es de esta ronda y queda anotado.
- Apagando cada parte por separado, y las tres juntas: 500 s de incursión sin errores en los cuatro casos.

## 4. Compatibilidad con la IA que había
- `bot_tactico.gd`, `memoria.gd`, `riesgo.gd`, `escuadra.gd`, `equipado.gd`, `rivales.gd` y `partida.gd`: **sin una línea cambiada**. Las partidas rápidas usan ésos.
- La memoria de la FASE 1 funciona igual en los dos niveles (`tests/memoria_ia.tscn`).
- `riesgo.gd` sigue decidiendo cuándo conviene irse; el Director sólo lo lee.
- AJUSTES › MEDIR no usa el padrón (gente armada con semillas fijas, para que dos pasadas se puedan comparar) y sí la agenda.
- Los scripts que van dentro del APK no se tocaron (`tools/closure.py --sig` igual): se actualiza solo.

## 5. Cómo se apaga
Arriba de `systems/modes/director.gd`; cada una por separado:

| Constante | En `false` |
|---|---|
| `CON_PADRON` | gente nueva en cada incursión, como antes; el archivo queda como está |
| `CON_ACTIVIDADES` | cada grupo sube de piso al azar cuando termina, como antes |
| `CON_AGENDA` | los lejanos se calculan en todos los cuadros, como antes |

**Volver atrás del todo:** la versión anterior es la etiqueta de git `respaldo-antes-del-director` (commit `195223c`, la publicada v546): `git revert` de los commits del Director y publicar. `user://padron.json` sobra y no molesta: la versión vieja no lo lee. No hay nada que deshacer en el servidor.

## 6. Limitaciones
- **Te cruzás con la mitad de gente que antes**, sobre todo si jugás callado: ya no saben dónde estás. Si se siente vacío, se corrige con más gente o cruces más seguidos (`CADA`, `RASTRO` y `_van` en `director.gd`), no volviendo a pasarles tu lugar.
- **Sin probar en el Z2356.** Todo lo de arriba es del contenedor. Cuántos rivales aguanta el teléfono sólo lo dice el teléfono.
- En las peleas simuladas no hay granadas ni humo, y nadie se mueve para rodear.
- El ajuste de los tiros se midió con fusil, subfusil, escopeta y pistola, de 4 a 16 m, uno contra uno. Más lejos o con otras armas es la misma cuenta, sin medir.
- **La mejor puntería pesa poco entre rivales.** Con cuerpos, uno de 9 le gana a uno de 2 sólo la mitad de las veces: la bala sale del caño y no del ojo, y con un arma larga pasa unos 20 cm al costado de donde apuntan. Es de antes y afecta también cuando te tiran a vos.
  Corregirlo los haría más peligrosos, así que **no se tocó**: lo decide el dueño.
- El padrón es de cada teléfono. Borrar los datos del juego lo borra.

## 7. Lo que sigue
### FASE 2 · pizarrón de escuadra (autorizada después de validar la FASE 1 en el teléfono; NO hecha)
Corrige D3: hoy un compañero se entera de todo al instante. Falta: avisos con demora, con incertidumbre, con quién lo dijo y con límite de distancia; nada de telepatía.
**Cómo encaja:** va adentro de `escuadra.gd` y `memoria.gd`, entre los compañeros. El Director no interviene: le habla sólo al que manda (`sigue`, `soplo`) y el que manda se lo pasa a los suyos por el pizarrón. Dos lugares a revisar cuando se haga: `esc.jefe()` en `_actividad` (el cambio de actividad tendría que llegarles con demora)
y `esc.retirada` en `herido_lejos`. El pizarrón tiene que andar igual con `tick` y con `lejos`.
### Supabase: reservas y ranking mundial (NO hecho; lo que ya hay: `docs/ONLINE.md`)
Auditado sin cambiar nada (30/12/2026).

**Lo que ya existe y sirve:** proyecto propio, sesión anónima, tablas `profiles`, `rankings` y `matches` con RLS, `submit_result` y `top_players`, las migraciones en `supabase/migrations/` (falta aplicar `20261225…nightfall_dia`) y su prueba (`tools/online/sql_test.sh`).

**Lo que lo frena:** el proyecto está **pausado y hoy no se puede reactivar gratis**. El plan gratis permite 2 proyectos activos, contados en todas las organizaciones donde la persona es dueña o administradora, y los dos lugares los usa BLACK VEIL, que no se toca.
Los pausados no cuentan y se pueden restaurar durante un tiempo: la guía actual dice hasta 1 año y un aviso de 2024 decía 90 días; como se creó el 2/12/2026, entra en los dos. Además, un proyecto gratis se pausa solo tras una semana sin uso.
Fuentes: [pausa de proyectos](https://supabase.com/docs/guides/platform/free-project-pausing), [cómo se cobra](https://supabase.com/docs/guides/platform/billing-on-supabase), [precios](https://supabase.com/pricing).

| Opción | Qué implica |
|---|---|
| Plan Pro en la organización | Desde 25 dólares por mes, y cada proyecto activo suma su máquina (unos 10; vienen 10 de crédito). **Los proyectos de BLACK VEIL de esa organización pasarían también a pagos:** no se tocan sus datos, pero sí la cuenta |
| Otra organización paga sólo para este juego | Unos 25 dólares por mes, sin que BLACK VEIL se entere. Hay que mover el proyecto pausado o crear uno nuevo con las mismas migraciones |
| Una cuenta de Supabase distinta para este juego | Gratis, con sus propios 2 lugares. Proyecto nuevo: se corren las migraciones y cambia la dirección en `data/online.json` |
| Seguir sin servidor | Gratis. El padrón queda en cada teléfono y no hay ranking mundial |

**Lo que habría que escribir después**, sobre lo que ya hay: una tabla de rivales con el mismo número y campos que el padrón; reservar con `FOR UPDATE SKIP LOCKED`, número de incursión, vencimiento y testigo; cierre que se pueda repetir; y **un solo ranking** de personas y rivales con una marca de cuál es cuál. Todo por funciones con `auth.uid()`, RLS y `search_path` fijo; nunca la clave de servicio en el juego.
Sin conexión, el juego sigue con el padrón local. **Ninguna migración nueva se escribió ni se corrió.**

## 8. Entrega
| Archivo | | Por qué |
|---|---|---|
| `systems/ai/padron.gd` | nuevo | identidad, nivel, experiencia, historial y reservas |
| `systems/modes/director.gd` | reemplaza a `ritmo.gd` | el ritmo ya decidía dos cosas (barrio caliente y a quién mandar); se amplió en vez de sumar un segundo director |
| `systems/ai/bot_humano.gd` | modificado | actividades, cuentas por turnos y tiroteo lejano con arma, balas y placas |
| `systems/modes/incursion.gd` | modificado | reserva y cierre del padrón, relevos por el Director, cuerpos prestados sanos |
| `systems/modes/sucesos.gd` | modificado | la voz corría con tu posición real; ahora con el último lugar donde te notaron |
| `systems/torre/ascensor.gd`, `torre_map.gd` | modificados | avisan a qué piso llegó el ascensor y con quién |
| `systems/torre/mundo_map.gd` | comentario | nombraba a `ritmo.gd` |
| `systems/ui/hud_incursion.gd`, `informe_muerte.gd` | modificados | al morir: nivel del rival y si ya se habían cruzado |
| `systems/ui/preparar_incursion.gd` | corregido | EQUIPO PRESTADO no abría (defecto anterior) |
| `tests/director`, `duelo`, `director_mide`, `director_costo` | nuevos | las pruebas y mediciones de la sección 3 |
| `tests/encargos`, `ia_limites`, `incursion`, `medir_ia` | modificados | leen al Director en lugar del ritmo; `encargos` toca EQUIPO PRESTADO |
| `tests/salidas` | corregida | a veces ponía al rival en el andén de enfrente y el tren se iba antes de que llegara (pasaba también en la 0.99.32) |

| Parte | Estado |
|---|---|
| Padrón, identidad, nivel, K/D, historial | Implementado y probado (local) |
| Actividades encadenadas, cruces, ritmo | Implementado y probado |
| Combate simulado con consecuencias | Implementado y probado contra duelos con cuerpos; sin granadas ni rodeos |
| Agenda de los lejanos | Implementado y probado |
| Plantel que crece durante la incursión | Implementado y probado |
| Rendimiento en el teléfono | **Pendiente:** falta medir en el Z2356 |
| FASE 2, pizarrón de escuadra | Pendiente (sección 7) |
| Migraciones SQL y configuración de Supabase | **Ninguna.** Bloqueado por infraestructura (sección 7) |
| Reserva entre jugadores y ranking mundial | Pendiente, depende de lo anterior |
