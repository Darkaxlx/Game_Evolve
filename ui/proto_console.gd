class_name ProtoConsole
extends Control













signal intro_finished

const REFRESH_INTERVAL: = 0.1
const LOG_LINES: = 7
const TEXT: = Color(0.84, 0.84, 0.8)
const DIM: = Color(0.5, 0.5, 0.48)
const FAINT: = Color(0.3, 0.3, 0.29)
const FONT_SIZE: = 16

const SECTIONS: = [[&"process", "Processes"], [&"cell", "Upgrades"], [&"sense", "Senses"]]

const INTRO: = [
	["...", 1.0], 
	["You are.", 1.6], 
	["A moment ago, you weren't. Now there is an inside, an outside, and a thin skin between them.", 1.6], 
	["It is dark. Not the dark of closed eyes. You have nothing to close.", 1.6], 
	["It is warm. The water around you moves in slow currents.", 1.4], 
	["Something drifts against your membrane. Small. Soft. It doesn't drift away.", 1.6], 
	["You could take it in.", 1.2], 
]

const RETURN_LINES: = ["It is still dark.", "You are still here."]


const TYPE_RATE: = 30.0
const SENTENCE_PAUSE: = 0.35
const COMMA_PAUSE: = 0.12
const DOT_PAUSE: = 0.3
const LINE_PAUSE: = 0.6
const READ_PER_CHAR: = 0.015

const BACKLOG: = 2
const BACKLOG_SPEED: = 3.0

const START_DELAY: = 1.0

const HURRY_PAUSE: = 0.4
const FADE_IN: = 1.5

var _log: VBoxContainer
var _top_rule: Control
var _stats: Control
var _biomass: Label
var _rate: Label
var _absorb_row: Control
var _absorb: Button
var _absorb_note: Label
var _goal_rule: Control
var _sections: Dictionary = {}
var _rows: Dictionary = {}
var _goal: Label
var _timer: = 0.0
var _leaving: = false
var _started: = false
var _intro: = false
var _until_absorb: Array[CanvasItem] = []
var _queue: Array[Dictionary] = []
var _typing: Label
var _after: = 0.0
var _wait: = 0.0


func _ready() -> void :
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = _build_theme()
	setup(GameState.get_lifetime(&"absorbs") <= 0.0)
	EventBus.toast_requested.connect(_on_toast)
	EventBus.absorbed.connect(_on_absorbed)
	EventBus.game_started.connect(begin, CONNECT_ONE_SHOT)
	_begin_if_no_title.call_deferred()
	_refresh()




func setup(opening: bool) -> void :
	_build()
	_intro = opening
	if opening:
		for c: CanvasItem in [_top_rule, _absorb_row, _stats, _goal_rule, _goal]:
			c.modulate.a = 0.0
		_absorb_row.visible = false
		_until_absorb = [_stats, _goal_rule, _goal]
		for line: Array in INTRO:
			add_line(line[0], line[1])
		_queue.append({"call": _end_intro})
	else:
		for line in RETURN_LINES:
			add_line(line)



func begin() -> void :
	if _started:
		return
	_started = true
	_wait = START_DELAY



func _begin_if_no_title() -> void :
	if get_tree().get_first_node_in_group(BeginOverlay.GROUP) == null:
		begin()


func is_playing_intro() -> bool:
	return _intro


func is_absorb_shown() -> bool:
	return _absorb_row.visible



func shown_lines() -> PackedStringArray:
	var out: = PackedStringArray()
	for line: Label in _log.get_children():
		out.append(line.text if line.visible_characters < 0 else line.text.left(line.visible_characters))
	return out



func is_typing() -> bool:
	return _typing != null or not _queue.is_empty() or _wait > 0.0


func _process(delta: float) -> void :
	advance(delta)
	_timer += delta
	if _timer >= REFRESH_INTERVAL:
		_timer = 0.0
		_refresh()


func _gui_input(event: InputEvent) -> void :
	var click: = event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		hurry()
		accept_event()


func _unhandled_key_input(event: InputEvent) -> void :
	var key: = event as InputEventKey
	if key == null or not key.pressed or key.echo or _leaving or not _started:
		return
	if _intro:
		hurry()
		get_viewport().set_input_as_handled()
	elif key.keycode == KEY_SPACE:
		EventBus.absorb_requested.emit()
		get_viewport().set_input_as_handled()



func leave(seconds: float = 2.5) -> void :
	if _leaving:
		return
	_leaving = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t: = create_tween()
	t.tween_property(self, "modulate:a", 0.0, seconds).set_trans(Tween.TRANS_SINE)
	t.tween_callback(queue_free)




func add_line(text: String, after: float = -1.0) -> void :
	for part in text.split("\n", false):
		_queue.append({"text": part, "after": after})




func advance(delta: float) -> void :
	if not _started:
		return

	_wait -= delta * (BACKLOG_SPEED if not _intro and _queue.size() > BACKLOG else 1.0)
	while _wait <= 0.0:
		if _typing == null:
			if _queue.is_empty():
				_wait = 0.0
				return
			_next(_queue.pop_front())
			continue
		var shown: = _typing.visible_characters
		if shown < 0 or shown >= _typing.text.length():
			_finish_line()
			continue
		_typing.visible_characters = shown + 1
		_wait += 1.0 / TYPE_RATE + _pause_at(_typing.text, shown)



func hurry() -> void :
	if not _started or _leaving:
		return
	if _typing != null:
		_finish_line()
	_wait = minf(_wait, HURRY_PAUSE)


func _finish_line() -> void :
	_typing.visible_characters = -1
	_typing = null
	_wait += _after


func _next(entry: Dictionary) -> void :
	if entry.has("call"):
		(entry["call"] as Callable).call()
		return
	var text: String = entry["text"]
	var after: float = entry["after"]
	_after = after if after >= 0.0 else LINE_PAUSE + READ_PER_CHAR * text.length()
	var line: = Label.new()
	line.text = "> " + text
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	line.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	line.visible_characters = 2
	_log.add_child(line)
	_typing = line
	while _log.get_child_count() > LOG_LINES:
		var old: = _log.get_child(0)
		_log.remove_child(old)
		old.queue_free()
	var n: = _log.get_child_count()
	for i in n:

		(_log.get_child(i) as Label).add_theme_color_override("font_color", TEXT.lerp(FAINT, float(n - 1 - i) / LOG_LINES))




static func _pause_at(text: String, i: int) -> float:
	if i + 1 >= text.length():
		return 0.0
	var c: = text[i]
	var next: = text[i + 1]
	if c == "." and next == ".":
		return DOT_PAUSE
	if next != " ":
		return 0.0
	if c in ".!?…":
		return SENTENCE_PAUSE
	if c in ",;:":
		return COMMA_PAUSE
	return 0.0



func _end_intro() -> void :
	_intro = false
	_absorb_row.visible = true
	_fade_in([_top_rule, _absorb_row])
	intro_finished.emit()


func _fade_in(items: Array) -> void :
	if not is_inside_tree():
		for c: CanvasItem in items:
			c.modulate.a = 1.0
		return
	var t: = create_tween().set_parallel()
	for c: CanvasItem in items:
		t.tween_property(c, "modulate:a", 1.0, FADE_IN).set_trans(Tween.TRANS_SINE)


func _on_toast(text: String) -> void :
	if not _leaving:
		add_line(text)


func _on_absorbed(amount: float) -> void :
	if _leaving:
		return
	if not _until_absorb.is_empty():
		_fade_in(_until_absorb)
		_until_absorb = []
	var at: = _absorb.get_global_rect()
	UiTheme.float_text(self, Vector2(at.position.x + at.size.x * 0.5 - 16.0, at.position.y - 6.0), 
		"+" + NumberFormatter.format(amount), TEXT)


func _refresh() -> void :
	_biomass.text = "Biomass: %s" % NumberFormatter.format(floorf(Economy.get_amount(&"biomass")))
	var passive: = Upgrades.process_income(&"biomass")
	_rate.text = "+%s per second" % NumberFormatter.format(passive) if passive > 0.0 else ""
	_absorb_note.text = "+%s Biomass" % NumberFormatter.format(_absorb_value())
	for spec: Array in SECTIONS:
		_refresh_section(spec[0])
	var next: = Unlocks.milestones.upcoming(1)
	if next.is_empty():
		_goal.text = ""
	else:
		var m: MilestoneDef = next[0]
		var progress: = m.condition.progress(Unlocks.ctx) if m.condition != null else 0.0
		_goal.text = "Goal: %s  (%d%%)" % [m.get_description(), roundi(progress * 100.0)]


func _refresh_section(category: StringName) -> void :
	var any: = false
	for def: UpgradeDef in ContentDB.for_phase(&"UpgradeDef", GameState.current_phase):
		if def.category != category or not Upgrades.is_revealed(def.id):
			continue
		var level: = Upgrades.get_level(def.id)
		var done: = def.is_maxed(level)
		if not _rows.has(def.id):
			if done:
				continue
			if _started and is_typing():
				continue
			_rows[def.id] = _row(def, (_sections[category] as Dictionary).list)
			Unlocks.mark_seen(Unlocks.upgrade_key(def.id))
		var entry: Dictionary = _rows[def.id]
		if done:

			(entry.row as Control).queue_free()
			_rows.erase(def.id)
			continue
		any = true
		var cost: = Upgrades.cost_of(def.id, 1)
		var button: Button = entry.button
		button.disabled = not Upgrades.can_buy(def.id, 1)
		var note: Label = entry.note
		if category == &"process":
			var each: = _process_rate(def)
			note.text = "×%d   %s Biomass   +%s/s each" % [level, NumberFormatter.format(cost), NumberFormatter.format(each)]
		else:
			note.text = "%s Biomass   %s" % [NumberFormatter.format(cost), def.get_description()]
	(_sections[category] as Dictionary).header.visible = any



func _absorb_value() -> float:
	var phase: = get_tree().get_first_node_in_group(&"phase")
	return float(phase.call(&"absorb_value")) if phase != null and phase.has_method(&"absorb_value")\
	else Stats.get_value(&"click_power")



static func _process_rate(def: UpgradeDef) -> float:
	for e in def.effects:
		if e is GeneratorEffect:
			var g: = e as GeneratorEffect
			var stat_value: = Stats.get_value(g.mult_stat) if g.mult_stat != &"" else 1.0
			return g.rate(GameState.get_phase_value(&"size"), 1, 1.0, stat_value)
	return 0.0


func _row(def: UpgradeDef, parent: Control) -> Dictionary:
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	parent.add_child(row)
	var button: = Button.new()
	button.text = def.get_title()
	button.custom_minimum_size = Vector2(180, 0)
	button.focus_mode = Control.FOCUS_NONE
	button.tooltip_text = def.get_description()
	button.pressed.connect( func() -> void :
		Unlocks.mark_seen(Unlocks.upgrade_key(def.id))
		if Upgrades.buy(def.id, 1):
			_refresh())
	row.add_child(button)
	var note: = Label.new()
	note.add_theme_color_override("font_color", DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(note)

	row.modulate = Color(1.6, 1.6, 1.6, 0.0)
	row.create_tween().tween_property(row, "modulate", Color.WHITE, 0.8)
	return {"row": row, "button": button, "note": note}


func _build() -> void :
	var black: = ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(black)


	var page: = VBoxContainer.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	page.offset_left = -490.0
	page.offset_right = 490.0
	page.offset_top = 36.0
	page.grow_horizontal = Control.GROW_DIRECTION_BOTH
	page.add_theme_constant_override("separation", 12)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(page)

	var log_box: = Control.new()
	log_box.custom_minimum_size = Vector2(980, 190)
	log_box.clip_contents = true
	log_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(log_box)
	_log = VBoxContainer.new()
	_log.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_log.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_log.add_theme_constant_override("separation", 2)
	_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_box.add_child(_log)
	_top_rule = _rule()
	page.add_child(_top_rule)


	var columns: = HBoxContainer.new()
	columns.add_theme_constant_override("separation", 40)
	columns.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(columns)
	var column: = VBoxContainer.new()
	column.custom_minimum_size = Vector2(330, 0)
	column.add_theme_constant_override("separation", 10)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	columns.add_child(column)
	var shop: = VBoxContainer.new()
	shop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop.add_theme_constant_override("separation", 10)
	shop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	columns.add_child(shop)

	var stats: = VBoxContainer.new()
	stats.add_theme_constant_override("separation", 2)
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(stats)
	_stats = stats
	_biomass = Label.new()
	_biomass.add_theme_font_size_override("font_size", 22)
	stats.add_child(_biomass)
	_rate = Label.new()
	_rate.add_theme_color_override("font_color", DIM)
	_rate.custom_minimum_size = Vector2(0, 24)
	stats.add_child(_rate)

	var absorb_row: = HBoxContainer.new()
	absorb_row.custom_minimum_size = Vector2(0, 50)
	absorb_row.add_theme_constant_override("separation", 14)
	absorb_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(absorb_row)
	_absorb_row = absorb_row
	_absorb = Button.new()
	_absorb.set_meta(&"silent", true)
	_absorb.text = "Absorb"
	_absorb.custom_minimum_size = Vector2(170, 44)
	_absorb.focus_mode = Control.FOCUS_NONE
	_absorb.tooltip_text = "Draw in what's drifting against you (or press Space)."
	_absorb.pressed.connect( func() -> void : EventBus.absorb_requested.emit())
	absorb_row.add_child(_absorb)
	_absorb_note = Label.new()
	_absorb_note.add_theme_color_override("font_color", DIM)
	_absorb_note.custom_minimum_size = Vector2(130, 0)
	_absorb_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	absorb_row.add_child(_absorb_note)

	for spec: Array in SECTIONS:
		var header: = Label.new()
		header.text = spec[1]
		header.add_theme_color_override("font_color", DIM)
		header.visible = false
		shop.add_child(header)
		var list: = VBoxContainer.new()
		list.add_theme_constant_override("separation", 6)
		list.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shop.add_child(list)
		_sections[spec[0]] = {"header": header, "list": list}

	_goal_rule = _rule()
	column.add_child(_goal_rule)
	_goal = Label.new()
	_goal.add_theme_color_override("font_color", DIM)
	_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_goal)


func _rule() -> Control:
	var rule: = ColorRect.new()
	rule.color = Color(0.22, 0.22, 0.21)
	rule.custom_minimum_size = Vector2(0, 1)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rule



static func _build_theme() -> Theme:
	var t: = Theme.new()
	t.default_font_size = FONT_SIZE
	t.set_color("font_color", "Label", TEXT)
	t.set_stylebox("normal", "Button", _flat(Color(0.06, 0.06, 0.06), Color(0.45, 0.45, 0.43)))
	t.set_stylebox("hover", "Button", _flat(Color(0.12, 0.12, 0.11), Color(0.75, 0.75, 0.72)))
	t.set_stylebox("pressed", "Button", _flat(Color(0.2, 0.2, 0.19), Color(0.9, 0.9, 0.86)))
	t.set_stylebox("disabled", "Button", _flat(Color(0.03, 0.03, 0.03), Color(0.2, 0.2, 0.19)))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(0.35, 0.35, 0.33))
	t.set_stylebox("panel", "TooltipPanel", _flat(Color(0.05, 0.05, 0.05), Color(0.4, 0.4, 0.38)))
	t.set_color("font_color", "TooltipLabel", TEXT)
	return t


static func _flat(bg: Color, border: Color) -> StyleBoxFlat:
	var s: = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_content_margin_all(6)
	s.content_margin_left = 12
	s.content_margin_right = 12
	return s
