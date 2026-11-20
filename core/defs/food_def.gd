@tool
class_name FoodDef
extends BaseDef



enum Shape{ORB, FLAKE, CLUSTER, DISC, POD, STAR, LEAF, CHUNK, MUSHROOM, CONE, MAT}


@export var value: float = 1.0


@export var tags: Array[StringName] = [&"plant"]
@export var color: Color = Color(0.7, 1.0, 0.4)
@export var shape: Shape = Shape.ORB

@export var radius: float = 0.08


@export var scales_with_player: bool = false
@export var size_ratio: float = 0.12

@export var value_exponent: float = 0.0

@export var dna: float = 0.0

@export var still: bool = false

@export var apply_multipliers: bool = true

@export var lifetime: float = 0.0

@export var glow: float = 0.6

@export var night_glow: float = 0.0


@export var graze_only: bool = false

@export var player_only: bool = false


@export var buried: bool = false


func has_tag(tag: StringName) -> bool:
	return tags.has(tag)



func value_at(size: float) -> float:
	return value * size_factor(size)



func size_factor(size: float) -> float:
	return pow(maxf(size, 0.0), value_exponent) if value_exponent != 0.0 else 1.0



func radius_at(body_radius: float) -> float:
	return size_ratio * body_radius if scales_with_player else radius
