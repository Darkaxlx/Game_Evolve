@tool
class_name Combat
extends RefCounted









static func swept_hit(circles: PackedVector3Array, from: Vector2, to: Vector2, tip_radius: float) -> bool:
	var seg: = to - from
	var len2: = seg.length_squared()
	for c in circles:
		var center: = Vector2(c.x, c.y)
		var t: = clampf((center - from).dot(seg) / len2, 0.0, 1.0) if len2 > 1e-12 else 0.0
		var closest: = from + seg * t
		var reach: = c.z + tip_radius
		if closest.distance_squared_to(center) <= reach * reach:
			return true
	return false




static func ram_factor(closing_speed: float, swim_speed: float, low: float = 0.4, high: float = 2.0) -> float:
	if swim_speed <= 0.0:
		return low
	return clampf(closing_speed / swim_speed, low, high)




static func knockback(dir: Vector2, strength: float, target_radius: float, attacker_size: float, 
		target_size: float) -> Vector2:
	var mass: = clampf(attacker_size / maxf(target_size, 0.001), 0.25, 1.75)
	return dir.normalized() * strength * target_radius * mass




class Cooldowns:
	extends RefCounted
	var _left: Dictionary = {}

	func ready(kind: int, target_id: int) -> bool:
		return not _left.has(_key(kind, target_id))

	func start(kind: int, target_id: int, seconds: float) -> void :
		_left[_key(kind, target_id)] = seconds

	func tick(dt: float) -> void :
		for key in _left.keys():
			var t: float = float(_left[key]) - dt
			if t <= 0.0:
				_left.erase(key)
			else:
				_left[key] = t

	func clear() -> void :
		_left.clear()

	static func _key(kind: int, target_id: int) -> String:
		return "%d:%d" % [kind, target_id]
