extends RefCounted

const RATE := 16000
const MAX_NOTES := 256
enum { TUBA, BANJO, HORN, PIPE, GLASS, RUBBER, WOOD, WHISTLE, KEY }
const FORM := [0, 1, 2, 3, 4, 5, 6, 7, 4, 5, 2, 3, 0, 1, 6, 7]
const BASS_STEPS := [[0, 16, 7, 19, 12, 16], [0, 19, 4, 16, 7, 24]]
const WALKS := [
	[12, 16, 7, 19, 12, 16], [7, 14, 12, 16, 14, 19],
	[4, 16, 9, 12, 7, 14], [12, 19, 16, 12, 7, 14],
]

# Second harmonic, upper partial ratio and level, breath, decay, pitch wobble.
const COLORS := [
	[0.46, 3.0, 0.14, 0.02, 1.7, 0.18],
	[0.37, 4.0, 0.18, 0.06, 3.2, 0.00],
	[0.24, 3.0, 0.39, 0.02, 1.1, 0.42],
	[0.04, 3.0, 0.24, 0.06, 1.6, 0.24],
	[0.16, 4.1, 0.28, 0.00, 2.9, 0.00],
	[0.34, 3.0, 0.12, 0.00, 0.9, 1.60],
	[0.14, 2.7, 0.22, 0.45, 3.8, 0.00],
	[0.06, 2.0, 0.04, 0.11, 0.6, 0.86],
	[0.45, 3.0, 0.19, 0.01, 1.5, 0.00],
]

# Tempo, soloist, heckler, bass accents, bars. Each bar starts with its bass
# root, then (sixteenth, MIDI) pairs. A minus sign hands that note to the heckler.
const CHARTS := {
	# A toy horn takes a running start; the banjo gets the last word.
	"home": [144, HORN, BANJO, [0, 3, 8, 11], [
		[38, 0, 66, 3, 69, 5, 71, 8, 74, 13, -62],
		[43, 2, 71, 4, 74, 7, 79, 11, -67, 12, -71],
		[38, 0, 66, 3, 69, 5, 71, 8, 74, 15, -81],
		[45, 2, 76, 5, 73, 7, 69, 10, -64],
		[43, 0, -67, 2, -71, 4, -74, 7, 76, 11, 71],
		[38, 1, -66, 4, -69, 6, 74, 10, 78, 13, 74],
		[45, 0, 73, 3, 76, 6, 81, 9, -79, 10, -76, 12, -73],
		[38, 0, 74, 6, -62, 13, 69, 15, 64],
	]],
	# Toolbox march: a very punctual mallet and an increasingly late brass section.
	"works": [136, WOOD, HORN, [0, 4, 7, 10, 12], [
		[38, 0, 74, 2, 78, 4, 81, 7, -62, 10, -69],
		[43, 0, 71, 2, 74, 4, 79, 8, -67, 11, -62],
		[38, 0, 74, 2, 78, 4, 81, 13, -66],
		[45, 1, -64, 4, -67, 6, 73, 7, 76, 10, 81],
		[38, 0, -69, 3, -66, 7, 74, 9, 78, 12, 81],
		[43, 2, -67, 5, -71, 8, 79, 12, 74, 14, 71],
		[45, 0, -73, 4, -69, 6, -64, 9, 76, 10, 79, 11, 81],
		[38, 0, 78, 3, 74, 12, -50],
	]],
	# Pipe duet. The reflection comes back an octave too high.
	"sewer": [128, PIPE, GLASS, [0, 5, 8, 14], [
		[43, 0, 67, 3, 71, 6, -79, 9, -83, 14, 62],
		[38, 1, 66, 4, 69, 8, -78, 11, -81],
		[43, 0, 67, 3, 71, 5, 74, 10, -83],
		[45, 0, 69, 2, 73, 5, 76, 10, -64, 13, -67],
		[38, 2, 74, 5, 69, 7, 66, 9, 62, 13, -74],
		[43, 1, -71, 4, -74, 7, 79, 11, 76, 14, 74],
		[38, 0, 66, 3, 69, 6, -78, 9, -81, 11, 74],
		[43, 0, 71, 3, 67, 11, -79, 15, -62],
	]],
	# The pump puffs twice, then springs a tiny leak.
	"plant": [140, TUBA, PIPE, [0, 2, 6, 8, 12, 14], [
		[45, 0, 57, 2, 61, 6, 64, 8, 67, 13, -81],
		[38, 0, 62, 2, 66, 6, 69, 8, 64, 11, -78, 14, -74],
		[45, 0, 57, 2, 61, 6, 64, 8, 67, 10, -79, 11, -81],
		[40, 3, 64, 5, 68, 9, 71, 14, -76],
		[45, 1, -73, 4, -76, 7, -81, 12, 57],
		[38, 0, 54, 2, 57, 5, -74, 8, 62, 10, 66],
		[40, 0, 68, 2, 71, 4, -76, 7, -80, 9, 71, 11, 68],
		[45, 0, 69, 2, 64, 4, 57, 14, -81],
	]],
	# A little ferry toots back in a much bigger voice.
	"return": [148, WHISTLE, TUBA, [0, 3, 7, 11, 14], [
		[43, 1, 74, 4, 71, 6, 67, 10, -55, 13, -62],
		[38, 1, 78, 4, 74, 6, 69, 10, -57, 13, -54],
		[43, 1, 79, 4, 76, 8, -59, 12, 74],
		[45, 0, 73, 2, 76, 5, 81, 7, -57, 14, -45],
		[38, 0, -62, 3, -69, 6, 78, 10, 74, 12, 71],
		[43, 0, -55, 3, -62, 6, 79, 9, 76, 13, 71],
		[45, 1, 69, 3, 73, 6, 76, 8, 79, 11, -64, 13, -61],
		[38, 0, 74, 5, -62, 14, 69],
	]],
	# 3 + 3 + 2; the next stall keeps undercutting the bell.
	"market": [154, GLASS, BANJO, [0, 3, 6, 9, 12, 14], [
		[38, 0, 74, 3, 78, 6, 81, 9, -69, 12, -66, 14, -62],
		[45, 0, 76, 3, 79, 6, 81, 9, -73, 12, -69],
		[43, 0, 79, 3, 83, 6, -74, 8, -71, 10, -67, 13, 76],
		[38, 0, 78, 2, 74, 5, 69, 9, -62, 12, -57],
		[43, 1, -71, 3, -74, 7, -79, 10, 83, 13, 79],
		[38, 0, 81, 3, 78, 6, -69, 9, -66, 12, 74, 15, 76],
		[45, 0, 79, 2, 76, 4, 73, 6, -69, 9, 81, 12, -61],
		[38, 0, -62, 3, 74, 6, -66, 14, 81],
	]],
	# Two wet shoes trade places on the gutter.
	"roof": [152, BANJO, RUBBER, [0, 4, 6, 11], [
		[45, 0, 69, 2, 76, 5, -81, 9, 73, 12, -64],
		[38, 1, 74, 4, 78, 6, -69, 8, 66, 13, 62],
		[40, 0, 71, 2, 76, 5, -80, 8, 76, 10, 71, 12, -64],
		[45, 1, -57, 4, 69, 6, 73, 14, -81],
		[38, 0, 78, 3, 74, 5, 69, 9, -62, 11, -66],
		[45, 2, -64, 4, 69, 6, 73, 9, 76, 13, 81],
		[40, 0, 80, 2, 76, 5, -71, 8, 68, 10, 64, 14, -76],
		[45, 0, -69, 3, 73, 6, 69, 13, 64, 15, 68],
	]],
	# The glasshouse turns a single pluck into a hall of mirrors.
	"garden": [132, BANJO, GLASS, [0, 5, 9, 12], [
		[43, 0, 67, 3, -79, 5, 71, 8, -83, 13, 74],
		[38, 2, 66, 5, -78, 8, 69, 11, -81],
		[43, 0, 71, 3, -83, 5, 67, 8, -79, 12, 62],
		[45, 1, 69, 4, -81, 6, 73, 13, -64],
		[38, 0, -74, 3, 62, 7, -78, 10, 66, 12, 69],
		[43, 2, 67, 5, -79, 7, 74, 9, 71, 12, -67],
		[45, 0, 73, 3, 76, 5, -81, 8, 79, 11, 76, 13, 73],
		[38, 0, 74, 4, -62, 14, -69],
	]],
	# The last playable crossing, not the untimed bedroom film.
	"bedroom": [142, HORN, GLASS, [0, 3, 8, 10, 13], [
		[38, 0, 62, 2, 69, 7, -71, 9, -69, 11, -74],
		[43, 0, 67, 2, 74, 7, -76, 9, -74, 11, -79],
		[38, 0, 66, 2, 69, 5, 74, 8, 78, 13, -81],
		[45, 1, 76, 4, 73, 6, 69, 12, -57],
		[43, 0, -71, 3, -74, 5, 79, 8, 76, 11, 71],
		[38, 1, 74, 4, 69, 7, 66, 10, -62],
		[45, 0, 64, 2, 69, 5, 73, 8, 76, 10, 79, 13, -81],
		[38, 0, 74, 4, -62, 12, -69, 15, 66],
	]],
}

# Cues and gestures: onset ms, instrument, start and end MIDI, gate ms, level.
const TWO := [[0, BANJO, 62, 62, 83, 0.88], [193, BANJO, 69, 69, 91, 0.81]]
const ANSWER := [TWO[0], TWO[1], [545, HORN, 71, 71, 80, 0.75], [675, HORN, 69, 69, 83, 0.72],
	[805, HORN, 74, 74, 140, 0.83]]
const HEELS := [[0, HORN, 71, 71, 80, 0.75], [130, HORN, 69, 69, 83, 0.72],
	[260, HORN, 74, 74, 140, 0.83]]
const CUES := {
	"knock": TWO, "answer": ANSWER, "start": ANSWER,
	"follow": [HEELS[0], HEELS[1], HEELS[2], [545, BANJO, 62, 62, 83, 0.88], [738, BANJO, 69, 69, 91, 0.81]],
	"echo": [TWO[0], TWO[1], [545, PIPE, 62, 62, 84, 0.45], [738, PIPE, 69, 69, 97, 0.40]],
	"tutorial": [[0, WOOD, 65, 58, 44, 0.78], [60, RUBBER, 59, 74, 144, 0.71]],
	"levels": [[0, BANJO, 62, 62, 56, 0.85], [62, BANJO, 66, 66, 60, 0.77],
		[129, BANJO, 69, 69, 73, 0.80], [237, GLASS, 81, 81, 120, 0.62]],
	"settings": [[0, WOOD, 72, 66, 43, 0.82], [83, PIPE, 61, 69, 75, 0.60]],
	"exit": [[0, TUBA, 62, 57, 168, 0.73], [265, PIPE, 69, 74, 100, 0.50]],
	"home": [[0, BANJO, 62, 62, 116, 0.9], [130, HORN, 69, 69, 138, 0.74],
		[275, GLASS, 74, 74, 237, 0.73]],
	"fall": [[0, TUBA, 65, 42, 137, 0.74], [230, RUBBER, 62, 71, 67, 0.49]],
	"rescue": [[0, WOOD, 62, 47, 44, 0.70], [59, WHISTLE, 78, 64, 267, 0.58],
		[435, WOOD, 74, 59, 38, 0.78], [483, RUBBER, 63, 77, 142, 0.68]],
	"reset": [[0, WOOD, 57, 52, 44, 0.80], [57, BANJO, 69, 69, 65, 0.65]],
	"next": [[0, RUBBER, 63, 69, 86, 0.73], [106, BANJO, 74, 74, 107, 0.78]],
	"menu": [[0, BANJO, 69, 69, 86, 0.75], [95, HORN, 59, 62, 115, 0.60]],
	"pause": [[0, WOOD, 66, 57, 65, 0.68]],
	"endless": [[0, TUBA, 57, 62, 98, 0.82], [110, BANJO, 66, 66, 67, 0.83],
		[182, BANJO, 69, 69, 67, 0.79], [260, WHISTLE, 69, 81, 171, 0.70],
		[511, TUBA, 57, 62, 103, 0.81]],
	"encore": [[0, HORN, 67, 69, 87, 0.68], [112, HORN, 71, 74, 86, 0.70],
		[216, WOOD, 72, 67, 46, 0.82], [268, WOOD, 79, 74, 42, 0.76],
		[342, RUBBER, 74, 81, 146, 0.64]],
}
const STRIKE := [0, BANJO, 69, 69, 128, 0.96]
const SWEET := [0, KEY, 69, 69, 146, 1.10]
const SPARK := [154, GLASS, 81, 81, 113, 0.72]
const EFFECTS := {
	"note": [STRIKE], "sweet": [SWEET],
	"finish": [STRIKE, SPARK], "perfect": [SWEET, SPARK],
	"step": [[0, WOOD, 65, 48, 49, 0.66], [61, BANJO, 69, 71, 66, 0.48]],
	"skid": [[0, WHISTLE, 83, 57, 85, 0.65], [94, RUBBER, 56, 76, 108, 0.79]],
	"hop": [[0, WOOD, 60, 43, 36, 0.94], [38, RUBBER, 48, 81, 152, 0.92],
		[203, WHISTLE, 78, 86, 60, 0.56]],
	"drop": [[0, PIPE, 76, 82, 45, 0.63], [53, WHISTLE, 82, 48, 187, 0.76]],
	"wait": [[0, RUBBER, 78, 54, 88, 0.67], [229, WOOD, 81, 71, 48, 0.59]],
	"hatch": [[0, WOOD, 57, 39, 62, 1.0], [69, HORN, 74, 54, 125, 0.77],
		[210, WOOD, 62, 43, 51, 0.69]],
	"gate_call": [[0, WHISTLE, 74, 82, 90, 0.86], [116, WHISTLE, 83, 79, 145, 0.76]],
	"gate_open": [[0, WOOD, 71, 47, 57, 0.91], [60, WOOD, 62, 55, 50, 0.75],
		[123, HORN, 55, 62, 95, 0.86], [238, HORN, 64, 69, 111, 0.71]],
	"drive": [[0, WOOD, 73, 53, 30, 0.73], [36, TUBA, 50, 62, 72, 0.57]],
	"release": [[0, WOOD, 84, 55, 33, 1.05], [38, GLASS, 86, 76, 40, 0.79],
		[82, RUBBER, 62, 45, 76, 0.64]],
	"tray": [[0, WOOD, 47, 56, 68, 0.77], [75, WOOD, 55, 62, 49, 0.68],
		[131, WOOD, 59, 67, 42, 0.58]],
	"lock": [[0, WOOD, 63, 36, 81, 1.10], [88, BANJO, 57, 62, 77, 0.78]],
	"thud": [[0, WOOD, 55, 35, 78, 1.05], [82, TUBA, 47, 42, 96, 0.82]],
	"lift": [[0, TUBA, 43, 50, 123, 0.78], [135, PIPE, 57, 64, 105, 0.69],
		[246, RUBBER, 66, 78, 178, 0.69]],
	"arrive": [[0, WOOD, 58, 44, 64, 0.88], [84, GLASS, 74, 74, 192, 0.85]],
	"foot": [[0, WOOD, 64, 49, 46, 0.89], [52, PIPE, 69, 74, 112, 0.83]],
}

var _notes: Dictionary[Vector3i, PackedByteArray] = {}


func loops(zone: String, song: Dictionary = {}, pace: int = 100) -> Array[PackedByteArray]:
	if not CHARTS.has(zone):
		return []
	if not song.is_empty():
		return _arrange(song, pace)
	var chart: Array = CHARTS[zone]
	var slot := roundi(15.0 * RATE / chart[0])
	var bass := PackedByteArray()
	var lead := PackedByteArray()
	# The heckler gets the solo on the second pass. Bar 12 is bass alone.
	for bar in FORM.size():
		var row: Array = chart[4][FORM[bar]]
		var start := bar * 16
		for beat in chart[3].size():
			if bar % 4 == 3 and beat > 1:
				break
			var offset: int = BASS_STEPS[0 if bar < 8 else 1][beat]
			_stamp(bass, slot * (start + chart[3][beat]), TUBA if beat % 2 == 0 else BANJO,
				row[0] + offset, 135 if beat % 2 == 0 else 75)
		if bar == 11:
			continue
		for i in range(1, row.size(), 2):
			var pitch: int = row[i + 1]
			var voice: int = chart[1] if (pitch > 0) == (bar < 8) else chart[2]
			var next: int = row[i + 2] if i + 2 < row.size() else 16
			var gate := 74 if next - row[i] == 1 else (148 if pitch > 0 else 106)
			_stamp(lead, slot * (start + row[i]), voice, absi(pitch), gate)
	var frames := slot * 16 * FORM.size()
	_rest_to(bass, frames)
	_rest_to(lead, frames)
	return [bass, lead]


func _arrange(song: Dictionary, pace: int) -> Array[PackedByteArray]:
	var bass := PackedByteArray()
	var lead := PackedByteArray()
	var groove: Array = song.get("groove", [0, 3, 8, 11])
	var root: int = song.get("tonic", 62) - 24
	var notes: Array = song.notes
	var length := 0
	for gap: int in song.rhythm:
		length += 2 * gap
	# Round absolute sixteenth positions, never an already rounded beat.
	# Moving the attacks at 75% leaves the instruments in tune with live taps.
	var slot: float = RATE * song.beat * 100.0 / (4 * 60 * pace)
	for section in 4:
		var start := section * length
		for bar in range(0, length, 16):
			var walk: Array = WALKS[(section + (bar >> 4)) % WALKS.size()]
			for j in groove.size():
				var at: int = bar + groove[j]
				if at >= length or (section == 2 and j > 1):
					break
				var low := j % 2 == 0
				var chop := WOOD if section == 1 else BANJO
				_stamp(bass, roundi(slot * (start + at)), TUBA if low else chop,
					root + walk[j], 135 if low else 75)
		# Statement, swapped roles with a late answer, a break for the bass,
		# then back to the tune with a short pickup in the long rests.
		var cursor := 0
		for i in notes.size():
			var at := cursor
			cursor += 2 * int(song.rhythm[i])
			if section == 2 and (at < 16 or i % 2 == 0):
				continue
			var call := (i < (notes.size() + 1) / 2) != (section == 1)
			var voice: int = song.get("lead", HORN) if call else song.get("reply", BANJO)
			var pitch: int = notes[notes.size() - i - 1] if section == 2 else notes[i]
			if section == 1 and i == notes.size() - 1:
				at += 1
			_stamp(lead, roundi(slot * (start + at)), voice, pitch,
				184 if cursor - at > 4 else (148 if call else 106))
			if section == 3 and cursor - at >= 6 and i < notes.size() - 1:
				_stamp(lead, roundi(slot * (start + cursor - 2)), BANJO, notes[i + 1], 75)
	var frames := roundi(slot * length * 4)
	_rest_to(bass, frames)
	_rest_to(lead, frames)
	return [bass, lead]


func _stamp(pcm: PackedByteArray, at: int, voice: int, pitch: int, ms: int) -> void:
	var key := Vector3i(voice, pitch, ms)
	if not _notes.has(key):
		if _notes.size() >= MAX_NOTES:
			_notes.erase(_notes.keys()[0])
		var scoop := 3 if voice in [TUBA, HORN, RUBBER] else 0
		_notes[key] = _note(voice, pitch - scoop, pitch, ms, 0.70 if ms < 110 else 0.86, 5.0)
	_rest_to(pcm, at)
	pcm.append_array(_notes[key])


static func clip(id: String) -> AudioStreamWAV:
	return wav(_gesture(id), false)


static func rehearse() -> Dictionary:
	var parts := {}
	for id: String in EFFECTS.keys() + CUES.keys():
		parts[id] = _gesture(id)
	return parts


static func _gesture(id: String) -> PackedByteArray:
	var pcm := PackedByteArray()
	var line: Array = CUES[id] if CUES.has(id) else EFFECTS[id]
	for n: Array in line:
		_rest_to(pcm, roundi(n[0] * RATE / 1000.0))
		pcm.append_array(_note(n[1], n[2], n[3], n[4], n[5]))
	return pcm


static func _rest_to(pcm: PackedByteArray, frame: int) -> void:
	var gap := frame * 2 - pcm.size()
	assert(gap >= 0, "An attack would cut off the previous release")
	if gap > 0:
		var silence := PackedByteArray()
		silence.resize(gap)
		silence.fill(0)
		pcm.append_array(silence)


static func _note(voice: int, start: int, end: int, ms: int, level: float, speed := 1.0) -> PackedByteArray:
	var color: Array = COLORS[voice]
	var second: float = color[0]
	var ratio: float = color[1]
	var upper: float = color[2]
	var air: float = color[3]
	var decay: float = color[4]
	var wobble: float = color[5]
	var count := roundi(ms * RATE / 1000.0)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var target := TAU * 440.0 * pow(2.0, (end - 69) / 12.0) / RATE
	var bend := TAU * 440.0 * pow(2.0, (start - 69) / 12.0) / RATE - target
	var phase := 0.0
	var seed := 1349 + start
	for i in count:
		var t := float(i) / count
		var sweep := maxf(0.0, 1.0 - t * speed)
		phase += target + bend * sweep * sweep
		var p := phase + wobble * t * sin(TAU * 14.0 * i / RATE)
		seed = (seed * 25173 + 13849) & 65535
		var wave := sin(p) + second * sin(2.0 * p) + upper * sin(ratio * p) \
			+ air * (seed / 32768.0 - 1.0)
		var edge := minf(1.0, minf(i / (0.003 * RATE), (count - 1 - i) / (0.012 * RATE)))
		pcm.encode_s16(i * 2, roundi(3100.0 * level * wave * edge * exp(-decay * t)))
	return pcm


static func wav(pcm: PackedByteArray, repeat: bool) -> AudioStreamWAV:
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = RATE
	wave.data = pcm
	if repeat:
		wave.loop_end = pcm.size() >> 1
		wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return wave
