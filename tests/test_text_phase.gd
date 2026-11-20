@tool
extends McpTestSuite





const UPGRADES_SCRIPT: = preload("res://core/autoload/upgrades.gd")

var _saved: Dictionary


func suite_name() -> String:
	return "text_phase"


func _begin() -> void :

	for def: StatDef in ContentDB.get_all(&"StatDef"):
		if not Stats.block.has_stat(def.id):
			Stats.block.set_base(def.id, def.base_value)
	_saved = Upgrades.save_data()
	Upgrades.load_data({})


func _end() -> void :
	Upgrades.load_data(_saved)


func _def(id: StringName) -> UpgradeDef:
	return Upgrades.get_def(id)


func test_processes_earn_per_copy() -> void :
	_begin()
	var diffusion: = _def(&"diffusion")
	assert_eq(diffusion.category, &"process")
	assert_true(Upgrades.process_income(&"biomass") == 0.0, "nothing before the first copy")
	Upgrades.set_level(&"diffusion", 4)
	assert_true(is_equal_approx(Upgrades.process_income(&"biomass"), 0.4), "4 × 0.1/s (%f)" % Upgrades.process_income(&"biomass"))
	Upgrades.set_level(&"leaky_channels", 1)
	assert_true(is_equal_approx(Upgrades.process_income(&"biomass"), 0.8), "Leaky Channels doubles it")
	_end()


func test_processes_slow_down_while_away() -> void :
	_begin()
	Upgrades.set_level(&"ion_pump", 10)
	var online: = Upgrades.process_income(&"biomass")
	var source: RefCounted = UPGRADES_SCRIPT.ProcessSource.new()
	source.set(&"def", _def(&"ion_pump"))
	source.set(&"effect", _def(&"ion_pump").effects[0])
	source.set(&"upgrades", Upgrades)
	assert_eq(source.call(&"get_income_source_id"), &"process:ion_pump")
	var offline: = float((source.call(&"get_offline_rates") as Dictionary).get(&"biomass", 0.0))
	assert_true(is_equal_approx(float((source.call(&"get_online_rates") as Dictionary).get(&"biomass", 0.0)), online), 
		"online at the full rate")
	var eff: = Stats.get_value(&"process_offline_eff")
	assert_true(eff > 0.0 and eff < 1.0, "a share of the pace (%f)" % eff)
	assert_true(is_equal_approx(offline, online * eff), "offline = online × %f (%f vs %f)" % [eff, offline, online])
	_end()


func test_costs_climb_per_copy() -> void :
	var pump: = _def(&"ion_pump")
	assert_true(pump.max_level < 0, "as many copies as you like")
	assert_true(pump.cost_for(10) > pump.cost_for(0) * 3.0, "each copy costs more")


func test_absorb_value() -> void :
	_begin()
	assert_true(is_equal_approx(Stats.get_value(&"click_power"), 1.0), "1 Biomass to start")
	Upgrades.set_level(&"porous_membrane", 1)
	Upgrades.set_level(&"membrane_folds", 1)
	assert_true(is_equal_approx(Stats.get_value(&"click_power"), 4.0), "(1 + 1) × 2")
	Upgrades.set_level(&"rhythmic_pulse", 1)
	assert_true(is_equal_approx(Stats.get_value(&"click_share"), 0.08), "plus 8% of a second of income")
	for id: StringName in [&"microvilli", &"pulse_synchrony", &"contractile_pulse"]:
		Upgrades.set_level(id, 1)
	assert_true(is_equal_approx(Stats.get_value(&"click_share"), 0.2), 
		"a fifth of a second of income at most: worth clicking, never required (%f)" % Stats.get_value(&"click_share"))
	_end()


func test_senses_come_in_order() -> void :
	_begin()
	assert_true(Stats.get_value(&"vision") < 1.0, "blind at the start")
	for i in MicroPhase.SENSES.size():
		var def: = _def(MicroPhase.SENSES[i])
		assert_eq(def.category, &"sense")
		assert_eq(def.max_level, 1)
		if i > 0:

			var ctx: = DictGameContext.new()
			ctx.phase_values = {&"size": 1000.0, &"tier": 5.0}
			assert_false(def.reveal_when.is_met(ctx), "%s waits for %s" % [def.id, MicroPhase.SENSES[i - 1]])
			ctx.upgrade_levels = {MicroPhase.SENSES[i - 1]: 1}
			assert_true(def.reveal_when.is_met(ctx), "%s after %s" % [def.id, MicroPhase.SENSES[i - 1]])
		Upgrades.set_level(def.id, 1)
		assert_eq(VisionFilter.level(), float(i + 1), "sight %d" % (i + 1))
	_end()


func test_grow_and_adaptations_wait_for_sight() -> void :
	var ctx: = DictGameContext.new()
	ctx.lifetime = {&"biomass_earned": 100000.0}
	for id: StringName in [&"grow", &"panel_adaptations"]:
		var f: = ContentDB.get_def(&"FeatureDef", id) as FeatureDef
		assert_false(f.reveal_when.is_met(ctx), "%s waits in the dark" % id)
	ctx.upgrade_levels = {&"photoreceptors": 1}
	for id: StringName in [&"grow", &"panel_adaptations", &"panel_metabolism"]:
		var f: = ContentDB.get_def(&"FeatureDef", id) as FeatureDef
		assert_true(f.reveal_when.is_met(ctx), "%s with sight" % id)




func test_the_opening_types_in_before_absorb() -> void :
	var console: ProtoConsole = track(ProtoConsole.new())
	console.setup(true)
	assert_true(console.is_playing_intro(), "a new game plays the opening")
	assert_false(console.is_absorb_shown(), "the page starts blank")
	console.advance(5.0)
	assert_eq(console.shown_lines().size(), 0, "nothing types behind the title screen")
	console.begin()
	var t: = 0.0
	var third_started: = -1.0
	var third_done: = -1.0
	while not console.is_absorb_shown() and t < 120.0:
		console.advance(0.05)
		t += 0.05
		var lines: = console.shown_lines()
		if lines.size() >= 3:
			var full: = "> " + String(ProtoConsole.INTRO[2][0])
			if third_started < 0.0:
				third_started = t
			if third_done < 0.0 and lines[2] == full:
				third_done = t
	assert_true(console.is_absorb_shown(), "Absorb comes in at the end")
	assert_false(console.is_playing_intro(), "the opening is over")
	var expected: = PackedStringArray()
	for line: Array in ProtoConsole.INTRO:
		expected.append("> " + String(line[0]))
	assert_eq(console.shown_lines(), expected, "every line typed in full, in order")
	assert_true(third_done - third_started > 2.0, "a long line takes a few seconds to type (%.1f s)" % (third_done - third_started))
	assert_true(t > 15.0 and t < 45.0, "the opening lasts %.0f s" % t)



func test_the_opening_can_be_hurried() -> void :
	var console: ProtoConsole = track(ProtoConsole.new())
	console.setup(true)
	console.begin()
	var t: = 0.0
	while not console.is_absorb_shown() and t < 60.0:
		console.hurry()
		console.advance(0.5)
		t += 0.5
	assert_true(console.is_absorb_shown(), "Absorb after hurrying")
	assert_true(t <= ProtoConsole.INTRO.size() * 1.0 + ProtoConsole.START_DELAY, "hurried through in %.1f s" % t)



func test_a_returning_game_skips_the_opening() -> void :
	var console: ProtoConsole = track(ProtoConsole.new())
	console.setup(false)
	assert_false(console.is_playing_intro())
	assert_true(console.is_absorb_shown(), "Absorb is there from the start")




func test_first_sight_is_announced_early() -> void :
	var reach: = ContentDB.get_def(&"FeatureDef", &"story_reach") as FeatureDef
	var sight: = _def(&"photoreceptors")
	var ctx: = DictGameContext.new()
	ctx.lifetime = {&"biomass_earned": 39.0}
	assert_false(reach.reveal_when.is_met(ctx) or sight.reveal_when.is_met(ctx), "not yet at 39 Biomass")
	ctx.lifetime = {&"biomass_earned": 40.0}
	assert_true(reach.reveal_when.is_met(ctx) and sight.reveal_when.is_met(ctx), "both at 40 Biomass")
	assert_eq(reach.toast.split("\n").size(), 2, "two lines")



func test_typing_pauses_at_punctuation() -> void :
	assert_eq(ProtoConsole._pause_at("Small. Soft.", 5), ProtoConsole.SENTENCE_PAUSE)
	assert_eq(ProtoConsole._pause_at("dark, and warm", 4), ProtoConsole.COMMA_PAUSE)
	assert_eq(ProtoConsole._pause_at("...", 0), ProtoConsole.DOT_PAUSE)
	assert_eq(ProtoConsole._pause_at("Soft.", 4), 0.0, "the line's own pause covers its end")
	assert_eq(ProtoConsole._pause_at("v1.2", 2), 0.0, "not inside a word")
