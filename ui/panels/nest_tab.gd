class_name NestTab
extends VBoxContainer




var _brood: Label
var _eggs: Label
var _lay: Button
var _pack: Button
var _grove: Label
var _plant: Button
var _upgrades: UpgradeListTab


func _ready() -> void :
	add_theme_constant_override("separation", 8)
	_brood = _label(16)
	_eggs = _label(14)
	_lay = Button.new()
	_lay.focus_mode = Control.FOCUS_NONE
	_lay.tooltip_text = "A clutch egg hatches into a young that wears your design and forages from the nest, while you're away too."
	_lay.pressed.connect( func() -> void : _phase_call(&"lay_egg"))
	add_child(_lay)
	_pack = Button.new()
	_pack.focus_mode = Control.FOCUS_NONE
	_pack.tooltip_text = "Out with you, the pack fights what you fight and adds to your meals; at home, it forages and earns."
	_pack.pressed.connect( func() -> void : _phase_call(&"toggle_pack"))
	add_child(_pack)

	_grove = _label(14)
	_plant = Button.new()
	_plant.focus_mode = Control.FOCUS_NONE
	_plant.tooltip_text = "A tree by the nest grows for a few minutes, then feeds the nest, while you're away too."
	_plant.pressed.connect( func() -> void : _phase_call(&"plant_grove"))
	add_child(_plant)
	var header: = Label.new()
	header.text = "The nest"
	header.add_theme_color_override("font_color", UiTheme.ACCENT)
	add_child(header)
	_upgrades = UpgradeListTab.new()
	_upgrades.category = &"nest"
	_upgrades.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_upgrades)


func refresh() -> void :
	var phase: = get_tree().get_first_node_in_group(&"phase")
	if phase == null or not phase.has_method(&"brood_count"):
		return
	var brood: = int(phase.call(&"brood_count"))
	var home: = int(phase.call(&"home_count"))
	var each: = float(phase.call(&"brood_rate_each"))
	_brood.text = "Brood: %d (%d kin, %d young). At home: %d, bringing in %s." % [brood, int(phase.call(&"kin_count")), 
		int(phase.get(&"young")), home, NumberFormatter.format_rate(each * home)]
	var eggs: Array = phase.get(&"eggs")
	var cap: = int(phase.call(&"brood_cap"))
	var next: = float(phase.call(&"next_hatch_in"))
	_eggs.text = "Young %d of %d the nest holds.%s" % [int(phase.get(&"young")) + eggs.size(), cap, 
		"  Eggs: %d, the next hatches in %s." % [eggs.size(), NumberFormatter.format_duration(next)] if not eggs.is_empty() else ""]
	var cost: = float(phase.call(&"egg_cost"))
	var at_nest: bool = (phase.call(&"at_nest") == true)
	_lay.text = "Lay an egg  %s Biomass" % NumberFormatter.format(cost) if at_nest else "Lay an egg (at your nest)"
	_lay.disabled = not at_nest or not (phase.call(&"can_lay_egg") == true)
	var out: bool = (phase.get(&"pack_called") == true)
	_pack.text = ("Send the pack home  [G]" if out else "Call the pack (%d)  [G]" % mini(int(phase.call(&"pack_size")), brood))
	var grove: Grove = phase.get(&"grove")
	var herbivore: bool = phase.get(&"diet") == Diet.HERBIVORE and grove != null
	_grove.visible = herbivore
	_plant.visible = herbivore
	if herbivore:
		var mass: = float(phase.get(&"mass"))
		var grown: int = grove.grown()
		var bears_in: float = grove.next_grown_in()
		_grove.text = "Grove: %d of %d trees, %d bearing, %s.%s" % [grove.trees.size(), grove.cap(), grown, 
			NumberFormatter.format_rate(grove.rate_each(mass) * grown), 
			"  The next bears in %s." % NumberFormatter.format_duration(bears_in) if bears_in != INF else ""]
		_plant.text = "Plant a tree  %s Biomass" % NumberFormatter.format(grove.cost(mass)) if at_nest else "Plant a tree (at your nest)"
		_plant.disabled = not at_nest or not (phase.call(&"can_plant_grove") == true)
	_upgrades.refresh()


func _label(size: int) -> Label:
	var l: = Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	add_child(l)
	return l


func _phase_call(method: StringName) -> void :
	var phase: = get_tree().get_first_node_in_group(&"phase")
	if phase != null:
		phase.call(method)
	refresh()
