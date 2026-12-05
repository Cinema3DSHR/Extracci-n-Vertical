class_name BotLevel
extends RefCounted
## Nivel de los rivales controlados por la IA (1 a 10). Sale del nivel del jugador y de su destreza reciente (Progression), así cada
## uno se enfrenta a rivales parecidos a su nivel. Cambia reflejos, puntería, vista, oído, vida, ganas de saquear y si recorren el mapa.

const MAX := 10

## (Fórmula vieja, se conserva para comparar en las pruebas: +1 por extracción y +1 cada 3 partidas.)
static func level_for(raids: int, extractions: int) -> int:
	return clampi(1 + extractions + raids / 3, 1, MAX)

## Nivel de los rivales para la próxima partida: sale del nivel del jugador y de su destreza reciente (Progression.bot_level).
static func current() -> int:
	return Progression.bot_level()

## Parámetros del nivel (0 = nivel 1, 1 = nivel 10). Se muestran en docs/IA_ENEMIGOS.md.
static func params(level: int) -> Dictionary:
	var t := clampf(float(level - 1) / float(MAX - 1), 0.0, 1.0)
	return {
		"reaction": lerpf(0.85, 0.28, t),          # s desde que te ve hasta que dispara
		"err0": lerpf(0.55, 0.22, t),              # error de puntería al verte
		"err1": lerpf(0.12, 0.03, t),              # error de puntería tras 3 s siguiéndote
		"sight": lerpf(12.0, 20.0, t),             # alcance de vista (m)
		"hear": lerpf(0.18, 0.03, t),              # umbral de ruido que lo alerta (menor = más fino)
		"health": lerpf(0.8, 1.3, t),              # multiplicador de vida
		"greed": lerpf(0.3, 0.9, t),               # probabilidad de ir a saquear en vez de patrullar
		"roam": level >= 2,                          # sube y baja de piso buscando botín
		"burst": lerpf(1.3, 0.6, t),               # multiplicador de pausa entre ráfagas
	}

static func apply_one(a: Actor, level: int) -> void:
	var p := params(level)
	a.max_health *= float(p.health)
	a.health = a.max_health
	for c in a.get_children():
		if c is BotBrain:
			(c as BotBrain).set_skill(level, p)

static func apply_all(list: Array, level: int) -> void:
	for a in list:
		if is_instance_valid(a):
			apply_one(a, level)
