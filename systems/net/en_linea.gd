extends "res://systems/net/online.gd"
## LA CUENTA Y EL SERVIDOR (30/12/2026). Se le pone encima al autoload «Online» al abrir el juego (`poner`), porque online.gd viaja adentro del APK y no se puede cambiar.
##  · Tres maneras de jugar: con CUENTA, como INVITADO (cuenta sin correo: después se le puede poner) y SIN CONEXIÓN. El progreso sin conexión es otro, vive sólo en el
##    teléfono y nunca pasa a la cuenta.
##  · Con cuenta o invitado manda el servidor: cada cambio de la partida se sube y él dice si las cuentas dan (supabase/migrations/20261230000000_mundo.sql). Si no dan,
##    vuelve lo que él tiene. Sin red se sigue jugando a las rápidas y lo que cambió se sube después.
##  · La extracción se abre y se cierra en el servidor: presta los rivales, dice cuántos son, qué evento hay y qué es lo mejor que hay en el edificio. Si la red se corta
##    adentro, se sigue: el resultado queda anotado y sale cuando vuelve.
## Cómo funciona entero: docs/SERVIDOR.md. Sin class_name (paquete de código).

signal aviso(texto)
signal novedades                                  ## cambió algo que el menú muestra (evento, regalo, nombre)

const QUIEN := "user://quien.json"
const LOCAL := "user://perfil_local.json"
const TRAS := 5.0                                 ## s sin cambios antes de subir
const DE_NUEVO := 25.0                            ## s entre intentos cuando no hay red
const NO_CIERRA := "El servidor no aceptó el último cambio y volvió a lo que tenías guardado."

var q := {}                                       ## {modo: "" | cuenta | invitado | local, uid, rev, cargado, sucio, marcas, inc, cierre}: en el disco, por si el juego se cierra
var mundo := {}                                   ## lo que mandó `entrada`: día, evento, precios
var ultimo := {}                                  ## qué contestó el servidor al cerrar la última incursión
var caida := false                                ## la sesión ya no vale: hay que volver a entrar
var _subiendo := false
var _re_t := 0.0
var _entrada_t := -1e9

static func _rej() -> GDScript:
	return load("res://systems/inventory/rejilla.gd")

static func poner(o: Node) -> void:
	var yo: GDScript = load("res://systems/net/en_linea.gd")
	if o.get_script() == yo:
		return
	for c in Profile.saved.get_connections():
		if c.callable.get_object() == o:
			Profile.saved.disconnect(c.callable)
	var a = o.api
	var s = o.socket
	o.set_script(yo)
	o._arrancar(a, s)

func _arrancar(a, s) -> void:
	cfg = load_config()                           # la de la actualización, no la que vino en el APK
	api = a
	socket = s
	api.base_url = str(cfg.get("url", ""))
	api.anon_key = str(cfg.get("anon_key", ""))
	socket.base_url = api.base_url
	socket.apikey = api.anon_key
	set_process(true)
	Profile.saved.connect(_guardado)
	var d = JSON.parse_string(FileAccess.get_file_as_string(QUIEN)) if FileAccess.file_exists(QUIEN) else null
	q = d if d is Dictionary else {"modo": ""}
	if q.get("copiar", false):                    # se cerró justo cuando volvía a lo de sin conexión
		_a_local()

func _anota() -> void:
	var f := FileAccess.open(QUIEN + ".tmp", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(q))
	f.close()
	DirAccess.rename_absolute(QUIEN + ".tmp", QUIEN)

func modo() -> String:
	return str(q.get("modo", ""))
## ¿El progreso que se está usando es el de la cuenta? (Aunque en este momento no haya red.)
func en_linea() -> bool:
	return modo() in ["cuenta", "invitado"]
func invitado() -> bool:
	return modo() == "invitado"
func en_incursion() -> bool:
	return q.has("inc")

# ------------------------------------------------------------------------------------------------ los dos progresos

## Con lo que arranca una cuenta: igual para todos y sin tocar el disco. El servidor tiene la misma lista (reglas › inicio).
static func de_cero() -> void:
	Profile.begin_batch()
	Profile.reset()
	Profile.raid = {}
	Profile.xp = 0
	Profile.history = []
	Profile.contracts = {}
	Profile.kit_t = 0
	Profile.raids = 0
	Profile.extractions = 0
	Profile.premium = []
	Profile.mag_lvl = {}
	_rej().al_dia()
	load("res://systems/modes/dotacion.gd").bolsa()
	_rej().al_dia()
	Profile._dirty = false
	Profile.end_batch()
static func perfil_nuevo() -> Dictionary:
	de_cero()
	return Profile.to_dict().duplicate(true)

func _a_cuenta(uid: String, m: String) -> void:
	if not en_linea():
		Profile.save()
		DirAccess.copy_absolute(Profile.PATH, LOCAL)
	q = {"modo": m, "uid": uid, "rev": 0, "cargado": false, "sucio": false, "marcas": []}
	_anota()

func _a_local() -> void:
	q = {"modo": "local", "copiar": true}
	_anota()
	if FileAccess.file_exists(LOCAL):
		DirAccess.copy_absolute(LOCAL, Profile.PATH)
		DirAccess.copy_absolute(LOCAL, Profile.PATH + ".bak")
		Profile.load_profile()
	else:
		de_cero()
	q.erase("copiar")
	_anota()
	Profile.save()
	Profile.changed.emit()

## SIN CONEXIÓN: lo de este teléfono.
func jugar_local() -> void:
	if en_linea():
		_a_local()
	q = {"modo": "local"}
	_anota()
	novedades.emit()

# ------------------------------------------------------------------------------------------------ entrar y salir

## "" si ese nick se puede usar; si no, por qué. Antes de crear nada.
func _nick(n: String) -> String:
	if n.strip_edges().length() < 3:
		return "El nick tiene que tener entre 3 y 20 letras."
	api.token = ""
	var r: Dictionary = await api.call_fn("nick", {"p_name": n})
	if not r.ok or str(r.data) != "":
		return friendly_error({"code": 400, "data": {"message": str(r.data)}} if r.ok else r)
	return ""

func invitado_nuevo(nick: String) -> String:
	if not available():
		return "El modo en línea no está configurado."
	var mal: String = await _nick(nick)
	if mal != "":
		return mal
	var r: Dictionary = await api.sign_in_anonymous()
	if not r.ok or not (r.data is Dictionary) or not (r.data as Dictionary).has("access_token"):
		return friendly_error(r)
	_take_session(r.data)
	var p: Dictionary = await api.call_fn("ensure_profile", {"p_name": nick})
	if not p.ok:
		await api.call_fn("delete_my_account")
		_olvidar()
		return friendly_error(p)
	return "" if await _finish_sign_in() else "No se pudo entrar: probá de nuevo."

## El invitado se queda con todo y pasa a tener correo y contraseña.
func poner_correo(mail: String, password: String) -> String:
	if not signed:
		return "No hay conexión con el servidor."
	if password.length() < 8:
		return "La contraseña es muy corta (mínimo 8 caracteres)."
	var r: Dictionary = await api.request(HTTPClient.METHOD_PUT, "/auth/v1/user", {"email": mail.strip_edges(), "password": password})
	if not r.ok:
		return friendly_error(r)
	await _refresh()
	if email == "":
		return "Falta confirmar el correo (revisá tu bandeja)."
	q.modo = "cuenta"
	_anota()
	novedades.emit()
	return ""

func sign_up(mail: String, password: String, username: String) -> String:
	if password.length() < 8:
		return "La contraseña es muy corta (mínimo 8 caracteres)."
	var mal: String = await _nick(username)
	return mal if mal != "" else await super.sign_up(mail, password, username)

func _finish_sign_in() -> bool:
	var r: Dictionary = await api.request(HTTPClient.METHOD_GET, "/rest/v1/profiles?select=name,player_no", null)
	if not r.ok or not (r.data is Array) or (r.data as Array).is_empty():
		return false
	player_name = str(r.data[0].name)
	player_no = int(r.data[0].player_no)
	caida = false
	if not en_linea() or str(q.get("uid", "")) != user_id:
		_a_cuenta(user_id, "cuenta" if email != "" else "invitado")
	signed = true
	if not await _bajar():
		signed = false
		return false
	signed_in.emit()
	await entrada(true)
	return true

func sign_out(forget := true) -> void:
	if forget:
		if signed:
			await _subir()
		var era := en_linea()
		_olvidar()
		if era:
			_a_local()
		q = {"modo": ""}
		_anota()
		player_name = ""
		player_no = 0
	else:
		signed = false
		access_token = ""
		api.token = ""
	signed_out.emit()

func _olvidar() -> void:
	signed = false
	access_token = ""
	refresh_token = ""
	email = ""
	user_id = ""
	api.token = ""
	if FileAccess.file_exists(SESSION_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SESSION_PATH))

func delete_account() -> String:
	if not signed:
		return "No hay una sesión iniciada."
	var r: Dictionary = await api.call_fn("delete_my_account")
	if not r.ok:
		return friendly_error(r)
	signed = false
	await sign_out(true)
	return ""

func restore() -> bool:
	if signed:
		return true
	if not en_linea() or _busy:
		return false
	return await super.restore()

## Sin red no pasa nada: se vuelve a probar. Si el servidor dice que la sesión no vale más, hay que entrar de nuevo.
func _refresh() -> bool:
	if refresh_token == "":
		return false
	var r: Dictionary = await api.refresh(refresh_token)
	if r.ok and r.data is Dictionary and (r.data as Dictionary).has("access_token"):
		_take_session(r.data)
		return true
	if int(r.get("code", 0)) in [400, 401, 403]:
		caida = true
		_re_t = 1e9
		novedades.emit()
	return false

# ------------------------------------------------------------------------------------------------ subir y bajar la partida

func _guardado() -> void:
	if en_linea() and q.get("cargado", false):
		if not q.get("sucio", false):
			q.sucio = true
			_anota()
		_push_t = TRAS

func _process(dt: float) -> void:
	if not en_linea() or _busy or _subiendo:
		return
	if not signed:
		_re_t -= dt
		if _re_t <= 0.0 and FileAccess.file_exists(SESSION_PATH):
			_re_t = DE_NUEVO
			restore()
		return
	if Time.get_unix_time_from_system() > expires_at - 300:
		_busy = true
		var ok: bool = await _refresh()
		_busy = false
		if not ok:
			sign_out(false)
			_re_t = maxf(_re_t, DE_NUEVO)
		return
	if _push_t > 0.0:
		_push_t -= dt
		if _push_t <= 0.0:
			_push_t = -1.0
			if not await _subir():
				_push_t = DE_NUEVO

func push_save() -> bool:
	return await _subir()

func _marca() -> String:
	return "%x%x" % [Time.get_ticks_usec(), randi()]

func _nota_marca(m: String) -> void:
	q.marcas = (q.get("marcas", []) as Array).slice(-2) + [m]

## Al entrar: si acá no hay nada sin subir, vale lo del servidor.
func _bajar() -> bool:
	if en_incursion():
		return true
	var r: Dictionary = await api.call_fn("get_save")
	if not r.ok or not (r.data is Array) or (r.data as Array).is_empty():
		return false
	var f: Dictionary = r.data[0]
	var rev := int(f.get("rev", 0))
	if not q.get("cargado", false) or (rev != int(q.rev) and not q.get("sucio", false) and not q.has("cierre")):
		_adoptar(f.get("save"), rev)
	if q.get("sucio", false) or q.has("cierre"):
		_push_t = 0.2
	return true

## Lo que dice el servidor pasa a ser la partida.
func _adoptar(s, rev: int) -> void:
	q.cargado = true
	q.rev = rev
	q.erase("cierre")
	if s is Dictionary and not (s as Dictionary).is_empty():
		Profile.from_dict((s as Dictionary).duplicate(true))
		q.sucio = false
	else:
		de_cero()
		q.sucio = true
	_anota()
	var sucio: bool = q.sucio
	Profile.begin_batch()
	_rej().al_dia()
	Profile.end_batch()
	q.cargado = false                             # (que este guardado no cuente como un cambio)
	Profile.save()
	q.cargado = true
	q.sucio = sucio
	_anota()
	Profile.changed.emit()
	novedades.emit()

## Sube lo que falte: primero el resultado de una incursión, después la partida. true = el servidor tiene todo.
func _subir() -> bool:
	while _subiendo:
		await get_tree().create_timer(0.1, true, false, true).timeout
	_subiendo = true
	var ok: bool = await _sube()
	_subiendo = false
	return ok

func _sube() -> bool:
	for _v in 8:
		if not signed or not q.get("cargado", false):
			return false
		var cierre = q.get("cierre")
		if cierre == null and not q.get("sucio", false):
			return true
		if cierre == null and Profile.selected.get("prestado") is Dictionary:
			return true                           # lo que tiene puesto no es suyo: no hay nada que guardar hasta que lo devuelva
		var r: Dictionary
		if cierre != null:
			_nota_marca(str(cierre.marca))
			r = await api.call_fn("cerrar_incursion", {"p_id": cierre.id, "p_rev": int(q.rev) + 1, "p_save": cierre.save, "p_parte": cierre.parte, "p_marca": str(cierre.marca)})
		else:
			var m := _marca()
			_nota_marca(m)
			q.sucio = false
			_anota()
			var a := {"p_rev": int(q.rev) + 1, "p_save": Profile.to_dict().duplicate(true), "p_marca": m}
			if en_incursion():
				a["p_inc"] = q.inc.id
			r = await api.call_fn("put_save", a)
		if not r.ok or not r.data is Dictionary:
			q.sucio = true
			_anota()
			if int(r.code) == 401:
				expires_at = 0
			elif int(r.code) >= 400 and int(r.code) < 500:
				push_warning("servidor: " + str(r.data).left(200))
				if cierre != null:                # no lo va a aceptar nunca
					q.erase("cierre")
					_anota()
					continue
			return false
		var d: Dictionary = r.data
		if d.get("ok", false):
			q.rev = int(d.rev)
			if cierre != null:
				ultimo = d
				q.erase("cierre")
				_logros({"result": str(cierre.parte.get("res", "")), "kills": int(d.get("bajas", 0)), "loot": int(d.get("valor", 0)), "secs": int(cierre.parte.get("secs", 0))})
				q.sucio = true                    # por si desde entonces cambió algo
				novedades.emit()
			_anota()
			continue
		if str(d.get("por", "")) == "conflicto" and str(d.get("marca", "")) != "" and str(d.marca) in q.get("marcas", []):
			q.rev = int(d.rev)                    # había llegado y se perdió la respuesta
			if cierre != null:
				q.erase("cierre")
			q.sucio = true
			_anota()
			continue
		if en_incursion() and cierre == null:     # adentro no se toca nada: se arregla al salir
			q.sucio = true
			_anota()
			return true
		_adoptar(d.get("save"), int(d.rev))
		aviso.emit("Seguiste en otro teléfono: esto es lo último que guardaste." if str(d.por) == "conflicto" else NO_CIERRA)
	return false

# ------------------------------------------------------------------------------------------------ la incursión

## Pide permiso para entrar. {} = sin conexión (se juega como siempre) · {error} = no se puede · si no, lo que mandó el servidor.
func abrir_incursion(contrato: int, prestado: bool) -> Dictionary:
	if not en_linea():
		return {}
	if caida:
		return {"error": "Se venció tu sesión: entrá de nuevo en CUENTA."}
	if not signed and not await restore():
		return {"error": "No hay conexión con el servidor. La extracción con tu cuenta necesita internet para entrar; las PARTIDAS RÁPIDAS andan igual."}
	for _v in 4:
		if not await _subir():
			return {"error": "No hay conexión con el servidor: probá de nuevo en un momento."}
		var r: Dictionary = await api.call_fn("abrir_incursion", {"p_rev": int(q.rev), "p_contrato": contrato, "p_prestado": prestado})
		if not r.ok or not r.data is Dictionary:
			return {"error": friendly_error(r)}
		var d: Dictionary = r.data
		if d.get("ok", false):
			load("res://systems/modes/dia.gd").del_mundo(d.get("dia"))      # el día con el que se armó esta partida
			q.inc = {"id": str(d.id), "prestado": prestado, "t": int(Time.get_unix_time_from_system())}
			_anota()
			return d
		match str(d.get("por", "")):
			"conflicto":
				if str(d.get("marca", "")) in q.get("marcas", []) and str(d.marca) != "":
					q.rev = int(d.rev)
				else:
					_adoptar(d.get("save"), int(d.rev))
			"abierta": _colgada(str(d.id), "anulada")
			"nivel": return {"error": "Tu nivel todavía no alcanza para este contrato."}
			"seguido": return {"error": "Entraste demasiadas veces en la última hora: esperá un rato."}
			_: break
	return {"error": "No se pudo abrir la incursión: probá de nuevo."}

func _colgada(id: String, res: String) -> void:
	q.erase("inc")
	q.cierre = {"id": id, "parte": {"res": res}, "save": Profile.to_dict().duplicate(true), "marca": _marca()}
	_anota()

## Terminó: queda anotado en el disco antes de mandarlo.
func cerrar(parte: Dictionary) -> void:
	if not en_incursion():
		return
	q.cierre = {"id": q.inc.id, "parte": parte, "save": Profile.to_dict().duplicate(true), "marca": _marca()}
	q.erase("inc")
	_anota()
	_push_t = 0.1

## Al abrir el juego, después de que Profile dio por perdida la partida cortada.
func retomar() -> void:
	if not en_incursion():
		return
	var adentro: bool = not Profile.recovered.is_empty()
	if adentro and not q.inc.get("prestado", false):
		load("res://systems/torre/llevar.gd").abandonar()      # irse en el medio no salva el equipo
	_colgada(str(q.inc.id), "abandono" if adentro else "anulada")
	_push_t = 0.1

func _logros(r: Dictionary) -> void:
	for k in await unlock_achievements(Achievements.evaluate(r)):
		aviso.emit("LOGRO: " + Achievements.name_of(str(k)).to_upper())

# lo que mandaba la versión anterior: ahora lo cuenta el cierre de la incursión
func report_interrupted(_r: Dictionary) -> void:
	pass
func submit_report(_rep: Dictionary) -> Array:
	return []
func flush_outbox() -> Array:
	return []

# ------------------------------------------------------------------------------------------------ al menú

## Día, evento, precios y regalos: al entrar y cada vez que se vuelve al menú (no más de una vez por minuto).
func entrada(ya := false) -> void:
	if not signed or (not ya and Time.get_ticks_msec() - _entrada_t < 60000):
		return
	_entrada_t = Time.get_ticks_msec()
	var r: Dictionary = await api.call_fn("entrada")
	if not r.ok or not r.data is Dictionary:
		return
	mundo = r.data
	load("res://systems/modes/dia.gd").del_mundo(mundo.get("dia"))
	poner_precios(mundo.get("precios", {}))
	if mundo.get("abierta") != null and not en_incursion() and not q.has("cierre"):
		_colgada(str(mundo.abierta), "abandono" if not Profile.recovered.is_empty() else "anulada")
		_push_t = 0.1
	elif int(mundo.get("regalos", 0)) > 0 and not en_incursion() and await _subir():
		await _regalos()
	novedades.emit()

func _regalos() -> void:
	var r: Dictionary = await api.call_fn("cobrar_regalos", {"p_rev": int(q.rev)})
	if not r.ok or not r.data is Dictionary or not r.data.get("save") is Dictionary:
		return
	_adoptar(r.data.save, int(r.data.rev))
	for g in r.data.dado:
		var t := []
		if int(g.cr) > 0:
			t.append("%s CR" % load("res://systems/modes/dia.gd")._miles(int(g.cr)))
		for id in g.cosas:
			t.append("%s ×%d" % [_como(str(id)), int(g.cosas[id])])
		aviso.emit("RECIBISTE %s%s" % ["  ·  ".join(t), "\n" + str(g.motivo) if str(g.motivo) != "" else ""])

static func _como(id: String) -> String:
	if id.begins_with("w_"):
		return str(Firearm.all_stats().get(id.substr(2), {}).get("name", id))
	if id.begins_with("eq_"):
		return str(Gear.def(id.substr(3)).get("name", id))
	return str(_rej().def(id).get("name", id))

## Precios que el dueño cambió desde el panel sin publicar una versión (tabla `precios`). Vale para lo que se compra con créditos en todo el juego.
static func poner_precios(l) -> void:
	if not l is Dictionary:
		return
	var otros := {}
	for id in l:
		var s := str(id)
		var p := float(l[id])
		if s.begins_with("w_") and Firearm.all_stats().has(s.substr(2)):
			Firearm.all_stats()[s.substr(2)]["price"] = p
		elif s.begins_with("eq_") and Gear.is_gear(s.substr(3)):
			Gear.data()[s.substr(3)]["price"] = p
		elif s.begins_with("pz_"):
			var f: Dictionary = load("res://systems/actor/piezas.gd").ficha(s.substr(3))
			if not f.is_empty():
				f["precio"] = p
		elif s.begins_with("ammo:") and Ammo.data().items.has(s.substr(5)):
			Ammo.data().items[s.substr(5)]["price"] = roundf(p * float(Ammo.data().items[s.substr(5)].get("box", 1)))
		else:
			otros[s] = roundi(p)
	load("res://systems/inventory/tienda.gd").precios = otros

func ranking(n := 50) -> Dictionary:
	if not signed and not await restore():
		return {}
	var r: Dictionary = await api.call_fn("ranking", {"p_limit": n})
	return r.data if r.ok and r.data is Dictionary else {}
