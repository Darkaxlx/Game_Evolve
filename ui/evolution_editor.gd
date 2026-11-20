class_name EvolutionEditor
extends Control














enum Tool{PARTS, ADD, ERASE}

const SOCKET_LABELS: = {&"front": "F", &"side": "S", &"rear": "R", &"internal": "•", &"top": "D"}
const PLAYER_COLORS: = [Color(0.08, 0.45, 0.42), Color(0.55, 1.0, 0.85), Color(0.4, 1.0, 0.9)]

const DRAFT_INTERVAL: = 0.06
const UNDO_LIMIT: = 40
const DEFAULT_YAW: = PI
const PARTS_PITCH: = 62.0
const SCULPT_PITCH: = 76.0
const TOOL_HINTS: = {
	Tool.PARTS: "Click a socket to select it, drag it to move it. Its letter follows the way it faces: F front · S side · R rear · • inside.", 
	Tool.ADD: "Draw free mass onto your cell, outward from it: it adds to your Size when you're done. Your shape is your hitbox.  [ ] brush size · Ctrl+Z undo", 
	Tool.ERASE: "Paint mass off your cell to free it up, then draw it on elsewhere. The core always stays.  [ ] brush size", 
}

var _viewport: SubViewport
var _sight: ShaderMaterial
var _sight_container: SubViewportContainer
var _camera: Camera3D
var _pivot: Node3D
var _preview: CellBody
var _stage: Control
var _socket_layer: Control
var _socket_buttons: Dictionary = {}
var _selected: StringName = &""
var _rows: Array[PartRow] = []
var _dna_label: Label
var _selected_label: Label
var _remove_button: Button
var _diet_label: Label
var _layout_buttons: Dictionary = {}
var _hue_slider: HSlider
var _paused_world: = false


var _tool: = Tool.PARTS
var _tool_buttons: Dictionary = {}
var _mirror: = true
var _mirror_button: CheckButton
var _brush: = 0.35
var _brush_slider: HSlider
var _brush_box: Control
var _hint_label: Label
var _mass_label: Label
var _grow_evenly_button: Button
var _auto_place_check: CheckBox


var _size_open: = 1.0
var _size_base: = 1.0
var _undo_button: Button
var _redo_button: Button
var _plan: BodyPlan
var _undo: Array[BodyPlan] = []
var _redo: Array[BodyPlan] = []
var _painting: = false
var _stroke: ClayStroke
var _extent: = 1.0
var _free: = 0.0
var _draft_dirty: = false
var _draft_timer: = 0.0
var _rings: Array[MeshInstance3D] = []
var _reach_ring: MeshInstance3D
var _ring_ok_mat: StandardMaterial3D
var _ring_bad_mat: StandardMaterial3D
var _ring_erase_mat: StandardMaterial3D


var _yaw: = DEFAULT_YAW
var _pitch: = PARTS_PITCH
var _zoom: = 1.0
var _distance: = 5.2
var _rotating: = false
var _rotate_with_left: = false
var _drag_socket: StringName = &""
var _drag_from: = Vector2.ZERO
var _drag_moved: = false
var _drag_start_snapshot: BodyPlan


func _ready() -> void :
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiTheme.build()
	_plan = Evolution.loadout.body.copy()
	_size_open = _stage_size()
	_size_base = _size_open
	_set_budget()
	_extent = _plan.extent()
	_build()
	EventBus.parts_changed.connect(_refresh)
	EventBus.resource_changed.connect( func(id: StringName, _a: float, _d: float, _s: StringName) -> void :
		if id == &"dna":
			_refresh_rows())
	_paused_world = Upgrades.get_level(&"instinct_core") <= 0
	if _paused_world:
		get_tree().paused = true
	EventBus.editor_toggled.emit(true)
	_preview.set_variant(BodyVariant.for_plan(_plan))
	_set_tool(Tool.PARTS)
	_refresh()


func close() -> void :
	if _painting:
		_finish_paint()
	_place_mass(false)

	for row in _rows:
		if row.visible:
			Unlocks.mark_seen(row.new_key())
	if _paused_world:
		get_tree().paused = false
	EventBus.editor_toggled.emit(false)
	queue_free()


func _process(delta: float) -> void :
	_update_sight()
	if _tool == Tool.PARTS and not _rotating and _drag_socket == &"":
		_yaw = lerp_angle(_yaw, DEFAULT_YAW, 1.0 - exp(-1.5 * delta))
	_pivot.rotation.y = _yaw
	var sculpting: = _tool != Tool.PARTS
	_pitch = lerpf(_pitch, SCULPT_PITCH if sculpting else PARTS_PITCH, 1.0 - exp(-6.0 * delta))
	var extent: = BodyPlan.MAX_REACH if sculpting else _extent
	var target: = clampf((extent + 1.0) * 2.5, 5.2, 9.5) * _zoom * _view_scale()
	_distance = lerpf(_distance, target, 1.0 - exp(-5.0 * delta))
	var p: = deg_to_rad(_pitch)
	_camera.position = Vector3(0.0, sin(p), cos(p)) * _distance
	_camera.look_at(Vector3(0.0, -0.1, 0.0), Vector3.UP)
	if _draft_dirty:
		_draft_timer -= delta
		if _draft_timer <= 0.0:
			_draft_dirty = false
			_draft_timer = DRAFT_INTERVAL
			_preview.set_variant(BodyVariant.build(_plan, 0.0, false))
			_refresh_mass()
	_update_brush_rings()
	_place_socket_buttons()


func _unhandled_input(event: InputEvent) -> void :
	var key: = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.is_command_or_control_pressed() and key.keycode == KEY_Z:
		if key.shift_pressed:
			_redo_step()
		else:
			_undo_step()
	elif key.is_command_or_control_pressed() and key.keycode == KEY_Y:
		_redo_step()
	elif key.keycode == KEY_BRACKETLEFT:
		_brush_slider.value = _brush - 0.05
	elif key.keycode == KEY_BRACKETRIGHT:
		_brush_slider.value = _brush + 0.05
	else:
		return
	get_viewport().set_input_as_handled()




func _select(socket: StringName) -> void :
	_selected = &"" if _selected == socket else socket
	_refresh()


func _on_place(id: StringName) -> void :
	var socket: = _selected
	if socket == &"":
		socket = Evolution.loadout.first_free_socket(Evolution.get_part(id), Evolution.available_sockets())
	if socket != &"" and Evolution.place(socket, id):
		_selected = socket


func _on_unlock(id: StringName) -> void :
	Evolution.unlock(id)


func _on_level(id: StringName) -> void :
	Evolution.level_up(id)


func _on_remove() -> void :
	if _selected != &"":
		Evolution.remove(_selected)


func _on_layout(layout_id: StringName) -> void :
	if Evolution.loadout.equipped != layout_id:
		Evolution.swap_layout(true)
	_refresh()





func _update_sight() -> void :
	var filter: = get_tree().get_first_node_in_group(&"vision") as VisionFilter
	var level: float = filter.shown if filter != null else float(VisionFilter.MAX_LEVEL)
	_sight_container.material = _sight if level < VisionFilter.MAX_LEVEL - 0.001 else null
	if _sight_container.material != null:
		VisionFilter.set_params(_sight, level, _sight_container.size.y)


func _set_tool(t: Tool) -> void :
	_tool = t
	for id in _tool_buttons:
		(_tool_buttons[id] as Button).set_pressed_no_signal(id == t)
	_hint_label.text = TOOL_HINTS[t]
	_brush_box.visible = t != Tool.PARTS
	_reach_ring.visible = t != Tool.PARTS
	if t != Tool.PARTS:
		_selected = &""
	_refresh()



func _push_undo(snapshot: BodyPlan = null) -> void :
	_undo.append(snapshot if snapshot != null else _plan.copy())
	if _undo.size() > UNDO_LIMIT:
		_undo.pop_front()
	_redo.clear()


func _undo_step() -> void :
	if _painting or _undo.is_empty():
		return
	_redo.append(_plan.copy())
	_plan = _undo.pop_back()
	_commit()


func _redo_step() -> void :
	if _painting or _redo.is_empty():
		return
	_undo.append(_plan.copy())
	_plan = _redo.pop_back()
	_commit()


func _reset_shape() -> void :
	_push_undo()
	BodySculpt.reset_shape(_plan)
	_commit()


func _reset_sockets() -> void :
	_push_undo()
	BodySockets.reset(_plan)
	_commit()



func _commit() -> void :
	var detached: = Evolution.set_body(_game_body())
	_preview.set_variant(BodyVariant.for_plan(_plan))
	_extent = _plan.extent()
	_refresh()
	if not detached.is_empty():
		var names: Array[String] = []
		for id in detached:
			names.append(Evolution.get_part(id).get_title())
		_selected_label.text = "%s came off: its socket now faces a way it can't work (Fits: shown in the tray)." % ", ".join(names)



func _grow_evenly() -> void :
	if _painting:
		return
	_place_mass(true)

	_undo.clear()
	_redo.clear()
	_preview.set_variant(BodyVariant.for_plan(_plan))
	_extent = _plan.extent()
	_preview.pulse()
	var tween: = _pivot.create_tween()
	tween.tween_property(_pivot, "scale", Vector3.ONE * _view_scale(), 0.35)\
	.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_refresh()
	_selected_label.text = "Your whole cell grew evenly: Size %s." % _format_size(_size_base)






func _place_mass(all: bool) -> void :
	var budget: = BodyPlan.mass_budget()
	var ratio: = (_plan.limit() if all else _plan.mass()) / budget
	if ratio <= 1.0 + BodySculpt.MASS_TOLERANCE:
		if _plan.mass() < budget * (1.0 - BodySculpt.MASS_TOLERANCE):
			BodySculpt.settle(_plan)
			Evolution.set_body(_game_body())
		return
	BodySculpt.normalize(_plan)
	Evolution.set_body(_game_body())
	EventBus.mass_placed.emit(ratio)
	_size_base = _stage_size()
	_set_budget()



func _set_budget() -> void :
	var unplaced: = GameState.get_phase_value(&"unplaced_mass")
	_plan.budget = BodyPlan.mass_budget() * (1.0 + maxf(unplaced, 0.0) / _size_base)



func _game_body() -> BodyPlan:
	var body: = _plan.copy()
	body.budget = 0.0
	return body



func _view_scale() -> float:
	return sqrt(_size_base / _size_open)



static func _stage_size() -> float:
	var s: = GameState.get_phase_value(&"size")
	return s if s > 0.0 else 1.0


static func _format_size(s: float) -> String:
	return "%.2f" % s if s < 100.0 else NumberFormatter.format(s)


func _begin_paint(at: Vector2) -> void :
	_painting = true
	_push_undo()
	_stroke = ClayStroke.new(_plan, _tool == Tool.ERASE, _mirror)
	_paint(at)


func _paint(at: Vector2) -> void :
	if _stroke != null and _stroke.drag_to(at, _brush):
		_draft_dirty = true


func _finish_paint() -> void :
	_painting = false
	var changed: = _stroke != null and _stroke.changed
	_stroke = null
	_draft_dirty = false
	if changed:
		BodySculpt.redistance(_plan)
		_commit()
	else:
		_undo.pop_back()



func _drag_socket_to(at: Vector2) -> void :
	BodySockets.move(_plan, _drag_socket, at, _mirror)
	_preview.refresh_sockets()
	var warnings: Array[String] = []
	for socket: StringName in [_drag_socket, BodySockets.mirror_of(_drag_socket) if _mirror else &""]:
		var occupant: = Evolution.loadout.part_at(socket) if socket != &"" else &""
		var part: = Evolution.get_part(occupant) if occupant != &"" else null
		if part != null and not part.fits(BodySockets.tag(_plan, socket)):
			warnings.append(part.get_title())
	_selected_label.text = "Release to drop. %s will come off here (wrong facing)." % ", ".join(warnings)\
	if not warnings.is_empty() else "Release to drop the socket here."




func _refresh() -> void :
	if not is_node_ready():
		return
	var loadout: = Evolution.loadout
	var available: = Evolution.available_sockets()
	if _selected != &"" and not available.has(_selected):
		_selected = &""

	var parts: = {}
	var current: = loadout.effective(available)
	for socket: StringName in current:
		var part: = Evolution.get_part(current[socket])
		if part != null:
			parts[socket] = {"part": part, "level": loadout.level_of(part.id)}
	_preview.set_parts(parts)
	_preview.set_colors(_hued(PLAYER_COLORS[0]), _hued(PLAYER_COLORS[1]), _hued(PLAYER_COLORS[2]))

	for socket in _socket_buttons:
		_socket_buttons[socket].queue_free()
	_socket_buttons.clear()
	for socket: StringName in available:
		var b: = Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(30, 30)
		var occupant: = loadout.part_at(socket)
		b.add_theme_stylebox_override("normal", _socket_style(socket == _selected, occupant != &""))
		b.add_theme_stylebox_override("hover", _socket_style(true, occupant != &""))
		b.add_theme_stylebox_override("pressed", _socket_style(true, occupant != &""))
		b.gui_input.connect(_on_socket_input.bind(socket))
		_socket_layer.add_child(b)
		_socket_buttons[socket] = b
	_refresh_socket_labels()

	if _tool != Tool.PARTS:
		_selected_label.text = "Mirror is %s." % ("on: both sides change together" if _mirror else "off")
		_remove_button.visible = false
	elif _selected == &"":
		_selected_label.text = "Select a socket on your cell, then Place a part. Drag sockets to move them."
		_remove_button.visible = false
	else:
		var occ: = loadout.part_at(_selected)
		var occ_def: = Evolution.get_part(occ) if occ != &"" else null
		_selected_label.text = "Selected: %s socket — %s" % [String(loadout.tag_of(_selected)).capitalize(), 
			occ_def.get_title() if occ_def != null else "empty"]
		_remove_button.visible = occ != &""
	var def: = ContentDB.get_def(&"PhaseDef", GameState.current_phase) as MicroPhaseDef

	var perks: = MicroRules.diet_perk_text(Evolution.diet(), Stats.get_value)
	_diet_label.text = "Diet: %s%s" % [Evolution.diet_label(), ", with perks (hover)" if not perks.is_empty() else ""]
	if def != null:
		_diet_label.tooltip_text = Diet.rule(Evolution.diet(), def.omnivore_mult, Evolution.mouth_tags())\
		+ ("\n" + perks if not perks.is_empty() else "")
		_diet_label.mouse_filter = Control.MOUSE_FILTER_PASS
	for id in _layout_buttons:
		(_layout_buttons[id] as Button).set_pressed_no_signal(loadout.equipped == id)
		(_layout_buttons[id] as Button).text = loadout.layout_names[id]
	_layout_buttons[&"active"].get_parent().visible = Unlocks.is_revealed(&"layouts")
	_hue_slider.set_value_no_signal(loadout.hue)
	_refresh_mass()
	_undo_button.disabled = _undo.is_empty()
	_redo_button.disabled = _redo.is_empty()
	_refresh_rows()




func _refresh_mass() -> void :
	_free = BodySculpt.free_share(_plan)
	var any: = _free > BodySculpt.MASS_TOLERANCE
	var drawn: = _plan.mass() / BodyPlan.mass_budget()
	var text: = "Free mass: %d%% of your body" % roundi(100.0 * _free) if any else "No free mass: Grow buys more"
	if drawn > 1.0 + BodySculpt.MASS_TOLERANCE:
		text += "  ·  Size %s → %s" % [_format_size(_size_base), _format_size(_size_base * drawn)]
	_mass_label.text = text
	_mass_label.add_theme_color_override("font_color", UiTheme.ACCENT if any else UiTheme.TEXT_DIM)
	_grow_evenly_button.disabled = not any
	var all: = _plan.limit() / BodyPlan.mass_budget()
	_grow_evenly_button.tooltip_text = "Add all your free mass at once: your whole cell grows evenly and keeps its shape (Size %s → %s)."\
	%[_format_size(_size_base), _format_size(_size_base * maxf(all, 1.0))]
	_auto_place_check.set_pressed_no_signal(GameState.has_flag(BodySculpt.AUTO_PLACE_FLAG))



func _refresh_socket_labels() -> void :
	var loadout: = Evolution.loadout
	for socket: StringName in _socket_buttons:
		var b: Button = _socket_buttons[socket]
		var tag: = BodySockets.tag(_plan, socket)
		b.text = SOCKET_LABELS.get(tag, "?")
		var occupant: = loadout.part_at(socket)
		var occupant_def: = Evolution.get_part(occupant) if occupant != &"" else null
		b.tooltip_text = "%s socket — %s\nDrag to move it." % [String(tag).capitalize(), 
			occupant_def.get_title() if occupant_def != null else "empty"]


func _refresh_rows() -> void :
	_dna_label.text = "%s DNA" % NumberFormatter.format(Economy.get_amount(&"dna"))
	for row in _rows:
		row.visible = Evolution.is_revealed(row.def.id)
		if row.visible:
			row.refresh(_selected)


func _place_socket_buttons() -> void :
	var ratio: = _view_ratio()
	var cam_dir: = (_camera.global_position - _pivot.global_position).normalized()
	var sculpting: = _tool != Tool.PARTS
	var variant: BodyVariant = _preview.variant
	for socket: StringName in _socket_buttons:
		var b: Button = _socket_buttons[socket]
		var t: Dictionary = variant.socket_transform(socket)
		var local: Vector3 = t.position

		if Sockets.on_top(socket):
			local.y += 0.25
		else:
			local += (t.normal as Vector3) * 0.04
		var world: = _pivot.global_transform * local
		b.position = _camera.unproject_position(world) * ratio - b.size * 0.5
		var facing: = (_pivot.global_transform.basis * (t.normal as Vector3)).dot(cam_dir)
		var alpha: = 1.0 if facing > -0.35 or Sockets.on_top(socket) else 0.45
		b.modulate.a = alpha * (0.35 if sculpting else 1.0)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE if sculpting else Control.MOUSE_FILTER_STOP
	if _drag_socket != &"":
		_refresh_socket_labels()


func _hued(c: Color) -> Color:
	return Color.from_hsv(fposmod(c.h + Evolution.loadout.hue, 1.0), c.s, c.v, c.a)




func _view_ratio() -> Vector2:
	return Vector2(_stage.size) / Vector2(_viewport.size) if _viewport.size.x > 0 else Vector2.ONE




func _plane_point(stage_pos: Vector2) -> Variant:
	var vp: = stage_pos / _view_ratio()
	var inv: = _pivot.global_transform.affine_inverse()
	var from: = inv * _camera.project_ray_origin(vp)
	var dir: = inv.basis * _camera.project_ray_normal(vp)
	if absf(dir.y) < 1e-05:
		return null
	var surface: = 0.0
	var hit: = Vector2.ZERO
	for i in 3:
		var t: = (surface - from.y) / dir.y
		if t < 0.0:
			return null
		var p: = from + dir * t
		hit = Vector2(p.x, p.z)
		surface = _preview.variant.field.height_at(hit) * 0.8
	return hit


func _on_stage_input(event: InputEvent) -> void :
	var button: = event as InputEventMouseButton
	if button != null:
		match button.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				_zoom = clampf(_zoom * 0.9, 0.55, 1.6)
			MOUSE_BUTTON_WHEEL_DOWN:
				_zoom = clampf(_zoom * 1.1, 0.55, 1.6)
			MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
				_rotating = button.pressed
				_rotate_with_left = false
			MOUSE_BUTTON_LEFT:
				if _tool == Tool.PARTS:
					_rotating = button.pressed
					_rotate_with_left = button.pressed
				elif button.pressed:
					var at: Variant = _plane_point(button.position)
					if at != null:
						_begin_paint(at)
				elif _painting:
					_finish_paint()
		return
	var motion: = event as InputEventMouseMotion
	if motion == null:
		return
	if _rotating:
		_yaw += motion.relative.x * 0.01
	elif _painting:
		var at: Variant = _plane_point(motion.position)
		if at != null:
			_paint(at)


func _on_socket_input(event: InputEvent, socket: StringName) -> void :
	var button: = event as InputEventMouseButton
	var stage_pos: = _stage.get_local_mouse_position()
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			_drag_socket = socket
			_drag_from = stage_pos
			_drag_moved = false
		elif _drag_socket == socket:
			_drag_socket = &""
			if _drag_moved:
				_push_undo(_drag_start_snapshot)
				_commit()
			else:
				_select(socket)
		accept_event()
	elif event is InputEventMouseMotion and _drag_socket == socket:
		if not _drag_moved and stage_pos.distance_to(_drag_from) > 5.0:
			_drag_moved = true
			_drag_start_snapshot = _plan.copy()
		if _drag_moved:
			var at: Variant = _plane_point(stage_pos)
			if at != null:
				_drag_socket_to(at)
		accept_event()





func _update_brush_rings() -> void :
	var hovering: = _tool != Tool.PARTS and _stage.get_global_rect().has_point(get_global_mouse_position())
	var at: Variant = _plane_point(_stage.get_local_mouse_position()) if hovering else null
	if at == null:
		for ring in _rings:
			ring.visible = false
		return
	var p: Vector2 = at
	var r: = _brush
	var q: = BodySculpt.clamp_reach(p, r) if _tool == Tool.ADD else p
	var mat: = _ring_erase_mat
	if _tool == Tool.ADD:
		var ok: bool = (_stroke != null and _stroke.changed) or BodySculpt.can_start(_plan, q, r)
		ok = ok and _free > BodySculpt.MASS_TOLERANCE and (_stroke == null or _stroke.had_mass)
		mat = _ring_ok_mat if ok else _ring_bad_mat
	var spots: Array[Vector2] = [q]
	if _mirror and absf(q.x) > 0.01:
		spots.append(Vector2( - q.x, q.y))
	for i in _rings.size():
		var ring: = _rings[i]
		ring.visible = i < spots.size()
		if ring.visible:
			var s: = spots[i]
			ring.position = Vector3(s.x, _preview.variant.field.height_at(s) + 0.02, s.y)
			ring.scale = Vector3(r, 1.0, r)
			ring.material_override = mat




func _build() -> void :
	var dim: = ColorRect.new()
	dim.color = Color(0.0, 0.02, 0.03, 0.94)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var margin: = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)
	var columns: = HBoxContainer.new()
	columns.add_theme_constant_override("separation", 16)
	margin.add_child(columns)


	var left: = VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 8)
	columns.add_child(left)
	_build_toolbar(left)
	var stage_panel: = PanelContainer.new()
	stage_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(stage_panel)
	_stage = Control.new()
	_stage.clip_contents = true
	_stage.gui_input.connect(_on_stage_input)
	stage_panel.add_child(_stage)
	var container: = SubViewportContainer.new()
	container.stretch = true
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(container)

	_sight = VisionFilter.texture_material()
	container.material = _sight
	_sight_container = container
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_2X
	container.add_child(_viewport)
	_build_preview_world()
	_socket_layer = Control.new()
	_socket_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_socket_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_socket_layer)
	var view_hint: = Label.new()
	view_hint.text = "Right-drag to rotate · wheel to zoom"
	view_hint.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	view_hint.add_theme_font_size_override("font_size", 12)
	view_hint.position = Vector2(12, 8)
	view_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(view_hint)

	var select_row: = HBoxContainer.new()
	left.add_child(select_row)
	_selected_label = Label.new()
	_selected_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_selected_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	select_row.add_child(_selected_label)
	_remove_button = Button.new()
	_remove_button.text = "Remove part"
	_remove_button.focus_mode = Control.FOCUS_NONE
	_remove_button.pressed.connect(_on_remove)
	select_row.add_child(_remove_button)

	var bottom: = HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 14)
	left.add_child(bottom)
	_diet_label = Label.new()
	_diet_label.add_theme_color_override("font_color", UiTheme.ACCENT)
	bottom.add_child(_diet_label)
	var layouts: = HBoxContainer.new()
	layouts.add_theme_constant_override("separation", 6)
	bottom.add_child(layouts)
	var layout_title: = Label.new()
	layout_title.text = "Layout:"
	layout_title.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	layouts.add_child(layout_title)
	var group: = ButtonGroup.new()
	for layout_id: StringName in PartLoadout.LAYOUT_IDS:
		var lb: = Button.new()
		lb.toggle_mode = true
		lb.button_group = group
		lb.focus_mode = Control.FOCUS_NONE
		lb.pressed.connect(_on_layout.bind(layout_id))
		layouts.add_child(lb)
		_layout_buttons[layout_id] = lb
	var copy: = Button.new()
	copy.text = "Copy to other"
	copy.tooltip_text = "Copy this arrangement into the other layout."
	copy.focus_mode = Control.FOCUS_NONE
	copy.pressed.connect(Evolution.copy_layout_to_other)
	layouts.add_child(copy)
	var spacer: = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(spacer)
	var hue_title: = Label.new()
	hue_title.text = "Color"
	hue_title.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	bottom.add_child(hue_title)
	_hue_slider = HSlider.new()
	_hue_slider.min_value = 0.0
	_hue_slider.max_value = 1.0
	_hue_slider.step = 0.01
	_hue_slider.custom_minimum_size = Vector2(140, 0)
	_hue_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hue_slider.focus_mode = Control.FOCUS_NONE
	_hue_slider.value_changed.connect(Evolution.set_hue)
	bottom.add_child(_hue_slider)


	var tray: = PanelContainer.new()
	tray.custom_minimum_size = Vector2(440, 0)
	columns.add_child(tray)
	var tray_box: = VBoxContainer.new()
	tray_box.add_theme_constant_override("separation", 10)
	tray.add_child(tray_box)
	var header: = HBoxContainer.new()
	tray_box.add_child(header)
	var title: = Label.new()
	title.text = "Evolution"
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", UiTheme.ACCENT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_dna_label = Label.new()
	_dna_label.add_theme_color_override("font_color", UiTheme.DNA)
	_dna_label.add_theme_font_size_override("font_size", 18)
	header.add_child(_dna_label)
	var close_button: = Button.new()
	close_button.text = "  Done (V)  "
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.pressed.connect(close)
	header.add_child(close_button)
	var hint: = Label.new()
	hint.text = "Sculpting, moving and placing parts is free. Extra copies of the same part are weaker (60% each)."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	hint.add_theme_font_size_override("font_size", 13)
	tray_box.add_child(hint)
	var scroll: = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tray_box.add_child(scroll)
	var list: = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	for part: PartDef in ContentDB.for_phase(&"PartDef", GameState.current_phase):
		var row: = PartRow.new()
		row.setup(part)
		row.unlock_pressed.connect(_on_unlock)
		row.place_pressed.connect(_on_place)
		row.level_pressed.connect(_on_level)
		list.add_child(row)
		_rows.append(row)


func _build_toolbar(parent: Control) -> void :
	var bar: = HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	parent.add_child(bar)
	var group: = ButtonGroup.new()
	for spec: Array in [[Tool.PARTS, "Parts", "Select and move sockets, fit parts"], 
			[Tool.ADD, "Add mass", "Draw free mass onto your cell"], 
			[Tool.ERASE, "Remove mass", "Take mass off your cell, to draw it on elsewhere"]]:
		var b: = Button.new()
		b.text = spec[1]
		b.tooltip_text = spec[2]
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_set_tool.bind(spec[0]))
		bar.add_child(b)
		_tool_buttons[spec[0]] = b
	bar.add_child(VSeparator.new())
	_mirror_button = CheckButton.new()
	_mirror_button.text = "Mirror"
	_mirror_button.tooltip_text = "Mirror across the cell's center line: both sides change together."
	_mirror_button.button_pressed = _mirror
	_mirror_button.focus_mode = Control.FOCUS_NONE
	_mirror_button.toggled.connect( func(on: bool) -> void :
		_mirror = on
		_refresh())
	bar.add_child(_mirror_button)
	var brush_box: = HBoxContainer.new()
	brush_box.add_theme_constant_override("separation", 6)
	bar.add_child(brush_box)
	_brush_box = brush_box
	var brush_title: = Label.new()
	brush_title.text = "Brush"
	brush_title.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	brush_box.add_child(brush_title)
	_brush_slider = HSlider.new()
	_brush_slider.min_value = BodySculpt.MIN_BRUSH
	_brush_slider.max_value = BodySculpt.MAX_BRUSH
	_brush_slider.step = 0.01
	_brush_slider.value = _brush
	_brush_slider.custom_minimum_size = Vector2(110, 0)
	_brush_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_brush_slider.focus_mode = Control.FOCUS_NONE
	_brush_slider.value_changed.connect( func(v: float) -> void : _brush = v)
	brush_box.add_child(_brush_slider)
	var spacer: = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(spacer)
	_undo_button = _tool_action(bar, "Undo", "Undo (Ctrl+Z)", _undo_step)
	_redo_button = _tool_action(bar, "Redo", "Redo (Ctrl+Shift+Z)", _redo_step)

	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	_hint_label = Label.new()
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint_label.custom_minimum_size = Vector2(200, 0)
	_hint_label.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	_hint_label.add_theme_font_size_override("font_size", 13)
	row.add_child(_hint_label)
	_tool_action(row, "Reset shape", "Back to a round cell (drawn mass returns to the free pool)", _reset_shape)
	_tool_action(row, "Reset sockets", "Put every socket back in its default spot", _reset_sockets)

	var mass_row: = HBoxContainer.new()
	mass_row.add_theme_constant_override("separation", 8)
	parent.add_child(mass_row)
	_mass_label = Label.new()
	_mass_label.tooltip_text = "Mass you can draw onto your cell: bought with Grow, or taken off with Remove mass.\nMass you draw on adds to your Size when you're done. Mass you took off and didn't draw back on spreads around your edge."
	_mass_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_mass_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mass_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mass_row.add_child(_mass_label)
	_grow_evenly_button = _tool_action(mass_row, "Grow evenly", "", _grow_evenly)
	_auto_place_check = CheckBox.new()
	_auto_place_check.text = "Auto"
	_auto_place_check.tooltip_text = "Grow adds its mass evenly by itself, so you never need to place it here."
	_auto_place_check.focus_mode = Control.FOCUS_NONE
	_auto_place_check.toggled.connect( func(on: bool) -> void :
		GameState.set_flag(BodySculpt.AUTO_PLACE_FLAG, on)
		SaveManager.request_save())
	mass_row.add_child(_auto_place_check)


func _tool_action(bar: Control, text: String, tip: String, action: Callable) -> Button:
	var b: = Button.new()
	b.text = text
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(action)
	bar.add_child(b)
	return b


func _build_preview_world() -> void :
	var env: = Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.75, 0.8)
	env.ambient_light_energy = 0.7
	var world_env: = WorldEnvironment.new()
	world_env.environment = env
	_viewport.add_child(world_env)
	var light: = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-60.0, 30.0, 0.0)
	light.light_color = Color(0.8, 0.95, 1.0)
	_viewport.add_child(light)
	_camera = Camera3D.new()
	_camera.fov = 38.0
	_viewport.add_child(_camera)
	_pivot = Node3D.new()
	_viewport.add_child(_pivot)
	_preview = CellBody.new()
	_pivot.add_child(_preview)
	_preview.setup(PLAYER_COLORS[0], PLAYER_COLORS[1], PLAYER_COLORS[2])
	_ring_ok_mat = _ring_material(Color(0.5, 1.0, 0.85, 0.9))
	_ring_bad_mat = _ring_material(Color(1.0, 0.4, 0.35, 0.7))
	_ring_erase_mat = _ring_material(Color(1.0, 0.7, 0.3, 0.9))
	var ring_mesh: = TorusMesh.new()
	ring_mesh.inner_radius = 0.93
	ring_mesh.outer_radius = 1.0
	ring_mesh.rings = 48
	ring_mesh.ring_segments = 4
	for i in 2:
		var ring: = MeshInstance3D.new()
		ring.mesh = ring_mesh
		ring.visible = false
		_pivot.add_child(ring)
		_rings.append(ring)
	_reach_ring = MeshInstance3D.new()
	_reach_ring.mesh = ring_mesh
	_reach_ring.material_override = _ring_material(Color(0.6, 1.0, 0.95, 0.12))
	_reach_ring.scale = Vector3(BodyPlan.MAX_REACH, 0.2, BodyPlan.MAX_REACH)
	_pivot.add_child(_reach_ring)


static func _ring_material(color: Color) -> StandardMaterial3D:
	var m: = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = true
	m.albedo_color = color
	m.render_priority = 2
	return m


static func _socket_style(selected: bool, occupied: bool) -> StyleBoxFlat:
	var s: = StyleBoxFlat.new()
	s.bg_color = Color(0.4, 1.0, 0.85, 0.9) if selected else (Color(0.1, 0.35, 0.33, 0.9) if occupied else Color(0.02, 0.08, 0.1, 0.75))
	s.border_color = Color(1, 1, 1, 0.9) if selected else Color(0.4, 1.0, 0.85, 0.8)
	s.set_border_width_all(2)
	s.set_corner_radius_all(15)
	return s
