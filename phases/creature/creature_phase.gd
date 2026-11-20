class_name CreaturePhase
extends Node3D


























const PHASE_ID: = &"creature"
const SAVE_KEY: = &"creature"

const HEARTBEAT_MAX_RATE: = 50.0

const MAX_WEB_LINES: = 1080.0


const GROUND_RADII: = 600.0
const SEA_BEHIND_RADII: = 4.0
const BIOME_SEED: = 2026

const START_ZONE: = &"shoreline"

const MOON_COLOR: = Color(0.62, 0.72, 1.0)
const MOON_ENERGY: = 0.6
const NIGHT_SKY_TOP: = Color(0.025, 0.04, 0.1)
const NIGHT_SKY_HORIZON: = Color(0.07, 0.09, 0.17)
const DUSK_SKY_HORIZON: = Color(0.98, 0.52, 0.3)
const NIGHT_AMBIENT: = Color(0.42, 0.5, 0.78)
const NIGHT_AMBIENT_ENERGY: = 0.7
const NIGHT_HAZE: = Color(0.1, 0.13, 0.24)

const LIGHT_STEP: = 0.01

const FOOD_HEIGHT: = 0.12
const OPENING: = [
	["Air. Thin, dry, too bright.", 1.6], 
	["The water let go of you.", 1.6], 
	["Something under you pushes back. You push against it.", 1.8], 
	["You are heavy here.", 1.4], 
]
const OPENING_DELAY: = 3.0
const RETURN_LINE: = "The tide still breaks behind you."
const STOOD_UP_FLAG: = &"creature:stood_up"

const FIN_SURGE: = 0.72
const FIRST_LEGS: = &"lobe_fins"
const WALKING_LEGS: = &"sprawling_legs"

const SEEDED_FLAG: = &"creature:parts_seeded"
const SWAP_COOLDOWN: = 5.0


const DOWNED_TIME: = 3.0
const DOWNED_LOSS: = 0.1
const WAKE_PROTECTION: = 2.0

const ATTACK: = &"attack"


const MOUTH_ATTACK: = [0.8, 0.35, 0.9, 5.0]
const HAND_ATTACK: = [0.6, 0.0, 0.7, 6.0]
const HAND_PER_STRIKE: = 0.15
const BODY_ATTACK: = [0.35, 0.3, 1.2, 8.0]


const KIN_MIN: = 4
const KIN_MAX: = 6
const GENERATION_DNA_PER_KIN: = 1.0
const HATCH_TIME: = 3.5

const COURT_WALK: = 1.4
const NEST_LINE: = "Something smells like you."

var def: CreaturePhaseDef
var player: Organism
var player_body: CreatureBody
var player_brain: PlayerBrain

var control: ControlBrain


var instinct_estimate: = InstinctEstimator.new()
var player_estimate: = InstinctEstimator.new()
var _instinct_source: = InstinctSource.new()


var dna_at_landing: = -1.0
var camera_rig: OrbitCamera
var dof: LandDof
var food_field: FoodField
var sun: DirectionalLight3D

var mass: = 20.0
var mass0: = 20.0
var growth_level: = 0

var reserve_bonus: = 0.0
var opening_seen: = false
var begun: = false

var land_seed: = BIOME_SEED



var design: PrimBody
var hue: = 0.0
var layouts: = {"active": empty_layout(), "idle": empty_layout()}
var equipped: = "active"
var diet: StringName = Diet.GENERALIST

var diet_lock: StringName = &""


var grove: Grove
var _grove_saved: Array = []

var _saved_at: = 0.0


const CARNIVORE_SLOW: = 0.8
const CARNIVORE_SLOW_SECONDS: = 2.0
const OMNIVORE_MUSHROOMS: = 1.25

const MARROW_DNA: = 10.0

const HERD_RADII: = 8.0

const CUD_SECONDS: = 60.0

const MIXED_MS: = 60000

const FRUIT: = &"fallen_fruit"



const DIG_VALUE: = 10000.0
const DIG_CACHE_CHANCE: = 0.25
const DIG_CACHE_MULT: = 4.0
const DIG_SKELETON_CHANCE: = 0.08
var _cud: = 0.0
var _chew_timer: = 0.0
var _last_meat_ms: = 0
var _last_plant_ms: = 0
var legs: Array:
	get:
		return layouts[equipped].legs
	set(value):
		layouts[equipped].legs = value
var parts: Array:
	get:
		return layouts[equipped].parts
	set(value):
		layouts[equipped].parts = value
var organs: Array:
	get:
		return layouts[equipped].organs
	set(value):
		layouts[equipped].organs = value
var skeletons: SkeletonField
var digs: DigField
var terrain: LandTerrain

var plant_field: LandFlora

var plant_meals: PlantMeals
var vision: VisionFilter

var tiers: Array = []
var current_tier: CreatureTierDef
var zones: LandMap

var day: TimeOfDay
var day_anchor: = 0.0

var darkness: = 0.0
var _mouth_tags: Array = []
var _swap_cooldown: = 0.0
var _env: Environment
var _sea: MeshInstance3D
var _shown_light: = -1.0
var _sight_loss: = -1
var _slow_applied: = -1.0

var _night_sight: = -1
var _heartbeat_tokens: = HEARTBEAT_MAX_RATE
var _cells: = CellSource.new()
var _in_opening: = false
var _editor: CreatureEditor


var creature_field: LandCreatureField

var carcasses: CarcassField
var events: LandEvents


var nest: Nest
var nest_found: = false
var nest_at: = Vector2.ZERO


var migrating: = false
var migrate_to: = Vector2.INF
var nest_inland: = false
var generation: = 1
var _courting: = false
var _egg: Node3D
var _hatch_left: = 0.0



var young: = 0
var eggs: Array[float] = []
var pack_called: = false

var brain_level: = 0
var _brood: = BroodSource.new()
var _pack_cooldowns: = {}

var _fight_target: Organism
var weapons: = PlayerWeapons.new()
var abilities: AbilitySet
var effects: Node3D
var _carrion_def: FoodDef
var _scraps_def: FoodDef

var _downed: = 0.0

var nests: NestSites

var awakening: AwakeningSequence
var night_override: = -1.0
var _cinematic: = false
var cinematic: bool:
	get: return _cinematic
	set(v): set_cinematic(v)
var _allies: = AllySource.new()
var _ally_pack: Array[Organism] = []




class CellSource:
	extends RefCounted
	var phase: CreaturePhase

	func get_income_source_id() -> StringName:
		return &"cells"

	func get_online_rates() -> Dictionary:
		return {&"biomass": phase.cell_rate(false)}

	func get_offline_rates() -> Dictionary:
		return {&"biomass": phase.cell_rate(true)}

	func credits_online() -> bool:
		return true




class InstinctSource:
	extends RefCounted
	var phase: CreaturePhase

	func get_income_source_id() -> StringName:
		return &"instinct"

	func get_offline_rates() -> Dictionary:
		var rate: = phase.instinct_offline_rate()
		return {&"biomass": rate} if rate > 0.0 else {}

	func credits_online() -> bool:
		return false



class AllySource:
	extends RefCounted
	var phase: CreaturePhase

	func get_income_source_id() -> StringName:
		return &"allies"

	func get_online_rates() -> Dictionary:
		var rate: = phase.ally_rate()
		return {&"biomass": rate} if rate > 0.0 else {}

	func get_offline_rates() -> Dictionary:
		return get_online_rates()

	func credits_online() -> bool:
		return true



class BroodSource:
	extends RefCounted
	var phase: CreaturePhase

	func get_income_source_id() -> StringName:
		return &"brood"

	func get_online_rates() -> Dictionary:
		return {&"biomass": phase.brood_rate_each() * phase.home_count()}

	func get_offline_rates() -> Dictionary:
		return {&"biomass": phase.brood_rate_each() * phase.brood_count()}

	func credits_online() -> bool:
		return true


func _ready() -> void :
	def = ContentDB.get_def(&"PhaseDef", PHASE_ID) as CreaturePhaseDef
	add_to_group(&"phase")
	for t in ContentDB.for_phase(&"TierDef", PHASE_ID):
		if t is CreatureTierDef:
			tiers.append(t)
	tiers.sort_custom( func(a: TierDef, b: TierDef) -> bool: return a.index < b.index)
	_build_environment()
	_build_player()
	_build_food()
	_build_life()
	_build_nest()
	_build_land()
	awakening = AwakeningSequence.new()
	awakening.name = "Awakening"
	add_child(awakening)
	awakening.finished.connect(_on_awakening_finished)
	EventBus.phase_exit_requested.connect(begin_exit)
	EventBus.phase_sandbox_requested.connect(end_exit)
	SaveManager.register(SAVE_KEY, self)
	if not begun:
		_begin_stage()

	if day_anchor <= 0.0:
		day_anchor = Time.get_unix_time_from_system()
	day = def.time_of_day(day_anchor)
	GameState.set_phase_value(&"daylight_avg", day.average_daylight())

	if not Evolution.loadout.is_unlocked(FIRST_LEGS):
		Evolution.grant(FIRST_LEGS)
	inherit_parts()
	if design == null:
		design = cell_design()
		legs = default_legs(design)
	center_unmirrored(design, layouts.values())
	for key in layouts:
		limbs_out_of_parts(layouts[key])
		settle_layout(design, layouts[key])
	if not GameState.has_flag(SEEDED_FLAG):
		GameState.set_flag(SEEDED_FLAG)
		_seed_parts_from_cell()
	Evolution.copies_provider = copies
	Stats.set_source(&"stage:creature", [
		{"stat": &"water_drag", "op": StatModifierEffect.Op.MULT, "value": def.ground_drag_mult}, 
		{"stat": &"thrust", "op": StatModifierEffect.Op.MULT, "value": def.ground_thrust_mult}, 
		{"stat": &"engulf_ratio", "op": StatModifierEffect.Op.MULT, "value": def.swallow_ratio_mult}, 
		{"stat": &"move_speed", "op": StatModifierEffect.Op.MULT, "value": def.land_speed_mult}, 
	])
	_cells.phase = self
	OfflineProgress.register_source(_cells)
	_brood.phase = self
	OfflineProgress.register_source(_brood)
	_instinct_source.phase = self
	OfflineProgress.register_source(_instinct_source)
	_allies.phase = self
	OfflineProgress.register_source(_allies)
	_apply_fates()
	control.instinct.food = food_field
	control.instinct.creatures = creature_field


	control.instinct.commit = INSTINCT_COMMIT
	control.instinct.arrive_radii = INSTINCT_ARRIVE_RADII

	control.instinct.swallowable = false
	if dna_at_landing < 0.0:
		dna_at_landing = GameState.get_lifetime(&"dna_earned")
	brain_level = brain_level_for(brain_dna())
	_apply_brain()
	EventBus.absorb_requested.connect(heartbeat)
	EventBus.parts_changed.connect(_maybe_stand_up)
	EventBus.parts_changed.connect(_refresh_diet)
	EventBus.parts_changed.connect( func() -> void : _night_sight = -1)
	EventBus.stat_changed.connect( func(stat: StringName, _value: float) -> void :
		if stat == &"night_sight":
			_night_sight = -1
		elif stat == &"max_hp_mult":
			_update_max_hp(false)
		elif stat == &"zoom_range":
			_apply_mass())
	_apply_design()
	_apply_mass()
	_settle_saved_places()
	_update_day(true)
	camera_rig.snap()
	food_field.initial_fill(player.radius * 3.0)
	_maybe_stand_up()
	_update_max_hp(true)
	if nest_found:
		_show_nest()


		_hatch_eggs.call_deferred(true)

		if _saved_at > 0.0:
			grove.catch_up.call_deferred(mass, _saved_at)
		if migrating:
			_arrive_inland.call_deferred(true)
	_start_opening.call_deferred()
	_warm_shaders()
	_cap_resolution()
	get_viewport().size_changed.connect(_cap_resolution)





func _cap_resolution() -> void :
	if not OS.has_feature("web"):
		return
	var lines: = float(DisplayServer.window_get_size().y)
	get_viewport().scaling_3d_scale = clampf(MAX_WEB_LINES / maxf(lines, 1.0), 0.25, 1.0)





func _warm_shaders() -> void :
	var cam: = camera_rig.camera
	var holder: = Node3D.new()
	holder.name = "ShaderWarmup"
	cam.add_child(holder)
	holder.position = Vector3(0.0, 0.0, - cam.near * 4.0)
	var spray: = StandardMaterial3D.new()
	spray.roughness = 0.35
	var leaf: = StandardMaterial3D.new()
	leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
	var bitten: = ShaderMaterial.new()
	bitten.shader = CarcassField.SKIN_BITTEN
	var plant: = ShaderMaterial.new()
	plant.shader = PlantMeals.SHADER
	for mat: Material in [spray, leaf, bitten, plant]:
		var m: = MeshInstance3D.new()
		var quad: = QuadMesh.new()
		quad.size = Vector2.ONE * cam.near * 0.01
		m.mesh = quad
		m.material_override = mat
		holder.add_child(m)
	get_tree().create_timer(0.5).timeout.connect(holder.queue_free)


func _exit_tree() -> void :
	SeeThrough.update(Vector3.ZERO, 0.0)
	get_viewport().scaling_3d_scale = 1.0
	SaveManager.unregister(SAVE_KEY, self)
	OfflineProgress.unregister_source(_cells)
	OfflineProgress.unregister_source(_brood)
	OfflineProgress.unregister_source(_instinct_source)
	OfflineProgress.unregister_source(_allies)
	if Evolution.copies_provider == Callable(self, &"copies"):
		Evolution.copies_provider = Callable()
	for source: StringName in [&"stage:creature", &"gait", &"diet", &"night", &"night:vision", &"pack", &"brain", &"trophies", 
			&"event:warm_rock", &"event:tar", &"effect:adrenaline"]:
		Stats.remove_source(source)





func _begin_stage() -> void :
	var figures: = _figures()
	mass0 = def.start_mass(float(figures.get("size", def.emergence_size)))
	mass = mass0
	growth_level = 0
	var carried: = Economy.get_amount(&"biomass")
	reserve_bonus = def.reserve_bonus(carried)
	if carried > def.biomass_carry_cap:
		Economy.spend({&"biomass": carried - def.biomass_carry_cap}, &"heritage")
	Evolution.grant(FIRST_LEGS)
	land_seed = randi_range(1, 999999)

	day_anchor = Time.get_unix_time_from_system()
	begun = true
	SaveManager.request_save()



func _figures() -> Dictionary:
	return GameState.heritage_of(PHASE_ID).get("stage", {})




func cell_rate(offline: bool) -> float:
	var figures: = _figures()
	var processes: = float(figures.get("processes", 0.0))
	var colony: = float(figures.get("colony", 0.0))
	var online: = processes + colony
	if online <= 0.0:
		return 0.0
	var base: float = def.carried_cells(online, float(figures.get("size", 0.0)))
	if offline:
		base *= (processes * float(figures.get("process_offline_eff", 0.2)) + colony) / online
	return base * def.metabolism_scale(mass, mass0) * Stats.get_value(&"cell_metabolism_mult") * (1.0 + reserve_bonus)


func _process(delta: float) -> void :
	var dt: = TimeManager.sim_delta(delta)
	_heartbeat_tokens = minf(_heartbeat_tokens + HEARTBEAT_MAX_RATE * delta, HEARTBEAT_MAX_RATE)
	if _hatch_left > 0.0:
		_hatch_left -= delta
		if _hatch_left <= 0.0:
			_hatch()
	_crawl(dt)
	_update_rush(delta)
	var at: = player.plane_position()
	food_field.center = at
	plant_field.center = at
	if not player.frozen:

		for item in food_field.consume_touching(player, food_reach(), [], _digests, dt):
			_eat(item.def as FoodDef, float(item.value))
		_eat_carcasses(dt)
		_eat_plants(dt)
	_chew(dt)
	_keep_carcasses(dt)
	_update_life(dt)
	_update_brood(dt)
	_update_mind(dt)
	_update_land(dt)
	_swap_cooldown = maxf(_swap_cooldown - delta, 0.0)
	terrain.follow(at)
	_follow_sea(at)
	_update_day()

	plant_field.fade_between(camera_rig.camera.global_position, player.global_position + Vector3.UP * player.radius)

	SeeThrough.update(player_body.global_position + Vector3.UP * player.radius * 0.5, player.bound_radius())
	GameState.set_phase_value(&"size", mass)
	GameState.set_phase_value(&"grow_cost", grow_cost())




func _crawl(_dt: float) -> void :
	if not player_body.rig.belly_drags:
		player.boost = 1.0
		return

	player.boost = FIN_SURGE + (1.0 - FIN_SURGE) * pow(sin(TAU * player_body.rig.phase), 2.0)


func _moving() -> bool:
	return player_brain.enabled and not player_brain.senseless\
	and Input.get_vector("move_left", "move_right", "move_up", "move_down") != Vector2.ZERO


func _eat(food: FoodDef, value: float) -> void :
	var amount: = value * MicroRules.food_mult(food.tags, Stats.get_value, _diet_mult())
	if diet == Diet.OMNIVORE and food.id == &"mushroom":
		amount *= OMNIVORE_MUSHROOMS
	if food.id == FRUIT:
		amount *= Stats.get_value(&"fruit_mult")
	amount = _after_meal(&"meat" if food.has_tag(&"meat") else &"plant", amount)
	_credit(amount)
	GameState.add_lifetime(&"food_eaten", 1.0)
	GameState.add_lifetime(&"biomass_grazed" if not food.has_tag(&"meat") else &"biomass_hunted", amount)
	if food.dna > 0.0:

		var tier: = current_tier.index if current_tier != null else 1
		var dna: = MicroRules.seed_dna(food.dna, tier) * Stats.get_value(&"dna_gain_mult")\
		* (Stats.get_value(&"seed_dna_mult") if food.has_tag(&"plant") else 1.0)\
		* _diet_mult()
		Economy.add(&"dna", dna, &"seed")
		EventBus.toast_requested.emit("%s: +%s DNA" % [food.get_title(), NumberFormatter.format(dna)])
	EventBus.food_eaten.emit(food.id, amount)




func grow_cost() -> float:
	return def.grow_cost(growth_level) * Stats.get_value(&"grow_cost_mult")


func can_grow() -> bool:
	return Economy.can_afford({&"biomass": grow_cost()})



func grow() -> bool:
	if _in_opening or not Economy.spend({&"biomass": grow_cost()}, &"grow"):
		return false
	var old_base: = camera_rig.base_distance
	growth_level += 1
	mass = def.mass_at(mass0, growth_level)
	GameState.add_lifetime(&"grows", 1.0)
	_apply_mass()
	camera_rig.play_growth(old_base, 0.9)
	player_body.pulse()
	SaveManager.request_save()
	return true





func cell_design() -> PrimBody:
	var variant: = BodyVariant.for_plan(Evolution.loadout.body)
	return PrimBody.from_circles(variant.shape.circles) if variant.shape != null else PrimBody.default_creature()




static func default_legs(body: PrimBody, part: StringName = FIRST_LEGS) -> Array:
	var box: = body.bounds()
	var out: Array = []
	for end: float in [0.5, -0.45]:
		var z: = box.get_center().z + box.size.z * 0.5 * end
		var y: = box.get_center().y - box.size.y * 0.15
		var hit: Variant = body.raycast(Vector3(box.end.x + 1.0, y, z), Vector3.LEFT)
		if hit != null:
			out.append({"part": part, "p": hit, "mirror": true})
	return out



func _apply_design() -> void :
	var layout: Dictionary = layouts[equipped]
	if creature_field != null:
		creature_field.player_weapons = weapons
	player_body.set_design(design, CreatureEditor._with_defs(legs), false, float(layout.get("ground", NAN)))

	for key in layouts:
		LegChain.complete_layout(layouts[key], design, player_body.norm, player_body.bottom())
	player_body.set_parts(parts_with_defs(parts))
	player_body.set_colors(CreatureBody.hued(player_colors(), hue))
	player.shape = player_body.shape
	weapons.rebuild_placed(parts_with_defs(parts), player_body.norm)
	if nest != null and nest_found:
		nest.set_look(design, CreatureEditor._with_defs(legs), float(layout.get("ground", NAN)), parts_with_defs(parts), 
			CreatureBody.hued(player_colors(), hue))
	_apply_gait()
	Evolution.apply()
	_refresh_diet()



static func parts_with_defs(list: Array) -> Array:
	var out: Array = []
	for i in list.size():
		var l: Dictionary = list[i]
		var def: = ContentDB.get_def(&"PartDef", StringName(str(l.get("part", "")))) as PartDef
		if def != null:
			out.append({"def": def, "p": l.get("p", Vector3.ZERO), "n": l.get("n", Vector3.UP), 
				"mirror": (l.get("mirror", false) == true), "level": Evolution.loadout.level_of(def.id), 
				"size": float(l.get("size", 1.0)), "spin": float(l.get("spin", 0.0)), "index": i})
	return out




func copies() -> Dictionary:
	return count_copies(layouts[equipped])


static func count_copies(layout: Dictionary) -> Dictionary:
	var out: = {}
	for key in ["legs", "parts"]:
		for l: Dictionary in layout.get(key, []):
			var id: = StringName(str(l.get("part", "")))
			var n: = 2 if (l.get("mirror", false) == true) and absf((l.get("p", Vector3.ZERO) as Vector3).x) > 0.02 else 1
			out[id] = int(out.get(id, 0)) + n
	for id in layout.get("organs", []):
		out[StringName(str(id))] = int(out.get(StringName(str(id)), 0)) + 1
	return out



static func complexity(body: PrimBody, layout: Dictionary) -> int:
	var n: = body.shapes.size() if body != null else 0
	var c: = count_copies(layout)
	for id in c:
		var def: = ContentDB.get_def(&"PartDef", id) as PartDef
		if def != null and not def.is_internal():
			n += int(c[id])
	return n



static func skill_levels(layout: Dictionary) -> Dictionary:
	var out: = {}
	var c: = count_copies(layout)
	for id in c:
		var def: = ContentDB.get_def(&"PartDef", id) as PartDef
		if def == null:
			continue
		for skill in def.skills:
			out[skill] = int(out.get(skill, 0)) + def.skill_level(skill, Evolution.loadout.level_of(def.id)) * int(c[id])
	return out






static func inherit_parts() -> void :
	for def: PartDef in ContentDB.active(&"PartDef"):
		if def.ancestor == &"":
			continue
		var level: = lineage_level(def.ancestor)
		if level > 0 and Evolution.loadout.level_of(def.id) < level:
			Evolution.loadout.set_level(def.id, level)
	SaveManager.request_save()



static func lineage_level(id: StringName) -> int:
	var best: = Evolution.loadout.level_of(id)
	for def: PartDef in ContentDB.for_phase(&"PartDef", &"micro"):
		if def.ancestor == id:
			best = maxi(best, Evolution.loadout.level_of(def.id))
	return best




static func descendant_of(ancestor: StringName) -> PartDef:
	for def: PartDef in ContentDB.active(&"PartDef"):
		if def.ancestor == ancestor:
			return def
	var earlier: = ContentDB.get_def(&"PartDef", ancestor) as PartDef
	if earlier != null and earlier.ancestor != &"" and earlier.ancestor != ancestor:
		return descendant_of(earlier.ancestor)
	return null





func _seed_parts_from_cell() -> PackedStringArray:
	var notes: = PackedStringArray()
	var variant: = BodyVariant.for_plan(Evolution.loadout.body)
	var placed: Dictionary = Evolution.loadout.placed()
	var box: = design.bounds()
	var far: = box.size.length() + 1.0
	var found: Array = []
	for socket in placed:
		var land: = descendant_of(StringName(str(placed[socket])))
		if land == null:
			notes.append("%s: %s has no land form" % [socket, placed[socket]])
			continue
		if land.is_internal():
			if organs.size() < organ_slots():
				organs.append(land.id)
				notes.append("%s: %s → %s (organ)" % [socket, placed[socket], land.id])
			else:
				notes.append("%s: %s → no organ slot left" % [socket, placed[socket]])
			continue
		var frame: Dictionary = variant.socket_transform(StringName(str(socket)))
		var at: Vector3 = frame.position
		var dir: = Vector3(at.x, 0.0, at.z)
		dir = dir.normalized() if dir.length_squared() > 0.0001 else Vector3.FORWARD
		var from: = box.get_center() + dir * far + Vector3(0.0, box.size.y * 0.1, 0.0)
		var hit: Variant = design.raycast(from, - dir, far * 2.0)
		if hit == null:
			notes.append("%s: %s → %s missed the body" % [socket, placed[socket], land.id])
			continue
		notes.append("%s: %s → %s" % [socket, placed[socket], land.id])
		found.append({"part": land.id, "p": hit, "n": design.normal(hit), "mirror": false})

	var used: = {}
	for i in found.size():
		if used.has(i):
			continue
		var a: Dictionary = found[i]
		for j in range(i + 1, found.size()):
			var b: Dictionary = found[j]
			if used.has(j) or b.part != a.part:
				continue
			var pa: Vector3 = a.p
			var pb: Vector3 = b.p
			if absf(pa.x + pb.x) < 0.15 and absf(pa.z - pb.z) < 0.25:
				used[j] = true
				a.mirror = true
				if pa.x < 0.0:
					a.p = Vector3( - pa.x, pa.y, pa.z)
					a.n = Vector3( - (a.n as Vector3).x, (a.n as Vector3).y, (a.n as Vector3).z)
				break
		parts.append(a)

	limbs_out_of_parts(layouts[equipped])
	var other: = "idle" if equipped == "active" else "active"
	layouts[other] = layouts[equipped].duplicate(true)
	return notes




func _refresh_diet() -> void :
	var by_mouths: = Evolution.diet()
	_mouth_tags = Evolution.mouth_tags()



	if diet_lock == &"" and by_mouths != Diet.GENERALIST and begun:
		diet_lock = by_mouths
		SaveManager.request_save()
	diet = diet_lock if diet_lock != &"" else by_mouths

	if diet_lock != &"" and not GameState.has_flag(StringName("diet:%s" % diet_lock)):
		GameState.set_flag(StringName("diet:%s" % diet_lock))
		Unlocks.check_now()
	if creature_field != null:
		creature_field.player_grazer = diet == Diet.HERBIVORE
	if events != null:
		events.diet = diet_lock
	if digs != null:
		digs.active = diet == Diet.OMNIVORE
		digs.dig_speed = (2.0 if Evolution.count_placed(&"digging_claws") > 0 else 1.0)\
		* (1.5 if Evolution.count_placed(&"digging_snout") > 0 else 1.0)
	Stats.set_source(&"diet", MicroRules.diet_perks(diet, Stats.get_value))
	if creature_field != null:
		creature_field.player_can_engulf = Diet.can_engulf(diet)
	if food_field != null:
		food_field.refresh_edibility()


func _digests(food: FoodDef) -> bool:
	return Diet.digests(diet, food.tags)






func _after_meal(kind: StringName, amount: float) -> float:
	var now: = Time.get_ticks_msec()
	_cud += amount * Stats.get_value(&"gut_echo_share")
	if kind == &"meat":
		_last_meat_ms = now
	else:
		_last_plant_ms = now
		_cud += amount * Stats.get_value(&"cud_share")
	var mixed: = _last_meat_ms > 0 and _last_plant_ms > 0 and now - mini(_last_meat_ms, _last_plant_ms) <= MIXED_MS
	return amount * (1.0 + Stats.get_value(&"opportunist_bonus")) if mixed else amount



func _chew(dt: float) -> void :
	if _cud <= 0.0:
		return
	_chew_timer += dt
	if _chew_timer < 1.0:
		return
	var pay: = _cud * minf(_chew_timer / CUD_SECONDS, 1.0)
	_chew_timer = 0.0
	_cud -= pay
	if _cud < 1.0:
		pay += _cud
		_cud = 0.0
	_credit(pay)




func _diet_mult() -> float:
	return Diet.mult(diet, minf(def.omnivore_mult + Stats.get_value(&"omnivore_share_bonus"), 1.0), _mouth_tags)




func allows_part(part: PartDef) -> bool:
	if part == null or part.diet_tag == &"" or diet_lock == &"" or diet_lock == Diet.OMNIVORE:
		return true
	match diet_lock:
		Diet.CARNIVORE:
			return part.diet_tag == &"meat"
		Diet.HERBIVORE:
			return part.diet_tag == &"plant"
	return true



func _on_player_struck(target: Organism, _damage: float, _kind: int) -> void :
	if diet != Diet.CARNIVORE or target == null:
		return
	target.boost = minf(target.boost, CARNIVORE_SLOW) if target.boost_time > 0.0 else CARNIVORE_SLOW
	target.boost_time = maxf(target.boost_time, CARNIVORE_SLOW_SECONDS)



func swap_layout() -> bool:
	if _swap_cooldown > 0.0 or _in_opening:
		return false
	equipped = "idle" if equipped == "active" else "active"
	_swap_cooldown = SWAP_COOLDOWN
	_apply_design()
	EventBus.toast_requested.emit("%s layout" % equipped.capitalize())
	SaveManager.request_save()
	return true



func found_part(part: PartDef) -> void :
	GameState.set_flag(SkeletonField.found_flag(part.id))
	Unlocks.check_now()
	EventBus.toast_requested.emit("A skeleton in the sand: you found %s! Unlock it in the Creature Editor (V)." % part.get_title())
	EventBus.sound_requested.emit(&"dna")
	SaveManager.request_save()




func _apply_gait() -> void :
	var g: = gait(CreatureEditor._with_defs(legs), def, player_body.shape.bound if player_body.shape != null else 1.0)
	Stats.set_source(&"gait", [
		{"stat": &"move_speed", "op": StatModifierEffect.Op.MULT, "value": g.speed}, 
		{"stat": &"turn_rate", "op": StatModifierEffect.Op.MULT, "value": g.turn}, 
	])




static func gait(placed: Array, tuning: CreaturePhaseDef, bound: float = 1.0) -> Dictionary:
	var best_speed: = tuning.legless_speed
	var best_turn: = 1.0
	var pairs: = 0.0
	var any: = false
	for l: Dictionary in placed:
		var leg: LegPartDef = l.def
		if LegChain.is_free(leg):
			continue
		if not any or leg.land_speed > best_speed:
			best_speed = leg.land_speed
			best_turn = leg.land_turn
		any = true
		if leg.style == LegPartDef.Style.LEG:
			pairs += 1.0 if ("mirror" in l and l.mirror) else 0.5
	var extra: = clampf(pairs - 1.0, 0.0, float(tuning.max_extra_pairs))
	var reach: = clampf(sqrt(maxf(bound, 1.0)), 1.0, tuning.max_reach_speed)
	return {"speed": best_speed * (1.0 + tuning.extra_pair_speed * extra) * reach, "turn": best_turn}




func _maybe_stand_up() -> void :
	if GameState.has_flag(STOOD_UP_FLAG) or not Evolution.loadout.is_unlocked(WALKING_LEGS):
		return
	GameState.set_flag(STOOD_UP_FLAG)
	for l: Dictionary in legs:
		if StringName(str(l.part)) == FIRST_LEGS:
			l.part = WALKING_LEGS

			for k in ["toe", "knee", "ankle", "thick"]:
				l.erase(k)
	layouts[equipped].erase("ground")
	_apply_design()
	EventBus.caption_requested.emit("You stand up.", 4.0)
	SaveManager.request_save()




func open_editor(force: = false) -> void :
	if is_instance_valid(_editor) or _in_opening:
		return
	if nest_found and not force and not _courting:
		court()
		return
	_editor = CreatureEditor.new()
	_editor.closed.connect(_on_editor_closed)
	_editor.setup(design, layouts[equipped], hue, player_colors(), def, cell_design())
	_editor.complexity_budget = complexity_budget()
	_editor.organ_slots = organ_slots()
	_editor.applied.connect( func(body: PrimBody, layout: Dictionary, new_hue: float, copy_to_other: bool) -> void :
		design = body
		layouts[equipped] = layout
		if copy_to_other:
			layouts["idle" if equipped == "active" else "active"] = layout.duplicate(true)
		hue = new_hue
		_apply_design()
		SaveManager.request_save())
	var hud: = get_tree().get_first_node_in_group(&"hud")
	(hud.get_parent() if hud != null else get_tree().root).add_child(_editor)





func heartbeat() -> void :
	if _heartbeat_tokens < 1.0 or _in_opening:
		return
	_heartbeat_tokens -= 1.0
	var amount: = heartbeat_value()
	Economy.add(&"biomass", amount, &"absorb")
	GameState.add_lifetime(&"absorbs", 1.0)
	EventBus.absorbed.emit(amount)
	player_body.pulse()


func heartbeat_value() -> float:
	return Stats.get_value(&"click_power") + Stats.get_value(&"click_share") * Economy.get_steady_rate(&"biomass")




func _build_life() -> void :
	_carrion_def = ContentDB.get_def(&"FoodDef", &"shore_carrion") as FoodDef
	_scraps_def = ContentDB.get_def(&"FoodDef", &"scraps") as FoodDef
	if _carrion_def != null:
		food_field.register_drop(_carrion_def, 192)
	if _scraps_def != null:
		food_field.register_drop(_scraps_def, 48)
	creature_field = LandCreatureField.new()
	creature_field.name = "Creatures"
	creature_field.tuning = def
	creature_field.height_at = terrain.height_at
	creature_field.bounds = land_bounds
	creature_field.player = player
	creature_field.food_field = food_field
	creature_field.player_weapons = weapons
	add_child(creature_field)
	creature_field.engulfed.connect(_on_creature_engulfed)
	creature_field.killed.connect(_on_creature_killed)
	creature_field.fallen.connect(_on_fallen)
	creature_field.struck.connect(_on_player_struck)
	carcasses = CarcassField.new()
	carcasses.name = "Carcasses"
	carcasses.creatures = creature_field
	carcasses.height_at = terrain.height_at
	add_child(carcasses)
	creature_field.carcasses = carcasses
	creature_field.player_bitten.connect(_on_player_bitten)
	creature_field.struck.connect( func(target: Organism, _damage: float, _kind: int) -> void :
		_fight_target = target
		EventBus.sound_requested.emit(&"bite"))
	creature_field.attacked.connect( func(by: Organism) -> void : _fight_target = by)
	effects = Node3D.new()
	effects.name = "Effects"
	add_child(effects)
	abilities = AbilitySet.new()
	abilities.name = "Abilities"
	add_child(abilities)

	abilities.setup(self, ContentDB.for_phase(&"AbilityDef", PHASE_ID), 
		func(id: StringName) -> bool: return id == ATTACK or Evolution.has_ability(id), control.wants_ability)
	events = LandEvents.new()
	events.name = "Events"
	events.player = player
	events.food_field = food_field
	events.creatures = creature_field
	events.height_at = terrain.height_at
	add_child(events)
	events.epic_defeated.connect(_on_epic_defeated)
	events.quarry_downed.connect(_on_quarry_downed)
	events.diet = diet_lock
	creature_field.elite_defeated.connect(_on_rogue_defeated)
	skeletons.golden_found.connect(_golden_skeleton)
	nests = NestSites.new()
	nests.name = "Nests"
	nests.creatures = creature_field
	nests.food_field = food_field
	nests.player = player
	nests.tuning = def
	nests.height_at = terrain.height_at
	nests.dry = func(p: Vector2) -> bool: return zones == null or (zones.is_open(p) and zones.coast_depth(p) > player.radius)
	nests.skill_levels = skill_totals
	nests.clutch_food = ContentDB.get_def(&"FoodDef", &"egg_clutch") as FoodDef
	if nests.clutch_food != null:
		food_field.register_drop(nests.clutch_food, 24)
	add_child(nests)
	nests.seen.connect( func(species: CreatureDef) -> void :
		if not GameState.has_flag(&"creature:den_seen"):
			GameState.set_flag(&"creature:den_seen")
			EventBus.toast_requested.emit("A %s nest. Come close without attacking and answer its displays (keys 1–4) to befriend it, or raid it." % species.get_title())
		Unlocks.check_now())
	nests.answered.connect(_on_answered)
	nests.allied.connect( func(_species: CreatureDef, _at: Vector2) -> void : _apply_fates())
	nests.raided.connect( func(_species: CreatureDef, _at: Vector2) -> void : _apply_fates())
	nests.betrayed.connect( func(_species: CreatureDef, _at: Vector2) -> void :
		_apply_fates()
		_apply_pack())
	creature_field.turned_on.connect(_on_turned_on)




func _update_life(dt: float) -> void :
	if _downed > 0.0:
		_downed -= dt
		if _downed <= 0.0:
			_wake()
	elif not _in_opening:
		weapons.update(player)
		creature_field.resolve_contacts(dt)
		if player.poison_time > 0.0:
			player.poison_time = maxf(player.poison_time - dt, 0.0)
			_hurt(player.poison_dps * dt, false)
		player.regenerate(dt, Stats.get_value(&"hp_regen_pct"), Stats.get_value(&"regen_delay"))
	events.paused = _in_opening or _cinematic
	_update_species()
	abilities.enabled = not player.frozen and not _in_opening
	abilities.input_enabled = player_brain.enabled and not player_brain.senseless and not is_instance_valid(_editor)
	GameState.set_phase_value(&"hp", player.hp)
	GameState.set_phase_value(&"max_hp", player.max_hp)



func _update_max_hp(refill: bool) -> void :
	var fraction: = player.hp / player.max_hp if player.max_hp > 0.0 else 1.0
	player.max_hp = MicroRules.max_hp(mass, Stats.get_value)
	player.hp = player.max_hp if refill or player.max_hp <= 0.0 else player.max_hp * clampf(fraction, 0.0, 1.0)



func _on_creature_engulfed(creature: CreatureDef, size: float, _at: Vector3) -> void :
	var biomass: = _after_meal(&"meat", creature.biomass_value(size) * MicroRules.food_mult(creature.tags, Stats.get_value, 
		_diet_mult()))
	_credit(biomass)
	GameState.add_lifetime(&"prey_eaten", 1.0)
	GameState.add_lifetime(&"biomass_hunted", biomass)
	_defeated(creature)
	EventBus.creature_engulfed.emit(creature.id, biomass, 0.0)






func _on_creature_killed(creature: CreatureDef, size: float, _at: Vector3) -> void :
	if Diet.digests(diet, [&"meat"]) and not MicroRules.can_engulf(mass, size, Stats.get_value(&"engulf_ratio")):
		var share: = clampf(size / (mass * MicroRules.ENGULF_RATIO), KILL_DNA_FLOOR, 1.0)

		var dna: = creature.dna_value(size) * share * Stats.get_value(&"dna_gain_mult")\
		* _diet_mult() * Stats.get_value(&"hunt_dna_mult")
		Economy.add(&"dna", dna, &"hunt")
	GameState.add_lifetime(&"kills", 1.0)
	_defeated(creature)
	EventBus.creature_killed.emit(creature.id)




func _on_fallen(c: Organism, killer: Organism) -> void :
	var k: = carcasses.add_fallen(c)
	if k == null:
		return
	k.yours = killer == player
	if killer != null and killer != player and killer.creature != null:
		creature_field.feed(killer, k)
	creature_field.attract(k.at, creature_field.view_radius, &"meat")






func _eat_carcasses(dt: float) -> void :
	_carcass_bite = maxf(_carcass_bite - dt, 0.0)


	if _carcass_bite > 0.0 or player.frozen or _carrion_def == null or not _digests(_carrion_def)\
	or player_body.bite_pending():
		return
	var mouth: = mouth_world()


	var k: CarcassField.Carcass = null
	var plan: = {}
	for each: CarcassField.Carcass in carcasses.within(Vector2(mouth.x, mouth.z), player.radius * 2.0, _meal):
		var at: = _meal_contact if each == _meal_spot_of\
		and carcasses.reaches(each, mouth, _meal_contact, player.radius, CarcassField.HOME_RADII) else\
		carcasses.touching(each, mouth, player.radius, CarcassField.HOME_RADII)

		plan = carcasses.plan_bite(each, at, player.radius * Stats.get_value(&"bite_size_mult"))
		if not plan.is_empty():
			k = each
			break
	if k == null:
		return

	var pace: = _frenzy_pace()
	_carcass_bite = CARCASS_BITE / pace
	_last_meal_bite = Time.get_ticks_msec()
	_meal_contact = Vector3.INF

	player_body.bite_at(plan.world, func() -> void :
		var share: = carcasses.apply_bite(k, plan)
		if share <= 0.0:
			return

		_frenzy_build()
		var biomass: = _after_meal(&"meat", k.worth * share * _carcass_mult(k))
		_credit(biomass)
		GameState.add_lifetime(&"biomass_hunted", biomass)
		EventBus.food_eaten.emit(&"carcass", biomass)
		EventBus.sound_requested.emit(&"bite")
		if not k.alive():
			_crack_bones(k)
		camera_rig.shake(0.05), pace)



func _among_herd() -> bool:
	if creature_field == null or Stats.get_value(&"herd_cover") <= 0.0:
		return false
	var grazers: = 0
	for c: Organism in creature_field.nearby(player.plane_position(), player.radius * HERD_RADII):
		if c.creature != null and not c.creature.hunts and c.creature.role == CreatureDef.Role.PREY:
			grazers += 1
			if grazers >= 2:
				return true
	return false




func _crack_bones(k: CarcassField.Carcass) -> void :
	var marrow: = Stats.get_value(&"marrow_share")
	if marrow <= 0.0:
		return
	var biomass: = k.worth * marrow * _carcass_mult(k)
	_credit(biomass)
	var tier: = current_tier.index if current_tier != null else 1
	var dna: = MARROW_DNA * marrow * tier * Stats.get_value(&"dna_gain_mult")
	Economy.add(&"dna", dna, &"marrow")
	EventBus.toast_requested.emit("Marrow: +%s Biomass, +%s DNA" % [NumberFormatter.format(biomass), NumberFormatter.format(dna)])





func _eat_plants(dt: float) -> void :
	_plant_bite = maxf(_plant_bite - dt, 0.0)
	if _plant_bite > 0.0 or player.frozen or plant_meals == null or player_body.bite_pending():
		return
	var mouth: = mouth_world()
	var p: LandFlora.Plant = null
	var plan: = {}
	for each in plant_meals.within(Vector2(mouth.x, mouth.z), player.radius * 2.0):
		if each.def.leaf == null or not _digests(each.def.leaf):
			continue
		var at: = _browse_contact if each == _browse_of\
		and plant_meals.reaches(each, mouth, _browse_contact, player.radius, CarcassField.HOME_RADII) else\
		plant_meals.touching(each, mouth, player.radius, CarcassField.HOME_RADII)

		plan = plant_meals.plan_bite(each, at, player.radius * Stats.get_value(&"bite_size_mult"))
		if not plan.is_empty():
			p = each
			break
	if p == null:
		return
	_plant_bite = CARCASS_BITE
	_last_browse = Time.get_ticks_msec()
	_browse_contact = Vector3.INF
	var leaf: = p.def.leaf
	player_body.bite_at(plan.world, func() -> void :
		var worth: = plant_meals.apply_bite(plan)
		if worth <= 0.0:
			return
		var biomass: = _after_meal(&"plant", worth * MicroRules.food_mult(leaf.tags, Stats.get_value, _diet_mult()))
		_credit(biomass)
		GameState.add_lifetime(&"biomass_grazed", biomass)
		EventBus.food_eaten.emit(&"plant", biomass)
		EventBus.sound_requested.emit(&"bite"))






func _browse_spot() -> Dictionary:
	if plant_meals == null or zones == null:
		return {}
	var now: = Time.get_ticks_msec()
	var at: = player.plane_position()
	var mouth: = mouth_world()
	if _browse_of != null and instinct_driving() and now - maxi(_browse_since, _last_browse) > MEAL_GIVE_UP_MS:
		_browse_skip[_browse_of] = now + MEAL_SKIP_MS
		_browse_of = null
	var due: = _browse_of == null or not plant_meals.has_matter_at(_browse_of, _browse_contact, player.radius)
	if due and now - _browse_look >= MOUTHFUL_LOOK_MS:
		_browse_look = now
		var was: = _browse_of
		_browse_of = null
		_browse_contact = Vector3.INF
		var height: = mouth.y - terrain.height_at(at)
		var candidates: Array = [was] if was != null else []
		candidates.append_array(plant_meals.within(at, creature_field.view_radius).slice(0, 6))
		for p: LandFlora.Plant in candidates:
			if int(_browse_skip.get(p, 0)) > now or p.def.leaf == null or not _digests(p.def.leaf):
				continue
			if not worth_browsing(p):
				continue
			var c: = plant_meals.matter_near(p, mouth, p.base + height + player.radius * CarcassField.REACH_UP_RADII)
			if c != Vector3.INF and zones.is_open(_stand_for(c, at, mouth)):
				if p != was:
					_browse_since = now
				_browse_of = p
				_browse_contact = c
				break
	if _browse_of == null or _browse_contact == Vector3.INF:
		return {}
	return {"stand": _stand_for(_browse_contact, at, mouth), "face": Vector2(_browse_contact.x, _browse_contact.z)}








const BROWSE_MIN_DROPS: = 10.0


func worth_browsing(p: LandFlora.Plant) -> bool:
	return browse_pays(plant_meals.worth_left(p), p.def.leaf, mass)



static func browse_pays(worth_left: float, drop: FoodDef, at_mass: float) -> bool:
	return worth_left >= BROWSE_MIN_DROPS * drop.value_at(at_mass)




func _stand_for(contact: Vector3, from: Vector2, mouth: Vector3) -> Vector2:
	var spot: = Vector2(contact.x, contact.z)
	var back: = from - spot
	if back.length_squared() < 1e-06:
		back = Vector2.RIGHT
	return spot + back.normalized() * Vector2(mouth.x, mouth.z).distance_to(from)




func _carcass_mult(k: CarcassField.Carcass) -> float:
	var mult: = MicroRules.food_mult(k.def.tags, Stats.get_value, _diet_mult())
	return mult * (1.0 if k.yours else Stats.get_value(&"carrion_mult"))









const FRENZY_PACE: = 0.5
var _frenzy_combo: = 0
var _frenzy_timer: = 0.0



func _frenzy_build() -> void :
	_frenzy_combo = _frenzy_combo + 1 if _frenzy_timer > 0.0 else 1
	_frenzy_timer = Stats.get_value(&"frenzy_window")
	GameState.max_lifetime(&"best_frenzy", frenzy_mult())



func _frenzy_pace() -> float:
	return 1.0 + (frenzy_mult() - 1.0) * FRENZY_PACE



func frenzy_mult() -> float:
	if _frenzy_combo <= 1:
		return 1.0
	var cap: = Stats.get_value(&"frenzy_cap_auto") if instinct_driving() else Stats.get_value(&"frenzy_cap_player")
	return minf(1.0 + Stats.get_value(&"frenzy_step") * (_frenzy_combo - 1), cap)



const ADRENALINE_TIME: = 3.0
var _adrenaline_left: = 0.0


func _update_rush(delta: float) -> void :
	if _frenzy_timer > 0.0:
		_frenzy_timer -= delta
		if _frenzy_timer <= 0.0:
			_frenzy_combo = 0
	GameState.set_phase_value(&"frenzy_mult", frenzy_mult())
	GameState.set_phase_value(&"frenzy_left", _frenzy_timer / maxf(Stats.get_value(&"frenzy_window"), 0.01))
	if _adrenaline_left > 0.0:
		_adrenaline_left -= delta
		if _adrenaline_left <= 0.0:
			Stats.remove_source(&"effect:adrenaline")






func _meal_spot(k: CarcassField.Carcass) -> Dictionary:
	var mouth: = mouth_world()
	var reach: = Vector2(mouth.x, mouth.z).distance_to(player.plane_position())
	var now: = Time.get_ticks_msec()

	if player.velocity.length() > player.radius * 0.3 or player_body.is_biting():
		_meal_still_since = 0
	elif _meal_still_since == 0:
		_meal_still_since = now
	var still: = _meal_still_since > 0 and now - _meal_still_since > MOUTHFUL_STILL_MS\
	and now - _last_meal_bite > MOUTHFUL_STILL_MS
	var stuck: = still or now - maxi(_meal_contact_at, _last_meal_bite) > MOUTHFUL_RETRY_MS

	var spot: = Vector2(_meal_contact.x, _meal_contact.z)
	var behind: = _meal_contact != Vector3.INF and spot.distance_to(player.plane_position()) < reach\
	and (spot - Vector2(mouth.x, mouth.z)).dot(player.facing()) < - player.radius * CarcassField.TOUCH_RADII


	var due: = k != _meal_spot_of or not carcasses.has_flesh_at(k, _meal_contact)\
	or ((stuck or behind) and now - _meal_contact_at > MOUTHFUL_LOOK_MS)
	if due:


		_meal_tries = _meal_tries + 1 if stuck and k == _meal_spot_of else 0
		_meal_still_since = 0
		_meal_spot_of = k
		_meal_contact_at = now
		var top: = carcasses.reach_top_at(k, mouth.y - terrain.height_at(player.plane_position()), player.radius)
		var ahead: = mouth + Vector3(player.facing().x, 0.0, player.facing().y) * player.radius * 0.3
		var side: = k.at + (player.plane_position() - k.at).rotated((_meal_tries - 1) * 2.1)
		_meal_contact = carcasses.flesh_near(k, ahead if _meal_tries <= 1 else Vector3(side.x, mouth.y, side.y), top)

		if _meal_contact != Vector3.INF and zones != null\
		and not zones.is_open(carcasses.stand_for(k, _meal_contact, player.plane_position(), reach)):
			for turn in [0.8, -0.8, 1.6, -1.6, 2.4, -2.4, PI]:
				var from: = k.at + (player.plane_position() - k.at).rotated(turn)
				var other: = carcasses.flesh_near(k, Vector3(from.x, mouth.y, from.y), top)
				if other != Vector3.INF and zones.is_open(carcasses.stand_for(k, other, from, reach)):
					_meal_contact = other
					break
	if _meal_contact == Vector3.INF:
		return {}
	return {"stand": carcasses.stand_for(k, _meal_contact, player.plane_position(), reach), 
		"face": Vector2(_meal_contact.x, _meal_contact.z)}



func mouth_world() -> Vector3:
	var p: = mouth_point()
	return Vector3(p.x, player_body.mouth_world().y, p.y)



func mouth_point() -> Vector2:
	var front: = 1.0
	if player_body.shape != null:
		for c in player_body.shape.circles:
			front = maxf(front, c.y + c.z)
	return player.plane_position() + player.facing() * front * player.radius




func _keep_carcasses(dt: float) -> void :
	_carcass_check -= dt
	if _carcass_check > 0.0 or _in_opening or zones == null:
		return
	_carcass_check = 2.0
	var at: = player.plane_position()
	carcasses.clear_far(at, creature_field.active_radius * 1.6)
	var near: = 0
	for k in carcasses.carcasses:
		if k.alive() and k.at.distance_to(at) < creature_field.active_radius:
			near += 1
	if near >= AMBIENT_CARCASSES:
		return
	var p: = zones.sample_point(at, creature_field.view_radius * 1.1, creature_field.active_radius, &"meat")
	var pick: = creature_field.pick_species(p, mass * 0.3, mass * 1.2)
	if pick.is_empty():
		return
	var k: = carcasses.add(pick.def, float(pick.size), p, randf() * TAU, randi() % LandCreatureField.VARIANTS)
	if k != null:
		carcasses.gnaw(k, randf_range(0.1, 0.45), Vector2.ZERO)


func _defeated(creature: CreatureDef) -> void :
	GameState.add_lifetime(StringName("defeated_" + String(creature.id)), 1.0)




func _drop_carrion(creature: CreatureDef, size: float, at: Vector3) -> void :
	if _carrion_def == null:
		return
	var chunks: = randi_range(4, 6)
	var value: = carrion_chunk(creature, size, chunks, _carrion_def, mass)
	var center: = Vector2(at.x, at.z)
	var r: = def.radius_for_mass(size)
	for i in chunks:
		var dir: = Vector2.from_angle(TAU * (i + randf_range(-0.3, 0.3)) / chunks)
		food_field.spill(_carrion_def, center, center + dir * r * randf_range(1.1, 1.9), value, 0.0, 
			randf_range(0.8, 1.2), randf_range(0.4, 0.6))






static func carrion_chunk(creature: CreatureDef, size: float, chunks: int, carrion: FoodDef, mass: float) -> float:
	return creature.biomass_value(size) / maxf(float(chunks), 1.0) / maxf(carrion.size_factor(mass), 1e-06)



func _on_player_bitten(damage: float) -> void :
	_hurt(damage, true)


func _hurt(damage: float, felt: bool) -> void :
	if _downed > 0.0 or not player.take_damage(damage * Stats.get_value(&"damage_taken_mult")):
		return
	if felt:
		player_body.hit_flash()
		camera_rig.shake(0.15)
		EventBus.player_hurt.emit(damage, player.hp / maxf(player.max_hp, 1.0))
		_frenzy_combo = 0
		_frenzy_timer = 0.0
		var rush: = Stats.get_value(&"adrenaline")
		if rush > 0.0:
			_adrenaline_left = ADRENALINE_TIME
			Stats.set_source(&"effect:adrenaline", [
				{"stat": &"move_speed", "op": StatModifierEffect.Op.ADD_PCT, "value": rush}, 
				{"stat": &"weapon_damage_mult", "op": StatModifierEffect.Op.ADD_PCT, "value": rush}])
	if player.hp <= 0.0:
		_go_down()





func _go_down() -> void :
	var lost: = Economy.get_amount(&"biomass") * DOWNED_LOSS * Stats.get_value(&"rupture_loss_mult")
	var burst: = Stats.get_value(&"spore_burst")
	if burst > 0.0:

		creature_field.poison(player.plane_position(), player.radius * SPORE_BURST_RADII, burst * mass, 1.0)
	if lost > 0.0 and _scraps_def != null:
		Economy.spend({&"biomass": lost}, &"downed")
		var pieces: = randi_range(8, 12)
		for i in pieces:
			var offset: = Vector2.from_angle(randf() * TAU) * lerpf(player.radius * 1.4, player.radius * 4.0, randf())
			food_field.spill(_scraps_def, player.plane_position(), player.plane_position() + offset, lost / pieces, 0.0, 
				1.0, randf_range(0.4, 0.7))
	player.frozen = true
	player.velocity = Vector2.ZERO
	player.poison_time = 0.0
	_downed = DOWNED_TIME
	abilities.clear_all()
	var fall: = create_tween()
	fall.tween_property(player_body, "rotation:z", 1.35, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	camera_rig.shake(0.6)
	GameState.add_lifetime(&"ruptures", 1.0)
	EventBus.player_ruptured.emit(lost)
	EventBus.caption_requested.emit("You collapse.", DOWNED_TIME)


func _wake() -> void :
	_downed = 0.0
	if nest_found:

		player.set_plane_position(nest.at + Vector2.from_angle(randf() * TAU) * player.radius * 2.0)
		player.velocity = Vector2.ZERO
		camera_rig.snap()
	player.hp = player.max_hp
	player.frozen = false
	player.invulnerable_time = WAKE_PROTECTION
	var rise: = create_tween()
	rise.tween_property(player_body, "rotation:z", 0.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	EventBus.player_reformed.emit()






func attack_style() -> Dictionary:
	var front: = 1.0
	if player_body.shape != null:
		for c in player_body.shape.circles:
			front = maxf(front, c.y + c.z)
	var best: PlayerWeapons.Tip = null
	for tip in weapons.tips:
		if best == null or tip.local.y > best.local.y:
			best = tip
	if best != null:
		var part: = best.part
		return {"kind": "weapon", "title": part.get_title(), "damage": maxf(Stats.get_value(PartDef.damage_stat(part.weapon)), 1.0), 
			"reach": maxf(best.local.length() + best.radius, front + 0.2), "cooldown": clampf(part.strike_cooldown, 0.5, 1.5), 
			"knockback": part.knockback, "weapon": part.weapon}
	for entry: Dictionary in parts_with_defs(parts):
		var mouth: = entry.def as PartDef
		if mouth.diet_tag != &"" and not mouth.is_internal():
			return _attack(mouth.get_title(), MOUTH_ATTACK, front, PartDef.Weapon.BITE)
	for l: Dictionary in legs:
		var limb: = ContentDB.get_def(&"PartDef", StringName(str(l.get("part", "")))) as LegPartDef
		if limb != null and limb.style == LegPartDef.Style.ARM:
			var reach: = 0.0
			for q in LegChain.free_points(l):
				reach = maxf(reach, Vector2(q.x, q.z).length() * player_body.norm)
			var hand: = _attack("Hands", HAND_ATTACK, maxf(reach, front), PartDef.Weapon.RAM)
			hand.damage = float(hand.damage) + HAND_PER_STRIKE * float(skill_totals().get(&"strike", 0))
			hand.kind = "hand"
			return hand
	var body: = _attack("Body", BODY_ATTACK, front, PartDef.Weapon.RAM)
	body.kind = "body"
	return body


func _attack(title: String, spec: Array, front: float, weapon: int) -> Dictionary:
	return {"kind": "mouth", "title": title, "damage": spec[0], "reach": front + float(spec[1]), "cooldown": spec[2], 
		"knockback": spec[3], "weapon": weapon}




func _build_nest() -> void :
	nest = Nest.new()
	nest.name = "Nest"
	nest.height_at = terrain.height_at
	nest.food_field = food_field
	nest.bounds = land_bounds
	nest.tuning = def
	nest.player = player
	nest.visible = false
	add_child(nest)

	grove = Grove.new()
	grove.name = "Grove"
	grove.def = def
	grove.height_at = terrain.height_at
	add_child(grove)
	grove.from_save(_grove_saved)



func plant_grove() -> bool:
	if diet != Diet.HERBIVORE or not nest_found:
		return false
	if not at_nest():
		EventBus.toast_requested.emit("Groves are planted at your nest. Follow the arrow home.")
		return false
	if not grove.plant(mass):
		return false
	EventBus.toast_requested.emit("A tree takes root by the nest. It bears in %s." % NumberFormatter.format_duration(def.grove_grow_seconds))
	SaveManager.request_save()
	return true


func can_plant_grove() -> bool:
	return diet == Diet.HERBIVORE and nest_found and grove.can_plant(mass)



func kin_count() -> int:
	return kin_for_daughters(int(_figures().get("colony_size", 0)))


static func kin_for_daughters(daughters: int) -> int:
	return clampi(ceili(float(daughters) / 2.0), KIN_MIN, KIN_MAX)



func _find_nest() -> void :
	if nest_found:
		return
	nest_at = _nest_site()
	nest_found = true
	_show_nest()
	var hud: = get_tree().get_first_node_in_group(&"hud")
	var voice: Typewriter = hud.get(&"voice") if hud != null else null
	if voice != null:
		voice.add_line(NEST_LINE, 5.0)
		voice.add_call(voice.fade_out.bind(2.0))
	EventBus.toast_requested.emit("Your kin's nest is on the shore: follow the arrow. Court a mate there (C) to change your body.")
	SaveManager.request_save()




func _nest_site() -> Vector2:
	var r: = def.radius_for_mass(current_tier.size_gate if current_tier != null else mass)
	if zones == null:
		return Vector2(16.0 * r, 0.0)

	var along: = zones.coast_gradient(Vector2.ZERO).orthogonal().normalized()
	for k in 60:
		var p: = along * (16.0 + 3.0 * float(k / 2)) * r * (1.0 if k % 2 == 0 else -1.0)
		p = zones.walk_to_depth(p, 4.0 * r)
		if zones.is_in(p, START_ZONE) and terrain.height_at(p) > 0.05 * r:
			return p
	return zones.walk_to_depth(along * 16.0 * r, 4.0 * r)


func _show_nest() -> void :
	nest.visible = true
	nest.place(nest_at)
	nest.set_player_scale(mass, player.radius)
	nest.set_kin(brood_count(), mass)
	nest.set_eggs(eggs.size())
	grove.material = plant_field.solid_material() if plant_field != null else null
	grove.nest_at = nest_at
	grove.set_mass(mass, player.radius)
	grove.refresh()
	GameState.set_flag(&"creature:nest_found")
	Unlocks.check_now()
	_apply_design()
	_apply_pack()





func brood_count() -> int:
	return kin_count() + young if nest_found else 0



func brood_cap() -> int:
	return int(Stats.get_value(&"helper_cap") + Stats.get_value(&"brood_cap_bonus"))



func brood_rate_each() -> float:
	var symbiosis: = ColonyMath.symbiosis_factor(Stats.get_value(&"symbiosis_share"), Stats.get_value(&"biomass_gain_mult"))

	return def.brood_rate_at(mass) * Stats.get_value(&"brood_rate_mult") * Stats.get_value(&"helper_rate_mult") * symbiosis



func home_count() -> int:
	return brood_count() - (nest.pack().size() if nest_found else 0)



func pack_size() -> int:
	return 1 + brain_level + Evolution.count_placed(&"brood_pouch")


func egg_cost() -> float:

	return def.egg_cost(mass, young + eggs.size()) * Stats.get_value(&"bud_cost_mult")


func can_lay_egg() -> bool:
	return nest_found and young + eggs.size() < brood_cap() and Economy.can_afford({&"biomass": egg_cost()})




func lay_egg() -> bool:
	if not at_nest():
		EventBus.toast_requested.emit("Eggs are laid at your nest. Follow the arrow home.")
		return false
	if not can_lay_egg() or not Economy.spend({&"biomass": egg_cost()}, &"egg"):
		return false
	eggs.append(Time.get_unix_time_from_system() + def.hatch_seconds * Stats.get_value(&"hatch_time_mult"))
	nest.set_eggs(eggs.size())
	GameState.add_lifetime(&"eggs_laid", 1.0)
	EventBus.toast_requested.emit("An egg in the nest. It hatches in %s." % NumberFormatter.format_duration(
		def.hatch_seconds * Stats.get_value(&"hatch_time_mult")))
	SaveManager.request_save()
	return true



func next_hatch_in() -> float:
	var soonest: = INF
	for at in eggs:
		soonest = minf(soonest, at)
	return maxf(soonest - Time.get_unix_time_from_system(), 0.0) if soonest != INF else INF




func _hatch_eggs(since_away: = false) -> void :
	var now: = Time.get_unix_time_from_system()
	var hatched: = 0
	var earned: = 0.0
	for i in range(eggs.size() - 1, -1, -1):
		if eggs[i] > now:
			continue
		if since_away:
			earned += brood_rate_each() * minf(now - eggs[i], OfflineProgress.cap_seconds())
		eggs.remove_at(i)
		hatched += 1
	if hatched == 0:
		return
	young += hatched
	if earned > 0.0:
		Economy.add(&"biomass", earned, &"brood")
	nest.set_kin(brood_count(), mass)
	nest.set_eggs(eggs.size())
	_apply_design()
	_apply_pack()
	GameState.add_lifetime(&"young_hatched", float(hatched))
	EventBus.toast_requested.emit(("%d young hatched while you were away" % hatched if since_away else
		("A young hatched" if hatched == 1 else "%d young hatched" % hatched))
		+ ". The brood brings home %s." % NumberFormatter.format_rate(brood_rate_each() * home_count()))
	SaveManager.request_save()




func toggle_pack() -> void :
	if not nest_found:
		EventBus.toast_requested.emit("You have no brood yet. Your kin are on the shore (Tier 2).")
		return
	pack_called = not pack_called
	_apply_pack()
	EventBus.toast_requested.emit("Your pack follows you (%d)." % nest.pack().size() if pack_called else "Your pack goes home.")
	SaveManager.request_save()


func _apply_pack() -> void :
	if not nest_found:
		return

	var all: = migrating or _gathered
	nest.set_pack(brood_count() if all else (mini(pack_size(), brood_count()) if pack_called else 0), player)
	_apply_ally_pack()
	var out: = nest.pack().size() + _ally_pack.size()
	if out > 0:
		Stats.set_source(&"pack", [{"stat": &"biomass_gain_mult", "op": StatModifierEffect.Op.ADD_PCT, 
			"value": def.pack_meal_bonus * out}])
	else:
		Stats.remove_source(&"pack")





func _update_brood(dt: float) -> void :
	if not nest_found:
		return
	if not eggs.is_empty() and next_hatch_in() <= 0.0:
		_hatch_eggs()
	for a in _ally_pack.duplicate():
		if not creature_field.is_live(a):
			_ally_pack.erase(a)
	var members: = nest.pack() + _ally_pack
	if members.is_empty():
		_pack_prey = null
		return
	if _fight_target != null and ( not is_instance_valid(_fight_target) or not _fight_target.visible or _fight_target.frozen):
		_fight_target = null
	var target: = _fight_target if _fight_target != null else _pack_hunt(dt)
	var style: = attack_style()
	_pack_meals(members, dt)
	for k in members:
		var brain: = k.brain as PackBrain
		brain.target = target
		var cd: = float(_pack_cooldowns.get(k, 0.0)) - dt
		_pack_cooldowns[k] = cd
		if cd > 0.0 or not brain.engaged():
			continue
		var to: = brain.target.plane_position() - k.plane_position()
		if to.length() > (k.radius + brain.target.radius) * 1.15:
			continue
		_pack_cooldowns[k] = 1.0
		k.velocity += to.normalized() * k.radius * 3.0
		var damage: = float(style.damage) * mass * Stats.get_value(&"weapon_damage_mult") * def.pack_damage\
		* Stats.get_value(&"pack_damage_mult")
		creature_field.player_hit(brain.target, damage, float(style.knockback) * 0.6, int(style.weapon))







const PACK_HUNT_RADII: = 7.0
const PACK_PREY_RATIO: = 0.75
const PACK_BOLD_RATIO: = 1.25
const PACK_LOOK: = 0.5
var _pack_prey: Organism
var _pack_look: = 0.0


func _pack_hunt(dt: float) -> Organism:
	var bold: = instinct_stance == InstinctBrain.Stance.AGGRESSIVE
	var hunts: = bold or (instinct_stance == InstinctBrain.Stance.BALANCED and _carrion_def != null and _digests(_carrion_def))
	if not hunts or migrating or _gathered or _in_opening or _cinematic or is_downed():
		_pack_prey = null
		return null
	var at: = player.plane_position()
	var around: = player.radius * PACK_HUNT_RADII
	if _pack_prey != null and ( not creature_field.is_live(_pack_prey) or not _pack_prey.visible or _pack_prey.frozen
			or _pack_prey.has_meta(&"friendly") or _pack_prey.plane_position().distance_to(at) > around * 1.4):
		_pack_prey = null
	_pack_look -= dt
	if _pack_prey != null or _pack_look > 0.0:
		return _pack_prey
	_pack_look = PACK_LOOK
	var swallow: = Stats.get_value(&"engulf_ratio")
	var best_d: = around
	for c in creature_field.nearby(at, around):
		if c.creature == null or c.frozen or not c.visible or c.creature.apex or c.has_meta(&"epic")\
		or c.has_meta(&"friendly") or c.has_meta(&"following") or c.creature.role == CreatureDef.Role.HAZARD:
			continue
		if c.size > mass * (PACK_BOLD_RATIO if bold else PACK_PREY_RATIO) or MicroRules.can_engulf(mass, c.size, swallow):
			continue
		var keeper: = c.brain as CreatureAIBrain
		if not bold and (c.has_meta(&"resident") or (keeper != null and keeper.calm)):
			continue
		var d: = c.plane_position().distance_to(at)
		if d < best_d:
			best_d = d
			_pack_prey = c
	return _pack_prey







const PACK_BITE_SECONDS: = 1.1
var _pack_bites: = {}

var _pack_spots: = {}


func _pack_meals(members: Array[Organism], dt: float) -> void :
	var at: = player.plane_position()
	var around: = player.radius * PACK_HUNT_RADII
	var kin_eat: = _carrion_def != null and _digests(_carrion_def)
	for m in members:
		var brain: = m.brain as PackBrain
		var eats: = kin_eat if m.creature == null else m.creature.diet.has(&"meat")
		var was: Array = _pack_spots.get(m, [])
		var k: CarcassField.Carcass = null
		if eats and not brain.engaged():

			var had: CarcassField.Carcass = was[0] if not was.is_empty() else null
			k = had if had != null and had.alive() and had.at.distance_to(at) < around * 1.5 else carcasses.nearest(at, around)
		if k == null:
			brain.meal_at = Vector2.INF
			brain.meal_face = Vector2.INF
			_pack_spots.erase(m)
			continue
		var front: = _front_of(m)
		var mouth: = _mouth_of(m, front)
		var now: = Time.get_ticks_msec()
		var mine: bool = not was.is_empty() and was[0] == k
		var contact: Vector3 = was[1] if mine else Vector3.INF
		var stuck: bool = mine and now - int(was[2]) > MOUTHFUL_RETRY_MS
		if not carcasses.has_flesh_at(k, contact) or stuck:

			var tries: = int(was[3]) + 1 if stuck else 0
			var side: = k.at + (m.plane_position() - k.at).rotated(tries * 2.1)
			contact = carcasses.flesh_near(k, mouth if tries == 0 else Vector3(side.x, mouth.y, side.y), 
				carcasses.reach_top_at(k, mouth.y - terrain.height_at(m.plane_position()), m.radius))
			_pack_spots[m] = [k, contact, now, tries]
		if contact == Vector3.INF:
			brain.meal_at = Vector2.INF
			brain.meal_face = Vector2.INF
			continue
		brain.meal_at = carcasses.stand_for(k, contact, m.plane_position(), front * m.radius)
		brain.meal_face = Vector2(contact.x, contact.z)
		var wait: = float(_pack_bites.get(m, 0.0)) - dt
		_pack_bites[m] = wait
		if wait > 0.0:
			continue
		var plan: = carcasses.plan_bite(k, carcasses.touching(k, mouth, m.radius), m.radius)
		if plan.is_empty():
			continue
		_pack_bites[m] = PACK_BITE_SECONDS * randf_range(0.85, 1.15)
		_pack_spots[m] = [k, Vector3.INF, Time.get_ticks_msec(), 0]
		var pay: = func() -> void :
			var share: = carcasses.apply_bite(k, plan)
			if share <= 0.0:
				return
			var biomass: = k.worth * share * _carcass_mult(k)
			_credit(biomass)
			GameState.add_lifetime(&"biomass_hunted", biomass)
			EventBus.food_eaten.emit(&"carcass", biomass)
		var body: = m.body as CreatureBody
		if body != null and body.is_visible_in_tree():
			body.bite_at(plan.world, pay)
		else:
			pay.call()



func _mouth_of(o: Organism, front: float) -> Vector3:
	var p: = o.plane_position() + o.facing() * front * o.radius
	var body: = o.body as CreatureBody
	var y: = body.mouth_world().y if body != null else o.global_position.y + o.radius
	return Vector3(p.x, y, p.y)



func _front_of(o: Organism) -> float:
	if o.has_meta(&"front"):
		return float(o.get_meta(&"front"))
	var front: = 1.0
	if o.shape != null:
		for c in o.shape.circles:
			front = maxf(front, c.y + c.z)
	return front



func at_nest() -> bool:
	return nest_found and nest.is_near(player.plane_position())




func go_home() -> void :
	if not nest_found or _in_opening or player.frozen:
		return
	if at_nest():
		EventBus.toast_requested.emit("You're home.")
		return
	player_brain.start_walk(nest, player.radius * Nest.AT_RADII * 0.6)
	EventBus.toast_requested.emit("Heading home to your nest. Steer to take over.")




func dash_reference_speed() -> float:
	return Stats.block.get_base(&"move_speed") * def.land_speed_mult



func heading_home() -> bool:
	return player_brain != null and player_brain.walk_to == nest and nest != null


func _on_walk_ended(arrived: bool) -> void :
	if arrived:
		EventBus.toast_requested.emit("Home. Court a mate here to evolve (C).")
	else:
		EventBus.toast_requested.emit("Something's in the way home. Steer round it, then try again (H).")




func court() -> void :
	if _courting or _in_opening or player.frozen or is_instance_valid(_editor):
		return
	if not nest_found:
		EventBus.toast_requested.emit("You have no nest yet. Your kin are somewhere on the shore (Tier 2).")
		return
	if not at_nest():
		go_home()
		return
	_courting = true
	var mate: = nest.nearest_kin(player.plane_position())
	if mate != null and mate.brain is NestBrain:
		(mate.brain as NestBrain).go_to = player.plane_position() + player.facing() * player.radius * 2.2
	player_brain.senseless = true
	await get_tree().create_timer(COURT_WALK).timeout
	_hearts(player.global_position + Vector3.UP * player.radius * 1.4)
	if mate != null:
		_hearts(mate.global_position + Vector3.UP * mate.radius * 1.4)
	EventBus.sound_requested.emit(&"heartbeat")
	await get_tree().create_timer(0.9).timeout
	player_brain.senseless = false
	open_editor()


func _on_editor_closed(applied: bool) -> void :
	if not _courting:
		return
	if applied:
		_lay_egg()
	else:
		_end_courting()


func _end_courting() -> void :
	_courting = false
	for k in nest.kin:
		if k.brain is NestBrain:
			(k.brain as NestBrain).go_to = Vector2.INF



func _lay_egg() -> void :
	player.frozen = true
	player.velocity = Vector2.ZERO
	player.invulnerable_time = HATCH_TIME + 2.0
	player_body.visible = false
	_egg = MeshInstance3D.new()
	var shell: = SphereMesh.new()
	shell.radius = player.radius * 0.55
	shell.height = player.radius * 1.5
	_egg.mesh = shell
	var mat: = StandardMaterial3D.new()
	mat.albedo_color = Color(0.96, 0.93, 0.84)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.9, 0.7)
	mat.emission_energy_multiplier = 0.25
	_egg.material_override = mat
	var at: = player.plane_position()
	_egg.position = Vector3(at.x, terrain.height_at(at) + player.radius * 0.7, at.y)
	add_child(_egg)
	var wobble: = _egg.create_tween().set_loops(4)
	wobble.tween_property(_egg, "rotation:z", 0.18, 0.2)
	wobble.tween_property(_egg, "rotation:z", -0.18, 0.4)
	wobble.tween_property(_egg, "rotation:z", 0.0, 0.2)
	_hatch_left = HATCH_TIME
	EventBus.caption_requested.emit("An egg.", HATCH_TIME)


func _hatch() -> void :
	_hatch_left = 0.0
	if is_instance_valid(_egg):
		_hearts(_egg.global_position)
		_egg.queue_free()
	player_body.visible = true
	player.frozen = false
	player_body.scale = Vector3.ONE * player.radius * 0.3
	player_body.create_tween().tween_property(player_body, "scale", Vector3.ONE * player.radius, 0.7)\
	.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	generation += 1
	var dna: = GENERATION_DNA_PER_KIN * nest.kin.size() * Stats.get_value(&"dna_gain_mult")
	if dna > 0.0:
		Economy.add(&"dna", dna, &"generation")
	GameState.add_lifetime(&"generations", 1.0)
	_end_courting()
	EventBus.toast_requested.emit("Generation %d hatches. +%s DNA from your kin." % [generation, NumberFormatter.format(dna)])
	EventBus.caption_requested.emit("Generation %d." % generation, 3.0)
	SaveManager.request_save()



func _hearts(at: Vector3) -> void :
	var puff: = CPUParticles3D.new()
	var quad: = QuadMesh.new()
	quad.size = Vector2.ONE
	var mat: = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = _heart_texture()

	mat.albedo_color = Color(1.0, 0.45, 0.6)
	quad.material = mat
	puff.mesh = quad
	puff.one_shot = true
	puff.amount = 7
	puff.lifetime = 1.8
	puff.explosiveness = 0.25
	puff.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	puff.emission_sphere_radius = player.radius * 0.6
	puff.direction = Vector3.UP
	puff.spread = 25.0
	puff.gravity = Vector3.ZERO
	puff.initial_velocity_min = player.radius * 0.9
	puff.initial_velocity_max = player.radius * 1.5
	puff.scale_amount_min = player.radius * 0.3
	puff.scale_amount_max = player.radius * 0.45
	puff.color = Color(1.0, 0.45, 0.6)
	puff.position = at
	add_child(puff)
	puff.emitting = true
	puff.finished.connect(puff.queue_free)


static var _heart_tex: ImageTexture


static func _heart_texture() -> ImageTexture:
	if _heart_tex != null:
		return _heart_tex
	var img: = Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var u: = (x - 15.5) / 13.0
			var v: = (15.5 - y) / 13.0 + 0.25
			var a: = u * u + v * v - 1.0
			img.set_pixel(x, y, Color(1, 1, 1, 1.0 if a * a * a - u * u * v * v * v <= 0.0 else 0.0))
	_heart_tex = ImageTexture.create_from_image(img)
	return _heart_tex





const EPIC_SHAKE_RADII: = 25.0




func ally_rate() -> float:
	if nests == null:
		return 0.0
	var total: = 0.0
	var counts: = nests.allied_counts()
	for id in counts:
		var species: = ContentDB.get_def(&"CreatureDef", id) as CreatureDef
		var whole: = species != null and nests.is_allied_species(species)
		total += def.ally_rate_at(mass, whole) * int(counts[id])
	return total



func answer_display(display: StringName) -> float:
	if nests == null or _in_opening or player.frozen:
		return 0.0
	player_brain.note_input()
	return nests.answer(display)


func _on_answered(result: StringName, display: StringName, _gain: float) -> void :
	if result == &"late":
		return
	player_body.perform(display, NestSites.PERFORM_SECONDS)
	if result == &"liked":
		_hearts(player.global_position + Vector3.UP * player.radius * 1.2)
	elif result == &"no_level":
		EventBus.toast_requested.emit("They wanted you to %s, but you can't yet: %s." % [display, social_hint(display)])



static func social_hint(display: StringName) -> String:
	match display:
		&"sing":
			return "a Vocal Sac sings"
		&"dance":
			return "legs and Arms dance"
		&"charm":
			return "a Crest or Glow Patches charm"
		&"pose":
			return "a Frill, Horns or Scutes pose"
	return "a social part"



func _update_species() -> void :
	if nests == null:
		return
	nests.paused = _in_opening or _cinematic or is_downed() or is_instance_valid(_editor) or _courting
	nests.kin_nest = nest.at if nest_found else Vector2.INF
	var sociable: = Stats.get_value(&"instinct_sociable")
	var helping: = sociable >= 1.0 and instinct_driving()\
	and (instinct_stance == InstinctBrain.Stance.BALANCED or instinct_stance == InstinctBrain.Stance.FRIENDLY)
	nests.auto_answer_delay = maxf(def.sociable_delay - def.sociable_per_level * (sociable - 1.0), 0.8) if helping else 0.0

	control.instinct.social_point = nests.social_point(creature_field.active_radius) if helping else Vector2.INF

	GameState.set_phase_value(&"pack_out", float(nest.pack().size() + _ally_pack.size()) if nest_found and not _gathered else 0.0)
	var fates: = 0
	for species: CreatureDef in ContentDB.for_phase(&"CreatureDef", PHASE_ID):
		if species.nesting and (nests.is_extinct(species) or nests.is_allied_species(species)):
			fates += 1
	GameState.set_phase_value(&"fates", float(fates))
	creature_field.apex_seeking = Unlocks.is_revealed(def.exit_feature) and GameState.get_lifetime(&"defeated_gorgon") < 1.0
	var epic: = events.epic()
	if epic != null:
		var d: = epic.plane_position().distance_to(player.plane_position()) / player.radius
		if d < EPIC_SHAKE_RADII and randf() < 0.08:
			camera_rig.shake(0.12 * (1.0 - d / EPIC_SHAKE_RADII))




func _apply_fates() -> void :
	if nests == null:
		return
	var mods: Array = []
	var gone: = {}
	var friends: = {}
	for species: CreatureDef in ContentDB.for_phase(&"CreatureDef", PHASE_ID):
		if not species.nesting:
			continue
		if nests.is_extinct(species):
			gone[species.id] = true
			mods.append_array(species.trophy)
		elif nests.is_allied_species(species):
			friends[species.id] = true
	if mods.is_empty():
		Stats.remove_source(&"trophies")
	else:
		Stats.set_source(&"trophies", mods)
	creature_field.friendly_species = friends
	creature_field.refresh_friendly()
	if gone.size() != creature_field.extinct.size():
		creature_field.set_extinct(gone)





func _on_turned_on(c: Organism) -> void :
	if c.has_meta(&"following"):
		_ally_pack.erase(c)
		c.remove_meta(&"following")
		var brain: = CreatureAIBrain.new()
		c.set_brain(brain)
		brain.reset(c.creature, creature_field, food_field)
	if c.has_meta(&"nest_site"):
		nests.betray(str(c.get_meta(&"nest_site")))
	var ai: = c.brain as CreatureAIBrain
	if ai != null:
		ai.calm = false
		ai.on_hit(player)




func _apply_ally_pack() -> void :
	var room: = maxi(pack_size() - nest.pack().size(), 0) if pack_called and not migrating and not _gathered else 0
	while _ally_pack.size() > room:
		_send_ally_home(_ally_pack.pop_back())
	if _ally_pack.size() < room:
		var options: Array[Organism] = []
		for site in nests.live_sites():
			if nests.state_of(site.key).state != "allied":
				continue
			for c: Organism in site.members:
				if creature_field.is_live(c) and c.plane_position().distance_to(player.plane_position()) < creature_field.view_radius * 1.5:
					options.append(c)
		options.sort_custom( func(a: Organism, b: Organism) -> bool:
			return a.plane_position().distance_squared_to(player.plane_position()) < b.plane_position().distance_squared_to(player.plane_position()))
		for c in options:
			if _ally_pack.size() >= room:
				break
			for site in nests.live_sites():
				(site.members as Array).erase(c)
			c.set_meta(&"following", true)
			var brain: = PackBrain.new()
			brain.leader = player
			c.set_brain(brain)
			_ally_pack.append(c)
	var crowd: Array = nest.pack() + _ally_pack + [player]
	for c in _ally_pack:
		(c.brain as PackBrain).crowd = crowd


func _send_ally_home(c: Organism) -> void :
	if not creature_field.is_live(c):
		return
	c.remove_meta(&"following")
	var home: Dictionary = {}
	for site in nests.live_sites():
		if str(c.get_meta(&"nest_site", "")) == site.key:
			home = site
	if home.is_empty():
		creature_field.remove(c)
		return
	var brain: = CreatureAIBrain.new()
	c.set_brain(brain)
	brain.reset(c.creature, creature_field, food_field)
	brain.calm = true
	brain.defends = true
	brain.leash = home.at
	brain.leash_radius = float(home.radius) + c.radius * NestSites.LEASH_RADII
	(home.members as Array).append(c)



func _on_rogue_defeated(_creature: CreatureDef, _size: float, _at: Vector3) -> void :
	var rogue: = ContentDB.get_def(&"EventDef", &"rogue") as EventDef
	var tier: = current_tier.index if current_tier != null else 1
	var dna: = (rogue.value if rogue != null else 8.0) * tier * Stats.get_value(&"dna_gain_mult")
	Economy.add(&"dna", dna, &"event:rogue")
	GameState.add_lifetime(&"rogues_defeated", 1.0)
	EventBus.toast_requested.emit("The Rogue is down: +%s DNA" % NumberFormatter.format(dna))
	EventBus.sound_requested.emit(&"dna")



func _on_epic_defeated(species: CreatureDef, at: Vector2, _size: float) -> void :
	var epic: = ContentDB.get_def(&"EventDef", &"epic") as EventDef
	var tier: = current_tier.index if current_tier != null else 1
	var dna: = (epic.value if epic != null else 40.0) * tier * Stats.get_value(&"dna_gain_mult")
	Economy.add(&"dna", dna, &"event:epic")
	skeletons.spawn_golden(at, player.radius * 2.2)
	EventBus.caption_requested.emit("The giant falls.", 3.0)
	EventBus.toast_requested.emit("You brought down an Epic %s: +%s DNA. It left a golden skeleton." % [species.get_title(), 
		NumberFormatter.format(dna)])




func _on_quarry_downed(species: CreatureDef, at: Vector2, _size: float, dna: float) -> void :
	var paid: = dna * Stats.get_value(&"dna_gain_mult")
	var bones: = skeletons.spawn_at(at)
	if bones == null:
		paid *= 2.0
	Economy.add(&"dna", paid, &"event:quarry")
	EventBus.sound_requested.emit(&"dna")
	EventBus.toast_requested.emit("The %s Quarry is down: +%s DNA.%s" % [species.get_title(), NumberFormatter.format(paid), 
		" Its bones hold a part." if bones != null else ""])




func _on_dug(at: Vector2) -> void :
	var roll: = randf()
	GameState.add_lifetime(&"digs", 1.0)
	if roll < DIG_SKELETON_CHANCE and skeletons.spawn_at(at) != null:
		EventBus.toast_requested.emit("Bones in the earth: they hold a part.")
		return
	var kind: = &"meat" if randf() < 0.5 else &"plant"
	var cached: = roll < DIG_SKELETON_CHANCE + DIG_CACHE_CHANCE
	var value: = DIG_VALUE * mass * Stats.get_value(&"dig_yield") * (DIG_CACHE_MULT if cached else 1.0)
	var amount: = _after_meal(kind, value * MicroRules.food_mult([kind], Stats.get_value, _diet_mult()))
	_credit(amount)
	EventBus.food_eaten.emit(&"dig", amount)
	EventBus.toast_requested.emit("%s: +%s Biomass" % ["A buried meal" if cached else ("Grubs" if kind == &"meat" else "Roots"), 
		NumberFormatter.format(amount)])





func _golden_skeleton() -> void :
	var options: Array[PartDef] = []
	for id in copies():
		var part: = ContentDB.get_def(&"PartDef", id) as PartDef
		if part == null or options.has(part):
			continue
		if not GameState.has_flag(Evolution.fossil_flag(part.id)) or Evolution.loadout.level_of(part.id) < Evolution.max_level_of(part):
			options.append(part)
	EventBus.sound_requested.emit(&"dna")
	GameState.add_lifetime(&"golden_skeletons", 1.0)
	if options.is_empty():
		var tier: = current_tier.index if current_tier != null else 1
		var dna: = 30.0 * tier * Stats.get_value(&"dna_gain_mult")
		Economy.add(&"dna", dna, &"golden_skeleton")
		EventBus.toast_requested.emit("A golden skeleton: +%s DNA." % NumberFormatter.format(dna))
		return

	var fresh: = options.filter( func(p: PartDef) -> bool: return not GameState.has_flag(Evolution.fossil_flag(p.id)))
	var part: PartDef = (fresh if not fresh.is_empty() else options)[randi() % (fresh if not fresh.is_empty() else options).size()]
	GameState.set_flag(Evolution.fossil_flag(part.id))
	Evolution.loadout.set_level(part.id, mini(Evolution.loadout.level_of(part.id) + 1, Evolution.max_level_of(part)))
	Evolution.apply()
	_apply_design()
	EventBus.toast_requested.emit("A golden skeleton: a fossil %s. Yours grows to level %d, and can grow %d past its usual cap." % [
		part.get_title(), Evolution.loadout.level_of(part.id), Evolution.FOSSIL_LEVELS])
	SaveManager.request_save()


func _nearest_den() -> Dictionary:
	var best: Dictionary = {}
	for site in nests.live_sites():
		if best.is_empty() or (site.at as Vector2).distance_to(player.plane_position()) < (best.at as Vector2).distance_to(player.plane_position()):
			best = site
	return best







const SHELLED_EGGS: = &"shelled_eggs"
const MIGRATE_MIN_RADII: = 40.0
const MIGRATE_MAX_RADII: = 420.0
const MIGRATE_ARRIVE_RADII: = 7.0
const MIGRATE_LINES: = ["The eggs keep their own water now.", "The others are restless. They look to you."]


const RAM_SPEED: = 0.6
const SHAKE_COOLDOWN: = 25.0
const SHAKE_FRUIT: = Vector2i(4, 6)

const TAR_SLOW: = 0.5
const TAR_SLOW_TIME: = 3.0

const TAR_PITS: = &"tar_pits"
const TAR_TIER: = 4

var _scale_tree: PlantDef
var _scale_seed: FoodDef
var _fruit: FoodDef
var _shaken: = {}
var _on_rock: = false
var _tar_slow: = 0.0
var _tar_marker: Node3D
var _tar_check: = 0.0

const KILL_DNA_FLOOR: = 0.25

const CARCASS_BITE: = 0.35




const REACH_RADII: = 0.15
const REACH_MAX_RADII: = 0.6


func food_reach() -> float:
	return player.radius * minf(REACH_RADII * sqrt(maxf(Stats.get_value(&"pickup_radius"), 0.0) / 1.2), REACH_MAX_RADII)
const SPORE_BURST_RADII: = 4.0
const AMBIENT_CARCASSES: = 3
var _carcass_bite: = 0.0


const MEAL_GIVE_UP_MS: = 6000
const INSTINCT_COMMIT: = 1.8
const INSTINCT_ARRIVE_RADII: = 1.5
const MEAL_SKIP_MS: = 30000


const EAT_ASSIST_RADII: = 2.5
const EAT_ASSIST_MS: = 4000
var _meal: CarcassField.Carcass

var _meal_spot_of: CarcassField.Carcass
var _meal_contact: = Vector3.INF
var _meal_contact_at: = 0
var _meal_tries: = 0
var _meal_still_since: = 0

const MOUTHFUL_STILL_MS: = 400
const MOUTHFUL_LOOK_MS: = 250

const MOUTHFUL_RETRY_MS: = 2000
var _meal_since: = 0
var _last_meal_bite: = 0
var _meal_skip: = {}


var _browse_of: LandFlora.Plant
var _browse_contact: = Vector3.INF
var _browse_since: = 0
var _browse_look: = 0
var _last_browse: = 0
var _browse_skip: = {}
var _plant_bite: = 0.0
var _carcass_check: = 0.0

const CLOSED_NOTE_MS: = 8000
var _closed_note_at: = 0
var _migration_marker: Node3D
var _since_track: = 0.0


func _build_land() -> void :
	_scale_tree = ContentDB.get_def(&"PlantDef", &"scale_tree") as PlantDef
	_scale_seed = ContentDB.get_def(&"FoodDef", &"scale_seed") as FoodDef
	_fruit = ContentDB.get_def(&"FoodDef", &"fallen_fruit") as FoodDef
	for food: FoodDef in [_scale_seed, _fruit]:
		if food != null:
			food_field.register_drop(food, 48)
	events.hurt.connect( func(fraction: float) -> void : _hurt(player.max_hp * fraction / maxf(Stats.get_value(&"damage_taken_mult"), 0.01), true))
	events.tar_burst.connect( func(fraction: float) -> void :
		_hurt(player.max_hp * fraction / maxf(Stats.get_value(&"damage_taken_mult"), 0.01), true)
		_tar_slow = TAR_SLOW_TIME
		Stats.set_source(&"event:tar", [{"stat": &"move_speed", "op": StatModifierEffect.Op.MULT, "value": TAR_SLOW}]))
	_tar_marker = Node3D.new()
	_tar_marker.name = "TarMarker"
	_tar_marker.visible = false
	_tar_marker.set_meta(&"marker_kind", &"tar")
	_tar_marker.add_to_group(&"hud_marker")
	add_child(_tar_marker)




func _update_land(dt: float) -> void :
	creature_field.daylight = 1.0 - darkness
	var at: = player.plane_position()
	var on_rock: = events.in_warm_rock(at) and not player.frozen
	if on_rock != _on_rock:
		_on_rock = on_rock
		if on_rock:
			Stats.set_source(&"event:warm_rock", [
				{"stat": &"chloroplast_mult", "op": StatModifierEffect.Op.MULT, "value": 4.0}, 
				{"stat": &"hp_regen_pct", "op": StatModifierEffect.Op.MULT, "value": 3.0}, 
				{"stat": &"night_slowdown", "op": StatModifierEffect.Op.MULT, "value": 0.0}])
			EventBus.caption_requested.emit("Warm stone.", 2.0)
		else:
			Stats.remove_source(&"event:warm_rock")
	if _tar_slow > 0.0:
		_tar_slow -= dt
		if _tar_slow <= 0.0:
			Stats.remove_source(&"event:tar")
	_ram_trees()
	_update_tar_marker()
	_update_migration()
	_since_track += dt
	if _since_track >= 1.0 and not _in_opening:
		_track(_since_track)
		_since_track = 0.0



func _ram_trees() -> void :
	if _scale_tree == null or player.frozen:
		return
	var top: = Stats.get_value(&"move_speed") * player.radius
	if player.velocity.length() < top * RAM_SPEED and player.boost <= 1.05:
		return
	var at: = player.plane_position()
	var now: = Time.get_unix_time_from_system()
	for tree in plant_field.plants_near(_scale_tree, at, player.bound_radius() + player.radius * 3.0):
		var anchor: Vector2 = tree.anchor
		var trunk: = float(tree.scale) * 0.06
		if anchor.distance_to(at) > player.bound_radius() + trunk:
			continue
		var key: = "%d:%d" % [roundi(anchor.x), roundi(anchor.y)]
		if now < float(_shaken.get(key, 0.0)):
			continue
		_shaken[key] = now + SHAKE_COOLDOWN
		var reach: = float(tree.scale) * 0.3
		for i in randi_range(SHAKE_FRUIT.x, SHAKE_FRUIT.y):
			var to: = anchor + Vector2.from_angle(randf() * TAU) * randf_range(trunk + player.radius * 0.5, reach)
			food_field.spill(_fruit, anchor, to, -1.0, 90.0, 1.0, randf_range(0.5, 0.9))
		if _scale_seed != null and randf() < 0.5:
			var to: = anchor + Vector2.from_angle(randf() * TAU) * randf_range(trunk + player.radius, reach)
			food_field.spill(_scale_seed, anchor, to, -1.0, 90.0, 1.0, 0.8)
		plant_field.shake(anchor)
		camera_rig.shake(0.2)
		if not GameState.has_flag(&"creature:tree_shaken"):
			GameState.set_flag(&"creature:tree_shaken")
			EventBus.toast_requested.emit("Fruit falls from the Scale Tree! Ram one again later for more.")
		return




func land_bounds(from: Vector2, to: Vector2, radius: float) -> Vector2:
	return zones.limit(from, to, radius) if zones != null else to



func _player_bounds(from: Vector2, to: Vector2, radius: float) -> Vector2:
	var allowed: = land_bounds(from, to, radius)
	if allowed != to and zones != null and Time.get_ticks_msec() >= _closed_note_at:
		var closed: = zones.closed_zone_at(to)
		if closed != null:
			_closed_note_at = Time.get_ticks_msec() + CLOSED_NOTE_MS
			EventBus.toast_requested.emit(_closed_note(closed))
	return allowed


func _closed_note(zone: ZoneDef) -> String:
	for t: CreatureTierDef in tiers:
		if t.index == zone.min_tier:
			return "%s: not yet. You'll be big enough at %s (T%d, %s)." % [zone.get_title(), t.get_title(), t.index, 
				NumberFormatter.format_mass(t.size_gate)]
	return "%s: not yet." % zone.get_title()



func _settle_saved_places() -> void :
	if zones == null:
		return
	if nest_found and not zones.is_open(nest_at):
		nest_at = inland_site(_nest_site(), zones, player.radius) if nest_inland else _nest_site()
	if migrating and migrate_to != Vector2.INF and not zones.is_open(migrate_to):
		migrate_to = inland_site(nest_at, zones, player.radius)



func _update_tar_marker() -> void :
	var tier: = current_tier.index if current_tier != null else 1
	if zones == null or tier < TAR_TIER or zones.is_in(player.plane_position(), TAR_PITS):
		_tar_marker.visible = false
		return
	_tar_check -= get_process_delta_time()
	if _tar_check > 0.0 and _tar_marker.visible:
		return
	_tar_check = 0.5
	var p: = zones.nearest_point(player.plane_position(), TAR_PITS, INF, current_tier.biome_scale / 30.0)
	_tar_marker.visible = p != Vector2.INF
	if _tar_marker.visible:
		_tar_marker.position = Vector3(p.x, terrain.height_at(p), p.y)



func _track(seconds: float) -> void :
	var part: = day.part_at(Time.get_unix_time_from_system()) if day != null else TimeOfDay.Part.DAY
	var key: = &"lived_day"
	match part:
		TimeOfDay.Part.NIGHT:
			key = &"lived_night"
		TimeOfDay.Part.DUSK, TimeOfDay.Part.DAWN:
			key = &"lived_twilight"
	GameState.add_lifetime(key, seconds)
	if nest_found and zones != null:
		var zone: = zones.zone_at(nest_at)
		if zone != null:
			GameState.add_lifetime(StringName("nest_in_" + String(zone.id)), seconds)




func _update_migration() -> void :
	if not nest_found or zones == null:
		return
	if migrating:
		if instinct_driving():
			control.instinct.social_point = migrate_to
		if player.plane_position().distance_to(migrate_to) < player.radius * MIGRATE_ARRIVE_RADII:
			_arrive_inland(false)
		return
	if not nest_inland and Upgrades.get_level(SHELLED_EGGS) >= 1 and not _in_opening and not is_instance_valid(_editor):
		_start_migration()



func _start_migration() -> void :
	migrate_to = inland_site(nest_at, zones, player.radius)
	migrating = true
	_show_migration_marker()
	_apply_pack()
	var hud: = get_tree().get_first_node_in_group(&"hud")
	var voice: Typewriter = hud.get(&"voice") if hud != null else null
	if voice != null:
		for line: String in MIGRATE_LINES:
			voice.add_line(line)
		voice.add_call( func() -> void : get_tree().create_timer(4.0).timeout.connect(voice.fade_out.bind(2.0)))
	EventBus.toast_requested.emit("Your kin are ready to leave the shore. Lead them inland: follow the arrow to a new home.")
	SaveManager.request_save()






static func inland_site(from: Vector2, map: ZoneMap, radius: float) -> Vector2:
	if map is LandMap:
		var land: = map as LandMap
		var into: = land.walk_to_depth(from, LandMap.DEPTHS[2] + MIGRATE_MIN_RADII * radius, false)
		if land.is_in(into, &"highland_scrub") or land.is_in(into, &"fern_thicket"):
			return into
	var thicket: = Vector2.INF
	var d: = MIGRATE_MIN_RADII
	while d <= MIGRATE_MAX_RADII:
		for side: float in [0.0, 0.35, -0.35, 0.7, -0.7]:
			var p: = from + Vector2(side * d * 0.5, - d) * radius
			if map.is_in(p, &"highland_scrub"):
				return p
			if thicket == Vector2.INF and map.is_in(p, &"fern_thicket"):
				thicket = p
		d += 10.0
	return thicket if thicket != Vector2.INF else from + Vector2(0.0, - MIGRATE_MIN_RADII * 2.0) * radius


func _show_migration_marker() -> void :
	if _migration_marker == null:
		_migration_marker = Node3D.new()
		_migration_marker.name = "MigrationMarker"
		_migration_marker.set_meta(&"marker_kind", &"migration")
		_migration_marker.add_to_group(&"hud_marker")
		add_child(_migration_marker)
	_migration_marker.visible = true
	_migration_marker.position = Vector3(migrate_to.x, terrain.height_at(migrate_to), migrate_to.y)



func _arrive_inland(away: bool) -> void :
	migrating = false
	nest_inland = true
	nest_at = migrate_to
	nest.place(nest_at)
	grove.nest_at = nest_at
	grove.refresh()
	if _migration_marker != null:
		_migration_marker.visible = false
	_apply_pack()
	GameState.add_lifetime(&"migrations", 1.0)
	if away:
		EventBus.toast_requested.emit("While you were away, your kin finished the walk inland. Your nest is in its new home.")
	else:
		EventBus.caption_requested.emit("A new home.", 3.0)
		EventBus.toast_requested.emit("Your kin settle into their new nest, inland. Downed, you wake here now.")
	SaveManager.request_save()





const BRAIN_LEVELS: = [40.0, 150.0, 450.0, 1100.0, 2500.0]

const BRAIN_DNA_BONUS: = 0.05
const BRAIN_VOICE: = [
	["Warm stone. Good.", "Cold water. Bad."], 
	["The small ones follow you. They are yours."], 
	["The light will come back. It always has."], 
	["The big ones in the thicket. They remember you."], 
	["You have been many things. A speck. A cell. Many cells.", "You remember."], 
]



func instinct_driving() -> bool:
	return control != null and control.driver == &"instinct"





const STANCES: = [
	["Balanced", "It hunts what it can beat and eat.", 
		"Hunts what it can beat and eat, befriends nests (with Sociable), and runs from the rest. The pack hunts smaller game near you."], 
	["Aggressive", "It attacks anything it can beat, nests too.", 
		"Attacks anything it can beat, nests too, and runs only from what it can't. The pack hunts anything up to your size."], 
	["Passive", "It starts no fights.", 
		"Starts no fights: it eats what's lying about and keeps away from trouble. The pack only defends you."], 
	["Friendly", "It wins nests over and harms nothing.", 
		"Goes to every nest it knows to win it over, and harms nothing. The pack only defends you."], 
]
var instinct_stance: = 0



func cycle_stance() -> void :
	var next: = (instinct_stance + 1) % STANCES.size()
	if next == InstinctBrain.Stance.FRIENDLY and not can_befriend():
		next = (next + 1) % STANCES.size()
	set_stance(next)


func set_stance(stance: int) -> void :
	instinct_stance = clampi(stance, 0, STANCES.size() - 1)
	EventBus.toast_requested.emit("Stance: %s. %s" % [STANCES[instinct_stance][0], STANCES[instinct_stance][1]])
	SaveManager.request_save()



func stance_info() -> Array:
	return STANCES[instinct_stance]



func can_befriend() -> bool:
	return Stats.get_value(&"instinct_sociable") >= 1.0




func _credit(amount: float) -> void :
	var by_instinct: = instinct_driving()
	Economy.add(&"biomass", amount, &"forage_auto" if by_instinct else &"forage_player")
	(instinct_estimate if by_instinct else player_estimate).add(amount)




func instinct_offline_rate() -> float:
	if Upgrades.get_level(&"instinct_core") <= 0:
		return 0.0
	var eff: = Stats.get_value(&"auto_offline_eff")
	var own: = instinct_estimate.offline_rate(eff)
	var yours: = player_estimate.offline_rate(eff)
	return own + maxf(yours - own, 0.0) * clampf(Stats.get_value(&"instinct_habits"), 0.0, 1.0)



func brain_dna() -> float:
	return maxf(GameState.get_lifetime(&"dna_earned") - maxf(dna_at_landing, 0.0), 0.0)



func brain_thresholds() -> Array:
	return BRAIN_LEVELS


static func brain_level_for(dna: float) -> int:
	var level: = 0
	for need in BRAIN_LEVELS:
		if dna >= need:
			level += 1
	return level



func _update_mind(dt: float) -> void :
	var instinct: = control.instinct
	instinct.diet = diet
	instinct.stance = instinct_stance as InstinctBrain.Stance
	instinct.engulf_ratio = Stats.get_value(&"engulf_ratio")
	var style: = attack_style()
	instinct.weapon_dps = maxf(weapons.dps(Stats.get_value, mass, true), 
		float(style.damage) * mass * Stats.get_value(&"weapon_damage_mult") / maxf(float(style.cooldown), 0.3))
	instinct.attack_reach = float(style.reach) * player.radius
	instinct.home_point = nest.at if nest_found else Vector2.INF


	creature_field.player_notice_mult = Stats.get_value(&"predator_sense_mult")\
	* (1.0 - clampf(Stats.get_value(&"herd_cover"), 0.0, 0.8) if _among_herd() else 1.0)


	instinct.pickup_point = skeletons.nearest(player.plane_position(), creature_field.view_radius)\
	if Stats.get_value(&"instinct_scavenger") >= 1.0 else Vector2.INF
	instinct.dig_point = digs.nearest(player.plane_position(), creature_field.view_radius) if digs.active else Vector2.INF

	var meal: CarcassField.Carcass = null
	if _carrion_def != null and _digests(_carrion_def):
		var now: = Time.get_ticks_msec()



		var pos: = player.plane_position()
		if _meal != null and _meal.alive() and int(_meal_skip.get(_meal, 0)) <= now\
		and _meal.at.distance_to(pos) < creature_field.view_radius * 1.5\
		and (instinct_driving() or _meal.at.distance_to(pos) - _meal.extent < player.radius * EAT_ASSIST_RADII):
			meal = _meal
		else:
			meal = carcasses.nearest(pos, creature_field.view_radius * 1.2, 
				func(k: CarcassField.Carcass) -> bool: return int(_meal_skip.get(k, 0)) <= now)

		if meal != _meal:
			_meal = meal
			_meal_since = now
		elif meal != null and now - maxi(_meal_since, _last_meal_bite) > MEAL_GIVE_UP_MS and instinct_driving():
			_meal_skip[meal] = now + MEAL_SKIP_MS
			_meal = null
			meal = null
	var spot: = _meal_spot(meal) if meal != null else {}

	if spot.is_empty():
		spot = _browse_spot()
	instinct.meal_point = spot.get("stand", Vector2.INF)
	instinct.meal_face = spot.get("face", Vector2.INF)



	var eating: = Time.get_ticks_msec() - maxi(_last_meal_bite, _last_browse) < EAT_ASSIST_MS
	var near: bool = instinct.meal_point != Vector2.INF and not player.frozen and not _in_opening\
	and instinct.meal_point.distance_to(player.plane_position()) < player.radius * (EAT_ASSIST_RADII if eating else 1.0)
	control.player.settle_point = instinct.meal_point if near else Vector2.INF
	control.player.settle_face = instinct.meal_face if near else Vector2.INF
	if not player.frozen and not _in_opening:
		if instinct_driving():
			instinct_estimate.advance(dt)
			GameState.add_lifetime(&"instinct_seconds", dt)
		elif _moving():
			player_estimate.advance(dt)
	GameState.set_phase_value(&"instinct_driving", 1.0 if instinct_driving() else 0.0)
	GameState.set_phase_value(&"auto_forced", 1.0 if control.auto_forced else 0.0)
	var level: = brain_level_for(brain_dna())
	if level > brain_level:
		_brain_grows(level)
	GameState.set_phase_value(&"brain_level", brain_level)


func _apply_brain() -> void :
	if brain_level > 0:
		Stats.set_source(&"brain", [{"stat": &"dna_gain_mult", "op": StatModifierEffect.Op.ADD_PCT, 
			"value": BRAIN_DNA_BONUS * brain_level}])
	else:
		Stats.remove_source(&"brain")




func _brain_grows(level: int) -> void :
	var before: = brain_level
	brain_level = level
	_apply_brain()
	_apply_pack()
	Unlocks.check_now()
	var hud: = get_tree().get_first_node_in_group(&"hud")
	var voice: Typewriter = hud.get(&"voice") if hud != null else null
	if voice != null and before >= 0:
		for i in range(before, level):
			for line: String in BRAIN_VOICE[mini(i, BRAIN_VOICE.size() - 1)]:
				voice.add_line(line)
		voice.add_call( func() -> void : get_tree().create_timer(4.0).timeout.connect(voice.fade_out.bind(2.0)))
	EventBus.toast_requested.emit("Brain %d: your pack can be %d strong, and DNA flows %d%% faster." % [level, pack_size(), 
		roundi(BRAIN_DNA_BONUS * level * 100.0)])
	SaveManager.request_save()



func is_downed() -> bool:
	return _downed > 0.0



func skill_totals() -> Dictionary:
	return skill_levels(layouts[equipped])




func _start_opening() -> void :
	var hud: = get_tree().get_first_node_in_group(&"hud")
	var voice: Typewriter = hud.get(&"voice") if hud != null else null
	if voice == null:
		return
	if opening_seen:

		voice.add_line(RETURN_LINE)
		voice.add_call( func() -> void : get_tree().create_timer(4.0).timeout.connect(voice.fade_out.bind(2.0)))
		return
	_in_opening = true

	creature_field.process_mode = Node.PROCESS_MODE_DISABLED


	control.held = true
	voice.delay(OPENING_DELAY)
	for line: Array in OPENING:
		voice.add_line(line[0], line[1])
	voice.add_call( func() -> void :
		voice.fade_out(2.0)
		if hud.has_method(&"show_inheritance"):
			hud.call(&"show_inheritance", _end_opening)
		else:
			_end_opening())


func _end_opening() -> void :
	_in_opening = false
	creature_field.process_mode = Node.PROCESS_MODE_INHERIT
	opening_seen = true
	control.held = false
	player_brain.note_input()
	SaveManager.request_save()


func is_in_opening() -> bool:
	return _in_opening or _cinematic



func set_cinematic(on: bool) -> void :
	_cinematic = on
	if creature_field != null:
		creature_field.apex_enabled = not on




func _build_environment() -> void :
	_env = Environment.new()
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.glow_enabled = true
	_env.glow_intensity = 0.35
	_env.glow_bloom = 0.0
	_env.glow_hdr_threshold = 1.0
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_depth_curve = 1.0
	var world_env: = WorldEnvironment.new()
	world_env.environment = _env
	add_child(world_env)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, 35.0, 0.0)
	sun.shadow_enabled = false
	add_child(sun)
	LandKit.apply_air(_env, sun, 1.0, LandKit.make_sky())

	terrain = LandTerrain.new()
	terrain.name = "Terrain"
	add_child(terrain)
	_sea = MeshInstance3D.new()
	_sea.name = "Sea"
	_sea.mesh = PlaneMesh.new()
	add_child(_sea)


func _build_player() -> void :
	player = Organism.new()
	player.name = "Player"
	player.stat_source = Stats.get_value
	player.bounds = _player_bounds
	add_child(player)
	player_body = CreatureBody.new()
	player_body.primary = true
	player_body.name = "Body"
	player.add_child(player_body)
	player.body = player_body
	control = ControlBrain.new()
	player_brain = control.player
	player_brain.camera_relative = true
	player_brain.walk_ended.connect(_on_walk_ended)
	player.set_brain(control)
	camera_rig = OrbitCamera.new()
	camera_rig.name = "CameraRig"
	camera_rig.target = player
	camera_rig.ground = terrain.height_at
	camera_rig.default_pitch = def.camera_pitch
	camera_rig.pitch_min = def.camera_pitch_min
	camera_rig.pitch_max = def.camera_pitch_max
	camera_rig.idle_return = def.camera_idle_return
	add_child(camera_rig)
	player_brain.camera = camera_rig.camera
	dof = LandDof.new()
	dof.name = "DepthOfField"
	dof.subject = player_body
	camera_rig.camera.add_child(dof)


func _build_food() -> void :
	food_field = FoodField.new()
	food_field.name = "Food"
	food_field.absorb_target = player
	food_field.grazing = false
	food_field.fit_to_land = true
	add_child(food_field)
	food_field.edible = _digests
	food_field.height_at = terrain.height_at

	for tier: CreatureTierDef in tiers:
		for entry in tier.food_spawns:
			if entry != null and entry.food != null:
				food_field.capacities[entry.food.id] = maxi(int(food_field.capacities.get(entry.food.id, 0)), entry.max_count)

	for plant: PlantDef in ContentDB.for_phase(&"PlantDef", PHASE_ID):
		for food: FoodDef in [plant.leaf, plant.seed_pod]:
			if food != null:
				food_field.register_drop(food, maxi(int(food_field.capacities.get(food.id, 0)), 
					LandFlora.MAX_FED * (plant.leaves + 1) + 8))
	if tiers.is_empty():
		food_field.set_spawns(def.spawns)
	plant_field = LandFlora.new()
	plant_field.name = "Plants"
	plant_field.food_field = food_field
	plant_field.height_at = terrain.height_at
	add_child(plant_field)
	plant_meals = PlantMeals.new()
	plant_meals.name = "PlantMeals"
	plant_meals.flora = plant_field
	add_child(plant_meals)
	player_body.ground = terrain.height_at
	skeletons = SkeletonField.new()
	skeletons.name = "Skeletons"
	skeletons.player = player
	skeletons.height_at = terrain.height_at
	skeletons.on_land = func(p: Vector2, margin: float) -> Vector2: return zones.settle(p, margin) if zones != null else p
	skeletons.found.connect(found_part)
	add_child(skeletons)

	digs = DigField.new()
	digs.name = "Digs"
	digs.player = player
	digs.height_at = terrain.height_at
	digs.on_land = skeletons.on_land
	digs.dug.connect(_on_dug)
	add_child(digs)
	vision = VisionFilter.new()
	vision.name = "Vision"
	vision.eases_down = true
	add_child(vision)



func _apply_mass() -> void :
	var r: = def.radius_for_mass(mass)
	_place_sea()
	player.size = mass
	player.radius = r
	player_body.set_radius(r)

	var reach: = player_body.shape.bound if player_body.shape != null else 1.0
	camera_rig.base_distance = r * maxf(def.camera_distance_radii, reach * 3.4)

	camera_rig.near_plane = clampf(0.02 * r, 0.02, 2.0)
	camera_rig.far_plane = maxf(LandKit.AIR_FOG_END * r * 1.3, 2000.0)
	terrain.set_camera_clearance(camera_rig.base_distance * 0.35)
	dof.set_body_length(4.0 * r)


	camera_rig.max_zoom = Stats.get_value(&"zoom_range")
	var wide: = maxf(camera_rig.max_zoom / CameraRig.MAX_ZOOM, 1.0)
	food_field.view_radius = r * def.camera_distance_radii * 1.4 * wide
	food_field.active_radius = r * def.active_radius_radii
	food_field.set_player_scale(mass, r)
	food_field.position.y = FOOD_HEIGHT * r
	if grove != null:
		grove.set_mass(mass, r)
	plant_field.active_radius = food_field.active_radius
	plant_field.view_radius = food_field.view_radius
	plant_field.set_view_distance(LandKit.AIR_FOG_END * r * 1.1)
	if nest != null:
		nest.set_player_scale(mass, r)
	creature_field.view_radius = food_field.view_radius
	creature_field.active_radius = food_field.active_radius
	_update_max_hp(false)
	_sea.material_override = LandKit.water_material(r)


	_sea.scale = Vector3(GROUND_RADII * r, 1.0, GROUND_RADII * r)
	LandKit.apply_air(_env, sun, r, _env.sky)
	_shown_light = -1.0
	terrain.set_radius(r)


	if not _update_tier():
		terrain.follow(player.plane_position(), true)
	GameState.set_phase_value(&"size", mass)
	EventBus.size_changed.emit(mass, growth_level)




func _place_sea() -> void :
	var r: = def.radius_for_mass(mass0)
	_sea.position.y = 0.03 * r
	terrain.shore_run = 6.0 * r
	terrain.shore_depth = 2.0 * r
	_follow_sea(player.plane_position())


func _follow_sea(at: Vector2) -> void :
	var step: = 20.0 * player.radius
	_sea.position.x = roundf(at.x / step) * step
	_sea.position.z = roundf(at.y / step) * step







func _update_tier() -> bool:
	if tiers.is_empty():
		GameState.set_phase_value(&"tier", 1.0)
		return false
	var best: CreatureTierDef = null
	var next_gate: = 0.0
	for t: CreatureTierDef in tiers:
		if t.size_gate <= mass * 1.0001:
			if best == null or t.index > best.index:
				best = t
		elif next_gate == 0.0 or t.size_gate < next_gate:
			next_gate = t.size_gate
	if best == null:
		best = tiers[0]
	GameState.set_phase_value(&"next_tier_size", next_gate)
	GameState.set_phase_value(&"tier", best.index)
	if best == current_tier:
		return false
	var first: = current_tier == null
	current_tier = best
	zones = LandMap.new(land_seed, ContentDB.for_phase(&"ZoneDef", PHASE_ID), best.index, 
		SEA_BEHIND_RADII * def.radius_for_mass(mass0))
	terrain.coast = zones.coast_depth
	terrain.zone_depth = zones.zone_depth
	terrain.set_seed(land_seed)
	terrain.configure(best, zones, def.radius_for_mass(best.size_gate))
	terrain.follow(player.plane_position(), true)
	food_field.zones = zones
	food_field.set_spawns(best.food_spawns)
	food_field.refresh_heights()
	if plant_field.zones == null:
		plant_field.setup(zones, land_seed, ContentDB.for_phase(&"PlantDef", PHASE_ID), player.plane_position())
	else:
		plant_field.refresh_heights()
	skeletons.refresh_heights()
	digs.refresh_heights()
	carcasses.refresh_heights()
	creature_field.zones = zones
	creature_field.set_tier(best.index)
	events.tier = best.index
	events.zones = zones
	nests.zones = zones
	nests.tier = best.index
	nests.gate_radius = def.radius_for_mass(best.size_gate)
	nests.rebuild()
	if best.index >= 2 and not nest_found:
		_find_nest.call_deferred()
	if not first:
		food_field.initial_fill(player.radius * 3.0)
		camera_rig.play_zoom_out()
		EventBus.tier_reached.emit(best.index)
		SaveManager.request_save()
	return true


func complexity_budget() -> int:
	return current_tier.complexity if current_tier != null else def.complexity_budget


func organ_slots() -> int:
	return current_tier.organ_slots if current_tier != null else def.organ_slots





func _update_day(force: bool = false) -> void :
	if day == null:
		return
	var now: = Time.get_unix_time_from_system()
	var light: = day.daylight_at(now)
	if night_override >= 0.0:
		light = lerpf(light, 0.0, night_override)
	darkness = 1.0 - light
	GameState.set_phase_value(&"daylight", light)
	_apply_night(day.part_at(now))
	if not force and _shown_light >= 0.0 and absf(light - _shown_light) < LIGHT_STEP:
		return
	_shown_light = light

	var sun_t: = clampf(day.seconds_into(now) / maxf(day.day + day.dusk, 1.0), 0.0, 1.0)
	var pitch: = - lerpf(50.0, lerpf(10.0, 62.0, sin(sun_t * PI)), light)
	var yaw: = lerpf(35.0, lerpf(-70.0, 110.0, sun_t), light)
	sun.rotation_degrees = Vector3(pitch, yaw, 0.0)
	var twilight: = 1.0 - absf(2.0 * light - 1.0)
	sun.light_energy = lerpf(MOON_ENERGY, LandKit.SUN_ENERGY, light)
	sun.light_color = MOON_COLOR.lerp(LandKit.SUN_COLOR, light).lerp(Color(1.0, 0.6, 0.38), twilight * 0.6)
	var sky: = _env.sky.sky_material as ProceduralSkyMaterial
	if sky != null:
		sky.sky_top_color = NIGHT_SKY_TOP.lerp(LandKit.SKY_TOP, light)
		sky.sky_horizon_color = NIGHT_SKY_HORIZON.lerp(LandKit.SKY_HORIZON, light).lerp(DUSK_SKY_HORIZON, twilight * 0.7)
		sky.ground_horizon_color = sky.sky_horizon_color.darkened(0.2)
		sky.sky_energy_multiplier = lerpf(0.4, 1.0, light)
	_env.ambient_light_color = NIGHT_AMBIENT.lerp(LandKit.AIR_AMBIENT, light)
	_env.ambient_light_energy = lerpf(NIGHT_AMBIENT_ENERGY, LandKit.AIR_AMBIENT_ENERGY, light)
	_env.fog_light_color = NIGHT_HAZE.lerp(LandKit.AIR_HAZE, light).lerp(Color(0.95, 0.62, 0.48), twilight * 0.35)
	food_field.set_darkness(darkness)
	terrain.set_darkness(darkness)




func _apply_night(part: TimeOfDay.Part) -> void :
	if _night_sight < 0:
		_night_sight = night_sight()
	var loss: = sight_loss(part, _night_sight, def)
	if loss != _sight_loss:
		_sight_loss = loss
		var mods: Array = []
		if loss > 0:
			mods = [{"stat": &"vision", "op": StatModifierEffect.Op.FLAT, "value": - float(loss)}]
		Stats.set_source(&"night:vision", mods)
	var slow: = 1.0 - clampf(Stats.get_value(&"night_slowdown"), 0.0, 0.9) * darkness
	if absf(slow - _slow_applied) > 0.01:
		_slow_applied = slow
		Stats.set_source(&"night", [{"stat": &"move_speed", "op": StatModifierEffect.Op.MULT, "value": slow}])



static func sight_loss(part: TimeOfDay.Part, night_sight: int, tuning: CreaturePhaseDef) -> int:
	var loss: = 0
	match part:
		TimeOfDay.Part.DUSK, TimeOfDay.Part.DAWN:
			loss = tuning.dusk_sight_loss
		TimeOfDay.Part.NIGHT:
			loss = tuning.night_sight_loss
	return maxi(loss - night_sight, 0)




func night_sight() -> int:
	var levels: = int(Stats.get_value(&"night_sight"))
	if int(copies().get(&"eyes", 0)) > 0 and Evolution.loadout.level_of(&"eyes") >= def.night_eyes_level:
		levels += 1
	return levels



func player_colors() -> Array:
	var legacy_hue: Variant = Legacy.value(GameState.legacy, &"hue")
	if legacy_hue is Dictionary:
		var html: Array = (legacy_hue as Dictionary).get("colors", [])
		if html.size() >= 3:
			return [Color.html(str(html[0])), Color.html(str(html[1])), Color.html(str(html[2]))]
	return MicroPhase.PLAYER_COLORS.duplicate()


func environment() -> Environment:
	return _env





func begin_exit() -> void :
	if awakening.running() or _in_opening or player.frozen or is_instance_valid(_editor) or _courting:
		return
	if not def.exit_ready(Unlocks.ctx):
		return
	awakening.start(self)



func end_exit() -> void :
	if awakening.step != AwakeningSequence.Step.IDLE:
		awakening.restore()


func _on_awakening_finished() -> void :
	GameState.add_lifetime(&"awakenings", 1.0)
	GameState.complete_phase(def.id, get_legacy_traits(), phase_summary())
	SaveManager.request_save()



var _gathered: = false


func gather_brood(on: bool) -> void :
	_gathered = on
	_apply_pack()



func get_legacy_traits() -> Dictionary:
	var part_len: = day.length() if day != null else 1.0
	var nest_time: = {}
	for zone: ZoneDef in ContentDB.for_phase(&"ZoneDef", PHASE_ID):
		nest_time[zone.id] = GameState.get_lifetime(StringName("nest_in_" + String(zone.id)))
	return CreatureLegacy.compute({
		"diet": diet, 
		"allied": int(GameState.get_lifetime(&"nests_allied")), 
		"raided": int(GameState.get_lifetime(&"nests_raided")), 
		"brood": brood_count(), 
		"generations": generation, 
		"lived": {"day": GameState.get_lifetime(&"lived_day"), "night": GameState.get_lifetime(&"lived_night"), 
			"twilight": GameState.get_lifetime(&"lived_twilight")}, 
		"shares": {"day": def.day_seconds / part_len, "night": def.night_seconds / part_len, 
			"twilight": (def.dusk_seconds + def.dawn_seconds) / part_len}, 
		"nest": nest_time, 
		"hue": hue, 
		"colors": CreatureBody.hued(player_colors(), hue), 
	})


func phase_summary() -> Dictionary:
	var pace: = GameState.pacing_log()
	var fates: = PackedStringArray()
	for species: CreatureDef in ContentDB.for_phase(&"CreatureDef", PHASE_ID):
		if species.nesting and nests != null and (nests.is_extinct(species) or nests.is_allied_species(species)):
			fates.append("%s %s" % [species.get_title(), "extinct" if nests.is_extinct(species) else "allied"])
	return {"rows": [
		["Time played", NumberFormatter.format_duration(pace.play_seconds())], 
		["Mass", NumberFormatter.format_mass(mass)], 
		["Generations", str(generation)], 
		["Brood", str(brood_count())], 
		["Nests allied / raided", "%d / %d" % [int(GameState.get_lifetime(&"nests_allied")), int(GameState.get_lifetime(&"nests_raided"))]], 
		["Fates", ", ".join(fates) if not fates.is_empty() else "none"], 
		["DNA earned on land", NumberFormatter.format(brain_dna())], 
	], "size": mass}


func debug_command(args: PackedStringArray) -> String:
	match args[0] if args.size() > 0 else "":
		"mass":
			if args.size() < 2:
				return "mass %s (start %s)" % [NumberFormatter.format_mass(mass), NumberFormatter.format_mass(mass0)]
			mass = maxf(float(args[1]), 0.001)
			_apply_mass()
			return "Mass now %s" % NumberFormatter.format_mass(mass)
		"grow":
			var n: = int(args[1]) if args.size() > 1 else 1
			for i in n:
				growth_level += 1
			mass = def.mass_at(mass0, growth_level)
			_apply_mass()
			return "Grew %d: Mass %s" % [n, NumberFormatter.format_mass(mass)]
		"heritage":
			var entry: = GameState.heritage_of(PHASE_ID)
			var lines: = PackedStringArray()
			for m in entry.get("mods", []):
				lines.append("%s ×%.3f" % [m.get("stat", ""), float(m.get("value", 1.0))])
			lines.append("cells %s/s (offline %s/s), reserve +%d%%" % [NumberFormatter.format(cell_rate(false)), 
				NumberFormatter.format(cell_rate(true)), roundi(reserve_bonus * 100.0)])
			return "\n".join(lines)
		"opening":
			opening_seen = false
			_start_opening()
			return "Playing the opening again"
		"editor":
			open_editor(true)
			return "Creature Editor"
		"body":
			return JSON.stringify(design.to_dict())
		"skeleton":
			var bones: = skeletons.spawn_near(player.plane_position())
			return "A skeleton nearby" if bones != null else "Nothing left to find yet"
		"find":
			if args.size() < 2:
				return "find <part id>"
			var part: = ContentDB.get_def(&"PartDef", StringName(args[1])) as PartDef
			if part == null:
				return "No part %s" % args[1]
			found_part(part)
			return "Found %s" % part.get_title()
		"layout":
			swap_layout()
			return "%s layout" % equipped
		"seed":
			parts.clear()
			organs.clear()
			var notes: = _seed_parts_from_cell()
			_apply_design()
			return "\n".join(notes)
		"time":

			var offsets: = {"day": 30.0, "noon": day.day * 0.5, "dusk": day.day + 1.0, 
				"night": day.day + day.dusk + 1.0, "dawn": day.day + day.dusk + day.night + 1.0}
			if args.size() < 2:
				return "%s, daylight %.2f (%.0f s into a %.0f s day)" % [TimeOfDay.Part.keys()[day.part_at(Time.get_unix_time_from_system())], 
					1.0 - darkness, day.seconds_into(Time.get_unix_time_from_system()), day.length()]
			var into: = float(offsets.get(args[1], args[1].to_float()))
			day_anchor = Time.get_unix_time_from_system() - into
			day = def.time_of_day(day_anchor)
			_update_day(true)
			SaveManager.request_save()
			return "Now %s" % TimeOfDay.Part.keys()[day.part_at(Time.get_unix_time_from_system())]
		"event":

			return ("Started %s" % args[1]) if args.size() > 1 and events.trigger(StringName(args[1])) else "event <fruit_drop|glow_beetle|rogue|epic>"
		"spawn":

			var species: = ContentDB.get_def(&"CreatureDef", StringName(args[1])) as CreatureDef if args.size() > 1 else null
			if species == null:
				return "spawn <species id> [mass]"
			var at: = player.plane_position() + player.facing() * player.radius * 4.0
			creature_field.spawn_at(species, float(args[2]) if args.size() > 2 else species.size, at)
			return "A %s" % species.get_title()
		"hurt":
			_hurt(player.max_hp * (float(args[1]) if args.size() > 1 else 0.5), true)
			return "%s / %s health" % [NumberFormatter.format(player.hp), NumberFormatter.format(player.max_hp)]
		"nest":

			_find_nest()
			player.set_plane_position(nest.at + Vector2(0.0, - player.radius * 3.0))
			camera_rig.snap()
			return "At the nest (%d kin), generation %d" % [nest.kin.size(), generation]
		"court":
			court()
			return "Courting"
		"egg":

			if args.size() > 1 and args[1] == "hatch":
				for i in eggs.size():
					eggs[i] = 0.0
				_hatch_eggs()
				return "Hatched: %d young, brood %d" % [young, brood_count()]
			return "Laid (%d eggs)" % eggs.size() if lay_egg() else "Can't lay: %s / %s Biomass, %d of %d young" % [
				NumberFormatter.format(Economy.get_amount(&"biomass")), NumberFormatter.format(egg_cost()), young + eggs.size(), brood_cap()]
		"pack":
			toggle_pack()
			return "Pack %s: %d out of %d" % ["out" if pack_called else "home", nest.pack().size(), brood_count()]
		"wildlife":
			return "%d around you: %s" % [creature_field.live_count(), creature_field.band_counts()]
		"dens":

			var lines: = PackedStringArray()
			for site in nests.live_sites():
				var st: = nests.state_of(site.key)
				lines.append("%s %s: %d members, trust %d, %s, %.0f radii away" % [site.key, (site.def as CreatureDef).get_title(), 
					(site.members as Array).size(), roundi(float(st.trust)), st.state if st.state != "" else "unknown", 
					(site.at as Vector2).distance_to(player.plane_position()) / player.radius])
			return "\n".join(lines) if not lines.is_empty() else "No nests near you"
		"den":

			var site: = _nearest_den()
			if site.is_empty():
				return "No nests near you"
			player.set_plane_position((site.at as Vector2) + Vector2(0.0, - float(site.radius) - player.radius * 4.0))
			camera_rig.snap()
			return "At the %s nest %s" % [(site.def as CreatureDef).get_title(), site.key]
		"befriend":

			var site: = _nearest_den()
			if site.is_empty():
				return "No nests near you"
			nests._add_trust(site, NestSites.TRUST_FULL)
			return "Allied: %s (%s)" % [site.key, nests.state_of(site.key).state]
		"raid":

			var site: = _nearest_den()
			if site.is_empty():
				return "No nests near you"
			nests.provoke(site.key)
			for c: Organism in (site.members as Array).duplicate():
				creature_field.player_hit(c, c.hp + 1.0, 1.0)
			return "Raided %s" % site.key
		"answer":
			return "Answered: %+.1f trust" % answer_display(StringName(args[1]) if args.size() > 1 else &"sing")
		"migrate":

			if args.size() > 1 and args[1] == "arrive" and migrating:
				_arrive_inland(false)
				return "Arrived inland at %s" % nest_at
			if not nest_found:
				_find_nest()
			_start_migration()
			return "Migrating to %s (%.0f radii away)" % [migrate_to, migrate_to.distance_to(player.plane_position()) / player.radius]
		"awaken":

			awakening.start(self)
			return "Awakening"
		"checklist":
			var lines: = PackedStringArray()
			for c in def.exit_requirements:
				lines.append("%s %s" % ["✔" if c.is_met(Unlocks.ctx) else "○", c.text()])
			return "\n".join(lines)
		"zone":

			var target: = zones.nearest_point(player.plane_position(), StringName(args[1]) if args.size() > 1 else TAR_PITS, 
				INF, current_tier.biome_scale / 40.0) if zones != null else Vector2.INF
			if target == Vector2.INF:
				return "None near"
			player.set_plane_position(target)
			camera_rig.snap()
			return "In %s" % (args[1] if args.size() > 1 else "tar_pits")
		"tier":
			return "T%d %s: complexity %d, organs %d, next at %s" % [current_tier.index if current_tier != null else 0, 
				current_tier.get_title() if current_tier != null else "", complexity_budget(), organ_slots(), 
				NumberFormatter.format_mass(GameState.get_phase_value(&"next_tier_size"))]
	return ""


func save_data() -> Dictionary:
	var saved_layouts: = {}
	for key in layouts:
		saved_layouts[key] = layout_to_save(layouts[key])
	return {"mass": mass, "mass0": mass0, "growth": growth_level, "reserve_bonus": reserve_bonus, 
		"diet_lock": String(diet_lock), "grove": grove.to_save() if grove != null else _grove_saved, 
		"saved_at": Time.get_unix_time_from_system(), "opening_seen": opening_seen, "begun": begun, "land_seed": land_seed, "hue": hue, "day_anchor": day_anchor, 
		"body": design.to_dict() if design != null else {}, "layouts": saved_layouts, "equipped": equipped, 
		"generation": generation, "nest_found": nest_found, "nest_at": [nest_at.x, nest_at.y], 
		"young": young, "eggs": eggs.duplicate(), "pack_called": pack_called, "stance": instinct_stance, 
		"instinct": instinct_estimate.to_dict(), "player_rate": player_estimate.to_dict(), "dna_at_landing": dna_at_landing, 
		"brain_level": brain_level, "nests": nests.to_dict() if nests != null else {}, 
		"migrating": migrating, "migrate_to": [migrate_to.x, migrate_to.y] if migrate_to != Vector2.INF else [], "nest_inland": nest_inland}




static func limbs_out_of_parts(layout: Dictionary) -> int:
	var parts: Array = layout.get("parts", [])
	var moved: = 0
	for i in range(parts.size() - 1, -1, -1):
		var entry: Dictionary = parts[i]
		if ContentDB.get_def(&"PartDef", StringName(str(entry.get("part", "")))) is LegPartDef:
			(layout.legs as Array).append({"part": entry.part, "p": entry.get("p", Vector3.ZERO), "mirror": (entry.get("mirror", false) == true)})
			parts.remove_at(i)
			moved += 1
	return moved





static func center_unmirrored(body: PrimBody, layouts_list: Array) -> int:
	var moved: = 0
	for i in body.shapes.size():
		var shape: = body.shapes[i]
		if shape.mirror or absf(shape.center.x) < 0.001:
			continue
		var riders: Array = []
		for layout: Dictionary in layouts_list:
			for key in ["legs", "parts"]:
				for entry: Dictionary in layout.get(key, []):
					var where: = body.pin(entry.get("p", Vector3.ZERO))
					if int(where.get("index", -1)) == i:
						riders.append([entry, where])
		shape.center.x = 0.0
		for rider: Array in riders:
			var entry: Dictionary = rider[0]
			entry.p = body.unpin(rider[1], entry.p)
			if entry.has("n"):
				entry.n = body.normal(entry.p)
		moved += 1
	return moved





static func settle_layout(body: PrimBody, layout: Dictionary) -> int:
	var moved: = 0
	for key in ["legs", "parts"]:
		for attached: Dictionary in layout.get(key, []):
			var p: Vector3 = attached.get("p", Vector3.ZERO)
			if absf(body.sdf(p)) > 0.02:
				attached.p = body.snap(p)
				if attached.has("n"):
					attached.n = body.normal(attached.p)
				moved += 1
	return moved


static func empty_layout() -> Dictionary:
	return {"legs": [], "parts": [], "organs": []}


static func layout_to_save(layout: Dictionary) -> Dictionary:
	var out: = {"legs": [], "parts": [], "organs": []}
	for key in ["legs", "parts"]:
		for l: Dictionary in layout.get(key, []):
			var p: Vector3 = l.get("p", Vector3.ZERO)
			var entry: = {"part": String(l.get("part", "")), "p": [p.x, p.y, p.z], "mirror": (l.get("mirror", false) == true)}
			if l.has("n"):
				var n: Vector3 = l.n
				entry["n"] = [n.x, n.y, n.z]


			for k in ["knee", "ankle", "thick"]:
				if l.has(k):
					var v: Vector3 = l[k]
					entry[k] = [v.x, v.y, v.z]
			if l.has("toe"):
				var toe: Vector3 = l.toe
				entry["toe"] = [toe.x, toe.z]
			if l.has("joints"):
				var joints: Array = []
				for j: Vector3 in l.joints:
					joints.append([j.x, j.y, j.z])
				entry["joints"] = joints
			if l.has("style"):
				entry["style"] = str(l["style"])

			for k in ["size", "spin"]:
				if l.has(k):
					entry[k] = float(l[k])
			out[key].append(entry)
	for id in layout.get("organs", []):
		out.organs.append(String(id))
	if layout.has("ground"):
		out["ground"] = float(layout.ground)
	return out


static func layout_from_save(d: Dictionary) -> Dictionary:
	var out: = empty_layout()
	if d.has("ground"):
		out["ground"] = float(d.ground)
	for key in ["legs", "parts"]:
		for raw in d.get(key, []):
			if raw is Dictionary:
				var entry: = {"part": StringName(str(raw.get("part", ""))), "p": PrimBody._vec(raw.get("p", []), Vector3.ZERO), 
					"mirror": (raw.get("mirror", false) == true)}
				if raw.has("n"):
					entry["n"] = PrimBody._vec(raw.get("n", []), Vector3.UP)
				for k in ["knee", "ankle", "thick"]:
					if raw.has(k):
						entry[k] = PrimBody._vec(raw[k], Vector3.ZERO)
				if raw.get("toe") is Array and (raw.toe as Array).size() >= 2:
					entry["toe"] = Vector3(float(raw.toe[0]), 0.0, float(raw.toe[1]))
				if raw.get("joints") is Array:
					var joints: Array = []
					for j in raw.joints:
						joints.append(PrimBody._vec(j, Vector3.ZERO))
					if joints.size() == 3:
						entry["joints"] = joints
				if raw.has("style"):
					entry["style"] = str(raw.style)
				for k in ["size", "spin"]:
					if raw.has(k):
						entry[k] = float(raw[k])
				out[key].append(entry)
	for id in d.get("organs", []):
		out.organs.append(StringName(str(id)))
	return out


func load_data(d: Dictionary) -> void :
	begun = (d.get("begun", false) == true)
	land_seed = int(d.get("land_seed", BIOME_SEED))
	mass0 = float(d.get("mass0", def.mass_start_g if def != null else 20.0))
	growth_level = int(d.get("growth", 0))
	mass = maxf(float(d.get("mass", mass0)), 0.001)
	reserve_bonus = float(d.get("reserve_bonus", 0.0))
	diet_lock = StringName(str(d.get("diet_lock", "")))
	_grove_saved = d.get("grove", [])
	_saved_at = float(d.get("saved_at", 0.0))
	if grove != null:
		grove.from_save(_grove_saved)
	opening_seen = (d.get("opening_seen", false) == true)
	hue = float(d.get("hue", 0.0))
	day_anchor = float(d.get("day_anchor", 0.0))
	var body: Dictionary = d.get("body", {})
	design = PrimBody.from_dict(body) if not (body.get("shapes", []) as Array).is_empty() else null
	layouts = {"active": empty_layout(), "idle": empty_layout()}
	var saved: Dictionary = d.get("layouts", {})
	for key in ["active", "idle"]:
		if saved.has(key):
			layouts[key] = layout_from_save(saved[key])

	if saved.is_empty() and d.has("legs"):
		layouts.active = layout_from_save({"legs": d.legs})
		layouts.idle = layout_from_save({"legs": d.legs})
	equipped = "idle" if str(d.get("equipped", "active")) == "idle" else "active"
	generation = maxi(int(d.get("generation", 1)), 1)
	nest_found = (d.get("nest_found", false) == true)
	var saved_nest: Array = d.get("nest_at", [0.0, 0.0])
	nest_at = Vector2(float(saved_nest[0]), float(saved_nest[1])) if saved_nest.size() >= 2 else Vector2.ZERO
	young = maxi(int(d.get("young", 0)), 0)
	eggs.clear()
	for at in d.get("eggs", []):
		eggs.append(float(at))
	pack_called = (d.get("pack_called", false) == true)
	instinct_stance = clampi(int(d.get("stance", 0)), 0, STANCES.size() - 1)
	instinct_estimate.from_dict(d.get("instinct", {}))
	player_estimate.from_dict(d.get("player_rate", {}))
	dna_at_landing = float(d.get("dna_at_landing", -1.0))
	brain_level = int(d.get("brain_level", 0))
	if nests != null:
		nests.from_dict(d.get("nests", {}))
	migrating = (d.get("migrating", false) == true)
	nest_inland = (d.get("nest_inland", false) == true)
	var to: Array = d.get("migrate_to", [])
	migrate_to = Vector2(float(to[0]), float(to[1])) if to.size() >= 2 else Vector2.INF
	if migrating and migrate_to == Vector2.INF:
		migrating = false
