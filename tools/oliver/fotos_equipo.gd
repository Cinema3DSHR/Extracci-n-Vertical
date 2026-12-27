extends Node
## FOTOS DEL EQUIPO (chalecos, cascos, cubre ingle…) en su color de siempre: la misma que saca systems/actor/equipo.gd › _foto, guardada como ic_<id>.webp. Con otra tela se saca en el juego.
##   xvfb-run -a -s "-screen 0 640x640x24" godot --path . --rendering-driver opengl3 tools/oliver/fotos_equipo.tscn -- <carpeta>      después: importar.py <carpeta> assets/piezas
const EQUIPO := preload("res://systems/actor/equipo.gd")
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(a[0])
	var n := 0
	for id in Gear.data():
		if str(id).begins_with("_") or str(id).begins_with("guilli") or Gear.def(id).has("viejo"):
			continue
		var t: Texture2D = EQUIPO._foto(id, "coyote")
		if t == null:
			print("SIN FOTO ", id)
			continue
		for i in 8: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im := t.get_image()
		im.convert(Image.FORMAT_RGBA8)
		if im.get_used_rect().size.x < 40:
			print("VACIA ", id)
			continue
		im.save_webp("%s/ic_%s.webp" % [a[0], id], true, 0.92)
		n += 1
	print("FOTOS ", n)
	get_tree().quit()
