extends Node























const ENDPOINT_SETTING: = "increvolve/analytics/endpoint"
const DEBUG_SETTING: = "increvolve/analytics/send_from_debug"
const VERSION_SETTING: = "application/config/version"
const REPORT_PATH: = "/v1/report"
const QUEUE_MAX: = 40

const BEAT_INTERVAL: = 600.0
const RETRY_MIN: = 30.0
const RETRY_MAX: = 900.0

const END_DEBOUNCE: = 10.0

const QUIT_WAIT: = 3.0


var endpoint: = ""
var _dev_override: = false
var _allow_debug: = false
var _state: Dictionary = {}
var _state_dir: = "-"
var _pending: Array[Dictionary] = []
var _http: HTTPRequest
var _busy: = false
var _quitting: = false
var _in_flight: = ""
var _retry_in: = 0.0
var _backoff: = RETRY_MIN
var _since_report: = 0.0
var _session_s: = 0.0
var _started: = false
var _last_end: = - INF
var _js_visibility_cb: JavaScriptObject
var _js_sent_cb: JavaScriptObject


func _ready() -> void :
	process_mode = Node.PROCESS_MODE_ALWAYS
	endpoint = str(ProjectSettings.get_setting(ENDPOINT_SETTING, ""))
	_allow_debug = bool(ProjectSettings.get_setting(DEBUG_SETTING, false))
	var selftest: = 0.0
	if OS.is_debug_build():
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--analytics-endpoint="):
				endpoint = arg.trim_prefix("--analytics-endpoint=")
				_dev_override = true
			if arg.begins_with("--stats-selftest"):
				selftest = maxf(float(arg.trim_prefix("--stats-selftest=")) if "=" in arg else 3.0, 1.0)
	endpoint = endpoint.strip_edges().trim_suffix("/")
	if endpoint.is_empty():
		return
	if not OS.has_feature("web"):
		_http = HTTPRequest.new()
		_http.timeout = 20.0
		_http.request_completed.connect(_on_request_completed)
		add_child(_http)

		get_tree().set_auto_accept_quit(false)
	EventBus.game_started.connect(_on_game_started)
	EventBus.tier_reached.connect( func(_tier: int) -> void : report.call_deferred("tier"))
	EventBus.phase_completed.connect( func(_id: StringName) -> void : report.call_deferred("emerge"))
	if OS.has_feature("web"):
		_hook_web()
	if selftest > 0.0:
		get_tree().create_timer(4.0).timeout.connect(_selftest.bind(selftest))





func _selftest(gap: float) -> void :
	print("stats selftest: eligible %s, endpoint %s" % [is_eligible(), endpoint])
	acknowledge_notice(true)
	EventBus.game_started.emit()
	for kind in ["tier", "beat", "end"]:
		await get_tree().create_timer(gap).timeout
		print("stats selftest: pending %d, busy %s, retry in %.0f s; sending %s" % [_pending.size(), _busy, _retry_in, kind])
		if kind == "end":
			_end_session()
		else:
			report(kind)
	for i in 4:
		await get_tree().create_timer(3.0).timeout
		print("stats selftest: pending %d, busy %s, retry in %.0f s" % [_pending.size(), _busy, _retry_in])


func _notification(what: int) -> void :
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		report("end")
		if _http != null:
			_quit_after_sending()





func _quit_after_sending() -> void :
	if _quitting:
		return
	_quitting = true
	var deadline: = Time.get_ticks_msec() + int(QUIT_WAIT * 1000.0)
	while not _pending.is_empty() and (_busy or _retry_in <= 0.0) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	get_tree().quit()


func is_configured() -> bool:
	return not endpoint.is_empty()




func is_eligible() -> bool:
	return eligible(is_configured(), _dev_override, SaveManager.profile, OS.is_debug_build(), _allow_debug)


static func eligible(configured: bool, dev_override: bool, profile: String, debug_build: bool, allow_debug: bool) -> bool:
	if not configured:
		return false
	if dev_override:
		return true
	return profile.is_empty() and ( not debug_build or allow_debug)


func is_sharing() -> bool:
	return is_eligible() and shares() and (_st().get("notice_seen", false) == true)



func shares() -> bool:
	return _st().get("share", true) == true



func needs_notice() -> bool:
	return is_eligible() and not (_st().get("notice_seen", false) == true)


func acknowledge_notice(share: bool) -> void :
	_st()["notice_seen"] = true
	set_sharing(share)



func set_sharing(on: bool) -> void :
	_st()["share"] = on
	_st()["notice_seen"] = true
	_save_state()
	if not on:
		for item in _pending:
			_remove_file(str(item.path))
		_pending.clear()
		_remove_queue_dir()


func build_version() -> String:
	var v: = str(ProjectSettings.get_setting(VERSION_SETTING, ""))
	return v if not v.is_empty() else "dev"




func short_player_id() -> String:
	return str(_st().get("player_id", "")).left(8)


func platform() -> String:
	return OS.get_name().to_lower().replace(" ", "") + ("-dbg" if OS.is_debug_build() else "")



func pending_count() -> int:
	return _pending.size()



func report(kind: String) -> void :
	if not _started or not is_sharing():
		return
	_since_report = 0.0
	var st: = _st()
	st["seq"] = int(st.get("seq", 0)) + 1
	_save_state()
	var seq: = int(st.seq)
	var body: = AnalyticsPayload.encode(AnalyticsPayload.build(kind, _meta(), SaveManager.build_save(), _settings()))
	var q: = AnalyticsPayload.query(str(st.player_id), GameState.run_id, seq, kind, build_version(), platform())
	var item: = {"seq": seq, "q": q, "b": body, "path": _queue_dir() + "%010d.rep" % seq}
	_write_item(item)
	_pending.append(item)
	while _pending.size() > QUEUE_MAX:
		_remove_file(str(_pending.pop_front().path))


	if kind == "end" and OS.has_feature("web") and _busy:
		_send_web(item, false)
	_pump()


func _process(delta: float) -> void :
	if not is_configured():
		return
	if _retry_in > 0.0:
		_retry_in -= delta
		if _retry_in <= 0.0:
			_pump()
	if not _started:
		return
	_session_s += delta
	_since_report += delta
	if _since_report >= BEAT_INTERVAL:
		report("beat")


func _on_game_started() -> void :
	_started = true
	if not is_sharing():
		return
	_load_queue()
	_st()["sessions"] = int(_st().get("sessions", 0)) + 1
	report("start")


func _meta() -> Dictionary:
	var screen: = DisplayServer.window_get_size()
	return {
		"build": build_version(), 
		"os": OS.get_name(), 
		"web": OS.has_feature("web"), 
		"debug": OS.is_debug_build(), 
		"locale": OS.get_locale_language(), 
		"screen": [screen.x, screen.y], 
		"t": Time.get_unix_time_from_system(), 
		"session": int(_st().get("sessions", 0)), 
		"session_s": _session_s, 

		"net": {"ok": int(_st().get("net_ok", 0)), "fail": int(_st().get("net_fail", 0)), 
			"last_fail": str(_st().get("net_last_fail", ""))}, 
	}


func _settings() -> Dictionary:
	return {
		"autopilot_delay": Settings.autopilot_delay, 
		"number_style": int(Settings.number_style), 
		"reduced_motion": Settings.reduced_motion, 
	}




func _url(q: String) -> String:
	return endpoint + REPORT_PATH + "?" + q


func _pump() -> void :
	if not is_configured() or _busy or _retry_in > 0.0 or _pending.is_empty():
		return
	var item: Dictionary = _pending[0]
	_busy = true
	_in_flight = str(item.path)
	if OS.has_feature("web"):
		_send_web(item, true)
		return

	var err: = _http.request_raw(_url(str(item.q)), PackedStringArray(["Content-Type: text/plain"]), 
		HTTPClient.METHOD_POST, item.b)
	if err != OK:
		_finish(0, "request error %d" % err)


func _on_request_completed(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void :
	_finish(code if result == HTTPRequest.RESULT_SUCCESS else 0, "result %d" % result)



func _finish(code: int, why: String) -> void :
	_busy = false
	if OS.is_debug_build():
		print("stats: sent, HTTP %d (%s)" % [code, why])
	var delivered: = code >= 200 and code < 300

	var refused: = code >= 400 and code < 500 and code != 429
	var st: = _st()
	if not (delivered or refused):
		st["net_fail"] = int(st.get("net_fail", 0)) + 1
		st["net_last_fail"] = "HTTP %d" % code if code > 0 else why
		if _backoff <= RETRY_MIN:
			push_warning("Analytics: couldn't deliver play stats (%s); retrying with backoff" % st.net_last_fail)
		_wait_and_retry()
		return
	st["net_ok"] = int(st.get("net_ok", 0)) + 1
	if refused:
		st["net_last_fail"] = "refused HTTP %d" % code
		push_warning("Analytics: the stats server refused a report (HTTP %d)" % code)
	for i in _pending.size():
		if str(_pending[i].path) == _in_flight:
			_pending.remove_at(i)
			break
	_remove_file(_in_flight)
	_in_flight = ""
	_backoff = RETRY_MIN
	_pump()


func _wait_and_retry() -> void :
	_retry_in = _backoff
	_backoff = minf(_backoff * 2.0, RETRY_MAX)




func _queue_dir() -> String:
	return SaveManager.save_dir() + "stats_queue/"


func _write_item(item: Dictionary) -> void :
	DirAccess.make_dir_recursive_absolute(_queue_dir())
	var f: = FileAccess.open(str(item.path), FileAccess.WRITE)
	if f != null:
		f.store_var({"q": item.q, "b": item.b})
		f.close()



func _load_queue() -> void :
	var dir: = _queue_dir()
	if not DirAccess.dir_exists_absolute(dir):
		return
	var known: = {}
	for item in _pending:
		known[item.path] = true
	var files: = DirAccess.get_files_at(dir)
	files.sort()
	var loaded: Array[Dictionary] = []
	for file in files:
		var path: = dir + file
		if known.has(path):
			continue
		var f: = FileAccess.open(path, FileAccess.READ)
		var stored: Variant = f.get_var() if f != null else null
		var d: Dictionary = stored if stored is Dictionary else {}
		if d.get("q") is String and d.get("b") is PackedByteArray:
			loaded.append({"seq": int(file.get_basename()), "q": d.q, "b": d.b, "path": path})
		else:
			_remove_file(path)
	loaded.append_array(_pending)
	_pending = loaded
	while _pending.size() > QUEUE_MAX:
		_remove_file(str(_pending.pop_front().path))


func _remove_file(path: String) -> void :
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


func _remove_queue_dir() -> void :
	var dir: = _queue_dir()
	if not DirAccess.dir_exists_absolute(dir):
		return
	for file in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + file)
	DirAccess.remove_absolute(dir)




func _state_path() -> String:
	return _state_dir + "stats.cfg"


func _st() -> Dictionary:
	var dir: = SaveManager.save_dir()
	if dir != _state_dir:
		_state_dir = dir
		_state = {}
		var cfg: = ConfigFile.new()
		if cfg.load(_state_path()) == OK and cfg.has_section("stats"):
			for key in cfg.get_section_keys("stats"):
				_state[key] = cfg.get_value("stats", key)
		if str(_state.get("player_id", "")).length() != 32:
			_state["player_id"] = AnalyticsPayload.random_id(16)
	return _state


func _save_state() -> void :
	_st()
	DirAccess.make_dir_recursive_absolute(_state_dir)
	var cfg: = ConfigFile.new()
	for key in _state:
		cfg.set_value("stats", key, _state[key])
	cfg.save(_state_path())




func _hook_web() -> void :
	var document: = JavaScriptBridge.get_interface("document")
	if document == null:
		return

	_js_visibility_cb = JavaScriptBridge.create_callback(_on_js_visibility_change)
	document.addEventListener("visibilitychange", _js_visibility_cb)
	_js_sent_cb = JavaScriptBridge.create_callback(_on_js_sent)
	var window: = JavaScriptBridge.get_interface("window")
	if window != null:
		window.increvolveSent = _js_sent_cb


func _on_js_visibility_change(_args: Array) -> void :
	var document: = JavaScriptBridge.get_interface("document")
	if document == null or str(document.visibilityState) != "hidden":
		return
	_end_session()


func _end_session() -> void :
	var now: = Time.get_ticks_msec() / 1000.0
	if now - _last_end < END_DEBOUNCE:
		return
	_last_end = now
	report("end")




func _send_web(item: Dictionary, notify: bool) -> void :
	var js: = """(function () {
	var bytes = Uint8Array.from(atob(%s), function (c) { return c.charCodeAt(0); });
	var done = %s ? window.increvolveSent : null;
	fetch(%s, {method: 'POST', body: bytes, keepalive: true, headers: {'Content-Type': 'text/plain'}})
		.then(function (r) { if (done) done(r.status, ''); },
			function (e) { if (done) done(0, String(e && e.message || e)); });
})();""" %[JSON.stringify(Marshalls.raw_to_base64(item.b)), "true" if notify else "false", JSON.stringify(_url(str(item.q)))]
	JavaScriptBridge.eval(js, true)


func _on_js_sent(args: Array) -> void :
	var code: = int(args[0]) if args.size() > 0 else 0
	_finish(code, "fetch: %s" % (str(args[1]) if args.size() > 1 and str(args[1]) != "" else "ok"))
