class_name CreatureField
extends Node3D































signal engulfed(creature: CreatureDef, size: float, at: Vector3)
signal killed(creature: CreatureDef, size: float, at: Vector3)

signal died(creature: CreatureDef, size: float, at: Vector3)


signal turned_on(c: Organism)


signal fallen(c: Organism, killer: Organism)
signal player_bitten(damage: float)

signal struck(target: Organism, damage: float, kind: int)
signal apex_spawned(creature: CreatureDef)

signal elite_defeated(creature: CreatureDef, size: float, at: Vector3)

signal harmed(c: Organism)



const LONG_BODY: = 2.2
const SPECIES_BEND: = 0.1
const MAINTAIN_INTERVAL: = 0.25
const ENGULF_TIME: = 0.25
const MAX_SPAWNS_PER_PASS: = 3

const OVERFULL: = 1.5

const FOOD_ENERGY: = 0.12
const PREY_ENERGY: = 0.6

const APEX_RETURN_DELAY: = 12.0
const APEX_DEFEATED_DELAY: = 75.0

const APEX_SEEK_DELAY: = 40.0
const LANE_SHADER: = preload("res://phases/micro/shaders/lunge_lane.gdshader")

const MOUTH_MARGIN: = 0.15

const NPC_BITE_FACING: = 0.7

const RAM_RECOIL: = 0.3

const ZAP_STUN: = 0.9

const VENOM_TIME: = 3.0


var player_grazer: = false

const HELPER_KNOCKBACK: = 0.3

const ELITE_HP: = 3.0
const ELITE_BITE: = 1.5

const CREATURE_REGEN_DELAY: = 2.0


class Band:
	var id: StringName
	var ratio: Vector2
	var count: int

	var near: bool


var player: Organism
var food_field: FoodField
var zones: ZoneMap

var view_radius: = 10.0
var active_radius: = 30.0

var player_weapons: PlayerWeapons

var player_can_engulf: = true

var predator_bite_mult: = 1.0
var predator_hp_mult: = 1.0


const BACK_OFF_HP: = 0.6

var player_engulf_ratio: = MicroRules.ENGULF_RATIO


var lure_radius: = 0.0


var player_notice_mult: = 1.0
var _cooldowns: = Combat.Cooldowns.new()

var _npc_cooldowns: = Combat.Cooldowns.new()

var _bands: Array[Band] = []
var _band_ranges: Dictionary = {}
var _pool: Array = []
var _pools: Dictionary = {}
var _by_id: Dictionary = {}
var _dying: Array[Dictionary] = []
var _maintain_timer: = 0.0
var _hash: = SpatialHash.new(4.0)
var _max_radius: = 1.0
var _max_bound: = 1.0

var apex_enabled: = true

var apex_seeking: = false
var _apex_pool: Array = []
var _apex: Organism
var _apex_delay: = 3.0
var _seek_delay: = APEX_SEEK_DELAY

var _lanes: Dictionary = {}
var _lane_pool: Array[MeshInstance3D] = []


var phase_id: = &"micro"

var extinct: = {}
var _tier: = 1


func configure(def: MicroPhaseDef) -> void :
	set_bands([[&"swarm", def.swarm_band, def.swarm_count, false], 
		[&"prey", def.prey_band, def.prey_count, false], 
		[&"peer", def.peer_band, def.peer_count, false], 
		[&"threat", def.threat_band, def.threat_count, true]])



func set_bands(specs: Array) -> void :
	_bands.clear()
	_band_ranges.clear()
	for spec: Array in specs:
		var b: = Band.new()
		b.id = spec[0]
		b.ratio = spec[1]
		b.count = spec[2]
		b.near = spec[3]
		_bands.append(b)
		_band_ranges[b.id] = b.ratio



func set_tier(tier_index: int) -> void :
	_tier = tier_index
	_pool = EcosystemPlanner.plane_pool(ContentDB.for_phase(&"CreatureDef", phase_id), tier_index)\
	.filter( func(d: CreatureDef) -> bool: return not extinct.has(d.id))
	_apex_pool = EcosystemPlanner.apex_pool(ContentDB.for_phase(&"CreatureDef", phase_id), tier_index)
	_prewarm(_pool + _apex_pool)



func set_extinct(ids: Dictionary) -> void :
	extinct = ids
	set_tier(_tier)



func is_live(c: Organism) -> bool:
	return c != null and is_instance_valid(c) and _by_id.has(c.get_instance_id())



func remove(c: Organism) -> void :
	if is_live(c):
		_release(c)



func apex() -> Organism:
	return _apex if _apex != null and is_instance_valid(_apex) and _by_id.has(_apex.get_instance_id()) else null




func poison(center: Vector2, radius: float, damage: float, slow: float) -> void :
	for id in _hash.query_radius(center, radius + _max_radius):
		var c: Organism = _by_id.get(id)
		if c == null or c.frozen:
			continue
		if c.plane_position().distance_to(center) > radius + c.radius or c.has_meta(&"friendly"):
			continue
		c.boost = minf(c.boost, slow) if c.boost_time > 0.0 else slow
		c.boost_time = maxf(c.boost_time, 0.2)
		if c.take_damage(damage):
			var brain: = c.brain as CreatureAIBrain
			if brain != null:
				brain.on_hit(player)
			harmed.emit(c)
			if c.hp <= 0.0:
				_kill(c)


func initial_fill() -> void :
	for b in _bands:
		for n in b.count:
			_spawn_band(b)


func live_count() -> int:
	return _by_id.size()



func near(center: Vector2, radius: float) -> Array[Organism]:
	var out: Array[Organism] = []
	for id in _hash.query_radius(center, radius + _max_radius):
		var c: Organism = _by_id.get(id)
		if c != null and not c.frozen and c.plane_position().distance_to(center) <= radius:
			out.append(c)
	return out



func band_counts() -> Dictionary:
	var counts: = {}
	for b in _bands:
		counts[b.id] = 0
	if player == null:
		return counts
	for o: Organism in _by_id.values():
		if o.has_meta(&"resident"):
			continue
		var band: StringName = EcosystemPlanner.band_of(o.size / player.size, _band_ranges)
		if band != &"":
			counts[band] = int(counts[band]) + 1
	return counts



func nearby(center: Vector2, radius: float) -> Array[Organism]:
	var out: Array[Organism] = []
	for id in _hash.query_radius(center, radius + _max_radius):
		var o: Organism = _by_id.get(id)
		if o != null and not o.frozen:
			out.append(o)
	if player != null and player.is_targetable()\
	and player.plane_position().distance_to(center) <= radius + player.radius:
		out.append(player)
	return out




func spawn_at(def: CreatureDef, size: float, p: Vector2, variant: int = -1, yaw: float = NAN) -> Organism:
	var index: = variant if variant >= 0 else _random_variant(def)
	var pool: Array = _pools.get(_pool_key(def, index), [])
	var c: Organism = pool.pop_back() if not pool.is_empty() else _create(def, index)
	c.set_plane_position(p)
	c.velocity = Vector2.ZERO
	c.size = size
	c.radius = _radius_for(size)
	c.max_hp = def.max_hp(size) * (predator_hp_mult if def.role == CreatureDef.Role.PREDATOR else 1.0)
	c.hp = c.max_hp
	c.energy = randf_range(0.3, 0.9)
	c.frozen = false
	c.body.scale = Vector3.ONE * c.radius
	c.body.rotation.y = yaw if is_finite(yaw) else randf() * TAU
	c.boost = 1.0
	c.boost_time = 0.0
	c.stagger_time = 0.0
	c.steer_override = Callable()
	c.attack_cooldown = randf_range(0.0, def.bite_cooldown)
	c.reset_damage_clock()
	_max_bound = maxf(_max_bound, _reach_of(c))
	if not (c.brain is CreatureAIBrain):
		c.set_brain(CreatureAIBrain.new())
	(c.brain as CreatureAIBrain).reset(def, self, food_field)
	c.visible = true
	c.process_mode = Node.PROCESS_MODE_INHERIT
	var id: = c.get_instance_id()
	_by_id[id] = c
	_max_radius = maxf(_max_radius, c.radius)
	if _hash.cell_size < _max_radius * 2.0:
		_rebuild_hash(_max_radius * 2.5)
	_hash.insert(id, p)
	return c



func shift_origin(delta: Vector2) -> void :
	var d3: = Vector3(delta.x, 0.0, delta.y)
	for o: Organism in _by_id.values():
		o.position -= d3
	for d in _dying:
		d.from = (d.from as Vector3) - d3
		(d.organism as Organism).position -= d3
	_rebuild_hash(_hash.cell_size)


func _process(delta: float) -> void :
	BodyLibrary.process_queue()
	for id in _by_id:
		_hash.move(id, (_by_id[id] as Organism).plane_position())
	_animate_dying(delta)
	_update_lanes()
	_maintain_timer += delta
	if _maintain_timer >= MAINTAIN_INTERVAL:
		_maintain_timer = 0.0
		_maintain()



func resolve_contacts(dt: float) -> void :
	_resolve_ecosystem(dt)
	_resolve_player(dt)


func _resolve_ecosystem(dt: float) -> void :
	_npc_cooldowns.tick(dt)
	for c: Organism in _by_id.values():
		if c.frozen or not _by_id.has(c.get_instance_id()):
			continue
		var cpos: = c.plane_position()
		var def: = c.creature
		if c.poison_time > 0.0 and _tick_poison(c, dt):
			continue
		if def.regen_pct > 0.0:
			c.regenerate(dt, def.regen_pct, CREATURE_REGEN_DELAY)
		if c.has_meta(&"elite"):
			var life: = float(c.get_meta(&"elite")) - dt
			c.set_meta(&"elite", life)
			if life <= 0.0 and cpos.distance_to(player.plane_position()) > view_radius:
				_release(c)
				continue
		if not def.diet.is_empty() and food_field != null:
			var bites: = food_field.consume(cpos, c.radius * 0.9, def.diet, c)
			if not bites.is_empty():
				c.energy = minf(c.energy + FOOD_ENERGY * bites.size(), 1.0)
		for id in _hash.query_radius(cpos, c.radius * maxf(def.sting_reach, 1.0) + _max_radius):
			var other: Organism = _by_id.get(id)
			if other == null or other == c or other.frozen or not _by_id.has(c.get_instance_id()):
				continue
			var offset: = other.plane_position() - cpos
			var dist: = offset.length()
			var touch: = c.radius + other.radius
			var relation: = MicroRules.relation(c.size, other.size)

			var reach: float = c.radius * def.sting_reach + other.radius if def.sting_reach > 1.0 else touch


			if other.has_meta(&"resident") and ( not c.has_meta(&"resident")\
			or str(c.get_meta(&"nest_site", "")) == str(other.get_meta(&"nest_site", "-"))):


				if dist < touch:
					_push_apart(c, other, offset, dist, touch)
				continue
			if other.has_meta(&"elite") and not c.has_meta(&"following"):



				if dist < touch:
					_push_apart(c, other, offset, dist, touch)
				continue
			if relation == MicroRules.Relation.CAN_ENGULF and def.hunts and dist < reach and not other.creature.apex:
				_begin_engulf(other, c)
				c.energy = minf(c.energy + PREY_ENERGY, 1.0)
			elif relation == MicroRules.Relation.EVEN:
				if dist < touch:
					_push_apart(c, other, offset, dist, touch)
				_creature_bites_creature(c, other)
			if not _by_id.has(id) or other.frozen:
				continue



			var swallows_c: = other.creature.hunts and MicroRules.can_engulf(other.size, c.size)
			if def.thorns and dist < touch and not swallows_c:
				_npc_strike(c, other, def.bite_damage(c.size), def.knockback)
			elif def.sting_reach > 0.0 and relation != MicroRules.Relation.CAN_ENGULF\
			and dist < c.radius * def.sting_reach + other.radius:
				_npc_strike(c, other, def.bite_damage(c.size), def.knockback)




func _npc_strike(c: Organism, other: Organism, damage: float, knock: float) -> void :
	var cid: = c.get_instance_id()
	var oid: = other.get_instance_id()
	if not _npc_cooldowns.ready(cid, oid):
		return
	_npc_cooldowns.start(cid, oid, c.creature.bite_cooldown)
	if not other.take_damage(damage):
		return
	var dir: = other.plane_position() - c.plane_position()
	dir = dir.normalized() if dir.length_squared() > 1e-08 else Vector2.RIGHT
	other.apply_knockback(Combat.knockback(dir, knock, other.radius, c.size, other.size))
	_flash(other)
	var brain: = other.brain as CreatureAIBrain
	if brain != null:
		brain.on_hit(c)
	if other.hp > 0.0:
		return
	var victim_def: = other.creature
	fallen.emit(other, c)
	_release(other)
	died.emit(victim_def, other.size, other.position)





func _creature_bites_creature(c: Organism, other: Organism) -> void :
	var def: = c.creature
	if def.role != CreatureDef.Role.PREDATOR or def.bite_per_size <= 0.0 or c.attack_cooldown > 0.0\
	or c.stagger_time > 0.0:
		return
	var brain: = c.brain as CreatureAIBrain
	if brain == null or brain.target() != other:
		return


	var to: = other.plane_position() - c.plane_position()
	if to.length() > c.radius * (1.0 + MOUTH_MARGIN) + other.radius:
		return
	var dir: = to.normalized() if to.length_squared() > 1e-08 else c.facing()
	if c.facing().dot(dir) < NPC_BITE_FACING:
		return
	c.attack_cooldown = def.bite_cooldown
	if not other.take_damage(def.bite_damage(c.size)):
		return
	other.apply_knockback(Combat.knockback(dir, def.knockback, other.radius, c.size, other.size))
	_flash(other)
	brain.landed_bite()
	var victim: = other.brain as CreatureAIBrain
	if victim != null:
		victim.on_hit(c)
	if other.hp > 0.0:
		return
	c.energy = minf(c.energy + PREY_ENERGY, 1.0)
	var victim_def: = other.creature
	fallen.emit(other, c)
	_release(other)
	died.emit(victim_def, other.size, other.position)


func _resolve_player(dt: float) -> void :

	if player == null or player.frozen or player.burrowed:
		return
	_cooldowns.tick(dt)
	var pp: = player.plane_position()
	var reach: = player.bound_radius()
	if player_weapons != null:
		reach = maxf(reach, player_weapons.reach() * player.radius)
	for id in _hash.query_radius(pp, reach + _max_bound):
		var c: Organism = _by_id.get(id)
		if c == null or c.frozen:
			continue
		if c.plane_position().distance_to(pp) >= reach + _reach_of(c):
			continue
		var def: = c.creature
		if c.has_meta(&"friendly") or c.has_meta(&"spared"):

			var bump: = BodyShape.overlap(player.world_circles(), c.world_circles())
			if bump.z > 0.0:
				_separate(player, c, Vector2(bump.x, bump.y), bump.z)
			if not c.has_meta(&"friendly"):
				_creature_bites(c, false)
			continue
		var smaller: = MicroRules.can_engulf(player.size, c.size, player_engulf_ratio) and not def.apex
		if smaller and player_can_engulf:

			if _tip_touches(c) or BodyShape.overlap(player.world_circles(), c.world_circles()).z > 0.0:
				var elite: = c.has_meta(&"elite")
				harmed.emit(c)
				_begin_engulf(c, player)
				engulfed.emit(c.creature, c.size, c.position)
				if elite:
					elite_defeated.emit(def, c.size, c.position)
			continue
		if _player_strikes(c, id):
			continue

		if def.sting_reach > 0.0 and not smaller and c.attack_cooldown <= 0.0 and player.is_targetable()\
		and player.touches(c.plane_position(), c.radius * def.sting_reach):
			c.attack_cooldown = def.bite_cooldown
			_hit_player(c, def.bite_damage(c.size), def.knockback)

		var hit: = BodyShape.overlap(player.world_circles(), c.world_circles())
		if hit.z > 0.0:
			_separate(player, c, Vector2(hit.x, hit.y), hit.z)
			var brain: = c.brain as CreatureAIBrain
			if brain != null and brain.is_lunging() and not brain.lunge_hit and player.is_targetable():

				brain.lunge_hit = true
				c.attack_cooldown = def.bite_cooldown
				_hit_player(c, def.bite_dps(c.size) * def.lunge_damage_seconds, def.lunge_knockback)
				continue

			if def.thorns and c.attack_cooldown <= 0.0 and player.is_targetable():
				c.attack_cooldown = def.bite_cooldown
				_hit_player(c, def.bite_damage(c.size), def.knockback)
		_creature_bites(c, smaller)



func _tip_touches(c: Organism) -> bool:
	if player_weapons == null or player_weapons.tips.is_empty() or not player.visible:
		return false
	var circles: = c.world_circles()
	for tip in player_weapons.tips:
		if Combat.swept_hit(circles, tip.previous, tip.world, tip.radius * player.radius):
			return true
	return false



func _player_strikes(c: Organism, id: int) -> bool:
	if player_weapons == null or player_weapons.tips.is_empty() or not player.visible:
		return false
	var circles: = c.world_circles()
	for tip in player_weapons.tips:
		var kind: = tip.part.weapon
		if not _cooldowns.ready(kind, id):
			continue
		if not Combat.swept_hit(circles, tip.previous, tip.world, tip.radius * player.radius):
			continue
		_cooldowns.start(kind, id, tip.part.strike_cooldown)
		var dir: = c.plane_position() - tip.world
		dir = dir.normalized() if dir.length_squared() > 1e-08 else player.facing()
		var damage: = player.stat(PartDef.damage_stat(kind)) * player.size * player.stat(&"weapon_damage_mult") * _ambush_mult(c)
		if kind == PartDef.Weapon.RAM:

			var closing: = maxf((player.velocity - c.velocity).dot(dir), 0.0)
			damage *= Combat.ram_factor(closing, player.stat(&"move_speed") * player.radius)
			player.velocity -= dir * tip.part.knockback * player.radius * RAM_RECOIL
		if not c.take_damage(damage):
			continue
		var zap: = kind == PartDef.Weapon.ZAP
		var hold: float = tip.part.hold_time if not c.creature.apex else 0.0
		c.apply_knockback(Combat.knockback(dir, tip.part.knockback, c.radius, player.size, c.size), 
			maxf(ZAP_STUN if zap else 0.25, hold))
		if zap or hold > 0.0:
			c.attack_cooldown = maxf(c.attack_cooldown, maxf(ZAP_STUN if zap else 0.0, hold))
		_flash(c)
		_after_player_hit(c, damage, kind)
		var brain: = c.brain as CreatureAIBrain
		if brain != null:
			brain.on_hit(player)


			if (kind == PartDef.Weapon.RAM or zap) and c.hp > 0.0 and c.hp < c.max_hp * BACK_OFF_HP\
			and not c.has_meta(&"elite") and not c.creature.apex:
				brain.back_off(player)
		harmed.emit(c)
		struck.emit(c, damage, kind)

		if kind == PartDef.Weapon.BITE and c.creature.thorns and player.is_targetable():
			_hit_player(c, c.creature.bite_damage(c.size), c.creature.knockback)
		if c.hp <= 0.0:
			_kill(c)
			return true
	return false






func player_hit(c: Organism, damage: float, knock: float, kind: int = PartDef.Weapon.BITE, deliberate: = false) -> bool:
	if c == null or c.frozen or not _by_id.has(c.get_instance_id()):
		return false
	if c.has_meta(&"friendly"):
		if not deliberate:
			return false
		turned_on.emit(c)
		c.remove_meta(&"friendly")
		var friend_brain: = c.brain as CreatureAIBrain
		if friend_brain != null:
			friend_brain.calm = false
	damage *= _ambush_mult(c)
	if not c.take_damage(damage):
		return false
	var dir: = c.plane_position() - player.plane_position()
	dir = dir.normalized() if dir.length_squared() > 1e-08 else player.facing()
	c.apply_knockback(Combat.knockback(dir, knock, c.radius, player.size, c.size), 0.3)
	_flash(c)
	_after_player_hit(c, damage, kind)
	var brain: = c.brain as CreatureAIBrain
	if brain != null:
		brain.on_hit(player)
	harmed.emit(c)
	struck.emit(c, damage, kind)
	if kind == PartDef.Weapon.BITE and c.creature.thorns and player.is_targetable():
		_hit_player(c, c.creature.bite_damage(c.size), c.creature.knockback)
	if c.hp <= 0.0:
		_kill(c)
		return true
	return false




func _ambush_mult(c: Organism) -> float:
	var bonus: = player.stat(&"ambush_damage") if player != null else 0.0
	if bonus <= 0.0 or c.hp < c.max_hp:
		return 1.0
	var brain: = c.brain as CreatureAIBrain
	if brain != null and (brain.mode == CreatureAIBrain.Mode.FLEE or brain.is_after(player)):
		return 1.0
	return 1.0 + bonus





func helper_hit(c: Organism, damage: float, from: Vector2) -> bool:
	if c == null or c.frozen or c.has_meta(&"friendly") or not _by_id.has(c.get_instance_id()):
		return false
	if not c.take_damage(damage):
		return false
	var dir: = c.plane_position() - from
	dir = dir.normalized() if dir.length_squared() > 1e-08 else Vector2.RIGHT
	c.apply_knockback(Combat.knockback(dir, HELPER_KNOCKBACK, c.radius, player.size, c.size), 0.1)
	_flash(c)
	harmed.emit(c)
	if c.hp <= 0.0:
		_kill(c)
		return true
	return false



func _after_player_hit(c: Organism, damage: float, kind: int) -> void :
	var heal: = player.stat(&"lifesteal")
	if kind == PartDef.Weapon.PIERCE:
		heal += player.stat(&"pierce_drain")
	if heal > 0.0:
		player.hp = minf(player.hp + damage * heal, player.max_hp)
	var venom: = player.stat(&"venom")
	if venom > 0.0:
		var dps: = damage * venom / VENOM_TIME
		c.poison_dps = maxf(c.poison_dps, dps) if c.poison_time > 0.0 else dps
		c.poison_time = VENOM_TIME



func _tick_poison(c: Organism, dt: float) -> bool:
	c.poison_time = maxf(c.poison_time - dt, 0.0)
	if not c.take_damage(c.poison_dps * dt) or c.hp > 0.0:
		return false
	_kill(c)
	return true




func _creature_bites(c: Organism, smaller: bool) -> void :
	var def: = c.creature
	var brain: = c.brain as CreatureAIBrain

	var defending: = brain != null and brain.defends and brain.is_provoked() and def.bite_per_size > 0.0
	if (def.role != CreatureDef.Role.PREDATOR and not defending) or c.attack_cooldown > 0.0 or not player.is_targetable():
		return
	if smaller:
		return
	if brain != null and brain.calm and not brain.is_provoked():
		return
	if def.passive and (brain == null or not brain.is_provoked()):
		return
	var mouth: = BodyShape.point_to_world(_mouth_of(c), c.plane_position(), c.body.rotation.y, c.radius)
	if not player.touches(mouth, c.radius * MOUTH_MARGIN):
		return
	c.attack_cooldown = def.bite_cooldown
	_hit_player(c, def.bite_damage(c.size), def.knockback)




func _hit_player(c: Organism, damage: float, knock: float) -> void :
	damage *= bite_mult(c)
	var dir: = player.plane_position() - c.plane_position()
	dir = dir.normalized() if dir.length_squared() > 1e-08 else c.facing()
	player.apply_knockback(Combat.knockback(dir, knock, player.radius, c.size, player.size), 0.2)
	player_bitten.emit(damage * (ELITE_BITE if c.has_meta(&"elite") else 1.0))




func bite_mult(c: Organism) -> float:
	if c.creature == null or c.creature.role != CreatureDef.Role.PREDATOR or c.creature.apex:
		return 1.0
	var size_mult: = MicroRules.size_bite_mult(c.size, player.size) if player != null else 1.0
	return predator_bite_mult * size_mult



func _reach_of(c: Organism) -> float:
	return maxf(c.bound_radius(), c.radius * c.creature.sting_reach)



func _kill(c: Organism) -> void :
	var def: = c.creature
	if c == _apex:
		_apex_delay = APEX_DEFEATED_DELAY
	var elite: = c.has_meta(&"elite")
	fallen.emit(c, player)
	_release(c)
	killed.emit(def, c.size, c.position)
	if elite:
		elite_defeated.emit(def, c.size, c.position)




func spawn_elite(def: CreatureDef, size: float, p: Vector2, lifetime: float = 120.0) -> Organism:
	var c: = spawn_at(def, size, p)
	c.max_hp *= ELITE_HP
	c.hp = c.max_hp
	c.set_meta(&"elite", lifetime)
	c.set_meta(&"marker_kind", &"mutant")
	c.add_to_group(&"hud_marker")
	c.add_to_group(&"health_bar")
	if c.body.has_method(&"set_elite"):
		c.body.call(&"set_elite", true)
	return c




func is_lured(o: Organism) -> bool:
	return lure_radius > 0.0 and player != null and player.visible\
	and o.plane_position().distance_to(player.plane_position()) < lure_radius + o.radius\
	and MicroRules.can_engulf(player.size, o.size, player_engulf_ratio)



func attract(at: Vector2, radius: float, tag: StringName) -> void :
	for id in _hash.query_radius(at, radius):
		var c: Organism = _by_id.get(id)
		if c == null or c.frozen or not c.creature.diet.has(tag):
			continue
		var brain: = c.brain as CreatureAIBrain
		if brain != null:
			brain.head_to(at)



func _push_apart(a: Organism, b: Organism, offset: Vector2, dist: float, touch: float) -> void :
	_separate(a, b, offset / dist if dist > 0.001 else Vector2.RIGHT, touch - dist)



func _separate(a: Organism, b: Organism, n: Vector2, overlap: float) -> void :
	var w: = a.size / (a.size + b.size)
	b.set_plane_position(b.plane_position() + n * overlap * w)
	a.set_plane_position(a.plane_position() - n * overlap * (1.0 - w))
	b.velocity += n * overlap * 4.0 * w
	a.velocity -= n * overlap * 4.0 * (1.0 - w)


func _maintain() -> void :
	if player == null:
		return
	var pp: = player.plane_position()
	var despawn_r: = active_radius * 1.4

	var dust: = player.size * (_bands[0].ratio.x if not _bands.is_empty() else 0.0) * 0.5
	for o: Organism in _by_id.values():
		var dist: = o.plane_position().distance_to(pp)
		if not o.frozen and o != _apex and not o.has_meta(&"resident")\
		and (dist > despawn_r or (o.size < dust and dist > view_radius)):
			_release(o)
	var counts: = band_counts()
	for b in _bands:
		var have: = int(counts.get(b.id, 0))
		var wanted: = _band_target(b)
		for n in mini(wanted - have, MAX_SPAWNS_PER_PASS):
			_spawn_band(b)
		if have > wanted * OVERFULL:
			_thin_band(b, have - wanted)
	_maintain_apex()



func _band_target(b: Band) -> int:
	return b.count



func _thin_band(b: Band, extra: int) -> void :
	var pp: = player.plane_position()
	for o: Organism in _by_id.values():
		if extra <= 0:
			return
		if o.frozen or o == _apex or o.has_meta(&"resident") or o.plane_position().distance_to(pp) <= view_radius:
			continue
		if EcosystemPlanner.band_of(o.size / player.size, _band_ranges) == b.id:
			_release(o)
			extra -= 1







func _maintain_apex() -> void :
	var current: = apex()
	if current != null:
		if not current.frozen and current.plane_position().distance_to(player.plane_position()) > active_radius * 1.4:
			_release(current)
			_apex_delay = APEX_RETURN_DELAY
			_seek_delay = APEX_SEEK_DELAY
		return
	if _apex_pool.is_empty() or not apex_enabled:
		return
	_apex = null
	_apex_delay -= MAINTAIN_INTERVAL
	if apex_seeking:
		_seek_delay -= MAINTAIN_INTERVAL
	if _apex_delay > 0.0:
		return
	var pp: = player.plane_position()

	var pool: = _apex_pool.duplicate()
	pool.shuffle()
	for def: CreatureDef in pool:
		var seeks: = apex_seeking and GameState.get_lifetime(StringName("defeated_" + String(def.id))) < 1.0
		var home: = def.home_zone == &"" or (zones != null and zones.is_in(pp, def.home_zone))
		var p: = Vector2.INF
		if home:
			p = zones.sample_in_zone(pp, view_radius * 1.05, view_radius * 1.6, def.home_zone)\
			if def.home_zone != &"" else pp + Vector2.from_angle(randf() * TAU) * view_radius * 1.3
		elif seeks and _seek_delay <= 0.0:
			p = pp + Vector2.from_angle(randf() * TAU) * view_radius * 1.2
		if p == Vector2.INF:
			continue
		spawn_apex(def, p, seeks and not home)
		return




func spawn_apex(def: CreatureDef, p: Vector2, roaming: bool = false) -> Organism:
	var to: = player.plane_position() - p
	_apex = spawn_at(def, player.size * def.apex_size_ratio, p, -1, atan2(to.x, to.y))

	_apex.add_to_group(&"health_bar")
	var brain: = _apex.brain as CreatureAIBrain
	if brain != null:
		brain.roaming = roaming
	_apex_delay = APEX_RETURN_DELAY
	_seek_delay = APEX_SEEK_DELAY
	apex_spawned.emit(def)
	return _apex



func is_apex_roaming() -> bool:
	var a: = apex()
	return a != null and a.brain is CreatureAIBrain and (a.brain as CreatureAIBrain).roaming




func _update_lanes() -> void :
	var used: = {}
	for o: Organism in _by_id.values():
		if o.creature.lunge_windup <= 0.0:
			continue
		var brain: = o.brain as CreatureAIBrain
		var progress: float = brain.windup_progress() if brain != null else -1.0
		if progress < 0.0:
			continue
		var lane: MeshInstance3D = _lanes.get(o)
		if lane == null:
			lane = _take_lane()
			_lanes[o] = lane
		used[o] = true
		var length: float = o.creature.lunge_reach(o.radius) + o.radius * 2.0
		var dir: Vector2 = brain.lunge_dir if brain.lunge_dir != Vector2.ZERO else o.facing()
		var mid: Vector2 = o.plane_position() + dir * length * 0.5
		lane.visible = true
		lane.position = Vector3(mid.x, _lane_height(mid, o), mid.y)
		lane.basis = Basis(Vector3.UP, atan2(dir.x, dir.y)) * Basis.from_scale(Vector3(o.radius * 2.2, 1.0, length))
		(lane.material_override as ShaderMaterial).set_shader_parameter(&"progress", progress)
	for o in _lanes.keys():
		if not used.has(o):
			var lane: MeshInstance3D = _lanes[o]
			lane.visible = false
			_lane_pool.append(lane)
			_lanes.erase(o)


func _take_lane() -> MeshInstance3D:
	if not _lane_pool.is_empty():
		return _lane_pool.pop_back()
	var lane: = MeshInstance3D.new()
	var plane: = PlaneMesh.new()
	plane.size = Vector2.ONE
	lane.mesh = plane
	var mat: = ShaderMaterial.new()
	mat.shader = LANE_SHADER
	lane.material_override = mat
	add_child(lane)
	return lane


func _spawn_band(b: Band) -> void :
	if player == null:
		return
	var small: = b.id == &"prey" or b.id == &"swarm"
	var pick: Dictionary = EcosystemPlanner.pick(_pool, player.size * b.ratio.x, player.size * b.ratio.y, not small)
	if pick.is_empty():
		return
	var def: CreatureDef = pick.def
	var kind: = &"predator" if def.role == CreatureDef.Role.PREDATOR else &"prey"
	var center: = player.plane_position()
	var r_max: = view_radius * 1.5 if b.near else active_radius
	var p: = zones.sample_point(center, view_radius, r_max, kind) if zones != null\
	else center + Vector2.from_angle(randf() * TAU) * randf_range(view_radius, r_max)
	spawn_at(def, float(pick.size), p)




func _prewarm(defs: Array) -> void :
	BodyLibrary.prewarm(defs)


func _random_variant(def: CreatureDef) -> int:
	return BodyLibrary.random_index(def)



func _radius_for(size: float) -> float:
	return MicroRules.radius_for_size(size)



func _mouth_of(c: Organism) -> Vector2:
	var variant: BodyVariant = (c.body as CellBody).variant if c.body is CellBody else null
	return variant.mouth_point() if variant != null else Vector2(0.0, 1.0)


func _flash(c: Organism) -> void :
	if c.body != null and c.body.has_method(&"hit_flash"):
		c.body.call(&"hit_flash")



func _lane_height(_at: Vector2, o: Organism) -> float:
	return -0.04 * o.radius


func _create(def: CreatureDef, variant: int) -> Organism:
	var c: = Organism.new()
	c.creature = def
	c.stat_source = def.get_stat
	c.set_meta(&"variant", variant)
	c.health_bar = true
	add_child(c)
	var body: = CellBody.new()
	c.add_child(body)
	var v: = BodyLibrary.get_variant(def, variant)
	c.shape = v.shape
	body.setup(BodyLibrary.tint(def.body_color, v), BodyLibrary.tint(def.inner_color, v), 
		BodyLibrary.tint(def.rim_color, v), false, _pool_key(def, variant))
	body.set_variant(v)

	var box: = v.mesh.get_aabb() if v.mesh != null else AABB()
	if box.size.z > box.size.x * LONG_BODY:
		body.bend_species(SPECIES_BEND)
	c.body = body
	c.set_brain(CreatureAIBrain.new())
	return c


func _untrack(c: Organism) -> void :
	var id: = c.get_instance_id()
	_by_id.erase(id)
	_hash.remove(id)


func _release(c: Organism) -> void :
	if c == _apex:
		_apex = null
	_untrack(c)
	_pool_organism(c)


func _pool_organism(c: Organism) -> void :
	c.remove_from_group(&"health_bar")
	for key: StringName in [&"resident", &"friendly", &"spared", &"nest_site", &"epic", &"following"]:
		if c.has_meta(key):
			c.remove_meta(key)
	if c.has_meta(&"marker_kind") and not c.has_meta(&"elite"):
		c.remove_meta(&"marker_kind")
		c.remove_from_group(&"hud_marker")
	if c.has_meta(&"elite"):
		c.remove_meta(&"elite")
		c.remove_meta(&"marker_kind")
		c.remove_from_group(&"hud_marker")
		if c.body.has_method(&"set_elite"):
			c.body.call(&"set_elite", false)
	c.poison_time = 0.0
	c.poison_dps = 0.0
	c.visible = false
	c.process_mode = Node.PROCESS_MODE_DISABLED
	var key: = _pool_key(c.creature, int(c.get_meta(&"variant", 0)))
	if not _pools.has(key):
		_pools[key] = []
	(_pools[key] as Array).append(c)


static func _pool_key(def: CreatureDef, variant: int) -> StringName:
	return StringName("%s:%d" % [def.id, variant])



func _begin_engulf(c: Organism, eater: Organism) -> void :
	_untrack(c)
	c.frozen = true
	_dying.append({"organism": c, "eater": eater, "t": 0.0, "from": c.position, "scale": c.body.scale})


func _animate_dying(delta: float) -> void :
	var i: = _dying.size() - 1
	while i >= 0:
		var d: Dictionary = _dying[i]
		var c: Organism = d.organism
		var eater: Organism = d.eater
		var t: = minf(float(d.t) + delta / ENGULF_TIME, 1.0)
		d.t = t
		var target: = eater.position if is_instance_valid(eater) else c.position
		c.position = (d.from as Vector3).lerp(target, t * t)
		c.body.scale = (d.scale as Vector3) * (1.0 - t * 0.9)
		if t >= 1.0:
			_dying.remove_at(i)
			_pool_organism(c)
		i -= 1


func _rebuild_hash(cell: float) -> void :
	_hash = SpatialHash.new(maxf(cell, 2.0))
	for id in _by_id:
		_hash.insert(id, (_by_id[id] as Organism).plane_position())
