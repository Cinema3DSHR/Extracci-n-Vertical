extends SceneTree
## LÁMINA DE LA INTERFAZ: todos los iconos (systems/ui/iconos/*.svg) y las formas del HUD (disco, aros, flecha, bloque liso) en UNA sola imagen.
## La placa junta en un dibujo todo lo que sale de la misma imagen: con iconos sueltos, círculos y arcos el HUD costaba 280 dibujos por cuadro.
##   godot --headless --path . -s tools/ui/lamina_hud.gd        → systems/ui/lamina.webp + systems/ui/lamina.gd      (después: godot --headless --path . --import)
const LADO := 1024
const G := 184                          ## formas grandes
const C := 80                           ## iconos
var im := Image.create(LADO, LADO, false, Image.FORMAT_RGBA8)
var reg := {}

func _initialize() -> void:
	im.fill(Color(1, 1, 1, 0))
	var j := 0
	# [nombre, grosor del aro en radios (0 = disco lleno)]: los aros se dibujan de tres tamaños para que la línea quede siempre fina
	for q in [["disco", 0.0], ["aro_ch", 0.063], ["aro_ch_s", 0.133], ["aro_md", 0.039], ["aro_md_s", 0.082], ["aro_gr", 0.019], ["aro_gr_s", 0.040]]:
		var o := Vector2i(j % 5, j / 5) * G
		var r := G * 0.5 - 3.0
		var m := G * 0.5
		var ancho: float = q[1] * r
		for y in G:
			for x in G:
				var d := Vector2(x + 0.5 - m, y + 0.5 - m).length()
				var a := clampf(r - d + 0.5, 0.0, 1.0)
				if ancho > 0.0:
					a = minf(clampf(r - d + 0.5, 0.0, 1.0), clampf(d - (r - ancho) + 0.5, 0.0, 1.0))
				im.set_pixel(o.x + x, o.y + y, Color(1, 1, 1, a))
		reg[q[0]] = Rect2(o.x + 3, o.y + 3, G - 6, G - 6)
		j += 1
	var y0 := G * 2
	var l := []
	for f in DirAccess.get_files_at("res://systems/ui/iconos"):
		if f.ends_with(".svg"):
			l.append(f.get_basename())
	l.sort()
	var n := [0]
	var lugar := func() -> Vector2i:
		n[0] += 1
		var k: int = n[0] - 1
		if k < 16:                                      # primero el hueco que dejan los aros en la segunda fila: con 98 iconos ya no entraban abajo
			return Vector2i(G * 2 + 8 + k % 8 * C, G + 4 + k / 8 * C)
		k -= 16
		return Vector2i(k % 12 * C, y0 + k / 12 * C)
	for id in l:
		var s := Image.new()
		s.load_svg_from_buffer(FileAccess.get_file_as_bytes("res://systems/ui/iconos/%s.svg" % id), 2.0)
		s.convert(Image.FORMAT_RGBA8)
		s.resize(C - 4, C - 4, Image.INTERPOLATE_LANCZOS)
		s.fix_alpha_edges()
		var o: Vector2i = lugar.call()
		im.blit_rect(s, Rect2i(0, 0, C - 4, C - 4), o + Vector2i(2, 2))
		reg[id] = Rect2(o.x + 2, o.y + 2, C - 4, C - 4)
	# bloque liso (rectángulos y líneas), flecha del jugador y triángulo que apunta hacia abajo
	var b: Vector2i = lugar.call()
	im.fill_rect(Rect2i(b, Vector2i(C, C)), Color.WHITE)
	reg["_bloque"] = Rect2(b.x + 30, b.y + 30, 20, 20)
	for q in [["_flecha", [Vector2(0, -1), Vector2(0.75, 0.75), Vector2(0, 0.375), Vector2(-0.75, 0.75)]], ["_punta", [Vector2(-0.9, -0.9), Vector2(0.9, -0.9), Vector2(0, 0.9)]],
			["_rombo", [Vector2(0, -0.96), Vector2(0.96, 0), Vector2(0, 0.96), Vector2(-0.96, 0)]], ["_rombo_l", [Vector2(0, -0.96), Vector2(0.96, 0), Vector2(0, 0.96), Vector2(-0.96, 0)]]]:
		var o: Vector2i = lugar.call()
		var pts := PackedVector2Array(q[1])
		for y in C - 4:
			for x in C - 4:
				var a := 0.0
				for k in 16:
					var p := (Vector2(x + (k % 4 + 0.5) * 0.25, y + (k / 4 + 0.5) * 0.25) / (C - 4) - Vector2(0.5, 0.5)) * 2.0
					a += 0.0625 if Geometry2D.is_point_in_polygon(p, pts) and (q[0] != "_rombo_l" or absf(p.x) + absf(p.y) > 0.78) else 0.0
				im.set_pixel(o.x + 2 + x, o.y + 2 + y, Color(1, 1, 1, a))
		reg[q[0]] = Rect2(o.x + 2, o.y + 2, C - 4, C - 4)
	im.save_webp("res://systems/ui/lamina.webp", false)
	var t := "extends RefCounted\n## Generado por tools/ui/lamina_hud.gd: dónde está cada icono y cada forma en systems/ui/lamina.webp. No editar a mano.\nconst R := {\n"
	for k in reg:
		var r: Rect2 = reg[k]
		t += "\t\"%s\": Rect2(%d, %d, %d, %d),\n" % [k, r.position.x, r.position.y, r.size.x, r.size.y]
	var f := FileAccess.open("res://systems/ui/lamina.gd", FileAccess.WRITE)
	f.store_string(t + "}\n")
	f.close()
	print("lámina: %d figuras · %d filas de iconos" % [reg.size(), ceili((n[0] - 16) / 12.0)])
	assert(y0 + ceili((n[0] - 16) / 12.0) * C <= LADO, "la lámina se llenó: hay que agrandarla")
	quit()
