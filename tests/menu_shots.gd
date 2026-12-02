extends Node
## Capturas del menú principal, configuración, editor de controles y HUD táctil.
func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var m: Node = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	await _w(60)
	await _snap(out, "menu")
	m._armory()
	await _w(90)
	await _snap(out, "armeria")
	var ar: Armory = m.ui.get_child(m.ui.get_child_count() - 1)
	ar._select("awp_1" if Firearm.all_stats().has("awp_1") else "m4a1")
	ar._focus_weapon()
	await _w(40)
	await _snap(out, "armeria_arma")
	ar.closed.emit()
	await _w(5)
	m._market()
	await _w(30)
	await _snap(out, "mercado")
	m.ui.get_child(m.ui.get_child_count() - 1).closed.emit()
	await _w(5)
	Profile.reset()
	Profile.supplies = {"inj_life": 3, "inj_adrenaline": 2, "bandage": 5, "medkit": 1, "surgical_kit": 1, "g_frag": 3}
	Profile.gear = [Gear.piece("helmet_2"), Gear.piece("vest_3"), Gear.piece("pack_3"), Gear.piece("belt_2")]
	Profile.gear[1].dur = 55.0
	Profile.worn["helmet"] = Gear.piece("helmet_1")
	Profile.owned.append_array(["ak47", "mp5_1"])
	Profile.ammo = {"556_std": 180, "556_hp": 60, "556_ap": 40, "45acp_std": 96, "45acp_tr": 30, "12ga_fl": 20}
	m._loadout()
	await _w(40)
	Profile.auto_fill()
	await _w(60)
	await _snap(out, "equipo")
	m.ui.get_child(m.ui.get_child_count() - 1).closed.emit()
	await _w(5)
	m._settings()
	await _w(20)
	await _snap(out, "config")
	var sm: SettingsMenu = m.ui.get_child(m.ui.get_child_count() - 1)
	sm._open_editor()
	await _w(20)
	await _snap(out, "editor")
	m.ui.get_child(m.ui.get_child_count() - 1).closed.emit()
	await _w(5)
	sm.closed.emit()
	if out.ends_with("nohud"):
		get_tree().quit()
		return
	Profile.worn["pack"] = Gear.piece("pack_3")
	m.start_game()
	await _w(60)
	m.game.hud.touch_mode = true
	m.game.hud._layout()
	await _w(10)
	await _snap(out, "hud_tactil")
	var pl: Actor = m.game.player
	pl.inventory.add("medkit", 1)
	pl.inventory.add("surgical_kit", 1)
	for hit in [[Vector3(0.12, 1.3, 0.0), "torso"], [Vector3(0.1, 1.05, 0.0), "torso"], [Vector3(0.05, 0.55, 0.0), "leg"]]:
		pl.take_damage({"type": "bullet", "damage": 22.0, "zone": hit[1], "point": pl.global_position + hit[0], "dir": Vector3(-1, 0, 0), "shooter": null, "ammo_fx": {}})
		await _w(5)
	pl.max_health = 400.0
	pl.health = 130.0                                  # que no muera por el sangrado mientras se saca la captura
	print("LESIONES ", pl.injuries.zones(), " vida ", pl.health)
	m.game.toggle_inventory()
	await _w(90)
	await _snap(out, "inventario_raid")
	get_tree().quit()
func _w(n: int) -> void:
	for i in n:
		await get_tree().process_frame
func _snap(out: String, n: String) -> void:
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out.path_join(n + ".png"))
