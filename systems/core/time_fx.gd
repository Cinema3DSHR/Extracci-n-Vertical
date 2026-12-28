extends Node
## Sacudida de cámara (autoload «TimeFx»): quien explota, golpea o cae la pide y la cámara la escucha. El juego va SIEMPRE a su
## velocidad: no hay cámara lenta, y los golpes ya no frenan el reloj (frenaban a todos, aunque pelearan dos rivales lejos).

signal shake_requested(amount: float)

func shake(amount: float) -> void:
	shake_requested.emit(amount)
