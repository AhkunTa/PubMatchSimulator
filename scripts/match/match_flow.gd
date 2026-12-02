class_name MatchFlow
extends RefCounted

static func enter_node(state: Node, node_id: String) -> bool:
	if state.phase != "route" or not node_id in state.available_node_ids: return false
	var node: Dictionary = {}
	for candidate in state.route_nodes:
		if candidate.id == node_id: node = candidate.duplicate(true)
	if node.is_empty(): return false
	state.traveled_edge_ids.append("%s->%s" % [state.current_node_id, node_id])
	state.current_node_id = node_id
	state.visited_node_ids.append(node_id)
	state.selected_node = node
	state.run_stats.step = node.layer
	for actor in state.squad_members:
		actor.left_node = false
		actor.guard = 0
		actor.suppression = 0
		actor.escape_progress = 0
		if ActorRules.active(actor): actor.position = "mid"
	state.encounter = GameContent.encounter(node.event_id, state.squad_members)
	if state.encounter.type == "accident":
		for actor in state.encounter.actors.slice(1):
			if ActorRules.active(actor):
				actor.health = 0
				actor.is_down = true
				state.encounter.rescue_target = actor.id
				break
		if state.encounter.rescue_target.is_empty():
			# No available ally to injure: the accident becomes a supplies recovery.
			state.encounter.type = "search"
	state.squad_members = state.encounter.actors.duplicate(true)
	state.encounter_log.clear()
	state.last_encounter_result.clear()
	state.phase = "player_action"
	state.available_node_ids.clear()
	state.prepare_encounter_hand()
	return true

static func submit_action(state: Node, action_id: String, target_id: String, shout_id: String) -> bool:
	if state.phase != "player_action": return false
	var is_card: bool = not GameContent.find("cards", action_id).is_empty()
	if is_card and not action_id in state.encounter_hand: return false
	if GameContent.find("shouts", shout_id).is_empty(): return false
	var result: Dictionary = EncounterResolver.resolve_encounter(state.encounter, state.run_stats, action_id, target_id, shout_id,
		state.seed_value + int(state.run_stats.step) * 1009 + int(state.encounter.round) * 97)
	if result.is_empty(): return false
	var before: Dictionary = state.encounter.actors[0]
	var after: Dictionary = result.encounter.actors[0]
	result["round_number"] = int(state.encounter.round)
	result["health_change"] = int(after.health) - int(before.health)
	result["loot_change"] = int(after.inventory_value) - int(before.inventory_value)
	result["escape_change"] = int(after.escape_progress) - int(before.escape_progress)
	state.phase = "resolving"
	state.encounter = result.encounter
	state.run_stats = result.run
	state.squad_members = result.encounter.actors.duplicate(true)
	state.encounter_log = result.logs
	state.last_encounter_result = result
	state.history.append({"node_id": state.current_node_id, "round": state.encounter.round, "logs": result.logs.duplicate(true), "intents": result.intents.duplicate(true)})
	if is_card:
		state.encounter_hand.erase(action_id)
		state.encounter_discard.append(action_id)
	match state.encounter.result:
		"evac_success", "defeat": finish_run(state, state.encounter.result)
		"continue": state.phase = "round_result"
		_: state.phase = "node_result"
	return true

static func advance(state: Node) -> void:
	if state.phase == "round_result":
		state.encounter.round += 1
		state.phase = "player_action"
		state.prepare_encounter_hand()
	elif state.phase == "node_result":
		_abandon_downed_allies(state)
		state.completed_node_ids.append(state.current_node_id)
		state.run_stats.evac_window = maxi(0, int(state.run_stats.evac_window) - 4)
		state.phase = "route"
		state.refresh_available()
		if state.available_node_ids.is_empty(): finish_run(state, "defeat")

static func finish_run(state: Node, result: String) -> void:
	state.phase = "results"
	if result == "evac_success": _abandon_downed_allies(state)
	var player: Dictionary = state.squad_members[0]
	var survivors: Array = []
	for actor in state.squad_members:
		survivors.append({"name_key": actor.name_key, "evacuated": actor.is_evacuated, "down": actor.is_down, "dead": actor.is_dead,
			"carried": int(actor.inventory_value) if actor.is_evacuated else 0})
	var delivered: int = int(player.inventory_value) if player.is_evacuated else 0
	state.best_delivery = maxi(state.best_delivery, delivered)
	state.results = {"outcome": result, "player_loot": delivered, "contract_met": player.is_evacuated and delivered >= GameContent.DELIVERY_QUOTA,
		"lost": 0 if player.is_evacuated else int(player.inventory_value), "dropped": player.dropped,
		"stolen": player.stolen, "robbed": player.robbed, "abandoned": player.abandoned,
		"infamy": state.run_stats.player_infamy, "actors": survivors, "seed": state.seed_value}

static func _abandon_downed_allies(state: Node) -> void:
	for actor in state.squad_members.slice(1):
		if actor.is_down and not actor.is_dead and not actor.is_evacuated:
			actor.is_dead = true
			state.squad_members[0].abandoned += 1
			var entry: Dictionary = {"key": "log.abandoned", "args": [actor.name_key]}
			state.encounter_log.append(entry)
			if not state.history.is_empty(): state.history[-1].logs.append(entry.duplicate(true))
	state.encounter.actors = state.squad_members.duplicate(true)
