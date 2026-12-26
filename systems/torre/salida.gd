extends Node3D
## UNA SALIDA de MERIDIANO (docs/MERIDIANO.md): el tren que pasa, el portón de los muelles, la persiana de la entrada o la tirolesa de la terraza.
## Dónde está cada cosa viene en «salida» del módulo (tools/mapas): c = dónde te vas, mando = desde dónde se abre, hoja = la chapa horneada que se levanta.
## Lo maneja systems/modes/salidas.gd. Sin class_name (paquete de código).

const MOD := preload("res://systems/torre/modulo.gd")
const PUERTA := preload("res://systems/torre/puerta.gd")
const ESPACIO := preload("res://systems/audio/espacio.gd")
const NOMBRES := {"tren": "EL TREN", "camion": "PORTÓN DE LOS MUELLES", "entrada": "PERSIANA DE LA ENTRADA", "tirolesa": "TIROLESA"}
const ICONOS := {"tren": "vagon", "camion": "bajar", "entrada": "salir", "tirolesa": "adelante"}
const SUBIR := {"tren": 1.4, "camion": 3.6, "entrada": 3.0, "tirolesa": 3.4}         ## s que hay que quedarse
const ABRE := {"tren": 24.0, "camion": 10.0, "entrada": 5.0}
const DURA := {"tren": 25.0, "camion": 60.0, "entrada": 150.0}
const OTRA := {"tren": 55.0, "camion": 15.0}                                         ## s hasta poder pedirla de nuevo
const PESO := 0.8                      ## la tirolesa no aguanta con la mochila más llena que esto
const PASO := 14.0                     ## largo de un coche
const PU := [-3.6, 3.6]                ## puertas de cada coche
const LEJOS := 96.0

var inc
var torre
var id := ""
var s                                  ## el sector
var q := {}                            ## «salida» del módulo
var punto := Vector3.ZERO
var mando = null                       ## Vector3 o null
var estado := "cerrada"                ## cerrada · viene · abierta · cierra
var t := 0.0
var hora := 0.0                        ## la persiana: a qué segundo de la partida se abre
var veces := 0
var espera := 0.0
var _k := 0.0                          ## cuánto está abierta la hoja (0 … 1)
var _son: AudioStreamPlayer3D
var _pared: MeshInstance3D             ## la noche que se ve detrás
# el tren
var tren: Node3D
var _hojas: Array = []                 ## [MeshInstance3D, x cerrada, hacia dónde corre]
var _mats: Array = []
var _cuerpo: StaticBody3D
var _tapas: Array = []                 ## CollisionShape3D de las puertas
var _campana := 0.0

func poner(inc_, s_) -> void:
	inc = inc_
	torre = inc.torre
	s = s_
	q = s.mod.d.salida
	id = str(q.id)
	name = "Salida_" + id
	punto = s.xf * _v(q.c)
	mando = s.xf * _v(q.mando) if q.has("mando") else null
	transform = s.xf
	if id == "tirolesa":
		estado = "abierta"

static func _v(l: Array) -> Vector3:
	return Vector3(float(l[0]), float(l[1]), float(l[2]))

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_son = AudioStreamPlayer3D.new()
	_son.bus = "SFX"
	_son.unit_size = 13.0
	_son.max_distance = 120.0
	add_child(_son)
	if id == "tren":
		_armar_tren()
	else:
		_son.position = _v(q.c) + Vector3.UP
	if q.has("hoja"):
		_noche()

# ------------------------------------------------------------------------------------------------ para el jugador y los rivales

func nombre() -> String:
	return NOMBRES[id]

func piso() -> int:
	return torre.piso_de(punto.y + 0.3)

## s que faltan para lo que sigue (que se abra o que se cierre).
func falta() -> float:
	match estado:
		"viene": return maxf(float(ABRE[id]) - t, 0.0)
		"abierta": return maxf(float(DURA.get(id, 9999.0)) - t, 0.0)
	return maxf(espera, 0.0) if id != "entrada" else maxf(hora - inc.transcurrido, 0.0)

## ¿Se puede pedir desde el mando?
func pedible() -> bool:
	return mando != null and estado == "cerrada" and espera <= 0.0 and (id != "camion" or torre.apagon <= 0.0)

func cerca_mando(w: Vector3) -> bool:
	return mando != null and absf(w.y - mando.y) < 1.0 and Vector2(w.x - mando.x, w.z - mando.z).length() < 1.7

func texto() -> String:
	if id == "tren":
		return {"cerrada": "Darle paso al tren" if espera <= 0.0 else "Vía ocupada · %d s" % ceili(espera), "viene": "El tren llega en %d s" % ceili(falta()), "abierta": "El tren está en el andén"}.get(estado, "El tren se fue")
	if estado == "cerrada":
		return "Portón sin corriente" if torre.apagon > 0.0 else ("Abrir el portón" if espera <= 0.0 else "Motor caliente · %d s" % ceili(espera))
	return {"viene": "Abriendo…", "abierta": "Portón abierto"}.get(estado, "Cerrando…")

func usar(b) -> bool:
	if not pedible():
		if b == inc.yo:
			Sfx.play_ui("nf_tarjeta_no", -6.0)
		return false
	ESPACIO.sonar("nf_boton", mando + Vector3.UP, -2.0, 0.9, 6.0, b.a)
	abrir(b.a)
	var mio: bool = b == inc.yo
	if id == "tren":
		inc.aviso.emit("EL TREN LLEGA EN %d s" % int(ABRE.tren) if mio else "ALGUIEN LE DIO PASO AL TREN", Color(1.0, 0.8, 0.3))
	else:
		inc.aviso.emit("SE ABRE EL PORTÓN: TE VAN A OÍR" if mio else "SE OYE EL PORTÓN DE LOS MUELLES", Color(1.0, 0.8, 0.3))
	return true

func abrir(quien = null) -> void:
	veces += 1
	estado = "viene"
	t = 0.0
	_ruido = -9.0
	_quien = quien
	if id != "tren":
		_tocar("nf_asc_viaje", 3.0, 0.62)

var _ruido := 0.0
var _quien = null

## ¿Está donde hay que estar para irse?
func adentro(w: Vector3) -> bool:
	if id == "tren":
		var l := _en_tren(w)
		return absf(l.x) < 20.8 and absf(l.z) < 1.9 and l.y > -0.4 and l.y < 2.6
	return absf(w.y - punto.y) < 1.2 and Vector2(w.x - punto.x, w.z - punto.z).length() < float(q.r)

func _en_tren(w: Vector3) -> Vector3:
	return tren.global_transform.affine_inverse() * w

## Dónde se para un rival: en el mando si hay que abrir, si no en la salida (en el tren, frente a la puerta que le queda más cerca).
func para(b) -> Vector3:
	if estado == "cerrada" and mando != null:
		return _pisable(mando)
	if id != "tren":
		return _pisable(punto)
	var m := punto
	var md := 1e9
	for k in 6:
		if int(q.puertas[k]) == 1:
			var w: Vector3 = s.xf * Vector3(float(q.para) + _px(k), 0.0, float(q.via) + 3.0)
			var d := w.distance_to(b.pos())
			if d < md:
				md = d
				m = w
	return _pisable(m)

static func _px(k: int) -> float:
	return (k / 2 - 1) * PASO + float(PU[k % 2])

func _pisable(w: Vector3) -> Vector3:
	var j: int = s.mod.cerca(s.inv * w)
	return s.xf * (s.mod.nav.p as PackedVector3Array)[j] if j >= 0 else w

## Un rival que ya llegó: abre, espera o se va.
func rival(b) -> void:
	if estado == "cerrada" and mando != null:
		if cerca_mando(b.pos()):
			usar(b)

## ¿Puede irse ese rival ahora mismo desde donde está parado?
func sube(b) -> bool:
	return estado == "abierta" and b.pos().distance_to(para(b)) < 1.5

# ------------------------------------------------------------------------------------------------ cuadro a cuadro

func tic(dt: float) -> void:
	if espera > 0.0:
		espera -= dt
	if id == "tirolesa":
		return
	if id == "entrada" and estado == "cerrada" and veces == 0 and inc.transcurrido >= hora:
		abrir()
		inc.aviso.emit("SE ABRE LA PERSIANA DE LA ENTRADA: %d s" % int(DURA.entrada), Color(1.0, 0.8, 0.3))
	if estado == "cerrada":
		return
	t += dt
	match estado:
		"viene":
			if id == "camion" and torre.apagon > 0.0:              # cortaron la luz con el portón a medio abrir: baja solo
				estado = "cierra"
				t = 0.0
				inc.aviso.emit("SIN CORRIENTE: EL PORTÓN SE CIERRA", Color(1.0, 0.55, 0.35))
				return
			if t - _ruido > 1.6 and (id != "tren" or t > float(ABRE.tren) - 9.0):
				_ruido = t
				NoiseBus.emit_noise(punto + Vector3.UP, {"tren": 60.0, "camion": 52.0}.get(id, 36.0), _quien if is_instance_valid(_quien) else null)
			if t >= float(ABRE[id]):
				estado = "abierta"
				t = 0.0
				_abierta()
		"abierta":
			if t >= float(DURA[id]):
				estado = "cierra"
				t = 0.0
				_cierra()
		"cierra":
			if t >= (7.0 if id == "tren" else 4.0):
				estado = "cerrada"
				espera = float(OTRA.get(id, 0.0))
				t = 0.0
				_son.stop()
	if id == "tren":
		_mover_tren()
	else:
		var a: float = {"viene": t / float(ABRE[id]), "abierta": 1.0, "cierra": 1.0 - t / 4.0}.get(estado, 0.0)
		if absf(a - _k) > 0.002 or a in [0.0, 1.0]:
			_k = clampf(a, 0.0, 1.0)

func _abierta() -> void:
	if id == "tren":
		_tocar("nf_asc_campana", 2.0, 1.0)
		ESPACIO.sonar("nf_asc_puerta", punto + Vector3.UP, 0.0, 1.1, 14.0)
		_cuerpo.collision_layer = 1
		var o: Vector3 = s.xf * Vector3(float(q.para), 0.0, float(q.via))
		torre.tablados = [[Rect2(o.x - 21.0, o.z - 2.0, 42.0, 4.32), o.y]]
		for i in _tapas.size():
			_tapas[i].disabled = int(q.puertas[i]) == 1
		inc.aviso.emit("EL TREN ESTÁ EN EL ANDÉN: SE VA EN %d s" % int(DURA.tren), Color(0.5, 0.95, 0.6))
	else:
		_son.stop()
		ESPACIO.sonar("nf_puerta_metal", punto + Vector3(0, 2.4, 0), 2.0, 0.6, 18.0)
		inc.aviso.emit("%s: ABIERTO %d s" % [nombre(), int(DURA[id])] if id == "camion" else "LA PERSIANA ESTÁ ABIERTA", Color(0.5, 0.95, 0.6))

func _cierra() -> void:
	if id == "tren":
		ESPACIO.sonar("nf_asc_puerta", punto + Vector3.UP, 0.0, 1.0, 14.0)
		for c in _tapas:
			c.disabled = false
	else:
		_tocar("nf_asc_viaje", 3.0, 0.7)
		inc.aviso.emit("SE CERRÓ: %s" % nombre(), Color(0.85, 0.88, 0.9))

func _tocar(n: String, vol: float, tono: float) -> void:
	var st: AudioStream = Sfx._pick(n)
	if st == null:
		return
	_son.stream = st
	_son.volume_db = vol
	_son.pitch_scale = tono
	_son.play()

func _process(_dt: float) -> void:
	if id == "tren":
		visible = estado != "cerrada" and tren.visible and torre._montados.has(s) and absi(torre.piso - s.piso) <= 1
		if visible:
			for x in _mats:
				if x[1].on == null:
					_m.pedir(3)
					_m.recibir()
				elif x[0].get_shader_parameter("img") != x[1].on:
					x[0].set_shader_parameter("img", x[1].on)
		return
	if not q.has("hoja"):
		return
	visible = _k > 0.0 and torre._montados.has(s) and absi(torre.piso - s.piso) <= 1
	for m in s.hojas:                                          # la chapa se enrolla para arriba: se achica contra el dintel
		if is_instance_valid(m):
			var alto: float = float(q.hoja[4])
			var e := lerpf(1.0, 0.05, _k)
			m.scale.y = e
			m.position.y = alto * (1.0 - e)

# ------------------------------------------------------------------------------------------------ la calle que se ve detrás de la chapa

const NOCHE := """shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float hondo = 0.0;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 d = normalize(w - CAMERA_POSITION_WORLD);
	float piso = smoothstep(0.02, -0.22, d.y);
	vec3 c = mix(vec3(0.030, 0.045, 0.085), vec3(0.075, 0.080, 0.095), piso);
	c += vec3(0.95, 0.70, 0.36) * exp(-pow(abs(d.y - 0.03) * 16.0, 2.0)) * 0.20;
	c = mix(c, vec3(0.055, 0.058, 0.066) + vec3(0.9, 0.8, 0.6) * 0.10 * UV.y, hondo);
	ALBEDO = c;
}"""

func _noche() -> void:
	var h: Array = q.hoja
	var en_x: bool = float(h[3]) - float(h[0]) > float(h[5]) - float(h[2])      # la chapa corre a lo largo de x
	var qm := QuadMesh.new()
	qm.size = Vector2(float(h[3]) - float(h[0]) if en_x else float(h[5]) - float(h[2]), float(h[4]) - float(h[1]))
	_pared = MeshInstance3D.new()
	_pared.mesh = qm
	var sh := Shader.new()
	sh.code = NOCHE
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("hondo", 1.0 if id == "camion" else 0.0)
	_pared.material_override = m
	_pared.set_meta("no_tech", true)
	_pared.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var c := Vector3((float(h[0]) + float(h[3])) * 0.5, (float(h[1]) + float(h[4])) * 0.5, (float(h[2]) + float(h[5])) * 0.5)
	if en_x:
		c.z = float(h[5]) - 0.012 if c.z > 0.0 else float(h[2]) + 0.012
	else:
		c.x = float(h[3]) - 0.012 if c.x > 0.0 else float(h[0]) + 0.012
		_pared.rotation.y = PI * 0.5
	_pared.position = c
	add_child(_pared)
	visible = false

# ------------------------------------------------------------------------------------------------ el tren

var _m

func _armar_tren() -> void:
	tren = Node3D.new()
	tren.position = Vector3(-LEJOS, 0, float(q.via))
	tren.visible = false
	add_child(tren)
	_son.reparent(tren)
	_son.position = Vector3(0, 1.2, 0)
	if MOD.hay("tren_pasa"):
		_m = MOD.de("tren_pasa")
		var z := {}
		for zid in _m.orden_z:
			z[str(_m.zonas[zid].n)] = _m.zonas[zid]
		if z.size() >= 3:
			var mat := {}
			for n in z:
				mat[n] = PUERTA.material(z[n].on if z[n].on != null else z[n].on_b)
				_mats.append([mat[n], z[n]])
			for k in 3:
				_pieza(z["Coche"].malla, mat["Coche"], Vector3((k - 1) * PASO, 0, 0))
			_pieza(z["Cabina"].malla, mat["Cabina"], Vector3(7.6, 0, 0))                # la trompa se horneó en x = 15
			_pieza(z["Cabina"].malla, mat["Cabina"], Vector3(-7.6, 0, 0)).rotation.y = PI
			for k in 6:
				for l in [-1.0, 1.0]:
					var n := Node3D.new()                                          # cada hoja, con su canto de goma hacia el medio
					var mi := _pieza(z["Hoja"].malla, mat["Hoja"], Vector3(-22.0, 0, 0), n)
					mi.owner = null
					if l > 0.0:
						n.scale.x = -1.0
					tren.add_child(n)
					n.position = Vector3(_px(k) + l * 0.425, 0.0, 2.0)
					_hojas.append([n, _px(k) + l * 0.425, l, int(q.puertas[k]) == 1])
	_cuerpo = StaticBody3D.new()
	_cuerpo.collision_layer = 0
	_cuerpo.collision_mask = 0
	_cuerpo.set_meta("surface", "metal")
	tren.add_child(_cuerpo)
	_caja(Vector3(42.0, 0.3, 4.1), Vector3(0, -0.15, 0.05))
	_caja(Vector3(42.0, 0.2, 3.9), Vector3(0, 2.85, 0))
	_caja(Vector3(42.0, 2.8, 0.12), Vector3(0, 1.4, -1.9))
	for l in [-1.0, 1.0]:
		_caja(Vector3(3.1, 3.2, 3.9), Vector3(l * 22.55, 1.3, 0))
	var x := -21.0
	for k in 6:
		var a := _px(k) - 0.85
		_caja(Vector3(a - x, 2.8, 0.12), Vector3((x + a) * 0.5, 1.4, 1.9))
		x = a + 1.7
	_caja(Vector3(21.0 - x, 2.8, 0.12), Vector3((x + 21.0) * 0.5, 1.4, 1.9))
	for j in [-7.0, 7.0]:                                          # tabiques entre coches, con su paso de 1,3 m
		for l in [-1.0, 1.0]:
			_caja(Vector3(0.24, 2.8, 1.3), Vector3(j, 1.4, l * 1.3))
	for k in 3:                                                    # los asientos largos
		for l in [-1.0, 1.0]:
			_caja(Vector3(4.6, 0.47, 0.5), Vector3((k - 1) * PASO, 0.23, l * 1.6))
	for k in 6:
		_tapas.append(_caja(Vector3(1.7, 2.2, 0.1), Vector3(_px(k), 1.1, 1.98)))

func _pieza(malla: Mesh, mat: Material, p: Vector3, padre: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = malla
	mi.material_override = mat
	mi.position = p
	mi.set_meta("no_tech", true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	(padre if padre != null else tren).add_child(mi)
	return mi

func _caja(t_: Vector3, p: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = t_
	cs.shape = bs
	cs.position = p
	_cuerpo.add_child(cs)
	return cs

## Llega frenando, para 25 s con las puertas abiertas y arranca. El que está en la vía cuando pasa, no la cuenta.
func _mover_tren() -> void:
	var x := float(q.para)
	var ab := 0.0
	match estado:
		"viene":
			var u := clampf((t - (float(ABRE.tren) - 8.5)) / 8.0, 0.0, 1.0)
			x -= LEJOS * (1.0 - u) * (1.0 - u)
			tren.visible = u > 0.0
			if u > 0.0 and not _son.playing:
				_rodar(4.0)
			_son.volume_db = lerpf(5.0, -4.0, u)
			_son.pitch_scale = lerpf(1.15, 0.7, u)
			_atropellar(u < 0.97)
		"abierta":
			ab = clampf(t / 0.9, 0.0, 1.0)
			_son.volume_db = -14.0 if _son.stream != null and t > 1.5 else _son.volume_db
			if falta() < 6.0 and int(falta()) != int(_campana):              # se va: campana
				_campana = falta()
				ESPACIO.sonar("nf_asc_campana", punto + Vector3(0, 2.2, 0), 0.0, 1.25, 10.0)
		"cierra":
			ab = 1.0 - clampf(t / 0.9, 0.0, 1.0)
			var u := maxf(t - 1.3, 0.0)
			x += minf(u * u * 1.6, LEJOS)
			if u > 0.0:
				_cuerpo.collision_layer = 0
				torre.tablados = []
				if _son.stream != _rueda or not _son.playing:
					_rodar(2.0)
				_son.pitch_scale = clampf(0.7 + u * 0.1, 0.7, 1.2)
				_atropellar(u > 0.4)
		_:
			tren.visible = false
	if estado == "cerrada":
		tren.visible = false
	tren.position.x = x
	for h in _hojas:
		h[0].position.x = h[1] + h[2] * (0.84 * ab if h[3] else 0.0)
		h[0].position.z = 2.0 + (0.05 if ab > 0.02 and h[3] else 0.0)

var _rueda: AudioStream
func _rodar(vol: float) -> void:
	if _rueda == null and ResourceLoader.exists("res://assets/sonidos/amb_tren.ogg"):
		_rueda = load("res://assets/sonidos/amb_tren.ogg")
		_rueda.set("loop", true)
	_son.stream = _rueda
	_son.volume_db = vol
	_son.play()

func _atropellar(corre: bool) -> void:
	if not corre or not tren.visible:
		return
	for b in inc.gente:
		if not b.vivo or b.afuera or b == inc.yo and inc.salidas.viaja != null:
			continue
		var l := _en_tren(b.pos())
		if absf(l.x) < 24.0 and absf(l.z) < 2.1 and l.y > -2.2 and l.y < 1.0:
			b.a.take_damage({"type": "blast", "damage": 900.0, "zone": "torso", "dir": tren.global_transform.basis.x, "point": b.pos() + Vector3.UP, "shooter": null})
