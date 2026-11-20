extends SceneTree








func _initialize() -> void :
	var check: = OS.get_cmdline_user_args().has("--check")
	var table: = BalanceTable.load_table()
	if table.is_empty():
		push_error("apply_balance: %s is missing or empty" % BalanceTable.DEFAULT_PATH)
		quit(1)
		return
	var changed_files: = 0
	var changed_fields: = 0
	var failures: = 0
	for section: String in table:
		var path: = BalanceTable.resource_path(section)
		if not ResourceLoader.exists(path):
			push_error("apply_balance: no file for [%s] (%s)" % [section, path])
			failures += 1
			continue
		var res: = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP)
		var fields: Dictionary = table[section]
		var diffs: PackedStringArray = []
		for key in fields:
			var before: Variant = BalanceTable.get_field(res, str(key))
			var err: = BalanceTable.set_field(res, str(key), fields[key])
			if not err.is_empty():
				push_error("apply_balance: [%s] %s" % [section, err])
				failures += 1
				continue
			var after: Variant = BalanceTable.get_field(res, str(key))
			if str(before) != str(after):
				diffs.append("%s: %s → %s" % [key, before, after])
		if diffs.is_empty():
			continue
		changed_files += 1
		changed_fields += diffs.size()
		print("[%s]\n  %s" % [section, "\n  ".join(diffs)])
		if not check:
			var save_err: = ResourceSaver.save(res, path)
			if save_err != OK:
				push_error("apply_balance: failed to save %s (%s)" % [path, error_string(save_err)])
				failures += 1
	var verb: = "would change" if check else "changed"
	print("apply_balance: %s %d field(s) in %d file(s), %d error(s)" % [verb, changed_fields, changed_files, failures])
	quit(1 if failures > 0 else 0)
