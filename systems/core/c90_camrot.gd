extends Node
## Cámara que gira (Opt.camrot): le dice al operador hacia dónde mira la cámara (`cam_yaw`) y él lee los dos sticks respecto de la PANTALLA:
## «arriba» del stick = hacia donde mira la cámara (c90_actor._stick). Sin class_name (paquete de código).
var juego: Node
func _process(_d: float) -> void:
	if juego == null or juego.camera == null:
		return
	var a = juego.player
	if a != null and is_instance_valid(a):
		var persona: bool = juego.camera.vista != 0
		a.vista_persona = persona
		a.vista_1p = juego.camera.vista == 2
		a.cam_juego = juego.camera
		a.cam_yaw = juego.camera.yaw_actual() if (juego.camera.rotar or persona) else 0.0
