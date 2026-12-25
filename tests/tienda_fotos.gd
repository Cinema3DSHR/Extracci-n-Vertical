extends Node
## FOTOS de la tienda y de la preparación de la incursión con el perfil de prueba.
##   … tests/tienda_fotos.tscn -- <carpeta> [ofertas,balas,piezas,proteccion,bolsos,curacion,granadas,trueque,vender,creditos,preparar] · con «r_» adelante, el mostrador de las partidas rápidas (r_kits, r_jeringas, r_creditos…)
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	preload("res://tests/alijo.gd").perfil()
	Profile.xp = 9000
	Profile.stash_cap = 200
	var m: Market = null
	for q in (a[1] if a.size() > 1 else "ofertas,balas,piezas,proteccion,bolsos,trueque,vender").split(","):
		if q == "preparar":
			if m != null:
				m.queue_free()
				m = null
			var p: Node = load("res://scenes/main.tscn").instantiate()
			add_child(p)
			for i in 40: await get_tree().process_frame
			p.menu.torre()
		else:
			if m == null:
				m = Market.new()
				add_child(m)
			m._cambiar_mundo("rapidas" if q.begins_with("r_") else "extraccion", q.trim_prefix("r_") if q != "r_granadas" and q != "r_balas" else q)
			if q == "trueque" or q == "piezas":
				for i in 3: await get_tree().process_frame
				m._sel = str(m._items[mini(3, m._items.size() - 1)].k)
				m._show(q)
		for i in 60: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/tienda_%s.png" % [a[0], q])
	print("TIENDA LISTO")
	get_tree().quit()
