class_name WeaponIcons
extends RefCounted
## Fotos de costado de las armas: las de fábrica (systems/ui/armas, tools/ui/iconos_armas.gd). La de un arma con piezas («ak47+mira_holo+silenciador») es la misma y
## las piezas se dibujan encima con su icono (`piezas`).
## Hasta la 0.99 se armaba el modelo con sus piezas, se lo dibujaba en una pantalla aparte y se traía la imagen de la placa de video. En el teléfono el juego se cerró las
## tres veces que hizo eso (abrir un baúl, abrir un cuerpo, comprar una mira). NO volver a sacar fotos en el teléfono: si hace falta una imagen nueva, se hace con una herramienta.

const EQUIPO := preload("res://systems/actor/equipo.gd")
const K := preload("res://systems/ui/kit_ui.gd")

static func get_icon(id: String) -> Texture2D:
	return K.arma(id.get_slice("+", 0))

## Las piezas de un arma, en fila contra la esquina de abajo a la derecha (en columna si el objeto está girado): arriba van los nombres. `r` = casilla del objeto.
static func piezas(ci: CanvasItem, r: Rect2, id: String, girado := false, alfa := 1.0) -> void:
	var l: PackedStringArray = id.split("+").slice(1)
	if l.is_empty():
		return
	var largo := r.size.y if girado else r.size.x
	var t := minf(minf(minf(r.size.x, r.size.y) * 0.40, 26.0), (largo - 4.0) / l.size() - 1.0)
	for i in l.size():
		var ic := EQUIPO.icono("pz_" + l[i])
		if ic:
			var q := (l.size() - i) * (t + 1) + 2
			ci.draw_texture_rect(ic, Rect2(r.end - (Vector2(t + 3, q) if girado else Vector2(q, t + 4)), Vector2(t, t)), false, Color(1, 1, 1, alfa))
