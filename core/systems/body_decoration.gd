@tool
class_name BodyDecoration
extends Resource




@export var visual: PartDef.Visual = PartDef.Visual.SPIKE
@export var at: Vector2 = Vector2.ZERO

@export var direction: Vector2 = Vector2.ZERO
@export var on_top: bool = false

@export var mirror: bool = false
@export var size: float = 1.0

@export var color: Color = Color(0.0, 0.0, 0.0, 0.0)
