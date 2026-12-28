extends Node
## Ruido para los rivales (autoload «NoiseBus»). Todo lo que suena fuerte (correr, disparos, golpes, puertas, explosiones) llama emit_noise(posición, radio, fuente);
## la partida lo recibe y decide quién lo oye, con las paredes y los pisos de por medio (partida.gd, incursion.gd: _ruido).
signal heard(pos: Vector3, loudness: float, source: Node)

func emit_noise(pos: Vector3, radius: float, source: Node = null) -> void:
	if radius > 0.0:
		heard.emit(pos, radius, source)
