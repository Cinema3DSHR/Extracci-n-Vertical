extends RefCounted
## DIBUJAR SÓLO LO QUE SE PUEDE VER en los mapas prerenderizados de partidas rápidas. Son mapas quietos: qué piezas se ven desde cada lugar no cambia nunca, así
## que ya viene calculado (tools/mapas/ver_rapidas.py, archivo h/ve<variante>[_<tamaño>].bin) y acá sólo se consulta: la cámara está en tal celda → esta lista.
## Mientras la cámara no cambia de celda no cuesta nada; al cambiar, se prende y se apaga sólo lo que cambió. En un lugar sin calcular se dibuja todo.
## (La torre se arma distinta en cada partida: ahí se resuelve en el momento, systems/torre/torre_visibles.gd.) Sin class_name.

var piezas: Array = []               ## GeometryInstance3D (o null) en el orden del archivo
var celda := -2                      ## la última (−1 = afuera)
var lista := -1                      ## lista vigente (0 = todo)
var _o := Vector3.ZERO
var _c := Vector3.ONE
var _d := Vector3i.ZERO
var _i := PackedByteArray()          ## por celda, uint16: qué lista (0 = sin calcular)
var _j := PackedByteArray()          ## las listas, un bit por pieza
var _n := 0                          ## bytes por lista

## `padre`: el mapa ya armado; las piezas se buscan por nombre. false = no hay archivo (se sigue dibujando todo).
func cargar(ruta: String, padre: Node) -> bool:
	var f := FileAccess.open(ruta, FileAccess.READ)
	if f == null:
		return false
	var n := f.get_32()
	var raw := f.get_buffer(f.get_length() - 4).decompress(n, FileAccess.COMPRESSION_GZIP)
	if raw.size() != n:
		return false
	var h := raw.decode_u32(0)
	var cab = JSON.parse_string(raw.slice(4, 4 + h).get_string_from_utf8())
	if not (cab is Dictionary):
		return false
	_o = Vector3(cab.o[0], cab.o[1], cab.o[2])
	_c = Vector3(cab.c[0], cab.c[1], cab.c[2])
	_d = Vector3i(cab.d[0], cab.d[1], cab.d[2])
	var g := _d.x * _d.y * _d.z * 2
	_i = raw.slice(4 + h, 4 + h + g)
	_j = raw.slice(4 + h + g)
	_n = ceili(cab.n.size() / 8.0)
	piezas.clear()
	for k in cab.n:
		piezas.append(padre.find_child(str(k), true, false))
	return _j.size() == _n * int(cab.j)

func _celda(p: Vector3) -> int:
	var q := Vector3i(((p - _o) / _c).floor())
	if q.x < 0 or q.y < 0 or q.z < 0 or q.x >= _d.x or q.y >= _d.y or q.z >= _d.z:
		return -1
	return q.x + _d.x * (q.y + _d.y * q.z)

## Por cuadro, con la cámara ya puesta en su lugar. true = cambió la lista.
func mirar(p: Vector3) -> bool:
	var c := _celda(p)
	if c == celda:
		return false
	celda = c
	var antes := lista
	_poner(_i.decode_u16(c * 2) if c >= 0 else 0)
	return lista != antes

func todo() -> void:
	celda = -2
	_poner(0)

func _poner(l: int) -> void:
	if l == lista:
		return
	lista = l
	var b := (l - 1) * _n
	for k in piezas.size():
		var x = piezas[k]
		if x != null:
			var ver: bool = l == 0 or (_j[b + (k >> 3)] >> (k & 7)) & 1 == 1
			if x.visible != ver:
				x.visible = ver

## Cuántas piezas se dibujan ahora (pruebas).
func cuantas() -> int:
	return piezas.filter(func(x): return x != null and x.visible).size()
