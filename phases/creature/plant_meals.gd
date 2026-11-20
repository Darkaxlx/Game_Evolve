class_name PlantMeals
extends Node3D


















const BITE_RADII: = CarcassField.BITE_RADII
const MAX_BITES: = 32

const MAX_BITTEN: = 24

const REGROW_STEP: = 0.5

const MAX_ORGANS: = 96

const SPINE_BINS: = 16
const SHADER: = preload("res://phases/creature/shaders/plant_bitten.gdshader")


class Meal:
	extends RefCounted
	var plant: LandFlora.Plant

	var bites: Array[Dictionary] = []

	var alive: = PackedByteArray()
	var left: = 0
	var node: MeshInstance3D
	var material: ShaderMaterial
	var last: = 0.0


var flora: LandFlora
var _meals: = {}
var _clock: = 0.0
var _step: = 0.0

var _reach: = -1.0



static func browsed(def: PlantDef) -> bool:
	return def != null and def.browse_worth > 0.0



func worth(p: LandFlora.Plant) -> float:
	return p.def.browse_worth * pow(p.height / maxf(LandScale.m(p.def.height_m), 1e-06), 3.0)



func within(at: Vector2, radius: float) -> Array[LandFlora.Plant]:
	var out: Array[LandFlora.Plant] = []
	if flora == null:
		return out
	if _reach < 0.0:
		_reach = 0.0
		for def in flora.species:
			if browsed(def):
				for v in LandFlora.VARIANTS:
					_reach = maxf(_reach, LandScale.m(def.height_m) * 1.25 * float(LandFlora.look(def, v).extent))
	for p in flora.plants_in(at, radius + _reach):
		if browsed(p.def) and p.at.distance_to(at) < radius + p.height * float(LandFlora.look(p.def, p.variant).extent):
			out.append(p)
	out.sort_custom( func(a: LandFlora.Plant, b: LandFlora.Plant) -> bool:
		return a.at.distance_squared_to(at) < b.at.distance_squared_to(at))
	return out




func matter_near(p: LandFlora.Plant, from: Vector3, max_y: float = INF) -> Vector3:
	var look: = LandFlora.look(p.def, p.variant)
	var points: PackedVector3Array = look.matter
	var meal: Meal = _meals.get(p)
	var xf: = flora.transform_of(p)
	var best: = INF
	var at: = Vector3.INF
	for i in points.size():
		if meal != null and meal.alive[i] == 0:
			continue
		var w: = xf * points[i]
		if w.y > max_y:
			continue
		var dy: = w.y - from.y
		var d: = (w.x - from.x) * (w.x - from.x) + (w.z - from.z) * (w.z - from.z)\
		+ (dy * dy * CarcassField.DOWN_EASE * CarcassField.DOWN_EASE if dy < 0.0 else dy * dy)
		if d < best:
			best = d
			at = w
	return at




func touching(p: LandFlora.Plant, mouth: Vector3, eater_radius: float, slack_radii: = CarcassField.TOUCH_RADII) -> Vector3:
	var at: = matter_near(p, mouth, CarcassField.reach_top(mouth, eater_radius))
	return at if reaches(p, mouth, at, eater_radius, slack_radii, false) else Vector3.INF




func reaches(p: LandFlora.Plant, mouth: Vector3, contact: Vector3, eater_radius: float, 
		slack_radii: = CarcassField.TOUCH_RADII, check: = true) -> bool:
	if contact == Vector3.INF or contact.y > CarcassField.reach_top(mouth, eater_radius):
		return false
	if Vector2(contact.x - mouth.x, contact.z - mouth.z).length() > eater_radius * slack_radii:
		return false
	return not check or has_matter_at(p, contact, eater_radius)




func has_matter_at(p: LandFlora.Plant, contact: Vector3, eater_radius: float) -> bool:
	if contact == Vector3.INF:
		return false
	var meal: Meal = _meals.get(p)
	var points: PackedVector3Array = LandFlora.look(p.def, p.variant).matter
	var local: = flora.transform_of(p).affine_inverse() * contact
	var near: = eater_radius * BITE_RADII * 0.5 / p.height
	for i in points.size():
		if (meal == null or meal.alive[i] == 1) and points[i].distance_to(local) < near:
			return true
	return false




func plan_bite(p: LandFlora.Plant, contact: Vector3, eater_radius: float) -> Dictionary:
	if p == null or contact == Vector3.INF:
		return {}
	var local: = flora.transform_of(p).affine_inverse() * contact
	return {"plant": p, "center": local, "r": eater_radius * BITE_RADII / p.height, "world": contact}




func apply_bite(plan: Dictionary) -> float:
	if plan.is_empty():
		return 0.0
	var p: LandFlora.Plant = plan.plant
	var meal: = _meal_for(p)
	meal.bites.append({"c": plan.center, "r0": float(plan.r), "r": float(plan.r), "at": _clock})
	meal.last = _clock
	if meal.bites.size() > MAX_BITES:
		_merge(meal)
	var before: = meal.left
	_update(meal)
	var total: = maxi(meal.alive.size(), 1)
	var pay: = float(before - meal.left) / total * worth(p)
	if before > meal.left:
		_spray(plan.world, float(plan.r) * p.height, p.def.stalk_color)
	elif meal.left == meal.alive.size():
		_heal(meal)
	return pay



func bitten_count() -> int:
	return _meals.size()



func left_of(p: LandFlora.Plant) -> float:
	var meal: Meal = _meals.get(p)
	return 1.0 if meal == null else float(meal.left) / maxi(meal.alive.size(), 1)



func worth_left(p: LandFlora.Plant) -> float:
	return worth(p) * left_of(p)


func _process(delta: float) -> void :
	_clock += delta
	_step -= delta
	if _step > 0.0 or _meals.is_empty():
		return
	_step = REGROW_STEP
	var rate: = maxf(Stats.get_value(&"plant_regrow_mult"), 0.01)
	for meal: Meal in _meals.values():
		var wait: = meal.plant.def.browse_regrow_seconds / rate
		var changed: = false
		var kept: Array[Dictionary] = []
		for b in meal.bites:
			var grown: = clampf((_clock - float(b.at) - wait) / wait, 0.0, 1.0)
			var r: = float(b.r0) * (1.0 - grown)
			if not is_equal_approx(r, float(b.r)):
				b.r = r
				changed = true
			if r > 0.0001:
				kept.append(b)
		meal.bites = kept
		if meal.bites.is_empty():
			_heal(meal)
		elif changed:
			_update(meal)



func _meal_for(p: LandFlora.Plant) -> Meal:
	if _meals.has(p):
		return _meals[p]
	if _meals.size() >= MAX_BITTEN:
		var oldest: Meal = null
		for m: Meal in _meals.values():
			if oldest == null or m.last < oldest.last:
				oldest = m
		_heal(oldest)
	var meal: = Meal.new()
	meal.plant = p
	var look: = LandFlora.look(p.def, p.variant)
	var n: = (look.matter as PackedVector3Array).size()
	meal.alive.resize(n)
	meal.alive.fill(1)
	meal.left = n
	meal.material = ShaderMaterial.new()
	meal.material.shader = SHADER
	meal.node = MeshInstance3D.new()
	meal.node.mesh = look.mesh
	meal.node.material_override = meal.material
	add_child(meal.node)
	meal.node.global_transform = flora.transform_of(p)
	_meals[p] = meal
	flora.set_bitten(p, meal.material)
	_update(meal)
	return meal



func _heal(meal: Meal) -> void :
	_meals.erase(meal.plant)
	flora.set_bitten(meal.plant, null)
	if is_instance_valid(meal.node):
		meal.node.queue_free()



func _update(meal: Meal) -> void :
	var look: = LandFlora.look(meal.plant.def, meal.plant.variant)
	var points: PackedVector3Array = look.matter
	var tags: PackedVector2Array = look.tags
	var inside: = PackedByteArray()
	inside.resize(points.size())



	var spine: = PackedInt32Array()
	spine.resize(MAX_ORGANS * SPINE_BINS)
	var spine_in: = PackedInt32Array()
	spine_in.resize(MAX_ORGANS * SPINE_BINS)
	for i in points.size():
		for b in meal.bites:
			if points[i].distance_to(b.c) < float(b.r):
				inside[i] = 1
				break
		var o: = int(tags[i].x)
		if o >= 0 and o < MAX_ORGANS:
			var bin: = o * SPINE_BINS + clampi(int(tags[i].y * SPINE_BINS), 0, SPINE_BINS - 1)
			spine[bin] += 1
			spine_in[bin] += inside[i]
	var cuts: = PackedFloat32Array()
	cuts.resize(MAX_ORGANS)
	cuts.fill(2.0)
	for o in MAX_ORGANS:
		for k in SPINE_BINS:
			var bin: = o * SPINE_BINS + k
			if spine[bin] > 0 and spine_in[bin] == spine[bin]:
				cuts[o] = float(k) / SPINE_BINS
				break
	meal.left = 0
	for i in points.size():
		var o: = int(tags[i].x) % LandPlants.BRANCH if tags[i].x >= 0.0 else -1
		var cut: = cuts[o] if o >= 0 and o < MAX_ORGANS else 2.0
		var here: = inside[i] == 0 and tags[i].y <= cut + 0.0001
		meal.alive[i] = 1 if here else 0
		if here:
			meal.left += 1
	var holes: Array[Vector4] = []
	for b in meal.bites:
		holes.append(Vector4(b.c.x, b.c.y, b.c.z, float(b.r)))
	while holes.size() < MAX_BITES:
		holes.append(Vector4.ZERO)
	var packed: Array[Vector4] = []
	for k in int(MAX_ORGANS / 4.0):
		packed.append(Vector4(cuts[k * 4], cuts[k * 4 + 1], cuts[k * 4 + 2], cuts[k * 4 + 3]))
	meal.material.set_shader_parameter(&"bites", holes)
	meal.material.set_shader_parameter(&"bite_count", meal.bites.size())
	meal.material.set_shader_parameter(&"cuts", packed)



func _merge(meal: Meal) -> void :
	var best_i: = 0
	var best_j: = 1
	var best: = Vector4.ZERO
	var growth: = INF
	for i in meal.bites.size():
		var a: = Vector4(meal.bites[i].c.x, meal.bites[i].c.y, meal.bites[i].c.z, float(meal.bites[i].r))
		for j in range(i + 1, meal.bites.size()):
			var b: = Vector4(meal.bites[j].c.x, meal.bites[j].c.y, meal.bites[j].c.z, float(meal.bites[j].r))
			var e: = CarcassField._enclosing(a, b)
			var g: = e.w - maxf(a.w, b.w)
			if g < growth:
				growth = g
				best = e
				best_i = i
				best_j = j
	var at: = maxf(float(meal.bites[best_i].at), float(meal.bites[best_j].at))
	meal.bites[best_i] = {"c": Vector3(best.x, best.y, best.z), "r0": best.w, "r": best.w, "at": at}
	meal.bites.remove_at(best_j)



func _spray(at: Vector3, size: float, color: Color) -> void :
	if not is_inside_tree():
		return
	var bits: = CPUParticles3D.new()
	bits.one_shot = true
	bits.emitting = false
	bits.amount = 8
	bits.lifetime = 0.5
	bits.explosiveness = 0.95
	bits.local_coords = false
	var mesh: = QuadMesh.new()
	mesh.size = Vector2(size * 0.3, size * 0.18)
	var mat: = StandardMaterial3D.new()
	mat.albedo_color = color.lightened(0.1)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material = mat
	bits.mesh = mesh
	bits.direction = Vector3.UP
	bits.spread = 80.0
	bits.initial_velocity_min = size * 2.0
	bits.initial_velocity_max = size * 4.0
	bits.gravity = Vector3(0.0, - size * 18.0, 0.0)
	bits.angular_velocity_min = -360.0
	bits.angular_velocity_max = 360.0
	add_child(bits)
	bits.global_position = at
	bits.emitting = true
	get_tree().create_timer(1.0).timeout.connect(bits.queue_free)
