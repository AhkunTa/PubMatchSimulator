class_name AIDecision
extends RefCounted

static func preview(actor: Dictionary, card: Dictionary, shout: Dictionary, encounter: Dictionary, run: Dictionary) -> Dictionary:
	return choose(actor, card, shout, encounter, run, null)

static func choose(actor: Dictionary, card: Dictionary, shout: Dictionary, encounter: Dictionary, run: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	if not ActorRules.active(actor):
		return {"actor_id": actor.id, "action": "inactive", "factors": []}
	var candidates: Array = []
	var has_down: bool = false
	var has_victim: bool = false
	for other in encounter.actors:
		if other.id == actor.id or not ActorRules.reachable(other):
			continue
		has_down = has_down or other.is_down
		has_victim = has_victim or int(other.inventory_value) >= 35
	for action in ["follow", "hold", "solo_loot", "steal", "rescue", "retreat"]:
		if action == "solo_loot" and encounter.loot_remaining <= 0:
			continue
		if action == "rescue" and not has_down:
			continue
		if action == "steal" and not has_victim:
			continue
		var factors: Array = []
		var score: int = 20
		score += _factor(factors, "personality", int(actor.bias.get(action, 0)))
		score += _factor(factors, "shout", int(shout.get("bias", {}).get(action, 0)))
		match action:
			"follow":
				score += _factor(factors, "trust", int((float(actor.trust) - 40) / 2))
				score += _factor(factors, "card", 20 if card.get("type", "hold") == "attack" else 0)
				score += _factor(factors, "infamy", -int(float(run.player_infamy) / 4))
			"hold":
				score += _factor(factors, "stress", int(float(actor.stress) / 4))
			"solo_loot":
				score += _factor(factors, "loot", int(float(encounter.loot_remaining) / 5))
			"steal":
				score += _factor(factors, "chaos", int(float(run.chaos) / 3))
				score += _factor(factors, "trust", -int(float(actor.trust) / 4))
			"rescue":
				score += _factor(factors, "downed", 30)
				score += _factor(factors, "trust", int(float(actor.trust) / 2))
			"retreat":
				score += _factor(factors, "health", int((80 - float(actor.health)) / 2))
				score += _factor(factors, "load", int(float(actor.inventory_weight) / 2))
				score += _factor(factors, "window", int((100 - float(run.evac_window)) / 4))
				score += _factor(factors, "exit", 45 if encounter.type == "evac" else -20)
				score += _factor(factors, "card", 16 if card.get("type", "") == "retreat" else 0)
		if rng != null:
			score += rng.randi_range(-8, 8)
		factors.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return absi(a.value) > absi(b.value))
		candidates.append({"actor_id": actor.id, "action": action, "score": score, "factors": factors.slice(0, 2)})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.score > b.score)
	var result: Dictionary = candidates[0]
	result["uncertain"] = candidates.size() > 1 and result.score - candidates[1].score < 16
	return result

static func _factor(factors: Array, source: String, value: int) -> int:
	if value != 0:
		factors.append({"source": source, "value": value})
	return value
