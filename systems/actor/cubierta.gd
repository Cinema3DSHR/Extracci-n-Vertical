extends RefCounted
## A CUBIERTO (dueño 30/12/2026, con un video: pegado a la pared, agachado, avanzando al costado). Sólo lo que se VE del operador en 3.ª persona: no cambia por
## dónde camina, su cápsula ni hacia dónde apunta (Actor.aim_dir). Con una pared o un mueble firme al lado:
##  · agachado: apoya la espalda enseguida; de pie, si se queda quieto o va despacio, a los 0,4 s.
##  · el fusil baja contra el pecho y pasa al hombro de afuera; la cámara se va para el mismo lado (c90_camera).
##  · al apuntar, tirar, inclinarse o correr se despega solo, en una décima. El lado de afuera se conserva mientras siga la pared.
## Clips de Mixamo que ya venían en player_anims.res. Uno por jugador; lo llama c90_actor. Sin class_name (paquete de código).
const LARGO := 0.78                       ## m desde el eje del cuerpo hasta la pared, agachado
const LARGO_PIE := 0.52
const SALE := 0.13                        ## s que tarda en volver a apuntar
const ENTRA := 0.28
var a
var n := Vector3.ZERO                     ## hacia afuera de la pared
var d := 9.0                              ## m del eje a la pared
var hay := false                          ## hay pared
var en := false                           ## se cubrió y sigue junto a esa pared (aunque ahora esté apuntando)
var on := false                           ## con la postura puesta
var k := 0.0                              ## 0 apuntando … 1 cubierto
var lado := 0.0                           ## el lado de afuera visto desde la cámara: +1 derecha, −1 izquierda, 0 = da igual
var va := 1.0                             ## para qué lado de la pared mira: +1 = izquierda del que tiene la espalda apoyada
var _t := 0.0
var _q := 0.0

func _init(actor) -> void:
	a = actor

func soltar() -> void:
	hay = false
	en = false
	on = false
	lado = 0.0

func tic(dt: float) -> void:
	var p: String = a.posture
	var puede: bool = a.state == Actor.State.GROUND and p != "prone" and a._proc.is_empty() and a._action_anim == "" and a._drag == null and a.gait != "run" \
		and a.weapon() != null and not a.menu_pose and not a.lab_free and a.lab_anim == "" and not a.injuries.renguea()
	if not puede:
		soltar()
	else:
		_t -= dt
		if _t <= 0.0:
			_t = 0.08
			_buscar(p == "crouch")
		var v := Vector3(a.velocity.x, 0.0, a.velocity.z)
		var quieto: bool = hay and not a.inp.fire and a._sin_tiro > 0.8 and a.apunta_mira < 0.15 and absf(a._lean) < 0.25 and absf(a.lean_in) < 0.25 \
			and v.dot(n) < 0.35 and (p == "crouch" or v.length() < 0.95)
		_q = _q + dt if quieto else 0.0
		on = quieto and _q > (0.10 if p == "crouch" else 0.40)
		en = hay and (en or on)
		if hay:
			var t := n.cross(Vector3.UP)                          # izquierda del que tiene la espalda en la pared (mirando para n)
			var f: Vector3 = a.aim_world()
			var m := v.dot(t)
			var s := f.dot(t)
			if v.length() > 0.3 and absf(m) > 0.25:
				va = -signf(m)
			elif absf(s) > 0.3:
				va = -signf(s)
			var der := f.cross(Vector3.UP).normalized()
			var c := der.dot(n)
			if absf(c) > 0.35:
				lado = signf(c)
		if not en:
			lado = 0.0
	k = move_toward(k, 1.0 if on else 0.0, dt / (ENTRA if on else SALE))

func _buscar(agachado: bool) -> void:
	var e: PhysicsDirectSpaceState3D = a.get_world_3d().direct_space_state
	var o: Vector3 = a.global_position + Vector3.UP * (0.55 if agachado else 1.15)
	var l := (LARGO if agachado else LARGO_PIE) + (0.12 if en else 0.0)
	var mejor := 9.0
	var nm := Vector3.ZERO
	for i in 12:
		var r := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 12.0)
		var h := e.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + r * l * 1.25, 1))
		if h.is_empty() or absf(h.normal.y) > 0.2:
			continue
		var nn := Vector3(h.normal.x, 0.0, h.normal.z).normalized()
		var q: float = (o - (h.position as Vector3)).dot(nn)                 # distancia de verdad a esa cara, no la del rayo
		if q > 0.05 and q < l and q < mejor - (0.0 if nn.dot(n) > 0.9 else 0.06):      # de una esquina no salta de una cara a la otra
			mejor = q
			nm = nn
	if nm != Vector3.ZERO:                                        # que tape el cuerpo: también en los dos costados de la espalda y a la altura del pecho
		var t := nm.cross(Vector3.UP) * 0.14
		for q in [t, -t, Vector3.UP * (0.22 if agachado else 0.25)]:
			if e.intersect_ray(PhysicsRayQueryParameters3D.create(o + q, o + q - nm * (mejor + 0.12), 1)).is_empty():
				nm = Vector3.ZERO
				break
	hay = nm != Vector3.ZERO
	if hay:
		n = nm
		d = mejor

## ¿Va caminando pegado a la pared?
func anda() -> bool:
	return Vector2(a.velocity.x, a.velocity.z).length() > 0.12

## [clip, velocidad]
func clip() -> Array:
	var v := Vector2(a.velocity.x, a.velocity.z).length()
	var izq := va < 0.0
	if not anda():
		return ["crouch_aim" if a.posture == "crouch" else ("pistol_idle" if a.weapon().is_pistol else "idle_aim"), 1.0]
	if a.posture == "crouch":
		return ["lab_crouched_sneak_l" if izq else "lab_crouched_sneak_r", clampf(v / 0.98, 0.35, 1.5)]
	return ["sneak_l" if izq else "sneak_r", clampf(v / 1.07, 0.35, 1.4)]

## Hacia dónde mira el cuerpo: la espalda en la pared, girado hacia donde va o mira.
func frente() -> Vector3:
	var t := n.cross(Vector3.UP) * -va
	return (n + t * (0.35 if anda() else 0.62)).normalized()

## Cuánto se corre el cuerpo para quedar apoyado (la cápsula no se mueve).
func corre() -> Vector3:
	var quiere := 0.40 if a.get_meta("puesto", {}).get("pack") != null else 0.30
	return n * clampf(quiere - d, -0.34, 0.12)

## El fusil a media altura, cruzado hacia el lado de afuera, con la boca abajo.
func baja() -> Vector3:
	var t := n.cross(Vector3.UP) * -va
	return (n * 0.55 + t * 0.5 + Vector3.DOWN * (0.28 if a.posture == "crouch" else 0.6)).normalized()
