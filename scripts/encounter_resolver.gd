class_name EncounterResolver
extends RefCounted

static func get_basic_cards() -> Array:
	return GameContent.records("cards")

static func get_shouts() -> Array:
	return GameContent.records("shouts")

static func action_definition(id: String) -> Dictionary:
	var card: Dictionary = GameContent.find("cards", id)
	if not card.is_empty():
		return card
	match id:
		"scavenge": return {"id": id, "type": "loot", "target": "loot", "effects": [["loot", 16]]}
		"strike": return {"id": id, "type": "attack", "target": "enemy", "effects": [["damage", 6]]}
		"rescue": return {"id": id, "type": "rescue", "target": "downed", "effects": [["rescue", 25]]}
		"retreat": return {"id": id, "type": "retreat", "target": "self", "effects": [["move", -1], ["escape", 15]]}
		"extract": return {"id": id, "type": "retreat", "target": "self", "effects": [["escape", 20]]}
		"wait_rescue": return {"id": id, "type": "hold", "target": "self", "effects": []}
		"wait": return {"id": id, "type": "hold", "target": "self", "effects": [["guard", 6], ["stress", -4]]}
	return {}

static func targets(card: Dictionary, encounter: Dictionary) -> Array:
	var result: Array = []
	var player: Dictionary = encounter.actors[0]
	match card.get("target", "self"):
		"self": result.append(player)
		"loot":
			if encounter.loot_remaining > 0:
				result.append({"id": "loot", "name_key": "target.loot"})
		"enemy":
			for enemy in encounter.enemies:
				if ActorRules.active(enemy): result.append(enemy)
		"ally", "downed", "victim":
			for actor in encounter.actors:
				if actor.id == player.id or not ActorRules.reachable(actor): continue
				if card.target == "downed" and not actor.is_down: continue
				if card.target == "ally" and not ActorRules.active(actor): continue
				if card.target == "victim" and actor.inventory_value <= 0: continue
				result.append(actor)
	return result

static func can_play(card: Dictionary, encounter: Dictionary, target_id: String = "") -> bool:
	if card.is_empty() or encounter.result != "continue": return false
	var player: Dictionary = encounter.actors[0]
	if player.is_dead or player.is_evacuated: return false
	if player.is_down: return card.id == "wait_rescue" and (target_id.is_empty() or target_id == player.id)
	if card.id == "wait_rescue": return false
	if card.id == "retreat" and encounter.type == "evac": return false
	if card.id == "extract" and encounter.type != "evac": return false
	if card.has("positions") and not player.position in card.positions: return false
	var options: Array = targets(card, encounter)
	if target_id.is_empty(): return not options.is_empty()
	for option in options:
		if option.id == target_id: return true
	return false

# No RunState/UI mutation: a complete snapshot goes in and a new one comes out.
static func resolve_encounter(encounter: Dictionary, run: Dictionary, action_id: String, target_id: String, shout_id: String, random_seed: int) -> Dictionary:
	var card: Dictionary = action_definition(action_id)
	if target_id.is_empty() or not can_play(card, encounter, target_id): return {}
	var state: Dictionary = encounter.duplicate(true)
	var updated_run: Dictionary = run.duplicate(true)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = random_seed
	var logs: Array = []
	var player: Dictionary = state.actors[0]
	var shout: Dictionary = GameContent.find("shouts", shout_id)
	var intents: Array = []
	for actor in state.actors.slice(1):
		intents.append(AIDecision.choose(actor, card, shout, state, updated_run, rng))
	for actor in state.actors:
		if not ActorRules.active(actor): continue
		actor.guard = int(float(actor.guard) / 2)
	for enemy in state.enemies:
		enemy.suppression = maxi(0, int(enemy.suppression) - 6)
	_log(logs, "log.action", [player.name_key, _action_name(action_id)])
	var target: Dictionary = _target(state, target_id)
	for effect in card.effects:
		_apply_effect(String(effect[0]), int(effect[1]), player, target, state, updated_run, logs, rng)
	for intent in intents:
		var actor: Dictionary = ActorRules.by_id(state.actors, intent.actor_id)
		if not ActorRules.active(actor): continue
		_log(logs, "log.ai", [actor.name_key, "action." + intent.action])
		match intent.action:
			"follow":
				actor.position = "mid"
				if card.type == "attack":
					var enemy: Dictionary = target if target.has("marksmanship") and state.enemies.has(target) and ActorRules.active(target) else _first_active(state.enemies)
					if not enemy.is_empty(): _hit(actor, enemy, 9 + int(float(actor.marksmanship) / 15), state, logs)
				elif card.type == "retreat":
					_advance_escape(actor, 12, updated_run)
				elif card.type == "loot" and state.loot_remaining > 0:
					_loot(player, 8, state, logs)
					_log(logs, "log.haul", [actor.name_key])
				else: actor.guard += 8
			"hold": actor.guard += 12
			"solo_loot":
				actor.position = "solo"
				_loot(actor, 20, state, logs)
				updated_run.chaos += 3
			"steal":
				var victim: Dictionary = _richest_other(actor, state.actors)
				if not victim.is_empty(): _steal(actor, victim, 25, updated_run, logs, rng)
			"rescue":
				for downed in state.actors:
					if downed.id != actor.id and ActorRules.reachable(downed) and downed.is_down:
						_rescue(actor, downed, 25, state, logs)
						break
			"retreat": _advance_escape(actor, 15, updated_run)
	_resolve_enemies(state, logs)
	for actor in state.actors:
		if not ActorRules.active(actor): continue
		actor.stress = clampi(int(actor.stress), 0, 100)
		if int(actor.escape_progress) >= (100 if state.type == "evac" else 60):
			if state.type == "evac":
				actor.is_evacuated = true
				actor.position = "evacuated"
				_log(logs, "log.evacuated", [actor.name_key, actor.inventory_value])
			else:
				actor.left_node = true
				actor.position = "disengaging"
				_log(logs, "log.retreat", [actor.name_key])
	updated_run.threat = clampi(int(updated_run.threat) + 1, 0, 100)
	updated_run.chaos = clampi(int(updated_run.chaos), 0, 100)
	updated_run.player_infamy = clampi(int(updated_run.player_infamy), 0, 100)
	updated_run.evac_window = maxi(0, int(updated_run.evac_window) - 2)
	if state.type == "search" and state.enemies.all(func(e: Dictionary) -> bool: return not ActorRules.active(e)):
		state.objective += 20
	if state.type == "search": state.objective = maxi(int(state.objective), roundi((1.0 - float(state.loot_remaining) / maxi(1, int(state.initial_loot))) * 100))
	state.result = _end_result(state, updated_run)
	if state.result == "success" and state.type == "battle":
		actor_gain_loot(player, GameContent.BREAKTHROUGH_REWARD)
		_log(logs, "log.bounty", [GameContent.BREAKTHROUGH_REWARD])
	if state.result == "defeat" and player.is_down: player.is_dead = true
	return {"encounter": state, "run": updated_run, "logs": logs, "intents": intents}

static func _apply_effect(kind: String, amount: int, actor: Dictionary, target: Dictionary, state: Dictionary, run: Dictionary, logs: Array, rng: RandomNumberGenerator) -> void:
	match kind:
		"damage": _hit(actor, target, amount + int(float(actor.marksmanship) / 15), state, logs)
		"suppress":
			target.suppression += amount
			state.objective += 8
			_log(logs, "log.suppress", [target.name_key, amount])
		"close_damage":
			if target.suppression > 0: _hit(actor, target, amount, state, logs)
			else: _damage_log(actor, 6, logs)
		"move": ActorRules.move(actor, amount)
		"guard": actor.guard += amount
		"stress": actor.stress = clampi(int(actor.stress) + amount, 0, 100)
		"escape": _advance_escape(actor, amount, run)
		"cover": _advance_escape(target, amount, run)
		"loot":
			_loot(actor, amount + int(state.search_bonus), state, logs)
			if not _first_active(state.enemies).is_empty(): _damage_log(actor, 5, logs)
		"steal": _steal(actor, target, amount, run, logs, rng)
		"drop":
			var dropped: Dictionary = ActorRules.take_loot(actor, amount)
			actor.dropped += dropped.value
			_log(logs, "log.drop", [actor.name_key, dropped.value])
		"rescue": _rescue(actor, target, amount, state, logs)

static func _advance_escape(actor: Dictionary, amount: int, run: Dictionary) -> void:
	actor.escape_progress += amount + ActorRules.escape_gain(actor, run)
	actor.position = "disengaging"

static func _rescue(actor: Dictionary, target: Dictionary, health: int, state: Dictionary, logs: Array) -> void:
	if not target.get("is_down", false) or not ActorRules.reachable(target): return
	target.is_down = false
	target.health = health
	target.guard += 10
	target.position = "back"
	target.trust = clampi(int(target.trust) + 12, 0, 100)
	if state.type == "accident": state.objective = 100
	_log(logs, "log.rescue", [actor.name_key, target.name_key])

static func _loot(actor: Dictionary, amount: int, state: Dictionary, logs: Array) -> void:
	var value: int = mini(amount, int(state.loot_remaining))
	state.loot_remaining -= value
	actor_gain_loot(actor, value)
	_log(logs, "log.loot", [actor.name_key, value])

static func actor_gain_loot(actor: Dictionary, value: int) -> void:
	actor.inventory_value += value
	actor.inventory_weight += ceili(value / 3.0)

static func _steal(actor: Dictionary, target: Dictionary, amount: int, run: Dictionary, logs: Array, rng: RandomNumberGenerator) -> void:
	if target.is_evacuated or target.is_dead or target.inventory_value <= 0: return
	var chance: int = clampi(55 + int((float(actor.agility) - float(target.agility)) / 2) + int(float(run.chaos) / 3) + (20 if target.position == "disengaging" else 0), 15, 90)
	var success: bool = target.is_down or rng.randi_range(1, 100) <= chance
	if actor.id == "player":
		run.player_infamy += 12
	target.trust = clampi(int(target.trust) - 18, 0, 100)
	run.chaos += 10
	if success:
		var value: int = ActorRules.transfer(target, actor, amount)
		actor.stolen += 1
		target.robbed += 1
		_log(logs, "log.steal", [actor.name_key, target.name_key, value])
	else: _log(logs, "log.steal_failed", [actor.name_key, target.name_key])

static func _resolve_enemies(state: Dictionary, logs: Array) -> void:
	var allies: Array = state.actors.filter(func(a: Dictionary) -> bool: return ActorRules.active(a))
	var enemies: Array = state.enemies.filter(func(a: Dictionary) -> bool: return ActorRules.active(a))
	var main_count: int = allies.filter(func(a: Dictionary) -> bool: return a.position != "solo").size()
	for enemy in enemies:
		allies = allies.filter(func(a: Dictionary) -> bool: return ActorRules.active(a))
		if allies.is_empty(): break
		allies.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _position_priority(a.position) > _position_priority(b.position))
		var target: Dictionary = allies[0]
		if enemy.id == "enemy_1": target = allies[-1]
		var amount: int = maxi(1, 3 + int(float(enemy.marksmanship) / 20) + maxi(0, enemies.size() - main_count) * 2 - int(float(enemy.suppression) / 4))
		_damage_log(target, amount, logs)
		target.stress = clampi(int(target.stress) + 3, 0, 100)

static func _position_priority(position: String) -> int:
	return {"front": 5, "mid": 4, "back": 3, "disengaging": 2, "solo": 1}.get(position, 0)

static func _hit(actor: Dictionary, target: Dictionary, amount: int, state: Dictionary, logs: Array) -> void:
	if target.is_empty() or not ActorRules.active(target): return
	var actual: int = ActorRules.damage(target, amount)
	if state.type == "battle": state.objective += actual
	_log(logs, "log.hit", [actor.name_key, target.name_key, actual])

static func _damage_log(target: Dictionary, amount: int, logs: Array) -> void:
	_log(logs, "log.hurt", [target.name_key, ActorRules.damage(target, amount)])

static func _end_result(state: Dictionary, run: Dictionary) -> String:
	var player: Dictionary = state.actors[0]
	if player.is_evacuated: return "evac_success"
	if player.is_dead: return "defeat"
	if player.is_down:
		var rescuers: Array = state.actors.slice(1).filter(func(a: Dictionary) -> bool: return ActorRules.active(a))
		if rescuers.is_empty() or state.round >= state.max_rounds or run.evac_window <= 0: return "defeat"
		return "continue"
	if player.get("left_node", false): return "retreat"
	if state.type != "evac":
		if state.objective >= (70 if state.type == "search" else 100): return "success"
		if state.type == "battle" and _first_active(state.enemies).is_empty(): return "success"
	if state.round >= state.max_rounds:
		return "defeat" if state.type == "evac" else "retreat"
	return "continue"

static func _target(state: Dictionary, id: String) -> Dictionary:
	for actor in state.actors + state.enemies:
		if actor.id == id: return actor
	return {}

static func _richest_other(actor: Dictionary, actors: Array) -> Dictionary:
	var best: Dictionary = {}
	for other in actors:
		if other.id == actor.id or not ActorRules.reachable(other): continue
		if best.is_empty() or other.inventory_value > best.inventory_value: best = other
	return best

static func _first_active(actors: Array) -> Dictionary:
	for actor in actors:
		if ActorRules.active(actor): return actor
	return {}

static func _action_name(id: String) -> String:
	return "card.%s.name" % id if not GameContent.find("cards", id).is_empty() else "action." + id

static func _log(logs: Array, key: String, args: Array) -> void:
	logs.append({"key": key, "args": args})
