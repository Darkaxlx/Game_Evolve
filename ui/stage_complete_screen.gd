class_name StageCompleteScreen
extends Control





const FADE_IN: = 1.4

var phase_id: StringName
var _flash: ColorRect
var _export_box: TextEdit


func setup(completed: StringName) -> void :
	phase_id = completed


func _ready() -> void :
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiTheme.build()
	var def: = ContentDB.get_def(&"PhaseDef", phase_id) as PhaseDef
	var next: PhaseDef = null
	if def != null:
		next = ContentDB.playable_phase(def.next_phase)
	var backdrop: = ColorRect.new()
	backdrop.color = Color(0.01, 0.04, 0.05, 0.82)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var center: = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel: = PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 0)
	center.add_child(panel)
	var box: = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	_label(box, "STAGE COMPLETE", 14, UiTheme.TEXT_DIM)
	_label(box, def.get_exit_title() if def != null else "Complete", 42, UiTheme.ACCENT)
	if def != null:
		_label(box, def.get_title(), 16, UiTheme.TEXT)

	_label(box, "Your Legacy", 20, UiTheme.TEXT)
	var legacy: = GameState.legacy
	var grid: = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	box.add_child(grid)
	for trait_id in Legacy.from_phase(legacy, phase_id):
		_label(grid, String(trait_id).capitalize(), 15, UiTheme.TEXT_DIM, false)
		_label(grid, Legacy.label(legacy, trait_id), 15, UiTheme.TEXT, false)

	var archive: Dictionary = GameState.phase_archive.get(String(phase_id), {})
	var summary: Dictionary = archive.get("summary", {})
	var rows: Array = summary.get("rows", [])
	if not rows.is_empty():
		_label(box, "This run", 20, UiTheme.TEXT)
		var stats: = GridContainer.new()
		stats.columns = 2
		stats.add_theme_constant_override("h_separation", 24)
		box.add_child(stats)
		for row in rows:
			if row is Array and (row as Array).size() == 2:
				_label(stats, str(row[0]), 14, UiTheme.TEXT_DIM, false)
				_label(stats, str(row[1]), 14, UiTheme.TEXT, false)

	var outro: = _label(box, "", 15, UiTheme.TEXT)
	outro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if next != null:
		outro.text = "Your Legacy carries into the %s." % next.get_title()
	else:
		outro.text = "The next stage of your evolution is still evolving. Your Legacy is saved and will carry into it.\nThank you for playing!"

	var buttons: = HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	box.add_child(buttons)
	if next != null:
		_button(buttons, "Begin the %s" % next.get_title(), func() -> void :
			queue_free()
			EventBus.phase_advance_requested.emit(next.id))
	_button(buttons, "Keep exploring" if next == null else "Stay a while", func() -> void :
		queue_free()
		EventBus.phase_sandbox_requested.emit())
	_button(buttons, "Export save", _export)
	_export_box = TextEdit.new()
	_export_box.custom_minimum_size = Vector2(0, 70)
	_export_box.editable = false
	_export_box.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_export_box.visible = false
	box.add_child(_export_box)


	_flash = ColorRect.new()
	_flash.color = Color(0.92, 0.97, 1.0, 1.0)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	var tween: = create_tween()
	tween.tween_property(_flash, "modulate:a", 0.0, FADE_IN).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(_flash.queue_free)


func _export() -> void :
	var text: = SaveManager.export_string()
	DisplayServer.clipboard_set(text)
	_export_box.text = text
	_export_box.visible = true
	EventBus.toast_requested.emit("Save copied to the clipboard. Keep it somewhere safe.")


func _label(parent: Control, text: String, font_size: int, color: Color, centered: bool = true) -> Label:
	var label: = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if centered:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label


func _button(parent: Control, text: String, action: Callable) -> Button:
	var b: = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 46)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(action)
	parent.add_child(b)
	return b
