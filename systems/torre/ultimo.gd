extends Node
## Llama a `que` al final del cuadro (process_priority alto). Sin class_name.
var que: Callable
func _process(_dt: float) -> void:
	que.call()
