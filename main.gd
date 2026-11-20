extends Node









const FIRST_PHASE: = &"micro"

@onready var phase_host: Node = $PhaseHost
@onready var ui_layer: CanvasLayer = $UI

var hud: Control
var phase: Node


func _ready() -> void :
	UiTheme.install_fallback_font()

	ui_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	SaveManager.load_game()
	_enter_phase(GameState.current_phase)
	Unlocks.check_now()
	_refresh_hud()
	OfflineProgress.apply_since(SaveManager.loaded_saved_at)
	TimeManager.start()
	SaveManager.start_autosave()
	ui_layer.add_child(BeginOverlay.new())
	if OS.is_debug_build():
		ui_layer.add_child(DevConsole.new())
		ui_layer.add_child(DevMenu.new())
	EventBus.phase_completed.connect(_on_phase_completed)

	EventBus.phase_advance_requested.connect(_advance_phase, CONNECT_DEFERRED)


func _enter_phase(id: StringName) -> void :
	var def: = ContentDB.get_def(&"PhaseDef", id) as PhaseDef
	if def == null or not ResourceLoader.exists(def.scene_path):

		push_error("Main: unknown phase '%s'; back to '%s'" % [id, FIRST_PHASE])
		if id == FIRST_PHASE:
			return
		GameState.return_to_phase(FIRST_PHASE)
		_enter_phase(FIRST_PHASE)
		return
	var hud_script: Script = def.hud_script if def.hud_script != null else Hud
	hud = hud_script.new() as Control
	ui_layer.add_child(hud)
	ui_layer.move_child(hud, 0)
	var scene: = load(def.scene_path) as PackedScene
	phase = scene.instantiate()
	phase_host.add_child(phase)


func _refresh_hud() -> void :
	if hud != null and hud.has_method(&"refresh_all"):
		hud.call(&"refresh_all")


func _on_phase_completed(phase_id: StringName) -> void :
	var card: = StageCompleteScreen.new()
	card.setup(phase_id)
	ui_layer.add_child(card)








func _advance_phase(to_id: StringName, noticed: = false) -> void :
	var def: = ContentDB.playable_phase(to_id)
	if def == null:
		push_warning("Main: stage '%s' isn't available yet" % to_id)
		EventBus.phase_sandbox_requested.emit()
		return

	if not noticed and not def.arrival_notice.is_empty():
		var notice: = StageNotice.new()
		notice.setup(def.arrival_notice_title, def.arrival_notice, "Begin the %s" % def.get_title())
		notice.accepted.connect(_advance_phase.bind(to_id, true), CONNECT_DEFERRED)
		add_child(notice)
		return


	var cover: = StageCover.new()
	cover.set_text(def.get_title())
	add_child(cover)
	await cover.shown()
	SaveManager.write_backup()
	var from: = GameState.current_phase
	var figures: Dictionary = phase.call(&"heritage_snapshot") if phase != null and phase.has_method(&"heritage_snapshot") else {}
	GameState.set_heritage(to_id, from, Heritage.of_stage(from, def.heritage_strength), figures)
	var archived: = {"resources": _archive_phase_resources()}


	for node: Node in [phase, hud]:
		if node != null:
			node.get_parent().remove_child(node)
			node.free()
	phase = null
	hud = null
	GameState.advance_phase(to_id, archived)
	_enter_phase(to_id)
	Unlocks.check_now()
	_refresh_hud()
	SaveManager.save_game()

	for i in 2:
		await RenderingServer.frame_post_draw
	cover.fade_out()



func _archive_phase_resources() -> Dictionary:
	var out: = {}
	for res: ResourceDef in ContentDB.get_all(&"ResourceDef"):
		if res.scope == ResourceDef.Scope.PHASE:
			var amount: = Economy.get_amount(res.id)
			out[String(res.id)] = amount
			if amount > 0.0:
				Economy.spend({res.id: amount}, &"phase_archive")
	return out
