@tool
extends McpTestSuite







const TOLERANCE: = 0.25

var _runs: Dictionary = {}


func suite_name() -> String:
	return "pacing"


func _casual(diet: String) -> Dictionary:
	if not _runs.has(diet):
		var params: Dictionary = PacingReport.PROFILES["casual"].duplicate()
		params["diet"] = diet
		_runs[diet] = PacingReport.run_profile(params)
	return _runs[diet]


func _person_hours(sim_seconds: float) -> float:
	return sim_seconds * PacingReport.HUMAN_FACTOR / 3600.0


func test_carnivore_reaches_emergence_in_time() -> void :
	_check_run(_casual("carnivore"), "carnivore")


func test_herbivore_reaches_emergence_in_time() -> void :
	_check_run(_casual("herbivore"), "herbivore")


func _check_run(r: Dictionary, diet: String) -> void :
	var em: float = r.emergence_s
	assert_gt(em, 0.0, "%s reaches Emergence" % diet)
	var hours: = _person_hours(em)
	assert_true(hours >= 2.3 and hours <= 3.6, "%s: %.2f h of play (2.3–3.6 h for the reference player)" % [diet, hours])
	var arrivals: Dictionary = r.arrivals
	for t in PacingReport.TIER_TARGETS:
		var minutes: = _person_hours(float(arrivals.get(t, -1.0))) * 60.0
		var target: float = PacingReport.TIER_TARGETS[t]
		assert_true(absf(minutes - target) <= target * TOLERANCE, 
			"%s: T%d at %.0f min (target %.0f ±%d%%)" % [diet, t, minutes, target, roundi(TOLERANCE * 100.0)])
	var share: float = r.dna_share




	assert_true(share >= 0.25 and share <= 0.6, "%s: DNA earned = %d%% of the sink (25–60%%)" % [diet, roundi(share * 100.0)])




func test_diets_take_about_as_long() -> void :
	var cr: = _casual("carnivore")
	var hr: = _casual("herbivore")
	var c5: = float(cr.arrivals.get(5, -1.0))
	var h5: = float(hr.arrivals.get(5, -1.0))
	assert_true(absf(c5 - h5) / ((c5 + h5) * 0.5) <= 0.15, "to T5: carnivore %.0f min vs herbivore %.0f min (within 15%%)" % [c5 / 60.0, h5 / 60.0])
	var c: float = cr.emergence_s
	var h: float = hr.emergence_s
	assert_true(absf(c - h) / ((c + h) * 0.5) <= 0.15, "carnivore %.0f min vs herbivore %.0f min (within 15%%)" % [c / 60.0, h / 60.0])


func test_a_night_away_is_worth_about_an_hour() -> void :






	var ratios: Array = _casual("carnivore").offline_ratios
	assert_false(ratios.is_empty())
	var first: = -1.0
	for x in ratios:
		if float(x) > 0.0:
			first = float(x)
			break
	assert_true(first >= 0.04 and first <= 0.2, "first night: %.2f × the active rate" % first)
	for x in ratios:
		assert_true(float(x) <= 0.35, "never more than about a third of playing (%.2f)" % float(x))




func test_danger_is_bounded() -> void :
	var content: = PacingSim.load_content()
	var membrane: UpgradeDef = (content.UpgradeDef as Dictionary)[&"membrane_thickness"]
	var armor: PartDef = (content.PartDef as Dictionary)[&"armor_plate"]
	var hp_mult: = 1.0
	for e in membrane.effects:
		hp_mult += (e as StatModifierEffect).value * membrane.max_level
	for e in armor.effects:
		if (e as StatModifierEffect).stat == &"max_hp_mult":
			hp_mult += (e as StatModifierEffect).value
	for e in armor.per_level_effects:
		if (e as StatModifierEffect).stat == &"max_hp_mult":
			hp_mult += (e as StatModifierEffect).value * (armor.max_level - 1)
	var stat_base: = func(id: StringName) -> float: return 1.0
	for c: CreatureDef in (content.CreatureDef as Dictionary).values():
		if c.role != CreatureDef.Role.PREDATOR or c.apex:
			continue
		var player_size: = 100.0
		var bite: = c.bite_damage(player_size * 2.0)
		var base_hp: = MicroRules.max_hp(player_size, stat_base)
		var bites: = base_hp / bite
		assert_true(bites >= 2.0 and bites <= 8.0, "%s at 2× your Size: %.1f bites to rupture you (2–8)" % [c.id, bites])
		assert_true(base_hp * hp_mult / bite <= 30.0, "%s vs a fully armored cell: %.1f bites (≤ 30)" % [c.id, base_hp * hp_mult / bite])






func test_late_predators_keep_up_with_adaptations() -> void :
	var content: = PacingSim.load_content()
	var tiers: = {}
	for t: TierDef in (content.TierDef as Dictionary).values():
		tiers[t.index] = t
	var last: = 0.0
	for i in range(1, tiers.size() + 1):
		var t: TierDef = tiers[i]
		assert_true(t.predator_bite_mult >= last and t.predator_hp_mult >= 1.0, "T%d: predators never weaken as you go" % i)
		last = t.predator_bite_mult
	assert_eq((tiers[1] as TierDef).predator_bite_mult, 1.0, "the opening is as it was")
	var nematode: CreatureDef = (content.CreatureDef as Dictionary)[&"nematode"]
	var median: = func(size: float) -> float: return 10.0 * size * 2.6 / 0.6
	for pair: Array in [[4, 210.0], [5, 460.0]]:
		var t: TierDef = tiers[pair[0]]
		var size: float = pair[1]
		var bites: float = median.call(size) / (nematode.bite_damage(size * 1.5) * t.predator_bite_mult\
		* MicroRules.size_bite_mult(size * 1.5, size))
		assert_true(bites >= 6.0 and bites <= 15.0, "T%d, a median build vs a Nematode 1.5× its Size: %.1f bites (6–15)" % [pair[0], bites])
