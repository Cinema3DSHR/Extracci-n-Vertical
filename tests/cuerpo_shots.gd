extends Node
## Operador visto DESDE AFUERA con el arma: inclinarse (◀ ▶), cambio de hombro (cuadro a cuadro), recarga (cuadro a cuadro) y primer plano
## de las manos. Para revisar que se incline sólo el tronco, que el cambio de hombro sea limpio, el cargador y el agarre de cada arma.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 tests/cuerpo_shots.tscn -- <carpeta> [arma ...]
const GameS := preload("res://systems/core/c90_game.gd")
const LabMap := preload("res://systems/map/laboratorio_map.gd")
const Opt := preload("res://systems/map/c90_options.gd")
var g
var cam: Camera3D
func _shot(out: String, name: String, frames := 20) -> void:
	for k in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])
## Cámara externa: lado = vector en el marco del operador (x derecha, y arriba, z adelante), a dist m del punto alto del pecho.
func _cam(p, lado: Vector3, dist: float, alto := 1.3, fov := 45.0) -> void:
	var f: Vector3 = p.aim_world()
	var r := f.cross(Vector3.UP).normalized()
	var at: Vector3 = p.global_position + Vector3(0, alto, 0)
	cam.global_position = at + (r * lado.x + Vector3.UP * lado.y + f * lado.z).normalized() * dist
	cam.look_at(at, Vector3.UP)
	cam.fov = fov
	cam.current = true
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	Opt.load_opts()
	g = GameS.new()
	g.map_script = LabMap
	g.map_estilo = "laboratorio"
	add_child(g)
	await get_tree().create_timer(1.0).timeout
	g.controller.set_physics_process(false)
	g._aplicar_vista(1)
	cam = Camera3D.new()
	cam.near = 0.02
	add_child(cam)
	var p = g.player
	var armas: Array = args.slice(1) if args.size() > 1 else ["m4a1"]
	for id in armas:
		if p.weapon() == null or p.weapon().id != id:
			p.give_weapon("primary", id)
			p.equip_now("primary")
		p.global_position = Vector3(37, 0, 15)
		p.aim_dir = Vector2(-1, 0)
		p.inp.move = Vector2.ZERO
		await get_tree().create_timer(0.6).timeout
		# inclinarse: de frente (se ve el tronco y los pies)
		for ln in [-1.0, 0.0, 1.0]:
			g._lean_val = ln
			_cam(p, Vector3(0.15, 0.15, 1), 2.6, 1.0)
			await _shot(out, "%s_inclina_%s_frente" % [id, ["izq", "recto", "der"][int(ln) + 1]], 30)
			_cam(p, Vector3(0, 0.25, -1), 2.6, 1.0)
			await _shot(out, "%s_inclina_%s_atras" % [id, ["izq", "recto", "der"][int(ln) + 1]], 2)
		g._lean_val = 0.0
		await _shot(out, "_", 90)
		# cambio de hombro cuadro a cuadro (desde arriba‑adelante)
		p.shoulder_auto = false
		p.shoulder_left = true
		for i in 8:
			_cam(p, Vector3(0.15, 0.9, -1), 1.8, 1.35)
			await _shot(out, "%s_hombro_%d" % [id, i], 3)
		await _shot(out, "_", 40)
		_cam(p, Vector3(0.15, 0.9, -1), 1.8, 1.35)
		await _shot(out, "%s_hombro_izq" % id, 2)
		p.shoulder_left = false
		await _shot(out, "_", 30)
		p.shoulder_auto = true
		# manos de cerca (lado derecho, lado izquierdo)
		_cam(p, Vector3(1, 0.2, 0.5), 0.9, 1.3, 35.0)
		await _shot(out, "%s_manos_der" % id, 10)
		_cam(p, Vector3(-1, 0.1, 0.6), 0.9, 1.3, 35.0)
		await _shot(out, "%s_manos_izq" % id, 2)
		# disparo: índice al gatillo
		p.inp.fire = true
		_cam(p, Vector3(1, 0.2, 0.5), 0.9, 1.3, 35.0)
		await _shot(out, "%s_manos_tiro" % id, 6)
		p.inp.fire = false
		await _shot(out, "_", 30)
		# recarga cuadro a cuadro
		# recarga de emergencia congelada en momentos exactos (el vacío cae, la mano trae el nuevo, lo mete)
		var w = p.weapon()
		w.mag = 0
		w.start_reload()
		await get_tree().process_frame
		var total: float = w.reload_t
		var i := 0
		for k in [0.04, 0.12, 0.3, 0.4, 0.47, 0.56, 0.7]:
			w.reload_t = total * (1.0 - k)
			_cam(p, Vector3(0.9, 0.25, 0.8), 1.25, 1.15, 40.0)
			await _shot(out, "%s_recarga_%d" % [id, i], 2)
			i += 1
		await get_tree().create_timer(3.0).timeout
	Opt.vista = 0
	Opt.save()
	get_tree().quit()
