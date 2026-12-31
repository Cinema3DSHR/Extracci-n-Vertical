extends "res://systems/modes/reglas/regla.gd"
## TOMA (mapas de OPERACIONES): ataque y defensa por sectores, en orden. El que ataca toma A, B y C y al final la cabina; el que defiende los frena.
##  · Se pelea un sector por vez. El tomado es del que ataca para siempre, y desde ahí vuelven a entrar los suyos.
##  · ATACANTES: vuelven a entrar mientras les queden REFUERZOS (son del equipo; cada sector tomado da más y suma tiempo).
##  · DEFENSORES: vuelven en la cabina hasta que cae C. Después, los que quedan son los últimos.
##  · Gana el ataque si toma la cabina o, caído C, si no queda ningún defensor. Gana la defensa si el ataque se queda sin refuerzos y sin nadie, o si se
##    termina el reloj sin nadie del ataque pisando el sector (con alguien adentro se juega hasta que lo saquen o lo tome).

const POR_CABEZA := 7.0                  ## refuerzos por jugador al empezar…
const POR_SECTOR := 3.0                  ## …y los que se suman, por jugador, con cada sector
const MINUTOS_SECTOR := 1.5
const TOMAR := 0.8                      ## qué tan rápido se toma un sector (1 = como en los demás modos)
const ATRAS := 2.5                       ## m: hasta dónde, detrás del sector que se pelea, vuelve el que ataca
const ABRE := 14.0                       ## s que un sector tarda en poder tomarse desde que cae el anterior: tiempo para plantarse
var abre := ABRE
var i := 0                               ## el sector que se pelea
var ata := 1                             ## qué equipo ataca (1 = el del jugador)
var dfn := 2
var refuerzos := 0
var tomados := 0
var extra := false                       ## se terminó el reloj con el ataque adentro
var _x_base := 0.0

func preparar() -> void:
	ata = 2 if str(m.cfg.get("bando", "ataque")) == "defensa" else 1
	dfn = 3 - ata
	m._lados = {ata: "A", dfn: "B"}
	refuerzos = roundi(m.por_equipo * POR_CABEZA * float(m.cfg.get("refuerzos", 1.0)))
	for z in m.zonas:
		z.duenio = dfn
		z.prog = _de(dfn)
	_x_base = m.base_fija("A").x
	_marcador()

func _de(eq: int) -> float:
	return 1.0 if eq == 1 else -1.0

func _marcador() -> void:
	m.puntos[ata] = float(refuerzos)
	m.puntos[dfn] = float(m.zonas.size() - tomados)

func zona() -> Dictionary:
	return m.zonas[mini(i, m.zonas.size() - 1)]

func ultima() -> bool:
	return i >= m.zonas.size() - 1

func zonas_vivas() -> Array:
	return [zona()]

func disputado(_eq: int) -> Array:
	return [zona().c]

func vivos(eq: int) -> int:
	return m.gente.filter(func(b): return b.eq == eq and b.vivo).size()

func tic(dt: float) -> void:
	var z := zona()
	if abre > 0.0:
		abre -= dt
	else:
		m._tomar(z, dt * TOMAR)
	if z.duenio == ata:
		_tomado(z)
	elif refuerzos <= 0 and vivos(ata) == 0:
		m._final(dfn)
	elif ultima() and vivos(dfn) == 0:
		m._final(ata)

func _tomado(z: Dictionary) -> void:
	tomados += 1
	z.pelea = false
	if ultima():
		_marcador()
		m._final(ata)
		return
	i += 1
	extra = false
	abre = ABRE
	refuerzos += roundi(m.por_equipo * POR_SECTOR * float(m.cfg.get("refuerzos", 1.0)))
	m.tiempo += MINUTOS_SECTOR * 60.0
	_marcador()
	if ultima():
		m.aviso.emit("ÚLTIMO SECTOR: %s" % str(zona().n).to_upper(), Color(1.0, 0.8, 0.3))
	for b in m.gente:                                          # cada uno se entera a su tiempo: el que ataca sigue de largo, el que defiende se repliega
		b.orden_t = m._rng.randf_range(0.0, 1.6 if b.eq == dfn else 3.0)
		m.ap._cola.erase(b)                                    # lo que tenía pensado para volver quedó viejo

func por_tiempo() -> bool:
	var z := zona()
	if m.gente.any(func(b): return b.eq == ata and m.en_zona(b, z)):
		if not extra:
			extra = true
			m.aviso.emit("PRÓRROGA: SE JUEGA HASTA SACARLOS", Color(1.0, 0.8, 0.3))
		return true
	m._final(dfn)
	return true

func puede_volver(b) -> bool:
	return refuerzos > 0 if b.eq == ata else not ultima()

## En un mapa largo (el tren) el que defiende arranca ya adelantado, a cuatro vagones del ataque: desde la punta tardaban medio minuto en encontrarse.
func lugar(b) -> Vector3:
	if m.zonas.size() > 5 and b.eq == dfn and m.al_empezar():
		var c: Vector3 = m.zonas[mini(4, m.zonas.size() - 2)].c
		var q := Vector3.INF
		for k in 14:                                             # detrás de algo: sin nadie del ataque a la vista
			q = m._hueco(b, c, 8.0)
			if m.puntos_base(ata).all(func(o): return not m.espacio().intersect_ray(PhysicsRayQueryParameters3D.create(o + Vector3(0, 1.5, 0), q + Vector3(0, 1.3, 0), 1 | 16)).is_empty()):
				break
		return q
	return Vector3.INF

## Dónde puede volver cada uno: el que ataca, en la rampa o en lo ya tomado; el que defiende, en la cabina (y, mientras se pelea lejos, también en el paso de adelante).
func vale_lugar(eq: int, p: Vector3) -> bool:
	if eq == ata:
		if i == 0:
			return p.x < _x_base + 9.0
		var q: Dictionary = m.zonas[i - 1]
		return p.x < float(q.rect[2]) - ATRAS and p.x > float(q.rect[0]) - 11.0
	return p.x > float(m.zonas[-1].rect[0] if i + 2 >= m.zonas.size() else m.zonas[-2].rect[2]) - 1.0

func volvio(b) -> void:
	if m.transcurrido > 1.0 and b.eq == ata:
		refuerzos = maxi(refuerzos - 1, 0)
		_marcador()
		if refuerzos == 0:
			m.aviso.emit("SIN REFUERZOS: EL QUE CAE NO VUELVE" if ata == 1 else "SE QUEDARON SIN REFUERZOS", m.COLOR[2 if ata == 1 else 1])

func orden(b) -> Dictionary:
	var z := zona()
	if b.eq == ata and i > 0 and not z.pelea and m.gente.find(b) % 4 == 3 and m._rng.randf() < 0.5:      # uno de cada cuatro cubre desde la entrada del sector en vez de meterse
		return m._orden("zona", m._hueco(b, Vector3(float(z.rect[0]) - 2.0, z.y, z.c.z), 5.0), 1.0, {"zona": z, "cubre": true})
	return m.orden_zona(b, z)

func orden_vale(_b, o: Dictionary) -> bool:
	return not o.has("zona") or o.zona == zona()

func frase() -> Array:
	var z := zona()
	var n := str(z.n).to_upper()
	if extra:
		return ["PRÓRROGA: %s" % ("NO SALGAS DEL SECTOR" if ata == 1 else "SACALOS DE %s" % n), Color(1.0, 0.8, 0.3)]
	if abre > 0.0:
		return ["%s EN %d" % ["TOMÁ %s" % n if ata == 1 else "DEFENDÉ %s" % n, ceili(abre)], Color(1.0, 0.8, 0.3)]
	if ata == 1:
		return ["TOMÁ %s" % n if refuerzos > 0 else "TOMÁ %s · NO HAY MÁS REFUERZOS" % n, m.COLOR[1] if refuerzos > 0 else m.COLOR[2]]
	return ["DEFENDÉ %s" % n if not ultima() else "ÚLTIMA DEFENSA: SI CAÉS, NO VOLVÉS", m.COLOR[1] if not ultima() else m.COLOR[2]]

func caido() -> String:
	if puede_volver(m.yo):
		return ""
	return "NO HAY MÁS REFUERZOS" if ata == 1 else "CAYÓ EL ÚLTIMO ACCESO: YA NO SE VUELVE"

## Lo que dice cada número del marcador: [el del jugador, el del rival].
func rotulos() -> Array:
	return ["REFUERZOS", "SECTORES"] if ata == 1 else ["SECTORES", "REFUERZOS"]

func medir() -> Dictionary:
	return {"ataca": ata, "tomados": tomados, "refuerzos": refuerzos, "extra": extra}
