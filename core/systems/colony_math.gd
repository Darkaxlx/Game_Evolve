@tool
class_name ColonyMath
extends RefCounted






static func rate(count: int, size: float, base_rate: float, size_exponent: float, 
		rate_mult: float = 1.0, symbiosis: float = 1.0) -> float:
	if count <= 0:
		return 0.0
	return count * base_rate * pow(maxf(size, 0.0), size_exponent) * rate_mult * symbiosis



static func symbiosis_factor(share: float, biomass_gain_mult: float) -> float:
	return 1.0 + maxf(share, 0.0) * maxf(biomass_gain_mult - 1.0, 0.0)



static func bud_cost(count: int, base_cost: float, growth: float) -> float:
	return base_cost * pow(growth, maxi(count, 0))
