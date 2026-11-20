@tool
class_name BodySockets
extends RefCounted







const FRONT_MAX_DEG: = 35.0
const REAR_MIN_DEG: = 125.0

const INTERNAL_MARGIN: = 0.3
const MIRROR: = {
	&"side_l": &"side_r", &"side_r": &"side_l", &"front_l": &"front_r", &"front_r": &"front_l", 
	&"rear_l": &"rear_r", &"rear_r": &"rear_l", &"int_0": &"int_1", &"int_1": &"int_0", 
	&"int_2": &"int_3", &"int_3": &"int_2", &"fin_l": &"fin_r", &"fin_r": &"fin_l", 
}
const CENTER: = [&"front", &"rear"]


static func zone_of(normal: Vector2) -> StringName:
	var deg: = rad_to_deg(acos(clampf(normal.normalized().y, -1.0, 1.0)))
	if deg <= FRONT_MAX_DEG:
		return &"front"
	if deg >= REAR_MIN_DEG:
		return &"rear"
	return &"side"


static func mirror_of(socket: StringName) -> StringName:
	return MIRROR.get(socket, &"")




static func frames(plan: BodyPlan) -> Dictionary:
	if plan.frames_revision == plan.revision and not plan.frames_cache.is_empty():
		return plan.frames_cache
	var field: = BodyField.new(plan)
	var out: = {}
	for socket: StringName in Sockets.EXTERNAL_ORDER:
		if Sockets.is_top(socket):
			var top: Vector2 = plan.socket_positions.get(socket, Sockets.spot_of(socket))
			out[socket] = {"at": field.pull_inside(top, INTERNAL_MARGIN), "normal": Vector2.ZERO, "tag": &"top"}
			continue
		var at: Vector2
		if plan.socket_positions.has(socket):
			at = field.project_to_outline(plan.socket_positions[socket])
		else:
			var a: = deg_to_rad(Sockets.angle_of(socket))
			at = field.outline_on_ray(Vector2(sin(a), cos(a)))
		var normal: = field.gradient(at)
		out[socket] = {"at": at, "normal": normal, "tag": zone_of(normal)}
	for socket: StringName in Sockets.INTERNAL_ORDER:
		var spot: Vector2 = plan.socket_positions.get(socket, Sockets.INTERNAL_SPOTS[socket])
		out[socket] = {"at": field.pull_inside(spot, INTERNAL_MARGIN), "normal": Vector2.ZERO, "tag": &"internal"}
	plan.frames_cache = out
	plan.frames_revision = plan.revision
	return out


static func frame(plan: BodyPlan, socket: StringName) -> Dictionary:
	return frames(plan).get(socket, {"at": Vector2.ZERO, "normal": Vector2(0.0, 1.0), "tag": &"side"})


static func tag(plan: BodyPlan, socket: StringName) -> StringName:
	return frame(plan, socket).tag





static func move(plan: BodyPlan, socket: StringName, target: Vector2, mirror: bool) -> void :
	var field: = BodyField.new(plan)
	var p: = target.limit_length(BodyPlan.MAX_REACH)
	if Sockets.is_internal(socket):
		plan.socket_positions[socket] = field.pull_inside(p, INTERNAL_MARGIN)
	elif Sockets.is_top(socket):
		plan.socket_positions[socket] = field.pull_inside(Vector2(0.0, p.y) if mirror else p, INTERNAL_MARGIN)
	elif mirror and CENTER.has(socket):
		plan.socket_positions[socket] = field.outline_on_ray(Vector2(0.0, 1.0 if p.y >= 0.0 else -1.0))
	else:
		plan.socket_positions[socket] = field.project_to_outline(p)
	var partner: = mirror_of(socket)
	if mirror and partner != &"":
		var mp: = Vector2( - p.x, p.y)
		plan.socket_positions[partner] = field.pull_inside(mp, INTERNAL_MARGIN)\
		if Sockets.is_internal(partner) else field.project_to_outline(mp)
	plan.touch()



static func reset(plan: BodyPlan) -> void :
	plan.socket_positions.clear()
	plan.touch()
