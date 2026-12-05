class_name Chapter1
extends RefCounted
## HISTORIA · Capítulo 1 «Llegada a la Torre» como DATOS: el edificio (lo arma TowerBuilder), el exterior (patio de carga con
## árboles, contenedores y reflector), los guardias con sus RUTINAS, las trampas y los momentos de la misión. Secuencia completa y
## criterios de diseño en docs/CAMPANA_CAP1.md.
## Ejes: x horizontal (exterior x < 0, edificio 0..36), y arriba (pisos cada 4,5 m), plano de juego z = 0.

const W := 36.0
const FH := 4.5

static func tower() -> Dictionary:
	return {
		"name": "Edificio Meridiano",
		"width": W,
		"floor_h": FH,
		"entry_left": true,
		"start": Vector3(-38.0, 0.05, 0.0),
		"floors": [
			{   # ------------------------------------------------ P0 · Recepción y carga
				"id": 0, "name": "P0 · Recepción y carga", "tag": "P0", "wall_tex": "concrete",
				"holes": [], "walls": [[12.0, "door"], [24.0, "door"]], "platforms": [],
				"props": [[3.0, "shelf_steel_shelves", 0, "decor"], [9.5, "cabinet_filing_cabinet", 0, "decor"], [14.5, "crate_pallet", 0, "decor"],
					[22.0, "table_workbench", 0, "decor"], [29.0, "truck_fork_lift", 0, "decor"], [35.0, "trash_wheelie_bin", 0, "decor"]],
				"crates": [[19.7, "barrel", "", 0.0], [20.3, "barrel", "", 0.0], [16.2, "crate_wood", "", 0.0]],
				"enemies": [], "lamps": [5.0, 18.0, 30.0], "pickups": [],
			},
			{   # ------------------------------------------------ P1 · Depósito con aparejo
				"id": 1, "name": "P1 · Depósito", "tag": "P1", "wall_tex": "metal_panel",
				"holes": [[32.55, 33.45]], "walls": [[10.0, "door"], [22.0, "door"]], "platforms": [],
				"props": [[7.0, "shelf_pinewood_rack_full_height", 0, "decor"], [12.5, "crate_cart", 0, "decor"], [25.5, "crate_plastic_storage_box", 0, "decor"],
					[30.0, "shelf_steel_shelves", 0, "decor"]],
				"crates": [[24.0, "crate_wood", "", 0.0]],
				"enemies": [], "lamps": [5.0, 16.0, 28.0], "pickups": [],
			},
			{   # ------------------------------------------------ P2 · Pasillo de servicio
				"id": 2, "name": "P2 · Servicios", "tag": "P2", "wall_tex": "concrete",
				"holes": [[2.55, 3.45]], "walls": [[12.0, "door"], [26.0, "door"]], "platforms": [],
				"props": [[6.0, "prop_monitor_lcd", 0, "decor"], [20.0, "cabinet_filing_cabinet", 0, "decor"], [30.5, "crate_container", 0, "decor"]],
				"crates": [[15.0, "barrel", "", 0.0]],
				"enemies": [], "lamps": [6.0, 19.0, 31.0], "pickups": [],
			},
			{   # ------------------------------------------------ P3 · Bóveda
				"id": 3, "name": "P3 · Bóveda", "tag": "P3", "wall_tex": "metal_panel",
				"holes": [[32.55, 33.45]], "walls": [[10.0, "door"], [22.0, "door"]], "platforms": [],
				"props": [[8.0, "sf_main_laboratory_computer_bank", 0.5, "decor"], [24.5, "sf_portable_lab_computer", 0, "decor"], [27.0, "prop_locked_locker", 0, "decor"]],
				"crates": [], "enemies": [], "lamps": [4.0, 16.0, 28.0], "pickups": [],
			},
		],
		"roof": {"y": FH * 4.0, "holes": [[29.55, 30.45]]},
		"ladders": [[33.0, 0.0, 4.5, -1.0], [3.0, 4.5, 9.0, 1.0], [33.0, 9.0, 13.5, -1.0], [30.0, 13.5, 18.0, -1.0]],
		"stairs": [], "crater": [], "jumps": [],
		"elevator": {"x": 0.0, "width": 0.0, "stops": []},
	}

## Exterior (y = 0, x < 0): patio de carga. Lo arma CampaignExterior.
## trees: [x, z, lámina, alto] (z ≈ -0,3 = en el plano de juego: el tronco tapa la vista de los guardias) ·
## bushes: [x, z, lámina, ancho] (en el plano: tapa al que está agachado) · decor: [tipo, x, z, …] (z < 0 detrás, z > 0
## adelante y bajo) · noise: x de los tambores vacíos (un tiro los tira y atrae a los guardias) · fence: [x0, x1]
static func exterior() -> Dictionary:
	return {
		"x0": -46.0,
		"trees": [[-41.0, -0.3, "tree_round", 8.0], [-35.5, -0.3, "tree_poplar", 9.0], [-30.0, -0.3, "tree_round_lima", 7.6],
			[-24.5, -0.3, "tree_autumn", 8.2], [-17.5, -0.3, "tree_round", 8.4], [-6.0, -0.3, "tree_pine", 9.4],
			[-40.0, -9.5, "tree_poplar", 10.0], [-29.0, -10.0, "tree_round", 9.0], [-14.0, -9.5, "tree_autumn", 9.4], [-3.0, -10.0, "tree_pine", 11.0]],
		"bushes": [[-33.0, 0.4, "bush_flor", 2.4], [-27.5, 0.45, "bush_lima", 2.2], [-14.0, 0.4, "bush_flor", 2.4], [-9.6, 0.45, "bush_lima", 2.2],
			[-4.2, 0.4, "bush_flor", 2.0]],
		"decor": [
			["container", -42.0, -5.3, 2, 0], ["container", -33.0, -5.3, 1, 1], ["container", -25.5, -5.3, 2, 2], ["container", -17.0, -5.3, 3, 3],
			["container", -9.0, -5.3, 1, 4],
			["pallets", -42.5, -2.0, 5], ["spool", -38.6, -1.8, 0.7], ["forklift", -35.5, -2.6], ["drums", -31.5, -2.0, 4],
			["crates", -27.0, -2.2, 3], ["generator", -22.6, -2.6], ["bin", -19.0, -2.4], ["pallets", -15.4, -2.0, 3],
			["booth", -8.4, -2.8], ["drums", -4.8, -2.4, 3], ["boxes", -1.6, -2.3],
			["lamp", -39.0, -3.1], ["lamp", -13.0, -3.1],
			["cones", -30.4, 1.9], ["sandbags", -19.5, 2.3, 3.0], ["jersey", -45.0, 2.6, 2],
		],
		"noise": -11.5,
		"fence": [-46.0, 0.0],
	}

## Guardias: id, piso (y), x inicial, personaje, arma, rutina [[x, espera, mirada]]. «pair» = conversan (se separan solos).
## «lane»: profundidad del cuerpo (Actor.plane_shift.z; + = más cerca de Sombra). Dos guardias en el mismo x y distinto
## carril quedan uno DETRÁS del otro para la mira: la bala que atraviesa al primero le pega al segundo.
static func guards() -> Array:
	var y1 := FH
	var y2 := FH * 2.0
	var y3 := FH * 3.0
	var y4 := FH * 4.0
	return [
		# exterior: patrulla bajo el reflector y la pareja de la puerta
		{"id": "patio", "y": 0.0, "x": -26.0, "char": "vigia", "w": "m4a1", "route": [[-27.0, 3.0, -1.0], [-15.5, 4.0, 1.0]]},
		{"id": "puerta_a", "y": 0.0, "x": -2.6, "char": "zapador", "w": "m4a1", "route": [[-2.6, 9999.0, -1.0]], "pair": "puerta", "lane": 0.38},
		{"id": "puerta_b", "y": 0.0, "x": -2.6, "char": "mortero", "w": "m4a1", "route": [[-2.6, 14.0, -1.0], [-10.0, 9.0, -1.0], [-2.6, 14.0, -1.0]], "pair": "puerta", "lane": -0.38},
		# P0: pareja que charla, operario junto a los barriles, patrulla de la escalera
		{"id": "p0_a", "y": 0.0, "x": 6.0, "char": "fantasma", "w": "m4a1", "route": [[6.0, 9999.0, 1.0]], "pair": "p0", "lane": 0.36},
		{"id": "p0_b", "y": 0.0, "x": 6.0, "char": "doc", "w": "mp5_1", "route": [[6.0, 12.0, 1.0], [16.5, 8.0, 1.0], [6.0, 12.0, 1.0]], "pair": "p0", "lane": -0.36},
		{"id": "operario", "y": 0.0, "x": 18.8, "char": "zapador", "w": "m1911", "route": [[18.8, 9999.0, 1.0]]},
		{"id": "p0_esc", "y": 0.0, "x": 27.0, "char": "vigia", "w": "m4a1", "route": [[26.0, 4.0, 1.0], [31.0, 4.0, -1.0]]},
		# P1: centinela de espaldas, patrulla bajo la carga colgada, guardia de la escalera
		{"id": "p1_centinela", "y": y1, "x": 27.0, "char": "mortero", "w": "m16_1", "route": [[27.0, 9999.0, -1.0]]},
		{"id": "p1_carga", "y": y1, "x": 14.0, "char": "vigia", "w": "m4a1", "route": [[13.0, 3.0, 1.0], [20.5, 3.0, -1.0]]},
		{"id": "p1_esc", "y": y1, "x": 5.5, "char": "zapador", "w": "m1911", "route": [[5.5, 6.0, 1.0], [5.5, 5.0, -1.0]]},
		# P2: dos patrullas que se cruzan sobre el tanque de gas
		{"id": "p2_a", "y": y2, "x": 9.0, "char": "fantasma", "w": "m4a1", "route": [[8.0, 2.5, 1.0], [22.0, 2.5, -1.0]], "lane": 0.4},
		{"id": "p2_b", "y": y2, "x": 21.0, "char": "doc", "w": "mp5_1", "route": [[22.0, 2.5, -1.0], [8.0, 2.5, 1.0]], "lane": -0.4},
		{"id": "p2_fondo", "y": y2, "x": 30.0, "char": "mortero", "w": "m16_1", "route": [[29.0, 6.0, -1.0], [31.5, 6.0, 1.0]]},
		# P3: patrulla bajo la lámpara y guardia de la bóveda (mira la caja fuerte)
		{"id": "p3_lampara", "y": y3, "x": 16.0, "char": "vigia", "w": "m4a1", "route": [[13.0, 3.0, 1.0], [19.5, 3.0, -1.0]]},
		{"id": "p3_boveda", "y": y3, "x": 6.5, "char": "zapador", "w": "m4a1", "route": [[6.5, 9999.0, -1.0]]},
		# azotea
		{"id": "techo_a", "y": y4, "x": 12.0, "char": "mortero", "w": "m16_1", "route": [[9.0, 4.0, 1.0], [20.0, 4.0, -1.0]]},
		{"id": "techo_b", "y": y4, "x": 25.0, "char": "vigia", "w": "m4a1", "route": [[25.0, 6.0, 1.0], [25.0, 6.0, -1.0]]},
	]

## Trampas que se activan con un disparo a la cadena: [id, x, y del piso, altura del objeto, tipo, radio que aplasta]
static func traps() -> Array:
	return [
		{"id": "reflector", "x": -21.0, "y": 0.0, "h": 6.2, "kind": "reflector", "r": 1.5},
		{"id": "carga", "x": 17.0, "y": FH, "h": 2.9, "kind": "carga", "r": 1.4},
		{"id": "lampara", "x": 16.0, "y": FH * 3.0, "h": 3.0, "kind": "lampara", "r": 1.1},
	]

const VAULT_X := 2.6           ## caja fuerte (P3, pared izquierda)
const VAULT_SECONDS := 7.0     ## lo que tarda Lobo en abrirla (cubrirlo mientras tanto)
const HELI_X := 7.0            ## helipuerto en la azotea
const HELI_DELAY := 35.0       ## segundos desde que tiene el disco hasta que llega el helicóptero
const SNIPER_POS := Vector3(12.0, 26.6, 300.0)    ## azotea del edificio de enfrente, a 300 m (z +): la mira de Sombra
