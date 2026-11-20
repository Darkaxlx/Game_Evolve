class_name CreatureHud
extends Control









const REFRESH_INTERVAL: = 0.2
const PANEL_WIDTH: = 380.0

const TABS: = [
	[&"adaptations", "Adaptations", [[&"adaptation", ""]]], 
	[&"physiology", "Physiology", [[&"physiology", "Organ systems, in the order animals evolved them. Most make your cells work harder."]]], 
	[&"instinct", "Instinct", [[&"instinct", ""]]], 
	[&"genome", "Genome", [[&"gene", "Genes for any body"], 
		[&"gene_herbivore", "Herbivore genes: for a line that eats plants"], 
		[&"gene_carnivore", "Carnivore genes: for a line that eats meat"], 
		[&"gene_omnivore", "Omnivore genes: for a line that eats both"]]], 
	[&"nest", "Nest", [[&"nest", ""]]], 
	[&"species", "Species", []], 
	[&"mutations", "Mutations", []], 
	[&"milestones", "Milestones", []], 
]


var voice: Typewriter
var _frenzy_box: VBoxContainer
var _frenzy_label: Label
var _frenzy_bar: ProgressBar
var _refresh_timer: = 0.0
var _biomass_amount: Label
var _biomass_rate: Label
var _biomass_box: Control
var _dna_amount: Label
var _mass_label: Label
var _tier_label: Label
var _time_label: Label
var _generation_label: Label

var _brain_box: HBoxContainer
var _brain_label: Label
var _brain_bar: ProgressBar
var _auto_button: Button
var _stance_button: Button
var _pack_button: Button
var _heartbeat: Button
var _panel_button: Button
var _side_panel: PanelContainer
var _tab_bar: HFlowContainer
var _tab_title: Label
var _tabs: Array[Dictionary] = []
var _current_tab: StringName = &""
var _banner: VBoxContainer
var _heritage: Button
var _evolve: Button
var _grow: Button
var _layout_button: Button
var _menu_button: Button
var _menu: GameMenu
var _card: InheritanceCard
var _toasts: ToastStack
var _caption: Label
var _caption_tween: Tween
var _chrome: Array[Control] = []


var _health_box: PanelContainer
var _health_bar: ProgressBar
var _health_label: Label
var _abilities_row: HFlowContainer
var _ability_chips: = {}
var _hurt_edge: ColorRect
var _indicators: OffscreenIndicators

var _social: SocialBar
var _social_hooked: = false
var _checklist: ExitChecklist
var _mutate: Button
var _picker: MutationPicker


func _ready() -> void :
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(&"hud")
	if not InputMap.has_action(&"instinct_stance"):


		InputMap.add_action(&"instinct_stance")
		var key: = InputEventKey.new()
		key.keycode = KEY_Y
		InputMap.action_add_event(&"instinct_stance", key)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiTheme.build()
	add_child(WorldHealthBars.new())
	add_child(WorldLabels.new())
	_indicators = OffscreenIndicators.new()
	add_child(_indicators)
	var lateral: = LateralLine.new()
	lateral.indicators = _indicators
	add_child(lateral)
	_build_hurt_edge()
	_build_top_bar()
	_build_health()
	_build_bottom_left()
	_build_actions()
	_build_social()
	_build_frenzy()
	_build_menu_button()
	_build_checklist()
	_build_side_panel()
	_build_banner()
	_build_caption()
	voice = Typewriter.new()
	voice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	voice.offset_left = -380.0
	voice.offset_right = 380.0
	voice.offset_top = 90.0
	voice.offset_bottom = 300.0
	add_child(voice)
	_toasts = ToastStack.new()
	_toasts.position = Vector2(16, 126)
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
	EventBus.toast_requested.connect(_toasts.show_toast)
	EventBus.caption_requested.connect(_show_caption)
	EventBus.absorbed.connect(_on_heartbeat)
	EventBus.offline_progress_applied.connect(_on_offline_progress)
	EventBus.tier_reached.connect(_on_tier_reached)
	EventBus.player_hurt.connect(_on_player_hurt)
	EventBus.player_ruptured.connect(_on_player_downed)
	refresh_all()


func _process(delta: float) -> void :

	var frenzy: = GameState.get_phase_value(&"frenzy_mult")
	_frenzy_box.visible = frenzy > 1.0
	if _frenzy_box.visible:
		_frenzy_label.text = "FRENZY ×%.1f" % frenzy
		_frenzy_bar.value = GameState.get_phase_value(&"frenzy_left")
	_refresh_timer += delta
	if _refresh_timer >= REFRESH_INTERVAL:
		_refresh_timer = 0.0
		refresh_all()
	elif _social.visible:

		_refresh_social(get_tree().get_first_node_in_group(&"phase"))



func _build_frenzy() -> void :
	var gold: = Color(1.0, 0.85, 0.4)
	_frenzy_box = VBoxContainer.new()
	_frenzy_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_frenzy_box.offset_left = -90.0
	_frenzy_box.offset_right = 90.0
	_frenzy_box.offset_top = -150.0
	_frenzy_box.offset_bottom = -104.0
	_frenzy_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frenzy_box.visible = false
	add_child(_frenzy_box)
	_frenzy_label = Label.new()
	_frenzy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_frenzy_label.add_theme_font_size_override("font_size", 20)
	_frenzy_label.add_theme_color_override("font_color", gold)
	_frenzy_box.add_child(_frenzy_label)
	_frenzy_bar = ProgressBar.new()
	_frenzy_bar.min_value = 0.0
	_frenzy_bar.max_value = 1.0
	_frenzy_bar.show_percentage = false
	_frenzy_bar.custom_minimum_size = Vector2(0, 6)
	_frenzy_bar.add_theme_stylebox_override("fill", UiTheme.bar_fill(gold))
	_frenzy_box.add_child(_frenzy_bar)


func _input(event: InputEvent) -> void :
	if is_instance_valid(_menu) or is_instance_valid(_card) or get_tree().get_first_node_in_group(CreatureEditor.GROUP) != null:
		return
	if event.is_action_pressed("menu"):
		open_menu()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("open_editor"):
		_call_phase(&"open_editor")
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_auto"):
		EventBus.auto_toggle_requested.emit()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("call_pack"):
		_call_phase(&"toggle_pack")
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("go_home"):
		_call_phase(&"go_home")
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("instinct_stance") and _stance_button.visible:
		_call_phase(&"cycle_stance")
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("court"):
		_call_phase(&"court")
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("swap_layout"):
		_call_phase(&"swap_layout")
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_panel"):
		toggle_panel()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("open_mutations") and Mutations.pending_count() > 0:
		open_mutations()
		get_viewport().set_input_as_handled()
	elif _social.visible and _social_key(event) != &"":
		var phase: = get_tree().get_first_node_in_group(&"phase")
		if phase != null and phase.has_method(&"answer_display"):
			phase.call(&"answer_display", _social_key(event))
		get_viewport().set_input_as_handled()
	elif voice.is_typing() and event is InputEventMouseButton and (event as InputEventMouseButton).pressed\
	and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		voice.hurry()


func open_menu() -> void :
	if is_instance_valid(_menu):
		return
	_menu = GameMenu.new()
	get_parent().add_child(_menu)



func show_inheritance(then: Callable = Callable()) -> void :
	if is_instance_valid(_card):
		return
	var phase: = get_tree().get_first_node_in_group(&"phase")
	var rate: float = phase.call(&"cell_rate", false) if phase != null and phase.has_method(&"cell_rate") else 0.0
	_card = InheritanceCard.new()
	_card.setup(GameState.current_phase, rate)
	if then.is_valid():
		_card.closed.connect(then)
	add_child(_card)


func refresh_all() -> void :
	_biomass_amount.text = NumberFormatter.format(Economy.get_amount(&"biomass"))
	var rate: = Economy.get_steady_rate(&"biomass")
	_biomass_rate.text = NumberFormatter.format_rate(rate)
	var phase: = get_tree().get_first_node_in_group(&"phase")
	var cells: float = phase.call(&"cell_rate", false) if phase != null and phase.has_method(&"cell_rate") else 0.0
	_biomass_box.tooltip_text = "Biomass: living matter.\nYour cells: %s (Cellular Metabolism)" % NumberFormatter.format_rate(cells)
	_dna_amount.text = NumberFormatter.format(Economy.get_amount(&"dna"))
	_mass_label.text = NumberFormatter.format_mass(GameState.get_phase_value(&"size"))
	var beat: float = phase.call(&"heartbeat_value") if phase != null and phase.has_method(&"heartbeat_value") else 0.0
	_heartbeat.text = "Heartbeat +%s" % NumberFormatter.format(beat)
	var cost: = GameState.get_phase_value(&"grow_cost")
	_grow.text = "GROW\n%s Biomass" % NumberFormatter.format(cost)
	_grow.disabled = cost <= 0.0 or not Economy.can_afford({&"biomass": cost})
	if phase != null and phase.get(&"equipped") != null:
		_layout_button.text = "⇄ %s  [K]" % str(phase.get(&"equipped")).capitalize()
	var opening: bool = phase != null and phase.has_method(&"is_in_opening") and (phase.call(&"is_in_opening") == true)
	for c in _chrome:
		var shown: = not opening
		if c.visible != shown:
			c.visible = shown
	if opening and _side_panel.visible:
		_side_panel.visible = false
	_indicators.visible = not opening
	_refresh_tier_and_time(phase)
	_refresh_tabs()
	_refresh_life()
	_refresh_nest(phase)
	_refresh_mind(phase)
	_refresh_social(phase)
	_refresh_awakening(opening)



func _refresh_awakening(opening: bool) -> void :
	var def: = _checklist.phase_def
	_checklist.visible = def != null and def.exit_feature != &"" and Unlocks.is_revealed(def.exit_feature)\
	and not opening and not _side_panel.visible
	if _checklist.visible:
		_checklist.refresh()
	var waiting: = Mutations.pending_count()
	_mutate.visible = waiting > 0 and not opening
	_mutate.text = "Choose a Mutation%s  [M]" % (" (%d)" % waiting if waiting > 1 else "")



func open_mutations() -> void :
	if is_instance_valid(_picker) or is_instance_valid(_menu) or Mutations.pending_count() <= 0:
		return
	_picker = MutationPicker.new()
	get_parent().add_child(_picker)


func _build_checklist() -> void :
	_checklist = ExitChecklist.new()
	_checklist.setup(ContentDB.get_def(&"PhaseDef", GameState.current_phase) as PhaseDef)
	_checklist.custom_minimum_size = Vector2(300, 0)
	_checklist.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_checklist.offset_left = -316.0
	_checklist.offset_right = -16.0
	_checklist.offset_top = 64.0
	_checklist.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_checklist.visible = false
	add_child(_checklist)



static func _social_key(event: InputEvent) -> StringName:
	for i in SocialBar.DISPLAYS.size():
		if event.is_action_pressed(StringName("social_%d" % (i + 1))):
			return SocialBar.DISPLAYS[i]
	return &""


func _refresh_social(phase: Node) -> void :
	var nests: NestSites = phase.get(&"nests") if phase != null and &"nests" in phase else null
	if nests != null and not _social_hooked:
		_social_hooked = true
		nests.answered.connect( func(result: StringName, _display: StringName, gain: float) -> void : _social.show_result(result, gain))
	_social.refresh(phase if nests != null else null)


func _build_social() -> void :
	_social = SocialBar.new()
	_social.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_social.offset_left = -260.0
	_social.offset_right = 260.0
	_social.offset_top = -250.0
	_social.offset_bottom = -96.0
	_social.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_social.visible = false
	add_child(_social)





func _refresh_mind(phase: Node) -> void :
	if phase == null or not phase.has_method(&"brain_dna"):
		return
	var level: = int(phase.get(&"brain_level"))
	var dna: = float(phase.call(&"brain_dna"))
	var steps: Array = phase.call(&"brain_thresholds")
	_brain_box.visible = dna > 0.0 or level > 0
	_brain_label.text = "Brain %d" % level
	if level < steps.size():
		var lo: = float(steps[level - 1]) if level > 0 else 0.0
		_brain_bar.value = clampf((dna - lo) / (float(steps[level]) - lo), 0.0, 1.0)
		_brain_box.tooltip_text = "Brain %d: %s of %s DNA earned on land toward the next level.\nEach level: a bigger pack, +5%% DNA, a Brain upgrade (Instinct tab)." % [
			level, NumberFormatter.format(dna), NumberFormatter.format(float(steps[level]))]
	else:
		_brain_bar.value = 1.0
	var owned: = Upgrades.get_level(&"instinct_core") > 0
	_auto_button.visible = owned
	_stance_button.visible = owned and phase.has_method(&"cycle_stance")
	if owned:
		var on: = GameState.get_phase_value(&"auto_forced") > 0.0
		var driving: = GameState.get_phase_value(&"instinct_driving") > 0.0
		_auto_button.text = "AUTO: %s  [T]%s" % ["ON" if on else "OFF", "  (Instinct)" if driving else ""]
	if _stance_button.visible:
		var stance: Array = phase.call(&"stance_info")
		_stance_button.text = "STANCE: %s  [Y]" % stance[0]
		_stance_button.tooltip_text = "How Instinct and your pack treat other creatures (Y for the next):\n%s%s" % [stance[2], 
			"" if (phase.has_method(&"can_befriend") and phase.call(&"can_befriend") == true) else "\n(Friendly comes with Sociable, a Brain upgrade.)"]


func _refresh_nest(phase: Node) -> void :
	var found: bool = phase != null and (phase.get(&"nest_found") == true)
	_generation_label.visible = found
	if not found:
		_pack_button.visible = false
	if not found:
		_evolve.text = "EVOLVE  (V)"
		_evolve.tooltip_text = "The Creature Editor: shape your body and give it legs."
		return
	_generation_label.text = "Generation %d" % int(phase.get(&"generation"))
	var out: bool = (phase.get(&"pack_called") == true)
	_pack_button.visible = int(phase.call(&"brood_count")) > 0
	_pack_button.text = "Send the pack home  [G]" if out else "Call the pack (%d)  [G]" % mini(int(phase.call(&"pack_size")), 
		int(phase.call(&"brood_count")))
	if phase.has_method(&"at_nest") and phase.call(&"at_nest") == true:
		_evolve.text = "COURT A MATE  (C)"
		_evolve.tooltip_text = "A kin answers, and the Editor opens. Done lays an egg: you hatch from it as the next generation."
	else:
		_evolve.text = "HEADING HOME…" if (phase.has_method(&"heading_home") and phase.call(&"heading_home") == true) else "GO HOME TO EVOLVE  (H)"
		_evolve.tooltip_text = "Your body changes through your young now: court a mate at your nest. This walks you home (steer to stop); the pink \"Nest\" arrow points the way."




func _refresh_life() -> void :
	var phase_node: = get_tree().get_first_node_in_group(&"phase")
	var max_hp: = maxf(GameState.get_phase_value(&"max_hp"), 1.0)
	var hp: = GameState.get_phase_value(&"hp")
	_health_box.visible = hp < max_hp * 0.999 and _abilities_row.get_parent().visible
	if _health_box.visible:
		_health_bar.value = hp / max_hp
		_health_label.text = "%s / %s" % [NumberFormatter.format(ceilf(hp)), NumberFormatter.format(ceilf(max_hp))]
	var any: = false
	for id: StringName in _ability_chips:
		var entry: Dictionary = _ability_chips[id]
		var chip: Button = entry.chip
		var def: AbilityDef = entry.def
		chip.visible = GameState.get_phase_value(StringName("ability:" + String(id))) > 0.0
		if not chip.visible:
			continue
		any = true
		var cd: = GameState.get_phase_value(StringName("cooldown:" + String(id)))
		var is_ready: = cd < 0.05
		var title: = def.get_title()
		if def.id == &"attack" and phase_node != null and phase_node.has_method(&"attack_style"):

			title = "Attack: %s" % str((phase_node.call(&"attack_style") as Dictionary).get("title", ""))
		chip.text = "%s  [%s]" % [title, def.key_hint] if is_ready else "%s  %.1fs" % [title, cd]
		chip.modulate.a = 1.0 if is_ready else 0.6
	_abilities_row.visible = any


func _on_player_hurt(damage: float, hp_fraction: float) -> void :
	var max_hp: = maxf(GameState.get_phase_value(&"max_hp"), 1.0)
	var strength: = clampf(0.25 + damage / max_hp * 8.0 + (1.0 - hp_fraction) * 0.3, 0.0, 0.9)
	if strength > _hurt_edge.modulate.a:
		_hurt_edge.modulate.a = strength
	_hurt_edge.create_tween().tween_property(_hurt_edge, "modulate:a", 0.0, 0.7)
	refresh_all()


func _on_player_downed(lost: float) -> void :
	_hurt_edge.modulate.a = 1.0
	_hurt_edge.create_tween().tween_property(_hurt_edge, "modulate:a", 0.0, 1.5)
	if lost > 0.0:
		_toasts.show_toast("You went down and dropped %s Biomass. Pick up the Scraps!" % NumberFormatter.format(lost))




func _build_top_bar() -> void :
	var top: = PanelContainer.new()
	top.position = Vector2(16, 16)
	add_child(top)
	_chrome.append(top)
	var bar: = HBoxContainer.new()
	bar.add_theme_constant_override("separation", 22)
	top.add_child(bar)
	_biomass_box = _chip(bar, "Biomass", UiTheme.BIOMASS)
	_biomass_box.mouse_filter = Control.MOUSE_FILTER_STOP
	_biomass_amount = _biomass_box.get_child(2) as Label
	_biomass_rate = Label.new()
	_biomass_rate.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	_biomass_rate.add_theme_font_size_override("font_size", 14)
	_biomass_rate.custom_minimum_size = Vector2(70, 0)
	_biomass_box.add_child(_biomass_rate)
	_dna_amount = _chip(bar, "DNA", UiTheme.DNA).get_child(2) as Label
	var mass_box: = HBoxContainer.new()
	mass_box.add_theme_constant_override("separation", 8)
	bar.add_child(mass_box)
	var mass_name: = Label.new()
	mass_name.text = "Mass"
	mass_name.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	mass_box.add_child(mass_name)
	_mass_label = Label.new()
	_mass_label.add_theme_font_size_override("font_size", 22)
	mass_box.add_child(_mass_label)
	_tier_label = Label.new()
	_tier_label.add_theme_color_override("font_color", UiTheme.ACCENT)
	bar.add_child(_tier_label)
	_generation_label = Label.new()
	_generation_label.add_theme_color_override("font_color", Color(1.0, 0.7, 0.8))
	_generation_label.tooltip_text = "Each time you court a mate and hatch in a new body, a new generation begins."
	_generation_label.mouse_filter = Control.MOUSE_FILTER_STOP
	_generation_label.visible = false
	bar.add_child(_generation_label)
	_brain_box = HBoxContainer.new()
	_brain_box.add_theme_constant_override("separation", 6)
	_brain_box.tooltip_text = "Your brain grows with every DNA you earn on land (spending doesn't shrink it). Each level: a bigger pack, +5% DNA, a Brain upgrade (Instinct tab)."
	_brain_box.mouse_filter = Control.MOUSE_FILTER_STOP
	_brain_box.visible = false
	bar.add_child(_brain_box)
	_brain_label = Label.new()
	_brain_label.add_theme_color_override("font_color", Color(0.85, 0.75, 1.0))
	_brain_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_brain_box.add_child(_brain_label)
	_brain_bar = ProgressBar.new()
	_brain_bar.min_value = 0.0
	_brain_bar.max_value = 1.0
	_brain_bar.show_percentage = false
	_brain_bar.custom_minimum_size = Vector2(70, 10)
	_brain_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_brain_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	var fill: = StyleBoxFlat.new()
	fill.bg_color = Color(0.75, 0.6, 1.0)
	_brain_bar.add_theme_stylebox_override("fill", fill)
	_brain_box.add_child(_brain_bar)
	_time_label = Label.new()
	_time_label.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	_time_label.tooltip_text = "Day and night follow the real clock. At night you see less, and cold blood slows you."
	_time_label.mouse_filter = Control.MOUSE_FILTER_STOP
	bar.add_child(_time_label)



func _build_hurt_edge() -> void :
	_hurt_edge = ColorRect.new()
	_hurt_edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hurt_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat: = ShaderMaterial.new()
	var shader: = Shader.new()
	shader.code = "shader_type canvas_item;\nvoid fragment() {\n\tvec2 d = abs(UV - 0.5) * 2.0;\n\tfloat edge = smoothstep(0.72, 1.0, max(d.x, d.y));\n\tCOLOR = vec4(0.85, 0.05, 0.05, edge * 0.55);\n}"





	mat.shader = shader
	_hurt_edge.material = mat
	_hurt_edge.modulate.a = 0.0
	add_child(_hurt_edge)



func _build_health() -> void :
	_health_box = PanelContainer.new()
	_health_box.position = Vector2(16, 74)
	_health_box.visible = false
	_health_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_health_box)
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_health_box.add_child(row)
	var title: = Label.new()
	title.text = "Health"
	title.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	row.add_child(title)
	_health_bar = ProgressBar.new()
	_health_bar.min_value = 0.0
	_health_bar.max_value = 1.0
	_health_bar.show_percentage = false
	_health_bar.custom_minimum_size = Vector2(180, 14)
	_health_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill: = StyleBoxFlat.new()
	fill.bg_color = Color(0.9, 0.3, 0.3)
	_health_bar.add_theme_stylebox_override("fill", fill)
	row.add_child(_health_bar)
	_health_label = Label.new()
	_health_label.add_theme_font_size_override("font_size", 14)
	row.add_child(_health_label)


func _chip(parent: Control, title: String, color: Color) -> HBoxContainer:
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


func _build_bottom_left() -> void :
	var column: = VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	column.offset_left = 16.0
	column.offset_bottom = -16.0
	column.offset_top = -420.0
	column.offset_right = 260.0
	column.alignment = BoxContainer.ALIGNMENT_END
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	_chrome.append(column)


	_abilities_row = HFlowContainer.new()
	_abilities_row.add_theme_constant_override("h_separation", 6)
	_abilities_row.add_theme_constant_override("v_separation", 6)
	_abilities_row.visible = false
	column.add_child(_abilities_row)
	var defs: = ContentDB.for_phase(&"AbilityDef", GameState.current_phase)
	defs.sort_custom( func(a: AbilityDef, b: AbilityDef) -> bool: return a.sort_order < b.sort_order)
	for def: AbilityDef in defs:
		var chip: = Button.new()
		chip.focus_mode = Control.FOCUS_NONE
		chip.tooltip_text = def.get_description()
		chip.visible = false
		chip.add_theme_font_size_override("font_size", 14)
		chip.add_theme_color_override("font_color", def.color.lerp(UiTheme.TEXT, 0.5))
		var id: = def.id
		chip.pressed.connect( func() -> void :
			var phase: = get_tree().get_first_node_in_group(&"phase")
			var ability_set: AbilitySet = phase.get(&"abilities") if phase != null else null
			if ability_set != null:
				ability_set.try_use(id))
		_abilities_row.add_child(chip)
		_ability_chips[def.id] = {"chip": chip, "label": chip, "def": def}
	_mutate = Button.new()
	_mutate.focus_mode = Control.FOCUS_NONE
	_mutate.tooltip_text = "A Mutation is waiting: choose one of a few traits your line keeps."
	_mutate.add_theme_color_override("font_color", Color(1.0, 0.75, 1.0))
	_mutate.visible = false
	_mutate.pressed.connect(open_mutations)
	column.add_child(_mutate)
	_heritage = Button.new()
	_heritage.text = "Heritage"
	_heritage.tooltip_text = "What came with you from the tide pool."
	_heritage.focus_mode = Control.FOCUS_NONE
	_heritage.pressed.connect(show_inheritance.bind(Callable()))
	column.add_child(_heritage)
	_auto_button = Button.new()
	_auto_button.focus_mode = Control.FOCUS_NONE
	_auto_button.tooltip_text = "Auto: Instinct drives whenever you aren't steering. Off, it still takes over after a while idle."
	_auto_button.visible = false
	_auto_button.pressed.connect( func() -> void : EventBus.auto_toggle_requested.emit())
	column.add_child(_auto_button)
	_stance_button = Button.new()
	_stance_button.focus_mode = Control.FOCUS_NONE
	_stance_button.visible = false
	_stance_button.pressed.connect(_call_phase.bind(&"cycle_stance"))
	column.add_child(_stance_button)
	_pack_button = Button.new()
	_pack_button.focus_mode = Control.FOCUS_NONE
	_pack_button.tooltip_text = "Out with you, the pack fights what you fight and adds to your meals; at home, it forages and earns."
	_pack_button.visible = false
	_pack_button.pressed.connect(_call_phase.bind(&"toggle_pack"))
	column.add_child(_pack_button)
	_layout_button = Button.new()
	_layout_button.tooltip_text = "Swap between your Active and Idle layouts of parts (K)."
	_layout_button.focus_mode = Control.FOCUS_NONE
	_layout_button.pressed.connect(_call_phase.bind(&"swap_layout"))
	column.add_child(_layout_button)
	_panel_button = Button.new()
	_panel_button.focus_mode = Control.FOCUS_NONE
	_panel_button.tooltip_text = "Adaptations, Physiology, Instinct, Genome, Mutations and Milestones (Tab)."
	_panel_button.pressed.connect(toggle_panel)
	column.add_child(_panel_button)
	_heartbeat = Button.new()
	_heartbeat.set_meta(&"silent", true)
	_heartbeat.focus_mode = Control.FOCUS_NONE
	_heartbeat.custom_minimum_size = Vector2(0, 44)
	_heartbeat.tooltip_text = "Heartbeat: each beat pushes food through the body (Absorb, on land)."
	_heartbeat.pressed.connect( func() -> void : EventBus.absorb_requested.emit())
	column.add_child(_heartbeat)



func _build_actions() -> void :
	var row: = HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	row.offset_left = -200.0
	row.offset_right = 200.0
	row.offset_top = -84.0
	row.offset_bottom = -16.0
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	_chrome.append(row)
	_evolve = Button.new()
	_evolve.text = "EVOLVE  (V)"
	_evolve.tooltip_text = "The Creature Editor: shape your body and give it legs."
	_evolve.focus_mode = Control.FOCUS_NONE
	_evolve.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_evolve.pressed.connect(_call_phase.bind(&"open_editor"))
	row.add_child(_evolve)
	_grow = Button.new()
	_grow.focus_mode = Control.FOCUS_NONE
	_grow.tooltip_text = "Grow: more Mass. A bigger body, more cells working (Cellular Metabolism), a wider view."
	_grow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grow.pressed.connect(_call_phase.bind(&"grow"))
	row.add_child(_grow)



func toggle_panel() -> void :
	if not _side_panel.visible and _current_tab == &"":
		for tab in _tabs:
			if (tab.button as Button).visible:
				_select_tab(tab.id)
				break
	_side_panel.visible = not _side_panel.visible
	_refresh_tabs()


func _select_tab(id: StringName) -> void :
	_current_tab = id
	for tab in _tabs:
		var selected: bool = tab.id == id
		(tab.control as Control).visible = selected
		(tab.button as Button).set_pressed_no_signal(selected)
		if selected:
			_tab_title.text = tab.title
	_refresh_tabs()



func _refresh_tabs() -> void :
	for tab in _tabs:
		var button: Button = tab.button
		var shown: = true
		var categories: Array = tab.categories
		if not categories.is_empty():
			shown = false
			for def: UpgradeDef in ContentDB.active(&"UpgradeDef"):
				if categories.has(def.category) and Upgrades.is_revealed(def.id):
					shown = true
					break
		elif tab.id == &"mutations":
			shown = not Mutations.owned().is_empty()
		elif tab.id == &"species":
			shown = GameState.has_flag(&"creature:den_seen")
		button.visible = shown
		if _side_panel.visible and tab.id == _current_tab and tab.control.has_method(&"refresh"):
			tab.control.call(&"refresh")
	_panel_button.text = ("Hide panel  [Tab]" if _side_panel.visible else "Adaptations and more  [Tab]")


func _refresh_tier_and_time(phase: Node) -> void :
	var tier: TierDef = phase.get(&"current_tier") if phase != null else null
	_tier_label.text = "T%d %s" % [tier.index, tier.get_title()] if tier != null else ""
	var day: TimeOfDay = phase.get(&"day") if phase != null else null
	if day == null:
		_time_label.text = ""
		return
	var now: = Time.get_unix_time_from_system()
	var into: = day.seconds_into(now)
	var part: = day.part_at(now)
	var next: = ""
	var left: = 0.0
	match part:
		TimeOfDay.Part.DAY:
			next = "dusk"
			left = day.day - into
		TimeOfDay.Part.DUSK:
			next = "night"
			left = day.day + day.dusk - into
		TimeOfDay.Part.NIGHT:
			next = "dawn"
			left = day.day + day.dusk + day.night - into
		TimeOfDay.Part.DAWN:
			next = "day"
			left = day.length() - into
	_time_label.text = "%s, %s in %s" % [String(TimeOfDay.Part.keys()[part]).capitalize(), next, _minutes(left)]


static func _minutes(seconds: float) -> String:
	if seconds < 60.0:
		return "%d s" % maxi(roundi(seconds), 1)
	return "%d min" % roundi(seconds / 60.0)


func _on_tier_reached(index: int) -> void :
	var phase: = get_tree().get_first_node_in_group(&"phase")
	var tier: TierDef = phase.get(&"current_tier") if phase != null else null
	if tier == null or tier.index != index:
		return
	(_banner.get_child(0) as Label).text = "STAGE %d" % index
	(_banner.get_child(1) as Label).text = tier.get_title()
	(_banner.get_child(2) as Label).text = tier.get_description()
	var tween: = _banner.create_tween()
	tween.tween_property(_banner, "modulate:a", 1.0, 0.8)
	tween.tween_interval(3.0)
	tween.tween_property(_banner, "modulate:a", 0.0, 1.2)


func _call_phase(method: StringName) -> void :
	var phase: = get_tree().get_first_node_in_group(&"phase")
	if phase != null and phase.has_method(method):
		phase.call(method)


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
	for spec: Array in TABS:
		var control: Control
		var categories: Array = []
		match spec[0]:
			&"mutations":
				control = MutationsTab.new()
			&"milestones":
				control = MilestonesTab.new()
			&"nest":
				control = NestTab.new()
				categories.append(&"nest")
			&"species":
				control = SpeciesTab.new()
			_:
				var list: = UpgradeListTab.new()
				list.sections = spec[2]
				for section: Array in spec[2]:
					categories.append(section[0])
				control = list
		var button: = Button.new()
		button.text = spec[1]
		button.toggle_mode = true
		button.button_group = group
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 12)
		button.visible = false
		var id: StringName = spec[0]
		button.pressed.connect( func() -> void : _select_tab(id))
		_tab_bar.add_child(button)
		control.visible = false
		control.size_flags_vertical = Control.SIZE_EXPAND_FILL
		content.add_child(control)
		_tabs.append({"id": id, "title": spec[1], "button": button, "control": control, "categories": categories})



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
	_chrome.append(_menu_button)


func _build_caption() -> void :
	_caption = Label.new()
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_caption.offset_left = -360.0
	_caption.offset_right = 360.0
	_caption.offset_top = 320.0
	_caption.offset_bottom = 400.0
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


func _on_heartbeat(amount: float) -> void :
	if not _heartbeat.is_visible_in_tree():
		return
	var at: = _heartbeat.get_global_rect()
	UiTheme.float_text(self, Vector2(at.position.x + at.size.x * 0.5 - 16.0, at.position.y - 8.0), 
		"+" + NumberFormatter.format(amount), UiTheme.BIOMASS)


func _on_offline_progress(report: Dictionary) -> void :
	if float(report.get("elapsed", 0.0)) < 60.0 or (report.get("gains", {}) as Dictionary).is_empty():
		return
	var modal: = OfflineModal.new()
	modal.setup(report)
	add_child(modal)
