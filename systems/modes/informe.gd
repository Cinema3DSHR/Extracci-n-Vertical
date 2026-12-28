extends RefCounted
## INFORME DE MUERTE (dueño 27/12/2026): quién te bajó, con qué, desde dónde, qué recibiste antes, qué placa falló y qué hubiera cambiado las cosas.
## `anotar` guarda los últimos golpes del jugador (señal `damaged`); `armar` lo resume. Lo dibuja systems/ui/informe_muerte.gd. Sin class_name (paquete de código).

const PROTE := preload("res://systems/actor/proteccion.gd")
const ZONA := {"head": "CABEZA", "neck": "CUELLO", "torso": "PECHO", "pelvis": "ABDOMEN", "arm": "BRAZO", "leg": "PIERNA", "hand": "MANO", "foot": "PIE"}
const DE_BALA := {"std": "bala común", "hp": "punta hueca", "tr": "trazante", "in": "incendiaria", "ap": "perforante", "fl": "dardos"}

static func anotar(l: Array, a, info: Dictionary, t: float) -> void:
	var dano := float(info.get("final_damage", 0.0))
	if dano <= 0.0:
		return
	if str(info.get("type", "")) == "fire" and not l.is_empty() and l[-1].tipo == "fire":      # quemarse son muchos golpecitos: uno solo
		l[-1].dano += dano
		l[-1].t = t
		return
	var q = info.get("shooter")
	var hay: bool = q is Node3D and is_instance_valid(q)
	var de: Vector3 = (q as Node3D).global_position - a.global_position if hay and q != a else -(info.get("dir", Vector3.ZERO) as Vector3)
	l.append({"t": t, "tipo": str(info.get("type", "")), "zona": str(info.get("zone", "torso")), "dano": dano, "freno": int(info.get("freno", -1)), "pieza": str(info.get("pieza", "")),
		"rota": str(info.get("rota", "")), "quien": q if hay and q != a else null, "propio": hay and q == a, "de": de, "mira": a.aim_world(), "d": de.length() if hay else 0.0,
		"bala": str((info.get("ammo_fx", {}) as Dictionary).get("type", "std")), "vida": maxf(a.health, 0.0)})
	if l.size() > 24:
		l.pop_front()

## De qué lado vino, mirando para donde mirabas.
static func lado(mira: Vector3, de: Vector3) -> String:
	var m := Vector2(mira.x, mira.z)
	var d := Vector2(de.x, de.z)
	if m.length() < 0.05 or d.length() < 0.3:
		return ""
	var g := rad_to_deg(m.angle_to(d))
	return "de frente" if absf(g) < 50.0 else ("por la espalda" if absf(g) > 130.0 else ("por la derecha" if g > 0.0 else "por la izquierda"))

static func armar(l: Array, a, info: Dictionary, por, t: float) -> Dictionary:
	var tipo := str(info.get("type", ""))
	var o := {"tipo": tipo, "zona": ZONA.get(str(info.get("zone", "")), ""), "golpes": [], "lado": "", "d": 0, "alto": "", "bala": "", "seg": 0.0, "le_quedaba": -1, "piezas": [], "consejo": ""}
	var ult: Dictionary = l[-1] if not l.is_empty() else {}
	if tipo != "bleed" and not ult.is_empty() or por != null and not ult.is_empty():
		o.lado = lado(ult.mira, ult.de)
		o.d = roundi(ult.d)
		o.alto = "desde arriba" if ult.de.y > 2.2 else ("desde abajo" if ult.de.y < -2.2 else "")
		if ult.tipo in ["bullet", "fragment"]:
			o.bala = DE_BALA.get(ult.bala, "")
	if por != null and is_instance_valid(por.a):
		o.le_quedaba = maxi(ceili(por.a.health / por.a.max_health * 100.0), 0) if por.vivo else 0
	var ver := l.filter(func(q): return t - q.t < 30.0)                       # la última pelea, no toda la partida
	if ver.size() > 1:
		o.seg = snappedf(ver[-1].t - ver[0].t, 0.1)
	for q in ver.slice(-6):
		o.golpes.append({"zona": ZONA.get(q.zona, q.zona.to_upper()), "dano": roundi(q.dano), "paso": _paso(q), "bueno": q.freno == 2, "mortal": q == ult and tipo != "bleed"})
	for k in [["helmet", "CASCO"], ["cara", "CARA"], ["vest", "CHALECO"], ["cuello", "CUELLO"], ["ingle", "INGLE"]]:
		var p = a.armor.get(k[0])
		if k[0] in ["cara", "ingle"] and not p is Dictionary:       # sólo si la llevabas: la lista es corta
			continue
		if not p is Dictionary:
			o.piezas.append([k[1], "no llevabas", 0])
		elif p.has("df") or k[0] == "vest" and p.has("dt"):
			var m := maxf(float(Gear.def(str(p.id)).get("dur", 1.0)), 1.0)
			for z in [["df", "PLACA DE ADELANTE"], ["dt", "PLACA DE ATRÁS"]]:
				var x := float(p.get(z[0], 0.0)) / m
				o.piezas.append([z[1], "rota" if x <= 0.0 else "le quedaba %d %%" % ceili(x * 100.0), 0 if x <= 0.0 else (1 if x < 0.4 else 2)])
		else:
			var x := float(p.get("dur", 0.0)) / maxf(float(Gear.def(str(p.id)).get("dur", 1.0)), 1.0)
			o.piezas.append([k[1], "roto" if x <= 0.0 else "le quedaba %d %%" % ceili(x * 100.0), 0 if x <= 0.0 else (1 if x < 0.4 else 2)])
	o.consejo = _consejo(o, ult, ver, a, tipo)
	return o

static func _paso(q: Dictionary) -> String:
	match q.tipo:
		"fire": return "fuego"
		"blast": return "explosión"
		"fall": return "caída"
		"knife": return "cuchillo"
		"punch", "kick": return "golpe"
	var n: String = str(PROTE.NOMBRE.get(q.pieza, "")).to_lower() if q.pieza != "lateral" else "placa del costado"
	match int(q.freno):
		2: return "la frenó: %s%s" % [n, " (se rompió)" if q.rota != "" else ""]
		1: return "pasó con menos fuerza: %s" % n
		0: return "atravesó: %s" % n
	return "sin protección"

## Una sola cosa, la que más hubiera cambiado el final.
static func _consejo(o: Dictionary, u: Dictionary, ver: Array, a, tipo: String) -> String:
	if tipo == "bleed":
		if a.injuries.cuello():
			return "La herida del cuello no perdona: la venda la frena un rato, sólo un kit quirúrgico la cierra."
		return "Te desangraste. Una venda o un torniquete dejan la vida quieta donde está; después, inyección o botiquín para subirla."
	if u.is_empty():
		return ""
	if u.propio:
		return "Fue tu propia granada: después de tirarla, contá hasta cuatro con una pared en el medio."
	if u.tipo == "blast":
		return "Una granada explota a los 3,5 s: si la oís caer, salí del ambiente, no te agaches."
	if u.tipo == "fire":
		return "El fuego no se apaga adentro: cruzalo o andá para atrás, pero no te quedes."
	if u.zona == "head" and u.freno < 0:
		if a.armor.get("helmet") is Dictionary and not a.armor.get("cara") is Dictionary:
			return "Te dieron en la cara, abajo del casco. Una careta (va en los cascos con riel) o el Fortaleza la cubren."
		return "Sin casco que cubra, un tiro a la cabeza alcanza. Hasta uno básico te salva del primero."
	if u.freno == 0 and u.bala == "ap":
		return "Tiraba perforantes: contra eso, un chaleco de nivel IV o más… o no dejar que tire primero."
	if ver.any(func(q): return q.rota in ["df", "dt"]):
		return "Se te rompió una placa en plena pelea. Una placa de repuesto la cambia en 4 s: retirate y ponétela antes de volver."
	if o.lado == "por la espalda":
		return "No lo viste venir. Cerrá las puertas que dejás atrás: abrirlas hace ruido. Con auriculares, además, sabés de dónde."
	if not a.armor.get("vest") is Dictionary or int(Gear.def(str(a.armor.vest.id)).get("lvl", 1)) < 2:
		return "Tu chaleco no lleva placas: casi todo lo que te pegó en el pecho, pasó."
	if o.d >= 25:
		return "Te tiró desde %d m. En los lugares largos, cruzá pegado a algo o con humo." % o.d
	if ver.size() >= 3 and o.seg > 6.0:
		return "La pelea duró %d s. Si vas perdiendo, cortá: humo, puerta y venda valen más que otro cargador." % roundi(o.seg)
	return "Te ganó de mano. Asomate de a poco y con el arma arriba: el que espera quieto tira primero."
