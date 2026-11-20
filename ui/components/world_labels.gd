class_name WorldLabels
extends Control



const MIN_PX: = 9.0
const MAX_PX: = 40.0
const OUTLINE: = Color(0.0, 0.03, 0.04, 0.85)

var _shown: Array = []


func _ready() -> void :
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void :
	_shown.clear()
	var camera: = get_viewport().get_camera_3d()
	if camera == null:
		queue_redraw()
		return
	for node in get_tree().get_nodes_in_group(&"world_label"):
		var label: = node as WorldLabel
		if label == null or label.text.is_empty() or not label.is_visible_in_tree():
			continue
		var at: = label.global_position
		if camera.is_position_behind(at):
			continue
		var p: = camera.unproject_position(at)
		var px: = absf(p.y - camera.unproject_position(at + camera.global_basis.y * label.height).y)
		if px < MIN_PX * 0.6:
			continue
		_shown.append([p, minf(px, MAX_PX), label.text, label.modulate])
	queue_redraw()


func _draw() -> void :
	var font: = get_theme_default_font()
	for entry: Array in _shown:
		var size: = int(maxf(entry[1], MIN_PX))
		var width: = font.get_string_size(entry[2], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var at: Vector2 = entry[0] + Vector2( - width * 0.5, size * 0.35)
		var color: Color = entry[3]
		draw_string_outline(font, at, entry[2], HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(size / 4, 2), Color(OUTLINE, OUTLINE.a * color.a))
		draw_string(font, at, entry[2], HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
