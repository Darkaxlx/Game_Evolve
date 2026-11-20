class_name WorldHealthBars
extends Control







const SHOW_SECONDS: = 3.0
const FADE_SECONDS: = 0.6
const HEIGHT: = 5.0
const MIN_WIDTH: = 28.0
const MAX_WIDTH: = 150.0
const BACK: = Color(0.02, 0.05, 0.06, 0.8)
const HIGH: = Color(1.0, 0.82, 0.3)
const LOW: = Color(1.0, 0.25, 0.2)

var _bars: Array[Dictionary] = []


func _ready() -> void :
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void :
	_bars.clear()
	var camera: = get_viewport().get_camera_3d()
	for node in get_tree().get_nodes_in_group(&"health_bar"):
		var o: = node as Organism
		if o == null:
			continue
		var age: = o.since_damage()
		var boss: = o.creature != null and o.creature.apex
		if not o.is_visible_in_tree() or o.frozen or o.hp <= 0.0:
			if not boss:
				o.remove_from_group(&"health_bar")
			continue
		if age > SHOW_SECONDS + FADE_SECONDS and not boss:
			o.remove_from_group(&"health_bar")
			continue
		if camera == null or camera.is_position_behind(o.global_position):
			continue

		var center: = camera.unproject_position(o.global_position)
		var edge: = camera.unproject_position(o.global_position + Vector3(o.bound_radius(), 0.0, 0.0))
		var top: = camera.unproject_position(o.global_position + Vector3(0.0, 0.0, - o.bound_radius()))
		var width: = clampf(absf(edge.x - center.x) * 1.6, MIN_WIDTH, MAX_WIDTH)
		var alpha: = 1.0 if boss else clampf((SHOW_SECONDS + FADE_SECONDS - age) / FADE_SECONDS, 0.0, 1.0)
		_bars.append({"pos": Vector2(center.x - width * 0.5, minf(top.y, center.y) - 18.0), "width": width, 
			"fraction": clampf(o.hp / maxf(o.max_hp, 0.001), 0.0, 1.0), "alpha": alpha, "boss": boss})
	queue_redraw()


func _draw() -> void :
	for b in _bars:
		var pos: Vector2 = b.pos
		var width: float = b.width
		var h: = HEIGHT * (1.5 if b.boss else 1.0)
		var alpha: float = b.alpha
		var fraction: float = b.fraction
		draw_rect(Rect2(pos - Vector2(1, 1), Vector2(width + 2.0, h + 2.0)), Color(BACK, BACK.a * alpha))
		var fill: = LOW.lerp(HIGH, fraction)
		draw_rect(Rect2(pos, Vector2(width * fraction, h)), Color(fill, alpha))
