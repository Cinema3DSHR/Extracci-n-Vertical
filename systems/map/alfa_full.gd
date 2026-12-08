class_name AlfaFull
extends RefCounted
## «Alfa Full»: copia EXACTA de la Torre Alfa (mismos datos: medidas, pisos, huecos, paredes, escaleras, ascensor, cráter,
## cajas, enemigos y colisiones) con imagen realista. Los datos salen de TorreAlfa.data(): si se cambia la Torre Alfa,
## Alfa Full cambia igual (siguen siendo el mismo mapa). Lo único propio es la imagen: AlfaFullBuilder y AlfaFullDetail.

static func data() -> Dictionary:
	var d := TorreAlfa.data().duplicate(true)
	d.name = "Alfa Full"
	d.style = "full"
	return d
