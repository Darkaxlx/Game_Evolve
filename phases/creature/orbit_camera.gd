class_name OrbitCamera
extends CameraRig







const TURN_PER_PIXEL: = 0.006

const TILT_PER_PIXEL: = 0.25

const RETURN_SHARPNESS: = 1.6

var default_pitch: = 45.0
var pitch_min: = 20.0
var pitch_max: = 70.0
var idle_return: = 6.0
var _dragging: = false
var _idle: = 0.0


func _ready() -> void :
	super._ready()
	pitch_degrees = default_pitch


func _unhandled_input(event: InputEvent) -> void :
	super._unhandled_input(event)
	if not input_enabled:
		return
	var button: = event as InputEventMouseButton
	if button != null:
		if button.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = button.pressed
		_idle = 0.0
		return
	var motion: = event as InputEventMouseMotion
	if motion != null and _dragging:
		rotation.y -= motion.relative.x * TURN_PER_PIXEL
		pitch_degrees = clampf(pitch_degrees + motion.relative.y * TILT_PER_PIXEL, pitch_min, pitch_max)
		_idle = 0.0


func _input(event: InputEvent) -> void :

	var button: = event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_RIGHT and not button.pressed:
		_dragging = false


func _process(delta: float) -> void :
	super._process(delta)
	if _dragging or _moving():
		_idle = 0.0
		return
	_idle += delta
	if _idle >= idle_return and input_enabled:
		var k: = 1.0 - exp( - RETURN_SHARPNESS * delta)
		rotation.y = lerp_angle(rotation.y, 0.0, k)
		pitch_degrees = lerpf(pitch_degrees, default_pitch, k)



func idle_seconds() -> float:
	return _idle



func orbit(yaw: float, pitch: float) -> void :
	rotation.y += yaw
	pitch_degrees = clampf(pitch, pitch_min, pitch_max)
	_idle = 0.0


func _moving() -> bool:
	return Input.get_vector("move_left", "move_right", "move_up", "move_down") != Vector2.ZERO\
	or Input.is_action_pressed("move_to_pointer")
