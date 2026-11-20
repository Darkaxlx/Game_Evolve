class_name ToastStack
extends VBoxContainer


const LIFETIME: = 4.0
const MAX_TOASTS: = 4



var bottom_limit: = INF


func _ready() -> void :
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 8)
	alignment = BoxContainer.ALIGNMENT_BEGIN


func _process(_delta: float) -> void :
	if get_child_count() > 1 and get_global_rect().end.y > bottom_limit:
		var oldest: = get_child(0)
		remove_child(oldest)
		oldest.queue_free()


func show_toast(text: String) -> void :
	while get_child_count() >= MAX_TOASTS:
		var oldest: = get_child(0)
		remove_child(oldest)
		oldest.queue_free()
	var panel: = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label: = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(280, 0)
	panel.add_child(label)
	panel.modulate.a = 0.0
	add_child(panel)
	var tween: = panel.create_tween()
	tween.tween_property(panel, "modulate:a", 1.0, 0.25)
	tween.tween_interval(LIFETIME)
	tween.tween_property(panel, "modulate:a", 0.0, 0.6)
	tween.tween_callback(panel.queue_free)
