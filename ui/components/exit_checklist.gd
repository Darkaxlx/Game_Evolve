class_name ExitChecklist
extends PanelContainer







var phase_def: PhaseDef
var _title: Label
var _rows: Array[Label] = []
var _button: Button
var _next_button: Button
var _confirm: VBoxContainer


func setup(def: PhaseDef) -> void :
	phase_def = def
	mouse_filter = Control.MOUSE_FILTER_PASS
	var box: = VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	add_child(box)
	_title = Label.new()
	_title.text = def.get_exit_title().to_upper()
	_title.add_theme_color_override("font_color", UiTheme.ACCENT)
	_title.add_theme_font_size_override("font_size", 16)
	box.add_child(_title)
	for c in def.exit_requirements:
		var row: = Label.new()
		row.add_theme_font_size_override("font_size", 14)
		row.set_meta(&"condition", c)
		box.add_child(row)
		_rows.append(row)
	_button = Button.new()
	_button.text = def.exit_action if not def.exit_action.is_empty() else "COMPLETE"
	_button.focus_mode = Control.FOCUS_NONE
	_button.custom_minimum_size = Vector2(0, 44)
	_button.add_theme_font_size_override("font_size", 18)
	_button.pressed.connect( func() -> void : EventBus.phase_exit_requested.emit())
	box.add_child(_button)
	_next_button = Button.new()
	_next_button.focus_mode = Control.FOCUS_NONE
	_next_button.custom_minimum_size = Vector2(0, 38)
	_next_button.visible = false
	_next_button.pressed.connect( func() -> void : _show_confirm(true))
	box.add_child(_next_button)
	_confirm = VBoxContainer.new()
	_confirm.visible = false
	box.add_child(_confirm)


func refresh() -> void :
	if phase_def == null:
		return
	for row in _rows:
		var c: ConditionDef = row.get_meta(&"condition")
		var met: = c != null and c.is_met(Unlocks.ctx)
		row.text = ("✔  " if met else "○  ") + (c.text() if c != null else "")
		row.add_theme_color_override("font_color", UiTheme.ACCENT if met else UiTheme.TEXT_DIM)
	var ready: = phase_def.exit_ready(Unlocks.ctx)
	_button.disabled = not ready
	_button.tooltip_text = "" if ready else "Complete every requirement first."
	var next: = next_stage()
	_next_button.visible = next != null and not _confirm.visible
	if next != null:
		_next_button.text = "Begin the %s" % next.get_title()




func next_stage() -> PhaseDef:
	if phase_def == null or not GameState.is_phase_completed(phase_def.id):
		return null
	return ContentDB.playable_phase(phase_def.next_phase)


func _show_confirm(on: bool) -> void :
	for child in _confirm.get_children():
		child.queue_free()
	_confirm.visible = on
	var next: = next_stage()
	if not on or next == null:
		_confirm.visible = false
		refresh()
		return
	_next_button.visible = false
	var note: = Label.new()
	note.text = tr(phase_def.leave_note)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(220, 0)
	note.add_theme_font_size_override("font_size", 13)
	note.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	_confirm.add_child(note)
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_confirm.add_child(row)
	var go: = Button.new()
	go.text = "Begin"
	go.focus_mode = Control.FOCUS_NONE
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go.pressed.connect( func() -> void : EventBus.phase_advance_requested.emit(next.id))
	row.add_child(go)
	var back: = Button.new()
	back.text = "Not yet"
	back.focus_mode = Control.FOCUS_NONE
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.pressed.connect(_show_confirm.bind(false))
	row.add_child(back)
