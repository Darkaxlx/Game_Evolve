class_name LandPartVisuals
extends RefCounted





static var _lit: Dictionary = {}


static func build(part: PartDef, level: int) -> Node3D:
	var size: = PartVisuals.level_scale(level)
	var root: Node3D
	match part.visual:
		PartDef.Visual.EAR, PartDef.Visual.NOSE, PartDef.Visual.VOCAL_SAC, PartDef.Visual.CREST, \
		PartDef.Visual.FRILL, PartDef.Visual.TAIL:
			root = _land_visual(part.visual, part.color)
			root.scale = Vector3.ONE * size
		_:
			root = PartVisuals.build_visual(part.visual, part.color, size)
			_light(root)
	root.name = String(part.id)
	return root




static func basis_for(n: Vector3) -> Basis:
	var z: = n.normalized() if n.length_squared() > 0.0001 else Vector3.FORWARD
	var hint: = Vector3.UP if absf(z.y) < 0.85 else Vector3.BACK
	var x: = hint.cross(z).normalized()
	var y: = z.cross(x)
	return Basis(x, y, z)



static func _light(node: Node) -> void :
	var mi: = node as MeshInstance3D
	if mi != null and mi.material_override is StandardMaterial3D:
		var original: = mi.material_override as StandardMaterial3D
		if original.blend_mode == BaseMaterial3D.BLEND_MODE_ADD:
			pass
		else:
			if not _lit.has(original):
				var m: = original.duplicate() as StandardMaterial3D
				m.emission_energy_multiplier = minf(original.emission_energy_multiplier, 1.0) * 0.18
				m.roughness = 0.6
				_lit[original] = m
			mi.material_override = _lit[original]
	elif mi != null and mi.material_override is ShaderMaterial:

		var color: Color = (mi.material_override as ShaderMaterial).get_shader_parameter(&"color")
		mi.material_override = _solid(color)
	for child in node.get_children():
		_light(child)


static func _land_visual(visual: PartDef.Visual, c: Color) -> Node3D:
	var root: = Node3D.new()
	match visual:
		PartDef.Visual.EAR:

			var flap: = PartVisuals._add(root, PartVisuals._taper(0.0, 0.17, 0.46), _solid(c), Vector3(0, 0.06, 0.2), Vector3(70, 0, 0))
			flap.scale = Vector3(1.0, 1.0, 0.32)
			var inner: = PartVisuals._add(root, PartVisuals._taper(0.0, 0.11, 0.34), _solid(c.darkened(0.35)), Vector3(0.0, 0.05, 0.21), Vector3(70, 0, 0))
			inner.scale = Vector3(0.8, 1.0, 0.2)
		PartDef.Visual.NOSE:
			var bulb: = PartVisuals._add(root, PartVisuals._ball(1.0), _solid(c), Vector3(0, 0, 0.06))
			bulb.scale = Vector3(0.15, 0.11, 0.13)
			for side: float in [-1.0, 1.0]:
				PartVisuals._add(root, PartVisuals._ball(0.028), _solid(Color(0.08, 0.04, 0.04)), Vector3(0.05 * side, 0.01, 0.17))
		PartDef.Visual.VOCAL_SAC:
			var sac: = PartVisuals._add(root, PartVisuals._ball(1.0), _solid(c.lightened(0.25)), Vector3(0, 0, 0.07))
			sac.scale = Vector3(0.22, 0.18, 0.16)
		PartDef.Visual.CREST:

			var fin: = PartVisuals._add(root, PartVisuals._disc(0.34, 0.025), _solid(c), Vector3(0, 0, 0.0), Vector3(0, 0, 90))
			fin.scale = Vector3(1.0, 1.0, 1.0)
			var rim: = PartVisuals._add(root, PartVisuals._disc(0.36, 0.015), _solid(c.darkened(0.4)), Vector3(0, 0, -0.01), Vector3(0, 0, 90))
			rim.scale = Vector3(1.0, 1.0, 1.0)
		PartDef.Visual.FRILL:

			PartVisuals._add(root, PartVisuals._disc(0.24, 0.02), _solid(c), Vector3(0, 0, 0.05), Vector3(90, 0, 0))
			for i in 6:
				var a: = (i / 6.0) * TAU
				PartVisuals._add(root, PartVisuals._ball(0.03), _solid(c.darkened(0.45)), Vector3(cos(a) * 0.16, sin(a) * 0.16, 0.07))
		PartDef.Visual.TAIL:
			PartVisuals._add(root, PartVisuals._taper(0.02, 0.15, 1.1), _solid(c), Vector3(0, 0, 0.5), Vector3(90, 0, 0))
	return root


static func _solid(color: Color) -> StandardMaterial3D:
	var key: = "land:%s" % color.to_html()
	if not _lit.has(key):
		var m: = StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.6
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 0.08
		_lit[key] = m
	return _lit[key]
