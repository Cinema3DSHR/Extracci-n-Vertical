extends "res://systems/map/c90_map.gd"
## MAPA HACIENDA (casa abandonada + mina + galpón, cámara cenital, NOCTURNO). Misma técnica que C90: Blender (Cinema3DSHR/prerender/hacienda)
## hornea cajas 3D con la luz de Cycles por regiones de 4 m (assets/hacienda/horneado/, prefijo hb_); Godot sólo dibuja lo vivo.
## Descripción única: data/maps/hacienda.json (colisiones, puertas vivas, NPC, bases, objetivo). Red de luz: luz.webp.
## Regla del dueño: nada de luces, sombras ni niebla del motor en un mapa prerenderizado.
## Sin class_name (paquete de código).

func _init() -> void:
	data_path = "res://data/maps/hacienda.json"
	pref = "hb_"
	fixed_dir = "res://assets/hacienda/horneado/"
