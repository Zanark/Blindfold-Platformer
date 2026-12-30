extends Node

const HOME := preload("res://assets/parcel/audio/music/M-HOME-bed-loop.ogg")
const WORKS := preload("res://assets/parcel/audio/music/M-WORKS-bed-loop.ogg")
const SEWER := preload("res://assets/parcel/audio/music/M-SEWER-bed-loop.ogg")
const PLANT := preload("res://assets/parcel/audio/music/M-PLANT-bed-loop.ogg")
const BACK := preload("res://assets/parcel/audio/music/M-BACK-bed-loop.ogg")
const BEDS := {
	"home": HOME, "works": WORKS, "sewer": SEWER, "plant": PLANT, "return": BACK,
	"market": HOME, "roof": WORKS, "garden": BACK, "bedroom": HOME,
}
const REPLY := preload("res://assets/parcel/audio/music/M-REPLY.wav")
const PAIR := preload("res://assets/parcel/audio/music/M-PAIR.wav")
const TAKE := preload("res://assets/parcel/audio/sfx/F-TAKE.wav")
const SET := preload("res://assets/parcel/audio/sfx/F-SET.wav")
const SPLIT := preload("res://assets/parcel/audio/sfx/F-BREAK.wav")
const MAIL_IN := preload("res://assets/parcel/audio/sfx/F-MAIL-in.wav")
const MAIL_RACK := preload("res://assets/parcel/audio/sfx/F-MAIL-rack.wav")
const BOARD := preload("res://assets/parcel/audio/sfx/F-RAIL-board.wav")
const FILE_EMPTY := preload("res://assets/parcel/audio/sfx/F-FILE-empty.wav")
const FILE_LOADED := preload("res://assets/parcel/audio/sfx/F-FILE-loaded.wav")
const BIN := preload("res://assets/parcel/audio/sfx/F-BIN.wav")

const VOICES := 4
const DECORATION := 0
const MACHINERY := 1
const ACTION := 2
const CONTACT := 3

var _attempt_id := -1
var _zone := ""
var _phase := ""
var _output := false
var _seen: Dictionary[int, bool] = {}
var _bed: AudioStreamPlayer
var _bed_position := 0.0
var _voices: Array[AudioStreamPlayer] = []
var _priorities: Array[int] = []


func _ready() -> void:
	_bed = AudioStreamPlayer.new()
	_bed.volume_db = -4.0
	add_child(_bed)
	for _slot in VOICES:
		var voice := AudioStreamPlayer.new()
		voice.volume_db = -3.0
		add_child(voice)
		_voices.append(voice)
		_priorities.append(DECORATION)
	_sync_bed()


func begin(zone: String, attempt_id: int) -> void:
	if attempt_id == _attempt_id:
		return
	_stop_voices()
	_stop_bed()
	if zone != _zone:
		_bed_position = 0.0
	_zone = zone
	_attempt_id = attempt_id
	_phase = ""
	_seen.clear()


func set_output(authorized: bool, enabled: bool, paused: bool) -> void:
	_output = authorized and enabled and not paused
	if not _output:
		_stop_voices()
	_sync_bed()


func silence() -> void:
	_output = false
	begin("", -1)


func observe(events: Array, snapshot: Dictionary) -> void:
	if _attempt_id < 0 or snapshot.get("attempt_id") != _attempt_id or _phase in ["miss", "clear"]:
		return
	var phase: String = snapshot.get("phase", "")
	if phase != _phase:
		_phase = phase
		_sync_bed()
		if _phase in ["miss", "clear"]:
			_stop_voices()
	if events.is_empty():
		return

	var fresh: Array[Dictionary] = []
	var splits := {}
	for item: Variant in events:
		if not item is Dictionary or item.get("attempt_id") != _attempt_id:
			continue
		var sequence: Variant = item.get("sequence", -1)
		if not sequence is int or sequence < 0 or _seen.has(sequence):
			continue
		# Consume muted observations too: reopening output must not replay old attacks.
		_seen[sequence] = true
		if not _output:
			continue
		fresh.append(item)
		if item.get("kind") == "launch":
			splits[_box_tick(item)] = true
	for event in fresh:
		match event.get("kind"):
			"select":
				_cue(TAKE, ACTION)
			"place", "supply", "deliver":
				if event.get("kind") == "deliver" and event.get("mode") == "rack":
					_cue(MAIL_RACK, MACHINERY)
				elif _made_solid(event, snapshot) and not splits.has(_box_tick(event)):
					_cue(SET, ACTION)
			"launch":
				_cue(SPLIT, CONTACT)
			"post":
				_cue(MAIL_IN, ACTION)
			"board":
				_cue(BOARD, MACHINERY)
			"dock":
				if event.get("loaded") == false:
					_cue(FILE_EMPTY, MACHINERY)
			"file":
				# Loaded docks and direct deliveries both emit one authoritative file event.
				_cue(FILE_LOADED, MACHINERY)
			"bin":
				_cue(BIN, ACTION)
			"gift":
				if _phase == "clear":
					_cue(SET, ACTION)
					_cue(PAIR, DECORATION)
			"clear":
				if _phase == "clear" and snapshot.get("level_id") == "L01":
					_cue(REPLY, DECORATION)


static func _made_solid(event: Dictionary, snapshot: Dictionary) -> bool:
	match event.get("kind"):
		"place":
			return true
		"deliver":
			return event.get("mode") == "drop"
		"supply":
			var boxes: Dictionary = snapshot.get("boxes", {})
			var box: Dictionary = boxes.get(event.get("box_id"), {})
			return box.get("state") in ["falling", "carried"]
	return false


static func _box_tick(event: Dictionary) -> String:
	return "%s:%s" % [event.get("simulation_tick"), event.get("box_id")]


func _sync_bed() -> void:
	if _bed == null:
		return
	if not _output or _phase != "running":
		_stop_bed()
		return
	if _bed.playing:
		return
	var stream := BEDS.get(_zone) as AudioStreamOggVorbis
	if stream == null:
		return
	stream.loop = true
	_bed.stream = stream
	_bed.play(_bed_position)


func _stop_bed() -> void:
	if _bed != null and _bed.playing:
		_bed_position = _bed.get_playback_position()
		_bed.stop()


func _stop_voices() -> void:
	for voice in _voices:
		if voice.playing:
			voice.stop()


func _cue(stream: AudioStream, priority: int) -> void:
	var slot := -1
	for i in _voices.size():
		if not _voices[i].playing:
			slot = i
			break
		if slot < 0 or _priorities[i] < _priorities[slot]:
			slot = i
	if slot < 0 or (_voices[slot].playing and _priorities[slot] > priority):
		return
	var voice := _voices[slot]
	voice.stop()
	voice.stream = stream
	_priorities[slot] = priority
	voice.play()
