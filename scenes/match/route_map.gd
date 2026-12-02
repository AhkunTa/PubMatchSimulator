extends Control

const MARKER: PackedScene = preload("res://scenes/ui/route_marker.tscn")
const ENCOUNTER_SCENE: String = "res://scenes/match/encounter.tscn"
var markers: Dictionary = {}

func _ready() -> void:
	if RunState.phase != "route":
		get_tree().change_scene_to_file.call_deferred(ENCOUNTER_SCENE)
		return
	%TitleLabel.text = I18n.msg("hud.map")
	%StatsLabel.text = GameText.contract_progress()
	%Hint.text = I18n.msg("hud.choose_stop")
	for node in RunState.route_nodes:
		var marker: Button = MARKER.instantiate()
		var current: bool = node.id == RunState.current_node_id
		var available: bool = node.id in RunState.available_node_ids
		var event: Dictionary = GameContent.find("events", node.event_id)
		var kind: String = event.get("type", "start")
		marker.get_node("Icon").texture = PixelArt.map_icon(kind)
		marker.get_node("Name").text = I18n.msg("hud.here" if current else "event.%s.name" % node.event_id)
		marker.get_node("Name").visible = available or current
		if not event.is_empty(): marker.tooltip_text = I18n.msg("event.%s.description" % node.event_id)
		marker.modulate = Color.WHITE if available else (Color(1, 0.85, 0.46) if current else Color(0.64, 0.61, 0.58, 0.84))
		marker.disabled = not available
		marker.pressed.connect(_enter.bind(node.id))
		markers[node.id] = marker
		%RouteBoard.add_child(marker)
	%RouteBoard.draw.connect(_draw_links)
	%RouteBoard.resized.connect(_layout_route)
	_layout_route()

func _layout_route() -> void:
	for node in RunState.route_nodes:
		var marker: Button = markers[node.id]
		var space: Vector2 = %RouteBoard.size - marker.size
		marker.position = Vector2(float(node.layer) / 5.0 * space.x, inverse_lerp(0.10, 0.90, node.row) * space.y).round()
	%RouteBoard.queue_redraw()

func _draw_links() -> void:
	for node in RunState.route_nodes:
		for id in node.outgoing:
			var color: Color = Color(0.13, 0.09, 0.06, 0.8)
			if node.id == RunState.current_node_id: color = Color(1.0, 0.84, 0.36)
			elif node.id + "->" + id in RunState.traveled_edge_ids: color = Color(0.55, 0.85, 0.49)
			var a: Vector2 = markers[node.id].position + Vector2(91, 40)
			var b: Vector2 = markers[id].position + Vector2(91, 40)
			%RouteBoard.draw_dashed_line(a, b, Color(0.12, 0.08, 0.06, 0.88), 9, 16)
			%RouteBoard.draw_dashed_line(a, b, color, 5, 16)

func _enter(id: String) -> void:
	if RunState.choose_route_node({"id": id}):
		get_tree().change_scene_to_file(ENCOUNTER_SCENE)
