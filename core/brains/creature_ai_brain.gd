class_name CreatureAIBrain
extends Brain
































enum Mode{WANDER, FORAGE, HUNT, FLEE, WINDUP, LUNGE, RECOVER, RETURN}

const THINK_INTERVAL: = 0.25
const HUNGRY: = 0.65


const PICK_FIGHTS: = 0.9

const METABOLISM: = 1.0 / 70.0
const WANDER_SPEED: = 0.3
const FORAGE_SPEED: = 0.6
const HUNT_SPEED: = 0.95

const LUNGE_TRIGGER: = 0.75

const SCARED_TIME: = 2.5
const AGGRO_TIME: = 5.0


const BACK_OFF_TIME: = 4.0
const WARY_TIME: = 25.0

const DRAWN_TIME: = 12.0

var def: CreatureDef
var field: CreatureField
var food: FoodField
var mode: = Mode.WANDER

var roaming: = false

var lunge_dir: = Vector2.ZERO
var lunge_hit: = false
var _target: Organism
var _target_point: = Vector2.ZERO
var _flee_dir: = Vector2.ZERO
var _think: = 0.0
var _wander_dir: = Vector2.RIGHT
var _wander_timer: = 0.0
var _chase_time: = 0.0
var _rest_time: = 0.0
var _phase_timer: = 0.0
var _home: = Vector2.INF
var _attacker: Organism
var _scared: = 0.0
var _aggro: = 0.0
var _wary: = 0.0
var _drawn: = 0.0
var _drawn_to: = Vector2.ZERO

var calm: = false
var defends: = false
var leash: = Vector2.INF
var leash_radius: = 0.0
var stand_at: = Vector2.INF
var face: Node3D

var face_point: = Vector2.INF


func reset(creature: CreatureDef, creature_field: CreatureField, food_field: FoodField) -> void :
	def = creature
	field = creature_field
	food = food_field
	mode = Mode.WANDER
	_target = null
	_wander_dir = Vector2.from_angle(randf() * TAU)
	_wander_timer = randf_range(0.5, 3.0)
	_think = randf() * THINK_INTERVAL
	_chase_time = 0.0
	_rest_time = 0.0
	_phase_timer = 0.0
	_home = Vector2.INF
	roaming = false
	lunge_dir = Vector2.ZERO
	lunge_hit = false
	_attacker = null
	_scared = 0.0
	_aggro = 0.0
	_wary = 0.0
	_drawn = 0.0
	calm = false
	defends = false
	leash = Vector2.INF
	leash_radius = 0.0
	stand_at = Vector2.INF
	face = null
	face_point = Vector2.INF




func on_hit(attacker: Organism) -> void :
	if def == null or attacker == null or def.role == CreatureDef.Role.HAZARD:
		return
	if mode == Mode.WINDUP or mode == Mode.LUNGE or mode == Mode.RECOVER:
		return
	_attacker = attacker
	stand_at = Vector2.INF
	if attacker.creature == null:
		calm = false
	if (def.role == CreatureDef.Role.PREDATOR or defends) and _wary <= 0.0:
		_aggro = AGGRO_TIME
		_rest_time = 0.0
		if _target != attacker:
			_chase_time = 0.0
		_target = attacker
		mode = Mode.HUNT
	else:
		_scared = SCARED_TIME
		mode = Mode.FLEE
		_flee_dir = _away_from(attacker)
	_think = THINK_INTERVAL




func back_off(attacker: Organism) -> void :
	if def == null or attacker == null or def.role != CreatureDef.Role.PREDATOR or roaming:
		return
	_wary = WARY_TIME
	if mode == Mode.WINDUP or mode == Mode.LUNGE or mode == Mode.RECOVER:
		return
	_attacker = attacker
	_aggro = 0.0
	_scared = BACK_OFF_TIME
	_target = null
	mode = Mode.FLEE
	_flee_dir = _away_from(attacker)
	_think = THINK_INTERVAL



func is_wary() -> bool:
	return _wary > 0.0



func is_provoked() -> bool:
	return _aggro > 0.0 and mode == Mode.HUNT



func head_to(at: Vector2) -> void :
	_drawn_to = at
	_drawn = DRAWN_TIME
	_think = 0.0


func is_chasing() -> bool:
	return mode == Mode.HUNT or mode == Mode.WINDUP or mode == Mode.LUNGE



func is_after(other: Organism) -> bool:
	return other != null and _target == other and is_chasing()



func target() -> Organism:
	return _target if mode == Mode.HUNT and _valid_target() else null



func landed_bite() -> void :
	_chase_time = 0.0


func is_lunging() -> bool:
	return mode == Mode.LUNGE



func windup_progress() -> float:
	if mode != Mode.WINDUP or def == null or def.lunge_windup <= 0.0:
		return -1.0
	return clampf(1.0 - _phase_timer / def.lunge_windup, 0.0, 1.0)


func get_move_intent(body: Organism, delta: float) -> Vector2:
	if def == null:
		return Vector2.ZERO
	body.energy = maxf(body.energy - METABOLISM * delta, 0.0)
	if def.role == CreatureDef.Role.HAZARD:
		return Vector2.ZERO
	_rest_time = maxf(_rest_time - delta, 0.0)
	_scared = maxf(_scared - delta, 0.0)
	_aggro = maxf(_aggro - delta, 0.0)
	_wary = maxf(_wary - delta, 0.0)
	_drawn = maxf(_drawn - delta, 0.0)
	match mode:
		Mode.WINDUP:
			return _windup(body, delta)
		Mode.LUNGE:
			_phase_timer -= delta
			if _phase_timer <= 0.0:
				mode = Mode.RECOVER
				_phase_timer = def.rest_duration
			return lunge_dir
		Mode.RECOVER:
			_phase_timer -= delta
			if _phase_timer <= 0.0:
				mode = Mode.WANDER
				_think = 0.0
			return Vector2.ZERO
	if stand_at != Vector2.INF and _aggro <= 0.0 and _scared <= 0.0:
		return _stand(body)
	_think -= delta
	if _think <= 0.0:
		_think = THINK_INTERVAL * randf_range(0.8, 1.2)
		_decide(body)
	match mode:
		Mode.FLEE:
			return _flee_dir
		Mode.RETURN:
			var back: = _home - body.plane_position()
			return back.normalized() * FORAGE_SPEED if back.length_squared() > 0.0001 else Vector2.ZERO
		Mode.HUNT:
			if not _valid_target():
				mode = Mode.WANDER
				return _wander(delta)
			_chase_time += delta
			if _chase_time >= def.chase_duration and _aggro <= 0.0:

				_chase_time = 0.0
				_rest_time = def.rest_duration
				_target = null
				mode = Mode.WANDER
				return _wander(delta)
			var to: = _target.plane_position() - body.plane_position()
			if def.lunge_windup > 0.0 and to.length() - _target.radius < def.lunge_reach(body.radius) * LUNGE_TRIGGER:
				mode = Mode.WINDUP
				_phase_timer = def.lunge_windup
				lunge_dir = to.normalized()
				return Vector2.ZERO
			return to.normalized() * HUNT_SPEED if to.length_squared() > 0.0001 else Vector2.ZERO
		Mode.FORAGE:
			var to_food: = _target_point - body.plane_position()
			if to_food.length() < body.radius * 0.25:
				_think = 0.0
				return Vector2.ZERO
			return to_food.normalized() * FORAGE_SPEED
	return _wander(delta)



func _windup(body: Organism, delta: float) -> Vector2:
	_phase_timer -= delta
	if _valid_target():
		var to: = _target.plane_position() - body.plane_position()
		if to.length_squared() > 0.0001:
			lunge_dir = lunge_dir.slerp(to.normalized(), 1.0 - exp(-6.0 * delta)).normalized()
	body.velocity *= exp(-4.0 * delta)
	if _phase_timer <= 0.0:
		mode = Mode.LUNGE
		_phase_timer = def.lunge_time
		lunge_hit = false
		body.boost = def.lunge_speed_mult
		body.boost_time = def.lunge_time
		body.velocity = lunge_dir * def.speed * body.radius * def.lunge_speed_mult
		return lunge_dir

	return lunge_dir * 0.06


func _decide(body: Organism) -> void :
	var pos: = body.plane_position()
	var zones: ZoneMap = field.zones if field != null else null
	var homebound: bool = def.home_zone != &"" and zones != null and not roaming
	if homebound:
		if zones.is_in(pos, def.home_zone):
			_home = pos
		elif _home != Vector2.INF:
			mode = Mode.RETURN
			_target = null
			return


	var leashed: = leash != Vector2.INF and leash_radius > 0.0
	if leashed and pos.distance_to(leash) > leash_radius:
		var defending: = _aggro > 0.0 and _attacker != null and is_instance_valid(_attacker)\
		and _attacker.plane_position().distance_to(leash) < leash_radius * 3.0
		if not defending:
			_home = leash
			mode = Mode.RETURN
			_target = null
			return

	if roaming and _rest_time <= 0.0 and field.player != null and field.player.is_targetable():
		if _target != field.player:
			_chase_time = 0.0
		_target = field.player
		mode = Mode.HUNT
		return

	if _attacker != null and is_instance_valid(_attacker) and _attacker.visible:
		if _scared > 0.0:
			mode = Mode.FLEE
			_flee_dir = _away_from(_attacker)
			return
		if _aggro > 0.0 and (_attacker.creature != null or _attacker.is_targetable()):
			_target = _attacker
			mode = Mode.HUNT
			return
	var sense: = def.sense_radii * body.radius
	var threat: = Vector2.ZERO
	var threatened: = false
	var best: Organism = null
	var best_score: = 0.0
	var hungry: bool = body.energy < HUNGRY
	var can_hunt: = _rest_time <= 0.0

	var lured: = field.is_lured(body)
	for other: Organism in field.nearby(pos, sense):
		if other == body or _nestmates(body, other):
			continue
		if other.has_meta(&"resident") and not body.has_meta(&"resident"):
			continue
		var to: Vector2 = other.plane_position() - pos
		var dist: = maxf(to.length() - other.radius, body.radius * 0.5)
		var relation: = MicroRules.relation(body.size, other.size)
		var is_player: = other.creature == null

		if is_player and (lured or calm or to.length() - other.radius > sense * field.player_notice_mult):
			continue
		if relation == MicroRules.Relation.ENGULFED_BY:

			var fears_player: bool = is_player and not (field.player_grazer and not def.hunts)
			if def.flees and (fears_player or ( not is_player and other.creature.hunts)):

				threat -= to.normalized() * (sense / dist)
				threatened = true
			continue
		if not can_hunt:
			continue
		if homebound and not zones.is_in(other.plane_position(), def.home_zone):
			continue
		if leashed and other.plane_position().distance_to(leash) > leash_radius * 2.0:
			continue
		var score: = 0.0
		if is_player:

			if def.role == CreatureDef.Role.PREDATOR and not def.passive and _wary <= 0.0:
				score = other.size * 2.0 / dist
		elif other.has_meta(&"elite"):
			pass
		elif relation == MicroRules.Relation.CAN_ENGULF and def.hunts and (hungry or def.role == CreatureDef.Role.PREDATOR)\
		and not other.creature.apex:
			score = other.size / dist
		elif relation == MicroRules.Relation.EVEN and body.energy < PICK_FIGHTS and def.role == CreatureDef.Role.PREDATOR\
		and def.bite_per_size > 0.0 and not def.passive and not other.creature.apex and not leashed:

			score = other.size * 0.8 / dist
		if score > best_score:
			best_score = score
			best = other
	if threatened:
		mode = Mode.FLEE
		_flee_dir = threat.normalized()
		return
	if lured:
		_target_point = field.player.plane_position()
		mode = Mode.FORAGE
		return
	if best != null:
		if best != _target:
			_chase_time = 0.0
		_target = best
		mode = Mode.HUNT
		return
	if _drawn > 0.0 and ( not homebound or zones.is_in(_drawn_to, def.home_zone)):
		_target_point = _drawn_to
		mode = Mode.FORAGE
		if pos.distance_to(_drawn_to) < body.radius * 2.0:
			_drawn = 0.0
		return
	if hungry and not def.diet.is_empty() and food != null:
		var found: = food.find_food(pos, sense, def.diet)
		if found.found and ( not homebound or zones.is_in(found.position, def.home_zone))\
		and ( not leashed or (found.position as Vector2).distance_to(leash) < leash_radius):
			_target_point = found.position
			mode = Mode.FORAGE
			return
	mode = Mode.WANDER



func _stand(body: Organism) -> Vector2:
	mode = Mode.WANDER
	var to: = stand_at - body.plane_position()
	if to.length() > body.radius * 0.25:

		return body.arrive_intent(to).limit_length(FORAGE_SPEED)
	if face_point != Vector2.INF:
		body.look_point = face_point
	elif face != null and is_instance_valid(face):
		body.look_point = Vector2(face.global_position.x, face.global_position.z)
	return Vector2.ZERO



static func _nestmates(a: Organism, b: Organism) -> bool:
	return a.has_meta(&"nest_site") and b.has_meta(&"nest_site") and str(a.get_meta(&"nest_site")) == str(b.get_meta(&"nest_site"))


func _away_from(other: Organism) -> Vector2:
	var me: = get_parent() as Organism
	var away: = Vector2.ZERO
	if me != null:
		away = me.plane_position() - other.plane_position()
	return away.normalized() if away.length_squared() > 1e-08 else Vector2.from_angle(randf() * TAU)


func _valid_target() -> bool:
	return _target != null and is_instance_valid(_target) and _target.visible and not _target.frozen\
	and (_target.creature != null or _target.is_targetable())


func _wander(delta: float) -> Vector2:
	_wander_timer -= delta
	if _wander_timer <= 0.0:
		_wander_timer = randf_range(1.5, 4.0)
		_wander_dir = _wander_dir.rotated(randf_range(-1.3, 1.3))
	return _wander_dir * WANDER_SPEED
