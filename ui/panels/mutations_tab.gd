class_name MutationsTab
extends VBoxContainer



var _choose: Button
var _header: Label
var _list: VBoxContainer
var _shown: = -1


func _ready() -> void :
	add_theme_constant_override("separation", 10)
	_choose = Button.new()
	_choose.focus_mode = Control.FOCUS_NONE
	_choose.custom_minimum_size = Vector2(0, 40)
	_choose.add_theme_color_override("font_color", UiTheme.DNA)
	_choose.pressed.connect( func() -> void :
		var hud: = get_tree().get_first_node_in_group(&"hud")
		if hud != null and hud.has_method(&"open_mutations"):
			hud.call(&"open_mutations"))
	add_child(_choose)
	_header = Label.new()
	_header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_header.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	_header.add_theme_font_size_override("font_size", 13)
	add_child(_header)
	var scroll: = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)
	EventBus.mutation_chosen.connect( func(_id: StringName) -> void : _rebuild())
	_rebuild()


func refresh() -> void :
	var waiting: = Mutations.pending_count()
	_choose.visible = waiting > 0
	_choose.text = "Choose a Mutation  (%d waiting)" % waiting
	if Mutations.owned().size() != _shown:
		_rebuild()


func _rebuild() -> void :
	for child in _list.get_children():
		child.queue_free()
	var owned: = Mutations.owned()
	_shown = owned.size()
	_header.text = "Traits you've chosen this stage. More come as you grow."\
	if not owned.is_empty() else "No Mutations yet. They come as you grow: pick one of three each time."
	for id in owned:
		var def: = Mutations.get_def(id)
		if def != null:
			_list.add_child(_row(def))
	refresh()


func _row(def: MutationDef) -> Control:
	var panel: = PanelContainer.new()
	var box: = VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	panel.add_child(box)
	var top: = HBoxContainer.new()
	box.add_child(top)
	var title: = Label.new()
	title.text = def.get_title()
	title.add_theme_font_size_override("font_size", 17)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var kind: = Label.new()
	kind.text = MutationDef.kind_label(def.kind)
	kind.add_theme_color_override("font_color", def.color)
	kind.add_theme_font_size_override("font_size", 12)
	top.add_child(kind)
	var desc: = Label.new()
	desc.text = def.get_description()
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	desc.add_theme_font_size_override("font_size", 13)
	box.add_child(desc)
	return panel
