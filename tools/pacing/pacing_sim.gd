@tool
class_name PacingSim
extends RefCounted





















const CALIBRATION_PATH: = "res://tools/balance/forage_calibration.json"
const STEP: = 5.0
const PHASE_ID: = &"micro"

const PRE_INSTINCT_ATTENTION: = 0.9

const FISH_TIER: = 6


const EXTERNAL_ORDER: = {
	"carnivore": [&"hinged_jaw", &"jaw", &"tail_fin", &"flagellum", &"spike", &"jet", &"cilia", &"photophore", 
		&"electric_organ", &"toxin_gland", &"lobe_fin", &"pectoral_fin", &"dorsal_fin", &"eyespot", &"armor_plate"], 
	"herbivore": [&"filter_mouth", &"tail_fin", &"flagellum", &"cilia", &"photophore", &"spike", &"jet", &"electric_organ", 
		&"toxin_gland", &"lobe_fin", &"pectoral_fin", &"dorsal_fin", &"eyespot", &"armor_plate"], 
	"omnivore": [&"hinged_jaw", &"jaw", &"filter_mouth", &"tail_fin", &"flagellum", &"spike", &"cilia", &"photophore", 
		&"jet", &"toxin_gland", &"lobe_fin", &"pectoral_fin", &"dorsal_fin", &"eyespot"], 
}
const INTERNAL_ORDER: = [&"mitochondria", &"ribosome", &"chloroplast", &"golgi_body", &"lysosome", &"nucleus", 
	&"centrosome", &"vacuole"]

const MUTANT_CATCH: = Vector2(0.5, 0.15)
const CARCASS_CATCH: = Vector2(0.6, 0.25)
const SUNBEAM_PRESENCE: = Vector2(0.5, 0.15)


const CLICKS_BLIND: = 2.5
const CLICKS_SIGHTED: = 0.3

const VISION_FORAGE: = [0.0, 0.6, 0.75, 0.9, 0.97, 1.0]

const SENSE_SAVING: = 120.0


const CATEGORY_FEATURE: = {&"adaptation": &"panel_adaptations", &"instinct": &"panel_instinct", 
	&"gene": &"panel_genome", &"gene_herbivore": &"panel_genome", &"gene_carnivore": &"panel_genome"}

const CARCASS_GIANT: = 3.0
const CARCASS_VALUE_PER_SIZE: = 6.0

const GROW_LOOKAHEAD: = 10
const MIN_GROW_GAIN: = 0.03


var diet: = "carnivore"

var attention: = 0.6

var active_factor: = 2.5



var person_factors: = {}



var instinct_factors: = {}

var steer_calibration: Dictionary = {}
var session_minutes: = 50.0
var break_hours: = 6.0
var max_play_hours: = 8.0

var trace_every: = 0.0


var side_share: = 0.1


var distraction: = 0.15

var shop_interval: = 30.0

var apex_minutes: = 12.0


var content: Dictionary
var calibration: Dictionary
var phase: MicroPhaseDef
var tiers: Array = []

var exit_tier: = 5


var stats: = StatBlock.new()
var play_s: = 0.0
var offline_s: = 0.0
var biomass: = 0.0
var dna: = 0.0
var growth: = 0
var tier: TierDef
var levels: = {}
var part_levels: = {}
var placed: Array[StringName] = []
var colony: = 0

var arrival_cells: = {}

var school_from: = -1
var lifetime: = {}
var milestones_done: = {}
var revealed: = {}
var instinct_seconds: = 0.0
var t4_seconds: = 0.0
var t7_seconds: = 0.0
var _discovered: = {}
var _session_left: = 0.0
var _shop_timer: = 0.0
var _tier_income: = {}
var _tier_forage: = {}
var _frenzy_auto: = {}
var _creature_cache: = {}
var _ctx: DictGameContext
var _stat_fn: Callable
var mutations: Array[StringName] = []
var _mutation_gates: = {}
var _rng: = RandomNumberGenerator.new()


var arrivals: = {}
var sight_s: = -1.0
var emergence_s: = -1.0
var income_by_source: = {}
var offline_ratios: Array = []
var log_lines: PackedStringArray = []


func _init(p_content: Dictionary = {}, p_calibration: Dictionary = {}) -> void :
	content = p_content if not p_content.is_empty() else PacingSim.load_content()
	calibration = p_calibration if not p_calibration.is_empty() else PacingSim.load_calibration()
	phase = _def(&"MicroPhaseDef", PHASE_ID) as MicroPhaseDef
	tiers = _all(&"TierDef")
	tiers.sort_custom( func(a: TierDef, b: TierDef) -> bool: return a.index < b.index)
	exit_tier = (tiers.back() as TierDef).index if not tiers.is_empty() else 5
	for def: StatDef in _all(&"StatDef"):
		stats.set_base(def.id, def.base_value)
	_stat_fn = stats.get_value






static func load_content(overrides: Dictionary = {}) -> Dictionary:
	var by_type: Dictionary = ContentScanner.scan().by_type

	for type in by_type:
		var table: Dictionary = by_type[type]
		for id in table.keys():
			var path: = (table[id] as BaseDef).resource_path
			if not (path.begins_with("res://content/micro/") or path.begins_with("res://content/global/")):
				table.erase(id)
	for section: String in overrides:
		var path: = BalanceTable.resource_path(section)
		for type in by_type:
			var table: Dictionary = by_type[type]
			for id in table:
				var def: BaseDef = table[id]
				if def.resource_path != path:
					continue
				var copy: BaseDef = def.duplicate(true)
				for err in BalanceTable.apply_fields(copy, overrides[section]):
					push_error("PacingSim: [%s] %s" % [section, err])
				_replace(by_type, def, copy)
				break
	return by_type


static func _replace(by_type: Dictionary, old: BaseDef, copy: BaseDef) -> void :
	for type in by_type:
		var table: Dictionary = by_type[type]
		if table.get(old.id) == old:
			table[old.id] = copy


static func load_calibration(path: String = CALIBRATION_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


func _all(type: StringName) -> Array:
	return (content.get(type, {}) as Dictionary).values()


func _def(type: StringName, id: StringName) -> BaseDef:
	return (content.get(type, {}) as Dictionary).get(id) as BaseDef





func run() -> Dictionary:
	_update_size()
	_apply_upgrades_all()
	_apply_parts()
	_session_left = session_minutes * 60.0
	_rng.seed = hash(diet) + 7
	while play_s < max_play_hours * 3600.0:
		_check_unlocks()
		if _exit_ready():
			emergence_s = play_s
			break
		_shop_timer -= STEP
		if _shop_timer <= 0.0:
			_shop_timer = shop_interval
			_buy()
		if trace_every > 0.0 and fmod(play_s, trace_every) < STEP:
			log_lines.append("%s g%d T%d biomass %s (%s/s) dna %.1f grow %s levels %s parts %s" % [
				_hms(play_s), growth, tier.index, String.num_scientific(biomass), String.num_scientific(effective_rate()), 
				dna, String.num_scientific(grow_cost()), levels, part_levels])
		_advance(STEP)
		_session_left -= STEP
		if _session_left <= 0.0 and break_hours > 0.0:
			_go_offline(break_hours * 3600.0)
			_session_left = session_minutes * 60.0
	return report()


func report() -> Dictionary:
	var dna_sink: = total_dna_sink()
	var earned_dna: = float(lifetime.get(&"dna_earned", 0.0))
	return {
		"diet": diet, 
		"arrivals": arrivals.duplicate(), 
		"emergence_s": emergence_s, 
		"offline_s": offline_s, 
		"dna_earned": earned_dna, 
		"dna_sink": dna_sink, 
		"dna_share": earned_dna / maxf(dna_sink, 1.0), 
		"offline_ratios": offline_ratios.duplicate(), 
		"income_by_source": income_by_source.duplicate(), 
		"tier_income": _tier_income.duplicate(true), 
		"tier_forage": _tier_forage.duplicate(true), 
		"growth": growth, 
		"levels": levels.duplicate(), 
		"part_levels": part_levels.duplicate(), 
		"colony": colony, 


		"cells_rate": process_rate() + colony_rate(), 
		"arrival_cells": arrival_cells.duplicate(), 
		"mutations": mutations.duplicate(), 
		"sight_s": sight_s, 
	}






func total_dna_sink() -> float:
	var total: = 0.0
	for part: PartDef in _all(&"PartDef"):
		total += part.unlock_cost
		for level in range(1, part.max_level):
			total += part.level_cost(level)
	for up: UpgradeDef in _all(&"UpgradeDef"):
		if up.cost_resource == &"dna" and up.max_level > 0 and not is_gene(up):
			total += up.cost_for(0, up.max_level)
	return total



func total_gene_sink() -> float:
	var total: = 0.0
	for up: UpgradeDef in _all(&"UpgradeDef"):
		if is_gene(up):
			total += up.cost_for(0, up.max_level)
	return total


static func is_gene(up: UpgradeDef) -> bool:
	return String(up.category).begins_with("gene")




func _advance(dt: float) -> void :
	var rates: = online_rates()
	var b: Dictionary = rates.biomass
	var d: Dictionary = rates.dna
	for source in b:
		_earn(&"biomass", source, float(b[source]) * dt)
	for source in d:
		_earn(&"dna", source, float(d[source]) * dt)
	lifetime[&"food_eaten"] = float(lifetime.get(&"food_eaten", 0.0)) + float(rates.items) * dt
	var f: = forage(tier, size())
	var fs: = forage(tier, size(), true)
	var steer_weight: = attention_now() * _active() * (1.0 - distraction)
	var auto_weight: = _auto_share() * _frenzy_auto_factor(tier.index) * _instinct() * (1.0 - distraction)
	var by_tier: Dictionary = _tier_forage.get(tier.index, {})
	for k in f.parts:
		by_tier[k] = float(by_tier.get(k, 0.0)) + (float(fs.parts[k]) * steer_weight + float(f.parts[k]) * auto_weight) * dt
	_tier_forage[tier.index] = by_tier
	lifetime[&"prey_eaten"] = float(lifetime.get(&"prey_eaten", 0.0)) + float(rates.engulfs) * dt
	lifetime[&"mutagens_caught"] = float(lifetime.get(&"mutagens_caught", 0.0)) + float(rates.mutagens) * dt
	lifetime[&"mutants_defeated"] = float(lifetime.get(&"mutants_defeated", 0.0)) + float(rates.mutants) * dt
	lifetime[&"sunbeam_seconds"] = float(lifetime.get(&"sunbeam_seconds", 0.0)) + float(rates.sunbeam_s) * dt
	var auto_share: = _auto_share()
	instinct_seconds += dt * auto_share
	lifetime[&"instinct_seconds"] = instinct_seconds
	if tier.index >= 2:
		lifetime[&"best_frenzy"] = 3.0
	if tier.index >= 3:
		lifetime[&"bloom_best"] = 60.0
	if tier.index >= 4 and (part_levels.has(&"toxin_gland") or part_levels.has(&"spike") or part_levels.has(&"jaw")):
		t4_seconds += dt
		if t4_seconds >= apex_minutes * 60.0:
			lifetime[&"defeated_vent_leviathan"] = 1.0


	if tier.index >= exit_tier:
		t7_seconds += dt
		if t7_seconds >= apex_minutes * 60.0:
			if part_levels.has(&"toxin_gland") or part_levels.has(&"spike") or part_levels.has(&"jaw")\
			or part_levels.has(&"hinged_jaw"):
				lifetime[&"defeated_dunkleosteus"] = 1.0
			if diet != "carnivore":
				lifetime[&"meadows_cleared"] = 1.0
	play_s += dt


func _go_offline(seconds: float) -> void :
	var rate: = offline_rate()
	var elapsed: = minf(seconds, stats.get_value(&"offline_cap_hours") * 3600.0)
	var steer: = _steer_rate()
	if steer > 0.0:
		offline_ratios.append(rate / steer)
	_earn(&"biomass", &"offline", rate * elapsed)
	var dna_rate: = _generator_rate(&"dna")
	_earn(&"dna", &"offline", dna_rate * elapsed)
	offline_s += seconds


func _earn(res: StringName, source: StringName, amount: float) -> void :
	if amount <= 0.0 or not is_finite(amount):
		return
	if res == &"biomass":
		biomass += amount
	else:
		dna += amount
	lifetime[StringName(String(res) + "_earned")] = float(lifetime.get(StringName(String(res) + "_earned"), 0.0)) + amount
	var key: = String(res) + ":" + String(source)
	income_by_source[key] = float(income_by_source.get(key, 0.0)) + amount
	if tier != null and res == &"biomass":
		var by_tier: Dictionary = _tier_income.get(tier.index, {})
		by_tier[String(source)] = float(by_tier.get(String(source), 0.0)) + amount
		_tier_income[tier.index] = by_tier






func online_rates() -> Dictionary:
	var f: = forage(tier, size())
	var fs: = forage(tier, size(), true)
	var steer: = attention_now() * (1.0 - distraction)
	var auto: = _auto_share() * (1.0 - distraction)
	var fz: float = _frenzy_auto_factor(tier.index)
	var inst: = _instinct()
	var sight: float = VISION_FORAGE[_vision()]
	var clicks: = (CLICKS_BLIND if _vision() < 1 else CLICKS_SIGHTED) * attention_now() * (1.0 - distraction)
	var biomass_rates: = {
		&"forage_player": (float(fs.food) + float(fs.hunt)) * _active() * steer * sight, 
		&"forage_auto": (float(f.food) + float(f.hunt)) * fz * inst * auto * sight, 
		&"process": process_rate(), 
		&"gen": _generator_rate(&"biomass"), 
		&"colony": colony_rate(), 
		&"event:bloom": _bloom_rate() * (steer + auto * 0.6), 
		&"event:carcass": _carcass_rate() * (steer * CARCASS_CATCH.x + auto * CARCASS_CATCH.y), 
		&"event:sunbeam": _sunbeam_bonus() * (steer * SUNBEAM_PRESENCE.x + auto * SUNBEAM_PRESENCE.y)
			+ _sunbeam_food((float(fs.food) + float(fs.hunt)) * _active() * sight) * steer * SUNBEAM_PRESENCE.x, 
	}

	var steady: = 0.0
	for source in biomass_rates:
		steady += float(biomass_rates[source])
	biomass_rates[&"absorb"] = clicks * (stats.get_value(&"click_power") + stats.get_value(&"click_share") * steady)
	var mutants: = _event_rate(&"mutant") * (steer * MUTANT_CATCH.x * (1.0 if _has_weapon() else 0.2)\
	+ auto * MUTANT_CATCH.y * (1.0 if _has_weapon() and stats.get_value(&"instinct_hunger") >= 1.0 else 0.0))
	var dna_rates: = {

		&"hunt": (float(fs.hunt_dna) * steer * _active() + float(f.hunt_dna) * auto * inst) * sight, 
		&"seed": (float(fs.food_dna) * steer * active_factor + float(f.food_dna) * auto) * sight, 
		&"gen": _generator_rate(&"dna"), 
		&"event:mutagen": _mutagen_rate() * _mutagen_dna() * (steer * 0.7 + auto * 0.5), 
		&"event:mutant": mutants * _event_value(&"mutant") * tier.index * stats.get_value(&"dna_gain_mult"), 
		&"event:carcass": _event_rate(&"carcass_fall") * _fragment_dna() * (steer * 0.7 + auto * 0.3), 
	}
	return {
		"biomass": biomass_rates, 
		"dna": dna_rates, 
		"items": (float(fs.items) * steer * active_factor + float(f.items) * auto) * sight, 
		"engulfs": (float(fs.engulfs) * steer * _active() + float(f.engulfs) * auto * inst) * sight, 
		"mutagens": _mutagen_rate() * (steer * 0.7 + auto * 0.5), 
		"mutants": mutants, 
		"sunbeam_s": _event_rate(&"sunbeam") * _event_duration(&"sunbeam") * (steer * SUNBEAM_PRESENCE.x + auto * SUNBEAM_PRESENCE.y), 
	}




func effective_rate() -> float:
	var total: = 0.0
	var b: Dictionary = online_rates().biomass
	for source in b:
		total += float(b[source])
	if break_hours > 0.0 and session_minutes > 0.0:
		var elapsed: = minf(break_hours * 3600.0, stats.get_value(&"offline_cap_hours") * 3600.0)
		total += offline_rate() * elapsed / (session_minutes * 60.0)
	return total





func forage(tier_def: TierDef, at_size: float, steering: bool = false) -> Dictionary:
	var cal: = _cal(tier_def.index, steering)
	var cache: = "s" if steering and not steer_calibration.is_empty() else ""
	var cal_stats: Dictionary = cal.get("stats", {})
	var move: = pow(stats.get_value(&"move_speed") / float(cal_stats.get("move_speed", 4.0)), 0.6)
	var pick: = pow(stats.get_value(&"pickup_radius") / float(cal_stats.get("pickup_radius", 1.2)), 0.4)
	var spawn: = pow(stats.get_value(&"food_spawn_rate") / float(cal_stats.get("food_spawn_rate", 1.0)), 0.5)
	var food: = 0.0
	var food_dna: = 0.0
	var items: = 0.0
	var parts: = {"plankton": 0.0, "food": 0.0, "plants": 0.0, "hunt": 0.0}
	var per_food: Dictionary = cal.get("items_per_s", {})
	for id in per_food:
		var def: = _def(&"FoodDef", StringName(id)) as FoodDef
		if def == null or not edible(def.tags):
			continue
		var n: = float(per_food[id]) * move * pick * spawn
		items += n
		var earned: = n * food_value(def, at_size) * MicroRules.food_mult(def.tags, _stat_fn, _diet_mult())
		food += earned
		food_dna += n * MicroRules.seed_dna(def.dna, tier_def.index) * stats.get_value(&"dna_gain_mult")\
		* (stats.get_value(&"seed_dna_mult") if def.has_tag(&"plant") else 1.0)
		var part: = "plankton" if def.has_tag(&"plankton") else ("plants" if def.still else ("hunt" if def.has_tag(&"prey") else "food"))
		parts[part] = float(parts[part]) + earned
	var engulfs: = 0.0
	var hunt: = 0.0
	var hunt_dna: = 0.0
	if can_engulf():
		engulfs = float(cal.get("engulfs_per_s", 0.0)) * move
		var key: = "%s%d:%f" % [cache, tier_def.index, at_size]
		if not _creature_cache.has(key):
			_creature_cache[key] = _mean_creature(cal.get("engulf_ratios", []), at_size)
		var mean: Dictionary = _creature_cache[key]
		hunt = engulfs * float(mean.biomass) * MicroRules.food_mult([&"meat", &"prey"], _stat_fn, _diet_mult())

	var kills: = float(cal.get("kills_per_s", 0.0)) * move
	if kills > 0.0:
		var key: = "%sk%d:%f" % [cache, tier_def.index, at_size]
		if not _creature_cache.has(key):
			_creature_cache[key] = _mean_creature(cal.get("kill_ratios", []), at_size)
		var killed: Dictionary = _creature_cache[key]
		if edible([&"meat", &"prey"]):
			hunt += kills * float(killed.biomass) * MicroRules.food_mult([&"meat", &"prey"], _stat_fn, _diet_mult())
		hunt_dna += kills * float(killed.dna) * stats.get_value(&"dna_gain_mult")
	parts["hunt"] = float(parts["hunt"]) + hunt

	var echo: = 1.0 + stats.get_value(&"gut_echo_share")
	food *= echo
	hunt *= echo
	return {"food": food, "hunt": hunt, "dna": hunt_dna + food_dna, "hunt_dna": hunt_dna, "food_dna": food_dna, 
		"items": items, "engulfs": engulfs, "parts": parts}



func food_value(def: FoodDef, at_size: float) -> float:
	return def.value_at(at_size)



func diet_now() -> StringName:
	var tags: Array = []
	for id in placed:
		var part: = _def(&"PartDef", id) as PartDef
		if part != null and part.diet_tag != &"" and not tags.has(part.diet_tag):
			tags.append(part.diet_tag)
	return Diet.from_mouths(tags)


func edible(tags: Array[StringName]) -> bool:
	return Diet.digests(diet_now(), tags)


func can_engulf() -> bool:
	return Diet.can_engulf(diet_now())


func _diet_mult() -> float:
	var tags: Array = []
	for id in placed:
		var part: = _def(&"PartDef", id) as PartDef
		if part != null and part.diet_tag != &"" and not tags.has(part.diet_tag):
			tags.append(part.diet_tag)
	return Diet.mult(diet_now(), phase.omnivore_mult, tags)


func colony_rate() -> float:
	if not revealed.get(&"panel_colony", false):
		return 0.0
	var symbiosis: = ColonyMath.symbiosis_factor(stats.get_value(&"symbiosis_share"), stats.get_value(&"biomass_gain_mult"))
	return ColonyMath.rate(colony, size(), phase.colony_base_rate, phase.colony_size_exponent, 
		stats.get_value(&"helper_rate_mult"), symbiosis)




func offline_rate() -> float:
	var rate: = _generator_rate(&"biomass") + colony_rate()\
	+ process_rate() * clampf(stats.get_value(&"process_offline_eff"), 0.0, 1.0)
	if _instinct_owned() and instinct_seconds >= InstinctEstimator.MIN_SAMPLE_SECONDS:
		var f: = forage(tier, size())
		rate += (float(f.food) + float(f.hunt)) * _instinct() * clampf(stats.get_value(&"auto_offline_eff"), 0.0, 1.0)
	return rate


func _steer_rate() -> float:
	var f: = forage(tier, size(), true)
	return (float(f.food) + float(f.hunt)) * _active() * float(VISION_FORAGE[_vision()])\
	+ _generator_rate(&"biomass") + colony_rate() + process_rate()



func process_rate() -> float:
	var total: = 0.0
	for up: UpgradeDef in _all(&"UpgradeDef"):
		var copies: = int(levels.get(up.id, 0))
		if copies <= 0:
			continue
		for e in up.effects:
			if e is GeneratorEffect and (e as GeneratorEffect).resource == &"biomass":
				var g: = e as GeneratorEffect
				total += g.rate(size(), 1, float(copies), stats.get_value(g.mult_stat) if g.mult_stat != &"" else 1.0)
	return total



func _vision() -> int:
	return clampi(int(stats.get_value(&"vision")), 0, VISION_FORAGE.size() - 1)



func _active() -> float:
	return active_factor * float(person_factors.get(tier.index if tier != null else 1, 1.0))



func _instinct() -> float:
	return float(instinct_factors.get(tier.index if tier != null else 1, 1.0))


func attention_now() -> float:
	return attention if _instinct_owned() else PRE_INSTINCT_ATTENTION


func _auto_share() -> float:
	return 1.0 - attention if _instinct_owned() else 0.0


func _instinct_owned() -> bool:
	return int(levels.get(&"instinct_core", 0)) > 0


func _generator_rate(res: StringName) -> float:
	var total: = 0.0
	for id in placed:
		var part: = _def(&"PartDef", id) as PartDef
		if part == null:
			continue
		for e in part.effects:
			if e is GeneratorEffect and (e as GeneratorEffect).resource == res:
				var g: = e as GeneratorEffect
				var mult: = stats.get_value(g.mult_stat) if g.mult_stat != &"" else 1.0
				total += g.rate(size(), int(part_levels.get(id, 1)), PartMath.copy_factor(1), mult)
	for id in mutations:
		var m: = _def(&"MutationDef", id) as MutationDef
		for e in (m.effects if m != null else []):
			if e is GeneratorEffect and (e as GeneratorEffect).resource == res:
				var g: = e as GeneratorEffect
				total += g.rate(size(), 1, 1.0, stats.get_value(g.mult_stat) if g.mult_stat != &"" else 1.0)
	return total


func _bloom_rate() -> float:
	var ev: = _def(&"EventDef", &"nutrient_bloom") as EventDef
	if ev == null or tier.index < ev.min_tier:
		return 0.0
	var total_density: = 0.0
	var value: = 0.0
	for entry: SpawnEntry in tier.food_spawns:
		if entry.food != null and entry.food.has_tag(&"plant") and entry.zone == &"":
			var food: = _def(&"FoodDef", entry.food.id) as FoodDef
			if food == null or not edible(food.tags):
				continue
			total_density += entry.density
			value += entry.density * food_value(food, size()) * MicroRules.food_mult(food.tags, _stat_fn, _diet_mult())
	if total_density <= 0.0:
		return 0.0
	var per_item: = value / total_density
	return (ev.count * 0.75 * per_item + _treasure_value(ev) * 0.85) * _event_rate(&"nutrient_bloom")



func _treasure_value(ev: EventDef) -> float:
	if ev == null or ev.treasure == null:
		return 0.0
	var food: = _def(&"FoodDef", ev.treasure.id) as FoodDef
	if food == null or not edible(food.tags):
		return 0.0
	return ev.treasure_count * food_value(food, size()) * MicroRules.food_mult(food.tags, _stat_fn, _diet_mult())




func _sunbeam_food(forage_rate: float) -> float:
	var rate: = _event_rate(&"sunbeam")
	if rate <= 0.0:
		return 0.0
	var ev: = _def(&"EventDef", &"sunbeam") as EventDef
	return (_treasure_value(ev) * 0.85 + forage_rate * _event_duration(&"sunbeam")) * rate


func _mutagen_rate() -> float:
	return _event_rate(&"mutagen")



func _event_rate(id: StringName) -> float:
	var ev: = _def(&"EventDef", id) as EventDef
	if ev == null or tier.index < ev.min_tier:
		return 0.0
	return stats.get_value(&"event_rate_mult") / ((ev.interval_min + ev.interval_max) * 0.5)


func _event_value(id: StringName) -> float:
	var ev: = _def(&"EventDef", id) as EventDef
	return ev.value if ev != null else 0.0


func _event_duration(id: StringName) -> float:
	var ev: = _def(&"EventDef", id) as EventDef
	return ev.duration if ev != null else 0.0



func _carcass_rate() -> float:
	if not edible([&"meat", &"prey"]):
		return 0.0
	var value: = CARCASS_VALUE_PER_SIZE * pow(size() * CARCASS_GIANT, 1.4) * _event_value(&"carcass_fall")
	return _event_rate(&"carcass_fall") * value * MicroRules.food_mult([&"meat", &"prey"], _stat_fn, _diet_mult())\
	* stats.get_value(&"carrion_mult")



func _fragment_dna() -> float:
	var f: = _def(&"FoodDef", &"gene_fragment") as FoodDef
	return 2.0 * MicroRules.seed_dna(f.dna, tier.index) * stats.get_value(&"dna_gain_mult") if f != null else 0.0



func _sunbeam_bonus() -> float:
	var rate: = _event_rate(&"sunbeam")
	if rate <= 0.0:
		return 0.0
	var gen: = 0.0
	for id in placed:
		var part: = _def(&"PartDef", id) as PartDef
		for e in (part.effects if part != null else []):
			if e is GeneratorEffect and (e as GeneratorEffect).mult_stat == &"chloroplast_mult":
				var g: = e as GeneratorEffect
				gen += g.rate(size(), int(part_levels.get(id, 1)), 1.0, stats.get_value(g.mult_stat))
	for id in mutations:
		var m: = _def(&"MutationDef", id) as MutationDef
		for e in (m.effects if m != null else []):
			if e is GeneratorEffect and (e as GeneratorEffect).mult_stat == &"chloroplast_mult":
				gen += (e as GeneratorEffect).rate(size(), 1, 1.0, stats.get_value(&"chloroplast_mult"))
	return gen * (_event_value(&"sunbeam") - 1.0) * _event_duration(&"sunbeam") * rate


func _has_weapon() -> bool:
	for id in placed:
		var part: = _def(&"PartDef", id) as PartDef
		if part != null and part.weapon != PartDef.Weapon.NONE:
			return true
	return part_levels.has(&"toxin_gland")


func _mutagen_dna() -> float:
	var ev: = _def(&"EventDef", &"mutagen") as EventDef
	return ev.value * tier.index * stats.get_value(&"dna_gain_mult") if ev != null else 0.0


func _cal(tier_index: int, steering: bool = false) -> Dictionary:
	var source: = steer_calibration if steering and not steer_calibration.is_empty() else calibration
	var by_tier: Dictionary = source.get("tiers", {})
	var t: Dictionary = by_tier.get(str(tier_index), {})
	if t.has(diet):
		return t[diet]
	return t.values()[0] if not t.is_empty() else {}



func _mean_creature(samples: Array, at_size: float) -> Dictionary:
	if samples.is_empty():
		return {"biomass": 0.0, "dna": 0.0}
	var b: = 0.0
	var d: = 0.0
	for s: Array in samples:
		var creature: = _def(&"CreatureDef", StringName(str(s[0]))) as CreatureDef
		if creature == null:
			continue
		var creature_size: = float(s[1]) * at_size
		b += creature.biomass_value(creature_size)

		if float(s[1]) >= MicroRules.ENGULF_RATIO:
			d += creature.dna_value(creature_size)
	return {"biomass": b / samples.size(), "dna": d / samples.size()}




func _frenzy_auto_factor(tier_index: int) -> float:
	if _frenzy_auto.has(tier_index):
		return _frenzy_auto[tier_index]
	var cal: = _cal(tier_index)
	var cal_stats: Dictionary = cal.get("stats", {})
	var cal_stat: = func(id: StringName) -> float: return float(cal_stats.get(String(id), 1.0))
	var expected: = 0.0
	var per_food: Dictionary = cal.get("items_per_s", {})
	var cal_size: = float(cal.get("size", 1.0))
	for id in per_food:
		var def: = _def(&"FoodDef", StringName(id)) as FoodDef
		if def != null:
			expected += float(per_food[id]) * def.value_at(cal_size) * MicroRules.food_mult(def.tags, cal_stat, float(cal.get("diet_mult", 1.0)))
	var mean: = _mean_creature(cal.get("engulf_ratios", []), cal_size)
	expected += float(cal.get("engulfs_per_s", 0.0)) * float(mean.biomass) * MicroRules.food_mult([&"meat", &"prey"], cal_stat, float(cal.get("diet_mult", 1.0)))
	var measured: = float((cal.get("biomass_per_s", {}) as Dictionary).get("forage_auto", 0.0))
	var factor: = clampf(measured / expected, 1.0, 1.5) if expected > 0.0 and cal_stats.has("biomass_gain_mult") else 1.2
	_frenzy_auto[tier_index] = factor
	return factor




func size() -> float:
	return phase.size_for_level(growth)


func grow_cost() -> float:
	return phase.grow_cost(growth, stats.get_value(&"grow_cost_mult"))



func _update_size(real: bool = true) -> void :
	var s: = size()
	var best: TierDef = null
	for t: TierDef in tiers:
		if t.size_gate <= s:
			best = t
	if best != tier:
		tier = best
		if real:
			_discover_tier(tier)
		if real and not arrivals.has(tier.index):
			arrivals[tier.index] = play_s
			arrival_cells[tier.index] = process_rate() + colony_rate()
			log_lines.append("T%d at %s (offline %s so far)" % [tier.index, _hms(play_s), _hms(offline_s)])
		if real and tier.index >= FISH_TIER and school_from < 0:
			_become_fish()
		_apply_parts()




func _become_fish() -> void :
	school_from = colony
	for part: PartDef in _all(&"PartDef"):
		if part.ancestor != &"" and part_levels.has(part.ancestor)\
		and int(part_levels.get(part.id, 0)) < int(part_levels[part.ancestor]):
			part_levels[part.id] = part_levels[part.ancestor]




func _discover_tier(t: TierDef) -> void :
	if t.index < 2:
		return
	var found: Array[StringName] = []
	for entry: SpawnEntry in t.food_spawns:
		if entry.food != null and edible(entry.food.tags):
			found.append(StringName("food:" + String(entry.food.id)))
	for s: PlantSpawn in t.plant_spawns:
		if s.plant != null and s.plant.leaf != null and edible(s.plant.leaf.tags):
			found.append(StringName("food:" + String(s.plant.leaf.id)))
	for c: CreatureDef in _all(&"CreatureDef"):
		if c.min_tier <= t.index and c.spawn_weight > 0.0:
			found.append(StringName("species:" + String(c.id)))
	for key in found:
		if not _discovered.has(key):
			_discovered[key] = true
			lifetime[&"discoveries"] = float(_discovered.size())
			_earn(&"dna", &"discovery", phase.discovery_dna * t.index * stats.get_value(&"dna_gain_mult"))




func _buy() -> void :
	_ctx = _context()
	for i in 40:
		if not _buy_best_biomass():
			break
	for i in 20:
		if not _buy_best_dna():
			break




func _buy_best_biomass() -> bool:
	var base: = effective_rate()
	var best: = {}
	var best_payback: = INF
	var next_grow: = grow_cost()
	for c in _biomass_candidates():
		var cost: float = c.cost
		if c.get("required", false):


			if biomass < cost:
				if cost <= base * float(c.get("saves_within", INF)):
					return false
				continue
			biomass -= cost
			c.buy.call()
			return true
		var gain: float = c.gain_fn.call(base)
		if gain <= 0.0:

			if c.get("side", false) and cost <= next_grow * side_share and biomass >= cost:
				biomass -= cost
				c.buy.call()
				return true
			continue
		var payback: = cost / gain
		if payback < best_payback:
			best_payback = payback
			best = c
	if best.is_empty() or biomass < float(best.cost):
		return false
	biomass -= float(best.cost)
	best.buy.call()
	return true


func _biomass_candidates() -> Array:
	var out: Array = []
	var gc: = grow_cost()
	if revealed.get(&"grow", false):
		out.append({"cost": gc, 
			"gain_fn": _grow_gain, "buy": _grow_by.bind(1, true)})
	for up: UpgradeDef in _all(&"UpgradeDef"):
		if up.cost_resource != &"biomass" or not _upgrade_available(up):
			continue
		var level: = int(levels.get(up.id, 0))
		if up.is_maxed(level):
			continue
		var id: = up.id


		var required: = (tier.index >= exit_tier and id == &"budding" and stats.get_value(&"helper_cap") < 8.0)\
		or (tier.index >= exit_tier and id == &"air_sac" and level < 1) or up.category == &"sense"
		out.append({"cost": up.cost_for(level), "side": true, "required": required, 
			"saves_within": SENSE_SAVING if up.category == &"sense" else INF, 
			"gain_fn": func(base: float) -> float: return _trial_gain(base, _set_level.bind(id, level + 1), _set_level.bind(id, level)), 
			"buy": _set_level.bind(id, level + 1)})

	var crowd: = colony - school_from if school_from >= 0 else colony
	if revealed.get(&"panel_colony", false) and crowd < int(stats.get_value(&"helper_cap")):
		var bud: = ColonyMath.bud_cost(colony, phase.bud_base_cost, phase.bud_cost_growth) * stats.get_value(&"bud_cost_mult")
		out.append({"cost": bud, "side": true, "required": tier.index >= exit_tier and crowd < 8, 
			"gain_fn": func(base: float) -> float: return _trial_gain(base, _bud_by.bind(1, false), _bud_by.bind(-1, false)), 
			"buy": _bud_by.bind(1, true)})
	return out




func _buy_best_dna() -> bool:
	var base: = effective_rate()
	var best: = {}
	var best_payback: = INF
	var cheapest: = {}
	for c in _dna_candidates():
		var cost: float = c.cost
		if c.get("required", false) and dna >= cost:
			dna -= cost
			c.buy.call()
			return true
		var gain: float = c.gain_fn.call(base)
		if gain > 0.0 and cost / gain < best_payback:
			best_payback = cost / gain
			best = c
		if cheapest.is_empty() or cost < float(cheapest.cost):
			cheapest = c
	var pick: = best if not best.is_empty() else cheapest
	if pick.is_empty() or dna < float(pick.cost):

		if not cheapest.is_empty() and dna >= float(cheapest.cost) * 3.0:
			pick = cheapest
		else:
			return false
	dna -= float(pick.cost)
	pick.buy.call()
	return true


func _dna_candidates() -> Array:
	var out: Array = []
	var replaced: = {}
	for part: PartDef in _all(&"PartDef"):
		if part.ancestor != &"" and part_levels.has(part.id):
			replaced[part.ancestor] = true
	for part: PartDef in _all(&"PartDef"):
		var id: = part.id
		if replaced.has(id):
			continue
		if not part_levels.has(id):
			if not _part_revealed(part):
				continue


			var mouth: = (id == &"jaw" and diet != "herbivore") or (id == &"filter_mouth" and diet != "carnivore")
			out.append({"cost": part.unlock_cost, "required": mouth or (id == &"toxin_gland" and tier.index >= 4)
					or (id == &"lobe_fin" and tier.index >= exit_tier), 
				"gain_fn": func(base: float) -> float: return _value_gain(base, _set_part.bind(id, 1), _set_part.bind(id, 0)), 
				"buy": _set_part.bind(id, 1)})
		elif int(part_levels[id]) < part.max_level + int(stats.get_value(&"part_level_bonus")):
			var lvl: = int(part_levels[id])
			var required: = tier.index >= exit_tier and id == &"lobe_fin" and lvl < 3
			out.append({"cost": part.level_cost(lvl), "required": required, 
				"gain_fn": func(base: float) -> float: return _value_gain(base, _set_part.bind(id, lvl + 1), _set_part.bind(id, lvl)), 
				"buy": _set_part.bind(id, lvl + 1)})
	for up: UpgradeDef in _all(&"UpgradeDef"):
		if up.cost_resource != &"dna" or not _upgrade_available(up):
			continue
		var level: = int(levels.get(up.id, 0))
		if up.is_maxed(level):
			continue
		var id: = up.id
		out.append({"cost": up.cost_for(level), "required": id == &"instinct_core", 
			"gain_fn": func(base: float) -> float: return _trial_gain(base, _set_level.bind(id, level + 1), _set_level.bind(id, level)), 
			"buy": _set_level.bind(id, level + 1)})
	return out





func _grow_gain(base: float) -> float:
	_grow_by(GROW_LOOKAHEAD, false)
	var ahead: = effective_rate()
	_grow_by( - GROW_LOOKAHEAD, false)
	if base <= 0.0:
		return ahead
	var per_level: = pow(maxf(ahead / base, 1.0), 1.0 / GROW_LOOKAHEAD) - 1.0
	return base * maxf(per_level, MIN_GROW_GAIN)




func _value_gain(base: float, apply: Callable, undo: Callable) -> float:
	var before: = stats.get_value(&"grow_cost_mult")
	apply.call()
	var after: = effective_rate()
	var cost: = stats.get_value(&"grow_cost_mult")
	undo.call()
	return after - base + base * maxf(before / maxf(cost, 1e-06) - 1.0, 0.0)



func _trial_gain(base: float, apply: Callable, undo: Callable) -> float:
	apply.call()
	var after: = effective_rate()
	undo.call()
	return after - base


func _grow_by(n: int, real: bool) -> void :
	growth += n
	if real:
		lifetime[&"grows"] = float(lifetime.get(&"grows", 0.0)) + n
	_update_size(real)


func _bud_by(n: int, real: bool) -> void :
	colony += n
	if real:
		lifetime[&"daughters_budded"] = float(lifetime.get(&"daughters_budded", 0.0)) + n


func _set_level(id: StringName, level: int) -> void :
	levels[id] = level
	_apply_upgrade(_def(&"UpgradeDef", id) as UpgradeDef)
	if sight_s < 0.0 and stats.get_value(&"vision") >= 1.0:
		sight_s = play_s


func _set_part(id: StringName, level: int) -> void :
	if level <= 0:
		part_levels.erase(id)
	else:
		part_levels[id] = level
	_apply_parts()


func _apply_upgrades_all() -> void :
	for up: UpgradeDef in _all(&"UpgradeDef"):
		_apply_upgrade(up)


func _apply_upgrade(up: UpgradeDef) -> void :
	var mods: Array = []
	for effect in up.effects:
		if effect != null:
			mods.append_array(effect.get_stat_modifiers(int(levels.get(up.id, 0))))
	stats.set_source(StringName("upgrade:" + String(up.id)), mods)
	_apply_diet()



func _apply_parts() -> void :
	var ext_slots: = tier.external_sockets if tier != null else 1
	var int_slots: = tier.internal_slots if tier != null else 0
	placed.clear()
	var replaced: = {}
	for part: PartDef in _all(&"PartDef"):
		if part.ancestor != &"" and part_levels.has(part.id):
			replaced[part.ancestor] = true
	var order: Array = EXTERNAL_ORDER.get(diet, EXTERNAL_ORDER["carnivore"])
	for id: StringName in order:
		if placed.size() < ext_slots and part_levels.has(id) and not replaced.has(id):
			placed.append(id)
	if placed.size() < ext_slots and part_levels.has(&"flagellum") and not placed.has(&"flagellum")\
	and not replaced.has(&"flagellum"):
		placed.append(&"flagellum")
	var internal: = 0
	for id: StringName in INTERNAL_ORDER:
		if internal < int_slots and part_levels.has(id):
			placed.append(id)
			internal += 1
	for part: PartDef in _all(&"PartDef"):
		var copies: = 1 if placed.has(part.id) else 0
		stats.set_source(StringName("part:" + String(part.id)), 
			PartMath.stat_mods(part, int(part_levels.get(part.id, 0)), copies))
	_apply_diet()



func _apply_diet() -> void :
	stats.set_source(&"diet", MicroRules.diet_perks(diet_now(), _stat_fn))




func _context() -> DictGameContext:
	var ctx: = DictGameContext.new()
	ctx.resources = {&"biomass": biomass, &"dna": dna}
	ctx.lifetime = lifetime.duplicate()
	ctx.upgrade_levels = levels.duplicate()
	ctx.phase_values = {&"size": size(), &"tier": float(tier.index), &"colony_size": float(colony), 
		&"school_size": float(colony - school_from if school_from >= 0 else 0), &"growth_level": float(growth)}
	for id in part_levels:
		ctx.part_levels[id] = part_levels[id]
		ctx.part_counts[id] = 1 if placed.has(id) else 0
	return ctx


func _check_unlocks() -> void :
	var ctx: = _context()
	for i in phase.mutation_picks.size():
		var gate: ConditionDef = phase.mutation_picks[i]
		if not _mutation_gates.has(i) and gate != null and gate.is_met(ctx):
			_mutation_gates[i] = true
			_pick_mutation(ctx)
	for f: FeatureDef in _all(&"FeatureDef"):
		if not revealed.get(f.id, false) and (f.reveal_when == null or f.reveal_when.is_met(ctx)):
			revealed[f.id] = true
	for m: MilestoneDef in _all(&"MilestoneDef"):
		if milestones_done.has(m.id) or m.condition == null or not m.condition.is_met(ctx):
			continue
		milestones_done[m.id] = true
		var reward_ctx: = DictGameContext.new()
		for r in m.rewards:
			if r != null:
				r.apply_once(reward_ctx)
		for res in reward_ctx.resources:
			_earn(StringName(res), &"reward", float(reward_ctx.resources[res]))
		for part_id in reward_ctx.granted_parts:
			if not part_levels.has(part_id):
				_set_part(part_id, 1)


func _upgrade_available(up: UpgradeDef) -> bool:
	var ctx: = _ctx if _ctx != null else _context()
	var tab: StringName = CATEGORY_FEATURE.get(up.category, &"")
	if tab != &"" and not revealed.get(tab, false):
		return false
	if up.reveal_when != null and not up.reveal_when.is_met(ctx):
		return false
	return up.unlock_when == null or up.unlock_when.is_met(ctx)


func _part_revealed(part: PartDef) -> bool:
	return part.reveal_when == null or part.reveal_when.is_met(_ctx if _ctx != null else _context())


func _exit_ready() -> bool:
	return phase.exit_ready(_context())


static func _hms(seconds: float) -> String:
	var s: = roundi(seconds)
	return "%d:%02d:%02d" % [floori(s / 3600.0), floori(s / 60.0) % 60, s % 60]







func _pick_mutation(ctx: DictGameContext) -> void :
	var pool: Array[MutationDef] = []
	for m: MutationDef in _all(&"MutationDef"):
		if mutations.has(m.id) or (m.offer_when != null and not m.offer_when.is_met(ctx)):
			continue
		var blocked: = false
		for owned in mutations:
			var o: = _def(&"MutationDef", owned) as MutationDef
			if m.excludes.has(owned) or (o != null and o.excludes.has(m.id)):
				blocked = true
		if not blocked:
			pool.append(m)


	pool.sort_custom( func(a: MutationDef, b: MutationDef) -> bool: return String(a.id) < String(b.id))
	var offers: Array[MutationDef] = []
	while offers.size() < phase.mutation_offers and not pool.is_empty():
		offers.append(pool.pop_at(_rng.randi() % pool.size()))
	if offers.is_empty():
		return
	var base: = effective_rate()
	var scored: Array = []
	for m in offers:
		var id: = m.id
		scored.append([_value_gain(base, _own_mutation.bind(id, true), _own_mutation.bind(id, false)), id])
	scored.sort_custom( func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	_own_mutation(scored[int(scored.size() / 2.0)][1], true)
	lifetime[&"mutations_chosen"] = float(mutations.size())


func _own_mutation(id: StringName, on: bool) -> void :
	var m: = _def(&"MutationDef", id) as MutationDef
	if on and not mutations.has(id):
		mutations.append(id)
	elif not on:
		mutations.erase(id)
	var mods: Array = []
	if on:
		for e in m.effects:
			if e != null:
				mods.append_array(e.get_stat_modifiers(1))
	stats.set_source(StringName("mutation:" + String(id)), mods)
