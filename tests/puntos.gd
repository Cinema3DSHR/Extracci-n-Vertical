extends Node
## PUNTOS DE INTERÉS DE MERIDIANO: que cada tarjeta aparezca, fuera de lo que abre y donde se pueda llegar; que haya cajeros, cajas fuertes, vitrinas y registradoras; que todo
## mueble tenga su botín en data/torre.json; y que forzar un cajero se oiga.   godot --headless --path . tests/puntos.tscn -- [semilla]
const BOTIN := preload("res://systems/torre/botin.gd")
var fallas := 0
func dice(ok: bool, t: String) -> void:
	print(("   ok  " if ok else " FALLA ") + t)
	fallas += 0 if ok else 1
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var t = load("res://systems/torre/mundo_map.gd").new()
	t.variante = "29:%s" % (a[0] if a.size() > 0 else "5")
	add_child(t)
	t.build()
	var cu := {}
	var sin := {}
	for s in t.insts:
		for c in s.botines:
			cu[c.t] = int(cu.get(c.t, 0)) + 1
			if not BOTIN.tabla().muebles.has(c.t):
				sin[c.t] = str(s.mod.id)
	dice(sin.is_empty(), "todos los muebles tienen su botín %s" % sin)
	for q in [["cajero", 12], ["caja_fuerte", 40], ["joyas", 8], ["registradora", 40], ["boveda", 2], ["dinero", 8], ["caja_armas", 10], ["arte", 10]]:
		dice(int(cu.get(q[0], 0)) >= q[1], "%s: %d" % [BOTIN.tabla().muebles[q[0]].n, int(cu.get(q[0], 0))])
	var pisos := {}
	for k in 12:
		var b = BOTIN.new(t, 100 + k, 1.0)
		b.esconder_tarjetas()
		for id in ["tarjeta_bunker", "tarjeta_boveda"]:
			if not b.tarjetas.has(id):
				dice(false, "semilla %d: no apareció %s" % [k, id])
				continue
			var c: Dictionary = b.tarjetas[id]
			pisos[id] = pisos.get(id, []) + [c.inst.piso]
			if BOTIN.llave_de(c.inst) == id or b.en_llave(c) or t.nav.cerca(b.frente(c)) < 0:
				dice(false, "semilla %d: %s quedó encerrada o fuera de alcance" % [k, id])
		for s in t.insts:                                        # para la próxima vuelta, los muebles vuelven a estar sin abrir
			for c in s.botines:
				c.items = null
	for id in pisos:
		dice(pisos[id].size() == 12, "%s en 12 partidas: pisos %s" % [id, pisos[id]])
	var b2 = BOTIN.new(t, 7, 1.0)
	for s in t.insts:
		for c in s.botines:
			if c.t in ["cajero", "joyas", "boveda"]:
				if b2.valor(b2.llenar(c)) < 200:
					dice(false, "%s de %s vale %d" % [c.t, s.mod.id, b2.valor(c.items)])
	print("PUNTOS %d fallas" % fallas)
	get_tree().quit(mini(fallas, 1))
