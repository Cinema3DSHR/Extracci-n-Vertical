extends Node3D
## VISTA EN 1.ª PERSONA: los brazos y el arma que ve el propio jugador (dueño 24/12/2026: «que se vean muy bien las manos, que tomen bien los fusiles… y
## que la cámara no se meta dentro del fusil»). Es un modelo aparte del personaje: sólo existe en la pantalla de uno; los demás lo ven entero, en 3.ª persona.
##  * Sigue a la cámara; todo se calcula en el espacio de la cámara (x derecha, y arriba, −z adelante), en metros reales.
##  * Los shaders *_1p lo proyectan con su propio campo visual y su propia profundidad: ni entra en las paredes ni lo corta la cámara.
##  * AGARRE: data/agarres_1p.json (tools/brazos_1p/resolver_agarre.py y resolver_objetos.py): por arma, dónde va cada mano y cuánto se dobla cada
##    falange, resuelto con choque real contra la malla: los dedos tocan el arma y no entran.
##  * El brazo izquierdo es el derecho en un espejo (escala −1). El HOMBRO IZQUIERDO espeja todo junto (arma y manos): el mismo contacto, del otro lado.
##  * Corredera de las pistolas y bombeo de las escopetas se mueven de verdad (data/partes_1p.json); el cargador sale y entra en la mano.
## Sin class_name (se carga con preload): viaja en el paquete de código; la malla y las texturas, en el paquete «brazos».

const DET := preload("res://systems/render/detalle.gd")
const Opt := preload("res://systems/map/c90_options.gd")
const MV := preload("res://systems/actor/c90_moves.gd")
const ActorS := preload("res://systems/actor/c90_actor.gd")
const EQUIPO := preload("res://systems/actor/equipo.gd")
const AOP := preload("res://systems/actor/agarre_op.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const CARG := preload("res://systems/inventory/cargadores.gd")
const LENTE := preload("res://systems/actor/lente.gd")
const RASTRO := preload("res://systems/core/rastro.gd")
const SHOTS := preload("res://systems/map/c90_shots.gd")
const SH_BRAZO := preload("res://systems/render/brazo_1p.gdshader")
const SH_ARMA := preload("res://systems/render/arma_1p.gdshader")
const SH_CLIP := preload("res://systems/render/arma_1p_clip.gdshader")
const SH_LISO := preload("res://systems/render/liso_1p.gdshader")
const SH_FUEGO := preload("res://systems/render/fogonazo_1p.gdshader")
const FOCO := 1.9210                       ## 1 / tan(55°/2): el mismo que vista_1p.gdshaderinc
const TODO := AABB(Vector3(-60, -60, -60), Vector3(120, 120, 120))      ## nunca se descarta por estar fuera del campo de la cámara del mundo
## Puño cerrado (15 falanges × [flexión, costado]): el pulgar cruza por delante del índice y el mayor.
const PUNO := [-34.0, 50.0, 14.0, 0.0, 66.0, 0.0,  62.0, 2.0, 92.0, 0.0, 56.0, 0.0,  66.0, -6.0, 90.0, 0.0, 52.0, 0.0,  69.0, -12.0, 88.0, 0.0, 50.0, 0.0,  72.0, -20.0, 88.0, 0.0, 52.0, 0.0]
const DEDOS := ["Pulgar", "Indice", "Mayor", "Anular", "Menique"]
const ESPEJO := Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)), Vector3.ZERO)

## Los colores de Oliver sin camuflaje: [guante: tela, goma, cuero, detalle] y [manga: cuatro tonos].
const ROPA := [["3a3d38", "17181a", "2b2a27", "565c50"], ["3a3d42", "3a3d42", "42454a", "33363a"]]

var jugador                                ## c90_actor
var camara: Camera3D                       ## c90_camera
var activo := false
var apuntar := 0.0                         ## 0 = cadera … 1 = mira en el ojo (lo pone la cámara)

var _esp: Node3D                           ## escala x −1 con el arma en el hombro izquierdo
var _der: Brazo
var _izq: Brazo
var _mats_brazo: Array = []
var _armas := {}                           ## arma → {n, quieta, movil, cargador, …}
var _a := {}                               ## la que está en la mano
var _wid := ""
var _clave := ""                           ## arma + piezas puestas: si cambia una mira, se vuelve a armar
var _ag := {}                              ## agarres del arma actual
static var _datos := {}
static var _partes := {}

# ---- estado de la animación
var _t := 0.0
var _paso := 0.0                           ## fase del paso (vueltas)
var _pies := 0.0
var _anda := 0.0
var _corre := 0.0
var _baja := 1.0                           ## 1 = brazos abajo, fuera de la pantalla
var _lado := 1.0                           ## +1 hombro derecho, −1 izquierdo (en espejo): cambia en el medio del cambio de hombro
const CAMBIO_T := 0.62                     ## s del cambio de hombro
var _de_lado := 1.0                        ## hombro del que sale el cambio
var _cambio := 0.0                         ## 0 = quieta en `_de_lado` … 1 = llegó al otro hombro
var _cam_b := Basis()
var _arr := Vector3.ZERO                   ## arrastre del arma al girar la vista (rad)
var _arr_v := Vector3.ZERO
var _rp := Vector3.ZERO                    ## retroceso: corrimiento (m) y giro (rad), con resortes
var _rp_v := Vector3.ZERO
var _rr := Vector3.ZERO
var _rr_v := Vector3.ZERO
var _empuje := 0.0                         ## 0 … 1: cuánto viene empujando la ráfaga (sube con cada tiro, baja sola)
var _peso := 0.0                           ## lo mismo con la inercia del arma: se hunde en el hombro, aguanta ahí y al soltar vuelve pasándose un poco
var _peso_v := 0.0
var _golpe_k := 1.0
var _lado_r := 1.0
var _corr := 0.0                           ## corredera: 0 adelante … 1 atrás
var _corr_t := 9.0
var _fuego_t := 0.0
var _gat := 0.0
var _rec := {}                             ## recarga en curso
var _pared := 0.0
var _cae := 0.0
var _golpe_t := -1.0                       ## puño / cuchillo
var _golpe_mano := 0
var _granada := 0.0
var wx := Transform3D()                    ## arma en el espacio de la cámara (sin espejar), la del último cuadro
var _fuego: MeshInstance3D
var _vainas: Array = []
var _vaina_i := 0
var _objs := {}
var _mira: Node3D                          ## máscara de la mira telescópica
var _lupa: LENTE                           ## la cámara de las miras con aumento que se ven desde el arma
var _punto: MeshInstance3D                 ## punto rojo de las miras de reflejo (no depende del láser)

# ================================================================ BRAZO

class Brazo:
	var nodo: Node3D
	var sk: Skeleton3D
	var i := {}
	var mano: int
	var rest: Array[Transform3D] = []      ## descanso global de cada hueso
	var loc: Array[Quaternion] = []        ## descanso local
	var l1 := 0.25
	var l2 := 0.26
	var medio := 0.13
	var rel: Basis                         ## antebrazo → mano en descanso
	var n_ante: Vector3                    ## normal del plano del codo, en el marco del antebrazo y del brazo
	var n_brazo: Vector3
	var falanges := PackedInt32Array()
	var tope_m := 0.66                     ## cuánto se dobla la muñeca como máximo (rad)
	func _init(n: Node3D) -> void:
		nodo = n
		sk = n.find_children("*", "Skeleton3D", true, false)[0]
		for b in sk.get_bone_count():
			i[sk.get_bone_name(b)] = b
			rest.append(sk.get_bone_global_rest(b))
			loc.append(sk.get_bone_rest(b).basis.get_rotation_quaternion())
		mano = i["Mano"]
		var h: Vector3 = rest[i["Brazo"]].origin
		var c: Vector3 = rest[i["Antebrazo1"]].origin
		var m: Vector3 = rest[mano].origin
		l1 = h.distance_to(c)
		l2 = c.distance_to(m)
		medio = c.distance_to(rest[i["Antebrazo2"]].origin)
		var ab: Basis = rest[i["Antebrazo2"]].basis.orthonormalized()
		rel = ab.inverse() * rest[mano].basis.orthonormalized()
		var nn := (c - h).cross(m - c).normalized()
		n_ante = ab.inverse() * nn
		n_brazo = rest[i["Brazo"]].basis.orthonormalized().inverse() * nn
		for d in DEDOS:
			for k in 3:
				falanges.append(i[d + str(k + 1)])
	## Pone la mano en `m` (transform del hueso Mano) con los dedos `d` (15 falanges × [flexión, costado] en grados) y acomoda antebrazo, codo y brazo.
	func poner(m: Transform3D, d: PackedFloat32Array, hombro: Vector3, polo: Vector3) -> void:
		var mb := m.basis.orthonormalized()
		var p := m.origin
		var v := p - hombro
		var dist := v.length()
		var tope := (l1 + l2) * 0.985
		if dist > tope:                                              # el hombro acompaña: el brazo no se estira
			hombro += v / dist * (dist - tope)
			v = p - hombro
			dist = tope
		dist = maxf(dist, absf(l1 - l2) + 0.02)
		var dir := v / maxf(v.length(), 1e-4)
		var a := (l1 * l1 - l2 * l2 + dist * dist) / (2.0 * dist)
		var alto := sqrt(maxf(l1 * l1 - a * a, 0.0))
		var pl := (polo - dir * polo.dot(dir)).normalized()
		var codo := hombro + dir * a + pl * alto
		# la muñeca no se quiebra: si el antebrazo queda a más de 38° de la línea de la mano, el codo se corre
		var f := (p - codo).normalized()
		var nat := (mb * rel.inverse()).y.normalized()
		var ang := f.angle_to(nat)
		if ang > tope_m:
			f = nat.slerp(f, tope_m / ang).normalized() if ang < 3.0 else nat
			codo = p - f * l2
			hombro = codo + (hombro - codo).normalized() * l1
		var ideal := mb * rel.inverse()
		var a2 := Basis(Quaternion(ideal.y.normalized(), f)) * ideal
		var n := (codo - hombro).cross(p - codo)
		n = n.normalized() if n.length() > 0.004 else pl.cross(dir).normalized()
		var n0 := a2 * n_ante
		n0 = (n0 - f * n0.dot(f)).normalized()
		var n1 := (n - f * n.dot(f)).normalized()
		var tau := clampf(n0.signed_angle_to(n1, f), -1.7, 1.7)
		var a1 := Basis(f, tau * 0.55) * a2                            # el giro de la muñeca se reparte a lo largo del antebrazo
		var by := (codo - hombro).normalized()
		var bb0 := a1 * (rest[i["Antebrazo1"]].basis.orthonormalized().inverse() * rest[i["Brazo"]].basis.orthonormalized())
		var bb := Basis(Quaternion(bb0.y.normalized(), by)) * bb0
		var g0 := Transform3D(bb, hombro)
		var g1 := Transform3D(a1, codo)
		var g2 := Transform3D(a2, codo + f * medio)
		var g3 := Transform3D(mb, p)
		_pose(i["Brazo"], g0)
		_pose(i["Antebrazo1"], g0.affine_inverse() * g1)
		_pose(i["Antebrazo2"], g1.affine_inverse() * g2)
		_pose(mano, g2.affine_inverse() * g3)
		for k in 15:
			sk.set_bone_pose_rotation(falanges[k], loc[falanges[k]] * Quaternion(Vector3.RIGHT, deg_to_rad(d[k * 2])) * Quaternion(Vector3.BACK, deg_to_rad(d[k * 2 + 1])))
	func _pose(b: int, x: Transform3D) -> void:
		sk.set_bone_pose_position(b, x.origin)
		sk.set_bone_pose_rotation(b, x.basis.get_rotation_quaternion())

# ================================================================ ARMADO

static func datos() -> Dictionary:
	if _datos.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/agarres_1p.json"))
		_datos = d if d is Dictionary else {"-": {}}
		var p = JSON.parse_string(FileAccess.get_file_as_string("res://data/partes_1p.json"))
		_partes = p if p is Dictionary else {}
	return _datos

func _ready() -> void:
	name = "Brazos1P"
	process_priority = 20                      # después de la cámara
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	datos()
	_esp = Node3D.new()
	add_child(_esp)
	if not disponible():
		visible = false
		return
	var pk := load("res://assets/brazos/brazo.glb") as PackedScene
	for l in 2:
		var n := pk.instantiate() as Node3D
		var cont := Node3D.new()
		cont.scale = Vector3(1 if l == 0 else -1, 1, 1)
		_esp.add_child(cont)
		cont.add_child(n)
		var b := Brazo.new(n)
		if l == 0: _der = b
		else: _izq = b
	for g in ["guante", "manga"]:
		var m := ShaderMaterial.new()
		m.shader = SH_BRAZO
		for x in ["detalle", "normal", "zonas"]:
			m.set_shader_parameter("tex_" + x, load("res://assets/brazos/%s_%s.webp" % [g, x]))
		_mats_brazo.append(m)
	for b in [_der, _izq]:
		for mi in b.nodo.find_children("*", "MeshInstance3D", true, false):
			mi.set_meta("entera", mi.mesh)
			_preparar(mi)
			mi.material_override = _mats_brazo[0 if str(mi.name).begins_with("guante") else 1]
	_fuego = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	_fuego.mesh = q
	var mf := ShaderMaterial.new()
	mf.shader = SH_FUEGO
	_fuego.material_override = mf
	_fuego.visible = false
	_preparar(_fuego)
	_esp.add_child(_fuego)
	vestir()
	_detalle()
	Settings.changed.connect(_detalle)
	visible = false

## AJUSTES › IMAGEN › Detalle: los brazos ocupan media pantalla y son más de la mitad de los triángulos de la 1.ª persona. Están siempre a la misma distancia, así
## que la versión se elige directo por el porcentaje.
var _det := 100
static var _mallas_det := {}
func _detalle() -> void:
	if _det == Opt.detalle:
		return
	_det = Opt.detalle
	_clave = "·"                                                       # el arma también cambia de versión: se rearma en el próximo cuadro
	var n: int = {75: 1, 50: 2, 25: 3}.get(_det, 0)
	for b in [_der, _izq]:
		for mi in b.nodo.find_children("*", "MeshInstance3D", true, false):
			if not mi.has_meta("entera"):
				continue
			var k := "%s/%d" % [mi.name, n]
			if not _mallas_det.has(k):
				_mallas_det[k] = DET.fija(mi.get_meta("entera"), "brazo/" + str(mi.name), n)
			mi.mesh = _mallas_det[k]

static func _preparar(mi: GeometryInstance3D) -> void:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = TODO
	mi.lod_bias = 32.0
	mi.layers = LENTE.CAPA                                             # la lente de una mira con aumento no ve el arma ni las manos propias

func vestir() -> void:
	var r := ROPA
	for p in 2:
		for k in 4:
			_mats_brazo[p].set_shader_parameter("c%d" % k, Color(r[p][k]))
	var t := str(jugador.get_meta("camo", "")) if jugador else ""
	_mats_brazo[1].set_shader_parameter("con_camo", 1.0 if t != "" else 0.0)
	if t != "":
		_mats_brazo[1].set_shader_parameter("camo", load("res://assets/equipo/camo_%s.webp" % t))

func liso(c: Color, brillo := 0.2, plano := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SH_LISO
	m.set_shader_parameter("color", c)
	m.set_shader_parameter("brillo", brillo)
	m.set_shader_parameter("plano", plano)
	return m

static func _xf(a: Array) -> Transform3D:
	return Transform3D(Basis(Vector3(a[0], a[3], a[6]), Vector3(a[1], a[4], a[7]), Vector3(a[2], a[5], a[8])), Vector3(a[9], a[10], a[11]))

static func _dedos(d: Dictionary) -> PackedFloat32Array:
	var r := PackedFloat32Array()
	for n in DEDOS:
		for k in 3:
			var q: Array = d.get(n + str(k + 1), [0, 0])
			r.append(float(q[0]))
			r.append(float(q[1]))
	return r

## [transform, dedos] de una mano guardada (o vacío).
static func _toma(d: Dictionary, l: String) -> Array:
	var q = d.get(l)
	return [_xf(q.xf), _dedos(q.d)] if q is Dictionary else []

## Arma lista para 1.ª persona (una vez por arma): las mallas de siempre con el shader propio, la corredera / el bombeo aparte y el cargador suelto.
## `tam` = armarla como si tuviera puesto ese otro cargador (se deja lista en la carga: al recargar no se arma nada).
func _armar(w: Firearm, tam = null) -> Dictionary:
	var nv := DET.nivel_1p()
	var pz: Dictionary = PZ.de(w).duplicate()
	if tam != null:
		pz.erase("carg")
		if tam != "":
			pz["carg"] = CARG.PIEZA[tam]
			pz = PZ.limpias(w.id, pz)
	var clave := "%s|%d" % [w.id if pz.is_empty() else "%s|%s" % [w.id, ",".join(pz.values())], nv]
	var resto := pz.duplicate()
	resto.erase("carg")
	resto["nv"] = nv
	if _armas.has(clave):
		return _armas[clave]
	for k in _armas.keys():                                            # la misma arma con otras piezas u otro detalle: ya no se usa
		if str(k).get_slice("|", 0) == w.id and _armas[k].resto != resto:      # (con otro tamaño de cargador sí se guarda: se cambia al recargar)
			_armas[k].n.queue_free()
			_armas[k].carg.queue_free()
			_armas.erase(k)
	var f := Firearm.create(w.id)
	ActorS.ajustar_arma(f)
	var n := Node3D.new()
	_esp.add_child(n)
	var pa := PZ.armar(w.id, pz, true)
	n.add_child(pa.n)
	for q in pa.n.get_children() + pa.carg.get_children():
		if q != pa.carg:
			_preparar(q)
		if str(_partes.get(w.id, {}).get("tipo", "")) == "corredera" and str(q.name).begins_with("mira"):      # atornillada a la corredera: va y viene con ella
			q.set_meta("corredera", true)
	var pt: Dictionary = _partes.get(w.id, {})
	var caja = f.get_meta("mag_box") if f.has_meta("mag_box") else null
	var movil := Node3D.new()
	var carg := Node3D.new()
	n.add_child(movil)
	_esp.add_child(carg)
	var tambor: bool = pz.get("carg", "") == "carg_tambor"
	if pa.carg.get_child_count() > 0:                                 # el ampliado o el tambor también van en la mano
		var q: Node3D = pa.carg.duplicate()
		for h in q.get_children():
			_preparar(h)
		carg.add_child(q)
	carg.visible = false
	for q in pa.n.get_children():
		if q.has_meta("corredera"):
			q.reparent(movil, false)
	var mats := []                         # [malla, superficie, normal, sin cargador]
	for src in f.model.find_children("*", "MeshInstance3D", true, false):
		var x := Transform3D()
		var p: Node = src
		while p != null and p != f:
			x = (p as Node3D).transform * x
			p = p.get_parent()
		var quieta := MeshInstance3D.new()
		var parte: bool = pt.has("tipo") and src.mesh.has_meta("partes")
		quieta.mesh = PZ.recortar(src.mesh, pz, nv, PZ.G_MOVIL if parte else 0)
		var mov: MeshInstance3D = null
		if parte:
			mov = MeshInstance3D.new()
			mov.mesh = PZ.recortar(src.mesh, pz, nv, 0, PZ.G_MOVIL)
			mov.transform = x
			_preparar(mov)
			movil.add_child(mov)
		quieta.transform = x
		_preparar(quieta)
		n.add_child(quieta)
		var car: MeshInstance3D = null
		if caja != null and not tambor:
			car = MeshInstance3D.new()
			car.mesh = PZ.parte(src.mesh, 0, nv)
			car.transform = x
			_preparar(car)
			carg.add_child(car)
		for s in src.mesh.get_surface_count():
			var o := src.get_active_material(s) as ShaderMaterial
			var m := _mat(o, SH_ARMA)
			quieta.set_surface_override_material(s, m)
			if mov:
				mov.set_surface_override_material(s, m)
			var sin_c: ShaderMaterial = null
			if caja != null:
				sin_c = _mat(o, SH_CLIP)
				var con := _mat(o, SH_CLIP)
				for q in [[sin_c, 1.0], [con, -1.0]]:
					q[0].set_shader_parameter("clip_c", Vector3(caja.c[0], caja.c[1], caja.c[2]))
					q[0].set_shader_parameter("clip_h", Vector3(caja.h[0], caja.h[1], caja.h[2]))
					q[0].set_shader_parameter("clip_modo", q[1])
				if car:
					car.set_surface_override_material(s, con)
			mats.append([quieta, s, m, sin_c])
	var tp: Array = datos().get(w.id, {}).get("tapa", [])
	if caja != null and tp.size() == 5:                              # la punta del cargador (el modelo la trae cortada en el brocal) y su primer cartucho
		var hx := clampf(tp[2], 0.008, 0.014)
		var hz := clampf(tp[3], 0.012, 0.045)
		for q in [[_caja(hx * 1.8, 0.036, hz * 1.86), Vector3(tp[0], tp[4] + 0.010, tp[1]), Color("232527"), 0.35, 0.0],
				[_cil(hx * 0.42, hx * 0.50, hz * 1.5), Vector3(tp[0], tp[4] + 0.030, tp[1]), Color("c79a45"), 0.9, PI * 0.5]]:
			var mt := MeshInstance3D.new()
			mt.mesh = q[0]
			mt.position = q[1]
			mt.rotation.x = q[4]
			mt.material_override = liso(q[2], q[3])
			_preparar(mt)
			carg.add_child(mt)
	var mk: Dictionary = Firearm.models().get(str(f.stats.model), {}).get("markers", {})
	var s0: Array = mk.get("Sight", [0, f.muzzle.y + 0.04, 0])
	var aj: Dictionary = datos().get(w.id, {}).get("ajuste", {})
	if aj.has("mira"):
		s0 = aj.mira
	var md: Array = aj.get("mira_d", [0.0, 0.0])           # cm del borde de arriba (la marca del modelo) al centro del visor o del anillo
	s0 = [float(s0[0]) + float(md[0]) * 0.01, float(s0[1]) + float(md[1]) * 0.01, s0[2]]
	var clase := str(w.stats.get("class", "rifle"))
	var ojo := float(datos().get(w.id, {}).get("ojo", 0.30))
	var fm: Dictionary = pa.f
	var ojo0 := float(s0[2]) + ojo                                     # dónde queda el ojo con la mira de fábrica
	if pa.mira != null:                                                # con otra mira, el ojo queda donde estaba y apunta por el centro del visor nuevo
		ojo = clampf(ojo0 - (pa.mira as Vector3).z, 0.13, 0.42)
		s0 = [pa.mira.x, pa.mira.y, pa.mira.z]
	var vidrio: MeshInstance3D = null
	if fm.has("lente") and not bool(fm.get("grande", false)):          # el zoom va en el vidrio de atrás: el ojo se arrima hasta que la lente mide `h` medias pantallas
		var rl := float(fm.lente[1])
		ojo = float(fm.lente[0]) + rl * FOCO / float(fm.get("h", LUPA_H))
		_con_lupa()
		vidrio = MeshInstance3D.new()
		vidrio.mesh = LENTE.vidrio(_marcas(str(fm.ret)), float(fm.lente[2]) / rl)
		var ml := ShaderMaterial.new()
		ml.shader = LENTE.SH
		ml.set_shader_parameter("img", _lupa.vp.get_texture())
		ml.set_shader_parameter("modo", float(fm.get("ve", 0)))
		vidrio.material_override = ml
		vidrio.scale = Vector3(rl, rl, rl)
		vidrio.position = (pa.mira as Vector3) + Vector3(0, 0, float(fm.lente[0]))
		_preparar(vidrio)
		n.add_child(vidrio)
	var r := {"n": n, "movil": movil, "carg": carg, "n_carg": pa.carg, "tambor": tambor, "mats": mats, "sin": false, "parte": str(pt.get("tipo", "")), "viaje": float(pt.get("viaje", 0.0)), "caja": caja,
		"grip": f.grip, "boca": f.muzzle + (pa.boca as Vector3), "fondo": f.butt + (pa.fondo as Vector3), "apoyo": f.support, "mira": Vector3(s0[0], s0[1], s0[2]), "ajuste": aj, "ojo": ojo, "vis": fm, "luz": pa.get("luz"), "piezas": pa.n, 
		"clase": clase, "pistola": f.is_pistol or clase == "pistol", "telescopio": clase in ["sniper", "dmr"] and not bool(aj.get("sin_telescopio", false)) if fm.is_empty() else bool(fm.get("grande", false)), "lente": vidrio, "laser": pa.laser,
		"mira2": pa.mira2, "ojo2": clampf(ojo0 - (pa.mira2 as Vector3).z, 0.13, 0.42) if pa.mira2 != null else 0.0,
		"ret": str(fm.get("ret", "")) if not fm.is_empty() else ("punto" if bool(aj.get("punto", false)) else "")}
	f.free()
	r["resto"] = resto
	_armas[clave] = r
	return r

func _mat(o: ShaderMaterial, sh: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = sh
	if o != null:
		for u in ["tex_color", "tex_normal", "tex_orm"]:
			m.set_shader_parameter(u, o.get_shader_parameter(u))
	return m

func _sin_cargador(on: bool) -> void:
	if _a.is_empty() or _a.sin == on:
		return
	_a.sin = on
	_a.n_carg.visible = not on
	if _a.caja == null:
		return
	for q in _a.mats:
		(q[0] as MeshInstance3D).set_surface_override_material(q[1], q[3] if on else q[2])

func _tomar_arma(w: Firearm) -> void:
	var rec: Dictionary = _rec if w != null and w.id == _wid and w.reloading else {}      # a mitad de la recarga cambió el tamaño del cargador: sigue donde iba
	if not _a.is_empty():
		_sin_cargador(false)
		_a.n.visible = false
		_a.carg.visible = false
	_wid = w.id if w else ""
	_clave = PZ.clave(w)
	_reflex = false
	_seg = 0.0
	_a = _armar(w) if w else {}
	_ag = {}
	if w:
		_a.n.visible = true
		var d: Dictionary = datos().get(w.id, {})
		_ag = {"r": _toma(d, "r"), "l": _apoyo_corrido(_toma(d, "l"), _a.ajuste), "m": _toma(d, "m"), "gat": PackedFloat32Array()}
		var tm := PZ.toma_de(w.id, PZ.de(w))
		var mp := AOP.de_manopla("1p", str(tm[0]))          # con empuñadura delantera, la mano de apoyo va ahí; al sacarla, vuelve al guardamanos
		if not mp.is_empty():
			var mt := _xf(mp.xf)
			mt.origin += tm[1]
			_ag.l = [mt, _dedos(mp.d)]
		elif not _ag.l.is_empty():                           # con algo abajo del guardamanos, la mano se corre para atrás lo que haga falta
			_ag.l[0] = (_ag.l[0] as Transform3D).translated(Vector3(0, 0, PZ.RI.corre_mano(w.id, PZ.de(w))))
		var dg: Dictionary = (d.get("r", {}).get("d", {}) as Dictionary).duplicate()
		dg.merge(d.get("r_gatillo", {}), true)
		_ag.gat = _dedos(dg)
	_rec = rec
	_corr = 0.0
	_corr_t = 9.0

## Mano de apoyo corrida sobre el guardamano (cm; el riel es parejo: se corre sin volver a resolver los dedos).
static func _apoyo_corrido(m: Array, aj: Dictionary) -> Array:
	var c = aj.get("apoyo_d")
	if c is Array and not m.is_empty():
		m[0] = (m[0] as Transform3D).translated(Vector3(-float(c[0]), float(c[1]), float(c[2])) * 0.01)      # (la mano izquierda se guarda espejada)
	return m

# ================================================================ encender / apagar

## Los brazos viajan en su propio paquete («brazos»): si todavía no bajó, se juega en 3.ª persona (c90_game._vista).
static var _estan := false                 ## una vez que están, están: se preguntaba al disco en cada cuadro
static func disponible() -> bool:
	_estan = _estan or ResourceLoader.exists("res://assets/brazos/brazo.glb")
	return _estan

func encender(on: bool) -> void:
	if on == activo:
		return
	activo = on
	visible = on
	_baja = 1.0
	if on:
		vestir()
		_cam_b = camara.global_basis if camara else Basis()
		if not jugador.pateo.is_connected(_tiro):
			jugador.pateo.connect(_tiro)

## Punto del mundo que se ve en el mismo lugar de la pantalla (y a la misma distancia) que `p` (espacio de la cámara, SIN espejar): el arma propia se
## proyecta con otro campo visual que el mundo; el láser y las estelas tienen que nacer donde se ve la boca.
func al_mundo(p: Vector3) -> Vector3:
	var q := Vector3(p.x * _lado, p.y, p.z)
	var k := FOCO * tan(deg_to_rad(camara.fov) * 0.5)
	return camara.global_transform * Vector3(q.x * k, q.y * k, q.z)

func boca() -> Vector3:
	return al_mundo(wx * (_a.boca as Vector3)) if not _a.is_empty() else camara.global_position
func sale_laser() -> Vector3:              ## el vidrio del aparato láser
	if _a.is_empty() or _a.laser == null:
		return boca()
	return al_mundo(wx * (_derecha() * (_a.laser as Vector3)))
func apunta_bien() -> bool:                 ## el cañón mira al centro (no corriendo, ni recargando, ni bajando el arma)
	return activo and not _a.is_empty() and _baja < 0.05 and _corre < 0.15 and _rec.is_empty() and _golpe_t < 0.0 and _cambio <= 0.0

# ================================================================ TIRO

func _tiro(g: float) -> void:
	if not activo or _a.is_empty():
		return
	var pist: bool = _a.pistola
	var k := (0.72 + 0.11 * minf(g, 7.0)) * (1.25 if jugador._sin_tiro_ant > 0.35 else 1.0)      # el primer tiro de la ráfaga se siente más
	_golpe_k = k
	_lado_r = -_lado_r if randf() < 0.72 else _lado_r                  # cabecea para un lado y para el otro, sin ser un péndulo
	_rp_v += Vector3(0.10 * _lado_r + randf_range(-0.06, 0.06), 0.16 if pist else 0.10, 1.9 if pist else 2.5) * k
	_rr_v += Vector3(4.6 if pist else 2.3, (0.7 + randf_range(-0.5, 0.5)) * _lado_r, (2.1 + randf_range(-0.8, 0.8)) * _lado_r) * k
	_empuje += (1.0 - _empuje) * (0.20 if pist else 0.30)
	_corr_t = 0.0
	_fuego_t = 0.045
	var w: Firearm = jugador.weapon()
	var sil: bool = w != null and bool(w.stats.get("suppressed", false))
	_fuego.visible = true
	var mf: ShaderMaterial = _fuego.material_override
	mf.set_shader_parameter("semilla", randf() * TAU)
	var fg := clampf(PZ.ef(w, "pz_fogonazo"), 0.0, 1.3) if w != null else 1.0
	mf.set_shader_parameter("fuerza", 0.25 if sil else minf(fg, 1.0))
	var esc := (0.12 if pist else (0.26 if _a.clase in ["shotgun", "sniper"] else 0.18)) * randf_range(0.85, 1.2) * (0.5 if sil else lerpf(0.5, 1.0, fg)) * lerpf(1.0, 0.7, apuntar)
	_fuego.scale = Vector3.ONE * esc
	_brillo(0.15 if sil else 0.55)
	if _a.clase != "shotgun" and _a.parte != "bombeo" and not _wid.begins_with("revolver") and _a.clase != "sniper":
		_vaina()

func _brillo(v: float) -> void:
	for m in _mats_brazo:
		m.set_shader_parameter("destello", v * 0.35)
	for q in _a.get("mats", []):
		for j in [2, 3]:
			if q[j] != null:
				q[j].set_shader_parameter("destello", v)

## La vaina salta por la derecha del cajón, también desde el hombro izquierdo (6 que se reusan).
func _vaina() -> void:
	if _vainas.size() < 6:
		var mi := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.0042
		c.bottom_radius = 0.0048
		c.height = 0.030
		c.radial_segments = 8
		c.rings = 0
		mi.mesh = c
		mi.material_override = liso(Color("c79a45"), 0.9)
		_preparar(mi)
		_esp.add_child(mi)
		_vainas.append({"n": mi, "t": 9.0, "v": Vector3.ZERO, "g": Vector3.ZERO})
	_vaina_i = (_vaina_i + 1) % _vainas.size()
	var v: Dictionary = _vainas[_vaina_i]
	var p: Vector3 = (_a.boca as Vector3).lerp(_a.fondo, 0.30 if _a.pistola else 0.46) + Vector3(0.012 * _lado, 0.004, 0)
	if _a.pistola:
		p.z = (_a.grip as Vector3).z - 0.035
	v.n.transform = Transform3D(wx.basis * Basis(Vector3.RIGHT, PI * 0.5), wx * p)
	v.t = 0.0
	v.v = wx.basis * Vector3(randf_range(1.3, 2.0) * _lado, randf_range(0.7, 1.3), randf_range(0.1, 0.6))
	v.g = Vector3(randf_range(-20, 20), randf_range(-14, 14), randf_range(-20, 20))
	v.n.visible = true

# ================================================================ CUADRO A CUADRO

static func _suave(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)
static func _tramo(k: float, a: float, b: float) -> float:
	return _suave((k - a) / maxf(b - a, 1e-4))
static func _mezcla(a: Transform3D, b: Transform3D, t: float) -> Transform3D:
	return Transform3D(Basis(a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), t)), a.origin.lerp(b.origin, t))
static func _mano_mezcla(a: Array, b: Array, t: float) -> Array:
	if t <= 0.0: return a
	if t >= 1.0: return b
	var d := PackedFloat32Array()
	d.resize(30)
	for k in 30:
		d[k] = lerpf(a[1][k], b[1][k], t)
	return [_mezcla(a[0], b[0], t), d]
## Recorrido de una mano: [[k, toma], …] con suavidad en cada tramo.
static func _camino(l: Array, k: float) -> Array:
	for j in range(1, l.size()):
		if k <= float(l[j][0]):
			return _mano_mezcla(l[j - 1][1], l[j][1], _tramo(k, float(l[j - 1][0]), float(l[j][0])))
	return l[-1][1]
## Mano libre en el espacio de la cámara: muñeca, hacia dónde van los dedos, hacia dónde mira la palma y cuánto se cierran (0 abierta … 1 puño).
static func _libre(p: Vector3, f: Vector3, palma: Vector3, cierre := 0.25) -> Array:
	f = f.normalized()
	var z := -(palma - f * palma.dot(f)).normalized()
	var d := PackedFloat32Array()
	d.append_array([lerpf(4, 22, cierre), 0, lerpf(6, 30, cierre), 0, lerpf(4, 34, cierre), 0])
	for j in 4:
		d.append_array([lerpf(8, 74, cierre) + j * 2.5, [5.0, -8.0, -17.0, -20.0][j] * lerpf(0.4, 1.0, cierre), lerpf(12, 92, cierre), 0, lerpf(6, 52, cierre), 0])
	return [Transform3D(Basis(f.cross(z), f, z), p), d]
## La izquierda se calcula en el espejo: lo mismo que la derecha, con x al revés.
static func _espejar(m: Array) -> Array:
	return [ESPEJO * (m[0] as Transform3D) * ESPEJO, m[1]]

func _process(dt: float) -> void:
	if not activo or jugador == null or not is_instance_valid(jugador) or camara == null:
		return
	dt = minf(dt, 0.05)
	_t += dt
	global_transform = Transform3D(camara.global_basis.orthonormalized(), camara.global_position)
	var w: Firearm = jugador.weapon()
	if PZ.clave(w) != _clave:
		_tomar_arma(w)
	_ritmo(dt)
	_hombro(w, dt)
	# ---- ¿brazos a la vista?
	var pr := str(jugador._proc.get("id", ""))
	var acc := str(jugador._action_anim)
	var lanza: bool = acc == "throw_grenade" or jugador._grenade_hold
	var cuerpo_a_cuerpo: bool = w == null and acc != "" and not lanza
	var ocupado: bool = (float(jugador._back) > 0.02 and not lanza) or jugador._drag != null or not pr in ["", "culatazo", "retomar", "a_tierra", "desde_tierra"] \
		or not jugador.state in [Actor.State.GROUND, Actor.State.AIR, Actor.State.ACTION]
	var quiere := 1.0 if (ocupado or (lanza and w != null)) else 0.0
	_baja = move_toward(_baja, quiere, dt / (0.26 if quiere > 0.5 else 0.30))
	var bj := _suave(_baja)
	_granada = move_toward(_granada, 1.0 if lanza else 0.0, dt / 0.22)
	_piezas(w, dt)
	if w:
		if _objs.has("cuchillo"):
			_objs.cuchillo.visible = false
		_con_arma(w, bj, dt)
	else:
		_sin_arma(bj, cuerpo_a_cuerpo, acc)
	var cura := EQUIPO.como(str(jugador._proc.get("que", ""))) if pr == "curar" else ""
	if cura != "" or _cura != "":
		_curar(cura, dt)
	if _granada > 0.0:
		_lanzar(acc)
	else:
		for n in _objs:
			if str(n).begins_with("g_"):
				_objs[n].visible = false
	_efectos(dt)

## CAMBIO DE HOMBRO (dueño 24/12/2026: «las manos cambian de agarre: la izquierda pasa al agarre de la derecha y la derecha al revés»). El arma cruza por delante
## del pecho y las manos se la pasan sin soltarla nunca las dos: la que disparaba deja la empuñadura y va al guardamano; recién ahí la de apoyo lo deja y toma la
## empuñadura. A la mitad se da vuelta el espejo (_esp): desde ese momento la postura es la de siempre reflejada y cada mano ya es la otra.
## Con una recarga, el cerrojo o un culatazo en curso espera a que terminen.
func _hombro(w: Firearm, dt: float) -> void:
	var quiere := -1.0 if jugador._sh_left else 1.0
	if w == null or _a.is_empty() or _a.pistola or _baja > 0.98:           # con el arma fuera de la vista (o pistola, a dos manos en el centro) no hay nada que mostrar
		_de_lado = quiere if w != null and not _a.is_empty() and not _a.pistola else 1.0
		_cambio = 0.0
	else:
		var ocup: bool = w.reloading or w.cycle_left > 0.0 or _golpe_t >= 0.0 or str(jugador._proc.get("id", "")) == "culatazo"
		if not ocup or _cambio > 0.0:
			_cambio = move_toward(_cambio, 0.0 if quiere == _de_lado else 1.0, dt * jugador.mej.hombro / CAMBIO_T)
		if _cambio >= 1.0:
			_de_lado = -_de_lado
			_cambio = 0.0
	_lado = _de_lado if _cambio < 0.5 else -_de_lado
	_esp.scale = Vector3(_lado, 1, 1)

## Dueño 29/12/2026: «el regulador de la mira… si te cambia de lado aparece del lado de la derecha; no es así, queda fijo». En el hombro izquierdo se reflejan la postura y los
## brazos, no el arma: su malla se da vuelta otra vez adentro del espejo y cada cosa (perillas, ventana, láser, letras) queda en el costado que le toca.
func _derecha() -> Transform3D:
	return ESPEJO if _lado < 0.0 else Transform3D.IDENTITY

## Las dos manos durante el cambio, en el espacio del arma y como si fueran derechas: [la que disparaba, la de apoyo]. `s`, `l` = agarres de la empuñadura y del guardamano.
func _manos_cambio(s: Array, l: Array) -> Array:
	var k := _cambio
	var lejos := func(m: Array, dx: float, dy: float, dz: float) -> Array:      # abierta y separada del arma, para no atravesarla en el camino
		var f := PackedFloat32Array()
		for j in 30:
			f.append(float(m[1][j]) * (0.30 if j % 2 == 0 else 0.8))
		return [(m[0] as Transform3D).translated(Vector3(dx, dy, dz)), f]
	var de: Vector3 = (s[0] as Transform3D).origin
	var ha: Vector3 = (l[0] as Transform3D).origin
	var tira := _camino([[0.06, s], [0.17, lejos.call(s, 0.045, -0.035, 0.0)], [0.36, lejos.call(l, 0.055, -0.045, (de.z - ha.z) * 0.12)], [0.50, l]], k)
	var apoya := _camino([[0.50, l], [0.62, lejos.call(l, 0.055, -0.050, 0.0)], [0.83, lejos.call(s, 0.045, -0.035, 0.0)], [0.96, s]], k)
	return [tira, apoya]

## Paso, carrera, arrastre al girar y resortes del retroceso.
func _ritmo(dt: float) -> void:
	var v := Vector2(jugador.velocity.x, jugador.velocity.z).length()
	var suelo: bool = jugador.state == Actor.State.GROUND
	_anda = lerpf(_anda, clampf(v / 1.7, 0.0, 1.6) if suelo else 0.0, clampf(dt * 7.0, 0.0, 1.0))
	if v > 0.3:                                                        # una vuelta = dos pasos; el arma baja justo cuando apoya el pie (y suena la pisada)
		var p: float = jugador.pies
		_paso += clampf(p - _pies, 0.0, 0.5) * 0.5
		_pies = p
		_paso += wrapf(p * 0.5 - _paso, -0.25, 0.25) * clampf(dt * 8.0, 0.0, 1.0)
	var corre: bool = str(jugador.gait) == "run" and v > 2.2 and not jugador.inp.fire and _rec.is_empty() and jugador._sin_tiro > 0.35 and apuntar < 0.1
	_corre = move_toward(_corre, 1.0 if corre else 0.0, dt / 0.24)
	var b := camara.global_basis.orthonormalized()
	var g := (b.inverse() * _cam_b).get_euler() / maxf(dt, 0.001)          # cuánto giró la vista (rad/s, en su propio marco)
	_cam_b = b
	g = Vector3(clampf(g.x, -5, 5), clampf(g.y, -5, 5), clampf(g.z, -5, 5))
	_arr_v += (g * 1.9 - _arr * 120.0 - _arr_v * 15.0) * dt             # al girar, el arma llega un poco después que la vista y se acomoda
	_arr += _arr_v * dt
	# RETROCESO CON PESO (dueño 24/12/2026: «disparar es seco, el arma es muy rígida»). Dos resortes: el golpe de cada tiro (llega en 40 ms, vuelve en 120 y se
	# pasa un poco) y, debajo, la masa del arma, que con la ráfaga se va hundiendo en el hombro y no alcanza a volver entre bala y bala.
	_empuje = maxf(_empuje - dt * (1.1 if jugador._sin_tiro < 0.16 else 4.5), 0.0)
	var n := ceili(dt / 0.007)
	var h := dt / n
	for i in n:
		_rp_v += (-_rp * 900.0 - _rp_v * 30.0) * h
		_rp += _rp_v * h
		_rr_v += (-_rr * 780.0 - _rr_v * 25.0) * h
		_rr += _rr_v * h
		_peso_v += ((_empuje - _peso) * 95.0 - _peso_v * 13.0) * h
		_peso += _peso_v * h
	_rp.z = clampf(_rp.z, -0.022, 0.085)
	_pared = lerpf(_pared, clampf(float(jugador._push) / 0.7, 0.0, 1.0), clampf(dt * 9.0, 0.0, 1.0))
	_cae = lerpf(_cae, clampf(float(jugador._vcae) * 0.012, 0.0, 0.08), clampf(dt * 14.0, 0.0, 1.0))
	_gat = move_toward(_gat, 1.0, dt * 9.0)

## Dónde va el arma en la vista. Origen = la empuñadura.
func _posturas() -> Array:
	var g: Vector3 = _a.grip
	var aj: Dictionary = _a.ajuste
	var cad := Vector3(0.112, -0.192, -0.350)
	var giro := Vector3(1.6, 2.2, -2.0)
	if _a.pistola:
		cad = Vector3(0.078, -0.150, -0.420)
		giro = Vector3(1.2, 1.8, -1.5)
	elif (_a.fondo as Vector3).z - g.z < 0.12:                          # sin culata: más adelante
		cad = Vector3(0.100, -0.180, -0.350)
	# la altura la manda la línea del cañón (cada modelo tiene la empuñadura a otra distancia): todas quedan igual de asomadas y las miras no tapan el centro
	var canon := -0.078 if _a.pistola else -0.098
	cad.y = minf(canon - ((_a.boca as Vector3).y - g.y), -0.050 - ((_a.mira as Vector3).y - g.y))
	if aj.has("cadera"):
		cad = Vector3(aj.cadera[0], aj.cadera[1], aj.cadera[2])
	var bc := Basis.from_euler(giro * PI / 180.0)
	var x_cad := Transform3D(bc, cad - bc * g)
	var x_mir := Transform3D(Basis(), Vector3(0, 0, -float(_a.ojo)) - _derecha() * (_a.mira as Vector3))
	if _seg > 0.0:                                                    # la segunda mira: la de arriba o, inclinando el fusil para el lado de la otra mano, la de 45°
		var b2 := Basis(Vector3.BACK, PI * 0.25 * absf(float((_a.vis as Dictionary).get("canto", 0.0))))
		x_mir = _mezcla(x_mir, Transform3D(b2, Vector3(0, 0, -float(_a.ojo2)) - b2 * (_a.mira2 as Vector3)), _suave(_seg))
	var br := Basis.from_euler(Vector3(-24, 46, 16) * PI / 180.0)
	var x_cor := Transform3D(br, Vector3(0.125, -0.085 - ((_a.boca as Vector3).y - g.y), -0.330) - br * g)
	if _a.pistola:
		br = Basis.from_euler(Vector3(34, 14, 6) * PI / 180.0)
		x_cor = Transform3D(br, Vector3(0.105, -0.185, -0.330) - br * g)
	return [x_cad, x_mir, x_cor]

func _con_arma(w: Firearm, bj: float, dt: float) -> void:
	var g: Vector3 = _a.grip
	var ps := _posturas()
	var kc := _suave(_corre) * (1.0 - apuntar)
	var ka := _suave(apuntar)
	var x: Transform3D = _mezcla(ps[0], ps[2], kc)
	x = _mezcla(x, ps[1], ka)
	# ---- vida: respiración, paso, arrastre al girar, retroceso
	var q := lerpf(1.0, 0.10, ka)
	var f := _paso * TAU
	var am := _anda * lerpf(1.0, 1.9, kc)
	var o := Vector3(sin(f) * 0.0062 * am, -absf(cos(f)) * 0.0070 * am + 0.0035 * am, sin(f * 2.0) * 0.0025 * am) * q
	var r := Vector3(sin(f * 2.0) * 0.010 * am, sin(f) * 0.013 * am, -sin(f) * 0.016 * am) * q
	var quieto := 1.0 - clampf(_anda, 0.0, 1.0) * 0.6
	o += Vector3(sin(_t * 0.9) * 0.0011, sin(_t * 1.75) * 0.0019, 0.0) * quieto * lerpf(1.0, 0.22, ka)
	r += Vector3(sin(_t * 1.75 + 0.6) * 0.0035, sin(_t * 0.9) * 0.0028, 0.0) * quieto * lerpf(1.0, 0.12, ka)
	var arr := _arr * lerpf(1.0, 0.20, ka)
	r += Vector3(clampf(arr.x, -0.10, 0.10), clampf(arr.y, -0.13, 0.13), clampf(arr.y * 0.7, -0.10, 0.10))
	o += Vector3(clampf(arr.y, -0.13, 0.13) * 0.10, -clampf(arr.x, -0.1, 0.1) * 0.08, 0.0)
	var pe := _peso * _golpe_k
	var tb := _t * 9.0                                                 # en la ráfaga el arma forcejea: se bambolea lento por encima del golpe de cada bala
	var fz := Vector3(sin(tb * 1.13) * 0.4, sin(tb + 0.8), sin(tb * 0.83 + 2.0)) * pe
	o += Vector3(_rp.x + fz.y * 0.0030, _rp.y + pe * 0.006, _rp.z + pe * 0.024) * Vector3(lerpf(1.0, 0.35, ka), lerpf(1.0, 0.30, ka), 1.0) * lerpf(1.0, 0.62, ka)
	o.z = minf(o.z, lerpf(0.080, 0.028, minf(ka * 2.5, 1.0)))                          # apuntando, el arma nunca llega a la cara
	if _a.lente != null and not _reflex:                               # con el ojo pegado al ocular, lo mismo se ve cuatro veces más grande
		o *= Vector3(lerpf(1.0, 0.45, ka), lerpf(1.0, 0.45, ka), lerpf(1.0, 0.42, ka))
	r += _rr * Vector3(lerpf(1.0, 0.20, ka), lerpf(1.0, 0.20, ka), lerpf(1.0, 0.55, ka))
	r += Vector3(pe * 0.026 + fz.x * 0.006, fz.y * 0.010, fz.z * 0.022) * Vector3(lerpf(1.0, 0.12, ka), lerpf(1.0, 0.22, ka), lerpf(1.0, 0.7, ka))
	o.y -= _cae
	var ln := float(jugador._lean)
	r.z += -ln * _lado * 0.045 * (1.0 - ka)
	# contra una pared: el arma se recoge contra el cuerpo
	o += Vector3(0.0, -0.028, 0.055) * _pared * (1.0 - ka)
	r.x += _pared * 0.16 * (1.0 - ka)
	# ---- trabajo: recarga, bombeo, cerrojo, culatazo
	var iz: Array = []
	var de: Array = []
	var tr := _trabajo(w)
	var ot: Vector3 = tr.o
	var rt: Vector3 = tr.r
	# bajar el arma (guardar, cambiar de hombro, manos ocupadas)
	ot += Vector3(-0.03, -0.30, 0.06) * bj
	rt += Vector3(-0.62, 0.30, 0.20) * bj
	var piv := g + Vector3(0.0, 0.03, 0.0)
	if ka > 0.5:
		piv = piv.lerp(Vector3(0.0, (_a.mira as Vector3).y, (_a.fondo as Vector3).z), (ka - 0.5) * 2.0)      # apuntando gira sobre el hombro, a la altura de la mira
	var c := x * piv
	var br := Basis.from_euler(r) * Basis.from_euler(rt)
	x = Transform3D(br * x.basis, c + br * (x.origin - c) + o + ot)
	if _cambio > 0.0:                                                  # cruza por delante del pecho, algo recogida y con la boca apenas alta
		var u := _tramo(_cambio, 0.14, 0.86)
		var arco := sin(PI * u)
		x = _mezcla(x, ESPEJO * x * ESPEJO, u if _cambio < 0.5 else 1.0 - u)
		c = x * piv
		var bg := Basis.from_euler(Vector3(0.10, 0.0, 0.0) * arco * (1.0 - ka * 0.8))
		x = Transform3D(bg * x.basis, c + bg * (x.origin - c) + Vector3(0.0, -0.022, 0.035) * arco * (1.0 - ka * 0.7))
	wx = x
	_a.n.transform = x * _derecha()
	_a.n.visible = _mira == null or not _mira.visible
	# ---- manos
	var esp_x := ESPEJO * x * ESPEJO
	de = [x * (_ag.r[0] as Transform3D), _dedos_mezcla(_ag.r[1], _ag.gat, _gat)] if not _ag.r.is_empty() else _libre(x * g, -x.basis.z, -x.basis.x, 0.7)
	iz = [esp_x * (_ag.l[0] as Transform3D), _ag.l[1]] if not _ag.l.is_empty() else _espejar(_libre(x * (_a.apoyo as Vector3), -x.basis.z, x.basis.y, 0.5))
	if _cambio > 0.0 and not _ag.r.is_empty() and not _ag.l.is_empty():
		var mc := _manos_cambio(_ag.r, _ag.l)
		var ya := _cambio >= 0.5                                       # ya en el espejo: la mano de este lado es la otra
		de = [x * (mc[1 if ya else 0][0] as Transform3D), mc[1 if ya else 0][1]]
		iz = [esp_x * (mc[0 if ya else 1][0] as Transform3D), mc[0 if ya else 1][1]]
	if tr.has("iz"):
		iz = (tr.iz as Callable).call(iz, x, esp_x)
	if tr.has("de"):
		de = (tr.de as Callable).call(de, x)
	_der.nodo.visible = _a.n.visible
	_izq.nodo.visible = _a.n.visible
	var hd := Vector3(0.185, lerpf(-0.255, -0.330, ka), 0.070)
	var hi := Vector3(lerpf(0.175, 0.150, ka), lerpf(-0.265, -0.360, ka), lerpf(0.020, 0.070, ka))
	if _cambio > 0.0:
		var h := hd
		var kh := _tramo(_cambio, 0.15, 0.85)
		kh = kh if _cambio < 0.5 else 1.0 - kh
		hd = hd.lerp(hi, kh)
		hi = hi.lerp(h, kh)
	_izq.tope_m = lerpf(0.88, 1.12, ka) if _a.pistola else 0.66
	var rl := _suave(_seg) * ka * 0.6 * absf(float((_a.vis as Dictionary).get("canto", 0.0)))      # con el fusil inclinado los codos acompañan
	_der.poner(de[0], de[1], hd, Vector3(0.55, -1.0, 0.10).rotated(Vector3.BACK, rl))
	_izq.poner(iz[0], iz[1], hi, Vector3(0.50, -1.0, 0.0).rotated(Vector3.BACK, -rl))

static func _dedos_mezcla(a: PackedFloat32Array, b: PackedFloat32Array, t: float) -> PackedFloat32Array:
	if t <= 0.0 or b.is_empty(): return a
	var d := a.duplicate()
	for k in range(6, 12):                                             # sólo el índice
		d[k] = lerpf(a[k], b[k], t)
	return d

# ================================================================ RECARGA, BOMBEO, CERROJO, CULATAZO

const G := PI / 180.0
## Lo que el arma y las manos están haciendo ahora: {o, r} corrimiento y giro extra del arma (m, rad) y, si corresponde, «iz» / «de»: función que
## recibe la mano en su agarre normal y devuelve dónde va.
func _trabajo(w: Firearm) -> Dictionary:
	var res := {"o": Vector3.ZERO, "r": Vector3.ZERO}
	for o in ["cartucho", "cargador"]:
		if _objs.has(o):
			_objs[o].visible = false
	var suelta := false
	if w.reloading:
		if _rec.is_empty():
			var cap := w.mag_cap()
			_rec = {"total": maxf(w.reload_t, 0.05), "vacia": w.mag == 0, "tiros": clampi(mini(cap - w.mag, w.reserve), 1, 8)}
		suelta = _recarga(w, clampf(1.0 - w.reload_t / float(_rec.total), 0.0, 1.0), res)
	else:
		_rec = {}
	if not suelta:
		_sin_cargador(w.has_meta("sin_carg") and not (w.reloading and w.reload_t < float(_rec.total) * 0.5))      # se lo sacaste: se ve sin él
		if _a.caja != null:
			_a.carg.visible = false
	if w.reloading:
		return res
	if w.cycle_left > 0.0 and float(jugador._cycle_len) > 0.0:
		_ciclo(w, clampf(1.0 - w.cycle_left / float(jugador._cycle_len), 0.0, 1.0), res)
	if str(jugador._proc.get("id", "")) == "culatazo":
		_culatazo(clampf(float(jugador._proc.t) / float(jugador._proc.dur), 0.0, 1.0), res)
	return res

## Recarga. k = 0…1 del tiempo real del arma. Devuelve true mientras el cargador está fuera del arma.
func _recarga(w: Firearm, k: float, res: Dictionary) -> bool:
	var vac: bool = _rec.vacia
	var clase: String = _a.clase
	if clase == "shotgun" and _a.caja == null or _wid.begins_with("revolver"):
		_cartuchos(k, res)
		return false
	var pist: bool = _a.pistola
	var e := _tramo(k, 0.0, 0.16) * (1.0 - _tramo(k, 0.84, 1.0))
	# el arma sube hacia el centro y se cantea: el brocal queda a la vista
	var sube := Vector3(-0.030, 0.082, 0.010)
	if not pist:                                                       # el brocal, cerca del centro de la vista: el cambio de cargador se tiene que ver
		var cb: Vector3 = Vector3(0, _a.caja.c[1], _a.caja.c[2]) if _a.caja != null else (_a.grip as Vector3).lerp(_a.apoyo, 0.3)
		var pb: Vector3 = (_posturas()[0] as Transform3D) * cb
		sube = Vector3(-0.045, clampf(-0.140 - pb.y, 0.050, 0.170), clampf(-0.39 - pb.z, -0.17, -0.02))
	res.o = sube * e
	res.r = (Vector3(20, 10, -16) if pist else Vector3(13, 12, -24)) * G * e
	var fin := 0.68 if vac else 0.78
	var saca := [0.13, 0.20, 0.36]                                    # mano en el cargador · tirón · afuera
	var mete := [0.46, 0.60, 0.66]                                    # vuelve con el nuevo · en la boca del brocal · clava
	# golpe seco al sacar y al clavar
	res.o += Vector3(0, -0.010, 0) * _pico(k, saca[1], 0.05) + Vector3(0, 0.017, 0) * _pico(k, mete[2], 0.05)
	res.r += Vector3(2.5, 0, 2.0) * G * _pico(k, mete[2] + 0.01, 0.06)
	if vac and k > 0.70:
		res.r += Vector3(0, 0, 6.0) * G * _pico(k, 0.775, 0.07)
		res.o += Vector3(0, 0, 0.010) * _pico(k, 0.775, 0.05)
	# eje por el que sale el cargador
	var baja := Vector3(0, -1, 0)
	var largo := 0.13
	if pist:
		var gr: Dictionary = _a.ajuste
		baja = Vector3(0, -1, float(gr.get("inclina", 0.30))).normalized()
	elif _a.caja != null:
		largo = clampf(float(_a.caja.h[1]) * 1.5, 0.07, 0.20)
	var afuera := 0.0                                                   # cuánto se corrió el cargador por su eje (m)
	var lejos := 0.0                                                    # 0 = junto al arma … 1 = en el chaleco (fuera de la pantalla)
	if k < saca[1]:
		afuera = 0.0
	elif k < saca[2]:
		afuera = largo * _tramo(k, saca[1], saca[1] + 0.07)
		lejos = _tramo(k, saca[1] + 0.05, saca[2])
	elif k < mete[1]:
		afuera = largo
		lejos = 1.0 - _tramo(k, mete[0], mete[1])
	else:
		afuera = largo * (1.0 - _tramo(k, mete[1], mete[2]))
	var fuera: bool = k > saca[1] and k < mete[2] + 0.005
	var tiene: bool = k > saca[0] and k < mete[2] + 0.03                      # la mano lleva un cargador
	var toma: Array = _ag.m
	var gen: bool = _a.caja == null or toma.is_empty()                     # cargador de pistola / genérico
	if gen:
		toma = _toma(datos().get("_cargador_pistola", {}), "m")
	var vuelta := [[mete[2] + 0.03, 0.0], [fin, 1.0]]
	res.iz = func(sup: Array, x: Transform3D, ex: Transform3D) -> Array:
		# cargador «puesto» en el espacio del arma (genérico: metido en la empuñadura o en el brocal)
		var c0 := _asiento(pist) if gen else Transform3D()
		var des := Vector3(-0.10, -0.36, 0.12) * lejos                     # hacia el chaleco: abajo y a la izquierda, fuera de la pantalla
		var giro := Basis.from_euler(Vector3(-0.5, 0.25, 0.5) * lejos)
		var cx := x * Transform3D(Basis(), baja * afuera) * c0                # cargador en la cámara
		cx = Transform3D(giro * cx.basis, cx.origin + des)
		var cm := cx * Transform3D(Basis(), Vector3(-0.013, -0.004, -0.012)) if _a.tambor else cx      # el tambor es más gordo que el cargador
		var mano := [ESPEJO * cm * ESPEJO * (toma[0] as Transform3D), toma[1]]
		if gen and k > mete[1]:                                            # al clavarlo, la mano abre y empuja la base con la palma
			var emp := _tramo(k, mete[1], mete[2])
			var bs := x * c0 * Vector3(0, 0.0, 0.0) + x.basis * baja * (0.012 + largo * (1.0 - emp))
			var pal := _espejar(_libre(bs + x.basis * Vector3(-0.055, -0.030, 0.052), x.basis * Vector3(0.62, 0.10, -0.78), x.basis * Vector3(0.05, 1.0, 0.1), 0.18))
			mano = _mano_mezcla(mano, pal, _tramo(k, mete[1], mete[1] + 0.04))
		if tiene:
			if gen:
				var o := _mostrar_obj("cargador", fuera or k < saca[1])
				o.transform = cx
				if k <= saca[1] or k >= mete[2]:
					o.visible = false
			else:
				_a.carg.visible = fuera and not (w.has_meta("sin_carg") and k < mete[0])
				_a.carg.transform = cx * _derecha()
		elif not gen:
			_a.carg.visible = false
		if k < saca[0]:
			return _mano_mezcla(sup, _alejar(mano, x, sup), _tramo(k, 0.0, saca[0])) if gen else _mano_mezcla(sup, mano, _tramo(k, 0.0, saca[0]))
		if k < mete[2] + 0.03:
			return mano
		if vac and not pist:                                               # palmada al retén del cerrojo
			var pt := x * ((_a.grip as Vector3).lerp(_a.apoyo, 0.16) + Vector3(-0.060, 0.045, 0.0))
			var pal2 := _espejar(_libre(pt + x.basis * Vector3(-0.045, -0.050, 0.055), x.basis * Vector3(0.25, 0.55, -0.80), x.basis * Vector3(1.0, 0.1, 0.15), 0.15))
			var toque := _espejar(_libre(pt + x.basis * Vector3(-0.018, -0.050, 0.055), x.basis * Vector3(0.25, 0.55, -0.80), x.basis * Vector3(1.0, 0.1, 0.15), 0.12))
			return _camino([[mete[2] + 0.03, mano], [0.745, pal2], [0.775, toque], [0.805, pal2], [0.95, sup]], k)
		if vac and pist:                                                    # corredera: la toma por arriba, tira y suelta
			var ry := (_a.mira as Vector3).y - 0.006
			var pc := x * Vector3(0.0, ry, (_a.grip as Vector3).z - 0.010 + 0.032 * _tramo(k, 0.76, 0.81))
			var ag := _espejar(_libre(pc + x.basis * Vector3(-0.075, 0.016, 0.052), x.basis * Vector3(0.86, 0.02, -0.50), x.basis * Vector3(0.10, -1.0, 0.05), 0.42))
			return _camino([[mete[2] + 0.03, mano], [0.755, ag], [0.825, ag], [0.95, sup]], k)
		return _camino([[mete[2] + 0.03, mano], [fin + 0.12, sup]], k)
	if vac and pist and k > 0.76 and k < 0.835:
		_corr = maxf(_corr, _tramo(k, 0.76, 0.81))
	if fuera:
		_sin_cargador(true)
	return fuera

## Mano que se acerca al cargador de la pistola: primero por abajo (el cargador todavía está adentro).
func _alejar(m: Array, x: Transform3D, _s: Array) -> Array:
	var y := ESPEJO * x * ESPEJO
	return [Transform3D((m[0] as Transform3D).basis, (m[0] as Transform3D).origin - y.basis.y * 0.055), m[1]]

## Cargador genérico metido en el arma: en la empuñadura (pistola) o en el brocal estimado.
func _asiento(pist: bool) -> Transform3D:
	if pist:
		var inc := float((_a.ajuste as Dictionary).get("inclina", 0.30))
		var b := Basis(Vector3.RIGHT, -atan(inc))
		var fondo: Vector3 = _a.grip + Vector3(0, -0.070, 0.018 + 0.03 * inc)
		if (_a.ajuste as Dictionary).has("base"):
			var q: Array = _a.ajuste.base
			fondo = Vector3(q[0], q[1], q[2])
		return Transform3D(b, fondo)
	return Transform3D(Basis(), (_a.grip as Vector3).lerp(_a.apoyo, 0.30) + Vector3(0, -0.085, 0))

static func _pico(k: float, c: float, a: float) -> float:
	return maxf(1.0 - absf(k - c) / a, 0.0)

## Escopeta y revólver: de a un cartucho; la izquierda va al cinturón, vuelve y empuja.
func _cartuchos(k: float, res: Dictionary) -> void:
	var rev := _wid.begins_with("revolver")
	var n := int(_rec.tiros)
	n = mini(n, 6)
	var e := _tramo(k, 0.0, 0.10) * (1.0 - _tramo(k, 0.86, 1.0))
	res.o = (Vector3(-0.03, 0.080, 0.02) if rev else Vector3(-0.045, 0.085, -0.02)) * e
	res.r = (Vector3(30, 18, -22) if rev else Vector3(10, 16, -46)) * G * e
	var c := clampf((k - 0.10) / 0.74, 0.0, 0.9999) * n
	var u := fposmod(c, 1.0)
	var dentro := k > 0.10 and k < 0.84
	res.o += Vector3(0, 0.006, 0) * _pico(u, 0.74, 0.12) * (1.0 if dentro else 0.0)
	var toma := _toma(datos().get("_cartucho", {}), "m")
	res.iz = func(sup: Array, x: Transform3D, _ex: Transform3D) -> Array:
		var g: Vector3 = _a.grip
		var pt := Vector3(-0.010, g.y + 0.055, g.z - 0.075) if rev else Vector3(0.0, (_a.boca as Vector3).y - 0.072, g.lerp(_a.apoyo, 0.34).z)
		var eje := Vector3(0, 0, -1) if rev else Vector3(0, 0.34, -0.94)
		var b := Basis.looking_at(eje, Vector3.UP)
		var ent := x * Transform3D(b, pt + eje * 0.028)                    # adentro
		var boca_c := x * Transform3D(b, pt - eje * 0.040 + Vector3(0, -0.012 if not rev else 0.0, 0))
		var cinto := Transform3D(boca_c.basis * Basis.from_euler(Vector3(-0.5, 0.2, 0.3)), boca_c.origin + Vector3(-0.07, -0.30, 0.10))
		var cx: Transform3D
		if u < 0.52: cx = _mezcla(cinto, boca_c, _tramo(u, 0.10, 0.52))
		elif u < 0.76: cx = _mezcla(boca_c, ent, _tramo(u, 0.56, 0.76))
		else: cx = _mezcla(boca_c, cinto, _tramo(u, 0.78, 1.0))
		var o := _mostrar_obj("cartucho", dentro and u < 0.75)
		var ar = jugador.weapon()
		if dentro and ar != null and o.get_meta("de", "") != ar.id + ar.ammo_type:              # del color del cartucho cargado; la bala del revólver, de bronce y más finita
			o.set_meta("de", ar.id + ar.ammo_type)
			((o.get_child(0) as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("color", PZ.color_bala(ar))
			(o.get_child(0) as Node3D).scale = Vector3(0.6, 1.0, 0.6) if rev else Vector3.ONE
		o.transform = cx
		var m := [ESPEJO * (cx if u < 0.56 or u > 0.76 else boca_c.translated(boca_c.basis * Vector3(0, 0, -0.030) * _tramo(u, 0.56, 0.76))) * ESPEJO * (toma[0] as Transform3D), toma[1]]
		if k < 0.10:
			return _mano_mezcla(sup, m, _tramo(k, 0.0, 0.10))
		if k > 0.84:
			return _mano_mezcla(m, sup, _tramo(k, 0.84, 0.96))
		return m
	if bool(_rec.vacia) and _a.parte == "bombeo" and k > 0.955:
		_corr = 0.0

## Bombeo (la izquierda corre la chimaza) y cerrojo (la derecha: arriba, atrás, adelante, abajo).
func _ciclo(_w: Firearm, c: float, res: Dictionary) -> void:
	if _a.clase == "shotgun":
		var b := _tramo(c, 0.16, 0.42) * (1.0 - _tramo(c, 0.50, 0.78))
		res.o = Vector3(0.0, -0.004, 0.014) * b * lerpf(1.0, 0.4, apuntar)
		res.r = Vector3(3.2, 0.0, -4.0) * G * b * lerpf(1.0, 0.25, apuntar)
		if _a.parte == "bombeo":
			_corr = b
			var viaje: float = _a.viaje
			res.iz = func(sup: Array, _x: Transform3D, ex: Transform3D) -> Array:
				return [Transform3D((sup[0] as Transform3D).basis, (sup[0] as Transform3D).origin + ex.basis.z * viaje * b), sup[1]]
	else:
		var e := _tramo(c, 0.05, 0.22) * (1.0 - _tramo(c, 0.80, 1.0))
		res.o = Vector3(-0.012, -0.006, 0.012) * e * (1.0 - apuntar)
		res.r = Vector3(2.0, 3.0, 9.0) * G * e * (1.0 - apuntar)
		var g: Vector3 = _a.grip
		var cerrojo := func(ag: Array, x: Transform3D) -> Array:
			var h := g + Vector3(0.050, 0.062, -0.045)
			var en := func(p: Vector3, ci: float) -> Array: return _libre(x * (p + Vector3(0.040, -0.052, 0.062)), x.basis * Vector3(-0.42, 0.52, -0.74), x.basis * Vector3(-0.85, 0.25, 0.45), ci)
			return _camino([[0.0, ag], [0.22, en.call(h, 0.45)], [0.36, en.call(h + Vector3(0, 0.022, 0), 0.5)], [0.52, en.call(h + Vector3(0, 0.022, 0.075), 0.5)], [0.68, en.call(h + Vector3(0, 0.022, 0), 0.5)], [0.80, en.call(h, 0.45)], [1.0, ag]], c)
		if _lado < 0.0:                                                # del hombro izquierdo la palanca sigue a la derecha del arma: la mueve la mano de apoyo, que es la derecha
			res.iz = func(sup: Array, _x: Transform3D, ex: Transform3D) -> Array: return cerrojo.call(sup, ex)
		else:
			res.de = cerrojo

## Culatazo / golpe con la pistola: se recoge, cruza y vuelve. Pega a los 0,45 (c90_actor).
func _culatazo(k: float, res: Dictionary) -> void:
	var car := _tramo(k, 0.0, 0.24) * (1.0 - _tramo(k, 0.28, 0.42))
	var gol := _tramo(k, 0.28, 0.45) * (1.0 - _tramo(k, 0.56, 0.92))
	if _a.pistola:
		res.o = Vector3(0.06, 0.07, 0.08) * car + Vector3(-0.10, 0.01, -0.10) * gol
		res.r = Vector3(42, -18, -12) * G * car + Vector3(-24, 38, 30) * G * gol
		var suelta := _tramo(k, 0.0, 0.12) * (1.0 - _tramo(k, 0.74, 1.0))
		res.iz = func(sup: Array, _x: Transform3D, _ex: Transform3D) -> Array:
			return _mano_mezcla(sup, [_libre(Vector3(0.150, -0.230, -0.300), Vector3(-0.25, 0.55, -0.80), Vector3(-0.9, 0.0, -0.3))[0], PackedFloat32Array(PUNO)], suelta)
	else:
		res.o = Vector3(0.05, 0.03, 0.10) * car + Vector3(-0.13, 0.075, -0.17) * gol
		res.r = Vector3(16, -10, -8) * G * car + Vector3(24, 74, 26) * G * gol

# ================================================================ SIN ARMA: puños y cuchillo; GRANADA

func _sin_arma(bj: float, pega: bool, acc: String) -> void:
	var filo: bool = str(jugador.current) == "knife"
	var f := _paso * TAU
	var o := Vector3(sin(f) * 0.006, -absf(cos(f)) * 0.008, 0) * _anda + Vector3(sin(_t * 0.9) * 0.0015, sin(_t * 1.75) * 0.003, 0)
	o += Vector3(clampf(_arr.y, -0.13, 0.13) * 0.18, -clampf(_arr.x, -0.1, 0.1) * 0.16, 0) + Vector3(0, -0.34, 0.08) * bj
	var k := 0.0
	if pega and jugador.ap.current_animation != "":
		var an: Animation = jugador.ap.get_animation(acc)
		k = clampf(float(jugador.ap.current_animation_position) / maxf(an.length, 0.01), 0.0, 1.0) if an else 0.0
	var ida := _tramo(k, 0.14, 0.40) * (1.0 - _tramo(k, 0.50, 0.86))
	var atras := _tramo(k, 0.0, 0.14) * (1.0 - _tramo(k, 0.16, 0.30))
	var zurda := pega and not filo and acc in ["punch_jab", "punch_hook"]
	var dd := 0.0 if zurda else ida
	var di := ida if zurda else 0.0
	var de: Array
	var h: Node3D = _mostrar_obj("cuchillo", filo) if filo or _objs.has("cuchillo") else null
	if filo:
		var t := _toma(datos().get("_cuchillo", {}), "m")
		var b := Basis.from_euler(Vector3(-24, 26, 16) * G)
		b = Basis.from_euler(Vector3(-46, 34, 0) * G * ida) * b
		var kx := Transform3D(b, Vector3(0.140, -0.170, -0.360) + o + Vector3(-0.10, 0.07, -0.22) * ida + Vector3(0.03, 0.02, 0.07) * atras)
		h.transform = kx
		de = [kx * (t[0] as Transform3D), t[1]] if not t.is_empty() else _libre(kx.origin, Vector3(0, 0.3, -1), Vector3(-1, 0, 0), 1.0)
	else:
		de = _libre(Vector3(0.130, -0.165, -0.300) + o + Vector3(-0.10, 0.10, -0.26) * dd + Vector3(0.02, -0.02, 0.06) * atras * (0.0 if zurda else 1.0),
			Vector3(-0.22, lerpf(0.62, 0.16, dd), -0.75), Vector3(lerpf(-0.95, -0.35, dd), lerpf(0.0, -0.9, dd), -0.25), 1.0)
		de[1] = PackedFloat32Array(PUNO)
	var oi := Vector3(-o.x, o.y, o.z)
	var iz := _libre(Vector3(0.145, -0.150, -0.330) + oi + Vector3(-0.11, 0.09, -0.26) * di, Vector3(-0.24, lerpf(0.66, 0.16, di), -0.70), Vector3(lerpf(-0.92, -0.35, di), lerpf(0.0, -0.9, di), -0.30), 1.0 if not filo else 0.55)
	if not filo:
		iz[1] = PackedFloat32Array(PUNO)
	_der.nodo.visible = true
	_izq.nodo.visible = true
	_der.poner(de[0], de[1], Vector3(0.20, -0.27, 0.05), Vector3(0.6, -1.0, 0.1))
	_izq.poner(iz[0], iz[1], Vector3(0.20, -0.27, 0.05), Vector3(0.6, -1.0, 0.1))

## La derecha muestra la granada, la izquierda le saca el seguro, la lleva atrás y la suelta en el mismo instante en que c90_actor la crea (ActorS.SUELTA).
func _lanzar(acc: String) -> void:
	var t := _toma(datos().get("_granada", {}), "m")
	if t.is_empty():
		return
	var k := 0.0
	var tc := 0.0
	if acc == "throw_grenade" and jugador._stow_hold <= 0.0 and jugador.ap.current_animation == "throw_grenade":
		tc = float(jugador.ap.current_animation_position) / maxf(float(jugador.ap.current_animation_length), 0.01)
		k = clampf((tc - 0.30) / (ActorS.SUELTA - 0.30), 0.0, 3.0)
	var ent := _suave(_granada)
	var p := Vector3(0.135, -0.120, -0.330).lerp(Vector3(0.215, 0.020, -0.180), _tramo(k, 0.0, 0.62)).lerp(Vector3(0.050, 0.035, -0.560), _tramo(k, 0.66, 1.0)).lerp(Vector3(0.02, -0.38, -0.42), _tramo(k, 1.05, 1.9))
	p.y -= (1.0 - ent) * 0.32
	var b := Basis.from_euler((Vector3(20, 14, -10).lerp(Vector3(62, 6, -4), _tramo(k, 0.0, 0.62)).lerp(Vector3(-46, 16, 0), _tramo(k, 0.66, 1.0))) * G)
	var x := Transform3D(b, p)
	var que := "g_" + str(jugador.grenade_kind)
	for n in _objs:
		if str(n).begins_with("g_") and n != que:
			_objs[n].visible = false
	var o := _mostrar_obj(que, k < 1.0)
	o.transform = x
	if tc > 0.02 and tc < 0.36:                                         # la izquierda toma la anilla y la arranca
		var ll := _tramo(tc, 0.03, 0.14)
		var tira := _tramo(tc, 0.20, 0.34)
		var iz := _libre(Vector3(0.19, -0.42, -0.26).lerp(Vector3(0.075 - p.x, p.y + 0.045, p.z + 0.030), ll) + Vector3(0.26, -0.20, 0.06) * tira, Vector3(-0.50, 0.40, -0.77), Vector3(-0.90, -0.25, 0.20), 0.85)      # (la izquierda se da espejada)
		_izq.nodo.visible = true
		_izq.poner(iz[0], iz[1], Vector3(0.20, -0.27, 0.05), Vector3(0.6, -1.0, 0.1))
	var ab: PackedFloat32Array = _libre(Vector3.ZERO, Vector3.UP, Vector3.FORWARD, 0.05)[1]
	var d: PackedFloat32Array = t[1]
	if k > 0.96:
		d = _mano_mezcla(t, [t[0], ab], _tramo(k, 0.96, 1.15))[1]
	_der.nodo.visible = true
	_der.poner(x * (t[0] as Transform3D), d, Vector3(0.20, -0.22, 0.05), Vector3(0.8, -0.8, 0.1))

## CURARSE (systems/actor/curar.gd): lo que se usa se ve en la mano. La izquierda queda ofrecida delante del pecho y la derecha trabaja sobre ella: la venda da vueltas
## al antebrazo, el torniquete se retuerce, la inyección entra y se queda, las pastillas van a la boca. Lo largo (botiquín, kit, placa) se apoya adelante y trabajan las dos.
var _cura := ""
var _cura_k := 0.0
const TAM_CURA := {"medkit": 0.62, "surgical_kit": 0.62, "placa_rep": 0.72}
func _curar(id: String, dt: float) -> void:
	if id != "" and id != _cura:
		if _cura != "" and _objs.has(_cura):
			_objs[_cura].visible = false
		_cura = id
		_cura_k = 0.0
	_cura_k = move_toward(_cura_k, 1.0 if id != "" else 0.0, dt / 0.24)
	var o := _mostrar_obj(_cura, _cura_k > 0.01)
	if _cura_k <= 0.0:
		_cura = ""
		return
	var k0 := float(jugador._proc.get("k0", 0.0))
	var k := clampf((float(jugador._proc.get("t", 0.0)) / maxf(float(jugador._proc.get("dur", 1.0)), 0.01) - k0) / maxf(1.0 - k0, 0.01), 0.0, 1.0) if id != "" else 1.0
	var baja := Vector3(0, -0.34, 0.05) * (1.0 - _suave(_cura_k))
	var late := Vector3(sin(_t * 1.1) * 0.0015, sin(_t * 1.9) * 0.003, 0)
	var c := Vector3(0.0, -0.098, -0.400) + baja + late                       # donde se trabaja
	var de: Array
	var iz: Array
	var x := Transform3D(Basis(), c)
	if TAM_CURA.has(_cura):                                                   # apoyado adelante, las dos manos adentro
		var e: float = TAM_CURA[_cura]
		x = Transform3D(Basis.from_euler(Vector3(38, 0, 0) * G).scaled(Vector3.ONE * e), c + Vector3(0, -0.045, -0.045))
		if _cura == "placa_rep":
			x = Transform3D(Basis.from_euler(Vector3(12, 0, 0) * G).scaled(Vector3.ONE * e), c + Vector3(0, 0.045 - 0.19 * _tramo(k, 0.35, 0.9), 0.05 * _tramo(k, 0.35, 0.9)))
			de = _libre(x.origin + Vector3(0.115, -0.045, 0.035), Vector3(-0.35, 0.80, -0.45), Vector3(-0.9, 0, -0.3), 0.42)
			iz = _libre(x.origin * Vector3(-1, 1, 1) + Vector3(0.115, -0.045, 0.035), Vector3(-0.35, 0.80, -0.45), Vector3(-0.9, 0, -0.3), 0.42)
		else:
			var g := k * 11.0
			de = _libre(c + Vector3(0.075 + sin(g) * 0.030, 0.030 + absf(sin(g * 1.3)) * 0.045, 0.035 + cos(g) * 0.025), Vector3(-0.45, -0.45, -0.80), Vector3(-0.35, -0.85, 0.2), 0.45 + 0.2 * sin(g * 1.3))
			iz = _libre(c * Vector3(-1, 1, 1) + Vector3(0.085 + cos(g * 0.8) * 0.025, 0.030 + absf(cos(g)) * 0.040, 0.035 - sin(g) * 0.025), Vector3(-0.45, -0.45, -0.80), Vector3(-0.35, -0.85, 0.2), 0.40)
	else:
		# el antebrazo izquierdo cruza la vista: muñeca cerca del centro, codo abajo a la izquierda (se da espejada)
		iz = _libre(Vector3(-0.035, c.y - 0.005, c.z - 0.010), Vector3(-0.90, 0.22, -0.38), Vector3(0.10, -0.75, 0.65), 0.55)
		var lugar := Vector3(-0.070, c.y - 0.022, c.z + 0.035)                # sobre el antebrazo, un poco atrás de la muñeca
		var cerca := _tramo(k, 0.0, 0.16)
		var p := Vector3(0.135, c.y - 0.03, c.z + 0.02).lerp(lugar + Vector3(0.055, 0.045, 0.02), cerca)
		var b := Vector3(24, 20, -18)
		match _cura:
			"torniquete":
				var g := _tramo(k, 0.30, 0.90) * TAU * 1.6
				p += Vector3(cos(g) - 1.0, sin(g), 0) * 0.016 * cerca
				b += Vector3(0, 0, rad_to_deg(g) * 0.35)
			"bandage":
				var g := _tramo(k, 0.18, 0.94) * TAU * 4.0
				p += Vector3(-0.045 + cos(g) * 0.045, -0.020 + sin(g) * 0.050, cos(g) * 0.020) * cerca
				b += Vector3(sin(g) * 28.0, cos(g) * 18.0, 0)
			"analgesico":
				p = Vector3(0.135, c.y - 0.03, c.z + 0.02).lerp(Vector3(0.060, -0.075, -0.285), _tramo(k, 0.10, 0.45)).lerp(Vector3(0.030, -0.120, -0.190), _tramo(k, 0.60, 0.80))
				b = Vector3(24, 20, -18).lerp(Vector3(74, 10, 0), _tramo(k, 0.10, 0.45))
				iz = _libre(Vector3(0.20, -0.42, -0.26), Vector3(-0.50, 0.40, -0.77), Vector3(-0.90, -0.25, 0.20), 0.6)
			_:
				p += Vector3(-0.030, -0.040, 0) * (_tramo(k, 0.20, 0.34) - _tramo(k, 0.80, 0.95))
				b = Vector3(30, 40, 38)
		x = Transform3D(Basis.from_euler(b * G), p)
		var t := _toma(datos().get("_granada", {}), "m")
		de = [x * (t[0] as Transform3D), t[1]] if not t.is_empty() else _libre(p, Vector3(-0.5, 0.3, -0.8), Vector3(-0.8, -0.2, 0.2), 0.8)
	o.transform = x
	_der.nodo.visible = true
	_der.poner(de[0], de[1], Vector3(0.20, -0.22, 0.05), Vector3(0.8, -0.8, 0.1))
	_izq.nodo.visible = true
	_izq.poner(iz[0], iz[1], Vector3(0.20, -0.27, 0.05), Vector3(0.6, -1.0, 0.1))

## De dónde sale la granada (mundo): donde se la vio por última vez en la mano.
func sale_granada() -> Vector3:
	return al_mundo(Vector3(0.050, 0.055, -0.560))

# ================================================================ PIEZAS Y EFECTOS

func _piezas(w: Firearm, dt: float) -> void:
	_corr_t += dt
	if _a.is_empty():
		return
	_corr = 0.0
	if _a.parte == "corredera":
		_corr = clampf(_corr_t / 0.028, 0.0, 1.0) if _corr_t < 0.040 else 1.0 - _tramo(_corr_t, 0.040, 0.095)
		if w.mag == 0 and _corr_t > 0.028 and (not w.reloading or float(_rec.get("total", 1.0)) - w.reload_t < float(_rec.get("total", 1.0)) * 0.80):
			_corr = 1.0                                                # vacía: queda abierta

func _efectos(dt: float) -> void:
	if not _a.is_empty():
		_a.movil.position = Vector3(0, 0, _corr * _a.viaje)
	if _fuego_t > 0.0:
		_fuego_t -= dt
		_fuego.transform = Transform3D(Basis().scaled(_fuego.scale), wx * ((_a.boca as Vector3) + Vector3(0, 0, -0.02)) if not _a.is_empty() else Vector3.ZERO)
		if _fuego_t <= 0.0:
			_fuego.visible = false
			_brillo(0.0)
	for v in _vainas:
		if v.t < 0.55:
			v.t += dt
			v.v.y -= 6.5 * dt
			v.n.position += v.v * dt
			v.n.rotate_object_local(Vector3.RIGHT, v.g.x * dt)
			v.n.rotate_object_local(Vector3.BACK, v.g.z * dt)
			if v.t >= 0.55:
				v.n.visible = false
	_cual_mira(dt)
	_telescopio()
	_por_la_lente()
	_punto_rojo()

## Con dos miras: cuál se está usando. La elige la cámara (por distancia o con el botón 2.ª MIRA); el arma pasa de una a la otra en un cuarto de segundo.
var _seg := 0.0                            ## 0 = la principal … 1 = la segunda en el ojo
func _cual_mira(dt: float) -> void:
	var c := float((_a.get("vis", {}) as Dictionary).get("canto", 0.0))
	var va: bool = _a.get("mira2") != null and PZ.con_segunda(_a.vis, camara._lejos) and (c == 0.0 or c == _lado)
	_seg = float(va) if apuntar < 0.12 else move_toward(_seg, float(va), dt / 0.26)
	_reflex = _seg > 0.5

## Mira de reflejo: el punto está siempre en el centro de la vista, que es adonde va la bala (sin importar cómo se mueva el arma por el retroceso), y sólo se ve
## con el ojo detrás del visor. Las de hierro no lo llevan: apuntan con el guion. Cada mira tiene su retículo (data/piezas.json → ret).
var _puntos := {}                          ## retículo → nodo
func _punto_rojo() -> void:
	var on: bool = not _a.is_empty() and (not _a.telescopio or _reflex) and (_a.lente == null or _reflex) and (str(_a.ret) != "" or _reflex) and (_seg <= 0.0 or _seg >= 1.0) and apuntar > 0.8 and _baja < 0.1 and _rec.is_empty()
	if not on:
		if _punto != null:
			_punto.visible = false
		return
	var cual: String = str((_a.vis as Dictionary).get("ret2", "punto")) if _reflex else (str(_a.ret) if not (_a.vis as Dictionary).is_empty() else "fabrica")
	if not _puntos.has(cual):
		var rojo := liso(Color("2dff5a") if cual in ["aro_v", "hud", "punto_v"] else Color("ff2418"), 0.0, 1.0)
		var p := MeshInstance3D.new()
		p.mesh = _aro(0.0, {"holo": 0.0022, "fabrica": 0.0042, "fino": 0.0024, "punto_v": 0.0030, "aro_v": 0.0028, "cruz_r": 0.0020, "hud": 0.0022}.get(cual, 0.0034), 14)
		p.material_override = rojo
		_preparar(p)
		if not cual in ["punto", "punto_v", "fino", "cruz_r", "hud"]:
			var aro := MeshInstance3D.new()
			aro.mesh = {"fabrica": _aro(0.0215, 0.0232, 36), "aro_v": _aro(0.0190, 0.0205, 36)}.get(cual, _aro(0.0330, 0.0348, 44))
			aro.material_override = rojo
			_preparar(aro)
			p.add_child(aro)
		var bar: Array = {"holo": [[-0.0410, -0.0011, -0.0330, 0.0011], [0.0330, -0.0011, 0.0410, 0.0011], [-0.0011, -0.0410, 0.0011, -0.0330], [-0.0011, 0.0330, 0.0011, 0.0410]],      # las cuatro marcas del aro
			"cruz_r": [[-0.0300, -0.0009, -0.0090, 0.0009], [0.0090, -0.0009, 0.0300, 0.0009], [-0.0009, -0.0300, 0.0009, -0.0090], [-0.0009, 0.0090, 0.0009, 0.0300]],
			"hud": [[-0.0750, -0.0009, -0.0420, 0.0009], [0.0420, -0.0009, 0.0750, 0.0009], [-0.0750, -0.0070, -0.0732, 0.0009], [0.0732, -0.0070, 0.0750, 0.0009], [-0.0280, 0.0400, 0.0280, 0.0415], [-0.0280, 0.0355, -0.0264, 0.0415], [0.0264, 0.0355, 0.0280, 0.0415],
				[-0.0200, -0.0300, -0.0070, -0.0286], [0.0070, -0.0300, 0.0200, -0.0286], [-0.0150, -0.0440, -0.0050, -0.0426], [0.0050, -0.0440, 0.0150, -0.0426], [-0.0180, -0.0008, -0.0070, 0.0008], [0.0070, -0.0008, 0.0180, 0.0008], [-0.0008, 0.0070, 0.0008, 0.0160]]}.get(cual, [])
		if not bar.is_empty():
			var mk := MeshInstance3D.new()
			mk.mesh = _barras(bar)
			mk.material_override = rojo
			_preparar(mk)
			p.add_child(mk)
		add_child(p)
		var e := 0.0135 / FOCO * 2.0
		p.scale = Vector3(e, e, 1.0)
		p.position.z = -0.0135
		_puntos[cual] = p
	if _punto != null and _punto != _puntos[cual]:
		_punto.visible = false
	_punto = _puntos[cual]
	_punto.visible = true

## Mira telescópica: con el ojo en la lente se ve el retículo y el negro alrededor (malla opaca pegada a la cámara: además le ahorra trabajo a la placa).
func con_telescopio() -> bool:
	return _mira != null and _mira.visible

## Mira con aumento en el arma: la imagen de la segunda cámara, sólo mientras el ojo está llegando o ya llegó.
const LUPA_H := 0.42                       ## radio de la lente en la pantalla (medias alturas) con el ojo en su lugar
var _anotada := ""
var _reflex := false                       ## con dos miras: se está usando la segunda (el punto rojo de arriba o la de 45°)
func con_lente() -> bool:
	return _lupa != null and _lupa.on and _tibio == null
func aumento_lente() -> float:
	return PZ.aumento(jugador.weapon(), true, camara._lejos)
## Detrás de la pantalla de carga: se dibuja una vez la lente (su shader y su imagen quedan preparados y la primera vez que se apunta no hay tirón).
var _tibio: MeshInstance3D
func calentar(si: bool) -> void:
	if not si:
		if _tibio:
			_tibio.queue_free()
			_tibio = null
		if _lupa:
			_lupa.apagar()
		return
	if jugador != null and is_instance_valid(jugador) and jugador.has_meta("cargadores"):      # las armas con cada tamaño de cargador que lleva
		for w in CARG.armas(jugador):
			for k in jugador.layout:
				for e in jugador.layout[k]:
					if e is Dictionary and CARG.fisico(str(e.id)) and CARG.va_con(str(e.id), w.id) and CARG.letra(str(e.id)) != CARG.letra_pz(PZ.de(w)):
						_armar(w, CARG.letra(str(e.id))).n.visible = false
	_con_lupa()
	_tibio = MeshInstance3D.new()
	_tibio.mesh = LENTE.vidrio([], 1.2)
	var m := ShaderMaterial.new()
	m.shader = LENTE.SH
	m.set_shader_parameter("img", _lupa.vp.get_texture())
	m.set_shader_parameter("k", 1.0)
	_tibio.material_override = m
	_tibio.scale = Vector3.ONE * 0.001
	_tibio.position = Vector3(0, 0, -0.5)
	camara.add_child(_tibio)
	_lupa.mirar(camara, LUPA_H, 4.0, Opt.fov_1p)
func _con_lupa() -> void:
	if _lupa == null:
		_lupa = LENTE.new()
		add_child(_lupa)
func _por_la_lente() -> void:
	if _lupa == null or _tibio != null:
		return
	var l = _a.get("lente")
	if l == null or _reflex or apuntar < 0.30 or _baja > 0.4 or not visible:
		_lupa.apagar()
		if l != null:
			(l.material_override as ShaderMaterial).set_shader_parameter("k", 0.0)
		return
	var f: Dictionary = _a.vis
	if _anotada != _clave:                                             # si el juego se cierra, que se sepa que se estaba mirando por una lente
		_anotada = _clave
		RASTRO.anota("lente " + str(PZ.de(jugador.weapon()).get("mira", "")))
	_lupa.mirar(camara, float(f.get("h", LUPA_H)), aumento_lente(), Opt.fov_1p)
	var m := l.material_override as ShaderMaterial
	var c: Vector3 = wx * (l.position as Vector3)
	var des := Vector2(c.x * _lado, c.y) / maxf(-c.z, 0.01) * FOCO / float(f.get("h", LUPA_H))
	m.set_shader_parameter("k", smoothstep(0.35, 0.85, apuntar))
	m.set_shader_parameter("corre", des * 0.8)
	if str(f.ret) == "balis":
		_telemetro(l)

## Visor balístico: cuántos metros hay hasta lo que está en el centro (se mide 6 veces por segundo).
var _cifra: MeshInstance3D
var _cifra_n := -2
var _cifra_t := 0.0
func _telemetro(l: MeshInstance3D) -> void:
	if _cifra == null or not is_instance_valid(_cifra) or _cifra.get_parent() != l:
		_cifra = MeshInstance3D.new()
		_cifra.material_override = l.material_override
		_preparar(_cifra)
		l.add_child(_cifra)
		_cifra_n = -2
	if _t < _cifra_t:
		return
	_cifra_t = _t + 0.16
	var o: Vector3 = camara.global_position
	var q := PhysicsRayQueryParameters3D.create(o, o - camara.global_basis.z * 400.0, SHOTS.MASK)
	q.collide_with_areas = true
	q.exclude = jugador.hitbox_rids()
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	var n := -1 if h.is_empty() else roundi(o.distance_to(h.position))
	if n != _cifra_n:
		_cifra_n = n
		_cifra.mesh = LENTE.cifras("---" if n < 0 else str(n), Vector2(0, -0.61), 0.11, Color("ff8a1e"))

## Los retículos de las miras con aumento, en radios de lente (1 = el borde).
static func _marcas(cual: String) -> Array:
	var ti := Color("050505")
	var ro := Color("ff2418")
	match cual:
		"chevron":                                                    # flecha roja y marcas de caída
			return [[[Vector2(0, 0), Vector2(0.056, -0.072), Vector2(0.036, -0.072), Vector2(0, 0), Vector2(0.036, -0.072), Vector2(0, -0.026), Vector2(0, 0), Vector2(0, -0.026), Vector2(-0.036, -0.072), Vector2(0, 0), Vector2(-0.036, -0.072), Vector2(-0.056, -0.072)], ro],
				[[-0.0035, -0.62, 0.0035, -0.10], ti], [[-0.055, -0.185, 0.055, -0.176], ti], [[-0.042, -0.285, 0.042, -0.276], ti], [[-0.030, -0.40, 0.030, -0.391], ti], [[-0.95, -0.0035, -0.30, 0.0035], ti], [[0.30, -0.0035, 0.95, 0.0035], ti]]
		"delta":                                                      # triángulo rojo hueco con la punta en el blanco, y la escala de caída abajo
			return [[[Vector2(0, 0), Vector2(0.060, -0.098), Vector2(0.040, -0.086), Vector2(0, 0), Vector2(0.040, -0.086), Vector2(0, -0.022), Vector2(0, 0), Vector2(0, -0.022), Vector2(-0.040, -0.086), Vector2(0, 0), Vector2(-0.040, -0.086), Vector2(-0.060, -0.098)], ro],
				[[-0.060, -0.098, 0.060, -0.086], ro], [[-0.003, -0.52, 0.003, -0.13], ti], [[-0.046, -0.215, 0.046, -0.207], ti], [[-0.034, -0.305, 0.034, -0.297], ti], [[-0.024, -0.40, 0.024, -0.392], ti]]
		"noct":
			var v := Color("d8ffe0")
			return [[[-0.36, -0.004, -0.06, 0.004], v], [[0.06, -0.004, 0.36, 0.004], v], [[-0.004, -0.36, 0.004, -0.06], v], [[-0.004, 0.06, 0.004, 0.20], v], [["aro", 0.0, 0.012, 10], ro]]
		"term":
			var b := Color("f4f6f8")
			var r := [[[-0.22, -0.005, -0.06, 0.005], b], [[0.06, -0.005, 0.22, 0.005], b], [[-0.005, -0.22, 0.005, -0.06], b], [[-0.005, 0.06, 0.005, 0.22], b], [["aro", 0.0, 0.013, 10], ro]]
			for q in [[-1, -1], [1, -1], [-1, 1], [1, 1]]:                   # esquinas del cuadro
				var x := 0.58 * float(q[0])
				var y := 0.50 * float(q[1])
				r.append([[minf(x, x - 0.13 * q[0]), y - 0.007, maxf(x, x - 0.13 * q[0]), y + 0.007], b])
				r.append([[x - 0.007, minf(y, y - 0.13 * q[1]), x + 0.007, maxf(y, y - 0.13 * q[1])], b])
			return r
		"lupa":                                                        # el punto rojo visto con el aumento de atrás
			return [[["aro", 0.0, 0.020, 14], ro]]
		"lupa_holo":
			return [[["aro", 0.0, 0.014, 12], ro], [["aro", 0.180, 0.196, 30], ro]]
		"herradura":                                                   # doble: herradura abierta abajo, punto y dos marcas
			return [[["aro", 0.085, 0.108, 22, -0.75, PI + 0.75], ro], [["aro", 0.0, 0.017, 12], ro], [[-0.0035, -0.55, 0.0035, -0.17], ti], [[-0.040, -0.26, 0.040, -0.251], ti], [[-0.030, -0.39, 0.030, -0.381], ti]]
		"balis":                                                       # balístico: cruz naranja abierta, escalones a los lados y corchetes; abajo va la distancia
			var na := Color("ff8a1e")
			var r := [[["aro", 0.0, 0.0125, 10], na], [[-0.34, -0.0035, -0.07, 0.0035], na], [[0.07, -0.0035, 0.34, 0.0035], na], [[-0.0035, -0.34, 0.0035, -0.07], na]]
			for k in range(1, 4):
				for q in [-1, 1]:
					r.append([[q * (0.07 + k * 0.09) - 0.0032, -0.020, q * (0.07 + k * 0.09) + 0.0032, 0.020], na])
				r.append([[-0.028 + k * 0.004, -0.07 - k * 0.09 - 0.0032, 0.028 - k * 0.004, -0.07 - k * 0.09 + 0.0032], na])
			for q in [-1, 1]:                                             # corchetes del telémetro
				r.append([[q * 0.26 - 0.006, -0.70, q * 0.26 + 0.006, -0.52], na])
				r.append([[minf(q * 0.26, q * 0.21), -0.70, maxf(q * 0.26, q * 0.21), -0.688], na])
				r.append([[minf(q * 0.26, q * 0.21), -0.532, maxf(q * 0.26, q * 0.21), -0.52], na])
			return r
		_:                                                             # variable: cruz fina, aro partido y punto encendido
			var r := [[["aro", 0.0, 0.0105, 10], ro], [["aro", 0.105, 0.117, 14, 0.5, PI - 0.5], ro], [["aro", 0.105, 0.117, 14, PI + 0.5, TAU - 0.5], ro],
				[[-0.95, -0.003, -0.16, 0.003], ti], [[0.16, -0.003, 0.95, 0.003], ti], [[-0.003, -0.95, 0.003, -0.16], ti], [[-0.95, -0.011, -0.62, 0.011], ti], [[0.62, -0.011, 0.95, 0.011], ti], [[-0.011, -0.95, 0.011, -0.62], ti]]
			for k in range(1, 5):
				var y := -0.16 - k * 0.095
				r.append([[-0.030 + k * 0.003, y - 0.003, 0.030 - k * 0.003, y + 0.003], ti])
			return r

var _lentes := {}                          ## retículo → nodo
func _telescopio() -> void:
	var on: bool = not _a.is_empty() and _a.telescopio and _seg <= 0.0 and apuntar > 0.86 and _baja < 0.1 and _rec.is_empty()
	if not on:
		if _mira != null:
			_mira.visible = false
		return
	var cual := str(_a.ret)
	if not _lentes.has(cual):
		_lentes[cual] = _lente(cual)
		add_child(_lentes[cual])
	if _mira != null and _mira != _lentes[cual]:
		_mira.visible = false
	_mira = _lentes[cual]
	_mira.visible = true
	# el balanceo se ve en el retículo: apenas
	var e := 0.0135 / FOCO * 2.0
	_mira.scale = Vector3(e, e, 1.0)
	_mira.position = Vector3(_arr.y * 0.0012 + _rr.y * 0.0006, -_arr.x * 0.0012 + _rr.x * 0.0010, 0.0)

## El dibujo de cada lente. Medidas en alturas de pantalla (0,5 = media pantalla).
func _lente(cual: String) -> Node3D:
	var n := Node3D.new()
	var negro := liso(Color.BLACK, 0.0, 1.0)
	var tinta := liso(Color("050505"), 0.0, 1.0)
	var rojo := liso(Color("ff2a1a"), 0.0, 1.0)
	var capas := []
	match cual:
		"chevron":                                                    # prismática 4×: flecha roja y marcas de caída
			capas = [[_aro(0.395, 6.0, 72), negro], [_aro(0.386, 0.3952, 72), liso(Color("101214"), 0.0, 1.0)],
				[_barras([[-0.0006, -0.20, 0.0006, -0.030], [-0.016, -0.0607, 0.016, -0.0593], [-0.012, -0.0957, 0.012, -0.0943], [-0.008, -0.1357, 0.008, -0.1343], [-0.386, -0.0006, -0.10, 0.0006], [0.10, -0.0006, 0.386, 0.0006]]), tinta],
				[_tris([Vector2(0, 0), Vector2(0.0190, -0.0230), Vector2(0.0125, -0.0230), Vector2(0, 0), Vector2(0.0125, -0.0230), Vector2(0, -0.0082), Vector2(0, 0), Vector2(0, -0.0082), Vector2(-0.0125, -0.0230), Vector2(0, 0), Vector2(-0.0125, -0.0230), Vector2(-0.0190, -0.0230)]), rojo]]
		"fina":                                                       # variable: cruz fina abierta en el centro, aro partido y punto encendido
			var b := [[-0.44, -0.0005, -0.045, 0.0005], [0.045, -0.0005, 0.44, 0.0005], [-0.0005, -0.44, 0.0005, -0.045], [-0.44, -0.0022, -0.26, 0.0022], [0.26, -0.0022, 0.44, 0.0022], [-0.0022, -0.44, 0.0022, -0.26]]
			for k in range(1, 5):
				b.append([-0.006, -0.045 - k * 0.042, 0.006, -0.0442 - k * 0.042])
				for q in [-1, 1]:
					b.append([q * (0.045 + k * 0.042) - 0.0004, -0.005, q * (0.045 + k * 0.042) + 0.0004, 0.005])
			capas = [[_aro(0.452, 6.0, 72), negro], [_barras(b), tinta], [_aro(0.0, 0.0030, 12), rojo], [_aro(0.0300, 0.0316, 40), rojo]]
		"mil":                                                        # larga: escala en milésimas a los dos lados y para abajo
			var b := [[-0.40, -0.0004, 0.40, 0.0004], [-0.0004, -0.40, 0.0004, 0.40], [-0.40, -0.0030, -0.33, 0.0030], [0.33, -0.0030, 0.40, 0.0030], [-0.0030, -0.40, 0.0030, -0.33]]
			for k in range(1, 11):
				var u := 0.030 * k
				var h := 0.0075 if k % 5 == 0 else 0.0042
				b.append_array([[-u - 0.0003, -h, -u + 0.0003, h], [u - 0.0003, -h, u + 0.0003, h], [-h, -u - 0.0003, h, -u + 0.0003]])
				if k <= 5: b.append([-h, u - 0.0003, h, u + 0.0003])
				if k % 2 == 0:
					for q in range(1, k + 1, 2):
						b.append_array([[q * 0.03 - 0.0012, -u - 0.0004, q * 0.03 + 0.0012, -u + 0.0004], [-q * 0.03 - 0.0012, -u - 0.0004, -q * 0.03 + 0.0012, -u + 0.0004]])
			capas = [[_aro(0.405, 6.0, 72), negro], [_aro(0.397, 0.4052, 72), liso(Color("0b0c0d"), 0.0, 1.0)], [_barras(b), tinta], [_aro(0.0, 0.0014, 10), rojo]]
		"noct":                                                       # visor nocturno: campo redondo y ancho, retículo negro grueso
			capas = [[_aro(0.440, 6.0, 72), negro], [_aro(0.432, 0.4405, 72), liso(Color("06140a"), 0.0, 1.0)],
				[_barras([[-0.16, -0.0009, -0.020, 0.0009], [0.020, -0.0009, 0.16, 0.0009], [-0.0009, -0.16, 0.0009, -0.020], [-0.0009, 0.020, 0.0009, 0.08]]), tinta], [_aro(0.0, 0.0032, 12), rojo]]
		"term":                                                       # térmica: pantalla rectangular con sus esquinas marcadas
			var bl := liso(Color("f2f4f5"), 0.0, 1.0)
			var b := [[-0.055, -0.0009, -0.012, 0.0009], [0.012, -0.0009, 0.055, 0.0009], [-0.0009, -0.055, 0.0009, -0.012], [-0.0009, 0.012, 0.0009, 0.055]]
			for q in [[-1, -1], [1, -1], [-1, 1], [1, 1]]:
				var x := 0.47 * float(q[0])
				var y := 0.345 * float(q[1])
				b.append_array([[minf(x, x - 0.05 * q[0]), y - 0.0012, maxf(x, x - 0.05 * q[0]), y + 0.0012], [x - 0.0012, minf(y, y - 0.05 * q[1]), x + 0.0012, maxf(y, y - 0.05 * q[1])]])
			for k in 5: b.append([0.40 + k * 0.011, 0.300, 0.408 + k * 0.011, 0.316])          # batería
			capas = [[_barras([[-6, 0.385, 6, 6], [-6, -6, 6, -0.385], [-6, -0.386, -0.515, 0.386], [0.515, -0.386, 6, 0.386]]), negro], [_barras(b), bl], [_aro(0.0, 0.0026, 12), rojo]]
		_:
			capas = [[_aro(0.405, 6.0, 72), negro], [_aro(0.397, 0.4052, 72), liso(Color("0b0c0d"), 0.0, 1.0)], [_reticulo(), tinta], [_aro(0.0, 0.0022, 12), rojo]]
	for q in capas:
		var mi := MeshInstance3D.new()
		mi.mesh = q[0]
		mi.material_override = q[1]
		_preparar(mi)
		mi.position.z = -0.0135 + 0.0002 * n.get_child_count()
		n.add_child(mi)
	return n

## Aro plano entre dos radios (en alturas de pantalla).
static func _aro(r0: float, r1: float, n: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var ix := PackedInt32Array()
	for j in n + 1:
		var a := TAU * j / n
		v.append(Vector3(cos(a) * r0, sin(a) * r0, 0))
		v.append(Vector3(cos(a) * r1, sin(a) * r1, 0))
		if j < n:
			ix.append_array([j * 2, j * 2 + 1, j * 2 + 3, j * 2, j * 2 + 3, j * 2 + 2])
	return _malla(v, ix)
static func _reticulo() -> ArrayMesh:
	return _barras([[-0.40, -0.0007, -0.012, 0.0007], [0.012, -0.0007, 0.40, 0.0007], [-0.0007, -0.40, 0.0007, -0.012], [-0.0007, 0.012, 0.0007, 0.40],
			[-0.40, -0.003, -0.20, 0.003], [0.20, -0.003, 0.40, 0.003], [-0.003, -0.40, 0.003, -0.20],
			[-0.010, -0.0507, 0.010, -0.0493], [-0.007, -0.1007, 0.007, -0.0993], [-0.010, -0.1507, 0.010, -0.1493]])
## Rectángulos planos [x0, y0, x1, y1].
static func _barras(l: Array) -> ArrayMesh:
	var v := PackedVector3Array()
	var ix := PackedInt32Array()
	for q in l:
		var b := v.size()
		v.append_array([Vector3(q[0], q[1], 0), Vector3(q[2], q[1], 0), Vector3(q[2], q[3], 0), Vector3(q[0], q[3], 0)])
		ix.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
	return _malla(v, ix)
static func _tris(l: Array) -> ArrayMesh:
	var v := PackedVector3Array()
	for p in l:
		v.append(Vector3(p.x, p.y, 0))
	return _malla(v, PackedInt32Array(range(v.size())))
static func _malla(v: PackedVector3Array, ix: PackedInt32Array) -> ArrayMesh:
	var n := PackedVector3Array()
	n.resize(v.size())
	n.fill(Vector3.BACK)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

## Objetos sueltos de la mano (se crean la primera vez): cargador de pistola, cartucho, granada, cuchillo. Mismas medidas que resolver_objetos.py.
func _mostrar_obj(n: String, on: bool) -> Node3D:
	if not _objs.has(n):
		var r := Node3D.new()
		_esp.add_child(r)
		var pon := func(m: Mesh, p: Vector3, c: Color, br := 0.25, g := Vector3.ZERO) -> void:
			var mi := MeshInstance3D.new()
			mi.mesh = m
			mi.position = p
			mi.rotation = g
			mi.material_override = liso(c, br)
			_preparar(mi)
			r.add_child(mi)
		match n:
			"cargador":
				pon.call(_caja(0.023, 0.111, 0.033), Vector3(0, 0.0595, 0), Color("2a2c2f"), 0.5)
				pon.call(_caja(0.027, 0.008, 0.039), Vector3(0, 0.003, -0.001), Color("151617"), 0.2)
				pon.call(_cil(0.0045, 0.0045, 0.022), Vector3(0, 0.117, -0.002), Color("c79a45"), 0.9, Vector3(PI * 0.5, 0, 0))
			"cartucho":
				pon.call(_cil(0.0102, 0.0102, 0.054), Vector3(0, 0, -0.007), Color("a32018"), 0.35, Vector3(PI * 0.5, 0, 0))
				pon.call(_cil(0.0108, 0.0104, 0.014), Vector3(0, 0, 0.027), Color("c79a45"), 0.9, Vector3(PI * 0.5, 0, 0))
			_ when n.begins_with("g_") or ActorS.CURA.es(n):
				var mi := EQUIPO.objeto(n, true)
				if mi:
					_preparar(mi)
					mi.position = -mi.mesh.get_aabb().get_center() + Vector3(0, 0.012 if n == "g_frag" else 0.0, 0)
					r.add_child(mi)
			"cuchillo":
				pon.call(_cil(0.0125, 0.0145, 0.115), Vector3(0, -0.0025, 0), Color("1c1d1f"), 0.15)
				pon.call(_caja(0.022, 0.008, 0.052), Vector3(0, 0.059, 0), Color("2b2d30"), 0.5)
				pon.call(_hoja(), Vector3(0, 0.063, 0), Color("9aa0a4"), 1.0)
		_objs[n] = r
	(_objs[n] as Node3D).visible = on
	return _objs[n]

static func _caja(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b
static func _cil(r0: float, r1: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r0
	c.bottom_radius = r1
	c.height = h
	c.radial_segments = 14
	c.rings = 0
	return c
## Hoja de cuchillo táctico: 17 cm, filo y lomo, punta caída.
static func _hoja() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var per := [[0.0, -0.015, 0.013], [0.055, -0.016, 0.013], [0.110, -0.014, 0.012], [0.145, -0.008, 0.009], [0.170, 0.003, 0.004]]      # y, filo (−z), lomo (+z)
	for j in per.size() - 1:
		var a: Array = per[j]
		var b: Array = per[j + 1]
		for s in [-1.0, 1.0]:
			var g0: float = 0.0022 * s
			var g1: float = 0.0022 * s * (1.0 if j < per.size() - 2 else 0.2)
			var p := [Vector3(0, a[0], a[1]), Vector3(g0, a[0], a[1] + 0.011), Vector3(g0, a[0], a[2]), Vector3(0, b[0], b[1]), Vector3(g1, b[0], minf(b[1] + 0.011, b[2])), Vector3(g1, b[0], b[2])]
			for t in [[0, 1, 4], [0, 4, 3], [1, 2, 5], [1, 5, 4]]:
				var n: Vector3 = (p[t[1]] - p[t[0]]).cross(p[t[2]] - p[t[0]]).normalized()
				for q in t:
					st.set_normal(n if n.x * s > 0.0 else -n)
					st.add_vertex(p[q])
	return st.commit()
