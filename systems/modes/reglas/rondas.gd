extends "res://systems/modes/reglas/regla.gd"
## ELIMINACIÓN POR RONDAS, DUELO 1 VS 1 y DUELO 2 VS 2: una vida por ronda, gana el equipo que queda en pie. Nadie puede esconderse a esperar: cuando se acaba el
## reloj se abre el PUNTO FINAL en el medio y el que lo tiene solo unos segundos gana la ronda. Se cambia de lado a mitad de camino.

const FINAL_S := 30.0                    ## s que dura el punto final
const TOMA_S := 5.0
const ESPERA := 3.5
const SIN_VOS := 25.0                    ## s: si caíste, a la ronda le queda como mucho esto (no te quedás mirando)
var toma := 0.0                          ## −1 … 1
var _pelea := false
var _z := {}

func _ronda(n: int) -> void:
	var tramo := maxi(int(float(m.cfg.meta)) - 1, 1)
	m._lados = {1: "A", 2: "B"} if ((n - 1) / tramo) % 2 == 0 else {1: "B", 2: "A"}
	m.ronda = {"n": n, "ataca": 0, "t": float(m.cfg.min) * 60.0, "estado": "libre", "espera": 0.0}
	toma = 0.0
	_pelea = false

func empezar() -> void:
	_z = m.zona_centro()
	_ronda(1)
	m.aviso.emit("RONDA 1 · ELIMINÁ AL RIVAL", m.COLOR[1])

func tic(dt: float) -> void:
	var r: Dictionary = m.ronda
	if r.estado == "fin":
		r.espera -= dt
		if r.espera <= 0.0:
			for eq in [1, 2]:
				if m.puntos[eq] >= float(m.cfg.meta):
					m._final(eq)
					return
			var antes: Dictionary = m._lados
			_ronda(int(r.n) + 1)
			m.todos_a_su_lugar()
			var tx := "RONDA %d" % int(m.ronda.n)
			if m.puntos[1] == float(m.cfg.meta) - 1.0 and m.puntos[2] == m.puntos[1]:
				tx = "RONDA DECISIVA"
			elif antes != m._lados:
				tx += " · CAMBIO DE LADO"
			m.aviso.emit(tx, Color(1.0, 0.8, 0.3))
		return
	var v := [0, 0, 0]
	for b in m.gente:
		if b.vivo:
			v[b.eq] += 1
	if v[1] == 0 or v[2] == 0:
		_fin(0 if v[1] == v[2] else (1 if v[2] == 0 else 2), "RIVAL ELIMINADO" if v[2] == 0 else "TE ELIMINARON" if m.gente.size() == 2 else "EQUIPO ELIMINADO")
		return
	r.t -= dt
	if r.estado == "libre":
		if not m.yo.vivo:
			r.t = minf(r.t, SIN_VOS)
		if r.t <= 0.0:
			r.estado = "final"
			r.t = FINAL_S
			m.aviso.emit("PUNTO FINAL: %s" % str(_z.n).to_upper(), Color(1.0, 0.8, 0.3))
			for b in m.gente:
				b.orden_t = 0.0
		return
	# ---- punto final
	var n := [0, 0, 0]
	for b in m.gente:
		if m.en_zona(b, _z):
			n[b.eq] += 1
	_pelea = n[1] > 0 and n[2] > 0
	if not _pelea and n[1] + n[2] > 0:
		toma = clampf(toma + dt / TOMA_S * (1.0 if n[1] > 0 else -1.0), -1.0, 1.0)
	_z.pelea = _pelea
	_z.prog = toma
	if absf(toma) >= 1.0:
		_fin(1 if toma > 0.0 else 2, "PUNTO TOMADO")
	elif r.t <= 0.0 and not _pelea:
		_fin(0 if v[1] == v[2] else (1 if v[1] > v[2] else 2), "TIEMPO")

func _fin(eq: int, motivo: String) -> void:
	m.ronda.estado = "fin"
	m.ronda.espera = ESPERA
	m.ronda.gana = eq
	m.ronda.motivo = motivo
	_z.prog = 0.0
	_z.pelea = false
	if eq == 0:
		m.aviso.emit("RONDA EMPATADA", Color(0.86, 0.88, 0.9))
		return
	m.puntos[eq] += 1.0
	m.aviso.emit("%s · %s" % ["RONDA GANADA" if eq == 1 else "RONDA PERDIDA", motivo], m.COLOR[eq])

func reloj() -> float:
	return maxf(float(m.ronda.get("t", 0.0)), 0.0)

func puede_volver(_b) -> bool:
	return false

func zonas_vivas() -> Array:
	return [_z] if m.ronda.get("estado", "") == "final" else []

func disputado(_eq: int) -> Array:
	return []

func orden(b) -> Dictionary:
	if m.ronda.get("estado", "") == "final":
		return m.orden_zona(b, _z)
	return {}                                                   # patrulla hacia el rival, por caminos distintos

func orden_vale(_b, o: Dictionary) -> bool:
	return m.ronda.get("estado", "") != "final" or o.has("zona")

func frase() -> Array:
	if m.ronda.get("estado", "") == "final":
		return ["TOMÁ EL PUNTO FINAL", Color(1.0, 0.8, 0.3)]
	return []

func caido() -> String:
	return "ESPERÁ LA PRÓXIMA RONDA"
