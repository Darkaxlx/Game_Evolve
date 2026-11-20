@tool
class_name ResourceAtLeast
extends ConditionDef


@export var resource: StringName = &"biomass"
@export var amount: float = 1.0


func is_met(ctx: GameContext) -> bool:
	return ctx.get_resource(resource) >= amount


func progress(ctx: GameContext) -> float:
	return 1.0 if amount <= 0.0 else clampf(ctx.get_resource(resource) / amount, 0.0, 1.0)


func describe() -> String:
	return "Have %s %s" % [NumberFormatter.format(amount), String(resource).capitalize()]
