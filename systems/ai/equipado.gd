extends RefCounted
## CON QUÉ ENTRA CADA RIVAL Y CÓMO VA MEJORANDO (dueño 26/12/2026: «que usen equipos que se venden… uno más pro usa equipo acorde y combinado; uno que recién
## empieza, lo que encuentra… y que vaya mejorando su equipo a medida que lotea»).
##  · Cinco grados: el que recién empieza (una pistola, a veces ni mochila), el principiante, el normal, el veterano y el chetado.
##  · Todo sale de lo que hay en la tienda (data/weapons.json, gear.json y piezas.json, con su precio), y combina: arma según cómo juega, piezas para esa arma,
##    casco y chaleco del mismo nivel, mochila y cinturón acordes, balas que le sirven.
##  · Adentro, cualquiera se pone lo mejor que encuentra (bot_humano._guardar_de): por eso el novato que sobrevive termina armado.
## Sin class_name (paquete de código).
const PZ := preload("res://systems/actor/piezas.gd")
const TIENDA := preload("res://systems/inventory/tienda.gd")
const EQUIPO := preload("res://systems/actor/equipo.gd")
enum {NUEVO, PRINCIPIANTE, NORMAL, VETERANO, CHETADO}
const NOMBRE := ["recién empieza", "principiante", "normal", "veterano", "chetado"]
## arma: precio desde y hasta por clase · prot: casco y chaleco · uso: cuánto le queda a lo que lleva puesto · plata: lo que gastó en piezas
const G := [
	{"arma": {"pistol": [0, 600], "shotgun": [500, 500]}, "prot": 0, "pack": [0, 1], "belt": [0, 1], "uso": [0.35, 0.65], "plata": 0, "balas": {"std": 1.0}, "meds": [0, 1], "gran": [0, 0], "destreza": -3},
	{"arma": {"shotgun": [500, 1100], "smg": [1400, 1800], "sniper": [1400, 1400]}, "prot": 1, "pack": [1, 1], "belt": [1, 1], "uso": [0.45, 0.85], "plata": 250, "balas": {"std": 0.85, "hp": 0.15}, "meds": [1, 1], "gran": [0, 1], "destreza": -2},
	{"arma": {"rifle": [2150, 2600], "smg": [1550, 2150], "shotgun": [1000, 1100], "dmr": [1900, 2400], "sniper": [1400, 1850]}, "prot": 2, "pack": [2, 2], "belt": [2, 2], "uso": [0.6, 1.0], "plata": 900, "balas": {"std": 0.6, "hp": 0.25, "tr": 0.15}, "meds": [1, 3], "gran": [0, 1], "destreza": 0},
	{"arma": {"rifle": [2600, 3800], "smg": [2100, 2650], "shotgun": [1000, 1100], "dmr": [2400, 2400], "sniper": [1850, 2550]}, "prot": 3, "pack": [3, 3], "belt": [2, 3], "uso": [0.8, 1.0], "plata": 2600, "balas": {"std": 0.2, "hp": 0.25, "tr": 0.2, "ap": 0.25, "in": 0.1}, "meds": [2, 4], "gran": [1, 2], "destreza": 1},
	{"arma": {"rifle": [3600, 5200], "smg": [2500, 2650], "dmr": [6000, 6000], "sniper": [4900, 4900]}, "prot": 4, "pack": [3, 4], "belt": [3, 3], "uso": [1.0, 1.0], "plata": 99999, "balas": {"ap": 0.7, "in": 0.3}, "meds": [3, 5], "gran": [1, 2], "destreza": 3}]
## Qué clase de arma elige cada personalidad: el que va al choque, corta; el que espera, de lejos.
const ROL := {
	"agresivo": {"smg": 2.0, "shotgun": 2.0, "rifle": 1.6},
	"corredor": {"smg": 2.6, "shotgun": 1.2, "rifle": 1.0},
	"tactico": {"rifle": 3.0, "smg": 0.8, "dmr": 0.5},
	"prudente": {"rifle": 2.0, "smg": 1.2, "dmr": 0.6, "shotgun": 0.5},
	"saqueador": {"smg": 1.8, "rifle": 1.4, "shotgun": 1.0},
	"fantasma": {"smg": 1.8, "rifle": 1.8},
	"oculto": {"rifle": 1.6, "dmr": 1.4, "sniper": 0.7, "shotgun": 0.5},
	"emboscador": {"dmr": 1.4, "rifle": 1.4, "sniper": 0.8, "shotgun": 0.6}}
const CALLADOS := ["fantasma", "oculto", "emboscador"]
const EXTRAS := ["bolsa", "cuello", "ingle", "oidos", "ojos", "cara", "noche", "guilli"]
## Casco y chaleco de cada nivel de protección: cinturón y bolsa, los que combinan.
const CASCO := ["", "helmet_1", "helmet_1", "helmet_3", "helmet_3"]
const BALA := {"std": 0.0, "hp": 1.0, "tr": 1.2, "in": 2.0, "ap": 3.0, "fl": 3.0}
## Con qué frecuencia aparece cada grado: en el primer contrato y en el último.
const PESO := [[0.27, 0.13], [0.30, 0.17], [0.26, 0.28], [0.12, 0.27], [0.05, 0.15]]

static func al_azar(c: float, temple: float, rng: RandomNumberGenerator) -> int:
	var w := []
	var tot := 0.0
	for k in PESO.size():
		var x := lerpf(PESO[k][0], PESO[k][1], c) * (clampf(temple, 0.5, 1.1) if k >= VETERANO else 1.0)      # al que viene perdiendo, menos veteranos
		w.append(x)
		tot += x
	var az := rng.randf() * tot
	for k in w.size():
		az -= w[k]
		if az <= 0.0:
			return k
	return NORMAL

## Con quién anda: un grupo es de un nivel parecido; cada tanto, uno que sabe lleva a uno nuevo.
static func del_grupo(g: int, k: int, rng: RandomNumberGenerator) -> int:
	if k == 0:
		return g
	var x := rng.randf()
	if g >= NORMAL and x < 0.10:
		return NUEVO
	return clampi(g + (-1 if x < 0.40 else 0), 0, CHETADO)

static func _entre(r: Array, rng: RandomNumberGenerator) -> int:
	return rng.randi_range(int(r[0]), int(r[1]))

static func arma(b, rng: RandomNumberGenerator) -> String:
	var ve: Dictionary = G[b.grado].arma
	var rol: Dictionary = ROL.get(b.perso, ROL.tactico)
	var w := {}
	var tot := 0.0
	for cl in ve:
		var x := float(rol.get(cl, 0.0)) if b.grado != NUEVO else (0.8 if cl == "pistol" else 0.2)
		if cl == "sniper" and b.q.espera < 0.6:
			x = 0.0
		if x > 0.0:
			w[cl] = x
			tot += x
	if w.is_empty():
		w[ve.keys()[0]] = 1.0
		tot = 1.0
	var az := rng.randf() * tot
	var clase := str(w.keys()[-1])
	for cl in w:
		az -= w[cl]
		if az <= 0.0:
			clase = cl
			break
	var l := []
	for id in Firearm.all_stats():
		var s: Dictionary = Firearm.all_stats()[id]
		if str(s.get("class", "rifle")) == clase and int(s.get("price", 0)) >= int(ve[clase][0]) and int(s.get("price", 0)) <= int(ve[clase][1]):
			l.append(str(id))
	l.sort()
	return l[rng.randi() % l.size()] if not l.is_empty() else ("m1911" if b.grado == NUEVO else "m4a1")

## Las piezas que convienen a esa arma (las mismas que recomienda la ARMERÍA), hasta donde le alcanzó la plata. Los que andan callados, con silenciador.
static func piezas(b, rng: RandomNumberGenerator) -> Dictionary:
	var o := {}
	var plata: int = G[b.grado].plata
	var l: Array = TIENDA.RECOM.get(str(Firearm.all_stats()[b.arma].get("class", "rifle")), []).duplicate()
	if b.perso in CALLADOS and b.grado >= NORMAL:
		l.push_front(["silenciador"])
	if b.grado == VETERANO:                                      # el chetado lleva todo; el veterano, casi todo
		l.remove_at(rng.randi() % l.size())
	for op in l:
		for i in op:
			var lugar := str(PZ.ficha(i).get("s", ""))
			if not o.has(lugar) and PZ.admite(b.arma, i) and int(PZ.ficha(i).get("precio", 0)) <= plata:
				o[lugar] = i
				plata -= int(PZ.ficha(i).get("precio", 0))
				break
	if b.grado == CHETADO and rng.randf() < 0.5:
		for i in PZ.para(b.arma, "laser"):
			o["laser"] = i
	return o

static func bala(b, rng: RandomNumberGenerator) -> String:
	var x := rng.randf()
	for k in G[b.grado].balas:
		x -= float(G[b.grado].balas[k])
		if x <= 0.0:
			return k
	return "std"

static func _pieza(id: String, u: Array, rng: RandomNumberGenerator) -> Dictionary:
	var q := Gear.piece(id)
	q.dur = roundf(float(q.dur) * rng.randf_range(u[0], u[1]))
	return q

## Pone la pieza en su lugar, en vez de la que hubiera.
static func _cambia(ex: Array, q: Dictionary) -> void:
	var k := str(Gear.def(str(q.id)).kind)
	for i in range(ex.size() - 1, -1, -1):
		if str(Gear.def(str(ex[i].id)).kind) == k:
			ex.remove_at(i)
	ex.append(q)

## Todo lo que lleva: deja puesto el arma, las piezas, las balas, la protección, la mochila y lo que carga encima. `c` de 0 a 1: qué tan alto es el contrato.
static func vestir(b, c: float, rng: RandomNumberGenerator) -> void:
	var g: Dictionary = G[b.grado]
	b.arma = arma(b, rng)
	b.piezas = piezas(b, rng)
	b.bala = bala(b, rng)
	var p: int = g.prot
	var casco = p
	var chal = p
	match b.grado:
		NUEVO:
			chal = 1
		PRINCIPIANTE:
			casco = 1 if rng.randf() < 0.55 else 0
			chal = 2 if casco > 0 and rng.randf() < 0.6 else 1
		NORMAL, VETERANO:                                          # del mismo nivel; a alguno todavía le falta cambiar una de las dos
			if rng.randf() < 0.30:
				casco -= 1
		CHETADO:
			if c < 0.3 and rng.randf() < 0.6:                       # en los primeros contratos, un escalón menos
				casco = 3
				chal = 3
	var mo := _entre(g.pack, rng)
	var ci := _entre(g.belt, rng)
	var ex := []
	var con := func(id: String, p_: float):
		if rng.randf() < p_:
			ex.append(_pieza(id, g.uso, rng))
	var bien: float = [0.0, 0.10, 0.25, 0.55, 0.90][b.grado]
	con.call("ingle_%d" % [1, 1, rng.randi_range(1, 2), rng.randi_range(1, 4), rng.randi_range(4, 5)][b.grado], bien * 0.7 + c * 0.1)
	var cas: String = CASCO[casco]                                  # cada uno elige: hay varios cascos de cada nivel (dueño 27/12/2026)
	if casco == 2 or (casco == 3 and rng.randf() < 0.35):
		cas = "helmet_5" if rng.randf() < 0.6 else cas
	elif casco >= 4:
		cas = ["helmet_3", "helmet_3", "helmet_6", "helmet_7"][rng.randi() % 4]
	var chaleco := "vest_%d" % chal
	con.call(["cuello_4", "cuello_4", "cuello_4", "cuello_2", "cuello_5" if rng.randf() < 0.5 else "cuello_2"][b.grado], [0.0, 0.0, 0.10, 0.22, 0.45][b.grado])
	# la cara: careta si el casco la lleva y le alcanzó la plata (la mitad de los mejores: siempre queda a quién pegarle ahí); si no, a veces un pañuelo
	var cu := ""
	if cas in EQUIPO.CON_CARETA and rng.randf() < [0.0, 0.0, 0.12, 0.28, 0.50][b.grado]:
		cu = "cara_4" if b.grado == NORMAL else ["cara_4", "cara_5", "cara_6"][rng.randi() % (2 if b.grado == VETERANO else 3)]
	con.call(cu if cu != "" else "cara_%d" % rng.randi_range(1, 3), 1.0 if cu != "" else 0.45)
	if cu != "cara_6":
		con.call("ojos_%d" % (rng.randi_range(2, 5) if b.grado >= NORMAL and rng.randf() < 0.5 else 1), 0.15 + bien * 0.4)
	if not cas in EQUIPO.TAPA_OREJAS:
		con.call("oidos_%d" % (2 if b.grado == CHETADO and rng.randf() < 0.35 else 1), bien * 0.8)
	if b.grado == CHETADO and rng.randf() < 0.04 + 0.05 * c:        # uno cada tanto trae algo NEGRO: es la única forma de quitárselo a alguien
		match rng.randi() % 4:
			0: cas = "helmet_8"
			1: chaleco = "vest_6"
			2: _cambia(ex, _pieza("cuello_3", g.uso, rng))
			3:
				cas = "helmet_3"
				_cambia(ex, _pieza("cara_7", g.uso, rng))
	if cas == "helmet_3" and cu != "cara_6":
		con.call("noche_1", 0.25 if b.grado == CHETADO else 0.06)
	con.call("guilli_%d" % rng.randi_range(1, 6), (0.22 if b.perso in CALLADOS else 0.03) if b.grado >= NORMAL else 0.0)      # los que esperan escondidos
	con.call("bolsa_%d" % ([1, 2, 3, 4, 5][b.grado] if ci >= 3 else [1, 2, 3, 3, 3][b.grado]), 1.0 if b.grado > NUEVO else 0.0)
	b.set_meta("equipo", {
		"pack": Gear.piece("pack_%d" % ({1: 5, 2: 6, 4: 7}.get(mo, mo) if rng.randf() < 0.45 else mo)) if mo > 0 else null,
		"belt": Gear.piece("belt_%d" % maxi(ci, 1)),
		"helmet": _pieza(cas, g.uso, rng) if casco > 0 else (Gear.piece("gorro_%d" % rng.randi_range(1, 3)) if rng.randf() < 0.6 else null),
		"vest": _pieza(chaleco, g.uso, rng), "extra": ex})
	b.lugares = lugares(b)
	b.meds = _entre(g.meds, rng)
	b.gran = _entre(g.gran, rng) + (1 if b.q.granada > 0.6 and b.grado >= NORMAL else 0)
	b.humo = 1 if b.grado >= NORMAL and rng.randf() < 0.12 + b.q.huye * 0.25 + (0.35 if b.grado >= VETERANO else 0.0) else 0
	b.aturd = 1 if b.grado >= NORMAL and b.esc.estilo == "tactico" and rng.randf() < (0.8 if b.grado >= VETERANO else 0.4) else 0
	b.set_meta("entro_con", valor(b))

## Sin mochila, los bolsillos.
static func lugares(b) -> int:
	var p = b.get_meta("equipo").pack
	return int(Gear.def(str(p.id)).slots) if p != null else 7

## Lo que vale una protección como está: la gastada vale menos que una más barata sana.
static func aguanta(q) -> float:
	if q == null:
		return 0.0
	var d := Gear.def(str(q.id))
	if str(d.kind) in ["helmet", "cara"] and float(d.get("dur", 0.0)) <= 0.0:
		return 0.05                                              # un sombrero o una balaclava no aguantan nada
	return float(d.lvl) * (1.0 if float(d.get("dur", 0.0)) <= 0.0 else 0.25 + 0.75 * float(q.dur) / float(d.dur))

## Lo que costaría en la tienda todo lo que lleva puesto.
static func valor(b) -> int:
	var v := int(Firearm.all_stats()[b.arma].get("price", 0)) + PZ.valor(b.piezas)
	var e: Dictionary = b.get_meta("equipo", {"pack": null, "belt": null, "helmet": null, "vest": null, "extra": []})
	for q in [e.pack, e.belt, e.helmet, e.vest] + e.extra:
		if q != null:
			var d := Gear.def(str(q.id))
			v += int(float(d.get("price", 0)) * (1.0 if float(d.get("dur", 0.0)) <= 0.0 else clampf(float(q.dur) / float(d.dur), 0.1, 1.0)))
	return v

## De 0 (tiene de todo, y del bueno) a 1 (no tiene nada): cuanto más le falta, más va primero donde suele haber armas y equipo. Nadie se conforma: con un chaleco
## común sigue buscando uno mejor, y si se lo rompieron vuelve a buscar (dueño 28/12/2026: «que vaya buscando lo mejor… así mejora a medida que explora el mapa»).
static func falta(b) -> float:
	var e: Dictionary = b.get_meta("equipo", {})
	if e.is_empty():
		return 0.0
	var x := 0.35 if str(Firearm.all_stats()[b.arma].get("hold", "rifle")) == "pistol" else 0.0
	x += 0.25 * (1.0 - clampf(aguanta(e.vest) / 4.0, 0.0, 1.0)) + 0.2 * (1.0 - clampf(aguanta(e.helmet) / 3.0, 0.0, 1.0))
	x += 0.11 * (1.0 - (clampf(float(Gear.def(str(e.pack.id)).slots) / 30.0, 0.0, 1.0) if e.pack != null else 0.0))
	var tiene := {}
	for z in e.extra:
		tiene[str(Gear.def(str(z.id)).kind)] = aguanta(z)
	for k in ["cuello", "ingle", "cara"]:
		x += 0.03 * (1.0 - clampf(float(tiene.get(k, 0.0)) / 2.0, 0.0, 1.0))
	return x
const DONDE := {"caja_armas": 26.0, "caja_militar": 24.0, "cuerpo": 22.0, "casillero": 9.0, "baul": 9.0, "ropero": 8.0, "cajon": 6.0, "caja_municion": 4.0}
