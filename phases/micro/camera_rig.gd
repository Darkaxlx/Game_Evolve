class_name CameraRig
extends Node3D




const MIN_ZOOM: = 0.6
const MAX_ZOOM: = 1.6
const ZOOM_STEP: = 1.1


const NEAR_DISTANCES: = 0.002
const FAR_DISTANCES: = 4.0

@export var pitch_degrees: = 60.0
@export var follow_sharpness: = 6.0
@export var zoom_sharpness: = 4.0

var target: Node3D



var ground: Callable
var camera: Camera3D

var base_distance: = 7.0

var near_plane: = 0.05
var far_plane: = 4000.0
var zoom: = 1.0

var max_zoom: = MAX_ZOOM:
	set(value):
		max_zoom = maxf(value, MIN_ZOOM)
		zoom = minf(zoom, max_zoom)
var _last_gesture: = ""

var input_enabled: = true

var transition_mult: = 1.0

var growth_mult: = 1.0
var _distance: = 7.0
var _shake: = 0.0
var _transition_tween: Tween
var _growth_tween: Tween


func _ready() -> void :
	camera = Camera3D.new()
	camera.fov = 50.0
	camera.near = near_plane
	camera.far = far_plane
	add_child(camera)
	camera.make_current()


func _unhandled_input(event: InputEvent) -> void :
	if not input_enabled:
		return


	if event is InputEventMouseButton and get_viewport().gui_get_hovered_control() != null:
		return
	if event.is_action_pressed("zoom_in"):
		zoom = clampf(zoom / ZOOM_STEP, MIN_ZOOM, max_zoom)
	elif event.is_action_pressed("zoom_out"):
		zoom = clampf(zoom * ZOOM_STEP, MIN_ZOOM, max_zoom)


	elif event is InputEventGesture:
		var key: = "%d:%s" % [Engine.get_process_frames(), event.as_text()]
		if key == _last_gesture:
			return
		_last_gesture = key
		if event is InputEventPanGesture and get_viewport().gui_get_hovered_control() == null:
			zoom = clampf(zoom * pow(1.04, (event as InputEventPanGesture).delta.y), MIN_ZOOM, max_zoom)
		elif event is InputEventMagnifyGesture and (event as InputEventMagnifyGesture).factor > 0.0:
			zoom = clampf(zoom / (event as InputEventMagnifyGesture).factor, MIN_ZOOM, max_zoom)



func snap() -> void :
	if target != null:
		global_position = _focus()
	_distance = base_distance * zoom
	_place_camera()


func current_distance() -> float:
	return _distance * growth_mult




func play_growth(from_base: float, duration: float = 1.8) -> void :
	_distance = base_distance * zoom
	growth_mult = clampf(from_base / maxf(base_distance, 1e-06), 0.05, 1.0)
	if _growth_tween != null:
		_growth_tween.kill()
	_growth_tween = create_tween()
	_growth_tween.tween_property(self, "growth_mult", 1.0, duration)\
	.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if not Settings.reduced_motion:
		play_zoom_out(1.25, duration * 1.4)



func play_zoom_out(peak: float = 2.2, duration: float = 2.6) -> void :
	if _transition_tween != null:
		_transition_tween.kill()
	_transition_tween = create_tween()
	_transition_tween.tween_property(self, "transition_mult", peak, duration * 0.35)\
	.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_transition_tween.tween_interval(duration * 0.2)
	_transition_tween.tween_property(self, "transition_mult", 1.0, duration * 0.45)\
	.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)



func shake(amount: float) -> void :
	if Settings.reduced_motion:
		return
	_shake = minf(_shake + amount, 1.0)


func _process(delta: float) -> void :
	if target != null:
		global_position = global_position.lerp(_focus(), 1.0 - exp( - follow_sharpness * delta))
	_distance = lerpf(_distance, base_distance * zoom, 1.0 - exp( - zoom_sharpness * delta))
	_shake = maxf(_shake - delta * 3.0, 0.0)
	_place_camera()


func _focus() -> Vector3:
	var p: = target.global_position
	if ground.is_valid():
		p.y = float(ground.call(Vector2(p.x, p.z)))
	return p


func _place_camera() -> void :
	var p: = deg_to_rad(pitch_degrees)
	var dist: = _distance * transition_mult * growth_mult
	camera.near = maxf(near_plane, dist * NEAR_DISTANCES)
	camera.far = maxf(far_plane, dist * FAR_DISTANCES)
	camera.position = Vector3(0.0, sin(p), cos(p)) * dist
	if ground.is_valid() and is_inside_tree():

		var at: = camera.global_position
		var toward: = at.lerp(global_position, 0.25)
		var floor_y: = maxf(float(ground.call(Vector2(at.x, at.z))), float(ground.call(Vector2(toward.x, toward.z)))) + dist * 0.1
		if at.y < floor_y:
			camera.global_position = Vector3(at.x, floor_y, at.z)
	camera.look_at(global_position, Vector3.UP)
	if _shake > 0.0:
		var jitter: = _shake * _shake * dist * 0.01
		camera.position += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0.0) * jitter
