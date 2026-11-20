class_name PlayerWeapons
extends RefCounted







const TIP_RADIUS: = {PartDef.Weapon.BITE: 0.2, PartDef.Weapon.RAM: 0.12, PartDef.Weapon.PIERCE: 0.1, 
	PartDef.Weapon.ZAP: 0.45}

const FRONT_COS: = 0.5


class Tip:
	extends RefCounted
	var part: PartDef
	var local: = Vector2.ZERO
	var radius: = 0.1
	var world: = Vector2.INF
	var previous: = Vector2.INF


var tips: Array[Tip] = []



func rebuild(parts: Dictionary, variant: BodyVariant) -> void :
	tips.clear()
	if variant == null:
		return
	for socket: StringName in parts:
		var part: PartDef = parts[socket].part
		if part == null or part.weapon == PartDef.Weapon.NONE or Sockets.is_internal(socket):
			continue
		var t: Dictionary = variant.socket_transform(socket)
		var at: Vector3 = t.position
		var n: Vector3 = t.normal
		var reach: = (PartVisuals.tip_reach(part.visual) - CellBody.PART_SINK) * PartVisuals.level_scale(int(parts[socket].level))
		var tip: = Tip.new()
		tip.part = part
		tip.local = Vector2(at.x, at.z) + Vector2(n.x, n.z) * reach
		tip.radius = float(TIP_RADIUS.get(part.weapon, 0.12))
		tips.append(tip)





func rebuild_placed(parts: Array, norm: float) -> void :
	tips.clear()
	for entry: Dictionary in parts:
		var part: = entry.get("def") as PartDef
		if part == null or part.weapon == PartDef.Weapon.NONE or part.is_internal():
			continue
		var p: Vector3 = entry.get("p", Vector3.ZERO)
		var n: Vector3 = (entry.get("n", Vector3.BACK) as Vector3).normalized()
		var reach: = PartVisuals.tip_reach(part.visual) * PartVisuals.level_scale(int(entry.get("level", 1)))\
		* float(entry.get("size", 1.0))
		var sides: = [1.0]
		if (entry.get("mirror", false) == true) and absf(p.x) > 0.02:
			sides.append(-1.0)
		for side: float in sides:
			var at: = (p + n * reach) * norm
			var tip: = Tip.new()
			tip.part = part
			tip.local = Vector2(at.x * side, at.z)
			tip.radius = float(TIP_RADIUS.get(part.weapon, 0.12))
			tips.append(tip)



func update(player: Organism) -> void :
	var yaw: = player.body.rotation.y if player.body != null else 0.0
	for tip in tips:
		var now: = BodyShape.point_to_world(tip.local, player.plane_position(), yaw, player.radius)
		tip.previous = now if tip.world == Vector2.INF else tip.world
		tip.world = now



func reset() -> void :
	for tip in tips:
		tip.world = Vector2.INF


func shift_origin(delta: Vector2) -> void :
	for tip in tips:
		if tip.world != Vector2.INF:
			tip.world -= delta
			tip.previous -= delta




func dps(stat: Callable, size: float, front_only: = false) -> float:
	var total: = 0.0
	for tip in tips:
		if front_only and tip.local.normalized().y < FRONT_COS:
			continue
		var per_hit: = float(stat.call(PartDef.damage_stat(tip.part.weapon))) * size
		total += per_hit / maxf(tip.part.strike_cooldown, 0.1)
	return total * float(stat.call(&"weapon_damage_mult"))


func reach() -> float:
	var r: = 0.0
	for tip in tips:
		r = maxf(r, tip.local.length() + tip.radius)
	return r
