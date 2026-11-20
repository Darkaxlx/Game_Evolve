class_name ColonyTab
extends VBoxContainer






const INTRO_CELLS: = "Daughter cells forage alongside you. Each one earns Biomass every second, even while you're away."
const INTRO_TISSUES: = "Your daughter cells have become your body's tissues. Each one still earns Biomass every second, even while you're away; grow more as you grow."
const INTRO_SCHOOL: = "Your tissues keep earning. Now spawn a school: each fry swims with you, forages and joins your fights, and earns Biomass every second, even while you're away."

var _intro: Label
var _summary: Label
var _rate: Label
var _bud: Button
var _list: VBoxContainer
var _scroll: ScrollContainer
var _upgrades: UpgradeListTab
var _shown: = -1


func _ready() -> void :
	add_theme_constant_override("separation", 10)
	var intro: = Label.new()
	_intro = intro
	intro.text = INTRO_CELLS
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	intro.add_theme_font_size_override("font_size", 13)
	add_child(intro)
	_summary = Label.new()
	_summary.add_theme_font_size_override("font_size", 18)
	add_child(_summary)
	_rate = Label.new()
	_rate.add_theme_color_override("font_color", UiTheme.BIOMASS)
	add_child(_rate)
	_bud = Button.new()
	_bud.custom_minimum_size = Vector2(0, 52)
	_bud.focus_mode = Control.FOCUS_NONE
	_bud.pressed.connect( func() -> void : EventBus.bud_requested.emit())
	add_child(_bud)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	_scroll.add_child(_list)
	_upgrades = UpgradeListTab.new()
	_upgrades.category = &"tissue"
	_upgrades.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_upgrades.visible = false
	add_child(_upgrades)


func refresh() -> void :
	var count: = int(GameState.get_phase_value(&"colony_size"))
	var cap: = int(GameState.get_phase_value(&"colony_cap"))
	var total: = GameState.get_phase_value(&"colony_rate")
	var each: = total / count if count > 0 else 0.0
	var cost: = GameState.get_phase_value(&"bud_cost")
	var tissues: = GameState.get_phase_value(&"colony_tissues") >= 1.0
	var school: = GameState.get_phase_value(&"colony_school") >= 1.0
	var fry: = int(GameState.get_phase_value(&"school_size"))
	_intro.text = INTRO_SCHOOL if school else (INTRO_TISSUES if tissues else INTRO_CELLS)
	_scroll.visible = not tissues
	_upgrades.visible = tissues
	if tissues:
		_upgrades.refresh()
	if school:
		_summary.text = "School: %d / %d    Tissues: %d" % [fry, cap, count - fry]
		_rate.text = "Tissue and school income: %s" % NumberFormatter.format_rate(total)
	else:
		_summary.text = ("Tissues: %d / %d" if tissues else "Daughter cells: %d / %d") % [count, cap]
		_rate.text = ("Tissue income: %s" if tissues else "Colony income: %s") % NumberFormatter.format_rate(total)
	if (fry if school else count) >= cap:
		_bud.text = "School full: raise the cap with Budding" if school\
		else ("All grown: raise the cap with Budding" if tissues else "Colony full: raise the cap with Budding")
		_bud.disabled = true
	else:
		_bud.text = ("Spawn a fry\n%s Biomass" if school else ("Grow a tissue\n%s Biomass" if tissues else "Bud a daughter cell\n%s Biomass"))\
		%NumberFormatter.format(cost)
		_bud.disabled = not Economy.can_afford({&"biomass": cost})
	if count != _shown:
		_shown = count
		for child in _list.get_children():
			child.queue_free()
		for i in count:
			var row: = Label.new()
			row.add_theme_font_size_override("font_size", 14)
			_list.add_child(row)
	for i in _list.get_child_count():
		(_list.get_child(i) as Label).text = ("Tissue %d    %s" if tissues else "Daughter %d    %s") % [i + 1, NumberFormatter.format_rate(each)]



func has_new() -> bool:
	return _upgrades != null and GameState.get_phase_value(&"colony_tissues") >= 1.0 and _upgrades.has_new()
