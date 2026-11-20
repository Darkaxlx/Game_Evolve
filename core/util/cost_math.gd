@tool
class_name CostMath
extends RefCounted





static func cost_at(base: float, growth: float, level: int) -> float:
	return base * pow(growth, level)



static func bulk_cost(base: float, growth: float, level: int, count: int) -> float:
	if count <= 0:
		return 0.0
	if is_equal_approx(growth, 1.0):
		return base * count
	return base * pow(growth, level) * (pow(growth, count) - 1.0) / (growth - 1.0)




static func max_affordable(base: float, growth: float, level: int, money: float, max_level: int = -1) -> int:
	var remaining_cap: int = 2147483647 if max_level < 0 else maxi(max_level - level, 0)
	if remaining_cap == 0 or money <= 0.0 or base <= 0.0:
		return 0
	if is_equal_approx(growth, 1.0):
		return int(minf(floorf(money / base), float(remaining_cap)))
	var first: = cost_at(base, growth, level)
	if not is_finite(first) or first > money:
		return 0
	var x: = 1.0 + money * (growth - 1.0) / first
	var n: = int(minf(floorf(log(x) / log(growth)), float(remaining_cap)))

	var guard: = 0
	while n > 0 and bulk_cost(base, growth, level, n) > money and guard < 4:
		n -= 1
		guard += 1
	guard = 0
	while n < remaining_cap and bulk_cost(base, growth, level, n + 1) <= money and guard < 4:
		n += 1
		guard += 1
	return n
