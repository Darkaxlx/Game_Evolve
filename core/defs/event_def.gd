@tool
class_name EventDef
extends BaseDef



@export var min_tier: int = 2

@export var interval_min: float = 240.0
@export var interval_max: float = 420.0

@export var duration: float = 30.0

@export var radius_radii: float = 12.0

@export var count: int = 70

@export var value: float = 5.0

@export var damage_fraction: float = 0.0


@export var treasure: FoodDef
@export var treasure_count: int = 0

@export var zone: StringName
@export var toast: String = ""
