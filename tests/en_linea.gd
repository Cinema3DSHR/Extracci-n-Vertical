extends Node
## EN VIVO contra el servidor de data/online.json (necesita red): invitado, compra, trampa, incursión completa, corte a la mitad, otro teléfono, respuesta perdida, correo, regalo y ranking.
## Crea una cuenta de prueba y al final la borra. Los rivales que usó quedan anotados: después de probar, `python3 tools/online/servidor.py limpiar` si todavía no juega nadie.
##   godot --headless --path . tests/en_linea.tscn
const EN_LINEA := preload("res://systems/net/en_linea.gd")
const TIENDA := preload("res://systems/inventory/tienda.gd")
const LLEVAR := preload("res://systems/torre/llevar.gd")
const PAD := preload("res://systems/ai/padron.gd")
var fallas := 0
var dichos := []

func ok(c: bool, q: String) -> void:
	fallas += int(not c)
	print(("  ok   " if c else "  FALLA ") + q)

func _ready() -> void:
	EN_LINEA.poner(Online)
	Online.set_process(false)                                      # los tiempos los pone la prueba
	Online.aviso.connect(func(t): dichos.append(t))
	await _todo()
	print("== EN LINEA %d fallas ==" % fallas)
	get_tree().quit(int(fallas > 0))

func _puntos() -> int:
	var r: Dictionary = await Online.ranking(50)
	return int(r.yo.puntos) if r.get("yo") is Dictionary else -1

func _todo() -> void:
	var n := str(randi() % 900000 + 100000)
	Online.jugar_local()
	Profile.credits = 12345
	Profile.xp = 900
	Profile.save()
	# ---- invitado
	ok(await Online.invitado_nuevo("ab") != "" and not Online.signed, "un nick de dos letras no entra")
	ok(await Online.invitado_nuevo("Ab<c>d") != "", "ni uno con signos raros")
	ok(await Online.invitado_nuevo("Mierda") != "" and not Online.signed and Profile.credits == 12345, "un nick prohibido no entra y no cambia nada")
	var e: String = await Online.invitado_nuevo("Prueba" + n)
	ok(e == "" and Online.signed and Online.invitado() and Online.player_name == "Prueba" + n, "invitado con nick «%s» %s" % [Online.player_name, e])
	if not Online.signed:
		return
	ok(Profile.credits == 6000 and Profile.xp == 0 and FileAccess.file_exists(EN_LINEA.LOCAL), "arranca de cero y lo de sin conexión quedó aparte")
	ok(await Online._subir() and int(Online.q.rev) == 1, "la partida inicial quedó en el servidor")
	# ---- compra y trampa
	ok(TIENDA.comprar_n("medkit", 2) == 2 and await Online._subir() and int(Online.q.rev) == 2, "comprar dos botiquines")
	var cr := Profile.credits
	Profile.credits = 999999
	Profile.save()
	ok(await Online._subir() and Profile.credits == cr and Profile._stash_have("medkit") == 2 and dichos.has(EN_LINEA.NO_CIERRA), "plata inventada: vuelve a %d CR y avisa" % Profile.credits)
	Profile._stash_add("oro_lingote", 30)
	Profile.save()
	ok(await Online._subir() and Profile._stash_have("oro_lingote") == 0, "lingotes inventados: no quedan")
	# ---- se corta la red a mitad de un guardado
	var url: String = Online.api.base_url
	Online.api.base_url = "https://127.0.0.1:9"
	TIENDA.comprar_n("bandage", 1)
	var hay := Profile._stash_have("bandage")
	ok(not await Online._subir() and Online.q.sucio, "sin red queda pendiente")
	Online.api.base_url = url
	ok(await Online._subir() and Profile._stash_have("bandage") == hay, "y sube cuando vuelve")
	# ---- la respuesta se pierde: el servidor lo tomó pero el teléfono no se enteró
	TIENDA.comprar_n("bandage", 1)
	hay = Profile._stash_have("bandage")
	await Online.api.call_fn("put_save", {"p_rev": int(Online.q.rev) + 1, "p_save": Profile.to_dict(), "p_marca": "perdida"})
	Online.q.marcas.append("perdida")
	ok(await Online._subir() and Profile._stash_have("bandage") == hay, "una respuesta perdida no se cobra dos veces ni deshace la compra")
	# ---- otro teléfono guardó antes
	var otra := Profile.to_dict().duplicate(true)
	otra.supplies["bandage"] = int(otra.supplies.bandage) - 1
	await Online.api.call_fn("put_save", {"p_rev": int(Online.q.rev) + 1, "p_save": otra, "p_marca": "otro telefono"})
	Profile.save()
	ok(await Online._subir() and Profile._stash_have("bandage") == hay - 1, "si guardaste en otro teléfono vale lo último")
	# ---- una incursión entera
	ok(str((await Online.abrir_incursion(3, false)).get("error", "")) != "", "un contrato que no te ganaste no se abre")
	var m: Dictionary = await Online.abrir_incursion(0, false)
	ok(m.get("ok", false) and m.rivales.size() == 45 and int(m.gente) >= 7 and int(m.gente) <= 18, "abre: %d rivales de %d prestados, %d cosas buenas, evento %s" % [int(m.get("gente", 0)), m.get("rivales", []).size(), m.get("botin", []).size(), str((m.get("evento") if m.get("evento") is Dictionary else {}).get("n", "ninguno"))])
	PAD.del_mundo(m.rivales)
	var g := RandomNumberGenerator.new()
	var uno := PAD.reservar({"con": "", "perso": "agresivo", "sirven": ["prudente"], "mano": 2.0, "bolsillo": 1.0}, g)
	ok(PAD.es_mundo() and PAD.datos().gente.size() == 45 and uno.begins_with("W") and PAD.ficha(uno).n != "", "los del mundo son los que entran: %s, nivel %d" % [PAD.ficha(uno).get("n", ""), PAD.nivel(uno)])
	Profile.begin_raid("nightfall")
	await Online._subir()
	await get_tree().create_timer(7.0).timeout
	Profile._stash_add("cobre", 2)
	Profile.end_raid("extraido")
	Progression.record({"mode": "extraccion", "result": "extraido", "kills": 1, "loot": 100, "map": "nightfall"})
	Online.cerrar({"res": "extraido", "bajas": 1, "valor": 100, "secs": 16, "pedido": 0, "gente": {uno.substr(1): {"res": "cayo", "bajas": 1, "cabezas": 0, "valor": 0, "mano_c": -10, "bolsillo_c": -22, "te_bajo": 0, "lo_bajaste": 1, "por": "vos"}}})
	ok(await Online._subir() and int(Online.ultimo.get("puntos", 0)) >= 100 and Profile._stash_have("cobre") == 2, "vuelve con vida: %s puntos y el cobre queda" % str(Online.ultimo.get("puntos")))
	var p: int = await _puntos()
	ok(p >= 100, "está en el ranking con %d puntos" % p)
	# ---- se corta con lo puesto
	TIENDA.comprar_n("eq_helmet_1", 1)
	preload("res://systems/inventory/rejilla.gd").vestir(0)
	Profile.save()
	var casco: bool = Profile.worn.get("helmet") is Dictionary
	m = await Online.abrir_incursion(0, false)
	Profile.begin_raid("nightfall")
	await Online._subir()
	Profile.load_profile()                                         # se cerró el juego y se vuelve a abrir
	Profile.recover_raid()
	Online.retomar()
	Profile.recovered = {}
	ok(casco and await Online._subir() and not Profile.worn.get("helmet") is Dictionary and Online.ultimo.get("ok", false), "cerrar el juego adentro: el casco se pierde y cuenta como abandono")
	ok(await _puntos() < p, "y resta en el ranking")
	# ---- ponerle correo, salir, volver a entrar
	var mail := "prueba%s@extraccionvertical.com" % n
	e = await Online.poner_correo(mail, "Prueba-1234")
	ok(e == "" and not Online.invitado() and Online.email == mail, "el invitado pasa a tener correo %s" % e)
	cr = Profile.credits
	await Online.sign_out()
	ok(Profile.credits == 12345 and Profile.xp == 900 and Online.modo() == "", "al salir vuelve lo de sin conexión, intacto")
	ok(await Online.sign_in(mail, "otra-clave-1") != "" and Profile.credits == 12345, "con otra contraseña no entra")
	e = await Online.sign_in(mail, "Prueba-1234")
	ok(e == "" and Profile.credits == cr and Online.modo() == "cuenta", "entra de nuevo y está todo %s" % e)
	# ---- el dueño acredita
	var o := []
	OS.execute("python3", ["tools/online/servidor.py", "acreditar", "Prueba" + n, "50000", "w_ak47=1", "eq_vest_4=1", "ammo:762x39_ap=90", "--motivo", "Para probar"], o, true)
	dichos.clear()
	await Online.entrada(true)
	ok(Profile.credits == cr + 50000 and Profile.owned.has("ak47") and dichos.size() == 1, "llega lo que acreditó el dueño: %s" % str(dichos).replace("\n", " · "))
	Profile.save()
	ok(await Online._subir() and Profile.credits == cr + 50000, "y las cuentas cierran después")
	# ---- borrar
	e = await Online.delete_account()
	ok(e == "" and Online.modo() == "" and Profile.credits == 12345, "borrar la cuenta %s" % e)
	ok(await Online.sign_in(mail, "Prueba-1234") != "", "ya no existe")
