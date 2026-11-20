class_name LegChain
extends RefCounted


















const KNEE_LEG: = Vector3(0.42, 0.22, 0.14)
const ANKLE_LEG: = Vector3(0.86, 0.04, -0.1)
const KNEE_FIN: = Vector3(0.5, 0.12, 0.0)
const ANKLE_FIN: = Vector3(0.85, 0.0, 0.0)
const THICK_LEG: = Vector3(1.0, 0.8, 0.7)
const THICK_FIN: = Vector3(1.25, 1.1, 1.0)
const THICK_ARM: = Vector3(0.9, 0.75, 0.6)
const THICK_TAIL: = Vector3(1.6, 1.0, 0.55)
const THICK_MIN: = 0.3
const THICK_MAX: = 3.0

const STAND_BEND: = 0.9




static func frame(hip: Vector3, toe: Vector3) -> Basis:
	var down: = toe - hip
	var along: = down.normalized() if down.length_squared() > 1e-10 else Vector3.DOWN
	var forward: = Vector3.BACK - along * along.z
	if forward.length_squared() < 1e-06:
		forward = Vector3.UP - along * along.y
	forward = forward.normalized()
	var outward: = along.cross(forward)
	var side: = signf(hip.x) if absf(hip.x) > 0.001 else 1.0
	if outward.x * side < 0.0:
		outward = - outward
	return Basis(along, outward, forward)



static func joint(hip: Vector3, toe: Vector3, at: Vector3) -> Vector3:
	var f: = frame(hip, toe)
	return hip + (f.x * at.x + f.y * at.y + f.z * at.z) * hip.distance_to(toe)



static func place_of(hip: Vector3, toe: Vector3, point: Vector3) -> Vector3:
	var f: = frame(hip, toe)
	var length: = maxf(hip.distance_to(toe), 1e-05)
	var d: = point - hip
	return Vector3(d.dot(f.x), d.dot(f.y), d.dot(f.z)) / length



static func pose(leg: Dictionary, ground: float) -> Dictionary:
	var hip: Vector3 = leg.get("p", Vector3.ZERO)
	var t: Vector3 = leg.get("toe", hip)
	var toe: = Vector3(t.x, ground, t.z)
	return {"hip": hip, "toe": toe, 
		"knee": joint(hip, toe, leg.get("knee", KNEE_LEG)), 
		"ankle": joint(hip, toe, leg.get("ankle", ANKLE_LEG))}



static func mirrored(leg: Dictionary) -> Dictionary:
	var out: = leg.duplicate()
	var p: Vector3 = leg.get("p", Vector3.ZERO)
	out["p"] = Vector3( - p.x, p.y, p.z)
	if leg.has("toe"):
		var t: Vector3 = leg.toe
		out["toe"] = Vector3( - t.x, t.y, t.z)
	if leg.has("joints"):
		var flipped: Array = []
		for j: Vector3 in leg.joints:
			flipped.append(Vector3( - j.x, j.y, j.z))
		out["joints"] = flipped
	return out



static func free_points(leg: Dictionary) -> Array[Vector3]:
	var p: Vector3 = leg.get("p", Vector3.ZERO)
	var out: Array[Vector3] = [p]
	for j: Vector3 in leg.get("joints", []):
		out.append(p + j)
	return out


const SMOOTH: = "smooth"
const JOINTED: = "jointed"



static func is_smooth(leg: Dictionary) -> bool:
	return str(leg.get("style", SMOOTH)) != JOINTED


static func is_walking(def: LegPartDef) -> bool:
	return def != null and def.style == LegPartDef.Style.LEG



static func is_free(def: LegPartDef) -> bool:
	return def != null and (def.style == LegPartDef.Style.ARM or def.style == LegPartDef.Style.TAIL)




static func default_joints(def: LegPartDef, p: Vector3, body: PrimBody, norm: float) -> Array:
	var length: = part_length(def, norm)
	var down: = Vector3.DOWN * length
	var forward: = Vector3.BACK * length
	if def.style == LegPartDef.Style.TAIL:
		var j0: = - forward * 0.35 + down * 0.12
		var j1: = j0 - forward * 0.35 + down * 0.06
		return [j0, j1, j1 - forward * 0.3 - down * 0.04]
	var n: = body.normal(p) if body != null else Vector3.RIGHT
	var side: = signf(p.x) if absf(p.x) > 0.02 else 1.0
	var out: = (Vector3(n.x, 0.0, n.z) * 0.5 + Vector3(side, 0.0, 0.0)).normalized() * length
	var elbow: = out * 0.3 + down * 0.3 + forward * 0.05
	var wrist: = elbow + down * 0.3 + forward * 0.2
	return [elbow, wrist, wrist + forward * 0.15 + down * 0.05]



static func part_length(def: LegPartDef, norm: float) -> float:
	return def.leg_length / maxf(norm, 1e-05)




static func complete(leg: Dictionary, def: LegPartDef, body: PrimBody, ground: float, norm: float) -> bool:
	var changed: = false
	if is_free(def):
		if not leg.has("joints"):
			leg["joints"] = default_joints(def, leg.get("p", Vector3.ZERO), body, norm)
			changed = true
		if not leg.has("thick"):
			leg["thick"] = THICK_TAIL if def.style == LegPartDef.Style.TAIL else THICK_ARM
			changed = true
		return changed
	var fin: = not is_walking(def)
	if not leg.has("toe"):
		var p: Vector3 = leg.get("p", Vector3.ZERO)
		var length: = part_length(def, norm)
		var n: = body.normal(p) if body != null else Vector3.RIGHT
		var side: = signf(p.x) if absf(p.x) > 0.02 else 0.0
		var out: = Vector3(n.x, 0.0, n.z) * 0.5 + Vector3(side, 0.0, 0.0)
		out = out.normalized() if out.length_squared() > 1e-06 else Vector3.RIGHT
		var toe: = p + out * def.sprawl * length * 1.1 + Vector3.BACK * 0.08 * length
		leg["toe"] = Vector3(toe.x, ground, toe.z)
		changed = true
	if not leg.has("knee"):
		var knee: = KNEE_FIN if fin else KNEE_LEG
		leg["knee"] = Vector3(knee.x, knee.y * (def.sprawl / 0.6 if not fin else 1.0), knee.z)
		changed = true
	if not leg.has("ankle"):
		leg["ankle"] = ANKLE_FIN if fin else ANKLE_LEG
		changed = true
	if not leg.has("thick"):
		leg["thick"] = THICK_FIN if fin else THICK_LEG
		changed = true
	return changed





static func default_ground(legs: Array, norm: float, bottom: float) -> float:
	var ground: = - INF
	for l: Dictionary in legs:
		var def: = l.get("def") as LegPartDef
		if not is_walking(def):
			continue
		var length: = part_length(def, norm)
		var drop: = sqrt(maxf(pow(length * STAND_BEND, 2.0) - pow(def.sprawl * length, 2.0), 0.0))
		ground = maxf(ground, (l.get("p", Vector3.ZERO) as Vector3).y - drop)
	return bottom if ground == - INF else minf(ground, bottom)





static func complete_layout(layout: Dictionary, body: PrimBody, norm: float, bottom: float) -> bool:
	var legs: Array = layout.get("legs", [])
	var with_defs: Array = []
	var walking: = false
	for l: Dictionary in legs:
		var def: = ContentDB.get_def(&"PartDef", StringName(str(l.get("part", "")))) as LegPartDef
		if def != null:
			with_defs.append({"def": def, "p": l.get("p", Vector3.ZERO), "entry": l})
			walking = walking or is_walking(def)
	var changed: = false
	if walking and not layout.has("ground"):
		layout["ground"] = default_ground(with_defs, norm, bottom)
		changed = true
	var ground: = ground_of(layout, walking, bottom)
	for w: Dictionary in with_defs:
		changed = complete(w.entry, w.def, body, ground, norm) or changed
	return changed




static func ground_of(layout: Dictionary, walking: bool, bottom: float) -> float:
	if not walking or not layout.has("ground"):
		return bottom
	return minf(float(layout.ground), bottom)
