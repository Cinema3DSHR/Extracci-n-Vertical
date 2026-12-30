# Pendientes (se hacen cuando se pidan)

## Lo vigente (28/12/2026)
* **Barco (EL AUSTRAL) y PLATAFORMA TIFÓN con 12 bots:** el dueño los sintió pesados. Medir en el teléfono dibujos, triángulos y memoria por zona y comparar con LAB-02.
* **Familia M4:** se probó rehacerle la textura (28/12): libre de la textura sólo bajaría un 2 %; sus 6 a 10 mil triángulos son detalle modelado. De lejos usa versiones de 1.500 o menos.
* **NIGHTFALL en el Z2356:** cuadros por segundo, memoria, cambio de piso, volumen de pasos y ambientes, tamaño de los botones del inventario.
* **Servidor:** el proyecto de Supabase del juego está pausado y el plan gratis permite dos activos por cuenta (están los dos de Black Veil, que **no se tocan**: orden del 30/12/2026). Decide el dueño cómo se paga o dónde va; opciones en `docs/DIRECTOR.md` §7. Mientras tanto el día sale de la fecha y el padrón de rivales es de cada teléfono.
* **Director (0.99.33) en el Z2356:** AJUSTES › MEDIR y una incursión larga: cuadros por segundo, si los cruces quedan bien repartidos y si el informe de muerte se entiende.
* **La bala de los rivales sale unos 20 cm al costado de donde apuntan** (el caño no está en el ojo): por eso la puntería pesa poco. Corregirlo los hace más peligrosos: lo decide el dueño.
* **`tests/escuadras` falla a veces** (igual en la 0.99.32 que con el Director): entrar en equipo a un cuarto a veces no arranca. Mirarlo con la fase 2.
* **Te cruzás con la mitad de rivales que antes** (ya no saben dónde estás): si jugando se siente vacío, más gente o cruces más seguidos (`docs/DIRECTOR.md` §6).
* **Fase 2 de la IA, pizarrón de escuadra:** autorizada para después de validar la fase 1 en el teléfono. Cómo encaja con el Director: `docs/DIRECTOR.md` §7.
* Rivales con humo y aturdidoras; segundo edificio unido por el pasillo; caminar por la cornisa (el dueño dijo que no importa si no está).
* Tráiler de una incursión · jugar en línea.
* **Moto G3 y otros de esa época:** probar en uno de verdad (en la nube se probó en teléfonos virtuales con Android 6 y 7).
* Cámara de la 3.ª persona: cambiar sola de hombro sólo si del otro lado hay 25 % más de lugar durante 0,25 s, nunca apuntando; ignorar objetos finos (del estudio NIGHTFALL).

* Facturación de Google Play para PREMIUM (campaña y pieles) y validación en el servidor; pieles con las paletas de líneas.
* Contratos semanales y temporada con premios de aspecto. HISTORIA: capítulo 1 jugable para que el dueño lo analice; capítulos 2–8, música, medallas y guardar el progreso de la campaña.
* Rivales parados: en algunas partidas uno o dos se quedan en un hall o una escalera (`tests/incursion.tscn -- 7 200 juega 5`: dos, igual en 0.99.16 y 0.99.17; con 11 y 29 no pasa).
* 0.99.17: ver jugando si los costos del árbol y la fuerza de los rivales por promedio quedan bien; se ajustan en `CUESTA`/`PIDE` (`habilidades.gd`), `UMBRAL` (`especialidades.gd`) y `CURVA` (`datos.gd`).
* Portada 0.99.16: medir en el Z2356 cuánto cuesta el operador en 3D.
* Pack «Flat Guns East»: no trae MAC-10 real; el «SMG Compact» (31 cm) hace de subfusil compacto. Si se quiere un MAC-10, falta ese modelo.
* En línea (0.33): probar el Realtime real en teléfonos (canales privados, latencia), validar partidas en el servidor, usar el modelo real del operador en los fantasmas, daño entre jugadores, salas de 20 en plan Pro. Detalle en `docs/ONLINE.md`.
* Cuenta (0.36): configurar SMTP propio en Supabase y la plantilla de recuperación con código; publicar `docs/privacidad.html` y `docs/eliminar_cuenta.html` (GitHub Pages: Settings → Pages → main /docs), completar el contacto y revisar el texto legal; declarar los datos en Play → Seguridad de los datos.
* Pasar los créditos y las compras al servidor (hoy el teléfono guarda los créditos y reporta el resultado); validar impactos si algún día hay daño entre humanos.
* Fantasmas: interpolar con la hora del que manda (hoy usa la de llegada); baja por presencia del canal.
* Medir en dos teléfonos reales: latidos, mensajes por segundo y consumo (Supabase → Usage → Realtime Messages) y correr `tools/online/supabase_usage.py`.
* Limpiar las cuentas de prueba que quedan en Supabase (`ev…@example.com`).
* Lo anterior a la 0.90 (modo de costado, estilo de líneas, rayos X, Torre Alfa, Abismo) se borró del juego; la lista vieja está en el historial de Git (commit `e18f04b`).

## Ideas aprobadas para cuando esté el servidor (27/12/2026)
* **Rival con nombre que se queda con tu fusil** y vuelve a aparecer con él hasta que lo recuperes.
* **Cooperativo de dos** en MERIDIANO.
* **Retratos** del CONTACTO, el MÉDICO, el ARMERO, el CONTRABANDISTA y el INFORMANTE: los consigue el dueño; hoy son una placa con su signo (cómo ponerlos: `docs/NIGHTFALL.md` §13).
