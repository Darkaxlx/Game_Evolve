class_name CellBody
extends Node3D








const CORE_SHADER: = preload("res://phases/micro/shaders/membrane_core.gdshader")
const RIM_SHADER: = preload("res://phases/micro/shaders/membrane_rim.gdshader")
const RING_SHADER: = preload("res://phases/micro/shaders/bloom_ring.gdshader")
const FLASH_TIME: = 0.25

const HIT_FLASH_TIME: = 0.12

const SPOTS: = [[Vector2(0.18, -0.15), 0.28], [Vector2(-0.3, 0.25), 0.12], [Vector2(-0.15, -0.45), 0.09]]

const PART_SINK: = 0.06

const ELITE_RIM: = Color(1.0, 0.82, 0.25)



const BEND_SHARE: = 0.11
const BEND_REST: = 0.3
const BEND_RATE: = 2.5
const BEND_SPEED_RATE: = 1.4
const BEND_WAVES: = 1.2

static var _shared: Dictionary = {}
static var _shared_flash: Dictionary = {}
static var _shared_elite: Dictionary = {}
static var _elite_ring_mat: ShaderMaterial

var variant: BodyVariant
var _shape: Node3D
var _core: MeshInstance3D
var _rim: MeshInstance3D
var _parts_root: Node3D
var _decor_root: Node3D
var _parts: Dictionary = {}
var _spots: Array[Node3D] = []
var _core_mat: ShaderMaterial
var _rim_mat: ShaderMaterial
var _rim_color: = Color.WHITE
var _pulse_tween: Tween
var _grow_tween: Tween
var _flash: = 0.0
var _hit_flash: = 0.0
var _shared_key: StringName
var _elite_ring: MeshInstance3D


var bend_enabled: = false:
	set(on):
		bend_enabled = on
		if not on and _core_mat != null:
			_set_bend(0.0, 0.0)
			_place_parts(0.0, 0.0)
var _bend_phase: = 0.0
var _bend_amount: = 0.0
var _bend_front: = 1.0
var _bend_length: = 2.0



func setup(body_color: Color, inner_color: Color, rim_color: Color, spots: bool = true, 
		shared_key: StringName = &"") -> void :
	_rim_color = rim_color
	_shared_key = shared_key
	_shape = Node3D.new()
	add_child(_shape)
	var mats: = _materials(body_color, inner_color, rim_color, shared_key)
	_core_mat = mats[0]
	_rim_mat = mats[1]
	_core = MeshInstance3D.new()
	_core.material_override = _core_mat
	_shape.add_child(_core)
	_rim = MeshInstance3D.new()
	_rim.material_override = _rim_mat
	_shape.add_child(_rim)
	_parts_root = Node3D.new()
	_shape.add_child(_parts_root)
	_decor_root = Node3D.new()
	_shape.add_child(_decor_root)
	if spots:
		for spot: Array in SPOTS:
			var color: = inner_color.lerp(Color(1.0, 1.0, 0.75), 0.6) if _spots.is_empty() else inner_color
			_add_spot(float(spot[1]), color)


func set_radius(r: float) -> void :
	stop_growing()
	scale = Vector3.ONE * r



func grow(from: float, to: float, seconds: float) -> void :
	stop_growing()
	scale = Vector3.ONE * from
	_grow_tween = create_tween()
	_grow_tween.tween_property(self, "scale", Vector3.ONE * to, seconds)\
	.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func stop_growing() -> void :
	if _grow_tween != null:
		_grow_tween.kill()
		_grow_tween = null



func set_variant(v: BodyVariant) -> void :
	variant = v
	_core.mesh = v.mesh
	_rim.mesh = v.mesh
	for child in _decor_root.get_children():
		child.queue_free()
	for d in v.decorations:
		var color: Color = d.color if (d.color as Color).a > 0.0 else _rim_color
		var node: = PartVisuals.build_visual(d.visual, color, float(d.size))
		seat(node, d.position, d.normal, ("on_top" in d and d.on_top == true))
		_decor_root.add_child(node)
	for i in _spots.size():
		var at: Vector2 = SPOTS[i][0]
		_spots[i].position = v.surface_point(at) - Vector3(0.0, 0.03, 0.0)

	var box: = v.mesh.get_aabb() if v.mesh != null else AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2))
	_bend_front = box.end.z
	_bend_length = box.size.z
	for mat: ShaderMaterial in [_core_mat, _rim_mat]:
		mat.set_shader_parameter(&"bend_front", _bend_front)
		mat.set_shader_parameter(&"bend_length", _bend_length)
		mat.set_shader_parameter(&"bend_waves", BEND_WAVES)
	refresh_sockets()




func set_parts(parts: Dictionary) -> void :
	for child in _parts_root.get_children():
		child.queue_free()
	_parts.clear()
	var has_organelles: = false
	for socket: StringName in parts:
		var entry: Dictionary = parts[socket]
		var part: PartDef = entry.part
		var visual: Node3D = PartVisuals.build(part, int(entry.level))

		visual.set_meta(&"part_id", part.id)
		has_organelles = has_organelles or Sockets.is_internal(socket)
		_parts_root.add_child(visual)
		_parts[socket] = visual
	for spot in _spots:
		spot.visible = not has_organelles
	refresh_sockets()



func refresh_sockets() -> void :
	if variant == null:
		return
	for socket: StringName in _parts:
		var t: Dictionary = variant.socket_transform(socket)
		var top: = Sockets.on_top(socket)
		var pos: Vector3 = t.position
		if not top:
			pos -= (t.normal as Vector3) * PART_SINK
		var node: Node3D = _parts[socket]
		seat(node, pos, t.normal, top)
		node.set_meta(&"seat_position", node.position)
		node.set_meta(&"seat_basis", node.basis)
	if bend_enabled:
		_place_parts(_bend_amount, _bend_phase)




func part_nodes(id: StringName) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for node: Node3D in _parts.values():
		if node.get_meta(&"part_id", &"") == id:
			out.append(node)
	return out



func set_tissue(amount: float) -> void :
	_core_mat.set_shader_parameter(&"tissue", amount)
	_rim_mat.set_shader_parameter(&"tissue", amount)




func bend_species(amount: float, waves: float = BEND_WAVES, speed: float = BEND_RATE) -> void :
	for mat: ShaderMaterial in [_core_mat, _rim_mat]:
		mat.set_shader_parameter(&"bend", amount * _bend_length)
		mat.set_shader_parameter(&"bend_speed", speed)
		mat.set_shader_parameter(&"bend_waves", waves)


func set_colors(body_color: Color, inner_color: Color, rim_color: Color) -> void :
	_core_mat.set_shader_parameter(&"body_color", body_color)
	_core_mat.set_shader_parameter(&"inner_color", inner_color)
	_rim_mat.set_shader_parameter(&"rim_color", rim_color)



func pulse() -> void :
	if _pulse_tween != null:
		_pulse_tween.kill()
	_shape.scale = Vector3.ONE
	_pulse_tween = create_tween()
	_pulse_tween.tween_property(_shape, "scale", Vector3(1.25, 0.8, 1.25), 0.12).set_trans(Tween.TRANS_SINE)
	_pulse_tween.tween_property(_shape, "scale", Vector3(0.92, 1.1, 0.92), 0.12).set_trans(Tween.TRANS_SINE)
	_pulse_tween.tween_property(_shape, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)



func flash() -> void :
	_flash = FLASH_TIME




func hit_flash() -> void :
	if _shared_key == &"":
		flash()
		return
	if not _shared_flash.has(_shared_key):
		var lit: = _core_mat.duplicate() as ShaderMaterial
		lit.set_shader_parameter(&"flash", 0.8)
		_shared_flash[_shared_key] = lit
	_core.material_override = _shared_flash[_shared_key]
	_hit_flash = HIT_FLASH_TIME




func set_elite(on: bool) -> void :
	if _elite_ring != null:
		_elite_ring.visible = on
	if not on:
		_rim.material_override = _rim_mat
		return
	if _elite_ring == null:

		if _elite_ring_mat == null:
			_elite_ring_mat = ShaderMaterial.new()
			_elite_ring_mat.shader = RING_SHADER
			_elite_ring_mat.set_shader_parameter(&"color", Vector3(ELITE_RIM.r, ELITE_RIM.g, ELITE_RIM.b))
			_elite_ring_mat.set_shader_parameter(&"strength", 1.1)
		_elite_ring = MeshInstance3D.new()
		var plane: = PlaneMesh.new()
		plane.size = Vector2.ONE * 3.0
		_elite_ring.mesh = plane
		_elite_ring.material_override = _elite_ring_mat
		_elite_ring.position = Vector3(0.0, -0.15, 0.0)
		add_child(_elite_ring)
	var key: = _shared_key if _shared_key != &"" else StringName("own:%d" % get_instance_id())
	if not _shared_elite.has(key):
		var gold: = _rim_mat.duplicate() as ShaderMaterial
		gold.set_shader_parameter(&"rim_color", ELITE_RIM)
		gold.set_shader_parameter(&"intensity", 3.0)
		gold.set_shader_parameter(&"inflate", 0.16)
		_shared_elite[key] = gold
	_rim.material_override = _shared_elite[key]


func _process(delta: float) -> void :
	if bend_enabled:
		_swim(delta)
	if _flash > 0.0:
		_flash = maxf(_flash - delta, 0.0)
		_core_mat.set_shader_parameter(&"flash", _flash / FLASH_TIME)
	if _hit_flash > 0.0:
		_hit_flash -= delta
		if _hit_flash <= 0.0:
			_core.material_override = _core_mat



func _swim(delta: float) -> void :
	var host: = get_parent() as Organism
	var speed: = host.velocity.length() / maxf(host.radius, 0.001) if host != null else 0.0
	var full: = clampf(speed / 4.0, 0.0, 1.0)
	_bend_phase = fmod(_bend_phase + delta * (BEND_RATE + BEND_SPEED_RATE * speed), TAU * 64.0)
	var target: = BEND_SHARE * _bend_length * lerpf(BEND_REST, 1.0, full)
	_bend_amount = lerpf(_bend_amount, target, clampf(delta * 3.0, 0.0, 1.0))
	_set_bend(_bend_amount, _bend_phase)
	_place_parts(_bend_amount, _bend_phase)


func _set_bend(amount: float, phase: float) -> void :
	for mat: ShaderMaterial in [_core_mat, _rim_mat]:
		mat.set_shader_parameter(&"bend_desync", 0.0)
		mat.set_shader_parameter(&"bend", amount)
		mat.set_shader_parameter(&"bend_phase", phase)




func _place_parts(amount: float, phase: float) -> void :
	for node: Node3D in _parts.values():
		if not node.has_meta(&"seat_position"):
			continue
		var at: Vector3 = node.get_meta(&"seat_position")
		var seated: Basis = node.get_meta(&"seat_basis")
		var x: = _bend_at(at.z, amount, phase)
		var slope: = (x - _bend_at(at.z - 0.05, amount, phase)) / 0.05
		node.position = at + Vector3(x, 0.0, 0.0)
		node.basis = Basis(Vector3.UP, atan(slope)) * seated if amount > 0.0 else seated


func _bend_at(z: float, amount: float, phase: float) -> float:
	var back: = clampf((_bend_front - z) / maxf(_bend_length, 0.01), 0.0, 1.0)
	return amount * back * back * sin(back * BEND_WAVES * TAU - phase)




static func seat(node: Node3D, pos: Vector3, normal: Vector3, upright: bool) -> void :
	var s: = node.get_meta(&"scale", node.scale.x) as float
	node.set_meta(&"scale", s)
	node.position = pos
	var facing: = normal
	if upright and normal.is_equal_approx(Vector3.UP):
		facing = Vector3(0.0, 0.0, 1.0)
	node.basis = Basis.looking_at( - facing, Vector3.UP) * Basis.from_scale(Vector3.ONE * s)


func _materials(body_color: Color, inner_color: Color, rim_color: Color, key: StringName) -> Array:
	if key != &"" and _shared.has(key):
		return _shared[key]

	var wobble_seed: = randf() * 100.0
	var core_mat: = ShaderMaterial.new()
	core_mat.shader = CORE_SHADER
	core_mat.set_shader_parameter(&"body_color", body_color)
	core_mat.set_shader_parameter(&"inner_color", inner_color)
	core_mat.set_shader_parameter(&"seed", wobble_seed)
	var rim_mat: = ShaderMaterial.new()
	rim_mat.shader = RIM_SHADER
	rim_mat.set_shader_parameter(&"rim_color", rim_color)
	rim_mat.set_shader_parameter(&"seed", wobble_seed)
	var mats: = [core_mat, rim_mat]
	if key != &"":
		_shared[key] = mats
	return mats


func _add_spot(spot_size: float, color: Color) -> void :
	var mat: = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 0.8
	var mesh: = SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	var spot: = MeshInstance3D.new()
	spot.mesh = mesh
	spot.material_override = mat
	spot.scale = Vector3(spot_size, spot_size * 0.4, spot_size)
	_shape.add_child(spot)
	_spots.append(spot)
