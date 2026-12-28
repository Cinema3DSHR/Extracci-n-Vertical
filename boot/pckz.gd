extends RefCounted
## Abre los paquetes que viajan comprimidos (tools/comprimir_pck.py: EVZ1, tramos de 16 MB con Zstandard): las texturas bajan a menos de la mitad y en el teléfono
## quedan iguales. Lo usan el lanzador (boot.gd) y los mapas que se bajan desde el menú (systems/core/paquetes.gd), siempre en otro hilo.
const MAL := "El archivo llegó mal y se descartó. Tocá para bajarlo otra vez."
const LLENO := "No hay lugar en el teléfono"

## Verifica lo bajado en `ruta` y, si `p` (la ficha del manifiesto) trae «abierto», lo abre en su lugar. Devuelve el problema, o "". `avance`: recibe de 0 a 1.
static func abrir(ruta: String, p: Dictionary, avance := Callable()) -> String:
	if str(p.get("sha256", "")) != "" and FileAccess.get_sha256(ruta) != str(p.sha256):
		return MAL
	if not p.has("abierto"):
		return ""
	var f := FileAccess.open(ruta, FileAccess.READ)
	if f == null or f.get_buffer(4).get_string_from_ascii() != "EVZ1":
		return MAL
	var o := FileAccess.open(ruta + "2", FileAccess.WRITE)
	if o == null:
		return LLENO
	var t := PackedInt64Array()
	for i in f.get_32() * 2:
		t.append(f.get_32())
	for i in t.size() / 2:
		o.store_buffer(f.get_buffer(t[i * 2 + 1]).decompress(t[i * 2], FileAccess.COMPRESSION_ZSTD))
		if o.get_error() != OK:
			o.close()
			DirAccess.remove_absolute(ruta + "2")
			return LLENO
		if avance.is_valid():
			avance.call_deferred(float(i + 1) / (t.size() / 2))
	f.close()
	o.close()
	if FileAccess.get_sha256(ruta + "2") != str(p.abierto.sha256):
		DirAccess.remove_absolute(ruta + "2")
		return MAL
	DirAccess.remove_absolute(ruta)
	DirAccess.rename_absolute(ruta + "2", ruta)
	return ""
