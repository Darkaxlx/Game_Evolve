class_name SocialBar
extends PanelContainer





const DISPLAYS: Array[StringName] = [&"sing", &"dance", &"charm", &"pose"]
const TITLES: = {&"sing": "Sing", &"dance": "Dance", &"charm": "Charm", &"pose": "Pose"}
const COLORS: = {&"sing": Color(0.6, 0.85, 1.0), &"dance": Color(1.0, 0.8, 0.45), &"charm": Color(1.0, 0.55, 0.75), 
	&"pose": Color(0.75, 1.0, 0.6)}

const FAVORITE: = 1.5

var _title: Label
var _trust: ProgressBar
var _ask: Label
var _timer: ProgressBar
var _feedback: Label
var _buttons: = {}
var _feedback_left: = 0.0


func _ready() -> void :
	mouse_filter = Control.MOUSE_FILTER_STOP
	var box: = VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	var head: = HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	box.add_child(head)
	_title = Label.new()
	_title.add_theme_color_override("font_color", UiTheme.ACCENT)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	var trust_name: = Label.new()
	trust_name.text = "Trust"
	trust_name.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	trust_name.add_theme_font_size_override("font_size", 13)
	head.add_child(trust_name)
	_trust = _bar(Color(1.0, 0.55, 0.7), Vector2(120, 10))
	head.add_child(_trust)
	_ask = Label.new()
	_ask.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ask.add_theme_font_size_override("font_size", 22)
	box.add_child(_ask)
	_timer = _bar(Color(0.95, 0.95, 0.85), Vector2(0, 6))
	box.add_child(_timer)
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	for i in DISPLAYS.size():
		var d: = DISPLAYS[i]
		var b: = Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 14)
		b.pressed.connect( func() -> void : _answer(d))
		row.add_child(b)
		_buttons[d] = b
	_feedback = Label.new()
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback.add_theme_font_size_override("font_size", 14)
	box.add_child(_feedback)


func _process(delta: float) -> void :
	_feedback_left = maxf(_feedback_left - delta, 0.0)
	_feedback.modulate.a = clampf(_feedback_left, 0.0, 1.0)



func refresh(phase: Node) -> void :
	var nests: NestSites = phase.get(&"nests") if phase != null else null
	var ex: = nests.exchange() if nests != null else {}
	visible = not ex.is_empty()
	if not visible:
		return
	var species: CreatureDef = ex.species
	_title.text = "%s nest" % species.get_title()
	_trust.value = float(ex.trust)
	var levels: Dictionary = phase.call(&"skill_totals")
	var asked: StringName = ex.display
	match ex.phase:
		&"approach":
			_ask.text = "A %s comes to meet you…" % species.get_title()
			_ask.add_theme_color_override("font_color", UiTheme.TEXT)
			_timer.value = 0.0
		&"perform":
			_ask.text = "It wants you to %s!" % String(TITLES[asked]).to_lower()
			_ask.add_theme_color_override("font_color", COLORS[asked])
			_timer.value = clampf(float(ex.left) / float(ex.window), 0.0, 1.0)
		_:
			_ask.text = "…"
			_timer.value = 0.0
	for i in DISPLAYS.size():
		var d: = DISPLAYS[i]
		var b: Button = _buttons[d]
		var level: = int(levels.get(d, 0))
		var heart: = " ♥" if species.liking(d) >= FAVORITE else ""
		b.text = "%s %d%s  [%d]" % [TITLES[d], level, heart, i + 1]
		b.tooltip_text = "%s (level %d): %s.%s" % [TITLES[d], level, CreaturePhase.social_hint(d), 
			"\nThe %s love it." % species.get_title() if heart != "" else ""]
		b.modulate = Color(1, 1, 1, 1.0 if level > 0 else 0.55)
		var lit: bool = ex.phase == &"perform" and d == asked
		b.add_theme_color_override("font_color", COLORS[d] if lit else UiTheme.TEXT)



func show_result(result: StringName, gain: float) -> void :
	match result:
		&"liked":
			_feedback.text = "They liked that! Trust +%d" % roundi(gain)
			_feedback.add_theme_color_override("font_color", Color(0.6, 1.0, 0.65))
		&"no_level":
			_feedback.text = "Right display, but you have no level in it."
			_feedback.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
		&"wrong":
			_feedback.text = "Not that one. Trust %d" % roundi(gain)
			_feedback.add_theme_color_override("font_color", Color(1.0, 0.55, 0.5))
		&"late":
			_feedback.text = "Too slow. Trust %d" % roundi(gain)
			_feedback.add_theme_color_override("font_color", Color(1.0, 0.7, 0.5))
	_feedback_left = 2.5


func _answer(display: StringName) -> void :
	var phase: = get_tree().get_first_node_in_group(&"phase")
	if phase != null and phase.has_method(&"answer_display"):
		phase.call(&"answer_display", display)


static func _bar(color: Color, min_size: Vector2) -> ProgressBar:
	var bar: = ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.show_percentage = false
	bar.custom_minimum_size = min_size
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill: = StyleBoxFlat.new()
	fill.bg_color = color
	bar.add_theme_stylebox_override("fill", fill)
	return bar
