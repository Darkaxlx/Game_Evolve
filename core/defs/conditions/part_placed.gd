@tool
class_name PartPlaced
extends ConditionDef



@export var part: StringName

@export var any_of: Array[StringName] = []
@export var count: int = 1


func is_met(ctx: GameContext) -> bool:
	if not any_of.is_empty():
		for id in any_of:
			if ctx.get_part_count(id) >= count:
				return true
		return false
	return ctx.get_part_count(part) >= count


func describe() -> String:
	return "Place %s" % String(part).capitalize()
