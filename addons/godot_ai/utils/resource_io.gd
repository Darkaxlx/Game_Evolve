@tool
class_name McpResourceIO
extends RefCounted

const ErrorCodes: = preload("res://addons/godot_ai/utils/error_codes.gd")

















const IMPORT_SETTLE_MAX_FRAMES: = 300
const IMPORT_SETTLE_MAX_MSEC: = 3500











static func validate_home(params: Dictionary, require_property: bool = true) -> Variant:
	var node_path: String = params.get("path", "")
	var property: String = params.get("property", "")
	var resource_path: String = params.get("resource_path", "")
	var has_node_target: = not node_path.is_empty()
	var has_file_target: = not resource_path.is_empty()

	if has_node_target and has_file_target:
		var both_msg: = "Provide either path+property or resource_path, not both" if require_property else "Provide either path or resource_path, not both"
		return ErrorCodes.make(ErrorCodes.INVALID_PARAMS, both_msg)
	if not has_node_target and not has_file_target:
		var none_msg: = "Must provide either path+property (assign inline) or resource_path (save .tres)" if require_property else "Must provide either path or resource_path"
		return ErrorCodes.make(ErrorCodes.INVALID_PARAMS, none_msg)
	if require_property and has_node_target and property.is_empty():
		return ErrorCodes.make(ErrorCodes.INVALID_PARAMS, "Missing required param: property (required when path is given)")
	return null


































static func save_to_disk(
	res: Resource, 
	resource_path: String, 
	overwrite: bool, 
	label: String, 
	extra_fields: Dictionary = {}, 
	pause_target: McpConnection = null, 
	refresh_cached: bool = false, 
	staged_replace: bool = false, 
) -> Dictionary:
	var path_err = McpPathValidator.path_error(resource_path, "resource_path", true)
	if path_err != null:
		return path_err

	var existed_before: = FileAccess.file_exists(resource_path)
	if existed_before and not overwrite:
		return ErrorCodes.make(
			ErrorCodes.INVALID_PARAMS, 
			"%s already exists at %s (pass overwrite=true to replace)" % [label, resource_path]
		)
	var cached: Resource = ResourceLoader.get_cached_ref(resource_path) if existed_before and refresh_cached else null
	if cached != null and (cached.get_class() != res.get_class() or cached.get_script() != res.get_script()):
		return ErrorCodes.make(
			ErrorCodes.WRONG_TYPE, 
			"Cannot overwrite cached %s at %s with a different resource class or script: existing references cannot change type. Save to a different path and reassign it instead." % [cached.get_class(), resource_path]
		)



	var prior_uid: = ResourceLoader.get_resource_uid(resource_path) if existed_before else ResourceUID.INVALID_ID

	var dir_path: = resource_path.get_base_dir()
	var mkdir_err: = DirAccess.make_dir_recursive_absolute(dir_path)
	if mkdir_err != OK and mkdir_err != ERR_ALREADY_EXISTS:
		return ErrorCodes.make(
			ErrorCodes.INTERNAL_ERROR, 
			"Failed to create directory %s: %s" % [dir_path, error_string(mkdir_err)]
		)

	var save_path: = resource_path
	if staged_replace:
		save_path = resource_path.get_base_dir().path_join(".godot_ai_edit_%s_%s.%s" % [res.get_instance_id(), Time.get_ticks_usec(), resource_path.get_extension()])
		if FileAccess.file_exists(save_path):
			return ErrorCodes.make(ErrorCodes.INTERNAL_ERROR, "Staging path already exists: %s" % save_path)
	if pause_target != null:
		pause_target.pause_processing = true
	var save_err: = ResourceSaver.save(res, save_path)
	if pause_target != null:
		pause_target.pause_processing = false
	if save_err != OK:
		if staged_replace and FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
		return ErrorCodes.make(
			ErrorCodes.INTERNAL_ERROR, 
			"Failed to save %s to %s: %s" % [label, resource_path, error_string(save_err)]
		)
	var uid_err: = ensure_uid(save_path, prior_uid)
	if uid_err != OK:
		if staged_replace:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
		return ErrorCodes.make(
			ErrorCodes.INTERNAL_ERROR, 
			("Failed to stage %s at %s with its uid; original file was not changed: %s" if staged_replace else "%s saved to %s but failed to write its uid: %s") % [label, resource_path, error_string(uid_err)]
		)
	var replacement_fields: = {}
	if staged_replace:
		replacement_fields = _replace_staged_file(save_path, resource_path, existed_before and OS.get_name() == "Windows", Callable(), overwrite)
		if replacement_fields.has("error"):
			return replacement_fields
	if cached != null:


		if pause_target != null:
			pause_target.pause_processing = true
		var refresh_err: = cached.copy_from_resource(res)
		if pause_target != null:
			pause_target.pause_processing = false
		if refresh_err != OK:
			var failure: = ErrorCodes.make(
				ErrorCodes.INTERNAL_ERROR, 
				"%s saved to %s but failed to refresh its cached resource: %s. Disk contains the edit; reload the resource before making another edit." % [label, resource_path, error_string(refresh_err)]
			)
			failure.error["data"] = {"disk_committed": true, "live_refreshed": false, "resource_path": resource_path}
			return failure

	var efs: = EditorInterface.get_resource_filesystem()
	if efs != null:
		efs.update_file(resource_path)

	var data: = {
		"resource_path": resource_path, 
		"overwritten": existed_before, 
		"undoable": false, 
		"reason": "File creation is persistent; delete the file manually to revert", 
	}
	attach_cleanup_hint(data, existed_before, [resource_path])


	data.merge(replacement_fields, true)
	data.merge(extra_fields, true)
	return {"data": data}







static func _replace_staged_file(stage: String, destination: String, use_backup: bool, rename_file: Callable = Callable(), overwrite: bool = true) -> Dictionary:
	if not overwrite and FileAccess.file_exists(destination):
		var cleanup_err: = DirAccess.remove_absolute(ProjectSettings.globalize_path(stage))
		var failure: = ErrorCodes.make(ErrorCodes.INVALID_PARAMS, "Destination appeared during save at %s; pass overwrite=true to replace" % destination)
		failure.error["data"] = {"disk_committed": false, "live_refreshed": false}
		if cleanup_err != OK:
			failure.error.data["staged_resource"] = stage
		return failure
	var move: Callable = rename_file if rename_file.is_valid() else DirAccess.rename_absolute
	var stage_absolute: = ProjectSettings.globalize_path(stage)
	var destination_absolute: = ProjectSettings.globalize_path(destination)
	var backup: = ""
	if use_backup:
		backup = destination.get_base_dir().path_join(".godot_ai_backup_%s.%s" % [Time.get_ticks_usec(), destination.get_extension()])
		if FileAccess.file_exists(backup):
			return _replacement_error("Recovery backup already exists; original is unchanged", stage, "", false)
		var backup_err: int = move.call(destination_absolute, ProjectSettings.globalize_path(backup))
		if backup_err != OK:
			return _replacement_error("Could not retain the original; original is unchanged: %s" % error_string(backup_err), stage, "", false)
	var replace_err: int = ERR_ALREADY_EXISTS if use_backup and FileAccess.file_exists(destination) else move.call(stage_absolute, destination_absolute)
	if replace_err != OK:
		if not backup.is_empty():
			var restore_err: int = ERR_ALREADY_EXISTS if FileAccess.file_exists(destination) else move.call(ProjectSettings.globalize_path(backup), destination_absolute)
			if restore_err != OK:
				return _replacement_error("Replacement and restoration failed; restore the original from recovery_backup before further edits", stage, backup, true)
		return _replacement_error("Replacement failed; original file and live resource are unchanged: %s" % error_string(replace_err), stage, "", false)
	if not backup.is_empty() and DirAccess.remove_absolute(ProjectSettings.globalize_path(backup)) != OK:
		return {"backup_path": backup, "backup_cleanup_failed": true}
	return {}


static func _replacement_error(message: String, stage: String, backup: String, restore_failed: bool) -> Dictionary:
	var failure: = ErrorCodes.make(ErrorCodes.INTERNAL_ERROR, message)
	failure.error["data"] = {
		"disk_committed": false, 
		"live_refreshed": false, 
		"staged_resource": stage, 
		"recovery_backup": backup, 
		"restore_failed": restore_failed, 
	}
	return failure









static func guarded_save(res: Resource, resource_path: String, pause_target: McpConnection) -> int:
	var prior_uid: = ResourceLoader.get_resource_uid(resource_path) if FileAccess.file_exists(resource_path) else ResourceUID.INVALID_ID
	if pause_target != null:
		pause_target.pause_processing = true
	var save_err: = ResourceSaver.save(res, resource_path)
	if pause_target != null:
		pause_target.pause_processing = false
	if save_err != OK:
		return save_err
	return ensure_uid(resource_path, prior_uid)


















static func ensure_uid(resource_path: String, prior_uid: int) -> Error:
	var id: = prior_uid
	if id == ResourceUID.INVALID_ID:
		id = ResourceUID.create_id()
	return ResourceSaver.set_uid(resource_path, id)









static func attach_cleanup_hint(data: Dictionary, existed_before: bool, paths: Array) -> void :
	if existed_before:
		return
	data["cleanup"] = {"rm": paths}










static func write_text_to_disk(path: String, content: String) -> Variant:
	var dir_path: = path.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir_path):
		var err: = DirAccess.make_dir_recursive_absolute(dir_path)
		if err != OK:
			return ErrorCodes.make(ErrorCodes.INTERNAL_ERROR, "Failed to create directory: %s" % dir_path)

	var file: = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return ErrorCodes.make(ErrorCodes.INTERNAL_ERROR, "Failed to open file for writing: %s" % path)

	file.store_string(content)
	file.flush()
	var write_err: = file.get_error()
	file.close()
	if write_err != OK:
		return ErrorCodes.make(
			ErrorCodes.INTERNAL_ERROR, 
			"Write failed for %s (%s); file may be truncated" % [path, error_string(write_err)]
		)
	return null










static func finish_text_write_deferred(
	connection: McpConnection, 
	request_id: String, 
	path: String, 
	data: Dictionary, 
) -> void :
	var ledger: = preload("res://addons/godot_ai/utils/script_work.gd")
	var work: int = ledger.begin("write_file")
	await _settle_text_write(connection, request_id, path, data)
	ledger.finish(work)


static func _settle_text_write(
	connection: McpConnection, request_id: String, path: String, data: Dictionary, 
) -> void :
	if not is_instance_valid(connection):
		return
	var tree: = connection.get_tree()
	if tree == null:
		return
	var deadline_ms: = Time.get_ticks_msec() + IMPORT_SETTLE_MAX_MSEC







	await tree.process_frame
	var frames: = 0
	while (
		frames < IMPORT_SETTLE_MAX_FRAMES
		and Time.get_ticks_msec() < deadline_ms
		and not ResourceLoader.exists(path)
	):
		await tree.process_frame
		frames += 1



	if not is_instance_valid(connection):
		return
	var payload: = data.duplicate()
	var settled: = ResourceLoader.exists(path)
	payload["import_settled"] = settled
	payload["import_settle"] = "settled" if settled else "timeout"
	payload["import_pending"] = not settled
	connection.send_deferred_response(request_id, {"data": payload})
