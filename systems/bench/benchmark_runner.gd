class_name BenchmarkRunner
extends Control
## BENCHMARK de rendimiento (docs/BENCHMARK.md). Pantalla técnica aparte: no está en el HUD ni en el flujo normal de las partidas.
## Entradas: Ajustes → Rendimiento → «BENCHMARK» (desde el menú principal) o `--benchmark` (+ `--bench-escenario=S2 --bench-rep=1 --bench-auto`).
## Para cada escenario arma una partida REAL (BenchScenarios), calienta, mide con BenchMetrics y guarda un JSON por repetición en
## user://benchmark/. Sólo mide: no cambia calidad, mapas ni mecánicas. Lo que toca durante la prueba (distancia de cámara, cámara
## lenta apagada, tope de FPS en la prolongada) se restaura al terminar, se cancele o falle.

signal finished(files: Array)

const OUT_DIR := "user://benchmark/"
const MENU_SCENE := "res://scenes/main.tscn"

var cfg := {}
var results: Array = []                 ## rutas de los JSON guardados en esta sesión
var running := false
var cancel_requested := false
var headless_mode := false              ## sin interfaz (prueba de humo)
var live_overlay := true
var uncapped_all := false               ## sin tope de FPS en TODOS los escenarios (la prolongada siempre va sin tope)

var _opt_scen: OptionButton
var _opt_rep: OptionButton
var _chk_live: CheckBox
var _chk_unc: CheckBox
var _panel: Control
var _overlay: Label
var _bar: ProgressBar
var _status: Label
var _avail: Label
var _btn_start: Button
var _cancel_float: Button
var _world: Node3D
var _saved := {}
var _live_t := 0.0
var _metrics: BenchMetrics
var _job_progress := 0.0
var _job_text := ""
var _last: Array = []                 ## resultados (diccionarios) de la última tanda, para copiarlos

func _ready() -> void:
	cfg = BenchScenarios.load_cfg()
	process_mode = Node.PROCESS_MODE_ALWAYS
	if headless_mode:
		return
	_build_ui()
	var args := OS.get_cmdline_user_args()
	var sid := ""
	var rep := 0
	var auto := false
	for a in args:
		if a.begins_with("--bench-escenario="):
			sid = a.get_slice("=", 1)
		elif a.begins_with("--bench-rep="):
			rep = int(a.get_slice("=", 1))
		elif a == "--bench-auto":
			auto = true
	if sid != "":
		for i in _opt_scen.item_count:
			if str(_opt_scen.get_item_metadata(i)) == sid:
				_opt_scen.select(i)
		_opt_rep.select(clampi(rep, 0, 3))
	if auto:
		_on_start.call_deferred()

func _exit_tree() -> void:
	_restore_state()
	BenchMetrics.ai_on = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if running:
			cancel_requested = true
		else:
			_back()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if running:
			cancel_requested = true
		else:
			_back()

# ------------------------------------------------------------------------------------------------ interfaz

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.97, 0.97, 0.96)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_panel = MarginContainer.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	for m in ["left", "right", "top", "bottom"]:
		(_panel as MarginContainer).add_theme_constant_override("margin_" + m, 24)
	add_child(_panel)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(sc)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 10)
	sc.add_child(vb)
	var title := Label.new()
	title.text = "BENCHMARK DE RENDIMIENTO"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(0.1, 0.1, 0.12))
	vb.add_child(title)
	var sub := Label.new()
	sub.text = "Mide el juego real (no una versión simplificada). Calentamiento %d s + medición %d s · semilla %d. Resultados en user://benchmark/ (JSON)." % [
		int(cfg.get("calentamiento_s", 10)), int(cfg.get("medicion_s", 60)), int(cfg.get("semilla", 12345))]
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_color_override("font_color", Color(0.3, 0.3, 0.33))
	vb.add_child(sub)
	_opt_scen = OptionButton.new()
	_opt_scen.custom_minimum_size = Vector2(0, 56)
	_opt_scen.add_item("TODOS LOS ESCENARIOS (S1 … S9; la prolongada S10 va aparte)")
	_opt_scen.set_item_metadata(0, "*")
	for s in BenchScenarios.scenarios(cfg):
		_opt_scen.add_item("%s · %s" % [s.id, s.nombre])
		_opt_scen.set_item_metadata(_opt_scen.item_count - 1, str(s.id))
	vb.add_child(_labeled("Escenario", _opt_scen))
	_opt_rep = OptionButton.new()
	_opt_rep.custom_minimum_size = Vector2(0, 56)
	for t in ["Todas (las repeticiones del escenario)", "Repetición 1", "Repetición 2", "Repetición 3"]:
		_opt_rep.add_item(t)
	vb.add_child(_labeled("Repetición", _opt_rep))
	_chk_live = CheckBox.new()
	_chk_live.text = "Mostrar métricas en vivo durante la medición (una línea, 2 veces por segundo)"
	_chk_live.button_pressed = true
	_dark(_chk_live)
	vb.add_child(_chk_live)
	_chk_unc = CheckBox.new()
	_chk_unc.text = "Sin tope de FPS (Engine.max_fps = 0) en todos los escenarios (la prolongada S10 siempre va sin tope)"
	_dark(_chk_unc)
	vb.add_child(_chk_unc)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	vb.add_child(hb)
	_btn_start = _button("▶  INICIAR", _on_start)
	hb.add_child(_btn_start)
	hb.add_child(_button("Comprobar mediciones", _on_check))
	hb.add_child(_button("Volver al menú", _back))
	var hb2 := HBoxContainer.new()
	hb2.add_theme_constant_override("separation", 12)
	vb.add_child(hb2)
	hb2.add_child(_button("Copiar resumen", func(): _copy(summary_text())))
	hb2.add_child(_button("Copiar último JSON", func(): _copy(JSON.stringify(_last[-1], "  ") if not _last.is_empty() else "")))
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(0, 28)
	_bar.max_value = 1.0
	vb.add_child(_bar)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", Color(0.1, 0.1, 0.12))
	vb.add_child(_status)
	_avail = Label.new()
	_avail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_avail.add_theme_font_size_override("font_size", 15)
	_avail.add_theme_color_override("font_color", Color(0.3, 0.3, 0.33))
	vb.add_child(_avail)
	_overlay = Label.new()
	_overlay.position = Vector2(14, 8)
	_overlay.add_theme_font_size_override("font_size", 18)
	_overlay.add_theme_color_override("font_color", Color(1, 0.95, 0.6))
	_overlay.add_theme_color_override("font_outline_color", Color.BLACK)
	_overlay.add_theme_constant_override("outline_size", 6)
	_overlay.visible = false
	var ol := CanvasLayer.new()
	ol.layer = 60
	add_child(ol)
	ol.add_child(_overlay)
	var cl := CanvasLayer.new()
	cl.layer = 61
	add_child(cl)
	_cancel_float = _button("■ CANCELAR", func(): cancel_requested = true)
	_cancel_float.position = Vector2(14, 90)
	_cancel_float.visible = false
	cl.add_child(_cancel_float)
	_status.text = "Listo. Elegí un escenario y tocá INICIAR. Mientras mide no toques la pantalla."

func _labeled(text: String, c: Control) -> Control:
	var v := VBoxContainer.new()
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", Color(0.3, 0.3, 0.33))
	v.add_child(l)
	v.add_child(c)
	return v

func _dark(c: CheckBox) -> void:
	for k in ["font_color", "font_pressed_color", "font_hover_color", "font_focus_color", "font_hover_pressed_color"]:
		c.add_theme_color_override(k, Color(0.1, 0.1, 0.12))

func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(220, 56)
	b.pressed.connect(cb)
	return b

func _copy(t: String) -> void:
	if t == "":
		_status.text = "Todavía no hay resultados para copiar."
		return
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		DisplayServer.clipboard_set(t)
		_status.text = "Copiado al portapapeles (%d caracteres)." % t.length()
	else:
		_status.text = "Este equipo no tiene portapapeles."

## Una línea por corrida: lo que se pega en el chat para comparar.
func summary_text() -> String:
	var lines := ["BENCHMARK %s · %s · %s" % [cfg.get("version_benchmark", "1.0"), OS.get_model_name(), RenderingServer.get_video_adapter_name()]]
	for r in _last:
		var c: Dictionary = r.get("cuadro_ms", {})
		var gpu: Dictionary = r.get("gpu_ms", {})
		lines.append("%s r%d · %s · FPS %s · p50 %s · p95 %s · p99 %s · máx %s ms · dibujos %s · GPU %s · mem %s MiB" % [r.get("escenario", "?"), int(r.get("repeticion", 0)), r.get("estado", "?"),
			c.get("fps_medio", "—"), c.get("p50", "—"), c.get("p95", "—"), c.get("p99", "—"), c.get("max", "—"), r.get("escena", {}).get("dibujos", "—") if r.get("escena") is Dictionary else "—",
			("%s ms" % gpu.get("media", "?")) if gpu.get("disponible", false) else "no disponible", r.get("memoria_mib", {}).get("estatica_final", r.get("memoria_mib", {}).get("estatica", "—"))])
	return "\n".join(lines)

func _back() -> void:
	if running:
		return
	get_tree().change_scene_to_file(MENU_SCENE)

# ------------------------------------------------------------------------------------------------ selección y ejecución

func _jobs() -> Array:
	var sel := str(_opt_scen.get_item_metadata(_opt_scen.selected))
	var out := []
	for s in BenchScenarios.scenarios(cfg):
		if sel == "*" and str(s.id) == "S10":
			continue
		if sel != "*" and str(s.id) != sel:
			continue
		var reps := int(BenchScenarios.value(cfg, s, "repeticiones", 3))
		var r := _opt_rep.selected
		for k in range(1, reps + 1):
			if r == 0 or r == k:
				out.append({"scen": s, "rep": k})
	return out

func _on_start() -> void:
	if running:
		return
	live_overlay = _chk_live.button_pressed
	uncapped_all = _chk_unc.button_pressed
	var jobs := _jobs()
	if jobs.is_empty():
		_status.text = "No hay nada que ejecutar con esa selección."
		return
	await run_jobs(jobs)

## Ejecuta una lista de {scen, rep}. Devuelve las rutas de los JSON.
func run_jobs(jobs: Array) -> Array:
	running = true
	cancel_requested = false
	results.clear()
	_last.clear()
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	if _panel:
		_panel.visible = false
		_overlay.visible = live_overlay
		_cancel_float.visible = true
	var total_s := 0.0
	for j in jobs:
		total_s += float(BenchScenarios.value(cfg, j.scen, "calentamiento_s", 10.0)) + float(BenchScenarios.value(cfg, j.scen, "medicion_s", 60.0)) + 3.0
	var done_s := 0.0
	var i := 0
	for j in jobs:
		i += 1
		var span := float(BenchScenarios.value(cfg, j.scen, "calentamiento_s", 10.0)) + float(BenchScenarios.value(cfg, j.scen, "medicion_s", 60.0)) + 3.0
		_job_text = "[%d/%d] %s · repetición %d" % [i, jobs.size(), j.scen.id, j.rep]
		var res: Dictionary = await run_one(j.scen, int(j.rep), func(k: float): _job_progress = (done_s + k * span) / maxf(total_s, 1.0))
		_last.append(res)
		done_s += span
		if cancel_requested or str(res.get("estado", "")) == "cancelado":
			break
	_write_session(jobs)
	running = false
	if _panel:
		_panel.visible = true
		_overlay.visible = false
		_cancel_float.visible = false
		_status.text = "Terminado: %d archivo(s) en %s\n%s\nSi no podés copiar los archivos con ADB, tocá «Copiar resumen» o «Copiar último JSON»." % [results.size(), ProjectSettings.globalize_path(OUT_DIR), "\n".join(results.map(func(p): return str(p).get_file()))]
		_bar.value = 1.0
	finished.emit(results)
	return results

func _write_session(jobs: Array) -> void:
	var f := FileAccess.open(OUT_DIR + "sesion_%s.json" % _stamp(), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"version_benchmark": cfg.get("version_benchmark", "1.0"), "fecha": Time.get_datetime_string_from_system(), "archivos": results, "pedidos": jobs.size()}, "  "))

static func _stamp() -> String:
	return Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")

# ------------------------------------------------------------------------------------------------ estado que se toca y se restaura

func _save_state() -> void:
	_saved = {"camera_distance": Settings.camera_distance, "bullet_time": Settings.bullet_time, "max_fps": Engine.max_fps,
		"time_scale": Engine.time_scale, "paused": get_tree().paused if is_inside_tree() else false}

## Vuelve todo a como estaba (también cuando se cancela o falla). No guarda configuración en disco.
func _restore_state() -> void:
	if _saved.is_empty():
		return
	Settings.camera_distance = _saved.camera_distance
	Settings.bullet_time = _saved.bullet_time
	Engine.max_fps = _saved.max_fps
	Engine.time_scale = _saved.time_scale
	if is_inside_tree():
		get_tree().paused = _saved.paused
	BenchMetrics.ai_on = false
	_saved = {}

func _free_world() -> void:
	if _world and is_instance_valid(_world):
		_world.queue_free()
	_world = null

# ------------------------------------------------------------------------------------------------ una corrida

func run_one(scen: Dictionary, rep: int, progress: Callable = Callable()) -> Dictionary:
	_save_state()
	var warm := float(BenchScenarios.value(cfg, scen, "calentamiento_s", 10.0))
	var meas := float(BenchScenarios.value(cfg, scen, "medicion_s", 60.0))
	var sin_tope := bool(scen.get("sin_tope_fps", false)) or uncapped_all
	var result := {"estado": "error", "error": ""}
	var mem0 := BenchMetrics._mib(OS.get_static_memory_usage())
	var anat_cache_warm: bool = not AnatomyBody._cpu.is_empty()
	Settings.bullet_time = 0                       # sin cámara lenta durante el benchmark (restaurado al terminar)
	Engine.time_scale = 1.0
	get_tree().paused = false
	_world = Node3D.new()
	_world.name = "MundoBenchmark"
	add_child(_world)
	var setup: Dictionary = await BenchScenarios.setup(_world, scen, cfg, _world)
	if not bool(setup.ok):
		result = {"estado": "error", "error": str(setup.error)}
		var rr := _finish_result(scen, rep, null, setup, result, warm, meas, sin_tope, mem0, anat_cache_warm)
		_free_world()
		_restore_state()
		return rr
	var g: Game = setup.game
	if sin_tope:
		Engine.max_fps = 0
	var kind := str(scen.get("tipo", ""))
	var metrics := BenchMetrics.new()
	metrics.spike_ms = float(cfg.get("tiron_ms", 50.0))
	metrics.spike_hard_ms = float(cfg.get("tiron_grave_ms", 100.0))
	metrics.window_s = float(cfg.get("ventana_s", 5.0))
	metrics.max_spikes = int(cfg.get("max_picos_guardados", 200))
	metrics.mem_initial = {"estatica": mem0}
	metrics.context_fn = func() -> String:
		return "piso %d · %d proyectiles disparados · %d dibujos" % [g.tower.floor_at(g.player.global_position.y + 0.5), g.ballistics.stats.fired,
			int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))]
	_metrics = metrics
	var extra := {}
	if kind == "anatomia":
		var ta := Time.get_ticks_usec()
		extra = await _run_anatomy(g, progress)
		extra["duracion_s"] = snappedf((Time.get_ticks_usec() - ta) / 1000000.0, 0.01)
		metrics = null                       # el analizador mide por su cuenta: no hay métricas por cuadro de esta corrida
	else:
		# calentamiento (sin medir) y medición, con el reloj del sistema
		var t0 := Time.get_ticks_usec()
		while not cancel_requested:
			await get_tree().process_frame
			var el := (Time.get_ticks_usec() - t0) / 1000000.0
			_update_live(el, warm, meas, true)
			if progress.is_valid():
				progress.call(minf(el / (warm + meas), 1.0))
			if el >= warm:
				break
		if not cancel_requested:
			metrics.start(get_viewport(), _world)
			var m0 := Time.get_ticks_usec()
			while not cancel_requested:
				await get_tree().process_frame
				metrics.sample()
				var em := (Time.get_ticks_usec() - m0) / 1000000.0
				_update_live(warm + em, warm, meas, false)
				if progress.is_valid():
					progress.call(minf((warm + em) / (warm + meas), 1.0))
				if em >= meas:
					break
			metrics.finish()
	extra["acciones_driver"] = setup.driver.acciones if setup.driver else 0
	result = {"estado": "cancelado" if cancel_requested else "completo", "error": ""}
	var out := _finish_result(scen, rep, metrics, setup, result, warm, meas, sin_tope, mem0, anat_cache_warm, extra)
	_free_world()
	await get_tree().process_frame
	await get_tree().process_frame
	_restore_state()
	_metrics = null
	return out

func _run_anatomy(g: Game, progress: Callable) -> Dictionary:
	var ap := AnatomyPerf.new()
	ap.host = g
	_world.add_child(ap)
	ap.progress.connect(func(t: String, k: float):
		_job_text = "S7 · %s" % t
		if progress.is_valid():
			progress.call(k))
	ap.run()
	var rep: String = await ap.finished
	var extra := {"anatomia": {"resultados": ap.results, "calentamiento": ap.warmup, "ablacion": ap.ablation, "nota": "datos del analizador existente (AnatomyPerf), sin modificarlo; ver docs/RENDIMIENTO.md"}, "informe_texto_archivo": "user://informe_anatomia.txt"}
	ap.queue_free()
	return extra

# ------------------------------------------------------------------------------------------------ resultado

func _finish_result(scen: Dictionary, rep: int, metrics: BenchMetrics, setup: Dictionary, result: Dictionary, warm: float, meas: float, sin_tope: bool,
		mem0: float, anat_warm: bool, extra := {}) -> Dictionary:
	var out := {}
	out["version_benchmark"] = cfg.get("version_benchmark", "1.0")
	var meta := _meta()
	out["version_juego"] = meta.version_juego
	out["commit"] = meta.commit
	out["fecha"] = Time.get_datetime_string_from_system()
	out["dispositivo"] = _device()
	out["configuracion"] = _config(scen, sin_tope, anat_warm, setup.get("game", null))
	out["escenario"] = str(scen.get("id", ""))
	out["nombre"] = str(scen.get("nombre", ""))
	out["tipo"] = str(scen.get("tipo", ""))
	out["mapa"] = str(scen.get("mapa", ""))
	out["repeticion"] = rep
	out["semilla"] = int(cfg.get("semilla", 12345))
	out["calentamiento_s"] = warm
	out["estado"] = result.get("estado", "error")
	if str(result.get("error", "")) != "":
		out["error"] = result.error
	if metrics != null:
		out["duracion_s"] = snappedf(metrics.elapsed, 0.01)
		out.merge(metrics.summary())
	else:
		out["duracion_s"] = 0.0
		var nd := {"disponible": false, "fuente": "benchmark", "motivo": "esta corrida no mide por cuadro (anatomía: ver «anatomia»; o falló antes de medir)"}
		out["cuadro_ms"] = nd
		out["cpu_ms"] = nd
		out["gpu_ms"] = nd
		out["escena"] = nd
		out["picos"] = []
		out["termico"] = BenchMetrics.read_thermal()
		out["memoria_mib"] = BenchMetrics.memory_now()
	out["notas"] = setup.get("notas", [])
	out["no_disponible"] = setup.get("no_disponible", [])
	out.merge(extra, true)
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var path := OUT_DIR + "%s_%s_r%d.json" % [_stamp(), scen.get("id", "X"), rep]
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(out, "  "))
		results.append(path)
		out["archivo"] = path
	else:
		out["archivo"] = ""
		out["error_guardado"] = "no se pudo escribir %s (error %d)" % [path, FileAccess.get_open_error()]
	return out

func _meta() -> Dictionary:
	var m := {"version_juego": "%s (apk %d)" % [str(ProjectSettings.get_setting("application/config/version", "?")), int((JSON.parse_string(FileAccess.get_file_as_string("res://boot/local_version.json")) as Dictionary).get("apk", 0)) if FileAccess.file_exists("res://boot/local_version.json") else 0], "commit": "desconocido"}
	if OS.get_environment("BENCH_COMMIT") != "":
		m["commit"] = OS.get_environment("BENCH_COMMIT")
	if OS.get_environment("BENCH_VERSION") != "":
		m["version_juego"] = OS.get_environment("BENCH_VERSION")
	if FileAccess.file_exists("user://bench_meta.json"):
		var d = JSON.parse_string(FileAccess.get_file_as_string("user://bench_meta.json"))
		if d is Dictionary:
			m.merge(d, true)
	if m.commit == "desconocido" and not OS.has_feature("android"):
		var o := []
		if OS.execute("git", ["rev-parse", "--short", "HEAD"], o) == 0 and not o.is_empty():
			m["commit"] = str(o[0]).strip_edges()
	return m

func _device() -> Dictionary:
	var vp := get_viewport()
	var win := DisplayServer.window_get_size()
	var scale := vp.scaling_3d_scale
	return {
		"modelo": OS.get_model_name(), "gpu": RenderingServer.get_video_adapter_name(), "so": OS.get_name(),
		"android": OS.has_feature("android"), "godot": Engine.get_version_info().string,
		"pantalla": [DisplayServer.screen_get_size().x, DisplayServer.screen_get_size().y], "ventana": [win.x, win.y],
		"render3d": [int(round(win.x * scale)), int(round(win.y * scale))], "escala_3d": snappedf(scale, 0.001),
		"nucleos": OS.get_processor_count(), "renderizador": str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "?")),
	}

func _config(scen: Dictionary, sin_tope: bool, anat_warm: bool, game: Game = null) -> Dictionary:
	var weapon := ""
	if game != null and is_instance_valid(game) and game.player != null and game.player.weapon() != null:
		weapon = game.player.weapon().id
	return {
		"calidad": Settings.quality_preset, "xray": Settings.xray, "xray_forma": Settings.xray_shape, "fps_objetivo_juego": Settings.fps_target,
		"tope_fps_usado": 0 if sin_tope else Settings.fps_target, "camara_m": float(scen.get("camara", 9.0)), "render_scale": Settings.render_scale,
		"vsync": DisplayServer.window_get_vsync_mode(), "cache_anatomia_precalentada": anat_warm,
		"modo_partida": "rapida", "bullet_time": 0, "nota": "Settings.bullet_time = 0 y camara_m se aplican sólo durante la prueba y se restauran",
		"arma_jugador": weapon,
	}

# ------------------------------------------------------------------------------------------------ métricas en vivo

func _update_live(t_s: float, warm: float, meas: float, warming: bool) -> void:
	if headless_mode or _overlay == null:
		return
	_live_t += get_process_delta_time()
	if _live_t < 0.5:
		return
	_live_t = 0.0
	_bar.value = _job_progress
	if not live_overlay:
		_overlay.text = "%s · %s %d s" % [_job_text, "calentando" if warming else "midiendo", int(t_s)]
		return
	var fr := ""
	if _metrics and not _metrics.frame_ms.is_empty() and not warming:
		var n := mini(_metrics.frame_ms.size(), 120)
		var last := _metrics.frame_ms.slice(_metrics.frame_ms.size() - n)
		var st := BenchMetrics.frame_stats(last)
		fr = " · p95 %.1f ms · p99 %.1f ms" % [st.p95, st.p99]
	_overlay.text = "%s · %s %d/%d s\n%d FPS%s · %d dibujos · %d MiB" % [_job_text, "CALENTANDO" if warming else "MIDIENDO", int(t_s), int(warm + meas), Engine.get_frames_per_second(), fr,
		int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)), int(OS.get_static_memory_usage() / 1048576)]

# ------------------------------------------------------------------------------------------------ disponibilidad

func _on_check() -> void:
	if running:
		return
	_status.text = "Comprobando mediciones (60 cuadros)…"
	var m := BenchMetrics.new()
	m.start(get_viewport(), self)
	for i in 60:
		await get_tree().process_frame
		m.sample()
	m.finish()
	var g := m.gpu_block()
	var c := m.rcpu_block()
	var th := BenchMetrics.read_thermal()
	var lines := []
	lines.append("TIEMPO DE GPU (viewport_get_measured_render_time_gpu): %s" % ("DISPONIBLE (%.2f ms medio; comprobación en el menú, la definitiva es la del escenario)" % g.media if g.disponible else "NO DISPONIBLE · " + str(g.motivo)))
	lines.append("TIEMPO DE RENDER CPU (…_cpu): %s" % ("DISPONIBLE (%.2f ms)" % c.media if c.disponible else "NO DISPONIBLE · " + str(c.motivo)))
	lines.append("MEMORIA DE GODOT (estática, texturas, búferes, video): disponible")
	lines.append("PSS real del proceso: sólo desde afuera con ADB (tools/bench/adb_monitor.sh)")
	for k in ["temperatura_c", "frecuencia_cpu_khz", "frecuencia_gpu_khz"]:
		lines.append("%s (lectura en la app): %s" % [k, "DISPONIBLE" if th[k].disponible else "NO DISPONIBLE · " + str(th[k].get("motivo", ""))])
	lines.append("Dispositivo: %s · %s · render 3D %s" % [OS.get_model_name(), RenderingServer.get_video_adapter_name(), str(_device().render3d)])
	_avail.text = "\n".join(lines)
	_status.text = "Comprobación terminada."
