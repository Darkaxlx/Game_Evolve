class_name StageCover
extends CanvasLayer






const FADE: = 0.6

var _root: ColorRect


func _init() -> void :
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = ColorRect.new()
	_root.color = Color(UiTheme.BG_SOLID, 1.0)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var label: = Label.new()
	label.theme = UiTheme.build()
	label.text = "…"
	label.add_theme_font_size_override("font_size", 40)
	label.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(label)



func set_text(text: String) -> void :
	(_root.get_child(0) as Label).text = text



func shown() -> void :
	await get_tree().process_frame

	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw



func fade_out() -> void :
	var t: = create_tween()
	t.tween_property(_root, "modulate:a", 0.0, FADE)
	t.tween_callback(queue_free)
