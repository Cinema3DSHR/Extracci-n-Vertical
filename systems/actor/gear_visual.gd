class_name GearVisual
extends RefCounted
## Equipo puesto sobre el modelo del operador (mochila, casco, chaleco, cinturón): los GLB de assets/props/items pegados a los huesos,
## en línea y con su color. Sólo visual. Se usa en la pantalla de equipo; en la partida se evalúa mostrar nada más la mochila.

## tipo → [hueso, desplazamiento desde el hueso EN EL ESPACIO DEL MODELO (+Z adelante, +Y arriba), rotación (grados), escala]
const PLACE := {
	"pack": ["Spine2", Vector3(0.0, -0.1, -0.2), Vector3(0, 0, 0), 0.34],
	"helmet": ["Head", Vector3(0.0, 0.1, 0.02), Vector3(0, 0, 0), 0.215],
	"vest": ["Spine2", Vector3(0.0, -0.12, -0.12), Vector3(0, 0, 0), 0.3],
	"belt": ["Hips", Vector3(0.0, 0.08, 0.0), Vector3(0, 0, 0), 0.17]}

static func clear(a: Actor) -> void:
	if a.skel == null:
		return
	for c in a.skel.get_children():
		if str(c.name).begins_with("GearVis_"):
			c.queue_free()

static func attach(a: Actor, worn: Dictionary, kinds: Array) -> void:
	clear(a)
	if a.skel == null:
		return
	for kind in kinds:
		var p = worn.get(kind)
		if not (p is Dictionary):
			continue
		var path := "res://assets/props/items/%s.glb" % str(p.id)
		if not ResourceLoader.exists(path):
			continue
		var cfg: Array = PLACE[kind]
		var att := BoneAttachment3D.new()
		att.name = "GearVis_%s" % kind
		att.bone_name = "mixamorig_" + str(cfg[0])
		a.skel.add_child(att)
		var n := (load(path) as PackedScene).instantiate() as Node3D
		att.add_child(n)
		place(a, att, n, cfg[1], Basis.from_euler((cfg[2] as Vector3) * PI / 180.0).scaled(Vector3.ONE * float(cfg[3])))
		ink(n)

## Coloca `n` (hijo de la BoneAttachment3D `att`) a `offset` del hueso EN EL ESPACIO DEL MODELO (adelante = +Z) con la orientación `basis`;
## así no importa cómo estén orientados los huesos del esqueleto.
static func place(a: Actor, att: BoneAttachment3D, n: Node3D, offset: Vector3, basis: Basis) -> void:
	var bi := a.skel.find_bone(att.bone_name)
	var rest := a.skel.get_bone_global_rest(bi)
	var origin_m := a.skel.transform * rest.origin
	var target_m := Transform3D(basis, origin_m + offset)
	n.transform = rest.affine_inverse() * (a.skel.transform.affine_inverse() * target_m)

## Colores del modelo conservados, con contorno de tinta por silueta (mismo estilo que los cartuchos).
static func ink(n: Node3D) -> void:
	n.set_meta("no_tech", true)
	var sh := load("res://systems/ui/ink_line.gdshader") as Shader
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i) as BaseMaterial3D
			var sm := ShaderMaterial.new()
			sm.shader = sh
			sm.set_shader_parameter("tone", 1.0)
			sm.set_shader_parameter("tint", src.albedo_color if src else Color(0.5, 0.5, 0.5))
			mi.set_surface_override_material(i, sm)
