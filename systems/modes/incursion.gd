extends "res://systems/modes/partida.gd"
## INCURSIÓN en la torre NIGHTFALL: entrás por el estacionamiento con lo que elegiste del alijo, revisás el edificio, juntás dinero y oro, y para quedarte con
## todo tenés que subir a la azotea, llamar al helicóptero y aguantar hasta que se pose. Si te bajan perdés lo que llevabas (lo del cinturón se salva).
## Los rivales hacen lo mismo que vos (systems/ai/bot_humano.gd): entran, revisan, pelean, se van. Los que no tenés cerca siguen su incursión con cuentas.
## Hereda del árbitro de los otros modos (cuerpos, avisos, quién bajó a quién). Sin class_name (paquete de código).

signal abrir_botin(c: Dictionary)              ## el jugador terminó de revisar: mostrar lo que hay
signal descubierto(b)                          ## un rival te acaba de ver
signal pista(texto: String)

const PROTE := preload("res://systems/actor/proteccion.gd")
const ESPACIO := preload("res://systems/audio/espacio.gd")
const HUMANO := preload("res://systems/ai/bot_humano.gd")
const SALAS := preload("res://systems/ai/salas.gd")
const ESC := preload("res://systems/ai/escuadra.gd")
const EQ := preload("res://systems/ai/equipado.gd")
const BOTIN := preload("res://systems/torre/botin.gd")
const HELI := preload("res://systems/torre/helicoptero.gd")
const SALIDAS := preload("res://systems/modes/salidas.gd")
const MANO := preload("res://systems/torre/mano.gd")
const PLAN := preload("res://systems/torre/plan.gd")
const REJ := preload("res://systems/inventory/rejilla.gd")
const LLEVAR := preload("res://systems/torre/llevar.gd")
const CARG := preload("res://systems/inventory/cargadores.gd")
const RUI := preload("res://systems/ui/rejilla_ui.gd")
const DIA := preload("res://systems/modes/dia.gd")
const SUCESOS := preload("res://systems/modes/sucesos.gd")
const DIRECTOR := preload("res://systems/modes/director.gd")
const PAD := preload("res://systems/ai/padron.gd")
const ENCARGOS := preload("res://systems/modes/encargos.gd")
const PRESTADO := preload("res://systems/modes/prestado.gd")
const REFUGIO := preload("res://systems/modes/refugio.gd")
const INFORME := preload("res://systems/modes/informe.gd")
const RASTRO := preload("res://systems/core/rastro.gd")
const ULTIMO_S := 80.0                         ## s antes del final en que viene el último helicóptero

var torre
var botin
var heli
var director                                   ## systems/modes/director.gd: quién entra, a qué se dedica cada grupo, dónde se cruzan y cuándo se calcula al que nadie ve
var salidas                                    ## systems/modes/salidas.gd: las otras maneras de irse (los autos del estacionamiento)
var mano
var contrato: Array = []                       ## [nivel, plantas, bots, minutos, multiplicador, nombre]
var mult := 1.0
var dura := 720.0
var bordo := {}                                ## quién → s al lado del helicóptero posado
var extraidos: Array = []
var conocidas := {}                            ## tarjetas que ya sabés dónde están: id → texto
var revisados := 0
var sucesos                                    ## lo que pasa en esta partida (sucesos.gd)
var dia := {}
var _interes := {}
var _escondites := {}
var _armas_ini: Array = []                     ## con qué entró el jugador
var equipado := false
var encargos                                   ## systems/modes/encargos.gd: lo que te pidieron
var golpes: Array = []                         ## los últimos golpes que recibiste (systems/modes/informe.gd)
var informe := {}
var _en_mano := ""
var mundo := {}                             ## con cuenta: lo que mandó el servidor {id, gente, rivales, botin, evento} (systems/net/en_linea.gd)
var pedidos := 0                            ## cuántos le entregaste al comprador del día
var _eq_max := 10

func preparar(j) -> void:
	juego = j
	mapa = j.map
	torre = mapa
	cfg = modos().modos.incursion
	_rng.randomize()
	contrato = PLAN.CONTRATOS[0]
	for c in PLAN.CONTRATOS:
		if int(c[1]) == torre.plantas:
			contrato = c
	if not torre.contrato.is_empty():
		contrato = torre.contrato
	mult = float(contrato[4])
	tiempo = float(contrato[3]) * 60.0
	dura = tiempo
	nav = torre.nav
	botin = BOTIN.new(torre, torre.semilla * 31 + 7, mult)
	dia = DIA.hoy()
	if j.has_meta("mundo"):
		mundo = j.get_meta("mundo")
		dia = DIA.con_evento(dia, mundo.get("evento"))
	botin.dia = dia
	if not mundo.is_empty():
		botin.repartir(mundo.get("botin", []))
	botin.esconder_tarjetas()
	if not j.has_meta("medir"):
		botin.destacar(dia.get("lugar", {}))
	encargos = ENCARGOS.new(self)
	if not j.has_meta("medir"):
		encargos.esconder(botin)
	for slot in ["primary", "secondary"]:
		var w := str(Profile.equipped.get(slot, ""))
		if Firearm.all_stats().has(w):
			var k: String = BOTIN.calibre(w)
			botin.municion.append(k)
	for k in ["9x19", "556", "762x39", "12ga"]:
		if not k in botin.municion:
			botin.municion.append(k)
	torre.quien_tiene = _tiene
	torre.cambio_piso.connect(_cambio_piso)
	torre.abrio_llave.connect(_abrio_llave)
	torre.corte.connect(func(on: bool): aviso.emit("SE CORTÓ LA LUZ" if on else "VOLVIÓ LA LUZ", Color(1.0, 0.75, 0.35)))
	torre.ascensor_llego.connect(func(asc, van): director.ascensor(asc, van))
	torre.sin_ascensor.connect(func(): aviso.emit("EL ASCENSOR NO ANDA: POR LA ESCALERA", Color(1.0, 0.75, 0.35)))
	if float(dia.oscuro) > 0.0:
		torre.a_media_luz(float(dia.oscuro), _rng)
	NoiseBus.heard.connect(_ruido)

func equipos() -> bool:
	return false

func zonas_vivas() -> Array:
	return []

func tabla() -> Array:
	return gente

## ¿Lleva la tarjeta?
func _tiene(a, llave: String) -> bool:
	if yo != null and a == yo.a:
		return a.inventory.count(llave) > 0
	var b = _de(a)
	return b != null and b.tiene(llave)

# ------------------------------------------------------------------------------------------------ gente

## El jugador sale con lo que hay en su alijo: armas, cargadores, vendas y equipo (se descuenta del depósito en ese momento).
func equipar(p) -> void:
	if sin_premio:
		return
	Profile.begin_raid("nightfall")
	Profile.begin_batch()
	LLEVAR.desplegar(p)
	for s in p.weapons:
		_armas_ini.append(p.weapons[s].id)
	Profile.end_batch()
	EQUIPO.vestir(p, EQUIPO.de_perfil())
	p.set_meta("cura_k", REFUGIO.CURA[REFUGIO.nivel("enfermeria")])
	equipado = true

func armar(jugador) -> void:
	var fijo: bool = juego != null and juego.has_meta("medir")        # AJUSTES › MEDIR: los mismos rivales, con el mismo equipo, en todas las pasadas
	if fijo:
		_rng.seed = 77
		seed(77)
	director = DIRECTOR.new(self)
	yo = HUMANO.new()
	yo.a = jugador
	yo.m = self
	yo.nav = nav
	yo.torre = torre
	yo.es_jugador = true
	yo.nombre = "VOS"
	yo.eq = 1
	yo.q = RIV.rasgos("tactico", _rng)
	yo.esc = ESC.new(self)
	yo.esc.l = [yo]
	jugador.team = 1
	jugador.damaged.connect(func(info: Dictionary): INFORME.anotar(golpes, jugador, info, transcurrido))
	gente.append(yo)
	heli = HELI.new()
	heli.torre = torre
	torre.add_child(heli)
	heli.cambio.connect(_heli_cambio)
	salidas = SALIDAS.new()
	salidas.inc = self
	salidas.torre = torre
	salidas.armar(_rng)
	add_child(salidas)
	mano = MANO.new()
	mano.inc = self
	mano.torre = torre
	torre.add_child(mano)
	_medir_interes()
	var n := int(mundo.get("gente", contrato[2]))
	if por_equipo > 0 and sin_premio:
		n = por_equipo
	_tela0 = _rng.randi() % 100
	_deben = [EQ.NUEVO]                                        # siempre hay alguno que recién empieza y, si no venís perdiendo, uno que puso la plata
	if _rng.randf() < clampf(RIV.temple(), 0.5, 1.0):
		_deben.append(EQ.CHETADO)
	_deben.shuffle()
	var eq := 10
	var i := 0
	while i < n:
		eq += 1
		if fijo:
			seed(eq)
			_rng.seed = eq
		var g := []
		var e := RIV.escuadra(n - i, torre.plantas, _rng)
		for _k in e.gente.size():
			var b = HUMANO.new()
			b.m = self
			b.nav = nav
			b.torre = torre
			g.append(b)
			gente.append(b)
		_eq_max = eq
		_escuadra(g, e)
		for b in g:
			_crear_cuerpo(b)
			b.a.damaged.connect(b.recibio)
			await juego.respiro()
			if fijo:
				seed(gente.size())
				_rng.seed = gente.size() * 31 + g.find(b)
			_ponerle(b, _tela_de(b))
			await juego.respiro()
			i += 1
	for k in torre._pisos.size():
		for s in torre.planta(k):
			HUMANO.prometer(self, torre, s)
			SALAS.cuartos(s)
		await juego.respiro()
	director.mirar_edificio()
	_repartir()

func _dureza() -> int:
	return clampi(nivel + RIV.ajuste() / 2 + PLAN.grado(contrato), 1, 10)      # `nivel` sale de tu promedio de bajas (datos.gd)

func _alto() -> float:
	return PLAN.grado(contrato) / float(PLAN.CONTRATOS.size() - 1)

func _grado_nuevo() -> int:
	return _deben.pop_back() if not _deben.is_empty() else EQ.al_azar(_alto(), RIV.temple(), _rng)

## Qué gente hace falta para un grupo nuevo, según cómo te viene yendo. El director busca en el padrón a los que más se parecen.
func _quieren(e: Dictionary) -> Array:
	var gr := _grado_nuevo()
	var r := []
	for k in e.gente.size():
		var g: int = EQ.del_grupo(gr, k, _rng)
		r.append({"perso": e.gente[k], "sirven": RIV.ESTILOS[e.estilo].p if RIV.ESTILOS.has(e.estilo) else [], "bolsillo": float(g),
			"mano": float(clampi(DATOS.reparte(_dureza(), _rng) + int(EQ.G[g].destreza), 1, 10))})
	return r

## Quiénes son: estilo del grupo y, de cada uno, lo que dice su ficha (padron.gd); el arma y el equipo salen de ahí. Sirve para los que empiezan y para los que llegan después.
func _escuadra(g: Array, e: Dictionary) -> void:
	var esc = ESC.new(self, e.estilo)
	esc.l = g
	if director.padron and not e.has("ids"):
		e.pide = _quieren(e)
		e.ids = []
		for k in g.size():
			e.ids.append(director.toma(e.pide[k], str(e.ids[0]) if k > 0 else ""))
	var c := _alto()
	var nom := []
	var sig := ""
	var gr := 0
	if not director.padron or e.ids.has(""):                    # AJUSTES › MEDIR, o el padrón entero está jugando: gente sin ficha
		nom = RIV.nombres(g.size(), _rng)
		if juego != null and juego.has_meta("medir"):            # los nombres no se repiten de una partida a otra: que no cambien lo demás
			_rng.seed = _eq_max * 7
			seed(_eq_max * 7)
		sig = RIV.sigla(_rng) if g.size() > 1 and _rng.randf() < 0.7 else ""
		gr = _grado_nuevo()
	for k in g.size():
		var b = g[k]
		b.esc = esc
		b.eq = _eq_max
		b.id = str(e.ids[k]) if director.padron else ""
		var f := PAD.ficha(b.id) if b.id != "" else {}
		if f.is_empty():
			b.perso = e.gente[k]
			b.q = RIV.rasgos(b.perso, _rng)
			b.nombre = nom[k] if sig == "" else ("%s·%s" % [sig, nom[k]]).left(20)
			b.grado = EQ.del_grupo(gr, k, _rng)
		else:
			b.perso = str(f.p)
			b.q = PAD.rasgos(b.id)
			b.nombre = PAD.nombre(b.id)
			b.grado = clampi(roundi(float(f.g)), EQ.NUEVO, EQ.CHETADO)
		if b.grado == EQ.NUEVO:                                    # quiere armarse, se asusta fácil y hace ruido
			b.q.codicia = minf(b.q.codicia + 0.2, 1.0)
			b.q.huye = minf(b.q.huye + 0.15, 1.0)
			b.q.sigilo *= 0.6
		var suyo := clampi(DATOS.reparte(_dureza(), _rng) + int(EQ.G[b.grado].destreza) if f.is_empty() else roundi(float(f.h) + _rng.randf_range(-0.8, 0.8)), 1, 10)      # su mano, y cómo anda hoy
		b.destreza(suyo)
		DATOS.formar(b, suyo, _rng if f.is_empty() else PAD.azar(b.id))
		b.contra_jugador *= clampf(2.0 - RIV.temple(), 0.8, 1.5) * (1.0 + 0.09 * (g.size() - 1))      # un grupo entero contra uno: cada uno apunta un poco peor
		EQ.vestir(b, c, _rng)
		b.set_meta("entro_con", EQ.valor(b))
		b.bolsa = []
		b.bajas = 0
		b.extrajo = false
		_ganas(b)

var _deben := []

## Los que van juntos usan la misma tela; el que recién empieza, la que consiguió.
var _tela0 := 0
func _tela_de(b) -> String:
	var t: Array = EQUIPO.telas().orden
	return str(t[(b.eq * 5 + _tela0 + (3 + b.perso.length() if b.grado == EQ.NUEVO else 0)) % t.size()])

func _ponerle(b, t: String) -> void:
	var q: Dictionary = b.get_meta("equipo")
	b.a.armor.clear()
	var l: Array = ([q.helmet, q.vest, q.pack, q.belt] + q.extra).filter(func(k): return k != null)
	var parejo: bool = b.grado >= EQ.VETERANO                     # el que sabe va todo del mismo color; el que recién empieza, con lo que fue encontrando
	var i := 0
	for k in l:
		if LLEVAR.PROTE.frena(k):
			b.a.armor[str(Gear.def(str(k.id)).kind)] = k
		if str(k.get("col", "")) == "":
			i += 1
			k["col"] = t if parejo or i <= 2 else str(EQUIPO.telas().orden[(b.eq * 3 + _tela0 + i * 7) % 5])
	EQUIPO.vestir(b.a, EQUIPO.de_piezas(l, t if b.grado >= EQ.VETERANO or b.grado == EQ.NORMAL and (b.eq + _tela0) % 5 < 3 else ""), t)

## Cuánto piensa juntar y cuánto rato quedarse.
func _ganas(b) -> void:
	b.meta = int(_rng.randf_range(4000.0, 11000.0) * mult * (0.6 + b.q.codicia))
	b.quiere = dura * _rng.randf_range(0.25, 0.60) * (0.55 if b.perso == "corredor" else 1.0)

## Cuándo entra cada uno, como si fueran personas que se conectaron a distinta hora: unos ya andan adentro (y algo juntaron), otros entran con vos por la
## otra punta y el resto va llegando. Más tarde, si quedan pocos, entra gente nueva (_relevos): la torre nunca queda vacía.
func _repartir() -> void:
	if torre.has_method("barrio_caliente"):
		director.barrio = torre.barrio_caliente(_rng)
	director.te_notaron(yo.pos())
	var grupos := {}
	for b in gente:
		if b != yo:
			if not grupos.has(b.eq):
				grupos[b.eq] = []
			grupos[b.eq].append(b)
	var i := 0
	var tot := grupos.size()
	var tarde := 0                                             # los que llegan después se reparten parejo: nunca varios minutos sin que entre nadie
	var tardan := maxi(range(tot).filter(func(k): return float(k) / tot >= 0.75).size(), 1)
	var lugar_de := []
	var ks := grupos.keys()
	ks.shuffle()
	for e in ks:
		var l: Array = grupos[e]
		var f := float(i) / maxf(tot, 1.0)
		if f < 0.55 or tot == 1:                                # ya adentro, cada grupo lejos de los otros
			var mejor := Vector3.ZERO
			var mv := -1e9
			for _j in 14:
				var p: Vector3 = l[0]._lugar_en(torre.piso_al_azar(_rng) if director.barrio < 0 else director.piso(_rng), false)
				var v := 60.0 if director.barrio < 0 else 34.0
				for o in lugar_de:
					v = minf(v, Vector2(p.x - o.x, p.z - o.z).length() + absf(p.y - o.y) * 4.0)
				if v > mv:
					mv = v
					mejor = p
			lugar_de.append(mejor)
			var k: int = torre.piso_en(mejor)
			for b in l:
				b.entro = -_rng.randf_range(30.0, 110.0)
				_poner(b, mejor if b == l[0] else nav.al_lado(mejor, 2.0))
				director.entra(b)
				_ya_reviso(b, k)
		else:
			var t := _rng.randf_range(5.0, 16.0)
			if f >= 0.75:
				t = lerpf(40.0, dura * 0.35, (tarde + _rng.randf()) / tardan)
				tarde += 1
			for b in l:
				b.entra_t = t
				_afuera(b)
		i += 1

## El que ya andaba adentro no estuvo parado: abrió muebles de su piso (y de los de abajo) y se guardó lo que servía. Lo que dejó, quedó ahí.
func _ya_reviso(b, k: int) -> void:
	var l := []
	for z in ([k, k - 1, k - 2] if k > 1 else [k, 0] if k > 0 else [0]):
		for s in torre.planta(z):
			for c in s.botines:
				if not c.hecho and not botin.en_llave(c) and not c.t in BOTIN.LLENOS and not c in botin.del_lugar:      # lo gordo y lo del lugar del día quedan para jugarlo
					l.append([interes(c.t) * (0.4 + b.q.codicia) + _rng.randf() * 9.0 - (4.0 if z != k else 0.0), c])
	l.sort_custom(func(x, y): return x[0] > y[0])
	var va: bool = b.activo
	b.activo = false
	for i in mini(roundi(_rng.randf_range(6.0, 12.0) + b.q.codicia * 10.0), l.size()):
		var c: Dictionary = l[i][1]
		botin.llenar(c)
		c.hecho = true
		b._guardar_de(c)
	b.activo = va

## Si quedan pocos, entra otro grupo: gente del padrón que en esta incursión todavía no jugó, por la otra punta. Usa los cuerpos de los que ya no están: nunca hay más cuerpos que al
## principio. El director los va llamando de a uno por segundo; cuando el grupo está completo y pasó un rato desde el anterior, entra.
var _relevo_t := 45.0
var _por_vestir := []
var _por_armar := []
## El que encontró un arma, una pieza o balas mejores lejos de todos: se la pone en la mano el próximo segundo libre.
func por_armar(b) -> void:
	if not b in _por_armar:
		_por_armar.append(b)

func _relevos() -> void:
	if not _por_vestir.is_empty():                              # de a uno por segundo, mientras todavía están afuera: el cuerpo entero otra vez (era de alguien que cayó), y se lo viste
		var v = _por_vestir.pop_front()
		v.a.revivir(v.pos())
		v.a.protegido = 0.0
		_afuera(v)
		_ponerle(v, _tela_de(v))
		por_armar(v)
	elif not _por_armar.is_empty():
		var v = _por_armar.pop_front()
		if not v.activo and (v.vivo or v.entra_t > 0.0) and not v.arma_al_dia():
			v._armarse(v.arma)
	_relevo_t -= 1.0
	if tiempo < dura * 0.22:
		return
	var n := 0
	var libres := []
	for b in gente:
		if b == yo:
			continue
		if (b.vivo and not b.afuera) or (b.afuera and not b.extrajo and b.entra_t > 0.0):
			n += 1
		elif b.a.process_mode == Node.PROCESS_MODE_DISABLED and not b.a.visible and transcurrido - float(b.get_meta("fin_t", 0.0)) > 20.0:
			libres.append(b)
	director.llamar(not libres.is_empty())
	if _relevo_t > 0.0:
		return
	var e: Dictionary = director.proximo(libres.size())
	if e.is_empty():
		return
	_relevo_t = _rng.randf_range(18.0, 40.0)
	libres.shuffle()
	var g := libres.slice(0, e.gente.size())
	for b in g:                                                 # deja su grupo de antes
		b.esc.l = b.esc.l.filter(func(o): return o != b)
	_eq_max += 1
	director.altas.append([roundi(transcurrido), _eq_max, g.size(), n])
	_escuadra(g, e)
	for b in g:
		b.a.team = b.eq
		_juntos(b)
		_afuera(b)
		b.entra_t = transcurrido + g.size() * 2.0 + 1.0
		_por_vestir.append(b)

## Los del mismo grupo se atraviesan (nadie le tapa la puerta al otro); con los demás, chocan.
func _juntos(b) -> void:
	for o in gente:
		if o != b and o.a != null and is_instance_valid(o.a):
			if o.eq == b.eq:
				b.a.add_collision_exception_with(o.a)
				o.a.add_collision_exception_with(b.a)
			else:
				b.a.remove_collision_exception_with(o.a)
				o.a.remove_collision_exception_with(b.a)

## Un solo grupo por partida (y sólo de los que emboscan, en las torres altas) espera en la azotea a los que se quieren ir.
var _techo = null
func techo_de(b) -> bool:
	if b.esc == null or b.esc.estilo != "emboscada" or torre.plantas < 8 or b.perso != "emboscador":
		return false
	if _techo == null and transcurrido > dura * 0.5:
		_techo = b.esc
	return _techo == b.esc

## Qué hicieron, para las pruebas y para ver en los registros si juegan como se espera.
var cuenta := {}
func anota(que: String) -> void:
	cuenta[que] = int(cuenta.get(que, 0)) + 1

func _afuera(b) -> void:
	b.afuera = true
	b.vivo = false
	b.activo = false
	b.a.visible = false
	b.a.process_mode = Node.PROCESS_MODE_DISABLED
	b.a.global_position = Vector3(0, -400, 0)

func _entradas() -> Array:
	return torre.entradas()

func lugar_jugador() -> Array:
	return torre.lugar_jugador(_rng)

## Entra por la puerta más lejos del jugador (nunca a la vista).
func _entrar(b) -> void:
	var mejor := Vector3.ZERO
	var mv := -1e9
	if b.esc.vivos() > 0:
		mejor = nav.al_lado(b.esc.jefe().pos(), 1.8)
	else:
		for p in _entradas():
			var v: float = p.distance_to(yo.pos()) + _rng.randf() * 8.0
			if v > mv:
				mv = v
				mejor = p
		var lleno_: bool = rivales(b).any(func(o): return o.pos().distance_to(mejor) < 22.0)      # abajo hay gente: entra por otro lado
		if lleno_ or _rng.randf() < 0.35:
			var otro := _otra_entrada(b)
			if otro != Vector3.INF:
				mejor = otro
				lleno_ = false
		if lleno_ or mejor.distance_to(yo.pos()) < 16.0:
			b.entra_t += 8.0
			return
	b.afuera = false
	b.vivo = true
	_poner(b, mejor)
	b.entra_t = 0.0
	b.entro = transcurrido
	director.entra(b)

## Un piso de la mitad de abajo donde no hay nadie (ni el jugador, ni en los de al lado): llegó por la escalera de incendio o por el edificio vecino.
func _otra_entrada(b) -> Vector3:
	var l := range(1, maxi(int(torre.plantas * 0.6), 1) + 1)
	l.shuffle()
	for k in l:
		if absi(k - yo.piso()) < 2 or rivales(b).any(func(o): return o != yo and o.piso() == k):
			continue
		return torre.boca(k, _rng.randi() % 2)
	return Vector3.INF

func _poner(b, donde: Vector3) -> void:
	super._poner(b, donde)
	b.afuera = false
	b._oido = null

func rivales(b) -> Array:
	var r := []
	for o in gente:
		if o.vivo and not o.afuera and o.eq != b.eq:
			r.append(o)
	return r

func avisar(b, quien) -> void:
	if b.esc != null:
		b.esc.contacto(b, quien)

func foco(b) -> Vector3:
	if b.plan.has("mira"):
		return b.plan.mira
	if b.blanco != null and b.perdido_t < 8.0:
		return b.ult
	return b.pos() + b.a.aim_world().rotated(Vector3.UP, _rng.randf_range(-1.2, 1.2)) * 5.0

func descubrio(b, quien) -> void:
	if quien == yo:
		descubierto.emit(b)

## Un rival cayó cerca de otro: a veces va a revisarle los bolsillos; el que sabe esperar primero se queda vigilando el cuerpo, por si alguien viene a los tiros.
func cayo_cerca(b, quien) -> void:
	if _rng.randf() < b.q.espera * 0.55 and b.pos().distance_to(quien.pos()) < 16.0 and absf(b.pos().y - quien.pos().y) < 1.0:
		b._acechar(quien.pos(), _rng.randf_range(6.0, 11.0) + b.q.espera * 8.0)
		return
	if _rng.randf() < b.q.codicia * 0.8:
		for c in botin.sueltos:
			if c.t == "cuerpo" and c.n == quien.nombre and not c.hecho:
				b.plan = {"t": "mueble", "c": c, "pos": c.inst.xf * Vector3.ZERO + Vector3(c.p.x - c.inst.xf.origin.x, 0, c.p.z - c.inst.xf.origin.z), "hasta": transcurrido + 25.0}

# ------------------------------------------------------------------------------------------------ oír

func _ruido(donde: Vector3, fuerza: float, quien) -> void:
	var eq := (quien as Actor).team if quien is Actor else 0
	for o in gente:
		if o != yo and o.vivo and not o.afuera and o.a != quien and o.eq != eq:
			o.oir_de(donde, fuerza, quien)
	if yo != null and yo.a == quien and fuerza >= 6.0:
		director.se_oyo(donde, fuerza)
	if yo != null and yo.a != quien:
		_oye_el_jugador(donde, fuerza, "tiro" if fuerza > 28.0 else ("puerta" if fuerza >= 9.0 and not (quien is Actor and absf(quien.noise_level - fuerza) < 0.01) else "paso"), quien)

## Lo que el jugador alcanza a oír: el HUD marca de qué lado y si es arriba o abajo.
func _oye_el_jugador(donde: Vector3, fuerza: float, tipo: String, quien = null) -> void:
	var p: Vector3 = yo.pos()
	var ef: float = Vector2(donde.x - p.x, donde.z - p.z).length() + torre.losas(donde, p) * 5.0
	var oi: float = fuerza * [1.0, 1.25, 1.6][clampi(EQUIPO.oye, 0, 2)] * yo.a.mej.oye()      # los auriculares levantan lo que casi no se oye
	if ef < oi and ef > 1.0:
		if quien is Actor:
			ESP.oyo(yo.a, donde, quien)
		ruido.emit(donde, 1.0 - ef / oi, tipo)

## Pasos de los que no están animados pero sí cerca (otro piso, detrás de una pared): se oyen igual.
func paso_lejos(b, d: float, prisa: float) -> void:
	b.set_meta("paso", float(b.get_meta("paso", 0.0)) + d)
	if float(b.get_meta("paso")) < 0.85:
		return
	b.set_meta("paso", 0.0)
	var f: float = lerpf(3.0, 14.0, clampf((prisa - 0.35) / 0.65, 0.0, 1.0)) * b.a.mej.ruido()
	var p: Vector3 = b.pos()
	for o in gente:
		if o != yo and o != b and o.vivo and not o.afuera and o.eq != b.eq and absf(o.pos().y - p.y) < 4.5:
			o.oir_de(p, f, b.a)
	if absf(p.y - yo.pos().y) < 4.5 and p.distance_to(yo.pos()) < 16.0:
		b.a.sonar_paso(f, prisa)
		_oye_el_jugador(p, f, "paso", b.a)

func suena_mueble(c: Dictionary, a, b) -> void:
	if b == yo and not c.t in ["cuerpo", "suelo"]:
		director.abriste(c.p)
	var mu: Dictionary = botin.mueble(c.t)
	var s := str(mu.son)
	var r := float(mu.get("ruido", 7.5))                          # forzar un cajero o romper una vitrina se oye de lejos
	NoiseBus.emit_noise(c.p, r, a)
	if (c.p as Vector3).distance_to(yo.pos()) < maxf(18.0, r) and absf(c.p.y - yo.pos().y) < 5.0:
		ESPACIO.sonar(s, c.p, -3.0 if b == yo else 0.0, _rng.randf_range(0.94, 1.06), 0.0, a)

func abre_lejos(b, v: Dictionary) -> void:
	if v.has("llave") and not v.abierta:
		torre.abrio_llave.emit(str(v.llave), b.a)
	var n = torre.nodo_puerta(v)
	if n != null:
		n.locked = false
		n.swing(b.a, false)
	v.abierta = true
	if n == null:
		NoiseBus.emit_noise(v.p + Vector3.UP, 10.0, b.a)

func apagar_cerca(b) -> void:
	var s = torre.inst_en(b.pos())
	for l in s.llaves:
		if Vector2(l.c.x - b.pos().x, l.c.z - b.pos().z).length() < 6.0 and s.on[l.amb] == 1 and torre.ambiente(b.pos())[1] == l.amb:
			torre.llave_luz(s, l.amb, b.a)
			if (l.c as Vector3).distance_to(yo.pos()) < 16.0:
				ESPACIO.sonar("nf_llave_luz", l.c, -4.0, 1.0, 3.0, b.a)
			return

# ------------------------------------------------------------------------------------------------ botín

func _medir_interes() -> void:
	for t in BOTIN.tabla().muebles:
		var mu: Dictionary = BOTIN.tabla().muebles[t]
		var s := 0.0
		var w := 0.0
		for e in mu.l:
			w += float(e[1])
			var id := str(e[0])
			var v := 0.0
			match id:
				"": v = 0.0
				"ARMA": v = 700.0
				"PISTOLA": v = 200.0
				"MUN", "MUNP": v = 40.0
				"PIEZA": v = 400.0
				"EQUIPO": v = 450.0
				_: v = float(BOTIN.valor_de(id)) * (float(e[2]) + float(e[3])) * 0.5
			s += float(e[1]) * v
		_interes[t] = clampf(sqrt(s / maxf(w, 1.0) * (float(mu.r[0]) + float(mu.r[1])) * 0.5) * 0.45, 0.5, 16.0)

func interes(t: String) -> float:
	return float(_interes.get(t, 2.0))

## En qué piso está el búnker: la planta baja de la torre vieja, el subsuelo de MERIDIANO.
func piso_del_bunker() -> int:
	for s in torre.insts:
		if s.tipo == "base" or BOTIN.llave_de(s) == "tarjeta_bunker":
			return s.piso
	return 0

func mueble_con_llave(k: int, b) -> Variant:
	var mejor = null
	var md := 1e9
	for s in torre.planta(k):
		for c in s.botines:
			if not c.hecho and botin.en_llave(c) and (c.get("quien") == null or c.quien == b):
				var d: float = c.p.distance_to(b.pos()) + _rng.randf() * 3.0
				if d < md:
					md = d
					mejor = c
	return mejor

## El jugador apretó USAR en un mueble o un cuerpo.
func revisar(c: Dictionary) -> void:
	if c == null or yo.a.busy():
		return
	if c.hecho:
		abrir_botin.emit(c)
		return
	var mu: Dictionary = botin.mueble(c.t)
	suena_mueble(c, yo.a, yo)
	RASTRO.anota("abre %s" % c.t)
	yo.a.loot(float(mu.s), func():
		botin.llenar(c)
		c.hecho = true
		revisados += 1
		encargos.revisado(c.t)
		if c.t == "entrega":
			_sin_valija(c)
		_pista(c)
		abrir_botin.emit(c)
		, "tapa" if not mu.pie and c.t != "cuerpo" else ("piso" if c.t == "suelo" else ""))

## Toma una cosa de lo revisado. modo: "" = lo lógico · "cambiar" = deja la que tiene en la mano · "mochila" = la guarda. Devuelve el texto para el aviso.
func tomar(c: Dictionary, i: int, modo := "") -> String:
	if i < 0 or i >= c.items.size():
		return ""
	var it: Array = c.items[i]
	var id := str(it[0])
	var p = yo.a
	var nom: String = RUI.nombre(id)
	match LLEVAR.tipo(id):
		"arma":
			var wid := id.substr(2).get_slice("+", 0)
			var lugar: String = LLEVAR.lugar_libre(p, wid) if modo != "mochila" else ""
			if lugar == "" and modo != "cambiar":
				if LLEVAR.guardar(p, id, 1) > 0:
					return "No entra: un arma larga ocupa 6 casillas" if not LLEVAR.es_pistola(wid) else "No entra en la mochila"
				c.items.remove_at(i)
				_tomado(c)
				return "%s, a la mochila" % nom
			var vieja: String = LLEVAR.empunar(p, lugar if lugar != "" else LLEVAR.lugar_a_cambiar(p, wid), id)
			c.items.remove_at(i)
			if vieja != "":
				c.items.append([vieja, 1])
			juego.vestir(p)
			_tomado(c)
			return nom
		"equipo":
			if modo == "mochila":
				if LLEVAR.guardar(p, LLEVAR.id_de(LLEVAR.de_suelta(it)), 1) > 0:
					return "No entra en la mochila"
				c.items.remove_at(i)
				_tomado(c)
				return "%s, a la mochila" % nom
			return _ponerse(c, i)
	var n := int(it[1])
	var queda: int = LLEVAR.guardar(p, id, n)
	if queda > 0 and CARG.fisico(id):
		return "No entra: hacé lugar en el chaleco o en la bolsa"
	if queda >= n and not CARG.fisico(id):
		return "No entra: hacé lugar en la mochila"
	if queda <= 0:
		c.items.remove_at(i)
	else:
		it[1] = queda
	if LLEVAR.tipo(id) == "llave":
		aviso.emit("TENÉS LA %s" % nom.to_upper(), Color(1.0, 0.8, 0.3))
		Sfx.play_ui("nf_tarjeta", -4.0)
		conocidas[id] = "la tenés vos"
	_tomado(c)
	return "%s%s" % [nom, "  ×%d" % (n - queda) if n - queda > 1 else ""]

func _tomado(c: Dictionary) -> void:
	botin.vaciar(c)
	_desnudar(c)

## Lo que le sacaste a un caído deja de verse en él: el arma que quedó tirada, el casco, el chaleco, la mochila (dueño 27/12/2026: «antes quedaba igual»).
func _desnudar(c: Dictionary) -> void:
	var w = c.get("de")
	var b = w.get_ref() if w is WeakRef else null
	if c.t != "cuerpo" or b == null or b.vivo or not is_instance_valid(b.a):
		return
	var hay: Array = c.items.map(func(q): return str(q[0]).get_slice("@", 0))
	var ar = b.a.get("_arma_caida")
	if ar != null and is_instance_valid(ar):
		var arma := ""
		for id in hay:
			if id.begins_with("w_"):
				arma = id
		if arma != str(c.get("arma", "")):                         # se llevó la que era, o dejó otra en su lugar
			c.arma = arma
			for h in ar.get_children():
				h.queue_free()
			if arma != "":
				ar.add_child(PZ.copia_de(arma.substr(2).get_slice("+", 0), PZ.de_id(arma)))
	if b.a.has_meta("equipo_visto"):
		var q: Dictionary = (b.a.get_meta("equipo_visto") as Dictionary).duplicate(true)
		var antes: int = q.piezas.size()
		for k in q.piezas.keys():
			var g := str(q.piezas[k].id)
			if not EQUIPO.es_fija(g) and g != "pack_1" and k in c.get("puesto", []) and not "eq_" + g in hay:
				q.piezas.erase(k)
		if q.piezas.size() != antes:
			b.a.set_meta("equipo_visto", q)
			EQUIPO.vestir(b.a, q, str(b.get_meta("tela", "")))

## Se pone un casco, un chaleco, una mochila…; lo que llevaba queda en el lugar, con lo que ya no entre.
func _ponerse(c: Dictionary, i: int) -> String:
	var it: Array = c.items[i]
	var q: Dictionary = LLEVAR.de_suelta(it)
	var p = yo.a
	var no: String = EQUIPO.choca(str(Gear.def(str(q.id)).kind), str(q.id), Profile.worn)
	if no != "":
		return no
	if not LLEVAR.entra_todo_con(p, q):
		return "Lo que llevás no entra en: %s" % str(Gear.def(str(q.id)).name)
	c.items.remove_at(i)
	var fuera := []
	var vieja = LLEVAR.vestir(p, q, fuera)
	if vieja is Dictionary:
		c.items.append(LLEVAR.suelta(vieja))
	c.items.append_array(fuera)
	ESPACIO.sonar("nf_mochila", p.global_position + Vector3.UP, -6.0, 1.0, 3.0, p)
	_tomado(c)
	return "Te pusiste: %s" % str(Gear.def(str(q.id)).name)

## ¿Es mejor que lo puesto? (para TOMAR TODO y para el cartel del botón)
static func mejora(it: Array) -> bool:
	var q: Dictionary = LLEVAR.de_suelta(it)
	var df := Gear.def(str(q.id))
	if EQUIPO.choca(str(df.kind), str(q.id), Profile.worn) != "":
		return false
	var v = Profile.worn.get(str(df.kind))
	if not (v is Dictionary):
		return true
	var va := Gear.def(str(v.id))
	if str(df.kind) in ["pack", "belt", "bolsa"]:
		return int(df.slots) > int(va.slots)
	return float(df.prot) * minf(float(q.dur) / 30.0, 1.0) > float(va.prot) * minf(float(v.dur) / 30.0, 1.0)

## Lleva todo lo que entra, primero lo que más vale por casilla. Las armas sólo si hay un lugar libre; el equipo, sólo si es mejor que lo puesto.
func tomar_todo(c: Dictionary) -> String:
	var l: Array = c.items.duplicate()
	l.sort_custom(func(x, y): return _por_casilla(x) > _por_casilla(y))
	var n := 0
	var no := ""
	for it in l:
		var i: int = c.items.find(it)
		var t: String = LLEVAR.tipo(str(it[0]))
		if i < 0 or (t == "cargador" and (int(it[1]) == 0 or not CARG.usa(yo.a, str(it[0])))) or (t == "arma" and LLEVAR.lugar_libre(yo.a, str(it[0]).substr(2).get_slice("+", 0)) == "") or (t == "equipo" and not mejora(it)):
			continue
		var antes: int = c.items.size()
		var tx := tomar(c, i)
		if c.items.size() < antes or tx.begins_with("Te pusiste"):
			n += 1
		else:
			no = tx
	return no if no != "" else ("" if n > 0 else "No hay nada que te convenga")
func _por_casilla(it: Array) -> float:
	var t := REJ.tam(str(it[0]))
	return 1e6 if LLEVAR.tipo(str(it[0])) in ["llave", "equipo", "arma"] else float(BOTIN.valor_de(str(it[0]))) * int(it[1]) / (t.x * t.y)

## Deja en el piso (o en el mueble abierto) lo de una casilla.
func tirar(id: String, n: int, c = null, kind := "", casilla := -1) -> void:
	var p = yo.a
	if kind != "":
		LLEVAR.sacar_casilla(p, kind, casilla)
	else:
		LLEVAR._restar(p, id, n)
	REJ.acomodar(p)
	if c != null:
		c.items.append([id, n])
		botin.vaciar(c)
	else:
		botin.soltar(p.global_position, [[id, n]])
	ESPACIO.sonar("nf_mochila", p.global_position + Vector3.UP * 0.4, -8.0, 1.0, 3.0, p)
func soltar_arma(lugar: String, c = null) -> void:
	var p = yo.a
	var id: String = LLEVAR.soltar(p, lugar)
	if id == "":
		return
	if c != null:
		c.items.append([id, 1])
		botin.vaciar(c)
	else:
		botin.soltar(p.global_position, [[id, 1]])
	REJ.acomodar(p)
	ESPACIO.sonar("nf_mochila", p.global_position + Vector3.UP * 0.4, -8.0, 1.0, 3.0, p)

## Montar o sacar una pieza lleva unos segundos con las manos ocupadas.
func pieza_en(lugar: String, pieza: String, poner: bool, listo: Callable, c = null) -> void:
	var p = yo.a
	if p.busy():
		return
	if c != null:                                                # directo del botín al arma: no hace falta lugar en la mochila
		var i: int = c.items.find_custom(func(q): return str(q[0]) == "pz_" + pieza)
		if i < 0:
			return
		c.items[i][1] = int(c.items[i][1]) - 1
		if int(c.items[i][1]) <= 0:
			c.items.remove_at(i)
		p.inventory.items["pz_" + pieza] = p.inventory.count("pz_" + pieza) + 1
		_tomado(c)
	ESPACIO.sonar("nf_pieza", p.global_position + Vector3.UP, -4.0, 1.0, 4.0, p)
	p.loot(1.6, func():
		var t: String = LLEVAR.montar(p, lugar, pieza) if poner else LLEVAR.desmontar(p, lugar, pieza)
		juego.hud.toast(t)
		ESPACIO.sonar("nf_pieza", p.global_position + Vector3.UP, -4.0, 1.1, 4.0, p)
		listo.call(), "")

## Sacarle una pieza a un arma encontrada: queda suelta al lado, para llevársela o ponerla en la propia.
func desarmar(c: Dictionary, i: int, pieza: String) -> String:
	if i < 0 or i >= c.items.size():
		return ""
	var id := str(c.items[i][0])
	var pz: Dictionary = PZ.de_id(id).duplicate()
	var ar := id.substr(2).get_slice("+", 0)
	if pieza == "carg":                                          # su cargador, con las balas que tenga
		var cg: Dictionary = LLEVAR._trae(id)
		pz.erase("carg")
		c.items[i][0] = PZ.id_arma(ar, pz)
		LLEVAR._dejo(str(c.items[i][0]), {})
		if cg.is_empty():
			return "No tiene cargador"
		c.items.append([str(cg.id), int(cg.n)])
		if str(c.get("arma", "")) == id:
			c.arma = "~"
		_desnudar(c)
		ESPACIO.sonar("nf_pieza", yo.a.global_position + Vector3.UP, -4.0, 1.0, 4.0, yo.a)
		return "%s: %d balas" % [CARG.nombre(str(cg.id)), int(cg.n)]
	pz.erase(str(PZ.ficha(pieza).s))
	var queda := PZ.limpias(ar, pz)
	c.items[i][0] = PZ.id_arma(ar, queda)
	c.items.append(["pz_" + pieza, 1])
	for z in PZ.puestas(pz):                                     # la segunda mira, si era la de arriba la que salió
		if not z in PZ.puestas(queda):
			c.items.append(["pz_" + str(z), 1])
	if str(c.get("arma", "")) == id:
		c.arma = "~"                                             # para que se rehaga la que quedó en el piso
	_desnudar(c)
	ESPACIO.sonar("nf_pieza", yo.a.global_position + Vector3.UP, -4.0, 1.0, 4.0, yo.a)
	return "%s: quedó suelta" % PZ.nombre(pieza)

## Meter las balas sueltas en los cargadores lleva su tiempo, con las manos ocupadas.
func cargar_balas(listo: Callable) -> void:
	var p = yo.a
	if p.busy():
		return
	var n: int = CARG.por_cargar(p)
	if n <= 0:
		juego.hud.toast("NO TENÉS CARGADORES CON LUGAR PARA ESAS BALAS")
		return
	ESPACIO.sonar("nf_pieza", p.global_position + Vector3.UP, -6.0, 1.2, 4.0, p)
	p.loot(clampf(0.8 + n * 0.05, 1.0, 5.0), func():
		var q: int = CARG.cargar_sueltas(p)
		REJ.acomodar(p)
		juego.hud.toast("%d BALAS CARGADAS" % q)
		ESPACIO.sonar("nf_pieza", p.global_position + Vector3.UP, -5.0, 1.1, 4.0, p)
		listo.call(), "")

## Un cargador (de la mochila o del botín) directo al arma. El que tenía puesto vuelve a tu equipo; si no entra, queda donde estaba el otro.
func cargador_en(lugar: String, id: String, n: int, c = null, kind := "", casilla := -1) -> String:
	var p = yo.a
	var w: Firearm = p.weapons.get(lugar)
	if w == null or not CARG.va_con(id, w.id):
		return "Ese cargador no va en esa arma"
	if c != null:
		for i in c.items.size():
			if str(c.items[i][0]) == id and int(c.items[i][1]) == n:
				c.items.remove_at(i)
				break
	elif kind != "":
		p.layout[kind][casilla] = null
	var sale: Array = CARG.poner(p, w, id, n)
	if not sale.is_empty() and not (int(sale[1]) == 0 and CARG._a_la_bolsa(p, {"id": sale[0], "n": 0})):
		if kind != "" and p.layout[kind][casilla] == null:
			p.layout[kind][casilla] = {"id": sale[0], "n": sale[1], "r": 0}
		elif not CARG.guardar(p, str(sale[0]), int(sale[1])) and c != null:
			c.items.append(sale)
	REJ.acomodar(p)
	if c != null:
		_tomado(c)
	ESPACIO.sonar("nf_pieza", p.global_position + Vector3.UP, -4.0, 0.9, 4.0, p)
	return "%s: %d balas puestas" % [str(w.stats.get("name", w.id)), w.mag]
func sacar_cargador(lugar: String) -> String:
	var p = yo.a
	var w: Firearm = p.weapons.get(lugar)
	var sale: Array = CARG.quitar(p, w) if w != null else []
	if sale.is_empty():
		return ""
	if not CARG.guardar(p, str(sale[0]), int(sale[1])):
		CARG.poner(p, w, str(sale[0]), int(sale[1]))
		return "No hay lugar para el cargador"
	REJ.acomodar(p)
	ESPACIO.sonar("nf_pieza", p.global_position + Vector3.UP, -4.0, 1.0, 4.0, p)
	return "Sacaste el cargador: %d balas" % int(sale[1])
## Sacarle las balas a un cargador (el de esa casilla, o el puesto si kind es ""): quedan sueltas y el cargador sigue ahí, vacío. Lleva un momento.
func vaciar_cargador(lugar: String, kind: String, casilla: int, listo: Callable) -> void:
	var p = yo.a
	var w = p.weapons.get(lugar) if kind == "" else null
	if p.busy() or (kind == "" and w == null):
		return
	var e = p.layout[kind][casilla] if kind != "" else null
	var n: int = w.mag if w != null else int(e.n) if e is Dictionary else 0
	if n <= 0:
		return
	ESPACIO.sonar("nf_pieza", p.global_position + Vector3.UP, -6.0, 1.2, 4.0, p)
	p.loot(clampf(0.6 + n * 0.03, 0.8, 3.0), func():
		if kind != "" and not is_same(p.layout[kind][casilla], e):      # lo moviste mientras tanto
			return
		var q: int = CARG.vaciar(p, kind, casilla, w)
		REJ.acomodar(p)
		juego.hud.toast("%d BALAS SUELTAS EN LA BOLSA" % q if q > 0 else "NO HAY LUGAR PARA LAS BALAS")
		ESPACIO.sonar("nf_pieza", p.global_position + Vector3.UP, -5.0, 1.1, 4.0, p)
		listo.call(), "")
## Pasar a otra clase de bala: se pone el cargador más lleno que tenga de ésas a mano, y el de antes ocupa su lugar.
func usar_bala(lugar: String, tipo: String) -> String:
	var p = yo.a
	var w: Firearm = p.weapons.get(lugar)
	var q := []
	for k in CARG.A_MANO:
		var arr: Array = p.layout[k]
		for i in arr.size():
			if arr[i] is Dictionary and CARG.base(str(arr[i].id)) == CARG.id_de(w.id, tipo) and int(arr[i].n) > (0 if q.is_empty() else int(p.layout[q[0]][q[1]].n)):
				q = [k, i]
	return "" if q.is_empty() else cargador_en(lugar, str(p.layout[q[0]][q[1]].id), int(p.layout[q[0]][q[1]].n), null, q[0], q[1])

## Lo que vale lo que juntaste (sin contar lo que trajiste para usar).
func valor_llevado() -> int:
	return LLEVAR.valor(yo.a, _armas_ini)

func _sin_valija(c: Dictionary) -> void:
	for k in conocidas.keys():
		if str(k) == "valija %d" % (sucesos.valijas.find(c) + 1):
			conocidas.erase(k)

## Las computadoras y los archivadores a veces dicen dónde quedó una tarjeta… o qué caja fuerte sigue cerrada un par de pisos más allá.
func _pista(c: Dictionary) -> void:
	if not c.t in ["computadora", "archivador", "servidor", "escritorio"] or _rng.randf() > (0.42 if c.t == "computadora" else 0.14):
		return
	if _rng.randf() < 0.7:
		for id in botin.tarjetas:
			if conocidas.has(id) or botin.tarjetas[id] == c or botin.tarjetas[id].hecho:
				continue
			var tx := _donde(botin.tarjetas[id])
			conocidas[id] = tx
			pista.emit("REGISTRO DE SEGURIDAD: %s → %s" % [str(Inventory.def(id).name), tx])
			return
	var k: int = yo.piso()
	var l := []
	for j in range(maxi(k - 2, 1), mini(k + 3, torre.plantas) + 1):
		if j != k:
			for s in torre.planta(j):
				for q in s.botines:
					if q.t == "caja_fuerte" and not q.hecho and not botin.en_llave(q) and not conocidas.values().has(_donde(q)):
						l.append(q)
	if l.is_empty():
		return
	var e: Dictionary = l[_rng.randi() % l.size()]
	conocidas["caja %d" % conocidas.size()] = _donde(e)
	pista.emit("CÁMARA DE SEGURIDAD: caja fuerte sin abrir → %s" % _donde(e))

func _donde(d: Dictionary) -> String:
	var a: int = d.inst.mod.ambiente(d.inst.inv * botin.frente(d))
	return "%s · %s" % [torre.etiqueta(d.inst, d.k), str(d.inst.mod.ambientes[a][6]) if a >= 0 else str(d.inst.mod.d.nombre)]

func _abrio_llave(llave: String, quien) -> void:
	var soy: bool = yo != null and quien == yo.a
	if sucesos != null and is_instance_valid(quien):
		sucesos.alarma(quien.global_position, 26.0, quien)
	if llave == "tarjeta_bunker":
		aviso.emit("ABRISTE EL BÚNKER" if soy else "ALGUIEN ABRIÓ EL BÚNKER", Color(1.0, 0.8, 0.3))
	elif soy:
		aviso.emit("BÓVEDA ABIERTA", Color(1.0, 0.8, 0.3))

# ------------------------------------------------------------------------------------------------ azotea

func radio() -> Vector3:
	return HELI.PISTA + Vector3(-7.6, (torre.plantas + 1) * torre.ALTO, 4.2)

func llamar_heli(b) -> void:
	if not heli.llamar():
		return
	ESPACIO.sonar("nf_radio", radio() + Vector3.UP, 0.0, 1.0, 26.0, b.a)
	aviso.emit("HELICÓPTERO EN CAMINO" if b == yo else "ALGUIEN LLAMÓ AL HELICÓPTERO", Color(1.0, 0.8, 0.3))

func quiere_heli(b) -> void:
	if heli.estado == "lejos" and b.pos().distance_to(radio()) < 14.0 and b.piso() == torre.plantas + 1 and tiempo > 45.0:
		b.set_meta("radio_t", float(b.get_meta("radio_t", _rng.randf_range(1.0, 6.0))) - 0.2)
		if float(b.get_meta("radio_t")) <= 0.0:
			llamar_heli(b)
			b.remove_meta("radio_t")

func punto_heli(b) -> Vector3:
	if heli.estado == "posado":
		var lado := -1.0 if (gente.find(b) % 2) == 0 else 1.0
		return heli.base() + Vector3(-1.2 + 0.9 * (gente.find(b) % 3), 0, lado * 2.1)
	return escondite_azotea(b)

func escondite_azotea(b) -> Vector3:
	if not _escondites.has(b):
		var c: Vector3 = heli.base()
		var mejor := radio()
		var mv := -1e9
		for _i in 14:
			var p: Vector3 = nav.azar_cerca(c + Vector3(_rng.randf_range(-12, 6), 0, _rng.randf_range(-10, 10)), 3.0)
			var d := p.distance_to(c)
			if absf(p.y - c.y) > 0.5 or d < 4.5:
				continue
			var v: float = nav.cobertura(nav.cerca(p), torre.boca(torre.plantas + 1, 0) - p) * 2.0 + nav.cobertura(nav.cerca(p), torre.boca(torre.plantas + 1, 1) - p) * 2.0 - absf(d - 8.0) * 0.3 + _rng.randf() * 2.0
			for o in _escondites.values():
				if o.distance_to(p) < 2.0:
					v -= 5.0
			if v > mv:
				mv = v
				mejor = p
		_escondites[b] = mejor
	return _escondites[b]

func _heli_cambio(e: String) -> void:
	match e:
		"posado":
			aviso.emit("EL HELICÓPTERO ESTÁ EN LA AZOTEA" if not heli.ultimo else "ÚLTIMO HELICÓPTERO: YA", Color(0.5, 0.95, 0.6))
		"se_va":
			bordo.clear()
			if tiempo > 60.0:
				aviso.emit("EL HELICÓPTERO SE FUE", Color(0.85, 0.88, 0.9))

func _subir(dt: float) -> void:
	if heli.estado != "posado":
		return
	for b in gente:
		if not b.vivo or b.afuera:
			continue
		if b.pos().distance_to(heli.base()) < HELI.RADIO and (b == yo or b.plan.get("t", "") == "bordo") and not b.a.is_dead():
			bordo[b] = float(bordo.get(b, 0.0)) + dt
			if bordo[b] >= 4.5:
				_extraer(b)
				return
		else:
			bordo.erase(b)

func _extraer(b) -> void:
	bordo.erase(b)
	b.extrajo = true
	RIV.aprende(b.a.mej.esp, 0.1)
	b.set_meta("fin_t", transcurrido)
	extraidos.append(b.nombre)
	if b == yo:
		_fin_inc("extraido")
		return
	aviso.emit("%s SE EXTRAJO CON $ %s" % [b.nombre.to_upper(), _miles(b.valor())], Color(0.75, 0.8, 0.85))
	director.salio(b)
	_afuera(b)

static func _miles(n: int) -> String:
	var s := str(absi(n))
	var r := ""
	while s.length() > 3:
		r = "." + s.right(3) + r
		s = s.left(-3)
	return ("-" if n < 0 else "") + s + r

# ------------------------------------------------------------------------------------------------ bajas

func _murio(b, info: Dictionary) -> void:
	if not b.vivo:
		return
	b.vivo = false
	b.muertes += 1
	_dejar_cuerpo(b)
	if b.esc != null:
		b.esc.cayo(b)
	var por = _de(info.get("shooter"))
	var cabeza := str(info.get("zone", "")) == "head"
	if por != null and por != b:
		por.bajas += 1
		por.cabezas += 1 if cabeza else 0
		if por == yo:
			encargos.bajo(yo.a.weapon().id if yo.a.weapon() != null else "", cabeza, b.pos().distance_to(yo.pos()))
	DATOS.cayo(yo, b, por, info)
	director.cayo(b, por, cabeza)
	baja.emit(por, b, cabeza)
	b.set_meta("cuerpo_t", 45.0)

func baja_lejos(b, por) -> void:
	b.vivo = false
	b.muertes += 1
	if por != null:                                               # (se desangró de algo que le hicieron cuando tenía cuerpo)
		por.bajas += 1
	_dejar_cuerpo(b)
	if b.esc != null:
		b.esc.cayo(b)
	director.cayo(b, por, false)
	b.activo = false
	b.a.visible = false
	b.a.process_mode = Node.PROCESS_MODE_DISABLED
	b.set_meta("tirado", b.pos())
	b.a.global_position.y -= 400.0
	if absf(b.get_meta("tirado").y - yo.pos().y) < 9.0:
		baja.emit(por, b, false)

## El caído deja todo: su arma, lo que juntó, vendas y granadas.
func _dejar_cuerpo(b) -> void:
	var it := [[PZ.id_arma(b.arma, b.piezas), 1]]
	it.append_array(b.bolsa)
	if b.meds > 0:
		for _i in b.meds:                                        # cada uno lleva lo suyo: vendas, y de vez en cuando algo mejor
			var x := _rng.randf()
			var que := "bandage" if x < 0.5 else ("torniquete" if x < 0.68 else ("analgesico" if x < 0.82 else ("medkit" if x < 0.94 else "inj_life")))
			var ya := it.filter(func(q): return q[0] == que)
			if ya.is_empty():
				it.append([que, 1])
			else:
				ya[0][1] += 1
	for g in [["g_frag", b.gran], ["g_smoke", b.humo], ["g_stun", b.aturd]]:
		if int(g[1]) > 0:
			it.append([g[0], mini(int(g[1]), 2)])
	var cg: String = CARG.id_de(b.arma, b.bala, CARG.letra_pz(b.piezas))      # sus cargadores, como le quedaron: alguno lleno, alguno a medias
	if CARG.fisico(cg):
		var cap: int = CARG.cabe(cg)
		for j in _rng.randi_range(1, 3):
			it.append([cg, cap if j == 0 and _rng.randf() < 0.7 else _rng.randi_range(0, cap)])
	var k: String = "ammo_%s_%s" % [BOTIN.calibre(b.arma), b.bala]
	if Inventory.defs().has(k) and (not CARG.fisico(cg) or _rng.randf() < 0.35):
		it.append([k, 1])
	if b.has_meta("equipo") and not sin_premio:                  # lo que llevaba puesto, con el desgaste que tenga
		var q: Dictionary = b.get_meta("equipo")
		for g in [q.helmet, q.vest, q.pack, q.belt] + q.extra:
			if g != null and float(g.dur) >= float(Gear.def(str(g.id)).dur) * 0.1 and not EQUIPO.es_fija(str(g.id)) and str(g.id) != "pack_1":
				it.append(LLEVAR.suelta(g))
	b._soltar_mueble()
	b.set_meta("fin_t", transcurrido)
	b.bolsa = []
	var cu: Dictionary = botin.cuerpo(b.pos(), b.nombre, it)
	cu["de"] = weakref(b)
	cu["arma"] = str(it[0][0])
	cu["puesto"] = ["helmet", "vest", "pack", "belt", "bolsa", "ingle", "cara", "ojos", "oidos", "noche", "guilli", "cuello"].filter(func(l): return it.any(func(q): return str(q[0]).begins_with("eq_") and str(Gear.def(str(q[0]).substr(3).get_slice("@", 0)).get("kind", "")) == l))

func murio_jugador(info: Dictionary) -> void:
	if fin:
		return
	yo.vivo = false
	yo.muertes += 1
	var por = _de(info.get("shooter"))
	if por == null and str(info.get("type", "")) == "bleed":       # te desangraste: fue el último que te pegó
		for q in golpes:
			if q.quien != null and is_instance_valid(q.quien):
				por = _de(q.quien)
	if por == yo:
		por = null
	informe = INFORME.armar(golpes, yo.a, info, por, transcurrido)
	if por != null:
		por.bajas += 1
	director.cayo(yo, por, str(info.get("zone", "")) == "head")
	baja.emit(por, yo, str(info.get("zone", "")) == "head")
	get_tree().create_timer(3.2, true, false, true).timeout.connect(func(): _fin_inc("muerto", por))

# ------------------------------------------------------------------------------------------------ cuadro a cuadro

func _process(dt: float) -> void:
	if fin or yo == null:
		return
	transcurrido += dt
	if yo.a.current != _en_mano:                               # dos armas del mismo cargador: los usa la que tenés en la mano
		_en_mano = yo.a.current
		LLEVAR.repartir(yo.a)
	for b in gente:
		if b == yo:
			continue
		if b.afuera:
			if b.entra_t > 0.0 and not b.extrajo and transcurrido > b.entra_t and tiempo > 150.0:
				_entrar(b)
	director.simular(dt)
	_lod(dt)
	_subir(dt)
	encargos.tic(dt)
	tiempo = maxf(tiempo - dt, 0.0)
	if not heli.ultimo and tiempo < ULTIMO_S and heli.estado == "lejos":
		heli.ultimo = true
		heli.llamar()
		aviso.emit("VIENE EL ÚLTIMO HELICÓPTERO", Color(1.0, 0.55, 0.35))
	if sucesos == null:
		sucesos = SUCESOS.new(self, dia, _rng.randi())
	sucesos.tic(dt)
	director.tic(dt)
	if tiempo <= 0.0 and yo.vivo:
		yo.vivo = false
		_fin_inc("perdido")
	_seg += dt
	if _seg >= 1.0:
		_seg = 0.0
		_relevos()
		for b in gente:                                         # cuerpos que ya nadie mira: se retiran (lo que llevaban queda en el piso para revisar)
			if b != yo and not b.vivo and not b.afuera and b.a.visible:
				b.set_meta("cuerpo_t", float(b.get_meta("cuerpo_t", 0.0)) - 1.0)
				if absf(b.pos().y - yo.pos().y) > 5.0 or (float(b.get_meta("cuerpo_t")) < 0.0 and not _a_la_vista(b.pos() + Vector3(0, 0.4, 0)) and b.pos().distance_to(yo.pos()) > 14.0):
					b.a.visible = false
					b.a.process_mode = Node.PROCESS_MODE_DISABLED

func _cambio_piso(k: int) -> void:
	botin.ver_piso(k)
	for b in gente:                                            # los que quedaron en un piso que se desarmó siguen con cuentas
		if b != yo and b.activo and b.vivo and not torre.listo_en(b.pos()):
			_dormir(b)

func _dormir(b) -> void:
	b.activo = false
	b.a.visible = false
	b.a.process_mode = Node.PROCESS_MODE_DISABLED
	director.saltos += 1
	director.simula(b, false)

func _lod(dt: float) -> void:
	_lod_t -= dt
	if _lod_t > 0.0:
		return
	_lod_t = 0.2
	var pj: Vector3 = yo.a.global_position
	var mio: int = torre.piso_en(pj)
	director.al_dia(mio)
	var l := []
	for b in gente:
		if b == yo or not b.vivo or b.afuera:
			continue
		if not b.activo and b.a.process_mode != Node.PROCESS_MODE_DISABLED:
			_dormir(b)
		var k: int = b.piso()
		if absi(k - mio) > 1 or not torre.listo_en(b.pos()):
			if b.activo:
				_dormir(b)
			continue
		var p: Vector3 = b.pos()
		var d: float = Vector2(p.x - pj.x, p.z - pj.z).length() + torre.losas(b.pos(), pj) * 5.0
		var ojos: bool = torre.losas(b.pos(), pj) == 0 and (_a_la_vista(b.pecho()) or _a_la_vista(b.ojo()) or bool(b.a.get_meta("asoma", false)))
		if d < ACTIVA_M or ojos or (b.blanco == yo and b.ve) or (b.activo and d < ACTIVA_M + 4.0):
			l.append([d - (200.0 if ojos else 0.0), b])
		elif b.activo:
			_dormir(b)
	l.sort_custom(func(x, y): return x[0] < y[0])
	for i in l.size():
		var b = l[i][1]
		var on := i < MAX_ACTIVOS
		if on and not b.activo:
			b.activo = true
			b.a.process_mode = Node.PROCESS_MODE_INHERIT
			b.a.global_position.y = torre.altura(b.pos().x, b.pos().z, b.pos().y) + 0.02
			director.saltos += 1
			b.desperto()
		elif not on and b.activo:
			_dormir(b)

# ------------------------------------------------------------------------------------------------ interfaz del jugador

signal pide_pisos(asc)
func menu_pisos(asc) -> void:
	pide_pisos.emit(asc)

# ------------------------------------------------------------------------------------------------ cierre

## result = extraido · muerto · perdido (se acabó el tiempo). Cobra o pierde, anota y avisa a la pantalla final.
func _fin_inc(res: String, por = null) -> void:
	if fin:
		return
	fin = true
	var p = yo.a
	var r := {"salida": salidas.como() if res == "extraido" and salidas != null else "", "res": res, "gano": res == "extraido", "mapa": "nightfall", "modo": "incursion", "contrato": contrato, "bajas": yo.bajas, "cabezas": yo.cabezas, "revisados": revisados,
		"segundos": int(transcurrido), "plantas": torre.plantas, "por": por.nombre if por != null else "", "arma": por.arma if por != null else "", "perso": por.perso if por != null else "",
		"botin": [], "valor": 0, "armas": [], "vendidas": [], "salvado": [], "perdido": [], "alijo": [], "cobro": 0, "lleno": false, "extraidos": extraidos,
		"xp": 0, "cr": 0, "niveles": [], "contratos": [], "encargos": [], "informe": informe, "prestado": 0.0,
		"trae": {}, "trae_valor": 0, "como": salidas.cual() if salidas != null else "heli", "grado": PLAN.grado(contrato)}
	director.cerrar()
	if por != null and por.id != "":
		r["rival"] = PAD.ficha(por.id).merged({"nivel": PAD.nivel(por.id), "kdr": PAD.kdr(por.id)})
	if sin_premio:
		termino.emit(r)
		return
	Profile.begin_batch()
	DATOS.sumar(modo, yo.bajas, 0 if res == "extraido" else 1, yo.cabezas, res == "extraido")
	if por != null and is_instance_valid(por.a):
		RIV.aprende(por.a.mej.esp, 0.35)
	if res == "extraido" and p.mej.esp == "carga":
		ESP.gana(p, 12.0 + clampf(valor_llevado() / 400.0, 0.0, 60.0))
	r["esp"] = DATOS.cierre(p)
	var antes := Profile.credits
	var presta: bool = PRESTADO.activo()
	if res == "extraido":
		r.trae = p.inventory.items.duplicate()
		r.trae_valor = valor_llevado()
	if presta:                                                 # nada de esto era tuyo: ni se pierde ni se guarda; de lo que trajiste te queda una parte, en plata
		r.prestado = PRESTADO.parte()
		if res == "extraido":
			_repartir_prestado(p, r)
			r.valor = r.cobro
			RIV.extrajo(yo.bajas)
		else:
			RIV.murio(por.perso if por != null else "")
	elif res == "extraido":
		LLEVAR.volver(p, r, _armas_ini)
		REFUGIO.arreglar_al_volver()
		r.valor = r.botin.reduce(func(t, x): return t + int(x[2]), 0) + r.alijo.reduce(func(t, x): return t + int(x[2]), 0)
		r.encargos = encargos.cerrar(r)                             # primero los encargos; lo que sobra, al comprador del día
		var pe := DIA.entregar(r.botin + r.alijo)                     # el comprador del día paga de más
		pedidos = int(pe[0])
		r.pedido = pe
		if int(pe[0]) > 0:
			Profile.credits += int(pe[1])
		RIV.extrajo(yo.bajas)
	else:
		LLEVAR.caer(p, r)
		RIV.murio(por.perso if por != null else "")
	if presta or res != "extraido":
		r.encargos = encargos.cerrar(r)
	Profile.end_raid(res)
	PRESTADO.sacar()
	var inf := Progression.record({"mode": "extraccion", "result": "extraido" if res == "extraido" else "muerto", "kills": yo.bajas, "loot": int(r.valor), "map": "nightfall"})
	Profile.save()
	Profile.end_batch()
	Profile.changed.emit()
	r.xp = int(inf.xp)
	r.niveles = inf.levels
	var xe: int = r.encargos.reduce(func(t, q): return t + int(q.xp), 0)
	if xe > 0:
		r.xp += xe
		r.niveles = r.niveles + Progression.add_xp(xe)
		Profile.save()
	r.contratos = inf.contracts
	var veces := float(mundo.evento.get("xp", 1.0)) if mundo.get("evento") is Dictionary else 1.0
	if veces > 1.0:                                              # el evento: sólo sobre lo que hiciste adentro, no sobre los contratos
		var de_aca := int((int(inf.xp) - r.contratos.reduce(func(t, q): return t + int(q.xp), 0)) * (veces - 1.0))
		r.xp += de_aca
		r.niveles = r.niveles + Progression.add_xp(de_aca)
		Profile.save()
	r.cr = Profile.credits - antes
	if not mundo.is_empty():
		Online.cerrar({"res": "extraido" if res == "extraido" else "muerto", "bajas": yo.bajas, "valor": int(r.valor), "secs": int(transcurrido), "pedido": pedidos, "gente": director.parte()})
	termino.emit(r)

## Con equipo prestado: todo lo que juntaste se vende en el acto y el armero se queda con su parte.
func _repartir_prestado(p, r: Dictionary) -> void:
	for id in p.inventory.items:
		var s := str(id)
		var n := int(p.inventory.items[id])
		var v := 0
		if LLEVAR.tipo(s) in ["componente", "especial", "moneda", "pieza", "equipo"]:
			v = int(REJ.def(s).get("value", 0)) * n
		elif s.begins_with("w_"):
			v = LLEVAR.valor_arma(s) * n
		if v > 0 or s.begins_with("enc_"):
			r.botin.append([s, n, int(v * float(r.prestado))])
	for k in p.weapons:
		var w: Firearm = p.weapons[k]
		if not w.id in _armas_ini:
			r.botin.append([PZ.id_arma(w.id, PZ.de(w)), 1, int(LLEVAR.valor_arma(PZ.id_arma(w.id, PZ.de(w))) * float(r.prestado))])
	r.cobro = r.botin.reduce(func(t, x): return t + int(x[2]), 0)
	Profile.credits += int(r.cobro)
	r.encargos = []
