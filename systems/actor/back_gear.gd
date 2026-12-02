class_name BackGear
extends RefCounted
## Lo que se ve en la espalda del operador durante la partida: la mochila (modelo liviano de ~300–500 triángulos, color opaco con
## contorno) y, al costado, el arma larga colgada de sus correas mientras no la tiene en la mano.
## Todo cuelga de un hueso de la espalda, detrás del cuerpo y de los brazos: no atraviesa nada.

const PACK_OFFSET := Vector3(0.0, -0.1, -0.24)
const PACK_SCALE := 0.42
const PACK_HALF := {"pack_1": 0.165, "pack_2": 0.2, "pack_3": 0.23, "pack_4": 0.27}         # medio ancho de cada mochila
## Dónde cuelga el arma larga: a un costado de la mochila, a media altura (x se suma al medio ancho de la mochila puesta).
## Sólo las armas largas se cuelgan de la mochila (la pistola queda en la funda del muslo). La mochila tiene dos costados: la primera arma larga
## va a un lado y, si hay otra, al otro.
const HANG := {"primary": Vector3(1.0, -0.14, -0.3), "secondary": Vector3(-1.0, -0.1, -0.28)}

static func update(a: Actor) -> void:
	if a.skel == null:
		return
	var root := a.skel.get_node_or_null("BackGear") as BoneAttachment3D
	if a.pack_id == "":
		if root:
			root.queue_free()
		return
	if root == null or str(root.get_meta("pack", "")) != a.pack_id:
		if root:
			root.free()
		root = BoneAttachment3D.new()
		root.name = "BackGear"
		root.bone_name = "mixamorig_Spine2"
		root.set_meta("pack", a.pack_id)
		a.skel.add_child(root)
		var path := "res://assets/props/items/%s_lp.glb" % a.pack_id
		if ResourceLoader.exists(path):
			var n := (load(path) as PackedScene).instantiate() as Node3D
			n.name = "Pack"
			root.add_child(n)
			GearVisual.place(a, root, n, PACK_OFFSET, Basis.IDENTITY.scaled(Vector3.ONE * PACK_SCALE))
			GearVisual.ink(n)
	for slot in HANG:
		var hang := root.get_node_or_null("Hang_" + slot) as Node3D
		var w = a.weapons.get(slot)
		var want: bool = w is Firearm and not (w as Firearm).is_pistol and a.current != slot
		if not want:
			if hang:
				hang.visible = false
			continue
		if hang != null and str(hang.get_meta("wid", "")) != (w as Firearm).id:
			hang.free()
			hang = null
		if hang == null:
			var tmp := Firearm.create((w as Firearm).id)
			var m: Node3D = tmp.model
			tmp.remove_child(m)
			tmp.free()
			hang = Node3D.new()
			hang.name = "Hang_" + slot
			hang.set_meta("wid", (w as Firearm).id)
			root.add_child(hang)
			hang.add_child(m)
			var rot := Basis.from_euler(Vector3(PI * 0.5, 0.0, 0.0))                  # el cañón mira hacia arriba
			if HANG[slot].x > 0.0:
				rot = Basis.from_euler(Vector3(0, 0, deg_to_rad(-12.0))) * Basis.from_euler(Vector3(0, -PI * 0.5, 0)) * rot
			else:
				rot = Basis.from_euler(Vector3(0, 0, deg_to_rad(12.0))) * Basis.from_euler(Vector3(0, PI * 0.5, 0)) * rot
			var hp: Vector3 = HANG[slot]
			hp.x = signf(hp.x) * (float(PACK_HALF.get(a.pack_id, 0.18)) + 0.06)
			GearVisual.place(a, root, hang, hp, rot)
		hang.visible = true
