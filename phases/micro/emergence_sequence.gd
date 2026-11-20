class_name EmergenceSequence
extends Node3D












signal finished

enum Step{IDLE, CURRENT, MERGE, ASHORE, FADE, DONE}


const SHORE_DISTANCE: = 24.0
const WATER_LEVEL: = 2.2
const CRAWL_PAST_WATER: = 7.0
const SLOPE_DEG: = 12.0


const SLOPE_BACK: = 16.0
const CREST: = 25.0
const BEACH_WIDTH: = 180.0
const DUNES_LENGTH: = 160.0
const CURRENT_PUSH: = 3.0
const CURRENT_TIME_MAX: = 10.0
const MERGE_TIME: = 4.0
const CRAWL_SPEED: = 2.4
const CINEMATIC_PITCH: = 13.0
const CINEMATIC_DISTANCE: = 6.5
const FADE_TIME: = 1.6

var phase: MicroPhase
var step: = Step.IDLE
var _t: = 0.0
var _r: = 1.0
var _dir: = Vector2(0.0, 1.0)
var _shore: = Vector2.ZERO
var _start: = Vector2.ZERO
var _along: = 0.0
var _crawl_phase: = 0.0
var _beach: MeshInstance3D
var _beach_mat: ShaderMaterial
var _water: MeshInstance3D
var _water_mat: ShaderMaterial
var _current: CPUParticles3D
var _limbs: Array[Node3D] = []

var _fins: Array[Node3D] = []
var _sky: Sky
var _saved: = {}
var _tweens: Array[Tween] = []


func running() -> bool:
	return step != Step.IDLE and step != Step.DONE


func start(host: MicroPhase) -> void :
	if running():
		return
	phase = host
	var player: = phase.player
	_r = player.radius
	_dir = player.velocity.normalized() if player.velocity.length() > _r * 0.5 else player.facing()
	_start = player.plane_position()
	_shore = _start + _dir * SHORE_DISTANCE * _r
	_save_view()
	_build_beach()
	_build_current()
	player.invulnerable_time = 9999.0
	player.steer_override = _steer_to_shore
	phase.set_cinematic(true)
	EventBus.caption_requested.emit("The tide turns…", 4.0)
	_enter(Step.CURRENT)



func skip() -> void :
	if not running() or step == Step.FADE:
		return
	_kill_tweens()
	_enter(Step.FADE)
	_t = FADE_TIME



func restore() -> void :
	_kill_tweens()
	step = Step.IDLE
	var player: = phase.player
	for limb in _limbs:
		limb.queue_free()
	_limbs.clear()
	_fins.clear()
	phase.player_body.refresh_sockets()
	phase._apply_body_plan()
	if _beach != null:
		(_beach.get_meta(&"top") as Node).queue_free()
	for node: Node in [_beach, _water, _current]:
		if node != null:
			node.queue_free()
	_beach = null
	_water = null
	_current = null
	_restore_view()
	player.frozen = false
	player.steer_override = Callable()
	player.velocity = Vector2.ZERO
	player.invulnerable_time = 2.0
	player.set_plane_position(_shore - _dir * 5.0 * _r)
	var yaw: = atan2(_dir.x, _dir.y)
	player.body.transform.basis = Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3.ONE * player.radius)
	phase.colony.restore()
	phase.set_cinematic(false)
	EventBus.caption_requested.emit("", 0.0)


func _unhandled_input(event: InputEvent) -> void :
	if running() and event.is_action_pressed("menu") and GameState.has_flag(&"emergence_seen"):
		skip()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void :
	if not running():
		return
	_t += delta
	var player: = phase.player
	if _current != null:
		_current.global_position = Vector3(player.position.x, 0.4 * _r, player.position.z)
	match step:
		Step.CURRENT:
			player.velocity += _dir * CURRENT_PUSH * _r * delta
			_beach_mat.set_shader_parameter(&"glow", clampf(_t / 3.0, 0.0, 1.0) * 1.6)
			if _to_shore() < 3.0 * _r or _t > CURRENT_TIME_MAX:
				_enter(Step.MERGE)
		Step.MERGE:
			if _t > MERGE_TIME:
				_enter(Step.ASHORE)
		Step.ASHORE:
			_crawl(delta)
			_update_air()
			if _along > _climb_length():
				_enter(Step.FADE)
		Step.FADE:
			_crawl(delta * 0.5)
			_update_air()
			if _t >= FADE_TIME:
				step = Step.DONE
				GameState.set_flag(&"emergence_seen")
				finished.emit()


func _enter(next: Step) -> void :
	step = next
	_t = 0.0
	var player: = phase.player
	match next:
		Step.MERGE:
			player.steer_override = func(_body: Organism, _dt: float) -> Vector2: return Vector2.ZERO

			if phase.colony.schooling():

				for fry in phase.colony.cells():
					fry.frozen = true
				if phase.colony.fry() > 0:
					EventBus.caption_requested.emit("Your school gathers in the shallows behind you.", 4.0)
			else:
				if phase.colony.count > 0 and not phase.colony.tissues:
					EventBus.caption_requested.emit("Your daughter cells return… and become one body.", 4.0)
				phase.colony.merge_into(player, MERGE_TIME * 0.75, func() -> void : phase.player_body.pulse())
			_camera_to_shore()
		Step.ASHORE:
			player.frozen = true
			_along = 0.0
			_start = player.plane_position()
			_fins = phase.player_body.part_nodes(&"lobe_fin")
			if _fins.is_empty():
				_sprout_limbs()
			else:

				phase.player_body.bend_enabled = false
			_build_water()
			EventBus.caption_requested.emit("For the first time, something leaves the water.", 5.0)
		Step.FADE:
			EventBus.caption_requested.emit("Emergence.", 3.0)


func _steer_to_shore(body: Organism, _dt: float) -> Vector2:
	var to: = (_shore - _dir * 2.0 * _r) - body.plane_position()
	return to.normalized() if to.length() > _r * 0.5 else Vector2.ZERO



func _to_shore() -> float:
	return (_shore - phase.player.plane_position()).dot(_dir)



func _climb_length() -> float:
	var under: = WATER_LEVEL * _r / tan(deg_to_rad(SLOPE_DEG))
	return (_shore - _start).dot(_dir) + under + CRAWL_PAST_WATER * _r



func _crawl(delta: float) -> void :
	var player: = phase.player
	_crawl_phase += delta * LandKit.CRAWL_RATE
	_along += CRAWL_SPEED * _r * LandKit.lurch(_crawl_phase) * delta
	var p: = _start + _dir * _along
	var past: = (p - _shore).dot(_dir)
	var slope: = deg_to_rad(SLOPE_DEG)
	var height: = clampf(past, 0.0, CREST * _r) * tan(slope)
	player.position = Vector3(p.x, height + 0.25 * _r * clampf(past / _r, 0.0, 1.0), p.y)
	var tilt: = slope * clampf(past / (2.0 * _r), 0.0, 1.0)
	var yaw: = atan2(_dir.x, _dir.y)
	player.body.transform.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, - tilt)\
	* Basis.from_scale(Vector3.ONE * player.radius)
	LandKit.swing_limbs(_limbs, _crawl_phase)
	_paddle_fins()



func _paddle_fins() -> void :
	for fin in _fins:
		if not is_instance_valid(fin) or not fin.has_meta(&"seat_basis"):
			continue
		var side: = 1.0 if (fin.get_meta(&"seat_position") as Vector3).x >= 0.0 else -1.0
		var swing: = sin(_crawl_phase * 2.0 + (PI if side < 0.0 else 0.0)) * 0.6
		fin.basis = Basis(Vector3.UP, swing * side) * (fin.get_meta(&"seat_basis") as Basis)




func _save_view() -> void :
	var rig: = phase.camera_rig
	var env: = phase.environment()
	_saved = {
		"pitch": rig.pitch_degrees, "yaw": rig.rotation.y, "distance": rig.base_distance, "zoom": rig.zoom, 
		"bg_mode": env.background_mode, "bg": env.background_color, "fog": env.fog_light_color, 
		"fog_density": env.fog_density, "ambient": env.ambient_light_color, "ambient_energy": env.ambient_light_energy, 
		"sun": phase.sun.light_energy, "sun_color": phase.sun.light_color, 
	}


func _restore_view() -> void :
	var rig: = phase.camera_rig
	var env: = phase.environment()
	rig.pitch_degrees = float(_saved.pitch)
	rig.rotation.y = float(_saved.yaw)
	rig.base_distance = float(_saved.distance)
	rig.zoom = float(_saved.zoom)
	rig.input_enabled = true
	rig.snap()
	env.background_mode = _saved.bg_mode
	env.background_color = _saved.bg
	env.fog_light_color = _saved.fog
	env.fog_density = float(_saved.fog_density)
	env.ambient_light_color = _saved.ambient
	env.ambient_light_energy = float(_saved.ambient_energy)
	phase.sun.light_energy = float(_saved.sun)
	phase.sun.light_color = _saved.sun_color
	phase.fog_override = false



func _camera_to_shore() -> void :
	var rig: = phase.camera_rig
	rig.input_enabled = false
	var target_yaw: = atan2( - _dir.x, - _dir.y)
	var from_yaw: = rig.rotation.y
	var tween: = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(rig, "pitch_degrees", CINEMATIC_PITCH, 3.5)
	tween.tween_property(rig, "base_distance", CINEMATIC_DISTANCE * _r, 3.5)
	tween.tween_property(rig, "zoom", 1.0, 3.5)
	tween.tween_method( func(k: float) -> void : rig.rotation.y = lerp_angle(from_yaw, target_yaw, k), 0.0, 1.0, 3.5)
	_tweens.append(tween)



func _update_air() -> void :
	var env: = phase.environment()
	var cam_y: = phase.camera_rig.camera.global_position.y
	var level: = WATER_LEVEL * _r
	var above: = clampf((cam_y - level) / (0.6 * _r) + 0.5, 0.0, 1.0)
	phase.fog_override = true
	var water: Color = _saved.bg
	if above > 0.5:
		if env.background_mode != Environment.BG_SKY:
			env.background_mode = Environment.BG_SKY
			env.sky = _make_sky()
	elif env.background_mode != _saved.bg_mode:
		env.background_mode = _saved.bg_mode
	env.fog_light_color = (water as Color).darkened(0.15).lerp(LandKit.AIR_HAZE, above)
	env.fog_density = lerpf(float(_saved.fog_density), LandKit.AIR_FOG_DENSITY, above)
	env.fog_depth_begin = lerpf(4.0 * _r, LandKit.AIR_FOG_BEGIN * _r, above)
	env.fog_depth_end = lerpf(18.0 * _r, LandKit.AIR_FOG_END * _r, above)
	env.ambient_light_color = (_saved.ambient as Color).lerp(LandKit.AIR_AMBIENT, above)
	env.ambient_light_energy = lerpf(float(_saved.ambient_energy), LandKit.AIR_AMBIENT_ENERGY, above)
	phase.sun.light_energy = lerpf(float(_saved.sun), LandKit.SUN_ENERGY, above)
	phase.sun.light_color = (_saved.sun_color as Color).lerp(LandKit.SUN_COLOR, above)
	if _water_mat != null:
		_water_mat.set_shader_parameter(&"fade", minf(_t / 1.5, 1.0) if step == Step.ASHORE else 1.0)


func _make_sky() -> Sky:
	if _sky == null:
		_sky = LandKit.make_sky()
	return _sky






func _build_beach() -> void :
	var slope: = deg_to_rad(SLOPE_DEG)
	var back: = SLOPE_BACK * _r
	var crest: = CREST * _r
	var yaw: = Basis(Vector3.UP, atan2(_dir.x, _dir.y))
	_beach_mat = LandKit.sand_material(_r, WATER_LEVEL * _r, 1.2 * _r)
	_beach = MeshInstance3D.new()
	add_child(_beach)

	var ramp: = PlaneMesh.new()
	ramp.size = Vector2(BEACH_WIDTH * _r, (back + crest) / cos(slope))
	ramp.subdivide_width = 8
	ramp.subdivide_depth = 8
	_beach.mesh = ramp
	_beach.material_override = _beach_mat
	var mid: = (crest - back) * 0.5
	var c: = _shore + _dir * mid
	_beach.position = Vector3(c.x, mid * tan(slope), c.y)
	_beach.basis = yaw * Basis(Vector3.RIGHT, - slope)

	var top: = MeshInstance3D.new()
	var flat: = PlaneMesh.new()
	flat.size = Vector2(BEACH_WIDTH, DUNES_LENGTH) * _r
	flat.subdivide_width = 8
	flat.subdivide_depth = 8
	top.mesh = flat
	top.material_override = _beach_mat
	var c2: = _shore + _dir * (crest + DUNES_LENGTH * 0.5 * _r)
	top.position = Vector3(c2.x, crest * tan(slope), c2.y)
	top.basis = yaw
	add_child(top)
	_beach.set_meta(&"top", top)


func _build_water() -> void :
	var plane: = PlaneMesh.new()
	plane.size = Vector2.ONE * 400.0 * _r
	_water = MeshInstance3D.new()
	_water.mesh = plane
	_water_mat = LandKit.water_material(_r, 0.0)
	_water.material_override = _water_mat
	_water.position = Vector3(_shore.x, WATER_LEVEL * _r, _shore.y)
	add_child(_water)



func _build_current() -> void :
	var quad: = QuadMesh.new()
	quad.size = Vector2(0.08, 0.08) * _r
	var mat: = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	quad.material = mat
	_current = CPUParticles3D.new()
	_current.mesh = quad
	_current.amount = 90
	_current.lifetime = 2.2
	_current.local_coords = false
	_current.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_current.emission_box_extents = Vector3(12.0, 1.0, 12.0) * _r
	_current.direction = Vector3(_dir.x, 0.0, _dir.y)
	_current.spread = 8.0
	_current.gravity = Vector3.ZERO
	_current.initial_velocity_min = 5.0 * _r
	_current.initial_velocity_max = 9.0 * _r
	_current.color = Color(0.7, 1.0, 0.95, 0.55)
	add_child(_current)



func _sprout_limbs() -> void :
	var tweens: Array = []
	_limbs = LandKit.sprout_limbs(phase.player_body, phase.player_colors(), true, tweens)
	for tween: Tween in tweens:
		_tweens.append(tween)
	phase.player_body.pulse()


func _kill_tweens() -> void :
	for tween in _tweens:
		if tween != null and tween.is_valid():
			tween.kill()
	_tweens.clear()
