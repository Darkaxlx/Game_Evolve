@tool
class_name ResourceDef
extends BaseDef


enum Scope{
	GLOBAL, 
	PHASE, 
}

@export var scope: Scope = Scope.PHASE
@export var color: Color = Color.WHITE

@export var reveal_feature: StringName
