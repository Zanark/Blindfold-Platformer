extends SceneTree

const PowerDeck = preload("res://campaign/PowerDeck.gd")
const Duet = preload("res://simulation/Duet.gd")
const RELEASE := [{"kind": "dispatch", "mode": "release"}]

var _failures := 0


func _initialize() -> void:
	_drafts()
	_charges()
	for level in 4:
		_timing(level)
	_touching_notes()
	print("Powers %s: %d failures." % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(int(_failures > 0))


func _drafts() -> void:
	for mode: String in PowerDeck.Difficulty.MODES:
		_rank_path(mode)


func _rank_path(mode: String) -> void:
	var openings := {}
	var allowed := ["net", "breath", "scout", "beat", "patch", "spare"] if mode == PowerDeck.Difficulty.NORMAL \
		else (["breath", "scout", "beat", "patch"] if mode == PowerDeck.Difficulty.HARD else ["breath", "scout", "beat"])
	for roll in 12:
		var deck := PowerDeck.new(roll, mode)
		var replay := PowerDeck.new(roll, mode)
		var earned := {}
		for id: String in allowed:
			earned[id] = 0
		_check(deck.draft(0).is_empty() and not deck.pick(1, 0) and deck.summary().is_empty(),
			"new run received an unearned power")
		var choices := earned.size() * PowerDeck.MAX_RANK
		for cleared in range(1, choices + 1):
			var cards := deck.draft(cleared)
			var expected := replay.draft(cleared)
			if not _check(cards == expected and cards.size() == mini(3, earned.size() - earned.values().count(3)),
					"wrong offer for %s, seed %d, clear %d" % [mode, roll, cleared]):
				return
			if cleared == 1:
				openings[hash(cards)] = true
			var seen := {}
			for card in cards:
				if not _check(earned.has(card.id) and not seen.has(card.id) and card.rank == earned[card.id] + 1
						and card.rank <= 3, "duplicate, unknown or ineligible card"):
					return
				seen[card.id] = true
				_check(not card.name.is_empty() and card.description.length() in range(1, 40),
					"missing name or bad card length for " + card.id)

			var index := (roll + cleared) % cards.size()
			var id: String = expected[index].id
			cards[index].id = "fake"
			cards[index].rank = 99
			cards.clear()
			_check(not deck.pick(cleared, -1) and not deck.pick(cleared, expected.size())
				and not deck.pick(cleared + 1, index) and deck.draft(cleared + 1).is_empty()
				and deck.draft(cleared) == expected, "invalid input changed a pending draft")
			earned[id] += 1
			_check(deck.pick(cleared, index) and replay.pick(cleared, index)
				and deck.rank(id) == earned[id] and deck.rank("fake") == 0, "wrong card granted")
			_check(not deck.pick(cleared, index) and deck.draft(cleared).is_empty()
				and deck.draft(cleared - 1).is_empty(), "replayed a spent choice")
		_check(deck.draft(choices + 1).is_empty() and deck.draft(100).is_empty() and not deck.pick(100, 0),
			"maxed deck still requires a choice")
		var summary := deck.summary()
		for id: String in earned:
			_check(deck.rank(id) == 3 and id.capitalize() + "3" in summary and summary.length() <= 44,
				"missing rank or oversized pause summary")
	_check(openings.size() > 1, "seed did not affect the draft")


func _charges() -> void:
	var deck := PowerDeck.new(64)
	deck.begin_room()
	_check(not deck.absorb(), "shield before Safety Net")
	for i in 7:
		_check(not deck.bank_duet(), "healed before Patch Kit")
	for cleared in range(1, deck.eligible().size() * PowerDeck.MAX_RANK + 1):
		var cards := deck.draft(cleared)
		if not _check(deck.pick(cleared, 0), "could not exercise every rank"):
			return
		var card := cards[0]
		if card.id == "net":
			for room in 3:
				deck.begin_room()
				_check(deck.shields == card.rank, "room did not refresh shields to rank")
				if room == 0:
					continue # A clean room must not stockpile shields.
				for fall in card.rank:
					_check(deck.absorb() and deck.shields == card.rank - fall - 1, "shield count drifted")
				_check(not deck.absorb() and deck.shields == 0, "extra free fall")
		if card.id == "patch":
			var interval: int = [5, 4, 3][card.rank - 1]
			# Leave one duet towards the next heal before upgrading.
			var start := 1 if card.rank == 1 else 2
			for count in range(start, 2 * interval + 2):
				if count == 3:
					deck.begin_room()
				_check(deck.bank_duet() == (count % interval == 0), "wrong Patch Kit cadence")


func _timing(level: int) -> void:
	# On the slowest beat a release observed at tick 1 moves the first target to 64.
	var song := {"beat": 32, "rhythm": [2], "notes": [60]}
	var state := {"tick": 1, "local_tick": 1}
	var width := 9 + level
	var finish := 64 + width + 1
	var short := Duet.new(song, level)
	short.advance(state, RELEASE, finish - 1)
	_check(short.targets.is_empty(), "scheduled a late edge on the exit tick")
	for offset: int in [-width - 1, -width, -4, 3, width, width + 1]:
		var phrase := Duet.new(song) if level == 0 else Duet.new(song, level)
		phrase.advance(state, RELEASE, finish)
		_check(phrase.snapshot(1, false).get("window") == width, "visor window disagrees with Beat Pad")
		var now := 64 + offset
		phrase.advance({"tick": now}, [], finish)
		if offset > width:
			_check(phrase.snapshot(now, false).is_empty(), "expired cue still visible")
		var note := phrase.tap(now)
		if absi(offset) > width:
			_check(note.is_empty() and not phrase.complete(), "out-of-window tap scored")
			continue
		_check(note.get("ending", false) and note.precise == (absi(offset) <= 3) and phrase.bars == 0,
			"Beat Pad changed precision, rejected a valid tap or credited before landing")
		phrase.advance({"tick": finish}, [{"kind": "lift"}, {"kind": "clear"}], finish)
		_check(phrase.bars == 1, "safe phrase must bank once")


func _touching_notes() -> void:
	var phrase := Duet.new({"beat": 24, "rhythm": [2], "notes": [60, 62]}, 3)
	phrase.advance({"tick": 1, "local_tick": 1}, RELEASE, 85)
	_check(phrase.tap(60).get("pitch") == 60 and phrase.tap(60).is_empty() and not phrase.complete()
		and phrase.tap(72).get("ending", false), "shared window edge must not play two notes")


func _check(ok: bool, reason: String) -> bool:
	if not ok:
		_failures += 1
		printerr(reason)
	return ok
