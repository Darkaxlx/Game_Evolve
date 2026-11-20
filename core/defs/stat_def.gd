@tool
class_name StatDef
extends BaseDef


enum Display{NUMBER, PERCENT, MULTIPLIER}

@export var base_value: float = 0.0
@export var display: Display = Display.NUMBER

@export var unit: String = ""
