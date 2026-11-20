@tool
class_name AllOf
extends ConditionDef


@export var conditions: Array[ConditionDef] = []


func is_met(ctx: GameContext) -> bool:
	for c in conditions:
		if c != null and not c.is_met(ctx):
			return false
	return true


func progress(ctx: GameContext) -> float:
	if conditions.is_empty():
		return 1.0
	var total: = 0.0
	for c in conditions:
		total += 1.0 if c == null else c.progress(ctx)
	return total / conditions.size()


func describe() -> String:
	var parts: PackedStringArray = []
	for c in conditions:
		if c != null:
			parts.append(c.describe())
	return " and ".join(parts)
