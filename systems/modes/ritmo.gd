extends RefCounted
## EL RITMO DE LA INCURSIÓN en un edificio enorme (26/12/2026). Sin esto, dieciséis rivales en treinta niveles casi no se cruzan: dos bajas en veintidós minutos.
## Nadie aparece de la nada ni sabe dónde estás: cada tanto un grupo decide que oyó algo y va a mirar el piso donde anda otro, con error, por las escaleras de siempre.
##  · Barrio caliente: en cada partida la mayor parte de los de la torre está en una misma franja de siete pisos (donde también cae más plata). El resto, en la base.
##  · Contra vos hay un freno: después de cada pelea, un rato de calma; después de mucho silencio, alguien que se acerca. Y nunca más de un grupo a la vez.
const CADA := [16.0, 30.0]                   ## s entre una decisión y otra (una sola por vez en todo el edificio)
const ALCANCE := 62.0                        ## metros de camino que alguien está dispuesto a hacer por un ruido (un piso vale 6)
const CALMA := [80.0, 150.0]                 ## s sin que nadie se acerque a propósito después de tu última pelea
const ESTILO := {"saco": 1.5, "tactico": 1.0, "solo": 0.9, "emboscada": 0.45, "saqueo": 0.35}
var m                                        ## incursion.gd
var barrio := 6                              ## primer piso de la franja caliente (−1: el mapa no tiene)
var idas := 0
var idas_a_vos := 0
var _t := 25.0
var _calma := 60.0
var _va := {}                                # grupo → [hasta cuándo anda en eso, si va por vos]

func _init(incursion) -> void:
	m = incursion

func tic(dt: float) -> void:
	_calma -= dt
	_t -= dt
	if _t > 0.0:
		return
	_t = m._rng.randf_range(CADA[0], CADA[1])
	var grupos := {}
	for b in m.gente:
		if not b.vivo or b.afuera:
			continue
		if b != m.yo and b.ve and (b.blanco == m.yo):
			_calma = m._rng.randf_range(CALMA[0], CALMA[1])
		if not grupos.has(b.eq):
			grupos[b.eq] = []
		grupos[b.eq].append(b)
	var por_vos := false
	for e in _va.keys():
		if m.transcurrido > _va[e][0] or not grupos.has(e):
			_va.erase(e)
		elif _va[e][1]:
			por_vos = true
	var mejor = null
	var mv := 0.0
	for e in grupos:
		var j = grupos[e][0]
		if j == m.yo or e == m.yo.eq or _va.has(e) or not libre(j):
			continue
		var v: float = float(ESTILO.get(j.esc.estilo, 1.0)) * (0.35 + j.q.caza) * m._rng.randf()
		if v > mv:
			mv = v
			mejor = j
	if mejor == null or mv < 0.12:
		return
	var otro = null
	var md := ALCANCE
	for e in grupos:
		if e == mejor.eq:
			continue
		var o = grupos[e][0]
		var vos: bool = o == m.yo or e == m.yo.eq
		if vos and (por_vos or _calma > 0.0 or not m.yo.vivo):
			continue
		var d := Vector2(o.pos().x - mejor.pos().x, o.pos().z - mejor.pos().z).length() * 0.5 + absf(o.pos().y - mejor.pos().y) / 3.6 * 6.0
		if vos:
			d *= clampf(1.0 + _calma / 120.0, 0.35, 1.0)          # cuanto más hace que no pasa nada, más «se oye» lo tuyo
		if d < md:
			md = d
			otro = o
	if otro == null:
		return
	var a_vos: bool = otro == m.yo or otro.eq == m.yo.eq
	idas += 1
	idas_a_vos += 1 if a_vos else 0
	_va[mejor.eq] = [m.transcurrido + 70.0 + md, a_vos]
	m.anota("va a ver quién anda")
	mejor.soplo(otro.pos() + Vector3(m._rng.randf_range(-5, 5), 0, m._rng.randf_range(-5, 5)), 2)

## ¿Está para ir a mirar? Sano, sin pelea, sin apuro por irse ni las manos en otra cosa importante.
func libre(b) -> bool:
	return not b.ve and b._huye_t <= 0.0 and b.vida() > 0.6 and b._viaje.is_empty() and not str(b.plan.get("t", "")) in ["bordo", "sale", "salida", "auto", "caza", "ver"] and b.valor() < b.meta

func piso(rng: RandomNumberGenerator) -> int:
	return rng.randi_range(0, 5) if rng.randf() < 0.55 else barrio + rng.randi_range(0, 6)
