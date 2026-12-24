extends Injuries
## Daño de las balas SIN anatomía. Actor.take_damage (congelado en la APK) resta la mitad del daño de la bala y la otra mitad la sumaba la
## anatomía según el órgano que rompía. Al sacar la anatomía (0.91) esa mitad se perdió: un operador aguantaba 7 balas de fusil en el pecho.
## Acá se repone: 4 balas de fusil en el pecho, 1 en la cabeza (3,5×), 6–7 en brazos y piernas. Sin class_name (paquete de código).

func process(actor: Actor, info: Dictionary) -> Dictionary:
	var res := super.process(actor, info)
	if float(res.get("hp", 0.0)) <= 0.0 and str(info.get("type", "")) in ["bullet", "fragment", "knife"]:
		var k := float(Actor.ZONE_MULT.get(str(info.get("zone", "torso")), 1.0)) if str(info.type) != "knife" else 1.0
		res["hp"] = float(info.get("damage", 10.0)) * k * (1.0 - float(info.get("armor_block", 0.0))) * 0.5
	return res
