extends "res://phases/micro/abilities/toxin_cloud_ability.gd"




const MUSK: = Color(0.78, 0.62, 0.3)
const MUSK_PUFF: = Color(0.7, 0.55, 0.28, 0.35)


func _make_cloud() -> ToxinCloud:
	var cloud: = ToxinCloud.new()
	cloud.color = MUSK
	cloud.puff_color = MUSK_PUFF
	return cloud


func _placed(host: Node, cloud: ToxinCloud) -> void :
	var terrain: LandTerrain = host.get(&"terrain")
	if terrain != null:
		cloud.position.y = terrain.height_at(cloud.center()) + cloud.radius * 0.1
