class_name SpeciesTab
extends VBoxContainer




var _summary: Label
var _list: VBoxContainer


func _ready() -> void :
	add_theme_constant_override("separation", 10)
	_summary = Label.new()
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_summary)
	var scroll: = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 12)
	scroll.add_child(_list)


func refresh() -> void :
	var phase: = get_tree().get_first_node_in_group(&"phase")
	var nests: NestSites = phase.get(&"nests") if phase != null else null
	if nests == null:
		return
	_summary.text = "Answer a nest's displays (keys 1–4) to befriend it: allied nests share their food (%s now). Raid one and defeat its members for DNA and Egg Clutches. Three nests decide a species' fate." %\
	NumberFormatter.format_rate(float(phase.call(&"ally_rate")))
	for child in _list.get_children():
		child.queue_free()
	for species in nests.seen_species():
		var entry: = VBoxContainer.new()
		entry.add_theme_constant_override("separation", 2)
		_list.add_child(entry)
		var title: = Label.new()
		var allied: = nests.count(species, "allied")
		var raided: = nests.count(species, "raided")
		var fate: = ""
		if nests.is_extinct(species):
			fate = "  ·  extinct"
		elif nests.is_allied_species(species):
			fate = "  ·  allied"
		title.text = species.get_title() + fate
		title.add_theme_color_override("font_color", UiTheme.ACCENT)
		entry.add_child(title)
		var faves: = PackedStringArray()
		for d in NestSites.DISPLAYS:
			if species.liking(d) >= SocialBar.FAVORITE:
				faves.append(String(SocialBar.TITLES[d]).to_lower())
		var lines: = PackedStringArray()
		lines.append("Nests allied %d of %d  ·  raided %d of %d" % [allied, NestSites.NESTS_FOR_FATE, raided, NestSites.NESTS_FOR_FATE])
		if not faves.is_empty():
			lines.append("Loves to see you %s." % " or ".join(faves))
		if nests.is_extinct(species) and not species.trophy_text.is_empty():
			lines.append("Trophy: %s" % species.trophy_text)
		var body: = Label.new()
		body.text = "\n".join(lines)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_theme_font_size_override("font_size", 14)
		body.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
		entry.add_child(body)
