@tool
extends McpTestSuite



const ANALYTICS: = preload("res://core/autoload/analytics.gd")


func suite_name() -> String:
	return "analytics"


func test_compact_trims_numbers() -> void :
	assert_eq(AnalyticsPayload.compact(1234.567), 1235)
	assert_eq(typeof(AnalyticsPayload.compact(1234.567)), TYPE_INT, "whole numbers from 100 up")
	assert_true(is_equal_approx(AnalyticsPayload.compact(12.3456), 12.35), "two decimals from 1")
	assert_true(is_equal_approx(AnalyticsPayload.compact(0.123456), 0.1235), "four decimals below 1")
	assert_eq(AnalyticsPayload.compact(5.0), 5)
	assert_eq(AnalyticsPayload.compact(NAN), 0)
	assert_eq(AnalyticsPayload.compact(3e+20), 3e+20, "huge values stay floats")
	var nested: Dictionary = AnalyticsPayload.compact({&"a": [0.5, &"b", {1: 2.25}]})
	assert_true(nested.has("a"), "StringName keys become Strings")
	assert_eq(typeof(nested.a[1]), TYPE_STRING)
	assert_true((nested.a[2] as Dictionary).has("1"), "every key becomes a String")


func _save() -> Dictionary:
	return {
		"economy": {"amounts": {"biomass": 97939120.93861884, "dna": 2739.820000000005}}, 
		"evolution": {"body": {"clay": "eJzt" + "A".repeat(3000)}, "levels": {"jaw": 5}}, 
		"unlocks": {"milestones": ["first_meal"], "revealed": ["panel_x", "panel_y"]}, 
		"game": {"pacing": {"micro": {"play_s": 10537.0019, "tiers": {"1": {"arrived_play": 0.0}}}}}, 
	}


func test_build_drops_what_balance_doesnt_need() -> void :
	var report: = AnalyticsPayload.build("tier", {"build": "0.7.0"}, _save(), {"autopilot_delay": 5.0})
	assert_eq(int(report.f), AnalyticsPayload.FORMAT)
	assert_eq(str(report.meta.kind), "tier")
	var save: Dictionary = report.save
	assert_false((save.evolution as Dictionary).has("body"), "no sculpted body grid")
	assert_false((save.unlocks as Dictionary).has("revealed"), "no UI seen-flags")
	assert_eq(int(save.evolution.levels.jaw), 5, "parts stay")
	assert_eq(save.unlocks.milestones, ["first_meal"], "milestones stay")
	assert_eq(save.economy.amounts.biomass, 97939121, "rounded")
	var original: = _save()
	assert_true((original.evolution as Dictionary).has("body"), "the save itself is untouched")


func test_encode_round_trips_as_gzip_json() -> void :
	var report: = AnalyticsPayload.build("beat", {"build": "0.7.0"}, _save(), {})
	var body: = AnalyticsPayload.encode(report)
	assert_eq(body[0], 31, "gzip magic")
	assert_eq(body[1], 139, "gzip magic")
	var back: = AnalyticsPayload.decode(body)
	assert_eq(str(back.meta.kind), "beat")
	assert_eq(float(back.save.economy.amounts.dna), 2740.0, "values survive, rounded")
	assert_eq(float(back.save.game.pacing.micro.play_s), 10537.0, "values survive, rounded")
	assert_true(body.size() < 400, "small (%d bytes)" % body.size())


func test_query_carries_ids() -> void :
	var q: = AnalyticsPayload.query("ab".repeat(16), "cd".repeat(8), 7, "tier", "0.7 beta", "web")
	assert_eq(q, "p=%s&r=%s&s=7&k=tier&v=0.7%%20beta&o=web" % ["ab".repeat(16), "cd".repeat(8)])
	assert_eq(AnalyticsPayload.random_id(16).length(), 32)
	assert_ne(AnalyticsPayload.random_id(8), AnalyticsPayload.random_id(8))


func test_who_may_send() -> void :
	assert_false(ANALYTICS.eligible(false, false, "", false, false), "no endpoint, nothing sent")
	assert_true(ANALYTICS.eligible(true, false, "", false, false), "a release build on the real save")
	assert_false(ANALYTICS.eligible(true, false, "dev_test", false, false), "never from a test profile")
	assert_false(ANALYTICS.eligible(true, false, "", true, false), "not from debug builds by default")
	assert_true(ANALYTICS.eligible(true, false, "", true, true), "debug builds when the setting allows")
	assert_false(ANALYTICS.eligible(true, false, "dev_test", true, true), "still never a test profile")
	assert_true(ANALYTICS.eligible(true, true, "dev_test", true, false), "a developer's --analytics-endpoint")


func test_each_playthrough_has_an_id() -> void :
	var saved: = GameState.save_data()
	GameState.load_data({})
	var first: = GameState.run_id
	assert_eq(first.length(), 16, "a new game gets an id")
	GameState.load_data({})
	assert_ne(GameState.run_id, first, "every new game a new one")
	GameState.load_data({"run": "0123456789abcdef"})
	assert_eq(GameState.run_id, "0123456789abcdef", "a loaded game keeps its id")
	assert_eq(str(GameState.save_data().run), "0123456789abcdef", "and saves it")
	GameState.load_data(saved)
