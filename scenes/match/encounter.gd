extends Control

const ROUTE_SCENE: String = "res://scenes/match/route_map.tscn"
const EVENT_BACKDROP: Texture2D = preload("res://assets/ui/chibi_pixel/backgrounds/event-trigger-background.png")
var choices: Array[Dictionary] = []
var animating: bool = false
var boarding: bool = false

func _ready() -> void:
	if RunState.encounter.is_empty():
		get_tree().change_scene_to_file.call_deferred(ROUTE_SCENE)
		return
	if RunState.encounter.enemies.is_empty(): $Background.texture = EVENT_BACKDROP
	for button: Button in $Dock/Actions.get_children():
		button.pressed.connect(_play.bind(button.get_index()))
	%ContinueButton.pressed.connect(_leave)
	%ResultsPanel.restart_requested.connect(_restart.bind(-1))
	%ResultsPanel.retry_requested.connect(_restart.bind(RunState.seed_value))
	$Cargo.texture = PixelArt.map_icon("evac") if RunState.encounter.type == "evac" else PixelArt.region(PixelArt.MAP, Rect2(75, 644, 38, 31))
	if RunState.encounter.type == "evac": $Background.modulate = Color(0.66, 0.81, 0.95)
	var cutout := ShaderMaterial.new()
	cutout.shader = preload("res://scenes/ui/sheet_key.gdshader")
	$Cargo.material = cutout
	_open_turn()

func _render() -> void:
	var state: Dictionary = RunState.encounter
	%TitleLabel.text = I18n.msg("event.%s.name" % state.id)
	%StatsLabel.text = GameText.contract_progress()
	var progress: String = I18n.msgf("hud.stock", [state.loot_remaining])
	if state.type == "evac": progress = I18n.msgf("hud.exit", [mini(100, int(state.actors[0].escape_progress))])
	elif state.type == "battle": progress = I18n.msgf("hud.breach", [mini(100, int(state.objective))])
	%NodeInfoLabel.text = I18n.msgf("hud.turn", [state.round, state.max_rounds, progress])
	$Cargo.visible = state.enemies.is_empty() and state.type in ["search", "evac"]
	var last: Dictionary = RunState.last_encounter_result
	for i in range(3):
		var actor: Dictionary = state.actors[i]
		var bubble: String = ""
		if i > 0:
			bubble = I18n.msg("personality." + actor.personality) if last.is_empty() else I18n.msg("bubble." + last.intents[i - 1].action)
		get_node("Ally%d" % i).display(actor, i, false, bubble, not last.is_empty() and animating)
		var foe: Control = get_node("Enemy%d" % i)
		foe.visible = i < state.enemies.size()
		if foe.visible: foe.display(state.enemies[i], i, true, "", false)
	%Feedback.text = I18n.msg("hud.your_move") if last.is_empty() else I18n.msgf("hud.delta", [last.loot_change, last.health_change])
	if boarding: %Feedback.text = I18n.msg("hud.boarding")
	elif state.actors[0].is_down: %Feedback.text = I18n.msg("status.down")
	if RunState.phase == "node_result":
		%Feedback.text = I18n.msg("result." + state.result) + "   ·   " + %Feedback.text
	%ContinueButton.visible = RunState.phase == "node_result"
	%ContinueButton.disabled = animating
	%ContinueButton.text = I18n.msg("hud.next")
	_render_choices()
	if RunState.phase == "results" and not animating: %ResultsPanel.display()

func _render_choices() -> void:
	choices.clear()
	var state: Dictionary = RunState.encounter
	if RunState.phase == "player_action":
		if not state.actors[0].is_down:
			if state.type != "evac": _add_choice(["scramble_loot", "scavenge"], "search")
			_add_choice(["attack_push", "focus_target", "suppress_fire", "strike"], "attack")
			if not _add_choice(["rescue"], "rescue"):
				if state.type == "evac":
					if state.actors[0].inventory_value > 0: _add_choice(["drop_load"], "exit")
				elif not _add_choice(["steal_bag"], "steal"):
					_add_choice(["hold_ground", "wait"], "guard")
			_add_choice(["extract"] if state.type == "evac" else ["retreat"], "exit")
	for button: Button in $Dock/Actions.get_children():
		var i: int = button.get_index()
		button.visible = i < choices.size()
		button.disabled = animating
		if button.visible:
			var choice: Dictionary = choices[i]
			button.icon = PixelArt.action_icon(choice.kind)
			button.text = I18n.msg("move." + choice.id)
			button.tooltip_text = I18n.msg(choice.summary)

func _add_choice(options: Array, kind: String) -> bool:
	for id in options:
		var card: Dictionary = EncounterResolver.action_definition(id)
		if card.has("name_key") and id not in RunState.encounter_hand: continue
		if not EncounterResolver.can_play(card, RunState.encounter): continue
		var targets: Array = EncounterResolver.targets(card, RunState.encounter)
		var target: Dictionary = targets[0]
		for candidate in targets:
			if card.target == "enemy" and candidate.health < target.health: target = candidate
			if card.target == "victim" and candidate.inventory_value > target.inventory_value: target = candidate
		choices.append({"id": id, "kind": kind, "target": target.id, "summary": card.get("summary_key", "action." + id + ".description")})
		return true
	return false

func _play(index: int) -> void:
	if animating or index < 0 or index >= choices.size(): return
	var choice: Dictionary = choices[index]
	boarding = RunState.encounter.id == "ferry" and choice.id == "extract"
	_resolve(choice.id, choice.target)

func _resolve(action_id: String, target_id: String) -> void:
	if not RunState.submit_action(action_id, target_id, "none"): return
	animating = true
	_render()
	get_tree().create_timer(0.45).timeout.connect(_finish_beat)

func _finish_beat() -> void:
	animating = false
	if RunState.phase == "round_result": RunState.continue_encounter()
	_open_turn()

func _open_turn() -> void:
	if RunState.phase == "player_action":
		if RunState.encounter.actors[0].is_down:
			_resolve("wait_rescue", "player")
			return
		if boarding:
			_resolve("extract", "player")
			return
	_render()

func _leave() -> void:
	if animating or RunState.phase != "node_result": return
	RunState.continue_encounter()
	if RunState.phase == "route": get_tree().change_scene_to_file(ROUTE_SCENE)
	else: _render()

func _restart(random_seed: int) -> void:
	RunState.new_run(random_seed)
	get_tree().change_scene_to_file(ROUTE_SCENE)
