class_name Aurora
extends RefCounted
## Mapa «Aurora»: edificio futurista de DOS pisos más azotea, 84 m de ancho, armado con el mismo constructor que la Torre Alfa
## (TowerBuilder) a partir de DATOS, pero con el aspecto PRERENDERIZADO: lo que se ve del edificio es una imagen de alta calidad
## (Blender/Cycles, texturas reales, luces y sombras calculadas) pegada en el plano de juego; las colisiones, los sectores, la IA y
## las reglas son las de siempre (ver docs/MAPA_AURORA.md). Los datos de colisión y el modelo de Blender salen del MISMO archivo:
## `data/aurora_nivel.json` (lo exporta tools/aurora/exportar_nivel.gd y lo lee el render en Cinema3DSHR).
##
## Sólo hay tabiques «door» (vano abierto) y «duct» (conducto): nada de puertas o persianas móviles, que no se pueden prerenderizar.

const FLOOR_H := 4.5
const WIDTH := 84.0
const ELEV_X := 52.0
const ELEV_W := 2.4

const NAMES := ["P0 · Atrio y laboratorios", "P1 · Mando y observatorio"]
const WALLS := [
	[[16.0, "door"], [32.0, "door"], [44.0, "door"], [60.0, "door"], [72.0, "duct"]],
	[[18.0, "door"], [34.0, "door"], [48.0, "door"], [62.0, "door"]],
]
## Escaleras de mano: [x, piso desde, salida arriba ±1]
const LADDERS := [[8.0, 0, 1.0], [78.0, 0, -1.0], [76.0, 1, -1.0]]
const STAIRS := [[24.0, 30.6, 0]]

## Decorado SÓLO para el prerender (el juego no lo dibuja): [piso, x, id del modelo de la galería Sweet Home 3D, escala (0 = tal cual), y sobre el piso].
## Se apoya contra la pared del fondo (z = -0,7) igual que el decorado de la Torre Alfa; los modelos salen de assets/sh3d/models de Operación Nexus.
const RENDER_PROPS := [
	[0, 2.0, "shelf_pinewood_rack_full_height", 0, 0.0], [0, 3.1, "shelf_pinewood_rack_full_height", 0, 0.0], [0, 13.8, "cabinet_high_cabinet", 0, 0.0],
	[0, 19.0, "table_workbench", 0, 0.0], [0, 27.5, "shelf_steel_shelves", 0, 0.0], [0, 28.5, "shelf_steel_shelves", 0, 0.0],
	[0, 34.0, "cabinet_gray_cabinet", 0, 0.0], [0, 35.0, "cabinet_drawers_cabinet", 0, 0.0], [0, 41.0, "table_pc_table", 0, 0.0],
	[0, 42.3, "chair_office_chair_2", 0, 0.0], [0, 47.0, "shelf_full_bookcase", 0, 0.0], [0, 56.0, "table_desk", 0, 0.0], [0, 57.4, "chair_chair_4", 0, 0.0],
	[0, 62.5, "cabinet_chest", 0, 0.0], [0, 69.0, "table_workbench", 0, 0.0], [0, 70.8, "trash_wheelie_bin", 0, 0.0], [0, 76.0, "crate_pallet", 0, 0.0],
	[0, 80.5, "sf_main_laboratory_computer_bank", 0.5, 0.0], [0, 20.0, "table_desk_lamp", 0, 0.8], [0, 57.0, "prop_monitor_lcd", 0, 0.74],
	[0, 9.4, "prop_monitor_lcd", 0, 1.0], [0, 10.3, "prop_monitor_lcd", 0, 1.0], [0, 11.0, "prop_monitor_lcd", 0, 1.0], [0, 23.5, "sf_portable_lab_computer", 0, 1.0],
	[0, 37.4, "sf_main_laboratory_computer_bank", 0.5, 1.1], [0, 65.0, "table_desk_lamp", 0, 1.2], [0, 66.2, "prop_monitor_lcd", 0, 1.2],
	[0, 5.5, "prop_radiator", 0, 0.1], [0, 38.5, "prop_radiator", 0, 0.1], [0, 74.0, "prop_radiator", 0, 0.1],
	[1, 3.0, "sofa_couch", 0, 0.0], [1, 5.3, "armchair_armchair_3", 0, 0.0], [1, 15.5, "shelf_full_bookcase", 0, 0.0], [1, 20.5, "table_desk", 0, 0.0],
	[1, 21.0, "table_desk_lamp", 0, 0.74], [1, 23.0, "prop_monitor_lcd", 0, 1.1], [1, 24.4, "prop_monitor_lcd", 0, 1.1], [1, 32.0, "cabinet_television_cabinet", 0, 0.0],
	[1, 36.5, "closet_wardrobe_2", 0, 0.0], [1, 38.8, "prop_monitor_lcd", 0, 1.0], [1, 40.0, "prop_monitor_lcd", 0, 1.0], [1, 45.0, "table_round_table", 0, 0.0],
	[1, 46.2, "chair_chair_4", 0, 0.0], [1, 56.0, "shelf_bookcase", 0, 0.0], [1, 57.0, "shelf_bookcase_2", 0, 0.0], [1, 60.0, "table_secretary_s_desk", 0, 0.0],
	[1, 67.0, "table_planters_desk", 0, 1.2], [1, 69.0, "table_planters_desk", 0, 1.2], [1, 81.0, "cabinet_dresser", 0, 0.0],
	[1, 11.0, "prop_radiator", 0, 0.1], [1, 43.0, "prop_radiator", 0, 0.1], [1, 64.0, "prop_radiator", 0, 0.1],
]

static func data() -> Dictionary:
	var elev_hole := [ELEV_X - ELEV_W * 0.5 - 0.05, ELEV_X + ELEV_W * 0.5 + 0.05]
	var floors := [
		{"id": 0, "name": NAMES[0], "tag": "A0", "wall_tex": "metal_panel",
			"holes": [], "walls": WALLS[0],
			"platforms": [[8.8, 11.6, 1.0, "consola"], [22.0, 25.0, 1.0, "mesa de laboratorio"], [36.0, 38.8, 1.1, "servidores"], [64.0, 67.2, 1.2, "banco de robots"]],
			"props": [],
			"crates": [[4.6, "crate_metal", "crate_metal", 0.0], [13.2, "crate_wood", "crate_wood", 0.0], [28.0, "lab_case", "lab_case", 0.0],
				[41.0, "suitcase", "suitcase", 0.0], [56.5, "crate_wood", "crate_wood", 0.0], [65.4, "crate_metal", "crate_metal", 1.2], [76.0, "barrel", "", 0.0], [20.0, "cardboard", "", 0.0]],
			"enemies": [[24.0, "vigia", "mp5_1"], [38.0, "doc", "m1911_1"], [66.0, "zapador", "shotgun_1"], [80.0, "mortero", "smg_1"]],
			"lamps": [6.0, 21.0, 37.0, 50.0, 66.0, 78.0],
			"pickups": [[4.0, "w_m1911"], [58.0, "mine"], [30.0, "w_smg_1"]],
			"elev_name": "0"},
		{"id": 1, "name": NAMES[1], "tag": "A1", "wall_tex": "concrete",
			"holes": [[7.55, 8.45], elev_hole, [27.3, 30.6], [75.55, 76.45], [77.55, 78.45]], "walls": WALLS[1],
			"platforms": [[10.0, 13.0, 1.0, "literas"], [22.0, 26.0, 1.1, "mesa de mando"], [38.0, 41.0, 1.0, "consola del observatorio"], [66.0, 70.0, 1.2, "maceteros"]],
			"props": [],
			"crates": [[3.0, "crate_wood", "crate_wood", 0.0], [15.5, "suitcase", "suitcase", 0.0], [31.0, "lab_case", "lab_case", 0.0], [44.0, "crate_metal", "crate_metal", 0.0],
				[55.0, "crate_wood", "crate_wood", 0.0], [68.0, "lab_case", "lab_case", 1.2], [80.0, "barrel", "", 0.0]],
			"enemies": [[12.0, "fantasma", "ar_1"], [28.0, "mortero", "m4a1"], [42.0, "vigia", "ak47"], [71.0, "doc", "scar"], [58.0, "zapador", "smg_2"]],
			"lamps": [6.0, 24.0, 41.0, 56.0, 72.0],
			"pickups": [[14.0, "w_mp5_1"], [72.0, "w_scar"], [46.0, "mine"]],
			"elev_name": "1"},
	]
	return {
		"name": "Aurora", "objective": "subí a la azotea (por la escalera de mano del fondo) y tomá la nave de evacuación (llega a los 3 min)",
		"width": WIDTH, "floor_h": FLOOR_H, "start": Vector3(3.0, 0.05, 0.0), "floors": floors,
		"roof": {"y": FLOOR_H * 2.0, "holes": [[75.55, 76.45]], "extraction": [64.0, "Nave de evacuación (llega a los 3 min)", 180.0]},
		"ladders": ladders_flat(), "stairs": STAIRS.duplicate(true), "crater": [], "jumps": [],
		"elevator": {"x": ELEV_X, "width": ELEV_W, "stops": [0, 1]},
		"prerender": {"dir": "res://assets/aurora/", "layout": "res://data/aurora_prerender.json"},
	}

static func ladders_flat() -> Array:
	var out := []
	for l in LADDERS:
		out.append([float(l[0]), float(l[1]) * FLOOR_H, float(l[1] + 1) * FLOOR_H, float(l[2])])
	return out
