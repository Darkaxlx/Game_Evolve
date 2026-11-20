@tool
extends McpTestSuite
















const TOLERANCE: = 0.25

const TIER_TARGETS: = {2: 30.0, 3: 60.0, 4: 105.0}
const AWAKENING: = Vector2(120.0, 150.0)
const DIETS: = ["carnivore", "herbivore", "omnivore"]

var _runs: Dictionary = {}


func suite_name() -> String:
	return "creature_pacing"


func _run(diet: String, social: = true) -> Dictionary:
	var key: = "%s:%s" % [diet, social]
	if not _runs.has(key):
		_runs[key] = CreaturePacingSim.averaged(diet, social)
	return _runs[key]



func _reference(diet: String, social: = true) -> Dictionary:
	return (_run(diet, social).runs as Array)[1]


func test_the_calibration_is_there() -> void :
	var cal: = CreaturePacingSim.load_calibration()
	assert_false(cal.is_empty(), "tools/balance/land_calibration.json (tools/calibrate_land.gd)")
	assert_true((cal.get("start", {}) as Dictionary).has("stats"), "with the emerged player's start")
	for diet in DIETS:
		assert_true(((cal.get("diets", {}) as Dictionary).get(diet, []) as Array).size() >= 4, "%s measured" % diet)


func test_each_diet_awakens_in_time() -> void :
	for diet in DIETS:
		for social in [true, false]:
			var m: = float(_run(diet, social).awakening_s) / 60.0
			assert_true(m >= AWAKENING.x and m <= AWAKENING.y, "%s %s: Awakening at %.0f min of play (%d–%d)" % [diet, 
				"social" if social else "hunter", m, AWAKENING.x, AWAKENING.y])


func test_tiers_arrive_near_their_targets() -> void :
	for diet in DIETS:
		var arrivals: Dictionary = _run(diet).arrivals
		for t in TIER_TARGETS:
			var m: = float(arrivals.get(t, -60.0)) / 60.0
			var target: float = TIER_TARGETS[t]
			assert_true(absf(m - target) <= target * TOLERANCE, "%s: T%d at %.0f min (target %.0f ±%d%%)" % [diet, t, m, 
				target, roundi(TOLERANCE * 100.0)])


func test_diets_take_about_as_long() -> void :
	var times: Array[float] = []
	for diet in DIETS:
		times.append(float(_run(diet).awakening_s))
	var lo: float = times.min()
	var hi: float = times.max()
	assert_true(lo > 0.0 and (hi - lo) / ((hi + lo) * 0.5) <= 0.15, "within 15%%: %s min" % str(times.map( func(t: float) -> int: return roundi(t / 60.0))))



func test_income_shares() -> void :
	for diet in DIETS:
		for social in [true, false]:
			var shares: Dictionary = _reference(diet, social).shares
			var online: = 1.0 - float(shares.get("offline", 0.0))
			var cells: = float(shares.get("cells", 0.0)) / online
			var home: = (float(shares.get("brood", 0.0)) + float(shares.get("allies", 0.0))) / online
			var who: = "%s %s" % [diet, "social" if social else "hunter"]
			assert_true(cells >= 0.4 and cells <= 0.9, "%s: Cellular Metabolism %d%% of income (40–90%%)" % [who, roundi(cells * 100.0)])
			assert_true(home >= 0.03 and home <= 0.25, "%s: brood and allies %d%% (3–25%%)" % [who, roundi(home * 100.0)])


func test_a_night_away_pays_a_fair_share() -> void :
	for diet in DIETS:
		var ratio: = float(_reference(diet).offline_ratio)
		assert_true(ratio >= 0.1 and ratio <= 0.5, "%s: the first break pays %.2f× the active rate (0.1–0.5)" % [diet, ratio])


func test_dna_leaves_things_to_buy() -> void :
	for diet in DIETS:
		var share: = float(_reference(diet).dna_share)


		assert_true(share >= 0.15 and share <= 0.7, "%s: DNA earned = %d%% of the land's sink (15–70%%)" % [diet, roundi(share * 100.0)])
		assert_true(float((_reference(diet).gates as Dictionary).get("brain", -1.0)) > 0.0, "%s: Brain 5 before Awakening" % diet)
