class_name BeginOverlay
extends ColorRect




const GROUP: = &"begin_overlay"

var _done: = false


func _ready() -> void :
	add_to_group(GROUP)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.0, 0.02, 0.03, 0.62)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var center: = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var box: = VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)

	var title: = Label.new()
	title.text = "INCREVOLVE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_color", UiTheme.ACCENT)
	box.add_child(title)

	var tagline: = Label.new()
	tagline.text = "From a speck of protoplasm to… something more."
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tagline.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	box.add_child(tagline)

	var prompt: = Label.new()
	prompt.text = "Click to begin"
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", 24)
	box.add_child(prompt)
	var pulse: = prompt.create_tween().set_loops()
	pulse.tween_property(prompt, "modulate:a", 0.35, 0.9)
	pulse.tween_property(prompt, "modulate:a", 1.0, 0.9)
	if Analytics.needs_notice():
		_add_stats_notice(box)




func _add_stats_notice(box: VBoxContainer) -> void :
	var spacer: = Control.new()
	spacer.custom_minimum_size = Vector2(0, 18)
	box.add_child(spacer)
	var note: = Label.new()
	note.text = "Increvolve shares anonymous play stats (how far you get, what you buy, how long it takes) to help balance the game. No personal information. You can turn this off any time in the Menu."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(560, 0)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size", 14)
	note.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	box.add_child(note)
	var opt_out: = Button.new()
	opt_out.text = "Don't share stats"
	opt_out.flat = true
	opt_out.focus_mode = Control.FOCUS_NONE
	opt_out.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	opt_out.add_theme_font_size_override("font_size", 14)
	opt_out.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	opt_out.pressed.connect( func() -> void :
		Analytics.acknowledge_notice(false)
		begin())
	box.add_child(opt_out)


func _gui_input(event: InputEvent) -> void :
	if event is InputEventMouseButton and event.pressed:
		begin()


func _unhandled_key_input(event: InputEvent) -> void :
	if event.is_pressed() and not _done:
		begin()
		get_viewport().set_input_as_handled()


func begin() -> void :
	if _done:
		return
	_done = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if Analytics.needs_notice():
		Analytics.acknowledge_notice(true)
	EventBus.game_started.emit()
	var tween: = create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.5)
	tween.tween_callback(queue_free)
