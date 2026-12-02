extends Node

var failures: int = 0
var checks: int = 0
var state: Node

func _ready() -> void:
	_run.call_deferred()

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)

func _run() -> void:
	state = get_tree().root.get_node("RunState")
	_test_content()
	_test_inventory()
	_test_cards_and_turns()
	_test_resolution()
	_test_ai()
	_test_loot_and_exits()
	_test_full_runs()
	_test_contract_routes()
	await _test_scenes()
	await _test_playable_entry()
	print("MVP checks: %d; failures: %d" % [checks, failures])
	get_tree().quit(1 if failures else 0)

func _test_content() -> void:
	check(GameContent.records("cards").size() == 12, "12 cards")
	check(GameContent.records("shouts").size() == 7, "6 shouts plus silence")
	check(GameContent.records("events").size() == 6, "Six playable sites")
	var zh: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/i18n/zh.json"))
	var en: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/i18n/en.json"))
	for key in zh: check(en.has(key), "English key missing: " + key)
	for node in GameContent.records("route"):
		if node.id != "start": check(not GameContent.find("events", node.event_id).is_empty(), "Route event exists")
		for target in node.outgoing: check(not GameContent.find("route", target).is_empty(), "Route link exists")

func _test_inventory() -> void:
	var a: Dictionary = GameContent.actor("a", "a")
	var b: Dictionary = GameContent.actor("b", "b")
	a.inventory_value = 10
	a.inventory_weight = 4
	check(ActorRules.transfer(a, b, 35) == 10, "Transfer capped to source")
	check(a.inventory_value + b.inventory_value == 40, "Transfer conserves value")
	check(a.inventory_weight + b.inventory_weight == 14, "Transfer conserves weight")
	var before: int = ActorRules.escape_gain(b, {"evac_window": 80})
	ActorRules.take_loot(b, 100)
	check(b.inventory_value == 0 and b.inventory_weight == 0, "Full drop clears weight")
	check(ActorRules.escape_gain(b, {"evac_window": 80}) > before, "Lighter load improves escape")

func _test_cards_and_turns() -> void:
	state.new_run(42)
	var deck: Array = state.encounter_deck.duplicate()
	state.new_run(42)
	check(state.encounter_deck == deck, "Seed reproduces deck")
	check(not state.choose_route_node(GameContent.find("route", "n5a")), "Locked nodes cannot enter")
	check(state.choose_route_node(GameContent.find("route", "n1a")), "Reachable node enters")
	check(state.encounter_hand.size() == 3, "Initial draw 3")
	var before: Dictionary = state.encounter.duplicate(true)
	check(not state.submit_action("attack_push", "invalid", "none"), "Bad target rejected")
	check(state.encounter == before, "Invalid action does not mutate")
	check(state.submit_action("wait", "player", "none"), "Basic action succeeds")
	check(not state.submit_action("wait", "player", "none"), "Duplicate submit locked")
	state.continue_encounter()
	check(state.encounter_hand.size() == 5, "Hand capped at 5")
	check(state.encounter_deck.size() + state.encounter_hand.size() + state.encounter_discard.size() == 12, "Deck conserves cards")
	state.new_run(42)
	state.encounter_hand.clear()
	state.encounter_deck.clear()
	state.encounter_discard = deck.duplicate()
	state.prepare_encounter_hand()
	check(state.encounter_hand.size() == 3 and state.encounter_discard.is_empty(), "Discard reshuffles")

func fixture(event: String = "warehouse") -> Dictionary:
	state.new_run(27)
	return GameContent.encounter(event, state.squad_members)

func _test_resolution() -> void:
	var encounter: Dictionary = fixture()
	var before: Dictionary = encounter.duplicate(true)
	var run_before: Dictionary = state.run_stats.duplicate(true)
	var a: Dictionary = EncounterResolver.resolve_encounter(encounter, state.run_stats, "wait", "player", "none", 10)
	var b: Dictionary = EncounterResolver.resolve_encounter(encounter, state.run_stats, "wait", "player", "none", 10)
	check(a == b, "Same input and seed resolve identically")
	check(encounter == before and state.run_stats == run_before, "Resolver is snapshot-only")
	for card in GameContent.records("cards"):
		encounter = fixture()
		encounter.actors[0].position = card.positions[0]
		encounter.actors[1].is_down = true
		encounter.actors[1].health = 0
		var targets: Array = EncounterResolver.targets(card, encounter)
		check(not targets.is_empty(), "Card target fixture: " + card.id)
		var result: Dictionary = EncounterResolver.resolve_encounter(encounter, state.run_stats, card.id, targets[0].id, "none", 22)
		check(not result.is_empty() and not result.logs.is_empty(), "Card resolves: " + card.id)
		for log_item in result.logs: check(not GameText.log_line(log_item).is_empty(), "Localized log formats")
	encounter = fixture("rescue")
	encounter.actors[1].health = 0
	encounter.actors[1].is_down = true
	a = EncounterResolver.resolve_encounter(encounter, state.run_stats, "rescue", encounter.actors[1].id, "none", 1)
	check(not a.encounter.actors[1].is_down and a.encounter.actors[1].health > 0, "Player rescues ally")
	check(a.encounter.result == "success", "Rescue finishes accident")
	encounter = fixture("extraction")
	encounter.enemies.clear()
	encounter.actors[0].escape_progress = 99
	encounter.actors[1].is_evacuated = true
	encounter.actors[1].position = "evacuated"
	var evacuated_before: Dictionary = encounter.actors[1].duplicate(true)
	a = EncounterResolver.resolve_encounter(encounter, state.run_stats, "extract", "player", "none", 9)
	check(a.encounter.result == "evac_success", "Extraction ends run")
	check(a.encounter.actors[1] == evacuated_before, "Evacuated actor unchanged")
	state.squad_members = a.encounter.actors
	MatchFlow.finish_run(state, "evac_success")
	check(state.results.player_loot == state.squad_members[0].inventory_value, "Player payout excludes ally bags")
	encounter = fixture()
	for actor in encounter.actors:
		actor.is_down = true
		actor.health = 0
	a = EncounterResolver.resolve_encounter(encounter, state.run_stats, "wait_rescue", "player", "none", 8)
	check(a.encounter.result == "defeat", "No rescuer means defeat")
	encounter = fixture("extraction")
	encounter.round = encounter.max_rounds
	a = EncounterResolver.resolve_encounter(encounter, state.run_stats, "wait", "player", "none", 8)
	check(a.encounter.result == "defeat", "Final window cannot loop forever")

func _test_ai() -> void:
	var encounter: Dictionary = fixture()
	var actor: Dictionary = encounter.actors[1]
	actor.bias = {"solo_loot": 100}
	var card: Dictionary = EncounterResolver.action_definition("wait")
	var shout: Dictionary = GameContent.find("shouts", "none")
	var intent: Dictionary = AIDecision.preview(actor, card, shout, encounter, state.run_stats)
	check(intent.action == "solo_loot" and not intent.factors.is_empty(), "Greedy intent explains solo loot")
	encounter.actors[0].is_down = true
	encounter.actors[0].health = 0
	actor.bias = {"rescue": 100}
	var result: Dictionary = EncounterResolver.resolve_encounter(encounter, state.run_stats, "wait_rescue", "player", "none", 2)
	check(not result.encounter.actors[0].is_down, "AI can rescue player")
	encounter = fixture("extraction")
	encounter.enemies.clear()
	encounter.actors[1].escape_progress = 99
	encounter.actors[1].bias = {"retreat": 100}
	result = EncounterResolver.resolve_encounter(encounter, state.run_stats, "wait", "player", "none", 2)
	check(result.encounter.actors[1].is_evacuated and not result.encounter.actors[0].is_evacuated, "AI can evacuate before player")

func _test_loot_and_exits() -> void:
	var encounter: Dictionary = fixture()
	encounter.enemies.clear()
	encounter.loot_remaining = 7
	for actor in encounter.actors.slice(1): actor.bias = {"hold": 100}
	var before: int = encounter.actors[0].inventory_value
	var result: Dictionary = EncounterResolver.resolve_encounter(encounter, state.run_stats, "scramble_loot", "loot", "none", 1)
	check(result.encounter.loot_remaining == 0 and result.encounter.actors[0].inventory_value == before + 7, "Scavenging cannot exceed remaining loot")
	encounter = fixture()
	encounter.enemies.clear()
	encounter.loot_remaining = 0
	encounter.actors[0].inventory_value = 100
	encounter.actors[1].bias = {"steal": 200}
	encounter.actors[2].bias = {"hold": 200}
	result = EncounterResolver.resolve_encounter(encounter, state.run_stats, "wait", "player", "none", 4)
	var total: int = 0
	for actor in result.encounter.actors: total += int(actor.inventory_value)
	check(total == 160, "AI robbery preserves total inventory")
	check(result.encounter.actors[0].robbed == 1, "AI can actually steal from player")
	encounter = fixture()
	encounter.enemies.clear()
	encounter.actors[0].escape_progress = 59
	result = EncounterResolver.resolve_encounter(encounter, state.run_stats, "retreat", "player", "none", 3)
	check(result.encounter.result == "retreat" and not result.encounter.actors[0].is_evacuated, "Node retreat is not run extraction")
	check(EncounterResolver.resolve_encounter(encounter, state.run_stats, "wait", "", "none", 3).is_empty(), "Submission requires an explicit valid target")
	state.new_run(30)
	state.squad_members[0].is_dead = true
	MatchFlow.finish_run(state, "defeat")
	check(state.results.player_loot == 0 and state.results.lost == 30, "Failure pays out no player loot")
	state.new_run(12)
	state.choose_route_node(GameContent.find("route", "n1a"))
	state.squad_members[1].is_down = true
	state.squad_members[1].health = 0
	state.phase = "node_result"
	state.continue_encounter()
	check(state.squad_members[1].is_dead and state.squad_members[0].abandoned == 1, "Leaving a downed ally records abandonment")
	state.choose_route_node(GameContent.find("route", "n2a"))
	check(not ActorRules.active(state.encounter.actors[1]), "Abandoned ally cannot rejoin next node")

func _test_full_runs() -> void:
	var wins: int = 0
	for seed_id in range(30):
		state.new_run(seed_id)
		var safety: int = 0
		while state.phase != "results" and safety < 100:
			safety += 1
			match state.phase:
				"route": state.choose_route_node(GameContent.find("route", state.available_node_ids[-1]))
				"round_result", "node_result": state.continue_encounter()
				"player_action":
					var action: String = "extract" if state.encounter.type == "evac" else "retreat"
					if state.encounter.actors[0].is_down: action = "wait_rescue"
					check(state.submit_action(action, "player", "retreat"), "Full run action accepted")
		check(state.phase == "results", "Every seed terminates")
		if state.results.get("outcome") == "evac_success": wins += 1
		state.new_run(seed_id)
		check(state.history.is_empty() and state.results.is_empty() and state.encounter.is_empty(), "Restart clears run")
		check(state.squad_members[0].health == 80 and state.encounter_deck.size() == 12, "Restart resets actors and deck")
	check(wins > 0, "At least one playable extraction path")
	print("30 full runs completed; successful extractions: ", wins)

func _test_scenes() -> void:
	state.new_run(42)
	var route: Node = load("res://scenes/match/route_map.tscn").instantiate()
	get_tree().root.add_child(route)
	await get_tree().process_frame
	check(not route.markers["n1a"].disabled and route.markers["n5a"].disabled, "Map exposes only reachable stops")
	route.queue_free()
	await get_tree().process_frame
	state.choose_route_node({"id": "n1a"})
	var scene: Node = load("res://scenes/match/encounter.tscn").instantiate()
	get_tree().root.add_child(scene)
	await get_tree().process_frame
	check(scene.choices.size() <= 4 and scene.choices[0].kind == "search", "Player gets a compact contextual action bar")
	scene.get_node("Dock/Actions/Action0").pressed.emit()
	scene.get_node("Dock/Actions/Action0").pressed.emit()
	check(state.history.size() == 1 and state.history[0].intents.size() == 2, "One click resolves both independent allies and locks repeat input")
	await get_tree().create_timer(0.55).timeout
	check(state.encounter.round == 2 and state.phase == "player_action", "Next turn opens automatically")
	check(scene.get_node("%Feedback").text.contains("+"), "Feedback shows the cargo change")
	scene.queue_free()
	await get_tree().process_frame

func _test_contract_routes() -> void:
	var encounter: Dictionary = fixture("crossfire")
	encounter.objective = 99
	var bounty: Dictionary = EncounterResolver.resolve_encounter(encounter, state.run_stats, "strike", "enemy_0", "follow", 7)
	check(bounty.encounter.result == "success" and bounty.logs[-1].key == "log.bounty", "Breakthrough awards cargo")

	for path in [["n1a", "n2a", "n3b"], ["n1c", "n2c", "n3c", "n4c", "n5b"]]:
		var fulfilled: int = 0
		var extracted: int = 0
		for seed_id in range(30):
			state.new_run(seed_id)
			for stop in path:
				if state.phase == "results": break
				check(state.choose_route_node({"id": stop}), "Contract path is connected")
				while state.phase == "player_action":
					var action: String = {"search": "scavenge", "battle": "strike", "accident": "rescue", "evac": "extract"}[state.encounter.type]
					if state.encounter.actors[0].is_down: action = "wait_rescue"
					var card: Dictionary = EncounterResolver.action_definition(action)
					if not EncounterResolver.can_play(card, state.encounter):
						card = EncounterResolver.action_definition("retreat")
					var target: Dictionary = EncounterResolver.targets(card, state.encounter)[0]
					if not state.submit_action(card.id, target.id, "none"):
						check(false, "Contract route action rejected")
						break
					if state.phase in ["round_result", "node_result"]: state.continue_encounter()
			check(state.phase == "results", "Route reaches settlement")
			if state.results.get("outcome") == "evac_success": extracted += 1
			if state.results.get("contract_met", false): fulfilled += 1
		check(fulfilled > 0, "Contract achievable on both short and deep routes")
		print("Route ", path.size(), " stops / 30 seeds: extracted ", extracted, ", delivered ", fulfilled)

func _test_playable_entry() -> void:
	state.new_run(42)
	var tree: SceneTree = get_tree()
	var runner: Node = tree.current_scene
	var route: Node = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	tree.root.add_child(route)
	tree.current_scene = route
	for stop in ["n1a", "n2a", "n3b"]:
		tree.current_scene.markers[stop].pressed.emit()
		await tree.scene_changed
		var field: Node = tree.current_scene
		var clicks: int = 0
		while state.phase == "player_action" and clicks <= 5:
			var pick: int = field.choices.size() - 1
			for i in range(field.choices.size()):
				if field.choices[i].kind == "search": pick = i
			field.get_node("Dock/Actions").get_child(pick).pressed.emit()
			clicks += 1
			while field.animating: await tree.process_frame
		if stop == "n3b":
			check(clicks == 1 and field.get_node("%ResultsPanel").visible, "Boarding completes without repeated clicks")
			break
		check(state.phase == "node_result", "Played site resolves")
		if state.phase != "node_result": break
		field.get_node("%ContinueButton").pressed.emit()
		await tree.scene_changed
	check(state.results.get("outcome") == "evac_success", "Real map and action buttons lead to extraction")
	if state.phase == "results":
		tree.current_scene.get_node("%ResultsPanel").get_node("%RetryButton").pressed.emit()
		await tree.scene_changed
		check(state.seed_value == 42 and state.run_stats.step == 0 and state.history.is_empty(), "Retry starts the same run from the map")
	var last_scene: Node = tree.current_scene
	tree.current_scene = runner
	last_scene.queue_free()
