@tool
class_name ConditionDef
extends Resource




@export var label: String = ""


func is_met(_ctx: GameContext) -> bool:
	return true



func progress(ctx: GameContext) -> float:
	return 1.0 if is_met(ctx) else 0.0



func describe() -> String:
	return ""



func text() -> String:
	return tr(label) if not label.is_empty() else describe()
