extends RefCounted
## HABILIDADES DEL OPERADOR (dueño 27/12/2026: «el árbol de habilidades… hasta 10 mejoras por habilidad, difíciles de subir»). Cuatro ramas de cuatro, diez pasos
## cada una. Se pagan con PUNTOS DE HABILIDAD, que se ganan al subir de nivel (`puntos`): la experiencia no se gasta nunca. Cada paso pide además un nivel de operador. Nada suma vida ni
## daño: se apunta antes, se mueve mejor, se oye más. Valen igual en la extracción y en las partidas rápidas, y los rivales tienen las mismas.
##   Se guarda en Profile.selected["habilidades"] = {id: paso}.
## Todo lo que una habilidad o una especialidad (especialidades.gd) le cambia a un operador está en un solo objeto, `Efecto` (c90_actor › mej): el jugador y los
## bots pasan por las mismas cuentas. Sin class_name (paquete de código).

const TOPE := 10
const CUESTA := [1, 1, 1, 2, 2, 2, 3, 3, 3, 4]          ## puntos de cada paso (22 una entera)
const PASADO := 1500                                    ## con el nivel al máximo, un punto más cada tanta experiencia
const PIDE := [1, 2, 4, 6, 9, 12, 16, 20, 25, 30]        ## nivel de operador para cada paso
const ABRE := 3                                         ## paso de la anterior de la rama que abre la siguiente

const RAMAS := [
	{"id": "tiro", "n": "PUNTERÍA", "ic": "apuntar", "l": ["mira", "punteria", "control", "frio"]},
	{"id": "manos", "n": "MANOS", "ic": "recargar", "l": ["recarga", "cambio", "hombro", "manos"]},
	{"id": "piernas", "n": "MOVIMIENTO", "ic": "rayo", "l": ["paso_mira", "agachado", "fondo", "carga"]},
	{"id": "sentidos", "n": "SENTIDOS", "ic": "vista", "l": ["oido", "sigilo", "perfil", "aguante"]}]

## n nombre · t qué mejora · u cuánto por paso y cómo se dice
const H := {
	"mira": {"n": "APUNTADO RÁPIDO", "ic": "apuntar", "t": "La mira sube antes al ojo.", "u": [3.5, "%s %% más rápido"]},
	"punteria": {"n": "PUNTERÍA", "ic": "mira", "t": "Los tiros se abren menos, sobre todo en movimiento.", "u": [2.0, "%s %% más juntos"]},
	"control": {"n": "CONTROL DEL ARMA", "ic": "disparo", "t": "El arma patea menos y la ráfaga larga no se va para arriba.", "u": [2.5, "%s %% menos retroceso"]},
	"frio": {"n": "SANGRE FRÍA", "ic": "escudo", "t": "Que te tiren cerca o tirar mucho seguido te saca menos la puntería.", "u": [4.0, "%s %% menos temblor"]},
	"recarga": {"n": "RECARGA", "ic": "recargar", "t": "Cambiás el cargador en menos tiempo.", "u": [2.0, "%s %% menos tiempo"]},
	"cambio": {"n": "CAMBIO DE ARMA", "ic": "cambiar", "t": "Guardás una y sacás la otra más rápido.", "u": [3.0, "%s %% menos tiempo"]},
	"hombro": {"n": "CAMBIO DE HOMBRO", "ic": "hombro", "t": "Pasás el fusil al otro hombro más rápido.", "u": [4.5, "%s %% menos tiempo"]},
	"manos": {"n": "MANOS RÁPIDAS", "ic": "usar", "t": "Revisar un mueble y curarte lleva menos.", "u": [2.5, "%s %% menos tiempo"]},
	"paso_mira": {"n": "PASO APUNTANDO", "ic": "vista", "t": "Caminás más rápido sin bajar la mira.", "u": [3.5, "%s %% más rápido"]},
	"agachado": {"n": "AGACHADO RÁPIDO", "ic": "agachar", "t": "Avanzás más rápido agachado.", "u": [5.0, "%s %% más rápido"]},
	"fondo": {"n": "FONDO FÍSICO", "ic": "rayo", "t": "El pique (el joystick estirado del todo) te dura más. Además corrés un poquito más rápido.", "u": [5.0, "%s %% más de aire"]},
	"carga": {"n": "ESPALDA FUERTE", "ic": "mochila", "t": "El peso de lo que llevás te frena menos.", "u": [4.0, "%s %% menos freno"]},
	"oido": {"n": "OÍDO FINO", "ic": "oido", "t": "Oís pasos y puertas desde más lejos y más claro.", "u": [3.0, "%s %% más lejos"]},
	"sigilo": {"n": "PASO SIGILOSO", "ic": "persona", "t": "Tus pasos suenan menos y se oyen de más cerca.", "u": [4.0, "%s %% menos ruido"]},
	"perfil": {"n": "PERFIL BAJO", "ic": "gente", "t": "A los rivales les cuesta más verte, sobre todo a oscuras.", "u": [2.0, "%s %% menos visible"]},
	"aguante": {"n": "AGUANTE", "ic": "curar", "t": "Sangrás más despacio y un tiro te sacude menos.", "u": [3.0, "%s %% más lento"]}}

static func dice(id: String, n: int) -> String:
	var u: Array = H[id].u
	var x := float(u[0]) * n
	return str(u[1]) % (str(int(x)) if is_equal_approx(x, roundf(x)) else ("%.1f" % x).replace(".", ","))

# ------------------------------------------------------------------------------------------------ las del jugador

static func mias() -> Dictionary:
	var d = Profile.selected.get("habilidades")
	return d if d is Dictionary else {}

static func paso(id: String) -> int:
	return clampi(int(mias().get(id, 0)), 0, TOPE)

static func gastado() -> int:
	var t := 0
	for id in H:
		for i in paso(id):
			t += int(CUESTA[i])
	return t

## Puntos que da llegar al nivel `lv`: 1 hasta el 10, 2 hasta el 20… 5 hasta el 50.
static func premio(lv: int) -> int:
	return 1 + (lv - 1) / 10 if lv > 1 else 0

## Todos los puntos ganados con esa experiencia.
static func puntos(xp: int) -> int:
	var i := Progression.level_info(xp)
	var t := 0
	for lv in range(2, int(i.level) + 1):
		t += premio(lv)
	if int(i.level) >= int(Progression.cfg("xp").max_level):
		t += int(i.into) / PASADO
	return t

static func libre() -> int:
	return maxi(puntos(Profile.xp) - gastado(), 0)

static func en_puntos(n: int) -> String:
	return "%d punto%s" % [n, "" if n == 1 else "s"]

static func _anterior(id: String) -> String:
	for r in RAMAS:
		var i: int = r.l.find(id)
		if i > 0:
			return r.l[i - 1]
	return ""

## Por qué no se puede subir ("" = se puede).
static func falta(id: String) -> String:
	var n := paso(id)
	if n >= TOPE:
		return "AL MÁXIMO"
	var a := _anterior(id)
	if a != "" and paso(a) < ABRE:
		return "Se abre con %s en %d" % [str(H[a].n).capitalize(), ABRE]
	if Progression.level() < int(PIDE[n]):
		return "Pide nivel %d" % int(PIDE[n])
	if libre() < int(CUESTA[n]):
		return "Te falta%s %s" % ["" if int(CUESTA[n]) - libre() == 1 else "n", en_puntos(int(CUESTA[n]) - libre())]
	return ""

static func subir(id: String) -> bool:
	if falta(id) != "":
		return false
	var d := mias().duplicate()
	d[id] = paso(id) + 1
	Profile.selected["habilidades"] = d
	Profile.save()
	Profile.changed.emit()
	return true

## ¿Hay algo para subir ahora? (punto rojo en la portada)
static func hay() -> bool:
	return H.keys().any(func(id): return falta(id) == "")

# ------------------------------------------------------------------------------------------------ lo que cambian

class Efecto extends RefCounted:
	var hab := {}
	var esp := ""                    ## especialidad (especialidades.gd)
	var n := 0                       ## su nivel, 1 … 10 (0 = ninguna)
	var activa := 0.0                ## s que le quedan prendida
	var dura := 1.0
	# ---- habilidades y lo que la especialidad da siempre
	var mira := 1.0                  ## velocidad de la mira
	var spread := 1.0
	var retro := 1.0
	var frio := 1.0
	var recarga := 1.0               ## velocidad
	var cambio := 1.0                ## tiempo
	var hombro := 1.0                ## velocidad
	var manos := 1.0                 ## tiempo de revisar
	var cura := 1.0                  ## tiempo de curarse
	var paso_mira := 0.58
	var agachado := 1.0              ## m/s
	var aire := 1.0                  ## cuánto dura el pique
	var repone := 1.0                ## qué tan rápido vuelve el aire
	var pique := false               ## está corriendo a fondo ahora (c90_actor._cansa)
	var corre := 1.0                 ## velocidad a fondo
	var anda := 1.0                  ## velocidad siempre
	var peso := 1.0                  ## cuánto pesa lo que pesa
	var alcance_oido := 1.0
	var db := 0.0
	var ruido_k := 1.0
	var perfil := 1.0
	var aguante := 1.0
	# ---- lo que la especialidad da mientras está prendida (lo pone especialidades.gd)
	var a_spread := 1.0
	var a_retro := 1.0
	var a_corre := 1.0
	var a_ruido := 1.0
	var a_perfil := 1.0
	var a_oido := 1.0
	var a_peso := 1.0
	var ecos := []                   ## RADAR: [{pos, t, quien}] lo que se movió recién
	var pulso := 0.0
	var usos := 0
	var contado := {}                ## para no pagar dos veces la misma experiencia
	var gano := 0                    ## experiencia de especialidad de esta partida
	var trampas := []

	func _init(h := {}, e := "", ne := 0) -> void:
		hab = h
		esp = e
		n = ne
		var v := func(id: String, x: float) -> float: return x * clampi(int(h.get(id, 0)), 0, 10)
		mira = 1.0 + v.call("mira", 0.035)
		spread = 1.0 - v.call("punteria", 0.02)
		retro = 1.0 - v.call("control", 0.025)
		frio = 1.0 - v.call("frio", 0.04)
		recarga = 1.0 / (1.0 - v.call("recarga", 0.02))
		cambio = 1.0 - v.call("cambio", 0.03)
		hombro = 1.0 / (1.0 - v.call("hombro", 0.045))
		manos = 1.0 - v.call("manos", 0.025)
		cura = manos
		paso_mira = 0.58 * (1.0 + v.call("paso_mira", 0.035))
		agachado = 1.0 + v.call("agachado", 0.05)
		aire = 1.0 + v.call("fondo", 0.05)
		corre = 1.0 + v.call("fondo", 0.004)
		peso = 1.0 - v.call("carga", 0.04)
		alcance_oido = 1.0 + v.call("oido", 0.03)
		db = v.call("oido", 0.3)
		ruido_k = 1.0 - v.call("sigilo", 0.04)
		perfil = 1.0 - v.call("perfil", 0.02)
		aguante = 1.0 - v.call("aguante", 0.03)

	func prendida() -> bool:
		return activa > 0.0
	func apaga() -> void:
		activa = 0.0
		a_spread = 1.0
		a_retro = 1.0
		a_corre = 1.0
		a_ruido = 1.0
		a_perfil = 1.0
		a_oido = 1.0
		a_peso = 1.0
		ecos = []
	## Lo que se oye de sus pasos.
	func ruido() -> float:
		return ruido_k * a_ruido * (1.3 if pique else 1.0)
	## Hasta dónde oye.
	func oye() -> float:
		return alcance_oido * a_oido
	## Cuánto más fuerte le llegan los pasos ajenos.
	func oye_db() -> float:
		return db + (4.0 if a_oido > 1.0 else 0.0)
	## Lo que se nota.
	func nota() -> float:
		return perfil * a_perfil

## Las de un bot de destreza `niv` (1 … 10): a cada uno le toca otra mezcla. Nadie tiene todo al mismo nivel.
static func de_bot(niv: int, rng: RandomNumberGenerator) -> Dictionary:
	var d := {}
	for id in H:
		d[id] = clampi(roundi((niv - 1) * rng.randf_range(0.25, 1.15)), 0, TOPE)
	return d
