class_name LateralLine
extends Control






const RANGE_RADII: = 30.0
const RANGE_PER_LEVEL: = 15.0
const MAX_SHOWN: = 12
const REFRESH: = 0.2
const PREY: = Color(0.55, 1.0, 0.6)
const DANGER: = Color(1.0, 0.4, 0.35)

const DANGER_SIZE: = 0.8


var indicators: OffscreenIndicators
var _marks: Array[Dictionary] = []
var _timer: = 0.0


func _ready() -> void :
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void :
	_timer -= delta
	if _timer <= 0.0:
		_timer = REFRESH
		_sense()
	if not _marks.is_empty():
		queue_redraw()


func _sense() -> void :
	var had: = not _marks.is_empty()
	_marks.clear()
	var level: = Stats.get_value(&"lateral_line")
	var phase: = get_tree().get_first_node_in_group(&"phase")
	var camera: = get_viewport().get_camera_3d()
	var player: = phase.get(&"player") as Organism if phase != null else null
	var field: = phase.get(&"creature_field") as CreatureField if phase != null else null
	if level <= 0.0 or camera == null or player == null or field == null or (phase != null and phase.get(&"cinematic") == true):
		if had:
			queue_redraw()
		return
	var reach: = player.radius * (RANGE_RADII + RANGE_PER_LEVEL * (level - 1.0))
	var top: = indicators.inset_top if indicators != null else 140.0
	var bottom: = indicators.inset_bottom if indicators != null else 120.0
	var right: = indicators.inset_right if indicators != null else 0.0
	var margin: = OffscreenIndicators.MARGIN * 0.6
	var rect: = Rect2(Vector2(margin, top), Vector2(size.x - right - margin * 2.0, size.y - top - bottom))
	var center: = rect.get_center()
	var pp: = player.plane_position()
	var found: Array[Organism] = field.near(pp, reach)

	var danger: = {}
	for c in found:
		danger[c] = is_danger(c.creature, c.size, player.size)
	found.sort_custom( func(a: Organism, b: Organism) -> bool:
		if danger[a] != danger[b]:
			return danger[a]
		return a.plane_position().distance_squared_to(pp) < b.plane_position().distance_squared_to(pp))
	for c in found:
		if _marks.size() >= MAX_SHOWN:
			break
		var behind: = camera.is_position_behind(c.global_position)
		var p: = camera.unproject_position(c.global_position)
		if not behind and rect.has_point(p):
			continue
		var dir: = (p - center) * (-1.0 if behind else 1.0)
		if dir.length_squared() < 1.0:
			continue
		var dist: float = c.plane_position().distance_to(pp)
		_marks.append({"at": OffscreenIndicators._edge_point(center, dir.normalized(), rect), "angle": dir.angle(), 
			"color": DANGER if danger[c] else PREY, 
			"strength": clampf(1.0 - dist / reach, 0.2, 1.0)})
	queue_redraw()




static func is_danger(def: CreatureDef, its_size: float, player_size: float) -> bool:
	if def == null:
		return false
	if def.apex:
		return true
	return def.role != CreatureDef.Role.PREY and its_size >= player_size * DANGER_SIZE


func _draw() -> void :
	var t: = Time.get_ticks_msec() / 1000.0
	for m in _marks:

		for i in 3:
			var k: = fposmod(t * 0.8 + i / 3.0, 1.0)
			var color: Color = m.color
			color.a = (1.0 - k) * 0.95 * float(m.strength)
			draw_arc(m.at, 8.0 + 28.0 * k, float(m.angle) - 0.9, float(m.angle) + 0.9, 14, color, 3.5, true)
