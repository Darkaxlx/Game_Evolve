extends Node



const OUT: = "res://tools/balance/land_calibration.json"
const SETTLE_SECONDS: = 15.0

const MASSES: = [25.0, 120.0, 300.0, 1500.0, 4000.0, 15000.0, 32000.0, 48000.0]


const START_STATS: Array[StringName] = [&"biomass_gain_mult", &"helper_cap", &"symbiosis_share", &"auto_offline_eff", 
	&"offline_cap_hours", &"click_power", &"click_share", &"dna_gain_mult", &"cell_metabolism_mult", &"brood_cap_bonus", 
	&"brood_rate_mult", &"hatch_time_mult", &"plant_mult", &"meat_mult", &"max_hp_mult", &"weapon_damage_mult", &"grow_cost_mult", 
	&"move_speed", &"pickup_radius", &"food_spawn_rate", &"hp_regen_pct", &"instinct_habits", &"night_sight", &"night_slowdown"]
const MOUTHS: = {"carnivore": [&"fanged_jaw"], "herbivore": [&"grinding_beak"], "omnivore": [&"fanged_jaw", &"grinding_beak"]}

var _seconds: = 120.0
var _masses: Array[float] = []
var _diets: Array[String] = ["carnivore", "herbivore", "omnivore"]
var _phase: CreaturePhase
var _sample: Dictionary
var _measuring: = false

var _start_only: = false



var _cells: = 0.0


func _ready() -> void :
	_masses.assign(MASSES)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seconds="):
			_seconds = arg.trim_prefix("--seconds=").to_float()
		elif arg.begins_with("--masses="):
			_masses.clear()
			for m in arg.trim_prefix("--masses=").split(","):
				_masses.append(m.to_float())
		elif arg.begins_with("--diets="):
			_diets.clear()
			for d in arg.trim_prefix("--diets=").split(","):
				_diets.append(d)
		elif arg == "--start-only":
			_start_only = true
		elif arg.begins_with("--cells="):
			_cells = arg.trim_prefix("--cells=").to_float()
	if SaveManager.profile.is_empty():
		push_error("calibrate_land: pass -- --profile=calibrate_land (it never runs on the real save)")
		get_tree().quit(1)
		return
	if not FileAccess.file_exists(_emerged_path()):
		push_error("calibrate_land: copy an emerged save to %s first" % _emerged_path())
		get_tree().quit(1)
		return
	_run.call_deferred()


func _emerged_path() -> String:
	return SaveManager.save_path().get_base_dir().path_join("emerged.json")


func _run() -> void :
	var start: Dictionary = await _start_state()
	if start.is_empty():
		return
	print("start: %s" % JSON.stringify(start))
	if _start_only:
		var existing: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT)) if FileAccess.file_exists(OUT) else {}
		var data: Dictionary = existing if existing is Dictionary else {}
		data["start"] = start
		var w: = FileAccess.open(OUT, FileAccess.WRITE)
		w.store_string(JSON.stringify(data, "\t", true))
		w.close()
		print("calibrate_land: updated the start in ", OUT)
		get_tree().quit()
		return
	var results: = {}
	for diet in _diets:
		results[diet] = []
		for mass in _masses:
			var r: Dictionary = await _measure(mass, diet)
			if r.is_empty():
				return
			(results[diet] as Array).append(r)
			print("%s %s g: %s" % [diet, mass, JSON.stringify(r)])

	var earlier: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT)) if FileAccess.file_exists(OUT) else {}
	if earlier is Dictionary:
		var kept: Dictionary = (earlier as Dictionary).get("diets", {})
		for diet in kept:
			if not results.has(diet):
				results[diet] = kept[diet]
	var out: = {"generated_at": Time.get_datetime_string_from_system(), "seconds": _seconds, "start": start, "diets": results}
	var f: = FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "\t", true))
	f.close()
	print("calibrate_land: wrote ", OUT)
	get_tree().quit()





func _start_state() -> Dictionary:
	await _fresh_world()
	if _phase == null:
		return {}
	var phase: = _phase
	var figures: Dictionary = phase._figures()
	var stats: = {}
	for id in START_STATS:
		stats[String(id)] = _decompose(id)
	var upgrades: = {}
	for u: UpgradeDef in ContentDB.get_all(&"UpgradeDef"):
		if Upgrades.get_level(u.id) > 0:
			upgrades[String(u.id)] = Upgrades.get_level(u.id)



	var generators: = {}
	for part: PartDef in ContentDB.active(&"PartDef"):
		for effect in part.effects:
			if effect is GeneratorEffect and (effect as GeneratorEffect).resource == &"biomass":
				var r: = float(Evolution.generator_rates(part, effect).get(&"biomass", 0.0))
				if r > 0.0:
					generators[String(part.id)] = {"rate": r, "size_exponent": (effect as GeneratorEffect).size_exponent, 
						"needs_light": (effect as GeneratorEffect).needs_light}
	return {"generators": generators, "figures": figures, "mass0": phase.mass0, "reserve_bonus": phase.reserve_bonus, "kin": phase.kin_count(), 
		"biomass": Economy.get_amount(&"biomass"), "dna": Economy.get_amount(&"dna"), "stats": stats, "upgrades": upgrades, 
		"cell_rate_online": phase.cell_rate(false), "cell_rate_offline": phase.cell_rate(true), 
		"daylight_avg": GameState.get_phase_value(&"daylight_avg")}





static func _decompose(id: StringName) -> Dictionary:
	var v0: = Stats.get_value(id)
	Stats.set_source(&"calibrate:probe", [{"stat": id, "op": StatModifierEffect.Op.ADD_PCT, "value": 1.0}])
	var v1: = Stats.get_value(id)
	Stats.set_source(&"calibrate:probe", [{"stat": id, "op": StatModifierEffect.Op.FLAT, "value": 1.0}])
	var v2: = Stats.get_value(id)
	Stats.remove_source(&"calibrate:probe")
	if absf(v0) < 1e-12:

		return {"value": 0.0, "flat": 0.0, "pct": 0.0, "mult": v2, "scale": v2}

	var r: = v1 / v0
	var pct: = (2.0 - r) / (r - 1.0) if absf(r - 1.0) > 1e-09 else 0.0
	var scale: = v2 - v0
	return {"value": v0, "flat": v0 / scale if absf(scale) > 1e-12 else 0.0, "pct": pct, 
		"mult": scale / (1.0 + pct) if absf(1.0 + pct) > 1e-12 else 1.0, "scale": scale}



func _measure(mass: float, diet: String) -> Dictionary:
	await _fresh_world()
	if _phase == null:
		return {}
	var phase: = _phase
	phase.debug_command(PackedStringArray(["time", "noon"]))
	phase.debug_command(PackedStringArray(["mass", str(mass)]))
	_set_mouths(MOUTHS[diet])
	await _advance(1.0)
	phase.control.auto_forced = true
	await _advance(SETTLE_SECONDS)
	_sample = {"biomass": {}, "dna": {}, "foods": {}, "engulfs": 0, "kills": 0, "damage_fraction": 0.0, 
		"downs": 0, "instinct_seconds": 0.0}
	_measuring = true
	var sim: = await _advance(_seconds)
	_measuring = false
	var foods: = {}
	for id in _sample.foods:
		foods[id] = float(_sample.foods[id]) / sim
	return {
		"mass": phase.mass, 
		"tier": int(GameState.get_phase_value(&"tier")), 
		"sim_seconds": sim, 
		"instinct_share": float(_sample.instinct_seconds) / sim, 
		"biomass_per_s": _per_second(_sample.biomass, sim), 
		"dna_per_s": _per_second(_sample.dna, sim), 
		"items_per_s": foods, 
		"engulfs_per_s": float(_sample.engulfs) / sim, 
		"kills_per_s": float(_sample.kills) / sim, 
		"damage_fraction_per_s": float(_sample.damage_fraction) / sim, 
		"downs_per_hour": float(_sample.downs) / sim * 3600.0, 
		"stats": {
			"biomass_gain_mult": Stats.get_value(&"biomass_gain_mult"), 
			"plant_mult": Stats.get_value(&"plant_mult"), 
			"meat_mult": Stats.get_value(&"meat_mult"), 
			"move_speed": Stats.get_value(&"move_speed"), 
			"pickup_radius": Stats.get_value(&"pickup_radius"), 
			"food_spawn_rate": Stats.get_value(&"food_spawn_rate"), 
			"dna_gain_mult": Stats.get_value(&"dna_gain_mult"), 
			"weapon_damage_mult": Stats.get_value(&"weapon_damage_mult"), 
			"max_hp_mult": Stats.get_value(&"max_hp_mult"), 
		}, 
		"diet": String(phase.diet), 
		"diet_mult": Diet.mult(phase.diet, phase.def.omnivore_mult, Evolution.mouth_tags()), 
	}



func _set_mouths(mouths: Array) -> void :
	var phase: = _phase
	for id: StringName in mouths:
		if not Evolution.loadout.is_unlocked(id):
			Evolution.grant(id)
	for key in phase.layouts:
		var parts: Array = phase.layouts[key].parts
		var template: Dictionary = {}
		for i in range(parts.size() - 1, -1, -1):
			var def: = ContentDB.get_def(&"PartDef", StringName(str(parts[i].part))) as PartDef
			if def != null and def.diet_tag != &"" and not def.is_internal():
				template = parts[i]
				parts.remove_at(i)
		if template.is_empty():
			continue
		for n in mouths.size():
			var entry: = template.duplicate(true)
			entry.part = mouths[n]
			if n > 0:

				entry.p = phase.design.snap((entry.p as Vector3) + Vector3(0.0, 0.25, -0.3))
			parts.append(entry)
	phase._apply_design()
	phase._refresh_diet()


func _fresh_world() -> void :
	for child in get_tree().root.get_children():
		if child.name == "CalibrationMain":
			child.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


	var bak: = SaveManager.save_path().get_basename() + ".bak"
	if FileAccess.file_exists(bak):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(bak))
	DirAccess.copy_absolute(ProjectSettings.globalize_path(_emerged_path()), ProjectSettings.globalize_path(SaveManager.save_path()))
	var main: Node = load("res://main.tscn").instantiate()
	main.name = "CalibrationMain"
	get_tree().root.add_child(main)
	await get_tree().process_frame
	SaveManager.autosave_enabled = false
	for n in get_tree().root.find_children("*", "BeginOverlay", true, false):
		(n as BeginOverlay).begin()
	await _advance(0.5)
	EventBus.phase_advance_requested.emit(&"creature")

	var waited_for: = 0.0
	_phase = null
	while _phase == null and waited_for < 30.0:
		waited_for += await _advance(0.25)
		for n in get_tree().root.find_children("*", "StageNotice", true, false):
			(n as StageNotice).accepted.emit()
			n.queue_free()
		_phase = get_tree().get_first_node_in_group(&"phase") as CreaturePhase
	if _phase == null:
		push_error("calibrate_land: the Creature stage didn't begin")
		get_tree().quit(1)
		return
	if _cells > 0.0:
		var stage: Dictionary = GameState.heritage_of(&"creature").get("stage", {})
		var carried: = float(stage.get("processes", 0.0)) + float(stage.get("colony", 0.0))
		if carried > 0.0:
			stage["processes"] = float(stage.get("processes", 0.0)) * _cells / carried
			stage["colony"] = float(stage.get("colony", 0.0)) * _cells / carried

	var waited: = 0.0
	while waited < 60.0:
		waited += await _advance(0.25)
		var cards: = get_tree().root.find_children("*", "InheritanceCard", true, false)
		if not cards.is_empty():
			(cards[0] as InheritanceCard).close()
			break
	await _advance(0.5)
	if not EventBus.resource_changed.is_connected(_on_resource_changed):
		EventBus.resource_changed.connect(_on_resource_changed)
		EventBus.food_eaten.connect(_on_food_eaten)
		EventBus.player_hurt.connect(_on_player_hurt)
	_phase.creature_field.engulfed.connect( func(_c: CreatureDef, _s: float, _a: Vector3) -> void :
		if _measuring:
			_sample.engulfs = int(_sample.engulfs) + 1)
	_phase.creature_field.killed.connect( func(_c: CreatureDef, _s: float, _a: Vector3) -> void :
		if _measuring:
			_sample.kills = int(_sample.kills) + 1)



func _advance(seconds: float) -> float:
	var sim: = 0.0
	var was_down: = false
	while sim < seconds:
		await get_tree().process_frame
		var dt: = TimeManager.sim_delta(get_tree().root.get_process_delta_time())
		sim += dt
		if _measuring and _phase != null and is_instance_valid(_phase):
			if _phase.instinct_driving():
				_sample.instinct_seconds = float(_sample.instinct_seconds) + dt
			var down: = _phase.is_downed()
			if down and not was_down:
				_sample.downs = int(_sample.downs) + 1
			was_down = down
	return sim


func _on_food_eaten(food_id: StringName, _amount: float) -> void :
	if _measuring:
		_sample.foods[String(food_id)] = int(_sample.foods.get(String(food_id), 0)) + 1


func _on_player_hurt(damage: float, _hp_fraction: float) -> void :
	if _measuring and _phase != null and _phase.player.max_hp > 0.0:
		_sample.damage_fraction = float(_sample.damage_fraction) + damage / _phase.player.max_hp


func _on_resource_changed(id: StringName, _amount: float, delta: float, source: StringName) -> void :
	if not _measuring or delta <= 0.0 or source == &"debug" or (id != &"biomass" and id != &"dna"):
		return
	var into: Dictionary = _sample.biomass if id == &"biomass" else _sample.dna
	into[String(source)] = float(into.get(String(source), 0.0)) + delta


static func _per_second(d: Dictionary, sim: float) -> Dictionary:
	var out: = {}
	for k in d:
		out[k] = float(d[k]) / sim
	return out
