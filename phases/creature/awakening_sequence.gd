class_name AwakeningSequence
extends Node3D











signal finished

enum Step{IDLE, NIGHTFALL, WALK, REFLECT, RISE, DONE}

const SEEN_FLAG: = &"creature:awakening_seen"
const NIGHTFALL_TIME: = 3.5
const WALK_MAX: = 9.0
const REFLECT_TIME: = 11.0
const RISE_TIME: = 7.0

const POOL_AHEAD: = 9.0
const POOL_RADII: = 3.2
const STARS: = 600
const REFLECT_LINES: = [["Something looks back at you.", 2.2], ["It moves when you move.", 2.2], ["It is you.", 2.6]]
const RISE_LINES: = [["You are.", 1.6], ["You know that you are.", 2.0]]

var phase: CreaturePhase
var step: = Step.IDLE
var _t: = 0.0
var _r: = 1.0
var _pool_at: = Vector2.ZERO
var _stand_at: = Vector2.ZERO
var _dir: = Vector2.UP
var _pool: Node3D
var _reflection: CreatureBody
var _stars: MultiMeshInstance3D
var _cam_from: Transform3D
var _cam_look: = Vector3.ZERO
var _pulsed: = false


func running() -> bool:
	return step != Step.IDLE and step != Step.DONE


func start(host: CreaturePhase) -> void :
	if running():
		return
	phase = host
	var player: = phase.player
	_r = player.radius
	_dir = player.facing()
	_pool_at = _dry_spot(player.plane_position() + _dir * POOL_AHEAD * _r)
	_dir = (_pool_at - player.plane_position()).normalized()
	_stand_at = _pool_at - _dir * (POOL_RADII + 0.6) * _r
	player.invulnerable_time = 9999.0
	phase.player_brain.senseless = true
	phase.camera_rig.input_enabled = false
	player.steer_override = _steer
	phase.set_cinematic(true)
	_build_pool()
	_build_stars()
	_enter(Step.NIGHTFALL)



func skip() -> void :
	if not running():
		return
	_finish()


func _input(event: InputEvent) -> void :
	if running() and event.is_action_pressed("menu") and GameState.has_flag(SEEN_FLAG):
		skip()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void :
	if not running():
		return
	_t += delta
	match step:
		Step.NIGHTFALL:
			phase.night_override = clampf(_t / NIGHTFALL_TIME, 0.0, 1.0)
			if _t >= NIGHTFALL_TIME:
				_enter(Step.WALK)
		Step.WALK:
			if phase.player.plane_position().distance_to(_stand_at) < _r * 0.6 or _t >= WALK_MAX:
				_enter(Step.REFLECT)
		Step.REFLECT:
			_look_into_the_pool(delta)

			if not _pulsed and _t >= REFLECT_TIME * 0.45:
				_pulsed = true
				phase.player_body.pulse()
				_reflection.pulse()
			if _t >= REFLECT_TIME:
				_enter(Step.RISE)
		Step.RISE:
			_rise(clampf(_t / RISE_TIME, 0.0, 1.0))
			if _t >= RISE_TIME:
				_finish()


func _enter(next: Step) -> void :
	step = next
	_t = 0.0
	match next:
		Step.NIGHTFALL:
			EventBus.caption_requested.emit("Night falls early.", 3.0)
			phase.gather_brood(true)
		Step.REFLECT:
			phase.player.velocity = Vector2.ZERO
			phase.player.steer_override = _face_pool
			_brood_behind()
			_build_reflection()
			_clear_the_pool()
			phase.camera_rig.set_process(false)
			_cam_from = phase.camera_rig.camera.global_transform
			_voice(REFLECT_LINES)
		Step.RISE:
			_cam_from = phase.camera_rig.camera.global_transform
			_voice(RISE_LINES)


func _finish() -> void :
	step = Step.DONE
	GameState.set_flag(SEEN_FLAG)
	EventBus.caption_requested.emit("Awakening.", 3.0)
	finished.emit()



func restore() -> void :
	if phase == null:
		return
	step = Step.IDLE
	phase.night_override = -1.0
	phase.player.steer_override = Callable()
	phase.player.invulnerable_time = 2.0
	phase.player_brain.senseless = false
	phase.camera_rig.input_enabled = true
	phase.camera_rig.set_process(true)
	phase.camera_rig.snap()
	phase.set_cinematic(false)
	for k in phase.nest.kin:
		k.steer_override = Callable()
	phase.gather_brood(false)
	for node: Node in [_pool, _reflection, _stars]:
		if node != null and is_instance_valid(node):
			node.queue_free()
	_pool = null
	_reflection = null
	_stars = null
	var hud: = get_tree().get_first_node_in_group(&"hud")
	var voice: Typewriter = hud.get(&"voice") if hud != null else null
	if voice != null:
		voice.fade_out(1.0)


func _steer(body: Organism, _dt: float) -> Vector2:
	if step == Step.NIGHTFALL:
		return Vector2.ZERO
	var to: = _stand_at - body.plane_position()
	return to.normalized() * clampf(to.length() / (_r * 2.0), 0.25, 0.7) if to.length() > _r * 0.4 else _face_pool(body, 0.0)


func _face_pool(body: Organism, _dt: float) -> Vector2:
	var to: = _pool_at - body.plane_position()
	return to.normalized() * 0.02 if to.length_squared() > 1e-06 else Vector2.ZERO



func _clear_the_pool() -> void :
	for o in phase.creature_field.nearby(_pool_at, POOL_RADII * _r * 2.0):
		if o.creature != null and not o.has_meta(&"resident"):
			phase.creature_field.remove(o)



func _brood_behind() -> void :
	var kin: Array = phase.nest.kin
	for i in kin.size():
		var k: Organism = kin[i]
		var spread: = (float(i) - (kin.size() - 1) * 0.5) * 0.45
		var spot: = phase.player.plane_position() - _dir.rotated(spread) * _r * (3.2 + 0.6 * float(i % 2))
		k.set_plane_position(spot)
		k.velocity = Vector2.ZERO
		k.steer_override = func(body: Organism, _dt: float) -> Vector2:
			var to: = _pool_at - body.plane_position()
			return to.normalized() * 0.02




func _look_into_the_pool(_delta: float) -> void :
	var k: = smoothstep(0.0, 1.0, clampf(_t / 3.0, 0.0, 1.0))
	var edge: = _pool_at - _dir * POOL_RADII * _r * 0.55
	var over: = _pool_at + _dir * POOL_RADII * _r * 0.15
	var eye: = Vector3(over.x, _ground(over) + _r * 6.5, over.y)
	var look: = Vector3(edge.x, _ground(edge), edge.y)
	var cam: = phase.camera_rig.camera
	var from_look: = _cam_from.origin + - _cam_from.basis.z * 10.0
	cam.global_position = _cam_from.origin.lerp(eye, k)
	_cam_look = from_look.lerp(look, k)
	cam.look_at(_cam_look, Vector3.UP)



func _rise(k: float) -> void :
	var e: = k * k * (3.0 - 2.0 * k)
	var cam: = phase.camera_rig.camera
	var start: = _cam_from.origin
	cam.global_position = start + Vector3.UP * _r * 40.0 * e
	var down: = Vector3(_pool_at.x, _ground(_pool_at), _pool_at.y)
	var up: = start + Vector3(_dir.x, 0.0, _dir.y) * _r * 30.0 + Vector3.UP * _r * 90.0
	cam.look_at(down.lerp(up, e), Vector3.UP if e < 0.95 else Vector3(_dir.x, 0.0, _dir.y))


func _voice(lines: Array) -> void :
	var hud: = get_tree().get_first_node_in_group(&"hud")
	var voice: Typewriter = hud.get(&"voice") if hud != null else null
	if voice == null:
		return
	for line: Array in lines:
		voice.add_line(line[0], line[1])



func _dry_spot(p: Vector2) -> Vector2:
	return phase.zones.settle(p, _r * (POOL_RADII + 2.0)) if phase.zones != null else p


func _ground(p: Vector2) -> float:
	return phase.terrain.height_at(p)


func _build_pool() -> void :
	_pool = Node3D.new()
	_pool.name = "StillPool"
	var h: = _ground(_pool_at)
	_pool.position = Vector3(_pool_at.x, h + 0.35 * _r, _pool_at.y)
	add_child(_pool)
	var water: = MeshInstance3D.new()
	var disc: = CylinderMesh.new()
	disc.top_radius = POOL_RADII * _r
	disc.bottom_radius = POOL_RADII * _r
	disc.height = 0.02 * _r
	disc.radial_segments = 48
	water.mesh = disc
	var mat: = StandardMaterial3D.new()
	mat.albedo_color = Color(0.06, 0.1, 0.2, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.metallic = 0.7
	mat.roughness = 0.05
	mat.emission_enabled = true
	mat.emission = Color(0.15, 0.25, 0.5)
	mat.emission_energy_multiplier = 0.25
	water.material_override = mat
	_pool.add_child(water)
	var rim: = MeshInstance3D.new()
	var torus: = TorusMesh.new()
	torus.inner_radius = 0.94
	torus.outer_radius = 1.08
	torus.rings = 48
	rim.mesh = torus
	rim.scale = Vector3.ONE * POOL_RADII * _r
	rim.position.y = -0.2 * _r
	var stone: = StandardMaterial3D.new()
	stone.albedo_color = Color(0.35, 0.32, 0.3)
	stone.roughness = 0.9
	rim.material_override = stone
	_pool.add_child(rim)




func _build_reflection() -> void :
	_reflection = CreatureBody.new()
	_reflection.name = "Reflection"
	add_child(_reflection)
	var layout: Dictionary = phase.layouts[phase.equipped]
	_reflection.set_design(phase.design, CreatureEditor._with_defs(phase.legs), false, float(layout.get("ground", NAN)))
	_reflection.set_parts(CreaturePhase.parts_with_defs(phase.parts))
	var colors: Array = []
	for c: Color in CreatureBody.hued(phase.player_colors(), phase.hue):
		colors.append(c.darkened(0.35).lerp(Color(0.2, 0.3, 0.55), 0.35))
	_reflection.set_colors(colors)
	var edge: = _pool_at - _dir * POOL_RADII * _r * 0.55


	_reflection.position = Vector3(edge.x, _ground(edge) + 0.33 * _r, edge.y)

	_reflection.rotation = Vector3(0.0, atan2( - _dir.x, - _dir.y), PI)
	_reflection.scale = Vector3(_r, _r * 0.12, _r)


func _build_stars() -> void :
	_stars = MultiMeshInstance3D.new()
	_stars.name = "Stars"
	var mm: = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var quad: = QuadMesh.new()
	quad.size = Vector2.ONE
	mm.mesh = quad
	mm.instance_count = STARS
	var rng: = RandomNumberGenerator.new()
	rng.seed = 7
	var dome: = _r * 140.0
	var center: = phase.player.global_position
	for i in STARS:
		var a: = rng.randf() * TAU
		var up: = rng.randf_range(0.12, 1.0)
		var d: = Vector3(cos(a) * sqrt(1.0 - up * up), up, sin(a) * sqrt(1.0 - up * up))
		var size: = _r * rng.randf_range(0.25, 0.8)
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), center + d * dome))
	_stars.multimesh = mm
	var mat: = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.albedo_color = Color(1.0, 0.97, 0.9)
	if "disable_fog" in mat:
		mat.set(&"disable_fog", true)
	_stars.material_override = mat
	add_child(_stars)
