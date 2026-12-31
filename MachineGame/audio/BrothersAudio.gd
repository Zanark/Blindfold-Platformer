extends Node

const Score = preload("res://audio/ComedyScore.gd")
const KNOCKS := {
	"L06": "knock", "L09": "knock", "L10": "echo", "L11": "follow",
	"L24": "follow", "L28": "follow",
}
enum { BASS, LEAD, MILO, WORKER, RIG, CONTACT, SCENE, NOTE }
const PARTS := ["Bass", "Lead", "Milo", "Worker", "Rig", "Contact", "Scene", "Note"]
const PITCHES := [1.0, 1.12246, 0.89090, 1.05946]
const BASS_DB := -4.0
const LEAD_DB := -3.0

var _score := Score.new()
var _render := Thread.new()
var _revision := 0
var _render_revision := -1
var _rehearsed := false
var _players: Array[AudioStreamPlayer] = []
var _bank: Dictionary[String, AudioStreamWAV] = {}
var _variations: Dictionary = {}
var _output := false
var _music := 100
var _effects := 100
var _zone := ""
var _song := {}
var _tick := -1
var _pace := 100
var _fast := false
var _attempt := -1
var _phase := ""
var _latest_tick := -1
var _seen: Dictionary = {}
var _direction := 0
var _waiting := false
var _last_thud := -8
var _position := 0.0
var _dip := 0.0
var _hold := 0.0


# Kai, Milo's heels, the pipe. While the earphones are in, Kai follows Milo.
static func taps(id: String, seconds: float) -> Vector3i:
	var count := Vector3i.ZERO
	var cue: String = KNOCKS.get(id, "")
	var notes: Array = Score.CUES.get(cue, [])
	for i in notes.size():
		if seconds * 1000.0 < notes[i][0]:
			break
		if cue == "follow" and i < Score.HEELS.size():
			count.y += 1
		elif cue == "echo" and i >= Score.TWO.size():
			count.z += 1
		else:
			count.x += 1
	return count


func _ready() -> void:
	set_process(false)
	if DisplayServer.get_name() != "headless":
		_make_players()


func _make_players() -> void:
	for part in PARTS:
		var player := AudioStreamPlayer.new()
		player.name = part
		if OS.has_feature("web"):
			player.playback_type = AudioServer.PLAYBACK_TYPE_SAMPLE
		add_child(player)
		_players.append(player)
	_mix()


func _exit_tree() -> void:
	if _render.is_started():
		_render.wait_to_finish()


# The controller grants output after a gesture, subject to host and local mute.
func set_output(enabled: bool) -> void:
	var allowed := enabled and not _players.is_empty()
	if allowed == _output:
		return
	_output = allowed
	if _output:
		_sync_music()
	else:
		_silence()


func set_mix(music: int, effects: int) -> void:
	if music == _music and effects == _effects:
		return
	_music = clampi(music, 0, 100)
	_effects = clampi(effects, 0, 100)
	if _players.is_empty():
		return
	if not _music:
		_players[BASS].stop()
		_players[LEAD].stop()
	if not _effects:
		for i in range(MILO, _players.size()):
			_players[i].stop()
		_dip = 0.0
		_hold = 0.0
	_mix()
	_sync_music()


func begin(zone: String, attempt_id: int, song: Dictionary = {}) -> void:
	if attempt_id == _attempt and zone == _zone and song == _song:
		return
	_silence()
	if zone != _zone or song != _song:
		_discard_music()
		_position = 0.0
	elif not song.is_empty():
		_position = 0.0
	elif not _players.is_empty() and _players[BASS].stream != null:
		# Unclocked area scores keep their old bar bookmark.
		var bar := _players[BASS].stream.get_length() / Score.FORM.size()
		_position = ceilf(_position / bar) * bar
	_zone = zone
	_song = song.duplicate(true)
	_tick = -1
	_fast = false
	_attempt = attempt_id
	_phase = "ready"
	_latest_tick = -1
	_seen.clear()
	_direction = 0
	_waiting = false
	_last_thud = -8
	if _song.is_empty():
		_sync_music()


func transport(tick: int, pace: int, fast: bool) -> void:
	if _attempt < 0 or _phase in ["miss", "clear"]:
		return
	var speed := 75 if pace == 75 else 100
	if _fast != fast or speed != _pace or (_tick >= 0 and (tick < _tick or tick > _tick + 1)):
		_silence()
	if _pace != speed and not _song.is_empty():
		_discard_music()
	_pace = speed
	_fast = fast
	_tick = maxi(0, tick)
	_position = _tick * 100.0 / (60 * _pace)
	if not _output or not _music or _fast:
		return
	if not _players[BASS].playing:
		_sync_music()
	elif not _song.is_empty() and _tick % _song.beat == 0 and not OS.has_feature("web"):
		# Only correct substantial mixer drift, not the jitter of a single buffer.
		var length := _players[BASS].stream.get_length()
		var position := _players[BASS].get_playback_position() + AudioServer.get_time_since_last_mix()
		var drift := wrapf(_position - position, -length * 0.5, length * 0.5)
		if absf(drift) > 0.065:
			var at := fposmod(_position, length)
			_players[BASS].seek(at)
			_players[LEAD].seek(at)


func play_note(pitch: int, precise: bool, ending: bool) -> void:
	if _phase != "running" or pitch < 0 or pitch > 127:
		return
	var id := "sweet" if precise else "note"
	if ending:
		id = "perfect" if precise else "finish"
	_hit(NOTE, id, 18.0, pow(2.0, (pitch - 69) / 12.0))


func observe(events: Array, phase: String) -> void:
	if _attempt < 0 or _phase in ["miss", "clear"]:
		return
	var starting := _phase == "ready" and phase == "running"
	if phase != _phase:
		_phase = phase
		if phase == "running":
			if not _players.is_empty():
				_players[SCENE].stop()
			_sync_music()
		else:
			_fast = false
			_silence()
	if phase != "running":
		return
	for event: Variant in events:
		if not event is Dictionary or event.get("attempt_id", _attempt) != _attempt:
			continue
		var tick: Variant = event.get("tick")
		# Dispatch happens before the step; collision events use its end tick.
		if not tick is int or tick < 0 or tick < _latest_tick or tick < _tick - 1:
			continue
		var kind := str(event.get("kind", ""))
		if kind not in ["move", "drive", "gate_call", "gate_open", "hatch", "dispatch",
				"lock", "thud", "lift", "arrive", "foot"]:
			continue
		if kind == "dispatch":
			if event.get("mode") not in ["release", "tray"]:
				continue
			kind = event.mode
		if tick > _latest_tick:
			_latest_tick = tick
			_seen.clear()
		var key := "%s:%s" % [kind, event.get("station", -1)]
		if _seen.has(key):
			continue
		_seen[key] = true
		# Muted events still consume their tick and update which way Milo faces.
		match kind:
			"move":
				_move(event)
			"drive":
				# A floor retry starts by hand at a nonzero tick; a lift does not.
				if starting and not _seen.has("release:%s" % event.get("station", -1)):
					_hit(RIG, kind, 7.0)
			"gate_call", "gate_open":
				_hit(WORKER, kind, 13.0)
			"lift":
				var sound := "lift"
				if event.get("vehicle") == "belt":
					sound = "drive"
				elif event.get("vehicle") == "ladder":
					sound = "step"
				_hit(RIG, sound, 10.0)
			"hatch":
				_hit(RIG, kind, 10.0)
			"release", "tray":
				_hit(RIG, kind, 16.0 if kind == "release" else 8.0)
			"arrive":
				_direction = 0
				_waiting = false
				_hit(CONTACT, kind, 9.0)
			"thud":
				if tick - _last_thud >= 8:
					_last_thud = tick
					_hit(CONTACT, kind, 6.0)
			"lock", "foot":
				if kind != "foot" or not _seen.has("lock:%s" % event.get("station", -1)):
					_hit(CONTACT, kind, 16.0)


func _move(event: Dictionary) -> void:
	var direction: int = event.get("direction", 0)
	var turn := _direction * direction < 0
	var gesture := ""
	match event.get("action"):
		"LEFT", "RIGHT": gesture = "skid" if turn else "step"
		"JUMP":
			if event.get("launched") != true:
				_waiting = false
				if _output:
					_mix()
				return
			gesture = "hop"
		"DROP": gesture = "drop"
		"WAIT": gesture = "wait"
		_: return
	_waiting = gesture == "wait"
	if not _waiting and direction != 0:
		_direction = direction
	_hit(MILO, gesture, 5.0 if gesture == "step" else 12.0)


func cue(cue_name: String) -> void:
	if not Score.CUES.has(cue_name):
		return
	if _phase == "running":
		_phase = "ready"
	_silence()
	if _output and _effects and not _fast:
		var vary := cue_name in ["next", "reset", "fall", "encore"]
		_mix()
		_play(SCENE, cue_name, vary)
		# Use the first authorized menu trip to print the other cues, not a live tick.
		if _attempt < 0 and not _rehearsed and not _render.is_started() and not OS.has_feature("web"):
			_render_revision = -1
			_rehearsed = _render.start(Score.rehearse) == OK
			set_process(_rehearsed)


func stop_all() -> void:
	_silence()
	# The controller also calls this between a retry and its new rehearsal.
	# Keep only the inert score bookmark; no phase or sound can resume itself.
	_attempt = -1
	_phase = ""
	_tick = -1
	_fast = false


func _discard_music() -> void:
	_revision += 1
	if not _players.is_empty():
		_players[BASS].stream = null
		_players[LEAD].stream = null


func _sync_music() -> void:
	if not _output or not _music or _fast or _attempt < 0 or _phase not in ["ready", "running"] \
			or not Score.CHARTS.has(_zone):
		return
	if _players[BASS].stream == null:
		# Only the immutable chart and its private PCM cache leave the main thread.
		if _render.is_started():
			return
		_render_revision = _revision
		if not OS.has_feature("web") and _render.start(_score.loops.bind(_zone, _song, _pace)) == OK:
			set_process(true)
			return
		_install(_score.loops(_zone, _song, _pace))
	if _phase != "running" or _players[BASS].playing:
		return
	_mix()
	var at := fposmod(_position, _players[BASS].stream.get_length())
	_players[BASS].play(at)
	_players[LEAD].play(at)


func _install(tracks: Array) -> void:
	for i in tracks.size():
		_players[i].stream = Score.wav(tracks[i], true)


func _silence() -> void:
	if _tick < 0 and not _players.is_empty() and _players[BASS].playing:
		_position = _players[BASS].get_playback_position()
	for player in _players:
		player.stop()
	_dip = 0.0
	_hold = 0.0
	set_process(_render.is_started())


func _hit(part: int, id: String, dip: float, pitch := 1.0) -> void:
	if not _output or _fast:
		return
	if not _effects:
		_mix()
		return
	_dip = maxf(_dip, dip)
	_hold = 0.11
	_mix()
	var tuned := id in ["foot", "lock", "arrive"]
	if tuned:
		var interval := wrapi(int(_song.get("tonic", 62)) - 62, -6, 6)
		pitch = pow(2.0, interval / 12.0)
	_play(part, id, part != NOTE and not tuned, pitch)
	set_process(true)


func _play(part: int, id: String, vary: bool, pitch := 1.0) -> void:
	if not _bank.has(id):
		_bank[id] = Score.clip(id)
	var take: int = _variations.get(id, 0)
	if vary:
		_variations[id] = (take + 1) % PITCHES.size()
	var player := _players[part]
	player.stop()
	player.stream = _bank[id]
	player.pitch_scale = PITCHES[take] if vary else pitch
	player.play()


func _mix() -> void:
	var music_db := linear_to_db(_music * 0.01) if _music else -80.0
	var fx_db := linear_to_db(_effects * 0.01) if _effects else -80.0
	# Leave a tiptoe under WAIT. Foreground taps and contact have their
	# own voices and push back both the tune and the little comedy flourishes.
	var hush := maxf(24.0 if _waiting else 0.0, _dip)
	_players[BASS].volume_db = music_db + BASS_DB - hush * 0.38
	_players[LEAD].volume_db = music_db + LEAD_DB - hush
	var space := maxf(0.0, _dip - 13.0)
	_players[MILO].volume_db = fx_db - 4.0 - space
	_players[WORKER].volume_db = fx_db - 3.0 - space
	for i in range(RIG, _players.size()):
		_players[i].volume_db = fx_db


func _process(delta: float) -> void:
	if _render.is_started() and not _render.is_alive():
		var result: Variant = _render.wait_to_finish()
		if _render_revision < 0:
			for id: String in result:
				if not _bank.has(id):
					_bank[id] = Score.wav(result[id], false)
		elif _render_revision == _revision:
			_install(result)
		_sync_music()
	if is_zero_approx(_dip):
		set_process(_render.is_started())
		return
	_hold -= delta
	if _hold > 0.0:
		return
	_dip = move_toward(_dip, 0.0, delta * 54.0)
	_mix()
