extends Control

const AttemptModel = preload("res://simulation/Attempt.gd")
const CueStage = preload("res://world/RescueStage.gd")
const CampaignCatalog = preload("res://data/CampaignCatalog.gd")
const CampaignProgress = preload("res://save/CampaignProgress.gd")
const CampaignAudio = preload("res://audio/CampaignAudio.gd")
const SliceHUD = preload("res://ui/SliceHUD.gd")
const InputAdapter = preload("res://input/RescueInput.gd")
const TubeGeometry = preload("res://ui/TubeGeometry.gd")
const CRT_GLASS = preload("res://ui/CrtScreen.gdshader")

const ACTIVE_ROOMS := CampaignCatalog.IDS
const SCREEN := Vector2i(320, 180)
const ROOMS_PER_PAGE := 6
const REJECTION_NOTES := {
	"bounds": "Keep the whole box inside the play area.",
	"glass": "Your hand cannot reach through the glass.",
	"deck_overlap": "The box cannot go through a deck.",
	"below_deck": "Place the box above the deck, or over open air.",
	"unavailable": "That box is no longer within reach.",
	"busy": "That pipe still has a parcel. Try another opening or wait.",
}

var _hud: SliceHUD
var _stage: CueStage
var _world: SubViewport
var _surface: TextureRect
var _tube_bed: ColorRect
var _crt_material: ShaderMaterial
var _input_adapter := InputAdapter.new()
var _catalog := CampaignCatalog.new()
var _progress := CampaignProgress.new()
var _audio := CampaignAudio.new()
var _attempt: AttemptModel
var _layout: Dictionary
var _stage_rect: Rect2
var _pixel_ratio := 1.0
var _screen := "loading"
var _room_index := 0
var _room_page := 0
var _attempt_id := 0
var _queued: Array = []
var _cleared: Dictionary = {}
var _preview: Dictionary = {}
var _pace := 100
var _attempt_pace := 100
var _quarters := 0
var _motion_mode := "system"
var _muted := false
var _system_reduced_motion := false
var _reduced_motion := false
var _crt_enabled := true
var _settings_from := "title"
var _last_update_ms := 0
var _pause_reason := ""
var _confirm := ""
var _note := ""
var _observed: Dictionary = {}
var _geometry_snapshot: Dictionary = {}
var _last_web_tick := -1
var _portrait_edition := false
var _hosted := false
var _host_frozen := false
var _owns_tree_pause := false
var _ready_notice_queued := false
var _ready_notice_sent := false
var _audio_authorized := false

var _window: JavaScriptObject
var _document: JavaScriptObject
var _canvas: JavaScriptObject
var _canvas_data: JavaScriptObject
var _web_interrupt: JavaScriptObject
var _web_visibility: JavaScriptObject
var _web_focus: JavaScriptObject
var _motion_preference: JavaScriptObject
var _web_motion_changed: JavaScriptObject


func _ready() -> void:
	_portrait_edition = OS.has_feature("parcel_portrait") or "--portrait" in OS.get_cmdline_user_args()
	if OS.has_feature("web") and _portrait_edition:
		var bridge := JavaScriptBridge.get_interface("ParcelPlayables")
		_hosted = bridge != null and str(bridge.mode) == "youtube"
	_world = SubViewport.new()
	_world.size = SCREEN
	_world.disable_3d = true
	_world.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_stage = CueStage.new()
	_world.add_child(_stage)
	add_child(_world)

	_tube_bed = ColorRect.new()
	_tube_bed.color = Color("#0c0a10")
	_tube_bed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tube_bed)

	_surface = TextureRect.new()
	_surface.texture = _world.get_texture()
	_surface.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_surface.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crt_material = ShaderMaterial.new()
	_crt_material.shader = CRT_GLASS
	_crt_material.set_shader_parameter("geometry", TubeGeometry.PROFILE)
	_crt_material.set_shader_parameter("guard_pixels", TubeGeometry.GUARD)
	_surface.material = _crt_material
	add_child(_surface)

	_hud = SliceHUD.new()
	add_child(_hud)
	add_child(_audio)
	_progress.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_progress)
	_hud.invoked.connect(_on_hud_action)
	_input_adapter.interrupted.connect(_interrupt_pointer)
	_progress.changed.connect(_on_progress_changed)
	_bind_browser()
	get_viewport().size_changed.connect(_fit)
	get_viewport().gui_focus_changed.connect(_on_gui_focus)
	_fit()
	if _catalog.error.is_empty():
		_progress.start(ACTIVE_ROOMS, _portrait_edition)
		_on_progress_changed()
	else:
		_screen = "error"
		_note = _catalog.error
		_refresh()


func _bind_browser() -> void:
	if not OS.has_feature("web"):
		return
	_window = JavaScriptBridge.get_interface("window")
	_document = JavaScriptBridge.get_interface("document")
	if _window == null or _document == null:
		return
	_canvas = _document.getElementById("canvas")
	if not _hosted:
		_web_interrupt = JavaScriptBridge.create_callback(_on_web_interrupt)
		_web_visibility = JavaScriptBridge.create_callback(_on_web_visibility)
		_web_focus = JavaScriptBridge.create_callback(_on_web_focus)
		_window.addEventListener("blur", _web_interrupt)
		_window.addEventListener("pagehide", _web_interrupt)
		_window.addEventListener("focus", _web_focus)
		_window.addEventListener("pageshow", _web_focus)
		_document.addEventListener("visibilitychange", _web_visibility)
	_motion_preference = _window.matchMedia("(prefers-reduced-motion: reduce)")
	if _motion_preference != null:
		_web_motion_changed = JavaScriptBridge.create_callback(_on_web_motion_changed)
		_motion_preference.addEventListener("change", _web_motion_changed)
		_system_reduced_motion = bool(_motion_preference.matches)
		_apply_motion_preference()
	if _canvas != null:
		_canvas_data = _canvas.dataset
		if not _hosted:
			_canvas.addEventListener("blur", _web_interrupt)
			_canvas.addEventListener("focus", _web_focus)


func _exit_tree() -> void:
	if _host_frozen:
		RenderingServer.render_loop_enabled = true
	if _web_interrupt != null:
		_window.removeEventListener("blur", _web_interrupt)
		_window.removeEventListener("pagehide", _web_interrupt)
		_window.removeEventListener("focus", _web_focus)
		_window.removeEventListener("pageshow", _web_focus)
		_document.removeEventListener("visibilitychange", _web_visibility)
		if _canvas != null:
			_canvas.removeEventListener("blur", _web_interrupt)
			_canvas.removeEventListener("focus", _web_focus)
	if _motion_preference != null:
		_motion_preference.removeEventListener("change", _web_motion_changed)


func _on_web_interrupt(_arguments: Array) -> void:
	_pause("Play paused when the game lost focus.")


func _on_web_visibility(_arguments: Array) -> void:
	if _document != null and bool(_document.hidden):
		_pause("Play paused while the page was hidden.")
	else:
		_on_web_focus([])


func _on_web_focus(_arguments: Array) -> void:
	if _screen == "paused":
		_refresh()


func _on_web_motion_changed(_arguments: Array) -> void:
	_system_reduced_motion = bool(_motion_preference.matches)
	_apply_motion_preference()
	_refresh()


func _apply_motion_preference() -> void:
	_reduced_motion = _motion_mode == "reduced" or \
		(_motion_mode == "system" and _system_reduced_motion)


func _on_progress_changed() -> void:
	_pace = int(_progress.settings.get("pace", 100))
	_motion_mode = str(_progress.settings.get("motion", "system"))
	_crt_enabled = bool(_progress.settings.get("crt", true))
	_muted = bool(_progress.settings.get("muted", false))
	_apply_motion_preference()
	_surface.material = _crt_material if _crt_enabled else null
	_cleared.clear()
	for id in _progress.cleared:
		_cleared[id] = true
	if _screen == "ready":
		_attempt_pace = _pace
	if _screen == "loading" and _progress.loaded:
		_screen = "title"
	_set_host_frozen(_hosted and _progress.host_paused)
	_refresh()


func _set_host_frozen(frozen: bool) -> void:
	if frozen == _host_frozen:
		return
	_host_frozen = frozen
	if frozen:
		_pause("YouTube paused the game. Your crate is still here.")
		_owns_tree_pause = not get_tree().paused
		get_tree().paused = true
		RenderingServer.render_loop_enabled = false
	else:
		RenderingServer.render_loop_enabled = true
		if _owns_tree_pause:
			get_tree().paused = false
			_owns_tree_pause = false
		_last_update_ms = Time.get_ticks_msec()


func _notify_interactive() -> void:
	await get_tree().process_frame
	_ready_notice_queued = false
	if is_inside_tree() and _hosted and not _host_frozen and _screen == "title" and _fits():
		_ready_notice_sent = true
		_progress.mark_game_ready()


func _notification(what: int) -> void:
	if _hosted:
		return
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT,
			NOTIFICATION_APPLICATION_PAUSED]:
		_pause("Play paused when the game lost focus.")
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN,
			NOTIFICATION_APPLICATION_RESUMED]:
		_on_web_focus([])


func _interrupt_pointer(_reason: String) -> void:
	_pause("The aim was interrupted. No box was placed.")


func _on_gui_focus(_control: Control) -> void:
	if not _hud.has_stage_focus():
		_input_adapter.stop_repeat()
	if _canvas_data != null:
		_poll_web_geometry.call_deferred()


func _fit() -> void:
	var area := get_viewport_rect().size
	if _canvas != null and int(_canvas.clientWidth) > 0:
		_pixel_ratio = area.x / float(_canvas.clientWidth)
	_crt_material.set_shader_parameter("pixel_density", _pixel_ratio)
	var next_rect: Rect2 = _hud.fit(area, _pixel_ratio, _portrait_edition)
	var mapping_changed := next_rect != _stage_rect
	_stage_rect = next_rect
	_surface.position = next_rect.position
	_surface.size = next_rect.size
	_tube_bed.position = next_rect.position
	_tube_bed.size = next_rect.size
	if mapping_changed:
		_pause("The play area changed size. Resume when you are ready.")
	_geometry_snapshot.clear()
	_refresh()


func _fits() -> bool:
	return _stage_rect.has_area()


func _live() -> bool:
	return _screen in ["ready", "running", "gift"]


func _begin_room(index: int) -> void:
	if index < 0 or index >= ACTIVE_ROOMS.size() or index > _first_uncleared():
		return
	_attempt_id += 1
	_queued.clear()
	_input_adapter.bind(_attempt_id)
	_room_index = index
	_layout = _catalog.get_layout(ACTIVE_ROOMS[index])
	_attempt = null
	_note = ""
	_pause_reason = ""
	_confirm = ""
	_observed.clear()
	if _layout.get("id") != ACTIVE_ROOMS[index]:
		_screen = "error"
		_note = "The playtest is missing a room definition."
	else:
		_attempt = AttemptModel.new(_layout, _attempt_id)
		_screen = str(_attempt.snapshot().phase)
		_attempt_pace = _pace
		_quarters = 0
		_last_update_ms = Time.get_ticks_msec()
		_audio.begin(str(_layout.zone), _attempt_id)
	_refresh()
	if _live():
		_hud.focus_stage()


func _pause(reason: String) -> void:
	if not _live() and _screen != "paused":
		return
	_screen = "paused"
	_pause_reason = reason
	_confirm = ""
	_queued.clear()
	_input_adapter.suspend()
	_refresh()
	_hud.focus_resume()


func _can_resume() -> bool:
	if _hosted:
		return _fits() and not _host_frozen
	return _fits() and (_document == null or (not bool(_document.hidden) and bool(_document.hasFocus())))


func _request_resume() -> void:
	if not _can_resume() or not _confirm.is_empty():
		return
	var state := _attempt.snapshot()
	var reserved: String = state.held
	if reserved.is_empty():
		_finish_resume()
	else:
		_confirm = reserved
		_refresh()
		_hud.focus_slot(reserved)


func _finish_resume() -> void:
	_confirm = ""
	_pause_reason = ""
	_last_update_ms = Time.get_ticks_msec()
	_screen = _attempt.snapshot().phase
	_refresh()
	_hud.focus_stage()


func _show_title() -> void:
	_audio.silence()
	_input_adapter.suspend()
	_queued.clear()
	_attempt = null
	_layout.clear()
	_note = ""
	_pause_reason = ""
	_confirm = ""
	_settings_from = "title"
	_observed.clear()
	_screen = "title"
	_refresh()


func _on_hud_action(action: String) -> void:
	if _host_frozen or _screen == "loading":
		return
	if action in ["ROOM_PAGE_PREV", "ROOM_PAGE_NEXT"]:
		if _screen == "select":
			_room_page = clampi(_room_page + (1 if action == "ROOM_PAGE_NEXT" else -1), 0,
				floori(float(ACTIVE_ROOMS.size() - 1) / ROOMS_PER_PAGE))
			_refresh()
		return
	if action.begins_with("ROOM_"):
		if _screen == "select" and _fits():
			var room_id := action.trim_prefix("ROOM_")
			var index := ACTIVE_ROOMS.find(room_id)
			if index >= 0 and (_cleared.has(room_id) or index == _first_uncleared()):
				_audio_authorized = DisplayServer.get_name() != "headless"
				_begin_room(index)
		return
	match action:
		"PLAY":
			if _screen == "title" and _fits():
				_audio_authorized = DisplayServer.get_name() != "headless"
				var index := _first_uncleared()
				if index < ACTIVE_ROOMS.size():
					_begin_room(index)
				else:
					_screen = "end"
					_refresh()
		"LEVELS":
			if _screen in ["title", "clear", "miss", "end"] and _fits():
				_audio.silence()
				_queued.clear()
				_attempt = null
				_layout.clear()
				_note = ""
				_observed.clear()
				_room_page = floori(float(mini(_first_uncleared(), ACTIVE_ROOMS.size() - 1)) / ROOMS_PER_PAGE)
				_screen = "select"
				_refresh()
		"SETTINGS":
			if (_screen == "title" or (_screen == "paused" and _confirm.is_empty())) and _fits():
				_settings_from = _screen
				_screen = "settings"
				_refresh()
		"BACK":
			if _screen == "select":
				_show_title()
			elif _screen == "settings":
				if _settings_from == "paused":
					_screen = "paused"
					_refresh()
				else:
					_show_title()
		"TITLE":
			if _screen in ["paused", "clear", "miss", "error", "select", "settings", "end"]:
				_show_title()
		"GO":
			if _screen == "ready" and _fits() and not _input_adapter.has_gesture():
				_flush_input()
				_queued.push_back(["GO"])
				_hud.focus_stage()
		"PLACE":
			if _screen == "gift" and _fits() and not _input_adapter.has_gesture():
				_flush_input()
				var preview := _input_adapter.preview(_attempt)
				if not str(preview.get("held", "")).is_empty():
					var point: Vector2i = preview.requested
					_queued.push_back(["PLACE", point.x, point.y])
					_hud.focus_stage()
		"TAKE_B1", "TAKE_B2":
			var box_id := action.trim_prefix("TAKE_")
			if _screen == "paused" and _confirm == box_id and _can_resume():
				_finish_resume()
			elif _live() and _fits() and _input_adapter.take(box_id, _attempt):
				_flush_input()
				_refresh()
				_hud.focus_stage()
		"CANCEL":
			if _live():
				_input_adapter.cancel(_attempt)
				_flush_input()
				_refresh()
				_hud.focus_stage()
		"PAUSE":
			_pause("You paused the playtest.")
		"RESUME":
			_request_resume()
		"RETRY":
			if _screen in ["ready", "running", "gift", "miss", "paused"] and _fits():
				_begin_room(_room_index)
		"REPLAY":
			if _screen == "clear" and _fits():
				_begin_room(_room_index)
		"NEXT":
			if _screen == "clear" and _room_index + 1 < ACTIVE_ROOMS.size() and _fits():
				_begin_room(_room_index + 1)
		"FINISH":
			if _screen == "clear" and _room_index == ACTIVE_ROOMS.size() - 1 and _cleared.size() == ACTIVE_ROOMS.size():
				_audio.silence()
				_screen = "end"
				_refresh()
		"REPLAY_FINALE":
			if _screen == "end" and _cleared.size() == ACTIVE_ROOMS.size() and _fits():
				_audio_authorized = DisplayServer.get_name() != "headless"
				_begin_room(ACTIVE_ROOMS.size() - 1)
		"PACE":
			if _screen in ["title", "ready", "paused", "settings"]:
				_progress.set_setting("pace", 75 if _pace == 100 else 100)
		"MOTION":
			if _screen == "settings":
				var modes := ["system", "reduced", "full"]
				_progress.set_setting("motion", modes[(modes.find(_motion_mode) + 1) % modes.size()])
		"CRT":
			if _screen == "settings":
				_progress.set_setting("crt", not _crt_enabled)
		"SOUND":
			if _screen == "settings" and not _hosted:
				_audio_authorized = DisplayServer.get_name() != "headless"
				_progress.set_setting("muted", not _muted)
		"RETRY_SAVE":
			if _screen == "settings":
				_progress.retry_save()


func _first_uncleared() -> int:
	for index in ACTIVE_ROOMS.size():
		if not _cleared.has(ACTIVE_ROOMS[index]):
			return index
	return ACTIVE_ROOMS.size()


func _room_options() -> Array[Dictionary]:
	var frontier := _first_uncleared()
	var options: Array[Dictionary] = []
	for index in ACTIVE_ROOMS.size():
		var id: String = ACTIVE_ROOMS[index]
		var option := _catalog.describe(id)
		option["status"] = "cleared" if _cleared.has(id) else ("available" if index == frontier else "locked")
		options.push_back(option)
	return options


func _input(event: InputEvent) -> void:
	if not is_instance_valid(_hud) or _host_frozen:
		return
	if event is InputEventKey and event.pressed and not event.echo and \
			not (event.ctrl_pressed or event.alt_pressed or event.meta_pressed):
		if get_viewport().gui_get_focus_owner() != null:
			match event.keycode:
				KEY_ESCAPE:
					if _live():
						_on_hud_action("CANCEL")
						if not _hosted:
							get_viewport().set_input_as_handled()
						return
					elif _screen in ["select", "settings"]:
						_on_hud_action("BACK")
						if not _hosted:
							get_viewport().set_input_as_handled()
						return
				KEY_P:
					if _live():
						_on_hud_action("PAUSE")
						get_viewport().set_input_as_handled()
						return
				KEY_R:
					if _screen in ["ready", "running", "gift", "miss", "paused"]:
						_on_hud_action("RETRY")
						get_viewport().set_input_as_handled()
						return
				KEY_TAB:
					if _live() and _input_adapter.has_gesture():
						_input_adapter.cancel(_attempt)
						_flush_input()
	if not _live() or not _fits():
		return
	if not event is InputEventKey and _hud.owns_pointer_press():
		return
	if _input_adapter.handle(event, _stage_rect, _pixel_ratio, _attempt, _hud.slot_at,
			_hud.has_stage_focus(), _crt_enabled):
		get_viewport().set_input_as_handled()
		if _live() and ((event is InputEventMouseButton and event.pressed) or \
				(event is InputEventScreenTouch and event.pressed)):
			_hud.focus_stage()
		_flush_input()
		_refresh()


func _flush_input() -> void:
	_queued.append_array(_input_adapter.drain())


func _process(delta: float) -> void:
	if _live():
		if _hud.has_stage_focus():
			_input_adapter.update_repeat(delta, _attempt)
		else:
			_input_adapter.stop_repeat()
		if _input_adapter.preview(_attempt) != _preview:
			_refresh()


func _physics_process(_delta: float) -> void:
	if not _live() or not _fits():
		return
	var now := Time.get_ticks_msec()
	var waiting := _screen == "ready" or _screen == "gift"
	if waiting and _queued.is_empty() and not _input_adapter.has_gesture():
		_last_update_ms = now
		return
	if now - _last_update_ms >= 250:
		_pause("Play paused after a timing interruption.")
		return
	_last_update_ms = now
	if waiting:
		if _queued.is_empty():
			return
	else:
		_quarters += 3 if _attempt_pace == 75 else 4
		if _quarters < 4:
			return
		_quarters -= 4
	var commands := _queued
	_queued = []
	var events := _attempt.step(commands)
	_input_adapter.commands_applied()
	var state := _attempt.snapshot()
	_screen = state.phase
	_audio.observe(events, state)
	for event in events:
		if _canvas_data != null:
			_observe(event)
		if event.kind == "reject":
			_note = REJECTION_NOTES.get(event.reason, "That action is blocked. Try another position.")
		elif event.kind == "return":
			_note = "The crate returned to the rack. Try beneath your friend's shoes."
		elif event.kind in ["select", "place", "launch"]:
			_note = ""
	if _screen == "clear" or _screen == "miss":
		_input_adapter.suspend()
		_queued.clear()
		if _screen == "clear":
			_progress.record_clear(str(_layout.id))
		_note = _verdict_note(state)
	_refresh(events)


func _verdict_note(state: Dictionary) -> String:
	var tray: Dictionary = state.tray
	if _screen == "miss":
		if tray.get("loaded", false):
			return "PARCEL SAFE. Milo, unfortunately, was not."
		return "Milo missed the bank. Retry starts on the same side with the same supplies."
	if _layout.id == "L06":
		if tray.get("phase") == "docked" and not tray.get("loaded", false):
			return "The clerk stamped an empty tray. Milo made it."
		if tray.get("phase") == "idle":
			return "Milo made it. The clerk never got to use that stamp."
	return str(_layout.after)


func _refresh(events: Array = []) -> void:
	if not is_instance_valid(_hud):
		return
	var state: Dictionary = {}
	var prior_preview := _preview
	_preview = {}
	if _attempt != null:
		state = _attempt.snapshot()
		_preview = _input_adapter.preview(_attempt)
		if _screen in ["ready", "running", "gift", "paused", "miss", "clear"]:
			_stage.present(_layout, state, _preview, events, _reduced_motion)
			_world.render_target_update_mode = SubViewport.UPDATE_ONCE
	var showing_room := _attempt != null and _fits() and _screen in ["ready", "running", "gift", "paused", "miss", "clear"]
	# Opaque menus let WebGL prepare a newly enabled tube before Resume or Play.
	var preparing_tube := _screen in ["title", "select", "settings"] and _fits() and _crt_enabled
	_surface.visible = showing_room or preparing_tube
	_tube_bed.visible = showing_room
	var level_id: String = _layout.get("id", "") if showing_room else ""
	var boxes: Dictionary = state.get("boxes", {})
	var presentation_rooms: Array = []
	if _screen == "select":
		presentation_rooms = _room_options()
	var hosted_mute := _hosted and not _progress.host_audio
	_audio.set_output(_audio_authorized, not _muted and not hosted_mute and showing_room,
		_host_frozen or _screen == "paused")
	var layout_changed := _hud.render({
		"screen": _screen, "fits": _fits(), "level_id": level_id,
		"title": _layout.get("name", "One Step Left") if showing_room else "One Step Left",
		"instruction": _layout.get("tip", "Milo thinks he's playing solo. Move the wood, not the kid."),
		"held": state.get("held", ""), "can_take_b1": _live() and _attempt.can_take("B1"),
		"can_take_b2": _live() and _attempt.can_take("B2"),
		"b1_state": boxes.get("B1", {}).get("state", ""), "b2_state": boxes.get("B2", {}).get("state", ""),
		"pace": _pace, "active_pace": _attempt_pace, "pause_reason": _pause_reason,
		"confirm": _confirm, "can_resume": _screen == "paused" and _can_resume(),
		"has_next": _room_index + 1 < ACTIVE_ROOMS.size(), "cleared": _cleared.size(),
		"total": ACTIVE_ROOMS.size(), "note": _note, "reduced_motion": _reduced_motion,
		"return_from": _settings_from, "motion_mode": _motion_mode, "rooms": presentation_rooms,
		"crt_enabled": _crt_enabled, "room_page": _room_page, "frontier": _cleared.size(),
		"final_clear": _screen == "clear" and level_id == ACTIVE_ROOMS.back(),
		"portrait_edition": _portrait_edition, "zone": _layout.get("zone", ""),
		"save_status": _progress.status, "muted": _muted, "host_muted": hosted_mute, "hosted": _hosted,
		"has_continuation": not _cleared.is_empty() and _cleared.size() < ACTIVE_ROOMS.size(),
		"tray_phase": state.get("tray", {}).get("phase", ""),
		"tray_loaded": state.get("tray", {}).get("loaded", false),
	})
	if _hosted and not _ready_notice_queued and not _ready_notice_sent and not _host_frozen \
			and _screen == "title" and _fits():
		_ready_notice_queued = true
		_notify_interactive()
	if _canvas_data != null:
		if layout_changed or _geometry_snapshot.is_empty():
			_geometry_snapshot = _hud.geometry()
		var publish_now := not events.is_empty() or layout_changed or prior_preview != _preview
		var tick := int(state.get("tick", 0))
		if publish_now or tick <= _last_web_tick or tick - _last_web_tick >= 2:
			_refresh_web_state(state)


func _observe(event: Dictionary) -> void:
	match event.kind:
		"place":
			_observed["placements"] = _observed.get("placements", 0) + 1
			_observed["last_place"] = [event.center.x, event.center.y]
			_observed["last_place_tick"] = event.simulation_tick
		"launch":
			_observed["launches"] = _observed.get("launches", 0) + 1
			_observed["last_launch_box"] = event.box_id
			_observed["last_launch_tick"] = event.simulation_tick
		"board", "dock", "file", "reclaim", "post", "deliver", "return", "bin", "gift":
			_observed[event.kind + "_count"] = _observed.get(event.kind + "_count", 0) + 1


func _poll_web_geometry() -> void:
	if not is_inside_tree() or _canvas_data == null:
		return
	_geometry_snapshot = _hud.geometry()
	_refresh_web_state(_attempt.snapshot() if _attempt != null else {})


func _refresh_web_state(state: Dictionary) -> void:
	# Read-only observation for this local playtest; no commands enter through the DOM.
	var boxes: Dictionary = state.get("boxes", {})
	var visible_boxes := {}
	for id in boxes:
		var center: Vector2 = boxes[id].center
		visible_boxes[id] = {"state": boxes[id].state, "center": [center.x, center.y]}
	var tray: Dictionary = state.get("tray", {})
	var aim: Vector2i = _preview.get("requested", Vector2i.ZERO)
	var held: String = state.get("held", "")
	_last_web_tick = int(state.get("tick", 0))
	var observation := _geometry_snapshot.duplicate()
	var g: Vector4 = TubeGeometry.PROFILE
	observation.merge({
		"room": state.get("level_id"), "phase": state.get("phase", _screen), "screen": _screen,
		"pause": ("resume" if _confirm.is_empty() else "confirm") if _screen == "paused" else null,
		"tick": _last_web_tick, "held": null if held.is_empty() else held,
		"aim": [aim.x, aim.y] if not held.is_empty() else null,
		"placements": _observed.get("placements", 0), "launches": _observed.get("launches", 0),
		"b1_state": boxes.get("B1", {}).get("state"),
		"b2_state": boxes.get("B2", {}).get("state"),
		"boxes": visible_boxes,
		"tray_phase": tray.get("phase"), "tray_loaded": tray.get("loaded", false),
		"cleared": _cleared.size(), "speed": _attempt_pace, "reduced_motion": _reduced_motion,
		"cleared_rooms": Array(_cleared.keys()), "configured_speed": _pace, "motion_mode": _motion_mode,
		"crt_enabled": _crt_enabled, "crt_geometry": [g.x, g.y, g.z, g.w],
		"crt_guard": [TubeGeometry.GUARD.x, TubeGeometry.GUARD.y],
		"portrait_edition": _portrait_edition, "save_status": _progress.status,
		"hosted": _hosted, "host_paused": _host_frozen, "host_audio": _progress.host_audio,
		"room_page": _room_page,
	})
	observation.merge(_observed, true)
	_canvas_data.alphaState = JSON.stringify(observation)
