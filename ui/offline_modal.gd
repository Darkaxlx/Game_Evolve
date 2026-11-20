class_name OfflineModal
extends CenterContainer


const SOURCE_NAMES: = {
	&"gen:chloroplast": "Chloroplasts", 
	&"gen:nucleus": "Nucleus", 
	&"colony": "Colony", 
	&"instinct": "Instinct", 
	&"cells": "Your cells", 
	&"brood": "Your brood", 
	&"allies": "Allied nests", 
}




static func source_name(id: StringName) -> String:
	if SOURCE_NAMES.has(id):
		return SOURCE_NAMES[id]
	var text: = String(id)
	for pair in [["mutation:", &"MutationDef"], ["gen:", &"PartDef"], ["upgrade:", &"UpgradeDef"]]:
		if text.begins_with(pair[0]):
			var def: = ContentDB.get_def(pair[1], StringName(text.trim_prefix(pair[0])))
			if def != null:
				return def.get_title()
	return text


func setup(report: Dictionary) -> void :
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var panel: = PanelContainer.new()
	panel.custom_minimum_size = Vector2(380, 0)
	add_child(panel)
	var box: = VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)

	var title: = Label.new()
	title.text = "While you were away"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", UiTheme.ACCENT)
	box.add_child(title)

	var elapsed: = float(report.get("elapsed", 0.0))
	var away: = Label.new()
	away.text = "You were gone for %s." % NumberFormatter.format_duration(float(report.get("raw_elapsed", elapsed)))
	if report.get("capped", false) == true:
		away.text += "\nProgress was capped at %s." % NumberFormatter.format_duration(elapsed)
	away.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	box.add_child(away)

	var by_source: Dictionary = report.get("by_source", {})
	for source_id in by_source:
		var gains: Dictionary = by_source[source_id]
		for res_id in gains:
			var line: = Label.new()
			var res: ResourceDef = ContentDB.get_def(&"ResourceDef", res_id) as ResourceDef
			var res_name: = res.get_title() if res != null else String(res_id)
			line.text = "%s: +%s %s" % [source_name(source_id), NumberFormatter.format(float(gains[res_id])), res_name]
			box.add_child(line)

	var collect: = Button.new()
	collect.text = "Collect"
	collect.focus_mode = Control.FOCUS_NONE
	collect.custom_minimum_size = Vector2(0, 44)
	collect.pressed.connect(queue_free)
	box.add_child(collect)
