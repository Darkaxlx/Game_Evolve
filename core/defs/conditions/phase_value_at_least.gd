@tool
class_name PhaseValueAtLeast
extends ConditionDef


@export var key: StringName = &"size"
@export var amount: float = 1.0


func is_met(ctx: GameContext) -> bool:
	return ctx.get_phase_value(key) >= amount


func progress(ctx: GameContext) -> float:
	return 1.0 if amount <= 0.0 else clampf(ctx.get_phase_value(key) / amount, 0.0, 1.0)


func describe() -> String:
	return "Reach %s %s" % [String(key).capitalize(), NumberFormatter.format(amount)]
