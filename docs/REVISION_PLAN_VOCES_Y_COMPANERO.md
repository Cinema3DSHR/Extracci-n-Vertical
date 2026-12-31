# Revisión del plan de voces, Alex y mercenarios

31/12/2026. **No se tocó el juego ni se gastó un crédito.** Lo que sigue sale de mirar los archivos y el código, no de los documentos. Lo que dijiste vos en el chat manda sobre los textos pegados cuando no coinciden.

## 1. Resumen

- Están los **291 audios**, todos sanos. **65 no suenan nunca** y se pueden usar ya, sin pagar.
- Casi todo lo que pedís se hace ampliando lo que existe. No hace falta ningún sistema nuevo.
- **Las voces argentinas no hay que comprarlas:** uno de los tres mercenarios ya es una voz argentina, a la que le hicimos leer texto de España.
- Los avisos de lugar armados con trozos salen **diez veces más baratos** que grabados enteros.
- Todo lo nuevo cuesta unos **1.750 créditos**. En tu cuenta quedan unos **120.000**. Los 630 eran el tope que me habías dado, no el saldo.

### Decidido, no se vuelve a preguntar
| Tema | Decisión |
|---|---|
| Avisos que se repiten | **Trozos de frase (audio 5)** |
| Insultos, gritos, heridos, Alex y Oliver | **Frases enteras (audio 6)** |
| Palabras sueltas y palabras con tono (audios 3 y 4) | Descartadas |
| Contestarle a Alex | Apuntando y moviéndote, sin botones |
| Alex | Nunca tira primero |
| Insultos | Sólo con la alarma dada; también a lo lejos y desde otras habitaciones |
| Empleados de oficina, director nuevo aparte | Afuera |

## 2. Inventario

La lista completa, con texto, duración y volumen, está en `docs/INVENTARIO_VOCES.csv`.

| Personaje | Audios | Suenan | No suenan nunca | Reservados |
|---|---|---|---|---|
| Alex | 156 | 121 | **26** | 9 |
| Oliver | 61 | 26 | **33** | 2 |
| Mercenario A (España) | 20 | 18 | **2** | – |
| Mercenario B (España) | 20 | 18 | **2** | – |
| Mercenario C (voz argentina) | 20 | 18 | **2** | – |
| Bruno | 8 | 5 | – | 3 |
| Dante | 6 | 4 | – | 2 |
| **Total** | **291** | **210** | **65** | **16** |

- Los 16 reservados son la escena de la mesa, que todavía no se hizo.
- No falta ningún archivo y no hay ninguno mudo ni repetido. Sólo «Lo veo», de Oliver, está grabada dos veces.
- Son 10 minutos y medio de voz y pesan 5,9 MB.
- El volumen es parejo dentro de cada personaje. Eso lo medí con un programa; no los escuché uno por uno.

## 3. Lo que se aprovecha gratis

| Audio | Cuándo va a sonar |
|---|---|
| Alex: «Voy por la izquierda», «Tú, derecha. Yo, izquierda» y sus contrarias | Al repartirse los guardias |
| Alex: «Se oyen voces», «Hay alguien detrás» | Puerta con gente |
| Alex: «Listo. Abre», «En posición. Abre» | Cuando ya está del otro lado de la puerta |
| Alex: «A tu izquierda», «A tu derecha», «Detrás de ti» | En pelea, si no viste al que te tira |
| Alex: «Recargo», «Vas justo de balas», avisos de luz y visor | Cuando pasa |
| Oliver: «Lo tengo. A mi disparo», «Espero», «Listo», «Dame un segundo» | Sus respuestas |
| Oliver: «¡Cúbreme!», «Recargo», «Me curo. Vigila», «Limpio», visor | Cuando lo hacés |
| Mercenarios: «¡Rodeadlos!», «¡Cubridme!», «¡Por la derecha!» y tres más | En el tiroteo |

También se recuperan **«Espérame. Vas muy rápido»**, **«Más despacio»** y **«Avanzamos. Despacio»**: están guardadas en el historial.

**De tu lista ya no hace falta grabar:** «¿Lo tienes?» y «Espero por ti» (sirve «Espero»), «¿Cuál quieres?» (sirve «¿Izquierda o derecha?»), «Afloja. Van a oírnos» (sirve «No corras. Te van a oír») ni «Tomo el del fondo».

## 4. Avisos con trozos: un comienzo y un lugar

Cada voz graba una sola vez los lugares y se combinan con cualquier comienzo.

| Comienzo | + Lugar |
|---|---|
| «He visto algo» · «Escuché algo» · «Oí algo» · «Hay alguien» | en la escalera · en el andén · en las cocheras · en el archivo · en las máquinas · en el pasillo · en los muelles · en el ascensor · en el banco · en la sala · en la habitación · en la puerta |

Algunos comienzos ya están pagos: «He oído algo» y «Voy a ver...» (B), «¿Lo has oído?» y «Voy a mirar» (C).

| Para tener lo mismo | Créditos |
|---|---|
| Todo en frases enteras (240 frases) | ≈ 4.100 |
| Con trozos | **≈ 400** |

**Cómo los trato:**
1. Se graban seguidos y con tono de frase, y se cortan en el silencio.
2. Se empareja el volumen y se deja una pausa corta y natural entre los dos.
3. Se arma cada combinación antes, fuera del juego, y se revisa. La que suene mal no entra.
4. El eco y el ambiente los pone el juego según el lugar.

**Un cuidado:** en la prueba del audio 5, el programa que transcribe entendió perfecto 1 de 3; en las otras casi siempre fallaba una sola palabra. Por eso reviso cada una antes de usarla.

**El lugar que dicen es siempre el verdadero**, el del ruido o el de lo que vieron. Así escucharlos te sirve para saber dónde te buscan.

## 5. Frases para grabar enteras

La lista exacta está en `tools/campania/plan/frases_nuevas.json`. Podés sumar o tachar.

**Alex:** «¿Entramos o lo dejamos?» · «¿Izquierda o derecha?» · «Vale. Yo, el otro.» · «Dame un segundo. No lo tengo.» · «Lo tengo. A tu disparo.» · «Vale. Lo dejamos.» · «Te has adelantado. Tuve que improvisar.»

**Alex, opcionales:** «Espera. No llego.» · «Baja el ritmo, Oliver.» · «Voy contigo, pero más despacio.» · «Entro contigo.»

**Oliver:** «Tomo el de la izquierda.» · «Tomo el de la derecha.» · «Entramos.» · «Lo dejamos. Seguimos.»

### Insultos y pelea
| Voz | Insultos | Les tiran o cae uno |
|---|---|---|
| España A | «¡Vete a tomar por culo!» · «¡Hijo de la gran puta!» · «¡Hoy no es tu día de suerte, cabrón!» | «¡Nos están acribillando!» · «¡Han matado al Pelado!» |
| España B | «¡Que te follen!» · «¡Muérete, cabrón!» | «¡Nos ha caído el diablo encima!» · «¡Ha caído uno! ¡Ha caído uno!» · «¡Se han cargado al Chato!» |
| Argentina | «¡La concha de tu madre!» · «¡Andate a la mierda!» · «¡Morite, hijo de puta!» · «¿Qué hacen acá estos hijos de puta?» | «¡Me dieron, la puta madre!» · «¡Nos están cagando a tiros!» · «¡Mataron al Chato!» |
| México | «¡Chinga tu puta madre, cabrón!» · «¡Muérete, vato culero!» · «¡Hoy no es tu día de suerte, cabrón!» · «¡Órale, cabrones, por allá!» | «¡No mames, nos cayó el diablo!» · «¡A la verga, me dieron!» · «¡Nos están acribillando!» · «¡Mataron al Pelado!» |
| Brasil | «¡Filho da puta! ¡Aquí, aquí!» · «¡Morre, desgraçado!» · «¡Vai tomar no cu!» · «¡Vai, vai! ¡Por el otro lado!» | «¡Caralho! ¡Me acertaram!» · «¡Mataram o Pelado!» |
| Chile | «¡Conchetumadre, nos cayeron!» · «¡Muérete, weón culiao!» · «¡Ándate a la chucha!» | «¡Me dieron, weón!» · «¡Nos están acribillando!» · «¡Mataron al Chato!» |

- **«Hoy no es tu día de suerte, cabrón»** sale sólo si te tiene a la vista y cerca: la dice y dispara.
- **Los apodos son de verdad.** Uno es el Pelado (voz argentina) y otro el Chato (voz mexicana). Sólo gritan «Mataron al Pelado» si cayó él. Si cae otro, «Ha caído uno».
- **A lo lejos:** los mismos gritos se oyen apagados desde otra habitación.
- **Freno:** un insulto cada 6 a 10 segundos entre todos. Los heridos y los caídos pueden cortarlo.

### Lo que faltaba en mi plan anterior
A las voces nuevas les había puesto sólo insultos. Un guardia necesita además decir algo cuando oye un ruido, va a mirar, no encuentra nada, ve una puerta abierta o se corta la luz. Sin eso quedaría mudo. Sumé **8 frases cortas por cada voz nueva**.

### Escena del brasileño y charlas
Quedan como en el plan. La charla de cajas va sólo donde haya cajas de verdad.

## 6. Cómo está el juego hoy

| Sistema | Ya hace | Falta |
|---|---|---|
| **Alex: ritmo** | Copia tu velocidad y postura. Si queda a más de 26 m y no lo ves, reaparece atrás tuyo | Avisar a los 6 m y no insistir |
| **Alex: tiro a la vez** | Elige al segundo guardia, busca ángulo y tira 0,1 a 0,3 s después de que cae el tuyo. **Nunca tira primero** | Preguntar, contestar y avisar «lo tengo» |
| **Puertas** | Abrís vos y él entra detrás. Si apuntás 1,4 s a una puerta de lejos, la abre él | Saber si hay gente detrás, preguntar y recordar esa puerta |
| **Charlas** | Dos frases entre los que están juntos, a menos de 24 m y en tu piso | Charlas de 2 a 4 frases, otros pisos, no repetir y cortarse bien |
| **Sonido** | Libre, detrás de pared o puerta cerrada, y otro piso. Un eco igual para todo | Eco según el lugar y voz que siga al que habla |
| **Memoria** | Recuerda cuándo se dijo cada frase | Quién, con quién y dónde |

## 7. Problemas que encontré

1. **Un muerto sigue hablando:** si bajás a uno mientras habla, su frase termina igual.
2. **La voz queda clavada** donde empezó, aunque el guardia camine.
3. **Sólo cuatro mercenarios pueden hablar a la vez.** El quinto le corta la frase a otro.
4. **Si errás el tiro, Alex no dispara:** espera a que tu guardia caiga. Propongo que, si tu tiro falla y el guardia reacciona, él tire igual al suyo.
5. **Si te adelantás y él no tiene línea, no tira.** Eso está bien, pero hoy no dice nada.
6. **Dos órdenes chocan en las puertas:** apuntarle de lejos ya significa «abrila vos». Si hay gente detrás, primero va a preguntar; si no hay, sigue como hoy.
7. **El argentino habla como español** («No los dejéis salir»). Sus frases neutras sirven; esa se queda guardada.

## 8. Cómo lo haría

| Archivo | Cambio |
|---|---|
| `systems/campania/voces.gd` | Voz que sigue al que habla y se corta si cae; prioridades; historial |
| `systems/campania/mision.gd` | Preguntas y respuestas, puertas, charlas, insultos con freno |
| `systems/campania/companero.gd` | Aviso de los 6 m; decir si tiene o no su blanco |
| `systems/campania/mercenario.gd` | País, voz fija y apodo; lugar real del ruido |
| `systems/campania/capitulo1.gd` | Quién es quién y la escena del brasileño |
| `systems/audio/espacio.gd` | Eco según el tamaño del lugar |
| `data/campania/voces.json`, `assets/voces/` | Frases nuevas |

- **La voz de cada guardia queda fija** toda la misión.
- **Historial:** charlas usadas, quiénes y dónde. No se reinicia al volver a una zona ni al reintentar, y se borra al terminar la misión.
- **Silencio:** una charla cerca tuyo por vez, con pausas largas.

## 9. Créditos

Tarifa medida en tus grabaciones: 317 frases costaron 4.561 créditos, unos **0,42 por letra**, contando la indicación de tono.

| Parte | Audios | Créditos aprox. |
|---|---|---|
| **Imprescindible:** Alex, Oliver, insultos y pelea, más las voces de México y Brasil | 58 | 840 |
| **Lugares con trozos**, 4 voces | 55 | 400 |
| **Escena del brasileño** | 8 | 160 |
| Opcional: voz de Chile completa | 14 | 190 |
| Opcional: charlas nuevas | 6 | 110 |
| Opcional: más frases de Alex | 4 | 50 |
| **Todo** | **145** | **≈ 1.750** |

Con un margen para repetir las que salgan mal, un tope de **2.000** alcanza. Con los 630 de hoy entra menos de lo imprescindible.

En la cuenta hay 9.383 usados de 129.382 este mes, dato consultado hoy.

## 10. Riesgos

- **Actualización:** se baja sola, no hace falta APK nueva. Lo que pienso tocar no está entre los archivos fijos.
- **Peso:** calculo unos 3 MB más de voces.
- **Rendimiento:** pocas voces a la vez, sin cálculo por cuadro. Hay que medirlo en tu teléfono.
- **Edad:** los insultos fuertes suben la clasificación si algún día va a una tienda de aplicaciones.
- **Voces nuevas:** la de México ya está en tu cuenta. La de Brasil y la de Chile salen de la biblioteca pública de ElevenLabs. Hay que escucharlas gritando antes de grabar todo.
- **Alcance:** es para la campaña. La extracción y las partidas rápidas no cambian.
- **BLACK VEIL:** no se toca. Oliver y Alex son los nombres que elegiste para esta campaña.
- **Alex es hombre:** los textos pegados dicen «compañera», pero sus 156 audios son de voz masculina. Lo dejo así.

## 11. Orden

1. **Sin gastar:** arreglar los problemas del punto 7, sumar los 65 audios, avisos de Alex, coordinación, puertas, charlas y eco.
2. **Pruebas y actualización** para que lo juegues.
3. **Grabar** Alex, Oliver y los insultos de las tres voces que ya están.
4. **Mostrarte** México, Brasil y Chile gritando una frase cada una.
5. **Grabar** el resto, armar los trozos y revisarlos.
6. **Escena del brasileño.**

En el paso 1, donde falte una frase uso la más parecida que ya esté grabada.

**Pruebas:** que Alex no tire primero, cambio de blanco, tiro adelantado, tiro errado, puerta con y sin gente, charla cortada por muerte y por alarma, y que nada se repita.

## 12. Lo que necesito de vos

1. **¿Arranco con el paso 1?** No gasta créditos.
2. **¿Autorizás un tope de 2.000 créditos en total** para todo lo nuevo?
