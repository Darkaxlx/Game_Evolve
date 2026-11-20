class_name MutationPicker
extends Control




var _cards: HBoxContainer
var _waiting: Label
var _reroll: Button
var _paused_world: = false


func _ready() -> void :
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiTheme.build()
	_build()
	_paused_world = Upgrades.get_level(&"instinct_core") <= 0
	if _paused_world:
		get_tree().paused = true
	EventBus.mutation_offered.connect(_refresh)
	EventBus.mutation_chosen.connect( func(_id: StringName) -> void : _refresh())
	_refresh()


func _exit_tree() -> void :
	if _paused_world:
		get_tree().paused = false


func _input(event: InputEvent) -> void :
	if event.is_action_pressed("menu") or event.is_action_pressed("open_mutations"):
		close()
		get_viewport().set_input_as_handled()


func close() -> void :
	queue_free()


static func effect_lines(def: MutationDef) -> PackedStringArray:
	var lines: PackedStringArray = []
	for e in def.effects:
		if e is StatModifierEffect:
			var m: = e as StatModifierEffect
			var stat: = ContentDB.get_def(&"StatDef", m.stat) as StatDef
			var stat_name: = stat.get_title() if stat != null else String(m.stat)
			match m.op:
				StatModifierEffect.Op.ADD_PCT:
					lines.append("%+d%% %s" % [roundi(m.value * 100.0), stat_name])
				StatModifierEffect.Op.MULT:
					lines.append("×%s %s" % [str(snappedf(m.value, 0.01)), stat_name])
				_:
					if stat != null and stat.display == StatDef.Display.PERCENT:
						lines.append("%+d%% %s" % [roundi(m.value * 100.0), stat_name])
					else:
						lines.append("%s%s %s" % ["+" if m.value >= 0.0 else "", str(snappedf(m.value, 0.01)), 
							stat_name + (stat.unit if stat != null else "")])
		elif e != null:
			var text: = e.format_total(1)
			if not text.is_empty():
				lines.append(text)
	return lines


func _refresh() -> void :
	if not is_node_ready():
		return
	for child in _cards.get_children():
		child.queue_free()
	var offer: = Mutations.current_offer()
	if offer.is_empty():
		close()
		return
	for def in offer:
		_cards.add_child(_card(def))
	var more: = Mutations.pending_count() - 1
	_waiting.text = "%d more waiting after this one." % more if more > 0 else ""
	_waiting.visible = more > 0
	_reroll.text = "Reroll  (%s DNA)" % NumberFormatter.format(Mutations.reroll_cost())
	_reroll.disabled = not Mutations.can_reroll()


func _choose(id: StringName) -> void :
	var def: = Mutations.get_def(id)
	if not Mutations.choose(id):
		return
	EventBus.toast_requested.emit("Mutation: %s" % def.get_title())
	if Mutations.pending_count() <= 0:
		close()
	else:
		_refresh()


func _card(def: MutationDef) -> Control:
	var panel: = PanelContainer.new()
	panel.custom_minimum_size = Vector2(240, 290)
	var style: = UiTheme._box(UiTheme.BG_SOLID, Color(def.color, 0.75), 10, 14)
	style.set_border_width_all(2)
	panel.add_theme_stylebox_override("panel", style)
	var box: = VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var kind: = Label.new()
	kind.text = MutationDef.kind_label(def.kind).to_upper()
	kind.add_theme_color_override("font_color", def.color)
	kind.add_theme_font_size_override("font_size", 12)
	box.add_child(kind)
	var title: = Label.new()
	title.text = def.get_title()
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", 22)
	box.add_child(title)
	var desc: = Label.new()
	desc.text = def.get_description()
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	desc.add_theme_font_size_override("font_size", 14)
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(desc)
	var effects: = Label.new()
	effects.text = "\n".join(effect_lines(def))
	effects.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	effects.add_theme_color_override("font_color", def.color.lerp(UiTheme.TEXT, 0.4))
	effects.add_theme_font_size_override("font_size", 13)
	box.add_child(effects)
	var pick: = Button.new()
	pick.text = "Choose"
	pick.focus_mode = Control.FOCUS_NONE
	pick.custom_minimum_size = Vector2(0, 40)
	pick.pressed.connect(_choose.bind(def.id))
	box.add_child(pick)
	return panel


func _build() -> void :
	var dim: = ColorRect.new()
	dim.color = Color(0.0, 0.02, 0.03, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center: = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box: = VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)
	var title: = Label.new()
	title.text = "MUTATION"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 38)
	title.add_theme_color_override("font_color", UiTheme.DNA)
	box.add_child(title)
	var sub: = Label.new()
	sub.text = "Choose one trait. It stays with you for the rest of this stage."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	box.add_child(sub)
	_cards = HBoxContainer.new()
	_cards.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards.add_theme_constant_override("separation", 16)
	box.add_child(_cards)
	_waiting = Label.new()
	_waiting.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_waiting.add_theme_color_override("font_color", UiTheme.ACCENT)
	box.add_child(_waiting)
	var row: = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	_reroll = Button.new()
	_reroll.focus_mode = Control.FOCUS_NONE
	_reroll.custom_minimum_size = Vector2(200, 40)
	_reroll.tooltip_text = "Three new offers for this pick. Each reroll costs more."
	_reroll.pressed.connect( func() -> void : Mutations.reroll())
	row.add_child(_reroll)
	var later: = Button.new()
	later.text = "Decide later  (M)"
	later.focus_mode = Control.FOCUS_NONE
	later.custom_minimum_size = Vector2(200, 40)
	later.pressed.connect(close)
	row.add_child(later)
