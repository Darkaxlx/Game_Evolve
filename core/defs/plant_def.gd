@tool
class_name PlantDef
extends BaseDef






enum Form{
	FILAMENT, 
	FROND, 
	LETTUCE, 
	TUFT, 
	HORSETAIL, 
	TREE_FERN, 
	CYCAD, 
	SCALE_TREE, 
	TAR_REED, 
}

@export var form: Form = Form.FROND

@export var leaf: FoodDef
@export var leaves: int = 8

@export var regrow_seconds: float = 25.0

@export var length_radii: float = 5.0

@export var leaf_scale: float = 0.16
@export var stalk_color: Color = Color(0.25, 0.55, 0.25)

@export var seed_pod: FoodDef
@export var seed_regrow_seconds: float = 150.0



@export var height_m: float = 0.0
@export var spacing_m: float = 10.0
@export var habitat: Array[StringName] = []
@export_range(0.0, 1.0) var density: float = 0.5




@export var browse_worth: float = 0.0


@export var browse_regrow_seconds: float = 90.0
