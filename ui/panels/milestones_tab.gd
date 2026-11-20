class_name MilestonesTab
extends VBoxContainer


const SHOWN: = 3
const TEASED: = 2

var _header: Label
var _list: VBoxContainer


func _ready() -> void :
	add_theme_constant_override("separation", 10)
	_header = Label.new()
	_header.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	add_child(_header)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	add_child(_list)
	EventBus.milestone_completed.connect( func(_id: StringName) -> void : rebuild())
	rebuild()


func rebuild() -> void :
	for child in _list.get_children():
		child.queue_free()
	var tracker: = Unlocks.milestones
	_header.text = "Completed %d / %d" % [tracker.completed_count(), tracker.defs.size()]
	var upcoming: = tracker.upcoming(SHOWN + TEASED)
	for i in upcoming.size():
		var m: = upcoming[i]
		var secret: = i >= SHOWN or (m.hidden_until != null and not m.hidden_until.is_met(Unlocks.ctx))
		_list.add_child(_teaser() if secret else _row(m))
	if upcoming.is_empty():
		var done: = Label.new()
		done.text = "Every milestone complete. For now…"
		_list.add_child(done)



func refresh() -> void :
	if not is_visible_in_tree():
		return
	for row in _list.get_children():
		if row.has_meta(&"milestone"):
			var m: MilestoneDef = row.get_meta(&"milestone")
			var bar: ProgressBar = row.get_meta(&"bar")
			bar.value = m.condition.progress(Unlocks.ctx) if m.condition != null else 1.0


func _row(m: MilestoneDef) -> Control:
	var panel: = PanelContainer.new()
	var box: = VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	var title: = Label.new()
	title.text = m.get_title()
	title.add_theme_font_size_override("font_size", 17)
	box.add_child(title)
	var desc: = Label.new()
	desc.text = m.get_description()
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	desc.add_theme_font_size_override("font_size", 13)
	box.add_child(desc)
	var bar: = ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 8)
	bar.value = m.condition.progress(Unlocks.ctx) if m.condition != null else 1.0
	box.add_child(bar)
	var reward: = m.reward_text()
	if not reward.is_empty():
		var reward_label: = Label.new()
		reward_label.text = "Reward: " + reward
		reward_label.add_theme_color_override("font_color", UiTheme.ACCENT)
		reward_label.add_theme_font_size_override("font_size", 13)
		box.add_child(reward_label)
	panel.set_meta(&"milestone", m)
	panel.set_meta(&"bar", bar)
	return panel


func _teaser() -> Control:
	var panel: = PanelContainer.new()
	panel.modulate.a = 0.55
	var label: = Label.new()
	label.text = "???"
	label.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	panel.add_child(label)
	return panel
