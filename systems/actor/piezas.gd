extends RefCounted
## PIEZAS DE ARMAS (dueño 25/12/2026: «miras, silenciadores, cargadores, culatas, cañones, grip, rieles, miras nocturnas, térmicas»). Qué es cada una y qué cambia:
## data/piezas.json. Dónde va en cada una de las 71 armas y de qué color es su metal: data/montajes.json (tools/piezas/montajes.py lo mide sobre la malla).
## Las lleva puestas el arma en la meta «piezas» = {lugar: id}. Sin class_name (paquete de código).

const EQUIPO := preload("res://systems/actor/equipo.gd")
const LUGARES := ["mira", "boca", "cano", "abajo", "lado", "carg", "culata"]
const RIEL_ALTO := 0.0096
static var _p := {}
static var _m := {}
static var _cortes := {}                   ## malla|arma → malla sin la mira de fábrica

static func _leer(r: String) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(r)) if FileAccess.file_exists(r) else null
	return d if d is Dictionary else {"_": {}}
static func todas() -> Dictionary:
	if _p.is_empty():
		_p = _leer("res://data/piezas.json")
	return _p
static func montaje(arma: String) -> Dictionary:
	if _m.is_empty():
		_m = _leer("res://data/montajes.json")
	return _m.get(arma, {})
static func ids() -> Array:
	return todas().keys().filter(func(k: String) -> bool: return not k.begins_with("_"))
static func ficha(id: String) -> Dictionary:
	return todas().get(id, {}) if not id.begins_with("_") else {}
static func nombre(id: String) -> String:
	return str(ficha(id).get("n", id))
static func nombre_lugar(l: String) -> String:
	return str(todas().get("_lugares", {}).get(l, l))

# ------------------------------------------------------------------------------------------------ ¿entra en esta arma?

static func es_pistola(arma: String) -> bool:
	var st: Dictionary = Firearm.all_stats().get(arma, {})
	return str(st.get("hold", "")) == "pistol" or str(st.get("class", "")) == "pistol"

static func admite(arma: String, id: String) -> bool:
	var f := ficha(id)
	var m := montaje(arma)
	var st: Dictionary = Firearm.all_stats().get(arma, {})
	if f.is_empty() or m.is_empty() or st.is_empty():
		return false
	var pist := es_pistola(arma)
	var rev := arma.begins_with("revolver")
	var clase := str(st.get("class", "rifle"))
	var bombeo := clase == "shotgun" and arma != "flat_shotgun_a"
	match str(f.s):
		"mira": return id == "mira_rmr" if pist else (not (bool(f.get("largas", false)) and id == "mira_larga") or clase in ["rifle", "sniper", "dmr"])
		"boca":
			if rev or arma == "shotgun_sawed": return false
			return id == "silenciador" if pist else true
		"cano":
			if pist or arma == "shotgun_sawed": return false
			return id == "canon_largo" or float(m.cano[2]) - float(m.cano[1]) > 0.075
		"abajo":
			if pist or bombeo or not m.has("abajo"): return false
			return id != "bipode" or not arma in ["m4dmr", "sniper_5"] and clase in ["rifle", "sniper", "dmr"]
		"lado":
			if pist: return id == "linterna_p" and not rev and m.has("abajo")
			return id != "linterna_p" and m.has("lado")
		"carg":
			if not m.has("carg") or rev: return false
			return id == "carg_amp" or (not pist and not clase in ["sniper", "dmr"] and arma != "p90")
		"culata":
			if pist: return false
			return (id == "culata_pleg") == bool(int(m.get("sin_culata", 0)))
	return false

static func lugares(arma: String) -> Array:
	return LUGARES.filter(func(l: String) -> bool: return ids().any(func(i: String) -> bool: return str(ficha(i).s) == l and admite(arma, i)))
static func para(arma: String, lugar: String) -> Array:
	return ids().filter(func(i: String) -> bool: return str(ficha(i).s) == lugar and admite(arma, i))

## Sólo las que entran, cada una en su lugar.
static func limpias(arma: String, pz) -> Dictionary:
	var r := {}
	if pz is Dictionary:
		for l in LUGARES:
			var i := str(pz.get(l, ""))
			if i != "" and str(ficha(i).get("s", "")) == l and admite(arma, i):
				r[l] = i
	return r

## Un surtido al azar para armas encontradas y rivales: `suerte` 0…1 (más piezas y mejores con contratos más difíciles).
static func al_azar(arma: String, suerte: float, rng: RandomNumberGenerator = null) -> Dictionary:
	var r := {}
	for l in LUGARES:
		var az := rng.randf() if rng else randf()
		if az > 0.12 + suerte * 0.42:
			continue
		var op := para(arma, l)
		var pesos := op.map(func(i: String) -> float: return pow(0.30 + suerte * 0.55, float(ficha(i).tier) - 1.0))
		var tot := 0.0
		for p in pesos: tot += p
		var q := (rng.randf() if rng else randf()) * tot
		for k in op.size():
			q -= pesos[k]
			if q <= 0.0:
				r[l] = op[k]
				break
	return r

static func valor(pz: Dictionary) -> int:
	var v := 0
	for l in pz:
		v += int(ficha(str(pz[l])).get("precio", 0))
	return v

# ------------------------------------------------------------------------------------------------ lo que cambia

static func de(w) -> Dictionary:
	return w.get_meta("piezas", {}) if w != null and is_instance_valid(w) else {}
static func clave(w) -> String:
	if w == null: return ""
	var pz := de(w)
	return str(w.id) if pz.is_empty() else "%s|%s" % [w.id, ",".join(pz.values())]
static func mira_de(w) -> Dictionary:
	return ficha(str(de(w).get("mira", "")))
static func ef(w, k: String, base := 1.0) -> float:
	return float(w.stats.get(k, base)) if w != null else base

## Las cifras del arma con sus piezas y su munición. Se recalculan siempre desde data/weapons.json (cambiar de munición las pisa: al_dia lo nota y las repone).
static func cifras(arma: String, pz: Dictionary, municion := "std") -> Dictionary:
	var st: Dictionary = Ammo.apply(Firearm.all_stats()[arma], arma, municion if municion in Ammo.TYPE_ORDER else "std")
	st["_pz"] = true
	for l in pz:
		var f := ficha(str(pz[l]))
		for k in f:
			match str(k):
				"recoil", "spread", "reload", "range", "damage", "speed", "mag": st[k] = float(st.get(k, 1.0)) * float(f[k])
				"ruido": st["noise"] = float(st.get("noise", 40.0)) * float(f[k])
				"mira": st["pz_mira"] = float(st.get("pz_mira", 1.0)) * float(f[k])
				"peso": st["pz_peso"] = float(st.get("pz_peso", 1.0)) * float(f[k])
				"cadera", "calor", "fogonazo": st["pz_" + str(k)] = float(st.get("pz_" + str(k), 1.0)) * float(f[k])
				"bipode": st["pz_bipode"] = float(f[k])
				"suppressed": st["suppressed"] = true
				"luz": st["pz_luz"] = 1
	if pz.get("lado", "") == "laser_v": st["pz_laser"] = 1
	st["mag"] = roundi(float(st.mag))
	return st

static func al_dia(w) -> void:
	if w != null and not w.stats.has("_pz") and not de(w).is_empty():
		w.stats = cifras(w.id, de(w), w.ammo_type)

## Le pone estas piezas al arma (y le saca las que tenía): cifras, forma y boca del caño. Devuelve los cartuchos que ya no entran en el cargador.
static func poner(w, pz: Dictionary) -> int:
	pz = limpias(w.id, pz)
	var antes := de(w)
	if antes == pz and (pz.is_empty() or w.stats.has("_pz")):
		return 0
	w.set_meta("piezas", pz)
	w.stats = cifras(w.id, pz, w.ammo_type) if not pz.is_empty() else (Ammo.apply(Firearm.all_stats()[w.id], w.id, w.ammo_type) if w.ammo_type in Ammo.TYPE_ORDER else Firearm.all_stats()[w.id])
	var sobra := maxi(w.mag - w.mag_cap(), 0)
	w.mag -= sobra
	_forma(w, pz)
	return sobra

# ------------------------------------------------------------------------------------------------ la forma

static func _forma(w, pz: Dictionary) -> void:
	if not w.has_meta("boca0"):
		w.set_meta("boca0", w.muzzle)
		w.set_meta("fondo0", w.butt)
		w.set_meta("sin_culata0", w.extended)
	var v = w.get_meta("n_piezas") if w.has_meta("n_piezas") else null
	if v != null and is_instance_valid(v):
		v.get_parent().remove_child(v)
		v.free()
	var a := armar(w.id, pz, false)
	w.muzzle = (w.get_meta("boca0") as Vector3) + (a.boca as Vector3)
	w.butt = (w.get_meta("fondo0") as Vector3) + (a.fondo as Vector3)
	w.extended = bool(w.get_meta("sin_culata0")) and not pz.has("culata")
	w.set_meta("n_piezas", a.n)
	w.add_child(a.n)
	for mi in w.model.find_children("*", "MeshInstance3D", true, false):
		if not mi.has_meta("malla0"):
			mi.set_meta("malla0", mi.mesh)
		var m0: Mesh = mi.get_meta("malla0")
		mi.mesh = sin_mira(m0, w.id, _en_arma(mi, w)) if pz.has("mira") else m0
	for k in ["clip_mats_dentro", "clip_mats_fuera"]:
		if w.has_meta(k): w.remove_meta(k)

## Copia del arma con sus piezas para mostrarla colgada, en el piso o en un menú (sin cifras).
static func copia(w) -> Node3D:
	return copia_de(w.id, de(w))
static func copia_de(arma: String, pz: Dictionary) -> Node3D:
	var f := Firearm.create(arma)
	if not pz.is_empty():
		poner(f, pz)
	var n := Node3D.new()
	var m: Node3D = f.model
	f.remove_child(m)
	n.add_child(m)
	if f.has_meta("n_piezas"):
		var p: Node3D = f.get_meta("n_piezas")
		f.remove_child(p)
		n.add_child(p)
	f.free()
	return n

static func _en_arma(mi: Node3D, w: Node) -> Transform3D:
	var x := Transform3D()
	var p: Node = mi
	while p != null and p != w:
		x = (p as Node3D).transform * x
		p = p.get_parent()
	return x

## Las piezas de `pz` acomodadas en el espacio del arma. {n, boca, fondo (cuánto se corren), mira (centro del visor), visor}
static func armar(arma: String, pz: Dictionary, primera: bool) -> Dictionary:
	var n := Node3D.new()
	n.name = "Piezas"
	var m := montaje(arma)
	var r := {"n": n, "boca": Vector3.ZERO, "fondo": Vector3.ZERO, "mira": null, "f": {}}
	if m.is_empty():
		return r
	var pone := func(modelo: String, x: Transform3D) -> void:
		var o := EQUIPO.objeto(modelo, primera)
		if o == null:
			return
		o.transform = x
		if not primera:
			o.visibility_range_end = 24.0                                # de lejos no se distinguen: no se dibujan
		var t: Array = m.get("tono_c" if modelo.begins_with("carg") else "tono", m.get("tono", [0.5, 0.5, 0.5]))
		o.set_instance_shader_parameter("tono", Vector3(t[0], t[1], t[2]))
		n.add_child(o)
	var pist := es_pistola(arma)
	var by := float(m.boca[0])
	var bz := float(m.boca[1])
	if pz.has("cano"):
		if pz.cano == "canon_largo":
			var e := clampf(float(m.boca[2]) / 0.0116, 0.95, 1.5)
			pone.call("canon_largo", Transform3D(Basis().scaled(Vector3(e, e, 1)), Vector3(0, by, bz)))
			bz -= 0.0860
		else:
			var largo := float(m.cano[2]) - bz - 0.008
			var e := clampf(float(m.cano[3]) / 0.0118, 0.9, 1.4)
			pone.call("canon_pesado", Transform3D(Basis().scaled(Vector3(e, e, clampf(largo / 0.128, 0.5, 1.5))), Vector3(0, by, bz)))
	if pz.has("boca"):
		var md: String = "silenciador_p" if pist else str(pz.boca)
		var rb := 0.0094 if pz.has("cano") and pz.cano == "canon_largo" else float(m.boca[2])
		var e := clampf(rb / float({"silenciador": 0.0165, "silenciador_p": 0.0140}.get(md, 0.0108)), 0.9, 1.7 if md.begins_with("sil") else 1.35)
		pone.call(md, Transform3D(Basis().scaled(Vector3(e, e, 1)), Vector3(0, by, bz)))
		bz -= {"silenciador": 0.175, "silenciador_p": 0.128, "freno": 0.052, "apagallamas": 0.046}.get(md, 0.0)
	r.boca = Vector3(0, 0, bz - float(m.boca[1]))
	if pz.has("mira"):
		var f := ficha(str(pz.mira))
		var y := float(m.riel[0])
		if not pist and int(m.riel[3]) == 0:
			pone.call("riel_sup", Transform3D(Basis(), Vector3(0, y - 0.001, float(m.mira_z))))
			y += RIEL_ALTO - 0.001
		pone.call(str(pz.mira), Transform3D(Basis(), Vector3(0, y - 0.0005, float(m.mira_z))))
		r.mira = Vector3(0, y + float(f.eje), float(m.mira_z))
		r.f = f
	if pz.has("abajo"):
		pone.call(str(pz.abajo), Transform3D(Basis(), Vector3(0, float(m.abajo[0]) + 0.003, float(m.abajo[1]))))
	if pz.has("lado"):
		if pz.lado == "linterna_p":
			pone.call("linterna_p", Transform3D(Basis(), Vector3(0, float(m.abajo[0]) + 0.002, float(m.abajo[1]))))
			r.luz = Vector3(0, float(m.abajo[0]) - 0.020, float(m.abajo[1]) - 0.045)
		else:
			var q: Array = m.lado
			if pz.lado == "laser_v":                                    # acostado contra el costado izquierdo: arriba taparía la mira
				pone.call("laser_v", Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(-float(q[0]) + 0.004, float(q[1]), float(q[2]))))
				r.laser = Vector3(-float(q[0]) - 0.018, float(q[1]) - 0.0135, float(q[2]) - 0.055)
			else:
				pone.call("linterna", Transform3D(Basis(), Vector3(float(q[0]) - 0.001, float(q[1]), float(q[2]))))
				r.luz = Vector3(float(q[0]) + 0.024, float(q[1]), float(q[2]) - 0.068)
	if pz.has("carg"):
		var q: Array = m.carg
		var tam: bool = pz.carg == "carg_tambor"
		var e := Vector3(clampf(float(q[3]) / 0.0128, 0.7, 1.5), 1.0, clampf(float(q[4]) / 0.0325, 0.45, 1.5))
		if tam: e = Vector3(e.x, 1.0, 1.0)
		elif pist: e.y = 0.62
		var b := Basis(Vector3.RIGHT, deg_to_rad(float(q[5])))
		var pos := Vector3(float(q[0]), float(q[1]), float(q[2])) + b.y * 0.004
		pone.call(str(pz.carg), Transform3D(b * Basis().scaled(e), pos))
	if pz.has("culata"):
		var q: Array = m.culata
		if pz.culata == "culata_pleg":
			pone.call("culata_pleg", Transform3D(Basis(), Vector3(0, float(q[0]), float(q[1]))))
			r.fondo = Vector3(0, -0.012, 0.205)
		else:
			pone.call("culata_cant", Transform3D(Basis().scaled(Vector3(clampf(float(q[3]) / 0.0180, 0.6, 1.5), clampf(float(q[2]) / 0.058, 0.6, 1.35), 1)), Vector3(0, float(q[0]), float(q[1]) - 0.001)))
			r.fondo = Vector3(0, 0, 0.026)
	return r

## La malla sin la mira que traía de fábrica (los triángulos que caen enteros adentro de las cajas medidas).
static func sin_mira(m: Mesh, arma: String, x: Transform3D) -> Mesh:
	var cajas: Array = montaje(arma).get("saca", [])
	var quita: Array = montaje(arma).get("quita", [])           # [desde, cuántos] triángulos, contando todas las superficies de corrido
	if (cajas.is_empty() and quita.is_empty()) or m == null:
		return m
	var k := "%d|%s" % [m.get_instance_id(), arma]
	if _cortes.has(k):
		return _cortes[k]
	var bs: Array[AABB] = []
	for c in cajas:
		bs.append(AABB(Vector3(c[0], c[1], c[2]), Vector3(c[3] - c[0], c[4] - c[1], c[5] - c[2])))
	var a := ArrayMesh.new()
	var van := 0
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var den := PackedByteArray()
		den.resize(v.size())
		for i in v.size():
			var p := x * v[i]
			for b in bs:
				if b.has_point(p):
					den[i] = 1
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var no := PackedInt32Array()
		for i in range(0, ix.size(), 3):
			var fuera := den[ix[i]] + den[ix[i + 1]] + den[ix[i + 2]] == 3
			for q in quita:
				if van >= int(q[0]) and van < int(q[0]) + int(q[1]):
					fuera = true
			van += 1
			if not fuera:
				no.append_array([ix[i], ix[i + 1], ix[i + 2]])
		arr[Mesh.ARRAY_INDEX] = no if no.size() > 0 else PackedInt32Array([0, 0, 0])
		a.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		a.surface_set_material(s, m.surface_get_material(s))
	_cortes[k] = a
	return a

# ------------------------------------------------------------------------------------------------ aumento y visión

## Aumento al apuntar (0 = el de siempre del arma). `lejos` = m hasta lo que hay en el centro de la vista al empezar a apuntar.
static func aumento(w, primera: bool, lejos := 99.0) -> float:
	var f := mira_de(w)
	if f.is_empty():
		return 0.0
	if f.has("z_cerca") and lejos < 11.0:
		return float(f.z_cerca)
	return float(f.z1 if primera else f.z3)
