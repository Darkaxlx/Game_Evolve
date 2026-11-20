class_name LandDof
extends MeshInstance3D







const SHADER: = preload("res://phases/creature/shaders/land_dof.gdshader")



const APERTURE_M: = 0.12
const FALLOFF: = 1.5

const MAX_PX: = 16.0

const MIN_PX: = 1.0

const BAND_LENGTHS: = 0.75


var subject: Node3D
var strength: = 0.0
var _mat: = ShaderMaterial.new()


func _ready() -> void :
	_mat.shader = SHADER
	_mat.render_priority = -100
	_mat.set_shader_parameter(&"max_px", MAX_PX)
	var quad: = QuadMesh.new()
	quad.size = Vector2.ONE
	mesh = quad
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	extra_cull_margin = 16384.0
	position = Vector3(0.0, 0.0, -1.0)
	visible = false



func set_body_length(units: float) -> void :
	strength = strength_for(LandScale.to_m(units))
	_mat.set_shader_parameter(&"strength", strength)
	_mat.set_shader_parameter(&"band", BAND_LENGTHS * units)


static func strength_for(length_m: float) -> float:
	return APERTURE_M / pow(maxf(length_m, 0.01), FALLOFF)



static func shows(at_strength: float) -> bool:
	return Settings.depth_of_field and at_strength * MAX_PX >= MIN_PX


func _process(_delta: float) -> void :
	var cam: = get_parent() as Camera3D
	visible = shows(strength) and subject != null and cam != null
	if visible:
		_mat.set_shader_parameter(&"focus", cam.global_position.distance_to(subject.global_position))
