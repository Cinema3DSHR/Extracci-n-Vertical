# Evolución de la IA de los rivales · FASE 0: auditoría, medición y diagnóstico

29/12/2026, sobre la 0.99.30. **Ningún rival se comporta distinto después de esta fase**: sólo se agregó el reloj, las pruebas y este documento. Cómo juegan hoy, explicado para leer de corrido: `docs/IA_ENEMIGOS.md`.

Cómo leer las cifras: **[código]** = sale de leerlo · **[contenedor]** = medido en la computadora de la sesión, sirve para comparar versiones entre sí · **[Z2356]** = medido en el teléfono. Las del Z2356 llegaron después de escribir el resto y están en §6 bis.

## Lo principal, en cinco líneas
1. La base es buena y se queda: grupos con jefe, cuenta del riesgo, retirada, emboscadas, puertas, saqueo y ritmo ya existen. No hace falta reescribir nada.
2. Lo que más se nota como «máquina» no es que piensen poco: es que **saben de más** (ocho filtraciones comprobadas con prueba) y **recuerdan de menos** (un solo ruido, sin hora ni confianza).
3. **Casi no buscan:** de 44 veces que perdieron a alguien de vista, revisaron otro cuarto una sola vez; 21 veces lo primero fue irse. [contenedor]
4. Pensar es barato (alrededor de 1 ms por cuadro con 18 rivales), pero **la primera vez que alguien cruza un sector grande hay un tirón** de hasta 34 ms. Se arregla sin tocar la IA (§4, D9). [contenedor]
5. Orden recomendado: fase 1 (memoria) antes que nada; las demás se apoyan en ella.

## 1. Arquitectura actual [código]
```
partida.gd (rápidas) ── usa ──> bot_tactico.gd ──> nav_mapa.gd
     ▲ hereda                        ▲ hereda
incursion.gd (extracción) ─ usa ─> bot_humano.gd ──> torre_nav.gd (30 niveles)
     │                               ├─ escuadra.gd   grupo de 1 a 4, jefe, estilo
     ├─ ritmo.gd                     ├─ riesgo.gd     ¿me conviene pelear?
     ├─ sucesos.gd                   ├─ salas.gd      cómo se entra y por dónde escapó
     └─ rivales.gd (quiénes son, user://rivales.json)  └─ equipado.gd   qué trae y qué le falta
```
- **Dos maneras de vivir.** Con cuerpo (`tick`, a menos de 13 m, a la vista o tirándote; hasta 7 a la vez) y simulado (`lejos`: camina la ruta y pelea con cuentas). Cambia `incursion._lod`, cada 0,2 s.
- **Piensan por turnos:** cada 0,16 a 0,24 s con cuerpo y 0,3 a 0,42 s simulados, y no más de dos o tres por cuadro (`hay_turno`).
- **Un pensamiento** (`bot_humano._pensar`): mira → si pelea, `_peleando` → si no, `_que_hago`, una lista fija de prioridades → `_hacer`. El oído entra aparte (`oir_de`) y puede cortar lo que hacía.
- El jugador también tiene una de estas cabezas (`yo`), apagada: sirve para que los demás lo traten como a uno más y para las pruebas.

## 2. Lo que se reutiliza
| Pieza | Para qué fase |
|---|---|
| `riesgo.gd` (chance de ganar y corte por personalidad) | 3: es la primera «utilidad» ya hecha |
| `escuadra.gd` (jefe, contacto, apilar, entrar, emboscar, retirada) | 2 y 5 |
| `salas.gd › escape` (por dónde pudo salir) | 4: ya da los candidatos; falta puntuarlos y repartirlos |
| `ritmo.gd` (calma, un grupo por vez, frecuencia) | 6: es el Director; falta que mida tensión y deje de pasar el lugar real |
| `rivales.gd` (ocho personalidades con rasgos de 0 a 1; `user://rivales.json`) | 3 y 7: no se crean personalidades nuevas |
| `hay_turno` (reparto por cuadro) | todas: lo nuevo entra ahí, no en cada cuadro |
| `medir_partidas`, `incursion`, `escuadras`, `grados`, `saqueo`, `tirones` (pruebas) | control de que no se rompe nada |

## 3. Lo que está a medias
- **Memoria:** `ult` (último lugar del blanco), `_oido` (un ruido) y `_vistas` (cuartos revisados). Sin hora, sin confianza, sin de dónde salió.
- **Pérdida de contacto:** persigue, rodea, acecha o se va; después olvida de golpe, a los 6 s en las rápidas y a los 9 s en la extracción.
- **Grupo:** los papeles se dan una vez por contacto según el estilo. Si cae el que entraba, nadie toma su lugar.
- **Aprendizaje:** `rivales.gd` sabe qué clase de rival te mata, no cómo jugás.
- **Director:** hay calma y frecuencia, no hay medida de tensión.

## 4. Problemas de diseño
Los marcados con ● los comprueba `tests/ia_limites.tscn` (los ocho salen «PENDIENTE» en 6 de 6 corridas con semillas distintas).

**Saben de más**
- **D1 ●** La cuenta del riesgo usa el lugar, la mirada y el arma reales del que ya no ven, hasta 9 s (`bot_humano._medir` → `riesgo.chance`). En la prueba, la chance pasa de 0,16 a 0,36 sólo porque el otro se dio vuelta sin que nadie lo viera.
- **D2 ●** Saben para dónde corre el que perdieron de vista: leen su velocidad 0,7 s después (`_peleando`, `_huia`). También se cubren del lugar real y no del recordado (`buscar_cobertura(pos(), blanco.pos())`, en las dos cabezas).
- **D3 ●** El compañero recibe el lugar exacto, en el acto y como si lo hubiera visto él (`escuadra.contacto` → `apoyar`; en las rápidas, `partida.avisar`).
- **D4 ●** El ritmo manda grupos a tu lugar real con ±5 m: la mitad de las veces, a unos 4 m de vos. `sucesos.gd` hace lo mismo con ±6 m cuando cargás mucho. Es lo que tu orden prohíbe al Director. **Cerrado en la 0.99.33** (`docs/DIRECTOR.md`).
- **D5 ●** Saben qué muebles vaciaron otros sin haber ido (`_elegir_mueble`, `c.hecho`).

**Recuerdan y reaccionan de menos**
- **D6 ●** Un ruido nuevo borra el anterior.
- **D7 ●** Después de decidir por un ruido no vuelven a decidir por 6 a 12 s, aunque suene un tiro a dos metros: 40 de 40 veces.
- **D8 ●** Un rival con cuerpo que recibe un tiro **no se entera**: si la placa frenó la bala le tiembla el arma (`dolio`), pero no queda alerta ni sabe de qué lado vino. Con silenciador, que se oye a un tercio de la distancia, se le puede tirar de lejos y sigue en lo suyo. (El simulado sí reacciona, y con tu lugar exacto: `herido_lejos`.)

**Rendimiento y errores encontrados de paso**
- **D9 Tirón al cruzar un sector por primera vez.** El costo de cada tramo se calcula cuando alguien lo pide: 24 ms el peor sector (galería oeste), 75 ms los 106 juntos; en partida se vieron 19, 24 y 34 ms de golpe [contenedor]. `torre_nav.medir()` ya existe para hacerlo antes, pero **nadie la llama**.
- **D10 El octavo rival apunta mejor.** Pasados los 7 con cuerpo, los demás te tiran por `lejos()`, que no aplica el error extra contra el jugador, ni el del movimiento, ni el encandilado. [código]
- **D11** Nunca se quedan sin balas: con la reserva en cero se les pone seis cargadores (`bot_tactico.tick`), y los simulados no gastan. [código]
- **D12** Las decisiones son una lista fija: con lo mismo adelante, siempre gana el mismo renglón. Sólo `oir_de` elige con pesos.

## 5. Dependencias y riesgos
- **`bot_tactico.gd` lo usan las partidas rápidas tal cual.** Todo lo nuevo va en `bot_humano.gd` o en archivos nuevos. Sólo D10 obliga a tocarlo.
- Leen datos de los bots desde afuera (`ve`, `blanco`, `perdido_t`, `plan`, `alerta`, `_oido`): `partida`, `incursion`, `salidas`, `sucesos`, `ritmo`, `medallas`, `hud_incursion`, `especialidades`, `c90_actor`, `medir` y ocho pruebas. **No se renombran**: la memoria nueva los alimenta.
- **Archivos congelados en la APK** (`tools/closure.py --list`): ninguno es de la IA. `actor.gd` sí, así que D8 se engancha desde `damaged` y no ahí. Con eso todas las fases se bajan solas, sin APK nueva.
- **Riesgo principal: que dejen de encontrarte.** Hoy parte de la acción viene de las filtraciones. Al sacarlas hay que compensar con mejor búsqueda, no con trampa; por eso las filtraciones se cierran de a una y se miran los encuentros por partida.
- **Rivales más tontos en lugar de más humanos:** se controla con el `temple` y con partidas simuladas entre versiones.
- **Memoria y basura:** recuerdos con tope fijo por rival, sin crear nodos ni leer archivos en partida.
- Las corridas no son idénticas ni con la misma semilla (la carga del mapa depende del reloj): la misma dio 0,96 y 0,87 ms de media. **Diferencias de menos del 15 % no dicen nada**; se comparan tres semillas.

## 6. Mediciones de partida [contenedor]
60 s de partida por escenario, 60 cuadros por segundo simulados, sin dibujar. Datos: `tests/base/ia_fase0.jsonl`. Milésimas por cuadro.

| Escenario | rivales | con cuerpo (media) | IA p50 | IA p95 | IA peor | cuadro p95 |
|---|---|---|---|---|---|---|
| Extracción, 18, tres grupos encima (3 semillas) | 18 | 2,3 a 5,6 | 0,97 a 1,18 | 1,9 a 2,3 | 10,9 a 26,3 | 7,9 a 10,7 |
| Extracción, 18, todos lejos (3 semillas) | 18 | 0 | 0,67 a 0,81 | 1,3 a 1,7 | 14,3 a 34,2 | 4,1 a 5,6 |
| Extracción, 9, todos lejos | 9 | 0 | 0,22 | 0,55 | 6,4 | 3,4 |
| Rápida, duelo 5 contra 5, banco | 9 | 5,7 | 0,18 | 0,44 | 4,9 | 8,4 |
| Rápida, conquista 6 contra 6, laboratorio | 11 | 4,8 | 0,22 | 0,46 | 2,9 | 7,4 |

- **En qué se va** (18 encima, medias): simular a los lejanos 0,55 a 0,63 · mover a los cercanos 0,15 a 0,33 · mirar 0,12 a 0,19 · decidir 0,08 a 0,10 · caminos 0,06 a 0,11 · oír 0,04 a 0,05 · grupo menos de 0,01. Lo peor de cada corrida es casi siempre un camino (D9).
- **Cuentas por segundo** (18 encima): 45 a 76 consultas de vista, 3 a 4 caminos, 354 a 576 ruidos repartidos.
- **Memoria del juego** (pico, sin texturas de video): 476 a 562 MB en extracción, 223 a 389 MB en rápidas. Es la de todo el juego, no la de la IA.
- **Perder de vista** (18 encima, 44 casos de más de un segundo): lo primero que hacen es irse 21, perseguir 14, acechar 4, rodear 3, otra cosa 2. Terminan: vio a otro 13, lo dejó 13, lo volvió a ver 12, seguía abierta 6. En esa situación nadie cae, así que exagera los reencuentros.
- **Lo que pesa el reloj:** 1,8 millonésimas de segundo por anotación. Sin `poner()` no corre.
- **Lo que no se midió:** en las rápidas no se cuentan los rayos de vista (sólo las miradas); la escuadra se mide por sus maniobras, no por cada consulta.

## 6 bis. Mediciones de partida [Z2356]
AJUSTES › MEDIR, versión 0.99.31, imagen a 2400×1080. Milésimas por cuadro.

| Escenario | IA p50 | IA p95 | IA peor | cuadros por segundo |
|---|---|---|---|---|
| En lo suyo: 0 cerca, 12 lejos | 1,6 | 5,4 | 10,2 | 60,2 |
| Encima: 6 cerca, 10 lejos | 12,4 | 21,2 | 28,6 | 15,2 |

- **Encima, por partes (media):** mover los cuerpos 6,48 · decidir 2,00 · simular a los lejanos 1,51 · mirar 1,37 · caminos 1,20 · oír 0,62 · grupo 0,04. En lo suyo: lejanos 1,40, decidir 0,50.
- **La IA no es lo que baja a 15:** cada cuadro tarda unas 66 milésimas y la IA usa 12,4. Además a 15 cuadros la física corre cuatro veces por cuadro, así que «mover los cuerpos» sale cuatro veces más caro que a 60.
- **Los mapas, solos:** promedio 50,6 cuadros por segundo (antes 43,3); galería 43,8, oficinas 45,8, estación 60,1; el peor tirón, 35 milésimas.

## 7. Mejoras necesarias y opcionales
**Necesarias:** D1 a D8 (dejar de saber de más, recordar, reaccionar al tiro), búsqueda en serio al perder a alguien, y los dos arreglos chicos D9 y D10.

**Opcionales:** papeles que se reasignan, aprendizaje de costumbres, balas que se acaban (D11), y que los rivales de las rápidas también se asomen y tiren granadas.

**No recomiendo:** GOAP. Busca planes en cada cambio, cuesta procesador y es difícil saber por qué hizo algo. Un HTN chico (tres o cuatro recetas fijas: limpiar cuarto, emboscar, rescatar, extraer) da lo mismo con costo conocido, y `escuadra.gd` ya se le parece. Se decide en la fase 8, midiendo.

## 8. Propuesta por fases
Cada una se aprueba por separado. Todas llevan un interruptor en el código para volver a lo de antes, y se comparan con `tools/ia/comparar.py`.

| Fase | Qué cambia | Archivos | Se aprueba si |
|---|---|---|---|
| **0 bis** (chica, opcional) | D9: calcular los tramos mientras carga la partida. D10: mismo error contra vos para todos | `incursion.gd`, `bot_tactico.gd` | el peor cuadro de IA baja a menos de 10 ms [contenedor]; partidas rápidas sin cambios de equilibrio |
| **1 Memoria** | Lista corta de recuerdos {tipo, lugar, confianza, hora, fuente, testigo}; la confianza se calcula por edad y no se vuelve a multiplicar. Cierra D1, D2, D6, D8 | nuevo `systems/ai/memoria.gd`; `bot_humano.gd` | esos cuatro puntos de `ia_limites` pasan a «YA ESTÁ»; IA p95 +15 % como mucho |
| **2 Pizarrón del grupo** | Los avisos viajan con demora, error y quién lo dijo; hay que estar cerca. Cierra D3 | nuevo `pizarron.gd`; `escuadra.gd` | prueba C; nadie sabe algo que ningún compañero vio u oyó |
| **3 Decidir por utilidad** | Reemplaza la lista fija por puntajes con los rasgos de siempre. Cierra D5, D7, D12 | nuevo `utilidad.gd`; `bot_humano.gd` | pruebas B, F y G; las ocho personalidades se distinguen en los números |
| **4 Buscar por hipótesis** | Dónde puede estar, con qué chance, y se reparten los cuartos | `salas.gd`, `bot_humano.gd`, `pizarron.gd` | pruebas A y D; más de un cuarto revisado por búsqueda, sin usar el lugar real |
| **5 Papeles que cambian** | Si cae uno, otro toma su tarea | `escuadra.gd` | prueba E y `tests/escuadras` |
| **6 Director** | `ritmo.gd` mide tensión y da zonas, nunca tu lugar. Cierra D4 | `ritmo.gd`, `sucesos.gd` | el punto 6 de `ia_limites`; encuentros por partida parecidos a hoy |
| **7 Costumbres** | Aprende por dónde solés ir, con tope 1,5× y olvido | `rivales.gd`, `memoria.gd` | prueba H |
| **8 HTN chico y limpieza** | Sólo si mide mejor que lo anterior | a definir | prueba I en el Z2356 |

**Pruebas obligatorias de la orden, hoy:** A contacto perdido y I rendimiento → `medir_ia` · B ruido, C aviso → `ia_limites` · E emboscada, F inferioridad → parte en `escuadras` y `grados` · J compatibilidad → `run_tests` y `medir_partidas` · **sin prueba todavía:** D búsqueda en grupo, G saqueo bajo amenaza, H aprendizaje (se escriben antes de su fase).

## 9. Lo que se agregó en esta fase
| Archivo | Qué es |
|---|---|
| `systems/ai/medidor.gd` | El reloj: hereda de las cabezas de hoy y sólo cuenta el tiempo. En una partida normal no se usa |
| `systems/core/medir.gd` | MEDIR suma «LO QUE PIENSAN LOS RIVALES»: 20 s cada uno en lo suyo y 20 s con tres grupos encima |
| `tests/medir_ia.tscn`, `tests/base/ia_fase0.jsonl`, `tools/ia/comparar.py` | Línea de base y comparación antes / después |
| `tests/ia_limites.tscn` | Las ocho situaciones de §4 |

Volver atrás: borrar esos archivos y deshacer el cambio de `medir.gd`. Nada más depende de ellos.

## 10. Para aprobar la FASE 0
| | Estado |
|---|---|
| Código auditado y dependencias verificadas | Hecho |
| Instrumentación | Implementada, compilada y probada en el contenedor |
| Línea de base de rendimiento y de comportamiento | Medida en el contenedor |
| Pruebas del proyecto | Ver `docs/CHANGELOG.md`, 0.99.31 |
| **Cifras en el Z2356** | Medidas por el dueño el 29/12/2026 (§6 bis) |
