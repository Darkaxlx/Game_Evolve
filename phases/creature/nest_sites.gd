class_name NestSites
extends Node3D























signal seen(species: CreatureDef)

signal display_shown(display: StringName)


signal answered(result: StringName, display: StringName, gain: float)
signal allied(species: CreatureDef, at: Vector2)
signal raided(species: CreatureDef, at: Vector2)
signal species_allied(species: CreatureDef)
signal species_extinct(species: CreatureDef)

signal betrayed(species: CreatureDef, at: Vector2)

const DISPLAYS: Array[StringName] = [&"sing", &"dance", &"charm", &"pose"]
const SEED: = 4041

const SPACING_RADII: = 140.0
const CHANCE: = 0.55



const GAP_SHARE: = 0.8
const GAP_GATE_RADII: = 40.0

const MEMBER_SPREAD: = 2.2
const LEASH_RADII: = 4.0

const MOUND_RADII: = 2.4

const NOTICE_RADII: = 7.0


const APPROACH_TIME: = 1.6
const WINDOW: = 4.5
const PAUSE: = 1.4
const PERFORM_SECONDS: = 1.8
const TRUST_FULL: = 100.0
const TRUST_PER_LEVEL: = 6.0
const WRONG_COST: = 6.0
const LATE_COST: = 3.0

const HOSTILE_TIME: = 45.0

const REGROW_SECONDS: = 240.0

const NESTS_FOR_FATE: = 3

const ALLY_DNA: = 12.0
const RAID_DNA: = 10.0
const SPECIES_ALLIED_DNA: = 40.0
const EXTINCT_DNA: = 60.0
const EGG_CLUTCHES: = 3

const BUILD_SHARE: = 1.0
const DROP_SHARE: = 1.3
const SCAN_INTERVAL: = 0.5

var creatures: LandCreatureField
var food_field: FoodField
var player: Organism
var tuning: CreaturePhaseDef

var height_at: Callable

var dry: Callable
var zones: ZoneMap
var tier: = 1

var gate_radius: = 1.0

var kin_nest: = Vector2.INF

var skill_levels: Callable

var auto_answer_delay: = 0.0

var clutch_food: FoodDef

var paused: = false



var states: = {}

var _live: = {}

var _exchange: = {}
var _scan: = 0.0


func _ready() -> void :
	if creatures != null:
		creatures.harmed.connect(_on_harmed)


func _process(delta: float) -> void :
	if player == null or creatures == null:
		return
	var dt: = TimeManager.sim_delta(delta)
	_scan -= delta
	if _scan <= 0.0:
		_scan = SCAN_INTERVAL
		_refresh_sites()
	for key in _live.keys():
		_update_site(_live[key], dt)
	_update_exchange(dt)





func species() -> Array[CreatureDef]:
	var out: Array[CreatureDef] = []
	for def: CreatureDef in ContentDB.for_phase(&"CreatureDef", &"creature"):
		if def.nesting and def.min_tier <= tier:
			out.append(def)
	return out



func cell_size(def: CreatureDef) -> float:
	return SPACING_RADII * tuning.radius_for_mass(def.size)


static func site_key(def: CreatureDef, cell: Vector2i) -> String:
	return "%s:%d:%d" % [def.id, cell.x, cell.y]




func site_in_cell(def: CreatureDef, cell: Vector2i) -> Dictionary:
	var cache_key: = "%s|%d|%d|%s" % [site_key(def, cell), tier, states.size(), kin_nest]
	if _sites.has(cache_key):
		return _sites[cache_key]
	if _sites.size() > 4000:
		_sites.clear()
	var found: = _site_in_cell(def, cell)
	_sites[cache_key] = found
	return found


var _sites: = {}


func _site_in_cell(def: CreatureDef, cell: Vector2i) -> Dictionary:
	var site: = _candidate(def, cell)
	if site.is_empty():
		return {}


	var at: Vector2 = site.at
	for other in species():
		var gap: = maxf(GAP_SHARE * maxf(cell_size(def), cell_size(other)), GAP_GATE_RADII * gate_radius)
		var size: = cell_size(other)
		var lo: = Vector2i(floori((at.x - gap) / size), floori((at.y - gap) / size))
		var hi: = Vector2i(floori((at.x + gap) / size), floori((at.y + gap) / size))
		for x in range(lo.x, hi.x + 1):
			for y in range(lo.y, hi.y + 1):
				if other == def and Vector2i(x, y) == cell:
					continue
				var rival: = _candidate(other, Vector2i(x, y), false)
				if rival.is_empty() or (rival.at as Vector2).distance_to(at) >= gap or float(rival.priority) <= float(site.priority):
					continue
				if not _candidate(other, Vector2i(x, y)).is_empty():
					return {}
	return {"at": at, "full": site.full}





static func _matters(state: Dictionary) -> bool:
	return str(state.get("state", "")) != "" or float(state.get("trust", 0.0)) > 0.0 or int(state.get("left", -1)) >= 0



func _candidate(def: CreatureDef, cell: Vector2i, checked: = true) -> Dictionary:
	var key: = site_key(def, cell)
	var rng: = RandomNumberGenerator.new()
	rng.seed = hash("%d:%s" % [SEED, key])
	if rng.randf() > CHANCE:
		return {}
	var size: = cell_size(def)
	var at: = (Vector2(cell) + Vector2(rng.randf_range(0.15, 0.85), rng.randf_range(0.15, 0.85))) * size
	var full: = rng.randi_range(def.nest_members.x, maxi(def.nest_members.x, def.nest_members.y))
	var priority: = rng.randf() + (1.0 if _matters(states.get(key, {})) else 0.0)
	if not checked:
		return {"at": at, "full": full, "priority": priority}
	if zones != null and not def.zones.is_empty():
		var zone: = zones.zone_at(at)
		if zone == null or not def.zones.has(zone.id):
			return {}
	if dry.is_valid() and not (dry.call(at) == true):
		return {}
	if kin_nest != Vector2.INF and at.distance_to(kin_nest) < size * 0.35:
		return {}
	return {"at": at, "full": full, "priority": priority}



func _refresh_sites() -> void :
	var center: = player.plane_position()
	var build_r: = creatures.active_radius * BUILD_SHARE
	var drop_r: = creatures.active_radius * DROP_SHARE
	for key in _live.keys():
		var site: Dictionary = _live[key]
		if (site.at as Vector2).distance_to(center) > drop_r and not _is_exchanging(key):
			_unbuild(site)
	for def in species():
		var size: = cell_size(def)
		var lo: = Vector2i(floori((center.x - build_r) / size), floori((center.y - build_r) / size))
		var hi: = Vector2i(floori((center.x + build_r) / size), floori((center.y + build_r) / size))
		for x in range(lo.x, hi.x + 1):
			for y in range(lo.y, hi.y + 1):
				var key: = site_key(def, Vector2i(x, y))
				if _live.has(key):
					continue
				var state: Dictionary = states.get(key, {})
				var found: = site_in_cell(def, Vector2i(x, y))


				if state.has("at") and _matters(state):
					found = {"at": Vector2(float(state.at[0]), float(state.at[1])), "full": int(found.get("full", def.nest_members.y))}
				if found.is_empty() or (found.at as Vector2).distance_to(center) > build_r:
					continue
				if is_extinct(def) and not (state.has("at") and _matters(state)):
					continue
				_build(key, def, found.at, int(found.full))


func _build(key: String, def: CreatureDef, at: Vector2, full: int) -> void :
	var member_size: = clampf(player.size, def.size_min, def.size_max)
	var r: = tuning.radius_for_mass(member_size)
	var node: = Node3D.new()
	node.name = "Den_" + key.replace(":", "_")
	var mound: = MeshInstance3D.new()
	var torus: = TorusMesh.new()
	torus.inner_radius = 0.6
	torus.outer_radius = 1.0
	torus.rings = 20
	torus.ring_segments = 8
	mound.mesh = torus
	mound.scale = Vector3(1.0, 0.3, 1.0)
	var mat: = StandardMaterial3D.new()
	mat.albedo_color = def.body_color.lerp(Color(0.55, 0.45, 0.32), 0.6)
	mat.roughness = 1.0
	mound.material_override = mat
	node.add_child(mound)
	node.scale = Vector3.ONE * r * MOUND_RADII
	node.position = Vector3(at.x, _ground(at), at.y)
	add_child(node)

	var label: = WorldLabel.new()
	label.height = r * 0.35
	label.position = node.position + Vector3.UP * r * 2.6
	add_child(label)
	var site: = {"key": key, "def": def, "at": at, "node": node, "label": label, "mound": mound, "members": [], 
		"full": full, "radius": r * MOUND_RADII, "member_size": member_size, "hostile": 0.0}
	_live[key] = site
	var state: = state_of(key)
	if state.state == "allied" or (state.state == "" and not is_extinct(def)):
		for i in members_left(key, full):
			_spawn_member(site, i)
	_dress(site)


func _unbuild(site: Dictionary) -> void :
	if _exchange.get("key", "") == site.key:
		_end_exchange()
	for c: Organism in site.members:
		creatures.remove(c)
	(site.node as Node).queue_free()
	(site.label as Node).queue_free()
	_live.erase(site.key)


func _spawn_member(site: Dictionary, i: int) -> Organism:
	var def: CreatureDef = site.def
	var size: = clampf(float(site.member_size) * randf_range(0.88, 1.12), def.size_min, def.size_max)
	var r: = tuning.radius_for_mass(size)
	var angle: = TAU * (float(i) + randf_range(-0.25, 0.25)) / maxf(float(site.full), 1.0)
	var p: Vector2 = (site.at as Vector2) + Vector2.from_angle(angle) * (float(site.radius) + r * MEMBER_SPREAD * 0.5)
	var c: = creatures.spawn_at(def, size, p)
	c.set_meta(&"resident", true)
	c.set_meta(&"nest_site", site.key)
	var brain: = c.brain as CreatureAIBrain
	brain.defends = true
	brain.leash = site.at
	brain.leash_radius = float(site.radius) + r * LEASH_RADII
	var state: = state_of(site.key)
	if state.state == "allied" or is_allied_species(def):
		c.set_meta(&"friendly", true)
		brain.calm = true
	elif float(site.hostile) > 0.0:
		brain.on_hit(player)
	else:
		c.set_meta(&"spared", true)
		brain.calm = true
	(site.members as Array).append(c)
	return c



func _dress(site: Dictionary) -> void :
	var state: = state_of(site.key)
	var def: CreatureDef = site.def
	var label: WorldLabel = site.label
	var node: Node3D = site.node
	var mound: MeshInstance3D = site.mound
	var title: = "%s nest" % def.get_title()
	node.remove_from_group(&"hud_marker")
	if state.state == "raided" or (is_extinct(def) and state.state != "allied"):
		label.text = "%s (%s)" % [title, "extinct" if is_extinct(def) else "raided"]
		label.modulate = Color(0.7, 0.7, 0.7, 0.8)
		mound.scale = Vector3(1.0, 0.12, 1.0)
		(mound.material_override as StandardMaterial3D).albedo_color = Color(0.32, 0.28, 0.24)
		return
	if state.state == "allied":
		label.text = "%s · allied" % title
		label.modulate = Color(0.6, 1.0, 0.65)
		node.set_meta(&"marker_kind", &"den_allied")
	else:
		var trust: = float(state.trust)
		label.text = title if trust <= 0.0 else "%s · trust %d%%" % [title, roundi(trust / TRUST_FULL * 100.0)]
		label.modulate = Color(1.0, 0.55, 0.45) if float(site.hostile) > 0.0 else Color(1.0, 0.95, 0.85)
		node.set_meta(&"marker_kind", &"den")
	if state.get("seen", false) == true:
		node.add_to_group(&"hud_marker")


func _update_site(site: Dictionary, dt: float) -> void :
	var key: String = site.key
	var state: = state_of(key)
	var members: Array = site.members

	for i in range(members.size() - 1, -1, -1):
		var c: Organism = members[i]
		if creatures.is_live(c):
			continue
		members.remove_at(i)
		if state.state == "raided":
			continue
		var left: = members_left(key, int(site.full)) - 1
		_put(key, "left", maxi(left, 0))
		if left <= 0 and float(site.hostile) > 0.0 and state.state == "":
			_raid(site)
			return
	if not (state.get("seen", false) == true) and (site.at as Vector2).distance_to(player.plane_position()) < creatures.view_radius:
		_put(key, "seen", true)
		_put(key, "at", [(site.at as Vector2).x, (site.at as Vector2).y])
		_dress(site)
		seen.emit(site.def)
	if float(site.hostile) > 0.0:
		site.hostile = float(site.hostile) - dt
		if float(site.hostile) <= 0.0:

			site.hostile = 0.0
			for c: Organism in members:
				if creatures.is_live(c) and state.state == "":
					c.set_meta(&"spared", true)
					(c.brain as CreatureAIBrain).calm = true
			_dress(site)
	elif state.state == "allied" or (state.state == "" and not is_extinct(site.def)):
		_regrow(site)



func _regrow(site: Dictionary) -> void :
	var key: String = site.key
	var full: = int(site.full)
	var left: = members_left(key, full)
	if left >= full:
		if float(state_of(key).regrow) > 0.0:
			_put(key, "regrow", 0.0)
		return
	var now: = Time.get_unix_time_from_system()
	var due: = float(state_of(key).regrow)
	if due <= 0.0:
		_put(key, "regrow", now + REGROW_SECONDS)
	elif now >= due:
		_put(key, "left", left + 1)
		_put(key, "regrow", now + REGROW_SECONDS if left + 1 < full else 0.0)
		_spawn_member(site, left)



func members_left(key: String, full: int) -> int:
	var left: = int(state_of(key).left)
	return full if left < 0 else mini(left, full)




func _on_harmed(c: Organism) -> void :
	if not c.has_meta(&"nest_site"):
		return
	var site: Dictionary = _live.get(str(c.get_meta(&"nest_site")), {})
	if site.is_empty() or state_of(site.key).state != "":
		return
	provoke(site.key)





func betray(key: String) -> void :
	if str(state_of(key).get("state", "")) != "allied":
		return
	var site: Dictionary = _live.get(key, {})
	var def: CreatureDef = site.get("def") if not site.is_empty() else null
	var was_species: = def != null and is_allied_species(def)
	_put(key, "state", "")
	_put(key, "trust", 0.0)
	if not site.is_empty():
		for c: Organism in site.members:
			if creatures.is_live(c) and c.has_meta(&"friendly"):
				c.remove_meta(&"friendly")
		provoke(key)
		var at: Vector2 = site.at
		betrayed.emit(def, at)
		EventBus.toast_requested.emit("You turned on the %s. Their nest is no longer your ally%s." % [_plural(def), 
			"; the %s are no longer your allies" % _plural(def) if was_species else ""])



func provoke(key: String) -> void :
	var site: Dictionary = _live.get(key, {})
	if site.is_empty():
		return
	var first: = float(site.hostile) <= 0.0
	site.hostile = HOSTILE_TIME
	_put(key, "trust", 0.0)
	if _exchange.get("key", "") == key:
		_end_exchange()
	for c: Organism in site.members:
		if not creatures.is_live(c):
			continue
		if c.has_meta(&"spared"):
			c.remove_meta(&"spared")
		var brain: = c.brain as CreatureAIBrain
		brain.calm = false
		brain.on_hit(player)
	_dress(site)
	if first:
		EventBus.toast_requested.emit("The %s defend their nest! Defeat them all to raid it." % _plural(site.def))


func _raid(site: Dictionary) -> void :
	var def: CreatureDef = site.def
	var at: Vector2 = site.at
	_put(site.key, "state", "raided")
	_put(site.key, "left", 0)
	_put(site.key, "trust", 0.0)
	_put(site.key, "seen", true)
	_put(site.key, "at", [at.x, at.y])
	site.hostile = 0.0
	var dna: = RAID_DNA * tier * Stats.get_value(&"dna_gain_mult")
	Economy.add(&"dna", dna, &"raid")
	GameState.add_lifetime(&"nests_raided", 1.0)
	if clutch_food != null and food_field != null:
		for i in EGG_CLUTCHES:
			var to: = at + Vector2.from_angle(TAU * i / EGG_CLUTCHES + randf_range(-0.3, 0.3)) * float(site.radius) * randf_range(0.2, 0.6)
			food_field.spill(clutch_food, at, to, -1.0, 0.0, 1.0, 0.5)
	_dress(site)
	EventBus.toast_requested.emit("Nest raided: +%s DNA, and Egg Clutches to eat. (%d of %d %s nests)" % [
		NumberFormatter.format(dna), count(def, "raided"), NESTS_FOR_FATE, def.get_title()])
	raided.emit(def, at)
	if count(def, "raided") == NESTS_FOR_FATE:
		var big: = EXTINCT_DNA * tier * Stats.get_value(&"dna_gain_mult")
		Economy.add(&"dna", big, &"extinction")
		GameState.add_lifetime(&"species_extinct", 1.0)
		for other in _live.values():
			if other.def == def and other.key != site.key:
				for c: Organism in other.members:
					creatures.remove(c)
				(other.members as Array).clear()
				_dress(other)
		EventBus.caption_requested.emit("The last %s nest is gone." % def.get_title(), 4.0)
		EventBus.toast_requested.emit("The %s are extinct: +%s DNA. Trophy: %s" % [_plural(def), NumberFormatter.format(big), def.trophy_text])
		species_extinct.emit(def)
	SaveManager.request_save()





func exchange() -> Dictionary:
	if _exchange.is_empty():
		return {}
	var site: Dictionary = _live.get(_exchange.key, {})
	if site.is_empty():
		return {}
	return {"species": site.def, "display": _exchange.display, "phase": _exchange.phase, "left": _exchange.left, 
		"window": WINDOW, "trust": float(state_of(_exchange.key).trust) / TRUST_FULL}


func _is_exchanging(key: String) -> bool:
	return _exchange.get("key", "") == key


func _update_exchange(dt: float) -> void :
	if _exchange.is_empty():
		if not paused and not player.frozen:
			_maybe_start()
		return
	var site: Dictionary = _live.get(_exchange.key, {})
	var member: Organism = _exchange.member
	if site.is_empty() or paused or player.frozen or not creatures.is_live(member) or float(site.hostile) > 0.0\
	or state_of(site.key).state != ""\
	or (site.at as Vector2).distance_to(player.plane_position()) > _notice_range(site) * 1.4:
		_end_exchange()
		return
	_exchange.left = float(_exchange.left) - dt
	match _exchange.phase:
		&"approach":
			var brain: = member.brain as CreatureAIBrain
			if float(_exchange.left) <= 0.0 or member.plane_position().distance_to(brain.stand_at) < member.radius * 0.5:
				_perform()
		&"perform":
			if float(_exchange.auto) > 0.0:
				_exchange.auto = float(_exchange.auto) - dt
				if float(_exchange.auto) <= 0.0:
					answer(_exchange.display)
					return
			if float(_exchange.left) <= 0.0:
				_add_trust(site, - LATE_COST)
				answered.emit(&"late", _exchange.display, - LATE_COST)
				_pause()
		&"pause":
			if float(_exchange.left) <= 0.0:
				_perform()



func _maybe_start() -> void :
	var best: Dictionary = {}
	var best_d: = INF
	for site in _live.values():
		if not _befriendable(site):
			continue
		var d: = (site.at as Vector2).distance_to(player.plane_position())
		if d < _notice_range(site) and d < best_d:
			best = site
			best_d = d
	if best.is_empty():
		return
	var member: Organism = null
	for c: Organism in best.members:
		if creatures.is_live(c) and (member == null or c.plane_position().distance_to(player.plane_position())
				< member.plane_position().distance_to(player.plane_position())):
			member = c
	if member == null:
		return
	var brain: = member.brain as CreatureAIBrain
	var from: = member.plane_position() - player.plane_position()
	var dir: = from.normalized() if from.length_squared() > 1e-06 else Vector2.UP
	brain.stand_at = player.plane_position() + dir * (player.bound_radius() + member.radius * 1.4)
	brain.face = player
	_exchange = {"key": best.key, "member": member, "display": &"", "phase": &"approach", "left": APPROACH_TIME, "auto": 0.0}


func _befriendable(site: Dictionary) -> bool:
	return state_of(site.key).state == "" and float(site.hostile) <= 0.0 and not is_extinct(site.def)\
	and not (site.members as Array).is_empty()


func _notice_range(site: Dictionary) -> float:
	return float(site.radius) + player.radius * NOTICE_RADII



func _perform() -> void :
	var site: Dictionary = _live[_exchange.key]
	var display: = pick_display(site.def, _levels())
	_exchange.display = display
	_exchange.phase = &"perform"
	_exchange.left = WINDOW
	var level: = int(_levels().get(display, 0))
	_exchange.auto = maxf(auto_answer_delay, 0.5) if auto_answer_delay > 0.0 and level > 0 else 0.0
	var member: Organism = _exchange.member
	if member.body is CreatureBody:
		(member.body as CreatureBody).perform(display, PERFORM_SECONDS)
	display_shown.emit(display)


func _pause() -> void :
	_exchange.phase = &"pause"
	_exchange.left = PAUSE
	_exchange.display = &""
	display_shown.emit(&"")


func _end_exchange() -> void :
	if _exchange.is_empty():
		return
	var member: Organism = _exchange.member
	if creatures.is_live(member):
		var brain: = member.brain as CreatureAIBrain
		brain.stand_at = Vector2.INF
		brain.face = null
	_exchange = {}
	display_shown.emit(&"")



func answer(display: StringName) -> float:
	if _exchange.is_empty() or _exchange.phase != &"perform":
		return 0.0
	var site: Dictionary = _live[_exchange.key]
	var asked: StringName = _exchange.display
	var gain: = 0.0
	var result: = &"wrong"
	if display == asked:
		gain = trust_gain(site.def, asked, _levels()) * Stats.get_value(&"trust_mult")
		result = &"liked" if gain > 0.0 else &"no_level"
	else:
		gain = - WRONG_COST
	_add_trust(site, gain)
	answered.emit(result, display, gain)
	if not _exchange.is_empty():
		_pause()
	return gain


func _add_trust(site: Dictionary, amount: float) -> void :
	var trust: = clampf(float(state_of(site.key).trust) + amount, 0.0, TRUST_FULL)
	_put(site.key, "trust", trust)
	_dress(site)
	if trust >= TRUST_FULL:
		_ally(site)


func _ally(site: Dictionary) -> void :
	var def: CreatureDef = site.def
	_end_exchange()
	_put(site.key, "state", "allied")
	_put(site.key, "seen", true)
	_put(site.key, "at", [(site.at as Vector2).x, (site.at as Vector2).y])
	for c: Organism in site.members:
		if creatures.is_live(c):
			if c.has_meta(&"spared"):
				c.remove_meta(&"spared")
			c.set_meta(&"friendly", true)
			(c.brain as CreatureAIBrain).calm = true
	var dna: = ALLY_DNA * tier * Stats.get_value(&"dna_gain_mult")
	Economy.add(&"dna", dna, &"alliance")
	GameState.add_lifetime(&"nests_allied", 1.0)
	_dress(site)
	EventBus.toast_requested.emit("The %s accept you: +%s DNA, and they share their food from now on. (%d of %d nests)" % [
		_plural(def), NumberFormatter.format(dna), count(def, "allied"), NESTS_FOR_FATE])
	allied.emit(def, site.at)
	if count(def, "allied") == NESTS_FOR_FATE:
		var big: = SPECIES_ALLIED_DNA * tier * Stats.get_value(&"dna_gain_mult")
		Economy.add(&"dna", big, &"alliance")
		GameState.add_lifetime(&"species_allied", 1.0)
		EventBus.caption_requested.emit("The %s are your allies." % _plural(def), 4.0)
		EventBus.toast_requested.emit("All the %s are your allies: +%s DNA, more of their food, and they never flee from you." % [
			_plural(def), NumberFormatter.format(big)])
		for other in _live.values():
			if other.def == def:
				for c: Organism in other.members:
					if creatures.is_live(c):
						c.set_meta(&"friendly", true)
		species_allied.emit(def)
	SaveManager.request_save()


func _levels() -> Dictionary:
	return skill_levels.call() if skill_levels.is_valid() else {}




static func pick_display(def: CreatureDef, levels: Dictionary) -> StringName:
	var total: = 0.0
	var weights: Array[float] = []
	for d in DISPLAYS:
		var w: = def.liking(d) * (1.0 if int(levels.get(d, 0)) > 0 else 0.25)
		weights.append(w)
		total += w
	var roll: = randf() * total
	for i in DISPLAYS.size():
		roll -= weights[i]
		if roll <= 0.0:
			return DISPLAYS[i]
	return DISPLAYS[-1]



static func trust_gain(def: CreatureDef, display: StringName, levels: Dictionary) -> float:
	return float(levels.get(display, 0)) * def.liking(display) * TRUST_PER_LEVEL





func state_of(key: String) -> Dictionary:
	var s: Dictionary = states.get(key, {})
	return {"trust": float(s.get("trust", 0.0)), "state": str(s.get("state", "")), "left": int(s.get("left", -1)), 
		"seen": (s.get("seen", false) == true), "regrow": float(s.get("regrow", 0.0))}


func _put(key: String, field: String, value: Variant) -> void :
	if not states.has(key):
		states[key] = {}
	states[key][field] = value



func count(def: CreatureDef, state: String) -> int:
	var prefix: = String(def.id) + ":"
	var n: = 0
	for key: String in states:
		if key.begins_with(prefix) and str(states[key].get("state", "")) == state:
			n += 1
	return n



func allied_counts() -> Dictionary:
	var out: = {}
	for key: String in states:
		if str(states[key].get("state", "")) == "allied":
			var id: = StringName(key.get_slice(":", 0))
			out[id] = int(out.get(id, 0)) + 1
	return out


func is_extinct(def: CreatureDef) -> bool:
	return count(def, "raided") >= NESTS_FOR_FATE


func is_allied_species(def: CreatureDef) -> bool:
	return count(def, "allied") >= NESTS_FOR_FATE



func seen_species() -> Array[CreatureDef]:
	var ids: = {}
	for key: String in states:
		if states[key].get("seen", false) == true:
			ids[StringName(key.get_slice(":", 0))] = true
	var out: Array[CreatureDef] = []
	for id in ids:
		var def: = ContentDB.get_def(&"CreatureDef", id) as CreatureDef
		if def != null:
			out.append(def)
	return out



func live_sites() -> Array:
	return _live.values()




func social_point(radius: float) -> Vector2:
	var best: = Vector2.INF
	var best_d: = radius
	for site in _live.values():
		if not _befriendable(site) or not (state_of(site.key).get("seen", false) == true):
			continue
		var d: = (site.at as Vector2).distance_to(player.plane_position())
		if d < best_d:
			best_d = d
			var away: = player.plane_position() - (site.at as Vector2)
			away = away.normalized() if away.length_squared() > 1e-06 else Vector2.DOWN
			best = (site.at as Vector2) + away * (float(site.radius) + player.radius * 3.0)
	return best


func to_dict() -> Dictionary:
	return states.duplicate(true)


func from_dict(d: Dictionary) -> void :
	states = {}
	for key in d:
		if d[key] is Dictionary:
			states[str(key)] = (d[key] as Dictionary).duplicate(true)



func rebuild() -> void :
	_sites.clear()
	for site in _live.values():
		_unbuild(site)
	_scan = 0.0


static func _plural(def: CreatureDef) -> String:
	var t: = def.get_title()
	return t + ("es" if t.ends_with("h") or t.ends_with("s") else "s")


func _ground(p: Vector2) -> float:
	return float(height_at.call(p)) if height_at.is_valid() else 0.0
