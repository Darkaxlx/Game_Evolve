@tool
class_name FlagSet
extends ConditionDef


@export var flag: StringName


func is_met(ctx: GameContext) -> bool:
	return ctx.has_flag(flag)


func describe() -> String:
	return String(flag).capitalize()
