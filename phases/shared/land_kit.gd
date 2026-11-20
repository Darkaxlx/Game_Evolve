class_name LandKit
extends RefCounted




const SHORE_SHADER: = preload("res://phases/micro/shaders/shore.gdshader")
const WATER_SHADER: = preload("res://phases/micro/shaders/water_surface.gdshader")

const SKY_TOP: = Color(0.16, 0.36, 0.74)
const SKY_HORIZON: = Color(0.86, 0.74, 0.62)
const AIR_HAZE: = Color(0.62, 0.72, 0.84)
const AIR_FOG_DENSITY: = 0.25

const AIR_FOG_BEGIN: = 40.0
const AIR_FOG_END: = 240.0
const AIR_AMBIENT: = Color(0.85, 0.85, 0.9)
const AIR_AMBIENT_ENERGY: = 0.9
const SUN_ENERGY: = 1.35
const SUN_COLOR: = Color(1.0, 0.88, 0.72)


const LIMB_SPOTS: = [Vector3(0.7, -0.05, 0.45), Vector3(-0.7, -0.05, 0.45), 
	Vector3(0.7, -0.05, -0.4), Vector3(-0.7, -0.05, -0.4)]

const CRAWL_RATE: = 3.2


static func make_sky() -> Sky:
	var mat: = ProceduralSkyMaterial.new()
	mat.sky_top_color = SKY_TOP
	mat.sky_horizon_color = SKY_HORIZON
	mat.ground_horizon_color = SKY_HORIZON.darkened(0.2)
	mat.ground_bottom_color = Color(0.2, 0.25, 0.28)
	mat.sun_angle_max = 30.0
	var sky: = Sky.new()
	sky.sky_material = mat
	return sky




static func apply_air(env: Environment, sun: DirectionalLight3D, r: float, sky: Sky) -> void :
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.fog_enabled = true
	env.fog_light_color = AIR_HAZE
	env.fog_density = AIR_FOG_DENSITY
	env.fog_depth_begin = AIR_FOG_BEGIN * r
	env.fog_depth_end = AIR_FOG_END * r
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = AIR_AMBIENT
	env.ambient_light_energy = AIR_AMBIENT_ENERGY
	if sun != null:
		sun.light_energy = SUN_ENERGY
		sun.light_color = SUN_COLOR



static func sand_material(r: float, waterline: float, wet_band: float) -> ShaderMaterial:
	var mat: = ShaderMaterial.new()
	mat.shader = SHORE_SHADER
	mat.set_shader_parameter(&"waterline", waterline)
	mat.set_shader_parameter(&"wet_band", wet_band)
	mat.set_shader_parameter(&"ripple_scale", 1.0 / r)
	mat.set_shader_parameter(&"glow", 0.0)
	return mat



static func water_material(r: float, fade: float = 1.0) -> ShaderMaterial:
	var mat: = ShaderMaterial.new()
	mat.shader = WATER_SHADER
	mat.set_shader_parameter(&"ripple_scale", 0.6 / r)
	mat.set_shader_parameter(&"fade", fade)
	return mat





static func sprout_limbs(body: Node3D, colors: Array, grow_in: bool, tweens: Array = []) -> Array[Node3D]:
	var mat: = StandardMaterial3D.new()
	mat.albedo_color = (colors[0] as Color).lerp(colors[1], 0.4)
	mat.emission_enabled = true
	mat.emission = colors[2]
	mat.emission_energy_multiplier = 0.35
	var limbs: Array[Node3D] = []
	for spot: Vector3 in LIMB_SPOTS:
		var pivot: = Node3D.new()
		pivot.position = spot
		var yaw: = atan2(spot.x, spot.z)
		pivot.set_meta(&"yaw", yaw)
		pivot.rotation.y = yaw
		var limb: = MeshInstance3D.new()
		var capsule: = CapsuleMesh.new()
		capsule.radius = 0.14
		capsule.height = 0.95
		capsule.radial_segments = 10
		capsule.rings = 4
		limb.mesh = capsule
		limb.material_override = mat

		limb.rotation_degrees = Vector3(62.0, 0.0, 0.0)
		limb.position = Vector3(0.0, -0.16, 0.36)
		pivot.add_child(limb)
		body.add_child(pivot)
		limbs.append(pivot)
		if grow_in:
			pivot.scale = Vector3.ONE * 0.01
			var tween: = pivot.create_tween()
			tween.tween_interval(0.25 * limbs.size())
			tween.tween_property(pivot, "scale", Vector3.ONE, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
			tweens.append(tween)
	return limbs



static func lurch(crawl_phase: float) -> float:
	return 0.35 + 0.65 * pow(sin(crawl_phase), 2.0)



static func swing_limbs(limbs: Array[Node3D], crawl_phase: float, amount: float = 1.0) -> void :
	for i in limbs.size():
		var swing: = sin(crawl_phase * 2.0 + (PI if i % 3 == 0 else 0.0)) * 0.55 * amount
		limbs[i].rotation = Vector3(swing, float(limbs[i].get_meta(&"yaw")), 0.0)
