extends AbilityBehavior



const DURATION: = 4.0

const RADIUS_RADII: = 2.6
const BEHIND_RADII: = 1.4
const SLOW: = 0.6

var _clouds: Array[ToxinCloud] = []


func can_activate(host: Node) -> bool:
	var player: Organism = host.get(&"player")
	return player != null and not player.frozen


func activate(host: Node) -> bool:
	var player: Organism = host.get(&"player")
	var parent: Node3D = host.get(&"effects")
	var cloud: = _make_cloud()
	parent.add_child(cloud)
	var at: = player.plane_position() - player.facing() * player.radius * BEHIND_RADII
	cloud.start(at, player.radius * RADIUS_RADII, DURATION)
	_placed(host, cloud)
	_clouds.append(cloud)
	return true



func _make_cloud() -> ToxinCloud:
	return ToxinCloud.new()



func _placed(_host: Node, _cloud: ToxinCloud) -> void :
	pass


func process(host: Node, delta: float) -> void :
	if _clouds.is_empty():
		return
	var player: Organism = host.get(&"player")
	var creatures: CreatureField = host.get(&"creature_field")
	var damage: = Stats.get_value(&"toxin_damage") * player.size * delta
	for i in range(_clouds.size() - 1, -1, -1):
		var cloud: = _clouds[i]
		if not is_instance_valid(cloud) or cloud.finished():
			_clouds.remove_at(i)
			continue
		if cloud.active() and creatures != null:
			creatures.poison(cloud.center(), cloud.radius, damage, SLOW)


func clear(_host: Node) -> void :
	for cloud in _clouds:
		if is_instance_valid(cloud):
			cloud.queue_free()
	_clouds.clear()
