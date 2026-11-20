@tool
class_name LegPartDef
extends PartDef







enum Style{
	FIN, 
	LEG, 
	ARM, 
	TAIL, 
}

@export var style: Style = Style.LEG

@export var leg_length: float = 1.0

@export var thigh_share: float = 0.5
@export var thickness: float = 0.09


@export var sprawl: float = 0.5

@export var stride: float = 0.45

@export var land_speed: float = 1.0

@export var land_turn: float = 1.0
