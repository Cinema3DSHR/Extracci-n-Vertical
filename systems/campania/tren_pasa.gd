extends "res://systems/torre/salida.gd"
## EL TREN DE LAS DOS Y VEINTE: el mismo de la extracción, pero no para: frena en el andén y sigue. Mientras pasa, tapa el ruido (mision.gd · tapa). Sin class_name.

const LLEGA := 9.0                      ## s desde que se lo pide hasta que está encima
var u := -1.0                           ## s desde que se lo pidió; −1 = no hay tren
var sonido := 0.0                       ## 0 … 1: cuánto tapa ahora

func pasar() -> void:
	if u < 0.0:
		u = 0.0
		_tocar("nf_asc_campana", -12.0, 0.8)

func tic(dt: float) -> void:
	if u < 0.0:
		return
	u += dt
	if u < LLEGA:
		estado = "viene"
		t = float(ABRE.tren) - 9.0 + u
	else:
		estado = "cierra"
		t = 1.3 + (u - LLEGA)
	_mover_tren()
	sonido = clampf((u - 2.5) / 2.5, 0.0, 1.0) * clampf((LLEGA + 9.0 - u) / 3.0, 0.0, 1.0)
	if u > LLEGA + 9.0:
		u = -1.0
		sonido = 0.0
		estado = "cerrada"
		_son.stop()
		tren.visible = false

func _atropellar(corre: bool) -> void:
	if not corre or not tren.visible:
		return
	for b in inc.gente:
		if b.vivo and not b.afuera:
			var l := _en_tren(b.pos())
			if absf(l.x) < 24.0 and absf(l.z) < 2.1 and l.y > -2.2 and l.y < 1.0:
				b.a.take_damage({"type": "blast", "damage": 900.0, "zone": "torso", "dir": tren.global_transform.basis.x, "point": b.pos() + Vector3.UP, "shooter": null})
