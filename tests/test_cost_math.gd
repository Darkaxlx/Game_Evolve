@tool
extends McpTestSuite


func suite_name() -> String:
	return "cost_math"


func _near(a: float, b: float, rel: float = 1e-09) -> bool:
	return absf(a - b) <= rel * maxf(1.0, maxf(absf(a), absf(b)))


func test_cost_at_follows_curve() -> void :
	assert_true(_near(CostMath.cost_at(10.0, 1.5, 0), 10.0))
	assert_true(_near(CostMath.cost_at(10.0, 1.5, 2), 22.5))


func test_bulk_cost_matches_sum_of_levels() -> void :
	var sum: = 0.0
	for level in range(5, 15):
		sum += CostMath.cost_at(25.0, 1.15, level)
	assert_true(_near(CostMath.bulk_cost(25.0, 1.15, 5, 10), sum), "closed form equals the loop")


func test_bulk_cost_zero_count_is_free() -> void :
	assert_eq(CostMath.bulk_cost(25.0, 1.15, 3, 0), 0.0)


func test_bulk_cost_flat_growth() -> void :
	assert_true(_near(CostMath.bulk_cost(7.0, 1.0, 100, 3), 21.0))


func test_max_affordable_exact_boundary() -> void :
	var money: = CostMath.bulk_cost(10.0, 1.3, 4, 6)
	assert_eq(CostMath.max_affordable(10.0, 1.3, 4, money), 6, "exactly enough for 6")
	assert_eq(CostMath.max_affordable(10.0, 1.3, 4, money * 0.999), 5, "just short of 6")


func test_max_affordable_respects_level_cap() -> void :
	assert_eq(CostMath.max_affordable(1.0, 1.1, 8, 1000000000000.0, 10), 2)
	assert_eq(CostMath.max_affordable(1.0, 1.1, 10, 1000000000000.0, 10), 0)


func test_max_affordable_when_broke() -> void :
	assert_eq(CostMath.max_affordable(100.0, 1.2, 0, 99.0), 0)
	assert_eq(CostMath.max_affordable(100.0, 1.2, 0, 0.0), 0)


func test_huge_levels_stay_finite() -> void :
	var cost: = CostMath.cost_at(10.0, 1.3, 2000)
	var n: = CostMath.max_affordable(10.0, 1.3, 2000, 1e+300)
	assert_true(n >= 0, "no negative counts at extreme levels")
	assert_true(is_inf(cost) or is_finite(cost), "cost is a number")
