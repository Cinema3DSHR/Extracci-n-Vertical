extends SkeletonModifier3D
## Un gesto corto que manda sobre los brazos (y la cabeza) mientras el resto del cuerpo sigue con lo suyo: las CURAS de Oliver, hechas en NIGHTFALL LAB para su cuerpo y su equipo.
## Son dos clips pegados: buscar la cosa en su lugar y atenderse. Va después de los brazos en el arma (ArmIK) y antes del puño (ropa.gd › Manga). Sin class_name.
##   una mano   jeringa, venda o botiquín en el cuerpo o la pierna: el fusil queda en la otra
##   dos manos  todo lo de un brazo, y los torniquetes: el fusil va antes a la espalda
const CLIPS := "res://assets/equipo/oliver/gestos.res"
const ROPA := preload("res://systems/actor/ropa.gd")
const P := "mixamorig_"
const DE_GESTO := {"torniquete": "torniquete", "bandage": "venda", "medkit": "botiquin", "surgical_kit": "botiquin", "inj_life": "jeringa", "inj_adrenaline": "jeringa", "inj_stamina": "jeringa"}
const EN_MANO := {"torniquete": [1, 0.0, 0.046], "jeringa": [2, -0.2, 0.034], "venda": [3, -0.4, 0.046]}         ## parte de me_botica · su centro · qué tan adentro de la palma
static var _bib: AnimationLibrary
static var _cosas := {}

var clips: Array = []                 ## [buscar, atender]
var w := 0.0
var s := 0.0                          ## segundos dentro del clip
var cual := 0
var que := ""
var mano: BoneAttachment3D
var _p := {}

static func hay() -> bool:
	return ResourceLoader.exists(CLIPS)

static func de(a) -> Node:
	var g = a.skel.get_node_or_null("Gesto")
	if g == null:
		g = load("res://systems/actor/gesto.gd").new()
		g.name = "Gesto"
		a.skel.add_child(g)
		var c = a.skel.get_node_or_null("ArmClear")
		if c != null:
			a.skel.move_child(g, c.get_index() + 1)
	return g

## La postura de los clips: a = agachado · n = fusil a la derecha · j = a la izquierda.
## `donde`: torso, brazo, pierna o muslo. Devuelve si van las dos manos, o null si esa cosa no tiene gesto.
static func plan(id: String, donde: String, agachado: bool, zurdo: bool, en_mochila: bool) -> Dictionary:
	if not DE_GESTO.has(id) or not hay():
		return {}
	if _bib == null:
		_bib = load(CLIPS)
	var q: String = DE_GESTO[id]
	if q == "jeringa":
		donde = "muslo"
	var dos := q == "torniquete" or donde == "brazo"
	var v := ("a" if agachado or donde == "pierna" else "") + ("j" if zurdo else "n")
	var de_ := "mochila" if en_mochila else {"torniquete": "pecho", "jeringa": "jeringas"}.get(q, "chaleco") as String
	var x := ("tercia_%s_%s" if dos else "busca_%s_%s") % [v, "pecho" if dos and de_ == "jeringas" else de_]
	var y := ("dos_%s_%s_%s" if dos else "cura_%s_%s_%s") % [v, q, donde]
	if not _bib.has_animation(x) or not _bib.has_animation(y):
		return {}
	return {"clips": [_bib.get_animation(x), _bib.get_animation(y)], "dos": dos, "agachado": v.begins_with("a"), "que": q, "mano": "Left" if zurdo == dos else "Right"}

## `k` 0…1 de toda la cura; `k0`: hasta dónde es buscar (si no viene de la mochila, lo que dura el clip).
func pasar(pl: Dictionary, k: float, dt: float) -> void:
	if pl.is_empty():
		w = move_toward(w, 0.0, dt / 0.16)
		_soltar()
		return
	clips = pl.clips
	var la: float = clips[0].length
	var lb: float = clips[1].length
	var t := k * (la + lb)
	cual = 0 if t < la else 1
	s = t if cual == 0 else t - la
	w = move_toward(w, 1.0, dt / 0.14)
	var q := ""
	if cual == 0:
		if t >= float(clips[0].get_meta("saca", la * 0.5)):
			q = "venda" if pl.que == "botiquin" else str(pl.que)
	elif s <= float(clips[1].get_meta("fin", lb)):
		q = "jeringa" if clips[1].has_meta("jeringa") and s >= float(clips[1].get_meta("jeringa")) else ("venda" if pl.que == "botiquin" else str(pl.que))
	if q != que:
		_tomar(q, str(pl.mano))

func _soltar() -> void:
	if que != "":
		_tomar("", "Left")

func _tomar(q: String, m: String) -> void:
	que = q
	if mano == null:
		if q == "":
			return
		mano = BoneAttachment3D.new()
		mano.name = "Cura"
		get_skeleton().add_child(mano)
		var mi := MeshInstance3D.new()
		mi.name = "Malla"
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("no_tech", true)
		mano.add_child(mi)
		get_skeleton().move_child(mano, 0)
	mano.visible = q != ""
	if q == "":
		return
	mano.bone_name = P + m + "Hand"
	var x: MeshInstance3D = mano.get_child(0)
	x.mesh = cosa(q)
	x.material_override = load("res://systems/actor/equipo.gd").material("coyote")
	var l := -1.0 if m == "Left" else 1.0
	x.transform = Transform3D(Basis(Vector3(0, l, 0), Vector3(0, 0, 1), Vector3(l, 0, 0)), Vector3(0, 0.085, -float(EN_MANO[q][2])) * ROPA.ESC)

## La jeringa, la venda o el torniquete sueltos, con el origen en su centro.
static func cosa(q: String) -> ArrayMesh:
	if not _cosas.has(q):
		_cosas[q] = ROPA.parte("me_botica", int(EN_MANO[q][0]), Vector3(float(EN_MANO[q][1]), 0, 0))
	return _cosas[q]

func _process_modification() -> void:
	if w <= 0.0 or clips.is_empty():
		return
	var k := get_skeleton()
	var a: Animation = clips[cual]
	if not _p.has(a):
		var l := []
		for i in a.get_track_count():
			var h := k.find_bone(String(a.track_get_path(i).get_concatenated_subnames()))
			if h >= 0:
				l.append([i, h, a.track_get_type(i)])
		_p[a] = l
	for x in _p[a]:
		if x[2] == Animation.TYPE_ROTATION_3D:
			k.set_bone_pose_rotation(x[1], k.get_bone_pose_rotation(x[1]).slerp(a.rotation_track_interpolate(x[0], s), w))
		elif x[2] == Animation.TYPE_POSITION_3D:
			k.set_bone_pose_position(x[1], k.get_bone_pose_position(x[1]).lerp(a.position_track_interpolate(x[0], s), w))
