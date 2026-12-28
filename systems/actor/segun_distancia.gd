extends RefCounted
## CADA RIVAL CUESTA SEGÚN CUÁNTO SE LO VE (dueño 27/12/2026: «con varios rivales baja hasta 22 fps»). Uno por operador ajeno; lo llama c90_actor en cada cuadro.
##  · Cuerpo: de cerca, entero; más lejos, versiones con menos puntos (ropa.gd → niveles). El teléfono mueve con los huesos todos los puntos de la malla aunque
##    dibuje pocos triángulos: por eso son mallas aparte y no alcanza con los LOD del motor.
##  · Arma: el contorno la dibuja dos veces; de lejos no se distingue y no va. Y usa antes su versión liviana.
##  · Pose: de lejos, o fuera de lo que mira la cámara, la animación y los brazos se calculan menos veces por segundo. La posición sigue en todos los cuadros.
## Con una mira con aumento la distancia cuenta dividida por el aumento: por la lente se ve la versión buena. Muerto, todo vuelve a lo entero.
## Sin class_name (paquete de código). Se mide con tests/costo_gente.
const ROPA := preload("res://systems/actor/ropa.gd")
const PZ := preload("res://systems/actor/piezas.gd")
const M := [6.0, 12.0, 22.0]                  ## m: desde dónde va cada versión (a 70° de campo)
const CADA := [0.0, 0.0, 0.04, 0.066]         ## s entre poses en cada nivel
const CADA_VIEJO := [0.0, 0.03, 0.05, 0.08]   ## en un teléfono de hace años (Moto G3: 60 cuadros solo, 30 con diez rivales) y las distancias, a tres cuartos
static var viejo := preload("res://systems/map/c90_options.gd").viejo()
const SIN_VER := 0.1                          ## s entre poses del que la cámara no mira
const ARMA_LOD := [1.0, 0.6, 0.35, 0.2]
static var lupa := 1.0                        ## aumento de la lente que está mirando el jugador (c90_game)
static var parejo := false                    ## (pruebas) todos como de cerca

var a
var nivel := -1
var fuerza := -1                              ## (pruebas) este nivel, a la distancia que sea
var cada := 0.0
var _acum := 0.0
var _t := randf() * 0.2                       ## repartidos: no se revisan todos en el mismo cuadro
var _mano := false                            ## la pose la pide este guion (true) o corre sola (false)
var _limpias := []                            ## [malla, superficie] sin contorno

func _init(actor) -> void:
	a = actor

func tic(dt: float) -> void:
	_t -= dt
	if _t <= 0.0 or (a.state == Actor.State.DEAD) != (nivel == -2):
		_t = 0.2
		_revisa()
	if cada <= 0.0:
		a._update_visual(dt)
		return
	_acum += dt
	if _acum < cada:
		return
	var d := _acum
	_acum = 0.0
	a._update_visual(d)
	a.ap.advance(d)
	a.skel.advance(d)

func _revisa() -> void:
	var c: Camera3D = a.get_viewport().get_camera_3d()
	var n := 0
	var ve := true
	if a.state == Actor.State.DEAD:
		n = -2
	elif c != null and not parejo:
		var v: Vector3 = a.global_position + Vector3(0, 1.0, 0) - c.global_position
		var d := v.length()
		ve = a.is_visible_in_tree() and (d < 2.5 or (-c.global_basis.z).dot(v / d) > cos(deg_to_rad(minf(c.fov * 0.95 + 90.0 / d, 180.0))))       # media diagonal de la pantalla, más el cuerpo y un margen para girar
		d *= tan(deg_to_rad(c.fov * 0.5)) / 0.7 / maxf(lupa, 1.0)
		if viejo:
			d /= 0.75
		while n < 3 and d > M[n] * (1.0 if nivel > n else 1.1):              # con un poco de aire: no va y viene en el borde
			n += 1
		if fuerza >= 0:
			n = fuerza
	cada = 0.0 if n < 0 else maxf((CADA_VIEJO if viejo else CADA)[n], 0.0 if ve else SIN_VER)
	if (cada > 0.0) != _mano:
		_mano = cada > 0.0
		_acum = randf() * cada
		a.ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL if _mano else AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
		a.skel.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL if _mano else Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_IDLE
	var cu: MeshInstance3D = a.skel.get_node_or_null("oliver_cuerpo")
	if cu != null:
		ROPA.nivel(cu, maxi(n, 0))
	if n != nivel and a.xclear != null:
		a.xclear.active = n < 1                                      # el brazo que roza el chaleco no se nota a más de 6 m
	if a.xik != null:
		a.xik.sin_dedos = n >= 2                                     # a más de 12 m la mano son unos pocos puntos
	nivel = n
	_arma(maxi(n, 0))

func _arma(n: int) -> void:
	if n == 0:
		for x in _limpias:
			if is_instance_valid(x[0]) and x[1] < x[0].get_surface_override_material_count():
				if x[0].get_surface_override_material(x[1]) == x[2]:
					x[0].set_surface_override_material(x[1], null)
		_limpias.clear()
	var s: Node = a.skel.get_node_or_null("WeaponSlot")
	if s == null:
		return
	for m: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
		if m.lod_bias != ARMA_LOD[n]:
			m.lod_bias = ARMA_LOD[n]
		if n == 0 or m.mesh == null:
			continue
		for i in m.get_surface_override_material_count():
			if m.get_surface_override_material(i) != null:               # ya está limpia, o la recarga le puso otra por un momento
				continue
			var b := m.mesh.surface_get_material(i)
			if b == null or b.next_pass == null:
				continue
			if not b.has_meta(&"sin_contorno"):
				var q := b.duplicate()
				q.next_pass = null
				b.set_meta(&"sin_contorno", q)
			m.set_surface_override_material(i, b.get_meta(&"sin_contorno"))
			_limpias.append([m, i, b.get_meta(&"sin_contorno")])

## Cuánto acerca la lente del arma del jugador: lo pone c90_game en cada cuadro.
static func mirar(camara, jugador) -> void:
	lupa = 1.0
	if camara.aim_k > 0.3 and jugador.weapon() != null and PZ.en_la_lente(jugador.weapon(), camara._lejos):
		lupa = maxf(PZ.aumento(jugador.weapon(), true, camara._lejos), 1.0)
