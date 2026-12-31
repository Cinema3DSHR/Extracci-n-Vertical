# TREN DE CARGA XL (OPERACIONES) — en diseño, sin hornear
Pedido del dueño (31/12/2026, dibujo en `docs/pedidos/tren_carga_xl.png`): un tren enorme en marcha por un túnel, modular (4 a 8 vagones), con misión (atacar, defender, bomba), que se pueda jugar cientos de veces. **Primero se le muestra el 3D; no se hornea hasta que diga que sí.**

* Generador: `tools/mapas/tren_carga.py` (piezas de carga compartidas con el avión: `carga.py`). Vagón de 20 m (17,6 de caja + 2,4 de fuelle), 12 m de ancho, 6,3 m de alto, pasarelas a 2,75 m.
* Ocho vagones: cola (atacantes), contenedores, puente grúa, depósito, misil (bomba), blindado, usina, locomotora (defensores). Los portales son iguales en todos: cualquiera engancha con cualquiera. `armar(orden)` arma cualquier formación; `LARGOS` tiene las de 4 a 8.
* Cada vagón es idéntico en toda formación: se hornea UNA vez y se repite. La idea es guardar varias formaciones por largo y sortear una en cada partida.
* Validado en el contenedor: 4, 5, 6, 7 y 8 vagones con 0 fallas (`validar.py`). De base a base, 76 m (4) a 161 m (8). Triángulos mínimos con 8 vagones: 14 mil. Sin medir en el teléfono.
* Verlo caminando en el navegador: `hornear.py … malla` y después `tools/mapas/visor3d/tren3d.py`. Las luces y el túnel de ese visor son de prueba.
* Falta: aprobación, horneado (repartido parejo en las 60 máquinas), túnel en movimiento y sonidos en el juego, modos (sumar `tren_carga` a `solo` de TOMA en `data/modos.json`), navegación, ficha, menú y pruebas.
