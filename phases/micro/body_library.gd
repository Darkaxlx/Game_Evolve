class_name BodyLibrary
extends RefCounted





const VARIANTS: = 6

static var _built: Dictionary = {}
static var _queue: Array[Array] = []



static func random_index(def: CreatureDef) -> int:
	var slots: = _slots(def)
	var ready: Array[int] = []
	for i in slots.size():
		if slots[i] != null:
			ready.append(i)
	if ready.is_empty():
		get_variant(def, 0)
		return 0
	return ready.pick_random()


static func get_variant(def: CreatureDef, index: int) -> BodyVariant:
	var slots: = _slots(def)
	var i: = clampi(index, 0, VARIANTS - 1)
	if slots[i] == null:
		slots[i] = _make(def, i)
	return slots[i]



static func process_queue() -> void :
	while not _queue.is_empty():
		var job: Array = _queue.pop_front()
		var def: CreatureDef = job[0]
		var slots: = _slots(def)
		var i: int = job[1]
		if slots[i] == null:
			slots[i] = _make(def, i)
			return



static func prewarm(defs: Array) -> void :
	for def: CreatureDef in defs:
		_slots(def)


static func _slots(def: CreatureDef) -> Array:
	if not _built.has(def.id):
		var slots: = []
		slots.resize(VARIANTS)
		_built[def.id] = slots
		for i in range(1, VARIANTS):
			_queue.append([def, i])
	return _built[def.id]


static func _make(def: CreatureDef, index: int) -> BodyVariant:
	var template: = def.body_plan if def.body_plan != null else _fallback()
	var rng: = RandomNumberGenerator.new()
	rng.seed = hash("%s:%d" % [def.id, index])
	var amount: = def.body_variation * (0.4 if index == 0 else 1.0)
	var plan: = normalized(BodyVariator.vary(template, rng, amount))
	var v: = BodyVariant.build(plan, clampf(plan.extent() / 22.0, 0.05, 0.14))
	v.index = index
	v.hue_shift = rng.randfn(0.0, 0.02 + 0.03 * def.body_variation)
	v.value_mult = clampf(1.0 + rng.randfn(0.0, 0.08), 0.8, 1.2)
	return v




static func normalized(plan: BodyPlan) -> BodyPlan:
	var cell: = clampf(plan.extent() / 45.0, 0.02, 0.06)
	var r: = BodyMesher.raster(plan, cell)
	if r.is_empty():
		return plan
	var area: = BodyField.area_of(r.dist, cell)
	return plan.scaled(sqrt(PI / area)) if area > 0.0 else plan


static func _fallback() -> BodyPlan:
	var plan: = BodyPlan.new()
	plan.strokes.append(PackedVector3Array([Vector3(0.0, -0.1, 1.0), Vector3(0.0, 0.1, 1.0)]))
	plan.stroke_flags.append(0)
	return plan



static func tint(c: Color, v: BodyVariant) -> Color:
	return Color.from_hsv(fposmod(c.h + v.hue_shift, 1.0), c.s, clampf(c.v * v.value_mult, 0.0, 1.0), c.a)
