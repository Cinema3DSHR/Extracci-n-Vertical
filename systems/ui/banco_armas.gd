extends HBoxContainer
## LA HOJA DEL ARMA: se toca el arma y acá está TODO lo de ella (dueño 28/12/2026: «me toco en la parte donde está el fusil, puedo elegir la munición, ahí mismo las piezas; no que tenga que
## adivinar de abajo y de arriba»). La misma en la extracción (PREPARAR EQUIPO) y en las partidas rápidas (MI EQUIPO). Izquierda: con cuál cambiarla. Dos solapas:
##   MUNICIÓN Y CARGADORES  a la derecha las balas (elegir y comprar); abajo del arma, en la extracción, sus cargadores (cargadores_ui.gd)
##   PIEZAS                 sus rieles y partes (arriba, abajo, los costados, boca, cañón…), qué va en cada uno y qué cambia. Tocar una pieza la prueba puesta; el botón la compra, la pone o la
##                          saca. Lo que está en un riel se corre con ADELANTE y ATRÁS (systems/actor/rieles.gd dice hasta dónde y por qué).
## Con un arma que todavía no es tuya (`nueva`) se arma ANTES de comprar, como en Black Veil: se tocan las piezas, se ve cómo queda y cuánto suma
## todo, y se compra sola o así. Al comprarla queda puesta y el banco sigue abierto.
## Sin class_name (paquete de código).

signal comprada(arma: String)
signal otra                          ## COMPRAR OTRA ARMA
signal cerrar                        ## volver al operador

const K := preload("res://systems/ui/kit_ui.gd")
const RUI := preload("res://systems/ui/rejilla_ui.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const MC := preload("res://systems/inventory/mis_cargadores.gd")
const TIENDA := preload("res://systems/inventory/tienda.gd")
const EQUIPO := preload("res://systems/actor/equipo.gd")
const DOTACION := preload("res://systems/modes/dotacion.gd")
const VISOR := preload("res://systems/ui/visor_arma.gd")
const MIRA := preload("res://systems/ui/por_la_mira.gd")
const COMPRAR := preload("res://systems/ui/comprar_ui.gd")
const CUI := preload("res://systems/ui/cargadores_ui.gd")
const RIU := preload("res://systems/ui/rieles_ui.gd")
const RIE := preload("res://systems/actor/rieles.gd")
const TIPOS := ["hp", "std", "fl", "tr", "in", "ap"]          ## por nivel

var arma := ""
var rapida := false                  ## abierto desde MI EQUIPO de las partidas rápidas: las balas son las de esa bolsa (las piezas son las mismas: van con el arma)
var nueva := ""                      ## la que se está armando para comprar
var lugar := "balas"                 ## «balas» = la primera solapa; si no, el lugar que se está viendo en PIEZAS
var _ult_lugar := "mira"
var _que := "balas"                  ## en la primera solapa, a la derecha: «balas» o «cargs» (los tamaños de cargador)
var _carro := {}                     ## {lugar: pieza} elegidas para la que se va a comprar (y en qué riel va cada una)
var _dice := ""                      ## lo último que contestaron las reglas de los rieles
var _pie: VBoxContainer
var _prueba := ""                    ## pieza que se está probando
var _lista: VBoxContainer
var _op: VBoxContainer
var _lugares: HBoxContainer
var _cifras: GridContainer
var _tit: Label
var _llevar: Button
var _solapas: HBoxContainer
var _carg
var _tit2: Label
var _visor

func _ready() -> void:
	add_theme_constant_override("separation", 10)
	if arma != "" and Firearm.all_stats().has(arma) and not Profile.owned.has(arma):
		nueva = arma
	elif arma == "" or not Profile.owned.has(arma):
		arma = str(Profile.equipped.get("primary", ""))
	if arma == "":
		arma = str(Profile.equipped.get("secondary", ""))
	if arma == "" and not Profile.owned.is_empty():
		arma = str(Profile.owned[0])
	# --- tus armas
	var p := _panel()
	add_child(p)
	var sc := SafeScroll.new()
	sc.custom_minimum_size = Vector2(228, 0)
	p.add_child(sc)
	_lista = VBoxContainer.new()
	_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista.add_theme_constant_override("separation", 6)
	sc.add_child(_lista)
	# --- el arma
	var m := VBoxContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_theme_constant_override("separation", 8)
	add_child(m)
	var ca := HBoxContainer.new()
	ca.add_theme_constant_override("separation", 8)
	m.add_child(ca)
	var ti := VBoxContainer.new()
	ti.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ti.add_theme_constant_override("separation", -2)
	ca.add_child(ti)
	_tit = K.texto("", 30, K.TEXTO, 800)
	_tit.clip_text = true
	ti.add_child(_tit)
	_tit2 = K.texto("", 16, K.SUAVE, 500)
	_tit2.clip_text = true
	ti.add_child(_tit2)
	_llevar = K.boton("LLEVAR ÉSTA", "listo", Vector2(170, 50), "fuerte", 20)
	_llevar.name = "Llevar"
	_llevar.pressed.connect(func():
		if rapida:
			DOTACION.elegir_arma(arma)
		elif _puesta(arma):
			if not Profile.unequip(Profile.slot_for(arma)):
				_tit2.text = "El alijo está lleno."
				return
		else:
			Profile.equip(arma)
		Sfx.play_ui("nf_pieza", -6.0)
		refrescar())
	ca.add_child(_llevar)
	var vo := K.boton("MI EQUIPO", "persona", Vector2(140, 50), "", 18)
	vo.name = "Volver"
	vo.pressed.connect(func(): cerrar.emit())
	ca.add_child(vo)
	_solapas = HBoxContainer.new()
	_solapas.add_theme_constant_override("separation", 8)
	m.add_child(_solapas)
	for q in [["balas", "MUNICIÓN" if rapida else "MUNICIÓN Y CARGADORES", "municion"], ["piezas", "PIEZAS", "ajustes"]]:
		var b := K.boton(q[1], q[2], Vector2(0, 52), "", 21)
		b.name = "Solapa_" + q[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			_prueba = ""
			_toco_lugar = false
			_dice = ""
			lugar = "balas" if q[0] == "balas" else _ult_lugar
			refrescar())
		_solapas.add_child(b)
	_visor = VISOR.new()
	_visor.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_visor.carteles = true                                 # tocar una parte del arma es lo mismo que tocar su casilla
	_visor.toco.connect(func(q: String):
		if q == "carg" and _carg != null and not _comprando():      # el cargador no es una pieza: está con los cargadores
			_que = "cargs"
			q = "balas"
		lugar = q
		_prueba = ""
		_dice = ""
		_toco_lugar = true
		refrescar())
	_visor.corre.connect(func(k: int): _correr(func(pz: Dictionary, s: String) -> Dictionary: return RIE.ir(arma, pz, s, k)))
	m.add_child(_visor)
	if MIRA.se_puede():
		var bm := K.boton("POR LA MIRA", "mira", Vector2(170, 52), "", 18)      # con lo que estés probando, sin comprarlo
		bm.name = "PorLaMira"
		bm.pressed.connect(func(): MIRA.abrir(get_tree(), arma, _viendo))
		_solapas.add_child(bm)
	_lugares = HBoxContainer.new()
	_lugares.add_theme_constant_override("separation", 6)
	m.add_child(_lugares)
	_cifras = GridContainer.new()
	_cifras.columns = 2
	_cifras.add_theme_constant_override("h_separation", 22)
	_cifras.add_theme_constant_override("v_separation", 3)
	m.add_child(_cifras)
	if not rapida:
		_carg = CUI.new()
		_carg.dice.connect(func(t: String): _tit2.text = t)
		_carg.comprar.connect(func():
			_que = "cargs"
			_vista = arma
			refrescar()
			(_op.get_parent() as ScrollContainer).set_deferred("scroll_vertical", 0))
		m.add_child(_carg)
	_pie = VBoxContainer.new()
	_pie.add_theme_constant_override("separation", 6)
	m.add_child(_pie)
	# --- qué hay para ese lugar
	var q := _panel()
	add_child(q)
	var sc2 := SafeScroll.new()
	sc2.custom_minimum_size = Vector2(372, 0)
	q.add_child(sc2)
	_op = VBoxContainer.new()
	_op.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_op.add_theme_constant_override("separation", 6)
	sc2.add_child(_op)
	refrescar()                                  # se llena solo: hasta la 0.99.9, abierto desde MI EQUIPO quedaba en negro porque nadie lo refrescaba

## El banco sobre otra pantalla (MI EQUIPO, ARMERÍA): fondo liso, de `arriba` hasta abajo. Devuelve la hoja entera (con `banco` adentro): se cierra con queue_free().
static func hoja(padre: Control, id: String, rap: bool, arriba: float) -> Control:
	var h := Control.new()
	h.name = "HojaBanco"
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_top = arriba
	h.mouse_filter = Control.MOUSE_FILTER_STOP
	var f := ColorRect.new()
	f.color = K.NOCHE
	f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(f)
	var b: Control = load("res://systems/ui/banco_armas.gd").new()
	b.name = "Banco"
	b.rapida = rap
	b.arma = id
	b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.offset_left = 30
	b.offset_right = -30
	b.offset_top = 6
	b.offset_bottom = -20
	h.add_child(b)
	padre.add_child(h)
	return h

func _panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", K.caja(Color(K.NOCHE, 0.88), 2, K.LINEA, 1, 10, 10))
	return p

func elegir(id: String) -> void:
	arma = id
	_prueba = ""
	_dice = ""
	refrescar()

# ------------------------------------------------------------------------------------------------ dibujo

func refrescar() -> void:
	if _lista == null:
		return
	if not Profile.owned.has(arma) and arma != nueva:
		arma = str(Profile.owned[0]) if not Profile.owned.is_empty() else ""
	for c in _lista.get_children() + _op.get_children() + _lugares.get_children() + _cifras.get_children() + _pie.get_children():
		c.queue_free()
	if arma == "":
		_tit.text = "SIN ARMAS"
		return
	var l: Array = Profile.owned.duplicate()
	l = l.filter(func(id): return Firearm.all_stats().has(str(id)) and Profile.slot_for(str(id)) == Profile.slot_for(arma))
	l.sort_custom(func(a, b): return _orden(a) < _orden(b))
	if nueva != "" and not nueva in l:
		_lista.add_child(_fila_arma(nueva))
	for id in l:
		_lista.add_child(_fila_arma(str(id)))
	var bo := K.boton("COMPRAR OTRA", "tienda", Vector2(0, 50), "", 17)
	bo.name = "Otra"
	bo.pressed.connect(func(): otra.emit())
	_lista.add_child(bo)
	var compra := _comprando()
	var pz: Dictionary = _carro if compra else TIENDA.piezas(arma)
	if lugar != "balas":
		lugar = RIU.a_lugar(arma, pz, lugar)
	var ver := pz.duplicate()
	if _prueba != "":
		if _prueba in RIU.hay(arma, pz, lugar):
			_prueba = ""
		else:
			var pr := RIU.poner(arma, pz, _prueba, lugar)
			ver = pr.pz
			_dice = str(pr.no) if str(pr.no) != "" else str(pr.aviso)
	var lu: Array = RIU.lugares(arma, ver)
	if not rapida and not compra:
		lu.erase("carg")
	if lugar == "balas" and compra or (lugar != "balas" and not lugar in lu):
		lugar = str(lu[0]) if not lu.is_empty() else "balas"
	_visor.carteles = lugar != "balas"
	_visor.con_regla = _prueba == ""                                  # mientras se prueba una pieza no hay nada que correr todavía
	_mostrar(ver)
	var st: Dictionary = Firearm.all_stats()[arma]
	_tit.text = str(st.name).to_upper()
	_tit2.text = "%s · %s · %s" % [str(st.get("caliber", "")).trim_suffix(" postas"), Armory._cls_name(str(st.get("class", ""))), "%d piezas puestas" % PZ.puestas(TIENDA.sin_carg(pz)).size() if PZ.puestas(TIENDA.sin_carg(pz)).size() != 1 else "1 pieza puesta"]
	var en_balas := lugar == "balas"
	if lugar != _op_de:                                    # otro lugar: la lista arranca de arriba
		_op_de = lugar
		_vista = ""
		(_op.get_parent() as ScrollContainer).scroll_vertical = 0
	if not en_balas:
		_ult_lugar = lugar
	for b: Button in _solapas.get_children():
		if not str(b.name).begins_with("Solapa_"):
			continue
		b.visible = not compra
		var on: bool = (b.name == "Solapa_balas") == en_balas
		b.add_theme_stylebox_override("normal", K.caja(K.FUERTE if on else Color(K.PIZARRA, 0.92), 2, K.LINEA, 0 if on else 1))
		for c in ["font_color", "icon_normal_color", "font_hover_color", "icon_hover_color"]:
			b.add_theme_color_override(c, K.NOCHE if on else K.TEXTO)
	var puesta := _puesta(arma)
	_llevar.visible = not compra and not (puesta and rapida)
	_llevar.icon = load("res://systems/ui/iconos/%s.svg" % ("caja" if puesta else "listo"))
	_llevar.text = "  GUARDARLA" if puesta else "  LLEVAR ÉSTA"
	_llevar.add_theme_stylebox_override("normal", K.caja(Color(K.PIZARRA, 0.92) if puesta else K.FUERTE, 2, K.LINEA, 1 if puesta else 0))
	for c in ["font_color", "icon_normal_color", "font_hover_color", "icon_hover_color"]:
		_llevar.add_theme_color_override(c, K.TEXTO if puesta else K.NOCHE)
	_lugares.visible = not en_balas
	_cifras.visible = not en_balas or rapida
	if _carg:
		_carg.visible = en_balas and not compra
		_carg.arma = arma
		_carg.refrescar()
	if not en_balas:
		for q in lu:
			if not RIU.es_riel(str(q)) and lu.find(q) > 0 and RIU.es_riel(str(lu[lu.find(q) - 1])):      # los rieles por un lado, las partes por el otro
				var sp := Control.new()
				sp.custom_minimum_size = Vector2(6, 0)
				_lugares.add_child(sp)
			_lugares.add_child(_chip(str(q), pz))
	if _cifras.visible:
		_poner_cifras({} if compra else pz, ver)
	if compra:
		_tit2.text = "%s · %s · armala antes de comprarla: tocá una pieza y mirá cómo queda" % [str(st.get("caliber", "")).trim_suffix(" postas"), Armory._cls_name(str(st.get("class", "")))]
		_poner_pie(st)
	if lugar == "balas" and not compra and not rapida and not CUI.tipos(arma).is_empty():
		var hq := HBoxContainer.new()
		hq.add_theme_constant_override("separation", 6)
		for q in [["balas", "QUÉ BALA USA"], ["cargs", "SUS CARGADORES"]]:
			var bq := K.boton(q[1], "", Vector2(0, 44), "fuerte" if q[0] == _que else "", 16)
			bq.name = "Que_" + q[0]
			bq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bq.pressed.connect(func():
				_que = q[0]
				(_op.get_parent() as ScrollContainer).scroll_vertical = 0
				refrescar())
			hq.add_child(bq)
		_op.add_child(hq)
		if _que == "cargs":
			_op.add_child(_ayuda("Cada uno es una pieza aparte y sólo entra en su arma. Tocá uno que tengas para ponerlo."))
			_filas_cargador()
			return
	else:
		_op.add_child(K.texto("QUÉ BALA USA" if lugar == "balas" else ("RIEL · " + RIU.nombre(lugar) if RIU.es_riel(lugar) else RIU.nombre(lugar)), 22, K.FUERTE, 700))
	if lugar == "balas" and compra:
		return
	if lugar == "balas":
		_op.add_child(_nota_balas())
		for t in (["std", "hp", "tr", "in", "ap", "fl"] if Ammo.is_shotgun(arma) else TIPOS):
			var fb := _fila_bala(t)
			_op.add_child(fb)
			if t == (_bala() if rapida else Profile.ammo_type(arma)) and _vista != arma:      # al abrir, la elegida a la vista
				var era := arma
				(func():
					await get_tree().process_frame
					if is_instance_valid(fb) and fb.is_inside_tree() and not fb.is_queued_for_deletion():
						_vista = era
						(_op.get_parent() as ScrollContainer).scroll_vertical = int(maxf(fb.position.y - 60.0, 0.0))).call_deferred()
		return
	if lugar == "carg" and not compra:
		_op.add_child(_ayuda("Entran sólo en su arma. Tocá uno que tengas para ponerlo."))
		_filas_cargador()
		return
	if RIU.es_riel(lugar):
		_op.add_child(_ayuda(str(RIE.DICE[lugar])))
	if _dice != "":
		_op.add_child(_ayuda(_dice, K.FUERTE))
	if _prueba == "" and RIU.se_corre(arma, pz, lugar) != "":
		_op.add_child(_fila_correr(pz))
	if ver.has("laser") and str(ver.laser) in RIU.hay(arma, ver, lugar):
		_op.add_child(_fila_rayo(str(ver.laser)))
	var op := RIU.para(arma, lugar)
	var hay := RIU.hay(arma, pz, lugar)
	var orden := {"mira": 0, "mira2": 1, "abajo": 0, "laser": 1, "lado": 2}
	var suyas: Array = TIENDA.propias(arma)
	op.sort_custom(func(a, b): return [0 if a in hay else 1, orden.get(str(PZ.ficha(a).s), 0), 0 if a in suyas or Profile._stash_have("pz_" + a) > 0 else 1, int(PZ.ficha(a).precio)] < [0 if b in hay else 1, orden.get(str(PZ.ficha(b).s), 0), 0 if b in suyas or Profile._stash_have("pz_" + b) > 0 else 1, int(PZ.ficha(b).precio)])
	for i in op:
		_op.add_child(_fila_pieza(str(i), str(i) in hay, pz))

func _ayuda(t: String, c := K.SUAVE) -> Label:
	var a := K.texto(t, 15, c, 500)
	a.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return a

## Lo que está en el riel, un centímetro más adelante o más atrás. En el tope dice por qué no se puede más.
func _correr(f: Callable) -> void:
	var pz: Dictionary = _carro if _comprando() else TIENDA.piezas(arma)
	var s := RIU.se_corre(arma, pz, lugar)
	if s == "" or _prueba != "":
		return
	var r: Dictionary = f.call(pz, s)
	_dice = str(r.no)
	_toco_lugar = true
	if _dice == "":
		Sfx.play_ui("nf_pieza", -9.0)
		if _comprando():
			_carro = r.pz
		else:
			TIENDA.dejar(arma, r.pz)
	refrescar()
func _fila_correr(pz: Dictionary) -> Control:
	var s := RIU.se_corre(arma, pz, lugar)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	for q in [["Adelante", "ADELANTE", -1], ["Atras", "ATRÁS", 1]]:
		var b := K.boton(q[1], "", Vector2(0, 50), "", 18)
		b.name = q[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.modulate.a = 1.0 if str(RIE.mover(arma, pz, s, q[2]).no) == "" else 0.45
		b.pressed.connect(func(): _correr(func(p: Dictionary, x: String) -> Dictionary: return RIE.mover(arma, p, x, q[2])))
		h.add_child(b)
	v.add_child(h)
	v.add_child(K.texto("%s: %s" % [PZ.nombre(str(pz[s])), RIU.esta(pz, s).to_lower()], 15, K.TEXTO, 600))
	return v

func _puesta(id: String) -> bool:
	return (id in [DOTACION.arma("primary"), DOTACION.arma("secondary")]) if rapida else (Profile.equipped.get("primary") == id or Profile.equipped.get("secondary") == id)

## Se lo sacaste (en extracción cada cargador es una pieza): el arma se dibuja con el brocal vacío.
func _sin_cargador() -> bool:
	return _carg != null and not _comprando() and MC.fisica(arma) and MC.puesto(arma).is_empty()
func _comprando() -> bool:
	return arma != "" and arma == nueva and not Profile.owned.has(arma)

## Lo que suma y los tres botones: lo recomendado que alcance, comprarla sola, o comprarla así.
func _poner_pie(st: Dictionary) -> void:
	var sola := Profile.weapon_price(arma)
	var asi: int = TIENDA.precio_asi(arma, _carro)
	var falta := maxi((asi if not _carro.is_empty() else sola) - Profile.credits, 0)
	var t := K.texto("Arma %s CR  +  piezas %s CR  =  %s CR" % [Armory._fmt(sola), Armory._fmt(asi - sola), Armory._fmt(asi)] + ("   ·   te faltan %s" % Armory._fmt(falta) if falta > 0 else ""), 18, K.ROJO if falta > 0 else K.FUERTE, 700)
	_pie.add_child(t)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	_pie.add_child(h)
	var rec: Dictionary = TIENDA.recomendada(arma, maxi(Profile.credits - sola, 0))
	var b := K.boton("  RECOMENDADA", "ajustes", Vector2(0, 50), "", 17)
	b.name = "Recomendada"
	b.disabled = rec.is_empty() or rec == _carro
	b.pressed.connect(func():
		_carro = rec
		_toco_lugar = false
		refrescar())
	h.add_child(b)
	var lleno := Profile.stash_free() < 1
	b = K.boton("ALIJO LLENO" if lleno else "COMPRAR SOLA · %s" % Armory._fmt(sola), "", Vector2(0, 50), "fuerte" if _carro.is_empty() else "", 17)
	b.name = "Sola"
	b.disabled = not Profile.can_buy_weapon(arma)
	b.pressed.connect(func(): _comprar({}))
	h.add_child(b)
	b = K.boton("COMPRAR ASÍ · %s" % Armory._fmt(asi), "", Vector2(0, 50), "" if _carro.is_empty() else "fuerte", 17)
	b.name = "Asi"
	b.disabled = _carro.is_empty() or lleno or Profile.credits < asi
	b.pressed.connect(func(): _comprar(_carro.duplicate()))
	h.add_child(b)
	for q in h.get_children():
		q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
func _comprar(pz: Dictionary) -> void:
	var id := arma
	COMPRAR.abrir(self, {"nom": str(Firearm.all_stats()[id].name), "txt": "Sola, sin piezas." if pz.is_empty() else "Con %d piezas puestas." % PZ.puestas(pz).size(), "e": {"t": "weapon", "id": id, "n": 1},
		"precio": Profile.weapon_price(id) if pz.is_empty() else TIENDA.precio_asi(id, pz), "hace": func(_n: int) -> bool: return _ya_comprada(id, pz)})
func _ya_comprada(id: String, pz: Dictionary) -> bool:
	if not TIENDA.comprar_asi(id, pz):
		return false
	nueva = ""
	_carro = {}
	_toco_lugar = false
	comprada.emit(id)                                     # la pantalla que lo abrió la pone donde corresponde
	refrescar()
	return true

func _orden(id) -> Array:
	return [0 if Profile.equipped.get("primary") == id else (1 if Profile.equipped.get("secondary") == id else 2), str(Firearm.all_stats()[id].get("class", "")), str(id)]

var _viendo := {}
func _mostrar(pz: Dictionary) -> void:
	_viendo = pz.duplicate()
	_visor.lugar = lugar if _toco_lugar else ""
	_visor.mostrar(arma, pz, _sin_cargador())
	if _prueba != "" or ((RIU.es_riel(lugar) or lugar in pz) and _toco_lugar):                 # se acerca a lo que se está mirando
		_visor.enfocar(lugar, 2.3 if RIU.es_riel(lugar) else 1.7)
	else:
		_visor.entera()
var _vista := ""
var _op_de := ""
var _toco_lugar := false

func _chip(q: String, pz: Dictionary) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 84)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var on := q == lugar
	var id := ""
	if q == "balas":
		id = "ammo:" + Ammo.item_id(arma, _bala())
	elif not RIU.hay(arma, pz, q).is_empty():
		id = "pz_" + str(RIU.hay(arma, pz, q)[-1])
	c.draw.connect(func():
		var r := Rect2(Vector2.ZERO, c.size)
		if id != "":
			RUI.pinta_objeto(c, r, {"t": "supply", "id": id, "n": 1}, false, on)
		else:
			c.draw_rect(r, Color(0.045, 0.058, 0.075, 0.9))
			c.draw_rect(r.grow(-0.5), Color(0.30, 0.37, 0.44, 0.5), false, 1.0)
			K.pinta(c, "+", Vector2(r.size.x * 0.5, 56), 30, Color(K.SUAVE, 0.55), 1, 500, false)
		K.pinta(c, "BALAS" if q == "balas" else RIU.corto(q), Vector2(6, 16), 13 if K.letra(600).get_string_size(RIU.corto(q), HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x < r.size.x - 8 else 11, K.TEXTO, 0, 600)
		if on:
			c.draw_rect(r.grow(-1.0), K.FUERTE, false, 2.0))
	_tocable(c, func():
		lugar = q
		_prueba = ""
		_dice = ""
		_toco_lugar = true
		refrescar())
	return c

func _tocable(c: Control, f: Callable) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	c.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				c.set_meta("p", ev.position)
			elif c.has_meta("p") and ev.position.distance_to(c.get_meta("p")) < 14.0:
				Sfx.play_ui("ui_click", -14.0)
				f.call())

func _fila_arma(id: String) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(220, 82)
	var sin := id == nueva and not Profile.owned.has(id)
	var e := {"t": "weapon", "id": id, "n": 1}
	c.draw.connect(func():
		var r := Rect2(Vector2.ZERO, c.size)
		RUI.pinta_objeto(c, r, e, false, id == arma)
		K.pinta(c, str(Firearm.all_stats()[id].name), Vector2(7, 17), 15, K.TEXTO, 0, 600)
		if _puesta(id):
			K.pinta(c, "LA LLEVÁS", Vector2(7, r.size.y - 8), 13, K.VERDE, 0, 700)
		if sin:
			K.pinta(c, "SIN COMPRAR", Vector2(7, r.size.y - 8), 13, K.FUERTE, 0, 700)
		if id == arma:
			c.draw_rect(r.grow(-1.0), K.FUERTE, false, 2.0))
	_tocable(c, func(): elegir(id))
	return c

## Fila de la derecha: foto, nombre, qué hace, y el botón.
func _fila(ic: String, nom: String, txt: String, marca: String, bt: String, on: bool, puede: bool, fuerte: bool, toca: Callable, hace: Callable) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", K.caja(Color(0.05, 0.065, 0.084), 2, K.FUERTE if on else Color(K.LINEA, 0.22), 2 if on else 1, 8, 7))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	var f := Control.new()
	f.custom_minimum_size = Vector2(76, 76)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	f.draw.connect(func(): RUI.pinta_objeto(f, Rect2(Vector2.ZERO, f.size), RUI.muestra(ic)))
	h.add_child(f)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	var h2 := HBoxContainer.new()
	h2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(h2)
	var n := K.texto(nom, 18, K.TEXTO, 700)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.clip_text = true
	h2.add_child(n)
	h2.add_child(K.texto(marca, 14, RUI.COL[RUI.nivel(ic)].lightened(0.25), 700))
	var t := K.texto(txt, 14, K.SUAVE, 500)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.add_theme_constant_override("line_spacing", -2)
	v.add_child(t)
	if bt != "":
		var b := K.boton(bt, "", Vector2(0, 38), "fuerte" if fuerte else "", 15)
		b.disabled = not puede
		b.pressed.connect(hace)
		v.add_child(b)
	if toca.is_valid():
		_tocable(p, toca)
	return p

## Cada arma lleva sus piezas: las que ya son de ésta se ponen y se sacan gratis; una suelta del depósito queda en ésta; comprarla es para ésta.
func _fila_pieza(i: String, puesta: bool, pz: Dictionary) -> Control:
	var f := PZ.ficha(i)
	var s := str(f.s)
	var r := RIU.poner(arma, pz, i, lugar) if not puesta else {"no": ""}
	var otro := RIU.en_otro(arma, pz, i, lugar)
	var txt := str(r.no) if str(r.no) != "" else ("Ahora está %s. Moverla es gratis." % str(RIE.EN[otro]) if otro != "" else str(f.d))
	if _comprando():
		var pr0: int = TIENDA.cuesta(arma, i)
		var va: bool = TIENDA.se_puede(arma, i) and str(r.no) == ""
		var cambia := func():
			if puesta:
				var q := RIU.sacar(arma, _carro, s)
				_carro = q.pz
				_dice = str(q.aviso)
			elif va:
				_carro = r.pz
				_dice = str(r.aviso)
			_toco_lugar = true
			refrescar()
		return _fila("pz_" + i, str(f.n), txt, "PUESTA" if puesta else "NIVEL %d" % int(f.tier), "SACAR" if puesta else ("ACÁ NO" if str(r.no) != "" else ("SE VENDE DESDE EL NIVEL %d" % TIENDA.nivel_pide("pz_" + i) if not va
			else ("PASARLA ACÁ" if otro != "" else ("PONER · YA LA TENÉS" if pr0 == 0 else "PONER · +%s CR" % Armory._fmt(pr0))))), puesta, puesta or va, false, cambia, cambia)
	var suya: bool = i in TIENDA.propias(arma)
	var hay := Profile._stash_have("pz_" + i)
	var pr: int = TIENDA.precio("pz_" + i)
	var niv: int = TIENDA.nivel_pide("pz_" + i)
	var no: bool = Progression.level() < niv
	var bt := "SACAR" if puesta else ("ACÁ NO" if str(r.no) != "" else ("PASARLA ACÁ" if otro != "" else ("PONER" if suya else ("PONER LA SUELTA · QUEDA EN ESTA ARMA" if hay > 0 else ("SE VENDE DESDE EL NIVEL %d" % niv if no else "COMPRAR · %s CR" % Armory._fmt(pr))))))
	return _fila("pz_" + i, str(f.n), txt, "PUESTA" if puesta else ("DE ESTA ARMA" if suya else ("SUELTAS %d" % hay if hay > 0 else "NIVEL %d" % int(f.tier))), bt, puesta or _prueba == i,
		puesta or (str(r.no) == "" and (suya or hay > 0 or (Profile.credits >= pr and not no))), not puesta and str(r.no) == "" and (suya or hay > 0),
		func():
			_prueba = "" if puesta or _prueba == i or str(r.no) != "" else i
			_dice = str(r.no)
			_toco_lugar = true
			refrescar(),
		func():
			_prueba = ""
			_toco_lugar = true
			if puesta:
				var q := RIU.sacar(arma, TIENDA.piezas(arma), s)
				_dice = str(q.aviso)
				TIENDA.dejar(arma, q.pz)
			elif suya or hay > 0:
				_dice = str(r.aviso)
				TIENDA.dejar(arma, r.pz)
			else:
				COMPRAR.abrir(self, {"nom": str(f.n), "txt": "Queda puesta en tu %s." % str(Firearm.all_stats()[arma].name), "e": {"t": "supply", "id": "pz_" + i, "n": 1}, "precio": pr,
					"hace": func(_n: int) -> bool:
						_dice = str(r.aviso)
						return TIENDA.comprar_piezas(arma, r.pz)})
				return
			Sfx.play_ui("nf_pieza", -5.0)
			refrescar())

func _bala() -> String:
	return DOTACION.bala(arma, false) if rapida else Profile.ammo_type(arma)

func _fila_bala_rapida(t: String) -> Control:
	var id: String = DOTACION.id_bala(arma, t)
	var n: int = DOTACION.hay(id)
	var d: Dictionary = (Ammo.data().shotgun_types if Ammo.is_shotgun(arma) else Ammo.data().types)[t]
	var p: Array = DOTACION.paquete_bala(arma, t)
	return _fila(id, PZ.nombre_bala(arma, t), "%s. %s" % [PZ.bala_dice(arma, t), str(d.text)], ("SIN LÍMITE" if t == "std" else "TENÉS %d" % n) + (" · ELEGIDA" if _bala() == t else ""),
		"" if t == "std" else "COMPRAR · %d por %s CR" % [int(p[0]), Armory._fmt(int(p[1]))], _bala() == t, Profile.credits >= int(p[1]), false,
		func():
			if t == "std" or n > 0:
				DOTACION.elegir_bala(arma, t),
		func():
			COMPRAR.abrir(self, {"nom": PZ.nombre_bala(arma, t), "txt": "Para las partidas rápidas. Se gastan sólo las que tirás.", "e": {"t": "supply", "id": id, "n": 1}, "precio": int(p[1]), "max": 99,
				"por": int(p[0]), "unidad": "cartuchos" if Ammo.is_shotgun(arma) else "balas", "hace": func(c: int) -> bool:
					if not DOTACION.comprar({id: int(p[0]) * c}, int(p[1]) * c):
						return false
					DOTACION.elegir_bala(arma, t)
					return true}))

func _fila_bala(t: String) -> Control:
	if rapida:
		return _fila_bala_rapida(t)
	var k := Ammo.item_id(arma, t)
	var it := Ammo.item(arma, t)
	var d: Dictionary = (Ammo.data().shotgun_types if Ammo.is_shotgun(arma) else Ammo.data().types)[t]
	var hay := Profile.rounds(arma, t)
	var on := Profile.ammo_type(arma) == t
	var pr: int = TIENDA.precio("ammo:" + k)
	var niv: int = TIENDA.nivel_pide("ammo:" + k)
	var no: bool = Progression.level() < niv
	return _fila("ammo:" + k, PZ.nombre_bala(arma, t), "%s. %s" % [PZ.bala_dice(arma, t), str(d.text)], "ELEGIDA" if on else ("TENÉS %d" % hay if hay > 0 else "NO TENÉS"),
		"SE VENDE DESDE EL NIVEL %d" % niv if no else "COMPRAR · caja de %d a %s CR" % [int(it.get("box", 0)), Armory._fmt(pr)], on, Profile.credits >= pr and not no, false,
		func(): Profile.select_ammo(arma, t),
		func():
			COMPRAR.de_tienda(self, "ammo:" + k, func(_c): Profile.select_ammo(arma, t), PZ.nombre_bala(arma, t), "Van sueltas a tu alijo: con ellas llenás los cargadores."))

## Las balas de la extracción y las de las partidas rápidas son dos cuentas aparte.
func _nota_balas() -> Control:
	var n := K.texto(("Tocá una para elegirla. Entran %d por vida; la común no se acaba." % maxi(DOTACION.tope(arma, _bala()), int(PZ.cifras(arma, TIENDA.piezas(arma)).mag))) if rapida
		else "Tocá una para elegirla: con ésa se llenan los cargadores. Cada cargador puede llevar una distinta.", 14, K.VERDE, 500)
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return n

## Con un láser puesto: de qué color tira el rayo en esta arma. No cuesta nada y se cambia cuando uno quiera.
func _fila_rayo(pieza: String) -> Control:
	var verde := PZ.rayo_verde(arma, str(PZ.ficha(pieza).get("rayo", "")) == "verde")
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	var t := K.texto("COLOR DEL RAYO", 15, K.SUAVE, 600)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	for c in ["rojo", "verde"]:
		var on: bool = (c == "verde") == verde
		var b := K.boton("   " + c.to_upper(), "", Vector2(112, 44), "fuerte" if on else "", 16)
		b.name = "rayo_" + c
		b.draw.connect(func(): b.draw_rect(Rect2(9, b.size.y * 0.5 - 7, 14, 14), Color(0.93, 0.10, 0.06) if c == "rojo" else Color(0.10, 0.80, 0.24)))
		b.pressed.connect(func():
			Profile.selected["rayo:" + arma] = c
			Profile.save()
			refrescar())
		h.add_child(b)
	return h

## Los tamaños de cargador que existen para esta arma: cada uno es un objeto, se compra y se cambia. No es una mejora del arma.
func _filas_cargador() -> void:
	for q in CUI.tipos(arma):
		var falta: bool = Progression.level() < int(q.nivel)
		var tiene: bool = int(q.tengo) > 0
		_op.add_child(_fila(str(q.id), str(q.nom), str(q.txt), ("PUESTO · TENÉS %d" % int(q.tengo) if int(q.tengo) > 1 else "PUESTO") if q.puesto else ("TENÉS %d" % int(q.tengo) if tiene else "NO TENÉS"),
			"SE VENDE DESDE EL NIVEL %d" % int(q.nivel) if falta else "COMPRAR · %s CR" % Armory._fmt(int(q.precio)), q.puesto, not falta and Profile.credits >= int(q.precio), false,
			func():
				if not q.puesto and tiene and CUI.poner_tipo(arma, str(q.tam)):
					Sfx.play_ui("nf_pieza", -6.0)
				refrescar(),
			func(): CUI.comprar_tipo(self, str(q.id), func(_n): refrescar())))

func _poner_cifras(pz: Dictionary, ver: Dictionary) -> void:
	var t := _bala()
	var a := PZ.cifras(arma, pz, t)
	var b := PZ.cifras(arma, ver, t)
	var mx := Armory._maxes()
	var filas := [
		["Daño", float(a.damage) * maxf(float(a.pellets), 1), float(b.damage) * maxf(float(b.pellets), 1), mx.dmg, "%d", false],
		["Firmeza", float(a.recoil), float(b.recoil), mx.recoil, "%.1f°", true],
		["Precisión", float(a.spread), float(b.spread), mx.spread, "%.1f°", true],
		["Sin apuntar", float(a.spread) * float(a.get("pz_cadera", 1.0)), float(b.spread) * float(b.get("pz_cadera", 1.0)), mx.spread, "%.1f°", true],
		["Apuntar rápido", 100.0 * float(a.get("pz_mira", 1.0)), 100.0 * float(b.get("pz_mira", 1.0)), 130.0, "%d %%", false],
		["Alcance", float(a.range), float(b.range), mx.range, "%d m", false],
		["Tiros", float(a.mag), float(b.mag), mx.mag, "%d", false],
		["Se oye a", float(a.get("noise", 40)), float(b.get("noise", 40)), 80.0, "%d m", true]]
	for f in filas:
		var c := Control.new()
		c.custom_minimum_size = Vector2(0, 25)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var k0 := clampf((1.0 - float(f[1]) / float(f[3]) * 0.9) if f[5] else float(f[1]) / float(f[3]), 0.02, 1.0)
		var k1 := clampf((1.0 - float(f[2]) / float(f[3]) * 0.9) if f[5] else float(f[2]) / float(f[3]), 0.02, 1.0)
		c.draw.connect(func():
			var x := 108.0
			var an := c.size.x - x - 66.0
			K.pinta(c, f[0], Vector2(0, 17), 15, K.SUAVE, 0, 500, false)
			c.draw_rect(Rect2(x, 10, an, 5), Color(1, 1, 1, 0.10))
			c.draw_rect(Rect2(x, 10, an * minf(k0, k1), 5), K.TEXTO)
			if absf(k1 - k0) > 0.002:
				c.draw_rect(Rect2(x + an * minf(k0, k1), 10, an * absf(k1 - k0), 5), K.VERDE if k1 > k0 else K.ROJO)
			K.pinta(c, f[4] % f[2], Vector2(c.size.x, 17), 16, K.TEXTO if absf(k1 - k0) < 0.002 else (K.VERDE if k1 > k0 else K.ROJO), 2, 700, false))
		_cifras.add_child(c)
