extends RefCounted

const Voice = preload("res://audio/ComedyScore.gd")

enum { SKIP, STRUT, MARCH, RATCHET, SWELL, HICCUP, CLAVE, SHUFFLE, MIRROR }
# Bass and offbeat chops, in sixteenths within a bar.
const GROOVES := [
	[0, 3, 8, 11], [0, 5, 8, 14], [0, 4, 8, 12], [0, 2, 7, 10, 14],
	[0, 5, 10, 12], [0, 2, 6, 8, 11, 14], [0, 3, 6, 10, 12],
	[0, 4, 7, 11, 14], [0, 6, 9, 14],
]

# Title, ticks per quarter, tonic, call, reply, groove, hook, gaps in eighths.
# Each hook fills two or three bars. Kai can enter anywhere in Milo's tune:
# both lines draw from the same major pentatonic, even over a change of bass.
const SONGS := [
	# Bedroom to bridge. The first little run comes back at the other door.
	["Rug Skips", 28, 62, Voice.HORN, Voice.BANJO, SKIP,
		[66, 69, 71, 69, 66, 64, 62], [2, 2, 2, 2, 3, 2, 3]],
	["Sideways", 26, 67, Voice.BANJO, Voice.PIPE, STRUT,
		[74, 71, 67, 69, 71, 74], [3, 3, 2, 2, 2, 4]],
	["Copycat", 30, 62, Voice.RUBBER, Voice.HORN, MIRROR,
		[62, 66, 69, 74, 78, 81, 78, 74], [2, 2, 4, 2, 2, 4, 4, 4]],

	# Yard: a stiff march, a reversal, a high reply and the long arm swinging.
	["Hard Hats", 26, 60, Voice.WOOD, Voice.HORN, MARCH,
		[72, 72, 67, 64, 67, 60], [2, 2, 4, 2, 4, 2]],
	["U Turn", 24, 65, Voice.BANJO, Voice.TUBA, RATCHET,
		[65, 69, 72, 74, 72, 69, 65], [2, 2, 2, 4, 2, 2, 2]],
	["Up a Peg", 28, 62, Voice.WOOD, Voice.WHISTLE, HICCUP,
		[62, 69, 66, 71, 69, 74, 78, 76, 74], [2, 4, 2, 4, 2, 2, 2, 2, 4]],
	["Big Swing", 30, 67, Voice.HORN, Voice.WOOD, SHUFFLE,
		[67, 76, 74, 71, 67], [4, 3, 2, 3, 4]],

	# The pipe first answers by itself; a third tap changes the conversation.
	["Slosh", 32, 65, Voice.PIPE, Voice.RUBBER, SWELL,
		[77, 74, 72, 69, 72, 65], [4, 2, 2, 3, 3, 2]],
	["Tin Talk", 28, 62, Voice.GLASS, Voice.PIPE, RATCHET,
		[69, 62, 69, 62, 64, 66, 74], [2, 3, 2, 3, 2, 2, 2]],
	["Glug Glug", 26, 67, Voice.PIPE, Voice.GLASS, HICCUP,
		[67, 74, 67, 74, 71, 76, 71, 76, 79, 74], [2, 3, 2, 3, 2, 3, 2, 3, 2, 2]],
	["One More", 30, 62, Voice.BANJO, Voice.HORN, STRUT,
		[62, 69, 71, 69, 74], [3, 4, 2, 3, 4]],
	["Tin Solo", 24, 60, Voice.WOOD, Voice.BANJO, CLAVE,
		[67, 67, 72, 67, 67, 76, 74, 72, 69], [2, 2, 3, 2, 2, 3, 3, 3, 4]],

	# Pump house: two puffs, a drip, then an altogether too dry pair of socks.
	["Hic Cup", 26, 69, Voice.TUBA, Voice.WHISTLE, HICCUP,
		[61, 64, 61, 64, 69, 73], [2, 4, 2, 3, 2, 3]],
	["Wet Cuff", 28, 65, Voice.RUBBER, Voice.PIPE, SWELL,
		[74, 72, 69, 74, 72, 69, 67, 65], [3, 2, 4, 3, 2, 4, 2, 4]],
	["Tiptoes", 30, 60, Voice.BANJO, Voice.WOOD, SKIP,
		[64, 67, 64, 60, 62, 64, 72], [2, 2, 3, 2, 2, 3, 2]],
	["Sun Pop", 24, 67, Voice.HORN, Voice.WHISTLE, CLAVE,
		[62, 67, 69, 71, 74, 76, 74, 79, 76, 74], [2, 2, 2, 3, 3, 2, 2, 2, 2, 4]],

	# Front steps and the stubborn ferry. A little whistle gets a big answer.
	["Doorstep", 28, 62, Voice.BANJO, Voice.RUBBER, MARCH,
		[62, 64, 66, 64, 66, 69, 74], [2, 2, 3, 2, 3, 2, 2]],
	["Toot Toot", 32, 67, Voice.WHISTLE, Voice.TUBA, STRUT,
		[74, 74, 79, 62, 62, 67], [2, 3, 4, 2, 2, 3]],
	["Not Yet", 26, 69, Voice.TUBA, Voice.HORN, SHUFFLE,
		[64, 69, 73, 76, 73, 76, 73, 71, 64], [2, 2, 2, 4, 2, 4, 2, 3, 3]],

	# One stall calls across the next; only one knee dances back.
	["Bell Cart", 24, 62, Voice.GLASS, Voice.BANJO, CLAVE,
		[74, 78, 81, 76, 74, 69], [3, 3, 2, 3, 3, 2]],
	["One Knee", 26, 60, Voice.WOOD, Voice.RUBBER, RATCHET,
		[72, 67, 72, 67, 72, 69, 67, 64, 60], [3, 2, 3, 2, 3, 2, 2, 3, 4]],
	["Canopy", 28, 65, Voice.PIPE, Voice.BANJO, SHUFFLE,
		[69, 74, 72, 65, 67, 72], [3, 2, 3, 4, 2, 2]],

	# Two sets of shoes, one slippery gutter.
	["Long Legs", 24, 69, Voice.BANJO, Voice.WHISTLE, MIRROR,
		[64, 76, 73, 61, 64, 76, 78, 76], [2, 4, 2, 4, 3, 3, 2, 4]],
	["Tap Dance", 26, 62, Voice.WOOD, Voice.GLASS, SKIP,
		[69, 74, 78, 76, 74, 66, 69], [2, 4, 2, 2, 2, 2, 2]],
	["Rain Keys", 24, 67, Voice.GLASS, Voice.RUBBER, RATCHET,
		[79, 74, 76, 71, 74, 69, 71, 67, 69, 74], [3, 2, 2, 2, 3, 2, 2, 3, 2, 3]],
	["Lamp Lit", 30, 65, Voice.HORN, Voice.PIPE, SWELL,
		[65, 72, 69, 74, 77], [4, 2, 3, 3, 4]],

	# The reflections separate, then the opening run finally lands upstairs.
	["Six of Me", 28, 60, Voice.GLASS, Voice.WOOD, MIRROR,
		[60, 67, 64, 76, 79, 72], [2, 2, 4, 3, 2, 3]],
	["Pane Game", 26, 62, Voice.PIPE, Voice.WOOD, STRUT,
		[62, 69, 74, 81, 78, 76, 74, 71, 74], [3, 3, 3, 3, 2, 2, 2, 2, 4]],
	["Almost", 32, 67, Voice.WHISTLE, Voice.BANJO, SKIP,
		[71, 69, 67, 74, 71, 69], [2, 2, 3, 4, 2, 3]],
	["Rug Duet", 28, 62, Voice.HORN, Voice.GLASS, STRUT,
		[66, 69, 71, 69, 62, 69, 71, 69, 74], [2, 2, 2, 4, 2, 4, 2, 2, 4]],
]


static func track(number: int, endless: bool, seed_value: int = 0) -> Dictionary:
	var index := maxi(1, number) - 1
	var row: Array = SONGS[index % SONGS.size()]
	var notes: Array = row[6].duplicate()
	var rhythm: Array = row[7].duplicate()
	var song := {
		"name": row[0], "beat": row[1], "tonic": row[2], "lead": row[3], "reply": row[4],
		"groove": GROOVES[row[5]], "notes": notes, "rhythm": rhythm,
	}
	if endless:
		# Cut up the phrase, not the scale. Keep its cadence, trade instruments
		# and move the rests without changing the number of bars.
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([seed_value, index])
		var cut := rng.randi_range(1, notes.size() - 2)
		var step := rng.randi_range(1, rhythm.size() - 1)
		for i in notes.size() - 1:
			notes[i] = row[6][(i + cut) % (notes.size() - 1)]
		for i in rhythm.size():
			rhythm[i] = row[7][(i + step) % rhythm.size()]
		if rhythm == row[7]:
			rhythm.push_back(rhythm.pop_front())
		song.lead = row[4]
		song.reply = row[3]
		song.beat = 24 + ((row[1] - 24) / 2 + rng.randi_range(1, 4)) % 5 * 2
		# Deal all eight other grooves before repeating one for this room.
		var lap := index / SONGS.size()
		var shift := 1 + (hash([seed_value, row[0]]) + 3 * lap) % (GROOVES.size() - 1)
		var groove: int = (row[5] + shift) % GROOVES.size()
		song.groove = GROOVES[groove]
		song.name += " Mix"
	return song
