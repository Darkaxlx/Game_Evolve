class_name PlayerBrain
extends Brain




signal walk_ended(arrived: bool)


var enabled: = false

var senseless: = false
var camera: Camera3D


var camera_relative: = false

var last_intent: = Vector2.ZERO
var _pointer_held: = false
var _last_input_msec: = 0

var walk_to: Node3D
var walk_arrive: = 1.0

const WALK_STUCK: = 5.0
var _walk_best: = INF
var _walk_since: = 0.0



var settle_point: = Vector2.INF
var settle_face: = Vector2.INF

const SETTLE_PACE: = 0.6


func _ready() -> void :

	enabled = GameState.session_started
	EventBus.game_started.connect( func() -> void : enabled = true)



func seconds_since_input() -> float:
	return (Time.get_ticks_msec() - _last_input_msec) / 1000.0




func note_input() -> void :
	_last_input_msec = Time.get_ticks_msec()



func is_steering() -> bool:
	return _pointer_held


func _unhandled_input(event: InputEvent) -> void :

	if event.is_action_pressed("move_to_pointer"):
		_pointer_held = true


func _input(event: InputEvent) -> void :
	if event.is_action_released("move_to_pointer"):
		_pointer_held = false


func get_move_intent(body: Organism, _delta: float) -> Vector2:
	if not enabled or senseless:
		return Vector2.ZERO
	var dir: = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if dir != Vector2.ZERO:
		_last_input_msec = Time.get_ticks_msec()
		if camera_relative and camera != null:
			dir = _from_camera(dir)
		last_intent = dir.normalized()
		walk_to = null
		return dir
	if _pointer_held and camera != null:
		var mouse: = camera.get_viewport().get_mouse_position()


		var level: = body.body.global_position.y if body.body != null else body.global_position.y
		var hit: Variant = Plane(Vector3.UP, level).intersects_ray(
			camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
		if hit != null:
			_last_input_msec = Time.get_ticks_msec()
			walk_to = null
			var target: = Vector2((hit as Vector3).x, (hit as Vector3).z)
			var to: = target - body.plane_position()
			var dist: = to.length()
			if dist < body.radius * 0.3:
				return Vector2.ZERO
			last_intent = to / dist
			return to / dist * clampf(dist / (body.radius * 3.0), 0.0, 1.0)
	if is_instance_valid(walk_to):
		return _walk(body, _delta)
	walk_to = null
	return Vector2.ZERO




func settle_intent(body: Organism) -> Vector2:
	if not enabled or senseless or settle_point == Vector2.INF:
		return Vector2.ZERO
	var to: = settle_point - body.plane_position()
	if to.length() < body.radius * 0.2:
		if settle_face != Vector2.INF:
			body.look_point = settle_face
		return Vector2.ZERO
	return body.arrive_intent(to) * SETTLE_PACE



func start_walk(target: Node3D, arrive: float) -> void :
	walk_to = target
	walk_arrive = arrive
	_walk_best = INF
	_walk_since = 0.0


func _walk(body: Organism, delta: float) -> Vector2:
	var to: = Vector2(walk_to.global_position.x, walk_to.global_position.z) - body.plane_position()
	var dist: = to.length()
	if dist <= walk_arrive:
		walk_to = null
		walk_ended.emit(true)
		return Vector2.ZERO
	if dist < _walk_best - body.radius * 0.5:
		_walk_best = dist
		_walk_since = 0.0
	else:
		_walk_since += delta
		if _walk_since > WALK_STUCK:
			walk_to = null
			walk_ended.emit(false)
			return Vector2.ZERO

	_last_input_msec = Time.get_ticks_msec()
	last_intent = to / dist
	return last_intent



func _from_camera(dir: Vector2) -> Vector2:
	var look: = - camera.global_basis.z
	var forward: = Vector2(look.x, look.z)
	if forward.length() < 0.01:
		return dir
	forward = forward.normalized()
	var right: = Vector2( - forward.y, forward.x)
	return right * dir.x - forward * dir.y
