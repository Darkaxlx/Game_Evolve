class_name Hud
extends Control





const REFRESH_INTERVAL: = 0.2
const PANEL_WIDTH: = 340.0
const HINT_FOOD_TO_HIDE: = 8

var _refresh_timer: = 0.0
var _food_since_start: = 0

var _top_bar: PanelContainer
var _biomass_box: HBoxContainer
var _biomass_amount: Label
var _biomass_rate: Label
var _dna_box: HBoxContainer
var _dna_amount: Label
var _size_box: HBoxContainer
var _size_label: Label
var _zone_label: Label
var _health_box: PanelContainer
var _breath_row: HBoxContainer
var _breath_bar: ProgressBar
var _breath_label: Label
const BREATH_COLOR: = Color(0.55, 0.85, 1.0)
var _health_bar: ProgressBar
var _health_label: Label
var _grow_box: VBoxContainer
var _grow_row: HBoxContainer
var _grow_button: Button
var _grow_info: Label
var _last_unplaced: = 0.0
var _side_panel: PanelContainer
var _tab_bar: HFlowContainer
var _tab_title: Label
var _tabs: Array[Dictionary] = []
var _current_tab: StringName = &""
var _adaptations: UpgradeListTab
var _instinct_tab: UpgradeListTab

var _genome_tab: UpgradeListTab
var _milestones: MilestonesTab
var _hint: Label
var _banner: VBoxContainer
var _vignette: TextureRect
var _toasts: ToastStack
var _evolve_button: Button
var _bottom_left: VBoxContainer
var _abilities_row: HBoxContainer
var _controls_row: HBoxContainer
var _menu_button: Button
var _menu: GameMenu

var _pulses: Dictionary = {}

var _ability_chips: Dictionary = {}
var _layout_button: Button
var _colony_tab: ColonyTab
var _checklist: ExitChecklist
var _caption: Label
var _caption_tween: Tween
var _cinematic: = false
var _frenzy_box: VBoxContainer
var _frenzy_label: Label
var _frenzy_bar: ProgressBar

var _graze_box: VBoxContainer
var _graze_label: Label
var _graze_bar: ProgressBar
var _editor: EvolutionEditor
var _auto_button: Button
var _driver_label: Label
var _indicators: OffscreenIndicators
var _mutate_button: Button
var _mutations_tab: MutationsTab
var _picker: MutationPicker
var _metabolism_tab: UpgradeListTab
var _senses_tab: UpgradeListTab
var _absorb_button: Button

var _console: ProtoConsole
var _text_mode: = false
var _chrome_tween: Tween


func _ready() -> void :

	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(&"hud")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiTheme.build()
	_build_vignette()
	add_child(WorldHealthBars.new())
	_indicators = OffscreenIndicators.new()
	add_child(_indicators)
	var lateral: = LateralLine.new()
	lateral.indicators = _indicators
	add_child(lateral)
	_build_top_bar()
	_build_health()
	_build_grow()
	_build_bottom_left()
	_build_actions()
	_build_frenzy()
	_build_graze()
	_build_side_panel()
	_build_menu_button()
	_build_hint()
	_build_banner()
	_build_caption()
	_toasts = ToastStack.new()
	_toasts.position = Vector2(16, 136)
	_toasts.size = Vector2(300, 0)
	add_child(_toasts)
	if not SaveManager.profile.is_empty():
		var banner: = Label.new()
		banner.text = "TEST PROFILE: %s  (not your real save)" % SaveManager.profile
		banner.add_theme_color_override("font_color", Color(1.0, 0.75, 0.3))
		banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		banner.offset_left = -220.0
		banner.offset_right = 220.0
		banner.offset_top = 4.0
		banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(banner)

	EventBus.feature_revealed.connect(_on_feature_revealed)
	EventBus.toast_requested.connect(_toasts.show_toast)
	EventBus.offline_progress_applied.connect(_on_offline_progress)
	EventBus.food_eaten.connect(_on_food_eaten)
	EventBus.size_changed.connect( func(_s: float, _g: int) -> void : _refresh_values())
	EventBus.upgrade_purchased.connect( func(_id: StringName, _level: int) -> void : _refresh_values())
	EventBus.tier_reached.connect(_on_tier_reached)
	EventBus.zone_changed.connect(_on_zone_changed)
	EventBus.player_hurt.connect(_on_player_hurt)
	EventBus.player_ruptured.connect(_on_player_ruptured)
	EventBus.parts_changed.connect(_refresh_values)
	EventBus.layout_swapped.connect( func(_id: StringName) -> void :
		Unlocks.mark_seen(&"layouts")
		_refresh_values())
	EventBus.cinematic_changed.connect(_on_cinematic_changed)
	EventBus.caption_requested.connect(_show_caption)
	EventBus.mutation_offered.connect(_refresh_values)
	EventBus.absorbed.connect(_on_absorbed)
	refresh_all()


func _process(delta: float) -> void :
	_refresh_text_mode()
	_refresh_timer += delta
	if _refresh_timer >= REFRESH_INTERVAL:
		_refresh_timer = 0.0
		_refresh_values()


func _input(event: InputEvent) -> void :
	if _cinematic or is_instance_valid(_menu) or is_instance_valid(_picker):
		return
	if is_instance_valid(_editor):
		if event.is_action_pressed("open_editor") or event.is_action_pressed("menu"):
			_editor.close()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("menu"):
		open_menu()
		get_viewport().set_input_as_handled()
	elif _text_mode:
		return
	elif event.is_action_pressed("open_editor") and Unlocks.is_revealed(&"evolution"):
		open_editor()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("open_mutations") and Mutations.pending_count() > 0:
		open_mutations()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("swap_layout") and Unlocks.is_revealed(&"layouts"):
		Evolution.swap_layout()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_auto") and Upgrades.get_level(&"instinct_core") > 0:
		EventBus.auto_toggle_requested.emit()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_panel") and _any_tab_revealed():
		_side_panel.visible = not _side_panel.visible
		get_viewport().set_input_as_handled()


func open_editor() -> void :
	if is_instance_valid(_editor):
		return
	Unlocks.mark_seen(&"evolution")
	_editor = EvolutionEditor.new()
	get_parent().add_child(_editor)



func open_mutations() -> void :
	if is_instance_valid(_picker) or is_instance_valid(_editor) or is_instance_valid(_menu) or _cinematic\
	or Mutations.pending_count() <= 0:
		return
	Unlocks.mark_seen(&"panel_mutations")
	_picker = MutationPicker.new()
	get_parent().add_child(_picker)


func open_menu() -> void :
	if is_instance_valid(_menu) or is_instance_valid(_editor) or is_instance_valid(_picker) or _cinematic:
		return
	_menu = GameMenu.new()
	get_parent().add_child(_menu)


func refresh_all() -> void :
	_refresh_text_mode()
	_refresh_visibility()
	_refresh_values()



func _chrome() -> Array:
	return [_top_bar, _health_box, _grow_box, _bottom_left, _side_panel, _frenzy_box, _graze_box, _indicators, _hint, 
		_toasts, _banner]




func _refresh_text_mode() -> void :
	var on: = GameState.get_phase_value(&"text_mode") > 0.0
	if on == _text_mode and ( not on or is_instance_valid(_console)):
		return
	_text_mode = on
	if _chrome_tween != null:
		_chrome_tween.kill()
	if on:
		for c: CanvasItem in _chrome():
			c.modulate.a = 0.0
		if not is_instance_valid(_console):
			_console = ProtoConsole.new()
			add_child(_console)
			move_child(_menu_button, -1)
			move_child(_caption, -1)
			if _console.is_playing_intro():

				_menu_button.visible = false
				_console.intro_finished.connect( func() -> void :
					_menu_button.visible = true
					_menu_button.modulate.a = 0.0
					_menu_button.create_tween().tween_property(_menu_button, "modulate:a", 1.0, ProtoConsole.FADE_IN))
		return
	if is_instance_valid(_console):
		_console.leave(2.5)
		_console = null
		_chrome_tween = create_tween().set_parallel()
		for c: CanvasItem in _chrome():
			_chrome_tween.tween_property(c, "modulate:a", 1.0, 2.0).set_delay(2.5)
	else:
		for c: CanvasItem in _chrome():
			c.modulate.a = 1.0



func _on_feature_revealed(key: StringName) -> void :
	refresh_all()
	for tab in _tabs:
		if tab.feature == key and Unlocks.is_new(key) and not _cinematic:
			_side_panel.visible = true




func _refresh_attention() -> void :
	for tab in _tabs:
		var button: Button = tab.button
		var showing: bool = _side_panel.visible and _current_tab == tab.id
		if showing:
			Unlocks.mark_seen(tab.feature)
		var on: bool = button.visible and not showing and (Unlocks.is_new(tab.feature)\
		or (tab.control is UpgradeListTab and (tab.control as UpgradeListTab).has_new())\
		or (tab.control is ColonyTab and (tab.control as ColonyTab).has_new()))
		if tab.id == &"instinct" and button.visible and not showing and Upgrades.get_level(&"instinct_core") <= 0\
		and Upgrades.can_buy(&"instinct_core", 1):
			on = true
		_pulse(button, on)
		if on:
			button.add_theme_color_override("font_color", UiTheme.ACCENT)
		else:
			button.remove_theme_color_override("font_color")
	_pulse(_evolve_button, _evolve_button.visible and (Unlocks.is_new(&"evolution") or _new_part()))
	_pulse(_layout_button, _layout_button.visible and Unlocks.is_new(&"layouts"))
	_pulse(_mutate_button, _mutate_button.visible)


func _pulse(c: Control, on: bool) -> void :
	var t: Tween = UiTheme.pulse(c, _pulses.get(c) as Tween, on)
	if t != null:
		_pulses[c] = t
	else:
		_pulses.erase(c)



func _new_part() -> bool:
	for part: PartDef in ContentDB.for_phase(&"PartDef", GameState.current_phase):
		if Unlocks.is_new(StringName("part:" + String(part.id))):
			return true
	return false


func _refresh_visibility() -> void :
	_biomass_box.visible = Unlocks.is_revealed(&"hud_biomass")
	_dna_box.visible = Unlocks.is_revealed(&"hud_dna")
	var can_grow: = Unlocks.is_revealed(&"grow")
	_size_box.visible = can_grow
	_grow_button.visible = can_grow
	_grow_info.visible = can_grow
	_top_bar.visible = _biomass_box.visible or _size_box.visible
	_health_box.visible = Unlocks.is_revealed(&"hud_health")
	_evolve_button.visible = Unlocks.is_revealed(&"evolution")
	_grow_box.visible = can_grow or _evolve_button.visible
	_layout_button.visible = Unlocks.is_revealed(&"layouts")
	_checklist.visible = _checklist.phase_def != null and Unlocks.is_revealed(_checklist.phase_def.exit_feature)
	var first_tab_reveal: = false
	for tab in _tabs:
		var revealed: = Unlocks.is_revealed(tab.feature)
		(tab.button as Button).visible = revealed
		if revealed and _current_tab == &"":
			_select_tab(tab.id)
			first_tab_reveal = true
	if first_tab_reveal:
		_side_panel.visible = true
	elif not _any_tab_revealed():
		_side_panel.visible = false
	_adaptations.refresh()
	_instinct_tab.refresh()
	_genome_tab.refresh()


func _refresh_values() -> void :
	_biomass_amount.text = NumberFormatter.format(Economy.get_amount(&"biomass"))
	_biomass_rate.text = NumberFormatter.format_rate(Economy.get_rate(&"biomass"))
	_dna_amount.text = NumberFormatter.format(Economy.get_amount(&"dna"))
	var cell_size: = GameState.get_phase_value(&"size")
	var next_gate: = GameState.get_phase_value(&"next_tier_size")
	_size_label.text = _size_text(cell_size)
	var cost: = GameState.get_phase_value(&"grow_cost")
	_grow_button.text = "GROW\n%s Biomass" % NumberFormatter.format(cost)
	_grow_button.disabled = not Economy.can_afford({&"biomass": cost})
	_grow_button.tooltip_text = "Buys new mass. Add it to your cell in Evolve (V): draw it on, or press Grow evenly."\
	if Unlocks.is_revealed(&"evolution") and not GameState.has_flag(BodySculpt.AUTO_PLACE_FLAG) else ""
	if next_gate > 0.0:
		_grow_info.text = "Size %s — next stage at Size %s" % [_size_text(cell_size), NumberFormatter.format(next_gate)]
	else:
		_grow_info.text = "Size %s" % _size_text(cell_size)
	if _health_box.visible:
		var max_hp: = maxf(GameState.get_phase_value(&"max_hp"), 1.0)
		var hp: = GameState.get_phase_value(&"hp")
		_health_bar.value = hp / max_hp
		_health_label.text = "%s / %s" % [NumberFormatter.format(ceilf(hp)), NumberFormatter.format(ceilf(max_hp))]
		_breath_row.visible = GameState.get_phase_value(&"breath_shown") >= 1.0
		if _breath_row.visible:
			var most: = maxf(GameState.get_phase_value(&"breath_max"), 0.01)
			var left: = GameState.get_phase_value(&"breath")
			_breath_bar.value = left / most
			_breath_label.text = "%d s" % ceili(left)

	var colony_title: = "Tissues" if GameState.get_phase_value(&"colony_tissues") >= 1.0 else "Colony"
	for tab: Dictionary in _tabs:
		if tab.id == &"colony" and (tab.button as Button).text != colony_title:
			(tab.button as Button).text = colony_title
			tab.title = colony_title
			if _current_tab == &"colony":
				_tab_title.text = colony_title
	if _side_panel.visible:
		match _current_tab:
			&"adaptations":
				_adaptations.refresh()
			&"milestones":
				_milestones.refresh()
			&"instinct":
				_instinct_tab.refresh()
			&"genome":
				_genome_tab.refresh()
			&"colony":
				_colony_tab.refresh()
			&"mutations":
				_mutations_tab.refresh()
			&"metabolism":
				_metabolism_tab.refresh()
			&"senses":
				_senses_tab.refresh()
	if _checklist.visible:
		_checklist.refresh()
	_refresh_actions()
	_refresh_attention()


static func _size_text(s: float) -> String:
	return "%.2f" % s if s < 100.0 else NumberFormatter.format(s)


func _refresh_actions() -> void :
	if _evolve_button.visible:
		_refresh_evolve()
	_absorb_button.visible = GameState.get_lifetime(&"absorbs") > 0.0
	if _absorb_button.visible:
		var phase: = get_tree().get_first_node_in_group(&"phase")
		var per: = float(phase.call(&"absorb_value")) if phase != null and phase.has_method(&"absorb_value")\
		else Stats.get_value(&"click_power")
		_absorb_button.text = "Absorb  +%s" % NumberFormatter.format(per)
	var waiting: = Mutations.pending_count()
	_mutate_button.visible = waiting > 0 and not _cinematic
	if _mutate_button.visible:
		_mutate_button.text = "MUTATE  (M)\n%s" % ("1 pick waiting" if waiting == 1 else "%d picks waiting" % waiting)
	var any_ability: = false
	for id: StringName in _ability_chips:
		var entry: Dictionary = _ability_chips[id]
		var chip: PanelContainer = entry.chip
		var def: AbilityDef = entry.def
		chip.visible = GameState.get_phase_value(StringName("ability:" + String(id))) > 0.0
		if not chip.visible:
			continue
		any_ability = true
		var cd: = GameState.get_phase_value(StringName("cooldown:" + String(id)))
		var is_ready: = cd < 0.05
		var key: = "  [%s]" % def.key_hint if not def.key_hint.is_empty() else ""
		(entry.label as Label).text = def.get_title() + key if is_ready else "%s  %.1fs" % [def.get_title(), cd]
		chip.modulate.a = 1.0 if is_ready else 0.6
	if _layout_button.visible:
		var loadout: = Evolution.loadout
		var cooldown: = Evolution.swap_cooldown
		_layout_button.text = "⇄ %s  [K]" % loadout.layout_names[loadout.equipped] if cooldown <= 0.0\
		else "⇄ %s  %.0fs" % [loadout.layout_names[loadout.equipped], ceilf(cooldown)]
		_layout_button.disabled = cooldown > 0.0
	var has_instinct: = Upgrades.get_level(&"instinct_core") > 0
	_auto_button.visible = has_instinct
	_driver_label.visible = has_instinct and GameState.get_phase_value(&"instinct_driving") > 0.0
	if has_instinct:
		var auto_on: = GameState.get_phase_value(&"auto_forced") > 0.0
		_auto_button.text = "AUTO: %s  [T]" % ("ON" if auto_on else "OFF")
		_auto_button.add_theme_color_override("font_color", UiTheme.ACCENT if auto_on else UiTheme.TEXT)
	_abilities_row.visible = any_ability
	_controls_row.visible = _layout_button.visible or _auto_button.visible or _absorb_button.visible
	_toasts.bottom_limit = _bottom_left.get_global_rect().position.y - 8.0
	_indicators.inset_right = PANEL_WIDTH + 24.0 if _side_panel.visible else 0.0
	var frenzy: = GameState.get_phase_value(&"frenzy_mult")
	_frenzy_box.visible = frenzy > 1.0
	if _frenzy_box.visible:
		_frenzy_label.text = "FRENZY ×%.1f" % frenzy
		_frenzy_bar.value = GameState.get_phase_value(&"frenzy_left")
	var graze: = GameState.get_phase_value(&"graze_mult")
	var bask: = GameState.get_phase_value(&"bask_rate")
	_graze_box.visible = graze > 0.0 or bask > 0.0
	_graze_bar.visible = graze > 0.0
	if graze > 0.0:
		var full: = 1.0 + Stats.get_value(&"graze_bonus")
		_graze_label.text = ("SETTLED IN ×%.1f" if graze >= full - 0.001 else "GRAZING ×%.1f") % graze
		_graze_bar.value = (graze - 1.0) / maxf(full - 1.0, 0.001)
	elif bask > 0.0:
		_graze_label.text = "BASKING +%s/s" % NumberFormatter.format(bask)




func _refresh_evolve() -> void :
	var unplaced: = GameState.get_phase_value(&"unplaced_mass")
	var share: = unplaced / maxf(GameState.get_phase_value(&"size"), 0.0001)
	var affordable: = false
	for part: PartDef in ContentDB.for_phase(&"PartDef", GameState.current_phase):
		if Evolution.can_unlock(part.id) or Evolution.can_level_up(part.id):
			affordable = true
			break
	var line: = "Shape & parts"
	var color: = UiTheme.TEXT
	if share > BodySculpt.MASS_TOLERANCE:
		line = "+%d%% mass to place" % maxi(roundi(share * 100.0), 1)
		color = UiTheme.ACCENT
	elif _new_part():
		line = "● New parts"
		color = UiTheme.DNA
	elif affordable:
		line = "● DNA to spend"
		color = UiTheme.DNA
	_evolve_button.text = "EVOLVE  (V)\n" + line
	_evolve_button.add_theme_color_override("font_color", color)
	if unplaced > _last_unplaced * (1.0 + BodySculpt.MASS_TOLERANCE) + 1e-09 and not _pulses.has(_evolve_button):
		_evolve_button.modulate = Color(1.8, 1.8, 1.8)
		_evolve_button.create_tween().tween_property(_evolve_button, "modulate", Color.WHITE, 0.6)
	_last_unplaced = unplaced


func _any_tab_revealed() -> bool:
	for tab in _tabs:
		if Unlocks.is_revealed(tab.feature):
			return true
	return false


func _select_tab(id: StringName) -> void :
	_current_tab = id
	for tab in _tabs:
		var selected: bool = tab.id == id
		(tab.control as Control).visible = selected
		(tab.button as Button).set_pressed_no_signal(selected)
		if selected:
			_tab_title.text = tab.title
	_refresh_values()




func _build_top_bar() -> void :
	_top_bar = PanelContainer.new()
	_top_bar.position = Vector2(16, 16)
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_top_bar)
	var bar: = HBoxContainer.new()
	bar.add_theme_constant_override("separation", 22)
	_top_bar.add_child(bar)

	_biomass_box = _resource_chip(bar, "Biomass", UiTheme.BIOMASS)
	_biomass_amount = _biomass_box.get_child(2) as Label
	_biomass_rate = Label.new()
	_biomass_rate.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	_biomass_rate.add_theme_font_size_override("font_size", 14)
	_biomass_rate.custom_minimum_size = Vector2(70, 0)
	_biomass_box.add_child(_biomass_rate)

	_dna_box = _resource_chip(bar, "DNA", UiTheme.DNA)
	_dna_amount = _dna_box.get_child(2) as Label

	_size_box = HBoxContainer.new()
	_size_box.add_theme_constant_override("separation", 8)
	bar.add_child(_size_box)
	var size_name: = Label.new()
	size_name.text = "Size"
	size_name.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	_size_box.add_child(size_name)
	_size_label = Label.new()
	_size_label.add_theme_font_size_override("font_size", 22)
	_size_box.add_child(_size_label)
	_zone_label = Label.new()
	_zone_label.add_theme_color_override("font_color", UiTheme.ACCENT)
	_zone_label.add_theme_font_size_override("font_size", 14)
	_size_box.add_child(_zone_label)


func _resource_chip(parent: Control, title: String, color: Color) -> HBoxContainer:
	var box: = HBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	parent.add_child(box)
	var dot: = ColorRect.new()
	dot.color = color
	dot.custom_minimum_size = Vector2(12, 12)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(dot)
	var name_label: = Label.new()
	name_label.text = title
	name_label.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	box.add_child(name_label)
	var amount: = Label.new()
	amount.add_theme_font_size_override("font_size", 22)
	amount.custom_minimum_size = Vector2(56, 0)
	box.add_child(amount)
	return box


func _build_health() -> void :
	_health_box = PanelContainer.new()
	_health_box.position = Vector2(16, 76)
	_health_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_health_box.visible = false
	add_child(_health_box)
	var rows: = VBoxContainer.new()
	_health_box.add_child(rows)
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	rows.add_child(row)

	_breath_row = HBoxContainer.new()
	_breath_row.add_theme_constant_override("separation", 10)
	_breath_row.visible = false
	rows.add_child(_breath_row)
	var breath_title: = Label.new()
	breath_title.text = "Breath"
	breath_title.custom_minimum_size.x = 82
	breath_title.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	_breath_row.add_child(breath_title)
	_breath_bar = ProgressBar.new()
	_breath_bar.min_value = 0.0
	_breath_bar.max_value = 1.0
	_breath_bar.show_percentage = false
	_breath_bar.custom_minimum_size = Vector2(180, 10)
	_breath_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_breath_bar.add_theme_stylebox_override("fill", UiTheme.bar_fill(BREATH_COLOR))
	_breath_row.add_child(_breath_bar)
	_breath_label = Label.new()
	_breath_label.add_theme_font_size_override("font_size", 14)
	_breath_row.add_child(_breath_label)
	var title: = Label.new()
	title.text = "Membrane"
	title.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	row.add_child(title)
	_health_bar = ProgressBar.new()
	_health_bar.min_value = 0.0
	_health_bar.max_value = 1.0
	_health_bar.show_percentage = false
	_health_bar.custom_minimum_size = Vector2(180, 10)
	_health_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_health_bar.add_theme_stylebox_override("fill", UiTheme.bar_fill(UiTheme.HEALTH))
	row.add_child(_health_bar)
	_health_label = Label.new()
	_health_label.add_theme_font_size_override("font_size", 14)
	row.add_child(_health_label)




func _build_grow() -> void :
	_grow_box = VBoxContainer.new()
	_grow_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_grow_box.offset_left = 0.0
	_grow_box.offset_right = 0.0
	_grow_box.offset_top = -14.0
	_grow_box.offset_bottom = -14.0
	_grow_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_grow_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_grow_box.add_theme_constant_override("separation", 4)
	_grow_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_grow_box)
	_grow_row = HBoxContainer.new()
	_grow_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_grow_row.add_theme_constant_override("separation", 10)
	_grow_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grow_box.add_child(_grow_row)
	_grow_button = Button.new()
	_grow_button.custom_minimum_size = Vector2(230, 64)
	_grow_button.focus_mode = Control.FOCUS_NONE
	_grow_button.add_theme_font_size_override("font_size", 18)
	_grow_button.pressed.connect( func() -> void : EventBus.grow_requested.emit())
	_grow_row.add_child(_grow_button)
	_grow_info = Label.new()
	_grow_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_grow_info.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	_grow_info.add_theme_font_size_override("font_size", 13)
	_grow_box.add_child(_grow_info)




func _build_bottom_left() -> void :
	_bottom_left = VBoxContainer.new()
	_bottom_left.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_bottom_left.offset_left = 16.0
	_bottom_left.offset_right = 16.0
	_bottom_left.offset_top = -16.0
	_bottom_left.offset_bottom = -16.0
	_bottom_left.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bottom_left.alignment = BoxContainer.ALIGNMENT_END
	_bottom_left.add_theme_constant_override("separation", 8)
	_bottom_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bottom_left)

	_checklist = ExitChecklist.new()
	var def: = ContentDB.get_def(&"PhaseDef", GameState.current_phase) as PhaseDef
	if def != null:
		_checklist.setup(def)
	_checklist.custom_minimum_size = Vector2(280, 0)
	_checklist.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_checklist.visible = false
	_bottom_left.add_child(_checklist)
	for i in 2:
		var row: = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bottom_left.add_child(row)
	_abilities_row = _bottom_left.get_child(1) as HBoxContainer
	_controls_row = _bottom_left.get_child(2) as HBoxContainer


func _build_actions() -> void :
	_evolve_button = Button.new()
	_evolve_button.custom_minimum_size = Vector2(155, 64)
	_evolve_button.focus_mode = Control.FOCUS_NONE
	_evolve_button.add_theme_font_size_override("font_size", 16)
	_evolve_button.visible = false
	_evolve_button.pressed.connect(open_editor)
	_grow_row.add_child(_evolve_button)
	_grow_row.move_child(_evolve_button, 0)
	_mutate_button = Button.new()
	_mutate_button.custom_minimum_size = Vector2(155, 64)
	_mutate_button.focus_mode = Control.FOCUS_NONE
	_mutate_button.add_theme_font_size_override("font_size", 16)
	_mutate_button.add_theme_color_override("font_color", UiTheme.DNA)
	_mutate_button.tooltip_text = "Choose a Mutation: one of three traits you keep for the rest of this stage."
	_mutate_button.visible = false
	_mutate_button.pressed.connect(open_mutations)
	_grow_row.add_child(_mutate_button)


	for def: AbilityDef in ContentDB.for_phase(&"AbilityDef", GameState.current_phase):
		var chip: = PanelContainer.new()
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.visible = false
		var label: = Label.new()
		label.add_theme_color_override("font_color", def.color.lerp(UiTheme.TEXT, 0.5))
		chip.add_child(label)
		_abilities_row.add_child(chip)
		_ability_chips[def.id] = {"chip": chip, "label": label, "def": def}

	_absorb_button = Button.new()
	_absorb_button.set_meta(&"silent", true)
	_absorb_button.focus_mode = Control.FOCUS_NONE
	_absorb_button.tooltip_text = "Absorb: draw in Biomass straight from the water around you."
	_absorb_button.visible = false
	_absorb_button.pressed.connect( func() -> void : EventBus.absorb_requested.emit())
	_controls_row.add_child(_absorb_button)
	_layout_button = Button.new()
	_layout_button.focus_mode = Control.FOCUS_NONE
	_layout_button.tooltip_text = "Swap between your Active and Idle part layouts."
	_layout_button.pressed.connect( func() -> void : Evolution.swap_layout())
	_controls_row.add_child(_layout_button)
	_auto_button = Button.new()
	_auto_button.focus_mode = Control.FOCUS_NONE
	_auto_button.tooltip_text = "Auto: Instinct drives whenever you're not steering."
	_auto_button.pressed.connect( func() -> void : EventBus.auto_toggle_requested.emit())
	_controls_row.add_child(_auto_button)
	_driver_label = Label.new()
	_driver_label.text = "Instinct is driving"
	_driver_label.add_theme_color_override("font_color", UiTheme.ACCENT)
	_driver_label.add_theme_font_size_override("font_size", 14)
	_driver_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_controls_row.add_child(_driver_label)



func _build_menu_button() -> void :
	_menu_button = Button.new()
	_menu_button.text = "Menu"
	_menu_button.tooltip_text = "Pause, or start a new game (Esc)"
	_menu_button.focus_mode = Control.FOCUS_NONE
	_menu_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_menu_button.offset_left = -96.0
	_menu_button.offset_right = -16.0
	_menu_button.offset_top = 16.0
	_menu_button.offset_bottom = 52.0
	_menu_button.pressed.connect(open_menu)
	add_child(_menu_button)


func _build_frenzy() -> void :
	_frenzy_box = VBoxContainer.new()
	_frenzy_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_frenzy_box.offset_left = -90.0
	_frenzy_box.offset_right = 90.0
	_frenzy_box.offset_top = -168.0
	_frenzy_box.offset_bottom = -122.0
	_frenzy_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frenzy_box.visible = false
	add_child(_frenzy_box)
	_frenzy_label = Label.new()
	_frenzy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_frenzy_label.add_theme_font_size_override("font_size", 20)
	_frenzy_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	_frenzy_box.add_child(_frenzy_label)
	_frenzy_bar = ProgressBar.new()
	_frenzy_bar.min_value = 0.0
	_frenzy_bar.max_value = 1.0
	_frenzy_bar.show_percentage = false
	_frenzy_bar.custom_minimum_size = Vector2(0, 6)
	_frenzy_bar.add_theme_stylebox_override("fill", UiTheme.bar_fill(Color(1.0, 0.85, 0.4)))
	_frenzy_box.add_child(_frenzy_bar)


func _build_graze() -> void :
	var color: = Color(0.6, 0.95, 0.45)
	_graze_box = VBoxContainer.new()
	_graze_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_graze_box.offset_left = -90.0
	_graze_box.offset_right = 90.0
	_graze_box.offset_top = -222.0
	_graze_box.offset_bottom = -176.0
	_graze_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_graze_box.visible = false
	add_child(_graze_box)
	_graze_label = Label.new()
	_graze_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_graze_label.add_theme_font_size_override("font_size", 18)
	_graze_label.add_theme_color_override("font_color", color)
	_graze_box.add_child(_graze_label)
	_graze_bar = ProgressBar.new()
	_graze_bar.min_value = 0.0
	_graze_bar.max_value = 1.0
	_graze_bar.show_percentage = false
	_graze_bar.custom_minimum_size = Vector2(0, 6)
	_graze_bar.add_theme_stylebox_override("fill", UiTheme.bar_fill(color))
	_graze_box.add_child(_graze_bar)


func _build_side_panel() -> void :
	_side_panel = PanelContainer.new()
	_side_panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	_side_panel.offset_left = - PANEL_WIDTH - 16.0
	_side_panel.offset_right = -16.0
	_side_panel.offset_top = 60.0
	_side_panel.offset_bottom = -16.0

	_side_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_side_panel.visible = false
	add_child(_side_panel)
	var box: = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_side_panel.add_child(box)


	_tab_bar = HFlowContainer.new()
	_tab_bar.add_theme_constant_override("h_separation", 6)
	_tab_bar.add_theme_constant_override("v_separation", 6)
	box.add_child(_tab_bar)

	var header: = HBoxContainer.new()
	box.add_child(header)
	_tab_title = Label.new()
	_tab_title.add_theme_font_size_override("font_size", 22)
	_tab_title.add_theme_color_override("font_color", UiTheme.ACCENT)
	_tab_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_tab_title)
	var hint: = Label.new()
	hint.text = "Tab to hide"
	hint.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	hint.add_theme_font_size_override("font_size", 12)
	header.add_child(hint)

	var content: = MarginContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(content)
	var group: = ButtonGroup.new()
	_adaptations = UpgradeListTab.new()
	_add_tab(&"adaptations", &"panel_adaptations", "Adaptations", _adaptations, content, group)


	_senses_tab = UpgradeListTab.new()
	_senses_tab.sections = [[&"sense", "Senses: see the world more clearly, and further"]]
	_add_tab(&"senses", &"panel_senses", "Senses", _senses_tab, content, group)
	_metabolism_tab = UpgradeListTab.new()
	_metabolism_tab.sections = [[&"process", "Processes: earn on their own, even while you're away"], 
		[&"cell", "Cell"]]
	_add_tab(&"metabolism", &"panel_metabolism", "Metabolism", _metabolism_tab, content, group)
	_instinct_tab = UpgradeListTab.new()
	_instinct_tab.category = &"instinct"
	_add_tab(&"instinct", &"panel_instinct", "Instinct", _instinct_tab, content, group)
	_genome_tab = UpgradeListTab.new()
	_genome_tab.sections = [[&"gene", "Genes for any cell"], 
		[&"gene_herbivore", "Herbivore genes: work while you eat only plants (a Filter Mouth, no Jaw or Proboscis)"], 
		[&"gene_carnivore", "Carnivore genes: work while you eat only meat (a Jaw, no Filter Mouth or Proboscis)"]]
	_add_tab(&"genome", &"panel_genome", "Genome", _genome_tab, content, group)
	_colony_tab = ColonyTab.new()
	_add_tab(&"colony", &"panel_colony", "Colony", _colony_tab, content, group)
	_mutations_tab = MutationsTab.new()
	_add_tab(&"mutations", &"panel_mutations", "Mutations", _mutations_tab, content, group)
	_milestones = MilestonesTab.new()
	_add_tab(&"milestones", &"panel_milestones", "Milestones", _milestones, content, group)


func _add_tab(id: StringName, feature: StringName, title: String, control: Control, content: Control, group: ButtonGroup) -> void :
	var button: = Button.new()
	button.text = title
	button.toggle_mode = true
	button.button_group = group
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	button.add_theme_font_size_override("font_size", 12)
	button.visible = false
	button.pressed.connect( func() -> void : _select_tab(id))
	_tab_bar.add_child(button)
	control.visible = false
	control.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(control)
	_tabs.append({"id": id, "feature": feature, "title": title, "button": button, "control": control})



func _build_caption() -> void :
	_caption = Label.new()
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_caption.offset_left = -360.0
	_caption.offset_right = 360.0
	_caption.offset_top = 120.0
	_caption.offset_bottom = 200.0
	_caption.add_theme_font_size_override("font_size", 30)
	_caption.add_theme_color_override("font_color", Color(0.95, 1.0, 0.98))
	_caption.add_theme_color_override("font_shadow_color", Color(0.0, 0.05, 0.08, 0.8))
	_caption.add_theme_constant_override("shadow_offset_y", 2)
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.modulate.a = 0.0
	add_child(_caption)


func _show_caption(text: String, seconds: float) -> void :
	if _caption_tween != null:
		_caption_tween.kill()
	_caption_tween = _caption.create_tween()
	if text.is_empty():
		_caption_tween.tween_property(_caption, "modulate:a", 0.0, 0.4)
		return
	_caption.text = text
	_caption.modulate.a = 0.0
	_caption_tween.tween_property(_caption, "modulate:a", 1.0, 0.8)
	_caption_tween.tween_interval(maxf(seconds - 1.6, 0.5))
	_caption_tween.tween_property(_caption, "modulate:a", 0.0, 0.8)



func _on_cinematic_changed(active: bool) -> void :
	_cinematic = active
	if active and is_instance_valid(_editor):
		_editor.close()
	if active:
		_banner.modulate.a = 0.0
		_hint.visible = false
	for c: CanvasItem in [_top_bar, _health_box, _grow_box, _bottom_left, _side_panel, _menu_button, 
			_frenzy_box, _indicators]:
		var tween: = c.create_tween()
		tween.tween_property(c, "modulate:a", 0.0 if active else 1.0, 0.6)


func _build_hint() -> void :
	_hint = Label.new()
	_hint.text = "Swim with WASD / arrow keys, or hold the left mouse button"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.offset_left = -300.0
	_hint.offset_right = 300.0
	_hint.offset_top = -170.0
	_hint.offset_bottom = -140.0
	_hint.add_theme_color_override("font_color", UiTheme.TEXT)
	_hint.add_theme_font_size_override("font_size", 18)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.visible = GameState.get_lifetime(&"food_eaten") < HINT_FOOD_TO_HIDE
	add_child(_hint)


func _build_banner() -> void :
	_banner = VBoxContainer.new()
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner.offset_left = -280.0
	_banner.offset_right = 280.0
	_banner.offset_top = 110.0
	_banner.offset_bottom = 290.0
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.modulate.a = 0.0
	add_child(_banner)
	for spec: Array in [[16, UiTheme.TEXT_DIM], [44, UiTheme.ACCENT], [17, UiTheme.TEXT]]:
		var label: = Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size", spec[0])
		label.add_theme_color_override("font_color", spec[1])
		_banner.add_child(label)


func _build_vignette() -> void :
	var gradient: = Gradient.new()
	gradient.set_color(0, Color(1.0, 0.15, 0.1, 0.0))
	gradient.set_color(1, Color(1.0, 0.15, 0.1, 0.85))
	gradient.add_point(0.55, Color(1.0, 0.15, 0.1, 0.0))
	var tex: = GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.05, 0.5)
	_vignette = TextureRect.new()
	_vignette.texture = tex
	_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.modulate.a = 0.0
	add_child(_vignette)





func _on_absorbed(amount: float) -> void :
	if _text_mode or not _absorb_button.is_visible_in_tree():
		return
	var at: = _absorb_button.get_global_rect()
	UiTheme.float_text(self, Vector2(at.position.x + at.size.x * 0.5 - 16.0, at.position.y - 8.0), 
		"+" + NumberFormatter.format(amount), UiTheme.BIOMASS)


func _on_food_eaten(_food_id: StringName, _amount: float) -> void :
	_food_since_start += 1
	if _hint.visible and _food_since_start >= HINT_FOOD_TO_HIDE:
		var tween: = _hint.create_tween()
		tween.tween_property(_hint, "modulate:a", 0.0, 1.0)
		tween.tween_callback(_hint.hide)


func _on_tier_reached(index: int) -> void :
	var tier: TierDef = null
	for t: TierDef in ContentDB.for_phase(&"TierDef", &"micro"):
		if t.index == index:
			tier = t
	if tier == null:
		return
	(_banner.get_child(0) as Label).text = "STAGE %d" % index
	(_banner.get_child(1) as Label).text = tier.get_title()
	(_banner.get_child(2) as Label).text = tier.get_description()
	var tween: = _banner.create_tween()
	tween.tween_property(_banner, "modulate:a", 1.0, 0.8)
	tween.tween_interval(3.0)
	tween.tween_property(_banner, "modulate:a", 0.0, 1.2)


func _on_zone_changed(zone_id: StringName) -> void :
	var zone: = ContentDB.get_def(&"ZoneDef", zone_id)
	_zone_label.text = "· " + zone.get_title() if zone != null else ""


func _on_player_hurt(damage: float, hp_fraction: float) -> void :
	var max_hp: = maxf(GameState.get_phase_value(&"max_hp"), 1.0)
	var strength: = clampf(0.25 + damage / max_hp * 8.0 + (1.0 - hp_fraction) * 0.3, 0.0, 0.9)
	if strength > _vignette.modulate.a:
		_vignette.modulate.a = strength
	var tween: = _vignette.create_tween()
	tween.tween_property(_vignette, "modulate:a", 0.0, 0.7)


func _on_player_ruptured(lost: float) -> void :
	_vignette.modulate.a = 1.0
	var tween: = _vignette.create_tween()
	tween.tween_property(_vignette, "modulate:a", 0.0, 1.5)
	if lost > 0.0:
		_toasts.show_toast("Your membrane ruptured! Collect the orbs to recover %s Biomass." % NumberFormatter.format(lost))
	else:
		_toasts.show_toast("Your membrane ruptured! Re-forming…")


func _on_offline_progress(report: Dictionary) -> void :
	if float(report.get("elapsed", 0.0)) < 60.0 or (report.get("gains", {}) as Dictionary).is_empty():
		return
	var modal: = OfflineModal.new()
	modal.setup(report)
	add_child(modal)
