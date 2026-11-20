@tool
extends McpTestSuite






const MICRO_PHASE: = preload("res://phases/micro/micro_phase.gd")


func suite_name() -> String:
	return "feedback6"


func test_absorb_caps_at_fifty_a_second_without_fatigue() -> void :
	for def: StatDef in ContentDB.get_all(&"StatDef"):
		if not Stats.block.has_stat(def.id):
			Stats.block.set_base(def.id, def.base_value)
	var phase: Node = MICRO_PHASE.new()
	var saved_economy: = Economy.save_data()
	var paid: = []
	for i in 60:
		paid.append(phase.call(&"absorb"))
	var counted: = paid.filter( func(a: float) -> bool: return a > 0.0)
	assert_eq(counted.size(), int(MICRO_PHASE.ABSORB_MAX_RATE), "50 count, the rest are ignored")
	assert_true(counted.all( func(a: float) -> bool: return is_equal_approx(a, counted[0])), 
		"every counted click pays the same: no fatigue")
	phase.call(&"refill_absorb", 0.1)
	assert_true(float(phase.call(&"absorb")) > 0.0, "the allowance refills over time")
	Economy.load_data(saved_economy)
	phase.free()


func test_upgrade_lines_stay_short_and_readable() -> void :
	var network: UpgradeDef = load("res://content/micro/upgrades/metabolic_network.tres")
	assert_eq(network.describe_change(0), "×1.00 → ×2.00", "one multiplier for all seven processes, said once")
	var pulse: UpgradeDef = load("res://content/micro/upgrades/pulse_synchrony.tres")
	assert_eq(pulse.describe_change(0), "+0% → +4%", "a share of income reads as a percentage")


func test_symbol_font_covers_every_character_the_game_writes() -> void :
	UiTheme.install_fallback_font()
	var font: Font = ThemeDB.fallback_font
	var missing: = {}
	for root in ["res://core", "res://phases", "res://ui", "res://content"]:
		_scan(root, font, missing)
	assert_true(missing.is_empty(), "no boxes on the web: missing %s" % ", ".join(missing.keys()))


func _scan(path: String, font: Font, missing: Dictionary) -> void :
	if path.ends_with(".gd") or path.ends_with(".tres"):
		var text: = FileAccess.get_file_as_string(path)
		for i in text.length():
			var c: = text.unicode_at(i)
			if c > 126 and not font.has_char(c):
				missing["%s (U+%04X, %s)" % [String.chr(c), c, path.get_file()]] = true
		return
	if DirAccess.dir_exists_absolute(path):
		for d in DirAccess.get_directories_at(path):
			_scan(path.path_join(d), font, missing)
		for f in DirAccess.get_files_at(path):
			_scan(path.path_join(f), font, missing)


func test_every_sound_exists_and_the_ambience_loops() -> void :
	var audio_script: = load("res://core/autoload/audio.gd")
	for id: String in audio_script.SOUNDS:
		assert_true(ResourceLoader.exists("res://audio/sfx/%s.wav" % id), "sound %s (run tools/gen_audio.gd)" % id)
	for file in ["ambient_micro", "ambient_micro_muffled", "ambient_creature"]:
		var stream: AudioStreamWAV = load("res://audio/music/%s.wav" % file)
		assert_true(stream != null, file)
		assert_true(stream.get_length() > 4.0 * audio_script.AMBIENT_OVERLAP, 
			"%s is long enough to hand over between passes" % file)

	var layout: AudioBusLayout = load(ProjectSettings.get_setting("audio/buses/default_bus_layout", "res://default_bus_layout.tres"))
	assert_true(layout != null, "a bus layout file")
	var names: = []
	for i in 3:
		names.append(str(layout.get("bus/%d/name" % i)))
	assert_true("Music" in names and "SFX" in names, "Music and SFX buses in the layout (%s)" % [names])



func test_steady_dna_income_makes_no_sound() -> void :
	var saved_economy: = Economy.save_data()
	var nucleus: = SteadyDna.new()
	OfflineProgress.register_source(nucleus)
	var heard: = {}

	var listen: = func(id: StringName, _amount: float, delta: float, source: StringName) -> void :
		if id == &"dna":
			heard[source] = Audio.dna_chimes(delta, source)
	Economy.wallet.changed.connect(listen)
	OfflineProgress._on_economy_tick(0.1)
	Economy.add(&"dna", 5.0, &"discovery")
	Economy.wallet.changed.disconnect(listen)
	OfflineProgress.unregister_source(nucleus)
	Economy.load_data(saved_economy)
	assert_eq(heard.get(&"gen:test_nucleus"), false, "a tick of steady DNA is silent")
	assert_eq(heard.get(&"discovery"), true, "a discovery's DNA chimes")


class SteadyDna:
	func get_income_source_id() -> StringName:
		return &"gen:test_nucleus"

	func get_offline_rates() -> Dictionary:
		return {&"dna": 1.0}

	func credits_online() -> bool:
		return true


func test_instinct_counts_only_forward_weapons() -> void :
	var weapons: = PlayerWeapons.new()
	var spike: PartDef = ContentDB.get_def(&"PartDef", &"spike")
	for local in [Vector2(0.0, 1.3), Vector2(1.3, 0.0), Vector2(0.0, -1.3)]:
		var tip: = PlayerWeapons.Tip.new()
		tip.part = spike
		tip.local = local
		weapons.tips.append(tip)
	var stat: = func(_id: StringName) -> float: return 1.0
	var all: = weapons.dps(stat, 10.0)
	var front: = weapons.dps(stat, 10.0, true)
	assert_true(front > 0.0 and is_equal_approx(front * 3.0, all), "one of three spikes faces forward (%f of %f)" % [front, all])


func test_instinct_wont_fight_spines_it_cant_beat() -> void :


	var brain: = InstinctBrain.new()
	var me: = Organism.new()
	me.hp = 100.0
	var spiny: = Organism.new()
	spiny.creature = ContentDB.get_def(&"CreatureDef", &"heliozoan")
	spiny.size = 10.0
	spiny.hp = 80.0
	assert_true(spiny.creature.thorns, "the Sun Animalcule is spiny")
	brain.weapon_dps = 0.0
	assert_false(brain.call(&"_can_beat", me, spiny), "no forward weapon, no fight")
	brain.weapon_dps = 10.0
	assert_false(brain.call(&"_can_beat", me, spiny), 
		"8 s to kill while its spines take half my membrane in ~5.6 s: not worth it")
	brain.weapon_dps = 40.0
	assert_true(brain.call(&"_can_beat", me, spiny), "2 s to kill: a fight worth taking")
	me.free()
	spiny.free()
