extends AbilityBehavior




const DURATION: = 1.4
const SPEED_BONUS: = 0.8
const THRUST_BONUS: = 1.5

const WASH_RADII: = 2.5
const WASH_PUSH: = 5.0
const SOURCE: = &"effect:jet"

var _left: = 0.0
var _bubbles: CPUParticles3D


func can_activate(host: Node) -> bool:
	var player: Organism = host.get(&"player")
	return player != null and not player.frozen


func activate(host: Node) -> bool:
	var player: Organism = host.get(&"player")
	_left = DURATION
	Stats.set_source(SOURCE, [
		{"stat": &"move_speed", "op": StatModifierEffect.Op.ADD_PCT, "value": SPEED_BONUS}, 
		{"stat": &"thrust", "op": StatModifierEffect.Op.ADD_PCT, "value": THRUST_BONUS}])
	var dir: = player.velocity.normalized() if player.velocity.length_squared() > 0.0001 else player.facing()
	player.velocity = dir * player.stat(&"move_speed") * player.radius
	_trail(host, player, true)
	var rig: CameraRig = host.get(&"camera_rig")
	if rig != null:
		rig.shake(0.06)
	return true


func process(host: Node, delta: float) -> void :
	if _left <= 0.0:
		return
	_left -= delta
	var player: Organism = host.get(&"player")
	if player == null or player.frozen or _left <= 0.0:
		clear(host)
		return
	_aim_trail(player)
	var creatures: CreatureField = host.get(&"creature_field")
	if creatures == null:
		return
	var behind: = player.plane_position() - player.facing() * player.radius * WASH_RADII
	for c in creatures.nearby(behind, player.radius * WASH_RADII):
		if c == player or c.creature == null or c.creature.role == CreatureDef.Role.HAZARD:
			continue
		var away: = (c.plane_position() - player.plane_position()).normalized()
		c.velocity += away * WASH_PUSH * c.radius * delta * 6.0


func clear(host: Node) -> void :
	_left = 0.0
	Stats.remove_source(SOURCE)
	var player: Organism = host.get(&"player") if host != null else null
	if player != null:
		_trail(host, player, false)



func _trail(_host: Node, player: Organism, on: bool) -> void :
	if _bubbles == null or not is_instance_valid(_bubbles):
		if not on:
			return
		_bubbles = CPUParticles3D.new()
		var mesh: = SphereMesh.new()
		mesh.radius = 0.5
		mesh.height = 1.0
		mesh.radial_segments = 6
		mesh.rings = 3
		var mat: = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.8, 1.0, 1.0, 0.45)
		mesh.material = mat
		_bubbles.mesh = mesh
		_bubbles.amount = 40
		_bubbles.lifetime = 0.8
		_bubbles.local_coords = false
		_bubbles.direction = Vector3(0, 0, -1)
		_bubbles.spread = 25.0
		_bubbles.gravity = Vector3.ZERO
		player.add_child(_bubbles)
	if on:
		var r: = player.radius
		_bubbles.position = Vector3.ZERO
		_bubbles.scale_amount_min = 0.06 * r
		_bubbles.scale_amount_max = 0.16 * r
		_bubbles.initial_velocity_min = 1.0 * r
		_bubbles.initial_velocity_max = 2.5 * r
		_bubbles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		_bubbles.emission_sphere_radius = 0.3 * r
		_aim_trail(player)
		_bubbles.emitting = true
	else:
		_bubbles.emitting = false



func _aim_trail(player: Organism) -> void :
	if _bubbles == null or not is_instance_valid(_bubbles):
		return
	var back: = - player.facing()
	_bubbles.position = Vector3(back.x, 0.0, back.y) * player.radius
	_bubbles.direction = Vector3(back.x, 0.0, back.y)
