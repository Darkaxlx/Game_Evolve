class_name InstinctBrain
extends Brain



























enum Mode{WANDER, FORAGE, HUNT, FLEE}






enum Stance{BALANCED, AGGRESSIVE, PASSIVE, FRIENDLY}


const THINK_INTERVAL: = 0.2

const HOMING_HP: = 0.35


const SEED_PRIORITY: = 2.0
const BASE_FEAR: = 0.35
const FEAR_PER_LEVEL: = 0.35


const CLOSE_RADII: = 1.5
const CLOSE_PER_LEVEL: = 0.5

const MIN_WOUND_SHARE: = 0.2

const SUNBEAM_FOOD: = 2.0

const BASK_RANGE_RADII: = 30.0


const RAFT_RANGE_RADII: = 45.0
const HOLD_HP: = 0.35




const FLEE_MEMORY_MS: = 10000
const FLEE_CLEAR_RADII: = 6.0
const AVOID_RADII: = 5.0


const BOLD_MARGIN: = 0.2
const BOLD_CHASE: = 2.0

const BURROW_RADII: = 2.0

var food: FoodField
var creatures: CreatureField
var events: EventDirector

var diet: StringName = Diet.GENERALIST

var weapon_dps: = 0.0

var engulf_ratio: = MicroRules.ENGULF_RATIO


var basks: = false
var mode: = Mode.WANDER


var home_point: = Vector2.INF

var attack_reach: = 0.0

var social_point: = Vector2.INF


var pickup_point: = Vector2.INF

var dig_point: = Vector2.INF


var meal_point: = Vector2.INF

var meal_face: = Vector2.INF



var commit: = 0.0


var arrive_radii: = 0.0
var stance: = Stance.BALANCED


var swallowable: = true
var _food_pick: = {}


var _fled: = {}

var _avoid: Array = []
var _target: Node3D
var _target_point: = Vector2.ZERO
var _flee_dir: = Vector2.ZERO
var _think: = 0.0
var _chase_time: = 0.0
var _wander_dir: = Vector2.RIGHT
var _wander_timer: = 0.0
var _want_dash: = false
var _want_toxin: = false
var _want_jet: = false
var _want_burrow: = false
var _body: Organism

var _bask: Dictionary = {}


func get_move_intent(body: Organism, delta: float) -> Vector2:
	_body = body
	_think -= delta
	if _think <= 0.0:
		_think = THINK_INTERVAL
		_decide(body)
	match mode:
		Mode.FLEE:
			return _flee_dir
		Mode.HUNT:
			if not is_instance_valid(_target) or not (_target as Node3D).visible:
				_think = 0.0
				return Vector2.ZERO
			_chase_time += delta
			if _chase_time > (2.0 + 1.5 * Stats.get_value(&"instinct_hunger")) * (BOLD_CHASE if stance == Stance.AGGRESSIVE else 1.0):
				_chase_time = 0.0
				mode = Mode.WANDER
			var to: = Vector2(_target.position.x, _target.position.z) - body.plane_position()
			return to.normalized() if to.length_squared() > 0.0001 else Vector2.ZERO
		Mode.FORAGE:
			var to_food: = _target_point - body.plane_position()
			if to_food.length() < body.radius * 0.2:
				_think = 0.0
				if meal_point != Vector2.INF and meal_face != Vector2.INF and _target_point == meal_point:
					body.look_point = meal_face
				return Vector2.ZERO
			if arrive_radii > 0.0:
				return body.arrive_intent(to_food)
			return to_food.normalized()
	return _wander(delta)


func wants_ability(ability_id: StringName) -> bool:

	ability_id = {&"land_dash": &"dash", &"musk_cloud": &"toxin_cloud", &"pounce": &"jet"}.get(ability_id, ability_id)
	if ability_id == &"attack":

		if mode != Mode.HUNT or attack_reach <= 0.0 or _body == null or not is_instance_valid(_target)\
		or not (_target is Organism) or not _fights():
			return false
		var edge: = (_target as Organism).radius if _target is Organism else 0.0
		return Vector2(_target.position.x, _target.position.z).distance_to(_body.plane_position()) - edge < attack_reach
	if ability_id == &"dash" and _want_dash:
		_want_dash = false
		return true
	if ability_id == &"toxin_cloud" and _want_toxin:
		_want_toxin = false
		return true
	if ability_id == &"jet" and _want_jet:
		_want_jet = false
		return true
	if ability_id == &"burrow" and _want_burrow:
		_want_burrow = false
		return true
	return false


func _decide(body: Organism) -> void :
	var pos: = body.plane_position()
	if home_point != Vector2.INF and Stats.get_value(&"instinct_homing") >= 1.0 and body.hp < body.max_hp * HOMING_HP:

		mode = Mode.FORAGE
		_target_point = home_point + (pos - home_point).limit_length(body.radius * 2.0)
		return
	var sense: float = Stats.get_value(&"sense_radius") * Stats.get_value(&"instinct_sense_mult") * body.radius
	var caution: float = Stats.get_value(&"instinct_fear")
	var fear_range: float = sense * (BASE_FEAR + FEAR_PER_LEVEL * caution)
	var hunts: bool = (Stats.get_value(&"instinct_hunger") >= 1.0 and stance == Stance.BALANCED) or stance == Stance.AGGRESSIVE
	var scavenges: bool = Stats.get_value(&"instinct_scavenger") >= 1.0
	var reflex: bool = Stats.get_value(&"instinct_reflex") >= 1.0


	_want_dash = false
	_want_jet = false
	_want_toxin = false
	_want_burrow = false
	var raft_frond: = _raft_frond(body, pos)
	var holding: bool = not raft_frond.is_empty() and pos.distance_to(raft_frond.position) < float(raft_frond.radius) + body.radius\
	and (body.max_hp <= 0.0 or body.hp > body.max_hp * HOLD_HP)
	_bask = {}
	if basks and events != null:
		var beam: = events.sunbeam_area()
		if not beam.is_empty() and (beam.center as Vector2).distance_to(pos) < body.radius * BASK_RANGE_RADII:
			_bask = beam
	var threat: = Vector2.ZERO
	var closest_threat: = INF
	var closest_danger: = INF
	var best_prey: Organism = null
	var best_prey_score: = 0.0
	var now: = Time.get_ticks_msec()
	for id in _fled.keys():
		if int(_fled[id][0]) < now:
			_fled.erase(id)
	_avoid.clear()
	var avoid_radii: = CLOSE_RADII + CLOSE_PER_LEVEL * caution + AVOID_RADII
	if creatures != null:
		for other in creatures.nearby(pos, sense):
			if other == body or other.creature == null or other.has_meta(&"friendly"):
				continue
			var keeper: = other.brain as CreatureAIBrain
			var calm: = keeper != null and keeper.calm
			if calm and stance != Stance.AGGRESSIVE:
				continue
			var to: Vector2 = other.plane_position() - pos

			var reach: = other.radius * maxf(other.creature.sting_reach, 1.0)
			var dist: = maxf(to.length() - reach - body.radius, 0.01)
			var relation: = MicroRules.relation(body.size, other.size)
			if not swallowable:

				relation = MicroRules.Relation.EVEN
			var harmful: bool = other.creature.role == CreatureDef.Role.PREDATOR or other.creature.role == CreatureDef.Role.HAZARD
			var dangerous: bool = relation == MicroRules.Relation.ENGULFED_BY\
			or (harmful and relation != MicroRules.Relation.CAN_ENGULF and not calm)
			if MicroRules.can_engulf(body.size, other.size, engulf_ratio):
				relation = MicroRules.Relation.CAN_ENGULF
			var engulfs: = relation == MicroRules.Relation.CAN_ENGULF and (Diet.can_engulf(diet) or stance == Stance.AGGRESSIVE)\
			and not other.creature.apex


			var fight: = hunts and not engulfs and relation != MicroRules.Relation.ENGULFED_BY\
			and (Diet.can_engulf(diet) or stance == Stance.AGGRESSIVE)\
			and (other.creature.role != CreatureDef.Role.HAZARD or stance == Stance.AGGRESSIVE)\
			and _can_beat(body, other, other == _target and mode == Mode.HUNT)
			if dangerous and not fight:


				var keep: = reach + body.radius * avoid_radii
				if _fled.has(other.get_instance_id()):
					keep = maxf(keep, float(_fled[other.get_instance_id()][1]) + body.radius * FLEE_CLEAR_RADII)
				_avoid.append([other.plane_position(), keep])



			var prickly: bool = other.creature.thorns and not engulfs and not fight
			if dangerous and not fight and _should_flee(body, other, dist, fear_range, caution, holding):
				threat -= to.normalized() * (fear_range / dist)
				closest_threat = minf(closest_threat, dist)


				if other != _target:
					closest_danger = minf(closest_danger, dist)
				var started: float = _fled[other.get_instance_id()][1] if _fled.has(other.get_instance_id()) else to.length()
				_fled[other.get_instance_id()] = [now + FLEE_MEMORY_MS, started]
			elif prickly and dist < body.radius:
				threat -= to.normalized() * (body.radius / dist)
				closest_threat = minf(closest_threat, dist)
			elif hunts and (engulfs or fight) and _in_bask(other.plane_position()):
				var worth: = other.creature.biomass_value(other.size) * maxf(Stats.get_value(&"meat_mult"), 0.25)


				var score: = worth * (1.0 if engulfs or stance == Stance.AGGRESSIVE else 0.6) / pow(dist + body.radius, _distance_k())
				if stance == Stance.AGGRESSIVE:
					score *= 4.0
				if fight:
					score *= _finish_factor(other)
				if commit > 0.0 and other == _target and mode == Mode.HUNT:
					score *= commit
				if score > best_prey_score:
					best_prey_score = score
					best_prey = other
	if closest_threat < INF:
		mode = Mode.FLEE
		_flee_dir = threat.normalized()
		if closest_danger < body.radius * BURROW_RADII and not holding:
			_want_burrow = true
		if reflex and closest_danger < body.radius * 3.0 and not holding:
			_want_dash = true
			_want_jet = true

		if Stats.get_value(&"instinct_reflex") >= 2.0 and closest_danger < body.radius * 2.0:
			_want_toxin = true
		return


	if meal_point != Vector2.INF and not _avoided(meal_point):
		mode = Mode.FORAGE
		_target_point = meal_point
		return

	if best_prey != null and stance == Stance.AGGRESSIVE:
		_hunt(best_prey)
		return

	if social_point != Vector2.INF:
		mode = Mode.FORAGE
		_target_point = social_point if social_point.distance_to(pos) > body.radius * 1.5 else pos
		return

	if not raft_frond.is_empty():
		_target_point = raft_frond.position
		mode = Mode.FORAGE
		return

	if scavenges and pickup_point != Vector2.INF and not _avoided(pickup_point):
		mode = Mode.FORAGE
		_target_point = pickup_point
		return

	if dig_point != Vector2.INF and not _avoided(dig_point):
		mode = Mode.FORAGE
		_target_point = dig_point
		return

	if scavenges and events != null:
		var mutagen: = events.nearest_mutagen(pos, sense * 1.5)
		if mutagen != null:
			_target = mutagen
			mode = Mode.HUNT
			var far: = Vector2(mutagen.position.x, mutagen.position.z).distance_to(pos)
			if reflex and far > body.radius * 5.0:
				_want_dash = true
			if reflex and far > body.radius * 9.0:
				_want_jet = true
			return
	var best_food: = food.best_food(pos, sense, _food_score.bind(scavenges)) if food != null else {"found": false}
	if commit > 0.0 and food != null and mode == Mode.FORAGE and not _food_pick.is_empty():

		var pick: = _food_pick
		if food.count_near(pick.def, pick.position, body.radius * 0.05 + 0.001) > 0:
			var held: = _food_score(pick.def, float(pick.value), maxf(pos.distance_to(pick.position) - float(pick.radius), 0.0), 
				pick.position, scavenges) * commit
			if not best_food.found or held >= float(best_food.score):
				best_food = pick.duplicate()
				best_food.score = held
	var food_score: float = best_food.score if best_food.found else 0.0
	if best_prey != null and best_prey_score > food_score:
		_hunt(best_prey)
		return
	if best_food.found:
		_target_point = best_food.position
		mode = Mode.FORAGE
		_food_pick = best_food
		return
	_food_pick = {}
	if not _bask.is_empty():

		_target_point = _bask.center
		mode = Mode.FORAGE
		return
	mode = Mode.WANDER


func _hunt(prey: Organism) -> void :
	if _target != prey:
		_chase_time = 0.0
	_target = prey
	mode = Mode.HUNT



func _fights() -> bool:
	return stance == Stance.BALANCED or stance == Stance.AGGRESSIVE



func _avoided(p: Vector2) -> bool:
	for zone: Array in _avoid:
		if p.distance_to(zone[0]) < float(zone[1]):
			return true
	return false




func _distance_k() -> float:
	return maxf(1.6 - 0.3 * Stats.get_value(&"instinct_priority"), 0.5)







func _should_flee(body: Organism, other: Organism, dist: float, fear_range: float, caution: float, 
		holding: = false) -> bool:
	var ai: = other.brain as CreatureAIBrain
	var close: = dist < body.radius * (CLOSE_RADII + CLOSE_PER_LEVEL * caution)
	if holding:
		return close and ai != null and ai.is_after(body)
	if close:
		return true

	var memo: Array = _fled.get(other.get_instance_id(), [])
	if not memo.is_empty() and other.plane_position().distance_to(body.plane_position()) < float(memo[1]) + body.radius * FLEE_CLEAR_RADII:
		return true
	return ai != null and ai.is_after(body) and dist < fear_range




func _raft_frond(body: Organism, pos: Vector2) -> Dictionary:
	if events == null or food == null:
		return {}
	var raft: Dictionary = events.raft_area()
	if raft.is_empty() or (raft.center as Vector2).distance_to(pos) > body.radius * RAFT_RANGE_RADII:
		return {}
	var pick: = func(def: FoodDef, _value: float, distance: float, _p: Vector2) -> float:
		return 1.0 / (distance + body.radius) if def.graze_only and Diet.digests(diet, def.tags) else 0.0
	var found: = food.best_food(pos, pos.distance_to(raft.center) + float(raft.radius) * 1.3, pick)
	if not found.found:
		return {}
	return {"position": found.position, "radius": found.radius}




static func _finish_factor(other: Organism) -> float:
	if other.max_hp <= 0.0 or other.hp >= other.max_hp:
		return 1.0
	return 1.0 / maxf(other.hp / other.max_hp, MIN_WOUND_SHARE)






func _can_beat(body: Organism, other: Organism, engaged: = false) -> bool:
	if weapon_dps <= 0.0:
		return false
	var time_to_kill: = other.hp / weapon_dps

	var keeper: = other.brain as CreatureAIBrain
	var hurts: = other.creature.role == CreatureDef.Role.PREDATOR or other.creature.thorns\
	or other.creature.role == CreatureDef.Role.HAZARD or (keeper != null and keeper.defends)
	var their_dps: = other.creature.bite_dps(other.size) * (creatures.bite_mult(other) if creatures != null else 1.0)\
	if hurts else 0.0
	if their_dps <= 0.0:
		return time_to_kill < (24.0 if stance == Stance.AGGRESSIVE else 12.0)
	var margin: = 0.0 if engaged else (BOLD_MARGIN if stance == Stance.AGGRESSIVE else 0.5)
	return time_to_kill < (1.0 - margin) * body.hp / their_dps



func _in_bask(p: Vector2) -> bool:
	return _bask.is_empty() or p.distance_to(_bask.center) <= float(_bask.radius)




func _food_score(def: FoodDef, value: float, distance: float, position: Vector2, scavenges: bool) -> float:
	if not def.apply_multipliers and not scavenges:
		return 0.0
	if not _in_bask(position) or _avoided(position):
		return 0.0
	if def.apply_multipliers and not Diet.digests(diet, def.tags):
		return 0.0
	var worth: = value
	if def.apply_multipliers:
		if def.has_tag(&"plant"):
			worth *= Stats.get_value(&"plant_mult")
		if def.has_tag(&"meat"):
			worth *= Stats.get_value(&"meat_mult")
	else:
		worth *= 3.0
	if def.dna > 0.0:
		worth *= SEED_PRIORITY
	if def.apply_multipliers and events != null and events.in_sunbeam(position):
		worth *= SUNBEAM_FOOD
	var r: = _body.radius if _body != null else 1.0
	return worth / pow(distance + r, _distance_k())


func _wander(delta: float) -> Vector2:
	_wander_timer -= delta
	if _wander_timer <= 0.0:
		_wander_timer = randf_range(1.5, 3.5)
		_wander_dir = _wander_dir.rotated(randf_range(-1.0, 1.0))
	return _wander_dir * 0.6
