class_name UiTheme
extends RefCounted


const BG: = Color(0.02, 0.08, 0.1, 0.86)
const BG_SOLID: = Color(0.02, 0.07, 0.09, 0.97)
const EDGE: = Color(0.35, 0.95, 0.85, 0.35)
const ACCENT: = Color(0.4, 1.0, 0.85)
const TEXT: = Color(0.86, 0.97, 0.95)
const TEXT_DIM: = Color(0.55, 0.72, 0.72)
const BIOMASS: = Color(0.55, 1.0, 0.45)
const DNA: = Color(0.78, 0.55, 1.0)
const HEALTH: = Color(0.4, 1.0, 0.8)


static func build() -> Theme:
	var t: = Theme.new()
	t.default_font_size = 16

	t.set_stylebox("panel", "PanelContainer", _box(BG, EDGE, 10, 12))
	t.set_stylebox("panel", "Panel", _box(BG, EDGE, 10, 12))

	t.set_color("font_color", "Label", TEXT)

	t.set_stylebox("normal", "Button", _box(Color(0.06, 0.22, 0.22, 0.95), Color(0.4, 1.0, 0.85, 0.5), 8, 8))
	t.set_stylebox("hover", "Button", _box(Color(0.09, 0.32, 0.3, 0.98), Color(0.5, 1.0, 0.9, 0.8), 8, 8))
	t.set_stylebox("pressed", "Button", _box(Color(0.12, 0.42, 0.38, 1.0), Color(0.6, 1.0, 0.95, 1.0), 8, 8))
	t.set_stylebox("disabled", "Button", _box(Color(0.04, 0.1, 0.11, 0.9), Color(0.3, 0.5, 0.5, 0.25), 8, 8))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.58, 0.58))

	t.set_stylebox("panel", "TooltipPanel", _box(BG_SOLID, EDGE, 6, 8))
	t.set_color("font_color", "TooltipLabel", TEXT)

	t.set_stylebox("normal", "LineEdit", _box(BG_SOLID, EDGE, 6, 6))
	t.set_stylebox("focus", "LineEdit", _box(BG_SOLID, ACCENT, 6, 6))
	t.set_color("font_color", "LineEdit", TEXT)

	var grabber: = _box(Color(0.35, 0.95, 0.85, 0.45), Color(0, 0, 0, 0), 4, 0)
	t.set_stylebox("grabber", "VScrollBar", grabber)
	t.set_stylebox("grabber_highlight", "VScrollBar", grabber)
	t.set_stylebox("grabber_pressed", "VScrollBar", grabber)
	t.set_stylebox("scroll", "VScrollBar", _box(Color(0, 0, 0, 0.2), Color(0, 0, 0, 0), 4, 0))

	t.set_stylebox("background", "ProgressBar", _box(Color(0.0, 0.0, 0.0, 0.35), Color(0.35, 0.95, 0.85, 0.2), 4, 0))
	t.set_stylebox("fill", "ProgressBar", bar_fill(ACCENT))
	return t



static func new_tag() -> Label:
	var tag: = Label.new()
	tag.text = "NEW"
	tag.visible = false
	tag.add_theme_font_size_override("font_size", 11)
	tag.add_theme_color_override("font_color", BG_SOLID)
	tag.add_theme_stylebox_override("normal", _box(ACCENT, Color(0, 0, 0, 0), 4, 3))
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return tag




static func pulse(c: CanvasItem, tween: Tween, on: bool) -> Tween:
	if not on:
		if tween != null:
			tween.kill()
			c.modulate = Color.WHITE
		return null
	if tween != null and tween.is_valid():
		return tween
	var t: = c.create_tween().set_loops()
	t.tween_property(c, "modulate", Color(2.2, 2.2, 1.9), 0.55).set_trans(Tween.TRANS_SINE)
	t.tween_property(c, "modulate", Color.WHITE, 0.55).set_trans(Tween.TRANS_SINE)
	return t




const SYMBOLS_FONT: = preload("res://ui/fonts/increvolve_symbols.ttf")





static func install_fallback_font() -> void :
	var font: = ThemeDB.fallback_font
	if font == null or font.fallbacks.has(SYMBOLS_FONT):
		return
	var list: = font.fallbacks.duplicate()
	list.append(SYMBOLS_FONT)
	font.fallbacks = list


static func float_text(parent: Control, at: Vector2, text: String, color: Color) -> void :


	var now: = Time.get_ticks_msec()
	if now - int(parent.get_meta(&"float_text_at", -1000)) < 60:
		return
	parent.set_meta(&"float_text_at", now)
	var pop: = Label.new()
	pop.text = text
	pop.add_theme_color_override("font_color", color)
	pop.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	pop.add_theme_constant_override("shadow_offset_y", 1)
	pop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(pop)
	pop.global_position = at + Vector2(randf_range(-12.0, 12.0), 0.0)
	var t: = pop.create_tween().set_parallel()
	t.tween_property(pop, "position:y", pop.position.y - 30.0, 0.8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.tween_property(pop, "modulate:a", 0.0, 0.8).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(pop.queue_free)


static func bar_fill(color: Color) -> StyleBoxFlat:
	var s: = _box(color, Color(0, 0, 0, 0), 4, 0)
	s.content_margin_top = 4.0
	s.content_margin_bottom = 4.0
	return s


static func _box(bg: Color, border: Color, radius: int, margin: int) -> StyleBoxFlat:
	var s: = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1 if border.a > 0.0 else 0)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	s.anti_aliasing = true
	return s
