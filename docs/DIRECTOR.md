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
@@RESULTADOS@@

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
