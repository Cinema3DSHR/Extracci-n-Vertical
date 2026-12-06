class_name BenchMetrics
extends RefCounted
## Recolector de métricas del benchmark (docs/BENCHMARK.md). Sólo MIDE: no cambia nada del juego.
##  * Tiempo de cuadro REAL (diferencia entre dos cuadros consecutivos, en microsegundos del reloj del sistema): de ahí salen
##    los percentiles. No se usa el contador instantáneo de FPS.
##  * CPU / físicas / render: `Performance` y `RenderingServer` (los mismos valores que muestra el motor).
##  * GPU: `viewport_get_measured_render_time_gpu`. Depende del driver: si no devuelve valores válidos se informa
##    «disponible: false» y NUNCA se sustituye por una estimación de CPU.
##  * IA: BotBrain suma su tiempo en `ai_add()` sólo mientras `ai_on` es true (el benchmark lo enciende y lo apaga).
##  * Temperatura y frecuencias: lectura de mejor esfuerzo de /sys (en Android puede estar bloqueada); si no se puede, se
##    registra la ausencia. La verdad externa sale de tools/bench/adb_monitor.sh.

# ------------------------------------------------------------------------------------------------ IA (BotBrain)

static var ai_on := false              ## true sólo durante el benchmark: BotBrain mide su `_physics_process`
static var ai_us := 0
static var ai_calls := 0
static var ai_max_us := 0

static func ai_add(us: int) -> void:
	ai_us += us
	ai_calls += 1
	if us > ai_max_us:
		ai_max_us = us

static func ai_reset() -> void:
	ai_us = 0
	ai_calls = 0
	ai_max_us = 0

# ------------------------------------------------------------------------------------------------ estado

var spike_ms := 50.0
var spike_hard_ms := 100.0
var window_s := 5.0
var max_spikes := 200
var viewport: Viewport
var world_root: Node                   ## raíz del mundo medido (para contar nodos y procesos)
var context_fn: Callable               ## () -> String: contexto de un tirón (piso, proyectiles…)

var frame_ms := PackedFloat32Array()
var proc_ms := PackedFloat32Array()
var phys_ms := PackedFloat32Array()
var rcpu_ms := PackedFloat32Array()
var rgpu_ms := PackedFloat32Array()
var ai_ms := PackedFloat32Array()
var draws := PackedFloat32Array()
var prims := PackedFloat32Array()
var objs := PackedFloat32Array()
var phys_objs := PackedFloat32Array()
var phys_pairs := PackedFloat32Array()
var phys_islands := PackedFloat32Array()
var mem_static := PackedFloat32Array()       ## MiB, una muestra por ventana

var spikes: Array = []
var windows: Array = []
var census_start := {}
var census_end := {}
var mem_initial := {}
var elapsed := 0.0

var _last_us := 0
var _t0_us := 0
var _win_start_idx := 0
var _win_t := 0.0
var _ai_prev_us := 0
var _gpu_valid := 0
var _rcpu_valid := 0
var _started := false

func start(vp: Viewport, root: Node) -> void:
	viewport = vp
	world_root = root
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	ai_reset()
	ai_on = true
	_ai_prev_us = 0
	_last_us = 0
	_t0_us = Time.get_ticks_usec()
	_started = true
	census_start = census()

func stop() -> void:
	ai_on = false
	if viewport:
		RenderingServer.viewport_set_measure_render_time(viewport.get_viewport_rid(), false)
	_started = false

## Se llama una vez por cuadro (al principio de `_process` del runner).
func sample() -> void:
	if not _started:
		return
	var now := Time.get_ticks_usec()
	if _last_us == 0:
		_last_us = now
		return
	var dt := (now - _last_us) / 1000.0
	_last_us = now
	elapsed = (now - _t0_us) / 1000000.0
	frame_ms.append(dt)
	proc_ms.append(float(Performance.get_monitor(Performance.TIME_PROCESS)) * 1000.0)
	phys_ms.append(float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0)
	var rid := viewport.get_viewport_rid()
	var rc := RenderingServer.viewport_get_measured_render_time_cpu(rid)
	var rg := RenderingServer.viewport_get_measured_render_time_gpu(rid)
	rcpu_ms.append(rc)
	rgpu_ms.append(rg)
	if rc > 0.0:
		_rcpu_valid += 1
	if rg > 0.0:
		_gpu_valid += 1
	ai_ms.append(float(ai_us - _ai_prev_us) / 1000.0)
	_ai_prev_us = ai_us
	draws.append(float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)))
	prims.append(float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)))
	objs.append(float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)))
	phys_objs.append(float(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)))
	phys_pairs.append(float(Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS)))
	phys_islands.append(float(Performance.get_monitor(Performance.PHYSICS_3D_ISLAND_COUNT)))
	if dt > spike_ms and spikes.size() < max_spikes:
		spikes.append({"t_s": snappedf(elapsed, 0.01), "ms": snappedf(dt, 0.1), "contexto": context_fn.call() if context_fn.is_valid() else ""})
	_win_t += dt / 1000.0
	if _win_t >= window_s:
		windows.append(_close_window())
		_win_t = 0.0

func finish() -> void:
	if _win_t > 0.5 and frame_ms.size() > _win_start_idx:
		windows.append(_close_window())
	census_end = census()
	stop()

# ------------------------------------------------------------------------------------------------ estadística

static func percentile(sorted_vals: PackedFloat32Array, p: float) -> float:
	if sorted_vals.is_empty():
		return 0.0
	var idx := clampi(int(ceil(p * sorted_vals.size())) - 1, 0, sorted_vals.size() - 1)
	return sorted_vals[idx]

static func _sorted(a: PackedFloat32Array) -> PackedFloat32Array:
	var b := a.duplicate()
	b.sort()
	return b

static func mean(a: PackedFloat32Array) -> float:
	if a.is_empty():
		return 0.0
	var s := 0.0
	for v in a:
		s += v
	return s / a.size()

static func maxv(a: PackedFloat32Array) -> float:
	var m := 0.0
	for v in a:
		m = maxf(m, v)
	return m

static func _r(v: float, step := 0.01) -> float:
	return snappedf(v, step) if is_finite(v) else 0.0

## Estadística de tiempos de cuadro: percentiles sobre los tiempos reales. 1 % low = FPS del promedio del 1 % de cuadros más lentos.
static func frame_stats(fr: PackedFloat32Array) -> Dictionary:
	if fr.is_empty():
		return {}
	var s := _sorted(fr)
	var total_ms := 0.0
	for v in fr:
		total_ms += v
	var worst_n := maxi(1, int(ceil(fr.size() * 0.01)))
	var worst := 0.0
	for i in worst_n:
		worst += s[s.size() - 1 - i]
	worst /= worst_n
	var mx := s[s.size() - 1]
	return {
		"cuadros": fr.size(),
		"p50": _r(percentile(s, 0.50)), "p95": _r(percentile(s, 0.95)), "p99": _r(percentile(s, 0.99)), "max": _r(mx),
		"fps_medio": _r(1000.0 * fr.size() / maxf(total_ms, 0.001)),
		"fps_min": _r(1000.0 / maxf(mx, 0.001)),
		"fps_1pct_low": _r(1000.0 / maxf(worst, 0.001)),
	}

func _close_window() -> Dictionary:
	var fr := frame_ms.slice(_win_start_idx)
	var st := frame_stats(fr)
	var th := read_thermal()
	var mem := _mib(OS.get_static_memory_usage())
	mem_static.append(mem)
	var w := {
		"t_s": _r(elapsed), "fps_medio": st.get("fps_medio", 0.0), "p95": st.get("p95", 0.0), "p99": st.get("p99", 0.0), "max": st.get("max", 0.0),
		"tirones_50ms": _count_over(fr, spike_ms),
		"memoria_estatica_mib": mem,
		"buferes_mib": _mib(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED)),
		"dibujos": _r(mean(draws.slice(_win_start_idx)), 1.0), "primitivas": _r(mean(prims.slice(_win_start_idx)), 1.0),
		"termico": th,
	}
	_win_start_idx = frame_ms.size()
	return w

static func _mib(bytes) -> float:
	return snappedf(float(bytes) / 1048576.0, 0.1)

static func _count_over(a: PackedFloat32Array, limit: float) -> int:
	var n := 0
	for v in a:
		if v > limit:
			n += 1
	return n

# ------------------------------------------------------------------------------------------------ censo de la escena

## Cuenta lo que hay en el mundo medido. Recorre el árbol: se hace sólo al principio, al final y en cada ventana de 5 s
## sólo en lo barato; el recorrido completo no se ejecuta por cuadro.
func census() -> Dictionary:
	var out := {"nodos_total": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), "nodos_mundo": 0, "procesos_activos": 0,
		"personajes": 0, "enemigos_activos": 0, "enemigos_dormidos": 0, "animaciones_activas": 0}
	if world_root == null or not is_instance_valid(world_root):
		return out
	var stack: Array = [world_root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		out.nodos_mundo += 1
		if n.can_process() and (n.is_processing() or n.is_physics_processing()):
			out.procesos_activos += 1
		if n is Actor:
			out.personajes += 1
			var a := n as Actor
			if a.can_process():
				if not a.is_player:
					out.enemigos_activos += 1
				if a.ap != null and a.ap.is_playing():
					out.animaciones_activas += 1
			elif not a.is_player:
				out.enemigos_dormidos += 1
	return out

# ------------------------------------------------------------------------------------------------ temperatura y frecuencias

## Lectura de mejor esfuerzo. Cada familia dice si está disponible; si no, por qué. En Android muchas rutas están bloqueadas
## para las aplicaciones: la fuente de verdad es tools/bench/adb_monitor.sh (se corre desde la computadora).
static func read_thermal() -> Dictionary:
	var temps := {}
	var errs := []
	var bat := _read_num("/sys/class/power_supply/battery/temp")
	if bat.ok:
		temps["bateria"] = snappedf(float(bat.v) / 10.0, 0.1)
	else:
		errs.append("bateria: " + str(bat.err))
	for i in 40:
		var base := "/sys/class/thermal/thermal_zone%d/" % i
		if not FileAccess.file_exists(base + "temp"):
			continue
		var r := _read_num(base + "temp")
		if r.ok:
			var ty := _read_str(base + "type")
			var v := float(r.v)
			temps["%s#%d" % [ty if ty != "" else "zona", i]] = snappedf(v / 1000.0 if absf(v) > 1000.0 else v, 0.1)
	var cpu := {}
	for i in 16:
		var p := "/sys/devices/system/cpu/cpu%d/cpufreq/scaling_cur_freq" % i
		if not FileAccess.file_exists(p):
			continue
		var r := _read_num(p)
		if r.ok:
			cpu["cpu%d" % i] = int(r.v)
	var gpu := {}
	var dev := DirAccess.open("/sys/class/devfreq")
	if dev:
		for d in dev.get_directories():
			if "mali" in d.to_lower() or "gpu" in d.to_lower():
				var r := _read_num("/sys/class/devfreq/%s/cur_freq" % d)
				if r.ok:
					gpu[d] = int(float(r.v) / 1000.0)           # Hz → kHz
	var out := {}
	out["temperatura_c"] = {"disponible": true, "fuente": "/sys (mejor esfuerzo)", "valores": temps} if not temps.is_empty() else \
		{"disponible": false, "fuente": "/sys/class/power_supply/battery/temp y /sys/class/thermal", "motivo": "sin acceso o inexistente (%s)" % ", ".join(errs)}
	out["frecuencia_cpu_khz"] = {"disponible": true, "fuente": "/sys/devices/system/cpu/cpu*/cpufreq/scaling_cur_freq", "valores": cpu} if not cpu.is_empty() else \
		{"disponible": false, "fuente": "/sys/devices/system/cpu/cpu*/cpufreq/scaling_cur_freq", "motivo": "sin acceso o inexistente"}
	out["frecuencia_gpu_khz"] = {"disponible": true, "fuente": "/sys/class/devfreq/*/cur_freq", "valores": gpu} if not gpu.is_empty() else \
		{"disponible": false, "fuente": "/sys/class/devfreq/*/cur_freq", "motivo": "sin acceso o inexistente"}
	return out

static func _read_str(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	return f.get_line().strip_edges()

static func _read_num(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"ok": false, "err": "no se pudo abrir (error %d)" % FileAccess.get_open_error()}
	var s := f.get_line().strip_edges()
	if s == "" or not (s.is_valid_float() or s.is_valid_int()):
		return {"ok": false, "err": "contenido no numérico"}
	return {"ok": true, "v": float(s)}

# ------------------------------------------------------------------------------------------------ resultado

func gpu_block() -> Dictionary:
	var n := maxi(frame_ms.size(), 1)
	if _gpu_valid * 2 < n:
		return {"disponible": false, "fuente": "viewport_get_measured_render_time_gpu", "motivo": "Driver no proporciona medición válida (%d de %d cuadros con valor > 0)" % [_gpu_valid, frame_ms.size()]}
	var s := _sorted(rgpu_ms)
	return {"disponible": true, "fuente": "viewport_get_measured_render_time_gpu", "media": _r(mean(rgpu_ms)), "p95": _r(percentile(s, 0.95)), "max": _r(maxv(rgpu_ms)),
		"cuadros_validos": _gpu_valid}

func rcpu_block() -> Dictionary:
	var n := maxi(frame_ms.size(), 1)
	if _rcpu_valid * 2 < n:
		return {"disponible": false, "fuente": "viewport_get_measured_render_time_cpu", "motivo": "Driver/motor no proporciona medición válida (%d de %d cuadros con valor > 0)" % [_rcpu_valid, frame_ms.size()]}
	var s := _sorted(rcpu_ms)
	return {"disponible": true, "fuente": "viewport_get_measured_render_time_cpu", "media": _r(mean(rcpu_ms)), "p95": _r(percentile(s, 0.95)), "max": _r(maxv(rcpu_ms))}

static func _series(a: PackedFloat32Array) -> Dictionary:
	if a.is_empty():
		return {"disponible": false}
	var s := _sorted(a)
	return {"disponible": true, "media": _r(mean(a)), "p95": _r(percentile(s, 0.95)), "max": _r(maxv(a))}

## Memoria que reporta Godot ahora mismo (MiB). PSS real: sólo con ADB (tools/bench/adb_monitor.sh).
static func memory_now() -> Dictionary:
	return {
		"estatica": _mib(OS.get_static_memory_usage()), "estatica_godot_monitor": _mib(Performance.get_monitor(Performance.MEMORY_STATIC)),
		"estatica_max_godot": _mib(Performance.get_monitor(Performance.MEMORY_STATIC_MAX)), "textura": _mib(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)),
		"buferes": _mib(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED)), "video_godot": _mib(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)),
		"pss": {"disponible": false, "fuente": "adb dumpsys meminfo com.webmaletin.extraccionvertical", "motivo": "sólo se obtiene desde afuera (tools/bench/adb_monitor.sh)"},
	}

func summary() -> Dictionary:
	var st := frame_stats(frame_ms)
	var mem := {
		"estatica": _mib(OS.get_static_memory_usage()),
		"estatica_godot_monitor": _mib(Performance.get_monitor(Performance.MEMORY_STATIC)),
		"estatica_max_godot": _mib(Performance.get_monitor(Performance.MEMORY_STATIC_MAX)),
		"textura": _mib(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)),
		"buferes": _mib(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED)),
		"video_godot": _mib(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)),
		"estatica_inicial": mem_initial.get("estatica", {"disponible": false}),
		"estatica_durante_media": _r(mean(mem_static), 0.1) if not mem_static.is_empty() else {"disponible": false},
		"estatica_max": _r(maxv(mem_static), 0.1) if not mem_static.is_empty() else {"disponible": false},
		"estatica_final": _mib(OS.get_static_memory_usage()),
		"pss": {"disponible": false, "fuente": "adb dumpsys meminfo com.webmaletin.extraccionvertical", "motivo": "sólo se obtiene desde afuera (tools/bench/adb_monitor.sh)"},
		"sistema_nota": "OS.get_memory_info() es memoria del SISTEMA, no del proceso; se guarda aparte en «sistema»",
	}
	var ai_total_ms := float(ai_us) / 1000.0
	var rc := rcpu_block()
	var cpu_detail := {
		"proceso": _series(proc_ms), "fisica": _series(phys_ms), "render_cpu": rc,
		"ia": {"disponible": true, "fuente": "BenchMetrics.ai_add() en BotBrain._physics_process", "por_cuadro": _series(ai_ms), "total_ms": _r(ai_total_ms),
			"llamadas": ai_calls, "max_llamada_ms": _r(float(ai_max_us) / 1000.0)} if ai_calls > 0 else
			{"disponible": false, "fuente": "BotBrain._physics_process", "motivo": "ningún bot activo durante la medición"},
	}
	var cpu := {
		"proceso": _r(mean(proc_ms)), "fisica": _r(mean(phys_ms)),
		"ia": _r(mean(ai_ms)) if ai_calls > 0 else {"disponible": false, "fuente": "BotBrain._physics_process", "motivo": "ningún bot activo durante la medición"},
		"render_cpu": _r(mean(rcpu_ms)) if rc.get("disponible", false) else rc,
		"unidad": "ms promedio por cuadro", "detalle": cpu_detail,
	}
	var physics := {"objetos_activos": _series(phys_objs), "pares_colision": _series(phys_pairs), "islas": _series(phys_islands)}
	var scene := {
		"dibujos": _r(mean(draws), 1.0), "primitivas": _r(mean(prims), 1.0), "objetos": _r(mean(objs), 1.0),
		"nodos": int(census_end.get("nodos_total", 0)), "animaciones_activas": int(census_end.get("animaciones_activas", 0)),
		"enemigos_activos": int(census_end.get("enemigos_activos", 0)), "personajes": int(census_end.get("personajes", 0)),
		"procesos_activos": int(census_end.get("procesos_activos", 0)),
		"unidad": "promedio por cuadro (dibujos, primitivas, objetos) y conteo al final (el resto)",
	}
	var scene_detail := {"dibujos": _series(draws), "primitivas": _series(prims), "objetos": _series(objs), "censo_inicio": census_start, "censo_fin": census_end}
	return {
		"cuadro_ms": st, "cpu_ms": cpu, "gpu_ms": gpu_block(), "memoria_mib": mem, "escena": scene, "escena_detalle": scene_detail, "fisica": physics,
		"tirones": {"mayores_50ms": _count_over(frame_ms, spike_ms), "mayores_100ms": _count_over(frame_ms, spike_hard_ms),
			"por_ventana": windows.map(func(w): return {"t_s": w.t_s, "tirones_50ms": w.tirones_50ms})},
		"picos": spikes, "ventanas": windows,
		"termico": read_thermal(),
		"sistema": OS.get_memory_info(),
	}
