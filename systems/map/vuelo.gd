extends Node3D
## EN VUELO (mapa del avión): el mar de nubes que corre hacia la cola, el ruido de los motores, el viento de la rampa y los crujidos del casco.
## Las nubes son una sola placa opaca con una textura que se desplaza (dos lecturas, sin luces ni transparencias): sólo se pinta lo que se ve por la rampa. El cielo de
## arriba es la foto de siempre (mapa_horneado._build_sky). Lo arma mapa_horneado con `vuelo` del mapa. Sin class_name (paquete de código).

const NUBES := """shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D img : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 horizonte : source_color = vec3(0.747, 0.805, 0.881);
uniform float vel = 26.0;
uniform float radio = 380.0;
varying vec2 p;
void vertex() { p = VERTEX.xz; }
void fragment() {
	vec2 q = p + vec2(TIME * vel, 0.0);
	vec3 c = texture(img, q / 210.0).rgb;
	float lejos = length(p) / radio;
	ALBEDO = mix(c, horizonte, smoothstep(0.35, 0.96, lejos));
}"""
const SONIDOS := "res://assets/sonidos/"

var _cruje: AudioStreamPlayer3D
var _t := 12.0

func armar(mapa, v: Dictionary) -> void:
	name = "Vuelo"
	var ruta: String = mapa.dir_de(mapa.id_mapa) + "h/nubes.webp"
	if ResourceLoader.exists(ruta):
		var r: float = mapa.alcance * 0.9
		var malla := CylinderMesh.new()                               # un disco: 64 lados y nada más
		malla.top_radius = r
		malla.bottom_radius = r
		malla.height = 0.01                                          # con 0 Godot no puede calcular las normales y avisa
		malla.radial_segments = 48
		malla.rings = 0
		malla.cap_bottom = false
		var m := ShaderMaterial.new()
		m.shader = mapa._shader(NUBES)
		m.set_shader_parameter("img", load(ruta))
		m.set_shader_parameter("vel", float(v.get("vel", 26.0)))
		m.set_shader_parameter("radio", r)
		m.render_priority = 90                                       # casi último de lo opaco: sólo lo que quedó sin tapar
		var mi := MeshInstance3D.new()
		mi.name = "Nubes"
		mi.mesh = malla
		mi.material_override = m
		mi.position.y = float(v.get("y", -70.0))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	for q in v.get("motores", []):
		_fuente("avion_motores", q, -13.0, 22.0, true)
	if v.has("viento"):
		_fuente("avion_viento", v.viento, -7.0, 9.0, true)
	_cruje = _fuente("avion_cruje", [0.0, 5.0, 0.0], -14.0, 12.0, false)

func _fuente(id: String, donde: Array, db: float, tam: float, siempre: bool) -> AudioStreamPlayer3D:
	var r := SONIDOS + id + ".ogg"
	if not ResourceLoader.exists(r):
		return null
	var s = load(r)
	if s is AudioStreamOggVorbis:
		s.loop = siempre
	var p := AudioStreamPlayer3D.new()
	p.name = id
	p.bus = "Ambiente"
	p.stream = s
	p.volume_db = db
	p.unit_size = tam
	p.max_db = db
	p.attenuation_filter_cutoff_hz = 20500.0
	p.position = Vector3(float(donde[0]), float(donde[1]), float(donde[2]))
	add_child(p)
	if siempre:
		p.play()
	return p

func _process(dt: float) -> void:
	_t -= dt
	if _t <= 0.0 and _cruje != null:                                 # el casco trabaja: cada tanto, en cualquier parte
		_t = randf_range(16.0, 34.0)
		_cruje.position.x = randf_range(-22.0, 22.0)
		_cruje.pitch_scale = randf_range(0.88, 1.08)
		_cruje.play()
