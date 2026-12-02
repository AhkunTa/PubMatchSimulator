class_name GameContent
extends RefCounted

const DELIVERY_QUOTA: int = 100
const BREAKTHROUGH_REWARD: int = 30

static func records(category: String) -> Array:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/content/%s.json" % category))
	assert(data is Array, "Invalid content: " + category)
	return data

static func find(category: String, id: String) -> Dictionary:
	for record in records(category):
		if record.id == id:
			return record.duplicate(true)
	return {}

static func actor(id: String, name_key: String, personality: String = "") -> Dictionary:
	var definition: Dictionary = find("personalities", personality)
	return {
		"id": id, "name_key": name_key, "personality": personality,
		"health": 80, "marksmanship": 65, "agility": 60,
		"stress": int(definition.get("stress", 20)), "trust": int(definition.get("trust", 60)),
		"traits": definition.get("traits", []), "bias": definition.get("bias", {}),
		"position": "mid", "inventory_value": 30, "inventory_weight": 10,
		"is_down": false, "is_dead": false, "is_evacuated": false,
		"guard": 0, "suppression": 0, "escape_progress": 0,
		"dropped": 0, "stolen": 0, "robbed": 0, "abandoned": 0,
	}

static func encounter(event_id: String, actors: Array) -> Dictionary:
	var definition: Dictionary = find("events", event_id)
	var enemies: Array = []
	for i in range(int(definition.enemy_count)):
		enemies.append({"id": "enemy_%d" % i, "name_key": "enemy.%d" % i,
			"health": [48, 40, 35][i], "guard": 0, "suppression": 0, "is_down": false,
			"is_dead": false, "is_evacuated": false, "marksmanship": [48, 72, 42][i]})
	return {"id": event_id, "type": definition.type, "round": 1, "max_rounds": int(definition.max_rounds),
		"objective": 0, "enemy_pressure": int(definition.enemy_pressure), "enemies": enemies,
		"loot_remaining": int(definition.loot), "initial_loot": int(definition.loot),
		"search_bonus": int(definition.get("search_bonus", 0)),
		"result": "continue", "rescue_target": "", "actors": actors.duplicate(true)}
