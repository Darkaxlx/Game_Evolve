@tool
class_name LifetimeStatAtLeast
extends ConditionDef


@export var stat: StringName
@export var amount: float = 1.0


func is_met(ctx: GameContext) -> bool:
	return ctx.get_lifetime(stat) >= amount


func progress(ctx: GameContext) -> float:
	return 1.0 if amount <= 0.0 else clampf(ctx.get_lifetime(stat) / amount, 0.0, 1.0)


func describe() -> String:
	return "%s %s" % [String(stat).capitalize(), NumberFormatter.format(amount)]
