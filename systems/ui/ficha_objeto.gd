extends VBoxContainer
## FICHA de lo elegido (alijo, mochila en partida): nombre, para qué sirve, sus números y los botones de lo que se puede hacer. Sin class_name.

const K := preload("res://systems/ui/kit_ui.gd")
const REJ := preload("res://systems/inventory/rejilla.gd")
const RUI := preload("res://systems/ui/rejilla_ui.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const TIENDA := preload("res://systems/inventory/tienda.gd")
const ENCARGOS := preload("res://systems/modes/encargos.gd")
const FRENA := preload("res://systems/ui/frena_ui.gd")
const QUE := {
	"bandage": "Para la sangre: la vida deja de bajar y se queda donde está. No repone vida. En el cuello sólo la frena. De pie, 2,4 s.",
	"torniquete": "Lo más rápido para un brazo o una pierna: 1,7 s, de pie, y ese miembro no vuelve a sangrar. No repone vida.",
	"medkit": "Cierra todos los sangrados y repone hasta 100 de vida. De rodillas, 5,5 s: buscá dónde cubrirte. Lo que no uses, queda.",
	"surgical_kit": "Opera: sangrados, huesos rotos y toda la vida. Lo único que cierra una herida de cuello. De rodillas, 8 s.",
	"inj_life": "Sube 50 de vida, de pie, en 1,6 s. No para la sangre: si estás sangrando, primero la venda.", "inj_adrenaline": "Corrés más rápido durante 15 segundos.",
	"analgesico": "Un minuto sin renguear y con el pulso firme, aunque tengas un hueso roto.", "placa_rep": "Cambia la placa más gastada del chaleco sin salir del edificio. De rodillas, 4 s.",
	"inj_stamina": "Un minuto y medio corriendo sin cansarte, y recuperás el aire de golpe. De pie, 1,6 s.",
	"diamante_negro": "Clase NEGRA, de colección. No hay dos iguales: si salís con él, es lo que más vale del edificio.", "moneda_negra": "Clase NEGRA, de colección. La dan una sola vez a quien sale de NIGHTFALL.",
	"g_frag": "Explota a los 3,5 s: esquirlas a 8 m.", "g_smoke": "Tapa la vista unos 15 s.", "g_stun": "Aturde y encandila al que la mire.", "g_incendiary": "Cierra un paso con fuego.",
	"keycard": "Abre una puerta."}

## De qué color es la punta de cada tipo de bala (el mismo del dibujo del cargador).
const PUNTA := {"hp": "punta gris, hueca", "std": "punta de cobre", "tr": "punta roja", "in": "punta azul", "ap": "punta negra", "fl": "punta verde"}
var _av := ""
var _av_t := 0.0
var _e := {}
var _a := []
var nada := "Tocá algo para ver qué es. Dos toques: lo llevás o lo guardás. Manteniendo apretado, lo arrastrás."

var rollo := false                      ## lo que no entra se corre con el dedo; los botones quedan siempre abajo, a la vista
var cuerpo := true                      ## sin nada elegido, muestra qué frena lo que llevás puesto

func _init(ancho := 384.0) -> void:
	add_theme_constant_override("separation", 4)
	custom_minimum_size.x = ancho

## Mensaje corto que ocupa la ficha un momento.
func aviso(t: String) -> void:
	_av = t
	_av_t = 2.6
	_armar()
func _process(dt: float) -> void:
	if _av_t > 0.0:
		_av_t -= dt
		if _av_t <= 0.0:
			_av = ""
			_armar()

func mostrar(e: Dictionary, acciones: Array) -> void:
	_e = e
	_a = acciones
	_armar()

func _armar() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var en: VBoxContainer = self
	if rollo:
		var sc := SafeScroll.new()
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		add_child(sc)
		en = VBoxContainer.new()
		en.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		en.add_theme_constant_override("separation", 4)
		sc.add_child(en)
	if _av != "":
		en.add_child(_parrafo(_av, K.FUERTE, 18))
	if _e.is_empty():
		if _av == "":
			en.add_child(_parrafo(nada, K.SUAVE, 16))
		if _av == "" and cuerpo:
			en.add_child(_parrafo("LO QUE LLEVÁS PUESTO, CONTRA UN FUSIL COMÚN", K.SUAVE, 13))
			en.add_child(FRENA.nuevo(FRENA.cuerpo(Profile.worn)))
		return
	var d: Array = _e.txt if _e.has("txt") else datos(_e)
	var t := K.texto(d[0], 21, K.TEXTO, 700)
	t.clip_text = true
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	en.add_child(t)
	var nv: int = RUI.nivel_e(_e)
	if nv > 0:
		en.add_child(_parrafo("%s · %s" % [RUI.CLASE[nv], RUI.RAREZA[nv]] if nv == 6 else "NIVEL %s · %s" % [RUI.CLASE[nv], RUI.RAREZA[nv]], RUI.COL[nv].lightened(0.25), 15))
	if d[1] != "":
		en.add_child(_parrafo(d[1], RUI.COL[RUI.nivel_e(_e)].lightened(0.25), 15))
	if d[2] != "" and _av == "":
		en.add_child(_parrafo(d[2], K.SUAVE, 15))
	if _av == "":
		for q in FRENA.de(("eq_" if str(_e.get("t", "")) in ["gear", "worn"] else "") + str(_e.get("id", "")), float(_e.get("dur", -1.0))):
			if q[0] != "":
				en.add_child(_parrafo(q[0], K.SUAVE, 13))
			en.add_child(FRENA.nuevo(q[1]))
	if not rollo:
		var aire := Control.new()
		aire.size_flags_vertical = Control.SIZE_EXPAND_FILL
		add_child(aire)
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 6)
	f.add_theme_constant_override("v_separation", 6)
	add_child(f)
	for q in _a:
		var b := K.boton(q[0], q[1], Vector2(0, 42), "fuerte" if q[3] else "", 16)
		b.disabled = not q[4]
		b.pressed.connect(q[2])
		f.add_child(b)

func _parrafo(t: String, c: Color, n: int) -> Label:
	var l := K.texto(t, n, c, 500)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_constant_override("line_spacing", -2)
	return l

## [nombre, números, para qué sirve]
static func datos(e: Dictionary) -> Array:
	var id := str(e.id)
	if str(e.t) in ["weapon", "wslot"]:
		id = PZ.id_arma(id, TIENDA.piezas(id))
	elif str(e.t) in ["gear", "worn"]:
		id = "eq_" + id
	if id.begins_with("w_"):
		var ar := id.substr(2).get_slice("+", 0)
		var pz := PZ.de_id(id)
		var s := PZ.cifras(ar, pz)
		return [str(Firearm.all_stats()[ar].name) + (" NEGRA" if PZ.es_negra(id) else ""), "%s · %d de daño · %d tiros · patada %.1f°" % [str(s.get("caliber", "")), int(s.damage), int(s.mag), float(s.recoil)],
			" · ".join(PZ.puestas(pz).map(func(i): return PZ.nombre(i))) if not pz.is_empty() else "Sin piezas: se le ponen en ARMAS."]
	if id.begins_with("eq_"):
		var g := Gear.def(id.substr(3).get_slice("@", 0))
		if "@" in id:
			e = {"dur": float(id.get_slice("@", 1))}
		var p := []
		if float(g.get("dur", 0)) > 0.0:
			p.append("aguanta %d de %d" % [int(e.get("dur", g.dur)), int(g.dur)])
		if int(g.get("slots", 0)) > 0:
			p.append("%d casillas" % int(g.slots))
		if float(g.get("kg", 0)) > 0.0:
			p.append("%s kg" % str(snappedf(float(g.kg), 0.1)).replace(".", ","))
		return [str(g.name), " · ".join(p), str(g.get("desc", ""))]
	if RUI.CARG.es(id):
		var q: Array = datos({"t": "supply", "id": RUI.CARG.bala(id), "n": 1})
		var a_mano: bool = str(e.get("kind", "")) in RUI.CARG.A_MANO
		var va: Array = RUI.CARG.armas_de(id)
		var en := "Va en: %s%s. " % [", ".join(va.slice(0, 5)), " y %d más" % (va.size() - 5) if va.size() > 5 else ""] if not va.is_empty() else ""
		return [REJ.def(id).name, ("Entran %d · viene vacío" % RUI.CARG.cabe(id)) if e.get("cat", false) else "Vacío · entran %d" % RUI.CARG.cabe(id) if int(e.get("n", 0)) < 1 else "%d de %d · %s" % [int(e.get("n", 0)), RUI.CARG.cabe(id), str(Ammo.data().items.get(RUI.CARG.bala(id).substr(5), {}).get("name", "")).get_slice(" · ", 1)],
			en + ("A mano: lo usa el botón RECARGAR. " if a_mano else ("En la mochila no se puede recargar con el botón: pasalo al chaleco o al cinturón. " if e.has("kind") else "")) + str(q[1]).get_slice(" · ", 1) + "."]
	if id.begins_with("ammo:") or id.begins_with("ammo_"):
		var k := id.substr(5)
		var it: Dictionary = Ammo.data().items.get(k, {})
		var tp: Dictionary = (Ammo.data().shotgun_types if str(it.get("caliber", "")).begins_with("12") else Ammo.data().types).get(str(it.get("type", "std")), {})
		var de := ""
		for w in [str(Profile.equipped.get("primary", "")), str(Profile.equipped.get("secondary", ""))] + Profile.owned:      # con números de un arma tuya, si tenés
			if Firearm.all_stats().has(w) and Ammo.item_id(w, "std").trim_suffix("_std") == k.trim_suffix("_" + str(it.get("type", "std"))):
				de = "%s: %s" % [str(Firearm.all_stats()[w].name), PZ.bala_dice(w, str(it.get("type", "std")))]
				break
		return [str(it.get("name", k)), "%s · %s · %s CR cada una" % [PUNTA.get(str(it.get("type", "std")), "") if not str(it.get("caliber", "")).begins_with("12") else "cartucho", de if de != "" else "daño ×%.2f" % float(tp.get("dmg", 1)), str(snappedf(float(TIENDA.precio("ammo:" + k)) / maxf(float(it.get("box", 1)), 1.0), 0.1)).replace(".", ",")], str(tp.get("text", ""))]
	if id.begins_with("pz_"):
		var f := PZ.ficha(id.substr(3))
		return [str(f.n), PZ.nombre_lugar(str(f.s)), str(f.d)]
	var df := REJ.def(id)
	var v := int(df.get("value", 0))
	return ["%s%s" % [str(df.get("name", id)), "  ×%d" % int(e.n) if int(e.get("n", 1)) > 1 else ""], "vale %s CR%s" % [Armory._fmt(v), " cada uno" if int(e.get("n", 1)) > 1 else ""] if v > 0 and not QUE.has(id) else "", str(QUE.get(id, df.get("t", _para(id, df))))]

## Lo de valor dice para qué sirve: quién lo pide, qué mejora del refugio lo usa.
static func _para(id: String, df: Dictionary) -> String:
	var u: String = ENCARGOS.usos(id)
	return "Lo piden: %s." % u if u != "" else str(df.get("d", "Se vende o se cambia en el trueque de la tienda."))
