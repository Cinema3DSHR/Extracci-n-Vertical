class_name ExploreConfig
extends RefCounted
## Configuración del modo explorable (1.ª y 3.ª persona). Se guarda en user://explore_cfg.json y se aplica en vivo.

const PATH := "user://explore_cfg.json"
static var d := {
	"sens": 1.0,            ## sensibilidad de la mira (0,4–2,5)
	"invert_y": false,
	"fov": 75.0,            ## campo de visión en primera persona
	"scale": 1.0,           ## resolución 3D (0,5–1,0): bajar mejora los FPS
	"lines": true,          ## contornos y aristas dibujados
	"far": 80.0,            ## distancia de dibujo (m)
	"fps": true,            ## mostrar FPS
	"vol": 1.0,             ## volumen general
	"ui_scale": 1.0,        ## tamaño de los botones
	"ui_alpha": 0.55,       ## opacidad de los botones
	"auto_doors": true,
	"third": false,         ## empezar en tercera persona
}
static var _loaded := false

static func load_cfg() -> void:
	if _loaded:
		return
	_loaded = true
	if FileAccess.file_exists(PATH):
		var j = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if j is Dictionary:
			for k in j:
				if d.has(k):
					d[k] = j[k]

static func save_cfg() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))

static func get_v(k: String) -> Variant:
	load_cfg()
	return d[k]

## Aplica lo que afecta al motor (resolución, líneas, volumen, distancia de dibujo).
static func apply(vp: Viewport) -> void:
	load_cfg()
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = clampf(float(d.scale), 0.4, 1.0)
	RenderingServer.global_shader_parameter_set("tech_line_k", 1.0 if bool(d.lines) else 0.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(clampf(float(d.vol), 0.0, 1.0)))
	var cam := vp.get_camera_3d()
	if cam:
		cam.far = float(d.far)
