class_name Typewriter
extends VBoxContainer







signal finished


@export var max_lines: = 5
@export var text_color: = Color(0.96, 0.97, 0.95)
@export var faint: = Color(0.96, 0.97, 0.95, 0.25)
@export var font_size: = 22

var _queue: Array[Dictionary] = []
var _typing: Label
var _after: = 0.0
var _wait: = 0.0
var _busy: = false


func _ready() -> void :
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 6)




func add_line(text: String, after: float = -1.0) -> void :
	for part in text.split("\n", false):
		_queue.append({"text": part, "after": after})
	_busy = true



func add_call(call: Callable) -> void :
	_queue.append({"call": call})
	_busy = true



func delay(seconds: float) -> void :
	_wait = maxf(_wait, seconds)


func is_typing() -> bool:
	return _typing != null or not _queue.is_empty() or _wait > 0.0



func shown_lines() -> PackedStringArray:
	var out: = PackedStringArray()
	for line: Label in get_children():
		out.append(line.text if line.visible_characters < 0 else line.text.left(line.visible_characters))
	return out


func _process(delta: float) -> void :
	advance(delta)



func advance(delta: float) -> void :
	_wait -= delta
	while _wait <= 0.0:
		if _typing == null:
			if _queue.is_empty():
				_wait = 0.0
				if _busy:
					_busy = false
					finished.emit()
				return
			_next(_queue.pop_front())
			continue
		var shown: = _typing.visible_characters
		if shown < 0 or shown >= _typing.text.length():
			_finish_line()
			continue
		_typing.visible_characters = shown + 1
		_wait += 1.0 / ProtoConsole.TYPE_RATE + ProtoConsole._pause_at(_typing.text, shown)



func hurry() -> void :
	if _typing != null:
		_finish_line()
	_wait = minf(_wait, ProtoConsole.HURRY_PAUSE)



func fade_out(seconds: float = 1.2) -> void :
	_queue.clear()
	_typing = null
	_busy = false
	for line: Label in get_children():
		var t: = line.create_tween()
		t.tween_property(line, "modulate:a", 0.0, seconds)
		t.tween_callback(line.queue_free)


func _finish_line() -> void :
	_typing.visible_characters = -1
	_typing = null
	_wait += _after


func _next(entry: Dictionary) -> void :
	if entry.has("call"):
		(entry["call"] as Callable).call()
		return
	var text: String = entry["text"]
	var after: float = entry["after"]
	_after = after if after >= 0.0 else ProtoConsole.LINE_PAUSE + ProtoConsole.READ_PER_CHAR * text.length()
	var line: = Label.new()
	line.text = text
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	line.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	line.visible_characters = 0
	line.add_theme_font_size_override("font_size", font_size)
	line.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.55))
	line.add_theme_constant_override("outline_size", 6)
	add_child(line)
	_typing = line
	while get_child_count() > max_lines:
		var old: = get_child(0)
		remove_child(old)
		old.queue_free()
	var n: = get_child_count()
	for i in n:
		(get_child(i) as Label).add_theme_color_override("font_color", 
			text_color.lerp(faint, float(n - 1 - i) / float(max_lines)))
