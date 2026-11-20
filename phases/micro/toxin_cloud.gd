class_name ToxinCloud
extends Node3D



const RING_SHADER: = preload("res://phases/micro/shaders/bloom_ring.gdshader")
const COLOR: = Color(0.65, 1.0, 0.35)
const PUFF_COLOR: = Color(0.6, 1.0, 0.4, 0.4)
const FADE: = 0.6

var radius: = 1.0

var color: = COLOR
var puff_color: = PUFF_COLOR
var _life: = 0.0
var _duration: = 4.0
var _ring_mat: ShaderMaterial
var _puffs: CPUParticles3D


func start(at: Vector2, cloud_radius: float, duration: float) -> void :
	radius = cloud_radius
	_duration = duration
	_life = 0.0
	position = Vector3(at.x, 0.0, at.y)
	var ring: = MeshInstance3D.new()
	var plane: = PlaneMesh.new()
	plane.size = Vector2.ONE * radius * 2.2
	ring.mesh = plane
	_ring_mat = ShaderMaterial.new()
	_ring_mat.shader = RING_SHADER
	_ring_mat.set_shader_parameter(&"color", color)
	_ring_mat.set_shader_parameter(&"strength", 0.0)
	ring.material_override = _ring_mat
	ring.position.y = -0.05 * radius
	add_child(ring)
	_puffs = CPUParticles3D.new()
	var quad: = QuadMesh.new()
	quad.size = Vector2.ONE
	var mat: = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _soft_circle()
	quad.material = mat
	_puffs.mesh = quad
	_puffs.amount = 28
	_puffs.lifetime = 1.4
	_puffs.local_coords = false
	_puffs.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_puffs.emission_sphere_radius = radius * 0.75
	_puffs.direction = Vector3.UP
	_puffs.spread = 180.0
	_puffs.gravity = Vector3.ZERO
	_puffs.initial_velocity_min = radius * 0.05
	_puffs.initial_velocity_max = radius * 0.2
	_puffs.scale_amount_min = radius * 0.45
	_puffs.scale_amount_max = radius * 0.9
	_puffs.color = puff_color
	add_child(_puffs)


func center() -> Vector2:
	return Vector2(position.x, position.z)



func active() -> bool:
	return _life < _duration


func finished() -> bool:
	return _life >= _duration + FADE


func _process(delta: float) -> void :
	_life += TimeManager.sim_delta(delta)
	var k: = clampf(_life / 0.25, 0.0, 1.0) * (1.0 - clampf((_life - _duration) / FADE, 0.0, 1.0))
	_ring_mat.set_shader_parameter(&"strength", 0.9 * k)
	if _puffs.emitting and _life >= _duration:
		_puffs.emitting = false
	if finished():
		queue_free()


static func _soft_circle() -> GradientTexture2D:
	var gradient: = Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	var tex: = GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	return tex
