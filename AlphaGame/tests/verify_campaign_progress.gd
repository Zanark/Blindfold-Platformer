extends SceneTree

const Progress := preload("res://save/CampaignProgress.gd")
const LANDSCAPE := "user://bp18-30-v1-landscape.json"
const PORTRAIT := "user://bp18-30-v1-portrait.json"

var _failures: Array[String] = []
var _ids: Array[String] = []
var _changes := 0


func _initialize() -> void:
	_verify.call_deferred()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _open(portrait: bool = false) -> Progress:
	var progress := Progress.new()
	root.add_child(progress)
	progress.changed.connect(func() -> void: _changes += 1)
	progress.start(_ids, portrait)
	return progress


func _verify() -> void:
	for index in range(1, 31):
		_ids.append("L%02d" % index)
	var paths := [LANDSCAPE, LANDSCAPE + ".bak", PORTRAIT, PORTRAIT + ".bak"]
	for path in paths:
		if FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path):
			push_error("Run campaign persistence verification in a clean, disposable Godot profile.")
			quit(1)
			return
	var transient := "--transient" in OS.get_cmdline_user_args()
	var progress := _open()
	_expect(progress.ready and progress.cleared.is_empty() and _changes == 1,
		"Start must announce a ready fresh campaign without manufacturing a save.")
	_expect(not progress.record_clear("L02") and _changes == 1,
		"A skipped room must not advance, save or notify.")
	_expect(progress.record_clear("L01") and not progress.record_clear("L01"),
		"Only the first clear advances; replay must not regress.")
	progress.set_setting("pace", 75)
	progress.set_setting("pace", 100.0)
	progress.set_setting("motion", "reduced")
	progress.set_setting("crt", false)
	progress.set_setting("muted", true)
	_expect(progress.settings == {"pace": 75, "motion": "reduced", "crt": false, "muted": true},
		"Valid preferences apply, but a mistyped pace must not overwrite one.")
	for index in range(1, _ids.size()):
		_expect(progress.record_clear(_ids[index]), "Sequential clear failed for " + _ids[index])
	_expect(progress.cleared == _ids, "The complete thirty-room prefix must be retained.")
	if transient:
		_expect(progress.status == "Not saved - this session only", "Transient play must not claim persistence.")
		for path in paths:
			_expect(not FileAccess.file_exists(path), "Transient play must not write " + path)
	else:
		_verify_durable(progress)
		for path in paths:
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(path)
	_verify_host_events()

	if _failures.is_empty():
		print("Campaign progress PASS: ordered clears, preferences, save safety and isolated host events.")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_durable(progress: Progress) -> void:
	var reloaded := _open()
	_expect(reloaded.status == "Saved on this device" and reloaded.cleared == _ids \
		and reloaded.settings == progress.settings, "Restart must restore all thirty rooms and preferences.")
	var portrait := _open(true)
	_expect(portrait.cleared.is_empty() and portrait.settings.pace == 100,
		"Portrait preview must not share the landscape save.")
	_expect(portrait.record_clear("L01") and reloaded.cleared.size() == 30,
		"The independent portrait preview must remain playable.")

	var foreign := 'bp18-30-v1:{"cleared":["L01","L03"],"settings":{"crt":true,"motion":"system","muted":false,"pace":100}}'
	var file := FileAccess.open(LANDSCAPE, FileAccess.WRITE)
	if file == null:
		_expect(false, "Could not construct the disposable damaged-save fixture.")
		return
	file.store_string(foreign)
	file.close()
	var recovered := _open()
	_expect(recovered.cleared == _ids.slice(0, 29) and recovered.status == "Not saved - this session only",
		"Reject a non-prefix save, recover the prior valid backup and disable writes.")
	_expect(recovered.record_clear("L30"), "Damaged storage must not prevent in-session progress.")
	recovered.retry_save()
	_expect(FileAccess.get_file_as_string(LANDSCAPE) == foreign,
		"Playing a recovered campaign must not overwrite damaged storage.")


func _verify_host_events() -> void:
	var progress := Progress.new()
	root.add_child(progress)
	progress.hosted = true
	progress._ids.assign(_ids)
	progress._on_web_event(['{"type":"audio","enabled":false}'])
	progress._on_web_event(['{"type":"paused"}'])
	_expect(not progress.ready and progress.host_paused and not progress.host_audio \
		and not progress.record_clear("L01"),
		"Host pause/audio must apply independently of load, while progress waits.")
	progress._on_web_event(['{"type":"loaded","ok":false,"data":""}'])
	progress._on_web_event(['{"type":"resumed"}'])
	progress._on_web_event(['{"type":"loaded","ok":true,"data":""}'])
	_expect(progress.loaded and not progress.host_paused and not progress.host_audio,
		"Resume must not change mute; a failed cloud load must allow in-session play.")
	_expect(progress.record_clear("L01") and progress.status == "Not saved - this session only",
		"A late load must not reopen cloud writes or fall back to local persistence.")
