class_name PartRow
extends PanelContainer



signal unlock_pressed(id: StringName)
signal place_pressed(id: StringName)
signal level_pressed(id: StringName)

const SOCKET_NAMES: = {&"front": "front", &"side": "side", &"rear": "rear", &"internal": "inside", &"top": "back"}

var def: PartDef
var _title: Label
var _level: Label
var _effects: Label
var _where: Label
var _main: Button
var _level_button: Button
var _new_tag: Label


func setup(part: PartDef) -> void :
	def = part
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	var info: = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	row.add_child(info)

	var header: = HBoxContainer.new()
	info.add_child(header)
	var swatch: = ColorRect.new()
	swatch.color = part.color
	swatch.custom_minimum_size = Vector2(10, 10)
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(swatch)
	_title = Label.new()
	_title.text = " " + part.get_title()
	_title.add_theme_font_size_override("font_size", 17)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title)
	_new_tag = UiTheme.new_tag()
	header.add_child(_new_tag)
	_level = Label.new()
	_level.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	_level.add_theme_font_size_override("font_size", 13)
	header.add_child(_level)

	var desc: = Label.new()
	desc.text = part.get_description()
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	desc.add_theme_font_size_override("font_size", 13)
	info.add_child(desc)
	_effects = Label.new()
	_effects.text = _effect_text(part)
	_effects.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_effects.add_theme_color_override("font_color", UiTheme.ACCENT)
	_effects.add_theme_font_size_override("font_size", 13)
	info.add_child(_effects)
	_where = Label.new()
	_where.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	_where.add_theme_font_size_override("font_size", 12)
	info.add_child(_where)

	var buttons: = VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 6)
	row.add_child(buttons)
	_main = _button(buttons)
	_main.pressed.connect( func() -> void :
		if Evolution.loadout.is_unlocked(def.id):
			place_pressed.emit(def.id)
		else:
			unlock_pressed.emit(def.id))
	_level_button = _button(buttons)
	_level_button.pressed.connect( func() -> void : level_pressed.emit(def.id))



func refresh(selected_socket: StringName) -> void :
	_new_tag.visible = Unlocks.is_new(new_key())
	var loadout: = Evolution.loadout
	var unlocked: = loadout.is_unlocked(def.id)
	var level: = loadout.level_of(def.id)
	var placed: = Evolution.count_placed(def.id)
	var tags: PackedStringArray = []
	for tag in def.socket_tags:
		tags.append(SOCKET_NAMES.get(tag, String(tag)))
	_where.text = "Fits: %s%s" % [", ".join(tags), ("   ·   placed ×%d" % placed) if placed > 0 else ""]
	if not unlocked:
		_level.text = ""
		_main.text = "Unlock\n%s DNA" % NumberFormatter.format(def.unlock_cost)
		_main.disabled = not Evolution.can_unlock(def.id)
		_level_button.visible = false
		return
	_level.text = "Lv %d/%d" % [level, Evolution.max_level_of(def)]
	var available: = Evolution.available_sockets()
	if selected_socket != &"":
		_main.text = "Place"
		_main.disabled = not def.fits(loadout.tag_of(selected_socket)) or loadout.part_at(selected_socket) == def.id
	else:
		_main.text = "Place"
		_main.disabled = loadout.first_free_socket(def, available) == &""
	_level_button.visible = true
	if level >= Evolution.max_level_of(def):
		_level_button.text = "MAX"
		_level_button.disabled = true
	else:
		_level_button.text = "Level up\n%s DNA" % NumberFormatter.format(Evolution.level_up_cost(def.id))
		_level_button.disabled = not Evolution.can_level_up(def.id)



func new_key() -> StringName:
	return StringName("part:" + String(def.id))


func _button(parent: Control) -> Button:
	var b: = Button.new()
	b.custom_minimum_size = Vector2(104, 46)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 14)
	parent.add_child(b)
	return b


static func _effect_text(part: PartDef) -> String:
	var parts: PackedStringArray = []
	for e in part.effects:
		if e is StatModifierEffect:
			var m: = e as StatModifierEffect
			var stat: = ContentDB.get_def(&"StatDef", m.stat)
			parts.append("%s %s" % [m.format_total(1), stat.get_title() if stat != null else String(m.stat)])
		elif e != null:
			parts.append(e.format_total(1))
	if part.ability != &"":
		parts.append("Ability: %s" % String(part.ability).capitalize())
	var text: = ", ".join(parts)

	var each: PackedStringArray = []
	for e in part.per_level_effects:
		if e is StatModifierEffect:
			var m: = e as StatModifierEffect
			var stat: = ContentDB.get_def(&"StatDef", m.stat)
			each.append("%s %s" % [m.format_total(1), stat.get_title() if stat != null else String(m.stat)])
		elif e != null:
			each.append(e.format_total(1))
	if not each.is_empty():
		text += "\nEach level: " + ", ".join(each)
	return text
