extends Node3D
## EL TÚNEL (TREN DE CARGA): el tren está quieto y la pared pasa. Un tubo de 16 caras alrededor de todo el tren con una sola imagen borrosa que se desplaza (una lectura,
## opaco, sin luces) y el ruido de las ruedas. Las lámparas de la pared barren de luz los vagones: eso lo hace el shader TREN de mapa_horneado.gd, con la misma velocidad y el
## mismo paso (24 m). Lo arma mapa_horneado con `tunel` del mapa: {vel, x0, x1, ruedas: [x…]}. Sin class_name (paquete de código).

const PARED := """shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D img : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tono = vec3(1.0);
uniform float vel = 22.0;
varying float x;
void vertex() { x = VERTEX.x; }
void fragment() {
	float lejos = clamp(-VERTEX.z / 90.0, 0.0, 1.0);
	ALBEDO = mix(texture(img, vec2((x + TIME * vel) / 24.0, UV.y)).rgb, vec3(0.012, 0.012, 0.016), lejos * lejos) * tono;
}"""
const RADIO := 8.6
const CENTRO := 2.0                    ## altura del centro del tubo
const VIA := -1.6                      ## altura del piso del túnel
const LADOS := 16

var _mat: ShaderMaterial

func armar(mapa, t: Dictionary) -> void:
	name = "Tunel"
	var ruta: String = mapa.dir_de(mapa.id_mapa) + "h/tunel.webp"
	if ResourceLoader.exists(ruta):
		_mat = ShaderMaterial.new()
		_mat.shader = mapa._shader(PARED)
		_mat.set_shader_parameter("img", load(ruta))
		_mat.set_shader_parameter("vel", float(t.vel))
		_mat.render_priority = 90                                     # casi último de lo opaco: sólo lo que quedó sin tapar
		var mi := MeshInstance3D.new()
		mi.name = "Pared"
		mi.mesh = _tubo(float(t.x0) - 130.0, float(t.x1) + 130.0)
		mi.material_override = _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	var r := "res://assets/sonidos/amb_tren.ogg"
	if ResourceLoader.exists(r):
		var s = load(r)
		if s is AudioStreamOggVorbis:
			s.loop = true
		for q in t.get("ruedas", []):
			var p := AudioStreamPlayer3D.new()
			p.bus = "Ambiente"
			p.stream = s
			p.volume_db = -15.0
			p.max_db = -15.0
			p.unit_size = 16.0
			p.attenuation_filter_cutoff_hz = 20500.0
			p.position = Vector3(float(q), -0.8, 0.0)
			add_child(p)
			p.play(randf() * s.get_length())                            # que no suenen todas a la vez

func _tubo(x0: float, x1: float) -> ArrayMesh:
	var a0 := asin((VIA - CENTRO) / RADIO)
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var pone := func(z0: float, y0: float, u0: float, z1: float, y1: float, u1: float) -> void:
		for q in [[x0, z0, y0, u0], [x1, z0, y0, u0], [x1, z1, y1, u1], [x0, z0, y0, u0], [x1, z1, y1, u1], [x0, z1, y1, u1]]:
			v.append(Vector3(q[0], q[2], q[1]))
			uv.append(Vector2(0.0, 1.0 - float(q[3])))
	for k in LADOS:
		var t0 := float(k) / LADOS
		var t1 := float(k + 1) / LADOS
		var a := a0 + (PI - 2.0 * a0) * t0
		var b := a0 + (PI - 2.0 * a0) * t1
		pone.call(cos(a) * RADIO, CENTRO + sin(a) * RADIO, 1.0 - absf(2.0 * t0 - 1.0), cos(b) * RADIO, CENTRO + sin(b) * RADIO, 1.0 - absf(2.0 * t1 - 1.0))
	pone.call(-cos(a0) * RADIO, VIA, 0.02, cos(a0) * RADIO, VIA, 0.02)      # el piso, oscuro
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

## Mira nocturna o térmica: el mismo cambio de color que el mapa.
func tono(c: Color) -> void:
	if _mat != null:
		_mat.set_shader_parameter("tono", Vector3(c.r, c.g, c.b))
