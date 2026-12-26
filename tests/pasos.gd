extends Node
## PASOS: camina, corre y va agachado por el laboratorio y anota cada pisada. Falla si falta un sonido, si se repite la misma dos veces seguidas, si el ritmo
## no es parejo o si suena con el pie en el aire.   godot --headless --path . --fixed-fps 60 tests/pasos.tscn [-- <archivo.json con las pisadas>]
const PASOS := preload("res://systems/audio/c90_pasos.gd")
var g
var fallas := 0
func ok(c: bool, q: String) -> void:
	print(("  bien  " if c else "  FALLA  ") + q)
	if not c: fallas += 1
func _ready() -> void:
	g = load("res://systems/core/c90_game.gd").new()
	add_child(g)
	for i in 30: await get_tree().physics_frame
	g.controller.set_physics_process(false)
	var p = g.player
	var sk: Skeleton3D = p.model.find_children("*", "Skeleton3D", true, false)[0]
	var pie := []
	for n in ["LeftFoot", "RightFoot"]:
		for k in sk.get_bone_count():
			if sk.get_bone_name(k).ends_with(n): pie.append(k)
	for s in PASOS.PISO:
		for r in ["camina", "corre"]:
			var n := 0
			for i in 8: n += int(Sfx._streams.has("paso_%s_%s_%d" % [PASOS.PISO[s], r, i]))
			ok(n == 8, "%s %s: %d pisadas" % [s, r, n])
	var todo := {}
	for m in [["camina", 0.75, false], ["corre", 1.0, false], ["agachado", 0.75, true], ["despacio", 0.3, false]]:
		p.inp.crouch = m[2]
		var t := []
		var t0: float = 0.0
		var ult := 0
		var alto := 0.0
		var dir := Vector2(0, -1)
		var base: Vector3 = p.global_position
		for i in 360:
			if i % 120 == 0: dir = -dir                                        # va y viene en el mismo lugar
			p.inp.move = dir * float(m[1])
			await get_tree().physics_frame
			t0 += 1.0 / 60.0
			var n := int(floorf(p.pies))
			if n != ult and p._step_t == 0.0:
				var a := []
				for k in pie: a.append(sk.get_bone_global_pose(k).origin.y)
				t.append([snappedf(t0, 0.001), snappedf(Vector2(p.velocity.x, p.velocity.z).length(), 0.01), snappedf(minf(a[0], a[1]), 0.001), str(p.ap.current_animation), i / 120])
			ult = n
		p.inp.move = Vector2.ZERO
		for i in 30: await get_tree().physics_frame
		todo[m[0]] = t
		var d := []
		for i in range(1, t.size()):
			if t[i][4] == t[i - 1][4]: d.append(float(t[i][0]) - float(t[i - 1][0]))      # sin contar el paso en el que se da vuelta
		d.sort()
		var med: float = d[d.size() / 2] if d.size() else 0.0
		var par := d.filter(func(x): return absf(x - med) < med * 0.3).size()
		print(d.map(func(x): return snappedf(x, 0.01)), " ", "%s: %d pisadas, una cada %.2f s, a %.1f m/s, clip %s" % [m[0], t.size(), med, t[t.size() / 2][1] if t.size() else 0.0, t[t.size() / 2][3] if t.size() else ""])
		ok(t.size() > 3 and (par >= d.size() * 0.7 or m[0] == "despacio"), "%s: ritmo parejo (%d de %d)" % [m[0], par, d.size()])
		ok(t.all(func(x): return float(x[2]) < 0.215), "%s: siempre con un pie en el piso" % m[0])
	var ant := ""
	var rep := 0
	for i in 200:
		var q: String = PASOS.pisada(Vector3.ZERO, "camina", 1)[0]
		rep += int(q == ant)
		ant = q
	ok(rep == 0, "no se repite la misma pisada")
	var ar := OS.get_cmdline_user_args()
	if ar.size() > 0:
		var f := FileAccess.open(ar[0], FileAccess.WRITE)
		f.store_string(JSON.stringify(todo))
		f.close()
	print("PASOS: %d fallas" % fallas)
	get_tree().quit(1 if fallas else 0)
