extends "res://systems/ai/bot_tactico.gd"
## Un RIVAL de incursión que juega como una persona: entra, revisa muebles, se lleva lo que vale, sube, cambia de arma si encuentra una mejor, se cura, escucha
## pasos y puertas de su piso y de los de al lado, decide si va a ver, si espera en lo oscuro o si se va, y cuando le alcanza lo que juntó sube a la azotea y
## se extrae. Cada uno decide según sus rasgos (rivales.gd) y con azar propio: nunca dos partidas iguales.
## Van solos o en grupos de 2, 3 o 4 con un estilo (escuadra.gd): a saco, tácticos, de emboscada o de saqueo. Antes de pelear miden el riesgo (riesgo.gd):
## aprietan, aguantan o se van; acorralados, pelean igual. En las puertas cortan el pastel. Cada uno entra con equipo de su `grado` (equipado.gd) y se pone lo mejor que encuentra.
## Explora puerta por puerta (salas.gd): se frena en el umbral, mira las esquinas, entra, revisa lo que hay y sigue con el cuarto de al lado. Si pierde a alguien,
## registra los cuartos por donde pudo irse; a veces da la vuelta para aparecer por el otro lado, y en grupo uno aguanta mientras el otro rodea.
## Sigue la misma simulación aunque nadie lo mire: lejos del jugador se mueve con cuentas (lejos()); cerca, con el cuerpo de verdad (tick()).
## Recuerda lo que vio, lo que oyó y lo que le pegaron (memoria.gd): del que ya no ve sólo sabe lo que alcanzó a notar.
## Lo maneja systems/modes/incursion.gd. Sin class_name (paquete de código).

const PZ := preload("res://systems/actor/piezas.gd")
const EQUIPO := preload("res://systems/actor/equipo.gd")
const RIV := preload("res://systems/ai/rivales.gd")
const REJ := preload("res://systems/inventory/rejilla.gd")
const SALAS := preload("res://systems/ai/salas.gd")
const RIESGO := preload("res://systems/ai/riesgo.gd")
const EQ := preload("res://systems/ai/equipado.gd")
const MEM := preload("res://systems/ai/memoria.gd")

var torre
var id := ""                            ## su número en el padrón (padron.gd); "" = sin ficha
var sim_t := -1.0                       ## cuándo le toca, mientras nadie lo ve (agenda de director.gd)
var sim_u := 0.0                        ## hasta cuándo está calculado
var _pienso := 0.0                      ## s desde la última vez que pensó
var perso := "tactico"
var q := {}                             ## rasgos 0 … 1
var esc = null                          ## su grupo (escuadra.gd); el que va solo es un grupo de uno
var guia: bool:                         ## ¿es el que decide?
	get: return esc == null or esc.jefe() == self
var grado := 2                          ## 0 recién empieza … 4 chetado: con qué entró (equipado.gd) y cuánto sabe
var afuera := false                     ## todavía no entró, o ya se fue
var extrajo := false
var entra_t := 0.0
# lo que lleva
var bolsa: Array = []                   ## [[id, n], …]
var lugares := 20                       ## casillas de su mochila
var meds := 2
var gran := 1
var aturd := 0                          ## aturdidoras
var humo := 0                           ## granadas de humo, para irse
var entro := 0.0                        ## cuándo entró
var quiere := 200.0                     ## s que piensa quedarse por lo menos
var meta := 2500                        ## con esto en la mochila se da por satisfecho
# en qué anda
var plan := {}                          ## {t, pos, …}
var _ocup := 0.0                        ## s que le faltan para terminar lo que hace con las manos
var _ocup_fin := Callable()
var _ocup_que := ""
var _mira_a := Vector3.ZERO
var _hechos := 0                        ## muebles revisados en este piso
var _cupo := 3
var _piso_v := -1
var _vistos := {}                       ## muebles que ya descartó
var _decide_t := 0.0                    ## hasta cuándo no vuelve a cambiar de idea por un ruido
var _huye_t := 0.0
var _reac_hecha := false                ## ya decidió qué hacer al perderlo de vista
var _gran_t := 0.0
var _gran_a := Vector3.ZERO
var _viaje := {}                        ## ascensor: {asc, k, fase, t}
var _quieto_t := 0.0
var _asoma := {}                        ## tirar asomándose: {casa, afuera, lado, t, fuera}
var _baja_t := 0.0                      ## agachado hasta
var bajas_vistas := 0
var _vistas := {}                       ## cuartos que ya miró (salas.clave → cuándo)
var _en_sala := -1                      ## en cuál está
var _de_sala := 0                       ## muebles que revisó en este cuarto
var _huia := Vector3.ZERO               ## para dónde iba el que perdió de vista
var _animo := "aprieta"                 ## lo que le dio la cuenta: aprieta · aguanta · huye
var _mide_t := 0.0
var _ojimetro := 0.0                    ## cuánto se equivoca esta persona al medir
var _vida_m := 1.0
var _fija := Vector3.INF                ## a dónde apunta mientras camina (la puerta que corta, su sector)
var _aguarda := 0.0                     ## desde cuándo espera a los suyos
var _sale_t := 0.0                      ## cuándo se va (retirada de a uno)
var _sale_a := Vector3.INF
var _guardia := false                   ## en este cuarto le toca cuidar
var _oj_t := 1.0                        ## mirar de reojo una puerta al pasar
var _oj := Vector3.INF
var mem := MEM.new()                    ## lo que recuerda, sólo suyo
var _oyo := {}                          ## quién tira → hasta cuándo es el mismo ruido (una ráfaga se piensa una vez, no treinta)
var _golpe := false                     ## le pegaron y todavía no reaccionó
var _golpe_a := Vector3.INF             ## de dónde cree que vino
var _golpe_t := -99.0
var _golpe_no := -99.0                  ## hasta cuándo no vuelve a reaccionar: ya está en eso
var _urge_t := -99.0                    ## hasta cuándo no vuelve a cambiar de idea por algo grave

func piso() -> int:
	return torre.piso_en(pos())

func valor() -> int:
	var v := 0
	for it in bolsa:
		v += m.botin.valor_de(it[0]) * int(it[1])
	return v

func ocupados() -> int:
	var n := 0
	for it in bolsa:
		n += _casillas(str(it[0]), int(it[1]))
	return n
static func _casillas(id: String, n: int) -> int:
	var t := REJ.tam(id)
	return t.x * t.y * ceili(float(n) / REJ.apila(id))

func tiene(id: String) -> bool:
	for it in bolsa:
		if it[0] == id:
			return true
	return false

func vida() -> float:
	return a.health / maxf(a.max_health, 1.0)

func reiniciar() -> void:
	super.reiniciar()
	plan = {}
	_soltar_manos()
	_viaje = {}
	_huye_t = 0.0
	_asoma = {}
	_vistas = {}
	_vistos = {}
	_piso_v = -1
	_en_sala = -1
	_animo = "aprieta"
	_mide_t = 0.0
	_sale_t = 0.0
	_aguarda = 0.0
	_fija = Vector3.INF
	mem.olvidar()
	mem.tenaz = 0.85 + 0.20 * float(q.get("espera", 0.4)) + 0.15 * float(q.get("sigilo", 0.4))
	_oyo.clear()
	_golpe = false
	_golpe_t = -99.0
	_golpe_no = -99.0
	_urge_t = -99.0
	_ojimetro = randfn(0.0, [0.15, 0.11, 0.07, 0.05, 0.04][grado])      # el que recién empieza mide mal: se manda donde no debe o sale corriendo por nada

# ------------------------------------------------------------------------------------------------ ver y oír

static func alumbra(r) -> bool:
	return r.a.linterna and r.a.weapon() != null and r.a.weapon().stats.has("pz_luz")

## A oscuras prende la suya si no está escondido (el sigiloso, sólo cuando ya sabe que hay alguien). Y si le alumbran la cara de cerca, apunta peor.
func _linternas() -> void:
	var cl: float = torre.claridad(pos())
	a.linterna = cl < (0.55 if a.linterna else 0.42) and not str(plan.get("t", "")) in ["acecha", "cuida"] and (q.sigilo < 0.62 or ve)
	encandilado = 1.0
	var h: Array = torre.haces[0]
	if h[2] > 0.0 and cl < 0.6 and yo_eq() != eq:
		var d: Vector3 = ojo() - h[0]
		if d.length() < 9.0 and (d.normalized() as Vector3).dot(h[1]) > 0.95 and a.aim_world().dot(-d.normalized()) > 0.4:
			encandilado = 1.9

func yo_eq() -> int:
	return m.yo.eq if m.yo != null else -1

## Lo que se ve depende de la luz: a oscuras y quieto casi no te distinguen hasta tenerte encima.
func se_nota(r, d: float) -> float:
	var cl: float = torre.claridad(r.pos())
	var k := lerpf(0.13, 1.0, clampf((cl - 0.18) / 0.82, 0.0, 1.0))
	var vel: float = Vector2(r.a.velocity.x, r.a.velocity.z).length() if r.activo or r.es_jugador else 1.6
	k += clampf(vel / 5.0, 0.0, 1.0) * 0.30
	if r.a.calor > 0.05 and PZ.ef(r.a.weapon(), "pz_fogonazo") > 0.4 or alumbra(r):      # el fogonazo lo delata (con apagallamas o silenciador, no) y la linterna también
		k = 1.0
	elif k < 1.0 and alumbra(self) and d < 15.0 and a.aim_world().dot((r.pos() - pos()).normalized()) > 0.90:
		k = 1.0                                              # lo tiene adentro de su haz
	if r.a.posture != "stand" and vel < 0.6:
		k *= 0.72
	k *= r.a.mej.nota()
	k *= EQUIPO.disimula(r.a, cl)                             # el traje del color del lugar ayuda
	return clampf(k, 0.1, 1.0) if d > 1.8 else 1.0

var _ciego_t := 0.0                    ## se está yendo: no se da vuelta a mirar
func _ver(dt: float) -> void:
	_ciego_t = maxf(_ciego_t - dt, 0.0)
	if _ciego_t > 0.0 or a.stunned > GRANADAS.CIEGO:
		mem.perdio()
		ve = false
		perdido_t += dt
		return
	var o := ojo()
	var fw: Vector3 = a.aim_world()
	var mejor = null
	var claro := 1.0
	var cand := []
	for r in m.rivales(self):
		var rp: Vector3 = r.pos()
		if absf(rp.y - o.y + OJO) > 3.9:
			continue
		var d := o.distance_to(rp)
		var k := se_nota(r, d)
		if d < vista * (maxf(k, 0.55) if r == blanco and perdido_t < 1.5 else k):
			cand.append([d * (0.6 if r == blanco else 1.0), r, k])
	cand.sort_custom(func(x, y): return x[0] < y[0])
	for i in mini(cand.size(), 3):
		var r = cand[i][1]
		var c: Vector3 = r.pecho()
		var dir := c - o
		var plano := Vector3(dir.x, 0, dir.z).normalized()
		if dir.length() > 2.2 and plano.dot(fw) < (-0.2 if alerta > 0.0 else 0.25):
			continue
		if (torre.linea(o, c) and not GRANADAS.tapa(o, c)) or (torre.linea(o, r.ojo()) and not GRANADAS.tapa(o, r.ojo())):      # el pecho o la cabeza asomada
			mejor = r
			claro = cand[i][2]
			break
	var veia := ve
	if mejor != null:
		if mejor != blanco:
			blanco = mejor
			visto_t = 0.0
			_reac_hecha = false
			m.descubrio(self, mejor)
		ve = true
		visto_t += (dt if veia else minf(dt, 0.35)) * lerpf(0.45, 1.0, claro)      # el que está lejos piensa más espaciado: que no arranque ya apuntado
		perdido_t = 0.0
		ult = blanco.pos()
		var k := mem.viendo(blanco.a.get_instance_id(), ult, Vector3(blanco.a.velocity.x, 0, blanco.a.velocity.z), RIESGO.mira_a(blanco, self), m.transcurrido)
		if mem.arma[k] == "":                                       # le echa un vistazo a lo que trae; mientras lo tenga enfrente lo repasa _medir
			_junar(k)
		alerta = 7.0
		if _callado():
			visto_t = minf(visto_t, reac * 0.9)                        # lo tiene en la mira y no tira: que entre
		else:
			m.avisar(self, blanco)
			if esc != null and visto_t > reac:
				esc.fuego_t = m.transcurrido
				m.director.pelea(self, blanco)
	else:
		ve = false
		visto_t = maxf(visto_t - dt * 1.5, 0.0)
		perdido_t += dt
		if veia:
			mem.perdio()
			if blanco != null and not blanco.vivo:                      # lo estaba mirando cuando cayó. Si no lo veía no tiene cómo saberlo: lo sigue buscando
				mem.olvida_a(blanco.a.get_instance_id())
				m.cayo_cerca(self, blanco)
				blanco = null
		if perdido_t > 9.0:
			blanco = null

## Lo que se nota de un vistazo del que tiene enfrente: qué arma lleva y cuánto aguanta.
func _junar(k: int) -> void:
	mem.arma[k] = RIESGO.arma_de(blanco)
	mem.aguante[k] = RIESGO.aguante(blanco, 0.7 if visto_t > 1.4 else 0.0)

## Está esperando escondido y el otro no lo vio: aguanta el tiro hasta que lo tiene encima, o hasta que alguno de los suyos abre fuego.
func _callado() -> bool:
	if not bool(plan.get("callado", false)) or blanco == null:
		return false
	if not plan.has("vida0"):
		plan.vida0 = a.health
		plan.desde = m.transcurrido
	if pos().distance_to(ult) < 4.5 or a.health < float(plan.vida0) - 1.0 or m.transcurrido - float(plan.desde) > 5.0 \
			or (esc != null and m.transcurrido - esc.fuego_t < 2.0) or (ve and RIESGO.mira_a(blanco, self) and pos().distance_to(ult) < 9.0):
		plan.callado = false
		return false
	return true

## Un ruido: `fuerza` = radio en metros. Cada piso de por medio tapa como cinco metros. Lo que decide depende de quién es.
func oir_de(donde: Vector3, fuerza: float, quien) -> void:
	var tiro := fuerza > 28.0
	if not vivo or afuera or ve and (not tiro or quien == null or quien == blanco.a):      # peleando sólo registra los tiros de otro
		return
	var ahora: float = m.transcurrido
	if tiro and quien != null and ahora < float(_oyo.get(quien.get_instance_id(), -1.0)):
		return
	var dh := Vector2(donde.x - pos().x, donde.z - pos().z).length()
	if dh > fuerza * a.mej.oye():
		return
	var dp: int = torre.losas(donde, pos())
	var ef := dh + dp * 5.0
	if ef > fuerza * a.mej.oye():
		return
	if tiro and quien != null:
		_oyo[quien.get_instance_id()] = ahora + 0.35
	var arma = quien.weapon() if quien is Actor and fuerza > 6.0 else null
	var err := ef * 0.10 + (3.0 if arma != null and quien.calor > 0.02 and PZ.ef(arma, "pz_fogonazo") < 0.5 else 0.0)      # con silenciador o apagallamas cuesta ubicar de dónde vino
	var oye := donde + Vector3(randf_range(-err, err), 0, randf_range(-err, err))
	var paso: bool = quien is Actor and absf(quien.noise_level - fuerza) < 0.01
	mem.anotar(MEM.MOVIMIENTO if paso else (MEM.DISPARO if arma != null and (tiro or quien.calor > 0.02) else MEM.RUIDO), oye,
		clampf(0.95 - 0.55 * ef / maxf(fuerza, 1.0), 0.3, 0.9) * (0.92 + 0.12 * q.sigilo), MEM.OIDO, ahora, pos())
	if ve:
		return
	var i := mem.pista(ahora, pos())                                  # mira hacia lo que más le preocupa, que no siempre es lo último que sonó
	_oido = mem.lugar[i] if i >= 0 else oye
	alerta = maxf(alerta, 3.5)
	var grave := tiro and ef < 10.0 and ahora > _urge_t               # un tiro al lado no espera a que termine con lo anterior
	if ahora < _decide_t and not grave or _huye_t > 0.0 or not _viaje.is_empty() or plan.get("t", "") == "bordo":
		return
	if not guia and esc.jefe().pos().distance_to(pos()) < 20.0:      # en grupo decide el que manda; los demás, atentos
		return
	var apura := ahora < _decide_t                                    # lo cortó algo grave: es para cuidarse, no para salir corriendo hacia el tiroteo
	_decide_t = ahora + randf_range(6.0, 12.0)
	if grave:
		_urge_t = ahora + 3.0
	var w := {"ir": 0.0 if apura else q.caza * (1.0 if dp == 0 else 0.75), "acecha": 0.12 + q.espera * (0.9 if dp == 0 else 0.5), "sale": q.huye * (0.8 if tiro or dp == 0 else 0.35),
		"sigue": 0.30 + (0.5 if ef > fuerza * 0.7 else 0.0) + (0.6 if dp > 0 else 0.0) + q.codicia * 0.25}
	if vida() < 0.45:
		w.ir *= 0.25
		w.sale += 0.4
	var carga: float = RIESGO.carga(self)                             # con la mochila llena se piensa distinto
	w.ir *= lerpf(1.15, 0.55, clampf(carga, 0.0, 1.0) * (1.0 - q.caza * 0.6))
	w.sale += carga * (0.15 + q.huye * 0.5)
	if esc != null and esc.l.size() > 1:
		var n: int = esc.vivos()
		var e: Array = {"saco": [1.7, 0.3, 0.4], "tactico": [1.2, 1.2, 0.8], "emboscada": [0.5, 2.4, 0.6], "saqueo": [0.5, 0.9, 1.4]}.get(esc.estilo, [1.0, 1.0, 1.0])
		w.ir *= e[0] * (1.0 + 0.15 * (n - 1))
		w.acecha *= e[1]
		w.sale *= e[2] / (1.0 + 0.25 * (n - 1))
	var total := 0.0
	for k in w:
		total += w[k]
	var x := randf() * total
	for k in w:
		x -= w[k]
		if x <= 0.0:
			if k != "sigue" and not activo:
				m.director.despierta(self)
			match k:
				"ir":
					_soltar_manos()
					plan = {"t": "ver", "pos": _oido, "hasta": ahora + 22.0}
				"acecha":
					_soltar_manos()
					if esc == null or esc.vivos() < 2 or not esc.emboscar(self, _oido, randf_range(7.0, 12.0) + q.espera * 12.0):
						_acechar(_oido, randf_range(5.0, 9.0) + q.espera * 14.0)
				"sale":
					_soltar_manos()
					_irse(_oido)
			return

## Le pasaron el dato de por dónde anda el que más lleva: si no está ocupado con otra cosa, va a buscarlo.
func soplo(donde: Vector3, registra := 0) -> void:
	if ve or not vivo or afuera or _huye_t > 0.0 or not _viaje.is_empty() or plan.get("t", "") == "bordo" or vida() < 0.5:
		return
	_soltar_manos()
	_soltar_mueble()
	var p: Vector3 = m.nav.azar_cerca(donde, 3.0)
	plan = {"t": "ver", "pos": p, "hasta": m.transcurrido + 40.0 + absf(donde.y - pos().y) * 2.5}
	if registra > 0:
		plan.registra = registra                                  # cuando llega, mira los cuartos de alrededor
	mem.anotar(MEM.RUIDO, donde, 0.4, MEM.AVISO, m.transcurrido, pos())
	_oido = donde

## LE PEGARON (a.damaged), aunque la placa lo haya frenado. Siente de qué lado vino, no quién fue ni a qué distancia. Corta lo que hacía con las manos en el acto; lo demás lo
## decide en su próximo turno, que se adelanta.
func recibio(info: Dictionary) -> void:
	if not vivo or afuera or not str(info.get("type", "bullet")) in ["bullet", "fragment", "blast", "knife", "punch", "kick"] or bool(info.get("lethal", false)):
		return
	var dir: Vector3 = info.get("dir", Vector3.ZERO)
	_sintio(-dir)
	if not ve:
		_soltar_manos()

func _sintio(rumbo: Vector3) -> void:
	var ahora: float = m.transcurrido
	alerta = 7.0
	if ahora - _golpe_t < 0.4:                                        # la misma ráfaga
		return
	_golpe_t = ahora
	_mide_t = 0.0
	if not ve and ahora > _golpe_no:
		_golpe = true
		_piensa = 0.0
	rumbo.y = 0.0
	if rumbo.length() < 0.05:                                         # una explosión, o ni idea
		_golpe_a = Vector3.INF
		mem.anotar(MEM.AMENAZA, pos(), 0.5, MEM.GOLPE, ahora, pos())
		return
	rumbo = rumbo.normalized().rotated(Vector3.UP, randfn(0.0, 0.16))
	_golpe_a = pos() + rumbo * 8.0
	for i in MEM.CABEN:                                              # ¿oyó un tiro de ese lado hace un momento? Entonces es ése
		if mem.tipo[i] == MEM.DISPARO and ahora - mem.hora[i] < 1.5:
			var d: Vector3 = mem.lugar[i] - pos()
			if Vector3(d.x, 0, d.z).normalized().dot(rumbo) > 0.85:
				_golpe_a = mem.lugar[i]
				break
	mem.anotar(MEM.AMENAZA, _golpe_a, 0.75, MEM.GOLPE, ahora, pos(), 0, 0, rumbo)
	if not ve:
		_oido = _golpe_a

## Bajo fuego y sin ver a nadie: se cubre de ese lado, o se va. Si está por subirse a algo que lo saca de ahí, sigue. false = no cambia lo que hacía.
func _bajo_fuego() -> bool:
	_golpe = false
	if _huye_t > 0.0:
		return false
	if not _viaje.is_empty():
		if not _viaje.fase in ["ir", "espera"]:
			return false
		_viaje = {}
	if str(plan.get("t", "")) in ["bordo", "salida", "auto"] and pos().distance_to(plan.get("pos", pos())) < 4.0:
		return false
	_soltar_manos()
	_golpe_no = m.transcurrido + 2.5
	_reac_hecha = true
	_decide_t = m.transcurrido + randf_range(4.0, 7.0)
	_urge_t = m.transcurrido + 3.0
	var de := _golpe_a if _golpe_a != Vector3.INF else (_oido as Vector3 if _oido != null else pos())
	m.anota("reacciona a un tiro")
	if _golpe_a == Vector3.INF or randf() < q.huye * 0.55 + (0.35 if vida() < 0.45 else 0.0) + 0.15 * RIESGO.carga(self) - q.caza * 0.15:
		_irse(de)
		return true
	_soltar_mueble()
	var c: Array = nav.buscar_cobertura(pos(), de)
	plan = {"t": "acecho", "pos": nav.punto(c[0]) if c[0] >= 0 else pos(), "hasta": m.transcurrido + randf_range(3.0, 5.0) + q.espera * 5.0, "mira": de, "eq": true}
	_agacha = c[0] < 0 or c[1] == 1
	_cubre_t = 1.4                                                    # corriendo
	_ir(plan.pos)
	return true

func oir(donde: Vector3, fuerza: float) -> void:
	oir_de(donde, fuerza, null)

# ------------------------------------------------------------------------------------------------ decidir

func dato(donde: Vector3) -> void:
	oir_de(donde, 60.0, null)

func _pensar(dt: float) -> void:
	_linternas()
	_ver(dt)
	ESP.bot(self, dt)
	alerta = maxf(alerta - dt, 0.0)
	_huye_t = maxf(_huye_t - dt, 0.0)
	orden = {"tipo": "patrulla", "radio": 0.6, "urgente": _huye_t > 0.0}
	_fija = Vector3.INF
	if piso() != _piso_v:
		_piso_v = piso()
		_hechos = 0
		_cupo = m.director.cupo(self, roundi(randf_range(4.0, 7.0) + q.codicia * 13.0))      # cuánto revisa en un piso antes de cambiar
	var am: Array = torre.ambiente(pos())
	var ks: int = SALAS.clave(am[0], am[1]) if am[1] >= 0 else -1
	if ks != _en_sala:
		_en_sala = ks
		_de_sala = 0
		_guardia = esc != null and esc.orden(self) == esc.vivos() - 1 and randf() < float(esc.GUARDIA.get(esc.estilo, 0.0))
		if ks >= 0 and am[0].mod.ambientes[am[1]][6] in ["Hall", "Hall sur", "Lateral oeste", "Lateral este"]:
			_vistas[ks] = m.transcurrido                               # el hall lo ve entero al cruzarlo
	if _golpe:
		if ve:
			_golpe = false
		elif _bajo_fuego():
			return
	if _ocup > 0.0:
		if ve or (_ocup_que != "cura" and alerta > 6.5):
			_soltar_manos()
		else:
			return
	if not _viaje.is_empty():
		_en_ascensor(dt)
		return
	var sale: Vector3 = GRANADAS.salir(pos())
	if sale != Vector3.INF:                                              # se está quemando: afuera
		_soltar_mueble()
		_ir(nav.punto(maxi(nav.cerca(sale), 0)))
		_cubre_t = 0.9
		return
	var w = a.weapon()
	var sin_balas: bool = w != null and (w.mag == 0 or w.reloading)
	if _cubre_t > 0.0:
		_cubre_t -= dt
		if _cubre_t <= 0.0:
			_agacha = false
	if _sale_t > 0.0 and m.transcurrido > _sale_t:                        # se van de a uno, cubriéndose
		_sale_t = 0.0
		_irse(ult if blanco != null else (_oido if _oido != null else pos()), _sale_a)
		return
	if blanco != null and (ve or perdido_t < 9.0):
		_peleando(sin_balas)
		return
	_asoma = {}
	a.lean_in = 0.0
	if m.transcurrido - _golpe_t < 1.2 and _golpe_a != Vector3.INF:        # se da vuelta hacia donde le tiraron
		_fija = _golpe_a
	if _huye_t <= 0.0 and (vida() < 0.62 and alerta < 4.0 or a.injuries.bleeding > 0.3 and alerta < 7.0) and _curarse():
		return
	if _huye_t > 0.0 and str(plan.get("t", "")) == "sale":
		_hacer(dt)
		return
	if not guia:
		_en_equipo(dt)
		return
	if not plan.has("pos") or m.transcurrido > float(plan.get("hasta", 1e9)):
		_soltar_mueble()
		plan = _que_hago()
	_hacer(dt)

## Se cura (4 segundos sin manos) o, si está sangrando y sólo tiene una venda, para la sangre. Si no le queda nada, un compañero que esté al lado le pasa lo suyo.
func _curarse() -> bool:
	if meds <= 0 and esc != null:
		for c in esc.cerca(self, 4.5):
			if c.meds > 1:
				c.meds -= 1
				meds += 1
				break
	if meds <= 0:
		return false
	m.anota("se cura")
	_agacha = true
	if a.injuries.bleeding > 0.0 and grado < 3 and (eq + meds) % 2 == 0:       # sacó una venda: para la sangre y nada más, como al jugador (systems/actor/curar.gd)
		_ponerse(2.4, "cura", pos() + a.aim_world(), func():
			meds -= 1
			a.injuries.cerrar_todo(false)
			if a.injuries.cuello():
				a.injuries._poner_ritmo(a.injuries.peor(), Injuries.CUELLO_VENDADO))
		return true
	_ponerse(4.2, "cura", pos() + a.aim_world(), func():
		meds -= 1
		a.health = minf(a.health + 55.0, a.max_health)
		if a.injuries.cuello() and grado < 3 and (eq + meds) % 3 > 0:      # no todos llevan con qué operarse: se aprieta la venda y sigue goteando
			a.injuries.cerrar_todo(false)
			a.injuries._poner_ritmo(a.injuries.peor(), Injuries.CUELLO_VENDADO)
			a.injuries.leg_broken = false
			a.injuries.arm = 0.0
		else:
			a.injuries.cerrar_todo()
			a.injuries = Injuries.new())
	return true

## Qué le conviene ahora. Es lo que haría una persona: ¿ya tengo bastante?, ¿me da el tiempo?, ¿qué hay acá para revisar?
func _que_hago() -> Dictionary:
	var k := piso()
	var arriba: int = torre.plantas + 1
	var falta: float = m.tiempo
	var viaje := (arriba - k) * 7.5 + 45.0
	var lleno := ocupados() >= lugares
	var tengo: int = esc.valor() if esc != null else valor()             # en grupo se van cuando a todos les alcanza
	var recien: bool = m.transcurrido - entro < quiere and m.transcurrido < m.dura * 0.72      # nadie se va apenas entra: el rato que quiere quedarse es suyo
	var techo: bool = perso == "emboscador" and esc.vivos() < 2 or m.techo_de(self)      # a esperar arriba a los que se quieren ir
	if techo and m.transcurrido > m.dura * 0.42 and falta > viaje + 60.0 and k < arriba and _hechos > 0:
		return {"t": "subir", "k": arriba, "pos": _lugar_en(arriba, true)}
	if k == arriba and techo and falta > 75.0 and m.heli.estado == "lejos":
		return {"t": "acecho", "pos": m.escondite_azotea(self), "hasta": m.transcurrido + randf_range(18.0, 40.0), "mira": torre.boca(arriba, randi() % 2)}
	var sale: float = m.salidas.tarda(self, viaje) if m.salidas != null else viaje      # por la salida que le queda más a mano
	if (tengo >= meta and not recien) or falta < sale * 1.3 + 15.0 or (lleno and tengo > meta * 0.5 and not recien) or (vida() < 0.4 and meds <= 0 and valor() > 300):
		m.director.se_va(self)
		var au = m.salidas.auto_de(self) if m.salidas != null and k < arriba - 6 else null      # tiene la llave de un auto y está más cerca del estacionamiento que de la azotea
		if au != null:
			return {"t": "auto", "auto": au, "pos": m.salidas.al_lado(au)}
		var e = m.salidas.mejor(self) if m.salidas != null else null
		if e != null:
			return {"t": "salida", "e": e, "pos": e.para(self)}
		if k == arriba:
			return {"t": "bordo", "pos": m.punto_heli(self)}
		return {"t": "subir", "k": arriba, "pos": _lugar_en(arriba, true)}
	if tiene("tarjeta_bunker") and m.transcurrido > m.dura * 0.35 and falta > viaje + k * 7.5 + 60.0:
		var c = m.mueble_con_llave(m.piso_del_bunker(), self)
		if c != null:
			return {"t": "mueble", "c": c, "pos": m.botin.frente(c)}
	var va = m.sucesos.quiere(self) if m.sucesos != null and not lleno else null
	if va != null and falta > viaje + absi(k - va.k) * 7.5 + 40.0:
		va.quien = self
		return {"t": "mueble", "c": va, "pos": m.botin.frente(va), "hasta": m.transcurrido + 60.0 + absi(k - va.k) * 9.0}
	if k < arriba and (_hechos < _cupo or lleno):                  # puerta por puerta: lo que vale de este cuarto, y después el de al lado
		var c = _elegir_mueble(k, true) if _de_sala < 2 + roundi(q.codicia * 5.0) else null
		if c == null:
			if esc.estilo in ["tactico", "emboscada"] and _esperar_a_los_mios():      # los demás no esperan: se reparten el piso
				return {"t": "acecho", "pos": pos(), "hasta": m.transcurrido + 1.3, "mira": _una_puerta()}
			var sa := _otra_sala(k)
			if not sa.is_empty():
				return sa
			c = _elegir_mueble(k)
		if c != null:
			c.quien = self
			return {"t": "mueble", "c": c, "pos": m.botin.frente(c), "hasta": m.transcurrido + 45.0}
	if _esperar_a_los_mios():
		return {"t": "acecho", "pos": pos(), "hasta": m.transcurrido + 1.3, "mira": _una_puerta()}
	if (q.espera > 0.7 or esc.estilo == "emboscada") and randf() < 0.4 and k > 0:                # se queda un rato en lo oscuro, a ver quién pasa
		_hechos = 0
		var de: Vector3 = torre.boca(k, randi() % 2)
		if esc.vivos() > 1 and esc.emboscar(self, de, randf_range(16.0, 38.0)):
			return plan
		var e: Dictionary = SALAS.emboscada(torre, pos(), de)
		return {"t": "acecho", "pos": e.get("pos", _rincon(pos())), "hasta": m.transcurrido + randf_range(10.0, 30.0), "mira": e.get("mira", de)}
	var otra: Dictionary = m.director.sigue(self, k) if k < torre.plantas else {}
	if not otra.is_empty():
		return otra
	var sube := 1
	if randf() < 0.35 + (0.4 if perso == "corredor" else 0.0):
		sube = randi_range(1, 3)
	if randf() < 0.10 and k > 1:                                   # de vez en cuando vuelve a bajar: algo le quedó pendiente
		sube = -1
	var d := clampi(k + sube, 0, torre.plantas)
	if d == k:
		if k >= torre.plantas:
			meta = mini(meta, maxi(valor(), 200))                      # no queda más para arriba: se conforma
			return {"t": "subir", "k": arriba, "pos": _lugar_en(arriba, true)}
		d = k + 1
	return {"t": "subir", "k": d, "pos": _lugar_en(d, false)}

## Antes de cambiar de cuarto espera a los que todavía revisan (hasta seis segundos).
func _esperar_a_los_mios() -> bool:
	if esc == null or esc.l.size() < 2 or not esc.trabajando(self):
		_aguarda = 0.0
		return false
	if _aguarda <= 0.0:
		_aguarda = m.transcurrido
	return m.transcurrido - _aguarda < 6.0

func _una_puerta() -> Vector3:
	var am: Array = torre.ambiente(pos())
	var l: PackedVector3Array = SALAS.entradas(am[0], am[1])
	return l[randi() % l.size()] if not l.is_empty() else pos() + a.aim_world() * 4.0

## El próximo cuarto que va a mirar en este piso, o {}.
func _otra_sala(k: int) -> Dictionary:
	var r: Array = SALAS.proxima(torre, pos(), k, _vistas, tiene("tarjeta_boveda"), func(s, a): return _promete(s, a))
	if r.is_empty():
		return {}
	_hechos += 1 if randf() < 0.20 else 0                          # mirar cuartos también gasta las ganas de quedarse en el piso
	return _ir_a_sala(r[0], r[1])

func _ir_a_sala(s, a: int, busca := 0) -> Dictionary:
	_vistas[SALAS.clave(s, a)] = m.transcurrido
	return {"t": "sala", "s": s, "a": a, "pos": SALAS.centro(s, a), "radio": 1.1, "hasta": m.transcurrido + 30.0, "busca": busca}

## Cuánto promete un cuarto por lo que se ve desde la puerta.
func _promete(s, a: int) -> float:
	prometer(m, torre, s)
	return minf(sqrt(float(s.get_meta("promete")[a])) * 1.1, 7.0) * (0.4 + q.codicia)
## Lo saca la pantalla de carga para toda la torre (incursion.gd): el primero que pisaba un piso lo pagaba en un solo cuadro.
static func prometer(m, torre, s) -> void:
	if not s.has_meta("promete"):
		var l := []
		l.resize(s.mod.ambientes.size())
		l.fill(0.0)
		for c in s.botines:
			var i: int = torre.ambiente(m.botin.frente(c))[1]
			if i >= 0:
				l[i] += m.interes(c.t)
		s.set_meta("promete", l)

func _elegir_mueble(k: int, aca := false) -> Variant:
	var falta := EQ.falta(self)                                      # mal armado: primero donde suele haber armas y equipo
	var mejor = null
	var mv := -1e9
	var p := pos()
	var mio = torre.inst_en(p)
	var am: int = torre.ambiente(p)[1]
	for c in m.botin.sueltos:                                      # un caído, o algo tirado que valga la pena
		if c.k != k or _vistos.has(c) or c.t == "entrega" or c.items.is_empty() or (c.get("quien") != null and c.quien != self and c.quien.vivo):
			continue
		var d: float = p.distance_to(c.p)
		if d < 11.0 + 12.0 * falta and torre.ambiente(c.p)[1] == am and c.inst == mio and not esc.tomado(self, c.p):
			var v: float = 13.0 * (0.5 + q.codicia) + (float(EQ.DONDE.cuerpo) * falta if c.t == "cuerpo" else 0.0) - d * 0.5      # un caído lleva puesto justo lo que a uno le falta
			if v > mv:
				mv = v
				mejor = c
	for s in torre.planta(k):
		for c in s.botines:
			if c.hecho or _vistos.has(c) or (c.get("quien") != null and c.quien != self and c.quien.vivo):
				continue
			if m.botin.en_llave(c) and not tiene(m.botin.tarjeta_de(c)):
				continue
			var d: float = p.distance_to(c.p)
			if d < 9.0 and s == mio and esc.tomado(self, m.botin.frente(c)):      # ahí ya está parado (o yendo) un compañero
				continue
			if s != mio:
				if aca:
					continue
				d += 9.0
			elif torre.ambiente(m.botin.frente(c))[1] != am:
				if aca:
					continue
				d += 4.0
			var v: float = m.interes(c.t) * (0.5 + q.codicia) + float(EQ.DONDE.get(c.t, 0.0)) * falta - d * (0.9 - 0.35 * q.codicia) + randf() * 9.0
			if v > mv and (not aca or v > 0.5):                       # del cuarto donde está, sólo lo que le parece que vale
				mv = v
				mejor = c
	return mejor

func _soltar_mueble() -> void:
	if plan.has("c") and plan.c.get("quien") == self:
		plan.c.quien = null

## Un lugar cualquiera de ese piso para ir.
func _lugar_en(k: int, techo: bool) -> Vector3:
	if techo:
		return m.punto_heli(self)
	var l: Array = torre.planta(k)
	if l.is_empty():
		return torre.boca(k, 0)
	var s = l[randi() % l.size()]
	if s.botines.is_empty():
		s = l[0]
	if not s.botines.is_empty():
		for _i in 6:
			var c = s.botines[randi() % s.botines.size()]
			if not m.botin.en_llave(c):
				return m.botin.frente(c)
	return torre.boca(k, randi() % 2)

func _hacer(_dt: float) -> void:
	var d: Vector3 = plan.pos
	var cerca: bool = Vector2(d.x - pos().x, d.z - pos().z).length() < float(plan.get("radio", 0.75)) and absf(d.y - pos().y) < 0.9
	match str(plan.t):
		"subir":
			if cerca or (piso() == int(plan.k) and int(plan.k) <= torre.plantas and randf() < 0.25):
				plan = {}
				return
			if absi(int(plan.k) - piso()) >= 3 and not plan.has("a_pie") and esc.vivos() < 3 and torre.ascensores[0].clausurado <= 0.0 and torre.nucleo(piso()) != null and torre.nucleo(int(plan.k)) != null:
				if randf() < (0.75 if absi(int(plan.k) - piso()) > 6 else 0.45) - q.sigilo * 0.35:
					var asc = torre.ascensores[randi() % torre.ascensores.size()]
					_viaje = {"asc": asc, "k": int(plan.k), "fase": "ir", "t": 0.0}
					return
				plan.a_pie = true
		"mueble":
			var c: Dictionary = plan.c
			if c.hecho and (not (c.items is Array) or c.items.is_empty()):
				_soltar_mueble()
				plan = {}
				return
			if cerca or (llego() and pos().distance_to(d) < 1.6):
				_revisar(c)
				return
			if llego() and _destino.distance_to(d) < 0.6 and m.transcurrido > _ir_t:      # llegó hasta donde se podía y no alcanza: a otra cosa
				_vistos[c] = true
				_soltar_mueble()
				plan = {}
				return
		"sala":
			if _entrar_a_sala(cerca):
				return
		"ver", "caza":
			if cerca or pos().distance_to(d) < (2.0 if plan.t == "ver" else 1.6):      # no era nada… o ya se fue
				_oido = null
				mem.revisado(d, m.transcurrido)
				var rg := int(plan.get("registra", 0))
				plan = {}
				if rg > 0 and _registrar(d, rg):
					return
				if alerta > 0.0 and randf() < 0.35 + q.caza * 0.4 and _registrar(d, 1):      # ya que vino, mira el cuarto de al lado
					return
				if q.espera > 0.5 and randf() < 0.5:
					_acechar(d, randf_range(4.0, 9.0))
					return
				_otra_pista()
				return
		"acecho":
			if cerca:
				_agacha = true
				_oido = plan.get("mira", _oido)
				if plan.has("mira") and bool(plan.get("callado", false)):
					_fija = plan.mira
				return
		"domina":
			if pos().distance_to(plan.mira) > 0.8 and pos().distance_to(d) < 4.0:
				_fija = plan.mira
			if cerca:
				_parar()
				return
		"sale":
			if cerca:                                                 # ya está lejos: para un momento a escuchar y sigue con lo suyo
				_agacha = true
				if not plan.has("ya"):
					plan.ya = true
					plan.hasta = minf(float(plan.hasta), m.transcurrido + randf_range(1.5, 4.5))
				return
		"auto":
			if plan.auto.estado == "fuera" or plan.auto.estado == "sale" or plan.auto.estado == "arranca" and plan.auto.quien != self:      # se lo llevaron
				plan = {}
				return
			if cerca:
				_agacha = true
				_oido = m.salidas.boca()
				if plan.auto.estado == "quieto":
					m.salidas.subir(self, plan.auto)
				return
		"salida":
			if m.salidas.perdida(plan.e):                               # la cerraron: a buscar otra
				plan = {}
				return
			var w: Vector3 = plan.e.para(self)
			if w.distance_to(d) > 0.5:
				plan.pos = w
				d = w
				cerca = pos().distance_to(w) < 0.9
			if cerca:
				_agacha = plan.e.estado != "abierta"
				_oido = torre.boca(piso(), int(m.transcurrido / 4.0) % 2)
				plan.e.rival(self)
				return
		"bordo":
			m.quiere_heli(self)
			var p: Vector3 = m.punto_heli(self)
			if p.distance_to(d) > 0.5:
				plan.pos = p
				d = p
			if cerca:
				_agacha = m.heli.estado != "posado"
				_oido = torre.boca(torre.plantas + 1, int(m.transcurrido / 4.0) % 2)
				return
	_caminar_a(d)

## Ahí no había nadie. ¿Se acuerda de otra cosa que lo tenga intrigado? El que caza se conforma con una pista floja; el prudente, no.
func _otra_pista() -> void:
	if not guia or vida() < 0.5 or randf() > 0.20 + q.caza * 0.65:
		return
	var i := mem.pista(m.transcurrido, pos(), 0.50 - 0.25 * q.caza)
	if i >= 0 and absf(mem.lugar[i].y - pos().y) < 4.0 and mem.vacio(mem.lugar[i], m.transcurrido) < 0.4:
		_oido = mem.lugar[i]
		plan = {"t": "ver", "pos": mem.lugar[i], "hasta": m.transcurrido + 22.0}
		m.anota("sigue otra pista")

## Entrar a un cuarto como una persona: frena antes del umbral y mira lo que se ve; entra y mira las esquinas; recién ahí decide. true = por ahora no camina.
## Con cuidado (algo oyó, busca a alguien, o es de los sigilosos) CORTA EL PASTEL: rodea el marco desde afuera, apuntando por el hueco, y va viendo el cuarto por
## tajadas. En grupo se apilan al costado, y cuando están todos entran cruzados. Los que van a saco no miran nada: granada o patada, y adentro.
func _entrar_a_sala(cerca: bool) -> bool:
	var s = plan.s
	var a := int(plan.a)
	var t: float = m.transcurrido
	var saco: bool = esc.estilo == "saco"
	var apuro: bool = saco or q.sigilo < 0.22 and alerta <= 0.0 or q.sigilo < 0.1 or grado == EQ.NUEVO and alerta <= 0.0      # nadie le enseñó a entrar
	if not plan.has("umbral"):
		var am: Array = torre.ambiente(pos())
		if am[0] == s and am[1] == a:
			plan.umbral = 0.0                                          # ya está adentro
		else:
			var v: Dictionary = SALAS.puerta_cerca(s, a, pos(), 1.75)
			if not v.is_empty():
				plan.umbral = 0.0 if apuro else t + randf_range(0.25, 0.7) + q.sigilo * randf_range(0.2, 1.0) + (0.5 if alerta > 0.0 else 0.0)
				var ojo_: bool = not apuro and (alerta > 0.0 or int(plan.get("busca", 0)) > 0 or q.sigilo > 0.55 or randf() < 0.2) and (grado >= EQ.NORMAL or randf() < 0.35)
				if v.w < 1.5:
					plan.v = v
					if (ojo_ or saco) and esc.l.size() > 1 and esc.apilar(self, s, a, v):
						plan.apila = true
					if ojo_ and activo:
						var ar: PackedVector3Array = SALAS.arco(nav, v, pos())
						if not ar.is_empty():
							plan.arco = ar
	if plan.has("apila"):                                             # esperando que se acomoden los suyos
		if not esc.listos():
			_parar()
			_fija = plan.v.p
			return true
		plan.erase("apila")
		plan.junto = true
	if plan.has("arco"):
		if not plan.has("corta"):
			plan.corta = t + 5.5
			_soltar_manos()
			ruta = plan.arco
			ri = 0
			_destino = ruta[-1]
			m.anota("corte de pastel")
		_atajo_t = 1.0                                                 # por la curva, sin atajos
		_fija = plan.v.p
		if ri < ruta.size() and t < float(plan.corta):
			return true
		plan.erase("arco")
		plan.erase("corta")
		plan.umbral = t + 0.15
		_parar()
	if plan.has("v") and not plan.has("tiro") and activo and (gran > 0 or aturd > 0) and _oido != null and alerta > 1.0:      # sabe que hay alguien ahí: primero, algo adentro
		plan.tiro = true
		var o: Vector3 = _oido
		var am: Array = torre.ambiente(o)
		if am[0] == s and am[1] == a and randf() < (0.75 if aturd > 0 else 0.25 + q.granada * 0.6) and pos().distance_to(o) > 3.5 and torre.linea(ojo(), plan.v.p - plan.v.n * 1.2 + Vector3(0, 1.0, 0)):
			_lanzar(o if torre.linea(ojo(), o + Vector3(0, 0.8, 0)) else plan.v.p - plan.v.n * 3.0, "stun" if aturd > 0 else "frag")
			plan.umbral = t + 3.4
			_fija = plan.v.p
	if t < float(plan.get("umbral", 0.0)):
		_parar()
		_barrer(s, a, 0.35)
		return true
	if plan.has("junto"):                                             # todos adentro
		plan.erase("junto")
		var mio: Dictionary = esc.entrar(self)
		if not mio.is_empty():
			plan.pos = mio.pos
			plan.mira = mio.mira
	if not cerca:
		if plan.has("mira") and pos().distance_to(plan.pos) < 3.5:
			_fija = plan.mira
		return false
	if not plan.has("barre"):
		plan.barre = t + (0.2 if apuro else randf_range(0.5, 1.1) + q.sigilo * 0.7)
	if t < float(plan.barre):
		_parar()
		_barrer(s, a, 0.4)
		return true
	var n := int(plan.get("busca", 0))
	plan = {}
	if n > 1:
		_registrar(pos(), n - 1)
	return true

func _parar() -> void:
	ruta = PackedVector3Array()
	ri = 0

## Pasea la vista por las esquinas del cuarto (cada `cada` segundos, una).
func _barrer(s, a: int, cada: float) -> void:
	if m.transcurrido < float(plan.get("ojo_t", 0.0)):
		_mira_t = 0.5
		return
	plan.ojo_t = m.transcurrido + cada
	var l: PackedVector3Array = SALAS.esquinas(s, a)
	if l.is_empty():
		return
	var i := int(plan.get("ojo", randi() % l.size())) + 1
	plan.ojo = i
	_mira = (l[i % l.size()] - pos()).normalized()
	_mira_t = 0.5

## Lo perdió: mira los cuartos por donde se pudo ir, de a uno. false si no hay ninguno que no haya mirado recién.
func _registrar(p: Vector3, n: int) -> bool:
	for c in _vistas.keys():                                       # lo que miró hace rato, para buscar a alguien, ya no vale
		if m.transcurrido - float(_vistas[c]) > 20.0:
			_vistas.erase(c)
	var r: Array = SALAS.escape(torre, p, _huia if _huia.length() > 0.3 else a.aim_world(), _vistas, tiene("tarjeta_boveda"))
	if r.is_empty():
		return false
	_soltar_mueble()
	plan = _ir_a_sala(r[0], r[1], n)
	alerta = maxf(alerta, 5.0)
	return true

func _caminar_a(d: Vector3) -> void:
	if (d.distance_to(_destino) > 0.6 or ri >= ruta.size()) and m.transcurrido > _ir_t:
		_ir(d)
		if ruta.is_empty():                                      # no hay camino: otra idea
			if plan.has("c"):
				_vistos[plan.c] = true
			_soltar_mueble()
			plan = {}

# ------------------------------------------------------------------------------------------------ con las manos

func _ponerse(seg: float, que: String, mira: Vector3, fin: Callable) -> void:
	_ocup = seg
	_ocup_que = que
	_ocup_fin = fin
	_mira_a = mira
	ruta = PackedVector3Array()
	ri = 0
	if activo:
		_gesto()

func _gesto() -> void:
	if _ocup > 0.4 and a.state == Actor.State.GROUND and not a.busy():
		a.loot(_ocup + 0.2, func(): pass, "tapa" if _ocup_que == "tapa" else "")

func _soltar_manos() -> void:
	if _ocup <= 0.0:
		return
	_ocup = 0.0
	_ocup_fin = Callable()
	if a != null and a.state == Actor.State.ACTION:
		a.state = Actor.State.GROUND
		a.action_progress = -1.0
		a._anim = ""

func _manos(dt: float) -> void:
	_ocup -= dt
	if _ocup <= 0.0:
		_ocup = 0.0
		var f := _ocup_fin
		_ocup_fin = Callable()
		if f.is_valid():
			f.call()

## Lo pasó de simulado a cuerpo de verdad: si estaba revisando algo, que se lo vea revisar.
func desperto() -> void:
	if _ocup > 0.0:
		_gesto()
	if not arma_al_dia():
		_armarse(arma)

## ¿El arma que tiene el cuerpo es la que lleva? La cambia incursion.gd, de a uno por segundo, o él mismo si justo tiene que usarla.
func arma_al_dia() -> bool:
	var w = a.weapons.get("primary")
	return w != null and w.id == arma and w.ammo_type == bala and PZ.de(w) == piezas

func _revisar(c: Dictionary) -> void:
	var mu: Dictionary = m.botin.mueble(c.t)
	m.suena_mueble(c, a, self)
	_ponerse(float(mu.s) * (randf_range(0.7, 1.25) if q.codicia > 0.5 else randf_range(0.85, 1.4)), "tapa" if not mu.pie and c.t != "cuerpo" else "revisa", c.p, func():
		m.botin.llenar(c)
		c.hecho = true
		_hechos += 1
		_de_sala += 1
		_vistos[c] = true
		_guardar_de(c)
		_soltar_mueble()
		plan = {})

## Se lleva lo que más vale por lugar, hasta llenar la mochila. Una tarjeta a veces la reconoce y a veces la deja.
func _guardar_de(c: Dictionary) -> void:
	var l: Array = c.items
	l.sort_custom(func(x, y): return m.botin.valor_de(x[0]) > m.botin.valor_de(y[0]))
	for it in l.duplicate():
		var id: String = it[0]
		var df := Inventory.def(id)
		var t := str(df.get("type", ""))
		if t == "llave":
			if randf() < 0.22 and m.tiempo > 150.0:                  # casi siempre ni la reconocen
				bolsa.append(it)
				l.erase(it)
			continue
		if t == "arma":
			var nueva := str(df.weapon)
			var pz := PZ.de_id(id)
			if (str(Firearm.all_stats()[nueva].get("hold", "rifle")) != "pistol" or str(Firearm.all_stats()[arma].get("hold", "rifle")) == "pistol") and RIESGO.vale_arma(nueva, pz) > RIESGO.vale_arma(arma, piezas) * 1.12:
				l.erase(it)
				var viejas := piezas
				for z in viejas.keys():                              # las piezas que le sirven a la nueva se las pasa
					if not pz.has(z) and PZ.admite(nueva, str(viejas[z])):
						pz[z] = viejas[z]
						viejas.erase(z)
				l.append([PZ.id_arma(arma, viejas), 1])
				arma = nueva
				piezas = pz
				bala = "std"
				m.anota("cambia a un arma mejor")
				if activo:
					_armarse(arma)
				else:
					m.por_armar(self)
			continue
		if t == "medico":
			if meds < 4:
				meds += int(it[1])
				l.erase(it)
			continue
		if t == "explosivo":
			if gran < 3 and id == "g_frag":
				gran += int(it[1])
				l.erase(it)
			elif humo < 2 and id == "g_smoke":
				humo += int(it[1])
				l.erase(it)
			elif aturd < 2 and id == "g_stun":
				aturd += int(it[1])
				l.erase(it)
			continue
		if t == "equipo":                                          # casco, chaleco o mochila mejores que los suyos: se los cambia
			var eqp: Dictionary = get_meta("equipo", {})
			if eqp.is_empty():                                       # (pruebas) el jugador manejado por la cabeza de bot no tiene uno
				continue
			var gd := Gear.def(str(Inventory.def(id).gear))
			var k := str(gd.kind)
			var q: Dictionary = m.LLEVAR.de_suelta(it)
			var ya := {}
			for z in eqp.get("extra", []) + [eqp.get("helmet"), eqp.get("belt")]:
				if z != null:
					ya[str(Gear.def(str(z.id)).kind)] = z
			if EQUIPO.choca(k, str(q.id), ya) != "":
				continue
			if k in EQ.EXTRAS and not eqp.extra.any(func(z): return str(Gear.def(str(z.id)).kind) == k):
				l.erase(it)
				eqp.extra.append(q)
				m.anota("se pone algo mejor")
				m._ponerle(self, m._tela_de(self))
			elif k in ["cuello", "ingle", "cara"] and eqp.extra.any(func(z): return str(Gear.def(str(z.id)).kind) == k and EQ.aguanta(q) > EQ.aguanta(z) + 0.2):
				l.erase(it)
				m.anota("se pone algo mejor")
				for z in eqp.extra:
					if str(Gear.def(str(z.id)).kind) == k:
						l.append(m.LLEVAR.suelta(z))
				EQ._cambia(eqp.extra, q)
				m._ponerle(self, m._tela_de(self))
			elif eqp.has(k) and EQ.aguanta(q) > EQ.aguanta(eqp[k]) + 0.2:
				l.erase(it)
				m.anota("se pone algo mejor")
				if eqp[k] != null:
					if not EQUIPO.es_fija(str(eqp[k].id)):
						l.append(m.LLEVAR.suelta(eqp[k]))
				eqp[k] = q
				if k == "pack":
					lugares = int(gd.slots)
				m._ponerle(self, m._tela_de(self))
			continue
		if t == "municion" and str(df.get("caliber", "")) == str(m.BOTIN.calibre(arma)) and EQ.BALA.get(str(df.get("ammo_type", "std")), 0.0) > EQ.BALA.get(bala, 0.0):      # balas mejores para la suya
			bala = str(df.ammo_type)
			l.erase(it)
			m.anota("carga balas mejores")
			if activo:
				_armarse(arma)
			else:
				m.por_armar(self)
			continue
		if m.botin.valor_de(id) < 20 or t == "municion":
			continue
		if t == "pieza" and PZ.admite(arma, id.substr(3)) and not piezas.has(str(PZ.ficha(id.substr(3)).s)):      # le sirve: la monta
			piezas[str(PZ.ficha(id.substr(3)).s)] = id.substr(3)
			l.erase(it)
			if activo:
				_armarse(arma)
			else:
				m.por_armar(self)
			continue
		if ocupados() + _casillas(id, int(it[1])) <= lugares:
			l.erase(it)
			var puesto := false
			for b in bolsa:
				if b[0] == id:
					b[1] = int(b[1]) + int(it[1])
					puesto = true
			if not puesto:
				bolsa.append(it)
	m.botin.vaciar(c)

func _armarse(id: String) -> void:
	a.give_weapon("primary", id)
	m.cargar_arma(self)
	a.equip_now("primary")
	m.juego.vestir(a)

var _sigue_t := 0.0
## El que no manda: entra con los demás, revisa lo que hay en el cuarto donde están (si le toca cuidar, mira la puerta), y si el otro camina lo sigue en columna.
func _en_equipo(dt: float) -> void:
	var j = esc.jefe()
	var g: Vector3 = j.pos()
	var k: int = esc.orden(self)
	var t: float = m.transcurrido
	var pt := str(plan.get("t", ""))
	if not j._viaje.is_empty() and j._viaje.fase in ["espera", "entra", "adentro"] and _viaje.is_empty() and j.piso() == piso():
		_soltar_mueble()
		plan = {"t": "cuida", "pos": g}
		_viaje = {"asc": j._viaje.asc, "k": j._viaje.k, "fase": "ir", "t": 0.0}
		return
	var d := pos().distance_to(g)
	var mismo := absf(g.y - pos().y) < 1.0
	if str(j.plan.get("t", "")) == "salida" and mismo and d < 16.0:      # se van todos juntos
		if pt != "salida":
			_soltar_mueble()
			plan = {"t": "salida", "e": j.plan.e, "pos": j.plan.e.para(self)}
			meta = mini(meta, maxi(valor(), 200))
			quiere = 0.0
		_hacer(dt)
		return
	if str(j.plan.get("t", "")) == "bordo" and piso() == torre.plantas + 1 and mismo:      # se van todos juntos
		if pt != "bordo":
			_soltar_mueble()
			plan = {"t": "bordo", "pos": m.punto_heli(self)}
			meta = mini(meta, maxi(valor(), 200))                      # si el que manda ya se fue, no se arrepiente
			quiere = 0.0
		_hacer(dt)
		return
	var pu: Dictionary = esc.puesto(self)
	if not pu.is_empty() and mismo:                                   # entrando a un cuarto
		_soltar_mueble()
		if t >= float(pu.sale):
			plan = {"t": "domina", "pos": pu.pos, "mira": pu.mira, "radio": 0.6, "hasta": t + 5.0}
			_hacer(dt)
		else:
			_fija = pu.mira
		return
	if pt == "domina":
		plan = {}
		pt = ""
	if pt == "acecho" and plan.has("eq") and t < float(plan.get("hasta", 0.0)) and d < 18.0:
		_hacer(dt)
		return
	if pt == "mueble" and mismo and d < 16.0 and t < float(plan.get("hasta", 0.0)) and j._huye_t <= 0.0:
		_hacer(dt)
		return
	_soltar_mueble()
	if mismo and d < 9.0 and not _guardia and alerta < 4.5 and j._huye_t <= 0.0 and str(j.plan.get("t", "")) in ["mueble", "sala", "acecho", ""] and ocupados() < lugares:
		var c = _elegir_mueble(piso(), true)
		if c == null and alerta <= 0.0 and str(j.plan.get("t", "")) != "acecho":      # en este cuarto ya está: algo de al lado, sin alejarse
			c = _elegir_mueble(piso())
			if c != null and c.p.distance_to(g) > (13.0 if esc.estilo in ["saqueo", "saco"] else 9.0):
				c = null
		if c != null:
			c.quien = self
			plan = {"t": "mueble", "c": c, "pos": m.botin.frente(c), "hasta": t + 20.0}
			_hacer(dt)
			return
	plan = {"t": "cuida", "pos": g}
	var lejos_ := 1.7 + 0.75 * k
	if d > lejos_ + 0.7 or not mismo:                                # en columna: rehace el camino sólo si el otro se fue lejos de donde lo buscaba
		if ri >= ruta.size() or (_destino.distance_to(g) > 2.6 and t > _sigue_t):
			_sigue_t = t + 1.4
			_ir(nav.al_lado(g, 1.0 + 0.45 * k))
		return
	if j.ri < j.ruta.size():
		if d < lejos_ and ri < ruta.size():
			ri = ruta.size()
		return
	if t > float(get_meta("cuida_t", 0.0)):                          # parados: cada uno mira por una entrada distinta
		set_meta("cuida_t", t + randf_range(3.0, 6.0))
		var am: Array = torre.ambiente(pos())
		var l: PackedVector3Array = SALAS.entradas(am[0], am[1])
		if not l.is_empty():
			set_meta("cuida_a", l[(k + randi() % 2) % l.size()])
		if d < 1.1:
			var p: Vector3 = nav.al_lado(g, 2.8)
			if p.distance_to(g) > 1.2:
				_ir(p)
	_agacha = q.sigilo > 0.5
	_oido = get_meta("cuida_a", pos() + (pos() - g).normalized() * 6.0)

# ------------------------------------------------------------------------------------------------ esconderse e irse

## Un rincón para esperar en este piso: a oscuras, cubierto y que no sea en medio del paso.
func _rincon(de: Vector3) -> Vector3:
	var mejor := pos()
	var mv := -1e9
	for _i in 9:
		var p: Vector3 = nav.azar_cerca(pos(), 9.0)
		if absf(p.y - pos().y) > 0.5:
			continue
		var i: int = nav.cerca(p)
		var v: float = (1.0 - torre.claridad(p)) * 5.0 + nav.cobertura(i, de - p) * 1.6 - p.distance_to(pos()) * 0.25 + randf() * 1.5
		if p.distance_to(de) < 3.5:
			v -= 4.0
		if v > mv:
			mv = v
			mejor = p
	return mejor

func _acechar(de: Vector3, seg: float) -> void:
	_soltar_mueble()
	var e: Dictionary = SALAS.emboscada(torre, pos(), de) if absf(de.y - pos().y) < 1.5 else {}
	if not e.is_empty() and randf() < 0.45 + q.sigilo * 0.45:       # al costado de la puerta: el que entra no lo ve hasta que ya está adentro
		plan = {"t": "acecho", "pos": e.pos, "hasta": m.transcurrido + seg, "mira": e.mira}
	else:
		plan = {"t": "acecho", "pos": _rincon(de), "hasta": m.transcurrido + seg, "mira": de}
	if q.sigilo > 0.7 and randf() < 0.6:                       # si tiene la llave de la luz a mano, la apaga: a oscuras juega él
		m.apagar_cerca(self)

## Se va: lejos de `de`, a otra ala o a otro piso, sin frenar a pelear. Busca un lugar que lo saque de la vista cuanto antes, y si está por la mitad de una pelea
## tira humo. `con` = a dónde se fue el resto del grupo.
func _irse(de: Vector3, con := Vector3.INF) -> void:
	_soltar_mueble()
	_soltar_manos()
	_huye_t = randf_range(4.0, 7.0)
	_asoma = {}
	if humo > 0 and activo and ve and pos().distance_to(de) > 4.0 and randf() < 0.7:
		_lanzar(pos().lerp(de, 0.45), "smoke")
		m.anota("humo para irse")
	var k := piso()
	var d := pos()
	if con != Vector3.INF:
		d = nav.al_lado(con, 2.0)
	elif randf() < 0.35 and k > 0 and k <= torre.plantas:
		d = _lugar_en(clampi(k + (1 if randf() < 0.65 else -1), 0, torre.plantas), false)
	else:
		var mv := -1e9
		for _i in 9:
			var p: Vector3 = nav.azar_cerca(pos() + (pos() - de).normalized() * 8.0, 9.0)
			var v := p.distance_to(de) - p.distance_to(pos()) * 0.45 + (0.0 if torre.linea(p + Vector3(0, 1.3, 0), de + Vector3(0, 1.3, 0)) else 5.0)
			if absf(p.y - pos().y) < 0.5 and v > mv:
				mv = v
				d = p
	plan = {"t": "sale", "pos": d, "hasta": m.transcurrido + 14.0}
	_ir(d)

# ------------------------------------------------------------------------------------------------ pelear

## La cuenta de siempre: ¿le gano a éste, desde acá, con lo que tengo? Se rehace cada segundo y pico, y apenas algo cambia (me pegaron, cayó uno de los míos).
func _medir() -> void:
	_mide_t = m.transcurrido + randf_range(1.0, 1.8)
	_vida_m = vida()
	if ve and mem._ene >= 0:
		_junar(mem._ene)
	var x: float = RIESGO.chance(self, blanco) + _ojimetro - RIESGO.corte(self)
	_animo = "huye" if x < -0.12 else ("aguanta" if x < 0.07 else "aprieta")

func _peleando(sin_balas: bool) -> void:
	if ve and _callado():
		return
	if ve and plan.has("corta"):                                          # lo encontró cortando el pastel: tira desde el marco, entrando y saliendo de la tajada
		var i := clampi(ri, 1, ruta.size() - 1)
		_asoma = {"casa": ruta[i - 1], "afuera": ruta[i], "lado": signf((ruta[0] - plan.v.p).dot((plan.v.n as Vector3).cross(Vector3.UP))), "t": 1.3, "fuera": true, "hasta": 9.0}
		plan = {}
		_parar()
		esc.asalto = {}
	if _huye_t > 0.0:
		if llego():
			_huye_t = 0.0
		return
	if m.transcurrido > _mide_t or vida() < _vida_m - 0.16:
		_medir()
	if _animo == "huye" and (ve or perdido_t < 2.0):
		if ve and pos().distance_to(ult) < 4.5 and RIESGO.mira_a(blanco, self) and randf() < 0.85:      # lo tiene encima: darse vuelta es peor
			if not plan.has("acorralado"):
				plan.acorralado = true
				m.anota("acorralado, pelea")
		else:
			if gran > 0 and randf() < q.granada * 0.6 and ve and humo <= 0:
				_lanzar(ult)
			m.anota("se retira")
			_irse(ult)
			esc.retirada(self, ult)
			return
	if sin_balas and _cubre_t <= 0.0:
		var c: Array = nav.buscar_cobertura(pos(), ult)
		if c[0] >= 0:
			_ir(nav.punto(c[0]))
			_agacha = c[1] == 1
			_cubre_t = randf_range(1.6, 3.0)
		return
	if ve:
		if _asoma.is_empty() and _cubre_t <= 0.0 and activo and randf() < (0.34 if _animo == "aguanta" else 0.09 + q.sigilo * 0.12):
			_buscar_esquina()
		return
	if perdido_t > 2.0 and vida() < 0.60 and _huye_t <= 0.0 and _ocup <= 0.0 and not torre.linea(ult + Vector3(0, 1.4, 0), pecho()) and _curarse():      # cortó el contacto: a cubierto, se venda
		return
	if perdido_t < 0.7 or _reac_hecha:
		if plan.get("t", "") in ["caza", "acecho", "ver", "sale"]:
			if plan.t == "caza" and pos().distance_to(plan.pos) < 1.6:
				var p: Vector3 = plan.pos
				plan = {}
				perdido_t = 9.0                                         # llegó y no hay nadie: lo busca cuarto por cuarto, o lo deja ir
				blanco = null
				mem.revisado(p, m.transcurrido)
				if randf() < 0.30 + q.caza * 0.65 and _animo != "huye" and vida() > 0.35:
					_registrar(p, 1 + roundi(q.caza * 2.0))
				return
			_hacer(0.0)
		return
	# lo perdió de vista: una sola decisión, la suya
	_reac_hecha = true
	_asoma = {}
	a.lean_in = 0.0
	var d: float = pos().distance_to(ult)
	if gran > 0 and activo and absf(ult.y - pos().y) < 1.0 and d > 4.5 and d < 15.0 and randf() < q.granada * 0.75:
		_lanzar(ult)
		if q.sigilo > 0.6:                                          # granada y desaparece
			_irse(ult)
			return
	var i := mem.de(blanco.a.get_instance_id())                       # para dónde iba cuando lo vio por última vez
	_huia = mem.hacia[i] if i >= 0 and mem.hacia[i].length() > 0.8 else ult - pos()
	var x := {"aprieta": 0.55 + q.caza * 0.45, "aguanta": 0.10 + q.caza * 0.20, "huye": 0.0}[_animo] as float
	if randf() < x:
		_perseguir(0.25 + q.sigilo * 0.55)
	elif _animo == "huye" or randf() < q.huye * 0.35:
		_irse(ult)
	elif esc.vivos() < 2 or not esc.emboscar(self, ult, randf_range(5.0, 9.0) + q.espera * 8.0):
		_acechar(ult, randf_range(3.0, 6.0) + q.espera * 9.0)

## Se queda apuntando a donde está el otro, desde un lugar cubierto (fija mientras los demás se mueven).
func esperar_a(donde: Vector3, seg: float) -> void:
	if _huye_t > 0.0 or ve:
		return
	_soltar_manos()
	_acechar(donde, seg)
	plan.eq = true

## El grupo se va: éste sale dentro de `seg` segundos (mientras tanto, sigue tirando).
func se_va_en(seg: float, de: Vector3, a_donde := Vector3.INF) -> void:
	if _huye_t > 0.0 or not vivo or afuera:
		return
	_sale_t = m.transcurrido + maxf(seg, 0.01)
	_sale_a = a_donde
	_oido = de

## Va a buscarlo donde lo vio por última vez: derecho, o (con probabilidad `r`) dando la vuelta para caerle por otro lado.
func _perseguir(r: float) -> void:
	_soltar_mueble()
	plan = {"t": "caza", "pos": ult, "hasta": m.transcurrido + 14.0}
	if randf() < r and pos().distance_to(ult) > 3.5:
		var v: PackedVector3Array = nav.rodeo(pos(), ult)
		if v.size() > 2:
			plan.rodeo = true
			plan.hasta += 8.0
			ruta = v
			ri = 0
			_destino = ult
			_ir_t = m.transcurrido + 1.5
			_atajo_t = 0.0

## El compañero está peleando con alguien que este no ve: lo ayuda por el otro lado en vez de amontonarse en la misma puerta.
## `r` = cuánto se inclina por dar la vuelta (0 = derecho).
func apoyar(quien, r := 0.9) -> void:
	if ve or not vivo or afuera or _huye_t > 0.0 or not _viaje.is_empty() or _ocup > 0.0 and _ocup_que == "cura" or vida() < 0.4 or bool(plan.get("rodeo", false)):
		return
	if plan.get("t", "") == "caza" and m.transcurrido < float(plan.get("hasta", 0.0)) - 6.0:
		return
	_soltar_manos()
	blanco = quien
	ult = quien.pos()
	var dijo := 0
	for c in esc.l:
		if c != self and c.ve and c.blanco == quien:
			dijo = c.a.get_instance_id()
	mem.anotar(MEM.ULTIMA_POSICION, ult, 0.7, MEM.AVISO, m.transcurrido, pos(), quien.a.get_instance_id(), dijo)
	perdido_t = 1.0
	_reac_hecha = true
	_perseguir(r)

func _lanzar(p: Vector3, que := "frag") -> void:
	if not activo or a.busy() or _gran_t > 0.0:
		return
	_gran_t = 1.5
	_gran_a = p
	match que:
		"stun": aturd -= 1
		"smoke": humo -= 1
		_: gran -= 1
	a.grenades[que] = 1
	a.grenade_kind = que
	m.anota("tira " + {"stun": "aturdidora", "smoke": "humo"}.get(que, "granada"))

## Inclinación con que hay que tirarla para que caiga a `d` metros (la misma cuenta que c90_actor.grenade_velocity).
static func _pitch_granada(d: float) -> float:
	var mejor := 0.0
	var md := 1e9
	for i in 14:
		var e := -0.55 + i * 0.1
		var vy := 3.2 + 9.0 * sin(e)
		var t := (vy + sqrt(vy * vy + 2.0 * 9.8 * 1.65)) / 9.8
		var x := 9.0 * cos(e) * t + 1.45                         # sale de la mano, adelante, y rueda un poco
		if absf(x - d) < md:
			md = absf(x - d)
			mejor = e
	return mejor

## Una esquina para tirar asomándose: un punto cubierto y, al lado, otro desde donde se lo ve.
func _buscar_esquina() -> void:
	var c: Array = nav.buscar_cobertura(pos(), ult, 5.0)
	if c[0] < 0:
		return
	var casa: Vector3 = nav.punto(c[0])
	var hacia := ult - casa
	hacia.y = 0.0
	hacia = hacia.normalized()
	var der := hacia.cross(Vector3.UP)
	if c[1] == 1:                                               # cobertura baja: se para a tirar y se agacha
		_asoma = {"casa": casa, "afuera": casa, "lado": 0.0, "t": 0.0, "fuera": false, "hasta": 9.0}
	else:
		for s in ([1.0, -1.0] if randf() < 0.5 else [-1.0, 1.0]):
			var p: Vector3 = casa + der * s * 0.75
			if nav.recto(casa, p) and torre.linea(p + Vector3(0, OJO, 0), ult + Vector3(0, 1.2, 0)):
				_asoma = {"casa": casa, "afuera": p, "lado": s, "t": 0.0, "fuera": false, "hasta": 9.0}
				break
	if not _asoma.is_empty():
		_ir(casa)

func _pelear(dt: float, dir: Vector3, dist: float, fw: Vector3, w) -> void:
	var inp = a.inp
	if _callado():                                             # quieto, con la mira puesta
		return
	if _huye_t > 0.0:                                          # corre; si lo tiene enfrente y cerca, igual tira
		_andar(dt, inp)
		if ve and dist < 7.0:
			_gatillo(dt, dir, dist, fw, w)
		return
	if _asoma.is_empty() or _cubre_t > 0.0:
		super._pelear(dt, dir, dist, fw, w)
		return
	var e := _asoma
	e.hasta -= dt
	if e.hasta <= 0.0 or dist < 2.5:
		_asoma = {}
		a.lean_in = 0.0
		return
	if ri < ruta.size():                                       # todavía va hacia la esquina
		_andar(dt, inp)
		_gatillo(dt, dir, dist, fw, w)
		return
	e.t -= dt
	if e.t <= 0.0:
		e.fuera = not e.fuera
		e.t = randf_range(0.9, 1.9) if e.fuera else randf_range(0.6, 1.5 + q.sigilo)
	var p: Vector3 = e.afuera if e.fuera else e.casa
	var d := p - pos()
	if Vector2(d.x, d.z).length() > 0.12:
		inp.move = Vector2(d.x, -d.z).normalized() * 0.5
	a.lean_in = float(e.lado) if e.fuera else 0.0
	inp.crouch = not e.fuera
	if e.fuera:
		_gatillo(dt, dir, dist, fw, w)

## Sólo la parte del gatillo de la pelea de siempre.
func _gatillo(dt: float, dir: Vector3, dist: float, fw: Vector3, w) -> void:
	var mv: Vector2 = a.inp.move
	var cr: bool = a.inp.crouch
	var c0 := _cubre_t
	var r0 := ri
	var mt := _mov_t
	_mov_t = 1.0
	var mv0 := _mov
	_mov = Vector3.ZERO
	_cubre_t = 0.0
	var o0 := orden
	orden = {}
	super._pelear(0.0 if dt <= 0.0 else dt, dir, dist, fw, w)
	orden = o0
	_cubre_t = c0
	_mov = mv0
	_mov_t = mt
	ri = r0
	a.inp.move = mv
	a.inp.crouch = cr

# ------------------------------------------------------------------------------------------------ cuerpo de verdad

func _prisa() -> float:
	if _huye_t > 0.0 or _cubre_t > 0.0:
		return 1.0
	if not _viaje.is_empty():
		return 0.7
	var p := lerpf(1.0, 0.62, q.sigilo)
	if plan.has("corta"):
		return 0.62
	if plan.has("mira") and str(plan.get("t", "")) == "sala":         # entrando con los suyos: decidido
		return 0.95
	if esc.estilo == "saco" and str(plan.get("t", "")) in ["ver", "caza", "sala", "domina"]:
		return 1.0
	match str(plan.get("t", "")):
		"ver", "caza": p = lerpf(1.0, 0.45, q.sigilo) if not plan.get("rodeo", false) else lerpf(1.0, 0.72, q.sigilo)      # el agresivo corre al ruido; el sigiloso se acerca despacio; el que rodea se apura
		"sala": p = lerpf(1.0, 0.58, maxf(q.sigilo, 0.45 if int(plan.get("busca", 0)) > 0 else 0.0))
		"acecho": p = 0.55
		"cuida": p = 1.0 if pos().distance_to(esc.jefe().pos()) > 5.0 else 0.72
		"domina": p = 0.9
		"bordo", "auto", "salida": p = 0.95
	if alerta > 0.0 and _oido != null and q.caza < 0.8:
		p = minf(p, 0.55)
	if m.tiempo < 60.0 + (torre.plantas + 1 - piso()) * 9.0 and str(plan.get("t", "")) in ["subir", "cuida", "bordo", "salida"]:      # se va el último helicóptero: corren todos
		p = 1.0
	return p

func tick(dt: float) -> void:
	var inp = a.inp
	if _gran_t > 0.0:
		_gran_t -= dt
		inp.move = Vector2.ZERO
		inp.fire = false
		var d := _gran_a - pos()
		var f := Vector2(d.x, -d.z)
		if f.length() > 0.1:
			inp.aim = f.normalized()
		a.pitch = _pitch_granada(f.length())
		inp.grenade = _gran_t > 1.1 and _gran_t < 1.42                # apretar, apuntar y soltar
		return
	inp.grenade = false
	if _ocup > 0.0:
		inp.move = Vector2.ZERO
		inp.fire = false
		var d := _mira_a - pos()
		if Vector2(d.x, d.z).length() > 0.15:
			inp.aim = Vector2(d.x, -d.z).normalized()
		_manos(dt)
		_piensa -= dt
		if _piensa <= 0.0 and hay_turno(3):
			_piensa = 0.2
			_pensar(0.2)
		return
	if not ve and blanco != null:                                      # la puntería de la base se recalcula con la velocidad del otro: si no lo ve, queda la que tenía
		_err_t = maxf(_err_t, dt * 2.0)
	super.tick(dt)
	_puertas()
	_esquina(dt)
	_reojo(dt)
	if _fija != Vector3.INF and not ve and _gran_t <= 0.0:                # apunta por el hueco (o a su sector) aunque camine para otro lado
		var d := _fija - pos()
		if Vector2(d.x, d.z).length() > 0.3:
			inp.aim = Vector2(d.x, -d.z).normalized()
	if inp.fire and _amigo_delante():
		inp.fire = false
	_hacer_lugar(inp)

## Los del mismo grupo se atraviesan para no trabarse en las puertas, pero dos personas no ocupan el mismo lugar: si quedan encimados, éste se corre.
func _hacer_lugar(inp) -> void:
	if not _viaje.is_empty():
		return
	for c in esc.cerca(self, 0.66):
		if not c.activo:
			continue
		var w := Vector3(pos().x - c.pos().x, 0, pos().z - c.pos().z)
		var d := w.length()
		w = w / d if d > 0.05 else Vector3(1, 0, 0).rotated(Vector3.UP, TAU * esc.l.find(self) / 4.0)
		for g in [0.0, 1.1, -1.1]:
			var x := w.rotated(Vector3.UP, g)
			if nav.pisable(pos() + x * 0.45):
				var mv := Vector2(x.x, -x.z) * (1.0 - d / 0.8)
				inp.move = (inp.move + mv).limit_length(maxf(inp.move.length(), 0.6))
				return

## ¿Uno de los suyos está justo en la línea de tiro? Espera a que pase.
func _amigo_delante() -> bool:
	if blanco == null or esc.l.size() < 2:
		return false
	var fw: Vector3 = a.aim_world()
	var d := pos().distance_to(blanco.pos())
	for c in esc.cerca(self, d):
		if c.activo:
			var w: Vector3 = c.pos() - pos()
			var x := w.dot(fw)
			if x > 0.3 and (w - fw * x).length() < 0.32:
				return true
	return false

## Al caminar no mira sólo adelante: cada tanto le echa un ojo a la puerta de al lado, y más si oyó algo.
func _reojo(dt: float) -> void:
	_oj_t -= dt
	if ve or _huye_t > 0.0 or ri >= ruta.size() or (blanco != null and perdido_t < 1.2):
		_oj = Vector3.INF
		return
	if _oj_t <= 0.0:
		if _oj != Vector3.INF:
			_oj = Vector3.INF
			_oj_t = randf_range(1.0, 3.2) * (0.6 if alerta > 0.0 else 1.0)
		else:
			_oj_t = randf_range(0.45, 0.85)
			var am: Array = torre.ambiente(pos())
			var fr := Vector3(a.inp.move.x, 0, -a.inp.move.y).normalized()
			var mv := 7.0
			for e in SALAS.entradas(am[0], am[1]):
				var d := e - pos()
				d.y = 0.0
				var g := absf(fr.signed_angle_to(d.normalized(), Vector3.UP)) if d.length() > 0.6 and fr.length() > 0.5 else 0.0
				if g > 0.35 and g < 1.75 and d.length() < mv:
					mv = d.length()
					_oj = e
	if _oj != Vector3.INF:
		var d := _oj - pos()
		if Vector2(d.x, d.z).length() > 0.5:
			a.inp.aim = Vector2(d.x, -d.z).normalized()

## Las puertas cerradas del camino se abren (el agresivo, a las patadas si está peleando).
var _puerta_t := 0.0
func _puertas() -> void:
	if m.transcurrido < _puerta_t or ri >= ruta.size():
		return
	var v = torre.puerta_cerrada(pos() + a.velocity.normalized() * 0.35, 1.0)
	if v == null:
		return
	_puerta_t = m.transcurrido + 1.1
	var n = torre.nodo_puerta(v)
	if n == null:
		return
	if v.has("llave") and n.locked:
		if not tiene(str(v.llave)):
			_sin_tarjeta()
			return
		n.locked = false
		torre.abrio_llave.emit(str(v.llave), a)
	if alerta > 2.0 and (q.sigilo < 0.35 and blanco != null or esc.estilo == "saco") and a.has_method("door_kick") and n.can_kick():
		a.door_kick(n)
	elif not a.busy():
		a.door_open(n)

## Cerrada con llave y no la tiene: deja lo que iba a buscar ahí y piensa en otra cosa.
func _sin_tarjeta() -> void:
	if plan.has("c"):
		_vistos[plan.c] = true
	_soltar_mueble()
	plan = {}
	ruta = PackedVector3Array()

## Dobla una esquina despacio y asomándose, no de cuerpo entero.
func _esquina(dt: float) -> void:
	if ve or not _asoma.is_empty() or _huye_t > 0.0:
		return
	if plan.has("corta"):                                              # el torso, hacia la tajada que va descubriendo
		a.lean_in = move_toward(a.lean_in, 0.8 * signf((ruta[0] - plan.v.p).dot((plan.v.n as Vector3).cross(Vector3.UP))) if not ruta.is_empty() else 0.0, dt * 4.0)
		return
	var lado := 0.0
	if (alerta > 0.0 or q.sigilo > 0.65) and ri < ruta.size() - 1 and str(plan.get("t", "")) in ["ver", "caza", "acecho", "mueble", "sala"]:
		var u := ruta[ri] - pos()
		var v := ruta[ri + 1] - ruta[ri]
		u.y = 0.0
		v.y = 0.0
		if u.length() < 1.3 and u.length() > 0.05 and v.length() > 0.05:
			var g := u.normalized().signed_angle_to(v.normalized(), Vector3.UP)
			if absf(g) > 0.75:
				lado = -signf(g)                                       # gira a la izquierda = se asoma a la izquierda
	a.lean_in = move_toward(a.lean_in, lado, dt * 5.0)

# ------------------------------------------------------------------------------------------------ simulado

## Lo que hizo en estos `dt` segundos. Lo llama la agenda del director cuando le toca (de ocho veces por segundo a una), no en todos los cuadros.
func lejos(dt: float) -> void:
	var w = a.weapon()
	if w != null and w.reloading:
		w.tick(dt)
	if a.injuries.bleeding > 0.0:                                      # lo que sangra, sangra igual aunque nadie lo mire
		a.health -= a.injuries.bleeding * dt * a.mej.aguante
		if a.health <= 0.0:
			m.baja_lejos(self, _lo_hirio)
			return
	if _ocup > 0.0:
		_manos(dt)
	elif not ve or _huye_t > 0.0 or _cubre_t > 0.0:                    # el que se escapa o busca con qué taparse camina aunque lo tenga a la vista
		_camina_lejos(dt)
	a.velocity = Vector3.ZERO
	_pienso += dt
	_piensa -= dt
	if _piensa <= 0.0 and vivo and not afuera:
		_piensa = randf_range(0.3, 0.42)
		dt = _pienso
		_pienso = 0.0
		_pensar(dt)
	if ve and blanco != null and vivo and not afuera:
		_tirotea_lejos(dt)

## Avanza por su camino de a pasos de un cuarto de segundo: aunque se lo calcule una vez por segundo, no se saltea una puerta ni deja de sonar una pisada.
func _camina_lejos(dt: float) -> void:
	var prisa := _prisa()
	var v: float = 2.75 * (1.0 if alerta <= 0.0 else 0.8) * a.lastre * (0.62 if prisa < 0.7 and _huye_t <= 0.0 else 1.0)      # el sigiloso tarda más también cuando no se lo ve
	while dt > 0.0 and ri < ruta.size():
		var p0: Vector3 = a.global_position
		var p := p0
		var falta := v * minf(dt, 0.25)
		dt -= 0.25
		while falta > 0.0 and ri < ruta.size():
			var d := ruta[ri] - p
			var l := Vector2(d.x, d.z).length()                       # en planta: al pie de una escalera el punto y el escalón no tienen la misma altura
			if l <= falta:
				p = ruta[ri]
				ri += 1
				falta -= l
			else:
				p += d / l * falta
				falta = 0.0
			if l > 0.05:
				a.aim_dir = Vector2(d.x, -d.z) / l
		p.y = PASOS.altura(p.x, p.z, p.y)
		a.global_position = p
		var u = torre.puerta_cerrada(p, 0.75)
		if u != null:
			var cruza: bool = torre.cruza_puerta(p0, p, u)
			if u.has("llave") and not tiene(str(u.llave)):
				if cruza:                                              # aunque nadie lo mire, sin la tarjeta la blindada no se pasa (0.99.4)
					a.global_position = p0
					_sin_tarjeta()
					return
			elif cruza or m.transcurrido > _puerta_t:
				_puerta_t = m.transcurrido + 0.8
				m.abre_lejos(self, u)
		m.paso_lejos(self, Vector2(p.x - p0.x, p.z - p0.z).length(), prisa)

## UN TIROTEO QUE NADIE VE: las mismas ráfagas, el mismo pulso, las mismas balas del cargador y la misma recarga que con cuerpo, y cada bala que pega pasa por la MISMA cuenta de
## placas y heridas (PROTE.absorbe, Injuries). Lo único que no hay es el rayo: si pega sale de `_da_en`, ajustada a lo que se midió con cuerpos de verdad (tests/duelo.tscn).
var _lo_hirio = null
var _en_raf := 0.0
func _tirotea_lejos(dt: float) -> void:
	var dir: Vector3 = blanco.pecho() - ojo()
	a.aim_dir = Vector2(dir.x, -dir.z).normalized()
	if visto_t < reac or not blanco.vivo or (_huye_t > 0.0 and dir.length() >= 7.0):      # corriendo sólo tira si lo tiene encima (_pelear)
		_en_raf = 0.0
		return
	if not arma_al_dia():
		_armarse(arma)
	var w = a.weapon()
	if w == null or w.reloading:
		return
	var dist := dir.length()
	_lejos_t -= dt
	while _lejos_t <= 0.0 and blanco != null and blanco.vivo and vivo:
		if w.mag <= 0:
			if not w.start_reload():                                 # se quedó sin nada: se va
				_irse(blanco.pos())
			return
		if _en_raf <= 0.0:                                          # empieza a tirar: lo que pegue se sabe cuando termina la ráfaga (si se contara de entrada, el primero en tirar ganaría siempre)
			_en_raf = randf_range(0.22, 0.55) if dist > 9.0 else randf_range(0.45, 0.9)
			_lejos_t += _en_raf
			continue
		var raf := _en_raf
		_en_raf = 0.0
		_lejos_t += randf_range(0.18, 0.55) * pausa_k * clampf(dist / 14.0, 0.5, 1.8)
		if SHOTS.fuego_amigo == 1 and _compa_en_medio(dir, dist):
			continue
		a.protegido = 0.0
		SONS.disparo(a, w, ojo())
		var o: Dictionary = SHOTS.de_arma(w)
		var e: float = lerpf(err0, err1, clampf(visto_t / 1.8, 0.0, 1.0)) * a.injuries.aim_penalty()
		if blanco.activo or blanco.es_jugador:                       # el otro está a la vista del jugador: bala de verdad
			var dd := dir.normalized().rotated(Vector3.UP, randfn(0.0, e)) + Vector3.UP * randfn(0.0, e * 0.6)
			w.mag -= 1
			for _i in int(o.pellets):
				SHOTS.fire(a.get_tree(), ojo(), dd if int(o.pellets) == 1 else dd.rotated(Vector3.UP, deg_to_rad(randfn(0.0, float(w.stats.spread) * 0.5))) + Vector3.UP * randfn(0.0, 0.02), float(w.stats.damage), a, a.hitbox_rids(), o)
			return
		var n := clampi(ceili(raf * minf(float(w.stats.rpm), 1200.0 if bool(w.stats.auto) else 300.0) / 60.0), 1, w.mag)
		w.mag -= n
		var p := _da_en(w, e, dist) * (0.35 if blanco.a_cubierto(pos()) else 1.0)
		var r = blanco
		var dano := 0.0
		for _i in n:
			var pp: float = p * (randf_range(0.6, 1.4) if int(o.pellets) > 1 else 1.0)
			for _j in int(o.pellets):
				if randf() < pp and r.a.health - dano > 0.0:
					dano += _bala_lejos(w, o, r, dist, dir.normalized(), dano)
		if dano > 0.0:
			m.director.despierta(r)
			r.herido_lejos(dano, self)

## QUÉ PARTE DE LOS TIROS DA EN EL OTRO. Medido con cuerpos (30/12/2026): la bala sale del caño y no del ojo, así que con un arma larga pasa a unos 20 cm del centro, por la derecha; de lejos
## el otro se movió o tapa un mueble. Fusil: 34 % a 4 m, 28 % a 9 m, 19 % a 16 m. Por eso el que tiene mejor pulso gana más por tirar primero que por acertar más.
const ANCHO := [0.17, 0.14, 0.11]             ## medio cuerpo, entre las dos piernas, la cara
const CORRIDO := {"pistol": 0.02, "smg": 0.23}
func _da_en(w, e: float, dist: float) -> float:
	var corr: float = CORRIDO.get("pistol" if str(w.stats.get("hold", "rifle")) == "pistol" else str(w.stats.get("class", "")), 0.20)
	var ab := sqrt(0.0025 + pow(dist * 0.65 * e, 2.0) + pow(dist * deg_to_rad(float(w.stats.spread)) * 0.2, 2.0))
	var an: float = ANCHO[_parte if blanco == _parte_de else 0]
	var y := (an - corr) / ab
	return 0.5 * (_acierta((an + corr) / ab) + signf(y) * _acierta(absf(y))) / (1.0 + pow(dist / 16.0, 1.5))
## Parte de los tiros que caen a menos de `x` desvíos del centro.
static func _acierta(x: float) -> float:
	return sqrt(1.0 - exp(-0.6366 * x * x))

## Dónde pega, según a dónde apunta (bot_tactico.gd · _adonde): al pecho, a las piernas cuando ve que la placa se lo frena, o a la cara.
const PEGA := [[["torso", 0.47, "mixamorig_Spine1"], ["pelvis", 0.29, "mixamorig_Hips"], ["leg", 0.13, "mixamorig_RightUpLeg"], ["arm", 0.09, "mixamorig_LeftArm"], ["head", 0.02, "mixamorig_Head"]],
	[["leg", 0.79, "mixamorig_LeftUpLeg"], ["torso", 0.09, "mixamorig_Spine"], ["pelvis", 0.06, "mixamorig_Hips"], ["foot", 0.03, "mixamorig_LeftFoot"], ["hand", 0.03, "mixamorig_RightHand"]],
	[["torso", 0.38, "mixamorig_Spine2"], ["head", 0.34, "mixamorig_Head"], ["arm", 0.20, "mixamorig_LeftArm"], ["neck", 0.08, "mixamorig_Neck"]]]
## Una bala que pegó, contra lo que el otro lleve puesto ahí. Devuelve la vida que saca (`ya`: la que le van sacando las anteriores de la misma ráfaga). Es la cuenta de Actor.take_damage.
func _bala_lejos(w, o: Dictionary, r, dist: float, dir: Vector3, ya: float) -> float:
	if r != _parte_de:
		_parte_de = r
		_parte = 0
		a.set_meta("frenadas", 0)
	elif _parte == 0 and int(a.get_meta("frenadas", 0)) >= se_aviva:
		_parte = 2 if se_aviva <= 3 and randf() < 0.3 else 1
	var z: Array = PEGA[_parte][0]
	var az := randf()
	for x in PEGA[_parte]:
		az -= float(x[1])
		if az <= 0.0:
			z = x
			break
	var g := float(w.stats.damage)
	var al: float = o.range
	if al > 0.0 and dist > al:
		g *= lerpf(1.0, 0.5, clampf((dist - al) / al, 0.0, 1.0))
	var info := {"type": "bullet", "zone": z[0], "bone": z[2], "dir": dir, "distance": dist, "damage": g, "shooter": a, "pellets": int(o.pellets), "ammo_fx": o.ammo_fx}
	if o.has("fuerza"):
		info["fuerza"] = o.fuerza
	var fw: Vector3 = r.a.aim_world()
	r.a._yaw = atan2(fw.x, fw.z)                                       # el cuerpo dormido quedó mirando a cualquier lado: qué placa la recibe depende de esto
	r.a.model.basis = Basis(Vector3.UP, r.a._yaw)
	var q: float = g * float(Actor.ZONE_MULT.get(z[0], 1.0))
	r.a.health -= ya                                                    # (lo que frena la placa no mata: la cuenta mira la vida que queda)
	q -= PROTE.absorbe(r.a, str(z[0]), q, info)
	r.a.health += ya
	if int(info.get("freno", -1)) == 2:
		a.set_meta("frenadas", int(a.get_meta("frenadas", 0)) + 1)
		r._lejos_t = maxf(r._lejos_t, 0.45 if str(info.get("pieza", "")) in ["helmet", "cara"] else 0.18)      # le duele: corta la ráfaga (dolio)
	var evita: bool = info.has("armor_block") and randf() < float(info.armor_block) * 0.8
	return maxf(q * 0.5 + (0.0 if evita else r.a.injuries.process(r.a, info)), 0.0)

## Lo hirieron en una pelea que nadie vio (`dano`: lo que ya pasó por las placas): casi siempre alguno corta y se va, como pasa entre personas. (La gente no se mata en diez segundos.)
func herido_lejos(dano: float, por) -> void:
	if not vivo:
		return
	a.health -= dano
	_lo_hirio = por
	alerta = 5.0
	if a.health <= 0.0:
		m.baja_lejos(self, por)
		return
	if ve and blanco == por:
		_oido = por.pos()
	else:                                                              # sintió de qué lado vino, nada más
		_sintio(por.pos() - pos())
	if activo or _huye_t > 0.0:
		return
	var de: Vector3 = ult if ve and blanco == por else _golpe_a
	if _golpe and de == Vector3.INF:
		return
	var x: float = RIESGO.corte(self) - RIESGO.chance(self, por) - _ojimetro
	if randf() < (0.10 + q.huye * 0.20 + clampf(x * 2.2, 0.0, 0.6) + (0.2 if vida() < 0.45 else 0.0)) * (0.6 if m.director.barrio >= 0 else 1.0):
		m.anota("se retira")
		_golpe = false
		_irse(de)
		esc.retirada(self, de)
		blanco = null
		ve = false
		_ciego_t = 3.0

# ------------------------------------------------------------------------------------------------ ascensor

func _en_ascensor(dt: float) -> void:
	var v := _viaje
	var asc = v.asc
	v.t += dt
	var k := piso()
	var frente: Vector3 = asc.puerta_en(k) + Vector3(0, 0, asc.lado * 1.15)
	if v.t > 60.0 or (v.fase in ["ir", "espera"] and (ve or asc.clausurado > 0.0)):
		_viaje = {}
		plan.a_pie = true
		return
	match str(v.fase):
		"ir":
			if pos().distance_to(frente) < 0.9:
				v.fase = "espera"
				asc.pedir(k, a)
			else:
				_caminar_a(frente)
		"espera":
			_oido = asc.puerta_en(k)
			if asc.piso == k and asc.estado == "abierto":
				v.fase = "entra"
				_ir(asc.cabina_en(k))
			elif asc.estado == "quieto" and asc.piso != k:
				asc.pedir(k, a)
			elif asc.piso == k and asc.estado in ["quieto", "cierra"]:
				asc.pedir(k, a)
		"entra":
			if asc.adentro(pos()) and absf(pos().z * asc.lado - 1.0) < 0.55:
				v.fase = "adentro"
				asc.pedir(int(v.k), a)
				ruta = PackedVector3Array()
			elif not (asc.piso == k and asc.estado == "abierto") and not asc.adentro(pos()):
				v.fase = "espera"
				_ir(frente)
			else:
				_caminar_a(asc.cabina_en(k))
		"adentro":
			_oido = asc.puerta_en(k)
			if k == int(v.k) and asc.piso == k and asc.estado == "abierto":
				v.fase = "sale"
				_ir(asc.puerta_en(k) + Vector3(0, 0, asc.lado * 1.4))
			elif asc.estado == "quieto" and asc.cola.is_empty():
				asc.pedir(int(v.k), a)
		"sale":
			if not asc.adentro(pos()) and absf(pos().z) > 2.3:
				_viaje = {}
				plan = {}
			elif ri >= ruta.size():
				_ir(asc.puerta_en(k) + Vector3(0, 0, asc.lado * 1.4))
