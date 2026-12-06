class_name BenchmarkSmoke
extends RefCounted
## PRUEBA DE HUMO del benchmark (estructural). Verifica que el sistema arranca, recolecta, termina, escribe un JSON válido con todas las
## claves obligatorias, marca como no disponible lo que no se pudo medir, devuelve el estado que tocó y que compare.py lee los archivos.
## NO valida rendimiento: en la computadora (sin pantalla, render ficticio) los FPS y el tiempo de GPU no significan nada; eso se
## valida en el teléfono (docs/BENCHMARK.md). Se corre dentro de tools/run_tests.sh.

const REQUIRED := ["version_benchmark", "version_juego", "commit", "fecha", "dispositivo", "configuracion", "escenario", "repeticion", "semilla", "duracion_s",
	"cuadro_ms", "cpu_ms", "gpu_ms", "memoria_mib", "escena", "picos", "termico", "estado", "notas", "no_disponible"]
const FRAME_KEYS := ["p50", "p95", "p99", "max", "fps_medio", "fps_min", "fps_1pct_low"]
const MEM_KEYS := ["estatica", "textura", "buferes", "video_godot", "pss"]
const SCENE_KEYS := ["dibujos", "primitivas", "objetos", "nodos", "animaciones_activas", "enemigos_activos"]

static func run(host: Node) -> String:
	# 1. estadística: percentiles sobre tiempos conocidos
	var a := PackedFloat32Array()
	for i in 100:
		a.append(float(i + 1))
	var st := BenchMetrics.frame_stats(a)
	if absf(float(st.p50) - 50.0) > 0.01 or absf(float(st.p95) - 95.0) > 0.01 or absf(float(st.p99) - 99.0) > 0.01 or absf(float(st.max) - 100.0) > 0.01:
		return "percentiles mal calculados: %s" % str(st)
	if absf(float(st.fps_min) - 10.0) > 0.01:
		return "fps_min mal calculado: %s" % str(st)
	# 2. corrida real corta (estado del juego antes y después)
	var cam0 := Settings.camera_distance
	var fps0 := Engine.max_fps
	var bt0 := Settings.bullet_time
	var runner := BenchmarkRunner.new()
	runner.headless_mode = true
	host.add_child(runner)
	runner.cfg["calentamiento_s"] = 0.4
	runner.cfg["medicion_s"] = 1.6
	runner.cfg["ventana_s"] = 0.8
	var files: Array = []
	for sid in ["S1", "S5", "S6"]:
		var scen := BenchScenarios.find(runner.cfg, sid)
		if scen.is_empty():
			runner.queue_free()
			return "no existe el escenario %s en data/benchmark.json" % sid
		var res: Dictionary = await runner.run_one(scen, 1)
		if str(res.get("estado", "")) != "completo":
			runner.queue_free()
			return "%s no terminó: estado %s %s" % [sid, res.get("estado", "?"), res.get("error", "")]
		files.append(str(res.get("archivo", "")))
	runner.queue_free()
	await host.get_tree().process_frame
	if Settings.camera_distance != cam0 or Engine.max_fps != fps0 or Settings.bullet_time != bt0 or BenchMetrics.ai_on:
		return "el benchmark no restauró el estado (cámara %s→%s, fps %s→%s, bullet_time %s→%s, ia_on %s)" % [cam0, Settings.camera_distance, fps0, Engine.max_fps, bt0, Settings.bullet_time, BenchMetrics.ai_on]
	# 3. JSON válido y completo
	for p in files:
		if p == "" or not FileAccess.file_exists(p):
			return "no se escribió el JSON %s" % p
		var d = JSON.parse_string(FileAccess.get_file_as_string(p))
		if not (d is Dictionary):
			return "JSON inválido: %s" % p
		for k in REQUIRED:
			if not d.has(k):
				return "%s: falta la clave «%s»" % [p.get_file(), k]
		for k in FRAME_KEYS:
			if not (d.cuadro_ms as Dictionary).has(k):
				return "%s: cuadro_ms sin «%s»" % [p.get_file(), k]
		for k in MEM_KEYS:
			if not (d.memoria_mib as Dictionary).has(k):
				return "%s: memoria_mib sin «%s»" % [p.get_file(), k]
		for k in SCENE_KEYS:
			if not (d.escena as Dictionary).has(k):
				return "%s: escena sin «%s»" % [p.get_file(), k]
		for k in ["proceso", "fisica", "ia", "render_cpu"]:
			if not (d.cpu_ms as Dictionary).has(k):
				return "%s: cpu_ms sin «%s»" % [p.get_file(), k]
		if int((d.cuadro_ms as Dictionary).get("cuadros", 0)) < 5:
			return "%s: se midieron menos de 5 cuadros" % p.get_file()
		# lo no disponible debe decirlo (nunca cero inventado) y dar el motivo
		for blk in [d.gpu_ms, d.memoria_mib.pss, d.termico.temperatura_c, d.termico.frecuencia_cpu_khz]:
			if not (blk is Dictionary) or not (blk as Dictionary).has("disponible"):
				return "%s: bloque sin «disponible»: %s" % [p.get_file(), str(blk)]
			if not bool(blk.disponible) and not (blk as Dictionary).has("fuente"):
				return "%s: bloque no disponible sin «fuente»: %s" % [p.get_file(), str(blk)]
		if not bool(d.gpu_ms.disponible) and not d.gpu_ms.has("motivo"):
			return "%s: gpu_ms no disponible sin motivo" % p.get_file()
		if bool(d.memoria_mib.pss.disponible):
			return "%s: la app no puede medir PSS: debe figurar como no disponible" % p.get_file()
	# 4. la IA se mide cuando hay bots en combate (S5)
	var d5 = JSON.parse_string(FileAccess.get_file_as_string(files[1]))
	if not ((d5.cpu_ms.ia) is float or (d5.cpu_ms.ia) is int):
		return "S5: no se midió la IA (%s)" % str(d5.cpu_ms.ia)
	# 5. comparador (si hay python)
	var cmp := ProjectSettings.globalize_path("res://tools/bench/compare.py")
	var out := []
	if OS.execute("python3", ["--version"], out) == 0:
		var f1 := ProjectSettings.globalize_path(files[0])
		var code := OS.execute("python3", ["-I", cmp, f1, f1], out)
		if code != 0:
			return "compare.py falló comparando un archivo consigo mismo (código %d): %s" % [code, str(out)]
		# una versión con p95 un 30 % peor debe marcar regresión
		var d1 = JSON.parse_string(FileAccess.get_file_as_string(files[0]))
		d1.cuadro_ms.p95 = float(d1.cuadro_ms.p95) * 1.3 + 1.0
		var tmp := OS.get_user_data_dir().path_join("benchmark/_humo_peor.json")
		var tf := FileAccess.open(tmp, FileAccess.WRITE)
		tf.store_string(JSON.stringify(d1))
		tf.close()
		out.clear()
		var code2 := OS.execute("python3", ["-I", cmp, f1, tmp], out)
		DirAccess.remove_absolute(tmp)
		if code2 != 1 or not "REGRESIÓN" in "\n".join(out):
			return "compare.py no marcó la regresión simulada (código %d)" % code2
	else:
		print("      (benchmark_smoke: python3 no disponible: se omite la prueba del comparador)")
	print("      benchmark_smoke: ESTRUCTURAL ok (3 escenarios, JSON completo). No valida FPS ni GPU: eso se mide en el teléfono.")
	return ""
