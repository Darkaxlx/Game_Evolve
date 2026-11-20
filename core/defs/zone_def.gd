@tool
class_name ZoneDef
extends BaseDef





@export_range(0.0, 1.0) var range_min: float = 0.0
@export_range(0.0, 1.0) var range_max: float = 0.45
@export var min_tier: int = 1
@export var plant_mult: float = 1.0
@export var meat_mult: float = 1.0
@export var prey_mult: float = 1.0
@export var predator_mult: float = 1.0
@export var floor_tint: Color = Color(1.0, 1.0, 1.0)



func mult_for(kind: StringName) -> float:
	match kind:
		&"plant":
			return plant_mult
		&"meat":
			return meat_mult
		&"prey":
			return prey_mult
		&"predator":
			return predator_mult
	return 1.0
