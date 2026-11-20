@tool
class_name AbilityDef
extends BaseDef






@export var input_action: StringName = &"ability_1"

@export var key_hint: String = ""

@export var cooldown: float = 4.0

@export var cooldown_stats: Array[StringName] = [&"ability_cooldown_mult"]

@export var behavior: Script
@export var color: Color = Color(0.6, 1.0, 0.9)

@export var from_tier: int = 0



func cooldown_for(stat_value: Callable) -> float:
	var cd: = cooldown
	for stat in cooldown_stats:
		cd *= float(stat_value.call(stat))
	return maxf(cd, 0.0)
