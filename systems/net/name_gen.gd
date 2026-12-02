class_name NameGen
extends RefCounted
## Apodos aleatorios con aspecto de jugador (mezcla de estilos: palabra + número, dos palabras, con punto o guion bajo, en minúsculas…).
## Con la misma semilla salen siempre los mismos: todos los de una sala ven los mismos apodos en los mismos puestos.

const A := ["Lobo", "Sombra", "Rayo", "Cuervo", "Zorro", "Titan", "Pibe", "Chino", "Gato", "Halcon", "Viper", "Ghost", "Nova", "Blaze", "Falco",
	"Kraken", "Dark", "Storm", "Flaco", "Negro", "Rojo", "Hielo", "Fuego", "Vikingo", "Samurai", "Cobra", "Tigre", "Bruno", "Santi", "Nico",
	"Tomi", "Facu", "Mati", "Lucho", "Colo", "Gordo", "Pablo", "Rafa", "Juan", "Fran", "Leo", "Ale", "Dani", "Maxi", "Joaco", "Cami", "Vale"]
const B := ["Gamer", "Pro", "Sniper", "Killer", "Hunter", "Rider", "Master", "Warrior", "Boss", "King", "Tirador", "Cazador", "Fantasma", "Soldado",
	"Operador", "Guerrero", "Jefe", "Crack", "Loco", "Bravo", "Rápido", "Fiel", "Cero", "FPS", "TV", "Yt", "Oficial", "Real"]
const W := ["krav", "nox", "zeta", "orion", "vega", "atlas", "rex", "ares", "juno", "hex", "onix", "kira", "luna", "max", "drako", "sky", "iron"]

static func one(rng: RandomNumberGenerator) -> String:
	var style := rng.randi() % 7
	var a: String = A[rng.randi() % A.size()]
	var b: String = B[rng.randi() % B.size()]
	var w: String = W[rng.randi() % W.size()]
	var n := rng.randi() % 100
	var yr := 90 + rng.randi() % 15
	match style:
		0: return "%s%d" % [a, n]
		1: return "%s_%s" % [a, b]
		2: return "%s.%s" % [a.to_lower(), w]
		3: return "x%s%s" % [a, str(yr % 100).pad_zeros(2)]
		4: return "%s%s" % [w, str(rng.randi() % 1000)]
		5: return "%s_%d" % [a, yr + 1900 if rng.randf() < 0.5 else n]
		_: return "%s%s" % [a, b]

## `count` apodos distintos (hasta 20 letras, como los reales) y que no choquen con los de `taken`.
static func batch(rng: RandomNumberGenerator, count: int, taken: Array = []) -> Array:
	var out: Array = []
	var guard := 0
	while out.size() < count and guard < count * 40:
		guard += 1
		var n := one(rng).left(20)
		if n.length() >= 3 and not out.has(n) and not taken.has(n):
			out.append(n)
	return out
