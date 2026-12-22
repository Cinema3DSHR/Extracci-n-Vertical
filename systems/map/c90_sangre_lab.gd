extends Blood
## La sangre del juego (Blood, congelada en la APK) adaptada al laboratorio: las gotas y los charcos usan las mismas superficies reales que
## C90Blood (nunca flotando). El charco no se hace donde el cuerpo estaba al morir: lo pone c90_actor debajo de la cadera cuando ya cayó.
const Manchas := preload("res://systems/map/c90_blood.gd")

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
