extends Blood
## La sangre del juego (Blood, congelada en la APK) adaptada al laboratorio: las gotas y los charcos usan las mismas superficies reales que
## C90Blood (nunca flotando). El charco no se hace donde el cuerpo estaba al morir: lo pone c90_actor debajo de la cadera cuando ya cayó.
const Manchas := preload("res://systems/map/c90_blood.gd")
const HUMO := preload("res://systems/fx/humo.gd")

## La protección frenó la bala: ese tiro no salpica ni deja orificio (c90_actor._armor_absorb).
var muda := false

## Blood dibuja sus texturas punto por punto la primera vez que las necesita: acá se hacen al armar la partida, detrás de la pantalla de carga.
func _ready() -> void:
	super()
	Manchas._material()

## El balazo: niebla roja en vez de gotas (systems/fx/humo.gd). Pegada a la cámara (te dieron a vos) no se dibuja: taparía la pantalla.
func spray(point: Vector3, dir: Vector3, through: bool, _heavy := false, power := 1.0) -> void:
	if muda:
		return
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_to(point) < 1.0:
		return
	HUMO.sangre(point, dir, through, power)

func stain(pos: Vector3, normal: Vector3, size: float, grow := false, mat: Material = null) -> MeshInstance3D:
	if mat == null:                                   # gotas: por las reglas de C90Blood
		if normal.y > 0.7:
			Manchas.stain(self, pos + Vector3.UP * 0.05, size * 0.6)
		elif absf(normal.y) < 0.3:
			Manchas.wall(self, pos, normal, size * 0.6)
		return _stains[_stain_i]
	return super.stain(pos, normal, size, grow, mat)

## Lo llaman Actor._die y Dismember en el lugar donde estaba parado: se ignora (ver charco()).
func pool(_pos: Vector3) -> void:
	pass

## Charco que crece debajo del cuerpo ya caído.
func charco(pos: Vector3) -> void:
	var y := Manchas.piso_bajo(pos)
	if is_nan(y):
		return
	for size in [1.1, 0.8, 0.55, 0.35]:
		if Manchas._cabe_piso(pos, y, size * 0.45):
			var mi := super.stain(Vector3(pos.x, y, pos.z), Vector3.UP, size, false, _pool_mat)
			var full := mi.scale
			mi.scale = full * Vector3(0.15, 0.15, 1.0)
			mi.create_tween().tween_property(mi, "scale", full, 4.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			return

## El agujero y la sangre en la ropa: heridas_ropa.gd (sin sumar dibujos).
const HERIDAS := preload("res://systems/actor/heridas_ropa.gd")
func wound(a: Actor, bone: String, point: Vector3, dir: Vector3, power: float, through := false, wound_k := 1.0,
		_entry := Vector3.INF, _exit := Vector3.INF, _entry_bone := "") -> void:
	if not muda:
		HERIDAS.poner(a, bone, point, dir, clampf((0.055 + 0.022 * power) * minf(wound_k, 1.6), 0.06, 0.15), through)
