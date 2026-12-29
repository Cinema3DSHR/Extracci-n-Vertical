extends RefCounted
## MEDIR EL RIESGO: cuánta chance cree un rival que tiene de ganarle a otro, con lo que una persona sabría de un vistazo: qué arma tiene cada uno y a qué
## distancia están, si el otro viene con casco y placas, cuánta vida me queda, si tengo balas, cuántos somos y cuántos son, y si todavía no me vio.
## Con eso decide si aprieta, aguanta o se va (bot_humano.gd). Es una cuenta barata y a propósito imprecisa: cada uno le suma su propio error.
## Sin class_name (paquete de código).

const SIRVE := {"rifle": [1.0, 1.05, 0.92], "smg": [1.15, 0.80, 0.45], "shotgun": [1.55, 0.50, 0.12], "sniper": [0.55, 1.05, 1.55], "dmr": [0.80, 1.15, 1.25], "pistol": [0.65, 0.45, 0.25]}

static func arma_de(o) -> String:
	if o.es_jugador:
		var w = o.a.weapon()
		return str(w.id) if w != null else ""
	return o.arma

## Cuánto pega esa arma a `d` metros.
static func pega(id: String, d: float) -> float:
	var s: Dictionary = Firearm.all_stats().get(id, {})
	if s.is_empty():
		return 3.0
	var k: Array = SIRVE.get(str(s.get("class", "rifle")), SIRVE.rifle)
	var x: float = lerpf(k[0], k[1], clampf((d - 4.0) / 8.0, 0.0, 1.0)) if d < 12.0 else lerpf(k[1], k[2], clampf((d - 12.0) / 14.0, 0.0, 1.0))
	return sqrt(float(s.damage) * minf(float(s.get("pellets", 1)), 8.0) * minf(float(s.rpm), 800.0) / 60.0) * x

## Cuánto hay que pegarle para bajarlo: la vida y lo que lleva puesto. Del otro no se sabe la vida, salvo que ya se hayan tirado un rato.
static func aguante(o, lo_se := 1.0) -> float:
	var v := lerpf(1.0, clampf(o.a.health / maxf(o.a.max_health, 1.0), 0.05, 1.0), lo_se)
	for k in [["vest", 0.20], ["helmet", 0.10], ["cara", 0.04], ["cuello", 0.03], ["ingle", 0.03]]:
		var p = o.a.armor.get(k[0])
		if p is Dictionary and float(p.get("dur", 0.0)) > 4.0:
			v += v * float(k[1]) * float(Gear.def(str(p.id)).get("lvl", 1))
	return v

static func mira_a(o, b) -> bool:
	return o.a.aim_world().dot((b.pos() - o.pos()).normalized()) > 0.55

## De 0 a 1: ganarle a `o` de acá. `b` es quien lo piensa. Si no lo tiene a la vista, la cuenta sale de lo que recuerda de él (memoria.gd): dónde estaba, qué llevaba y si
## lo miraba. De alguien que nunca vio supone que es parecido a uno, a unos ocho metros.
static func chance(b, o) -> float:
	var lo_ve: bool = b.ve and (b.blanco == null or b.blanco == o)
	var i: int = -1 if lo_ve else b.mem.de(o.a.get_instance_id())
	var nota: bool = i >= 0 and b.mem.arma[i] != ""
	var d: float = b.pos().distance_to(o.pos() if lo_ve else b.mem.lugar[i]) if lo_ve or i >= 0 else 8.0
	var w = b.a.weapon()
	var yo := pega(arma_de(b), d) * aguante(b) * (1.0 + 0.10 * float(b.piezas.size()) * 0.5)
	if w != null and (w.mag == 0 or w.reloading):
		yo *= 0.45
	if b.bala == "ap":
		yo *= 1.15
	var el: float = pega(arma_de(o), d) * aguante(o, 0.7 if b.visto_t > 1.4 else 0.0) if lo_ve \
		else (pega(b.mem.arma[i], d) * b.mem.aguante[i] if nota else pega(arma_de(b), d) * 1.2)
	var mira: bool = mira_a(o, b) if lo_ve else not nota or b.mem.me_miraba[i] == 1
	if not mira:                                               # no me vio: el primer tiro es mío. Si ya no lo veo, eso vale cada vez menos
		yo *= 1.55 if lo_ve else 1.0 + 0.55 * b.mem.sigue(i, b.m.transcurrido)
	elif not b.ve:
		el *= 1.35                                              # me tira y no sé bien de dónde
	var nos := 1.0
	var ellos := 1.0
	if b.esc != null:
		nos += 0.85 * b.esc.cerca(b, 14.0).size()
		ellos += 0.85 * maxi(b.esc.ve_a(o) - 1, 0)
	yo *= nos
	el *= ellos
	return pow(yo, 1.4) / (pow(yo, 1.4) + pow(el, 1.4))

## Cuánto tiene para perder: 0 vacío … 1 ya juntó lo que quería (y más de eso, si se pasó).
static func carga(b) -> float:
	return clampf(float(b.valor()) / maxf(float(b.meta), 400.0), 0.0, 1.4)

## Con menos chance que esto, no pelea. El que caza se la juega; el que junta, no; y con la mochila llena, todos la piensan más.
static func corte(b) -> float:
	var x: float = 0.46 - 0.26 * b.q.caza + 0.16 * b.q.huye + 0.12 * carga(b)
	if b.esc != null:
		x += float({"saco": -0.12, "emboscada": 0.03, "saqueo": 0.10}.get(b.esc.estilo, 0.0))
	return clampf(x - 0.03 * (b.grado - 2), 0.08, 0.72)

## Lo que vale un arma con lo que tiene puesto: para saber si la que encontró le conviene.
static func vale_arma(id: String, pz: Dictionary) -> float:
	var s: Dictionary = Firearm.all_stats().get(id, {})
	return float(s.get("price", 0)) * (0.35 if str(s.get("hold", "rifle")) == "pistol" else 1.0) + 0.7 * float(load("res://systems/actor/piezas.gd").valor(pz))
