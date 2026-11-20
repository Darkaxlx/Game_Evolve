@tool
extends McpTestSuite



func suite_name() -> String:
	return "telemetry"


func test_tier_arrival_records_play_time_once() -> void :
	var pace: = PacingLog.new()
	pace.enter_tier(1, 1000.0)
	pace.add_seconds(1, "player", 600.0)
	pace.add_seconds(1, "auto", 300.0)
	pace.enter_tier(2, 2000.0)
	pace.enter_tier(2, 9999.0)
	var t2: Dictionary = pace.tiers()["2"]
	assert_eq(float(t2.arrived_play), 900.0)
	assert_eq(float(t2.arrived_wall), 2000.0, "a second arrival doesn't overwrite the first")
	assert_eq(pace.tier_seconds(1), 900.0)


func test_offline_time_is_tracked_separately() -> void :
	var pace: = PacingLog.new()
	pace.add_seconds(1, "player", 120.0)
	pace.add_offline(21600.0)
	pace.enter_tier(2, 0.0)
	assert_eq(pace.play_seconds(), 120.0, "offline time isn't play time")
	assert_eq(float(pace.tiers()["2"].arrived_offline), 21600.0)


func test_income_and_spend_by_source() -> void :
	var pace: = PacingLog.new()
	pace.enter_tier(3, 0.0)
	pace.add_income(3, &"biomass", &"forage_player", 300.0)
	pace.add_income(3, &"biomass", &"forage_player", 200.0)
	pace.add_income(3, &"biomass", &"offline", 100.0)
	pace.add_income(3, &"biomass", &"", 5.0)
	pace.add_spend(3, &"biomass", &"grow", 450.0)
	assert_eq(pace.income(3, &"biomass"), 605.0)
	assert_eq(float(pace.tiers()["3"].income.biomass.forage_player), 500.0)
	assert_eq(float(pace.tiers()["3"].income.biomass.other), 5.0, "untagged income is 'other'")
	assert_eq(float(pace.tiers()["3"].spent.biomass.grow), 450.0)


func test_partial_tier_and_tier_zero_ignored() -> void :
	var pace: = PacingLog.new()
	pace.add_seconds(0, "player", 10.0)
	pace.add_income(0, &"biomass", &"forage_player", 10.0)
	pace.enter_tier(4, 0.0, true)
	assert_eq(pace.play_seconds(), 10.0)
	assert_false(pace.has_tier(0))
	assert_true(bool(pace.tiers()["4"].partial))


func test_counts_and_json_round_trip() -> void :
	var pace: = PacingLog.new()
	pace.enter_tier(2, 0.0)
	pace.add_count(2, "kills")
	pace.add_count(2, "kills")
	pace.add_count(2, "ruptures")
	var back: = PacingLog.new(SaveCodec.decode(SaveCodec.encode(pace.data)))
	assert_eq(float(back.tiers()["2"].counts.kills), 2.0)
	assert_true(back.describe().contains("T2"))
