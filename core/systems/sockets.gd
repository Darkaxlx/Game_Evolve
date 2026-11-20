@tool
class_name Sockets
extends RefCounted






const EXTERNAL_ORDER: Array[StringName] = [
	&"rear", &"front", &"side_l", &"side_r", &"front_l", &"front_r", &"rear_l", &"rear_r", 
	&"fin_l", &"fin_r", &"dorsal", 
]
const INTERNAL_ORDER: Array[StringName] = [&"int_0", &"int_1", &"int_2", &"int_3"]

const ANGLES: = {
	&"rear": 180.0, &"front": 0.0, &"side_l": 90.0, &"side_r": 270.0, 
	&"front_l": 42.0, &"front_r": 318.0, &"rear_l": 138.0, &"rear_r": 222.0, 
	&"fin_l": 66.0, &"fin_r": 294.0, 
}
const TAGS: = {
	&"rear": &"rear", &"front": &"front", &"side_l": &"side", &"side_r": &"side", 
	&"front_l": &"side", &"front_r": &"side", &"rear_l": &"rear", &"rear_r": &"rear", 
	&"fin_l": &"side", &"fin_r": &"side", &"dorsal": &"top", 
}

const INTERNAL_SPOTS: = {
	&"int_0": Vector2(0.3, 0.25), &"int_1": Vector2(-0.3, 0.25), 
	&"int_2": Vector2(0.3, -0.35), &"int_3": Vector2(-0.3, -0.35), 
}

const TOP_SPOTS: = {&"dorsal": Vector2(0.0, -0.15)}


static func available(external: int, internal: int) -> Array[StringName]:
	var out: Array[StringName] = []
	for i in clampi(external, 0, EXTERNAL_ORDER.size()):
		out.append(EXTERNAL_ORDER[i])
	for i in clampi(internal, 0, INTERNAL_ORDER.size()):
		out.append(INTERNAL_ORDER[i])
	return out


static func is_internal(socket: StringName) -> bool:
	return INTERNAL_SPOTS.has(socket)



static func is_top(socket: StringName) -> bool:
	return TOP_SPOTS.has(socket)



static func on_top(socket: StringName) -> bool:
	return is_internal(socket) or is_top(socket)



static func spot_of(socket: StringName) -> Vector2:
	return INTERNAL_SPOTS.get(socket, TOP_SPOTS.get(socket, Vector2.ZERO))


static func tag_of(socket: StringName) -> StringName:
	return &"internal" if is_internal(socket) else TAGS.get(socket, &"side")


static func angle_of(socket: StringName) -> float:
	return float(ANGLES.get(socket, 0.0))



static func position_of(socket: StringName, shape: Vector3) -> Vector3:
	if on_top(socket):
		var spot: = spot_of(socket)
		return Vector3(spot.x * shape.x, shape.y * (0.75 if is_internal(socket) else 0.95), spot.y * shape.z)
	var a: = deg_to_rad(angle_of(socket))
	return Vector3(sin(a) * shape.x, 0.0, cos(a) * shape.z)



static func normal_of(socket: StringName) -> Vector3:
	if on_top(socket):
		return Vector3.UP
	var a: = deg_to_rad(angle_of(socket))
	return Vector3(sin(a), 0.0, cos(a))
