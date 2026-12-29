extends HBoxContainer
## MOCHILA EN PLENA PARTIDA: a la izquierda lo que hay en el mueble (o el cuerpo) y la ficha de lo elegido; a la derecha tus armas y tus contenedores en rejilla.
## Tocar algo del mueble lo levanta; lo tuyo se elige y abajo aparece qué hacer (usar, tirar, montar la pieza…). Manteniendo apretado se arrastra a la casilla que
## quieras, o al mueble para dejarlo. No frena la partida: te pueden encontrar revisando. Sin class_name (paquete de código).

const K := preload("res://systems/ui/kit_ui.gd")
const REJ := preload("res://systems/inventory/rejilla.gd")
const RUI := preload("res://systems/ui/rejilla_ui.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const LLEVAR := preload("res://systems/torre/llevar.gd")
const CARG := preload("res://systems/inventory/cargadores.gd")
const FICHA := preload("res://systems/ui/ficha_objeto.gd")
const PUESTO := preload("res://systems/ui/stash_screen.gd").Puesto
const LADO := 42.0

signal vacio                            ## se llevó todo
signal cerrar
var inc                                 ## la incursión
var c = null                            ## mueble o cuerpo abierto (null = sólo la mochila)
var _botin
var _cont := {}
var _rot := {}
var _armas := {}
var _ficha
var _sel := {}
var _todo: Button
var _b_mano: Button                     ## aparece si hay cargadores en la mochila: los pasa al chaleco y al cinturón
var _sucio := false

func _init(i, abierto) -> void:
	inc = i
	c = abierto

func _ready() -> void:
	add_theme_constant_override("separation", 16)
	var a := VBoxContainer.new()
	a.add_theme_constant_override("separation", 8)
	add_child(a)
	if c != null:
		_botin = RUI.new("botin", 6, 12, LADO)
		_conectar(_botin)
		a.add_child(_botin)
		_todo = K.boton("TOMAR TODO", "mochila", Vector2(6 * LADO, 46), "fuerte", 19)
		_todo.pressed.connect(func():
			_decir(inc.tomar_todo(c))
			Sfx.play_ui("nf_mochila", -8.0)
			_marcar())
		a.add_child(_todo)
	_ficha = FICHA.new(6 * LADO)
	_ficha.nada = "Un toque: qué es. Dos toques: te lo llevás. También se arrastra." if c != null else "Tocá algo para usarlo, tirarlo o ponerlo en un arma."
	_ficha.custom_minimum_size.y = 190
	_ficha.size_flags_vertical = Control.SIZE_EXPAND_FILL
	a.add_child(_ficha)
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", 4)
	add_child(b)
	var fa := HBoxContainer.new()
	fa.add_theme_constant_override("separation", 6)
	b.add_child(fa)
	for q in [["primary", "FUSIL"], ["back", "AL COSTADO"], ["secondary", "PISTOLA"]]:
		var p = PUESTO.new(q[0], q[1], Vector2(126, 60))
		p.tocado.connect(func(): _tocar(p.e, "arma:" + str(q[0]), 0))
		p.recibe = func(e: Dictionary, i: int) -> bool: return _puede(e, "arma:" + str(q[0]), i)
		p.suelta = func(e: Dictionary, i: int): _llevar(e, "arma:" + str(q[0]), i)
		_armas[q[0]] = p
		fa.add_child(p)
	var f1 := HBoxContainer.new()
	f1.add_theme_constant_override("separation", 12)
	b.add_child(f1)
	var iz := VBoxContainer.new()
	iz.custom_minimum_size.x = 6 * LADO
	iz.add_theme_constant_override("separation", 3)
	f1.add_child(iz)
	var de := VBoxContainer.new()
	de.add_theme_constant_override("separation", 3)
	f1.add_child(de)
	for q in [["belt", iz], ["vest", iz], ["bolsa", de], ["caja", de], ["pack", b]]:
		var t := K.texto("", 13, K.SUAVE, 600)
		_rot[q[0]] = t
		q[1].add_child(t)
		var g = RUI.new(q[0], 6, 0, LADO)
		g.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_conectar(g)
		_cont[q[0]] = g
		q[1].add_child(g)
	_b_mano = K.boton("CARGADORES A MANO", "recargar", Vector2(0, 40), "fuerte", 15)
	_b_mano.pressed.connect(_todo_a_mano)
	b.add_child(_b_mano)
	for id in inc.conocidas:
		var que: String = "Valija con dinero" if id.begins_with("valija") else ("Caja fuerte sin abrir" if id.begins_with("caja ") else str(REJ.def(id).name))
		b.add_child(K.texto("%s: %s" % [que, inc.conocidas[id]], 15, K.FUERTE, 500))
	refrescar()

func _conectar(g) -> void:
	g.tocado.connect(func(e: Dictionary, i: int): _tocar(e, g.lugar, i))
	g.doble.connect(func(e: Dictionary): _doble(e))
	g.recibe = func(e: Dictionary, i: int) -> bool: return _puede(e, g.lugar, i)
	g.suelta = func(e: Dictionary, i: int): _llevar(e, g.lugar, i)

func _decir(t: String) -> void:
	if t != "":
		_ficha.aviso(t)
func _marcar() -> void:
	if not _sucio:
		_sucio = true
		refrescar.call_deferred()

# ------------------------------------------------------------------------------------------------ dibujo

func refrescar() -> void:
	_sucio = false
	if not is_inside_tree():
		return
	var a = inc.yo.a
	REJ.acomodar(a)
	var claves := {}
	if c != null:
		if c.items.is_empty():
			vacio.emit()
			return
		var l := []
		for i in c.items.size():
			var it: Array = c.items[i]
			var e := {"t": "loot", "k": i, "id": str(it[0]) + ("@%d@%s" % [int(it[2]), it[3]] if it.size() > 3 and str(it[3]) != "" else ""), "n": int(it[1])}
			if e.id.begins_with("ammo_"):
				e.n = int(it[1]) * int(LLEVAR.balas_de(e.id)[1])
			if it.size() > 2:
				e["dur"] = float(it[2])
			l.append(e)
			claves[RUI.clave(e)] = e
		var r := REJ.empacar(l, 6)
		_botin.poner(6, maxi(int(r[1]), 2) * 6, r[0].map(func(q): return {"e": q[0], "x": q[1], "y": q[2], "t": q[3]}))
	for k in _cont:
		_cont[k].contenedor(a.layout, k)
		_cont[k].visible = REJ.casillas(k) > 0
		for q in _cont[k].cosas:
			claves[RUI.clave(q.e)] = q.e
	_rot.belt.text = "CINTURÓN · a mano · se salva"
	_rot.vest.text = "CHALECO · a mano"
	var lejos := 0                                              # cargadores o balas para tus armas que están en la mochila
	for w in CARG.armas(a):
		var q: Array = CARG.lejos_de(a, w)
		lejos += int(q[0]) + (1 if int(q[1]) > 0 else 0)
	_b_mano.visible = lejos > 0
	_rot.pack.text = "MOCHILA · %d libres" % REJ.libres(a.layout.pack, REJ.ancho("pack"))
	_rot.bolsa.text = "BOLSA"
	_rot.caja.text = "CAJA · se salva"
	for s in _armas:
		var w: Firearm = a.weapons.get(s)
		_armas[s].e = {"t": "arma", "slot": s, "id": PZ.id_arma(w.id, PZ.de(w)), "n": 1} if w != null else {}
		if w != null:
			claves[RUI.clave(_armas[s].e)] = _armas[s].e
	var ck := RUI.clave(_sel) if not _sel.is_empty() else ""
	_sel = claves.get(ck, {})
	if _sel.is_empty():
		ck = ""
	for g in _cont.values() + ([_botin] if _botin else []):
		g.elegida = ck
		g.queue_redraw()
	for s in _armas:
		_armas[s].elegido = ck != "" and not _armas[s].e.is_empty() and RUI.clave(_armas[s].e) == ck
		_armas[s].queue_redraw()
	_ficha.mostrar(_sel, _acciones())

# ------------------------------------------------------------------------------------------------ mover

func _puede(e: Dictionary, a: String, i: int) -> bool:
	var id := str(e.id)
	var t: String = LLEVAR.tipo(id)
	if a == "botin":
		return str(e.t) != "loot"
	if a.begins_with("arma:"):
		var s := a.substr(5)
		if t == "pieza" and str(e.t) in ["slot", "loot"]:
			var w: Firearm = inc.yo.a.weapons.get(s)
			return w != null and PZ.le_va(w.id, id.substr(3))
		if t == "cargador":
			var wc: Firearm = inc.yo.a.weapons.get(s)
			return wc != null and CARG.fisico(id) and CARG.va_con(id, wc.id)
		return t == "arma" and str(e.t) in ["loot", "slot"] and (s == "secondary") == LLEVAR.es_pistola(id.substr(2).get_slice("+", 0))
	if str(e.t) == "arma" or not REJ.va_en(a, id):
		return false
	var arr: Array = inc.yo.a.layout[a]
	var sin: int = int(e.i) if str(e.t) == "slot" and str(e.kind) == a else -1
	if i < 0 or i >= arr.size():
		return false
	var s2: int = REJ.tapadas(arr, REJ.ancho(a), sin)[i]
	if s2 >= 0 and CARG.fisico(str(arr[s2].id)):                 # balas (o las de otro cargador igual) adentro de éste
		return str(e.t) == "slot" and int(e.n) > 0 and CARG.recibe(arr[s2], id)
	if s2 >= 0:
		return str(arr[s2].id) == id and int(arr[s2].n) < REJ.apila(id)
	return REJ._entra(arr, REJ.ancho(a), i, REJ.tam(id), 0, sin) or REJ._entra(arr, REJ.ancho(a), i, REJ.tam(id), 1, sin)

func _llevar(e: Dictionary, a: String, i: int) -> void:
	if not _puede(e, a, i):
		return
	var op = inc.yo.a
	match str(e.t):
		"loot":
			if a.begins_with("arma:") and CARG.es(str(e.id)):
				_decir(inc.cargador_en(a.substr(5), str(e.id), int(e.n), c))
			elif a.begins_with("arma:") and LLEVAR.tipo(str(e.id)) == "pieza":
				inc.pieza_en(a.substr(5), str(e.id).substr(3), true, _marcar, c)
			elif a.begins_with("arma:"):
				op.equip(a.substr(5)) if op.weapons.has(a.substr(5)) else null
				_decir(inc.tomar(c, int(e.k), "cambiar" if op.weapons.has(a.substr(5)) else ""))
			else:
				var antes: Dictionary = op.layout.duplicate(true)
				_decir(inc.tomar(c, int(e.k), "mochila"))
				_a_la_casilla(antes, str(e.id), a, i)
		"slot":
			if a == "botin":
				inc.tirar(str(e.id), int(e.n), c, str(e.kind), int(e.i))
			elif a.begins_with("arma:") and CARG.es(str(e.id)):
				_decir(inc.cargador_en(a.substr(5), str(e.id), int(e.n), null, str(e.kind), int(e.i)))
			elif a.begins_with("arma:"):
				if LLEVAR.tipo(str(e.id)) == "pieza":
					inc.pieza_en(a.substr(5), str(e.id).substr(3), true, _marcar)
				else:
					_empunar(str(e.id), a.substr(5))
			else:
				REJ.mover(op.layout, str(e.kind), int(e.i), a, i)
				CARG.asentar(op)
		"arma":
			inc.soltar_arma(str(e.slot), c)
	_sel = {}
	Sfx.play_ui("nf_mochila", -10.0)
	_marcar()

## Lo recién levantado se acomodó solo: si quedó en una casilla nueva, se lleva a donde lo soltó el dedo.
func _a_la_casilla(antes: Dictionary, id: String, a: String, i: int) -> void:
	var lay: Dictionary = inc.yo.a.layout
	var q := "ammo:" + id.substr(5) if id.begins_with("ammo_") else id
	for k in REJ.KINDS:
		for j in lay[k].size():
			if lay[k][j] is Dictionary and str(lay[k][j].id).get_slice("@", 0) == q and not (antes[k][j] is Dictionary):
				REJ.mover(lay, k, j, a, i)
				CARG.asentar(inc.yo.a)
				return

## Un arma guardada en la mochila pasa a la mano; la que estaba, a la mochila (o al piso si no entra).
func _empunar(id: String, s: String) -> void:
	var op = inc.yo.a
	op.inventory.remove(id, 1)
	REJ.acomodar(op)
	var vieja: String = LLEVAR.empunar(op, s, id)
	if vieja != "" and LLEVAR.guardar(op, vieja, 1) > 0:
		inc.botin.soltar(op.global_position, [[vieja, 1]])
		_decir("La otra no entra: quedó en el piso")
	inc.juego.vestir(op)

func _tocar(e: Dictionary, lug: String, i: int) -> void:
	if e.is_empty():
		if not _sel.is_empty() and i >= 0 and _puede(_sel, lug, i):
			_llevar(_sel, lug, i)
			return
		_sel = {}
	else:                                                        # un toque: qué es y qué se puede hacer; dos: se lo lleva (dueño 27/12/2026)
		_sel = e
	_marcar()

func _doble(e: Dictionary) -> void:
	if str(e.t) == "loot":
		var w := str(e.id).substr(2).get_slice("+", 0)
		if LLEVAR.tipo(str(e.id)) == "arma" and LLEVAR.lugar_libre(inc.yo.a, w) == "":        # un arma no se cambia sin querer
			_tomar(e, "mochila")
		elif LLEVAR.tipo(str(e.id)) == "equipo" and not inc.mejora(c.items[int(e.k)]):
			_tomar(e, "mochila")
		else:
			_tomar(e, "")
	elif str(e.t) == "slot" and LLEVAR.tipo(str(e.id)) in ["cargador", "municion"]:
		if CARG.fisico(str(e.id)) and not str(e.kind) in CARG.A_MANO and int(e.n) > 0 and CARG.usa(inc.yo.a, str(e.id)):
			_pasar(REJ.a_mano(inc.yo.a.layout, str(e.kind), int(e.i)), "No queda lugar en el chaleco ni en el cinturón")
		elif CARG.por_cargar(inc.yo.a) > 0:
			inc.cargar_balas(_marcar)
	elif str(e.t) == "slot" and LLEVAR.tipo(str(e.id)) == "medico":
		_usar(str(e.id))

func _usar(id: String) -> void:
	if not inc.yo.a.use_medical(id):
		var q: String = inc.yo.a.CURA.motivo(inc.yo.a, id)
		_decir(q if q != "" else "Ahora no podés")
	else:
		cerrar.emit()

func _acciones() -> Array:
	var a := []
	if _sel.is_empty():
		return a
	var e := _sel
	var id := str(e.id)
	var t: String = LLEVAR.tipo(id)
	var op = inc.yo.a
	match str(e.t):
		"loot":
			if t == "arma":
				var s: String = LLEVAR.lugar_a_cambiar(op, id.substr(2).get_slice("+", 0))
				if LLEVAR.lugar_libre(op, id.substr(2).get_slice("+", 0)) != "":
					a.append(["TOMAR", "fusil", func(): _tomar(e, ""), true, true])
				elif op.weapons.has(s):
					a.append(["CAMBIAR POR %s" % str(op.weapons[s].stats.name).to_upper(), "cambiar", func(): _tomar(e, "cambiar"), true, true])
				for z in PZ.puestas(PZ.de_id(id)):                    # las piezas de un arma ajena, sueltas
					if not str(PZ.ficha(str(z)).s) in ["edicion", "carg"]:
						a.append(["SACARLE %s" % PZ.nombre(str(z)).to_upper().left(16), "ajustes", func(): _decir(inc.desarmar(c, int(e.k), str(z))); _marcar(), false, true])
				if CARG.fisico(CARG.id_de(id.substr(2).get_slice("+", 0), "std")) and not LLEVAR.mira_carg(id).is_empty():
					a.append(["SACARLE EL CARGADOR", "recargar", func(): _decir(inc.desarmar(c, int(e.k), "carg")); _marcar(), false, true])
			elif t == "equipo":
				a.append(["PONERSE" if inc.mejora(c.items[int(e.k)]) else "CAMBIAR", "escudo", func(): _tomar(e, ""), true, true])
			else:
				a.append(["TOMAR", "mochila", func(): _tomar(e, ""), true, true])
				for s in op.weapons:
					var w3: Firearm = op.weapons[s]
					if (t == "pieza" and PZ.le_va(w3.id, id.substr(3))) or (t == "cargador" and CARG.fisico(id) and CARG.va_con(id, w3.id)):
						a.append(["PONER EN %s" % str(w3.stats.name).to_upper(), "ajustes", func(): _llevar(e, "arma:" + str(s), 0), false, true])
			if t in ["arma", "equipo"]:
				a.append(["A LA MOCHILA", "mochila", func(): _tomar(e, "mochila"), false, true])
		"arma":
			var w: Firearm = op.weapons.get(str(e.slot))
			if w == null:
				return a
			for ty in ["hp", "std", "fl", "tr", "in", "ap"]:         # balas a mano para esta arma, por nivel
				var n: int = w.reserve if ty == w.ammo_type else int(w.reserves.get(ty, 0))
				if n > 0 or ty == w.ammo_type:
					a.append(["%s · %d" % [PZ.nombre_bala(w.id, ty).to_upper(), n], "municion", func():
						if CARG.fisico(CARG.puesto(w)):
							if ty != w.ammo_type:
								_decir(inc.usar_bala(str(e.slot), ty))
						elif PZ.cambiar_bala(w, ty):            # las del cargador vuelven a la reserva y se recarga
							REJ.acomodar(op)
							if op.weapon() == w:
								op.inp.reload = true
						_marcar(), ty == w.ammo_type, true])
			if CARG.fisico(CARG.id_de(w.id, w.ammo_type)) and not w.has_meta("sin_carg"):
				a.append(["SACAR CARGADOR · %d" % w.mag, "recargar", func():
					_decir(inc.sacar_cargador(str(e.slot)))
					_marcar(), false, true])
				if w.mag > 0:
					a.append(["VACIARLO · SUELTAS", "municion", func(): inc.vaciar_cargador(str(e.slot), "", -1, _marcar), false, true])
			for l in PZ.de(w):
				if str(l) in ["edicion", "rieles", "carg"]:
					continue
				a.append(["SACAR %s" % PZ.nombre_lugar(str(l)), "ajustes", func(): inc.pieza_en(str(e.slot), str(l), false, _marcar), false, true])
			for i in LLEVAR.guardadas(w):
				a.append(["PONER %s" % PZ.nombre(str(i)).to_upper().left(14), "ajustes", func(): inc.pieza_en(str(e.slot), str(i), true, _marcar), false, true])
			a.append(["SOLTAR", "bajar", func(): _llevar(e, "botin", 0), false, true])
		"slot":
			if t == "cargador" and CARG.usa(op, id):
				if str(e.kind) in CARG.A_MANO:
					a.append(["A LA MOCHILA", "mochila", func(): _pasar(REJ.a_la_mochila(op.layout, str(e.kind), int(e.i)), "La mochila está llena"), false, true])
				else:
					a.append(["AL CHALECO", "recargar", func(): _pasar(REJ.a_mano(op.layout, str(e.kind), int(e.i)), "No queda lugar en el chaleco ni en el cinturón"), true, true])
			if t == "cargador" and CARG.fisico(id):
				for s in op.weapons:
					if CARG.va_con(id, op.weapons[s].id):
						a.append(["PONER EN %s" % str(op.weapons[s].stats.name).to_upper(), "fusil", func(): _llevar(e, "arma:" + str(s), 0), false, true])
			if t == "cargador" and CARG.fisico(id) and int(e.n) > 0:
				a.append(["VACIARLO", "municion", func(): inc.vaciar_cargador("", str(e.kind), int(e.i), _marcar), false, true])
			if (t == "municion" or (t == "cargador" and CARG.fisico(id) and int(e.n) < REJ.apila(id))) and CARG.por_cargar(op) > 0:
				a.append(["CARGAR BALAS", "recargar", func(): inc.cargar_balas(_marcar), true, true])
			if t == "medico":
				a.append(["USAR", "curar", func(): _usar(id), true, true])
			if t == "pieza":
				for s in op.weapons:
					var w2: Firearm = op.weapons[s]
					if PZ.le_va(w2.id, id.substr(3)):
						a.append(["PONER EN %s" % str(w2.stats.name).to_upper(), "ajustes", func(): _llevar(e, "arma:" + str(s), 0), true, true])
			if t == "arma":
				a.append(["EMPUÑAR", "fusil", func():
					var wid := id.substr(2).get_slice("+", 0)
					var s: String = LLEVAR.lugar_libre(op, wid)
					_empunar(id, s if s != "" else LLEVAR.lugar_a_cambiar(op, wid))
					_sel = {}
					_marcar(), true, true])
			if t == "equipo":
				a.append(["PONERSE", "escudo", func(): _vestir(e), true, true])
			var q := REJ.tam(id)
			if q.x != q.y:
				a.append(["GIRAR", "vista", func():
					REJ.girar(op.layout, str(e.kind), int(e.i))
					_marcar(), false, true])
			a.append(["TIRAR", "bajar", func(): _llevar(e, "botin", 0), false, true])
	return a

func _pasar(ok: bool, no: String) -> void:
	if ok:
		CARG.asentar(inc.yo.a)
		Sfx.play_ui("nf_pieza", -8.0)
		_sel = {}
	else:
		_decir(no)
	_marcar()
func _todo_a_mano() -> void:
	_decir(LLEVAR.todo_a_mano(inc.yo.a))
	Sfx.play_ui("nf_pieza", -8.0)
	_sel = {}
	_marcar()

func _tomar(e: Dictionary, modo: String) -> void:
	_decir(inc.tomar(c, int(e.k), modo))
	Sfx.play_ui("pickup", -10.0)
	_sel = {}
	_marcar()

## Se pone algo que traía guardado; lo que tenía puesto va a la mochila o al piso.
func _vestir(e: Dictionary) -> void:
	var op = inc.yo.a
	var p: Dictionary = LLEVAR.pieza_de(str(e.id))
	op.inventory.remove(str(e.id), 1)
	REJ.acomodar(op)
	var piso := []
	var vieja = LLEVAR.vestir(op, p, piso)
	if vieja is Dictionary and LLEVAR.guardar(op, LLEVAR.id_equipo(str(vieja.id), float(vieja.dur)), 1) > 0:
		piso.append(["eq_" + str(vieja.id), 1, float(vieja.dur)])
	if not piso.is_empty():
		inc.botin.soltar(op.global_position, piso)
		_decir("Lo que no entró quedó en el piso")
	_sel = {}
	_marcar()
