extends RefCounted
## ESPECIALIDADES (dueño 27/12/2026: «realistas: el radar, trampas, uno que escucha mejor, el rápido, el que tiene más espacio pero va más lento… y si uso cada una
## gano experiencia para esa nomás»). Se elige UNA. Cada una da algo siempre y algo con el botón, y sube sola (1 … 10) sólo por usarla: la experiencia del radar es
## del radar. Los rivales llevan las mismas ocho, con su propio nivel, y las usan (`bot`). Lo que cambian queda en habilidades.gd › Efecto.
##   Profile.selected["esp_elegida"] = id · Profile.selected["esp_xp"] = {id: experiencia}. Reemplaza a systems/actor/specialty.gd, que quedó en la APK sin uso.
## Sin class_name (paquete de código).

const HAB := preload("res://systems/actor/habilidades.gd")
const ESPACIO := preload("res://systems/audio/espacio.gd")
const TRAMPA := "res://systems/weapons/trampa.gd"

const TOPE := 10
const UMBRAL := [0, 150, 400, 800, 1400, 2200, 3300, 4800, 6800, 9500]      ## experiencia para tener cada nivel
const ORDEN := ["radar", "trampero", "escucha", "veloz", "carga", "medico", "tirador", "fantasma"]
## n nombre · ic icono · ley leyenda del botón · siempre / boton: textos con los números del nivel · sube: cómo gana experiencia · dura y cd: s en nivel 1 y en nivel 10
const DEFS := {
	"radar": {"n": "RADAR", "ic": "radar", "ley": "RADAR", "col": Color(0.42, 0.86, 0.95), "dura": [5.0, 8.0], "cd": [45.0, 30.0],
		"sube": "Cada rival que el radar te muestra."},
	"trampero": {"n": "TRAMPERO", "ic": "mina", "ley": "TRAMPA", "col": Color(0.95, 0.60, 0.32), "dura": [0.0, 0.0], "cd": [40.0, 20.0],
		"sube": "Poner trampas y, mucho más, que caiga alguien."},
	"escucha": {"n": "ESCUCHA", "ic": "oido", "ley": "ESCUCHAR", "col": Color(0.72, 0.80, 1.0), "dura": [6.0, 11.0], "cd": [40.0, 24.0],
		"sube": "Cada ruido ajeno que oís concentrado."},
	"veloz": {"n": "VELOZ", "ic": "rayo", "ley": "", "col": Color(1.0, 0.86, 0.35), "dura": [4.0, 7.0], "cd": [38.0, 24.0],
		"sube": "Los metros que corrés a fondo."},
	"carga": {"n": "CARGA", "ic": "mochila", "ley": "A PULSO", "col": Color(0.78, 0.72, 0.58), "dura": [8.0, 14.0], "cd": [50.0, 32.0],
		"sube": "Moverte a pulso y salir con botín."},
	"medico": {"n": "MÉDICO", "ic": "curar", "ley": "AUXILIO", "col": Color(0.46, 0.90, 0.58), "dura": [0.0, 0.0], "cd": [90.0, 50.0],
		"sube": "Cada curación, con el botón o con lo que llevás."},
	"tirador": {"n": "TIRADOR", "ic": "franco", "ley": "PULSO", "col": Color(1.0, 0.50, 0.42), "dura": [4.0, 8.0], "cd": [28.0, 16.0],
		"sube": "Acertar mientras aguantás la respiración."},
	"fantasma": {"n": "FANTASMA", "ic": "persona", "ley": "SILENCIO", "col": Color(0.70, 0.62, 0.92), "dura": [8.0, 14.0], "cd": [45.0, 28.0],
		"sube": "Estar cerca de un rival sin que te vea, y bajarlo así."}}

## Lo que vale en nivel n entre a (1) y b (10).
static func v(n: int, a: float, b: float) -> float:
	return lerpf(a, b, clampf((n - 1) / 9.0, 0.0, 1.0))

static func _pc(x: float) -> int:
	return roundi(x * 100.0)

static func siempre(id: String, n: int) -> String:
	match id:
		"radar": return "Las trampas ajenas a menos de %d m te aparecen marcadas." % roundi(v(n, 8, 14))
		"trampero": return "Hasta %d %s a la vez. Ves las ajenas a menos de %d m." % [trampas(n), "trampa" if trampas(n) == 1 else "trampas", roundi(v(n, 8, 14))]
		"escucha": return "Oís %d %% más lejos y sabés de dónde, aun sin auriculares%s." % [_pc(v(n, 0.10, 0.35)), "; desde el nivel 4, a cuántos metros" if n < 4 else " y a cuántos metros"]
		"veloz": return "Corriendo a fondo aguantás %d %% más, recuperás el aire %d %% antes y vas %d %% más rápido." % [_pc(v(n, 0.35, 0.90)), _pc(v(n, 0.20, 0.50)), _pc(v(n, 0.02, 0.05))]
		"carga": return "%s más en el equipo y %d %% más de balas en las rápidas, pero vas %d %% más lento." % ["1 casilla" if casillas(n) == 1 else "%d casillas" % casillas(n), _pc(v(n, 0.20, 0.50)), _pc(v(n, 0.08, 0.04))]
		"medico": return "Te curás en %d %% menos de tiempo." % _pc(v(n, 0.15, 0.40))
		"tirador": return "Los tiros salen %d %% más juntos." % _pc(v(n, 0.05, 0.12))
		"fantasma": return "Tus pasos suenan %d %% menos." % _pc(v(n, 0.10, 0.25))
	return ""

static func boton(id: String, n: int) -> String:
	var d: Dictionary = DEFS[id]
	var s := roundi(v(n, d.dura[0], d.dura[1]))
	match id:
		"radar": return "%d s: en el mapa aparece en rojo la zona donde hay gente, a menos de %d m y en tu piso, quieta o caminando. La zona, no el punto justo." % [s, roundi(alcance(n))]
		"trampero": return "Dejás una trampa con cable. En una puerta se acomoda sola en el paso. Explota con el rival que pasa; agachado se la puede esquivar."
		"escucha": return "%d s concentrado: quieto o despacio oís la mitad más lejos, también de otros pisos." % s
		"veloz": return "Sin botón: se corre a fondo estirando el joystick más allá del borde. Hacés más ruido."
		"carga": return "%d s a pulso: lo que llevás no te frena." % s
		"medico": return "Te cerrás la peor hemorragia en el acto%s. En las rápidas, además recuperás %d de vida." % ["" if n < 8 else ", hasta la del cuello", roundi(v(n, 15, 35))]
		"tirador": return "%d s aguantando la respiración: %d %% más preciso y el arma patea menos." % [s, _pc(v(n, 0.25, 0.40))]
		"fantasma": return "%d s casi sin ruido y menos visible, mientras no corras." % s
	return ""

static func alcance(n: int) -> float:
	return v(n, 12.0, 18.0)
static func trampas(n: int) -> int:
	return 1 + int(n >= 4) + int(n >= 8)
static func casillas(n: int) -> int:
	return 1 + int(n >= 3) + int(n >= 6) + int(n >= 10)

# ------------------------------------------------------------------------------------------------ la del jugador

static func elegida() -> String:
	var e := str(Profile.selected.get("esp_elegida", "radar"))
	return e if DEFS.has(e) else "radar"

static func xp(id: String) -> int:
	var d = Profile.selected.get("esp_xp")
	return int(d.get(id, 0)) if d is Dictionary else 0

static func nivel_de(x: int) -> int:
	var n := 1
	while n < TOPE and x >= int(UMBRAL[n]):
		n += 1
	return n
static func nivel(id: String) -> int:
	return nivel_de(xp(id))

## Cambiarla (en el menú): si la CARGA daba casillas de más, lo que ya no entra vuelve al alijo.
static func elegir(id: String) -> void:
	if not DEFS.has(id) or id == elegida():
		return
	Profile.selected["esp_elegida"] = id
	(load("res://systems/inventory/rejilla.gd") as Script)._reacomodar("bolsa")
	Profile.save()
	Profile.changed.emit()

## Casillas de más en la bolsa (systems/inventory/rejilla.gd › casillas). Con equipo prestado, también: la espalda es tuya.
static func de_mas() -> int:
	return casillas(nivel("carga")) if elegida() == "carga" else 0
## Balas de más en las partidas rápidas (systems/modes/dotacion.gd).
static func reserva() -> float:
	return 1.0 + (v(nivel("carga"), 0.20, 0.50) if elegida() == "carga" else 0.0)

static func efecto(hab: Dictionary, id: String, n: int) -> HAB.Efecto:
	var e := HAB.Efecto.new(hab, id, n)
	match id:
		"escucha":
			e.alcance_oido *= 1.0 + v(n, 0.10, 0.35)
			e.db += v(n, 1.0, 3.0)
		"veloz":
			e.corre *= 1.0 + v(n, 0.02, 0.05)
			e.aire *= 1.0 + v(n, 0.35, 0.90)
			e.repone *= 1.0 + v(n, 0.20, 0.50)
		"carga": e.anda *= 1.0 - v(n, 0.08, 0.04)
		"medico": e.cura *= 1.0 - v(n, 0.15, 0.40)
		"tirador": e.spread *= 1.0 - v(n, 0.05, 0.12)
		"fantasma": e.ruido_k *= 1.0 - v(n, 0.10, 0.25)
	return e
static func del_jugador() -> HAB.Efecto:
	return efecto(HAB.mias(), elegida(), nivel(elegida()))

## Qué tan fino sabe de dónde viene un ruido: 0 más o menos · 1 el lugar · 2 además a cuántos metros. `aur` = lo que dan los auriculares.
static func fino(a, aur: int) -> int:
	if a.mej.esp != "escucha":
		return aur
	return maxi(aur, 2 if a.mej.n >= 4 or a.mej.prendida() else 1)

# ------------------------------------------------------------------------------------------------ experiencia

static var _sucio := false
## `clave` = por qué cosa (la misma no paga dos veces en la partida); `tope` = cuánto puede dar en total esa clave cuando se repite.
static func gana(a, cuanto: float, clave := "", tope := 0.0) -> void:
	if not a.is_player or cuanto <= 0.0:
		return
	var m: HAB.Efecto = a.mej
	if clave != "":
		var ya := float(m.contado.get(clave, 0.0))
		if ya > 0.0 and ya >= tope:
			return
		if tope > 0.0:
			cuanto = minf(cuanto, tope - ya)
		m.contado[clave] = ya + cuanto
	m.contado["_r"] = float(m.contado.get("_r", 0.0)) + cuanto          # se junta de a puntos enteros
	var q := int(m.contado["_r"])
	if q <= 0:
		return
	m.contado["_r"] = float(m.contado["_r"]) - q
	if a.has_meta("sin_exp"):                                          # recorrido libre y mediciones
		return
	var antes := nivel(m.esp)
	var d: Dictionary = Profile.selected.get("esp_xp") if Profile.selected.get("esp_xp") is Dictionary else {}
	d[m.esp] = int(d.get(m.esp, 0)) + q
	Profile.selected["esp_xp"] = d
	m.gano += q
	_sucio = true
	if nivel(m.esp) > antes:
		_avisa(a, "%s SUBE A NIVEL %d" % [DEFS[m.esp].n, nivel(m.esp)])
		var n: HAB.Efecto = efecto(m.hab, m.esp, nivel(m.esp))
		for k in ["n", "corre", "aire", "repone", "anda", "cura", "spread", "ruido_k", "alcance_oido", "db"]:      # ya lo tiene en esta partida
			m.set(k, n.get(k))

static func guardar() -> void:
	if _sucio:
		_sucio = false
		Profile.save()

static func _avisa(a, t: String) -> void:
	if a.is_player and a.is_inside_tree():
		a.get_tree().call_group("hud", "toast", t)

# ------------------------------------------------------------------------------------------------ usarla

static func usar(a) -> String:
	var m: HAB.Efecto = a.mej
	if m.esp == "" or a.is_dead():
		return ""
	if a.is_player and m.esp == "veloz":              # el pique del jugador es el joystick
		return ""
	var d: Dictionary = DEFS[m.esp]
	if a.spec_cd > 0.0:
		return "%s: en %d s" % [str(d.n), int(ceil(a.spec_cd))]
	var n := m.n
	var t := str(d.n)
	match m.esp:
		"trampero":
			var r: String = load(TRAMPA).poner(a)
			if r != "":
				return r
			gana(a, 6.0, "pone", 24.0)
			t = "TRAMPA PUESTA"
		"medico":
			var r2 := _auxilio(a, n)
			if r2 == "":
				return "No tenés nada que curar"
			gana(a, 14.0)
			t = r2
		"escucha": m.a_oido = 1.5
		"veloz":
			m.a_corre = 1.0 + v(n, 0.20, 0.32)
			m.a_ruido = 1.3
		"carga": m.a_peso = 0.0
		"tirador":
			m.a_spread = 1.0 - v(n, 0.25, 0.40)
			m.a_retro = 1.0 - v(n, 0.08, 0.18)
		"fantasma": m.a_ruido = 0.3
	m.activa = v(n, d.dura[0], d.dura[1])
	m.dura = maxf(m.activa, 0.1)
	a.spec_cd = v(n, d.cd[0], d.cd[1])
	m.pulso = 0.0
	m.usos += 1
	if m.esp == "radar":
		m.pulso = PULSO
		_barre(a, m)
		t = "RADAR: %s" % ("NADIE CERCA" if m.ecos.is_empty() else "%d CERCA" % m.ecos.size())
	if a.is_player:
		Sfx.play_ui({"radar": "extract_beep", "tirador": "breath_fast", "medico": "bandage", "trampero": "nf_pieza"}.get(m.esp, "nf_boton"), -14.0)
	return t

## Con las manos: aprieta la peor herida. En las partidas rápidas, donde no se sangra, recupera algo de vida.
static func _auxilio(a, n: int) -> String:
	var h: Dictionary = a.injuries.peor(false, n < 8)          # el cuello, sólo el que ya sabe mucho
	var que := ""
	if not h.is_empty():
		a.injuries.cerrar(h)
		que = "HEMORRAGIA CERRADA"
	if not Injuries.real and a.health < a.max_health - 1.0:
		a.heal(v(n, 15.0, 35.0))
		que = "PRIMEROS AUXILIOS"
	return que

## Cada cuadro de física (c90_actor). Descuenta el tiempo y mueve lo que está prendido.
static func tic(a, dt: float) -> void:
	var m: HAB.Efecto = a.mej
	a.spec_cd = maxf(a.spec_cd - dt, 0.0)
	a.boost_t = maxf(a.boost_t - dt, 0.0)            # la adrenalina (curar.gd): dura lo que dice y se va
	if m.activa <= 0.0:
		return
	m.activa -= dt
	if m.activa <= 0.0 or a.is_dead():
		m.apaga()
		return
	match m.esp:
		"radar":
			for e in m.ecos:
				e.t -= dt
			m.ecos = m.ecos.filter(func(e): return e.t > 0.0)
			m.pulso -= dt
			if m.pulso <= 0.0:
				m.pulso = PULSO
				_barre(a, m)
		"carga":
			if Vector2(a.velocity.x, a.velocity.z).length() > 1.0:
				gana(a, dt * 1.1)
		"escucha": m.a_oido = 1.5 if Vector2(a.velocity.x, a.velocity.z).length() < 1.2 else 1.12
		"fantasma":
			var corre: bool = a.gait == "run"
			m.a_ruido = 1.0 if corre else 0.3
			m.a_perfil = 1.0 if corre else 0.7

## El detector (0.99.37): todos los que haya cerca en el mismo piso, quietos o no; la ZONA, corrida hasta 1,2 m. Los rivales, sólo al que se mueve.
## No mirar `visible`: lo apaga la cámara con los que no se ven (c90_game._update_vision), que son justo los que el radar tiene que mostrar.
const PULSO := 0.7
static func _barre(a, m: HAB.Efecto) -> void:
	var r2 := alcance(m.n)
	var hay := false
	for o in _ajenos(a):
		var d: Vector3 = o.global_position - a.global_position
		if Vector2(d.x, d.z).length() > r2 or absf(d.y) > 2.4:
			continue
		if not a.is_player and not se_mueve(o, 0.45):
			continue
		hay = true
		m.ecos = m.ecos.filter(func(e): return e.quien != o)
		var g := hash([o.get_instance_id(), m.usos])
		m.ecos.append({"pos": o.global_position + Vector3.RIGHT.rotated(Vector3.UP, g % 628 * 0.01) * (0.4 + g % 80 * 0.01), "t": 1.3, "quien": o})
		gana(a, 8.0, "eco%d_%d" % [o.get_instance_id(), m.usos])
	if a.is_player:
		Sfx.play_ui("extract_beep" if hay else "ui_click", -17.0 if hay else -26.0)

static func _ajenos(a) -> Array:
	return a.get_tree().get_nodes_in_group("actors").filter(func(o): return o != a and is_instance_valid(o) and not o.is_dead() and (o.team != a.team or a.team == 0))

## ¿Se está moviendo a más de `v2` m/s?
static func se_mueve(o, v2: float) -> bool:
	if o.process_mode != Node.PROCESS_MODE_DISABLED:
		return Vector2(o.velocity.x, o.velocity.z).length() > v2
	var antes: Array = o.get_meta("donde", [o.global_position, -9.0])
	var t := Time.get_ticks_msec() / 1000.0
	if t - float(antes[1]) > 0.4:
		o.set_meta("donde", [o.global_position, t])
		o.set_meta("anduvo", (o.global_position as Vector3).distance_to(antes[0]) > 0.12)
	return bool(o.get_meta("anduvo", false))

# ------------------------------------------------------------------------------------------------ lo que pasa en la partida

## El jugador oyó un ruido ajeno (partida.gd / incursion.gd).
static func oyo(a, donde: Vector3, quien) -> void:
	if a.mej.esp != "escucha":
		return
	a.set_meta("oido_de", [quien, Time.get_ticks_msec()])
	if a.mej.prendida():
		gana(a, 2.0, "oye%d" % a.mej.usos, 14.0)

## Le acertaste a alguien (`daño` ya aplicado).
static func pego(a, info: Dictionary) -> void:
	if a.mej.esp == "tirador" and a.mej.prendida() and str(info.get("type", "")) == "bullet":
		gana(a, (9.0 if str(info.get("zone", "")) == "head" else 5.0) + (4.0 if float(info.get("distance", 0.0)) > 25.0 else 0.0))

## Bajaste a uno. `sorpresa` = no te había visto.
static func bajo(a, info: Dictionary, victima, sorpresa: bool) -> void:
	match a.mej.esp:
		"trampero":
			if str(info.get("explosion", "")) == "trampa": gana(a, 45.0)
		"escucha":
			var q: Array = a.get_meta("oido_de", [null, -99999])
			if is_same(q[0], victima) and Time.get_ticks_msec() - int(q[1]) < 12000: gana(a, 16.0)
		"tirador":
			if a.mej.prendida(): gana(a, 14.0)
		"fantasma":
			if sorpresa: gana(a, 26.0)
		"radar":
			if a.mej.ecos.any(func(e): return is_same(e.quien, victima)): gana(a, 14.0)
		"veloz":
			if a.mej.pique: gana(a, 14.0)

## Corriendo a fondo con el joystick (c90_actor._cansa).
static func pico(a, dt: float) -> void:
	if a.mej.esp == "veloz":
		gana(a, Vector2(a.velocity.x, a.velocity.z).length() * dt * 0.45)

static func curo(a) -> void:
	if a.mej.esp == "medico":
		gana(a, 9.0)

# ------------------------------------------------------------------------------------------------ rivales

## Qué lleva cada clase de rival de la extracción (systems/ai/rivales.gd › PERSO); en las rápidas, cualquiera.
const DE_QUIEN := {"agresivo": ["veloz", "tirador", "trampero"], "tactico": ["radar", "medico", "tirador", "escucha"], "prudente": ["escucha", "medico", "radar"],
	"oculto": ["escucha", "trampero", "fantasma"], "saqueador": ["carga", "carga", "medico"], "fantasma": ["fantasma"], "emboscador": ["trampero", "trampero", "escucha"],
	"corredor": ["veloz", "carga"]}

static func de_bot(niv: int, perso: String, rng: RandomNumberGenerator, aprendio := 0.0) -> HAB.Efecto:
	var l: Array = DE_QUIEN.get(perso, ORDEN)
	var id: String = l[rng.randi() % l.size()]
	return efecto(HAB.de_bot(niv, rng), id, clampi(roundi(niv * rng.randf_range(0.6, 1.25) + aprendio), 1, TOPE))

## La usa cuando le conviene. Se llama cada vez que piensa (bot_tactico / bot_humano).
static func bot(b, dt: float) -> void:
	var a = b.a
	var m: HAB.Efecto = a.mej
	if m.esp == "" or not b.vivo:
		return
	var dormido: bool = a.process_mode == Node.PROCESS_MODE_DISABLED
	if dormido:
		tic(a, dt)
	if m.esp == "radar" and m.prendida():
		var ec: Array = m.ecos
		if not ec.is_empty() and not b.ve:
			b.dato(ec[0].pos)
		return
	if a.spec_cd > 0.0 or a.stunned > 0.0:
		return
	var quieto: bool = Vector2(a.velocity.x, a.velocity.z).length() < 0.3
	var ya := false
	match m.esp:
		"radar": ya = not b.ve and (b.alerta > 0.0 or randf() < 0.02)
		"trampero": ya = not b.ve and quieto and not dormido and b.llego() and randf() < 0.08
		"escucha": ya = not b.ve and quieto and b.alerta > 0.0
		"veloz": ya = not dormido and a.gait == "run" and (b.ve or b.alerta > 2.0 or a.health < a.max_health * 0.5)
		"carga": ya = a.gait == "run" and b.alerta > 2.0
		"medico": ya = a.injuries.bleeding > 0.0 or (not Injuries.real and a.health < a.max_health * 0.5 and not b.ve)
		"tirador": ya = b.ve and quieto and b.blanco != null and a.global_position.distance_to(b.blanco.pos()) > 12.0
		"fantasma": ya = not b.ve and b.alerta > 0.0 and a.gait != "run"
	if ya:
		usar(a)
