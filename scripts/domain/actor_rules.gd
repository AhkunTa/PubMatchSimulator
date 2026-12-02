class_name ActorRules
extends RefCounted

static func active(actor: Dictionary) -> bool:
	return not actor.get("left_node", false) and not actor.get("is_down", false) and not actor.get("is_dead", false) and not actor.get("is_evacuated", false)

static func reachable(actor: Dictionary) -> bool:
	return not actor.get("left_node", false) and not actor.get("is_dead", false) and not actor.get("is_evacuated", false)

static func by_id(actors: Array, id: String) -> Dictionary:
	for actor in actors:
		if actor.id == id:
			return actor
	return {}

static func damage(actor: Dictionary, amount: int) -> int:
	var absorbed: int = mini(int(actor.guard), amount)
	actor.guard -= absorbed
	var actual: int = mini(int(actor.health), maxi(0, amount - absorbed))
	actor.health -= actual
	if actor.health <= 0:
		actor.is_down = true
	return actual

# Value and associated weight move together; transfers never create loot.
static func take_loot(source: Dictionary, amount: int) -> Dictionary:
	var before: int = int(source.inventory_value)
	var value: int = mini(maxi(0, amount), before)
	var weight: int = 0 if before <= 0 else roundi(float(source.inventory_weight) * value / before)
	source.inventory_value -= value
	source.inventory_weight -= weight
	return {"value": value, "weight": weight}

static func transfer(source: Dictionary, target: Dictionary, amount: int) -> int:
	var loot: Dictionary = take_loot(source, amount)
	target.inventory_value += loot.value
	target.inventory_weight += loot.weight
	return loot.value

static func move(actor: Dictionary, direction: int) -> void:
	var positions: Array = ["disengaging", "back", "mid", "front"]
	var index: int = positions.find(actor.position)
	if index < 0:
		index = 1
	actor.position = positions[clampi(index + direction, 0, 3)]

static func escape_gain(actor: Dictionary, run: Dictionary) -> int:
	return clampi(30 + int(float(actor.agility) / 5) - int(float(actor.inventory_weight) / 2) - int(float(actor.stress) / 10) + int(float(run.evac_window) / 10), 8, 55)
