class_name Organism
extends Node3D








var radius: = 0.5

var size: = 1.0
var hp: = 10.0
var max_hp: = 10.0

var velocity: = Vector2.ZERO
var brain: Brain

var body: Node3D

var stat_source: Callable

var creature: CreatureDef

var shape: BodyShape

var energy: = 1.0

var frozen: = false

var invulnerable_time: = 0.0

var burrowed: = false

var boost: = 1.0
var boost_time: = 0.0


var steer_override: Callable


var look_point: = Vector2.INF


var bounds: Callable

var stagger_time: = 0.0

var attack_cooldown: = 0.0

var health_bar: = false

var poison_dps: = 0.0
var poison_time: = 0.0
var _since_damage: = 999.0
var _circles: = PackedVector3Array()
var _circles_frame: = -1


func set_brain(new_brain: Brain) -> void :
	if brain != null:
		brain.queue_free()
	brain = new_brain
	if brain != null:
		add_child(brain)


func stat(id: StringName) -> float:
	return float(stat_source.call(id)) if stat_source.is_valid() else 0.0


func plane_position() -> Vector2:
	return Vector2(position.x, position.z)


func set_plane_position(p: Vector2) -> void :
	position = Vector3(p.x, 0.0, p.y)
	_circles_frame = -1



func bound_radius() -> float:
	return radius * (shape.bound if shape != null else 1.0)



func world_circles() -> PackedVector3Array:
	var frame: = Engine.get_process_frames()
	if frame != _circles_frame:
		_circles_frame = frame
		var yaw: = body.rotation.y if body != null else 0.0
		_circles = (shape if shape != null else BodyShape.disc()).world(plane_position(), yaw, radius)
	return _circles



func touches(p: Vector2, extra: float = 0.0) -> bool:
	return BodyShape.touches(world_circles(), p, extra)


func is_targetable() -> bool:
	return visible and not frozen and not burrowed and invulnerable_time <= 0.0



func take_damage(amount: float) -> bool:
	if amount <= 0.0 or invulnerable_time > 0.0 or frozen:
		return false
	hp = maxf(hp - amount, 0.0)
	_since_damage = 0.0
	if health_bar and not is_in_group(&"health_bar"):
		add_to_group(&"health_bar")
	return true



func since_damage() -> float:
	return _since_damage



func reset_damage_clock() -> void :
	_since_damage = 999.0
	remove_from_group(&"health_bar")



func apply_knockback(impulse: Vector2, stagger: float = 0.25) -> void :
	velocity += impulse
	stagger_time = maxf(stagger_time, stagger)



func regenerate(delta: float, fraction_per_second: float, delay: float = 3.0) -> void :
	if _since_damage >= delay and hp < max_hp:
		hp = minf(hp + max_hp * fraction_per_second * delta, max_hp)


func _process(delta: float) -> void :
	var dt: = TimeManager.sim_delta(delta)
	_since_damage += dt
	attack_cooldown = maxf(attack_cooldown - dt, 0.0)
	if invulnerable_time > 0.0:
		invulnerable_time = maxf(invulnerable_time - dt, 0.0)
	if boost_time > 0.0:
		boost_time -= dt
		if boost_time <= 0.0:
			boost = 1.0
	if frozen:
		velocity = Vector2.ZERO
		return
	var intent: = Vector2.ZERO
	if steer_override.is_valid():
		intent = steer_override.call(self, dt)
	elif brain != null:
		intent = brain.get_move_intent(self, dt)
	if stagger_time > 0.0:

		stagger_time = maxf(stagger_time - dt, 0.0)
		velocity *= exp( - stat(&"water_drag") * 0.5 * dt)
		_move(dt)
		return
	_steer(intent, dt)
	_move(dt)
	_face(intent, dt)


func _move(dt: float) -> void :
	var from: = Vector2(position.x, position.z)
	var to: = from + velocity * dt
	if bounds.is_valid():
		var allowed: Vector2 = bounds.call(from, to, radius)
		if allowed != to and dt > 0.0:
			velocity = ((allowed - from) / dt).limit_length(velocity.length())
		to = allowed
	position = Vector3(to.x, 0.0, to.y)





func arrive_intent(to: Vector2, brake: = 0.75) -> Vector2:
	var d: = to.length()
	if d < 1e-06:
		return Vector2.ZERO
	var top: = maxf(stat(&"move_speed") * radius * boost, 1e-06)
	var decel: = maxf(stat(&"thrust") * radius * boost * brake, 1e-06)
	return to / d * minf(sqrt(2.0 * decel * d) / top, 1.0)



func facing() -> Vector2:
	var yaw: = body.rotation.y if body != null else 0.0
	return Vector2(sin(yaw), cos(yaw))


func _steer(intent: Vector2, dt: float) -> void :
	var max_speed: = stat(&"move_speed") * radius * boost
	if intent.length_squared() > 0.0025:
		var desired: = intent.limit_length(1.0) * max_speed
		velocity = velocity.move_toward(desired, stat(&"thrust") * radius * boost * dt)
	else:
		velocity *= exp( - stat(&"water_drag") * dt)





func _face(intent: Vector2, dt: float) -> void :
	var look: = look_point
	look_point = Vector2.INF
	if body != null and intent.length_squared() <= 0.0025 and look != Vector2.INF:
		intent = look - plane_position()
	if body == null or intent.length_squared() <= 0.0025:
		return
	var target_yaw: = atan2(intent.x, intent.y)
	body.rotation.y = rotate_toward(body.rotation.y, target_yaw, stat(&"turn_rate") * dt)
