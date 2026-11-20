class_name MicroPhase
extends Node3D











const SAVE_KEY: = &"micro"
const CAUSTICS_SHADER: = preload("res://phases/micro/shaders/caustics.gdshader")

const RUPTURE_LOSS: = 0.1
const REFORM_TIME: = 3.0
const REFORM_INVULNERABILITY: = 2.0
const ZONE_CHECK_INTERVAL: = 0.25
const PLAYER_COLORS: = [Color(0.08, 0.45, 0.42), Color(0.55, 1.0, 0.85), Color(0.4, 1.0, 0.9)]
const BIOME_SEED: = 1337


const ORIGIN_SHIFT_DISTANCE: = 2048.0



const FLOOR_UNIT: = 4.36
const FLOOR_PERIOD: = 64.0
const FLOOR_KEEP_RADIUS: = 3.0
const VENTS: = &"thermal_vents"
const VENT_SEARCH_INTERVAL: = 2.0

const ADRENALINE_TIME: = 3.0

const SPORE_BURST_RADII: = 4.0

const LURE_PULL: = 1.6


const KILL_HEAL_MIN_RATIO: = 0.15

const SUNBEAM_FOOD_MULT: = 2.0



const GRAZE_SETTLE: = 4.0
const GRAZE_GAP: = 1.0


const FORAGE_TAU: = 60.0

const CARRION_CHUNK_RADII: = 0.3


const ABSORB_MAX_RATE: = 50.0

const SIGHT_CAPTIONS: = ["", "Light. Dark. Something is out there.", "Shades of gray: blurs drifting past.", 
	"Shapes, and which way they lie.", "Color!", "Everything comes into focus."]

const SENSES: = [&"photoreceptors", &"light_spot", &"pigment_cup", &"color_opsins", &"crystalline_lens"]


const APEX_SEEK_MIN_HP: = 0.5


const TISSUE_TIER: = 5
const WORM_ASPECT: = 2.0


const FISH_TIER: = 6
const FISH_ASPECT: = 2.6




const SHORE_ZONE: = &"warm_shallows"
const BREATH_REFILL: = 4.0
const BREATHLESS_PUSH: = 7.0
const SHORE_SOURCE: = &"zone:warm_shallows"

const GUT_SECONDS: = 3.0

var def: MicroPhaseDef
var tiers: Array = []

var _exit_feature: StringName
var current_tier: TierDef


var growth_level: = 0
var _size: = 1.0


var _growth_from: = {"size": -1.0, "radius": 0.0, "camera": 0.0}
var zones: ZoneMap
var current_zone: ZoneDef

var offset_x: = 0.0
var offset_y: = 0.0
var _biome: BiomeField

var player: Organism
var player_body: CellBody
var control: ControlBrain
var player_brain: PlayerBrain
var food_field: FoodField
var plant_field: PlantField
var creature_field: CreatureField
var background: BackgroundLife
var events: EventDirector
var camera_rig: CameraRig
var abilities: AbilitySet
var colony: Colony
var emergence: EmergenceSequence

var effects: Node3D
var sun: DirectionalLight3D

var cinematic: = false

var vision: VisionFilter

var fog_override: = false

var instinct_estimate: = InstinctEstimator.new()
var _instinct_source: InstinctSource
var _env: Environment
var _floor_mat: ShaderMaterial
var _floor: MeshInstance3D
var _floor_level: = 0.0
var _seabed_tween: Tween
var _bokeh: CPUParticles3D
var _orb_def: FoodDef
var _carrion_def: FoodDef
var _reform_timer: = -1.0
var _editor_open: = false
var _body_dirty: = false
var _zone_timer: = 0.0
var _color_tween: Tween
var _frenzy_combo: = 0
var _frenzy_timer: = 0.0

var _graze_streak: = 0.0
var _graze_gap: = INF

var _forage_rate: = 0.0

var _gut_base: = 0.0
var _gut_amount: = 0.0

var _sun_forage: = 0.0
var _vent_marker: Node3D
var _vent_timer: = 0.0
var _loaded_colony: = 0
var _loaded_tissues: = false
var _loaded_school_from: = -1

var _breath: = -1.0
var _breathless: = false
var _deep_dir: = Vector2.ZERO
var _deep_timer: = 0.0
var _shore_push: = 0.0

var _multicellular_pending: = false
var _fish_pending: = false

var diet: StringName = Diet.GENERALIST
var _mouth_tags: Array = []

var weapons: = PlayerWeapons.new()
var _placed_parts: Dictionary = {}
var _adrenaline_left: = 0.0

var _absorb_tokens: = ABSORB_MAX_RATE




class InstinctSource:
	extends RefCounted
	var phase: Node

	func get_income_source_id() -> StringName:
		return &"instinct"

	func get_offline_rates() -> Dictionary:
		if Upgrades.get_level(&"instinct_core") <= 0:
			return {}
		var rate: float = phase.instinct_estimate.offline_rate(Stats.get_value(&"auto_offline_eff"))
		return {&"biomass": rate} if rate > 0.0 else {}

	func credits_online() -> bool:
		return false


func _ready() -> void :
	def = ContentDB.get_def(&"MicroPhaseDef", &"micro") as MicroPhaseDef
	tiers = ContentDB.for_phase(&"TierDef", &"micro")
	var stage: = ContentDB.get_def(&"PhaseDef", &"micro") as PhaseDef
	_exit_feature = stage.exit_feature if stage != null else &""
	_orb_def = ContentDB.get_def(&"FoodDef", &"biomass_orb") as FoodDef
	_carrion_def = ContentDB.get_def(&"FoodDef", &"carrion") as FoodDef
	add_to_group(&"phase")
	_build_environment()
	_build_player()
	_build_food()
	_build_creatures()
	_build_background()
	_build_events()
	_build_colony()
	_build_abilities()
	vision = VisionFilter.new()
	vision.name = "Vision"
	add_child(vision)
	emergence = EmergenceSequence.new()
	emergence.name = "Emergence"
	add_child(emergence)
	emergence.finished.connect(_on_emergence_finished)
	_instinct_source = InstinctSource.new()
	_instinct_source.phase = self
	OfflineProgress.register_source(_instinct_source)
	EventBus.grow_requested.connect(request_grow)
	EventBus.absorb_requested.connect(absorb)
	EventBus.mass_placed.connect(place_mass)
	EventBus.stat_changed.connect(_on_stat_changed)
	EventBus.parts_changed.connect(_refresh_player_parts)
	EventBus.mutation_chosen.connect( func(_id: StringName) -> void : control.instinct.basks = photosynthesizes())
	EventBus.body_changed.connect(_on_body_changed)
	EventBus.editor_toggled.connect(_on_editor_toggled)
	EventBus.phase_exit_requested.connect(begin_exit)
	EventBus.phase_sandbox_requested.connect(end_exit)
	SaveManager.register(SAVE_KEY, self)
	_apply_size(true)
	_rebuild_player_body()
	_refresh_diet()
	_restore_colony()
	food_field.initial_fill(player.radius * 3.0)
	plant_field.initial_fill(player.radius * 3.0)
	creature_field.initial_fill()


func _exit_tree() -> void :
	SaveManager.unregister(SAVE_KEY, self)
	OfflineProgress.unregister_source(_instinct_source)
	if abilities != null:
		abilities.clear_all()

	for source: StringName in [&"diet", &"effect:adrenaline", EventDirector.SUN_SOURCE, &"effect:jet", &"effect:burrow", 
			SHORE_SOURCE]:
		Stats.remove_source(source)



func blind() -> bool:
	return Stats.get_value(&"vision") < 1.0






func absorb() -> float:
	if cinematic or _absorb_tokens < 1.0:
		return 0.0
	_absorb_tokens -= 1.0
	var amount: = absorb_value()
	Economy.add(&"biomass", amount, &"absorb")
	GameState.add_lifetime(&"absorbs", 1.0)
	EventBus.absorbed.emit(amount)
	return amount




func refill_absorb(delta: float) -> void :
	_absorb_tokens = minf(_absorb_tokens + ABSORB_MAX_RATE * delta, ABSORB_MAX_RATE)



func absorb_value() -> float:
	return Stats.get_value(&"click_power") + Stats.get_value(&"click_share") * Economy.get_steady_rate(&"biomass")


func instinct_driving() -> bool:
	return control.driver == &"instinct"




func _update_player_traits(dt: float) -> void :
	creature_field.player_engulf_ratio = Stats.get_value(&"engulf_ratio")
	creature_field.lure_radius = Stats.get_value(&"lure_radius") * player.radius
	creature_field.player_notice_mult = Stats.get_value(&"predator_sense_mult")
	control.instinct.engulf_ratio = creature_field.player_engulf_ratio
	if _adrenaline_left > 0.0:
		_adrenaline_left -= dt
		if _adrenaline_left <= 0.0:
			Stats.remove_source(&"effect:adrenaline")


func environment() -> Environment:
	return _env



func player_colors() -> Array:
	var hue: = Evolution.loadout.hue
	return [_hued(PLAYER_COLORS[0], hue), _hued(PLAYER_COLORS[1], hue), _hued(PLAYER_COLORS[2], hue)]


func set_cinematic(active: bool) -> void :
	if cinematic == active:
		return
	cinematic = active
	events.paused = active
	creature_field.apex_enabled = not active
	if active:
		abilities.clear_all()
	EventBus.cinematic_changed.emit(active)


func _process(delta: float) -> void :
	var dt: = TimeManager.sim_delta(delta)
	var at: = player.plane_position()

	refill_absorb(delta)
	var dark: = blind()
	player_brain.senseless = dark
	events.paused = cinematic or dark
	GameState.set_phase_value(&"text_mode", 1.0 if dark else 0.0)
	food_field.center = at
	plant_field.center = at
	_update_player_traits(dt)
	if not player.frozen and not cinematic:
		if creature_field.lure_radius > 0.0:
			food_field.attract(at, creature_field.lure_radius, LURE_PULL * player.radius, dt)

		var margin: = player.radius * maxf(Stats.get_value(&"pickup_radius") - 1.0, 0.0)
		_graze_gap += dt
		_forage_rate *= exp( - dt / FORAGE_TAU)
		var bask: = bask_rate() if events.in_sunbeam(at) else 0.0
		if bask > 0.0:
			Economy.add(&"biomass", bask * dt, &"event:sunbeam")
		_digest_again(dt)
		_update_breath(dt)
		GameState.set_phase_value(&"bask_rate", bask)
		var settled: = graze_settled()
		GameState.set_phase_value(&"graze_mult", 1.0 + Stats.get_value(&"graze_bonus") * settled if settled >= 0.0 else 0.0)
		for item in food_field.consume_touching(player, margin, [], _digests, dt):
			var where: Vector3 = item.position
			var grazed: bool = item.get("graze", false)
			var value: = float(item.value) * (_graze_bite() if grazed else 1.0)
			_reward_food(item.def as FoodDef, value, Vector2(where.x, where.z), grazed)
			if not grazed and (item.def as FoodDef).graze_only:
				events.frond_eaten()
		if food_field.refused_def != null:
			_hint_refused(food_field.refused_def)
			food_field.refused_def = null
		weapons.update(player)
		creature_field.resolve_contacts(dt)
		player.regenerate(dt, Stats.get_value(&"hp_regen_pct"), Stats.get_value(&"regen_delay"))
		var dna: float = events.collect_mutagens(player, margin)
		if dna > 0.0:
			_reward_mutagen(dna)
	abilities.enabled = not cinematic and not player.frozen
	abilities.input_enabled = player_brain.enabled and not _editor_open
	if instinct_driving() and not player.frozen and not cinematic:
		instinct_estimate.advance(dt)
		GameState.add_lifetime(&"instinct_seconds", dt)
	elif _reform_timer >= 0.0:
		_reform_timer -= dt
		if _reform_timer < 0.0:
			_reform()
	if _frenzy_timer > 0.0:
		_frenzy_timer -= dt
		if _frenzy_timer <= 0.0:
			_frenzy_combo = 0
	GameState.set_phase_value(&"hp", player.hp)
	GameState.set_phase_value(&"max_hp", player.max_hp)
	GameState.set_phase_value(&"frenzy_mult", _frenzy_mult())
	GameState.set_phase_value(&"frenzy_left", _frenzy_timer / maxf(Stats.get_value(&"frenzy_window"), 0.01))
	GameState.set_phase_value(&"instinct_driving", 1.0 if instinct_driving() else 0.0)
	GameState.set_phase_value(&"auto_forced", 1.0 if control.auto_forced else 0.0)
	creature_field.apex_seeking = _apex_should_seek()
	_zone_timer += delta
	if _zone_timer >= ZONE_CHECK_INTERVAL:
		_zone_timer = 0.0
		_update_zone()
		if player.plane_position().length() > ORIGIN_SHIFT_DISTANCE and not cinematic:
			_shift_origin(player.plane_position())
	_vent_timer -= delta
	if _vent_timer <= 0.0:
		_vent_timer = VENT_SEARCH_INTERVAL
		_update_vent_marker()
	if not fog_override:
		_update_fog()





func size() -> float:
	return _size



func owned_size() -> float:
	return def.size_for_level(growth_level)



func unplaced_mass() -> float:
	return maxf(owned_size() - _size, 0.0)


func grow_cost() -> float:
	return def.grow_cost(growth_level, Stats.get_value(&"grow_cost_mult"))




func request_grow() -> void :
	if player.frozen or not Economy.spend({&"biomass": grow_cost()}, &"grow"):
		return
	growth_level += 1
	GameState.add_lifetime(&"grows", 1.0)
	if not Unlocks.is_revealed(&"evolution") or GameState.has_flag(BodySculpt.AUTO_PLACE_FLAG):
		place_all_mass()
	else:
		_publish_growth()
		if not GameState.has_flag(&"hint:place_mass"):
			GameState.set_flag(&"hint:place_mass")
			EventBus.toast_requested.emit("Growing now gives you new mass to shape. Open Evolve (V) to draw it onto your cell, or press Grow evenly there.")
	SaveManager.request_save()



func place_mass(ratio: float) -> void :
	var s: = BodySculpt.placed_size(_size, owned_size(), ratio)
	if s <= _size:
		return
	if float(_growth_from.size) < 0.0:
		_growth_from = {"size": _size, "radius": player.radius, "camera": camera_rig.base_distance}
	_size = s
	_apply_size(false)
	background.check_rising()
	if not _editor_open:
		_reveal_growth(false)
	SaveManager.request_save()





func _reveal_growth(big: bool) -> void :
	var from: = _growth_from
	_growth_from = {"size": -1.0, "radius": 0.0, "camera": 0.0}
	if float(from.size) < 0.0 or player.frozen:
		return

	var swallows: = Diet.can_engulf(diet)
	var outgrown: = _outgrown_species(float(from.size), _size, not swallows)
	var news: = ""
	if outgrown != null:
		news = ("A typical %s now fits inside you." if swallows else "A typical %s can't hurt you any more.") % outgrown.get_title()
	if not big:
		player_body.grow(float(from.radius), player.radius, 0.35)
		player_body.pulse()
		if not news.is_empty():
			EventBus.toast_requested.emit(news)
		return
	player_body.grow(float(from.radius), player.radius, 1.4)
	camera_rig.play_growth(float(from.camera), 1.8)
	EventBus.caption_requested.emit("Size %s → %s" % [_size_text(float(from.size)), _size_text(_size)]
		+ ("\n" + news if not news.is_empty() else ""), 3.0)





func _outgrown_species(from: float, to: float, predators_only: = false) -> CreatureDef:
	var best: CreatureDef = null
	for c: CreatureDef in ContentDB.for_phase(&"CreatureDef", &"micro"):
		if c.apex or not GameState.has_flag(StringName("discovered:species:" + String(c.id))):
			continue
		if predators_only and c.role != CreatureDef.Role.PREDATOR:
			continue
		if c.size >= MicroRules.ENGULF_RATIO * from and c.size < MicroRules.ENGULF_RATIO * to\
		and (best == null or c.size > best.size):
			best = c
	return best


static func _size_text(s: float) -> String:
	return "%.2f" % s if s < 100.0 else NumberFormatter.format(s)



func place_all_mass() -> void :
	place_mass(INF)


func _apply_size(snap: bool) -> void :
	var s: = size()
	var r: = def.radius_for_size(s)
	player.size = s
	player.radius = r
	player_body.set_radius(r)
	_update_max_hp(true)
	camera_rig.base_distance = r * def.camera_distance_radii



	camera_rig.max_zoom = Stats.get_value(&"zoom_range")
	var wide: = maxf(camera_rig.max_zoom / CameraRig.MAX_ZOOM, 1.0)
	if snap:
		camera_rig.snap()
	food_field.set_player_scale(s, r)
	food_field.active_radius = r * def.active_radius_radii
	food_field.view_radius = camera_rig.base_distance * 1.1 * wide
	plant_field.set_player_scale(r)
	plant_field.active_radius = food_field.active_radius
	plant_field.view_radius = food_field.view_radius
	creature_field.view_radius = food_field.view_radius
	creature_field.active_radius = food_field.view_radius * 2.2
	background.view_radius = food_field.view_radius
	_update_weapon_dps()
	_update_tier()
	_update_environment_scale(r)
	GameState.set_phase_value(&"size", s)
	_publish_growth()


func _publish_growth() -> void :
	GameState.set_phase_value(&"growth_level", growth_level)
	GameState.set_phase_value(&"unplaced_mass", unplaced_mass())
	_publish_grow_cost()
	EventBus.size_changed.emit(_size, growth_level)


func _update_max_hp(refill: bool) -> void :
	var fraction: = player.hp / player.max_hp if player.max_hp > 0.0 else 1.0
	player.max_hp = MicroRules.max_hp(player.size, Stats.get_value)
	player.hp = player.max_hp if refill else player.max_hp * fraction



func _update_weapon_dps() -> void :
	control.instinct.weapon_dps = weapons.dps(Stats.get_value, player.size, true)


func _update_tier() -> void :
	var s: = size()
	var best: TierDef = null
	var next_gate: = 0.0
	for tier: TierDef in tiers:
		if tier.size_gate <= s:
			if best == null or tier.index > best.index:
				best = tier
		elif next_gate == 0.0 or tier.size_gate < next_gate:
			next_gate = tier.size_gate
	GameState.set_phase_value(&"next_tier_size", next_gate)
	if best == null or best == current_tier:
		return
	var first: = current_tier == null
	current_tier = best
	GameState.set_phase_value(&"tier", best.index)
	_biome = BiomeField.new(best.biome_scale, BIOME_SEED)
	zones = ZoneMap.new(_biome, ContentDB.for_phase(&"ZoneDef", &"micro"), best.index)
	zones.offset_x = offset_x
	zones.offset_y = offset_y
	food_field.zones = zones
	food_field.set_spawns(best.food_spawns)
	plant_field.zones = zones
	plant_field.set_spawns(best.plant_spawns)
	creature_field.zones = zones
	creature_field.set_tier(best.index)
	creature_field.predator_bite_mult = best.predator_bite_mult
	creature_field.predator_hp_mult = best.predator_hp_mult
	background.set_tier(best.index)
	events.tier = best
	events.zones = zones
	_vent_timer = 0.0
	_apply_zone_floor()
	_apply_seabed( not first)
	GameState.set_phase_value(&"external_sockets", best.external_sockets)
	GameState.set_phase_value(&"internal_slots", best.internal_slots)
	EventBus.sockets_changed.emit()
	_apply_water_color(best.water_color, not first)
	if not first:
		food_field.initial_fill(player.radius * 3.0)
		plant_field.initial_fill(player.radius * 3.0)
		creature_field.initial_fill()
		camera_rig.play_zoom_out()
		EventBus.tier_reached.emit(best.index)
		if best.index >= TISSUE_TIER and colony != null and not colony.tissues:
			if _editor_open:
				_multicellular_pending = true
			else:
				_become_multicellular(true)
		if best.index >= FISH_TIER and colony != null and not colony.schooling():
			if _editor_open:
				_fish_pending = true
			else:
				_become_fish(true)
		SaveManager.request_save()
	_apply_body_plan()





func _become_multicellular(shown: bool) -> void :
	_multicellular_pending = false
	if colony.tissues:
		return
	var had: = colony.count
	colony.become_tissues(player, 3.0 if shown else 0.0, func() -> void : player_body.pulse())
	var plan: = Evolution.loadout.body.copy()
	if BodySculpt.lengthen(plan, WORM_ASPECT):
		Evolution.set_body(plan)
	_apply_body_plan()
	if shown:
		EventBus.caption_requested.emit("Your daughter cells return… and become one body." if had > 0
			else "Your cells become one body.", 4.0)
	else:
		EventBus.toast_requested.emit("Your cells have become one body: a worm, with a head and a tail. Your daughter cells are its tissues now.")
	GameState.set_flag(&"multicellular")
	SaveManager.request_save()





func _become_fish(shown: bool) -> void :
	_fish_pending = false
	if colony.schooling():
		return
	colony.start_school()
	var grown: = _grow_parts()
	var plan: = Evolution.loadout.body.copy()
	if BodySculpt.lengthen(plan, FISH_ASPECT):
		Evolution.set_body(plan)
	_apply_body_plan()
	var names: Array[String] = []
	for part in grown:
		names.append(part.get_title())
	var parts: = (" Your %s grew with you." % " and ".join(names)) if not names.is_empty() else ""
	if shown:
		player_body.pulse()
		EventBus.caption_requested.emit("A backbone runs down your length. You are a fish.", 4.0)
		if parts != "":
			EventBus.toast_requested.emit(parts.strip_edges())
	else:
		EventBus.toast_requested.emit("You've grown a backbone: you're a fish now, and you spawn a school instead of growing tissues." + parts)
	GameState.set_flag(&"fish")
	SaveManager.request_save()





func _grow_parts() -> Array[PartDef]:
	var grown: Array[PartDef] = []
	var loadout: = Evolution.loadout
	for part: PartDef in ContentDB.active(&"PartDef"):
		if part.ancestor == &"" or not loadout.is_unlocked(part.ancestor) or ContentDB.phase_of(part) != &"micro":
			continue
		if loadout.level_of(part.id) < loadout.level_of(part.ancestor):
			loadout.set_level(part.id, loadout.level_of(part.ancestor))
			grown.append(part)
		for layout: Dictionary in loadout.layouts.values():
			for socket: StringName in layout.keys():
				if layout[socket] == part.ancestor and part.fits(loadout.tag_of(socket)):
					layout[socket] = part.id
	Evolution.apply()
	return grown




func _apply_body_plan() -> void :
	if player_body == null or current_tier == null:
		return
	var tissue: = current_tier.index >= TISSUE_TIER
	player_body.set_tissue(1.0 if tissue else 0.0)
	player_body.bend_enabled = tissue




func _restore_colony() -> void :
	colony.tissues = _loaded_tissues
	colony.school_from = _loaded_school_from
	colony.set_count(_loaded_colony)
	if current_tier != null and current_tier.index >= TISSUE_TIER and not colony.tissues:
		_become_multicellular.call_deferred(false)
	if current_tier != null and current_tier.index >= FISH_TIER and not colony.schooling():
		_become_fish.call_deferred(false)
	_apply_body_plan()




func _update_breath(dt: float) -> void :
	var most: = maxf(Stats.get_value(&"breath_seconds"), 0.0)
	var in_shore: = current_zone != null and current_zone.id == SHORE_ZONE
	if _breath < 0.0:
		_breath = most
	_breath = clampf(_breath - dt if in_shore else _breath + dt * BREATH_REFILL, 0.0, most)
	var push: = Stats.get_value(&"shore_push") if in_shore else 0.0
	if not is_equal_approx(push, _shore_push):
		_shore_push = push
		if push > 0.0:
			Stats.set_source(SHORE_SOURCE, [{"stat": &"move_speed", "op": StatModifierEffect.Op.ADD_PCT, "value": push}])
		else:
			Stats.remove_source(SHORE_SOURCE)
	var out: = in_shore and _breath <= 0.0
	if out:
		_deep_timer -= dt
		if _deep_timer <= 0.0 or not _breathless:
			_deep_timer = 0.5
			var at: = player.plane_position()
			var deep: = zones.nearest_point(at, &"shallows", player.radius * 80.0, player.radius * 3.0)
			_deep_dir = (deep - at).normalized() if deep != Vector2.INF else - player.facing()
		if not _breathless:
			EventBus.caption_requested.emit("Out of breath: the shallows push you back to open water. An Air Sac lets you stay longer.", 4.0)
		player.velocity += _deep_dir * BREATHLESS_PUSH * player.radius * dt
	_breathless = out
	GameState.set_phase_value(&"breath", _breath)
	GameState.set_phase_value(&"breath_max", most)
	GameState.set_phase_value(&"breath_shown", 1.0 if in_shore or _breath < most - 0.01 else 0.0)


func _update_zone() -> void :
	if zones == null:
		return
	var z: = zones.zone_at(player.plane_position())
	if z != current_zone:
		current_zone = z
		EventBus.zone_changed.emit(z.id if z != null else &"")


func _publish_grow_cost() -> void :
	GameState.set_phase_value(&"grow_cost", grow_cost())


func _on_stat_changed(stat: StringName, value: float) -> void :
	match stat:
		&"vision":
			_on_sight(int(value))
		&"grow_cost_mult":
			_publish_grow_cost()
		&"food_spawn_rate":
			food_field.density_mult = value
		&"max_hp_mult":
			_update_max_hp(false)
		&"contact_damage", &"bite_damage":
			_update_weapon_dps()
		&"zoom_range":
			_apply_size(false)
		_ when stat in MicroRules.PERK_STATS:
			_apply_diet_perks()




func _on_sight(level: int) -> void :
	GameState.set_phase_value(&"vision", level)
	if level <= 0 or level >= SIGHT_CAPTIONS.size() or not is_node_ready():
		return
	if GameState.has_flag(StringName("seen:%d" % level)):
		return
	GameState.set_flag(StringName("seen:%d" % level))
	EventBus.caption_requested.emit(SIGHT_CAPTIONS[level], 4.0)
	if level == 1:
		camera_rig.play_zoom_out(1.3, 3.0)
		EventBus.toast_requested.emit("You can sense light now, and move toward it: WASD, or hold the left mouse button. Absorb still works, and your processes keep running.")
	SaveManager.request_save()




func _food_mult(tags: Array[StringName]) -> float:
	return MicroRules.food_mult(tags, Stats.get_value, Diet.mult(diet, def.omnivore_mult, _mouth_tags))


func _digests(food: FoodDef) -> bool:
	return Diet.digests(diet, food.tags)




func _graze_bite() -> float:
	_graze_streak = _graze_streak + _graze_gap if _graze_gap <= GRAZE_GAP else 0.0
	_graze_gap = 0.0
	var k: = clampf(_graze_streak / GRAZE_SETTLE, 0.0, 1.0)
	var mult: = 1.0 + Stats.get_value(&"graze_bonus") * k
	if not GameState.has_flag(&"hint:graze"):
		GameState.set_flag(&"hint:graze")
		EventBus.toast_requested.emit("Too big to swallow: you graze it a bite at a time. Stay on it and each bite is worth more (up to ×%s)." % NumberFormatter.format(1.0 + Stats.get_value(&"graze_bonus")))
	return mult




func graze_settled() -> float:
	return clampf(_graze_streak / GRAZE_SETTLE, 0.0, 1.0) if _graze_gap <= GRAZE_GAP else -1.0



func bask_rate() -> float:
	var part: = Evolution.get_part(&"chloroplast")
	if part == null or part.effects.is_empty() or not part.effects[0] is GeneratorEffect:
		return 0.0
	var effect: = part.effects[0] as GeneratorEffect
	var size: = _size

	var mult: = Stats.get_value(effect.mult_stat)
	if Stats.block.has_source(EventDirector.SUN_SOURCE):
		mult /= maxf(events.sunbeam_mult(), 0.001)
	var photo: = 0.0
	var placed: = Evolution.count_placed(part.id)
	if placed > 0:
		photo += effect.rate(size, Evolution.loadout.level_of(part.id), PartMath.copy_factor(placed), mult)
	var skin: = ContentDB.get_def(&"MutationDef", &"photosynthetic_skin") as MutationDef
	if skin != null and Mutations.has(skin.id):
		for e in skin.effects:
			if e is GeneratorEffect:
				photo += (e as GeneratorEffect).rate(size, 1, 1.0, mult)
	var eff: = ContentDB.get_def(&"UpgradeDef", &"photosynthetic_eff") as UpgradeDef
	var full_mult: = 1.0
	if eff != null:
		for e in eff.effects:
			if e is StatModifierEffect and (e as StatModifierEffect).stat == effect.mult_stat:
				full_mult += (e as StatModifierEffect).value * eff.max_level
	var full: = effect.rate(size, Evolution.max_level_of(part), PartMath.copy_factor(2), full_mult)
	return MicroRules.bask_rate(_sun_forage, photo, full)



func photosynthesizes() -> bool:
	return Evolution.count_placed(&"chloroplast") > 0 or Mutations.has(&"photosynthetic_skin")



func _refresh_diet() -> void :
	diet = Evolution.diet()
	_mouth_tags = Evolution.mouth_tags()
	control.instinct.diet = diet
	control.instinct.basks = photosynthesizes()
	creature_field.player_can_engulf = Diet.can_engulf(diet)
	colony.diet = diet
	food_field.refresh_edibility()
	_apply_diet_perks()

	var perks: = MicroRules.diet_perk_text(diet, Stats.get_value)
	var flag: = StringName("hint:perks_" + String(diet))
	if not perks.is_empty() and not GameState.has_flag(flag) and GameState.get_phase_value(&"text_mode") <= 0.0:
		GameState.set_flag(flag)
		EventBus.toast_requested.emit(perks)



func _apply_diet_perks() -> void :
	Stats.set_source(&"diet", MicroRules.diet_perks(diet, Stats.get_value))



func _hint_refused(food: FoodDef) -> void :
	var flag: = StringName("hint:refused_" + String(diet))
	if GameState.has_flag(flag):
		return
	GameState.set_flag(flag)
	var kind: = "plants" if food.has_tag(&"plant") else "meat"
	EventBus.toast_requested.emit("%ss can't digest %s: greyed-out food is off your menu." % [Diet.label(diet), kind])




func _reward_food(food: FoodDef, value: float, at: Vector2 = Vector2.INF, grazed: = false) -> void :
	if not food.apply_multipliers:
		Economy.add(&"biomass", value, &"rupture_orb")
		return
	var base: = value * _food_mult(food.tags)
	if food == _carrion_def:
		base *= Stats.get_value(&"carrion_mult")
	if at != Vector2.INF and events.in_sunbeam(at):
		base *= SUNBEAM_FOOD_MULT
	var amount: = base * (1.0 if grazed else _frenzy_bite())
	var in_bloom: bool = at != Vector2.INF and events.in_bloom(at)
	if in_bloom:
		events.bloom_eaten += 1

	var event_source: = &"event:bloom" if in_bloom else (&"event:kelp_raft" if food.graze_only else &"")
	_credit_forage(base, amount, event_source)
	if event_source == &"":

		var echo: = Stats.get_value(&"gut_echo_share")
		_gut_base += base * echo
		_gut_amount += amount * echo
	if not grazed:
		GameState.add_lifetime(&"food_eaten", 1.0)
	_discover("food", food)
	if food.dna > 0.0:
		var tier: = current_tier.index if current_tier != null else 1

		var dna: = MicroRules.seed_dna(food.dna, tier) * Stats.get_value(&"dna_gain_mult")\
		* (Stats.get_value(&"seed_dna_mult") if food.has_tag(&"plant") else 1.0)
		Economy.add(&"dna", dna, &"seed")
		EventBus.toast_requested.emit("%s: +%s DNA" % [food.get_title(), NumberFormatter.format(dna)])

	GameState.add_lifetime(&"biomass_hunted" if food.has_tag(&"prey") else &"biomass_grazed", amount)
	EventBus.food_eaten.emit(food.id, amount)




func _credit_forage(base: float, amount: float, event_source: StringName = &"") -> void :
	var by_instinct: = instinct_driving()
	var source: = event_source if event_source != &"" else (&"forage_auto" if by_instinct else &"forage_player")
	Economy.add(&"biomass", amount, source)
	if event_source == &"":
		_forage_rate += amount / FORAGE_TAU
	if by_instinct and event_source == &"":
		instinct_estimate.add(base)




func _digest_again(dt: float) -> void :
	if _gut_amount <= 0.0:
		return
	var k: = minf(dt / GUT_SECONDS, 1.0)
	if _gut_amount * (1.0 - k) < 1.0:
		k = 1.0
	_credit_forage(_gut_base * k, _gut_amount * k)
	_gut_base *= 1.0 - k
	_gut_amount *= 1.0 - k





func forage_base_rate() -> float:
	var mult: = _food_mult([&"plant"] as Array[StringName])
	return maxf(_forage_rate, instinct_estimate.rate) / maxf(mult, 0.001)




func _discover(kind: String, what: BaseDef) -> void :
	var tier: = current_tier.index if current_tier != null else 1

	if tier < 2:
		return
	var flag: = StringName("discovered:%s:%s" % [kind, what.id])
	if GameState.has_flag(flag):
		return
	GameState.set_flag(flag)
	GameState.add_lifetime(&"discoveries", 1.0)
	var dna: = def.discovery_dna * tier * Stats.get_value(&"dna_gain_mult")
	if dna <= 0.0:
		return
	Economy.add(&"dna", dna, &"discovery")
	var label: = "New species" if kind == "species" else "New food"
	EventBus.toast_requested.emit("%s catalogued: %s (+%s DNA)" % [label, what.get_title(), NumberFormatter.format(dna)])


func _reward_mutagen(dna: float) -> void :
	var amount: = dna * Stats.get_value(&"dna_gain_mult")
	Economy.add(&"dna", amount, &"event:mutagen")
	GameState.add_lifetime(&"mutagens_caught", 1.0)
	EventBus.mutagen_collected.emit(amount)
	EventBus.toast_requested.emit("Mutagen absorbed: +%s DNA" % NumberFormatter.format(amount))




func _frenzy_bite() -> float:
	if not Unlocks.is_revealed(&"hud_frenzy"):
		return 1.0
	_frenzy_combo = _frenzy_combo + 1 if _frenzy_timer > 0.0 else 1
	_frenzy_timer = Stats.get_value(&"frenzy_window")
	var mult: = _frenzy_mult()
	GameState.max_lifetime(&"best_frenzy", mult)
	return mult



func _frenzy_mult() -> float:
	if _frenzy_combo <= 1:
		return 1.0
	var cap: = Stats.get_value(&"frenzy_cap_auto") if instinct_driving() else Stats.get_value(&"frenzy_cap_player")
	return minf(1.0 + Stats.get_value(&"frenzy_step") * (_frenzy_combo - 1), cap)


func _refresh_player_parts() -> void :
	var parts: = {}
	var loadout: = Evolution.loadout
	var current: = loadout.effective(Evolution.available_sockets())
	for socket: StringName in current:
		var part: = Evolution.get_part(current[socket])
		if part != null:
			parts[socket] = {"part": part, "level": loadout.level_of(part.id)}
	player_body.set_parts(parts)
	_placed_parts = parts
	weapons.rebuild(parts, player_body.variant)
	if creature_field != null and colony != null:
		_refresh_diet()
		_update_weapon_dps()
	var colors: = player_colors()
	player_body.set_colors(colors[0], colors[1], colors[2])
	if colony != null:
		colony.set_look(player_body.variant, colors)



func _on_body_changed() -> void :
	if _editor_open:
		_body_dirty = true
	else:
		_rebuild_player_body()


func _on_editor_toggled(open: bool) -> void :
	_editor_open = open
	if not open and _body_dirty:
		_rebuild_player_body()
	if not open:
		_reveal_growth(true)
		if _multicellular_pending:
			_become_multicellular(true)
		if _fish_pending:
			_become_fish(true)


func _rebuild_player_body() -> void :
	_body_dirty = false
	var v: = BodyVariant.for_plan(Evolution.loadout.body)
	player_body.set_variant(v)
	player.shape = v.shape
	weapons.rebuild(_placed_parts, v)
	if colony != null:
		colony.set_look(v, player_colors())


static func _hued(c: Color, shift: float) -> Color:
	return Color.from_hsv(fposmod(c.h + shift, 1.0), c.s, c.v, c.a)



func _on_creature_engulfed(creature: CreatureDef, size: float, _at: Vector3) -> void :
	var base: = creature.biomass_value(size) * _food_mult(creature.tags)
	var biomass: = base * _frenzy_bite()
	_credit_forage(base, biomass)
	GameState.add_lifetime(&"prey_eaten", 1.0)
	GameState.add_lifetime(&"biomass_hunted", biomass)
	_heal_from_kill(size)
	_defeated(creature)
	EventBus.creature_engulfed.emit(creature.id, biomass, 0.0)



func _heal_from_kill(size: float) -> void :
	var heal: = Stats.get_value(&"kill_heal")
	if heal > 0.0 and size >= player.size * KILL_HEAL_MIN_RATIO and not player.frozen:
		player.hp = minf(player.hp + player.max_hp * heal, player.max_hp)



func _defeated(creature: CreatureDef) -> void :
	GameState.add_lifetime(StringName("defeated_" + String(creature.id)), 1.0)
	_discover("species", creature)
	if creature.apex:
		camera_rig.shake(0.5)
		EventBus.toast_requested.emit("You defeated the %s!" % creature.get_title())







func _apex_should_seek() -> bool:
	return _exit_feature != &"" and Unlocks.is_revealed(_exit_feature) and not cinematic\
	and not player.frozen and not instinct_driving() and player.hp >= player.max_hp * APEX_SEEK_MIN_HP


func _on_apex_spawned(creature: CreatureDef) -> void :
	GameState.add_lifetime(&"apex_encounters", 1.0)
	var tip: = " Watch for the red lane, dodge its lunge (Dash), then strike while it recovers."
	if creature_field.is_apex_roaming():

		var first: = not GameState.has_flag(&"hint:apex_roams")
		GameState.set_flag(&"hint:apex_roams")
		EventBus.toast_requested.emit("The %s has left %s to hunt you!%s" % [creature.get_title(), _apex_home(creature), 
			tip if first else ""])
	elif GameState.get_lifetime(&"apex_encounters") <= 1.0:
		EventBus.toast_requested.emit("A %s hunts %s!%s" % [creature.get_title(), _apex_home(creature), tip])
	else:
		EventBus.toast_requested.emit("A %s appears: it hunts %s." % [creature.get_title(), _apex_home(creature)])



func _apex_home(creature: CreatureDef) -> String:
	var zone: = ContentDB.get_def(&"ZoneDef", creature.home_zone) as ZoneDef if creature.home_zone != &"" else null
	if zone == null or zone.id == &"shallows":
		return "open water"
	return "the " + zone.get_title()







func _on_raft_cleared(event_id: StringName) -> void :
	if event_id == &"seagrass_meadow":
		GameState.add_lifetime(&"meadows_cleared", 1.0)
		EventBus.toast_requested.emit("You grazed the seagrass meadow clean!")
		EventBus.sound_requested.emit(&"dna")
		return
	GameState.add_lifetime(&"rafts_cleared", 1.0)
	var tier: = current_tier.index if current_tier != null else 1
	if tier >= 5:
		GameState.add_lifetime(&"rafts_cleared_t5", 1.0)
	if tier >= 7:
		GameState.add_lifetime(&"rafts_cleared_t7", 1.0)
	EventBus.toast_requested.emit("You grazed the Kelp Raft clean!")
	EventBus.sound_requested.emit(&"dna")



func _on_elite_defeated(creature: CreatureDef, size: float, at: Vector3) -> void :
	var ev: = ContentDB.get_def(&"EventDef", &"mutant") as EventDef
	var tier: = current_tier.index if current_tier != null else 1
	var dna: = (ev.value if ev != null else 6.0) * tier * Stats.get_value(&"dna_gain_mult")
	Economy.add(&"dna", dna, &"event:mutant")
	GameState.add_lifetime(&"mutants_defeated", 1.0)
	_drop_carrion(creature, size * 2.0, at)
	camera_rig.shake(0.3)
	EventBus.toast_requested.emit("Mutant %s defeated: +%s DNA" % [creature.get_title(), NumberFormatter.format(dna)])


func _on_creature_killed(creature: CreatureDef, size: float, at: Vector3) -> void :


	_drop_carrion(creature, size, at)
	_heal_from_kill(size)
	var fight: = not MicroRules.can_engulf(player.size, size, Stats.get_value(&"engulf_ratio"))
	var dna: = creature.dna_value(size) * Stats.get_value(&"dna_gain_mult") if fight else 0.0
	if dna > 0.0:
		Economy.add(&"dna", dna, &"hunt")
	GameState.add_lifetime(&"kills", 1.0)
	_defeated(creature)
	EventBus.creature_killed.emit(creature.id)





func _drop_carrion(creature: CreatureDef, size: float, at: Vector3) -> void :
	var chunks: = randi_range(4, 6)
	var value: = creature.biomass_value(size) / chunks
	var center: = Vector2(at.x, at.z)
	var r: = MicroRules.radius_for_size(size)
	var chunk_scale: = maxf(r * CARRION_CHUNK_RADII / maxf(_carrion_def.radius, 0.001), 1.0)
	for i in chunks:
		var dir: = Vector2.from_angle(TAU * (i + randf_range(-0.3, 0.3)) / chunks)
		var to: = center + dir * r * randf_range(1.1, 1.9)
		food_field.spill(_carrion_def, center, to, value, 0.0, chunk_scale * randf_range(0.8, 1.2), randf_range(0.4, 0.6))




func _on_player_bitten(damage: float) -> void :
	if not player.take_damage(damage * Stats.get_value(&"damage_taken_mult")):
		return
	var rush: = Stats.get_value(&"adrenaline")
	if rush > 0.0:
		_adrenaline_left = ADRENALINE_TIME
		Stats.set_source(&"effect:adrenaline", [
			{"stat": &"move_speed", "op": StatModifierEffect.Op.ADD_PCT, "value": rush}, 
			{"stat": &"weapon_damage_mult", "op": StatModifierEffect.Op.ADD_PCT, "value": rush}])
	_frenzy_combo = 0
	_frenzy_timer = 0.0
	player_body.flash()
	camera_rig.shake(0.15)
	EventBus.player_hurt.emit(damage, player.hp / player.max_hp)
	if player.hp <= 0.0:
		_rupture()


func _rupture() -> void :
	var lost: = Economy.get_amount(&"biomass") * RUPTURE_LOSS * Stats.get_value(&"rupture_loss_mult")
	var burst: = Stats.get_value(&"spore_burst")
	if burst > 0.0:

		creature_field.poison(player.plane_position(), player.radius * SPORE_BURST_RADII, burst * player.size, 1.0)
	if lost > 0.0:
		Economy.spend({&"biomass": lost}, &"rupture")
		var orbs: = randi_range(8, 12)
		var spread: = player.radius * 4.0
		var orb_scale: = maxf(player.radius * 0.25 / maxf(_orb_def.radius, 0.001), 1.0)
		for i in orbs:
			var offset: = Vector2.from_angle(randf() * TAU) * lerpf(player.radius * 1.2, spread, randf())
			food_field.spill(_orb_def, player.plane_position(), player.plane_position() + offset, lost / orbs, 0.0, 
				orb_scale, randf_range(0.4, 0.7))
	player.frozen = true
	player.velocity = Vector2.ZERO
	_reform_timer = REFORM_TIME
	player_body.stop_growing()
	var pop: = create_tween()
	pop.tween_property(player_body, "scale", player_body.scale * 1.6, 0.12)
	pop.tween_property(player_body, "scale", Vector3.ONE * 0.001, 0.2)
	camera_rig.shake(0.8)
	GameState.add_lifetime(&"ruptures", 1.0)
	EventBus.player_ruptured.emit(lost)


func _reform() -> void :
	player.hp = player.max_hp
	player.frozen = false
	player.invulnerable_time = REFORM_INVULNERABILITY
	var tween: = create_tween()
	tween.tween_property(player_body, "scale", Vector3.ONE * player.radius, 0.6)\
	.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	EventBus.player_reformed.emit()




func _build_player() -> void :
	player = Organism.new()
	player.name = "Player"
	player.stat_source = Stats.get_value
	add_child(player)
	player_body = CellBody.new()
	player.add_child(player_body)
	player_body.setup(PLAYER_COLORS[0], PLAYER_COLORS[1], PLAYER_COLORS[2])
	player.body = player_body
	_rebuild_player_body()
	control = ControlBrain.new()
	player_brain = control.player
	player.set_brain(control)

	camera_rig = CameraRig.new()
	camera_rig.name = "CameraRig"
	camera_rig.target = player
	add_child(camera_rig)
	player_brain.camera = camera_rig.camera
	_build_backdrop()


func _build_food() -> void :
	food_field = FoodField.new()
	food_field.name = "FoodField"
	food_field.absorb_target = player
	food_field.density_mult = Stats.get_value(&"food_spawn_rate")
	food_field.edible = _digests

	for tier: TierDef in tiers:
		for entry in tier.food_spawns:
			if entry != null and entry.food != null:
				food_field.capacities[entry.food.id] = maxi(int(food_field.capacities.get(entry.food.id, 0)), entry.max_count)
	add_child(food_field)
	if _orb_def != null:
		food_field.register_drop(_orb_def)
	if _carrion_def != null:

		food_field.register_drop(_carrion_def, 192)

	var plant_foods: = PlantField.food_capacities(tiers)
	for food: FoodDef in plant_foods:
		food_field.register_drop(food, int(plant_foods[food]))
	plant_field = PlantField.new()
	plant_field.name = "Plants"
	plant_field.food_field = food_field
	add_child(plant_field)


func _build_creatures() -> void :
	creature_field = CreatureField.new()
	creature_field.name = "Creatures"
	creature_field.player = player
	creature_field.food_field = food_field
	creature_field.player_weapons = weapons
	creature_field.configure(def)
	add_child(creature_field)
	creature_field.engulfed.connect(_on_creature_engulfed)
	creature_field.killed.connect(_on_creature_killed)
	creature_field.died.connect(_drop_carrion)
	creature_field.player_bitten.connect(_on_player_bitten)
	creature_field.apex_spawned.connect(_on_apex_spawned)
	creature_field.elite_defeated.connect(_on_elite_defeated)

	creature_field.struck.connect( func(_target: Organism, _damage: float, _kind: int) -> void :
		EventBus.sound_requested.emit(&"bite"))
	creature_field.apex_spawned.connect( func(_creature: CreatureDef) -> void :
		EventBus.sound_requested.emit(&"danger"))



func _build_background() -> void :
	background = BackgroundLife.new()
	background.name = "BackgroundLife"
	background.player = player
	background.phase_def = def
	add_child(background)
	background.risen.connect( func(creature: CreatureDef, size: float, p: Vector2, variant: int, yaw: float) -> void :
		creature_field.spawn_at(creature, size, p, variant, yaw))


func _build_events() -> void :
	events = EventDirector.new()
	events.name = "Events"
	events.player = player
	events.food_field = food_field
	events.forage_rate = forage_base_rate
	events.creatures = creature_field
	events.plants = plant_field
	add_child(events)
	events.player_hurt.connect(_on_player_bitten)
	events.raft_cleared.connect(_on_raft_cleared)
	EventBus.world_event.connect( func(id: StringName, _at: Vector3) -> void :
		if id == &"sunbeam":
			_sun_forage = maxf(_forage_rate, instinct_estimate.rate))
	control.instinct.food = food_field
	control.instinct.creatures = creature_field
	control.instinct.events = events


func _build_colony() -> void :
	colony = Colony.new()
	colony.name = "Colony"
	colony.phase_def = def
	colony.player = player
	colony.food_field = food_field
	colony.creatures = creature_field
	add_child(colony)
	effects = Node3D.new()
	effects.name = "Effects"
	add_child(effects)
	_vent_marker = Node3D.new()
	_vent_marker.name = "VentMarker"
	_vent_marker.visible = false
	_vent_marker.set_meta(&"marker_kind", &"vents")
	_vent_marker.add_to_group(&"hud_marker")
	add_child(_vent_marker)




func _build_abilities() -> void :
	abilities = AbilitySet.new()
	abilities.name = "Abilities"
	add_child(abilities)
	abilities.setup(self, ContentDB.for_phase(&"AbilityDef", def.id), has_ability, control.wants_ability)


func has_ability(id: StringName) -> bool:
	if Evolution.has_ability(id):
		return true
	var ability: = abilities.get_def(id) if abilities != null else null
	return ability != null and ability.from_tier > 0 and current_tier != null and current_tier.index >= ability.from_tier


func _build_environment() -> void :
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.012, 0.045, 0.06)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.4, 0.7, 0.75)
	_env.ambient_light_energy = 0.5
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.glow_enabled = true
	_env.glow_intensity = 0.5
	_env.glow_bloom = 0.0
	_env.glow_hdr_threshold = 0.9
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_light_color = Color(0.012, 0.05, 0.065)
	_env.fog_density = 1.0
	_env.fog_depth_curve = 1.0
	var world_env: = WorldEnvironment.new()
	world_env.environment = _env
	add_child(world_env)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, 25.0, 0.0)
	sun.light_energy = 0.9
	sun.light_color = Color(0.75, 0.95, 1.0)
	sun.shadow_enabled = false
	add_child(sun)




func _build_backdrop() -> void :
	_floor_mat = ShaderMaterial.new()
	_floor_mat.shader = CAUSTICS_SHADER
	var plane: = PlaneMesh.new()
	plane.size = Vector2(1.0, 1.0)
	_floor = MeshInstance3D.new()
	_floor.mesh = plane
	_floor.material_override = _floor_mat
	camera_rig.add_child(_floor)

	var bokeh_mat: = StandardMaterial3D.new()
	bokeh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bokeh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bokeh_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bokeh_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	bokeh_mat.vertex_color_use_as_albedo = true
	bokeh_mat.albedo_texture = _soft_circle_texture()
	var quad: = QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	quad.material = bokeh_mat
	_bokeh = CPUParticles3D.new()
	_bokeh.mesh = quad
	_bokeh.amount = 70
	_bokeh.lifetime = 14.0
	_bokeh.preprocess = 14.0
	_bokeh.local_coords = false
	_bokeh.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_bokeh.direction = Vector3(0.3, 0.1, 0.2)
	_bokeh.spread = 180.0
	_bokeh.gravity = Vector3.ZERO
	_bokeh.color = Color(0.35, 0.9, 0.8, 0.18)
	camera_rig.add_child(_bokeh)




func _apply_zone_floor() -> void :
	var tints: Array[Vector3] = []
	var edges: Array[float] = [0.45, 0.8]

	var band_edge: = 0.0
	var band_tint: = Vector3.ONE
	for z: ZoneDef in zones.zones:
		if z.id == SHORE_ZONE:
			band_edge = z.range_max
			band_tint = Vector3(z.floor_tint.r, z.floor_tint.g, z.floor_tint.b)
			continue
		if tints.size() < 2:
			edges[tints.size()] = z.range_max
		tints.append(Vector3(z.floor_tint.r, z.floor_tint.g, z.floor_tint.b))
	_floor_mat.set_shader_parameter(&"zone_edge_0", band_edge)
	_floor_mat.set_shader_parameter(&"tint_edge", band_tint)
	while tints.size() < 3:
		tints.append(tints.back() if not tints.is_empty() else Vector3.ONE)
	_floor_mat.set_shader_parameter(&"biome_field", _biome.texture())
	_floor_mat.set_shader_parameter(&"biome_tile_size", _biome.tile_size)
	_floor_mat.set_shader_parameter(&"zone_edge_1", edges[0])
	_floor_mat.set_shader_parameter(&"zone_edge_2", edges[1])
	_floor_mat.set_shader_parameter(&"tint_inner", tints[0])
	_floor_mat.set_shader_parameter(&"tint_middle", tints[1])
	_floor_mat.set_shader_parameter(&"tint_outer", tints[2])
	_apply_floor_offsets()



func _apply_floor_offsets() -> void :
	var tile: float = _biome.tile_size if _biome != null else 1.0
	_floor_mat.set_shader_parameter(&"biome_offset", Vector2(fposmod(offset_x, tile), fposmod(offset_y, tile)))
	var small: = FLOOR_UNIT * pow(4.0, floorf(_floor_level)) * FLOOR_PERIOD
	_floor_mat.set_shader_parameter(&"offset_small", Vector2(fposmod(offset_x, small), fposmod(offset_y, small)))
	_floor_mat.set_shader_parameter(&"offset_large", Vector2(fposmod(offset_x, small * 4.0), fposmod(offset_y, small * 4.0)))



func _apply_seabed(animate: bool) -> void :
	var to: = 1.0 if current_tier != null and current_tier.index >= TISSUE_TIER else 0.0
	if _seabed_tween != null:
		_seabed_tween.kill()
	if not animate:
		_floor_mat.set_shader_parameter(&"seabed", to)
		return
	_seabed_tween = create_tween()
	_seabed_tween.tween_method( func(v: float) -> void : _floor_mat.set_shader_parameter(&"seabed", v), 
		float(_floor_mat.get_shader_parameter(&"seabed")), to, 4.0)



func _shift_origin(delta: Vector2) -> void :
	offset_x += delta.x
	offset_y += delta.y
	var d3: = Vector3(delta.x, 0.0, delta.y)
	player.position -= d3
	camera_rig.position -= d3
	food_field.shift_origin(delta)
	plant_field.shift_origin(delta)
	creature_field.shift_origin(delta)
	background.shift_origin(delta)
	events.shift_origin(delta)
	colony.shift_origin(delta)
	weapons.shift_origin(delta)
	for node in effects.get_children():
		(node as Node3D).position -= d3
	_vent_marker.position -= d3
	if zones != null:
		zones.offset_x = offset_x
		zones.offset_y = offset_y
	_apply_floor_offsets()
	_bokeh.restart()


func _apply_water_color(color: Color, animate: bool) -> void :
	var fog: = color.darkened(0.15)
	if _color_tween != null:
		_color_tween.kill()
	if not animate:
		_env.background_color = color
		_env.fog_light_color = fog
		return
	_color_tween = create_tween().set_parallel()
	_color_tween.tween_property(_env, "background_color", color, 2.5)
	_color_tween.tween_property(_env, "fog_light_color", fog, 2.5)


func _update_environment_scale(r: float) -> void :
	var cam: = r * def.camera_distance_radii

	_floor.position = Vector3(0.0, -14.0 * r, 0.0)
	_floor.scale = Vector3.ONE * cam * 30.0

	_floor_level = maxf(log(r / FLOOR_KEEP_RADIUS) / log(4.0), 0.0)
	_floor_mat.set_shader_parameter(&"zoom_level", _floor_level)
	_floor_mat.set_shader_parameter(&"unit", FLOOR_UNIT)
	_apply_floor_offsets()
	_bokeh.position = Vector3(0.0, -3.0 * r, 0.0)
	_bokeh.emission_box_extents = Vector3(cam * 1.6, 2.5 * r, cam * 1.6)
	_bokeh.scale_amount_min = 0.08 * r
	_bokeh.scale_amount_max = 0.35 * r
	_bokeh.initial_velocity_min = 0.02 * r
	_bokeh.initial_velocity_max = 0.12 * r



func _update_fog() -> void :
	var cam: = camera_rig.current_distance() * camera_rig.transition_mult
	_env.fog_depth_begin = cam * 1.05
	_env.fog_depth_end = cam * 3.2


static func _soft_circle_texture() -> GradientTexture2D:
	var gradient: = Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	var tex: = GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	return tex




func _update_vent_marker() -> void :
	var tier: = current_tier.index if current_tier != null else 1
	var in_vents: = current_zone != null and current_zone.id == VENTS
	if zones == null or tier < 4 or in_vents or cinematic:
		_vent_marker.visible = false
		return
	var scale_hint: float = current_tier.biome_scale
	var p: = zones.nearest_point(player.plane_position(), VENTS, scale_hint * 0.75, scale_hint / 30.0)
	_vent_marker.visible = p != Vector2.INF
	if _vent_marker.visible:
		_vent_marker.position = Vector3(p.x, 0.0, p.y)





func begin_exit() -> void :
	var reforming: = _reform_timer >= 0.0
	if emergence.running() or reforming or _editor_open:
		return
	emergence.start(self)



func end_exit() -> void :
	if emergence.step != EmergenceSequence.Step.IDLE:
		emergence.restore()
	weapons.reset()


func _on_emergence_finished() -> void :
	GameState.add_lifetime(&"emergences", 1.0)
	GameState.complete_phase(def.id, get_legacy_traits(), phase_summary())
	SaveManager.request_save()



func get_legacy_traits() -> Dictionary:
	var loadout: = Evolution.loadout
	return MicroLegacy.compute({
		"diet": Evolution.diet_label(), 
		"hunted": GameState.get_lifetime(&"biomass_hunted"), 
		"grazed": GameState.get_lifetime(&"biomass_grazed"), 
		"hunts": GameState.get_lifetime(&"prey_eaten") + GameState.get_lifetime(&"kills"), 
		"meals": GameState.get_lifetime(&"food_eaten"), 
		"flagellum": loadout.level_of(&"flagellum"), 
		"cilia": loadout.level_of(&"cilia"), 
		"tail_fin": loadout.level_of(&"tail_fin"), 
		"pectoral_fin": loadout.level_of(&"pectoral_fin"), 
		"lobe_fin": loadout.level_of(&"lobe_fin"), 
		"colony": colony.count, 
		"school": colony.fry() if colony.schooling() else -1, 
		"hue": loadout.hue, 
		"colors": player_colors(), 
	})






func heritage_snapshot() -> Dictionary:
	var processes: = 0.0
	for def: UpgradeDef in ContentDB.get_all(&"UpgradeDef"):
		if ContentDB.phase_of(def) != def_phase_id():
			continue
		for effect in def.effects:
			if effect is GeneratorEffect and (effect as GeneratorEffect).resource == &"biomass":
				processes += float(Upgrades.process_rates(def, effect).get(&"biomass", 0.0))
	return {
		"processes": processes, 
		"colony": colony.rate() if colony != null else 0.0, 
		"colony_size": colony.count if colony != null else 0, 
		"process_offline_eff": clampf(Stats.get_value(&"process_offline_eff"), 0.0, 1.0), 
		"size": size(), 
	}


func def_phase_id() -> StringName:
	return def.id if def != null else &"micro"



func phase_summary() -> Dictionary:
	var rows: = [
		["Time played", NumberFormatter.format_duration(GameState.get_lifetime(&"playtime_s"))], 
		["Final Size", NumberFormatter.format(size())], 
		["Food eaten", NumberFormatter.format(GameState.get_lifetime(&"food_eaten"))], 
		["Cells hunted", NumberFormatter.format(GameState.get_lifetime(&"prey_eaten") + GameState.get_lifetime(&"kills"))], 
		["Biomass earned", NumberFormatter.format(GameState.get_lifetime(&"biomass_earned"))], 
		["DNA earned", NumberFormatter.format(GameState.get_lifetime(&"dna_earned"))], 
	]
	var names: PackedStringArray = []
	for id in Mutations.owned():
		var m: = Mutations.get_def(id)
		if m != null:
			names.append(m.get_title())
	if not names.is_empty():
		rows.append(["Mutations", ", ".join(names)])
	return {
		"rows": rows, 
		"size": size(), 
		"growth_level": growth_level, 
		"playtime_s": GameState.get_lifetime(&"playtime_s"), 
	}





func debug_command(args: PackedStringArray) -> String:
	match args[0]:
		"tier":
			var want: = 2 if args.size() < 2 else args[1].to_int()
			var n: = 0
			while current_tier != null and current_tier.index < want and n < 200:
				Economy.add(&"biomass", grow_cost(), &"debug")
				request_grow()
				place_all_mass()
				n += 1

			for id: StringName in SENSES:
				var sense: = Upgrades.get_def(id)
				if Upgrades.get_level(id) < 1 and (id == SENSES[0] or sense.reveal_when == null or sense.reveal_when.is_met(Unlocks.ctx)):
					Upgrades.set_level(id, 1)
			return "Grew %d times: Size %s, tier %d, sight %d" % [n, NumberFormatter.format(size()), current_tier.index, 
				int(Stats.get_value(&"vision"))]
		"place":
			place_all_mass()
			return "Placed all mass: Size %s" % NumberFormatter.format(size())
		"next":

			var last: = 0
			for t: TierDef in tiers:
				last = maxi(last, t.index)
			var now: = current_tier.index if current_tier != null else 1
			if blind():
				return debug_command(PackedStringArray(["see", "1"]))
			if now >= last:
				begin_exit()
				return "Emergence started."
			return debug_command(PackedStringArray(["tier", str(now + 1)]))
		"bud":
			var add: = 1 if args.size() < 2 else args[1].to_int()
			colony.set_count(colony.count + add)
			return "Daughter cells: %d" % colony.count
		"spawn":
			if args.size() < 2:
				return "usage: spawn <creature_id> [size ratio]"
			var creature: = ContentDB.get_def(&"CreatureDef", StringName(args[1])) as CreatureDef
			if creature == null:
				return "Unknown creature '%s'" % args[1]
			var ratio: float = creature.apex_size_ratio if args.size() < 3 else args[2].to_float()
			var p: = player.plane_position() + player.facing() * player.radius * 9.0
			if creature.apex:
				creature_field.spawn_apex(creature, p)
			else:
				creature_field.spawn_at(creature, player.size * ratio, p)
			return "Spawned %s" % creature.get_title()
		"event":
			if args.size() < 2:
				return "usage: event <nutrient_bloom|mutagen|heat_burst|mutant|carcass_fall|sunbeam>"
			events.trigger(StringName(args[1]))
			return "Triggered %s" % args[1]
		"vents":
			var target: = zones.nearest_point(player.plane_position(), VENTS, 20000.0, 50.0) if zones != null else Vector2.INF
			if target == Vector2.INF:
				return "No Thermal Vents found (they open at tier 4)."
			player.set_plane_position(target)
			weapons.reset()
			camera_rig.snap()
			food_field.center = target
			food_field.initial_fill(player.radius * 3.0)
			plant_field.center = target
			plant_field.initial_fill(player.radius * 3.0)
			return "Moved to the Thermal Vents."
		"emerge":
			begin_exit()
			return "Emergence started."
		"see":

			var want: = clampi(int(Stats.get_value(&"vision")) + 1 if args.size() < 2 else args[1].to_int(), 0, SENSES.size())
			for i in SENSES.size():
				Upgrades.set_level(SENSES[i], 1 if i < want else 0)
			return "Sight %d" % want
		"legacy":
			return str(get_legacy_traits())
	return ""




func save_data() -> Dictionary:
	return {"growth_level": growth_level, "size": _size, "instinct": instinct_estimate.to_dict(), 
		"colony": colony.count if colony != null else _loaded_colony, "senses": true, "forage_rate": _forage_rate, 
		"tissues": colony.tissues if colony != null else _loaded_tissues, 
		"school_from": colony.school_from if colony != null else _loaded_school_from}


func load_data(d: Dictionary) -> void :
	growth_level = maxi(int(d.get("growth_level", 0)), 0)

	var owned: = owned_size()
	var placed: = float(d.get("size", owned))
	_size = clampf(placed, def.size_for_level(0), owned) if is_finite(placed) else owned
	instinct_estimate.from_dict(d.get("instinct", {}))
	var forage: = float(d.get("forage_rate", 0.0))
	_forage_rate = forage if is_finite(forage) and forage > 0.0 else 0.0
	_loaded_colony = maxi(int(d.get("colony", 0)), 0)
	_loaded_tissues = (d.get("tissues", false) == true)
	_loaded_school_from = int(d.get("school_from", -1))

	if d.has("growth_level") and not d.has("senses"):
		for id: StringName in SENSES:
			if Upgrades.get_level(id) < 1:
				Upgrades.set_level(id, 1)
		for level in range(1, SENSES.size() + 1):
			GameState.set_flag(StringName("seen:%d" % level))
	if is_node_ready():
		_apply_size(true)
		_restore_colony()
