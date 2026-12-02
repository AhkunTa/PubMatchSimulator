extends Node

# Engine-rendered scene artifacts for visual QA; no gameplay code creates UI nodes.
func _ready() -> void:
	await _capture_run()
	# Keep the process available briefly for the MCP debug-output tool.
	await get_tree().create_timer(8).timeout
	get_tree().quit()

func _capture_run() -> void:
	RunState.new_run(42)
	var route: Node = load("res://scenes/match/route_map.tscn").instantiate()
	add_child(route)
	await _capture("route")
	route.queue_free()
	await get_tree().process_frame
	RunState.choose_route_node(GameContent.find("route", "n1a"))
	RunState.encounter_hand = ["attack_push", "suppress_fire", "scramble_loot", "steal_bag", "drop_load"]
	RunState.encounter_deck = ["focus_target", "close_swap", "hold_ground", "fallback", "rear_guard", "follow_me", "escape_first"]
	var scene: Node = load("res://scenes/match/encounter.tscn").instantiate()
	add_child(scene)
	await _capture("encounter")
	RunState.encounter.actors[0].is_evacuated = true
	RunState.squad_members = RunState.encounter.actors.duplicate(true)
	MatchFlow.finish_run(RunState, "evac_success")
	scene.get_node("%ResultsPanel").display()
	await _capture("results")
	scene.queue_free()
	await get_tree().process_frame

func _capture(file_name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	image.save_png("/tmp/pubmatch-%s.png" % file_name)
	print("Rendered ", file_name)
