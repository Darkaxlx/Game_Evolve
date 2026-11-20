class_name DevMenu
extends Control







const GAIN_PRESETS: = [1.0, 10.0, 100.0, 1000.0]
const SPEEDS: = [1.0, 2.0, 4.0]

const EVENTS: = [[&"mutant", "Mutant"], [&"carcass_fall", "Carcass"], [&"sunbeam", "Sunbeam"], 
	[&"nutrient_bloom", "Bloom"], [&"mutagen", "Mutagen"]]

var _panel: PanelContainer
var _gain_edit: LineEdit
var _free_check: CheckButton
var _speed_buttons: Dictionary = {}
var _skip_button: Button
var _result: Label
var _status: Label


func _ready() -> void :
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiTheme.build()
	_build()
	_panel.visible = false
	_refresh()


func _input(event: InputEvent) -> void :
	if not event.is_action_pressed("dev_menu"):
		return
	var focus: = get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	_panel.visible = not _panel.visible
	_refresh()
	get_viewport().set_input_as_handled()


func _process(_delta: float) -> void :
	if _panel.visible:
		_refresh_skip()


func _set_gain(value: float) -> void :
	Economy.gain_mult = clampf(value, 0.0, 1000000000.0) if is_finite(value) else 1.0
	_mark_used()
	_refresh()


func _set_speed(speed: float) -> void :
	Engine.time_scale = speed
	_mark_used()
	_refresh()


func _skip() -> void :
	var phase: = get_tree().get_first_node_in_group(&"phase")
	if phase == null or not phase.has_method(&"debug_command"):
		_result.text = "No stage is running."
		return
	GameState.set_flag(&"dev_assisted")
	_result.text = str(phase.call(&"debug_command", PackedStringArray(["next"])))


func _event(id: StringName) -> void :
	var phase: = get_tree().get_first_node_in_group(&"phase")
	if phase == null or not phase.has_method(&"debug_command"):
		_result.text = "No stage is running."
		return
	GameState.set_flag(&"dev_assisted")
	_result.text = str(phase.call(&"debug_command", PackedStringArray(["event", String(id)])))



func _mark_used() -> void :
	if Economy.gain_mult != 1.0 or Economy.free_purchases or Engine.time_scale != 1.0:
		GameState.set_flag(&"dev_assisted")


func _refresh() -> void :
	if not is_node_ready():
		return
	if not _gain_edit.has_focus():
		_gain_edit.text = _format(Economy.gain_mult)
	_free_check.set_pressed_no_signal(Economy.free_purchases)
	for speed: float in _speed_buttons:
		(_speed_buttons[speed] as Button).set_pressed_no_signal(is_equal_approx(Engine.time_scale, speed))
	_refresh_skip()
	var on: PackedStringArray = []
	if Economy.gain_mult != 1.0:
		on.append("gains ×%s" % _format(Economy.gain_mult))
	if Economy.free_purchases:
		on.append("free purchases")
	if Engine.time_scale != 1.0:
		on.append("speed ×%s" % _format(Engine.time_scale))
	_status.text = "DEV: " + " · ".join(on) if not on.is_empty() else ""
	_status.visible = not on.is_empty()


func _refresh_skip() -> void :
	if GameState.get_phase_value(&"text_mode") > 0.0:
		_skip_button.text = "Open your eyes (end the text phase)"
		return
	var tier: = int(GameState.get_phase_value(&"tier"))
	var next: TierDef = null
	for t: TierDef in ContentDB.active(&"TierDef"):
		if t.index == tier + 1:
			next = t
	_skip_button.text = "Skip to Stage %d (%s)" % [next.index, next.get_title()] if next != null else "Emerge now"


static func _format(x: float) -> String:
	return str(int(x)) if is_equal_approx(x, roundf(x)) and absf(x) < 1000000000.0 else str(snappedf(x, 0.01))


func _build() -> void :

	_status = Label.new()
	_status.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_status.offset_left = -470.0
	_status.offset_right = -108.0
	_status.offset_top = 24.0
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status.add_theme_color_override("font_color", Color(1.0, 0.55, 0.4))
	_status.add_theme_font_size_override("font_size", 14)
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_status)

	_panel = PanelContainer.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_panel.offset_left = -200.0
	_panel.offset_right = 200.0
	_panel.offset_top = 64.0
	_panel.grow_vertical = Control.GROW_DIRECTION_END
	add_child(_panel)
	var box: = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_panel.add_child(box)
	var title: = Label.new()
	title.text = "Dev menu  (L)"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1.0, 0.65, 0.45))
	box.add_child(title)
	var note: = Label.new()
	note.text = "For testing. Nothing here is saved."
	note.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	note.add_theme_font_size_override("font_size", 13)
	box.add_child(note)


	var gain_row: = HBoxContainer.new()
	gain_row.add_theme_constant_override("separation", 6)
	box.add_child(gain_row)
	var gain_label: = Label.new()
	gain_label.text = "Gains ×"
	gain_label.tooltip_text = "Multiplies everything you earn: Biomass, DNA, offline, generators, colony, rewards."
	gain_label.mouse_filter = Control.MOUSE_FILTER_PASS
	gain_row.add_child(gain_label)
	_gain_edit = LineEdit.new()
	_gain_edit.custom_minimum_size = Vector2(80, 0)
	_gain_edit.tooltip_text = "Type a multiplier and press Enter."
	_gain_edit.text_submitted.connect( func(text: String) -> void :
		_set_gain(text.to_float() if text.is_valid_float() else Economy.gain_mult)
		_gain_edit.release_focus())
	gain_row.add_child(_gain_edit)
	for preset: float in GAIN_PRESETS:
		var b: = _button(gain_row, "×%s" % _format(preset))
		b.pressed.connect(_set_gain.bind(preset))

	var speed_row: = HBoxContainer.new()
	speed_row.add_theme_constant_override("separation", 6)
	box.add_child(speed_row)
	var speed_label: = Label.new()
	speed_label.text = "Game speed"
	speed_row.add_child(speed_label)
	var group: = ButtonGroup.new()
	for speed: float in SPEEDS:
		var b: = _button(speed_row, "×%s" % _format(speed))
		b.toggle_mode = true
		b.button_group = group
		b.pressed.connect(_set_speed.bind(speed))
		_speed_buttons[speed] = b

	_free_check = CheckButton.new()
	_free_check.text = "Free purchases (prices still climb)"
	_free_check.focus_mode = Control.FOCUS_NONE
	_free_check.toggled.connect( func(on: bool) -> void :
		Economy.free_purchases = on
		_mark_used()
		_refresh())
	box.add_child(_free_check)

	_skip_button = _button(box, "Skip to the next stage")
	_skip_button.custom_minimum_size = Vector2(0, 40)
	_skip_button.pressed.connect(_skip)

	var sight: = _button(box, "Sight +1 (next sense, free)")
	sight.pressed.connect( func() -> void :
		var phase: = get_tree().get_first_node_in_group(&"phase")
		if phase != null and phase.has_method(&"debug_command"):
			GameState.set_flag(&"dev_assisted")
			_result.text = str(phase.call(&"debug_command", PackedStringArray(["see"]))))
	var pick: = _button(box, "Grant a Mutation pick")
	pick.pressed.connect( func() -> void :
		GameState.set_flag(&"dev_assisted")
		_result.text = "Mutation pick waiting (M)." if Mutations.grant_pick() else "No Mutations left to offer.")
	var event_row: = HBoxContainer.new()
	event_row.add_theme_constant_override("separation", 6)
	box.add_child(event_row)
	var event_label: = Label.new()
	event_label.text = "Event"
	event_row.add_child(event_label)
	for spec: Array in EVENTS:
		var b: = _button(event_row, spec[1])
		b.pressed.connect(_event.bind(spec[0]))
	_result = Label.new()
	_result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	_result.add_theme_font_size_override("font_size", 13)
	box.add_child(_result)


func _button(parent: Control, text: String) -> Button:
	var b: = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	parent.add_child(b)
	return b
