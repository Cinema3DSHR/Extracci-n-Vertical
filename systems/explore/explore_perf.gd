class_name ExplorePerf
extends RefCounted
## Registro de rendimiento del modo explorable: durante N segundos anota el tiempo de cada cuadro, los triángulos y las
## llamadas de dibujo, y al terminar arma un resumen (FPS medio, 1 % peor, cuadros largos) y lo guarda en user://.

var seconds := 20.0
var running := false
var _t := 0.0
var _dts: Array = []
var _tris := 0.0
var _draws := 0.0
var _n := 0
var report := ""

func start(sec := 20.0) -> void:
	seconds = sec
	running = true
	_t = 0.0
	_dts.clear()
	_tris = 0.0
	_draws = 0.0
	_n = 0
	report = ""

func tick(dt: float) -> bool:
	if not running:
		return false
	_t += dt
	_dts.append(dt)
	_tris += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	_draws += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	_n += 1
	if _t >= seconds:
		_finish()
		return true
	return false

func progress() -> float:
	return clampf(_t / seconds, 0.0, 1.0)

func _finish() -> void:
	running = false
	var s := _dts.duplicate()
	s.sort()
	var sum := 0.0
	for v in s:
		sum += float(v)
	var avg := sum / maxf(s.size(), 1)
	var p99: float = s[mini(int(s.size() * 0.99), s.size() - 1)]
	var worst: float = s[-1]
	var over := 0
	for v in s:
		if float(v) > 0.034:
			over += 1
	var R := RenderingServer
	var txt := PackedStringArray()
	txt.append("REGISTRO DE RENDIMIENTO (%d s) — %s" % [int(seconds), Time.get_datetime_string_from_system()])
	txt.append("FPS medio: %.1f   ·   1%% peor: %.1f FPS (%.1f ms)   ·   peor cuadro: %.1f ms" % [1.0 / maxf(avg, 0.0001), 1.0 / maxf(p99, 0.0001), p99 * 1000.0, worst * 1000.0])
	txt.append("Cuadros de más de 34 ms: %d de %d (%.1f %%)" % [over, s.size(), 100.0 * over / maxf(s.size(), 1)])
	txt.append("Triángulos por cuadro: %d   ·   llamadas de dibujo: %d" % [int(_tris / maxf(_n, 1)), int(_draws / maxf(_n, 1))])
	txt.append("Memoria de video: texturas %.1f MB · búferes %.1f MB" % [R.get_rendering_info(R.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0, R.get_rendering_info(R.RENDERING_INFO_BUFFER_MEM_USED) / 1048576.0])
	txt.append("Resolución 3D: %d %%   ·   líneas: %s   ·   distancia de dibujo: %d m" % [int(float(ExploreConfig.get_v("scale")) * 100.0), "sí" if bool(ExploreConfig.get_v("lines")) else "no", int(ExploreConfig.get_v("far"))])
	txt.append("Dispositivo: %s · %s" % [OS.get_model_name(), RenderingServer.get_video_adapter_name()])
	report = "\n".join(txt)
	var f := FileAccess.open("user://rendimiento_explorable.txt", FileAccess.WRITE)
	if f:
		f.store_string(report)
