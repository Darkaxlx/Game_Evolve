class_name LandEvents
extends Node3D


























signal beetle_caught(dna: float)

signal hurt(fraction: float)

signal tar_burst(fraction: float)
signal epic_defeated(species: CreatureDef, at: Vector2, size: float)
signal quarry_downed(species: CreatureDef, at: Vector2, size: float, dna: float)


const DROP_DISTANCE: = Vector2(5.0, 9.0)
const BEETLE_DISTANCE: = Vector2(6.0, 10.0)

const BEETLE_NOTICE_RADII: = 5.0
const BEETLE_HOP_RADII: = 3.0
const BEETLE_HOP_TIME: = 0.35
const BEETLE_REST: = 0.7
const BEETLE_SIZE_RADII: = 0.32

const ROGUE_MASS: = Vector2(1.0, 1.25)
const EPIC_MASS: = 5.0


const STAMPEDE_LENGTH: = 44.0
const STAMPEDE_WIDTH: = 4.5
const STAMPEDE_WARNING: = 2.6
const STAMPEDE_MASS: = 1.2
const LANE_SHADER: = preload("res://phases/micro/shaders/lunge_lane.gdshader")


const QUARRY_MASS: = Vector2(1.3, 1.6)
const QUARRY_HP: = 2.0
const TRACK_EVERY: = 1.2
const TRACK_LIFE: = 40.0
const MAX_TRACKS: = 32
var player: Organism

var diet: StringName = &""
var food_field: FoodField
var creatures: LandCreatureField
var zones: ZoneMap

var height_at: Callable

var tier: = 1

var paused: = false

var _defs: Array[EventDef] = []
var _timers: = {}
var _fruit: FoodDef
var _markers: Array[Dictionary] = []
var _beetles: Array[Dictionary] = []
var _epic: Organism
var _epic_left: = 0.0
var _epic_at: = Vector2.ZERO
var _rocks: Array[Dictionary] = []
var _stampedes: Array[Dictionary] = []
var _seeps: Array[Dictionary] = []
var _quarry: Organism
var _quarry_def: EventDef
var _quarry_left: = 0.0
var _quarry_at: = Vector2.ZERO
var _track_timer: = 0.0
var _tracks: Array[Dictionary] = []
var _track_mesh: Mesh
var _track_material: StandardMaterial3D


func _ready() -> void :
	for def in ContentDB.for_phase(&"EventDef", &"creature"):
		_defs.append(def as EventDef)
		_timers[def.id] = randf_range((def as EventDef).interval_min * 0.4, (def as EventDef).interval_min) / maxf(Stats.get_value(&"event_rate_mult"), 0.1)
	_fruit = ContentDB.get_def(&"FoodDef", &"fallen_fruit") as FoodDef
	if food_field != null:
		if _fruit != null:
			food_field.register_drop(_fruit, 64)
		for def in _defs:
			if def.treasure != null:
				food_field.register_drop(def.treasure, 32)


func _process(delta: float) -> void :
	var dt: = TimeManager.sim_delta(delta)
	if player == null:
		return
	if not paused:
		for def in _defs:
			if def.min_tier > tier:
				continue
			_timers[def.id] = float(_timers[def.id]) - dt
			if float(_timers[def.id]) <= 0.0:
				if def.zone != &"" and (zones == null or not zones.is_in(player.plane_position(), def.zone)):
					_timers[def.id] = 5.0
					continue

				_timers[def.id] = randf_range(def.interval_min, def.interval_max) / maxf(Stats.get_value(&"event_rate_mult"), 0.1)
				trigger(def.id)
	_update_markers(dt)
	_update_beetles(dt)
	_update_epic(dt)
	_update_rocks(dt)
	_update_stampedes(dt)
	_update_seeps(dt)
	_update_quarry(dt)



func trigger(id: StringName) -> bool:
	var def: = ContentDB.get_def(&"EventDef", id) as EventDef
	if def == null:
		return false
	match id:
		&"fruit_drop":
			_fruit_drop(def)
		&"glow_beetle":
			_glow_beetle(def)
		&"rogue":
			if not _rogue(def):
				return false
		&"epic":
			if not _epic_comes(def):
				return false
		&"warm_rock":
			_warm_rock(def)
		&"stampede":
			if not _stampede(def):
				return false
		&"tar_seep":
			_tar_seep(def)
		&"quarry":
			if not _quarry_comes(def):
				return false
		_:
			return false
	if not def.toast.is_empty():
		EventBus.toast_requested.emit(def.toast)
	EventBus.world_event.emit(id, player.position)
	return true


func live_beetles() -> int:
	return _beetles.size()




func _fruit_drop(def: EventDef) -> void :
	var r: = player.radius
	var at: = player.plane_position() + Vector2.from_angle(randf() * TAU) * randf_range(DROP_DISTANCE.x, DROP_DISTANCE.y) * r
	at = _on_land(at, r * 2.0)
	var spread: = def.radius_radii * r
	for i in def.count + def.treasure_count:
		var food: = _fruit if i < def.count else def.treasure
		if food == null:
			continue
		var to: = at + Vector2.from_angle(randf() * TAU) * spread * sqrt(randf())


		food_field.spill(food, to, to, -1.0, def.duration * 2.0, 1.0, randf_range(0.3, 0.9))
	var marker: = Node3D.new()
	marker.position = Vector3(at.x, _ground(at), at.y)
	marker.set_meta(&"marker_kind", &"fruit")
	marker.add_to_group(&"hud_marker")
	add_child(marker)
	_markers.append({"node": marker, "left": def.duration})


func _update_markers(dt: float) -> void :
	for i in range(_markers.size() - 1, -1, -1):
		var m: Dictionary = _markers[i]
		m.left = float(m.left) - dt
		if float(m.left) <= 0.0:
			(m.node as Node).queue_free()
			_markers.remove_at(i)




func _glow_beetle(def: EventDef) -> void :
	var r: = player.radius
	var at: = player.plane_position() + Vector2.from_angle(randf() * TAU) * randf_range(BEETLE_DISTANCE.x, BEETLE_DISTANCE.y) * r
	at = _on_land(at, r)
	var beetle: = _build_beetle(r * BEETLE_SIZE_RADII)
	beetle.set_meta(&"marker_kind", &"beetle")
	beetle.add_to_group(&"hud_marker")
	add_child(beetle)
	_beetles.append({"node": beetle, "left": def.duration, "value": def.value, "at": at, "from": at, "to": at, 
		"hop": 0.0, "rest": 0.0})
	_place_beetle(_beetles[-1], 0.0)


func _update_beetles(dt: float) -> void :
	var r: = player.radius
	for i in range(_beetles.size() - 1, -1, -1):
		var b: Dictionary = _beetles[i]
		b.left = float(b.left) - dt
		var node: Node3D = b.node
		if float(b.left) <= 0.0:
			node.queue_free()
			_beetles.remove_at(i)
			continue
		var at: Vector2 = b.at
		var to_player: = at - player.plane_position()

		if not player.frozen and to_player.length() < player.bound_radius() + r * BEETLE_SIZE_RADII:
			var dna: = float(b.value) * tier * Stats.get_value(&"dna_gain_mult")
			Economy.add(&"dna", dna, &"event:glow_beetle")
			GameState.add_lifetime(&"glow_beetles", 1.0)
			EventBus.toast_requested.emit("Caught the Glow Beetle: +%s DNA" % NumberFormatter.format(dna))
			EventBus.sound_requested.emit(&"dna")
			beetle_caught.emit(dna)
			node.queue_free()
			_beetles.remove_at(i)
			continue
		if float(b.hop) > 0.0:
			b.hop = float(b.hop) - dt
			var k: = 1.0 - clampf(float(b.hop) / BEETLE_HOP_TIME, 0.0, 1.0)
			b.at = (b.from as Vector2).lerp(b.to, smoothstep(0.0, 1.0, k))
			_place_beetle(b, sin(PI * k) * r * 0.8)
			if float(b.hop) <= 0.0:
				b.rest = BEETLE_REST
			continue
		b.rest = float(b.rest) - dt
		_place_beetle(b, 0.0)
		if float(b.rest) <= 0.0 and to_player.length() < r * BEETLE_NOTICE_RADII:

			var away: = to_player.normalized().rotated(randf_range(-0.7, 0.7)) if to_player.length() > 0.001\
			else Vector2.from_angle(randf() * TAU)
			b.from = at
			b.to = at + away * r * BEETLE_HOP_RADII
			b.hop = BEETLE_HOP_TIME


func _place_beetle(b: Dictionary, lift: float) -> void :
	var at: Vector2 = b.at
	var node: Node3D = b.node
	node.position = Vector3(at.x, _ground(at) + node.scale.y * 0.6 + lift, at.y)
	node.rotation.y += 0.05


func _build_beetle(size: float) -> Node3D:
	var root: = Node3D.new()
	root.scale = Vector3.ONE * size
	var body: = MeshInstance3D.new()
	var shell: = SphereMesh.new()
	shell.radius = 1.0
	shell.height = 1.4
	shell.radial_segments = 12
	shell.rings = 6
	body.mesh = shell
	body.scale = Vector3(0.8, 0.7, 1.1)
	var mat: = StandardMaterial3D.new()
	mat.albedo_color = Color(0.3, 0.9, 0.7)
	mat.emission_enabled = true
	mat.emission = Color(0.4, 1.0, 0.75)
	mat.emission_energy_multiplier = 2.2
	body.material_override = mat
	root.add_child(body)
	var glow: = OmniLight3D.new()
	glow.light_color = Color(0.5, 1.0, 0.8)
	glow.light_energy = 1.2
	glow.omni_range = 6.0
	root.add_child(glow)
	return root



func _on_land(p: Vector2, margin: float) -> Vector2:
	return (zones as LandMap).settle(p, margin) if zones is LandMap else p


func _ground(p: Vector2) -> float:
	return float(height_at.call(p)) if height_at.is_valid() else 0.0





func _predators() -> Array[CreatureDef]:
	var out: Array[CreatureDef] = []
	for def: CreatureDef in ContentDB.for_phase(&"CreatureDef", &"creature"):
		if def.role == CreatureDef.Role.PREDATOR and not def.passive and def.min_tier <= tier and not def.apex\
		and (creatures == null or not creatures.extinct.has(def.id)):
			out.append(def)
	return out


func _rogue(def: EventDef) -> bool:
	if creatures == null:
		return false
	var options: = _predators().filter( func(d: CreatureDef) -> bool: return d.size_max >= player.size * ROGUE_MASS.x * 0.9)
	if options.is_empty():
		options = _predators()
	if options.is_empty():
		return false
	var species: CreatureDef = options[randi() % options.size()]
	var size: = player.size * randf_range(ROGUE_MASS.x, ROGUE_MASS.y)
	var at: = player.plane_position() + Vector2.from_angle(randf() * TAU) * creatures.view_radius * 1.1
	at = _on_land(at, player.radius * 2.0)
	var rogue: = creatures.spawn_elite(species, size, at, def.duration)
	rogue.set_meta(&"rogue_dna", def.value)
	(rogue.brain as CreatureAIBrain).roaming = true
	return true



func epic() -> Organism:
	return _epic if creatures != null and creatures.is_live(_epic) else null


func _epic_comes(def: EventDef) -> bool:
	if creatures == null or epic() != null:
		return false
	var options: = _predators()
	if options.is_empty():
		return false
	var species: CreatureDef = options[randi() % options.size()]
	var at: = player.plane_position() + Vector2.from_angle(randf() * TAU) * creatures.view_radius * 1.3
	at = _on_land(at, player.radius * 3.0)
	_epic = creatures.spawn_at(species, player.size * EPIC_MASS, at)
	_epic.set_meta(&"resident", true)
	_epic.set_meta(&"epic", true)
	_epic.set_meta(&"marker_kind", &"epic")
	_epic.add_to_group(&"hud_marker")
	_epic.add_to_group(&"health_bar")
	(_epic.brain as CreatureAIBrain).roaming = true
	_epic_left = def.duration
	_epic_at = at
	EventBus.caption_requested.emit("The ground shakes.", 3.0)
	return true


func _update_epic(dt: float) -> void :
	if _epic == null:
		return
	if not creatures.is_live(_epic):

		var species: = _epic.creature
		var size: = _epic.size
		_epic = null
		if species != null:
			GameState.add_lifetime(&"epics_defeated", 1.0)
			epic_defeated.emit(species, _epic_at, size)
		return
	_epic_at = _epic.plane_position()
	_epic_left -= dt
	if _epic_left <= 0.0 and _epic_at.distance_to(player.plane_position()) > creatures.view_radius:

		creatures.remove(_epic)
		_epic = null






func _quarry_species() -> Array[CreatureDef]:
	var out: Array[CreatureDef] = []
	for def: CreatureDef in ContentDB.for_phase(&"CreatureDef", &"creature"):
		if def.role == CreatureDef.Role.PREY and not def.nesting and def.min_tier <= tier and not def.apex\
		and (creatures == null or not creatures.extinct.has(def.id)):
			out.append(def)
	return out



func quarry() -> Organism:
	return _quarry if creatures != null and creatures.is_live(_quarry) else null


func _quarry_comes(def: EventDef) -> bool:
	if creatures == null or diet != Diet.CARNIVORE or quarry() != null:
		return false
	var options: = _quarry_species()
	if options.is_empty():
		return false
	var species: CreatureDef = options[randi() % options.size()]
	var at: = player.plane_position() + Vector2.from_angle(randf() * TAU) * creatures.view_radius * 1.2
	at = _on_land(at, player.radius * 2.0)
	_quarry = creatures.spawn_at(species, player.size * randf_range(QUARRY_MASS.x, QUARRY_MASS.y), at)
	_quarry.max_hp *= QUARRY_HP
	_quarry.hp = _quarry.max_hp
	_quarry.set_meta(&"resident", true)
	_quarry.set_meta(&"quarry", true)
	_quarry.set_meta(&"marker_kind", &"quarry")
	_quarry.add_to_group(&"hud_marker")
	_quarry.add_to_group(&"health_bar")
	_quarry_def = def
	_quarry_left = def.duration
	_quarry_at = at
	_track_timer = 0.0
	return true


func _update_quarry(dt: float) -> void :
	_fade_tracks(dt)
	if _quarry == null:
		return
	if not creatures.is_live(_quarry):

		var species: = _quarry.creature
		var size: = _quarry.size
		_quarry = null
		if species != null:
			GameState.add_lifetime(&"quarries_downed", 1.0)
			quarry_downed.emit(species, _quarry_at, size, _quarry_def.value * tier if _quarry_def != null else 0.0)
		return
	_quarry_at = _quarry.plane_position()
	_track_timer -= dt
	if _track_timer <= 0.0:
		_track_timer = TRACK_EVERY
		_add_track(_quarry_at, _quarry.radius, _quarry.velocity)
	_quarry_left -= dt
	if _quarry_left <= 0.0 and _quarry_at.distance_to(player.plane_position()) > creatures.view_radius:
		creatures.remove(_quarry)
		_quarry = null



func _add_track(at: Vector2, radius: float, velocity: Vector2) -> void :
	if _track_mesh == null:
		var disc: = CylinderMesh.new()
		disc.top_radius = 0.5
		disc.bottom_radius = 0.5
		disc.height = 0.02
		disc.radial_segments = 10
		disc.rings = 1
		_track_mesh = disc
		_track_material = StandardMaterial3D.new()
		_track_material.albedo_color = Color(0.22, 0.14, 0.1, 0.75)
		_track_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_track_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var node: = MeshInstance3D.new()
	node.mesh = _track_mesh
	node.material_override = _track_material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	node.rotation.y = - velocity.angle() if velocity.length_squared() > 1e-06 else 0.0
	node.scale = Vector3(radius * 0.55, 1.0, radius * 0.32)
	node.global_position = Vector3(at.x, _ground(at) + radius * 0.02, at.y)
	_tracks.append({"node": node, "left": TRACK_LIFE})
	while _tracks.size() > MAX_TRACKS:
		(_tracks.pop_front().node as Node).queue_free()


func _fade_tracks(dt: float) -> void :
	for i in range(_tracks.size() - 1, -1, -1):
		var t: Dictionary = _tracks[i]
		t.left = float(t.left) - dt
		if float(t.left) <= 0.0:
			(t.node as Node).queue_free()
			_tracks.remove_at(i)




func _warm_rock(def: EventDef) -> void :
	var r: = player.radius
	var at: = player.plane_position() + Vector2.from_angle(randf() * TAU) * randf_range(5.0, 9.0) * r
	at = _on_land(at, r * 3.0)
	var radius: = def.radius_radii * r
	var node: = Node3D.new()
	node.position = Vector3(at.x, _ground(at), at.y)
	var rock: = MeshInstance3D.new()
	var ball: = SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 12
	ball.rings = 6
	rock.mesh = ball
	rock.scale = Vector3(radius * 0.75, radius * 0.22, radius * 0.6)
	var stone: = StandardMaterial3D.new()
	stone.albedo_color = Color(0.62, 0.52, 0.42)
	stone.roughness = 0.9
	stone.emission_enabled = true
	stone.emission = Color(1.0, 0.6, 0.3)
	stone.emission_energy_multiplier = 0.25
	rock.material_override = stone
	node.add_child(rock)
	var glow: = MeshInstance3D.new()
	var disc: = CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.02
	glow.mesh = disc
	var warm: = StandardMaterial3D.new()
	warm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	warm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	warm.albedo_color = Color(1.0, 0.7, 0.35, 0.18)
	glow.material_override = warm
	glow.position.y = 0.04 * r
	node.add_child(glow)
	node.set_meta(&"marker_kind", &"sunbeam")
	node.add_to_group(&"hud_marker")
	add_child(node)
	_rocks.append({"node": node, "at": at, "radius": radius, "left": def.duration})



func in_warm_rock(p: Vector2) -> bool:
	for rock in _rocks:
		if p.distance_to(rock.at) < float(rock.radius):
			return true
	return false


func _update_rocks(dt: float) -> void :
	for i in range(_rocks.size() - 1, -1, -1):
		var rock: Dictionary = _rocks[i]
		rock.left = float(rock.left) - dt
		if float(rock.left) <= 0.0:
			(rock.node as Node).queue_free()
			_rocks.remove_at(i)





func _herd_species() -> Array[CreatureDef]:
	var out: Array[CreatureDef] = []
	for def: CreatureDef in ContentDB.for_phase(&"CreatureDef", &"creature"):
		if def.herd and def.min_tier <= tier and (creatures == null or not creatures.extinct.has(def.id)):
			out.append(def)
	return out


func _stampede(def: EventDef) -> bool:
	var kinds: = _herd_species()
	if creatures == null or kinds.is_empty():
		return false
	var r: = player.radius
	var center: = player.plane_position() + player.facing() * r * randf_range(2.0, 5.0)
	center = _on_land(center, r * 2.0)
	var dir: = Vector2.from_angle(randf() * TAU)
	var half: = STAMPEDE_LENGTH * 0.5 * r
	var lane: = MeshInstance3D.new()
	var plane: = PlaneMesh.new()
	plane.size = Vector2.ONE
	lane.mesh = plane
	var mat: = ShaderMaterial.new()
	mat.shader = LANE_SHADER
	lane.material_override = mat
	lane.position = Vector3(center.x, _ground(center) + 0.04 * r, center.y)
	lane.basis = Basis(Vector3.UP, atan2(dir.x, dir.y)) * Basis.from_scale(Vector3(STAMPEDE_WIDTH * r, 1.0, half * 2.0))
	add_child(lane)
	_stampedes.append({"def": def, "species": kinds[randi() % kinds.size()], "lane": lane, "from": center - dir * half, 
		"to": center + dir * half, "dir": dir, "width": STAMPEDE_WIDTH * r, "t": 0.0, "herd": [], "hit": false})
	return true


func _update_stampedes(dt: float) -> void :
	for i in range(_stampedes.size() - 1, -1, -1):
		var st: Dictionary = _stampedes[i]
		st.t = float(st.t) + dt
		var def: EventDef = st.def
		var t: = float(st.t)
		var lane: MeshInstance3D = st.lane
		(lane.material_override as ShaderMaterial).set_shader_parameter(&"progress", clampf(t / STAMPEDE_WARNING, 0.0, 1.0))
		var herd: Array = st.herd
		if t >= STAMPEDE_WARNING and herd.is_empty() and not (st.get("ran", false) == true):
			st.ran = true
			_release_herd(st)
		var running: = t >= STAMPEDE_WARNING and t < STAMPEDE_WARNING + def.duration
		if running:
			_trample(st)
		if t >= STAMPEDE_WARNING + def.duration:

			for c: Organism in herd:
				if creatures.is_live(c):
					c.steer_override = Callable()
					creatures.remove(c)
			var carrion: = ContentDB.get_def(&"FoodDef", &"shore_carrion") as FoodDef
			if carrion != null and food_field != null:
				for k in 3:
					var p: Vector2 = (st.from as Vector2).lerp(st.to, randf_range(0.3, 0.8))
					p += (st.dir as Vector2).orthogonal() * randf_range(-0.3, 0.3) * float(st.width)
					food_field.spill(carrion, p, p, -1.0, 60.0, 1.0, 0.3)
			lane.queue_free()
			_stampedes.remove_at(i)



func _release_herd(st: Dictionary) -> void :
	var species: CreatureDef = st.species
	var def: EventDef = st.def
	var size: = clampf(player.size * STAMPEDE_MASS, species.size_min, species.size_max)
	var length: = (st.to as Vector2).distance_to(st.from)
	var dir: Vector2 = st.dir
	for k in def.count:
		var lateral: = randf_range(-0.35, 0.35) * float(st.width)
		var back: = randf_range(0.0, 0.25) * length
		var p: Vector2 = (st.from as Vector2) - dir * back + dir.orthogonal() * lateral
		var c: = creatures.spawn_at(species, size, p, -1, atan2(dir.x, dir.y))
		c.set_meta(&"resident", true)
		c.boost = clampf(length * 1.3 / (def.duration * c.stat(&"move_speed") * c.radius), 1.5, 16.0)
		c.boost_time = def.duration + 1.0
		var line_point: Vector2 = st.from
		c.steer_override = func(body: Organism, _delta: float) -> Vector2:

			var off: = (body.plane_position() - line_point).dot(dir.orthogonal()) - lateral
			return (dir - dir.orthogonal() * clampf(off / maxf(body.radius * 3.0, 0.01), -0.3, 0.3)).normalized()
		(st.herd as Array).append(c)



func _trample(st: Dictionary) -> void :
	if st.get("hit", false) == true or player.frozen or not player.is_targetable():
		return
	var at: = player.plane_position()
	var dir: Vector2 = st.dir
	var off: = (at - (st.from as Vector2)).dot(dir.orthogonal())
	if absf(off) > float(st.width) * 0.5 + player.radius * 0.5:
		return
	for c: Organism in st.herd:
		if creatures.is_live(c) and c.plane_position().distance_to(at) < c.radius + player.bound_radius():
			st.hit = true
			player.apply_knockback(dir.orthogonal() * signf(off if off != 0.0 else 1.0) * player.radius * 14.0, 0.5)
			hurt.emit((st.def as EventDef).damage_fraction)
			EventBus.caption_requested.emit("Trampled!", 2.0)
			return




func _tar_seep(def: EventDef) -> void :
	var r: = player.radius
	var at: = player.plane_position() + Vector2.from_angle(randf() * TAU) * randf_range(0.0, 3.0) * r
	if zones != null and not zones.is_in(at, &"tar_pits"):
		at = player.plane_position()
	var radius: = def.radius_radii * r
	var node: = Node3D.new()
	node.position = Vector3(at.x, _ground(at) + 0.03 * r, at.y)
	var ring: = MeshInstance3D.new()
	var torus: = TorusMesh.new()
	torus.inner_radius = 0.92
	torus.outer_radius = 1.0
	ring.mesh = torus
	ring.scale = Vector3(radius, radius * 0.3, radius)
	var ring_mat: = StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color(0.9, 0.35, 0.15)
	ring.material_override = ring_mat
	node.add_child(ring)
	var fill: = MeshInstance3D.new()
	var disc: = CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.02
	fill.mesh = disc
	var tar_mat: = StandardMaterial3D.new()
	tar_mat.albedo_color = Color(0.05, 0.04, 0.04)
	tar_mat.roughness = 0.1
	tar_mat.metallic = 0.5
	fill.material_override = tar_mat
	fill.scale = Vector3(0.01, 1.0, 0.01)
	node.add_child(fill)
	add_child(node)
	_seeps.append({"def": def, "node": node, "fill": fill, "at": at, "radius": radius, "left": def.duration})


func _update_seeps(dt: float) -> void :
	for i in range(_seeps.size() - 1, -1, -1):
		var seep: Dictionary = _seeps[i]
		var def: EventDef = seep.def
		seep.left = float(seep.left) - dt
		var k: = 1.0 - clampf(float(seep.left) / def.duration, 0.0, 1.0)
		var radius: = float(seep.radius)
		(seep.fill as Node3D).scale = Vector3(radius * k, 1.0 + 6.0 * k, radius * k)
		if float(seep.left) > 0.0:
			continue

		if not player.frozen and player.is_targetable() and player.plane_position().distance_to(seep.at) < radius + player.radius * 0.5:
			tar_burst.emit(def.damage_fraction)
			EventBus.caption_requested.emit("Caught in the tar!", 2.0)
		var node: Node3D = seep.node
		var pop: = node.create_tween()
		pop.tween_property(node, "scale", Vector3(1.3, 3.0, 1.3), 0.25)
		pop.tween_callback(node.queue_free)
		_seeps.remove_at(i)
