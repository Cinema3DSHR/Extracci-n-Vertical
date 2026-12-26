extends "res://systems/modes/reglas/regla.gd"
## CUARTEL GENERAL: una zona a la vez. Se toma, da un punto por segundo y, mientras lo tiene, ese equipo NO vuelve a entrar: el que cae espera. Se termina cuando el
## rival lo saca o a los DURA segundos; ahí vuelven todos y se abre otro, avisado antes para llegar a tiempo.

const DURA := 40.0
const AVISO := 9.0
const ABIERTO := 45.0                    ## s sin que nadie lo tome: se muda
var i := -1
var estado := "aviso"                    ## aviso · libre · tomado
var t := AVISO
var hechos := 0
var caidos_t := 0.0
var _orden_i: Array = []

func empezar() -> void:
	_orden_i = range(m.zonas.size())
	_siguiente()

func _siguiente() -> void:
	if m.zonas.is_empty():
		return
	i += 1
	if i >= _orden_i.size():
		i = 0
	estado = "aviso"
	t = AVISO
	var z := zona()
	z.duenio = 0
	z.prog = 0.0
	z.pelea = false
	m.aviso.emit("PRÓXIMO CUARTEL: %s" % str(z.n).to_upper(), Color(1.0, 0.8, 0.3))
	for b in m.gente:
		b.orden_t = m._rng.randf_range(0.0, 1.5)

func zona() -> Dictionary:
	return m.zonas[_orden_i[i]] if i >= 0 and not m.zonas.is_empty() else {}

func zonas_vivas() -> Array:
	return [zona()] if i >= 0 else []

func disputado(_eq: int) -> Array:
	return [zona().c] if i >= 0 else []

func tic(dt: float) -> void:
	if i < 0:
		return
	var z := zona()
	t -= dt
	match estado:
		"aviso":
			if t <= 0.0:
				estado = "libre"
				t = ABIERTO
				m.aviso.emit("CUARTEL ABIERTO: %s" % str(z.n).to_upper(), Color(1.0, 0.8, 0.3))
		"libre":
			m._tomar(z, dt)
			if z.duenio != 0:
				estado = "tomado"
				t = DURA
				hechos += 1
			elif t <= 0.0 and not z.pelea and absf(z.prog) < 0.05:
				_siguiente()
		"tomado":
			var de: int = z.duenio
			m._tomar(z, dt)
			if z.duenio == 0:
				m.aviso.emit("CUARTEL DESTRUIDO" if de == 2 else "PERDIMOS EL CUARTEL", m.COLOR[3 - de])
				for b in m.gente:
					if b.eq == 3 - de and m.en_zona(b, z):
						b.puntos += 150
				_siguiente()
			elif t <= 0.0:
				_siguiente()

func segundo() -> void:
	var z := zona()
	if estado == "tomado" and not z.pelea:
		m.sumar(z.duenio, 1.0)

func puede_volver(b) -> bool:
	return not (estado == "tomado" and zona().duenio == b.eq)

func orden(b) -> Dictionary:
	if i < 0:
		return {}
	return m.orden_zona(b, zona())

func orden_vale(_b, o: Dictionary) -> bool:
	return not o.has("zona") or o.zona == zona()

func frase() -> Array:
	var z := zona()
	if z.is_empty():
		return []
	match estado:
		"aviso": return ["EL CUARTEL SE ABRE EN %d" % ceili(t), Color(1.0, 0.8, 0.3)]
		"libre": return ["TOMÁ EL CUARTEL", Color(1.0, 0.8, 0.3)]
	return (["AGUANTÁ %d S · SI CAÉS, ESPERÁS" % ceili(t), m.COLOR[1]] if z.duenio == 1 else ["SACALOS DEL CUARTEL · %d S" % ceili(t), m.COLOR[2]])

func caido() -> String:
	return "TU EQUIPO TIENE EL CUARTEL: VOLVÉS AL TERMINAR (%d)" % ceili(t) if not puede_volver(m.yo) else ""

func medir() -> Dictionary:
	return {"cuarteles": hechos}
