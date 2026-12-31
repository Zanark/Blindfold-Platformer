extends Node

signal changed

const NAMESPACE := "bp18-30-v1"
const PREFIX := NAMESPACE + ":"
const MAX_ROOMS := 30
const MAX_SAVE_BYTES := 2048
const ASYNC_TIMEOUT := 8.0
const SESSION_ONLY := "Not saved - this session only"
const SAVE_UNCONFIRMED := "Save not confirmed - this session only"
const SAVE_WAITING := "Waiting to save..."
const DEFAULT_SETTINGS := {"pace": 100, "motion": "system", "crt": true, "muted": false}

# Browser previews use their own origin-local database. Compare and write in the same transaction.
const BROWSER_STORAGE := """
(() => ({
  transact(namespace, key, request, previous, next, cap, callback) {
    const loading = request === 0;
    let finished = false;
    const finish = (result) => {
      if (finished) return;
      finished = true;
      callback(JSON.stringify({type: loading ? "loaded" : "saved", request, ...result}));
    };
    try {
      const open = window.indexedDB.open(namespace, 1);
      open.onupgradeneeded = () => open.result.createObjectStore("campaign");
      open.onerror = open.onblocked = () => finish({ok: false});
      open.onsuccess = () => {
        const db = open.result;
        if (finished) { db.close(); return; }
        try {
          const tx = db.transaction("campaign", loading ? "readonly" : "readwrite");
          const store = tx.objectStore("campaign");
          const read = store.openCursor(key);
          let result = {ok: false};
          tx.onabort = () => { db.close(); finish({ok: false}); };
          tx.oncomplete = () => { db.close(); finish(result); };
          read.onsuccess = () => {
            const cursor = read.result;
            if (loading) {
              if (!cursor) result = {ok: true, data: null};
              else if (typeof cursor.value === "string" && cursor.value.length <= cap) {
                result = {ok: true, data: cursor.value};
              }
            } else if (previous === "" ? !cursor : cursor && cursor.value === previous) {
              store.put(next, key);
              result = {ok: true};
            } else {
              result = {ok: false, conflict: true};
            }
          };
        } catch (_) {
          db.close();
          finish({ok: false});
        }
      };
    } catch (_) {
      finish({ok: false});
    }
  }
}))()
"""

var cleared: Array[String]:
	get: return _cleared.duplicate()
var settings: Dictionary:
	get: return _settings.duplicate()
var loaded := false
var status := "Loading progress..."
var hosted := false
var host_paused := false
var host_audio := true

var _ids: Array[String] = []
var _cleared: Array[String] = []
var _settings := DEFAULT_SETTINGS.duplicate()
var _started := false
var _writable := false
var _dirty := false
var _game_ready := false
var _edition: String
var _native_path: String
var _native_primary: Variant
var _native_backup: Variant
var _browser_previous := ""
var _bridge: JavaScriptObject
var _browser: JavaScriptObject
var _callback: JavaScriptObject
var _next_request := 0
var _pending_request := 0
var _pending_data := ""


func _get(property: StringName) -> Variant:
	# Node already uses this name for its built-in signal, so it cannot be a declared member.
	return loaded if property == &"ready" else null


func start(ids: Array, portrait: bool) -> void:
	if _started:
		return
	_started = true
	if not _valid_ids(ids):
		_finish_load(false, {})
		return
	_ids.assign(ids)
	_edition = "portrait" if portrait else "landscape"
	if OS.has_feature("web"):
		_start_web()
	elif "--transient" in OS.get_cmdline_user_args():
		_finish_load(false, {})
	else:
		_native_path = "user://%s-%s.json" % [NAMESPACE, _edition]
		_load_native()


func record_clear(id: String) -> bool:
	if not loaded or _cleared.size() >= _ids.size() or id != _ids[_cleared.size()]:
		return false
	_cleared.append(id)
	_mutated()
	return true


func set_setting(key: String, value: Variant) -> void:
	if not loaded or not _valid_setting(key, value) or _settings[key] == value:
		return
	_settings[key] = value
	_mutated()


func mark_game_ready() -> void:
	if _game_ready or not hosted or _bridge == null:
		return
	_game_ready = true
	_bridge.ready()


func retry_save() -> void:
	if _dirty and _writable and _pending_request == 0:
		_save()
		changed.emit()


func _valid_ids(ids: Array) -> bool:
	if ids.is_empty() or ids.size() > MAX_ROOMS:
		return false
	var seen := {}
	for id in ids:
		if not id is String or id.is_empty() or id.length() > 32 or seen.has(id):
			return false
		for character in id:
			if character not in "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_-":
				return false
		seen[id] = true
	return true


func _valid_setting(key: String, value: Variant) -> bool:
	match key:
		"pace":
			return value is int and value in [75, 100]
		"motion":
			return value is String and value in ["system", "reduced", "full"]
		"crt", "muted":
			return value is bool
	return false


func _encode(rooms: Array, preferences: Dictionary) -> String:
	return PREFIX + JSON.stringify({"cleared": rooms, "settings": preferences})


func _decode(raw: Variant) -> Dictionary:
	if not raw is String or raw.length() > MAX_SAVE_BYTES or not raw.begins_with(PREFIX):
		return {}
	if raw.to_utf8_buffer().size() > MAX_SAVE_BYTES:
		return {}
	var data: Variant = JSON.parse_string(raw.substr(PREFIX.length()))
	if not data is Dictionary or data.size() != 2:
		return {}
	var rooms: Variant = data.get("cleared")
	var preferences: Variant = data.get("settings")
	if not rooms is Array or rooms.size() > _ids.size() \
		or not preferences is Dictionary or preferences.size() != DEFAULT_SETTINGS.size():
		return {}
	for index in rooms.size():
		if not rooms[index] is String or rooms[index] != _ids[index]:
			return {}
	for key in DEFAULT_SETTINGS:
		var value: Variant = preferences.get(key)
		if key == "pace" and value is float and value in [75.0, 100.0]:
			value = int(value)
		if not _valid_setting(key, value):
			return {}
		preferences[key] = value
	# Only this namespace's canonical writer output is accepted, not Godot's lenient JSON extensions.
	if _encode(rooms, preferences) != raw:
		return {}
	return data


func _finish_load(writable: bool, data: Dictionary) -> void:
	_writable = writable
	if not data.is_empty():
		_cleared.assign(data.cleared)
		_settings = data.settings
	loaded = true
	if not writable:
		status = SESSION_ONLY
	else:
		status = "Not yet saved" if data.is_empty() else _saved_status()
	changed.emit()


func _saved_status() -> String:
	return "Saved to YouTube" if hosted else "Saved on this device"


func _mutated() -> void:
	_dirty = true
	_save()
	changed.emit()


func _save() -> void:
	if not _writable or _pending_request != 0:
		return
	if hosted and host_paused:
		status = SAVE_WAITING
		return
	var data := _encode(_cleared, _settings)
	status = "Saving..."
	if hosted or _browser != null:
		_dirty = false
		_next_request += 1
		_pending_request = _next_request
		_pending_data = data
		if is_inside_tree():
			get_tree().create_timer(ASYNC_TIMEOUT, hosted, false, true).timeout.connect(
				_on_save_timeout.bind(_pending_request))
		if hosted:
			_bridge.save(data, _pending_request)
		else:
			_browser.transact(
				NAMESPACE, _edition, _pending_request, _browser_previous, data, MAX_SAVE_BYTES, _callback)
	else:
		var saved := _save_native(data)
		_dirty = not saved
		status = _saved_status() if saved else SESSION_ONLY


func _start_web() -> void:
	var window := JavaScriptBridge.get_interface("window")
	if window == null:
		_finish_load(false, {})
		return
	_bridge = window.ParcelPlayables
	if _bridge != null:
		var mode: Variant = _bridge.mode
		hosted = mode in ["youtube", "hosted"]
		if not hosted and mode not in ["preview", "local", "standalone", "web"]:
			_finish_load(false, {})
			return
	_callback = JavaScriptBridge.create_callback(_on_web_event)
	if is_inside_tree():
		get_tree().create_timer(ASYNC_TIMEOUT, hosted, false, true).timeout.connect(_on_load_timeout)
	if hosted:
		_bridge.bind(_callback)
	else:
		# eval returns primitives or buffers, not an object handle. Bind the static adapter by name.
		JavaScriptBridge.eval("window.BlindfoldSave = " + BROWSER_STORAGE)
		_browser = JavaScriptBridge.get_interface("BlindfoldSave")
		if _browser == null:
			_finish_load(false, {})
		else:
			_browser.transact(NAMESPACE, _edition, 0, "", "", MAX_SAVE_BYTES, _callback)


func _on_web_event(arguments: Array) -> void:
	if arguments.size() != 1 or not arguments[0] is String \
		or arguments[0].length() > MAX_SAVE_BYTES * 3:
		return
	var event: Variant = JSON.parse_string(arguments[0])
	if not event is Dictionary:
		return
	match event.get("type"):
		"loaded":
			if not loaded:
				_on_web_loaded(event)
		"saved":
			_on_web_saved(event)
		"paused", "resumed":
			var paused: bool = event.type == "paused"
			if hosted and host_paused != paused:
				host_paused = paused
				if not paused and status == SAVE_WAITING:
					_save()
				changed.emit()
		"audio":
			var enabled: Variant = event.get("enabled")
			if hosted and enabled is bool and host_audio != enabled:
				host_audio = enabled
				changed.emit()


func _on_web_loaded(event: Dictionary) -> void:
	if not event.get("ok") is bool or not event.ok or not event.has("data"):
		_finish_load(false, {})
		return
	var raw: Variant = event.data
	if raw == null or (hosted and raw is String and raw.is_empty()):
		_finish_load(true, {})
		return
	var data := _decode(raw)
	if not data.is_empty() and not hosted:
		_browser_previous = raw
	_finish_load(not data.is_empty(), data)


func _on_web_saved(event: Dictionary) -> void:
	var request: Variant = event.get("request")
	if _pending_request == 0 or not (request is int or request is float) \
		or request != _pending_request or not event.get("ok") is bool:
		return
	_pending_request = 0
	if event.ok:
		if not hosted:
			_browser_previous = _pending_data
		status = _saved_status()
		if _dirty:
			_save()
	else:
		_dirty = true
		if not hosted and is_same(event.get("conflict"), true):
			_writable = false
		status = SESSION_ONLY
	changed.emit()


func _on_load_timeout() -> void:
	if not loaded:
		_finish_load(false, {})


func _on_save_timeout(request: int) -> void:
	if request == _pending_request:
		# An unconfirmed write could finish after a retry.
		status = SAVE_UNCONFIRMED
		changed.emit()


func _load_native() -> void:
	_native_primary = _read_native(_native_path)
	_native_backup = _read_native(_native_path + ".bak")
	var primary := _decode(_native_primary)
	var backup := _decode(_native_backup)
	var writable := (_native_primary == null or not primary.is_empty()) \
		and (_native_backup == null or not backup.is_empty())
	_finish_load(writable, backup if primary.is_empty() else primary)


func _read_native(path: String) -> Variant:
	if DirAccess.dir_exists_absolute(path):
		return false
	if not FileAccess.file_exists(path):
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var size := file.get_length()
	if size > MAX_SAVE_BYTES:
		return false
	var bytes := file.get_buffer(size)
	var text := bytes.get_string_from_utf8()
	return text if bytes.size() == size and text.to_utf8_buffer() == bytes else false


func _save_native(data: String) -> bool:
	var backup_path := _native_path + ".bak"
	if not is_same(_read_native(_native_path), _native_primary) \
		or not is_same(_read_native(backup_path), _native_backup):
		_writable = false
		return false
	if _native_primary != null and not is_same(_native_primary, _native_backup):
		if not _replace_native(backup_path, _native_primary):
			return false
		_native_backup = _native_primary
	if not _replace_native(_native_path, data):
		return false
	_native_primary = data
	return true


func _replace_native(path: String, data: String) -> bool:
	var staging := "%s.%d.%d.tmp" % [path, OS.get_process_id(), Time.get_ticks_usec()]
	var file := FileAccess.open(staging, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(data)
	file.flush()
	var written := file.get_error() == OK
	file.close()
	if not written or not is_same(_read_native(staging), data) \
		or DirAccess.rename_absolute(staging, path) != OK:
		DirAccess.remove_absolute(staging)
		return false
	return is_same(_read_native(path), data)
