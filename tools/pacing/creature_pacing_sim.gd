@tool
class_name CreaturePacingSim
extends RefCounted


















const CALIBRATION_PATH: = "res://tools/balance/land_calibration.json"
const PHASE_ID: = &"creature"
const STEP: = 5.0
const SHOP_INTERVAL: = 30.0

const MAX_PAYBACK: = 3600.0 * 3.0


const UTILITY_SECONDS: = 90.0


const SPEED_ELASTICITY: = 0.5
const REACH_ELASTICITY: = 0.3
const SPAWN_ELASTICITY: = 0.7
const BITE_ELASTICITY: = 0.3


const NIGHT_SHARE: = 0.2
const NIGHT_FORAGE_LOSS: = 0.35


const BEETLE: = {"tier": 2, "every": 130.0, "dna": 6.0, "share": Vector2(0.6, 0.15)}
const ROGUE: = {"tier": 2, "every": 300.0, "dna": 8.0, "share": Vector2(0.5, 0.1)}
const EPIC: = {"tier": 3, "every": 690.0, "dna": 40.0, "share": Vector2(0.35, 0.0)}

const EGG_PAYBACK_SLACK: = 1.3


var diet: = "carnivore"



var attention: = 0.15
var active_factor: = 0.6

var social: = true
var session_minutes: = 50.0
var break_hours: = 6.0



var dna_factor: = 2.5


var clicks: = 2.0
var max_play_hours: = 6.0


var nest_minutes: = 3.0
var nest_interval: = 8.0

var courtship_minutes: = 20.0

var gorgon_minutes: = 8.0


var pack_out_share: = 0.4


var start_biomass: = 274000000.0

var brain_levels: Array[float] = []


var phase: CreaturePhaseDef
var tiers: Array = []
var upgrades: Array[UpgradeDef] = []
var dna_upgrades: Array[UpgradeDef] = []
var parts: Array[PartDef] = []
var calibration: Dictionary
var start: Dictionary


var stats: = StatBlock.new()
var play_s: = 0.0
var offline_s: = 0.0
var biomass: = 0.0
var dna: = 0.0
var dna_land: = 0.0
var growth: = 0
var mass: = 20.0
var mass0: = 20.0
var tier: = 1
var levels: = {}
var part_levels: = {}
var young: = 0
var eggs: Array[float] = []
var nest_found: = false
var nests_done: = 0
var allied: = {}
var generation: = 1
var gorgon: = false
var brain: = 0
var _busy: = 0.0
var _session_left: = 0.0
var _shop_timer: = 0.0
var _nest_timer: = 0.0
var _court_timer: = 0.0
var _t4_s: = 0.0
var _ctx: = DictGameContext.new()


var arrivals: = {}
var gates: = {}
var awakening_s: = -1.0
var income_by_source: = {}
var dna_by_source: = {}
var offline_ratios: Array = []
var bought: = {}
var log_lines: PackedStringArray = []
var timeline: Array = []
var _next_mark: = 0.0





func _init(p_calibration: Dictionary = {}, overrides: Dictionary = {}) -> void :
	calibration = p_calibration if not p_calibration.is_empty() else load_calibration()
	start = calibration.get("start", {})
	phase = (ContentDB.get_def(&"PhaseDef", PHASE_ID) as CreaturePhaseDef).duplicate()
	for field in overrides.get("phase", {}):
		phase.set(field, overrides.phase[field])
	brain_levels.assign(overrides.get("brain", CreaturePhase.BRAIN_LEVELS))
	for t in ContentDB.for_phase(&"TierDef", PHASE_ID):
		if t is CreatureTierDef:
			tiers.append(t)
	tiers.sort_custom( func(a: TierDef, b: TierDef) -> bool: return a.index < b.index)
	var up_overrides: Dictionary = overrides.get("upgrades", {})
	for original: UpgradeDef in ContentDB.for_phase(&"UpgradeDef", PHASE_ID):
		var u: = original
		if up_overrides.has(String(u.id)):
			u = original.duplicate(true)
			for field in up_overrides[String(u.id)]:
				var value: Variant = up_overrides[String(u.id)][field]
				if field == "effects":

					for e in u.effects:
						if e is StatModifierEffect and (value as Dictionary).has(String((e as StatModifierEffect).stat)):
							(e as StatModifierEffect).value = float(value[String((e as StatModifierEffect).stat)])
				else:
					u.set(field, value)
		if u.cost_resource == &"biomass":
			upgrades.append(u)
		elif u.cost_resource == &"dna":
			dna_upgrades.append(u)
	for p: PartDef in ContentDB.for_phase(&"PartDef", PHASE_ID):
		parts.append(p)
	for s: StatDef in ContentDB.get_all(&"StatDef"):
		stats.set_base(s.id, s.base_value)


static func load_calibration(path: String = CALIBRATION_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}






func stat(id: StringName, extra_pct: = 0.0) -> float:
	if extra_pct == 0.0 and _stat_cache.has(id):
		return _stat_cache[id]
	var v: = _stat(id, extra_pct)
	if extra_pct == 0.0:
		_stat_cache[id] = v
	return v


var _stat_cache: = {}


func _stat(id: StringName, extra_pct: float) -> float:
	var land: = _land_mods(id)
	var carried: Dictionary = (start.get("stats", {}) as Dictionary).get(String(id), {})
	if carried.is_empty():
		return (stats.get_base(id) + land.x) * (1.0 + land.y + extra_pct) * land.z
	return (float(carried.flat) + land.x) * (1.0 + float(carried.pct) + land.y + extra_pct) * float(carried.mult) * land.z



func _land_mods(id: StringName) -> Vector3:
	var out: = Vector3(0.0, 0.0, 1.0)
	for source in stats._sources:
		for m: Dictionary in stats._sources[source]:
			if m.get("stat", &"") != id:
				continue
			match int(m.get("op", StatModifierEffect.Op.ADD_PCT)):
				StatModifierEffect.Op.FLAT:
					out.x += float(m.value)
				StatModifierEffect.Op.MULT:
					out.z *= float(m.value)
				_:
					out.y += float(m.value)
	return out



func ratio(id: StringName) -> float:
	var carried: Dictionary = (start.get("stats", {}) as Dictionary).get(String(id), {})
	var v0: = float(carried.get("value", stats.get_base(id)))
	return stat(id) / v0 if absf(v0) > 1e-12 else 1.0


func _apply_upgrade(u: UpgradeDef) -> void :
	var mods: Array = []
	for effect in u.effects:
		if effect is StatModifierEffect:
			mods.append_array(effect.get_stat_modifiers(int(levels.get(u.id, 0))))
	stats.set_source(StringName("upgrade:" + String(u.id)), mods)
	_stat_cache.clear()


func _apply_brain() -> void :
	stats.set_source(&"brain", [{"stat": &"dna_gain_mult", "op": StatModifierEffect.Op.ADD_PCT, 
		"value": 0.05 * brain}] if brain > 0 else [])
	_stat_cache.clear()






func calibrated(section: String, key: String, at_mass: float, for_diet: String = "") -> float:
	var fit: = _fit(section, key, for_diet if for_diet != "" else diet)
	return fit.x * pow(maxf(at_mass, 0.001), fit.y)


var _fits: = {}


func _fit(section: String, key: String, for_diet: String) -> Vector2:
	var cache_key: = "%s/%s/%s" % [section, key, for_diet]
	if _fits.has(cache_key):
		return _fits[cache_key]
	var rows: Array = (calibration.get("diets", {}) as Dictionary).get(for_diet, [])
	var xs: Array[float] = []
	var ys: Array[float] = []
	var zeros: = 0
	for r: Dictionary in rows:
		var v: = float((r.get(section, {}) as Dictionary).get(key, 0.0))
		if v > 0.0:
			xs.append(log(float(r.mass)))
			ys.append(log(v))
		else:
			zeros += 1
	var fit: = Vector2.ZERO
	if xs.size() >= 2:


		var slopes: Array[float] = []
		for i in xs.size():
			for j in range(i + 1, xs.size()):
				if absf(xs[j] - xs[i]) > 1e-06:
					slopes.append((ys[j] - ys[i]) / (xs[j] - xs[i]))
		slopes.sort()
		var slope: = slopes[slopes.size() / 2] if not slopes.is_empty() else 1.0
		var intercepts: Array[float] = []
		for i in xs.size():
			intercepts.append(ys[i] - slope * xs[i])
		intercepts.sort()


		var share: = float(xs.size()) / float(xs.size() + zeros)
		fit = Vector2(exp(intercepts[intercepts.size() / 2]) * share, slope)
	elif xs.size() == 1:
		fit = Vector2(exp(ys[0]) / maxf(exp(xs[0]), 1e-09) * float(xs.size()) / float(xs.size() + zeros), 1.0)
	_fits[cache_key] = fit
	return fit






func rates(offline: = false, at_mass: float = -1.0) -> Dictionary:
	var m: = mass if at_mass < 0.0 else at_mass
	var out: = {}
	var cell_key: = "cell_rate_offline" if offline else "cell_rate_online"
	out["cells"] = float(start.get(cell_key, 0.0)) * phase.metabolism_scale(m, mass0) * ratio(&"cell_metabolism_mult")
	var night: = NIGHT_SHARE * NIGHT_FORAGE_LOSS * clampf(stat(&"night_slowdown") / 0.15, 0.0, 1.0)
	var forage: = calibrated("biomass_per_s", "forage_auto", m) * _forage_ratio() * (1.0 - night)
	if offline:
		var eff: = clampf(stat(&"auto_offline_eff"), 0.0, 1.0)
		var habits: = clampf(stat(&"instinct_habits"), 0.0, 1.0)
		var person: = attention * active_factor + (1.0 - attention)
		out["forage"] = forage * eff * (1.0 + maxf(person - 1.0, 0.0) * habits)
	else:
		var person: = attention * active_factor + (1.0 - attention)
		out["forage"] = forage * person * _pack_meals() * (0.0 if _busy > 0.0 else 1.0)
	out["algae"] = generators(m)
	var home: float = brood_count() - (0.0 if offline else _pack_out())
	out["brood"] = brood_each(m) * home
	out["allies"] = ally_rate(m)
	if not offline:
		var steady: = 0.0
		for k in out:
			steady += float(out[k])
		out["heartbeat"] = clicks * attention * (stat(&"click_power") + stat(&"click_share") * steady)
	return out




func generators(at_mass: float) -> float:
	var total: = 0.0
	var gens: Dictionary = start.get("generators", {})
	for id in gens:
		var g: Dictionary = gens[id]
		var r: = float(g.rate) * pow(at_mass / maxf(mass0, 1e-06), float(g.size_exponent))
		total += r * (float(start.get("daylight_avg", 0.73)) if bool(g.needs_light) else 1.0)
	return total


func steady(at_mass: float = -1.0) -> float:
	var total: = 0.0
	var r: = rates(false, at_mass)
	for k in r:
		total += float(r[k])
	return total


func _forage_ratio() -> float:
	var r: = ratio(&"biomass_gain_mult") * pow(ratio(&"move_speed"), SPEED_ELASTICITY)\
	* pow(ratio(&"pickup_radius"), REACH_ELASTICITY) * pow(ratio(&"food_spawn_rate"), SPAWN_ELASTICITY)
	match diet:
		"herbivore":
			r *= ratio(&"plant_mult")
		"carnivore":
			r *= ratio(&"meat_mult") * pow(ratio(&"weapon_damage_mult"), BITE_ELASTICITY)
		_:
			r *= sqrt(ratio(&"plant_mult") * ratio(&"meat_mult"))
	return r



func _pack_meals() -> float:
	return stat(&"biomass_gain_mult", phase.pack_meal_bonus * _pack_out()) / maxf(stat(&"biomass_gain_mult"), 1e-09)


func _pack_out() -> float:
	if not nest_found:
		return 0.0
	return pack_out_share * mini(pack_size(), brood_count())


func brood_count() -> int:
	return int(start.get("kin", 4)) + young if nest_found else 0


func brood_cap() -> int:
	return int(stat(&"helper_cap") + stat(&"brood_cap_bonus"))


func brood_each(at_mass: float) -> float:
	var symbiosis: = ColonyMath.symbiosis_factor(stat(&"symbiosis_share"), stat(&"biomass_gain_mult"))
	return phase.brood_rate_at(at_mass) * stat(&"brood_rate_mult") * symbiosis


func pack_size() -> int:
	return 1 + brain


func ally_rate(at_mass: float) -> float:
	var total: = 0.0
	for species in allied:
		var n: = int(allied[species])
		total += phase.ally_rate_at(at_mass, n >= NestSites.NESTS_FOR_FATE) * n
	return total



func dna_rates() -> Dictionary:
	var person: = attention * active_factor + (1.0 - attention)
	var gain: = ratio(&"dna_gain_mult") * dna_factor
	var out: = {"seed": calibrated("dna_per_s", "seed", mass) * person * gain, 
		"hunt": calibrated("dna_per_s", "hunt", mass) * person * gain, "events": 0.0}
	for ev: Dictionary in [BEETLE, ROGUE, EPIC]:
		if tier >= int(ev.tier):
			var share: Vector2 = ev.share
			var got: = attention * share.x + (1.0 - attention) * share.y
			out.events = float(out.events) + float(ev.dna) * tier * stat(&"dna_gain_mult") * dna_factor * got / float(ev.every)
	return out


func dna_rate() -> float:
	var total: = 0.0
	var r: = dna_rates()
	for k in r:
		total += float(r[k])
	return total




func run() -> Dictionary:
	mass0 = float(start.get("mass0", phase.mass_start_g))
	mass = mass0
	biomass = start_biomass
	dna = float(start.get("dna", 0.0))
	_session_left = session_minutes * 60.0
	_apply_brain()
	_update_tier()
	while play_s < max_play_hours * 3600.0 and awakening_s < 0.0:
		_step(STEP)
		_session_left -= STEP
		if _session_left <= 0.0 and break_hours > 0.0:
			_go_offline(break_hours * 3600.0)
			_session_left = session_minutes * 60.0
	return report()


func _step(dt: float) -> void :
	play_s += dt
	var r: = rates(false)
	for k in r:
		var amount: = float(r[k]) * dt
		biomass += amount
		income_by_source[k] = float(income_by_source.get(k, 0.0)) + amount
	var found: = dna_rates()
	for k in found:
		_earn_dna(float(found[k]) * dt, k)
	_busy = maxf(_busy - dt, 0.0)
	_hatch(dt)
	if tier >= 4:
		_t4_s += dt
	_doings(dt)
	_shop_timer -= dt
	if _shop_timer <= 0.0:
		_shop_timer = SHOP_INTERVAL
		_shop()
	_check_awakening()
	if play_s >= _next_mark:
		_next_mark += 900.0
		timeline.append([play_s / 60.0, mass, tier, brain, steady()])


func _earn_dna(amount: float, source: String) -> void :
	if amount <= 0.0:
		return
	dna += amount
	dna_land += amount
	dna_by_source[source] = float(dna_by_source.get(source, 0.0)) + amount
	var level: = 0
	for need in brain_levels:
		if dna_land >= need:
			level += 1
	if level != brain:
		brain = level
		_apply_brain()


func _hatch(dt: float) -> void :
	for i in range(eggs.size() - 1, -1, -1):
		eggs[i] -= dt
		if eggs[i] <= 0.0:
			eggs.remove_at(i)
			young += 1



func _doings(dt: float) -> void :
	if not nest_found:
		return
	_nest_timer -= dt
	_court_timer -= dt
	var fates_needed: = 2 * NestSites.NESTS_FOR_FATE
	if _nest_timer <= 0.0 and nests_done < fates_needed and _busy <= 0.0:
		_nest_timer = nest_interval * 60.0
		var species: = nests_done / NestSites.NESTS_FOR_FATE
		nests_done += 1
		_busy = nest_minutes * 60.0
		var whole: = nests_done % NestSites.NESTS_FOR_FATE == 0
		if social:
			allied[species] = int(allied.get(species, 0)) + 1
			_earn_dna(NestSites.ALLY_DNA * tier * stat(&"dna_gain_mult"), "alliance")
			if whole:
				_earn_dna(NestSites.SPECIES_ALLIED_DNA * tier * stat(&"dna_gain_mult"), "alliance")
		else:
			_earn_dna(NestSites.RAID_DNA * tier * stat(&"dna_gain_mult"), "raid")
			if whole:
				_earn_dna(NestSites.EXTINCT_DNA * tier * stat(&"dna_gain_mult"), "extinction")
		if whole and not gates.has("fate_%d" % (nests_done / NestSites.NESTS_FOR_FATE)):
			gates["fate_%d" % (nests_done / NestSites.NESTS_FOR_FATE)] = play_s
	if _court_timer <= 0.0 and _busy <= 0.0:
		_court_timer = courtship_minutes * 60.0
		_busy = 60.0
		generation += 1
		_earn_dna(CreaturePhase.GENERATION_DNA_PER_KIN * int(start.get("kin", 4)) * stat(&"dna_gain_mult"), "generation")
	if tier >= 4 and not gorgon and _t4_s >= gorgon_minutes * 60.0:
		gorgon = true
		gates["gorgon"] = play_s


func _go_offline(seconds: float) -> void :
	var cap: = stat(&"offline_cap_hours") * 3600.0
	var elapsed: = minf(seconds, cap)
	var off: = rates(true)
	var total: = 0.0
	for k in off:
		total += float(off[k])
	var busy: = _busy
	_busy = 0.0
	offline_ratios.append(total / maxf(steady(), 1e-09))
	_busy = busy
	biomass += total * elapsed
	income_by_source["offline"] = float(income_by_source.get("offline", 0.0)) + total * elapsed
	offline_s += seconds
	_hatch(seconds)


func _update_tier() -> void :
	var best: = 1
	for t: CreatureTierDef in tiers:
		if t.size_gate <= mass * 1.0001:
			best = maxi(best, t.index)
	if best != tier or arrivals.is_empty():
		if not arrivals.has(best):
			arrivals[best] = play_s
		tier = best
	if tier >= 2 and not nest_found:
		nest_found = true
		_nest_timer = 0.0
		_court_timer = courtship_minutes * 60.0




func _shop() -> void :
	for i in 40:
		var best: = _best_buy()
		if best.is_empty() or float(best.cost) > biomass:
			break
		biomass -= float(best.cost)
		_buy(best)
	_shop_dna()



func _best_buy() -> Dictionary:
	var income: = steady()
	var best: = {}

	var grow_cost: = phase.grow_cost(growth) * stat(&"grow_cost_mult")
	var gain: = steady(phase.mass_at(mass0, growth + 1)) - income
	best = _better(best, {"kind": "grow", "id": &"grow", "cost": grow_cost, "payback": grow_cost / maxf(gain, 1e-09)})

	if nest_found and young + eggs.size() < brood_cap():
		var egg: = phase.egg_cost(mass, young + eggs.size())
		best = _better(best, {"kind": "egg", "id": &"egg", "cost": egg, 
			"payback": egg / maxf(brood_each(mass), 1e-09) * EGG_PAYBACK_SLACK})
	_ctx_update()
	for u in upgrades:
		var level: = int(levels.get(u.id, 0))
		if u.is_maxed(level):
			continue
		if u.reveal_when != null and not u.reveal_when.is_met(_ctx):
			continue
		if u.unlock_when != null and not u.unlock_when.is_met(_ctx):
			continue
		var cost: = u.cost_for(level)
		levels[u.id] = level + 1
		_apply_upgrade(u)
		var with: = steady()

		var saves: = 0.0
		if u.id == &"dense_bones":
			saves = 0.03 * income * 0.7
		levels[u.id] = level
		_apply_upgrade(u)
		var up_gain: = with - income + saves
		if up_gain > income * 0.0001:
			best = _better(best, {"kind": "upgrade", "id": u.id, "cost": cost, "payback": cost / up_gain})
		elif cost <= UTILITY_SECONDS * income:
			best = _better(best, {"kind": "upgrade", "id": u.id, "cost": cost, "payback": MAX_PAYBACK * 0.9})

	if not best.is_empty() and float(best.payback) > MAX_PAYBACK:
		return {"kind": "grow", "id": &"grow", "cost": grow_cost, "payback": MAX_PAYBACK}
	return best


static func _better(best: Dictionary, option: Dictionary) -> Dictionary:
	return option if best.is_empty() or float(option.payback) < float(best.payback) else best


func _buy(option: Dictionary) -> void :
	bought[option.id] = int(bought.get(option.id, 0)) + 1
	match String(option.kind):
		"grow":
			growth += 1
			mass = phase.mass_at(mass0, growth)
			_update_tier()
		"egg":
			eggs.append(phase.hatch_seconds * stat(&"hatch_time_mult"))
		"upgrade":
			var u: UpgradeDef
			for x in upgrades:
				if x.id == option.id:
					u = x
			levels[u.id] = int(levels.get(u.id, 0)) + 1
			_apply_upgrade(u)



func _shop_dna() -> void :
	_ctx_update()
	for i in 20:
		var cheapest: = {}
		for u in dna_upgrades:
			var level: = int(levels.get(u.id, 0))
			if u.is_maxed(level) or (u.reveal_when != null and not u.reveal_when.is_met(_ctx)):
				continue
			var cost: = u.cost_for(level)
			if cheapest.is_empty() or cost < float(cheapest.cost):
				cheapest = {"kind": "upgrade", "id": u.id, "cost": cost, "def": u}
		for p in parts:
			var level: = int(part_levels.get(p.id, 0))
			if level >= 5 or not _part_for_this_diet(p):
				continue
			var cost: = p.unlock_cost if level == 0 else p.level_cost(level)
			if cheapest.is_empty() or cost < float(cheapest.cost):
				cheapest = {"kind": "part", "id": p.id, "cost": cost}
		if cheapest.is_empty() or float(cheapest.cost) > dna:
			return
		dna -= float(cheapest.cost)
		if cheapest.kind == "part":
			part_levels[cheapest.id] = int(part_levels.get(cheapest.id, 0)) + 1
		else:
			var u: UpgradeDef = cheapest.def
			levels[u.id] = int(levels.get(u.id, 0)) + 1
			_apply_upgrade(u)




func dna_sink() -> float:
	var total: = 0.0
	for p in parts:
		if not _part_for_this_diet(p):
			continue
		total += p.unlock_cost
		for level in range(1, 5):
			total += p.level_cost(level)
	for u in dna_upgrades:
		if u.max_level > 0 and _for_this_diet(u):
			total += u.cost_for(0, u.max_level)
	return total




func _part_for_this_diet(p: PartDef) -> bool:
	match diet:
		"carnivore":
			if p.diet_tag != &"" and p.diet_tag != &"meat":
				return false
		"herbivore":
			if p.diet_tag != &"" and p.diet_tag != &"plant":
				return false
	var conditions: Array = (p.find_when as AllOf).conditions if p.find_when is AllOf else [p.find_when]
	for c in conditions:
		if c is FlagSet and String((c as FlagSet).flag).begins_with("diet:") and (c as FlagSet).flag != StringName("diet:%s" % diet):
			return false
	return true



func _for_this_diet(u: UpgradeDef) -> bool:
	var flag: = u.reveal_when as FlagSet
	return flag == null or not String(flag.flag).begins_with("diet:") or flag.flag == StringName("diet:%s" % diet)


func _ctx_update() -> void :
	_ctx.phase_values = {&"size": mass, &"tier": float(tier), &"brain_level": float(brain)}
	_ctx.flags = {&"creature:nest_found": nest_found, StringName("diet:%s" % diet): true}
	_ctx.upgrade_levels = levels.duplicate()


func _check_awakening() -> void :
	var needed: = 50000.0
	for c in phase.exit_requirements:
		if c is PhaseValueAtLeast and (c as PhaseValueAtLeast).key == &"size":
			needed = (c as PhaseValueAtLeast).amount
	if mass >= needed and not gates.has("mass"):
		gates["mass"] = play_s
	if brain >= 5 and not gates.has("brain"):
		gates["brain"] = play_s
	if mini(pack_size(), brood_count()) >= 5 and not gates.has("pack"):
		gates["pack"] = play_s
	if gates.has("mass") and gates.has("brain") and gates.has("pack") and gates.has("fate_2") and gorgon:
		awakening_s = play_s


func report() -> Dictionary:
	var total: = 0.0
	for k in income_by_source:
		total += float(income_by_source[k])
	var shares: = {}
	for k in income_by_source:
		shares[k] = float(income_by_source[k]) / maxf(total, 1.0)
	return {"awakening_s": awakening_s, "arrivals": arrivals, "gates": gates, "shares": shares, 
		"income": income_by_source, "dna_by_source": dna_by_source, "dna_land": dna_land, "dna_sink": dna_sink(), 
		"dna_share": dna_land / maxf(dna_sink(), 1.0), "offline_ratio": offline_ratios[0] if not offline_ratios.is_empty() else -1.0, 
		"mass": mass, "brain": brain, "young": young, "bought": bought, "play_s": play_s, "offline_s": offline_s, 
		"timeline": timeline}





const SESSIONS: = [35.0, 50.0, 65.0]


static func averaged(diet_id: String, is_social: bool, cal: Dictionary = {}, overrides: Dictionary = {}) -> Dictionary:
	var runs: Array = []
	var awakening: = 0.0
	var arrivals: = {}
	for minutes: float in SESSIONS:
		var sim: = CreaturePacingSim.new(cal, overrides)
		sim.diet = diet_id
		sim.social = is_social
		sim.session_minutes = minutes
		var r: = sim.run()
		runs.append(r)
		awakening += float(r.awakening_s) if float(r.awakening_s) >= 0.0 else sim.max_play_hours * 3600.0
		for t in r.arrivals:
			arrivals[t] = float(arrivals.get(t, 0.0)) + float(r.arrivals[t]) / SESSIONS.size()
	return {"awakening_s": awakening / SESSIONS.size(), "arrivals": arrivals, "runs": runs}




static func describe(r: Dictionary, title: String) -> String:
	var lines: = PackedStringArray()
	var minutes: = func(s: Variant) -> String: return "%.0f" % (float(s) / 60.0) if float(s) >= 0.0 else "—"
	lines.append("== %s: Awakening at %s min of play (%s h away)" % [title, minutes.call(r.awakening_s), 
		"%.1f" % (float(r.offline_s) / 3600.0)])
	var arrivals: = PackedStringArray()
	for t in r.arrivals:
		arrivals.append("T%d %s" % [t, minutes.call(r.arrivals[t])])
	lines.append("   tiers: " + ", ".join(arrivals))
	var gates: = PackedStringArray()
	for g in r.gates:
		gates.append("%s %s" % [g, minutes.call(r.gates[g])])
	lines.append("   gates: " + ", ".join(gates))
	var shares: = PackedStringArray()
	for k in r.shares:
		shares.append("%s %d%%" % [k, roundi(float(r.shares[k]) * 100.0)])
	lines.append("   income: " + ", ".join(shares))
	var dna: = PackedStringArray()
	for k in r.dna_by_source:
		dna.append("%s %.0f" % [k, float(r.dna_by_source[k])])
	lines.append("   DNA on land %.0f (%d%% of the %.0f sink): %s" % [float(r.dna_land), roundi(float(r.dna_share) * 100.0), 
		float(r.dna_sink), ", ".join(dna)])
	var marks: = PackedStringArray()
	for m: Array in r.get("timeline", []):
		marks.append("%d′ %s T%d B%d %s/s" % [roundi(float(m[0])), NumberFormatter.format_mass(float(m[1])), int(m[2]), int(m[3]), 
			NumberFormatter.format(float(m[4]))])
	lines.append("   timeline: " + ", ".join(marks))
	lines.append("   end: %.1f kg, Brain %d, %d young, first break pays %.2f× the active rate; bought %s" % [
		float(r.mass) / 1000.0, int(r.brain), int(r.young), float(r.offline_ratio), str(r.bought)])
	return "\n".join(lines)
