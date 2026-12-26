extends RefCounted
## UN GRUPO de 1 a 4 rivales que se conocen: quién manda, qué estilo tienen y cómo hacen las cosas juntos. Cada estilo juega distinto:
##   saco       entran a las corridas: se juntan en la puerta, patada o granada, y todos adentro; al que ven, lo aprietan entre todos
##   tactico    en silencio: uno corta el pastel, entran cruzados cada uno a su esquina, el último cuida la espalda; al pelear uno fija y otro rodea
##   emboscada  buscan un cuarto con una sola entrada, se reparten para cruzar el fuego y no tiran hasta que el otro está adentro
##   saqueo     vienen a juntar: revisan todos a la vez, uno mira la puerta, y si la cosa se pone fea se van cubriéndose
##   solo       uno solo (o el último que queda)
## La entrada a un cuarto es la de los manuales: apilarse al costado de la puerta, el primero cruza a la esquina del otro lado, el segundo a la de este,
## el tercero al fondo y el cuarto se queda afuera. Lo usa bot_humano.gd; las escuadras las arma incursion.gd. Sin class_name (paquete de código).

const SALAS := preload("res://systems/ai/salas.gd")
const RIESGO := preload("res://systems/ai/riesgo.gd")
const GUARDIA := {"saco": 0.30, "tactico": 0.65, "emboscada": 0.65, "saqueo": 0.30}      ## cuánto se acuerda el último de cuidar mientras los otros revisan

var l: Array = []
var m
var estilo := "solo"
var asalto := {}                        ## entrada en curso: {s, a, v, lado, t, fase, puesto: {bot: {pos, mira, sale}}}
var fuego_t := -99.0                    ## cuándo tiró (o le tiraron a) alguno: se acabó el silencio
var _contacto_t := -99.0
var _retira_t := -99.0

func _init(incursion, como := "solo") -> void:
	m = incursion
	estilo = como

## Manda el primero que siga en pie; si cae, el que sigue.
func jefe():
	for b in l:
		if b.vivo and not b.afuera:
			return b
	return l[0] if not l.is_empty() else null

func vivos() -> int:
	var n := 0
	for b in l:
		n += 1 if b.vivo and not b.afuera else 0
	return n

## Qué lugar ocupa entre los que quedan (0 = manda).
func orden(b) -> int:
	var i := 0
	for o in l:
		if o == b:
			return i
		i += 1 if o.vivo and not o.afuera else 0
	return i

## Los compañeros a menos de `r` metros, en el mismo piso.
func cerca(b, r := 1e9) -> Array:
	var o := []
	for c in l:
		if c != b and c.vivo and not c.afuera and absf(c.pos().y - b.pos().y) < 1.6 and c.pos().distance_to(b.pos()) < r:
			o.append(c)
	return o

## ¿Hay uno de los suyos parado en `p`, o es la esquina que le tocó?
func tomado(b, p: Vector3) -> bool:
	for c in cerca(b, 12.0):
		if c.pos().distance_to(p) < 0.7 or (asalto.get("fase", "") == "entra" and m.transcurrido - asalto.t < 4.5 and asalto.puesto.has(c) and asalto.puesto[c].pos.distance_to(p) < 0.8):
			return true
	return false

## ¿Cuántos rivales tiene enfrente el grupo, contando a `o`? Sólo los que alguno vio recién.
func ve_a(o) -> int:
	var v := {o: true}
	for b in l:
		if b.vivo and b.blanco != null and b.perdido_t < 5.0:
			v[b.blanco] = true
	return v.size()

func valor() -> int:
	var v := 0
	var n := 0
	for b in l:
		if b.vivo and not b.afuera:
			v += b.valor()
			n += 1
	return v / maxi(n, 1)

## ¿Hay alguno que todavía está revisando? (el que manda lo espera antes de cambiar de cuarto)
func trabajando(b) -> bool:
	return cerca(b, 13.0).any(func(c): return c._ocup > 0.0 or str(c.plan.get("t", "")) == "mueble")

# ------------------------------------------------------------------------------------------------ entrar a un cuarto

## Se acomodan al costado de la puerta `v`. false si no hay a quién esperar.
func apilar(b, s, a: int, v: Dictionary) -> bool:
	asalto = {}
	var con := cerca(b, 9.0).filter(func(c): return c._ocup <= 0.0 and not c.ve and c._huye_t <= 0.0)
	if con.is_empty():
		return false
	var t: Vector3 = v.n.cross(Vector3.UP)
	var lado := signf((b.pos() - v.p).dot(t))
	lado = lado if lado != 0.0 else 1.0
	asalto = {"s": s, "a": a, "v": v, "lado": lado, "t": m.transcurrido, "fase": "apila", "puesto": {}}
	var i := 0
	for c in con:
		i += 1
		var de := -lado if estilo == "tactico" and i == 1 and con.size() > 1 else lado       # con tres o más, uno del otro lado de la puerta
		var k := i if de == lado else 0
		var w: Vector3 = v.p + v.n * 0.6 + t * de * (0.85 + 0.72 * k)
		if not m.nav.pisable(w):
			w = m.nav.al_lado(b.pos(), 1.7)
		asalto.puesto[c] = {"pos": w, "mira": v.p - v.n * 2.0, "sale": 0.0}
	return true

func listos() -> bool:
	if asalto.is_empty() or m.transcurrido - asalto.t > (1.6 if estilo == "saco" else 3.2):
		return true
	for c in asalto.puesto:
		if c.vivo and not c.ve and c.pos().distance_to(asalto.puesto[c].pos) > 0.9:
			return false
	return true

## ¡Adentro! Cada uno a su esquina, uno atrás del otro. Devuelve el lugar del que manda.
func entrar(_b) -> Dictionary:
	if asalto.is_empty():
		return {}
	var v: Dictionary = asalto.v
	var dom: Array = SALAS.dominio(m.torre, m.nav, asalto.s, asalto.a, v)
	if dom.is_empty():
		asalto = {}
		return {}
	var t: Vector3 = v.n.cross(Vector3.UP)
	if dom.size() > 1 and signf((dom[0].pos - v.p).dot(t)) == asalto.lado:      # el primero cruza: va a la esquina del otro lado
		var x: Dictionary = dom[0]
		dom[0] = dom[1]
		dom[1] = x
	asalto.fase = "entra"
	asalto.t = m.transcurrido
	var con: Array = asalto.puesto.keys()
	var i := 0
	for c in con:
		i += 1
		var p := {}
		if i >= 3 or i >= dom.size() or (i == 2 and estilo == "tactico"):         # el último se queda en la puerta, mirando por donde vinieron
			p = {"pos": v.p + v.n * 0.75 + t * asalto.lado * 0.8, "mira": v.p + v.n * 6.0}
		else:
			p = dom[i].duplicate()
		p.sale = m.transcurrido + (0.18 if estilo == "saco" else 0.38) * i
		asalto.puesto[c] = p
	m.anota("entran en equipo")
	return dom[0]

## Dónde va `b` en la entrada que está en curso, o {}.
func puesto(b) -> Dictionary:
	if asalto.is_empty():
		return {}
	var pj: Dictionary = jefe().plan
	if m.transcurrido - asalto.t > (4.5 if asalto.fase == "entra" else 14.0) or (asalto.fase == "apila" and not (pj.has("apila") or pj.has("arco") or pj.has("junto"))):      # el que manda cambió de idea
		asalto = {}
		return {}
	return asalto.puesto.get(b, {})

# ------------------------------------------------------------------------------------------------ pelear juntos

## Uno vio a alguien: se reparten el trabajo según cómo juegan.
func contacto(b, quien) -> void:
	if l.size() < 2 or m.transcurrido - _contacto_t < 4.0:
		return
	var con := cerca(b, 16.0).filter(func(c): return not c.ve and c._huye_t <= 0.0 and c._viaje.is_empty())
	for c in con:
		c.alerta = maxf(c.alerta, 5.0)
		c._oido = quien.pos()
	if con.is_empty() or b.visto_t < 0.35:
		return
	_contacto_t = m.transcurrido
	asalto = {}
	con.sort_custom(func(x, y): return x.pos().distance_squared_to(quien.pos()) < y.pos().distance_squared_to(quien.pos()))
	m.anota("maniobra")
	for i in con.size():
		var c = con[i]
		match estilo:
			"saco": c.apoyar(quien, 0.30)                              # todos encima
			"emboscada":
				if i == 0 and con.size() > 1:
					c.apoyar(quien, 0.95)
				else:
					c.esperar_a(quien.pos(), 9.0)
			"saqueo":
				if RIESGO.chance(b, quien) < RIESGO.corte(b):
					c.se_va_en(randf_range(0.0, 1.4), quien.pos())
				else:
					c.esperar_a(quien.pos(), 6.0)
			_:                                                       # uno fija (el que lo vio), el primero rodea, el segundo apoya y el tercero cuida
				if i == 0:
					c.apoyar(quien, 0.95)
				elif i == 1:
					c.apoyar(quien, 0.15)
				else:
					c.esperar_a(quien.pos(), 8.0)

## Se van: el que tiene al otro enfrente tira un rato más y sale después (saltos de a uno, cubriéndose).
func retirada(b, de: Vector3) -> void:
	if l.size() < 2 or m.transcurrido - _retira_t < 6.0:
		return
	_retira_t = m.transcurrido
	asalto = {}
	var con := cerca(b, 16.0)
	if not con.is_empty():
		m.anota("retirada cubriéndose")
	for c in con:
		c.se_va_en(randf_range(1.2, 2.6) if c.ve else randf_range(0.0, 0.5), de, b.plan.get("pos", b.pos()))

## Todos a esperar a que pase por la misma puerta, desde lugares distintos y sin tirar hasta que esté adentro.
func emboscar(b, de: Vector3, seg: float) -> bool:
	var ya := []
	var mira = null
	for c in [b] + cerca(b, 14.0):
		if c.ve or c._huye_t > 0.0 or c._ocup > 0.0 and c._ocup_que == "cura":
			continue
		var e: Dictionary = SALAS.emboscada(m.torre, b.pos() if mira == null else ya[0], de, ya, mira)
		if e.is_empty():
			if mira == null:
				return false
			var am: Array = m.torre.ambiente(ya[0])
			e = {"pos": m.nav.al_lado(ya[0], 2.2), "mira": mira}
			for _i in 12:                                             # no hay otro rincón escondido: al menos separados y en el mismo cuarto
				var w: Vector3 = m.nav.azar_cerca(ya[0], 4.5)
				if m.torre.ambiente(w)[1] == am[1] and w.distance_to(mira) > 2.2 and not ya.any(func(o): return o.distance_to(w) < 1.6):
					e.pos = w
					break
		c._soltar_manos()
		c._soltar_mueble()
		c.plan = {"t": "acecho", "pos": e.pos, "mira": e.mira, "hasta": m.transcurrido + seg + randf_range(0.0, 1.5), "eq": true, "callado": true}
		mira = e.mira
		ya.append(e.pos)
	if ya.size() > 1:
		m.anota("emboscada en equipo")
	return not ya.is_empty()

## Cayó uno: los que estaban cerca vuelven a hacer la cuenta.
func cayo(b) -> void:
	asalto = {}
	for c in l:
		if c != b and c.vivo and not c.afuera and c.pos().distance_to(b.pos()) < 18.0:
			c.alerta = maxf(c.alerta, 6.0)
			c._mide_t = 0.0
