@tool
class_name GeneratorEffect
extends EffectDef




@export var resource: StringName = &"biomass"
@export var base_rate: float = 0.5
@export var size_exponent: float = 1.5

@export var mult_stat: StringName
@export var per_level_bonus: float = 0.25


@export var needs_light: bool = false



func rate(size: float, level: int, copy_factor: float, stat_value: float = 1.0) -> float:
	if copy_factor <= 0.0 or level <= 0:
		return 0.0
	return base_rate * pow(maxf(size, 0.0), size_exponent) * stat_value\
	* (1.0 + per_level_bonus * (level - 1)) * copy_factor




func by_light(rates: Dictionary, light: float) -> Dictionary:
	if not needs_light:
		return rates
	var out: = {}
	for res in rates:
		out[res] = float(rates[res]) * clampf(light, 0.0, 1.0)
	return out


func format_total(_level: int) -> String:
	if size_exponent > 0.0:
		return "+%s × Size^%s %s/s" % [NumberFormatter.format(base_rate), str(size_exponent), String(resource).capitalize()]
	return "+%s %s/s" % [NumberFormatter.format(base_rate), String(resource).capitalize()]
