extends AbilityBehavior





const DURATION: = 5.0
const SPEED_LOSS: = -0.55
const SOURCE: = &"effect:burrow"

const SINK_RADII: = 0.45
const SILT: = Color(0.5, 0.43, 0.3)
const SILT_TINT: = 0.7

var _left: = 0.0
var _silt: CPUParticles3D


func can_activate(host: Node) -> bool:
	var player: Organism = host.get(&"player")
	return player != null and not player.frozen and not player.burrowed


func activate(host: Node) -> bool:
	var player: Organism = host.get(&"player")
	_left = DURATION
	_dig(host, player, true)
	return true


func process(host: Node, delta: float) -> void :
	if _left <= 0.0:
		return
	_left -= delta
	var player: Organism = host.get(&"player")
	if player == null or player.frozen or _left <= 0.0:
		clear(host)


func clear(host: Node) -> void :
	var player: Organism = host.get(&"player") if host != null else null
	if _left <= 0.0 and (player == null or not player.burrowed):
		return
	_left = 0.0
	if player != null and is_instance_valid(player):
		_dig(host, player, false)



func time_left() -> float:
	return maxf(_left, 0.0)


func _dig(host: Node, player: Organism, down: bool) -> void :
	player.burrowed = down
	var food: FoodField = host.get(&"food_field")
	if food != null:
		food.burrowing = down
	if down:
		Stats.set_source(SOURCE, [{"stat": &"move_speed", "op": StatModifierEffect.Op.ADD_PCT, "value": SPEED_LOSS}])
	else:
		Stats.remove_source(SOURCE)
	var body: = player.body as CellBody
	if body != null:
		body.create_tween().tween_property(body, "position:y", - SINK_RADII * player.radius if down else 0.0, 0.35)\
		.set_trans(Tween.TRANS_SINE)
		if host.has_method(&"player_colors"):
			var colors: Array = host.call(&"player_colors")
			if down:
				colors = colors.map( func(c: Color) -> Color: return c.lerp(SILT, SILT_TINT))
			body.set_colors(colors[0], colors[1], colors[2])
	_silt_cloud(player, down)
	var rig: CameraRig = host.get(&"camera_rig")
	if rig != null:
		rig.shake(0.04)



func _silt_cloud(player: Organism, on: bool) -> void :
	if _silt == null or not is_instance_valid(_silt):
		if not on:
			return
		_silt = CPUParticles3D.new()
		var mesh: = SphereMesh.new()
		mesh.radius = 0.5
		mesh.height = 1.0
		mesh.radial_segments = 6
		mesh.rings = 3
		var mat: = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(SILT, 0.35)
		mesh.material = mat
		_silt.mesh = mesh
		_silt.amount = 36
		_silt.lifetime = 1.2
		_silt.local_coords = false
		_silt.direction = Vector3.UP
		_silt.spread = 80.0
		_silt.gravity = Vector3.ZERO
		_silt.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		_silt.emission_ring_axis = Vector3.UP
		_silt.emission_ring_height = 0.0
		_silt.emission_ring_inner_radius = 0.0
		player.add_child(_silt)
	if on:
		var r: = player.radius
		_silt.emission_ring_radius = 1.1 * r
		_silt.emission_ring_inner_radius = 0.6 * r
		_silt.scale_amount_min = 0.2 * r
		_silt.scale_amount_max = 0.45 * r
		_silt.initial_velocity_min = 0.1 * r
		_silt.initial_velocity_max = 0.4 * r
	_silt.emitting = on
