extends SceneTree
## Genera docs/ANIMACIONES_OPERADOR.md desde el registro único systems/actor/c90_anim_set.gd (ROLES, DEATHS, RELOADS).
## Uso: godot --headless --path . --script tools/anim_analisis/doc_animaciones.gd
## Así la documentación de «qué hace, para qué sirve y dónde está conectada cada animación» nunca se separa del código.

const SET := preload("res://systems/actor/c90_anim_set.gd")
const OUT := "res://docs/ANIMACIONES_OPERADOR.md"

func _init() -> void:
	var lib: AnimationLibrary = load("res://assets/anims/player_anims.res")
	var L := PackedStringArray()
	L.append("# Animaciones del operador — qué hace cada una, para qué sirve y dónde está conectada")
	L.append("")
	L.append("Generado por `tools/anim_analisis/doc_animaciones.gd` desde `systems/actor/c90_anim_set.gd` (no editar a mano: editar el registro y volver a generar).")
	L.append("Clips: `assets/anims/player_anims.res` (lista y recortes en `tools/anim_builder/anims.json`, originales en `mixamo-respaldo`).")
	L.append("Revisión visual: LABORATORIO DE ANIMACIONES → grupo **EN EL JUEGO · CONECTADAS** (cada papel con su clip) y **PROCEDURALES** (acciones con IK).")
	L.append("")
	L.append("Tipos: **clip** = animación tal cual · **clip+IK** = clip con las manos puestas en el arma por IK · **proc** = movimiento hecho por código (IK, sin clip) · **clip+proc** = clip de cuerpo y manos/arma por código.")
	L.append("`ref` = metros por segundo que recorre el clip a velocidad 1 (el código ajusta la velocidad de reproducción para que los pies no patinen).")
	L.append("")
	L.append("**Arma** (c90_anim_set.ARMA, qué hace el fusil durante el clip): **apunta** = IK en el hombro, puede disparar · **al_hombro** = IK en el hombro sin disparar (pasar a tendido y volver) · **en_mano** = el clip trae el arma en las manos · **espalda** = las manos hacen otra cosa: el fusil va primero a la espalda (el clip espera en su primer cuadro) y vuelve al terminar · **suelta** = muertes, el arma cae.")
	L.append("Auditoría de poses (brazo dentro del torso, arma atravesando el cuerpo): `docs/AUDITORIA_POSES.md`.")
	L.append("")
	L.append("| Papel | Clip(s) | Tipo | Arma | ref m/s | Qué hace | Para qué sirve / cuándo | Dónde está conectada |")
	L.append("|---|---|---|---|---|---|---|---|")
	var missing := PackedStringArray()
	for id in SET.ROLES:
		var r: Dictionary = SET.ROLES[id]
		var clip := str(r.clip)
		for c in clip.replace(" + (procedural)", "").split("/"):
			var cc := c.strip_edges()
			if cc != "" and not cc.begins_with("(") and not "…" in cc and lib and not lib.has_animation(cc):
				missing.append("%s (%s)" % [cc, id])
		var first := clip.replace(" + (procedural)", "").split("/")[0].strip_edges()
		var mode := "—" if first.begins_with("(") or "…" in first else SET.weapon_mode(first)
		L.append("| %s | `%s` | %s | %s | %s | %s | %s | %s |" % [id, clip, r.tipo, mode, str(r.ref), _esc(str(r.que)), _esc(str(r.para)), _esc(str(r.donde))])
	L.append("")
	L.append("## Muertes (elegidas por contexto y por hacia dónde empuja el último impacto)")
	L.append("")
	L.append("`c90_actor._die` → `c90_anim_set.pick_death(dirección, postura, causa)`: primero la animación y, cuando la cadera se viene abajo, el cuerpo se afloja (`c90_trapo`). Dirección de caída medida sobre el esqueleto (0 = adelante, + = derecha, ±180 = atrás).")
	L.append("")
	L.append("| Clip | Cae hacia (°) | Etiquetas | Velocidad | Se afloja a los (s) |")
	L.append("|---|---|---|---|---|")
	for d in SET.DEATHS:
		L.append("| `%s` | %d | %s | %.2f | %.2f |" % [d[0], int(d[1]), ", ".join(PackedStringArray(d[2])), d[3], (float(d[5]) - float(d[4])) / float(d[3])])
	L.append("")
	L.append("## Recarga por clase de arma (data/weapons.json → class)")
	L.append("")
	for c in SET.RELOADS:
		L.append("* **%s** → secuencia `%s` (`c90_moves.reload_pose`)" % [c, SET.RELOADS[c]])
	L.append("")
	L.append("## Controles en el mapa C90")
	L.append("")
	L.append("* Joystick izquierdo: poco = paso táctico lento (un pie por vez) · medio = caminar · a fondo = trotar. Derecho: apuntar.")
	L.append("* ◀ INCLINAR / INCLINAR ▶ (Q/E en teclado): tronco hacia ese lado; con «cambio de hombro automático» el fusil pasa al hombro de ese lado.")
	L.append("* TENDERSE / PARARSE (Z) · HOMBRO D/I (X) · MOCHILA (B) · AGACHARSE (C) · RECARGAR (R) · GOLPE (F; cerca de una puerta = patada) · USAR (abrir puerta, revisar).")
	L.append("* Botones de contexto: VOLAR (cerca de una puerta cerrada; con escopeta en mano = escopetazo) · ARRASTRAR / SOLTAR y REANIMAR (junto a un compañero caído) · tecla V.")
	L.append("* SALTAR frente a un antepecho de ventana = pasar por encima (`vault_window`).")
	L.append("")
	if not missing.is_empty():
		L.append("## ⚠ Clips nombrados que no están en la biblioteca")
		L.append("")
		for m in missing:
			L.append("* " + m)
		L.append("")
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string("\n".join(L) + "\n")
	f.close()
	print("doc_animaciones: ", SET.ROLES.size(), " papeles, ", SET.DEATHS.size(), " muertes, faltan ", missing.size(), " clips")
	quit()

func _esc(t: String) -> String:
	return t.replace("|", "\\|").replace("\n", " ")
