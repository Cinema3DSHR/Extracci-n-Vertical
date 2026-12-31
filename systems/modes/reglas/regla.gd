extends RefCounted
## Lo que un MODO le agrega al árbitro (systems/modes/partida.gd): qué se disputa, a dónde manda a los bots, quién puede volver y qué se lee en pantalla.
## Los modos nuevos son una clase chica cada uno, en esta carpeta; los de siempre (duelo, conquista, vagones, colina, bomba, maletín, caza, todos) siguen adentro
## de partida.gd. Un modo nuevo: heredar de acá, anotarlo en partida.REGLAS y en data/modos.json. Sin class_name (paquete de código).

var m                                    ## partida.gd

func preparar() -> void: pass            ## antes de que haya gente
func empezar() -> void: pass             ## ya están todos parados en su lugar
func tic(_dt: float) -> void: pass
func segundo() -> void: pass
func cayo(_b, _por, _info: Dictionary) -> void: pass
func volvio(_b) -> void: pass            ## recién puesto en su lugar (también al empezar)
func puede_volver(_b) -> bool: return true
func orden(_b) -> Dictionary: return {}  ## vacío = patrulla de siempre
func orden_vale(_b, _o: Dictionary) -> bool: return true
func disputado(_eq: int) -> Array: return []      ## dónde está la pelea (para reaparecer cerca, nunca encima)
func zonas_vivas() -> Array: return []
func vale_lugar(_eq: int, _p: Vector3) -> bool: return true      ## ¿ese equipo puede volver a entrar ahí?
func vale_para(b, p: Vector3) -> bool: return vale_lugar(b.eq, p)      ## …y éste en particular
func lugar(_b) -> Vector3: return Vector3.INF      ## un lugar fijo para volver (al que levantan, vuelve donde cayó); INF = lo elige aparicion.gd
func espera(_b) -> float: return -1.0    ## s que espera el que cae; −1 = lo del modo
func rotulos() -> Array: return []       ## qué es cada número del marcador: [el del jugador, el del rival]
func por_tiempo() -> bool: return false  ## se terminó el reloj: true = ya lo resolvió
func valor(b) -> int: return b.bajas     ## el número de cada uno, en los modos sin equipos
func reloj() -> float: return m.tiempo
func marcas() -> Array: return []        ## [{p, icono, letra, col}] en el mundo
func frase() -> Array: return []         ## [texto, color]: qué hay que hacer ahora
func caido() -> String: return ""        ## en la pantalla de caído, en vez de «VOLVÉS EN…»
func medir() -> Dictionary: return {}
func terminar() -> void: pass
