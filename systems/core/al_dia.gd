extends RefCounted
## LO QUE SE LEYÓ ANTES DE TIEMPO, OTRA VEZ. Al abrir, la partida guardada (Profile) ya consulta el catálogo cuando la actualización todavía no está montada:
## queda en memoria el que trae la APK instalada. Al que se actualizaba sin reinstalar le faltaba todo lo nuevo (0.99.12: nadie con chaleco ni casco,
## ni en el operador ni en los rivales). Se llama al entrar a la pantalla principal, con todo montado. Sin class_name (paquete de código).

static func poner() -> void:
	var antes := hash([Gear.data(), Firearm.all_stats(), Inventory.def("bandage")])
	Gear._d = {}
	Firearm._all = {}
	Firearm._models = {}
	Inventory._items = {}
	Inventory._tables = {}
	Ammo._d = {}
	Progression._data = {}
	Explosion._defs = {}
	CharacterModel._defs = []
	CharacterModel._libs = {}
	CharacterModel._ref_rest = {}
	CharacterModel._ref_height = 0.0
	CharacterModel._fix = {}
	Injuries._table = {}
	Injuries._keys = []
	WeaponMaterials._cache = {}
	WeaponMaterials._catalog = {}
	if hash([Gear.data(), Firearm.all_stats(), Inventory.def("bandage")]) != antes:
		Profile.load_profile()                   # con el catálogo viejo, las piezas nuevas guardadas se descartaban
