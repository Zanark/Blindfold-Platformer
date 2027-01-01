@abstract
extends Control

const ProgressStore = preload("res://shared/CampaignProgress.gd")

var _progress: ProgressStore
var _screen := "loading"
var _menu_screen := "title"
var _settings_from := "title"
var _paused_screen := ""
var _pace := 100
var _stage_rect := Rect2()
var _window_size := Vector2.ZERO
var _pixel_ratio := 1.0
var _portrait := false
var _system_motion := false
var _headless := false
var _yt_endless := false
var _audio_authorized := false
var _host_frozen := false
var _owns_tree_pause := false
var _ready_notice := false
var _ready_sent := false
var _last_update_ms := 0
var _window: JavaScriptObject
var _document: JavaScriptObject
var _canvas: JavaScriptObject
var _motion_query: JavaScriptObject
var _web_interrupt: JavaScriptObject
var _web_visibility: JavaScriptObject
var _web_motion: JavaScriptObject


@abstract func _pause(reason: String) -> void
@abstract func _refresh() -> void


func _select_layout() -> void:
	var view := get_viewport_rect().size
	_headless = DisplayServer.get_name() == "headless"
	var args := OS.get_cmdline_user_args()
	_yt_endless = OS.has_feature("yt_endless") or (_headless and "--transient" in args and "--yt-endless" in args)
	_portrait = _yt_endless or OS.has_feature("parcel_portrait") or "--portrait" in args or view.y > view.x


func _bind_browser() -> void:
	if not OS.has_feature("web"):
		return
	_window = JavaScriptBridge.get_interface("window")
	_document = JavaScriptBridge.get_interface("document")
	if _window == null or _document == null:
		return
	_canvas = _document.getElementById("canvas")
	if not _yt_endless:
		_web_interrupt = JavaScriptBridge.create_callback(_on_web_interrupt)
		_web_visibility = JavaScriptBridge.create_callback(_on_web_visibility)
		_window.addEventListener("blur", _web_interrupt)
		_window.addEventListener("pagehide", _web_interrupt)
		_document.addEventListener("visibilitychange", _web_visibility)
	_motion_query = _window.matchMedia("(prefers-reduced-motion: reduce)")
	if _motion_query != null:
		_system_motion = bool(_motion_query.matches)
		_web_motion = JavaScriptBridge.create_callback(_on_web_motion)
		_motion_query.addEventListener("change", _web_motion)


func _exit_tree() -> void:
	if _owns_tree_pause:
		get_tree().paused = false
	if _host_frozen:
		RenderingServer.render_loop_enabled = true
	if _web_interrupt != null:
		_window.removeEventListener("blur", _web_interrupt)
		_window.removeEventListener("pagehide", _web_interrupt)
		_document.removeEventListener("visibilitychange", _web_visibility)
	if _web_motion != null:
		_motion_query.removeEventListener("change", _web_motion)


func _on_web_interrupt(_arguments: Array) -> void:
	if not _progress.hosted:
		_pause("Play paused when the game lost focus.")


func _on_web_visibility(_arguments: Array) -> void:
	if not _progress.hosted and bool(_document.hidden):
		_pause("Play paused while the page was hidden.")


func _on_web_motion(_arguments: Array) -> void:
	_system_motion = bool(_motion_query.matches)
	if not _host_frozen:
		_refresh()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_OUT,
			NOTIFICATION_APPLICATION_PAUSED] and is_node_ready() and is_instance_valid(_progress) \
			and not _yt_endless and not _progress.hosted:
		_pause("Play paused when the game lost focus.")


func _on_progress() -> void:
	var frozen := _progress.hosted and _progress.host_paused
	if frozen != _host_frozen:
		_host_frozen = frozen
		if frozen:
			_suspend_host()
			_owns_tree_pause = not get_tree().paused
			get_tree().paused = true
			RenderingServer.render_loop_enabled = false
		else:
			RenderingServer.render_loop_enabled = true
			if _owns_tree_pause:
				get_tree().paused = false
				_owns_tree_pause = false
			_last_update_ms = Time.get_ticks_msec()
	if _progress.loaded and _screen == "loading":
		_screen = _menu_screen
	if not (_yt_endless and _host_frozen):
		_refresh()


func _suspend_host() -> void:
	_pause("YouTube paused the game.")


func _check_interactive() -> void:
	if (_progress.hosted or _yt_endless) and _screen == _menu_screen and not _host_frozen and _stage_rect.has_area() \
			and not _ready_sent and not _ready_notice:
		_ready_notice = true
		_notify_interactive()


func _notify_interactive() -> void:
	await get_tree().process_frame
	_ready_notice = false
	if _screen == _menu_screen and _stage_rect.has_area() and not _host_frozen:
		_ready_sent = true
		_progress.mark_game_ready()


func _measure() -> bool:
	var area := get_viewport_rect().size
	var old_ratio := _pixel_ratio
	if _canvas != null and int(_canvas.clientWidth) > 0:
		_pixel_ratio = area.x / float(_canvas.clientWidth)
	var resized := _window_size != area or old_ratio != _pixel_ratio
	_window_size = area
	return resized


func _reduced_motion() -> bool:
	var setting := str(_progress.settings["motion"])
	return setting == "reduced" or (setting == "system" and _system_motion)


func _update_setting(action: String) -> void:
	var preferences := _progress.settings
	match action:
		"PACE":
			var new_pace := 75 if preferences["pace"] == 100 else 100
			_progress.set_setting("pace", new_pace)
			if _settings_from == "paused" and _paused_screen == "ready":
				_pace = new_pace
		"CRT":
			_progress.set_setting("crt", not bool(preferences["crt"]))
		"MOTION":
			var modes := ["system", "reduced", "full"]
			_progress.set_setting("motion", modes[(modes.find(preferences["motion"]) + 1) % modes.size()])
		"SOUND":
			if not _progress.hosted:
				_audio_authorized = not _headless
				_progress.set_setting("muted", not bool(preferences["muted"]))
		"RETRY_SAVE":
			_progress.retry_save()
