class_name PartVisuals
extends RefCounted



const WAVE_SHADER: = preload("res://phases/micro/shaders/part_wave.gdshader")

static var _materials: Dictionary = {}


static func build(part: PartDef, level: int) -> Node3D:
	var root: = build_visual(part.visual, part.color, level_scale(level))
	root.name = String(part.id)
	return root



static func level_scale(level: int) -> float:
	return 1.0 + 0.07 * (maxi(level, 1) - 1)




static func tip_reach(visual: PartDef.Visual) -> float:
	match visual:
		PartDef.Visual.SPIKE:
			return 0.5
		PartDef.Visual.JAW:
			return 0.35
		PartDef.Visual.HINGED_JAW:
			return 0.45
		PartDef.Visual.PROBOSCIS:
			return 0.9
		PartDef.Visual.ELECTRIC:
			return 0.12
	return 0.0



static func build_visual(visual: PartDef.Visual, c: Color, size: float = 1.0) -> Node3D:
	var root: = Node3D.new()
	match visual:
		PartDef.Visual.FLAGELLUM:
			_add(root, _taper(0.02, 0.07, 1.7), _wave(c, 0.14, 0.85), Vector3(0, 0, 0.85), Vector3(90, 0, 0))
		PartDef.Visual.CILIA:
			for i in 5:
				var hair: = Node3D.new()
				hair.rotation_degrees = Vector3(0, -40.0 + i * 20.0, 0)
				root.add_child(hair)
				_add(hair, _taper(0.012, 0.022, 0.5), _wave(c, 0.06, 0.25, i * 0.7), Vector3(0, 0, 0.25), Vector3(90, 0, 0))
		PartDef.Visual.SPIKE:
			_add(root, _taper(0.0, 0.13, 0.55), _solid(c), Vector3(0, 0, 0.22), Vector3(90, 0, 0))
		PartDef.Visual.JAW:
			for side: float in [-1.0, 1.0]:
				var prism: = PrismMesh.new()
				prism.size = Vector3(0.16, 0.38, 0.12)
				_add(root, prism, _solid(c), Vector3(0.11 * side, 0, 0.16), Vector3(90, 0, -18.0 * side))
		PartDef.Visual.FILTER:
			_add(root, _disc(0.3, 0.04), _solid(c), Vector3(0, 0, 0.06), Vector3(90, 0, 0))
			_add(root, _disc(0.16, 0.05), _solid(c.darkened(0.45)), Vector3(0, 0, 0.09), Vector3(90, 0, 0))
		PartDef.Visual.EYESPOT:
			_add(root, _ball(0.13), _solid(Color(0.15, 0.02, 0.05)), Vector3(0, 0.1, 0.0))
			_add(root, _ball(0.055), _solid(c, 1.6), Vector3(0, 0.14, 0.09))
		PartDef.Visual.ARMOR:
			var plate: = BoxMesh.new()
			plate.size = Vector3(0.55, 0.42, 0.09)
			_add(root, plate, _solid(c, 0.25), Vector3(0, 0, 0.02))
		PartDef.Visual.MITOCHONDRIA:
			var bean: = CapsuleMesh.new()
			bean.radius = 0.09
			bean.height = 0.34
			_add(root, bean, _solid(c, 0.7), Vector3.ZERO, Vector3(0, 0, 90))
		PartDef.Visual.CHLOROPLAST:
			var lens: = _ball(1.0)
			var node: = _add(root, lens, _solid(c, 0.9))
			node.scale = Vector3(0.2, 0.08, 0.14)
		PartDef.Visual.NUCLEUS:
			_add(root, _ball(0.2), _solid(c, 0.6))
			_add(root, _ball(0.07), _solid(c.lightened(0.5), 1.2), Vector3(0.05, 0.12, 0.05))
		PartDef.Visual.VACUOLE:
			_add(root, _ball(0.17), _solid(c, 0.35))
		PartDef.Visual.TOXIN_GLAND:

			var sac: = _add(root, _ball(1.0), _solid(c, 1.1), Vector3(0, 0.02, 0.1))
			sac.scale = Vector3(0.2, 0.15, 0.22)
			_add(root, _taper(0.035, 0.07, 0.22), _solid(c.darkened(0.35), 0.6), Vector3(0, 0.02, 0.36), Vector3(90, 0, 0))
		PartDef.Visual.PROBOSCIS:

			var collar: = _add(root, _ball(1.0), _solid(c.darkened(0.25), 0.5), Vector3(0, 0, 0.04))
			collar.scale = Vector3(0.13, 0.1, 0.12)
			_add(root, _taper(0.012, 0.06, 0.86), _solid(c, 0.7), Vector3(0, 0, 0.47), Vector3(90, 0, 0))
		PartDef.Visual.JET:

			_add(root, _taper(0.15, 0.08, 0.3), _solid(c, 0.5), Vector3(0, 0, 0.15), Vector3(90, 0, 0))
			_add(root, _disc(0.11, 0.02), _solid(c.darkened(0.7), 0.2), Vector3(0, 0, 0.3), Vector3(90, 0, 0))
		PartDef.Visual.ELECTRIC:

			var organ: = _add(root, _ball(1.0), _solid(c, 1.4), Vector3(0, 0.03, 0.04))
			organ.scale = Vector3(0.2, 0.11, 0.14)
			for i in 3:
				var spark: = Node3D.new()
				spark.rotation_degrees = Vector3(0, -35.0 + i * 35.0, 0)
				root.add_child(spark)
				_add(spark, _taper(0.0, 0.025, 0.2), _solid(c.lightened(0.4), 2.2), Vector3(0, 0.05, 0.2), Vector3(90, 0, 0))
		PartDef.Visual.PHOTOPHORE:

			_add(root, _taper(0.02, 0.035, 0.32), _solid(c.darkened(0.5), 0.4), Vector3(0, 0.04, 0.15), Vector3(75, 0, 0))
			_add(root, _ball(0.08), _solid(c, 3.0), Vector3(0, 0.08, 0.31))
			_add(root, _ball(0.17), _halo(c), Vector3(0, 0.08, 0.31))
		PartDef.Visual.LYSOSOME:
			_add(root, _ball(0.12), _solid(c, 0.6))
			_add(root, _ball(0.05), _solid(c.lightened(0.4), 1.4), Vector3(0.03, 0.07, 0.02))
			_add(root, _ball(0.035), _solid(c.lightened(0.4), 1.4), Vector3(-0.05, 0.06, -0.03))
		PartDef.Visual.RIBOSOME:

			for i in 6:
				var a: = i * 1.05
				_add(root, _ball(0.045), _solid(c, 0.9), Vector3(cos(a) * 0.1, 0.02 + 0.015 * (i % 2), sin(a) * 0.1))
			var sheet: = _add(root, _ball(1.0), _solid(c.darkened(0.4), 0.3), Vector3(0, -0.01, 0))
			sheet.scale = Vector3(0.15, 0.03, 0.15)
		PartDef.Visual.GOLGI:

			for i in 3:
				var layer: = _add(root, _ball(1.0), _solid(c.lightened(0.15 * i), 0.7), Vector3(0.02 * i, 0.035 * i, -0.02 * i))
				layer.scale = Vector3(0.2 - 0.035 * i, 0.025, 0.09)
		PartDef.Visual.CENTROSOME:

			_add(root, _taper(0.04, 0.04, 0.22), _solid(c, 0.9), Vector3(0, 0.03, 0), Vector3(0, 0, 90))
			_add(root, _taper(0.04, 0.04, 0.22), _solid(c, 0.9), Vector3(0, 0.03, 0), Vector3(90, 0, 0))

		PartDef.Visual.PECTORAL_FIN:

			var fan: = _add(root, _ball(1.0), _solid(c, 0.35), Vector3(0, -0.02, 0.28), Vector3(10, 0, 0))
			fan.scale = Vector3(0.21, 0.03, 0.36)
			for i in 3:
				var ray: = Node3D.new()
				ray.rotation_degrees = Vector3(10, -22.0 + i * 22.0, 0)
				root.add_child(ray)
				_add(ray, _taper(0.007, 0.016, 0.5), _solid(c.darkened(0.3), 0.3), Vector3(0, 0.0, 0.25), Vector3(90, 0, 0))
		PartDef.Visual.DORSAL_FIN:


			var sail: = PrismMesh.new()
			sail.size = Vector3(0.95, 0.5, 0.1)
			sail.left_to_right = 0.8
			_add(root, sail, _solid(c.lightened(0.2), 0.9), Vector3(0, 0.22, -0.1), Vector3(0, 90, 0))
			_add(root, _taper(0.01, 0.02, 0.6), _solid(c.darkened(0.3), 0.3), Vector3(0, 0.22, -0.2), Vector3(-55, 0, 0))
		PartDef.Visual.TAIL_FIN:

			_add(root, _taper(0.07, 0.12, 0.36), _solid(c.darkened(0.15), 0.4), Vector3(0, 0, 0.18), Vector3(90, 0, 0))
			for side: float in [-1.0, 1.0]:
				var lobe: = _add(root, _ball(1.0), _solid(c, 0.35), Vector3(0.17 * side, 0, 0.62), Vector3(0, 26.0 * side, 0))
				lobe.scale = Vector3(0.12, 0.035, 0.4)
		PartDef.Visual.LOBE_FIN:

			var stalk: = CapsuleMesh.new()
			stalk.radius = 0.09
			stalk.height = 0.42
			stalk.radial_segments = 10
			stalk.rings = 4
			_add(root, stalk, _solid(c.darkened(0.15), 0.4), Vector3(0, -0.03, 0.17), Vector3(80, 0, 0))
			var fringe: = _add(root, _ball(1.0), _solid(c.lightened(0.15), 0.35), Vector3(0, -0.06, 0.4), Vector3(10, 0, 0))
			fringe.scale = Vector3(0.17, 0.03, 0.22)
		PartDef.Visual.HINGED_JAW:

			for side: float in [-1.0, 1.0]:
				var prism: = PrismMesh.new()
				prism.size = Vector3(0.2, 0.5, 0.15)
				_add(root, prism, _solid(c), Vector3(0.14 * side, 0, 0.2), Vector3(90, 0, -22.0 * side))
				for i in 3:
					_add(root, _taper(0.0, 0.025, 0.08), _solid(Color(1.0, 0.97, 0.9), 0.6), 
						Vector3((0.05 + 0.035 * i) * side, 0.0, 0.36 - 0.07 * i), Vector3(0, 0, 90.0 * side))
	root.scale = Vector3.ONE * size
	return root


static func _add(parent: Node3D, mesh: Mesh, material: Material, pos: Vector3 = Vector3.ZERO, 
		rot_degrees: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi: = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation_degrees = rot_degrees
	parent.add_child(mi)
	return mi


static func _taper(top: float, bottom: float, height: float) -> CylinderMesh:
	var m: = CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = 8
	m.rings = 8
	return m


static func _disc(radius: float, height: float) -> CylinderMesh:
	var m: = CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = 16
	m.rings = 1
	return m


static func _ball(radius: float) -> SphereMesh:
	var m: = SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 14
	m.rings = 7
	return m


static func _solid(color: Color, glow: float = 0.5) -> Material:
	var key: = "solid:%s:%s" % [color.to_html(), glow]
	if not _materials.has(key):
		var m: = StandardMaterial3D.new()
		m.albedo_color = color
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
		_materials[key] = m
	return _materials[key]



static func _halo(color: Color) -> Material:
	var key: = "halo:%s" % color.to_html()
	if not _materials.has(key):
		var m: = StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		m.albedo_color = Color(color.r, color.g, color.b, 0.35)
		_materials[key] = m
	return _materials[key]



static func _wave(color: Color, amplitude: float, half_length: float, offset: float = 0.0) -> Material:
	var key: = "wave:%s:%s:%s:%s" % [color.to_html(), amplitude, half_length, offset]
	if not _materials.has(key):
		var m: = ShaderMaterial.new()
		m.shader = WAVE_SHADER
		m.set_shader_parameter(&"color", color)
		m.set_shader_parameter(&"amplitude", amplitude)
		m.set_shader_parameter(&"half_length", half_length)
		m.set_shader_parameter(&"offset", offset)
		_materials[key] = m
	return _materials[key]
