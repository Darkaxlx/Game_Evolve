class_name LandCreatureField
extends CreatureField














const BANDS: = [
	[&"swarm", Vector2(0.03, 0.15), 3, false], 
	[&"prey", Vector2(0.15, 0.75), 3, false], 
	[&"peer", Vector2(0.8, 1.25), 2, false], 
	[&"threat", Vector2(1.3, 3.5), 2, true], 
]

signal attacked(by: Organism)


const VARIANTS: = 3
const VARIANT_HUE: = 0.035

var tuning: CreaturePhaseDef

var height_at: Callable

var bounds: Callable

var carcasses: CarcassField

var _feeding: = {}

var _share: = 1.0
var _share_msec: = -100000

var friendly_species: = {}

var daylight: = 1.0


const HERD_SIZE: = Vector2i(2, 4)
const HERD_RADII: = 14.0

const COLD_SLOW: = 0.55
const MIDDAY_FAST: = 1.25

const NIGHT_BELOW: = 0.45


func _ready() -> void :
	harmed.connect(_herd_reacts)


func _process(delta: float) -> void :
	super._process(delta)
	_feed()




func feed(c: Organism, k: CarcassField.Carcass) -> void :
	if c.creature == null or not c.creature.diet.has(&"meat") or c.has_meta(&"resident"):
		return
	var brain: = c.brain as CreatureAIBrain
	if brain == null:
		return
	brain.face = k.node
	_feeding[c.get_instance_id()] = [c, k]
	_next_mouthful(c, k)





func _feed() -> void :
	if carcasses == null:
		return
	for id in _feeding.keys():
		var c: Organism = _feeding[id][0]
		var k: CarcassField.Carcass = _feeding[id][1]
		var brain: = (c.brain as CreatureAIBrain) if is_live(c) else null
		if brain == null or not k.alive() or brain.stand_at == Vector2.INF:
			if brain != null and brain.face == k.node:
				brain.stand_at = Vector2.INF
				brain.face = null
				brain.face_point = Vector2.INF
			_feeding.erase(id)
	for k in carcasses.carcasses:
		if not k.alive():
			continue
		for c in nearby(k.at, k.extent + k.radius * 0.6 + view_radius * 0.1):
			if c.frozen or c.attack_cooldown > 0.0 or c.creature == null or not c.creature.diet.has(&"meat")\
			or c.has_meta(&"resident") or c.has_meta(&"following"):
				continue
			var mouth: = _mouth(c)
			var plan: = carcasses.plan_bite(k, carcasses.touching(k, mouth, c.radius), c.radius)
			var mine: Array = _feeding.get(c.get_instance_id(), [])
			if plan.is_empty():

				if not mine.is_empty() and mine[1] == k:
					_next_mouthful(c, k)
				continue
			c.attack_cooldown = maxf(c.creature.bite_cooldown, 0.4) * 1.5
			c.energy = minf(c.energy + 0.1, 1.0)
			c.set_meta(&"mouthful_at", Time.get_ticks_msec())

			var body: = c.body as CreatureBody
			if body != null and body.is_visible_in_tree():
				body.bite_at(plan.world, carcasses.apply_bite.bind(k, plan))
			else:
				carcasses.apply_bite(k, plan)




func _next_mouthful(c: Organism, k: CarcassField.Carcass) -> void :
	var brain: = c.brain as CreatureAIBrain
	if brain == null:
		return
	var contact: Vector3 = c.get_meta(&"mouthful", Vector3.INF)
	var now: = Time.get_ticks_msec()
	var stuck: = now - int(c.get_meta(&"mouthful_at", 0)) > 2000
	if not carcasses.has_flesh_at(k, contact) or stuck:

		var tries: = int(c.get_meta(&"mouthful_tries", 0)) + 1 if stuck and contact != Vector3.INF else 0
		c.set_meta(&"mouthful_tries", tries)
		c.set_meta(&"mouthful_at", now)
		var mouth: = _mouth(c)
		var ground: = float(height_at.call(c.plane_position())) if height_at.is_valid() else 0.0
		var side: = k.at + (c.plane_position() - k.at).rotated(tries * 2.1)
		contact = carcasses.flesh_near(k, mouth if tries == 0 else Vector3(side.x, mouth.y, side.y), 
			carcasses.reach_top_at(k, mouth.y - ground, c.radius))
		c.set_meta(&"mouthful", contact)
	if contact == Vector3.INF:
		return
	brain.stand_at = carcasses.stand_for(k, contact, c.plane_position(), float(c.get_meta(&"front", 1.0)) * c.radius)
	brain.face_point = Vector2(contact.x, contact.z)



func _mouth(c: Organism) -> Vector3:
	var p: = c.plane_position() + c.facing() * float(c.get_meta(&"front", 1.0)) * c.radius
	var body: = c.body as CreatureBody
	var y: = body.mouth_world().y if body != null else c.global_position.y + c.radius
	return Vector3(p.x, y, p.y)




func pick_species(p: Vector2, lo: float, hi: float) -> Dictionary:
	return EcosystemPlanner.pick(_species_at(p), lo, hi, true)


func _species_at(p: Vector2) -> Array:
	var here: = zones.zone_at(p) if zones != null else null
	var pool: Array = []
	for def: CreatureDef in _pool:
		if def.nocturnal and daylight >= NIGHT_BELOW:
			continue
		if def.zones.is_empty() or (here != null and def.zones.has(here.id)):
			pool.append(def)
	return pool



func _herd_reacts(c: Organism) -> void :
	if c.creature == null or not c.creature.herd:
		return
	for other in nearby(c.plane_position(), c.radius * HERD_RADII):
		if other == c or other.creature != c.creature or other.has_meta(&"resident") or other.has_meta(&"friendly"):
			continue
		var brain: = other.brain as CreatureAIBrain
		if brain != null:
			brain.on_hit(player)



func _band_target(b: Band) -> int:
	if not (zones is LandMap) or player == null:
		return b.count
	var now: = Time.get_ticks_msec()
	if now - _share_msec > 1000:
		_share_msec = now
		_share = (zones as LandMap).open_share(player.plane_position(), active_radius)
	var share: = _share
	return maxi(roundi(b.count * share), 1 if share > 0.15 else 0)



func _maintain() -> void :
	super._maintain()
	if player == null or daylight < NIGHT_BELOW:
		return
	for o: Organism in _by_id.values():
		if o.creature.nocturnal and not o.has_meta(&"resident") and not o.frozen\
		and o.plane_position().distance_to(player.plane_position()) > view_radius:
			_release(o)


var _species: = {}


func _init() -> void :
	phase_id = &"creature"
	set_bands(BANDS)


func _prewarm(defs: Array) -> void :
	for def: CreatureDef in defs:
		look_of(def)



func look_of(def: CreatureDef) -> Dictionary:
	if _species.has(def.id):
		return _species[def.id]
	var raw: Dictionary = def.land_body
	var body: = PrimBody.from_dict(raw.get("body", {})) if raw.has("body") else PrimBody.default_creature()
	var layout: = CreaturePhase.layout_from_save(raw)
	var look: = {"body": body, "legs": CreatureEditor._with_defs(layout.legs), "parts": layout.parts, 
		"ground": float(layout.get("ground", NAN)), "mouth": Vector2(0.0, 1.0)}
	_species[def.id] = look
	return look



func spawn_at(def: CreatureDef, size: float, p: Vector2, variant: int = -1, yaw: float = NAN) -> Organism:
	var c: = super.spawn_at(def, size, p, variant, yaw)
	if friendly_species.has(def.id):
		c.set_meta(&"friendly", true)
		(c.brain as CreatureAIBrain).calm = true
	return c




func refresh_friendly() -> void :
	for o: Organism in _by_id.values():
		if o.has_meta(&"friendly") and not o.has_meta(&"nest_site") and not friendly_species.has(o.creature.id):
			o.remove_meta(&"friendly")
			var brain: = o.brain as CreatureAIBrain
			if brain != null:
				brain.calm = false


func _random_variant(_def: CreatureDef) -> int:
	return randi() % VARIANTS


func _radius_for(size: float) -> float:
	return tuning.radius_for_mass(size) if tuning != null else super._radius_for(size)



func _mouth_of(c: Organism) -> Vector2:
	return Vector2(0.0, float(c.get_meta(&"front", 1.0)))


func _lane_height(at: Vector2, o: Organism) -> float:
	return (float(height_at.call(at)) if height_at.is_valid() else 0.0) + 0.03 * o.radius




func _spawn_band(b: Band) -> void :
	if player == null:
		return
	var small: = b.id == &"prey" or b.id == &"swarm"
	var center: = player.plane_position()
	var r_max: = view_radius * 1.5 if b.near else active_radius
	var p: = Vector2.INF
	for attempt in 6:
		p = center + Vector2.from_angle(randf() * TAU) * sqrt(lerpf(view_radius * view_radius, r_max * r_max, randf()))
		if not (zones is LandMap) or (zones as LandMap).is_open(p):
			break
		p = Vector2.INF
	if p == Vector2.INF:
		return
	var pool: = _species_at(p)
	var pick: Dictionary = EcosystemPlanner.pick(pool, player.size * b.ratio.x, player.size * b.ratio.y, not small)
	if pick.is_empty():
		return
	var def: CreatureDef = pick.def
	spawn_at(def, float(pick.size), p)
	if def.herd:

		var r: = _radius_for(float(pick.size))
		for i in randi_range(HERD_SIZE.x, HERD_SIZE.y) - 1:
			var size: = clampf(float(pick.size) * randf_range(0.8, 1.2), def.size_min, def.size_max)
			spawn_at(def, size, p + Vector2.from_angle(randf() * TAU) * r * randf_range(2.0, 4.5))




func build_body(def: CreatureDef, variant: int, parent: Node) -> CreatureBody:
	var look: = look_of(def)
	var body: = CreatureBody.new()
	parent.add_child(body)
	body.ground = height_at
	body.set_design(look.body, look.legs, false, look.ground, "species:" + String(def.id))
	var parts: Array = []
	for entry: Dictionary in CreaturePhase.parts_with_defs(look.parts):
		entry["level"] = 1
		parts.append(entry)
	body.set_parts(parts)
	var shift: = (variant - (VARIANTS - 1) * 0.5) * VARIANT_HUE
	body.set_colors(CreatureBody.hued([def.body_color, def.inner_color, def.rim_color], shift))
	return body


func _create(def: CreatureDef, variant: int) -> Organism:
	var c: = Organism.new()
	c.creature = def
	c.stat_source = func(stat: StringName) -> float:
		var value: = def.get_stat(stat)

		if player != null and c.has_meta(&"following") and (stat == &"move_speed" or stat == &"thrust"):
			return player.stat(stat) * Nest.PACK_CATCH_UP
		if stat == &"move_speed":
			if def.cold_blooded:
				value *= lerpf(COLD_SLOW, MIDDAY_FAST, daylight)
			if tuning != null:
				value *= tuning.land_speed_mult
		if tuning != null and stat == &"water_drag":
			value *= tuning.ground_drag_mult
		elif tuning != null and stat == &"thrust":
			value *= tuning.ground_thrust_mult
		return value
	c.set_meta(&"variant", variant)
	c.bounds = bounds
	c.health_bar = true
	add_child(c)
	var body: = build_body(def, variant, c)
	c.body = body
	c.shape = body.shape

	var front: = 1.0
	if body.shape != null:
		for circle in body.shape.circles:
			front = maxf(front, circle.y + circle.z)
	c.set_meta(&"front", front)
	c.set_brain(CreatureAIBrain.new())
	return c




func _hit_player(c: Organism, damage: float, knock: float) -> void :
	super._hit_player(c, damage, knock)
	attacked.emit(c)
	if c.creature.venom > 0.0:
		var dps: = damage * c.creature.venom / VENOM_TIME
		player.poison_dps = maxf(player.poison_dps, dps) if player.poison_time > 0.0 else dps
		player.poison_time = VENOM_TIME
