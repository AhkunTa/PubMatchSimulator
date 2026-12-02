extends Node

var phase: String = "route"
var seed_value: int = 0
var current_node_id: String = "start"
var visited_node_ids: Array = ["start"]
var completed_node_ids: Array = []
var traveled_edge_ids: Array = []
var available_node_ids: Array = []
var selected_node: Dictionary = {}
var route_nodes: Array = []
var squad_members: Array = []
var run_stats: Dictionary = {}
var encounter: Dictionary = {}
var encounter_deck: Array = []
var encounter_hand: Array = []
var encounter_discard: Array = []
var encounter_log: Array = []
var history: Array = []
var last_encounter_result: Dictionary = {}
var results: Dictionary = {}
var best_delivery: int = 0
var deck_rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _ready() -> void:
	new_run()

func new_run(random_seed: int = -1) -> void:
	seed_value = random_seed if random_seed >= 0 else int(Time.get_unix_time_from_system()) + Time.get_ticks_msec()
	deck_rng.seed = seed_value
	phase = "route"
	current_node_id = "start"
	visited_node_ids = ["start"]
	completed_node_ids.clear()
	traveled_edge_ids.clear()
	selected_node.clear()
	encounter.clear()
	encounter_log.clear()
	history.clear()
	last_encounter_result.clear()
	results.clear()
	route_nodes = GameContent.records("route")
	run_stats = {"step": 0, "max_step": 5, "threat": 25, "exposure": 0, "chaos": 15, "player_infamy": 0, "evac_window": 100}
	squad_members = [GameContent.actor("player", "actor.player.name")]
	var templates: Array = GameContent.records("personalities")
	var first: int = deck_rng.randi_range(0, templates.size() - 1)
	for i in range(2):
		squad_members.append(GameContent.actor("ally_%d" % i, "actor.ally_%d.name" % i, templates[(first + i) % templates.size()].id))
	encounter_deck.clear()
	encounter_hand.clear()
	encounter_discard.clear()
	for card in GameContent.records("cards"): encounter_deck.append(card.id)
	_shuffle(encounter_deck)
	refresh_available()

func refresh_available() -> void:
	available_node_ids.clear()
	if phase != "route": return
	for node in route_nodes:
		if node.id == current_node_id:
			available_node_ids = node.outgoing.duplicate()
			return

func choose_route_node(node: Dictionary) -> bool:
	return MatchFlow.enter_node(self, String(node.get("id", "")))

func submit_action(action_id: String, target_id: String, shout_id: String) -> bool:
	return MatchFlow.submit_action(self, action_id, target_id, shout_id)

func continue_encounter() -> void:
	MatchFlow.advance(self)

func prepare_encounter_hand() -> void:
	# Keep the two newest cards and make room for a fresh draw even after a basic action.
	while encounter_hand.size() > 2:
		encounter_discard.append(encounter_hand.pop_front())
	for i in range(3):
		if encounter_hand.size() >= 5: break
		if encounter_deck.is_empty():
			encounter_deck.assign(encounter_discard)
			encounter_discard.clear()
			_shuffle(encounter_deck)
		if encounter_deck.is_empty(): break
		encounter_hand.append(encounter_deck.pop_back())

func _shuffle(items: Array) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j: int = deck_rng.randi_range(0, i)
		var item: Variant = items[i]
		items[i] = items[j]
		items[j] = item
