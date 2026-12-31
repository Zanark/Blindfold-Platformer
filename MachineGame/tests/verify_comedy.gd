extends SceneTree

const Sound = preload("res://audio/BrothersAudio.gd")
const Score = preload("res://audio/ComedyScore.gd")
const Songbook = preload("res://audio/Songbook.gd")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var headless := DisplayServer.get_name() == "headless"
	var dummy := "--dummy" in OS.get_cmdline_user_args()
	if not headless and not dummy:
		printerr("Use --headless for PCM or --audio-driver Dummy with -- --dummy for playback.")
		quit(2)
		return
	var sound := Sound.new()
	root.add_child(sound)
	if headless and dummy:
		# Exercise the real mixer with --headless --audio-driver Dummy.
		# Ordinary headless controllers must still get no players.
		sound._make_players()
	sound.begin("works", 1)
	sound.observe([_move(1, "RIGHT", 1)], "running")
	sound.play_note(69, true, true)
	_check(sound._bank.is_empty() and not sound._output, "no gesture permission")
	var start := Time.get_ticks_usec()
	sound.set_output(true)
	if not dummy:
		sound.cue("endless")
		_check(not sound._output and sound._players.is_empty() and sound._bank.is_empty(), "headless")
		_pcm()
	else:
		await _dummy(sound, Time.get_ticks_usec() - start)
	sound.free()
	print("Comedy: %s, %d failures." % [DisplayServer.get_name(), _failures])
	quit(int(_failures > 0))


func _pcm() -> void:
	var score := Score.new()
	var tunes := {}
	var peaks := Vector2i.ZERO
	var cold_us := 0
	for zone: String in Score.CHARTS:
		var start := Time.get_ticks_usec()
		var tracks := score.loops(zone)
		cold_us = maxi(cold_us, Time.get_ticks_usec() - start)
		_check(tracks[0].size() == tracks[1].size(), zone + " clocks")
		for i in tracks.size():
			var track := Score.wav(tracks[i], true)
			_check(track.loop_mode == AudioStreamWAV.LOOP_FORWARD and track.loop_end * 2 == track.data.size(),
				zone + " complete loop")
			peaks[i] = maxi(peaks[i], _peak(track, zone))
		tunes[hash(tracks[1])] = true
	_check(tunes.size() == Score.CHARTS.size(), "distinct area melodies")
	var warm := Time.get_ticks_usec()
	var repeat := score.loops("home")
	var warm_us := Time.get_ticks_usec() - warm
	_check(tunes.has(hash(repeat[1])), "deterministic replay")
	peaks = peaks.max(_songs(score))
	var cue_us := 0
	var fx_peak := 0
	for id: String in Score.CUES.keys() + Score.EFFECTS.keys():
		var start := Time.get_ticks_usec()
		var clip := Score.clip(id)
		cue_us = maxi(cue_us, Time.get_ticks_usec() - start)
		fx_peak = maxi(fx_peak, _peak(clip, id))
		_check(clip.loop_mode == AudioStreamWAV.LOOP_DISABLED, id + " is a one-shot")
	# Runner, worker, rig, contact and player note. Scene cues stop the band.
	var band := peaks.x * db_to_linear(Sound.BASS_DB) + peaks.y * db_to_linear(Sound.LEAD_DB)
	var bound := (band + 5 * fx_peak) / 32768.0
	_check(bound < db_to_linear(-1.0), "peak overlap bound")
	_check(Sound.taps("L06", 1.0) == Vector3i(2, 0, 0) and Sound.taps("L10", 1.0) == Vector3i(2, 0, 2),
		"the pipe echo must not be attributed to Milo")
	for id in ["L11", "L24", "L28"]:
		_check(Sound.taps(id, 0.4) == Vector3i(0, 3, 0) and Sound.taps(id, 1.0) == Vector3i(2, 3, 0),
			"Kai must follow the steps, not lead them")
	var answer := Score.clip("follow").data
	for ms in [0, 130, 260, 545, 738]:
		var frame := roundi(Score.RATE * ms / 1000.0)
		_check(Sound.taps("L11", ms / 1000.0) != Sound.taps("L11", (ms - 1) / 1000.0)
			and answer.decode_s16(frame * 2) == 0 and answer.decode_s16((frame + 10) * 2) != 0,
			"footwork PCM/visual onset %d" % ms)
	print("Comedy PCM: %d zones, peaks %s FX %d, sum bound %.3f; zone max %d us, warm %d us, cue max %d us."
		% [tunes.size(), peaks, fx_peak, bound, cold_us, warm_us, cue_us])


func _songs(score: Score) -> Vector2i:
	var names := {}
	var shapes := {}
	var rhythms := {}
	var voices := {}
	var sounds := {}
	var mixes := {}
	var peaks := Vector2i.ZERO
	var max_bytes := 0
	var max_us := 0
	for number in range(1, 31):
		var song := Songbook.track(number, false)
		var label := "L%02d %s" % [number, song.name]
		_check(song == Songbook.track(number, false, 808), label + " stable on retry")
		_check(not song.name.is_empty() and song.beat is int and song.beat % 2 == 0 \
			and song.beat >= 24 and song.beat <= 32, label + " clock")
		_check(song.notes.size() >= 5 and song.notes.size() <= 10 \
			and song.notes.size() == song.rhythm.size(), label + " playable phrase")
		var contour := []
		var phrase := 0
		for i in song.notes.size():
			var pitch: Variant = song.notes[i]
			var gap: Variant = song.rhythm[i]
			_check(pitch is int and pitch >= 0 and pitch <= 127 \
				and posmod(pitch - song.tonic, 12) in [0, 2, 4, 7, 9], label + " compatible key")
			_check(gap is int and gap >= 2 and gap <= 4, label + " playable gap")
			contour.append(pitch - song.notes[0])
			phrase += gap * (song.beat >> 1)
		_check(phrase % (4 * song.beat) == 0, label + " whole bars")
		names[song.name] = true
		shapes[str(contour)] = true
		rhythms[str(song.rhythm)] = true
		voices[Vector2i(song.lead, song.reply)] = true
		var attacks := []
		for pace: int in [100, 75]:
			var start := Time.get_ticks_usec()
			var stems := score.loops("home", song, pace)
			max_us = maxi(max_us, Time.get_ticks_usec() - start)
			max_bytes = maxi(max_bytes, stems[0].size() + stems[1].size())
			var frames := roundi(4.0 * phrase * Score.RATE * 100 / (60 * pace))
			for i in stems.size():
				var wave := Score.wav(stems[i], true)
				_check(wave.loop_end == frames and wave.data.size() == frames * 2, label + " pulse length")
				peaks[i] = maxi(peaks[i], _peak(wave, label))
			var next := 0
			for i in song.notes.size():
				var at := roundi(float(next) * Score.RATE * 100 / (60 * pace)) * 2
				var attack := stems[1].slice(at, at + 160)
				_check(attack.decode_s16(0) == 0 and attack.count(0) < 120, label + " live onset %d" % i)
				if pace == 100:
					attacks.append(attack)
				else:
					_check(attack == attacks[i], label + " slower pulse, unchanged pitch")
				next += song.rhythm[i] * (song.beat >> 1)
			var second := roundi(float(phrase) * Score.RATE * 100 / (60 * pace)) * 2
			_check(stems[0].slice(0, 200) != stems[0].slice(second, second + 200) \
				and stems[1].slice(frames, frames + 200).count(0) == 200,
				label + " evolving bass and lead break")
			sounds[hash(stems[1])] = true
			_check(score._notes.size() <= Score.MAX_NOTES, label + " bounded sample bank")
		for lap in 4:
			var n := number + 30 * lap
			var remix := Songbook.track(n, true, 7805)
			_check(remix == Songbook.track(n, true, 7805) and remix.beat % 2 == 0 \
				and remix.beat >= 24 and remix.beat <= 32 and remix.rhythm != song.rhythm \
				and remix.lead != song.lead and remix.groove != song.groove, "seeded mix %d" % n)
			mixes[hash([remix.notes, remix.rhythm, remix.beat, remix.lead, remix.reply, remix.groove])] = true
	_check(names.size() == 30 and shapes.size() == 30 and rhythms.size() == 30 \
		and voices.size() == 30 and sounds.size() == 60, "distinct names, contours, rhythms, voices and PCM")
	var extra := {}
	for n: int in [1, 31, 61, 100003]:
		for seed_value: int in [7805, 7806]:
			var mix := Songbook.track(n, true, seed_value)
			extra[hash(score.loops("home", mix))] = true
	_check(extra.size() == 8 and mixes.size() == 120, "seed and lap both reach the audio")
	_check(max_bytes <= 2200000, "one bounded pair of song stems")
	print("Songbook PCM: %d hooks at two speeds, %d unique/120 seeded, %d remix renders, max %d bytes, %d us."
		% [shapes.size(), mixes.size(), extra.size(), max_bytes, max_us])
	return peaks


func _peak(wave: AudioStreamWAV, id: String) -> int:
	var pcm := wave.data
	_check(pcm.decode_s16(0) == 0 and pcm.decode_s16(pcm.size() - 2) == 0, id + " edges")
	var peak := 0
	for i in range(0, pcm.size(), 2):
		peak = maxi(peak, absi(pcm.decode_s16(i)))
	_check(peak > 1000 and peak < 32767, id + " nonzero PCM without saturation")
	return peak


func _dummy(sound: Sound, start_us: int) -> void:
	var bass := sound._players[Sound.BASS]
	var lead := sound._players[Sound.LEAD]
	var runner := sound._players[Sound.MILO]
	var worker := sound._players[Sound.WORKER]
	var scene := sound._players[Sound.SCENE]
	var meter := AudioEffectCapture.new()
	meter.buffer_length = 0.5
	var slot := AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0, meter)
	await _wait_for_band(sound)
	_check(bass.playing and lead.playing, "running score")
	sound.observe([_move(1, "RIGHT", 1), _move(2, "JUMP", 1)], "running")
	_check(not runner.playing, "consumed muted event and unsupported hop")
	var started := Time.get_ticks_usec()
	sound.observe([_move(3, "JUMP", 1, true)], "running")
	var cold_hop := Time.get_ticks_usec() - started
	var first := runner.pitch_scale
	_check(runner.playing and runner.stream == sound._bank.get("hop"), "launched hop")
	sound.observe([_move(3, "JUMP", 1, true), _move(2, "LEFT", -1)], "running")
	_check(runner.pitch_scale == first and sound._direction == 1, "duplicates and stale ticks")
	started = Time.get_ticks_usec()
	sound.observe([_move(4, "JUMP", 1, true)], "running")
	var warm_hop := Time.get_ticks_usec() - started
	_check(runner.pitch_scale != first, "successive hops vary")
	sound.observe([{"tick": 5, "kind": "gate_call"}, _move(5, "WAIT", 1)], "running")
	_check(worker.stream == sound._bank.get("gate_call") and runner.stream == sound._bank.get("wait")
		and lead.volume_db < -20.0 and lead.playing, "worker whistle and held breath")
	sound.observe([{"kind": "gate_open", "tick": 45}, _move(45, "LEFT", -1)], "running")
	_check(worker.stream == sound._bank.get("gate_open") and runner.stream == sound._bank.get("skid")
		and lead.volume_db > -20.0, "answer and reversal")
	sound.observe([_move(46, "WAIT", -1), _move(49, "JUMP", -1)], "running")
	_check(lead.volume_db > -20.0 and runner.stream == sound._bank.get("wait"),
		"missing the takeoff ends the hush without playing a hop")
	sound.observe([{"kind": "hatch", "tick": 50}, _move(50, "DROP", -1)], "running")
	_check(sound._players[Sound.RIG].stream == sound._bank.get("hatch")
		and runner.stream == sound._bank.get("drop"), "hatch and drop")
	await create_timer(0.12).timeout
	var peak := _bus_peak(meter)
	_check(peak > 0.001 and peak < 1.0, "Dummy mixed output")
	sound.observe([], "ready")
	_check(_quiet(sound) and sound._position > 0.0, "pause holds motion and cancels all tails")
	sound.observe([], "running")
	_check(bass.playing and lead.playing and not runner.playing, "resume without old gestures")
	sound.set_output(false)
	sound.observe([{"kind": "foot", "tick": 51}], "running")
	_check(_quiet(sound), "mute")
	await create_timer(0.10).timeout
	meter.clear_buffer()
	await create_timer(0.08).timeout
	_check(_bus_peak(meter) == 0.0, "muted Dummy output")
	sound.set_output(true)
	sound.observe([{"kind": "foot", "tick": 51}], "running")
	_check(not sound._bank.has("foot"), "no delayed contact on unmute")
	for ride: Array in [["belt", "drive"], ["ladder", "step"], ["pulley", "lift"], ["lift", "lift"]]:
		sound.observe([{"kind": "lift", "tick": sound._latest_tick + 1, "vehicle": ride[0]}], "running")
		_check(sound._players[Sound.RIG].stream == sound._bank.get(ride[1]), "wrong cue for " + ride[0])
	sound.stop_all()
	sound.begin("works", 2)
	_check(_quiet(sound), "same-area retry")
	sound.observe([{"kind": "foot", "tick": 53, "attempt_id": 1}], "running")
	_check(not sound._bank.has("foot"), "previous attempt ignored")
	sound.observe([{"kind": "lock", "tick": 1}, {"kind": "foot", "tick": 1}], "running")
	_check(sound._players[Sound.CONTACT].stream == sound._bank.get("lock")
		and not sound._bank.has("foot"), "one weight on simultaneous contact")
	for mode in ["tray", "release"]:
		sound.observe([{"kind": "dispatch", "mode": mode, "tick": 2}], "running")
		_check(sound._players[Sound.RIG].stream == sound._bank.get(mode), mode + " dispatch")
	for contact in ["thud", "foot", "arrive"]:
		sound.observe([{"kind": contact, "tick": sound._latest_tick + 1}], "running")
		_check(sound._players[Sound.CONTACT].stream == sound._bank.get(contact), contact)
	sound.observe([], "clear")
	sound.observe([_move(2, "RIGHT", 1)], "running")
	_check(_quiet(sound), "terminal state cannot restart")
	sound.stop_all()
	sound.cue("endless")
	_check(scene.playing and scene.stream == sound._bank.get("endless"), "endless")
	sound.stop_all()
	await _wait_for_band(sound)
	_check(_quiet(sound) and sound._bank.has("encore"), "silent rehearsal on menu trip")
	started = Time.get_ticks_usec()
	sound.cue("encore")
	var warm_encore := Time.get_ticks_usec() - started
	_check(scene.playing and scene.stream == sound._bank.get("encore"), "encore")
	sound.stop_all()
	_check(_quiet(sound), "stop during encore")
	sound.begin("sewer", 3)
	sound.observe([], "running")
	sound.stop_all()
	sound.begin("garden", 4)
	await _wait_for_band(sound)
	_check(_quiet(sound), "finishing a stale render cannot restart music")
	sound.observe([], "running")
	_check(bass.playing and bass.stream.data == Score.new().loops("garden")[0], "current zone owns the new loop")
	sound.stop_all()
	await _playlist(sound)
	await _clock(sound, meter)
	await create_timer(0.22).timeout
	AudioServer.remove_bus_effect(0, slot)
	print("Comedy Dummy: start %d us, hop cold/cached %d/%d us, rehearsed encore %d us, captured peak %.3f."
		% [start_us, cold_hop, warm_hop, warm_encore, peak])


func _playlist(sound: Sound) -> void:
	var installed := {}
	var note := sound._players[Sound.NOTE]
	var rig := sound._players[Sound.RIG]
	var lead := sound._players[Sound.LEAD]
	var feedback := {}
	for number in range(1, 33):
		var song := Songbook.track(number, number > 30, 162)
		# Keep the same zone so a zone-only render cache fails immediately.
		sound.begin("home", 10 + number, song)
		sound.transport(0, 100, false)
		await _wait_for_band(sound)
		_check(_quiet(sound), "ready stays silent")
		sound.transport(1, 100, false)
		sound.observe([{"kind": "drive", "tick": 0}], "running")
		_check(lead.playing and rig.stream == sound._bank.drive and rig.playing, "first motor motion")
		installed[hash(lead.stream.data)] = true
		sound.transport(2, 100, false)
		sound.observe([{"kind": "dispatch", "mode": "release", "tick": 1},
			{"kind": "lock", "tick": 2}], "running")
		var pitch: int = song.notes[0]
		sound.play_note(pitch, number % 2 == 0, number % 4 < 2)
		_check(note.playing and is_equal_approx(note.pitch_scale, pow(2.0, (pitch - 69) / 12.0))
			and lead.volume_db < -18.0, "immediate in-key player response")
		feedback[hash(note.stream.data)] = true
		_check(rig.stream == sound._bank.release and rig.playing and sound._players[Sound.CONTACT].playing,
			"note leaves the crane and landing audible")
		sound.observe([], "clear")
		sound.play_note(pitch, true, true)
		_check(_quiet(sound), "late hit after clear")
	_check(installed.size() == 32 and feedback.size() == 4, "all rooms, post-30 mixes and feedback variations")
	_check(sound._bank.size() == Score.CUES.size() + Score.EFFECTS.size(), "fixed one-shot bank")
	print("Songbook Dummy: %d distinct installed tracks, %d note gestures." % [installed.size(), feedback.size()])


func _clock(sound: Sound, meter: AudioEffectCapture) -> void:
	var bass := sound._players[Sound.BASS]
	var lead := sound._players[Sound.LEAD]
	var note := sound._players[Sound.NOTE]
	var contact := sound._players[Sound.CONTACT]
	var song := Songbook.track(2, false)
	var expected := Score.new().loops("home", song)[1]
	sound.begin("home", 100, Songbook.track(1, false))
	sound.transport(0, 100, false)
	sound.stop_all()
	sound.begin("home", 101, song)
	sound.transport(0, 100, false)
	sound.set_output(false)
	sound.observe([], "running")
	sound.play_note(69, true, false)
	sound.set_mix(50, 0)
	await _wait_for_band(sound)
	_check(_quiet(sound), "muted render and mix controls cannot grant output")
	meter.clear_buffer()
	sound.set_output(true)
	await _wait_for_band(sound)
	_check(lead.stream.data == expected and is_equal_approx(db_to_linear(lead.volume_db - Sound.LEAD_DB), 0.5),
		"latest song at half music")
	var weight := {"kind": "foot", "tick": 0}
	sound.observe([weight], "running")
	sound.play_note(69, true, false)
	await create_timer(0.10).timeout
	_check(_bus_peak(meter) > 0.001 and not note.playing and not contact.playing, "music only")
	sound.set_mix(0, 100)
	sound.observe([weight], "running")
	_check(_quiet(sound), "no stale impact when effects return")
	var peaks := []
	for level: int in [100, 50]:
		sound.set_mix(0, level)
		await create_timer(0.13).timeout
		meter.clear_buffer()
		sound.play_note(69, true, false)
		_check(note.playing and not bass.playing and not lead.playing, "effects only")
		await create_timer(0.10).timeout
		peaks.append(_bus_peak(meter))
	_check(peaks[0] > 0.001 and absf(peaks[0] * 0.5 - peaks[1]) < 0.01, "half effects on Dummy bus")
	sound.set_mix(0, 0)
	sound.play_note(69, true, true)
	_check(_quiet(sound), "both groups off")
	sound.observe([], "ready")
	sound.set_mix(100, 100)
	sound.transport(52, 75, false)
	await _wait_for_band(sound)
	sound.play_note(69, true, false)
	_check(_quiet(sound), "pace change while paused")
	sound.observe([], "running")
	await create_timer(0.05).timeout
	_check(absf(bass.get_playback_position() - 52.0 / 45.0) < 0.16 \
		and lead.stream.get_length() > 1.3 * expected.size() / (2 * Score.RATE), "resume on slower beat")
	sound.play_note(69, true, true)
	for tick in range(53, 157):
		sound.transport(tick, 75, true)
		sound.observe([{"kind": "foot", "tick": tick}], "running")
		sound.play_note(69, true, false)
	_check(_quiet(sound), "skip suppresses all attacks and tails")
	await create_timer(0.08).timeout
	meter.clear_buffer()
	await create_timer(0.08).timeout
	_check(_bus_peak(meter) == 0.0, "quiet skip on Dummy bus")
	sound.transport(157, 75, false)
	sound.observe([{"kind": "foot", "tick": 156}], "running")
	await create_timer(0.05).timeout
	_check(not contact.playing and not note.playing and absf(lead.get_playback_position() - 157.0 / 45.0) < 0.16,
		"seek to live beat, never replay skipped contacts")
	sound.stop_all()
	sound.begin("home", 102, song)
	sound.transport(0, 75, false)
	sound.observe([], "running")
	await create_timer(0.05).timeout
	_check(bass.playing and lead.playing and bass.get_playback_position() < 0.16, "clocked retry at zero")
	sound.begin("home", 103, song)
	sound.transport(904, 75, false)
	sound.cue("reset")
	sound.transport(905, 75, false)
	sound.observe([{"kind": "drive", "tick": 904, "station": 1}], "running")
	var rig := sound._players[Sound.RIG]
	_check(not sound._players[Sound.SCENE].playing and rig.playing and rig.stream == sound._bank.drive,
		"real take-up replaces the restart sound on a later floor")
	await create_timer(0.05).timeout
	var at := fposmod(905.0 / 45.0, bass.stream.get_length())
	_check(absf(bass.get_playback_position() - at) < 0.16, "floor restart beyond one loop")
	sound.transport(1017, 75, false)
	sound.observe([{"kind": "arrive", "tick": 1017, "station": 2}], "running")
	sound.transport(1018, 75, false)
	sound.observe([{"kind": "drive", "tick": 1017, "station": 2}], "running")
	_check(not rig.playing and contact.playing, "automatic arrival is not another grab")
	sound.stop_all()
	print("Songbook Dummy: note full/half %.3f/%.3f; gate, pause, seek and restart checked." % peaks)


func _wait_for_band(sound: Sound) -> void:
	var deadline := Time.get_ticks_msec() + 2000
	while sound._render.is_started() and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(not sound._render.is_started(), "bounded zone preparation")


func _bus_peak(meter: AudioEffectCapture) -> float:
	var frames := meter.get_frames_available()
	if frames == 0:
		# Dummy can stop submitting buffers when all sources are stopped.
		return 0.0
	var peak := 0.0
	for sample in meter.get_buffer(frames):
		peak = maxf(peak, maxf(absf(sample.x), absf(sample.y)))
	return peak


func _move(tick: int, action: String, direction: int, launched := false) -> Dictionary:
	return {"kind": "move", "tick": tick, "action": action, "direction": direction, "launched": launched}


func _quiet(sound: Sound) -> bool:
	for player in sound._players:
		if player.playing:
			return false
	return true


func _check(condition: bool, message: String) -> void:
	if not condition:
		printerr("Comedy: " + message)
		_failures += 1
