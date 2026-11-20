@tool
extends McpTestSuite


func suite_name() -> String:
	return "offline"


func test_rate_times_elapsed() -> void :
	var report: = OfflineCalculator.compute(
		[{"id": &"gen:chloroplast", "rates": {&"biomass": 10.0}}], 3600.0, 12.0 * 3600.0)
	assert_true(is_equal_approx(float(report.gains[&"biomass"]), 36000.0))
	assert_false(report.capped)


func test_cap_applies() -> void :
	var report: = OfflineCalculator.compute(
		[{"id": &"a", "rates": {&"biomass": 1.0}}], 100.0 * 3600.0, 12.0 * 3600.0)
	assert_true(is_equal_approx(float(report.elapsed), 12.0 * 3600.0))
	assert_true(report.capped)


func test_clock_going_backwards_gives_nothing() -> void :
	var report: = OfflineCalculator.compute([{"id": &"a", "rates": {&"biomass": 5.0}}], -500.0, 3600.0)
	assert_eq(float(report.elapsed), 0.0)
	assert_true(is_equal_approx(float(report.gains.get(&"biomass", 0.0)), 0.0))


func test_bad_rates_are_ignored() -> void :
	var report: = OfflineCalculator.compute(
		[{"id": &"a", "rates": {&"biomass": NAN, &"dna": -3.0}}], 100.0, 3600.0)
	assert_true(report.gains.is_empty())
	assert_true(report.by_source.is_empty())



func test_gdd_worked_example() -> void :
	var size: = 30.0
	var chloroplast: = 0.5 * pow(size, 1.5) * 2.0
	var sources: = [
		{"id": &"gen:chloroplast", "rates": {&"biomass": chloroplast + chloroplast * 0.6}}, 
		{"id": &"instinct", "rates": {&"biomass": 600.0 * 0.6}}, 
		{"id": &"gen:nucleus", "rates": {&"dna": 0.01 * 1.2}}, 
	]
	var report: = OfflineCalculator.compute(sources, 6.0 * 3600.0, 12.0 * 3600.0)
	var biomass: = float(report.gains[&"biomass"])
	var dna: = float(report.gains[&"dna"])
	assert_true(absf(biomass - 13450000.0) < 10000.0, "≈13.45M Biomass, got %f" % biomass)
	assert_true(absf(dna - 259.2) < 0.01, "≈259 DNA, got %f" % dna)
	assert_eq(report.by_source.size(), 3)
