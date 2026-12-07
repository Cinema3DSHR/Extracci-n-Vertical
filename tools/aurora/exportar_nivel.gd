extends SceneTree
## Exporta los DATOS de Aurora a JSON para que el render (Blender, en Cinema3DSHR) construya el edificio EXACTAMENTE sobre las mismas
## coordenadas que las colisiones del juego. Uso: godot --headless --path . -s tools/aurora/exportar_nivel.gd -- <salida.json>
## Además calcula la grilla de mosaicos de la imagen (densidad de píxeles, tamaño, columnas y filas).

const PPM := 247.5             ## píxeles por metro del prerender (la cámara del juego muestra ~165 px/m en un 2400×1080: 1,5× de margen)
const TILE_PX := 2048
const RECT := [-2.0, -3.0, 86.0, 13.4]    ## x0, y0, x1, y1 en metros del mundo: lo que la cámara puede llegar a ver del edificio

func _init() -> void:
	var d := Aurora.data()
	var out := {
		"nombre": "aurora", "ancho": d.width, "alto_piso": d.floor_h,
		"z_fondo": TowerBuilder.Z_BACK, "z_frente": TowerBuilder.Z_FRONT, "losa": TorreAlfa.SLAB,
		"pisos": [], "azotea": d.roof, "escaleras_mano": d.ladders, "escaleras": d.stairs, "ascensor": d.elevator, "decorado": Aurora.RENDER_PROPS,
	}
	for f in d.floors:
		out.pisos.append({"id": f.id, "nombre": f.name, "tag": f.tag, "huecos": f.holes, "tabiques": f.walls, "plataformas": f.platforms, "lamparas": f.lamps})
	var s := float(TILE_PX) / PPM
	out["mosaicos"] = {"ppm": PPM, "tile_px": TILE_PX, "tile_m": s, "rect": RECT, "cols": int(ceil((RECT[2] - RECT[0]) / s)), "filas": int(ceil((RECT[3] - RECT[1]) / s)),
		"margen_px": 64, "prefijo": "aurora"}
	var path := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "nivel.json"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "  "))
	f.close()
	print("nivel exportado: ", path, " · mosaicos ", out.mosaicos.cols, "×", out.mosaicos.filas)
	quit(0)
