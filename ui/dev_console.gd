class_name DevConsole
extends PanelContainer


const HELP: = "Commands:\n  add <resource> <amount>   e.g. add biomass 1e6\n  grow <n>                  buy n Grows (Biomass is granted; the mass may still need placing)\n  timewarp <seconds>        apply offline progress for that long\n  timescale <x>             economy tick speed multiplier\n  reveal_all                reveal every feature and upgrade\n  save | wipe               save now | erase this profile's save and restart\n  profile [name]            show, or switch to a separate save profile (\"\" = your real save)\n  pacing                    tier arrival times, income by source and time split (this stage)\n  clear                     clear this log\nStage commands (microscopic):\n  tier <n>                  grow (and place the mass) until tier n (opens the eyes first if needed)\n  place                     add all unplaced mass evenly\n  bud <n>                   add n daughter cells (free)\n  spawn <creature> [ratio]  spawn a creature ahead of you (ratio = its Size ÷ yours)\n  event <id>                nutrient_bloom | mutagen | heat_burst | mutant | carcass_fall | sunbeam\n  see [n]                   senses up to sight level n (0 = the text phase, 5 = full; default: one more)\n  vents                     jump to the nearest Thermal Vents\n  emerge                    start Emergence now (requirements skipped)\n  legacy                    print the Legacy traits you'd get now"




















var _log: RichTextLabel
var _line: LineEdit


func _ready() -> void :
	theme = UiTheme.build()
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	offset_left = 16.0
	offset_right = 576.0
	offset_top = -300.0
	offset_bottom = -16.0
	visible = false
	var box: = VBoxContainer.new()
	add_child(box)
	_log = RichTextLabel.new()
	_log.scroll_following = true
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.add_theme_font_size_override("normal_font_size", 13)
	box.add_child(_log)
	_line = LineEdit.new()
	_line.placeholder_text = "help"
	_line.text_submitted.connect(_on_submit)
	box.add_child(_line)
	_print("Dev console. Type 'help'.")


func _input(event: InputEvent) -> void :
	if event.is_action_pressed("dev_console"):
		visible = not visible
		if visible:
			_line.grab_focus.call_deferred()
		else:
			_line.release_focus()
		get_viewport().set_input_as_handled()


func _print(text: String) -> void :
	_log.append_text(text + "\n")


func _on_submit(text: String) -> void :
	_line.clear()
	var args: = text.strip_edges().split(" ", false)
	if args.is_empty():
		return
	_print("> " + text)
	match args[0]:
		"help":
			_print(HELP)
		"add":
			if args.size() < 3:
				_print("usage: add <resource> <amount>")
				return
			Economy.add(StringName(args[1]), args[2].to_float(), &"debug")
		"grow":
			var n: = 1 if args.size() < 2 else args[1].to_int()
			for i in n:
				Economy.add(&"biomass", GameState.get_phase_value(&"grow_cost"), &"debug")
				EventBus.grow_requested.emit()
			_print("Size is now %.2f (%.2f more to place: `place` adds it)" % [GameState.get_phase_value(&"size"), 
				GameState.get_phase_value(&"unplaced_mass")])
		"timewarp":
			var seconds: = 3600.0 if args.size() < 2 else args[1].to_float()
			var report: = OfflineProgress.apply(seconds, &"timewarp")
			_print("Applied %s: %s" % [NumberFormatter.format_duration(seconds), str(report.gains)])
		"timescale":
			TimeManager.time_scale = 1.0 if args.size() < 2 else args[1].to_float()
			_print("Economy time scale ×%.1f" % TimeManager.time_scale)
		"reveal_all":
			for f: FeatureDef in ContentDB.get_all(&"FeatureDef"):
				Unlocks.reveal(f.id)
			for u: UpgradeDef in ContentDB.get_all(&"UpgradeDef"):
				Unlocks.reveal(Unlocks.upgrade_key(u.id))
		"save":
			_print("Saved." if SaveManager.save_game() else "Save failed.")
		"wipe":
			SaveManager.hard_reset()
		"profile":
			if args.size() < 2:
				_print("Profile: %s" % ("(real save)" if SaveManager.profile.is_empty() else SaveManager.profile))
			else:
				SaveManager.switch_profile("" if args[1] == "\"\"" else args[1])
		"pacing":
			_print(GameState.pacing_log().describe())
		"clear":
			_log.clear()
		_:

			var phase: = get_tree().get_first_node_in_group(&"phase")
			var reply: = str(phase.call(&"debug_command", args))\
			if phase != null and phase.has_method(&"debug_command") else ""
			_print(reply if not reply.is_empty() else "Unknown command. Type 'help'.")
