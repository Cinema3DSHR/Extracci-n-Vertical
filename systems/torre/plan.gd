extends RefCounted
## PLANO de una torre Nightfall: qué módulos van en cada piso. Con la misma semilla sale siempre el mismo edificio (sirve para jugar en línea después);
## con otra, otro. Piso 0 = estacionamiento y búnker; 1 … n = plantas (núcleo + ala oeste + ala este); n + 1 = azotea con el helipuerto.
## Reglas: las alas no se repiten en el mismo piso ni en el de al lado; abajo lo de servicio, en el medio oficinas y viviendas, arriba lo caro;
## un banco con bóveda y una presidencia seguros. Sin class_name (paquete de código).

const NUCLEOS := ["nucleo_a", "nucleo_b", "nucleo_c"]
## ala → [altura preferida 0 (abajo) … 1 (arriba), peso]
const ALAS := {"deposito": [0.05, 1.0], "obra": [0.3, 0.8], "club": [0.15, 0.7], "clinica": [0.35, 1.0], "oficinas": [0.5, 1.3], "deptos": [0.6, 1.2],
	"hotel": [0.7, 1.2], "datos": [0.45, 0.9], "banco": [0.25, 0.45], "presidencia": [1.0, 0.6]}

## Contratos según el nivel del jugador: [nivel que pide, plantas, bots, minutos, multiplicador del botín, nombre].
const CONTRATOS := [
	[1, 4, 7, 12, 1.0, "RECONOCIMIENTO"], [5, 8, 10, 16, 1.25, "INCURSIÓN"], [10, 12, 13, 20, 1.5, "ASALTO"],
	[15, 18, 15, 24, 1.8, "TORRE MEDIA"], [20, 24, 17, 28, 2.1, "TORRE ALTA"], [25, 30, 18, 34, 2.5, "NIGHTFALL TOTAL"]]
## Los de MERIDIANO (el mapa único, docs/MERIDIANO.md): siempre el edificio entero; cambia cuánta gente hay, el tiempo y lo que vale lo que se junta.
const PISOS_MUNDO := 29
const MERIDIANO := [
	[1, 29, 9, 22, 1.0, "RECONOCIMIENTO"], [5, 29, 11, 24, 1.25, "INCURSIÓN"], [10, 29, 13, 26, 1.5, "ASALTO"],
	[15, 29, 15, 28, 1.8, "TURNO NOCHE"], [20, 29, 17, 31, 2.1, "CERCO"], [25, 29, 18, 34, 2.5, "MERIDIANO TOTAL"]]

## Qué tan alto es un contrato, 0 … 5.
static func grado(c: Array) -> int:
	var i := maxi(CONTRATOS.find(c), MERIDIANO.find(c))
	return i if i >= 0 else 3

## Lista de pisos: [{mods: [[módulo, girado], …], n: nombre}, …]
static func planear(plantas: int, semilla: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	var pisos := [{"mods": [["base", false]], "n": "ESTACIONAMIENTO"}]
	var banco := rng.randi_range(1, maxi(plantas / 2, 1))
	var antes := []
	for k in range(1, plantas + 1):
		var alt := float(k - 1) / maxf(plantas - 1, 1)
		var par := []
		for lado in 2:
			if lado == 0 and k == banco:
				par.append("banco")
			elif lado == 1 and k == plantas:
				par.append("presidencia")
			else:
				par.append(_ala(rng, alt, antes + par, k))
		if rng.randf() < 0.5:
			par.reverse()
		antes = par.duplicate()
		var nu: String = NUCLEOS[rng.randi() % 3]
		if par.has("obra") or par.has("deposito"):
			nu = "nucleo_c"
		elif par.has("presidencia") or par.has("hotel"):
			nu = "nucleo_a"
		pisos.append({"mods": [[nu, false], [par[0], true], [par[1], false]], "n": "PISO %d" % k})
	pisos.append({"mods": [["azotea", false]], "n": "AZOTEA"})
	return pisos

static func _ala(rng: RandomNumberGenerator, alt: float, no: Array, k: int) -> String:
	var total := 0.0
	var l := []
	for a in ALAS:
		if a in no or (a == "presidencia" and alt < 0.8) or (a == "banco" and k < 9):
			continue
		var p: float = ALAS[a][1] * exp(-pow((alt - ALAS[a][0]) / 0.42, 2.0)) + 0.04
		l.append([a, p])
		total += p
	var x := rng.randf() * total
	for q in l:
		x -= q[1]
		if x <= 0.0:
			return q[0]
	return l[-1][0]

static func modulos(pisos: Array) -> Array:
	var r := []
	for p in pisos:
		for m in p.mods:
			if not m[0] in r:
				r.append(m[0])
	return r

## Contrato más alto que puede tomar ese nivel.
static func hasta(nivel: int) -> int:
	var i := 0
	for k in CONTRATOS.size():
		if nivel >= CONTRATOS[k][0]:
			i = k
	return i
