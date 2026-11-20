class_name UpgradeRow
extends PanelContainer


signal buy_pressed(id: StringName)

var def: UpgradeDef
var _title: Label
var _level: Label
var _desc: Label
var _change: Label
var _button: Button
var _new_tag: Label


func setup(upgrade: UpgradeDef) -> void :
	def = upgrade
	mouse_filter = Control.MOUSE_FILTER_PASS
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)

	var info: = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.custom_minimum_size = Vector2(150, 0)
	info.add_theme_constant_override("separation", 2)
	row.add_child(info)

	var header: = HBoxContainer.new()
	info.add_child(header)
	_title = Label.new()
	_title.text = def.get_title()
	_title.add_theme_font_size_override("font_size", 17)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title)
	_level = Label.new()
	_level.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	_level.add_theme_font_size_override("font_size", 14)
	header.add_child(_level)


	_new_tag = UiTheme.new_tag()
	_new_tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	info.add_child(_new_tag)

	_desc = Label.new()
	_desc.text = def.get_description()
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	_desc.add_theme_font_size_override("font_size", 13)
	info.add_child(_desc)

	_change = Label.new()
	_change.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_change.add_theme_color_override("font_color", UiTheme.ACCENT)
	_change.add_theme_font_size_override("font_size", 14)
	info.add_child(_change)

	_button = Button.new()
	_button.custom_minimum_size = Vector2(96, 52)
	_button.focus_mode = Control.FOCUS_NONE
	_button.pressed.connect( func() -> void :
		Unlocks.mark_seen(Unlocks.upgrade_key(def.id))
		buy_pressed.emit(def.id))
	row.add_child(_button)



func is_new() -> bool:
	return Unlocks.is_new(Unlocks.upgrade_key(def.id))



func _process_rate() -> float:
	for e in def.effects:
		if e is GeneratorEffect:
			var g: = e as GeneratorEffect
			var stat_value: = Stats.get_value(g.mult_stat) if g.mult_stat != &"" else 1.0
			return g.rate(GameState.get_phase_value(&"size"), 1, 1.0, stat_value)
	return -1.0



func refresh(mode: int) -> void :
	_new_tag.visible = is_new()
	var level: = Upgrades.get_level(def.id)
	_level.text = "Lv %d" % level if def.max_level < 0 else "Lv %d/%d" % [level, def.max_level]
	_change.text = def.describe_change(level)
	var each: = _process_rate()
	if each >= 0.0:

		_level.text = "×%d" % level
		_change.text = "+%s/s each · +%s/s in all" % [NumberFormatter.format(each), NumberFormatter.format(each * level)]


		if each > 0.0 and not def.is_maxed(level):
			_change.text += "\nThe next one pays for itself in %s" % NumberFormatter.format_duration(
				Upgrades.cost_of(def.id, 1) / each)
	elif def.max_level == 1:
		_level.text = "Done" if level >= 1 else ""
	if def.is_maxed(level):
		_button.text = "MAX"
		_button.disabled = true
		return
	var count: = Upgrades.purchase_count(def.id, mode)
	var cost: = NumberFormatter.format(Upgrades.cost_of(def.id, count))
	if def.cost_resource != &"biomass":
		cost += " " + String(def.cost_resource).to_upper()
	_button.text = cost if count <= 1 else "%s\n×%d" % [cost, count]
	_button.disabled = not Upgrades.can_buy(def.id, count)
