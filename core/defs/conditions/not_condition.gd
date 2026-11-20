@tool
class_name NotCondition
extends ConditionDef


@export var condition: ConditionDef


func is_met(ctx: GameContext) -> bool:
	return condition == null or not condition.is_met(ctx)


func describe() -> String:
	return "Not (%s)" % (condition.describe() if condition != null else "")
