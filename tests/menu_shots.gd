extends Node
## Capturas del menú: portada, extracción, las cuatro etapas de PARTIDAS RÁPIDAS (modo, mapa, reglas, jugar) y las pantallas del cuartel. Con «solo», sin el cuartel;
## con «rapidas», sólo las cuatro etapas. Con «rapidas <carpeta de datos>» lee modos.json, fichas.json y mapas.json de ahí (para ver casos que todavía no existen);
## con «corto» al final no saca las reglas de cada modo.
##   xvfb-run -a -s "-screen 0 2400x1080x24" godot --path . --rendering-driver opengl3 --resolution 1600x720 --fixed-fps 30 tests/menu_shots.tscn -- <carpeta> [solo|cuartel|torre|rapidas]
var out := ""
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	var que := a[1] if a.size() > 1 else ""
	DirAccess.make_dir_recursive_absolute(out)
	if a.size() > 2 and a[2] != "corto":
		load("res://systems/ui/opciones_partida.gd").carpeta = a[2]
	DirAccess.remove_absolute("user://menu.cfg")
	load("res://systems/net/en_linea.gd").poner(Online)
	Online.jugar_local()                                          # ya eligió cómo jugar
	var m: Node = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	await _w(30)
	if que == "torre":
		Profile.credits = 24500
		Profile.xp = 9000
		m.menu.torre()
		await _w(40)
		await _snap("torre")
		load("res://systems/ui/preparar_incursion.gd").reponer(true)
		m.menu._armar_ficha()
		m.menu.sel.contrato = 0
		m.menu._armar_panel()
		await _w(40)
		await _snap("torre_repuesto")
		Profile.reset()
		get_tree().quit()
		return
	if que == "rapidas":
		await _rapidas(m)
	elif que != "cuartel":
		await _snap("1_portada")
		m.menu.torre()
		await _w(40)
		await _snap("3_nightfall")
		await _rapidas(m)
	if not que in ["solo", "rapidas"]:
		Profile.reset()
		Profile.credits = 24500
		Profile.supplies = {"inj_life": 3, "inj_adrenaline": 2, "bandage": 5, "medkit": 1, "surgical_kit": 1, "g_frag": 3}
		Profile.gear = [Gear.piece("helmet_1"), Gear.piece("vest_3"), Gear.piece("pack_3"), Gear.piece("belt_2")]
		Profile.worn["helmet"] = Gear.piece("helmet_1")
		Profile.owned.append_array(["ak47", "mp5_1"])
		Profile.ammo = {"556_std": 180, "556_hp": 60, "556_ap": 40, "45acp_std": 96}
		for q in ["armeria", "deposito", "tienda", "ranking", "cuenta", "ajustes"]:
			m._abrir(q)
			await _w(50 if q in ["armeria", "deposito"] else 20)
			await _snap("4_" + q)
			if q == "deposito":                                     # la espalda del operador con la mochila puesta y las telas
				var dep = m.ui.get_child(m.ui.get_child_count() - 1)
				Profile.worn["pack"] = Gear.piece("pack_4")
				Profile.selected["tela_multi"] = "1"
				load("res://systems/actor/equipo.gd").pintar_todo("multi")
				Profile.changed.emit()
				await _w(70)
				await _snap("4_deposito_mochila")
				if "sel" in dep and dep.sel is String:
					dep.sel = "helmet"
				Profile.changed.emit()
				await _w(60)
				await _snap("4_deposito_casco")
			if q == "ajustes":
				var aj = m.ui.get_child(m.ui.get_child_count() - 1)
				for sec in ["CÁMARA", "IMAGEN"]:
					aj._abrir(sec)
					await _w(10)
					await _snap("4_ajustes_" + ("camara" if sec == "CÁMARA" else "imagen"))
			m.ui.get_child(m.ui.get_child_count() - 1).closed.emit()
			await _w(4)
	Profile.reset()
	get_tree().quit()

## Todos los modos en la primera etapa, los mapas del primero y del que menos mapas tiene, las reglas de cada modo, dos resúmenes (uno recomendado y uno tocado) y un mapa que falta bajar.
func _rapidas(m: Node) -> void:
	m.menu.elegir(-1)                                             # los dos mundos y el camino corto del avión
	await _w(40)
	await _snap("2_mundos")
	m.menu._elegir.elegir_mundo("operaciones")
	await _w(40)
	await _snap("2_operaciones")
	for q in ["toma", "conflicto"]:
		m.menu._elegir.ir(0)
		m.menu._elegir.elegir_modo(q)
		await _w(40)
		await _snap("2_operaciones_" + q)
		m.menu._elegir.elegir_mapa("tren_carga")
		await _w(40)
		await _snap("2_operaciones_reglas_" + q)
	m.menu._elegir.ir(-1)
	m.menu._elegir.elegir_mundo("meridiano")
	await _w(40)
	await _snap("r1_modo")
	var e = m.menu._elegir
	var o = m.menu.ops
	var l: Array = o.lista_modos()
	var pocos: String = l.reduce(func(x, y): return y if o.lista_mapas(y).size() < o.lista_mapas(x).size() else x)
	for q in [l[0], pocos]:
		e.elegir_modo(q)
		await _w(40)
		await _snap("r2_mapa_" + q)
		e.ir(0)
	for q in l if not "corto" in OS.get_cmdline_user_args() else []:
		e.elegir_modo(q)
		e.elegir_mapa(o.lista_mapas(q)[0])
		await _w(40)
		await _snap("r3_reglas_" + q)
		e.ir(0)
	await _w(20)
	await _snap("r1_modo_volviendo")
	e.elegir_modo(l[0])
	var chico: Array = o.lista_mapas(l[0]).filter(func(id): return o.mapa(id).has("tamanos"))
	if chico.is_empty():                                             # las arenas de MERIDIANO tienen un solo tamaño
		return
	e.elegir_mapa(chico[0])
	await _w(5)
	e._toca(func(): e._mover("tam", "chico"))
	var r: Array = o.reglas_de(l[0])
	for i in [1, 2, 3]:
		if i < r.size():
			o.poner_regla(str(r[i].k), r[i].ops[-1][0])
	e._armar_filas()
	await _w(50)
	await _snap("r3_reglas_tocadas")
	e.ir(3)
	await _w(50)
	await _snap("r4_jugar_tocado")
	o.recomendar()
	e.ir(3)
	await _w(50)
	await _snap("r4_jugar")
	var ca = load("res://systems/ui/cargando.gd").new()           # la pantalla de carga, con lo elegido
	ca.cfg = o.cfg()
	add_child(ca)
	await _w(20)
	await _snap("r4_cargando")
	ca.queue_free()
	var b = load("res://tests/flujo.gd").Bajador.new()          # como en el teléfono: la represa todavía no está
	add_child(b)
	e.paquetes = b
	e.ir(1)
	await _w(40)
	await _snap("r5_falta_mapa")
	e.elegir_mapa("mer_terraza")
	await _w(50)
	await _snap("r5_falta_reglas")
	b.bajar("mer_terraza")
	await _w(30)
	await _snap("r5_bajando")
	e.ir(1)
	await _w(40)
	await _snap("r5_bajando_mapa")
	if o.lista_mapas(l[0]).has("fabrica"):
		e.elegir_mapa("fabrica")
		await _w(50)
		await _snap("r6_sin_foto_reglas")

func _w(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [out, n], 0.9)
	print("FOTO ", n)
