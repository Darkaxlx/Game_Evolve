class_name SeeThrough
extends RefCounted



const FOLIAGE: = preload("res://phases/shared/shaders/foliage.gdshader")

static var _materials: Array[WeakRef] = []
static var _world: = Vector3.ZERO
static var _size: = 0.0



static func foliage() -> ShaderMaterial:
	var mat: = ShaderMaterial.new()
	mat.shader = FOLIAGE
	add(mat)
	return mat



static func add(mat: ShaderMaterial) -> void :
	_materials.append(weakref(mat))
	_apply(mat)



static func update(world: Vector3, size: float) -> void :
	_world = world
	_size = size
	var kept: Array[WeakRef] = []
	for ref in _materials:
		var mat: = ref.get_ref() as ShaderMaterial
		if mat != null:
			_apply(mat)
			kept.append(ref)
	_materials = kept


static func _apply(mat: ShaderMaterial) -> void :
	mat.set_shader_parameter(&"see_world", _world)
	mat.set_shader_parameter(&"see_size", _size)
