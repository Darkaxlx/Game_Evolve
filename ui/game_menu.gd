class_name GameMenu
extends Control




var _paused_world: = false
var _main: VBoxContainer
var _confirm: VBoxContainer


func _ready() -> void :
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiTheme.build()
	_paused_world = not get_tree().paused
	get_tree().paused = true
	_build()


func close() -> void :
	if _paused_world:
		get_tree().paused = false
	queue_free()


func _input(event: InputEvent) -> void :
	if event.is_action_pressed("menu"):
		if _confirm.visible:
			_show_confirm(false)
		else:
			close()
		get_viewport().set_input_as_handled()


func _show_confirm(on: bool) -> void :
	_main.visible = not on
	_confirm.visible = on


func _start_over() -> void :
	var was_paused: = get_tree().paused
	get_tree().paused = false
	if not SaveManager.start_new_game():
		get_tree().paused = was_paused
		_note(_confirm, "Couldn't make a backup of your save, so nothing was erased.")


func _build() -> void :
	var dim: = ColorRect.new()
	dim.color = Color(0.0, 0.02, 0.03, 0.75)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center: = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel: = PanelContainer.new()
	panel.custom_minimum_size = Vector2(420, 0)
	center.add_child(panel)
	var pages: = VBoxContainer.new()
	panel.add_child(pages)

	_main = _page(pages, "Paused")
	if not SaveManager.profile.is_empty():
		_note(_main, "Test profile: %s (not your real save)" % SaveManager.profile)
	_button(_main, "Resume  (Esc)", close)
	_button(_main, "Start a new game…", _show_confirm.bind(true))
	_add_volume_sliders(_main)
	if GameState.current_phase != &"micro":
		_add_dof_toggle(_main)
	if Analytics.is_eligible():
		_add_stats_toggle(_main)
	_add_build_info(_main)

	_confirm = _page(pages, "Start a new game?")
	_note(_confirm, "You'll start over as a single cell. Everything in this save is erased: Biomass, DNA, parts, upgrades, Legacy and finished stages.")
	_note(_confirm, "A backup copy of your current save is kept in the save folder. Settings stay as they are.")
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_confirm.add_child(row)
	var cancel: = _button(row, "Cancel", _show_confirm.bind(false))
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var erase: = _button(row, "Erase and start over", _start_over)
	erase.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	erase.add_theme_color_override("font_color", Color(1.0, 0.6, 0.5))
	_confirm.visible = false



func _add_volume_sliders(parent: Control) -> void :
	for spec in [["Volume", "master_volume"], ["Music", "music_volume"], ["Effects", "sfx_volume"]]:
		var row: = HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		parent.add_child(row)
		var label: = Label.new()
		label.text = spec[0]
		label.custom_minimum_size = Vector2(80, 0)
		label.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
		row.add_child(label)
		var slider: = HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.value = float(Settings.get(spec[1]))
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.focus_mode = Control.FOCUS_NONE
		var key: String = spec[1]
		slider.value_changed.connect( func(v: float) -> void :
			Settings.set(key, v)
			Settings.apply()
			Settings.save_settings())
		row.add_child(slider)




func _add_dof_toggle(parent: Control) -> void :
	var toggle: = CheckButton.new()
	toggle.text = "Depth of field"
	toggle.button_pressed = Settings.depth_of_field
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.add_theme_font_size_override("font_size", 16)
	toggle.tooltip_text = "Blurs what's far behind or close in front of you while you're small. Turn it off if the game runs slowly."
	toggle.toggled.connect( func(on: bool) -> void :
		Settings.depth_of_field = on
		Settings.apply()
		Settings.save_settings())
	parent.add_child(toggle)



func _add_stats_toggle(parent: Control) -> void :
	var toggle: = CheckButton.new()
	toggle.text = "Share anonymous play stats"
	toggle.button_pressed = Analytics.shares()
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.add_theme_font_size_override("font_size", 16)
	toggle.toggled.connect(Analytics.set_sharing)
	parent.add_child(toggle)
	_note(parent, "Progress, purchases and timings, with a random id: no personal information. It helps balance the game.")




func _add_build_info(parent: Control) -> void :
	var parts: = ["v" + Analytics.build_version()]
	if Analytics.is_eligible():
		parts.append("stats id " + Analytics.short_player_id())
	var info: = Label.new()
	info.text = "  ·  ".join(parts)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	info.add_theme_font_size_override("font_size", 12)
	info.add_theme_color_override("font_color", Color(UiTheme.TEXT_DIM, 0.55))
	parent.add_child(info)


func _page(parent: Control, title: String) -> VBoxContainer:
	var page: = VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	parent.add_child(page)
	var label: = Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size", 26)
	label.add_theme_color_override("font_color", UiTheme.ACCENT)
	page.add_child(label)
	return page


func _note(parent: Control, text: String) -> void :
	var label: = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	label.add_theme_font_size_override("font_size", 15)
	parent.add_child(label)


func _button(parent: Control, text: String, action: Callable) -> Button:
	var b: = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 44)
	b.add_theme_font_size_override("font_size", 17)
	b.pressed.connect(action)
	parent.add_child(b)
	return b
