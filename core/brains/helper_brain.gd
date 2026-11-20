class_name HelperBrain
extends Brain





const THINK_INTERVAL: = 0.4

const LEASH_RADII: = 7.0

const FORAGE_RADII: = 3.5
const FOOD_TAGS: Array[StringName] = [&"plant", &"meat"]

var leader: Organism
var food: FoodField


var fight: Callable
var _target: = Vector2.INF
var _think: = 0.0
var _orbit_angle: = 0.0
var _orbit_radii: = 3.0


func _init() -> void :
	_orbit_angle = randf() * TAU
	_orbit_radii = randf_range(2.2, 4.5)
	_think = randf() * THINK_INTERVAL


func get_move_intent(body: Organism, delta: float) -> Vector2:
	if leader == null or not is_instance_valid(leader):
		return Vector2.ZERO
	var pos: = body.plane_position()
	var home: = leader.plane_position()
	var to_leader: = home - pos
	var leash: = leader.radius * LEASH_RADII
	if to_leader.length() > leash:
		_target = Vector2.INF
		return to_leader.normalized()
	var foe: Organism = fight.call() if fight.is_valid() else null
	if foe != null and foe.plane_position().distance_to(home) < leash:
		return (foe.plane_position() - pos).normalized()
	_think -= delta
	if _think <= 0.0:
		_think = THINK_INTERVAL * randf_range(0.8, 1.3)
		_target = Vector2.INF
		if food != null:
			var found: = food.find_food(pos, leader.radius * FORAGE_RADII, FOOD_TAGS)
			if found.found and (found.position as Vector2).distance_to(home) < leash:
				_target = found.position
		_orbit_angle += randf_range(-0.6, 0.9)
	var goal: = _target if _target != Vector2.INF\
	else home + Vector2.from_angle(_orbit_angle) * leader.radius * _orbit_radii
	var to: = goal - pos
	var dist: = to.length()
	if dist < body.radius * 0.3:
		return Vector2.ZERO
	return to / dist * clampf(dist / (body.radius * 4.0), 0.25, 1.0)
