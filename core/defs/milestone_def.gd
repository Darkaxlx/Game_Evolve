@tool
class_name MilestoneDef
extends BaseDef


@export var condition: ConditionDef
@export var rewards: Array[EffectDef] = []

@export var hidden_until: ConditionDef


func reward_text() -> String:
	var parts: PackedStringArray = []
	for r in rewards:
		if r != null:
			parts.append(r.format_total(1))
	return ", ".join(parts)
