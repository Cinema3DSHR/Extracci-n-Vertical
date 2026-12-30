extends RefCounted
## EL DÍA EN NIGHTFALL (dueño 24/12/2026: «objetos valiosos, cajas, dinero… objetos al azar puestos por Supabase»). Cada día la torre amanece distinta: qué abunda,
## cuántas valijas caen, si los ascensores andan, y un PEDIDO: un comprador que paga de más por algo puntual. Lo decide el servidor (función `nightfall_dia`,
## supabase/migrations/20261225000000_nightfall_dia.sql); sin red, sin cuenta o con el servidor dormido sale de la fecha y es el mismo para todos.
## Se guarda en user://nightfall_dia.json. Sin class_name (paquete de código).

const RUTA := "user://nightfall_dia.json"
## peso: cuánto más sale cada cosa · valijas: entregas de la partida · cortes: apagones · mult: botín general · ascensor: parte de la partida en que no andan
const DIAS := [
	{"id": "cobro", "n": "DÍA DE COBRO", "t": "Hay efectivo en todos los cajones.", "peso": {"cash": 2.2, "billetera": 2.0}},
	{"id": "mudanza", "n": "MUDANZA", "t": "Salen más valijas que nunca. Todos las van a querer.", "valijas": 4},
	{"id": "apagon", "n": "APAGÓN", "t": "Media torre a oscuras y dos cortes de luz. Más botín para el que se anima.", "oscuro": 0.35, "cortes": 2, "mult": 1.2},
	{"id": "armeria", "n": "ARMERÍA DE PASO", "t": "Alguien guardó armas y piezas en los pisos.", "peso": {"ARMA": 2.4, "PIEZA": 2.4, "PISTOLA": 1.8, "EQUIPO": 1.6, "MUNP": 1.8}},
	{"id": "subasta", "n": "NOCHE DE SUBASTA", "t": "Cuadros, relojes y joyas esperando comprador.", "peso": {"cuadro": 2.6, "joyas": 2.4, "reloj": 2.0, "camara": 2.0}},
	{"id": "oro", "n": "ENTRÓ ORO", "t": "El banco no llegó a guardarlo todo.", "peso": {"oro_monedas": 2.4, "oro_lingote": 2.4}},
	{"id": "ascensores", "n": "ASCENSORES EN REPARACIÓN", "t": "La primera mitad, todo por la escalera. Más botín arriba.", "ascensor": 0.5, "mult": 1.15},
	{"id": "datos", "n": "FUGA DE DATOS", "t": "Discos, servidores y papeles valen el viaje.", "peso": {"hard_drive": 2.2, "usb_drive": 2.0, "documentos": 2.0, "servidor_nucleo": 3.0, "notebook": 1.8}},
	{"id": "clinica", "n": "INSUMOS MÉDICOS", "t": "Llegó un cargamento a la torre: curación y muestras.", "peso": {"medkit": 2.0, "surgical_kit": 2.4, "muestra": 3.0, "inj_life": 1.8, "inj_stamina": 1.8, "inj_adrenaline": 1.8}},
	{"id": "buscados", "n": "CAZARRECOMPENSAS", "t": "Se corre la voz antes: te buscan con menos encima. Los que caen llevan más.", "voz": 0.6, "bolsas": 1.6}]
## Lo que puede pedir el comprador: [qué, cuántos, cuánto paga (veces su valor)]
const PEDIDOS := [["cuadro", 1, 2.2], ["reloj", 3, 2.0], ["joyas", 1, 2.0], ["documentos", 3, 2.2], ["hard_drive", 2, 2.2], ["oro_lingote", 1, 1.6], ["muestra", 1, 2.4], ["servidor_nucleo", 1, 2.0],
	["maletin", 1, 1.5], ["camara", 2, 2.5], ["notebook", 2, 2.2], ["billetera", 1, 2.0], ["placa_video", 1, 2.2], ["whisky", 3, 3.0], ["prototipo", 1, 1.5]]

## EL LUGAR DEL DÍA (dueño 30/12/2026: «hoy equipo negro… en el casino, por ejemplo, o planta tanto»): qué clase de equipo hay HOY y en qué parte del edificio. Es cierto
## siempre: está escondido en los muebles de ese lugar (botin.gd › destacar). `de`: lo que puede ser, y eso con cuenta lo pone el servidor (nivel 5 para arriba); sin `de`, lo arma el juego.
const LUGARES := [
	{"id": "negro", "n": "EQUIPO NEGRO", "t": "Hay una pieza de clase NEGRA escondida en un mueble.", "nv": 6, "k": 1, "de": ["eq_helmet_8", "eq_vest_6", "eq_cuello_3", "eq_cara_7", "eq_pack_8", "pz_negra"]},
	{"id": "nivel4", "n": "EQUIPO NIVEL 4", "t": "Cuatro piezas de protección nivel 4, repartidas en los muebles.", "nv": 4, "k": 4},
	{"id": "armas", "n": "FUSILES ARMADOS", "t": "Tres fusiles con piezas de las buenas.", "nv": 4, "k": 3},
	{"id": "piezas", "n": "PIEZAS NIVEL 5", "t": "Dos piezas de arma nivel 5 en algún cajón.", "nv": 5, "k": 2, "de": ["pz_mira_term", "pz_silenciador_q", "pz_kit_veil"]},
	{"id": "balas", "n": "MUNICIÓN PERFORANTE", "t": "Cinco lotes de balas perforantes, de las que atraviesan placas.", "nv": 4, "k": 5}]
const DONDE := ["t04_e", "t25_o", "banco", "t15_e", "t25_e", "t24_o", "subte", "electronica", "laboratorio", "cine", "super", "galeria_o", "t02_o", "t07_o", "t10_o", "t12_o", "t14_o", "t17_o", "t18_e", "t21_e"]
static var _sect := {}

## {id, n, t, nv, k, de, en: sector, donde: "CASINO", piso: "PISO 4"}
static func _lugar(id: String, en: String) -> Dictionary:
	var r := {}
	for q in LUGARES:
		if q.id == id:
			r = q.duplicate(true)
	if r.is_empty() or not en in DONDE:
		return {}
	if _sect.is_empty():
		for s in JSON.parse_string(FileAccess.get_file_as_string("res://data/mundo.json")).sectores:
			_sect[str(s.id)] = [str(s.nombre).get_slice(" · ", 0), int(s.nivel)]
	var nv: int = _sect[en][1]
	r.merge({"en": en, "donde": _sect[en][0], "piso": "PISO %d" % nv if nv > 0 else ("PLANTA BAJA" if nv == 0 else "SUBSUELO %d" % -nv)})
	return r

static var _d := {}

static func fecha() -> String:
	return Time.get_date_string_from_system(true)

static func _guardado() -> Dictionary:
	if _d.is_empty():
		var q = JSON.parse_string(FileAccess.get_file_as_string(RUTA)) if FileAccess.file_exists(RUTA) else null
		_d = q if q is Dictionary else {}
	if str(_d.get("dia", "")) != fecha():
		_d = {"dia": fecha(), "entregado": 0, "servidor": null}
	return _d

static func _guardar() -> void:
	var f := FileAccess.open(RUTA, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_d))

## El día de hoy: {id, n, t, peso, valijas, cortes, mult, oscuro, ascensor, voz, bolsas, pedido: [qué, cuántos, paga]}.
static func hoy() -> Dictionary:
	var g := _guardado()
	var h := absi(hash("nightfall " + fecha()))
	var r: Dictionary = DIAS[h % DIAS.size()].duplicate(true)
	r.pedido = PEDIDOS[(h / 97) % PEDIDOS.size()].duplicate()
	r.lugar = _lugar(LUGARES[(h / 11) % LUGARES.size()].id, DONDE[(h / 1013) % DONDE.size()])
	var s = g.get("servidor")
	if s is Dictionary:
		r = _del_servidor(s, r)
	r.merge({"peso": {}, "valijas": 0, "cortes": 1, "mult": 1.0, "oscuro": 0.0, "ascensor": 0.0, "voz": 1.0, "bolsas": 1.0})
	return r

## Lo que vino de afuera se acepta sólo dentro de límites sanos: un error de carga no rompe la economía.
static func _del_servidor(s: Dictionary, base: Dictionary) -> Dictionary:
	var r := base
	for q in DIAS:
		if q.id == str(s.get("id", "")):
			r = q.duplicate(true)
			r.pedido = base.pedido
			r.lugar = base.get("lugar", {})
	if s.get("lugar") is Array and s.lugar.size() == 2 and not _lugar(str(s.lugar[0]), str(s.lugar[1])).is_empty():
		r.lugar = _lugar(str(s.lugar[0]), str(s.lugar[1]))
	for k in ["n", "t"]:
		if s.get(k) is String and str(s[k]).strip_edges() != "":
			r[k] = str(s[k]).left(28 if k == "n" else 110)
	for q in [["valijas", 0.0, 6.0], ["cortes", 0.0, 3.0], ["mult", 0.8, 1.5], ["oscuro", 0.0, 0.5], ["ascensor", 0.0, 0.7], ["voz", 0.4, 2.0], ["bolsas", 0.8, 2.0]]:
		if s.get(q[0]) is float or s.get(q[0]) is int:
			r[q[0]] = clampf(float(s[q[0]]), q[1], q[2])
	if s.get("peso") is Dictionary:
		r.peso = {}
		for k in s.peso:
			if s.peso[k] is float or s.peso[k] is int:
				r.peso[str(k)] = clampf(float(s.peso[k]), 0.2, 4.0)
	var p = s.get("pedido")
	if p is Array and p.size() >= 3 and Inventory.defs().has(str(p[0])) and (p[1] is float or p[1] is int) and (p[2] is float or p[2] is int):
		r.pedido = [str(p[0]), clampi(int(p[1]), 1, 10), clampf(float(p[2]), 1.1, 3.0)]
	return r

## El día que mandó el servidor (systems/net/en_linea.gd lo pide al entrar). Sin conexión, el de la fecha.
static func del_mundo(d) -> void:
	if d is Dictionary and str(d.get("dia", "")) == fecha() and (_guardado().get("servidor") == null or _guardado().servidor != d):
		_guardado().servidor = d
		_guardar()

## El evento de una incursión, encima de lo que ya pasa ese día (los mismos límites).
static func con_evento(r: Dictionary, e) -> Dictionary:
	if not e is Dictionary:
		return r
	var o := r.duplicate(true)
	var x := _del_servidor(e, {"pedido": r.pedido})
	for k in x:
		if k == "peso":
			for p in x.peso:
				o.peso[p] = maxf(float(o.peso.get(p, 1.0)), float(x.peso[p]))
		elif not k in ["n", "t", "pedido", "lugar"]:
			o[k] = x[k]
	return o

# ------------------------------------------------------------------------------------------------ el pedido

## Cuántos faltan entregar hoy.
static func faltan() -> int:
	return maxi(int(hoy().pedido[1]) - int(_guardado().entregado), 0)

static func texto_pedido() -> String:
	var p: Array = hoy().pedido
	var f := faltan()
	if f == 0:
		return "Pedido entregado. Mañana hay otro."
	return "%s%s: pagan $ %s%s" % [str(Inventory.def(p[0]).name), " ×%d" % f if f > 1 else "", _miles(extra(p[0]) + int(Inventory.def(p[0]).get("value", 0))), " cada uno" if f > 1 else ""]

static func _miles(n: int) -> String:
	return "%d.%03d" % [n / 1000, n % 1000] if n >= 1000 else str(n)

## Lo que se paga de más por uno.
static func extra(id: String) -> int:
	return roundi(float(Inventory.def(id).get("value", 0)) * (float(hoy().pedido[2]) - 1.0) / 10.0) * 10

## Volvió con `cosas` [[id, n, …], …]: entrega lo que le pidieron. Devuelve [cuántos, cuánto de más].
static func entregar(cosas: Array) -> Array:
	var p: Array = hoy().pedido
	var n := 0
	for c in cosas:
		if str(c[0]) == str(p[0]):
			n += int(c[1])
	n = mini(n, faltan())
	if n > 0:
		_guardado().entregado = int(_guardado().entregado) + n
		_guardar()
	return [n, n * extra(str(p[0]))]
