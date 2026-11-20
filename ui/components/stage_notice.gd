class_name StageNotice
extends CanvasLayer



signal accepted

var _title: = ""
var _text: = ""
var _go: = "Begin"


func setup(title: String, text: String, go: String) -> void :
	_title = title
	_text = text
	_go = go


func _ready() -> void :
	layer = 90

	var root: = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = UiTheme.build()
	add_child(root)
	var dim: = ColorRect.new()
	dim.color = Color(0.0, 0.02, 0.03, 0.8)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center: = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel: = PanelContainer.new()
	panel.custom_minimum_size = Vector2(460, 0)
	center.add_child(panel)
	var box: = VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	var title: = Label.new()
	title.text = tr(_title)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", UiTheme.ACCENT)
	box.add_child(title)
	var text: = Label.new()
	text.text = tr(_text)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(420, 0)
	text.add_theme_font_size_override("font_size", 15)
	box.add_child(text)
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var go: = Button.new()
	go.text = _go
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go.pressed.connect( func() -> void :
		accepted.emit()
		queue_free())
	row.add_child(go)
	var back: = Button.new()
	back.text = "Not yet"
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.pressed.connect(queue_free)
	row.add_child(back)
	go.grab_focus.call_deferred()
