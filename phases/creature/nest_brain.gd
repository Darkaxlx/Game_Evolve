class_name NestBrain
extends Brain




const THINK_INTERVAL: = 0.6

const WANDER_RADII: = 5.0
const FORAGE_RADII: = 2.5
const FOOD_TAGS: Array[StringName] = [&"plant", &"meat", &"plankton"]


const RIM_RADII: = 2.5
const SPACING: = 1.3

var home: = Vector2.ZERO
var food: FoodField

var go_to: = Vector2.INF

var crowd: Array = []
var _target: = Vector2.INF
var _think: = 0.0
var _rest: = 0.0


func _init() -> void :
	_think = randf() * THINK_INTERVAL


func get_move_intent(body: Organism, delta: float) -> Vector2:
	var pos: = body.plane_position()
	if go_to != Vector2.INF:
		return _toward(body, go_to, body.radius * 1.2)
	_think -= delta
	if _think <= 0.0:
		_think = THINK_INTERVAL * randf_range(0.8, 1.5)
		if _rest > 0.0:
			_rest -= THINK_INTERVAL
		elif _target == Vector2.INF or pos.distance_to(_target) < body.radius:

			_rest = randf_range(0.0, 3.0)
			_target = home + Vector2.from_angle(randf() * TAU) * body.radius * randf_range(RIM_RADII, WANDER_RADII)
			if food != null:
				var found: = food.find_food(pos, body.radius * FORAGE_RADII, FOOD_TAGS)
				if found.found and (found.position as Vector2).distance_to(home) < body.radius * WANDER_RADII:
					_target = found.position
	var apart: = _apart(body)
	if _rest > 0.0 or _target == Vector2.INF:
		return apart
	return (_toward(body, _target, body.radius * 0.4) * 0.6 + apart).limit_length(1.0)



func _apart(body: Organism) -> Vector2:
	var push: = Vector2.ZERO
	for other: Organism in crowd:
		if other == body or not is_instance_valid(other):
			continue
		var away: = body.plane_position() - other.plane_position()
		var room: = (body.radius + other.radius) * SPACING
		if away.length() < room and away.length() > 0.0001:
			push += away.normalized() * (1.0 - away.length() / room)
	return push.limit_length(1.0)


static func _toward(body: Organism, goal: Vector2, close: float) -> Vector2:
	var to: = goal - body.plane_position()
	var dist: = to.length()
	if dist < close:
		return Vector2.ZERO
	return to / dist * clampf(dist / (body.radius * 3.0), 0.3, 1.0)
