extends Control
## ANTES DE ENTRAR (dueño 25/12/2026: «cuando pongo listo me avisa: los cargadores están en la mochila… en cada partida»). Al apretar LISTO se revisa el equipo:
## si hay algo flojo aparece esta hoja, cada renglón con su botón para arreglarlo ahí mismo, y abajo CORREGIR (volver) o ENTRAR IGUAL. Sin nada que avisar, se entra directo.
## `lista()` es la regla (la usan también las pruebas); lo demás es la hoja. Sin class_name (paquete de código).

const K := preload("res://systems/ui/kit_ui.gd")
const REJ := preload("res://systems/inventory/rejilla.gd")
const CARG := preload("res://systems/inventory/cargadores.gd")
const MC := preload("res://systems/inventory/mis_cargadores.gd")
const PROTE := preload("res://systems/actor/proteccion.gd")
const CURAN := ["bandage", "medkit", "inj_life", "surgical_kit"]

signal entrar
signal corregir
signal ir(hoja: String)                  ## «cargadores», «equipo», «tienda»

var _v: VBoxContainer

static func _mejor(kind: String) -> int:
	var cual := -1
	var v := -1.0
	for i in Profile.gear.size():
		var g: Dictionary = Profile.gear[i]
		var d := Gear.def(str(g.id))
		if str(d.kind) == kind and (kind != "helmet" or PROTE.frena(g)) and REJ.por_que(i) == "":
			var q := float(d.lvl) * 100.0 + float(g.dur)
			if q > v:
				v = q
				cual = i
	return cual
static func _nombre(w: String) -> String:
	return str(Firearm.all_stats()[w].get("name", w)).trim_prefix("Fusil ").trim_prefix("Pistola ")
static func _uno(n: int, uno: String, varios: String) -> String:
	return "%d %s" % [n, uno if n == 1 else varios]

## Lo que conviene mirar antes de entrar: [{id, icono, t, d, boton, hace (Callable) | ir, grave}].
static func lista() -> Array:
	var o := []
	var lay: Dictionary = Profile.contents
	var armas := []
	for s in ["primary", "secondary"]:
		var w := str(Profile.equipped.get(s, ""))
		if w != "":
			armas.append([w, s])
	if armas.is_empty() or str(armas[0][1]) != "primary":
		o.append({"id": "arma", "icono": "fusil", "t": "Vas sin arma principal", "d": "Elegí una del alijo: tocala y apretá EQUIPAR.", "boton": "ELEGIR", "ir": "equipo", "grave": true})
	for q in [["helmet", "escudo", "Vas sin casco", "Un tiro a la cabeza te baja."],
			["pack", "mochila", "Vas sin mochila", "No vas a tener dónde guardar lo que encuentres."]]:
		if not (Profile.worn.get(q[0]) is Dictionary) or (q[0] == "helmet" and not PROTE.frena(Profile.worn.helmet)):
			var i := _mejor(q[0])
			o.append({"id": q[0], "icono": q[1], "t": q[2], "d": q[3], "boton": "PONERME UNO" if i >= 0 and q[0] != "pack" else ("PONERME UNA" if i >= 0 else "COMPRAR"), "ir": "" if i >= 0 else "tienda", "grave": false,
				"hace": func(): REJ.vestir(_mejor(q[0]))})
	var hay_lugar := false                                     # lugar a mano para un cargador más
	for k in CARG.A_MANO:
		hay_lugar = hay_lugar or REJ.libres(lay.get(k, []), REJ.ancho(k)) > 0
	for q in armas:
		var w: String = q[0]
		var c := CARG.cuenta(lay, w)
		var fis: bool = MC.fisica(w)
		var u := "cargador" if fis else "cartuchera"
		var us := "cargadores" if fis else "cartucheras"
		var tipos: Array = CARG.ORDEN_TIPO.filter(func(t): return REJ.en_alijo(CARG.id_de(w, t)) > 0)
		var pu := MC.puesto(w)
		var alijo: Array = MC.todos(w, ["alijo"])
		var con: bool = alijo.any(func(l): return int(MC.en(l).n) > 0)      # alguno ya cargado, guardado
		if pu.is_empty() or int(pu.n) <= 0:
			var hay: bool = not tipos.is_empty() if not pu.is_empty() else (con or not tipos.is_empty() and not MC.todos(w, ["alijo", "bolsa", "pack"]).is_empty())
			o.append({"id": "puesto:" + w, "icono": "recargar", "t": "%s %s" % [_nombre(w), "va sin cargador puesto" if pu.is_empty() else "va sin una bala"], "d": "Entrás con el arma que no tira.",
				"boton": ("PONERLE UNO" if pu.is_empty() else "CARGARLA") if hay else "VER", "ir": "" if hay else "cargadores", "arma": w, "grave": true, "hace": func(): MC.preparar(w, 0, [])})
		var vacios: Array = MC.todos(w, CARG.A_MANO).filter(func(l): return int(MC.en(l).n) <= 0)
		if int(c.lejos) > 0:
			o.append({"id": "mochila:" + w, "icono": "mochila", "t": "%s de %s en la mochila" % [_uno(c.lejos, u, us), _nombre(w)],
				"d": ("No te queda ninguno a mano: el botón RECARGAR no va a andar." if int(c.mano) == 0 else "No van a estar listos para el cambio rápido: hay que pasarlos antes.") + ("" if hay_lugar else " El chaleco y el cinturón están llenos."),
				"boton": "AL CHALECO" if hay_lugar else "VER", "ir": "" if hay_lugar else "cargadores", "arma": w, "grave": int(c.mano) == 0,
				"hace": func(): REJ.todos_a_mano(Profile.contents, func(id): return CARG.va_con(id, w))})
		elif int(c.mano) == 0:
			var d := ""
			var b := ""
			var hace: bool = (hay_lugar or not vacios.is_empty()) and (con or not tipos.is_empty() and (not fis or not alijo.is_empty() or not vacios.is_empty()))
			if tipos.is_empty() and not con:
				d = "Y no te quedan balas de ésas en el alijo."
				b = "COMPRAR BALAS"
			elif fis and alijo.is_empty() and vacios.is_empty():
				d = "No tenés ninguno: sólo entrás con el que tiene puesto."
				b = "COMPRAR"
			elif hace:
				d = "Entrás sólo con el que tiene puesto."
				b = "CARGAR %d" % REJ.LLEVA[q[1]]
			else:
				d = "El chaleco y el cinturón están llenos."
				b = "VER"
			o.append({"id": "vacia:" + w, "icono": "municion", "t": "%s va sin %s" % [_nombre(w), us], "d": d, "boton": b, "ir": "" if hace else "cargadores", "arma": w, "grave": q[1] == "primary",
				"hace": func(): MC.preparar(w, REJ.LLEVA[q[1]], ["vest", "belt"])})
		elif not vacios.is_empty() and not tipos.is_empty():
			o.append({"id": "vacios:" + w, "icono": "recargar", "t": "%s de %s en el chaleco" % [_uno(vacios.size(), "cargador vacío", "cargadores vacíos"), _nombre(w)], "d": "Ocupan lugar y no recargan nada.", "boton": "LLENAR", "arma": w,
				"hace": func(): MC.preparar(w, 0, CARG.A_MANO)})
	var otros := 0
	var sueltas := 0
	for k in lay:
		for e in lay[k]:
			if e is Dictionary:
				var id := str(e.id)
				if CARG.es(id) and not armas.any(func(q): return CARG.va_con(id, q[0])):
					otros += 1
				elif id.begins_with("ammo:") and CARG.del_perfil(id) != "":
					sueltas += int(e.n)
	if otros > 0:
		o.append({"id": "otros", "icono": "cambiar", "t": _uno(otros, "cargador que no es", "cargadores que no son") + " de tus armas", "d": "Son de otro calibre o de otra clase de arma: sólo ocupan lugar.", "boton": "GUARDAR", "hace": func():
			for k in lay:
				for i in lay[k].size():
					var e = lay[k][i]
					if e is Dictionary and CARG.es(str(e.id)) and not armas.any(func(q): return CARG.va_con(str(e.id), q[0])):
						REJ.sacar(k, i)})
	if sueltas > 0:
		o.append({"id": "sueltas", "icono": "municion", "t": "%d balas sueltas en la mochila" % sueltas, "d": "Hay que ponerlas en cargadores para poder recargar. Las que no entren vuelven al alijo.", "boton": "CARGARLAS", "hace": func():
			for k in lay:
				for i in lay[k].size():
					var e = lay[k][i]
					var c: String = CARG.del_perfil(str(e.id)) if e is Dictionary and str(e.id).begins_with("ammo:") else ""
					if c != "":
						lay[k][i] = null
						REJ.al_alijo(str(e.id), int(e.n))
						var w: String = armas.filter(func(q): return CARG.va_con(c, q[0]))[0][0]
						if MC.fisica(w):
							for l in MC.todos(w, ["arma", "vest", "belt", "bolsa", "pack"]):
								if int(MC.en(l).n) == 0 or CARG.tipo(str(MC.en(l).id)) == CARG.tipo(c):
									MC.meter(l, CARG.tipo(c))
						else:
							REJ._pasar(lay, c, int(e.n), ["vest", "belt", "bolsa", "pack"])})
	var cura := 0
	for k in lay:
		for e in lay[k]:
			if e is Dictionary and str(e.id) in CURAN:
				cura += int(e.n)
	if cura == 0:
		var hay := CURAN.any(func(id): return Profile._stash_have(id) > 0)
		o.append({"id": "cura", "icono": "curar", "t": "Vas sin nada para curarte", "d": "Una venda corta la sangre; un botiquín repone la vida.", "boton": "LLEVAR" if hay else "COMPRAR", "ir": "" if hay else "tienda", "hace": func():
			for id in CURAN:
				if Profile._stash_have(id) > 0:
					REJ.guardar(id, mini(Profile._stash_have(id), 3 if id == "bandage" else 1))})
	return o

static func arreglar(a: Dictionary) -> void:
	(a.hace as Callable).call()
	Profile.save()
	Profile.changed.emit()

# ------------------------------------------------------------------------------------------------ la hoja

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var f := ColorRect.new()
	f.color = Color(0.01, 0.015, 0.02, 0.78)
	f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(f)
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(c)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 0.98), 3, K.FUERTE, 1, 24, 18))
	c.add_child(p)
	_v = VBoxContainer.new()
	_v.custom_minimum_size.x = 860
	_v.add_theme_constant_override("separation", 8)
	p.add_child(_v)
	Profile.changed.connect(_armar)
	_armar()

func _armar() -> void:
	for c in _v.get_children():
		_v.remove_child(c)
		c.queue_free()
	var l := lista()
	_v.add_child(K.texto("ANTES DE ENTRAR" if not l.is_empty() else "TODO LISTO", 34, K.FUERTE if not l.is_empty() else K.VERDE, 800))
	if l.is_empty():
		_v.add_child(K.texto("Cargadores a mano, protección y curación: podés entrar.", 18, K.TEXTO, 500))
	for a in l:
		var r := Renglon.new()
		r.a = a
		r.custom_minimum_size = Vector2(860, 60)
		_v.add_child(r)
		var b := K.boton(a.boton, "", Vector2(178, 46), "fuerte" if a.get("grave", false) else "", 16)
		b.position = Vector2(860 - 186, 7)
		b.size = b.custom_minimum_size
		b.name = "arregla"
		b.pressed.connect(func():
			if str(a.get("ir", "")) != "":
				ir.emit(str(a.ir) + (":" + str(a.arma) if a.has("arma") else ""))
			else:
				Sfx.play_ui("nf_mochila", -8.0)
				arreglar(a))
		r.add_child(b)
	var aire := Control.new()
	aire.custom_minimum_size.y = 6
	_v.add_child(aire)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.alignment = BoxContainer.ALIGNMENT_END
	_v.add_child(h)
	var b1 := K.boton("CORREGIR" if not l.is_empty() else "VOLVER", "atras", Vector2(230, 58), "", 21)
	b1.name = "corregir"
	b1.pressed.connect(func(): corregir.emit())
	h.add_child(b1)
	var b2 := K.boton("ENTRAR IGUAL" if not l.is_empty() else "ENTRAR", "jugar", Vector2(260, 58), "fuerte", 22)
	b2.name = "entrar"
	b2.pressed.connect(func(): entrar.emit())
	h.add_child(b2)

class Renglon extends Control:
	var a := {}
	func _draw() -> void:
		var g: bool = a.get("grave", false)
		K.placa(self, Rect2(Vector2.ZERO, size), Color(K.PIZARRA, 0.9))
		K.barra(self, size.y, K.ROJO if g else K.FUERTE, 4.0)
		K.pinta_icono(self, str(a.icono), Vector2(32, size.y * 0.5), 26, K.ROJO if g else K.FUERTE)
		K.pinta(self, str(a.t), Vector2(60, 26), 20, K.TEXTO, 0, 700, false)
		K.pinta(self, str(a.d), Vector2(60, 48), 15, K.SUAVE, 0, 500, false)
