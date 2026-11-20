class_name CreatureEditor
extends Control
























signal applied(body: PrimBody, layout: Dictionary, hue: float, copy_to_other: bool)

signal closed(applied: bool)


const GROUP: = &"creature_editor"

const PANEL_WIDTH: = 380.0
const DRAFT_DELAY: = 0.0
const FINAL_DELAY: = 0.35
const MOVE_RANGE: = 2.6
const OVERLAY_COLOR: = Color(0.55, 1.0, 0.9, 0.16)
const OVERLAY_TWIN_COLOR: = Color(0.55, 1.0, 0.9, 0.07)
const ZOOM_MIN: = 1.2
const ZOOM_MAX: = 20.0


const JOINT_COLORS: = {"hip": Color(0.45, 1.0, 0.6), "knee": Color(1.0, 0.88, 0.35), "ankle": Color(1.0, 0.62, 0.3), "toe": Color(1.0, 0.42, 0.42), 
	"base": Color(0.45, 1.0, 0.6), "j0": Color(1.0, 0.88, 0.35), "j1": Color(1.0, 0.62, 0.3), "j2": Color(1.0, 0.42, 0.42), 
	"part": Color(0.75, 0.85, 1.0)}

const LEG_JOINTS: = ["hip", "knee", "ankle", "toe"]
const FREE_JOINTS: = ["base", "j0", "j1", "j2"]

const SEGMENT_NAMES: = [["Upper", "Lower", "Tip"], ["Thigh", "Shin", "Foot"], ["Upper arm", "Forearm", "Hand"], ["Base", "Middle", "Tip"]]
const JOINT_HINTS: = {"toe": "Toe tip: where the foot stands.", "ankle": "Ankle: sets the foot's length.", 
	"knee": "Knee: where the leg bends.", "hip": "Hip: where the leg grows from the body.", 
	"base": "Base: where it grows from the body.", "j0": "Drag a joint to shape it.", "j1": "Drag a joint to shape it.", 
	"j2": "The tip: drag it to reach further.", "part": "Drag it over the skin to move it. Its Size and Turn are in its row on the right."}
const JOINT_RADIUS: = 0.065
const JOINT_PICK_PX: = 16.0

const MAX_STAND: = 3.5

enum Tab{BODY, PARTS, ORGANS, COLOR}

const TAB_NAMES: = ["Body", "Parts", "Organs", "Color"]
const GROUPS: = ["Legs", "Arms and tails", "Mouths", "Weapons", "Senses", "Display", "Other"]

var _body: PrimBody

var _layout: Dictionary = {"legs": [], "parts": [], "organs": []}
var _hue: = 0.0
var _base_colors: Array = []
var _def: CreaturePhaseDef
var _cell_body: PrimBody

var complexity_budget: = 20
var organ_slots: = 4
var _selected: = -1
var _tab: = Tab.BODY

var _place_part: StringName = &""
var _mirror_parts: = true
var _copy_to_other: = false
var _undo: Array[Dictionary] = []
var _redo: Array[Dictionary] = []


var _viewport: SubViewport
var _camera: Camera3D
var _preview: CreatureBody
var _ground: MeshInstance3D
var _overlay: MeshInstance3D
var _overlay_twin: MeshInstance3D
var _overlay_mat: StandardMaterial3D
var _overlay_twin_mat: StandardMaterial3D
var _yaw: = 0.6
var _pitch: = -0.35
var _distance: = 6.5

var _auto_frame: = true

var _rise: = 0.0

var _view_drag: = ""
var _dragging: = false
var _drag_grab: = Vector3.ZERO
var _drag_plane: = Plane()
var _drag_snapshot: = {}

var _leg_drag: = {}
var _last_gesture: = ""
var _joint_dots: Array[MeshInstance3D] = []
var _joint_materials: = {}
var _draft_dirty: = false
var _final_timer: = -1.0
var _paused_world: = false


var _pages: Dictionary = {}
var _tab_buttons: Dictionary = {}
var _shape_list: VBoxContainer
var _shape_panel: VBoxContainer
var _mirror_check: CheckBox
var _material_buttons: Dictionary = {}
var _sliders: Dictionary = {}
var _syncing: = false
var _blend_slider: HSlider
var _skills_label: Label
var _dna_label: Label
var _part_rows: VBoxContainer
var _placed_list: VBoxContainer
var _organ_rows: VBoxContainer
var _hue_slider: HSlider
var _info: Label
var _hint: Label





func setup(body: PrimBody, layout: Dictionary, hue: float, base_colors: Array, tuning: CreaturePhaseDef, cell_body: PrimBody) -> void :
	_body = body.copy()
	_layout = {"legs": (layout.get("legs", []) as Array).duplicate(true), 
		"parts": (layout.get("parts", []) as Array).duplicate(true), 
		"organs": (layout.get("organs", []) as Array).duplicate(true)}
	if layout.has("ground"):
		_layout["ground"] = float(layout.ground)
	_hue = hue
	_base_colors = base_colors
	_def = tuning
	_cell_body = cell_body


	CreaturePhase.center_unmirrored(_body, [_layout])
	CreaturePhase.settle_layout(_body, _layout)
	complexity_budget = tuning.complexity_budget
	organ_slots = tuning.organ_slots


func _ready() -> void :
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(GROUP)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiTheme.build()
	if _body == null:
		_body = PrimBody.default_creature()
	_build()
	_paused_world = not get_tree().paused
	get_tree().paused = true
	EventBus.editor_toggled.emit(true)
	_select(0 if not _body.shapes.is_empty() else -1)
	_set_tab(Tab.BODY)
	_rebuild(false)


func close(apply_changes: bool) -> void :
	if apply_changes:
		applied.emit(_body.copy(), _layout.duplicate(true), _hue, _copy_to_other)
	if _paused_world:
		get_tree().paused = false
	EventBus.editor_toggled.emit(false)
	closed.emit(apply_changes)
	queue_free()




func _snapshot() -> Dictionary:
	return {"body": _body.to_dict(), "layout": _layout.duplicate(true), "sel": _selected}


func _push_undo(snapshot: Dictionary = {}) -> void :
	_undo.append(snapshot if not snapshot.is_empty() else _snapshot())
	if _undo.size() > 60:
		_undo.pop_front()
	_redo.clear()


func _restore(snapshot: Dictionary) -> void :
	_body = PrimBody.from_dict(snapshot.body)
	_layout = (snapshot.layout as Dictionary).duplicate(true)
	_select(mini(int(snapshot.sel), _body.shapes.size() - 1))
	_changed(true)
	_refresh_parts()


func undo() -> void :
	if _undo.is_empty():
		return
	_redo.append(_snapshot())
	_restore(_undo.pop_back())


func redo() -> void :
	if _redo.is_empty():
		return
	_undo.append(_snapshot())
	_restore(_redo.pop_back())



func _has_room(n: int, shapes: bool) -> bool:
	if shapes and _body.shapes.size() + n > _def.max_shapes:
		_hint.text = "A body can be built from at most %d shapes." % _def.max_shapes
		return false
	if CreaturePhase.complexity(_body, _layout) + n > complexity_budget:
		_hint.text = "Too complex: the budget is %d shapes and parts at this Tier. It grows as you do." % complexity_budget
		return false
	return true


func add_shape(kind: int) -> void :
	if not _has_room(1, true):
		return
	_push_undo()
	var at: = Vector3(0.0, 0.0, 0.0)
	if _selected >= 0:
		at = _body.shapes[_selected].center + Vector3(0.0, 0.0, 0.6)
	var size: = Vector3(0.35, 0.35, 0.35)
	if kind == PrimBody.Kind.CAPSULE or kind == PrimBody.Kind.CYLINDER:
		size = Vector3(0.25, 0.5, 0.25)
	_body.add(kind, at, size, Vector3.ZERO, absf(at.x) > 0.01)
	_select(_body.shapes.size() - 1)
	_changed(true)


func delete_selected() -> void :
	if _selected < 0 or _body.shapes.size() <= 1:
		_hint.text = "A body needs at least one shape."
		return
	_push_undo()
	_body.shapes.remove_at(_selected)

	CreaturePhase.settle_layout(_body, _layout)
	_select(mini(_selected, _body.shapes.size() - 1))
	_changed(true)


func duplicate_selected() -> void :
	if _selected < 0 or not _has_room(1, true):
		return
	_push_undo()
	var c: = _body.shapes[_selected].copy()
	c.center += Vector3(0.0, 0.0, -0.4)
	_body.shapes.append(c)
	_select(_body.shapes.size() - 1)
	_changed(true)



func set_shape_material(id: StringName) -> void :
	if _selected < 0:
		return
	if _body.shapes[_selected].material != id:
		_push_undo()
		_body.shapes[_selected].material = id
		_changed(false)
	_sync_panel()


func _set_value(key: String, value: float) -> void :
	if _syncing or _selected < 0:
		return
	var s: = _body.shapes[_selected]
	var pins: = _pin_attachments(_selected)
	match key:
		"sx": s.size.x = value
		"sy": s.size.y = value
		"sz": s.size.z = value
		"rx": s.rotation.x = deg_to_rad(value)
		"ry": s.rotation.y = deg_to_rad(value)
		"rz": s.rotation.z = deg_to_rad(value)
		"px": s.center.x = value if s.mirror else 0.0
		"py": s.center.y = value
		"pz": s.center.z = value
	_unpin_attachments(pins)
	_changed(false)


func _select(index: int) -> void :
	_selected = index
	_sync_panel()
	_refresh_overlay()




func _changed(structural: bool) -> void :
	_draft_dirty = true
	_final_timer = FINAL_DELAY
	if structural:
		_refresh_shape_list()
	_sync_panel()
	_refresh_overlay()
	_refresh_info()


func _rebuild(draft: bool) -> void :
	_preview.set_design(_body, _with_defs(_layout.legs), draft, float(_layout.get("ground", NAN)))

	LegChain.complete_layout(_layout, _body, _preview.norm, _preview.bottom())
	_refresh_joint_dots()
	_preview.set_parts(CreaturePhase.parts_with_defs(_layout.parts))
	_preview.set_colors(CreatureBody.hued(_base_colors, _hue))
	if _preview.shape != null:
		var reach: = maxf(_preview.shape.bound * 1.5, 4.0)
		_ground.scale = Vector3(reach, 1.0, reach)
		if _auto_frame:
			_frame_view()



func _frame_view() -> void :
	if _preview.shape == null:
		return
	var height: = _preview.rig.lift + _preview.shape.bound
	_distance = clampf(maxf(_preview.shape.bound * 2.4 + 2.2, height * 1.9 + 1.5), ZOOM_MIN, ZOOM_MAX)


func _process(delta: float) -> void :
	if _draft_dirty:
		_draft_dirty = false
		_rebuild(true)
	if _final_timer > 0.0:
		_final_timer -= delta
		if _final_timer <= 0.0:
			_rebuild(false)

	var keys: = float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))\
	- float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))
	if keys != 0.0:
		_rise += keys * delta * _distance * 0.6
	_place_camera()




func _unhandled_key_input(event: InputEvent) -> void :
	var key: = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_Z and key.ctrl_pressed:
		if key.shift_pressed:
			redo()
		else:
			undo()
		accept_event()
	elif key.keycode == KEY_DELETE or key.keycode == KEY_BACKSPACE:
		delete_selected()
		accept_event()
	elif key.keycode == KEY_ESCAPE:
		close(false)
		accept_event()
	elif key.keycode == KEY_F:

		_rise = 0.0
		_auto_frame = true
		_frame_view()
		accept_event()


func _on_view_input(event: InputEvent) -> void :
	var button: = event as InputEventMouseButton
	if button != null:



		var up: = button.button_index == MOUSE_BUTTON_WHEEL_UP or button.button_index == MOUSE_BUTTON_WHEEL_LEFT
		match button.button_index:
			MOUSE_BUTTON_RIGHT:
				_view_drag = ("move" if button.shift_pressed else "turn") if button.pressed else ""
			MOUSE_BUTTON_MIDDLE:
				_view_drag = "move" if button.pressed else ""
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT:
				if button.pressed:
					if button.shift_pressed:
						_move_view((0.08 if up else -0.08) * _distance)
					elif button.button_index == MOUSE_BUTTON_WHEEL_UP or button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
						_zoom_by(1.0 / 1.1 if up else 1.1)
			MOUSE_BUTTON_LEFT:
				if button.pressed:
					_press(button.position, button.shift_pressed)
				else:
					_release()
		return


	var pan: = event as InputEventPanGesture
	if pan != null:
		if not _gesture_seen(pan):
			if pan.shift_pressed:
				_move_view( - (pan.delta.y if absf(pan.delta.y) >= absf(pan.delta.x) else pan.delta.x) * 0.03 * _distance)
			else:
				_zoom_by(pow(1.04, pan.delta.y))
				_yaw -= pan.delta.x * 0.02
		return
	var magnify: = event as InputEventMagnifyGesture
	if magnify != null and magnify.factor > 0.0:
		if not _gesture_seen(magnify):
			_zoom_by(1.0 / magnify.factor)
		return
	var motion: = event as InputEventMouseMotion
	if motion != null:
		if _view_drag == "turn":
			_yaw -= motion.relative.x * 0.008
			_pitch = clampf(_pitch - motion.relative.y * 0.006, -1.35, 0.6)
		elif _view_drag == "move":

			_move_view(motion.relative.y * 2.0 * _distance * tan(deg_to_rad(_camera.fov) * 0.5) / maxf(_viewport.size.y, 1.0))
		elif _dragging:
			_drag(motion.position)




func _gesture_seen(event: InputEventGesture) -> bool:
	var key: = "%d:%s" % [Engine.get_process_frames(), event.as_text()]
	if key == _last_gesture:
		return true
	_last_gesture = key
	return false



func _zoom_by(factor: float) -> void :
	_distance = clampf(_distance * factor, ZOOM_MIN, ZOOM_MAX)
	_auto_frame = false
	get_viewport().set_input_as_handled()



func _move_view(by: float) -> void :
	_rise += by
	get_viewport().set_input_as_handled()




func _body_ray(at: Vector2) -> Array:
	var origin: = _camera.project_ray_origin(at)
	var dir: = _camera.project_ray_normal(at)
	var inv: = _preview.torso().global_transform.affine_inverse()
	var a: = inv * origin
	var b: = inv * (origin + dir)
	return [a, (b - a).normalized()]




func _press(at: Vector2, shift: = false) -> void :
	if shift:
		_view_drag = "move"
		return
	if _tab == Tab.PARTS and (_grab_joint(at) or _grab_part(at)):
		return
	var ray: = _body_ray(at)
	var hit: Variant = _body.raycast(ray[0], ray[1])
	if hit == null:
		_view_drag = "turn"
		return
	if _tab == Tab.PARTS:
		if _place_part != &"":
			place_part(_place_part, hit)
		return
	var index: = _body.nearest(hit)
	_select(index)
	if index < 0:
		return

	var torso: = _preview.torso()
	var world_hit: = torso.global_transform * (hit as Vector3)
	_drag_plane = Plane( - _camera.global_basis.z, world_hit)
	var shape: = _body.shapes[index]
	var grabbed_twin: = shape.mirror and absf(shape.center.x) > 0.001 and signf((hit as Vector3).x) != signf(shape.center.x)
	_drag_grab = (hit as Vector3) - (shape.twin().center if grabbed_twin else shape.center)
	if grabbed_twin:
		_drag_grab.x = - _drag_grab.x
	_drag_snapshot = _snapshot()
	_dragging = true


func _drag(at: Vector2) -> void :
	if not _leg_drag.is_empty():
		_drag_joint(at)
		return
	if _selected < 0:
		return
	var origin: = _camera.project_ray_origin(at)
	var dir: = _camera.project_ray_normal(at)
	var hit: Variant = _drag_plane.intersects_ray(origin, dir)
	if hit == null:
		return
	var local: = _preview.torso().global_transform.affine_inverse() * (hit as Vector3)
	var shape: = _body.shapes[_selected]
	var center: = local - _drag_grab

	if shape.mirror and signf(local.x) != signf(shape.center.x) and absf(shape.center.x) > 0.001:
		center.x = - center.x

	if not shape.mirror:
		center.x = 0.0
	var pins: = _pin_attachments(_selected)
	shape.center = center.clamp( - Vector3.ONE * MOVE_RANGE, Vector3.ONE * MOVE_RANGE)
	_unpin_attachments(pins)
	_changed(false)




func _pin_attachments(index: int) -> Array:
	var out: Array = []
	for key in ["legs", "parts"]:
		var list: Array = _layout[key]
		for i in list.size():
			var p: Vector3 = list[i].get("p", Vector3.ZERO)
			var where: = _body.pin(p)
			if int(where.get("index", -1)) == index:
				out.append([key, i, where])
	return out



func _unpin_attachments(pins: Array) -> void :
	if pins.is_empty():
		return
	for entry: Array in pins:
		var attached: Dictionary = (_layout[entry[0]] as Array)[entry[1]]
		attached.p = _body.unpin(entry[2], attached.p)
		if attached.has("n"):
			attached.n = _body.normal(attached.p)
	_refresh_joint_dots()


func _release() -> void :
	if _dragging and not _drag_snapshot.is_empty()\
	and (_drag_snapshot.body != _body.to_dict() or _drag_snapshot.layout != _layout):
		_push_undo(_drag_snapshot)
	_dragging = false
	_drag_snapshot = {}
	_leg_drag = {}
	_view_drag = ""






func place_part(id: StringName, p: Vector3) -> bool:
	var def: = ContentDB.get_def(&"PartDef", id) as PartDef
	if def == null or def.is_internal():
		return false
	var n: = _body.normal(p)
	var tag: = CreatureBody.facing_tag(n)
	if not def.socket_tags.has(tag):
		_hint.text = "%s doesn't go on the %s. It fits: %s." % [def.get_title(), tag, ", ".join(def.socket_tags)]
		return false
	var mirror: = _mirror_parts and absf(p.x) > 0.02
	if not _has_room(2 if mirror else 1, false):
		return false
	_push_undo()
	if def is LegPartDef:
		_layout.legs.append({"part": id, "p": p, "mirror": mirror})

		LegChain.complete_layout(_layout, _body, _preview.norm, _preview.bottom())
		_preview.set_legs(_with_defs(_layout.legs), float(_layout.get("ground", NAN)))
		_refresh_joint_dots()
	else:
		_layout.parts.append({"part": id, "p": p, "n": n, "mirror": mirror})
		_preview.set_parts(CreaturePhase.parts_with_defs(_layout.parts))
		_refresh_joint_dots()
	_hint.text = "%s on the %s." % [def.get_title(), tag]
	_refresh_placed()
	_refresh_info()
	return true


func _remove_placed(key: String, index: int) -> void :
	var list: Array = _layout[key]
	if index < 0 or index >= list.size():
		return
	_push_undo()
	list.remove_at(index)
	if not _walking():
		_layout.erase("ground")
	_preview.set_legs(_with_defs(_layout.legs), float(_layout.get("ground", NAN)))
	_refresh_joint_dots()
	_preview.set_parts(CreaturePhase.parts_with_defs(_layout.parts))
	_refresh_placed()
	_refresh_info()




func _change_organ(id: StringName, add: bool) -> void :
	var list: Array = _layout.organs
	if add and list.size() >= organ_slots:
		_hint.text = "No free organ slot (%d)." % organ_slots
		return
	if not add and not list.has(id):
		return
	_push_undo()
	if add:
		list.append(id)
	else:
		list.erase(id)
	_refresh_organs()
	_refresh_info()





static func available_parts(internal: bool) -> Array[PartDef]:
	var out: Array[PartDef] = []
	var tree: = Engine.get_main_loop() as SceneTree
	var phase: Node = tree.get_first_node_in_group(&"phase") if tree != null else null
	for def: PartDef in ContentDB.active(&"PartDef"):
		if def.is_internal() != internal:
			continue
		if phase != null and phase.has_method(&"allows_part") and not (phase.call(&"allows_part", def) == true):
			continue
		if Evolution.loadout.is_unlocked(def.id) or Unlocks.is_revealed(StringName("part:" + String(def.id))):
			out.append(def)
	return out


static func group_of(def: PartDef) -> String:
	if def is LegPartDef:
		return "Arms and tails" if LegChain.is_free(def as LegPartDef) else "Legs"
	if def.diet_tag != &"":
		return "Mouths"
	if def.weapon != PartDef.Weapon.NONE:
		return "Weapons"
	for skill in [&"sight", &"hearing", &"smell"]:
		if def.skills.has(skill):
			return "Senses"
	for skill in [&"sing", &"dance", &"charm", &"pose"]:
		if def.skills.has(skill):
			return "Display"
	return "Other"


static func skills_text(levels: Dictionary) -> String:
	var bits: = PackedStringArray()
	for skill in PartDef.SKILLS:
		var n: = int(levels.get(skill, 0))
		if n > 0:
			bits.append("%s %d" % [PartDef.SKILL_NAMES[skill], n])
	return "  ·  ".join(bits)



func _part_row(def: PartDef) -> Control:
	var box: = VBoxContainer.new()
	var row: = HBoxContainer.new()
	box.add_child(row)
	var name_label: = Label.new()
	var level: = Evolution.loadout.level_of(def.id)
	name_label.text = def.get_title() + (("  L%d" % level) if level > 0 else "")
	name_label.tooltip_text = def.get_description()
	name_label.mouse_filter = Control.MOUSE_FILTER_PASS
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	if not Evolution.loadout.is_unlocked(def.id):
		var unlock: = _button(row, "Unlock  %s DNA" % NumberFormatter.format(def.unlock_cost), func() -> void :
			if Evolution.unlock(def.id):
				_refresh_parts())
		unlock.disabled = not Evolution.can_unlock(def.id)
	else:
		if not def.is_internal():
			var place: = Button.new()
			place.text = "Place"
			place.toggle_mode = true
			place.button_pressed = _place_part == def.id
			place.focus_mode = Control.FOCUS_NONE
			place.pressed.connect( func() -> void :

				_place_part = &"" if _place_part == def.id else def.id
				_hint.text = "Click the skin to attach %s (it fits: %s)." % [def.get_title(), ", ".join(def.socket_tags)]\
				if _place_part != &"" else ""
				_refresh_parts())
			row.add_child(place)
		if level < Evolution.max_level_of(def):
			var up: = _button(row, "Lv %d  %s DNA" % [level + 1, NumberFormatter.format(Evolution.level_up_cost(def.id))], func() -> void :
				if Evolution.level_up(def.id):
					_preview.set_parts(CreaturePhase.parts_with_defs(_layout.parts))
					_refresh_parts())
			up.disabled = not Evolution.can_level_up(def.id)
	var levels: = {}
	for skill in def.skills:
		levels[skill] = def.skill_level(skill, maxi(level, 1))
	var skills: = skills_text(levels)
	if not skills.is_empty():
		var l: = _note(box, skills)
		l.add_theme_color_override("font_color", UiTheme.ACCENT.darkened(0.2))
	return box





static func _with_defs(legs: Array) -> Array:
	var out: Array = []
	for l: Dictionary in legs:
		var def: = ContentDB.get_def(&"PartDef", StringName(str(l.get("part", "")))) as LegPartDef
		if def != null:
			var entry: = l.duplicate()
			entry["def"] = def
			entry["mirror"] = (l.get("mirror", true) == true)
			out.append(entry)
	return out


func _walking() -> bool:
	for l: Dictionary in _layout.legs:
		if LegChain.is_walking(ContentDB.get_def(&"PartDef", StringName(str(l.get("part", "")))) as LegPartDef):
			return true
	return false


func _ground_level() -> float:
	return LegChain.ground_of(_layout, _walking(), _preview.bottom())



func _refresh_joint_dots() -> void :
	for dot in _joint_dots:
		dot.queue_free()
	_joint_dots.clear()
	if _tab != Tab.PARTS or _preview == null:
		return
	var ground: = _ground_level()
	var ball: = SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 12
	ball.rings = 6
	for i in (_layout.legs as Array).size():
		var leg: Dictionary = _layout.legs[i]
		var sides: = [false]
		if (leg.get("mirror", false) == true) and absf((leg.get("p", Vector3.ZERO) as Vector3).x) > 0.02:
			sides.append(true)
		var def: = ContentDB.get_def(&"PartDef", StringName(str(leg.get("part", "")))) as LegPartDef
		var free: = LegChain.is_free(def)
		for twin: bool in sides:
			var side: = LegChain.mirrored(leg) if twin else leg
			var where: = {}
			if free:
				var points: = LegChain.free_points(side)
				for k in mini(points.size(), FREE_JOINTS.size()):
					where[FREE_JOINTS[k]] = points[k]
			else:
				where = LegChain.pose(side, ground)
			for joint: String in (FREE_JOINTS if free else LEG_JOINTS):
				if not where.has(joint):
					continue
				var dot: = MeshInstance3D.new()
				dot.mesh = ball
				dot.material_override = _joint_material(joint)
				dot.scale = Vector3.ONE * JOINT_RADIUS
				dot.position = where[joint]
				dot.set_meta(&"leg", i)
				dot.set_meta(&"joint", joint)
				dot.set_meta(&"twin", twin)
				_preview.torso().add_child(dot)
				_joint_dots.append(dot)

	for i in (_layout.parts as Array).size():
		var part: Dictionary = _layout.parts[i]
		var p: Vector3 = part.get("p", Vector3.ZERO)
		var sides: = [false]
		if (part.get("mirror", false) == true) and absf(p.x) > 0.02:
			sides.append(true)
		for twin: bool in sides:
			var dot: = MeshInstance3D.new()
			dot.mesh = ball
			dot.material_override = _joint_material("part")
			dot.scale = Vector3.ONE * JOINT_RADIUS * 0.8
			dot.position = Vector3( - p.x, p.y, p.z) if twin else p
			dot.set_meta(&"part", i)
			dot.set_meta(&"twin", twin)
			_preview.torso().add_child(dot)
			_joint_dots.append(dot)


func _joint_material(joint: String) -> StandardMaterial3D:
	if not _joint_materials.has(joint):
		var m: = _overlay_material(JOINT_COLORS[joint])
		m.render_priority = 3
		_joint_materials[joint] = m
	return _joint_materials[joint]



func _grab_joint(at: Vector2) -> bool:
	var best: MeshInstance3D = null
	var best_d: = JOINT_PICK_PX
	for dot in _joint_dots:
		if not is_instance_valid(dot) or _camera.is_position_behind(dot.global_position):
			continue
		var d: = _camera.unproject_position(dot.global_position).distance_to(at)
		if d < best_d:
			best_d = d
			best = dot
	if best == null:
		return false
	if best.has_meta(&"part"):
		_start_part_drag(int(best.get_meta(&"part")), best.has_meta(&"twin") and (best.get_meta(&"twin") == true))
		return true
	_leg_drag = {"leg": int(best.get_meta(&"leg")), "joint": str(best.get_meta(&"joint")), "twin": best.has_meta(&"twin") and (best.get_meta(&"twin") == true)}
	_drag_plane = Plane( - _camera.global_basis.z, best.global_position)
	_drag_snapshot = _snapshot()
	_dragging = true
	_hint.text = JOINT_HINTS.get(_leg_drag.joint, "")
	return true





func _drag_joint(at: Vector2) -> void :
	if _leg_drag.has("part"):
		_drag_part(at)
		return
	var legs: Array = _layout.legs
	var index: = int(_leg_drag.leg)
	if index < 0 or index >= legs.size():
		return
	var leg: Dictionary = legs[index]
	var twin: bool = (_leg_drag.twin == true)
	var origin: = _camera.project_ray_origin(at)
	var dir: = _camera.project_ray_normal(at)
	var torso: = _preview.torso().global_transform
	var ground: = _ground_level()
	match str(_leg_drag.joint):
		"toe":
			var floor_plane: = Plane(Vector3.UP, torso * Vector3(0.0, ground, 0.0))
			var hit: Variant = floor_plane.intersects_ray(origin, dir)
			if hit == null:
				return
			var local: = torso.affine_inverse() * (hit as Vector3)
			leg["toe"] = Vector3( - local.x if twin else local.x, ground, local.z)
		"hip", "base":
			var ray: = _body_ray(at)
			var hit: Variant = _body.raycast(ray[0], ray[1])
			if hit == null:
				return
			var p: = hit as Vector3
			leg["p"] = Vector3( - p.x, p.y, p.z) if twin else p
		"j0", "j1", "j2":
			var hit: Variant = _drag_plane.intersects_ray(origin, dir)
			if hit == null or not leg.has("joints"):
				return
			var local: = torso.affine_inverse() * (hit as Vector3)
			if twin:
				local.x = - local.x
			var joints: Array = (leg.joints as Array).duplicate()
			joints[int(str(_leg_drag.joint).substr(1))] = local - (leg.p as Vector3)
			leg["joints"] = joints
		var joint:
			var hit: Variant = _drag_plane.intersects_ray(origin, dir)
			if hit == null:
				return
			var local: = torso.affine_inverse() * (hit as Vector3)
			if twin:
				local.x = - local.x
			var hip: Vector3 = leg.p
			var t: Vector3 = leg.get("toe", hip)
			leg[joint] = LegChain.place_of(hip, Vector3(t.x, ground, t.z), local)
	_changed(false)





func _grab_part(at: Vector2) -> bool:
	var hit: = _preview.part_at(_camera.project_ray_origin(at), _camera.project_ray_normal(at))
	if hit.is_empty():
		return false
	_start_part_drag(int(hit.index), hit.twin == true)
	return true


func _start_part_drag(index: int, twin: bool) -> void :
	_leg_drag = {"part": index, "twin": twin, "joint": "part"}
	_drag_snapshot = _snapshot()
	_dragging = true
	_hint.text = JOINT_HINTS.part




func _drag_part(at: Vector2) -> void :
	var parts: Array = _layout.parts
	var index: = int(_leg_drag.part)
	if index < 0 or index >= parts.size():
		return
	var part: Dictionary = parts[index]
	var def: = ContentDB.get_def(&"PartDef", StringName(str(part.get("part", "")))) as PartDef
	var ray: = _body_ray(at)
	var hit: Variant = _body.raycast(ray[0], ray[1])
	if hit == null or def == null:
		return
	var p: = hit as Vector3
	if _leg_drag.twin == true:
		p.x = - p.x
	var n: = _body.normal(p)
	var tag: = CreatureBody.facing_tag(n)
	if not def.socket_tags.has(tag):
		_hint.text = "%s doesn't go on the %s. It fits: %s." % [def.get_title(), tag, ", ".join(def.socket_tags)]
		return
	part["p"] = p
	part["n"] = n
	_hint.text = JOINT_HINTS.part
	_preview.set_parts(CreaturePhase.parts_with_defs(parts))
	_refresh_joint_dots()




func _build() -> void :
	var backdrop: = ColorRect.new()
	backdrop.color = Color(0.03, 0.06, 0.08, 0.96)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var row: = HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 0)
	add_child(row)

	var view: = Control.new()
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(view)
	var container: = SubViewportContainer.new()
	container.stretch = true
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	container.gui_input.connect(_on_view_input)
	view.add_child(container)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_2X
	container.add_child(_viewport)
	_build_preview_world()
	var controls: = Label.new()
	controls.text = "Drag the background to turn the view  ·  Shift-drag or W/S to move it up and down  ·  Scroll or pinch to zoom  ·  F to see it all"
	controls.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	controls.add_theme_font_size_override("font_size", 13)
	controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	controls.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 12)
	controls.grow_vertical = Control.GROW_DIRECTION_BEGIN
	view.add_child(controls)

	var panel: = PanelContainer.new()
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	row.add_child(panel)
	var box: = VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var title: = Label.new()
	title.text = "Creature Editor"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", UiTheme.ACCENT)
	box.add_child(title)
	var tabs: = HBoxContainer.new()
	box.add_child(tabs)
	for t in [Tab.BODY, Tab.PARTS, Tab.ORGANS, Tab.COLOR]:
		var b: = Button.new()
		b.text = TAB_NAMES[t]
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_set_tab.bind(t))
		tabs.add_child(b)
		_tab_buttons[t] = b
	var scroll: = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var pages: = VBoxContainer.new()
	pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(pages)
	_pages[Tab.BODY] = _build_body_page(pages)
	_pages[Tab.PARTS] = _build_parts_page(pages)
	_pages[Tab.ORGANS] = _build_organs_page(pages)
	_pages[Tab.COLOR] = _build_color_page(pages)

	_hint = _note(box, "")
	_hint.add_theme_color_override("font_color", UiTheme.ACCENT)
	_info = _note(box, "")
	var copy: = CheckBox.new()
	copy.text = "Also use this for the other layout"
	copy.tooltip_text = "Your Active and Idle layouts share the body; this copies the parts and organs too."
	copy.focus_mode = Control.FOCUS_NONE
	copy.toggled.connect( func(on: bool) -> void : _copy_to_other = on)
	box.add_child(copy)
	var footer: = HBoxContainer.new()
	box.add_child(footer)
	_button(footer, "Undo", undo)
	_button(footer, "Redo", redo)
	_button(footer, "Cancel", close.bind(false))
	var done: = _button(footer, "Done", close.bind(true))
	done.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _build_body_page(parent: Control) -> Control:
	var page: = VBoxContainer.new()
	page.add_theme_constant_override("separation", 6)
	parent.add_child(page)
	_note(page, "Click a shape to select it, drag to move it. Shapes melt into one skin. A shape without Mirror stays on the center line.")
	var add_row: = HFlowContainer.new()
	page.add_child(add_row)
	for kind in PrimBody.Kind.size():
		_button(add_row, "+ " + PrimBody.KIND_NAMES[kind], add_shape.bind(kind))
	_shape_list = VBoxContainer.new()
	page.add_child(_shape_list)
	_shape_panel = VBoxContainer.new()
	page.add_child(_shape_panel)
	var tools: = HBoxContainer.new()
	_shape_panel.add_child(tools)
	_mirror_check = CheckBox.new()
	_mirror_check.text = "Mirror"
	_mirror_check.tooltip_text = "Give this shape a twin on the other side. Without one, it stays on the center line."
	_mirror_check.focus_mode = Control.FOCUS_NONE
	_mirror_check.toggled.connect( func(on: bool) -> void :
		if _syncing or _selected < 0:
			return
		_push_undo()
		var shape: = _body.shapes[_selected]
		var pins: = _pin_attachments(_selected)
		shape.mirror = on

		if not on:
			shape.center.x = 0.0
		_unpin_attachments(pins)
		_changed(false))
	tools.add_child(_mirror_check)
	_button(tools, "Duplicate", duplicate_selected)
	_button(tools, "Delete", delete_selected)
	_label(_shape_panel, "Material")
	var materials: = HFlowContainer.new()
	_shape_panel.add_child(materials)
	for m: SkinMaterialDef in ContentDB.get_all(&"SkinMaterialDef"):
		var b: = Button.new()
		b.text = m.get_title()
		b.tooltip_text = m.get_description()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.icon = _swatch(m.swatch)
		b.pressed.connect(set_shape_material.bind(m.id))
		materials.add_child(b)
		_material_buttons[m.id] = b
	_button(_shape_panel, "Use this material on every shape", func() -> void :
		if _selected < 0:
			return
		_push_undo()
		for s in _body.shapes:
			s.material = _body.shapes[_selected].material
		_changed(false))
	_label(_shape_panel, "Size")
	for axis in ["x", "y", "z"]:
		_slider(_shape_panel, "s" + axis, "  " + axis.to_upper(), PrimBody.MIN_SIZE, 2.0, 0.01)
	_label(_shape_panel, "Turn")
	for axis in ["x", "y", "z"]:
		_slider(_shape_panel, "r" + axis, "  " + axis.to_upper(), -180.0, 180.0, 1.0)
	_label(_shape_panel, "Position")
	for axis in ["x", "y", "z"]:
		_slider(_shape_panel, "p" + axis, "  " + axis.to_upper(), - MOVE_RANGE, MOVE_RANGE, 0.01)
	_label(page, "Blend (how softly shapes melt together)")
	_blend_slider = _plain_slider(page, 0.0, 0.6, 0.01, _body.blend, func(v: float) -> void :
		_body.blend = v
		_changed(false))
	_button(page, "Reset to your cell's shape", func() -> void :
		_push_undo()
		_body = _cell_body.copy() if _cell_body != null else PrimBody.default_creature()
		_select(0)
		_changed(true))
	return page


func _build_parts_page(parent: Control) -> Control:
	var page: = VBoxContainer.new()
	page.add_theme_constant_override("separation", 6)
	parent.add_child(page)
	_dna_label = _label(page, "")
	_note(page, "Pick a part, then click the skin where it should grow. Drag a placed part (or its dot) to move it, and size or turn it in its row under On the body. Legs walk on any shape: drag the dots on a leg to shape it (toe tip, ankle, knee, hip), and raise the body to stand taller. New parts are found in skeletons out in the world.")
	var mirror: = CheckBox.new()
	mirror.text = "Mirrored pairs"
	mirror.button_pressed = _mirror_parts
	mirror.focus_mode = Control.FOCUS_NONE
	mirror.toggled.connect( func(on: bool) -> void : _mirror_parts = on)
	page.add_child(mirror)
	_label(page, "Abilities")
	_skills_label = _note(page, "")
	_part_rows = VBoxContainer.new()
	page.add_child(_part_rows)
	_label(page, "On the body")
	_placed_list = VBoxContainer.new()
	page.add_child(_placed_list)
	return page


func _build_organs_page(parent: Control) -> Control:
	var page: = VBoxContainer.new()
	page.add_theme_constant_override("separation", 6)
	parent.add_child(page)
	_note(page, "Organs work inside you. They don't count against the complexity budget, but only so many fit. "
		+ "A second of the same organ works at %d%% of the first, a third at %d%%." % [roundi(PartMath.FALLOFF * 100.0), 
		roundi(PartMath.FALLOFF * PartMath.FALLOFF * 100.0)])
	_organ_rows = VBoxContainer.new()
	page.add_child(_organ_rows)
	return page


func _build_color_page(parent: Control) -> Control:
	var page: = VBoxContainer.new()
	page.add_theme_constant_override("separation", 6)
	parent.add_child(page)
	_label(page, "Hue")
	_hue_slider = _plain_slider(page, 0.0, 1.0, 0.005, fposmod(_hue, 1.0), func(v: float) -> void :
		_hue = v
		_preview.set_colors(CreatureBody.hued(_base_colors, _hue)))
	_note(page, "Your colors came with you from the tide pool. Shift them as you like.")
	return page


func _build_preview_world() -> void :
	var env: = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = LandKit.make_sky()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = LandKit.AIR_AMBIENT
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_env: = WorldEnvironment.new()
	world_env.environment = env
	_viewport.add_child(world_env)
	var sun: = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, 35.0, 0.0)
	sun.light_energy = LandKit.SUN_ENERGY
	sun.light_color = LandKit.SUN_COLOR
	_viewport.add_child(sun)
	_ground = MeshInstance3D.new()
	var disc: = CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.05
	_ground.mesh = disc
	_ground.material_override = LandKit.sand_material(1.0, -5.0, 0.5)
	_ground.position.y = -0.025
	_viewport.add_child(_ground)
	_camera = Camera3D.new()
	_camera.fov = 40.0
	_viewport.add_child(_camera)
	_preview = CreatureBody.new()
	_viewport.add_child(_preview)
	_overlay_mat = _overlay_material(OVERLAY_COLOR)
	_overlay_twin_mat = _overlay_material(OVERLAY_TWIN_COLOR)
	_overlay = MeshInstance3D.new()
	_overlay.material_override = _overlay_mat
	_preview.torso().add_child(_overlay)
	_overlay_twin = MeshInstance3D.new()
	_overlay_twin.material_override = _overlay_twin_mat
	_preview.torso().add_child(_overlay_twin)


func _place_camera() -> void :
	if _camera == null:
		return


	var lift: = _preview.rig.lift
	var base: = lift * (0.8 if lift < 1.2 else 0.55)
	var top: = lift + (_preview.shape.bound if _preview.shape != null else 1.0)
	_rise = clampf(_rise, - base, maxf(top - base, 0.0))
	var target: = Vector3(0.0, base + _rise, 0.0)
	var offset: = Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, _pitch) * Vector3(0.0, 0.0, _distance)
	_camera.position = target + offset
	_camera.look_at(target, Vector3.UP)


static func _overlay_material(color: Color) -> StandardMaterial3D:
	var m: = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = color
	m.render_priority = 2
	return m



func _refresh_overlay() -> void :
	if _overlay == null:
		return
	_overlay.visible = _selected >= 0 and _tab == Tab.BODY
	_overlay_twin.visible = false
	if not _overlay.visible:
		return
	var s: = _body.shapes[_selected]
	_overlay.mesh = _shape_mesh(s.kind)
	_overlay.transform = _shape_transform(s)
	var twin: = s.twin()
	if twin != null:
		_overlay_twin.visible = true
		_overlay_twin.mesh = _overlay.mesh
		_overlay_twin.transform = _shape_transform(twin)


static func _shape_mesh(kind: int) -> Mesh:
	match kind:
		PrimBody.Kind.BOX:
			var b: = BoxMesh.new()
			b.size = Vector3.ONE * 2.0
			return b
		PrimBody.Kind.CAPSULE:
			var c: = CapsuleMesh.new()
			c.radius = 1.0
			c.height = 4.0
			return c
		PrimBody.Kind.CYLINDER:
			var y: = CylinderMesh.new()
			y.top_radius = 1.0
			y.bottom_radius = 1.0
			y.height = 2.0
			return y
	var s: = SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	return s


static func _shape_transform(s: PrimBody.Prim) -> Transform3D:
	var size: = s.size
	if s.kind == PrimBody.Kind.CAPSULE:
		size = Vector3(s.size.x, s.size.y * 0.5, s.size.z)
	return Transform3D(s.basis() * Basis.from_scale(size), s.center)




func _set_tab(t: Tab) -> void :
	_tab = t
	for k in _pages:
		(_pages[k] as Control).visible = k == t
	for k in _tab_buttons:
		(_tab_buttons[k] as Button).button_pressed = k == t
	_hint.text = ""
	if t == Tab.PARTS or t == Tab.ORGANS:
		_refresh_parts()
	_refresh_shape_list()
	_refresh_overlay()
	_refresh_info()
	_refresh_joint_dots()


func _refresh_shape_list() -> void :
	for c in _shape_list.get_children():
		c.queue_free()
	for i in _body.shapes.size():
		var s: = _body.shapes[i]
		var b: = Button.new()
		var mat: = ContentDB.get_def(&"SkinMaterialDef", s.material)
		b.text = "%d. %s%s  ·  %s" % [i + 1, PrimBody.KIND_NAMES[s.kind], " (mirrored)" if s.twin() != null else "", 
			mat.get_title() if mat != null else String(s.material)]
		b.toggle_mode = true
		b.button_pressed = i == _selected
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect( func() -> void :
			_select(i)
			_refresh_shape_list())
		_shape_list.add_child(b)


func _sync_panel() -> void :
	if _shape_panel == null:
		return
	_shape_panel.visible = _selected >= 0
	if _selected < 0:
		return
	_syncing = true
	var s: = _body.shapes[_selected]
	_mirror_check.button_pressed = s.mirror
	for id in _material_buttons:
		(_material_buttons[id] as Button).button_pressed = id == s.material
	var values: = {"sx": s.size.x, "sy": s.size.y, "sz": s.size.z, 
		"rx": rad_to_deg(s.rotation.x), "ry": rad_to_deg(s.rotation.y), "rz": rad_to_deg(s.rotation.z), 
		"px": s.center.x, "py": s.center.y, "pz": s.center.z}
	for key in values:
		(_sliders[key] as HSlider).value = values[key]

	(_sliders["px"] as HSlider).editable = s.mirror
	_blend_slider.value = _body.blend
	_syncing = false


func _refresh_parts() -> void :
	if _part_rows == null:
		return
	_dna_label.text = "DNA: %s" % NumberFormatter.format(Economy.get_amount(&"dna"))
	for c in _part_rows.get_children():
		c.queue_free()
	var defs: = available_parts(false)
	for group in GROUPS:
		var any: = false
		for def in defs:
			if group_of(def) != group:
				continue
			if not any:
				_label(_part_rows, group)
				any = true
			_part_rows.add_child(_part_row(def))
	_refresh_placed()
	_refresh_organs()


func _refresh_placed() -> void :
	if _placed_list == null:
		return
	for c in _placed_list.get_children():
		c.queue_free()
	_skills_label.text = skills_text(CreaturePhase.skill_levels(_layout))
	if _skills_label.text.is_empty():
		_skills_label.text = "None yet."
	if _walking():
		_stand_row()
	for key in ["legs", "parts"]:
		var list: Array = _layout[key]
		for i in list.size():
			var l: Dictionary = list[i]
			var def: = ContentDB.get_def(&"PartDef", StringName(str(l.part)))
			var row: = HBoxContainer.new()
			_placed_list.add_child(row)
			var name_label: = Label.new()
			name_label.text = "%s%s" % [def.get_title() if def != null else str(l.part), " (pair)" if (l.get("mirror", false) == true) else ""]
			name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(name_label)
			_button(row, "Remove", _remove_placed.bind(key, i))
			if key == "legs":
				var limb: = def as LegPartDef
				if limb != null:
					_look_row(l)
				for k in 3:
					_thickness_row(l, k, SEGMENT_NAMES[limb.style if limb != null else 1][k])
			elif def != null and not (def as PartDef).is_internal():
				_part_size_rows(l)
	if _placed_list.get_child_count() == 0:
		_note(_placed_list, "Nothing yet. With no legs, you'll slither.")



func _stand_row() -> void :
	var row: = HBoxContainer.new()
	_placed_list.add_child(row)
	var label: = Label.new()
	label.text = "Stand height"
	label.custom_minimum_size = Vector2(110, 0)
	row.add_child(label)
	var bottom: = _preview.bottom()
	var slider: = _plain_slider(row, 0.0, MAX_STAND, 0.01, clampf(bottom - _ground_level(), 0.0, MAX_STAND), func(v: float) -> void :
		_layout["ground"] = _preview.bottom() - v
		_changed(false))
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.tooltip_text = "Raise the body: the feet stay on the ground and the legs stretch between."



func _look_row(leg: Dictionary) -> void :
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_placed_list.add_child(row)
	var label: = Label.new()
	label.text = "  Look"
	label.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	label.custom_minimum_size = Vector2(70, 0)
	row.add_child(label)
	var group: = ButtonGroup.new()
	for spec: Array in [[LegChain.SMOOTH, "Smooth skin", "One tube of skin that grows out of the body, in its material."], 
			[LegChain.JOINTED, "Jointed", "Hard segments with a joint between each, like an insect's."]]:
		var b: = Button.new()
		b.text = spec[1]
		b.tooltip_text = spec[2]
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.button_pressed = (spec[0] == LegChain.SMOOTH) == LegChain.is_smooth(leg)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var style: String = spec[0]
		b.pressed.connect( func() -> void :
			if str(leg.get("style", LegChain.SMOOTH)) == style:
				return
			_push_undo()
			leg["style"] = style
			_changed(false))
		row.add_child(b)



func _part_size_rows(part: Dictionary) -> void :
	for spec: Array in [["Size", "size", CreatureBody.PART_SIZE_MIN, CreatureBody.PART_SIZE_MAX, 0.05, 1.0, 1.0], 
			["Turn", "spin", -180.0, 180.0, 5.0, 0.0, rad_to_deg(1.0)]]:
		var row: = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_placed_list.add_child(row)
		var label: = Label.new()
		label.text = "  " + str(spec[0])
		label.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
		label.custom_minimum_size = Vector2(70, 0)
		row.add_child(label)
		var key: String = spec[1]
		var k: float = spec[6]
		var slider: = _plain_slider(row, spec[2], spec[3], spec[4], float(part.get(key, spec[5])) * k, func(v: float) -> void :
			part[key] = v / k
			_preview.set_parts(CreaturePhase.parts_with_defs(_layout.parts)))
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.tooltip_text = "How big it grows (its look only)." if key == "size" else "Turn it about where it sits on the skin."



func _thickness_row(leg: Dictionary, k: int, title: String) -> void :
	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_placed_list.add_child(row)
	var label: = Label.new()
	label.text = "  " + title
	label.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	label.custom_minimum_size = Vector2(70, 0)
	row.add_child(label)
	var thick: Vector3 = leg.get("thick", Vector3.ONE)
	var slider: = _plain_slider(row, LegChain.THICK_MIN, LegChain.THICK_MAX, 0.05, thick[k], func(v: float) -> void :
		var t: Vector3 = leg.get("thick", Vector3.ONE)
		t[k] = v
		leg["thick"] = t
		_changed(false))
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _refresh_organs() -> void :
	if _organ_rows == null:
		return
	for c in _organ_rows.get_children():
		c.queue_free()
	_label(_organ_rows, "Organ slots: %d / %d" % [(_layout.organs as Array).size(), organ_slots])
	var defs: = available_parts(true)
	if defs.is_empty():
		_note(_organ_rows, "No organs yet.")
	for def in defs:
		var box: = _part_row(def)


		var level: = maxi(Evolution.loadout.level_of(def.id), 1)
		_note(box, def.get_description())
		var does: = organ_effects(def, level)
		if not does.is_empty():
			var l: = _note(box, does)
			l.add_theme_color_override("font_color", UiTheme.ACCENT.darkened(0.2))
		if level < Evolution.max_level_of(def):
			var more: = organ_per_level(def, level)
			if not more.is_empty():
				_note(box, "Each level: " + more)
		if Evolution.loadout.is_unlocked(def.id):
			var row: = box.get_child(0) as HBoxContainer
			var inside: = (_layout.organs as Array).count(def.id)
			var add: = _button(row, "Add", _change_organ.bind(def.id, true))
			row.move_child(add, 1)
			if inside > 0:
				var name_label: = row.get_child(0) as Label
				name_label.text += "  ×%d" % inside
				var take: = _button(row, "Remove", _change_organ.bind(def.id, false))
				row.move_child(take, 2)
		_organ_rows.add_child(box)




static func organ_effects(def: PartDef, level: int) -> String:
	var bits: = PackedStringArray()
	for e in def.effects:
		if e is GeneratorEffect:
			var g: = e as GeneratorEffect
			var mult: = Stats.get_value(g.mult_stat) if g.mult_stat != &"" else 1.0
			var rate: = g.rate(GameState.get_phase_value(&"size"), level, 1.0, mult)
			var res: = ContentDB.get_def(&"ResourceDef", g.resource)
			bits.append("+%s %s/s%s%s" % [NumberFormatter.format(rate), res.get_title() if res != null else String(g.resource).capitalize(), 
				" at your size" if g.size_exponent > 0.0 else "", ", in daylight" if g.needs_light else ""])
	bits.append_array(_mods_text(PartMath.stat_mods(def, level, 1)))
	return "  ·  ".join(bits)



static func organ_per_level(def: PartDef, level: int) -> String:
	var bits: = PackedStringArray()
	for e in def.effects:
		if e is GeneratorEffect and (e as GeneratorEffect).per_level_bonus > 0.0:
			var g: = e as GeneratorEffect
			var mult: = Stats.get_value(g.mult_stat) if g.mult_stat != &"" else 1.0
			var mass: = GameState.get_phase_value(&"size")
			var res: = ContentDB.get_def(&"ResourceDef", g.resource)
			bits.append("+%s %s/s" % [NumberFormatter.format(g.rate(mass, level + 1, 1.0, mult) - g.rate(mass, level, 1.0, mult)), 
				res.get_title() if res != null else String(g.resource).capitalize()])
	var mods: Array = []
	for e in def.per_level_effects:
		if e is StatModifierEffect:
			mods.append(PartMath.scaled(e as StatModifierEffect, 1.0))
	bits.append_array(_mods_text(mods))
	return "  ·  ".join(bits)



static func _mods_text(mods: Array) -> PackedStringArray:
	var merged: = {}
	var order: Array = []
	for m: Dictionary in mods:
		var key: = "%s/%d" % [m.stat, int(m.op)]
		if not merged.has(key):
			merged[key] = m.duplicate()
			order.append(key)
		elif int(m.op) == StatModifierEffect.Op.MULT:
			merged[key].value = float(merged[key].value) * float(m.value)
		else:
			merged[key].value = float(merged[key].value) + float(m.value)
	var out: = PackedStringArray()
	for key in order:
		var m: Dictionary = merged[key]
		var stat: = ContentDB.get_def(&"StatDef", m.stat) as StatDef
		var title: = stat.get_title() if stat != null else String(m.stat)
		var v: = float(m.value)
		var amount: = ""
		match int(m.op):
			StatModifierEffect.Op.MULT:
				amount = _pct(v - 1.0)
			StatModifierEffect.Op.ADD_PCT:
				amount = _pct(v)
			_:
				if stat != null and stat.display == StatDef.Display.PERCENT:
					amount = _pct(v) + (stat.unit if stat != null else "")
				else:
					amount = ("+" if v >= 0.0 else "") + NumberFormatter.format(v) + (stat.unit if stat != null else "")
		out.append("%s %s" % [title, amount])
	return out



static func _pct(share: float) -> String:
	var p: = share * 100.0
	return ("%+.1f%%" % p) if absf(p) < 1.0 else ("%+d%%" % roundi(p))


func _refresh_info() -> void :
	if _info == null:
		return
	_info.text = "Complexity %d / %d  ·  Organs %d / %d  ·  Shapes set your proportions; your Mass sets your size." % [
		CreaturePhase.complexity(_body, _layout), complexity_budget, (_layout.organs as Array).size(), organ_slots]
	var phase: = get_tree().get_first_node_in_group(&"phase") if is_inside_tree() else null
	var lock: StringName = phase.get(&"diet_lock") if phase != null and &"diet_lock" in phase else &""
	_info.text += "\n" + ("Diet: %s, for life (only its mouths are offered)." % Diet.label(lock) if lock != &""\
	else "Your first mouth sets your line's diet for life.")




static func _swatch(color: Color) -> Texture2D:
	var img: = Image.create(14, 14, false, Image.FORMAT_RGBA8)
	img.fill(color)
	return ImageTexture.create_from_image(img)


func _slider(parent: Control, key: String, text: String, lo: float, hi: float, step: float) -> void :
	var row: = HBoxContainer.new()
	parent.add_child(row)
	var label: = Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(36, 0)
	row.add_child(label)
	var slider: = HSlider.new()
	slider.min_value = lo
	slider.max_value = hi
	slider.step = step
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.focus_mode = Control.FOCUS_NONE
	var value: = Label.new()
	value.custom_minimum_size = Vector2(54, 0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	slider.value_changed.connect( func(v: float) -> void :
		value.text = ("%.0f°" % v) if key.begins_with("r") else ("%.2f" % v)
		_set_value(key, v))

	slider.drag_started.connect( func() -> void : _push_undo())
	row.add_child(slider)
	row.add_child(value)
	_sliders[key] = slider


func _plain_slider(parent: Control, lo: float, hi: float, step: float, value: float, on_change: Callable) -> HSlider:
	var slider: = HSlider.new()
	slider.min_value = lo
	slider.max_value = hi
	slider.step = step
	slider.value = value
	slider.focus_mode = Control.FOCUS_NONE
	slider.value_changed.connect( func(v: float) -> void :
		if not _syncing:
			on_change.call(v))
	slider.drag_started.connect( func() -> void : _push_undo())
	parent.add_child(slider)
	return slider


func _button(parent: Control, text: String, action: Callable) -> Button:
	var b: = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _label(parent: Control, text: String) -> Label:
	var l: = Label.new()
	l.text = text
	l.add_theme_color_override("font_color", UiTheme.ACCENT)
	l.add_theme_font_size_override("font_size", 15)
	parent.add_child(l)
	return l


func _note(parent: Control, text: String) -> Label:
	var l: = Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	parent.add_child(l)
	return l
