extends Node
## FOTOS del alijo (rejilla, banco de armas, telas) con un perfil de prueba. Uso:
##   xvfb-run -a -s "-screen 0 1600x720x24" godot --path . --rendering-driver opengl3 --resolution 1600x720 tests/alijo.tscn -- <carpeta> [equipo,pieza,armas,balas,telas]
const REJ := preload("res://systems/inventory/rejilla.gd")
const TIENDA := preload("res://systems/inventory/tienda.gd")
var _s: StashScreen
var _dir := ""

static func perfil() -> void:
	Profile.reset()
	Profile.credits = 48250
	Profile.owned = ["m1911", "m4a1", "ak47", "vector", "aug", "shotgun_1", "sniper_1", "deagle"]
	Profile.equipped = {"primary": "ak47", "secondary": "m1911"}
	Profile.selected["pz:ak47"] = {"mira": "mira_holo", "boca": "silenciador", "abajo": "grip_v", "carg": "carg_tambor"}
	Profile.selected["ak47"] = "ap"
	Profile.selected["caja"] = 1
	Profile.worn = {"helmet": {"id": "helmet_3", "dur": 52.0}, "vest": Gear.piece("vest_3"), "pack": Gear.piece("pack_3"), "belt": Gear.piece("belt_3"), "ingle": Gear.piece("ingle_1"), "cuello": Gear.piece("cuello_1")}
	Profile.gear = [Gear.piece("helmet_1"), {"id": "vest_2", "dur": 20.0}, Gear.piece("ingle_4"), Gear.piece("oidos_1"), Gear.piece("pack_2")]
	Profile.supplies = {"bandage": 9, "medkit": 3, "torniquete": 4, "inj_life": 4, "inj_adrenaline": 2, "analgesico": 3, "surgical_kit": 1, "placa_rep": 2, "g_frag": 4, "g_smoke": 2, "g_stun": 2, "pz_mira_term": 1, "pz_mira_lpvo": 1, "pz_freno": 2, "pz_linterna": 1, "pz_culata_cant": 1, "pz_grip_a": 1,
		"notebook": 1, "placa_video": 2, "prototipo": 1, "cuadro": 1, "whisky": 2, "reloj": 1, "telefono": 3, "hard_drive": 1, "cobre": 4, "joyas": 1}
	Profile.ammo = {"762x39_ap": 220, "762x39_std": 340, "762x39_hp": 60, "45acp_std": 120, "556_std": 200, "556_in": 45, "12ga_std": 40}
	REJ.al_dia()
	REJ.llenar()

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	_dir = a[0] if a.size() > 0 else "/tmp"
	var q: PackedStringArray = (a[1] if a.size() > 1 else "equipo,pieza,armas,balas,telas").split(",")
	perfil()
	_s = StashScreen.new()
	add_child(_s)
	for i in 40: await get_tree().process_frame
	for n in q:
		match n:
			"equipo":
				_s._sel = {}
			"pieza":
				for x in _s._alijo.cosas:
					if x.e.id == "pz_mira_term": _s._tocar(x.e, "alijo", 0)
			"puesto": _s._tocar(_s._puestos.helmet.e, "slot:helmet", 0)
			"mochila": _s._tocar(_s._puestos.pack.e, "slot:pack", 0)
			"armas": _s._ir("armas")
			"prueba":
				_s._ir("armas")
				await get_tree().process_frame
				await get_tree().process_frame
				_s._banco.lugar = "mira"
				_s._banco._prueba = "mira_term"
				_s._banco.refrescar()
			"balas":
				_s._ir("armas")
				await get_tree().process_frame
				await get_tree().process_frame
				_s._banco.lugar = "balas"
				_s._banco.refrescar()
			"telas": _s._tocar(_s._puestos.traje.e, "slot:traje", 0)
		for i in 50: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/alijo_%s.png" % [_dir, n])
	print("ALIJO LISTO")
	get_tree().quit()
