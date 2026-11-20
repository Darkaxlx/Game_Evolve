@tool
class_name AnyOf
extends ConditionDef


@export var conditions: Array[ConditionDef] = []


func is_met(ctx: GameContext) -> bool:
	for c in conditions:
		if c != null and c.is_met(ctx):
			return true
	return false


func progress(ctx: GameContext) -> float:
	var best: = 0.0
	for c in conditions:
		if c != null:
			best = maxf(best, c.progress(ctx))
	return best


func describe() -> String:
	var parts: PackedStringArray = []
	for c in conditions:
		if c != null:
			parts.append(c.describe())
	return " or ".join(parts)
