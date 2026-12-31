# Mapas sueltos: publicar un mapa sin tocar el juego (0.99.43)

El juego lee `mapas_sueltos/lista.json` de la rama `main` al abrirse y al entrar a PARTIDAS RÁPIDAS. Cada mapa de la lista aparece en EXTRA (o en el mundo que diga su `grupo`) con su foto, sus datos y el botón BAJAR MAPA; se baja, se verifica (SHA-256) y queda en el teléfono. Subir algo a esa carpeta no dispara GitHub Actions. GitHub puede tardar unos 5 minutos en mostrar la lista nueva.

## Publicar uno
1. **Trazado:** `tools/mapas/<nombre>.py` (modelo: `baldio.py`), con id `s_<nombre>`. Escribe `assets/mapas/s_<nombre>/{mapa,juego,nav}.json` y pasa `validar.py` con 0 fallas.
2. **Cómo se ve,** una de dos:
   - **Armado** (sin horneado): `armado.json` dice qué imagen repetida lleva cada material, el cielo y, si va, el pastizal con sus claros. Lo dibuja `systems/map/mapa_armado.gd`. `h/indice.json` tiene que existir (`{}`).
   - **Armado con foto** (el baldío): igual, y además «caras» (cada cara plana con su lugar en el atlas) y «foto» (el atlas). Se modela y se hornea en `prerender/baldio` de Cinema3DSHR (`orden.json` lanza `hornear_baldio.yml`; pedazos chicos y parejos, nunca uno grande en una sola máquina) y se junta con `tools/mapas/baldio_foto.py`.
   - **Horneado en Blender:** igual que los demás (`preparar.py`), sin `armado.json`. Lo dibuja `mapa_horneado.gd`.
3. `portada.webp` (la grande) y `portada_chica.webp` (640 × 360, viaja en la lista). Fotos: `tests/suelto_shots.tscn -- <carpeta> <id>`.
4. **Ficha:** agregarlo a `docs/mapas/descripciones.json` con `"suelto": true`, después `ficha.py medir`, `juntar` y `escribir`. Queda en `ficha.json`, con los modos aprobados.
5. `godot --headless --path . --import` y `python3 tools/mapas/soltar.py s_<nombre>`. Subir `mapas_sueltos/` a `main` (con `[skip ci]` si el mismo commit toca otra cosa).

Sacarlo: `soltar.py s_<nombre> --sacar`; el juego deja de ofrecerlo y lo borra del teléfono.

## Límites
- Es **sólo datos**: el paquete nunca lleva código. Un mapa que necesite una mecánica nueva pide una actualización común; en ese caso se sube `MOTOR` en `paquetes.gd` y el mapa lleva ese `"motor"` (hoy `MOTOR = 2`), así los juegos viejos no lo muestran.
- Hasta 95 MB por mapa (tope de GitHub en una carpeta).
- La lista descarta lo que esté mal escrito o no empiece con `s_`: no puede tapar un mapa del juego.
- Las versiones anteriores a la 0.99.43 no leen la lista.

Prueba de punta a punta: `tools/test_sueltos.sh`.

## Terreno baldío: por qué hojas macizas (medido en el contenedor el 31/12/2026, 1280 × 720, sin placa; mismos cuatro operadores)
| | Triángulos | Tiempo por cuadro |
|---|---|---|
| Avión | 88–92 mil | 48–51 ms |
| Pasto de hojas macizas (prototipo) | 113–121 mil | 52–60 ms |
| Tiras recortadas como el guilli (prototipo más denso) | 100–107 mil | 116–130 ms |

El mapa terminado dio 111–129 mil triángulos y 50–58 ms. Sirve para comparar; los FPS del Z2356 están sin medir.
