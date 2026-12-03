class_name InterestGrid
extends RefCounted
## Tiempo real por CUADRANTES (lógica pura, sin red). El mapa se divide en celdas de CELL_W metros por piso; cada jugador sólo
## escucha su celda y las vecinas, y sólo manda posición rápida cuando hay alguien cerca. Lejos: un latido lento.
##
##   · LEJOS  (a 3 celdas o más): sólo un latido lento por el canal global (cada 20 s; 40 s quieto). Sirve para saber quién hay en la sala.
##   · MEDIO  (a 2 celdas): latido por el canal de latidos de su celda (cada 4 s; 8 s quieto); lo escuchan los de hasta 2 celdas.
##     Con eso cada uno sabe quién se está acercando y cuándo conviene mandar posición rápida.
##   · CERCA  (a 1 celda o menos): posición por el canal rápido de su celda a 5 por segundo (1 por segundo quieto), sólo si hay alguien a ≤ 2 celdas.
##   · Los ruidos fuertes (disparos, explosiones) son eventos sueltos por el canal global; los pasos NO se mandan: se derivan de la
##     posición recibida en el que escucha (RemoteGhost).
## Mensajes compactos (posición en pasos de 5 cm, velocidad en décimas) para gastar pocos bytes y pocos mensajes.

const CELL_W := 12.0
const GLOBAL_HB_MOVING := 20.0
const GLOBAL_HB_IDLE := 40.0
const HEARTBEAT_MOVING := 4.0      ## latido de celda (lo oyen los de hasta HB_RING celdas)
const HEARTBEAT_IDLE := 8.0
const POS_PERIOD_NEAR := 0.2
const POS_PERIOD_IDLE := 3.0        ## quieto: un aviso cada 3 s (los pasos se calculan del movimiento, quieto no suena nada)
const POS_BUDGET := 40.0            ## entregas por segundo que se reparten entre los que están cerca (con k cerca: 40 / (k·(k+1)) mensajes por s, entre 1 y 5)
const POS_HZ_MAX := 5.0
const POS_HZ_MIN := 1.0
const SUBSCRIBE_RING := 1           ## posición rápida: celdas vecinas a las que se escucha (misma fila ±1, piso ±1)
const HB_RING := 2                  ## latidos de celda: se escuchan hasta 2 columnas a cada lado (y el piso de arriba y de abajo)
const PUBLISH_RING := 2             ## si alguien está a esta distancia o menos, se manda posición rápida
const STALE_SECONDS := 20.0
const FAR_STALE_SECONDS := 30.0
const MOVE_EPS := 0.12              ## metros: menos que esto cuenta como quieto
const NOISE_EVENT_MIN := 17.0       ## radio de ruido desde el que se manda un evento (pasos ≤ 16: no se mandan)

enum Tier { NEAR, APPROACH, FAR }

## Celda (piso, columna) de una posición del mundo.
static func cell_of(pos: Vector3, floor_h: float, cols: int, floors: int) -> Vector2i:
	return Vector2i(clampi(int(floor(pos.y / floor_h + 0.1)), 0, maxi(floors - 1, 0)), clampi(int(floor(pos.x / CELL_W)), 0, maxi(cols - 1, 0)))

static func key(c: Vector2i) -> String:
	return "%d_%d" % [c.x, c.y]

## Distancia entre celdas: columnas de diferencia, y cada piso de diferencia cuenta doble (el sonido sube mal).
static func dist(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.y - b.y), absi(a.x - b.x) * 2) if a.x != b.x or a.y != b.y else 0

static func tier_of(a: Vector2i, b: Vector2i) -> int:
	var d := dist(a, b)
	if d <= SUBSCRIBE_RING:
		return Tier.NEAR
	if d <= PUBLISH_RING:
		return Tier.APPROACH
	return Tier.FAR

## Celdas a las que se escucha: la propia y las vecinas hasta `ring` columnas (y el mismo cuadrante un piso arriba y abajo).
static func listen_cells(c: Vector2i, cols: int, floors: int, ring := 1) -> Array[Vector2i]:
	var out: Array[Vector2i] = [c]
	for step in range(1, ring + 1):
		for dc in [-step, step]:
			if c.y + dc >= 0 and c.y + dc < cols:
				out.append(Vector2i(c.x, c.y + dc))
	for df in [-1, 1]:
		if c.x + df >= 0 and c.x + df < floors:
			out.append(Vector2i(c.x + df, c.y))
	return out

## ¿Hay que mandar posición rápida? (alguien conocido está en tu celda, en una vecina o a un paso más)
static func publish_fast(mine: Vector2i, others: Array) -> bool:
	for o in others:
		if dist(mine, o as Vector2i) <= PUBLISH_RING:
			return true
	return false

## Cada cuánto se manda el latido global.
static func heartbeat_period(moving: bool) -> float:
	return HEARTBEAT_MOVING if moving else HEARTBEAT_IDLE

static func global_period(moving: bool) -> float:
	return GLOBAL_HB_MOVING if moving else GLOBAL_HB_IDLE

## Ritmo adaptativo: cada mensaje lo reciben todos los cercanos, así que con más gente se manda menos seguido (el movimiento se interpola igual).
static func pos_period(moving: bool, near := 1) -> float:
	if not moving:
		return POS_PERIOD_IDLE
	var k := float(maxi(near, 1))
	return 1.0 / clampf(POS_BUDGET / (k * (k + 1.0)), POS_HZ_MIN, POS_HZ_MAX)

## Cuántos conocidos hay lo bastante cerca como para mandarles posición rápida.
static func near_count(mine: Vector2i, others: Array) -> int:
	var n := 0
	for o in others:
		if dist(mine, o as Vector2i) <= PUBLISH_RING:
			n += 1
	return n

# ---------------------------------------------------------------- mensajes compactos
## {i: id corto, x, y en pasos de 5 cm, v: velocidad horizontal en décimas, s: banderas (1 agachado · 2 en el aire · 4 escalera), f: mira ±1}
static func pack(id: String, pos: Vector3, vel_x: float, flags: int, facing: float) -> Dictionary:
	return {"i": id.left(8), "x": int(round(pos.x * 20.0)), "y": int(round(pos.y * 20.0)), "v": int(round(vel_x * 10.0)), "s": flags, "f": 1 if facing >= 0.0 else -1}

static func unpack(d: Dictionary) -> Dictionary:
	return {"id": str(d.get("i", "")), "name": str(d.get("n", "")), "pos": Vector3(float(d.get("x", 0)) / 20.0, float(d.get("y", 0)) / 20.0, 0.0), "vel": float(d.get("v", 0)) / 10.0,
		"flags": int(d.get("s", 0)), "facing": float(d.get("f", 1))}

## Con el apodo (sólo en el saludo y en el latido global lento: no hace falta en cada mensaje).
static func pack_named(id: String, name: String, pos: Vector3, vel_x: float, flags: int, facing: float) -> Dictionary:
	var d := pack(id, pos, vel_x, flags, facing)
	d["n"] = name.left(20)
	return d

## Evento de ruido fuerte: {i, x, y, r (radio en metros), k (tipo)}.
static func pack_noise(id: String, pos: Vector3, radius: float) -> Dictionary:
	return {"i": id.left(8), "x": int(round(pos.x * 20.0)), "y": int(round(pos.y * 20.0)), "r": int(round(radius))}

## Qué sonido de disparo corresponde a un radio de ruido.
static func shot_sound(radius: float) -> String:
	if radius >= 70.0:
		return "bv_sniper_shot"
	if radius >= 50.0:
		return "bv_dmr_shot"
	if radius >= 30.0:
		return "bv_rifle_shot"
	return "bv_pistol_shot"

static func channel_global(map: String, room: int) -> String:
	return "g:%s:%d" % [map, room]

static func channel_cell(map: String, room: int, c: Vector2i) -> String:
	return "c:%s:%d:%s" % [map, room, key(c)]

## Canal de latidos de una celda (se escucha a más distancia que el rápido).
static func channel_beat(map: String, room: int, c: Vector2i) -> String:
	return "h:%s:%d:%s" % [map, room, key(c)]
