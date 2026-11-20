@tool
extends McpTestSuite


func suite_name() -> String:
	return "rolling_average"


func test_steady_income() -> void :
	var avg: = RollingAverage.new(10)
	for i in 20:
		avg.add(5.0)
		avg.advance(1.0)
	assert_true(absf(avg.rate() - 5.0) < 0.6, "≈5/s, got %f" % avg.rate())


func test_decays_when_income_stops() -> void :
	var avg: = RollingAverage.new(5)
	for i in 5:
		avg.add(10.0)
		avg.advance(1.0)
	for i in 6:
		avg.advance(1.0)
	assert_eq(avg.rate(), 0.0)


func test_huge_step_resets() -> void :
	var avg: = RollingAverage.new(5)
	avg.add(100.0)
	avg.advance(1000.0)
	assert_eq(avg.rate(), 0.0)


func test_spatial_hash_query() -> void :
	var hash: = SpatialHash.new(2.0)
	hash.insert(1, Vector2(0, 0))
	hash.insert(2, Vector2(3, 0))
	hash.insert(3, Vector2(-10, 4))
	var hits: = hash.query_radius(Vector2(0.5, 0), 2.0)
	assert_eq(hits.size(), 1)
	assert_eq(hits[0], 1)
	hash.move(3, Vector2(1, 1))
	assert_eq(hash.query_radius(Vector2.ZERO, 2.0).size(), 2)
	hash.remove(1)
	assert_false(hash.has(1))
	assert_eq(hash.size(), 2)
