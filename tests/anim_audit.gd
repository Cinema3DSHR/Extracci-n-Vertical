extends Node
## AUDITOR DE POSES: reproduce cada animación que usa el juego (registro c90_anim_set + procedurales del laboratorio) con la IK del juego y mide,
## en la pose FINAL de cada cuadro, si un brazo se mete en el torso o el arma atraviesa el cuerpo (tests/anim_audit_probe.gd).
## Uso: godot --headless --fixed-fps 30 --path . tests/anim_audit.tscn -- <salida.md> [filtro]
## Umbral de falla: 2 cm (la malla tiene ropa y chaleco: menos que eso no se ve).

const SET := preload("res://systems/actor/c90_anim_set.gd")
const ProbeS := preload("res://tests/anim_audit_probe.gd")
const SUF := ["f", "fr", "r", "br", "b", "bl", "l", "fl"]
const LIMIT := 0.02
const PROC := ["hombro_izq", "asomarse_izq", "recarga_vacio", "recarga_tactica", "recarga_pistola", "recarga_escopeta", "recarga_cerrojo", "bombeo",
	"guardar_fusil", "sacar_fusil", "puerta_mano", "patada", "escopetazo", "ventana", "mochila", "tendido", "agachado", "culatazo", "impacto_izq",
	"impacto_chico", "arrastre", "rcp", "golpe_pistola"]

var g
var probe

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "user://auditoria.md"
	var filt: String = args[1] if args.size() > 1 else ""
	g = load("res://systems/core/anim_lab.gd").new()
	add_child(g)
	for i in 10:
		await get_tree().physics_frame
	probe = ProbeS.new()
	var rows: Array = []
	for item in _clip_list():
		if filt != "" and not str(item[0]).contains(filt):
			continue
		rows.append(await _run_clip(item[0], item[1], item[2]))
	for p in PROC:
		if filt != "" and not p.contains(filt):
			continue
		rows.append(await _run_proc(p))
	var L := PackedStringArray()
	L.append("| Animación | Papel | Brazo der. en torso (cm) | Brazo izq. en torso (cm) | Arma en el cuerpo (cm) | Dónde |")
	L.append("|---|---|---|---|---|---|")
	var bad := 0
	for r in rows:
		var flag: bool = r.ar > LIMIT or r.al > LIMIT or r.w > LIMIT
		if flag:
			bad += 1
		L.append("| %s`%s` | %s | %.1f | %.1f | %s | %s |" % ["⚠ " if flag else "", r.id, r.role, r.ar * 100.0, r.al * 100.0,
			("%.1f" % (r.w * 100.0)) if r.w >= 0.0 else "—", r.where])
		print("AUD ", "MAL " if flag else "ok  ", r.id, " der=", snappedf(r.ar * 100.0, 0.1), " izq=", snappedf(r.al * 100.0, 0.1), " arma=", snappedf(r.w * 100.0, 0.1), " ", r.where)
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string("\n".join(L) + "\n")
	f.close()
	print("AUDITORIA ", rows.size(), " animaciones, ", bad, " con problemas (> ", LIMIT * 100.0, " cm)")
	get_tree().quit()

## [clip, papel, arma ("m4a1" / "m1911" / "")]
func _clip_list() -> Array:
	var seen := {}
	var res: Array = []
	for role in SET.ROLES:
		var r: Dictionary = SET.ROLES[role]
		var txt := str(r.clip).replace(" + (procedural)", "")
		if txt.begins_with("(") or str(r.clip).ends_with("(procedural)"):
			continue                             # procedural: se mide con su demostración (PROC), que es como corre en el juego
		var names: Array = []
		if "…" in txt:
			var base := txt.split("_")[0]
			for s in SUF:
				names.append(base + "_" + s)
		else:
			for c in txt.split("/"):
				names.append(c.strip_edges())
		for n in names:
			if n == "" or seen.has(n):
				continue
			seen[n] = true
			res.append([n, role, "m1911" if (n.begins_with("pistol") or role.begins_with("pistola") or n == "lab_a_pistol_whip") else "m4a1"])
	for d in SET.DEATHS:
		if not seen.has(d):
			res.append([d, "muerte", ""])
	return res

## La sonda se saca del esqueleto antes de cada prueba: si el laboratorio rehace el operador, el esqueleto viejo se libera con sus hijos.
func _detach_probe() -> void:
	if not is_instance_valid(probe):
		probe = ProbeS.new()
	elif probe.get_parent():
		probe.get_parent().remove_child(probe)

func _attach_probe() -> void:
	_detach_probe()
	var sk: Skeleton3D = g.actor.skel
	sk.add_child(probe)
	sk.move_child(probe, sk.get_child_count() - 1)
	var w = g.actor.weapon()
	probe.weapon = w
	probe.trace = OS.get_cmdline_user_args().has("--trace")
	probe.check_weapon = w != null
	if w:
		probe.weapon_butt = w.butt
		probe.weapon_muzzle = w.muzzle
		probe.butt_free = 0.22 if not w.is_pistol else 0.0

func _run_clip(id: String, role: String, wid: String) -> Dictionary:
	_detach_probe()
	g._fresh(wid if wid != "" else "m4a1")
	if wid == "m1911":
		g.actor.give_weapon("secondary", "m1911")
		g.actor.equip_now("secondary")
	g._select(id)
	if _prestowed(id):
		g.actor._back = 1.0                 # en el juego estos clips sólo corren sin fusil en la mano: ya está en la espalda
	await _settle()
	_attach_probe()
	if wid == "":
		probe.check_weapon = false
	var a: Animation = g.actor.ap.get_animation(id) if g.actor.ap else null
	var dur := clampf(a.length if a else 1.0, 0.6, 4.0)
	return await _measure(id, role, dur)

## Clips «espalda» que en el juego sólo se usan con cuchillo o sin arma en la mano (golpes de puño, cuchillo, machete, espada) o como
## reacción sin arma (con fusil en la mano el juego usa hit_small): el fusil ya está colgado en la espalda cuando empiezan.
func _prestowed(id: String) -> bool:
	for pre in ["punch_", "kick_front", "kick_side", "stab", "knife_idle", "lab_a_machete", "lab_a_sword", "lab_a_react_", "hit_gut_shot"]:
		if id.begins_with(pre):
			return true
	return id == "idle"

func _run_proc(p: String) -> Dictionary:
	_detach_probe()
	g._select("proc:" + p)
	await _settle()
	_attach_probe()
	return await _measure("proc:" + p, "procedural", 4.5)

func _settle() -> void:
	g.actor.cuadrar = not OS.has_environment("SIN_CUADRAR")      # para comparar con los clips sin la postura de combate
	for i in 24:                                                # (la postura entra en ~0,3 s)
		await get_tree().physics_frame

func _measure(id: String, role: String, dur: float) -> Dictionary:
	probe.reset()
	var t := 0.0
	while t < dur:
		await get_tree().process_frame
		t += get_process_delta_time()
		probe.t_now = t
		if not is_instance_valid(g.actor) or not is_instance_valid(probe):
			break
		if probe.get_parent() != g.actor.skel:
			_attach_probe()
		var w = g.actor.weapon()
		if w != probe.weapon:
			probe.weapon = w
	var where := []
	if probe.arm_max.r > LIMIT:
		where.append("der: " + probe.arm_where.r)
	if probe.arm_max.l > LIMIT:
		where.append("izq: " + probe.arm_where.l)
	if probe.weapon_max > LIMIT:
		where.append("arma: " + probe.weapon_where)
	print("RUN ", id, " der=", snappedf(probe.arm_max.r * 100.0, 0.1), " izq=", snappedf(probe.arm_max.l * 100.0, 0.1), " arma=", snappedf(probe.weapon_max * 100.0, 0.1), " ", " · ".join(where))
	return {"id": id, "role": role, "ar": probe.arm_max.r, "al": probe.arm_max.l, "w": probe.weapon_max if probe.check_weapon else -1.0, "where": " · ".join(where)}
