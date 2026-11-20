extends Node



const OUT: = "res://tools/balance/forage_calibration.json"
const SETTLE_SECONDS: = 6.0

const GROWTH: = {1: 8, 2: 25, 3: 41, 4: 57, 5: 70, 6: 90, 7: 103}
const MOUTH: = {"carnivore": &"jaw", "herbivore": &"filter_mouth", "omnivore": &""}

var _seconds: = 180.0
var _tiers: Array[int] = [1, 2, 3, 4, 5, 6, 7]
var _diets: Array[String] = ["carnivore", "herbivore"]
var _phase: Node
var _sample: Dictionary
var _measuring: = false


func _ready() -> void :
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seconds="):
			_seconds = arg.trim_prefix("--seconds=").to_float()
		elif arg.begins_with("--tiers="):
			_tiers.clear()
			for t in arg.trim_prefix("--tiers=").split(","):
				_tiers.append(t.to_int())
		elif arg.begins_with("--diets="):
			_diets.clear()
			for d in arg.trim_prefix("--diets=").split(","):
				_diets.append(d)
	if SaveManager.profile.is_empty():
		push_error("calibrate_forage: pass -- --profile=calibrate (it never runs on the real save)")
		get_tree().quit(1)
		return
	_run.call_deferred()


func _run() -> void :
	var results: = {}
	for diet in _diets:
		for tier in _tiers:
			var r: Dictionary = await _measure(tier, diet)
			if not results.has(str(tier)):
				results[str(tier)] = {}
			results[str(tier)][diet] = r
			print("T%d %s: %s" % [tier, diet, JSON.stringify(r)])

	var old: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUT)) if FileAccess.file_exists(OUT) else null
	if old is Dictionary:
		var kept: Dictionary = (old as Dictionary).get("tiers", {})
		for t in kept:
			if not results.has(t):
				results[t] = {}
			for diet in kept[t]:
				if not (results[t] as Dictionary).has(diet):
					results[t][diet] = kept[t][diet]
	var out: = {"generated_at": Time.get_datetime_string_from_system(), "seconds": _seconds, "tiers": results}
	var f: = FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "\t", true))
	f.close()
	print("calibrate_forage: wrote ", OUT)
	get_tree().quit()



func _measure(tier: int, diet: String) -> Dictionary:
	await _fresh_world()
	var phase: = _phase
	var target: int = GROWTH[tier]
	while int(phase.get(&"growth_level")) < target:
		Economy.add(&"biomass", float(phase.call(&"grow_cost")), &"debug")
		phase.call(&"request_grow")
	phase.call(&"place_all_mass")
	Upgrades.load_data({"levels": _upgrade_levels(tier)})
	Evolution.load_data({})
	for part_id: StringName in _parts(tier, diet):
		Evolution.grant(part_id)
		Evolution.loadout.set_level(part_id, _part_level(tier))
	Evolution.apply()
	Unlocks.check_now()
	var control: Object = phase.get(&"control")
	control.set(&"auto_forced", true)
	await _advance(SETTLE_SECONDS)
	_sample = {"foods": {}, "engulfs": [], "kills": [], "damage_fraction": 0.0, "ruptures": 0, 
		"biomass": {}, "instinct_seconds": 0.0}
	_measuring = true
	var sim: = await _advance(_seconds)
	_measuring = false
	var player: Organism = phase.get(&"player")
	var foods: = {}
	for id in _sample.foods:
		foods[id] = float(_sample.foods[id]) / sim
	return {
		"growth_level": target, 
		"size": player.size, 
		"sim_seconds": sim, 
		"instinct_share": float(_sample.instinct_seconds) / sim, 
		"items_per_s": foods, 
		"engulfs_per_s": float(_sample.engulfs.size()) / sim, 
		"engulf_ratios": _sample.engulfs, 
		"kills_per_s": float(_sample.kills.size()) / sim, 
		"kill_ratios": _sample.kills, 
		"damage_fraction_per_s": float(_sample.damage_fraction) / sim, 
		"ruptures_per_hour": float(_sample.ruptures) / sim * 3600.0, 
		"biomass_per_s": _per_second(_sample.biomass, sim), 
		"stats": {
			"move_speed": Stats.get_value(&"move_speed"), 
			"pickup_radius": Stats.get_value(&"pickup_radius"), 
			"sense_radius": Stats.get_value(&"sense_radius"), 
			"food_spawn_rate": Stats.get_value(&"food_spawn_rate"), 
			"biomass_gain_mult": Stats.get_value(&"biomass_gain_mult"), 
			"plant_mult": Stats.get_value(&"plant_mult"), 
			"meat_mult": Stats.get_value(&"meat_mult"), 
			"prey_biomass_mult": Stats.get_value(&"prey_biomass_mult"), 
			"max_hp_mult": Stats.get_value(&"max_hp_mult"), 
		}, 
		"diet": String(Evolution.diet()), 
		"diet_mult": Diet.mult(Evolution.diet(), (phase.get(&"def") as MicroPhaseDef).omnivore_mult, Evolution.mouth_tags()), 
	}


func _fresh_world() -> void :
	if _phase != null:
		for child in get_tree().root.get_children():
			if child.name == "CalibrationMain":
				child.queue_free()
		await get_tree().process_frame

	for path in [SaveManager.save_path(), SaveManager.save_path().get_basename() + ".bak"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var main: Node = load("res://main.tscn").instantiate()
	main.name = "CalibrationMain"
	get_tree().root.add_child(main)
	await get_tree().process_frame
	SaveManager.autosave_enabled = false
	EventBus.game_started.emit()
	_phase = get_tree().get_first_node_in_group(&"phase")
	var field: Object = _phase.get(&"creature_field")
	field.connect(&"engulfed", _on_engulfed)
	field.connect(&"killed", _on_killed)
	if not EventBus.food_eaten.is_connected(_on_food_eaten):
		EventBus.food_eaten.connect(_on_food_eaten)
		EventBus.player_hurt.connect(_on_player_hurt)
		EventBus.player_ruptured.connect(_on_ruptured)
		EventBus.resource_changed.connect(_on_resource_changed)



func _advance(seconds: float) -> float:
	var sim: = 0.0
	while sim < seconds:
		await get_tree().process_frame
		var dt: = TimeManager.sim_delta(get_tree().root.get_process_delta_time())
		sim += dt
		if _measuring and _phase.call(&"instinct_driving"):
			_sample.instinct_seconds = float(_sample.instinct_seconds) + dt
	return sim


func _on_food_eaten(food_id: StringName, _amount: float) -> void :
	if _measuring:
		_sample.foods[String(food_id)] = int(_sample.foods.get(String(food_id), 0)) + 1


func _on_engulfed(creature: CreatureDef, size: float, _at: Vector3) -> void :
	if _measuring:
		_sample.engulfs.append([String(creature.id), size / maxf(_player_size(), 0.001)])


func _on_killed(creature: CreatureDef, size: float, _at: Vector3) -> void :
	if _measuring:
		_sample.kills.append([String(creature.id), size / maxf(_player_size(), 0.001)])


func _on_player_hurt(damage: float, _hp_fraction: float) -> void :
	var player: Organism = _phase.get(&"player")
	if _measuring and player.max_hp > 0.0:
		_sample.damage_fraction = float(_sample.damage_fraction) + damage / player.max_hp


func _on_ruptured(_lost: float) -> void :
	if _measuring:
		_sample.ruptures = int(_sample.ruptures) + 1


func _on_resource_changed(id: StringName, _amount: float, delta: float, source: StringName) -> void :
	if not _measuring or id != &"biomass" or delta <= 0.0 or source == &"debug":
		return
	_sample.biomass[String(source)] = float(_sample.biomass.get(String(source), 0.0)) + delta


func _player_size() -> float:
	var player: Organism = _phase.get(&"player")
	return player.size


static func _per_second(d: Dictionary, sim: float) -> Dictionary:
	var out: = {}
	for k in d:
		out[k] = float(d[k]) / sim
	return out




static func _parts(tier: int, diet: String) -> Array[StringName]:
	var out: Array[StringName] = []
	if tier >= 2:
		out.append(&"tail_fin" if tier >= 6 else &"flagellum")
		var jaw: = &"hinged_jaw" if tier >= 6 else &"jaw"
		if MOUTH[diet] != &"":
			out.append(jaw if MOUTH[diet] == &"jaw" else MOUTH[diet])
		else:
			out.append_array([jaw, &"filter_mouth"])
	if tier >= 3:
		out.append_array([&"cilia", &"mitochondria", &"chloroplast"])
	if tier >= 4:
		out.append_array([&"spike", &"eyespot", &"nucleus", &"toxin_gland"])
	if tier >= 6:
		out.append(&"pectoral_fin")
	if tier >= 7:
		out.append(&"lobe_fin")
	return out


static func _part_level(tier: int) -> int:
	return clampi(tier - 1, 1, 4)


static func _upgrade_levels(tier: int) -> Dictionary:
	var n: = tier * 4
	var levels: = {"metabolism": n * 2, "permeability": n, "cytoplasm_flow": n, "chemotaxis": n, 
		"membrane_thickness": n, "instinct_core": 1, "instinct_sense": mini(tier, 5), 
		"instinct_priority": mini(tier - 1, 3), "instinct_fear": mini(tier - 1, 3), 
		"instinct_hunger": mini(tier - 1, 3), "instinct_scavenger": 1 if tier >= 3 else 0}

	if tier >= 5:
		var k: = (tier - 4) * 3
		for id in ["muscle_tissue", "gut_lining", "nerve_cord", "skin_tissue"]:
			levels[id] = k
		levels["through_gut"] = tier - 4
	if tier >= 6:
		levels["gills"] = (tier - 5) * 3
	if tier >= 7:
		levels["air_sac"] = 1

	for sense: StringName in MicroPhase.SENSES:
		levels[String(sense)] = 1
	return levels
