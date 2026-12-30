extends Node
## RASTRO: mientras se juega, el juego deja anotado en user://rastro.json qué estaba haciendo, cuántos dibujos y FPS llevaba y cuánta memoria quedaba libre.
## Al salir bien se borra. Si el juego se cerró de golpe, la próxima vez que se abre el menú se muestra lo último anotado y, en Android, el motivo que
## guardó el propio teléfono (sin memoria, error del juego, no respondía). Así un cierre deja de ser una adivinanza. Sin class_name (paquete de código).

const RUTA := "user://rastro.json"
static var _uno
var d := {}
var _t := 0.0
var _pasos: Array = []

static func anota(que: String) -> void:
	if _uno != null and is_instance_valid(_uno):
		_uno._pasos.append("%s %s" % [_uno._hora(), que])
		if _uno._pasos.size() > 6:
			_uno._pasos.pop_front()
		_uno._guardar()

func _init() -> void:
	_uno = self

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_guardar()

func _hora() -> String:
	return "%d:%02d" % [int(_t) / 60, int(_t) % 60]

func _process(dt: float) -> void:
	var antes := int(_t / 4.0)
	_t += dt
	if int(_t / 4.0) != antes:                                     # cada 4 s: un renglón chico, menos de un milisegundo
		_guardar()

func _guardar(fondo := false) -> void:
	var m := OS.get_memory_info()
	d["t"] = _hora()
	d["fps"] = Engine.get_frames_per_second()
	d["dib"] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	d["video"] = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0)
	d["ram"] = int(OS.get_static_memory_usage() / 1048576.0)
	d["libre"] = int(float(m.get("available", 0)) / 1048576.0)
	d["pasos"] = _pasos
	d["fondo"] = fondo
	var f := FileAccess.open(RUTA, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))

func _notification(q: int) -> void:
	if q == NOTIFICATION_APPLICATION_PAUSED:
		_guardar(true)                                             # si lo cierra el teléfono estando minimizado no es una falla
	elif q == NOTIFICATION_APPLICATION_RESUMED:
		_guardar()

func _exit_tree() -> void:
	if _uno == self:
		_uno = null
	DirAccess.remove_absolute(RUTA)

## Lo que pasó la vez anterior, para el menú; "" si se salió bien. Se lee una sola vez.
static func informe() -> String:
	if not FileAccess.file_exists(RUTA):
		return ""
	var r = JSON.parse_string(FileAccess.get_file_as_string(RUTA))
	DirAccess.remove_absolute(RUTA)
	if not r is Dictionary or r.get("fondo", false):
		return ""
	var t := "Se cerró en %s a los %s · %d FPS · %d dibujos · video %d MB · juego %d MB · libres %d MB" % [str(r.get("mapa", "")).to_upper(), str(r.get("t", "")), int(r.get("fps", 0)), int(r.get("dib", 0)),
		int(r.get("video", 0)), int(r.get("ram", 0)), int(r.get("libre", 0))]
	if r.get("pasos") is Array and not r.pasos.is_empty():
		t += "\nLo último: " + "  ›  ".join(r.pasos)
	var a := motivo_android()
	return t + ("\nEl teléfono dice: " + a if a != "" else "")

## Android 11 en adelante guarda por qué terminó cada proceso (ActivityManager.getHistoricalProcessExitReasons). `n` = cuántos cierres, del último para atrás.
static func motivo_android(n := 1) -> String:
	if not OS.has_feature("android") or not Engine.has_singleton("AndroidRuntime"):
		return ""
	var act = Engine.get_singleton("AndroidRuntime").call("getActivity")
	if act == null:
		return ""
	var am = act.call("getSystemService", "activity")
	if am == null or not am.has_java_method("getHistoricalProcessExitReasons"):
		return ""
	var l = am.call("getHistoricalProcessExitReasons", act.call("getPackageName"), 0, n)
	if l == null:
		return ""
	var r := PackedStringArray()
	for i in int(l.call("size")):
		var e = l.call("get", i)
		if e == null:
			continue
		var k := int(e.call("getReason"))
		var q: String = {1: "se cerró solo", 2: "lo cerró una señal del sistema", 3: "SE QUEDÓ SIN MEMORIA", 4: "error de Java", 5: "ERROR DEL MOTOR O DE LA PLACA", 6: "NO RESPONDÍA (se trabó)", 7: "no pudo arrancar",
			9: "gastaba demasiados recursos", 10: "lo cerró el usuario", 13: "otro motivo"}.get(k, "motivo %d" % k)
		var de = e.call("getDescription")
		r.append("%s · usaba %d MB%s" % [q, int(float(e.call("getRss")) / 1024.0), " · " + str(de).left(120 if n == 1 else 50) if de != null and str(de) != "" else ""])
	return "  ›  ".join(r)
