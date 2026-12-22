extends Node
## Le pasa al operador hacia dónde mira la cámara (`cam_yaw`) para que lea los dos sticks respecto de la PANTALLA: «arriba» del stick = hacia
## donde mira la cámara (c90_actor._stick), y el stick derecho / el dedo GIRAN la vista (vista_persona). Sin class_name (paquete de código).
var juego: Node
func _process(_d: float) -> void:
	if juego == null or juego.camera == null:
		return
	var a = juego.player
	if a != null and is_instance_valid(a):
		a.vista_persona = true
		a.cam_yaw = juego.camera.yaw_actual()
