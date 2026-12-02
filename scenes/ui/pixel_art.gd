class_name PixelArt
extends RefCounted

const BATTLE: Texture2D = preload("res://assets/ui/chibi_pixel/components/battle-event-ui-components.png")
const MAP: Texture2D = preload("res://assets/ui/chibi_pixel/components/route-selection-ui-components.png")
const TILE_X: Dictionary = {"attack": 17, "guard": 110, "steal": 199, "search": 289, "rescue": 555, "exit": 648}
const MAP_X: Dictionary = {"battle": 24, "search": 109, "accident": 195, "evac": 353, "start": 274}

static func region(sheet: Texture2D, rect: Rect2) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = sheet
	var scale_factor: float = sheet.get_width() / 760.0
	texture.region = Rect2((rect.position * scale_factor).round(), (rect.size * scale_factor).round())
	texture.filter_clip = true
	return texture

static func action_icon(kind: String) -> AtlasTexture:
	return region(BATTLE, Rect2(TILE_X[kind] + 4, 478, 70, 51))

static func map_icon(kind: String) -> AtlasTexture:
	return region(MAP, Rect2(MAP_X[kind], 261, 64, 70))

# Outlines follow the three existing characters on the component sheet, in local texels.
static func dress(figure: Polygon2D, variant: int, enemy: bool) -> void:
	var shapes: Array = [
		[Vector2(36,58),Vector2(51,46),Vector2(75,32),Vector2(90,30),Vector2(116,22),Vector2(150,34),Vector2(168,49),Vector2(181,71),Vector2(173,99),Vector2(159,106),Vector2(148,137),Vector2(169,155),Vector2(172,170),Vector2(190,177),Vector2(189,186),Vector2(155,185),Vector2(151,201),Vector2(146,217),Vector2(151,238),Vector2(117,239),Vector2(112,215),Vector2(92,212),Vector2(80,221),Vector2(45,218),Vector2(36,197),Vector2(32,178),Vector2(20,169),Vector2(24,140),Vector2(36,119),Vector2(48,112),Vector2(38,96)],
		[Vector2(44,74),Vector2(50,45),Vector2(68,27),Vector2(84,20),Vector2(131,23),Vector2(153,41),Vector2(157,66),Vector2(177,82),Vector2(179,90),Vector2(156,89),Vector2(155,112),Vector2(144,127),Vector2(150,141),Vector2(170,154),Vector2(170,162),Vector2(187,168),Vector2(185,178),Vector2(154,175),Vector2(150,194),Vector2(146,208),Vector2(151,231),Vector2(115,232),Vector2(107,208),Vector2(82,200),Vector2(65,223),Vector2(33,221),Vector2(34,199),Vector2(44,181),Vector2(18,178),Vector2(15,147),Vector2(17,121),Vector2(26,102),Vector2(49,93)],
		[Vector2(44,66),Vector2(52,44),Vector2(77,27),Vector2(103,23),Vector2(139,28),Vector2(160,44),Vector2(176,73),Vector2(178,96),Vector2(161,91),Vector2(153,119),Vector2(144,132),Vector2(163,151),Vector2(167,164),Vector2(192,176),Vector2(190,186),Vector2(155,178),Vector2(148,195),Vector2(146,210),Vector2(151,231),Vector2(115,231),Vector2(107,208),Vector2(87,201),Vector2(70,219),Vector2(33,216),Vector2(34,193),Vector2(40,181),Vector2(16,182),Vector2(14,154),Vector2(10,135),Vector2(10,109),Vector2(22,88),Vector2(41,81)]
	]
	var points := PackedVector2Array(shapes[variant])
	var uv := PackedVector2Array()
	var atlas_origin := Vector2(55, [78, 396, 714][variant])
	for point in points: uv.append(atlas_origin + point)
	figure.texture = BATTLE
	figure.polygon = points
	figure.uv = uv
	figure.scale = Vector2(-1 if enemy else 1, 1)
	figure.position = Vector2(205 if enemy else 0, -16)
	if enemy: figure.modulate = Color(1.0, 0.65, 0.57)
