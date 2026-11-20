class_name VisionFilter
extends CanvasLayer











const SHADER: = preload("res://phases/micro/shaders/vision.gdshader")
const TEXTURE_SHADER: = preload("res://phases/micro/shaders/vision_texture.gdshader")
const MAX_LEVEL: = 5
const EASE_TIME: = 3.0


const LEVELS: = [
	[1.0 / 30.0, 2.0, 0.0, 0.0, 2.4, 0.06, 1.0, 1.0], 
	[1.0 / 30.0, 2.0, 0.0, 0.0, 2.4, 0.06, 1.0, 0.0], 
	[1.0 / 64.0, 4.0, 0.0, 0.0, 1.7, 0.05, 0.7, 0.0], 
	[1.0 / 130.0, 10.0, 0.0, 0.0, 1.3, 0.04, 0.35, 0.0], 
	[1.0 / 260.0, 0.0, 5.0, 0.75, 1.1, 0.02, 0.35, 0.0], 
	[1.0 / 720.0, 0.0, 0.0, 1.0, 1.0, 0.0, 0.0, 0.0], 
]


var shown: = 0.0


var eases_down: = false
var _rect: ColorRect
var _material: ShaderMaterial
var _tween: Tween


func _ready() -> void :
	layer = 0
	add_to_group(&"vision")
	_rect = ColorRect.new()
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_rect.material = _material
	add_child(_rect)
	shown = level()
	_apply()
	EventBus.stat_changed.connect(_on_stat_changed)
	get_viewport().size_changed.connect(_apply)



static func level() -> float:
	return clampf(floorf(Stats.get_value(&"vision")), 0.0, MAX_LEVEL)


func _on_stat_changed(stat: StringName, _value: float) -> void :
	if stat != &"vision":
		return
	var target: = level()
	if is_equal_approx(target, shown):
		return
	if _tween != null:
		_tween.kill()
	if target < shown and not eases_down:
		shown = target
		_apply()
		return
	_tween = create_tween()
	_tween.tween_method(_set_shown, shown, target, EASE_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _set_shown(v: float) -> void :
	shown = v
	_apply()


func _apply() -> void :
	if _material == null:
		return
	_rect.visible = shown < MAX_LEVEL - 0.001
	if _rect.visible:
		set_params(_material, shown, get_viewport().get_visible_rect().size.y)




static func texture_material() -> ShaderMaterial:
	var m: = ShaderMaterial.new()
	m.shader = TEXTURE_SHADER
	return m




static func set_params(material: ShaderMaterial, level: float, height: float) -> void :
	var i: = clampi(int(floorf(level)), 0, MAX_LEVEL - 1)
	var t: = clampf(level - i, 0.0, 1.0)
	var a: Array = LEVELS[i]
	var b: Array = LEVELS[i + 1]

	var block: = exp(lerpf(log(float(a[0])), log(float(b[0])), t)) * maxf(height, 1.0)
	material.set_shader_parameter(&"block", maxf(block, 1.0))
	material.set_shader_parameter(&"shades", a[1] if t < 0.5 else b[1])
	material.set_shader_parameter(&"color_steps", a[2] if t < 0.5 else b[2])
	material.set_shader_parameter(&"saturation", lerpf(a[3], b[3], t))
	material.set_shader_parameter(&"contrast", lerpf(a[4], b[4], t))
	material.set_shader_parameter(&"brightness", lerpf(a[5], b[5], t))
	material.set_shader_parameter(&"dither", lerpf(a[6], b[6], t))
	material.set_shader_parameter(&"blackout", lerpf(a[7], b[7], t))

	material.set_shader_parameter(&"strength", 1.0 if i < MAX_LEVEL - 1 else 1.0 - t)
