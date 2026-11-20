class_name OffscreenIndicators
extends Control








const MARGIN: = 46.0
const COLORS: = {&"bloom": Color(0.75, 1.0, 0.45), &"mutagen": Color(1.0, 0.55, 1.0), 
	&"vents": Color(1.0, 0.5, 0.2), &"mutant": Color(1.0, 0.82, 0.25), &"carcass": Color(1.0, 0.4, 0.35), 
	&"sunbeam": Color(1.0, 0.95, 0.65), &"raft": Color(0.55, 0.85, 0.35), &"skeleton": Color(0.95, 0.92, 0.8), 
	&"beetle": Color(0.7, 1.0, 0.85), 
	&"fruit": Color(1.0, 0.7, 0.35), &"nest": Color(1.0, 0.55, 0.7), &"den": Color(0.95, 0.85, 0.7), 
	&"den_allied": Color(0.55, 1.0, 0.6), &"epic": Color(1.0, 0.25, 0.2), &"golden": Color(1.0, 0.8, 0.3), 
	&"tar": Color(0.6, 0.45, 0.4), &"migration": Color(1.0, 0.75, 0.55), &"quarry": Color(0.95, 0.35, 0.55), 
	&"grove": Color(0.5, 0.95, 0.4), &"dig": Color(0.85, 0.65, 0.4)}
const LABELS: = {&"nest": "Nest", &"quarry": "Quarry"}

const LABEL_IN: = 34.0


var inset_top: = 140.0
var inset_bottom: = 120.0
var inset_right: = 0.0
var _arrows: Array[Control] = []
var _labels: Array[Label] = []


func _ready() -> void :
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void :
	var camera: = get_viewport().get_camera_3d()
	var used: = 0
	if camera != null:
		var has_eyes: = Evolution.count_placed(&"eyespot") > 0
		var rect: = Rect2(Vector2(MARGIN, inset_top), 
			Vector2(size.x - inset_right - MARGIN * 2.0, size.y - inset_top - inset_bottom))
		var center: = rect.get_center()
		for node in get_tree().get_nodes_in_group(&"hud_marker"):
			var target: = node as Node3D
			if target == null or not target.is_visible_in_tree():
				continue
			var kind: StringName = target.get_meta(&"marker_kind", &"")
			if kind == &"mutagen" and not has_eyes:
				continue
			if target.has_meta(&"needs_parts") and not _any_placed(target.get_meta(&"needs_parts")):
				continue
			var behind: = camera.is_position_behind(target.global_position)
			var p: = camera.unproject_position(target.global_position)
			if not behind and rect.has_point(p):
				continue
			var dir: = (p - center) * (-1.0 if behind else 1.0)
			if dir.length_squared() < 1.0:
				continue
			var color: Color = COLORS.get(kind, Color.WHITE)
			var arrow: = _arrow(used, color)
			used += 1
			arrow.position = _edge_point(center, dir.normalized(), rect)
			arrow.rotation = dir.angle()
			arrow.visible = true
			var label: = _labels[used - 1]
			label.visible = LABELS.has(kind)
			if label.visible:
				if label.text != LABELS[kind]:
					label.text = LABELS[kind]
					label.reset_size()
				label.modulate = color
				label.position = arrow.position - dir.normalized() * LABEL_IN - label.size * 0.5
	for i in range(used, _arrows.size()):
		_arrows[i].visible = false
		_labels[i].visible = false


static func _any_placed(parts: Array) -> bool:
	for id in parts:
		if Evolution.count_placed(StringName(str(id))) > 0:
			return true
	return false


static func _edge_point(center: Vector2, dir: Vector2, rect: Rect2) -> Vector2:
	var tx: = INF
	var ty: = INF
	if absf(dir.x) > 0.0001:
		tx = ((rect.end.x if dir.x > 0.0 else rect.position.x) - center.x) / dir.x
	if absf(dir.y) > 0.0001:
		ty = ((rect.end.y if dir.y > 0.0 else rect.position.y) - center.y) / dir.y
	return center + dir * minf(tx, ty)


func _arrow(i: int, color: Color) -> Control:
	while _arrows.size() <= i:
		var holder: = Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tri: = Polygon2D.new()
		tri.color = Color.WHITE
		tri.polygon = PackedVector2Array([Vector2(16, 0), Vector2(-10, -11), Vector2(-4, 0), Vector2(-10, 11)])
		holder.add_child(tri)
		add_child(holder)
		_arrows.append(holder)
		var label: = Label.new()
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_size_override("font_size", 15)
		label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.8))
		label.add_theme_constant_override("outline_size", 5)
		label.visible = false
		add_child(label)
		_labels.append(label)
	var arrow: = _arrows[i]


	arrow.modulate = color
	return arrow
