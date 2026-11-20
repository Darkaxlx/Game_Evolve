class_name PackBrain
extends Brain





const LEASH_RADII: = 9.0
const THINK_INTERVAL: = 0.4

var leader: Organism
var target: Organism
var meal_at: = Vector2.INF
var meal_face: = Vector2.INF

var crowd: Array = []
var _orbit_angle: = 0.0
var _orbit_radii: = 3.0
var _think: = 0.0


func _init() -> void :
	_orbit_angle = randf() * TAU
	_orbit_radii = randf_range(2.0, 3.5)


func get_move_intent(body: Organism, delta: float) -> Vector2:
	if leader == null or not is_instance_valid(leader):
		return Vector2.ZERO
	var pos: = body.plane_position()
	var home: = leader.plane_position()
	var apart: = _apart(body)
	if pos.distance_to(home) > leader.radius * LEASH_RADII * 1.5:
		return (home - pos).normalized()
	if engaged():
		var to: = target.plane_position() - pos
		var reach: = (body.radius + target.radius) * 0.95
		if to.length() > reach:
			return (to.normalized() + apart * 0.5).limit_length(1.0)
		return apart * 0.3
	if meal_at != Vector2.INF:
		var to_meal: = meal_at - pos
		if to_meal.length() < body.radius * 0.3:
			body.look_point = meal_face
			return Vector2.ZERO
		return (body.arrive_intent(to_meal) + apart * 0.3).limit_length(1.0)
	_think -= delta
	if _think <= 0.0:
		_think = THINK_INTERVAL * randf_range(0.8, 1.4)
		_orbit_angle += randf_range(-0.5, 0.8)
	var goal: = home + Vector2.from_angle(_orbit_angle) * leader.radius * _orbit_radii
	var to_goal: = goal - pos
	if to_goal.length() < body.radius * 0.5:
		return apart
	return (to_goal.normalized() * clampf(to_goal.length() / (body.radius * 3.0), 0.3, 1.0) + apart).limit_length(1.0)



func engaged() -> bool:
	return target != null and is_instance_valid(target) and target.visible and not target.frozen\
	and leader != null and target.plane_position().distance_to(leader.plane_position()) < leader.radius * LEASH_RADII


func _apart(body: Organism) -> Vector2:
	var push: = Vector2.ZERO
	for other: Organism in crowd:
		if other == body or not is_instance_valid(other):
			continue
		var away: = body.plane_position() - other.plane_position()
		var room: = (body.radius + other.radius) * 1.2
		if away.length() < room and away.length() > 0.0001:
			push += away.normalized() * (1.0 - away.length() / room)
	return push.limit_length(1.0)
