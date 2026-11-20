class_name InheritanceCard
extends Control




signal closed

var stage_id: StringName

var cell_rate: = 0.0
var _rows: VBoxContainer


func setup(stage: StringName, cells_per_second: float) -> void :
	stage_id = stage
	cell_rate = cells_per_second


func _ready() -> void :
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiTheme.build()
	var backdrop: = ColorRect.new()
	backdrop.color = Color(0.02, 0.04, 0.06, 0.72)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var panel: = PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(620, 0)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(panel)
	var box: = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var title: = Label.new()
	title.text = "What came with you"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", UiTheme.ACCENT)
	box.add_child(title)
	var from: = str(GameState.heritage_of(stage_id).get("from", ""))
	var from_def: = ContentDB.get_def(&"PhaseDef", StringName(from)) as PhaseDef
	_note(box, "Everything you built in the %s carries on in this body." % (from_def.get_title() if from_def != null else "stage before"))
	var scroll: = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 380)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 4)
	scroll.add_child(_rows)
	_fill()
	var go: = Button.new()
	go.text = "Continue"
	go.custom_minimum_size = Vector2(0, 44)
	go.focus_mode = Control.FOCUS_NONE
	go.pressed.connect(close)
	box.add_child(go)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.6)


func close() -> void :
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void :
	if event.is_action_pressed("menu") or event.is_action_pressed("ui_accept"):
		close()
		get_viewport().set_input_as_handled()


func _fill() -> void :
	var entry: = GameState.heritage_of(stage_id)
	var figures: Dictionary = entry.get("stage", {})

	_section("Cells, still running")
	_line("Cellular Metabolism", "+%s Biomass/s" % NumberFormatter.format(cell_rate), 
		"Every cell still runs the processes you evolved, and the daughter cells merged into you at Emergence. It grows with your Mass (Kleiber's law).")
	if float(figures.get("colony", 0.0)) > 0.0:
		_line("  of it, your colony", "+%s/s" % NumberFormatter.format(float(figures.colony)), "")
	var share: = Stats.get_value(&"click_share")
	_line("Heartbeat", "+%s per beat, +%d%% of income" % [NumberFormatter.format(Stats.get_value(&"click_power")), roundi(share * 100.0)], 
		"Absorb, on land: each beat pushes food through the body.")
	_line("Sight", "Senses %d of 5" % roundi(Stats.get_value(&"vision")), "The eyes you grew in the dark.")

	_section("Adaptations, half remembered")
	var rows: Array = entry.get("rows", [])
	if rows.is_empty():
		_note(_rows, "None.")
	for row: Dictionary in rows:
		var effects: = PackedStringArray()
		var stats: Dictionary = row.get("stats", {})
		for stat in stats:
			effects.append("%s ×%s" % [_stat_title(stat), _mult(float(stats[stat]))])
		_line("%s L%d" % [row.get("title", ""), int(row.get("level", 0))], ", ".join(effects), "")

	_section("Genes, kept exactly")
	_line("Instinct", "%d upgrades" % _owned_in(&"instinct"), "The autopilot comes with you.")
	_line("Genome", "%d genes" % (_owned_in(&"gene") + _owned_in(&"gene_herbivore") + _owned_in(&"gene_carnivore")), "")
	var mutations: = PackedStringArray()
	for id in Mutations.owned():
		var m: = Mutations.get_def(id)
		if m != null:
			mutations.append(m.get_title())
	_line("Mutations", ", ".join(mutations) if not mutations.is_empty() else "none", "")
	_line("DNA", NumberFormatter.format(Economy.get_amount(&"dna")), "")
	_line("Biomass", NumberFormatter.format(Economy.get_amount(&"biomass")), "")

	_section("Parts, grown up")
	var grown: = 0
	for def: PartDef in ContentDB.for_phase(&"PartDef", stage_id):
		if def.ancestor == &"" or CreaturePhase.lineage_level(def.ancestor) <= 0:
			continue
		grown += 1

		var ancestor: = ContentDB.get_def(&"PartDef", def.ancestor) as PartDef
		for later: PartDef in ContentDB.for_phase(&"PartDef", &"micro"):
			if later.ancestor == def.ancestor and Evolution.loadout.level_of(later.id) >= Evolution.loadout.level_of(def.ancestor):
				ancestor = later
		_line(def.get_title(), "from your %s, L%d" % [ancestor.get_title() if ancestor != null else String(def.ancestor), 
			Evolution.loadout.level_of(def.id)], def.get_description())
	if grown == 0:
		_note(_rows, "None: you came ashore with no parts. New ones are found on land.")

	var traits: = Legacy.from_phase(GameState.legacy, StringName(str(entry.get("from", ""))))
	if not traits.is_empty():
		_section("Who you are")
		for t in traits:
			_line(String(t).capitalize(), Legacy.label(GameState.legacy, StringName(t)), "")


func _owned_in(category: StringName) -> int:
	var n: = 0
	for def: UpgradeDef in ContentDB.get_all(&"UpgradeDef"):
		if def.category == category and Upgrades.get_level(def.id) > 0:
			n += 1
	return n



func _stat_title(stat: Variant) -> String:
	var def: = ContentDB.get_def(&"StatDef", StringName(str(stat)))
	if def == null:
		return str(stat)
	var text: String = def.stage_titles.get(stage_id, def.title)
	return tr(text) if not text.is_empty() else str(stat)


static func _mult(m: float) -> String:
	return "%.2f" % m if m < 10.0 else "%.1f" % m


func _section(text: String) -> void :
	var label: = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", UiTheme.ACCENT)
	if _rows.get_child_count() > 0:
		var gap: = Control.new()
		gap.custom_minimum_size = Vector2(0, 6)
		_rows.add_child(gap)
	_rows.add_child(label)


func _line(what: String, value: String, tip: String) -> void :
	var row: = HBoxContainer.new()
	row.tooltip_text = tip
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	var left: = Label.new()
	left.text = what
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(left)
	var right: = Label.new()
	right.text = value
	right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.custom_minimum_size = Vector2(300, 0)
	right.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	right.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(right)
	_rows.add_child(row)


func _note(parent: Control, text: String) -> void :
	var label: = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	parent.add_child(label)
