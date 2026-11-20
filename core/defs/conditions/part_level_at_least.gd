@tool
class_name PartLevelAtLeast
extends ConditionDef


@export var part: StringName

@export var any_of: Array[StringName] = []
@export var level: int = 1


func is_met(ctx: GameContext) -> bool:
	return _best(ctx) >= level


func progress(ctx: GameContext) -> float:
	return 1.0 if level <= 0 else clampf(float(_best(ctx)) / level, 0.0, 1.0)


func describe() -> String:
	var names: PackedStringArray = []
	for id in any_of:
		names.append(String(id).capitalize())
	if names.is_empty():
		names.append(String(part).capitalize())
	return "%s at level %d" % [" or ".join(names), level]


func _best(ctx: GameContext) -> int:
	if any_of.is_empty():
		return ctx.get_part_level(part)
	var best: = 0
	for id in any_of:
		best = maxi(best, ctx.get_part_level(id))
	return best
