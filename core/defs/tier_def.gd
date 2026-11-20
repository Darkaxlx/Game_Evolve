@tool
class_name TierDef
extends BaseDef



@export var index: int = 1

@export var size_gate: float = 1.0

@export var biome_scale: float = 400.0
@export var food_spawns: Array[SpawnEntry] = []

@export var plant_spawns: Array[PlantSpawn] = []


@export var external_sockets: int = 1
@export var internal_slots: int = 0
@export var water_color: Color = Color(0.015, 0.05, 0.07)




@export var predator_bite_mult: float = 1.0
@export var predator_hp_mult: float = 1.0
