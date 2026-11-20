extends Node











const LOCAL_STORAGE_KEY: = "increvolve.7d3f9c.save"
const AUTOSAVE_INTERVAL: = 30.0
const REQUEST_DEBOUNCE: = 1.0



var profile: = ""
var autosave_enabled: = false

var loaded_saved_at: = 0.0
var last_saved_at: = 0.0

var _saveables: Dictionary = {}
var _data: Dictionary = {}
var _loaded_once: = false
var _autosave_timer: = 0.0
var _request_timer: = -1.0
var _js_visibility_cb: JavaScriptObject
var _js_pagehide_cb: JavaScriptObject





const DEV_PROFILE_SETTING: = "debug/increvolve/save_profile"


func _ready() -> void :
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.is_debug_build() and ProjectSettings.has_setting(DEV_PROFILE_SETTING):
		profile = str(ProjectSettings.get_setting(DEV_PROFILE_SETTING)).validate_filename()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--profile="):
			profile = arg.trim_prefix("--profile=").validate_filename()
	if OS.has_feature("web"):
		_hook_web()
	EventBus.upgrade_purchased.connect( func(_id: StringName, _level: int) -> void : request_save())


func save_dir() -> String:
	return "user://" if profile.is_empty() else "user://profiles/%s/" % profile


func save_path() -> String:
	return save_dir() + "save.json"




func switch_profile(new_profile: String) -> void :
	autosave_enabled = false
	_request_timer = -1.0
	profile = new_profile.validate_filename()
	DirAccess.make_dir_recursive_absolute(save_dir())
	get_tree().reload_current_scene()


func _bak_path() -> String:
	return save_dir() + "save.bak"


func _tmp_path() -> String:
	return save_dir() + "save.tmp"


func _storage_key() -> String:
	return LOCAL_STORAGE_KEY if profile.is_empty() else "%s.%s" % [LOCAL_STORAGE_KEY, profile]


func _notification(what: int) -> void :

	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()


func register(key: StringName, saveable: Object) -> void :
	_saveables[key] = saveable
	if _loaded_once:
		saveable.load_data(_section(key))


func unregister(key: StringName, saveable: Object) -> void :
	if _saveables.get(key) == saveable:
		if _loaded_once:
			_data[String(key)] = saveable.save_data()
		_saveables.erase(key)


func load_game() -> void :
	var data: = _read_newest()
	_apply_data(SaveCodec.migrate(data) if not data.is_empty() else {})
	loaded_saved_at = float(_data.get("saved_at", 0.0))
	EventBus.save_loaded.emit()


func start_autosave() -> void :
	autosave_enabled = true
	_autosave_timer = 0.0



func request_save() -> void :
	if _request_timer < 0.0:
		_request_timer = REQUEST_DEBOUNCE


func build_save() -> Dictionary:
	var data: = _data.duplicate(true)
	for key in _saveables:
		data[String(key)] = _saveables[key].save_data()
	data["version"] = SaveCodec.CURRENT_VERSION
	data["saved_at"] = Time.get_unix_time_from_system()
	return data


func save_game() -> bool:
	if not _loaded_once:
		return false
	var data: = build_save()
	var text: = SaveCodec.encode(data)
	var ok: bool = _write_file(text)
	_write_web_storage(text)
	_data = data
	last_saved_at = float(data.saved_at)
	EventBus.save_completed.emit(ok)
	return ok


func export_string() -> String:
	return SaveCodec.to_export_string(build_save())



func import_string(s: String) -> bool:
	var data: = SaveCodec.from_export_string(s)
	if data.is_empty():
		return false
	_apply_data(SaveCodec.migrate(data))
	save_game()
	get_tree().reload_current_scene()
	return true





func start_new_game() -> bool:
	if not write_backup():
		return false
	hard_reset()
	return true




func write_backup() -> bool:
	save_game()
	if not FileAccess.file_exists(save_path()):
		return true
	var stamp: = Time.get_datetime_string_from_system(false, true).replace(":", "-").replace(" ", "_")
	var backup: = save_dir() + "backup_%s.json" % stamp
	if DirAccess.copy_absolute(save_path(), backup) != OK:
		push_warning("SaveManager: couldn't back the save up to %s" % backup)
		return false
	return true



func hard_reset() -> void :
	autosave_enabled = false
	_apply_data({})
	for path in [save_path(), _bak_path(), _tmp_path()]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	if OS.has_feature("web"):
		_web_storage_call("removeItem", [_storage_key()])
	get_tree().reload_current_scene()


func _process(delta: float) -> void :
	if not autosave_enabled:
		return
	_autosave_timer += delta
	if _request_timer >= 0.0:
		_request_timer -= delta
		if _request_timer < 0.0:
			_autosave_timer = AUTOSAVE_INTERVAL
	if _autosave_timer >= AUTOSAVE_INTERVAL:
		_autosave_timer = 0.0
		save_game()


func _apply_data(data: Dictionary) -> void :
	_data = data
	_loaded_once = true
	for key in _saveables:
		_saveables[key].load_data(_section(key))


func _section(key: StringName) -> Dictionary:
	var section: Variant = _data.get(String(key), {})
	return section if section is Dictionary else {}


func _read_newest() -> Dictionary:
	var best: = {}
	for candidate in [_read_file(save_path()), _read_file(_bak_path()), SaveCodec.decode(_read_web_storage())]:
		var c: Dictionary = candidate
		if c.is_empty():
			continue
		if best.is_empty() or float(c.get("saved_at", 0.0)) > float(best.get("saved_at", 0.0)):
			best = c
	return best


func _read_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	return SaveCodec.decode(FileAccess.get_file_as_string(path))


func _write_file(text: String) -> bool:
	DirAccess.make_dir_recursive_absolute(save_dir())
	var f: = FileAccess.open(_tmp_path(), FileAccess.WRITE)
	if f == null:
		push_warning("SaveManager: can't write %s (%s)" % [_tmp_path(), error_string(FileAccess.get_open_error())])
		return false
	f.store_string(text)
	f.close()
	if FileAccess.file_exists(save_path()):
		if FileAccess.file_exists(_bak_path()):
			DirAccess.remove_absolute(_bak_path())
		DirAccess.rename_absolute(save_path(), _bak_path())
	return DirAccess.rename_absolute(_tmp_path(), save_path()) == OK




func _hook_web() -> void :
	var document: = JavaScriptBridge.get_interface("document")
	var window: = JavaScriptBridge.get_interface("window")
	if document == null or window == null:
		return

	_js_visibility_cb = JavaScriptBridge.create_callback(_on_js_visibility_change)
	_js_pagehide_cb = JavaScriptBridge.create_callback(_on_js_pagehide)
	document.addEventListener("visibilitychange", _js_visibility_cb)
	window.addEventListener("pagehide", _js_pagehide_cb)


func _on_js_visibility_change(_args: Array) -> void :
	var document: = JavaScriptBridge.get_interface("document")
	if document != null and str(document.visibilityState) == "hidden":
		save_game()


func _on_js_pagehide(_args: Array) -> void :
	save_game()


func _write_web_storage(text: String) -> void :
	if OS.has_feature("web"):
		_web_storage_call("setItem", [_storage_key(), text])


func _read_web_storage() -> String:
	if not OS.has_feature("web"):
		return ""
	var value: Variant = _web_storage_call("getItem", [_storage_key()])
	return "" if value == null else str(value)


func _web_storage_call(method: String, args: Array) -> Variant:
	var storage: = JavaScriptBridge.get_interface("localStorage")
	if storage == null:
		return null
	return storage.callv(method, args)
