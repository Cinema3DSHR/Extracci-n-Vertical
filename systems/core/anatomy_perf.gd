class_name AnatomyPerf
extends Node
## ANALIZADOR DE RENDIMIENTO DE LA ANATOMÍA (modo práctica → «ANALIZAR RENDIMIENTO (anatomía)»).
## Todo automático y corto (≈ 1 a 2 minutos en el teléfono). Para cada anatomía (1 Z-Anatomy · 2 Tripo3D · 3 paquete
## comprado) y cada calidad (ALTA · MEDIA · BAJA) crea un maniquí NUEVO y:
##   1. mide cuánto tarda en cargar la anatomía del personaje (lo que pasa la primera vez que algo la necesita);
##   2. dispara al cráneo por primera vez («disparo frío»: nada precalentado) y mide la traba: tiempo del daño, tiempo de
##      mostrar los rayos X, el cuadro del disparo y los 3 siguientes, y los FPS siguientes;
##   3. repite el disparo al cráneo y dispara al pecho y al muslo («disparo caliente»);
##   4. cuenta qué grupos anatómicos se dibujan en cada disparo, por región del cuerpo (¿carga brazos y pies al disparar
##      a la cabeza?), cuántas mallas se crearon y cuántas hay cargadas;
##   5. en ALTA, con un disparo al pecho: muestra sólo huesos / sólo órganos / sólo vasos / nada, para ver qué sistema es el
##      pesado de verdad.
## No apaga nada del juego (luces, sombras, decorado…): sólo juega con los cuerpos y la anatomía.
## Los tiempos por llamado salen de Prof (AnatomyBody, Injuries, Blood, Dismember). Informe: user://informe_anatomia.txt (+ .json).

signal progress(text: String, k: float)
signal finished(report: String)

const NAMES := {3: "Anatomía v3 (africano + mejoras)"}
const LEVEL_NAMES := ["BAJA", "MEDIA", "ALTA"]
const REGIONS := ["cabeza y cuello", "torso y pelvis", "brazos y manos", "piernas y pies"]
const SHOTS := [
	{"id": "craneo", "label": "cráneo", "zone": "head", "bone": "mixamorig_Head", "name": "cráneo"},
	{"id": "pecho", "label": "costillas izq", "zone": "torso", "bone": "mixamorig_Spine2", "name": "pecho"},
	{"id": "muslo", "label": "fémur izq", "zone": "leg", "bone": "mixamorig_LeftUpLeg", "name": "muslo"},
]
const CHAR := "vigia"

var host: Node3D                       ## PracticeGame o Game (necesita camera y player)
var quick := false                     ## pruebas automáticas: menos anatomías y cuadros
var steady_frames := 14
var running := false
var results: Array = []                ## una entrada por (anatomía, calidad)
var ablation := {}                     ## anatomía → {filtro: {ms, tris}}
var warmup := {}                       ## primer disparo de la sesión (compila shaders)
var report_text := ""
var _last := 0
var _dummy: Actor
var _saved := {}

# ------------------------------------------------------------------------------------------------ utilidades

func _next() -> float:
	await get_tree().process_frame
	var now := Time.get_ticks_usec()
	var d := (now - _last) / 1000.0
	_last = now
	return d

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
	_last = Time.get_ticks_usec()

static func _median(a: Array) -> float:
	if a.is_empty():
		return 0.0
	var b := a.duplicate()
	b.sort()
	return float(b[b.size() / 2])

static func _avg(a: Array) -> float:
	if a.is_empty():
		return 0.0
	var s := 0.0
	for v in a:
		s += float(v)
	return s / a.size()

static func _max(a: Array) -> float:
	var m := 0.0
	for v in a:
		m = maxf(m, float(v))
	return m

func _aim_camera() -> void:
	if _dummy == null or not is_instance_valid(_dummy) or _dummy.skel == null:
		return
	var cam: SideCamera = host.camera
	var b := _dummy.skel.find_bone("mixamorig_Spine2")
	var c := _dummy.skel.global_transform * _dummy.skel.get_bone_global_pose(b).origin
	cam.override_target(c + Vector3(0.25, 0.25, 1.7), c + Vector3(0, 0.1, 0), 40.0)
	cam.global_position = c + Vector3(0.25, 0.25, 1.7)
	cam.look_at(c + Vector3(0, 0.1, 0))

## Cuadros con la cámara puesta sobre el maniquí; devuelve los ms de cada uno.
func _measure(n: int) -> Array:
	var out := []
	_last = Time.get_ticks_usec()
	for i in n:
		_aim_camera()
		out.append(await _next())
	return out

static func _region_of(bone: String) -> int:
	var b := bone.trim_prefix("mixamorig_")
	if b.contains("Shoulder") or b.begins_with("Spine") or b.begins_with("Hips"):
		return 1
	if b.begins_with("Head") or b.begins_with("Neck"):
		return 0
	if b.contains("Arm") or b.contains("Hand"):
		return 2
	if b.contains("Leg") or b.contains("Foot") or b.contains("Toe"):
		return 3
	return 1

static func _tris(m: Mesh) -> int:
	if m == null or m.get_surface_count() == 0:
		return 0
	var am := m as ArrayMesh
	if am == null:
		return 0
	var n: int = am.surface_get_array_index_len(0)
	if n <= 0:
		n = am.surface_get_array_len(0)
	return n / 3

## Qué se dibuja ahora: grupos y triángulos por región y por sistema.
func _visible(anat: AnatomyBody) -> Dictionary:
	var reg_g := [0, 0, 0, 0]
	var reg_t := [0, 0, 0, 0]
	var sys := {}
	var labels_by_region := [[], [], [], []]
	var total_t := 0
	for n in anat.meshes:
		var mi := anat.meshes[n] as MeshInstance3D
		if not mi.visible:
			continue
		var g: Dictionary = anat.groups[n]
		var r := _region_of(str(g.bone))
		var t := _tris(mi.mesh)
		reg_g[r] += 1
		reg_t[r] += t
		total_t += t
		var s := str(g.system)
		var e: Array = sys.get(s, [0, 0])
		sys[s] = [int(e[0]) + 1, int(e[1]) + t]
		if labels_by_region[r].size() < 6:
			labels_by_region[r].append(str(g.label))
	for n in anat.frags:
		for f in anat.frags[n]:
			if anat.frag_meshes.has(f.node) and (anat.frag_meshes[f.node] as MeshInstance3D).visible:
				var r2 := _region_of(str(anat.groups[n].bone)) if anat.groups.has(n) else 1
				var t2 := _tris((anat.frag_meshes[f.node] as MeshInstance3D).mesh)
				reg_g[r2] += 1
				reg_t[r2] += t2
				total_t += t2
				var e2: Array = sys.get("hueso", [0, 0])
				sys["hueso"] = [int(e2[0]) + 1, int(e2[1]) + t2]
	return {"reg_g": reg_g, "reg_t": reg_t, "sys": sys, "total": total_t, "labels": labels_by_region}

func _loaded(anat: AnatomyBody) -> Dictionary:
	var t := 0
	for n in anat.groups:
		t += _tris((anat.groups[n].mesh as Mesh))
	var ft := 0
	var fn := 0
	for n in anat.frags:
		for f in anat.frags[n]:
			fn += 1
			ft += _tris(f.mesh as Mesh)
	return {"groups": anat.groups.size(), "tris": t, "frags": fn, "frag_tris": ft, "meshes": anat.meshes.size() + anat.frag_meshes.size()}

## ¿Ya están armados todos los árboles de triángulos de este personaje?
func _tm_ready(anat: AnatomyBody) -> bool:
	for n in anat.groups:
		if anat.groups[n].tm == null:
			return false
	return true

func _clean(anat: AnatomyBody) -> void:
	anat.hide_all()
	anat.wounds.clear()
	anat.broken.clear()
	anat.break_hits.clear()
	anat.zones.clear()
	anat._pending_gibs.clear()
	anat._seq = 0
	if _dummy and is_instance_valid(_dummy):
		_dummy.injuries = Injuries.new()

# ------------------------------------------------------------------------------------------------ un disparo

func _shot(anat: AnatomyBody, spec: Dictionary, baseline_ms: float) -> Dictionary:
	_clean(anat)
	await _frames(3)
	Prof.reset()
	var n := anat.find_group(str(spec.label))
	if n == "":
		return {"error": "sin grupo «%s»" % spec.label}
	var tgt := anat.bind_to_world(n, anat.groups[n].center)
	var info := {"type": "bullet", "zone": spec.zone, "bone": spec.bone, "point": Vector3(tgt.x - 0.25, tgt.y, 0.0), "dir": Vector3.RIGHT,
		"damage": 40.0, "penetration": 8.0, "shooter": host.player, "distance": 10.0, "ammo_fx": {}}
	_aim_camera()
	var t0 := Time.get_ticks_usec()
	_dummy.take_damage(info)
	var t_dmg := Time.get_ticks_usec() - t0
	var main := str((_dummy.last_hit_info as Dictionary).get("anatomy_main", ""))
	var t1 := Time.get_ticks_usec()
	if main != "" and anat.wounds.has(main):
		anat.show_killcam(main, 0.0)
	else:
		anat.show_xray([{"node": n, "pos": anat.groups[n].center}], 99.0, true, 0.2)
	var t_show := Time.get_ticks_usec() - t1
	_last = t0
	var first := await _next()                       # el cuadro del disparo: todo lo anterior + dibujar
	var next3: Array = []
	for i in 3:
		_aim_camera()
		next3.append(await _next())
	var steady := await _measure(steady_frames)
	var vis := _visible(anat)
	var prof := Prof.snapshot()
	var med := _median(steady)
	var worst := maxf(first, _max(next3))
	return {
		"damage_ms": t_dmg / 1000.0, "show_ms": t_show / 1000.0, "frame0_ms": first, "next3_ms": next3,
		"hitch_ms": maxf(0.0, worst - maxf(baseline_ms, med)), "steady_ms": med, "steady_fps": 1000.0 / maxf(med, 0.001),
		"steady_max_ms": _max(steady), "over33": steady.filter(func(x): return float(x) > 33.4).size(),
		"visible": vis, "prof": prof, "texts": ((_dummy.last_hit_info as Dictionary).get("injuries", []) as Array).slice(0, 4),
		"prims": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
	}

# ------------------------------------------------------------------------------------------------ una combinación

func _spawn(ver: int) -> Dictionary:
	if _dummy and is_instance_valid(_dummy):
		_dummy.queue_free()
		await get_tree().process_frame
	AnatomyBody.use_version(ver)
	Prof.reset()
	var t0 := Time.get_ticks_usec()
	_dummy = Actor.new()
	_dummy.name = "ManiquiRendimiento"
	_dummy.character_id = CHAR
	_dummy.team = 1
	_dummy.max_health = 1000000.0
	_dummy.health = 1000000.0
	host.add_child(_dummy)
	var p: Vector3 = host.player.global_position
	_dummy.global_position = Vector3(p.x + 12.0, p.y, 0.0)
	_dummy.facing = -1.0
	_dummy.aim_dir = Vector2(-1, 0)
	var t_actor := Time.get_ticks_usec() - t0
	await _frames(6)
	# carga en segundo plano de los datos del personaje (lo que hace warm() al empezar) y después la creación en el hilo principal
	var path := AnatomyBody.fit_dir + CHAR + ".scn"
	var tw := Time.get_ticks_usec()
	AnatomyBody.warm(CHAR)
	var guard := 0
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS and guard < 1200:
		await get_tree().process_frame
		guard += 1
	var t_warm := Time.get_ticks_usec() - tw
	_last = Time.get_ticks_usec()
	var t1 := Time.get_ticks_usec()
	var anat := AnatomyBody.for_actor(_dummy)
	var t_setup := Time.get_ticks_usec() - t1
	var fr0 := await _next()
	return {"anat": anat, "actor_ms": t_actor / 1000.0, "warm_ms": t_warm / 1000.0, "setup_ms": t_setup / 1000.0, "setup_frame_ms": fr0,
		"setup_prof": Prof.snapshot()}

func _combo(ver: int, level: int, with_ablation: bool) -> Dictionary:
	var sp: Dictionary = await _spawn(ver)
	var anat: AnatomyBody = sp.anat
	if anat == null or not anat.available:
		return {"ver": ver, "level": level, "error": "sin anatomía para %s" % CHAR}
	await _frames(8)
	var idle := await _measure(8)
	var base_ms := _median(idle)
	var out := {"ver": ver, "level": level, "load": sp, "loaded": _loaded(anat), "idle_ms": base_ms, "shots": {}}
	out.load.erase("anat")
	var shots: Dictionary = out.shots
	# disparo FRÍO (el primero a ese personaje con esa anatomía) y después los CALIENTES
	shots["craneo_frio"] = await _shot(anat, SHOTS[0], base_ms)
	# precalentamiento en segundo plano (árboles de triángulos de la bala): cuántos cuadros y cuánto tarda en terminar
	var tw := Time.get_ticks_usec()
	var fr0 := Engine.get_process_frames()
	var guard := 0
	while not _tm_ready(anat) and guard < 3000:
		await get_tree().process_frame
		guard += 1
	out["prewarm_ms"] = (Time.get_ticks_usec() - tw) / 1000.0
	out["prewarm_frames"] = Engine.get_process_frames() - fr0
	shots["craneo"] = await _shot(anat, SHOTS[0], base_ms)
	shots["pecho"] = await _shot(anat, SHOTS[1], base_ms)
	if not quick:
		shots["muslo"] = await _shot(anat, SHOTS[2], base_ms)
	out["loaded_after"] = _loaded(anat)
	if with_ablation:
		await _shot(anat, SHOTS[1], base_ms)         # deja el pecho herido y a la vista
		var ab := {}
		var n_frames := 8 if quick else 10
		for f in [["recorte amplio (antes)", "", false], ["recorte ajustado (ahora)", "", true], ["sólo huesos", "hueso", true],
				["sólo órganos", "organo", true], ["sólo vasos", "vaso", true]]:
			AnatomyBody.only_system = str(f[1])
			AnatomyBody.tight_cull = bool(f[2])
			anat._refresh_visible()
			await _frames(2)
			var ms := await _measure(n_frames)
			var vis := _visible(anat)
			ab[f[0]] = {"ms": _median(ms), "tris": vis.total, "groups": int(vis.reg_g[0]) + int(vis.reg_g[1]) + int(vis.reg_g[2]) + int(vis.reg_g[3])}
		AnatomyBody.only_system = ""
		AnatomyBody.tight_cull = true
		# cuánto cuesta abrir la ropa: ventana completa con la ropa intacta / sin la pasada de contorno
		var zl: Array = anat.zones.duplicate()
		var zr := anat.zone_r
		for f in [["sin abrir la ropa", 1], ["ropa sin contorno", 2]]:
			AnatomyBody.skin_mode = int(f[1])
			anat.hide_all()
			anat.show_xray(zl, 99.0, true, zr)
			await _frames(2)
			var ms2 := await _measure(n_frames)
			var vis2 := _visible(anat)
			ab[f[0]] = {"ms": _median(ms2), "tris": vis2.total, "groups": 0}
		AnatomyBody.skin_mode = 0
		anat.hide_all()
		await _frames(2)
		var off := await _measure(n_frames)
		ab["sin rayos X"] = {"ms": _median(off), "tris": 0, "groups": 0}
		out["ablation"] = ab
	anat.hide_all()
	return out

# ------------------------------------------------------------------------------------------------ corrida

func run() -> void:
	if running:
		return
	running = true
	results.clear()
	var old_vsync := DisplayServer.window_get_vsync_mode()
	var old_fps := Engine.max_fps
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	get_tree().paused = false
	Engine.time_scale = 1.0
	# se guarda y se restaura la configuración del jugador
	for k in Settings.KEYS:
		_saved[k] = Settings.get(k)
	var old_fit := AnatomyBody.fit_dir
	var old_dummy_visible := true
	var pd = host.get("dummy")
	if pd and is_instance_valid(pd):
		old_dummy_visible = (pd as Node3D).visible
		(pd as Node3D).visible = false
	var ctl = host.get("controller")
	if ctl:
		(ctl as Node).set_physics_process(false)
	Settings.bullet_time = 0
	Settings.xray_hits = 0
	Settings.kill_cam = 0
	Engine.max_fps = 0
	var versions := [3]
	var levels := [2] if quick else [2, 1, 0]
	var total := versions.size() * levels.size() + 1
	var step := 0
	# calentamiento: el primer disparo de la sesión compila los shaders de los rayos X (una sola vez); se mide aparte
	progress.emit("Calentando (compilación de shaders)…", 0.0)
	Settings.xray = 2
	var wu: Dictionary = await _combo(versions[versions.size() - 1], 2, false)
	warmup = wu
	step += 1
	for lv in levels:
		for k in Settings.PRESET_VALUES:
			Settings.set(k, Settings.PRESET_VALUES[k][lv])
		Settings.set("quality_preset", lv)
		Settings.apply()
		Engine.max_fps = 0                  # (Settings.apply() lo vuelve a topear a 30)
		for v in versions:
			progress.emit("%s · %s" % [NAMES[v], LEVEL_NAMES[lv]], float(step) / total)
			var c: Dictionary = await _combo(v, lv, lv == 2)
			results.append(c)
			if c.has("ablation"):
				ablation[v] = c.ablation
			step += 1
	# restaurar todo
	if _dummy and is_instance_valid(_dummy):
		_dummy.queue_free()
	AnatomyBody.only_system = ""
	for k in _saved:
		Settings.set(k, _saved[k])
	Settings.apply()
	Settings.save_settings()
	AnatomyBody.fit_dir = old_fit
	AnatomyBody._cpu.clear()
	AnatomyBody._cpu_frags.clear()
	AnatomyBody._scenes.clear()
	AnatomyBody._warming.clear()
	if pd and is_instance_valid(pd):
		(pd as Node3D).visible = old_dummy_visible
	if ctl:
		(ctl as Node).set_physics_process(true)
	DisplayServer.window_set_vsync_mode(old_vsync)
	Engine.max_fps = old_fps
	report_text = _report()
	_save(report_text)
	running = false
	progress.emit("Listo", 1.0)
	finished.emit(report_text)

# ------------------------------------------------------------------------------------------------ informe

func _res(ver: int, level: int) -> Dictionary:
	for r in results:
		if int(r.ver) == ver and int(r.level) == level:
			return r
	return {}

static func _ms(x: float) -> String:
	return "%.0f ms" % x if x >= 10.0 else "%.1f ms" % x

func _top_prof(prof: Dictionary, n: int) -> String:
	var rows := []
	for k in prof:
		rows.append([k, float(prof[k][0]) / 1000.0, int(prof[k][1]), float(prof[k][2]) / 1000.0])
	rows.sort_custom(func(a, b): return a[1] > b[1])
	var s := ""
	for i in mini(n, rows.size()):
		s += "      %-52s %7.1f ms  (%d veces, máx %.1f ms)\n" % [rows[i][0], rows[i][1], rows[i][2], rows[i][3]]
	return s

func _report() -> String:
	var t := "ANÁLISIS DE RENDIMIENTO DE LA ANATOMÍA\n"
	t += "Equipo: %s · %s · %dx%d · motor %s\n" % [OS.get_model_name(), RenderingServer.get_video_adapter_name(), DisplayServer.window_get_size().x, DisplayServer.window_get_size().y, Engine.get_version_info().string]
	t += "Maniquí: %s. Cada disparo es real (daño, huesos, sangre, rayos X) pero sin cámara lenta. «Frío» = primer disparo a ese personaje con esa anatomía.\n" % CHAR
	if OS.get_name() != "Android":
		t += "AVISO: no se midió en un teléfono: sirve para comparar las anatomías entre sí, no para saber los FPS reales del teléfono.\n"
	var shown_vers := [3]
	# --- 1. resumen
	t += "\n1) RESUMEN POR ANATOMÍA Y CALIDAD\n"
	t += "   traba = lo que se pasa de lo normal en el cuadro del disparo y los 3 siguientes. FPS = con los rayos X abiertos.\n"
	t += "   «1er tiro» = disparo inmediato (el maniquí acaba de aparecer, precalentamiento sin terminar). «tiro 2» = ya precalentado.\n"
	t += "   %-30s %-6s %10s %14s %14s %9s %9s\n" % ["anatomía", "calidad", "carga", "traba 1er tiro", "traba tiro 2", "FPS rx", "FPS sin"]
	var levels := [2] if quick else [2, 1, 0]
	for lv in levels:
		for v in shown_vers:
			var r := _res(v, lv)
			if r.is_empty() or r.has("error"):
				continue
			var s1: Dictionary = r.shots.craneo_frio
			var s2: Dictionary = r.shots.craneo
			t += "   %-30s %-6s %10s %14s %14s %9.0f %9.0f\n" % [NAMES[v], LEVEL_NAMES[lv], _ms(float(r.load.setup_ms)), _ms(float(s1.get("hitch_ms", 0.0))),
				_ms(float(s2.get("hitch_ms", 0.0))), float(s2.get("steady_fps", 0.0)), 1000.0 / maxf(float(r.idle_ms), 0.001)]
	if not warmup.is_empty() and warmup.has("shots"):
		var w: Dictionary = warmup.shots.craneo_frio
		t += "   Primer disparo de TODA la sesión (compila shaders, ocurre una sola vez): traba de %s.\n" % _ms(float(w.get("hitch_ms", 0.0)))
	# --- 2. qué llamado traba
	t += "\n2) QUÉ LLAMADO TRABA EL PRIMER DISPARO AL CRÁNEO (calidad ALTA)\n"
	for v in shown_vers:
		var r := _res(v, 2)
		if r.is_empty() or r.has("error"):
			continue
		var s: Dictionary = r.shots.craneo_frio
		t += "   %s\n" % NAMES[v]
		t += "      cargar la anatomía del personaje: %s (en 2º plano %s)  ·  daño: %s  ·  mostrar rayos X: %s  ·  cuadro del disparo: %s\n" % [
			_ms(float(r.load.setup_ms)), _ms(float(r.load.warm_ms)), _ms(float(s.damage_ms)), _ms(float(s.show_ms)), _ms(float(s.frame0_ms))]
		t += _top_prof(s.prof, 6)
		var s2p: Dictionary = r.shots.craneo
		t += "      disparo repetido al cráneo (ya precalentado): daño %s · mostrar %s · cuadro del disparo %s\n" % [_ms(float(s2p.damage_ms)), _ms(float(s2p.show_ms)), _ms(float(s2p.frame0_ms))]
		t += _top_prof(s2p.prof, 4)
		t += "      al cargar (solo): \n" + _top_prof(r.load.setup_prof, 3)
		t += "      el precalentamiento en segundo plano (árboles de triángulos) tardó %.1f s = %d cuadros después de aparecer el maniquí; un disparo antes de eso arma los árboles que faltan en el momento.\n" % [float(r.get("prewarm_ms", 0.0)) / 1000.0, int(r.get("prewarm_frames", 0))]
	# --- 3. qué se dibuja
	t += "\n3) QUÉ SE DIBUJA EN CADA DISPARO (calidad ALTA, disparo repetido): grupos / triángulos por región\n"
	for v in shown_vers:
		var r := _res(v, 2)
		if r.is_empty() or r.has("error"):
			continue
		t += "   %s — cargados: %d grupos, %.2f M triángulos, %d fragmentos de hueso; mallas creadas tras los disparos: %d\n" % [NAMES[v], int(r.loaded.groups),
			float(r.loaded.tris) / 1.0e6, int(r.loaded.frags), int(r.loaded_after.meshes)]
		for sh in ["craneo", "pecho", "muslo"]:
			if not r.shots.has(sh) or (r.shots[sh] as Dictionary).has("error"):
				continue
			var vis: Dictionary = r.shots[sh].visible
			var line := ""
			for i in 4:
				line += " %s %d/%s ·" % [REGIONS[i].split(" ")[0], int(vis.reg_g[i]), _k(int(vis.reg_t[i]))]
			t += "      disparo al %-7s:%s total %s tri · %.0f FPS · %s\n" % [sh, line, _k(int(vis.total)), float(r.shots[sh].steady_fps), "; ".join(r.shots[sh].texts)]
	# --- 4. ablación
	t += "\n4) QUÉ SISTEMA PESA (calidad ALTA, disparo al pecho, cuadro medio con cada sistema a la vista)\n"
	t += "   (cuadro medio / triángulos dibujados; «recorte ajustado» = sólo los grupos que tocan la ventana de rayos X)\n"
	t += "   %-26s %17s %17s %15s %15s %15s %17s %17s %13s\n" % ["anatomía", "recorte amplio", "recorte ajustado", "sólo huesos", "sólo órganos", "sólo vasos", "sin abrir ropa", "ropa sin contorno", "sin rayos X"]
	for v in shown_vers:
		if not ablation.has(v):
			continue
		var ab: Dictionary = ablation[v]
		var line := "   %-26s" % NAMES[v].split(" (")[0]
		for k in ["recorte amplio (antes)", "recorte ajustado (ahora)", "sólo huesos", "sólo órganos", "sólo vasos", "sin abrir la ropa", "ropa sin contorno", "sin rayos X"]:
			line += " %15s" % ("%.0f ms/%s" % [float(ab[k].ms), _k(int(ab[k].tris))])
		t += line + "\n"
	# --- 5. conclusiones
	t += "\n5) CONCLUSIONES\n"
	for line in _conclusions(shown_vers):
		t += "   • " + line + "\n"
	return t

static func _k(n: int) -> String:
	return "%.0fk" % (n / 1000.0) if n >= 1000 else str(n)

func _conclusions(vers: Array) -> Array:
	var out := []
	var best := 0
	var best_v := -1.0
	for v in vers:
		var r := _res(v, 2)
		if r.is_empty() or r.has("error"):
			continue
		var s1: Dictionary = r.shots.craneo_frio
		var s2: Dictionary = r.shots.craneo
		var score := float(s2.steady_fps) - float(s1.hitch_ms) * 0.02
		if score > best_v:
			best_v = score
			best = v
		# qué domina el primer disparo
		var cold_total := float(s1.damage_ms) + float(s1.show_ms)
		var top := ""
		var topv := 0.0
		for k in s1.prof:
			var m := float(s1.prof[k][0]) / 1000.0
			if m > topv and not str(k).begins_with("Injuries") and not str(k).begins_with("show_xray") and not str(k).begins_with("trace"):
				topv = m
				top = str(k)
		if float(s1.hitch_ms) > float(s2.hitch_ms) * 2.0 + 8.0:
			out.append("%s: el PRIMER disparo se traba %s contra %s en el segundo; son costos de «primera vez» (daño %s + mostrar %s). Lo que más pesa: %s (%.0f ms)." % [
				NAMES[v], _ms(float(s1.hitch_ms)), _ms(float(s2.hitch_ms)), _ms(float(s1.damage_ms)), _ms(float(s1.show_ms)), top, topv])
		# qué se dibuja al disparar al cráneo, por región
		var vis: Dictionary = r.shots.craneo.visible
		var tot := maxi(int(vis.total), 1)
		var far_g := int(vis.reg_g[2]) + int(vis.reg_g[3])
		out.append("%s: al disparar al CRÁNEO se dibujan %s triángulos: cabeza y cuello %s (%.0f %%), torso y pelvis %s (%.0f %%), brazos y piernas %s (%.0f %%, %d grupos)." % [
			NAMES[v], _k(int(vis.total)), _k(int(vis.reg_t[0])), 100.0 * int(vis.reg_t[0]) / tot, _k(int(vis.reg_t[1])), 100.0 * int(vis.reg_t[1]) / tot,
			_k(int(vis.reg_t[2]) + int(vis.reg_t[3])), 100.0 * (int(vis.reg_t[2]) + int(vis.reg_t[3])) / tot, far_g])
		# mallas cargadas vs dibujadas
		out.append("%s: hay %.2f M triángulos cargados en memoria por personaje y se dibujan %s: la diferencia pesa en memoria y en la carga, no en cada cuadro." % [
			NAMES[v], float(r.loaded.tris + r.loaded.frag_tris) / 1.0e6, _k(int(vis.total))])
		# ablación
		if ablation.has(v):
			var ab: Dictionary = ablation[v]
			var base: float = float(ab["sin rayos X"].ms)
			var ant: float = float(ab["recorte amplio (antes)"].ms)
			var aho: float = float(ab["recorte ajustado (ahora)"].ms)
			var gain := ant - aho
			if ab.has("sin abrir la ropa"):
				var sr: float = float(ab["sin abrir la ropa"].ms)
				var sc: float = float(ab["ropa sin contorno"].ms)
				out.append("%s: abrir la ropa cuesta %.0f ms de los %.0f del cuadro con rayos X (sin abrirla %.0f ms; sin la pasada de contorno %.0f ms)." % [NAMES[v], aho - sr, aho, sr, sc])
			if gain > maxf(3.0, ant * 0.04):
				out.append("%s: el recorte ajustado dibuja %s triángulos en vez de %s y baja el cuadro de %.0f a %.0f ms (%.0f %% de lo que cuestan los rayos X) sin cambiar lo que se ve." % [
					NAMES[v], _k(int(ab["recorte ajustado (ahora)"].tris)), _k(int(ab["recorte amplio (antes)"].tris)), ant, aho, 100.0 * gain / maxf(ant - base, 0.001)])
			else:
				out.append("%s: el recorte ajustado dibuja %s triángulos en vez de %s; la mejora de cuadro (%.0f → %.0f ms) está dentro del ruido de la medición." % [
					NAMES[v], _k(int(ab["recorte ajustado (ahora)"].tris)), _k(int(ab["recorte amplio (antes)"].tris)), ant, aho])
			var worst_k := ""
			var worst_d := 0.0
			for k in ["sólo huesos", "sólo órganos", "sólo vasos"]:
				var d: float = float(ab[k].ms) - base
				if d > worst_d:
					worst_d = d
					worst_k = k
			if worst_k != "":
				out.append("%s: el sistema que más cuadro cuesta es «%s» (+%.1f ms sobre no mostrar rayos X)." % [NAMES[v], worst_k, worst_d])
	if best != 0:
		out.append("Mejor rendimiento medido: %s." % NAMES[best])
	return out

func _save(text: String) -> void:
	var f := FileAccess.open("user://informe_anatomia.txt", FileAccess.WRITE)
	if f:
		f.store_string(text)
		f.close()
	var j := FileAccess.open("user://informe_anatomia.json", FileAccess.WRITE)
	if j:
		j.store_string(JSON.stringify({"results": results, "ablation": ablation, "warmup": warmup}, "  "))
		j.close()
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		DisplayServer.clipboard_set(text)
