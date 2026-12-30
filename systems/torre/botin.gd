extends RefCounted
## BOTÍN de la torre: qué hay en cada mueble (data/torre.json), dónde cayeron las tarjetas, qué deja un caído y lo que se suelta. Cada mueble se sortea
## recién cuando alguien lo abre; lo que se deja, queda. Los pisos altos y los contratos grandes traen mejores cosas.
## Lo usan igual el jugador y los bots. Sin class_name (paquete de código).

static var _tabla := {}
const EQUIPO := preload("res://systems/actor/equipo.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const LLEVAR := preload("res://systems/torre/llevar.gd")
const CARG := preload("res://systems/inventory/cargadores.gd")
var torre
var rng := RandomNumberGenerator.new()
var mult := 1.0
var sueltos: Array = []            ## cuerpos y cosas en el piso: mismas claves que un mueble {t, p, items, hecho, n, inst, nodo}
var municion: Array = []           ## calibres que sirven (los de las armas en juego): "556", "9x19"…
var tarjetas := {}                 ## id → mueble donde se escondió
var armas_por := {}
var lista = null                   ## con cuenta: lo mejor que hay hoy en el edificio lo dice el servidor [[id, cuántos], …] y nada más llega a ese nivel. null = sale al azar
var dia := {"peso": {}, "mult": 1.0}  ## qué abunda hoy (systems/modes/dia.gd)

static func tabla() -> Dictionary:
	if _tabla.is_empty():
		_tabla = JSON.parse_string(FileAccess.get_file_as_string("res://data/torre.json"))
	return _tabla

static func mueble(t: String) -> Dictionary:
	if t == "cuerpo":
		return {"n": "CUERPO", "s": 1.6, "pie": 0, "son": "nf_mochila"}
	if t == "suelo":
		return {"n": "EN EL PISO", "s": 0.4, "pie": 0, "son": "nf_mochila"}
	return tabla().muebles.get(t, tabla().muebles.cajon)

static func valor_de(id: String) -> int:
	if CARG.es(id):
		return 0
	if id.begins_with("w_"):
		return LLEVAR.valor_arma(id)
	if id.begins_with("eq_"):
		return int(float(Gear.def(id.substr(3).get_slice("@", 0)).get("price", 0)) * 0.4)
	return int(Inventory.def(id).get("value", 0))

static func valor(items: Array) -> int:
	var v := 0
	for it in items:
		v += valor_de(str(it[0])) * int(it[1])
	return v

func _init(t, semilla: int, k: float) -> void:
	torre = t
	mult = k
	rng.seed = semilla
	for id in Firearm.all_stats():
		var s: Dictionary = Firearm.all_stats()[id]
		if not Inventory.defs().has("w_" + str(id)):
			continue
		var c := str(s.get("class", s.get("cls", "rifle")))
		if not armas_por.has(c):
			armas_por[c] = []
		armas_por[c].append(str(id))

## 0 = planta baja … 1 = último piso.
func altura(s) -> float:
	return s.vale if s.vale >= 0.0 else clampf(float(s.piso) / maxf(torre.plantas, 1.0), 0.0, 1.0)

## Esconde las tarjetas lejos de lo que abren: la del búnker, bien arriba; la de una bóveda, en otro piso.
func esconder_tarjetas() -> void:
	if torre.insts.any(func(s): return s.tipo == "base"):
		_esconder("tarjeta_bunker", func(s): return s.piso > torre.plantas * 0.45 and s.piso <= torre.plantas)
	var visto := {}
	for s in torre.insts:                                          # MERIDIANO: el búnker está en el subsuelo y la bóveda grande en la planta baja; una tarjeta por cerradura
		var ll := llave_de(s)
		if ll == "" or visto.has(ll) or s.tipo == "base":
			continue
		visto[ll] = true
		var lejos := 16 if ll == "tarjeta_bunker" else 8
		_esconder(ll, func(o): return o.piso != s.piso and o.piso > 0 and o.piso <= torre.plantas and absi(o.piso - s.piso) <= lejos and llave_de(o) == "")

## La tarjeta que abre algún cuarto de ese pedazo ("" = ninguna).
static func llave_de(s) -> String:
	for v in s.mod.d.vivas:
		if str(v.get("llave", "")).begins_with("tarjeta_"):
			return str(v.llave)
	return ""

## Pone en su lugar lo que mandó el servidor: cajas fuertes, de armas y militares, bóvedas y joyas, también las que piden tarjeta.
func repartir(l: Array) -> void:
	lista = l
	var donde := []
	for s in torre.insts:
		for c in s.botines:
			if NEGRO_EN.has(c.t):
				donde.append(c)
	for x in l:
		if x is Array and x.size() > 2 and str(x[2]) == "L":      # lo del lugar del día va allá
			_deldia.append(str(x[0]))
			continue
		if donde.is_empty() or not x is Array or not (Inventory.defs().has(str(x[0])) or str(x[0]) == "pz_" + PZ.NEGRA):
			continue
		var c = donde[rng.randi() % donde.size()]
		donde.erase(c)
		_meter(c, str(x[0]))

func _meter(c: Dictionary, id: String) -> void:
	llenar(c)
	if id == "pz_" + PZ.NEGRA:                              # no es una pieza suelta: es un arma entera
		var w := arma(1.0)
		c.items.push_front([PZ.id_arma(w, PZ.limpias(w, {}).merged({"edicion": PZ.NEGRA}, true)), 1])
		return
	var g := id.substr(3)
	c.items.push_front([id, 1, roundf(float(Gear.def(g).get("dur", 0)) * rng.randf_range(0.7, 1.0)), EQUIPO.color_al_azar(rng)] if id.begins_with("eq_") else [id, 1])

## EL LUGAR DEL DÍA (systems/modes/dia.gd › LUGARES): lo prometido, en muebles distintos de ese sector y nunca detrás de una tarjeta.
var _deldia: Array = []            ## lo que mandó el servidor para ese lugar
var del_lugar: Array = []          ## los muebles elegidos (los mira la prueba)
func destacar(l: Dictionary) -> void:
	var s = torre._por.get(str(l.get("en", ""))) if torre.get("_por") != null else null
	if s == null:
		return
	var donde: Array = s.botines.filter(func(c): return (c.t in LLENOS or c.t in ESCONDITES) and not en_llave(c))
	if donde.size() < int(l.k) * 2:                                 # un lugar con pocos cajones: en cualquier mueble
		donde = s.botines.filter(func(c): return not c.t in ["tacho", "expendedora", "horno"] and not en_llave(c))
	var van: Array = _deldia
	if l.has("de") and lista == null:                              # sin cuenta: lo elige el juego
		van = []
		for i in int(l.k):
			van.append(l.de[rng.randi() % l.de.size()])
	elif not l.has("de"):
		van = range(int(l.k)).map(func(_i): return "")
	for id in van:
		if donde.is_empty():
			return
		var c = donde[rng.randi() % donde.size()]
		donde.erase(c)
		del_lugar.append(c)
		if str(id) != "":
			_meter(c, str(id))
			continue
		llenar(c)
		match str(l.id):
			"nivel4":
				var g: Array = equipos().filter(func(i): return int(Gear.def(i).lvl) == 4 and str(Gear.def(i).kind) in ["helmet", "vest", "cuello", "cara", "ingle"])
				_meter(c, "eq_" + str(g[rng.randi() % g.size()]))
			"armas":
				var w := ""
				var va := {}
				for _k in 14:                                       # la mejor armada de varias
					var o := arma(1.0)
					var pz: Dictionary = PZ.al_azar(o, 0.8, rng)
					for z in pz.keys():
						if int(PZ.ficha(str(pz[z])).get("tier", 1)) >= DE_LISTA:
							pz.erase(z)
					pz = PZ.limpias(o, pz)
					if w == "" or pz.size() > va.size():
						w = o
						va = pz
				c.items.push_front([PZ.id_arma(w, va), 1])
			"balas":
				var k := "ammo_%s_ap" % municion[rng.randi() % municion.size()] if not municion.is_empty() else ""
				c.items.push_front([k if Inventory.defs().has(k) else "ammo_556_ap", 2])

const ESCONDITES := ["escritorio", "comoda", "caja_fuerte", "archivador", "ropero", "casillero", "valija", "biblioteca", "computadora"]
func _esconder(id: String, sirve: Callable) -> void:
	var l := []
	for s in torre.insts:
		if sirve.call(s):
			for c in s.botines:
				if c.t in ESCONDITES and c.llave == "" and not en_llave(c):
					l.append(c)
	if l.is_empty():
		return
	var c = l[rng.randi() % l.size()]
	llenar(c)
	c.items.push_front([id, 1])
	tarjetas[id] = c

## ¿Está en un cuarto que sólo se abre con tarjeta?
func en_llave(c: Dictionary) -> bool:
	if not c.has("cerrado"):
		var a: int = c.inst.mod.ambiente(c.inst.inv * (c.p as Vector3))
		c.cerrado = c.llave != "" or (a >= 0 and str(c.inst.mod.ambientes[a][6]) in ["BÚNKER", "Búnker", "Bóveda"])
	return c.cerrado

## Con qué tarjeta se llega a ese mueble.
func tarjeta_de(c: Dictionary) -> String:
	if c.inst.tipo == "base":
		return "tarjeta_bunker"
	var ll := llave_de(c.inst)
	return ll if ll != "" else "tarjeta_boveda"

const LLENOS := ["caja_fuerte", "caja_armas", "caja_municion", "caja_militar", "caja_seguridad", "oro", "dinero", "arte", "joyas", "cajero", "boveda", "entrega", "cuerpo", "suelo"]      ## éstos siempre traen algo
func llenar(c: Dictionary) -> Array:
	if c.items is Array:
		return c.items
	var m := mueble(c.t)
	var out := []
	var al: float = altura(c.inst)
	if en_llave(c) and not c.inst.has_meta("premio"):            # primer mueble que se abre adentro: el premio gordo
		c.inst.set_meta("premio", true)
		for p in tabla().premio["bunker" if tarjeta_de(c) == "tarjeta_bunker" else "boveda"]:
			if p[0] == "PIEZA*":
				var buenas := ["mira_term", "mira_noct", "silenciador", "canon_pesado", "silenciador_q", "freno_t"].filter(func(i): return lista == null or int(PZ.ficha(i).tier) < DE_LISTA)
				out.append(["pz_" + buenas[rng.randi() % buenas.size()], 1])
			else:
				out.append([p[0], maxi(int(round(p[1] * mult * rng.randf_range(0.8, 1.2))), 1)])
	var total := 0.0
	var ps := []
	for e in m.l:
		var w: float = (float(e[1]) + (float(e[4]) * al if e.size() > 4 else 0.0) * mult) * float(dia.peso.get(e[0], 1.0))
		ps.append(w)
		total += w
	if out.is_empty() and rng.randf() > float(c.inst.mod.d.get("lleno", 1.0)) and not c.t in LLENOS and not c.inst.has_meta("premio"):      # la torre amueblada tiene el doble de cajones, no el doble de botín
		c.items = []
		return c.items
	_comun = not NEGRO_EN.has(c.t)
	var n := rng.randi_range(int(m.r[0]), int(m.r[1])) + (1 if rng.randf() < (mult * float(dia.mult) - 1.0) * 0.3 + (float(dia.mult) - 1.0) else 0)
	for _i in n:
		var x := rng.randf() * total
		for j in ps.size():
			x -= ps[j]
			if x <= 0.0:
				var e: Array = m.l[j]
				_sumar(out, str(e[0]), rng.randi_range(int(e[2]), int(e[3])), al)
				break
	_comun = false
	if lista == null and rng.randf() < float(NEGRO_EN.get(c.t, 0.0)) * mult + (0.14 if c.inst.get_meta("premio", false) and not c.inst.has_meta("negro") else 0.0):
		out.push_front(negro(al))
	if c.inst.has_meta("premio"):
		c.inst.set_meta("negro", true)                           # la chance grande es una sola por sala cerrada
	c.items = out
	return out

## De 0 a 1: qué tan bueno puede ser lo que aparece acá (piso alto y contrato difícil).
## En un cajón cualquiera, bastante menos (dueño 30/12/2026: «en vez de meter mucho equipo premium, hay que regular eso»): lo bueno lo llevan los rivales, está en las
## cajas de armas, fuertes y bóvedas, y en el lugar del día.
var _comun := false
func suerte(al: float) -> float:
	return clampf(al * 0.45 + (mult - 1.0) * 0.36, 0.0, 1.0) * (0.35 if _comun else 1.0)

func _sumar(out: Array, id: String, n: int, al: float) -> void:
	match id:
		"": return
		"ARMA", "PISTOLA":
			var w: String = arma(al) if id == "ARMA" else str(armas_por.pistol[rng.randi() % armas_por.pistol.size()])
			var pz: Dictionary = PZ.al_azar(w, suerte(al) * 0.8, rng)
			if lista != null:
				for l in pz.keys():
					if int(PZ.ficha(str(pz[l])).get("tier", 1)) >= DE_LISTA:
						pz.erase(l)
				pz = PZ.limpias(w, pz)
			id = PZ.id_arma(w, pz)
			n = 1
		"PIEZA":
			id = "pz_" + _por_nivel(PZ.ids().filter(func(i): return str(PZ.ficha(i).s) != "carg"), func(i): return int(PZ.ficha(i).tier), suerte(al))
			n = 1
		"EQUIPO":
			var g := _por_nivel(equipos(), func(i): return int(Gear.def(i).lvl) + (1 if str(Gear.def(i).kind) in ["ingle", "cara", "ojos", "guilli"] else 0), suerte(al))
			out.append(["eq_" + g, 1, roundf(float(Gear.def(g).get("dur", 0)) * rng.randf_range(0.35, 1.0)), EQUIPO.color_al_azar(rng)])
			return
		"MUN", "MUNP":
			var cal: String = municion[rng.randi() % municion.size()] if not municion.is_empty() and rng.randf() < 0.8 else ["9x19", "556", "762x39", "12ga"][rng.randi() % 4]
			var tb := tipo_bala(suerte(al), id == "MUNP")
			if cal == "12ga" and tb == "ap" and rng.randf() < 0.5:
				tb = "fl"                                         # la explosiva: tan rara como la perforante
			if rng.randf() < 0.30:                                     # a veces ya viene en un cargador de alguna de las armas que lo usan
				var de: Array = armas_por.values().reduce(func(x, y): return x + y, []).filter(func(w): return calibre(w) == cal and CARG.fisico(CARG.id_de(w, tb)))
				if not de.is_empty():
					var w: String = de[rng.randi() % de.size()]
					var tam: Array = CARG.tamanos(w)                      # de vez en cuando, uno grande
					var cid := CARG.id_de(w, tb, tam[rng.randi() % tam.size()] if rng.randf() < 0.15 + 0.35 * suerte(al) else "")
					out.append([cid, rng.randi_range(0 if rng.randf() < 0.3 else CARG.cabe(cid) / 2, CARG.cabe(cid))])
					return
			id = "ammo_%s_%s" % [cal, tb]
			if not Inventory.defs().has(id):
				id = "ammo_%s_std" % cal if Inventory.defs().has("ammo_%s_std" % cal) else "ammo_556_std"
	for q in out:
		if q[0] == id and not id.begins_with("w_"):
			q[1] = int(q[1]) + n
			return
	out.append([id, n])

## Todo lo que se viste menos lo de entrada, con un color al azar.
static var _equipos := []
static func equipos() -> Array:
	if _equipos.is_empty():
		_equipos = Gear.data().keys().filter(func(i): return not Gear.def(i).has("viejo") and not EQUIPO.es_fija(i))
	return _equipos
## Cada nivel de más es bastante más raro; la suerte achica la diferencia.
const DE_LISTA := 5                 ## desde qué nivel decide el servidor
func _peso(k: float, nv: int, s: float) -> float:
	if (lista != null or _comun) and nv >= DE_LISTA:
		return 0.0
	if _comun and nv == 4:
		return pow(k, 3.0) * 0.4
	return pow(k, nv - 1.0) if nv < 6 else 0.010 * (0.2 + s)       # clase NEGRA: casi nunca
## Clase NEGRA (nivel VI): un arma cualquiera armada a mano, equipo OBSIDIANA o una de las dos piezas de colección.
func negro(al: float) -> Array:
	var x := rng.randf()
	if x < 0.40:
		var w := arma(maxf(al, 0.6))
		return [PZ.id_arma(w, PZ.al_azar(w, 0.9, rng).merged({"edicion": PZ.NEGRA}, true)), 1]
	if x < 0.70:
		var l := Gear.data().keys().filter(func(i): return int(Gear.def(i).lvl) >= 6)
		var g: String = l[rng.randi() % l.size()]
		return ["eq_" + g, 1, roundf(float(Gear.def(g).get("dur", 0)) * rng.randf_range(0.7, 1.0)), EQUIPO.color_al_azar(rng)]
	return ["diamante_negro" if x > 0.88 else "moneda_negra", 1]
const NEGRO_EN := {"caja_fuerte": 0.030, "caja_armas": 0.022, "caja_militar": 0.012, "boveda": 0.05, "joyas": 0.03, "caja_seguridad": 0.02}
const EQ_CLASE: Dictionary = preload("res://systems/actor/proteccion.gd").CLASE
func _por_nivel(l: Array, nivel: Callable, s: float) -> String:
	var k := 0.36 + 0.44 * s
	var t := 0.0
	var w := []
	for i in l:                                                    # lo que protege aparece el doble que un sombrero o unos lentes: es lo que todos andan buscando
		w.append(_peso(k, int(nivel.call(i)), s) * (2.0 if EQ_CLASE.has(str(i)) else 1.0))
		t += w[-1]
	var x := rng.randf() * t
	for j in l.size():
		var i = l[j]
		x -= w[j]
		if x <= 0.0:
			return str(i)
	return str(l[0])

## Qué bala hay en una caja: abajo, común o de punta hueca; con suerte, trazante, incendiaria o perforante.
func tipo_bala(s: float, buena := false) -> String:
	var x := rng.randf() + s * 0.34 + (0.42 if buena else 0.0)
	return "hp" if x < 0.20 else ("std" if x < 0.74 else ("tr" if x < 0.92 else ("in" if x < 1.08 else "ap")))

## Un arma al azar: arriba aparecen las de tirador y las caras.
func arma(al: float) -> String:
	var t := 0.0
	for q in tabla().armas:
		t += float(q[1]) + float(q[2]) * al
	var x := rng.randf() * t
	var clase := "rifle"
	for q in tabla().armas:
		x -= float(q[1]) + float(q[2]) * al
		if x <= 0.0:
			clase = q[0]
			break
	var l: Array = armas_por.get(clase, armas_por.rifle)
	var a: String = l[rng.randi() % l.size()]
	var b: String = l[rng.randi() % l.size()]
	var pa := int(Firearm.all_stats()[a].get("price", 0))
	var pb := int(Firearm.all_stats()[b].get("price", 0))
	return (a if pa > pb else b) if rng.randf() < al * 0.8 * mult * 0.7 else (a if pa < pb else b)

static func calibre(arma_id: String) -> String:
	return Ammo.item_id(arma_id, "std").trim_suffix("_std")

# ------------------------------------------------------------------------------------------------ lo que queda en el piso

func cuerpo(p: Vector3, nombre: String, items: Array) -> Dictionary:
	var c := {"i": -1, "t": "cuerpo", "p": p + Vector3(0, 0.25, 0), "yaw": 0.0, "d": [0.9, 0.4, 0.9], "alto": false, "llave": "", "cerrado": false, "hecho": false,
		"items": items, "inst": torre.inst_en(p), "k": torre.piso_en(p), "n": nombre}
	sueltos.append(c)
	return c

func soltar(p: Vector3, items: Array) -> Dictionary:
	for c in sueltos:                                      # al lado de algo ya suelto: se junta
		if c.t == "suelo" and (c.p as Vector3).distance_to(p) < 0.7:
			c.items.append_array(items)
			_mostrar(c)
			return c
	var c := cuerpo(p, "", items)
	c.t = "suelo"
	c.hecho = true                                         # está a la vista: no hay nada que revisar
	c.p = p + Vector3(0, 0.12, 0)
	_mostrar(c)
	return c

## Lo suelto se ve: las armas, tiradas de costado; lo demás, un bolso de lona.
func _mostrar(c: Dictionary) -> void:
	if c.get("nodo") != null and is_instance_valid(c.nodo):
		c.nodo.queue_free()
	c.nodo = null
	if c.items.is_empty():
		return
	var n := Node3D.new()
	torre.add_child(n)
	n.global_position = c.p - Vector3(0, 0.10, 0)
	n.rotation.y = fposmod(c.p.x * 7.3 + c.p.z * 3.1, TAU)
	c.nodo = n
	var j := 0
	var otras := false
	for it in c.items:
		if str(it[0]).begins_with("w_"):
			var f := PZ.copia_de(str(it[0]).substr(2).get_slice("+", 0), PZ.de_id(str(it[0])))
			f.rotation = Vector3(0, PI * 0.5 + j * 0.7, PI * 0.5)
			f.position = Vector3(0.1 * j, 0.03, 0.16 * j)
			n.add_child(f)
			j += 1
		else:
			otras = true
	if otras:
		var ve := []                                             # el equipo se ve tal cual es, con su color; lo demás, en una mochila acostada
		for it in c.items:
			if str(it[0]).begins_with("eq_"):
				var g := str(it[0]).substr(3).get_slice("@", 0)
				var co := str(it[3]) if it.size() > 3 else str(it[0]).get_slice("@", 2)
				ve.append([g, co if co != "" else "grafito"])
			elif not str(it[0]).begins_with("w_"):
				if ve.is_empty() or ve[0][0] != "pack_1":
					ve.push_front(["pack_1", "grafito"])
		for i in mini(ve.size(), 4):
			var b = EQUIPO.pieza(ve[i][0], ve[i][1])
			if b != null:
				var h: Vector3 = b.mesh.get_aabb().size
				b.rotation.x = PI * 0.5 if h.y > h.z else 0.0
				b.position = Vector3(-0.35 - 0.32 * (i % 2), minf(h.y, h.z) * 0.5, -0.38 * (i / 2))
				n.add_child(b)
	torre.suelto_nuevo.emit(n)

## Los sueltos sólo se dibujan en el piso donde está el jugador.
func ver_piso(k: int) -> void:
	for c in sueltos:
		if c.get("nodo") != null and is_instance_valid(c.nodo):
			c.nodo.visible = c.k == k or c.inst.cubre(k)

func vaciar(c: Dictionary) -> void:
	if c.t == "suelo":
		if c.items.is_empty():
			if c.get("nodo") != null and is_instance_valid(c.nodo):
				c.nodo.queue_free()
			sueltos.erase(c)
		else:
			_mostrar(c)

# ------------------------------------------------------------------------------------------------ buscar

## Lo que se puede revisar cerca de `w`, mirando hacia `fw`: el más a mano, o null. Se mide a la caja del mueble, no a su centro.
func a_mano(w: Vector3, fw: Vector3, alcance := 0.95) -> Variant:
	var s = torre.inst_en(w)
	var am: int = torre.ambiente(w)[1]
	var mejor = null
	var mv := 1e9
	for l in [s.botines, sueltos]:
		for c in l:
			if c.inst != s or absf(c.p.y - w.y) > 2.2 or (c.hecho and (not (c.items is Array) or c.items.is_empty())):
				continue
			var d: Vector3 = (c.p - w).rotated(Vector3.UP, -float(c.yaw))
			var g := Vector2(maxf(absf(d.x) - float(c.d[0]) * 0.5, 0.0), maxf(absf(d.z) - float(c.d[2]) * 0.5, 0.0)).length()
			if g > alcance + 0.25:
				continue
			var a := Vector3(c.p.x - w.x, 0, c.p.z - w.z)
			var m := a.normalized().dot(fw) if a.length() > 0.45 else 1.0
			if g > alcance or m < 0.25:
				continue
			if am >= 0 and not c.t in ["cuerpo", "suelo", "entrega"] and torre.ambiente(frente(c))[1] != am:
				continue
			var v := g - m * 0.6 - (0.5 if c.t in ["entrega", "suelo", "cuerpo"] else 0.0)   # lo que está tirado al lado de un mueble va primero
			if v < mv:
				mv = v
				mejor = c
	return mejor

## Desde dónde se lo revisa: el lugar caminable del mismo ambiente más pegado al frente del mueble. Se calcula una vez por módulo.
func frente(c: Dictionary) -> Vector3:
	if not c.has("f"):
		var mod = c.inst.mod
		var suelto: bool = c.t in ["cuerpo", "suelo", "entrega"]
		if not suelto and not mod.frentes.has(c.i) and mod.d.botines[c.i].has("p"):      # ya viene calculado con el mapa
			var z: Array = mod.d.botines[c.i].p
			mod.frentes[c.i] = Vector3(z[0], z[1], z[2])
		if suelto or not mod.frentes.has(c.i):
			var l: Vector3 = c.inst.inv * (c.p as Vector3)
			var yaw: float = float(c.yaw) - (PI if c.inst.giro else 0.0)
			var y0: float = (int(c.k) - c.inst.piso) * torre.ALTO          # en una doble altura, el piso donde está el mueble
			var de := Vector3(l.x, y0, l.z) + (Vector3(0, 0, float(c.d[2]) * 0.5 + 0.45).rotated(Vector3.UP, yaw) if not suelto else Vector3.ZERO)
			var am: int = mod.ambiente(Vector3(l.x, y0, l.z))
			var mejor := de
			var mv := 1e9
			for q in mod.nav.p:
				if absf(q.y - y0) > 0.6 or absf(q.x - l.x) > 3.4 or absf(q.z - l.z) > 3.4:
					continue
				var h := (Vector3(q.x - l.x, 0, q.z - l.z)).rotated(Vector3.UP, -yaw)
				var borde := Vector2(maxf(absf(h.x) - float(c.d[0]) * 0.5, 0.0), maxf(absf(h.z) - float(c.d[2]) * 0.5, 0.0)).length()
				var v := borde + Vector2(q.x - de.x, q.z - de.z).length() * 0.5 + (40.0 if am >= 0 and mod.ambiente(q) != am else 0.0)
				if v < mv:
					mv = v
					mejor = q
			if suelto:
				c.f = c.inst.xf * Vector3(mejor.x, y0, mejor.z)
				return c.f
			mod.frentes[c.i] = mejor
		c.f = c.inst.xf * (mod.frentes[c.i] as Vector3)
	return c.f
