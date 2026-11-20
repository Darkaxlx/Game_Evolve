class_name UpgradeListTab
extends VBoxContainer





const BUY_MODES: = [1, 10, -1]

const SEEN_AFTER_MS: = 4000


var category: StringName = &"adaptation"


var sections: Array = []
var _buy_mode: = 1
var _hide_maxed: Button
var _rows: Array[UpgradeRow] = []
var _headers: Dictionary = {}
var _shown_at: Dictionary = {}


func _ready() -> void :
	add_theme_constant_override("separation", 10)
	var modes: = HBoxContainer.new()
	modes.add_theme_constant_override("separation", 6)
	add_child(modes)
	var group: = ButtonGroup.new()
	for mode: int in BUY_MODES:
		var b: = Button.new()
		b.text = "Max" if mode < 0 else "×%d" % mode
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = mode == _buy_mode
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect( func() -> void :
			_buy_mode = mode
			refresh())
		modes.add_child(b)
	_hide_maxed = Button.new()
	_hide_maxed.toggle_mode = true
	_hide_maxed.button_pressed = Settings.hide_maxed
	_hide_maxed.focus_mode = Control.FOCUS_NONE
	_hide_maxed.tooltip_text = "Leave out upgrades with nothing left to buy (in every list)"
	_hide_maxed.toggled.connect( func(on: bool) -> void :
		Settings.hide_maxed = on
		Settings.save_settings()
		refresh())
	modes.add_child(_hide_maxed)

	var scroll: = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var list: = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	var groups: Array = sections if not sections.is_empty() else [[category, ""]]
	for group_spec: Array in groups:
		var header: Label = null
		if not String(group_spec[1]).is_empty():
			header = Label.new()
			header.text = group_spec[1]
			header.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
			header.add_theme_font_size_override("font_size", 14)
			header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			list.add_child(header)
		for def: UpgradeDef in ContentDB.active(&"UpgradeDef"):
			if def.category != group_spec[0]:
				continue
			var row: = UpgradeRow.new()
			row.setup(def)
			if header != null:
				_headers[row] = header
			row.buy_pressed.connect( func(id: StringName) -> void :
				Upgrades.buy(id, Upgrades.purchase_count(id, _buy_mode)))
			list.add_child(row)
			_rows.append(row)


func refresh() -> void :
	var now: = Time.get_ticks_msec()
	var headers: = {}
	var maxed: = 0
	for row in _rows:
		row.visible = Upgrades.is_revealed(row.def.id)
		if row.visible and row.def.is_maxed(Upgrades.get_level(row.def.id)):
			maxed += 1
			row.visible = not Settings.hide_maxed
		var header: Label = _headers.get(row)
		if header != null:
			headers[header] = (headers.get(header, false) == true) or row.visible
		if row.visible and is_visible_in_tree():
			if row.is_new():
				var since: int = _shown_at.get(row.def.id, now)
				_shown_at[row.def.id] = since
				if now - since >= SEEN_AFTER_MS:
					Unlocks.mark_seen(Unlocks.upgrade_key(row.def.id))
			row.refresh(_buy_mode)
	for header: Label in headers:
		header.visible = headers[header]
	_hide_maxed.set_pressed_no_signal(Settings.hide_maxed)
	_hide_maxed.visible = maxed > 0
	_hide_maxed.text = "Hide maxed (%d)" % maxed if Settings.hide_maxed else "Hide maxed"



func has_new() -> bool:
	for row in _rows:
		if row.is_new() and Upgrades.is_revealed(row.def.id):
			return true
	return false
