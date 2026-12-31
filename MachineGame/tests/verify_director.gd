extends SceneTree

const Director = preload("res://campaign/Director.gd")
const Route = preload("res://campaign/Route.gd")
const Rehearsal = preload("res://simulation/Rehearsal.gd")
const Attempt = preload("res://simulation/Attempt.gd")

var _failures := 0
var _rejected := 0
var _short_replies := 0
var _shortest := Rehearsal.LIMIT
var _motor := Rehearsal.LIMIT
var _phone_waits: Array[int] = []
var _rooms := 0
var _landings := 0
var _jumps := 0
var _doors := 0
var _holds := 0
var _variants := {}
var _links := {}
var _omissions := 0
var _max_cost := 0
var _slowest := ""


class ClosedHarbor extends Director:
	var open_at := Director.MIX_TRIES - 1

	func _isolated() -> Dictionary:
		var isolated := super._isolated()
		if _variant < open_at:
			# Put the exit beyond all physical floors to force the search boundary.
			isolated.floors[0].exit = 1000
		return isolated


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var sample := "--sample" in args
	var rounds := 4 if "--stress" in args else 1
	_reject_bad_input()
	_reply_boundary()
	for phone in [false, true]:
		for i in (3 if sample else 30):
			for run in rounds:
				_audit(i + 1, phone, false, 765 + run * 1037 + i)
		var shapes := {}
		var phases := {}
		for number in [1, 2, 4, 10, 13, 17, 20, 23, 28, 30, 31, 32, 33, 34, 35, 36, 63, 66, 777, 10001]:
			for run in rounds:
				var source := _audit(number, phone, true, 784 + 91 * run)
				if source.is_empty():
					continue
				var key := hash([source.room.floors[0].gap, source.room.floors[0].crane, source.room.pitch])
				_check(not shapes.has(key), "repeated generated geometry at " + str(number))
				shapes[key] = true
				if number >= 31 and number <= 36 and run == 0:
					phases[source.room.act] = true
		_check(phases.size() == 6, "the second lap lost a phase")
		_retry(phone)
	_check(_doors > 0 and _holds > _rooms and _jumps >= _rooms, "missing stunts or recovery beats")
	for link in ["ladder", "lift", "pulley", "belt", "tram"]:
		_check(_links.get(link, 0) > 0, "no verified ride on " + link)
	print("Transfers: ", _links)
	print("Second beams withheld: %d falls before leaving the row." % _omissions)
	if not sample and not _phone_waits.is_empty():
		_phone_waits.sort()
		var size := _phone_waits.size()
		var wait := (_phone_waits[(size - 1) / 2] + _phone_waits[size / 2]) / 2.0
		_check(wait < 270, "phone story waits regressed to %.2f seconds" % (wait / 60.0))
		print("Phone story release to next hook or finish: %.2f s median." % (wait / 60.0))
	print("Minimum motor/reply: %d/%d ticks. Short replies rejected: %d."
		% [_motor, _shortest, _short_replies])
	print("Director: %d admitted, %d rescues, %d jumps, %d doors, %d waits, %d rejected takes, variants %s."
		% [_rooms, _landings, _jumps, _doors, _holds, _rejected, _variants])
	print("Slowest full rehearsal: %s (%d ms). %d failures." % [_slowest, _max_cost, _failures])
	quit(int(_failures > 0))


func _reject_bad_input() -> void:
	var r := Route.room(0, false)
	for path in [[], [[0, "GO"]], [[0, Vector2.INF], [31, "RELEASE"]],
			[[0, Vector2(180, 71)], [0, "RELEASE"]], [[0, Vector2(111, 34)], [5, "RELEASE"]]]:
		var replay := Rehearsal.new(r, [path])
		replay.advance(2000)
		_check(replay.done and not replay.passed, "broken inputs were certified")
	var broken := Route.room(0, false)
	broken.floors[0].gap = Vector2(75, 242)
	var reject := Director.new(1, false, true, 1, 12, {"room": broken, "inputs": Route.witness(0, false)})
	reject.advance(0)
	_check(reject.finished and reject.room.is_empty() and reject.inputs.is_empty(), "unproved layout escaped")
	var late := ClosedHarbor.new(31, true, true, 784, 815)
	late.advance(0)
	_check(not late.room.is_empty() and late.summary.variant == Director.MIX_TRIES - 1,
		"the last candidate must earn a linked clear")
	var closed := ClosedHarbor.new(31, true, true, 784, 815)
	closed.open_at = Director.MIX_TRIES
	closed.advance(0)
	_check(closed.finished and closed.room.is_empty() and closed.inputs.is_empty()
		and closed.rejected == Director.MIX_TRIES * Director.Dance.TAKES, "failed search did not close safely")


func _reply_boundary() -> void:
	# A short walk is physically legal, but the director shouldn't select it.
	# The last take restores the original start, exactly 73 or 74 ticks to spare.
	for first in [140, 141]:
		var layout := Route.room(27, false)
		layout.floors = [{"id": layout.id, "zone": layout.zone, "start": Vector2(90, 128),
			"exit": 141, "gap": Vector2(116, 138), "crane": {"x": 150, "width": 32, "cable": 56},
			"moves": [[first, "RIGHT", 1.5]]}]
		var traces := [[[0, Vector2(127, 56)], [100, "RELEASE"]]]
		var director := Director.new(28, false, false, 1, 2, {"room": layout, "inputs": traces})
		director.advance(0)
		if first == 140:
			_check(director.room.is_empty() and director.short_replies == Director.Dance.TAKES,
				"a 73-tick demonstration got through")
			continue
		if not _check(not director.room.is_empty() and director.room.floors[0].finish_tick == 174,
				"the 74-tick boundary did not qualify"):
			continue
		# The live walker must still accept a later release, even with no music.
		var room := director.room.duplicate(true)
		room.floors[0].erase("finish_tick")
		traces[0][-1][0] = 101
		var later := Rehearsal.new(room, traces)
		later.advance(Rehearsal.LIMIT)
		_check(later.passed and later.ticks == 174, "musical horizon became a solution whitelist")


func _audit(number: int, phone: bool, endless: bool, seed_value: int) -> Dictionary:
	var label := "%s %s #%d seed %d" % ["mix" if endless else "story", "tall" if phone else "wide", number, seed_value]
	var start := Time.get_ticks_msec()
	var director := Director.new(number, phone, endless, seed_value, seed_value + number)
	_check(director.room.is_empty() and director.inputs.is_empty(), label + ": early result")
	director.advance(0)
	var took := Time.get_ticks_msec() - start
	if took > _max_cost:
		_max_cost = took
		_slowest = label
	if not _check(director.finished and not director.room.is_empty(),
			label + ": no safe result after %d takes: %s" % [director.tries, director.last_rejection]):
		return {}
	var room := director.room
	var count: int = room.floors.size()
	_check(room.get("paired", false) == phone and count == (16 if phone else 8),
		label + ": eight full rows required")
	var id := Route.IDS[(number - 1) % 30]
	_check(room.id == id and room.zone == Route.STORY[id][0] and count >= 2, label + ": wrong story part")
	var variant: int = director.summary.variant
	_variants[variant] = _variants.get(variant, 0) + 1
	_rooms += 1
	_jumps += director.summary.jumps
	_doors += director.summary.doors
	_landings += count
	_rejected += director.rejected
	_short_replies += director.short_replies
	_check(room.get("trick", "").length() in range(1, 47) and not room.has("inputs")
		and room.has("act") and room.act.is_empty() != endless, label + ": incorrect room handoff")
	_mechanics(room, number, endless, label)
	_check(director.summary.jumps > 0, label + ": no surprise jump")
	for i in count:
		var landing: Dictionary = room.floors[i]
		_check(not landing.has("inputs"), label + ": trace leaked into gameplay")
		var release: int = director.inputs[i][-1][0]
		var tail: int = landing.get("finish_tick", 0) - release
		_check(landing.get("finish_tick") is int and tail >= (77 if endless else 74), label + ": no room for a reply")
		_shortest = mini(_shortest, tail)
		_motor = mini(_motor, release)
		if phone and not endless:
			_phone_waits.append(tail + (Attempt.Path.duration(room, i) if i + 1 < count else 0))
		for j in landing.moves.size():
			if landing.moves[j][1] == "WAIT":
				_check(landing.moves[j+1][0] - landing.moves[j][0] >= 20, label + ": no breathing room")
				_holds += 1
		if phone and i:
			var delta := Attempt.Path.offset(room, i) - Attempt.Path.offset(room, i - 1)
			if i % 2 == 1:
				_check(delta.y == 0 and absi(delta.x) > 180 and landing.start.y == 128 \
					and signf(landing.exit - landing.start.x) == signi(delta.x), label + ": not a new horizontal bay")
			else:
				_check(delta.x == 0 and delta.y == room.pitch and room.floors[i-1].exit == landing.start.x,
					label + ": disconnected shaft")
	# Use a new model, not the one that admitted the candidate.
	var test := Attempt.new(room)
	var cues := 0
	var contacts := 0
	var row_contacts := 0
	var complete := false
	var promised := {}
	var rest := 0
	var longest_rest := 0
	for frame in count * (Rehearsal.LIMIT + Attempt.RIDE_TICKS):
		var commands := []
		if not test.in_transit():
			for row: Array in director.inputs[test.station()]:
				if row[0] == test.local_tick():
					commands.append(row[1])
		var before := test.snapshot()
		if phone and before.riding:
			_check(before.support == before.vehicle and (before.vehicle == "belt") == (before.floor_index % 2 == 0),
				label + ": wrong support during transfer")
			if before.vehicle == "belt":
				_check(before.travel_y == (before.floor_index >> 1) * room.pitch, label + ": premature lift")
		rest = rest + 1 if before.waiting and before.grounded else 0
		longest_rest = maxi(longest_rest, rest)
		for event: Dictionary in test.step(commands):
			if event.kind in ["lift", "clear"]:
				var landing: Dictionary = room.floors[event.station]
				_check(test.local_tick() == landing.get("finish_tick"),
					label + ": local exit differs from isolated walk")
				_check(absf(event.foot.x - before.foot.x) <= absf(landing.moves.back()[2]) + 0.01,
					label + ": skipped the return to the exit")
			if event.kind == "foot":
				contacts += 1
				row_contacts += 1
			elif event.kind == "lift":
				_links[event.vehicle] = _links.get(event.vehicle, 0) + 1
				if phone:
					var along: bool = event.vehicle == "belt"
					_check(row_contacts == (1 if along else 2), label + ": skipped a supporting beam")
					if not along:
						row_contacts = 0
				promised = before.next_cue
			elif event.kind == "move":
				_check(before.cue.action == event.action and before.cue.remaining == 1,
					label + ": the dancing feet disagreed with the visor")
				if not promised.is_empty():
					_check(promised.action == event.action and promised.impulse == before.cue.impulse
						and (event.action == "WAIT" or promised.direction == event.direction),
						label + ": THEN changed after being shown")
				promised = before.next_cue
				if event.action == "JUMP":
					cues += 1
					var after := test.snapshot()
					_check(event.launched and not before.takeoff.is_empty()
						and before.cue.direction == event.direction and before.cue.impulse == before.takeoff.impulse
						and is_equal_approx(after.vertical, -before.cue.impulse + Rehearsal.Rig.GRAVITY / 60.0),
						label + ": false jump direction or strength")
			elif event.kind == "clear":
				_check(row_contacts == 2 if phone else row_contacts >= 2, label + ": early final exit")
				complete = true
		if complete:
			_check(frame+1 == director.summary.ticks, label + ": changed simulation time")
			break
	_check(complete and cues == director.summary.jumps and contacts == count, label + ": proof not reproducible")
	_check(longest_rest >= 20, label + ": no grounded recovery beat")
	if phone and (seed_value == 764 + number or seed_value == 784):
		_skip_second(director, label)
	return director.blueprint


func _skip_second(director: Director, label: String) -> void:
	# Walk to every second hook, let the runner go without a bridge, then
	# rewind just that bay. A lift or final exit must never replace this fall.
	var room := director.room
	var sim := Attempt.new(room)
	var missed := {}
	for tick in room.floors.size() * (2 * Rehearsal.LIMIT + Attempt.RIDE_TICKS):
		var station := sim.station()
		var omit := station % 2 == 1 and not missed.has(station)
		var commands := []
		if not sim.in_transit() and not omit:
			for row: Array in director.inputs[station]:
				if row[0] == sim.local_tick():
					commands.append(row[1])
		for event: Dictionary in sim.step(commands):
			if event.kind == "miss":
				var state := sim.snapshot()
				if not _check(omit and state.foot.y > state.death_y and sim.retry_here(),
						label + ": unexpected second-bridge fall"):
					return
				missed[station] = true
				_omissions += 1
			elif event.kind in ["lift", "clear"] and omit:
				_check(false, label + ": crossed without the second bridge")
				return
			elif event.kind == "clear":
				_check(missed.size() * 2 == room.floors.size(), label + ": some rows were not tested")
				return
	_check(false, label + ": timeout after a second-bridge retry")


func _mechanics(room: Dictionary, number: int, endless: bool, label: String) -> void:
	var first: Dictionary = room.floors[0]
	if not endless:
		if number in [25, 28]:
			_check(absf(first.draft) >= 40 and room.floors.any(
				func(part: Dictionary): return part.get("draft", 0) * first.draft < 0),
				label + ": no opposing gusts")
		if number == 30:
			for part: Dictionary in room.floors:
				_check(not part.has("draft") and not part.has("leap") and not part.has("gate")
					and part.crane.width >= 56, label + ": unexpected homecoming trap")
		return
	if number % 6 == 0:
		_check(room.act == Director.Rhythm.EASY and room.floors.size() == (16 if room.get("paired", false) else 8)
			and first.crane.width - (first.gap.y - first.gap.x) >= 30,
			label + ": no broad recovery bridge")
		for part: Dictionary in room.floors:
			_check(not part.has("draft") and not part.has("hatch") and not part.has("stop"),
				label + ": no break after the gusts")
	match room.act:
		Director.Rhythm.GAPS:
			_check(first.has("leap"), label + ": second opening missing")
		Director.Rhythm.PLATES:
			_check(first.has("tray") and first.has("plate") and first.has("gate"), label + ": no switches")
		Director.Rhythm.TURN:
			_check(first.moves.any(func(move: Array): return move[2] * (first.exit - first.start.x) < 0),
				label + ": no return trip")
		Director.Rhythm.HIGH:
			_check(first.shelves.size() >= 2 and first.gap.y - first.gap.x > first.crane.width,
				label + ": high gap accepts a flat bridge")
		Director.Rhythm.GUSTS:
			for i in range(1, room.floors.size()):
				_check(room.floors[i-1].draft * room.floors[i].draft < 0, label + ": no wind reversal")


func _site(room: Dictionary) -> Dictionary:
	var geometry := room.duplicate(true)
	for part: Dictionary in geometry.floors:
		part.erase("moves")
		part.erase("finish_tick")
		if part.has("gate"):
			part.gate.erase("start")
			part.gate.erase("finish")
	return geometry


func _retry(phone: bool) -> void:
	var first := Director.new(1, phone, false, 777, 888)
	first.advance(1)
	_check(not first.finished and first.room.is_empty(), "one budget slice should not publish")
	first.advance(0)
	if first.room.is_empty():
		_check(false, "bad first room")
		return
	var targets := {}
	var steps := {}
	var openings := {}
	for i in 12:
		var next := Director.new(1, phone, false, 777, 889 + i, first.blueprint, first.room)
		next.advance(0)
		if not _check(not next.room.is_empty(), "retry failed: " + next.last_rejection):
			continue
		_check(_site(next.room) == _site(first.room), "retry moved the gate or terrain")
		for station in next.room.floors.size():
			_check(next.room.floors[station].moves != first.room.floors[station].moves,
				"retry repeated Milo's moves at hook %d" % station)
		var start: Dictionary = next.room.floors[0]
		_check(start.gap == first.room.floors[0].gap and start.has("leap") \
			and start.get("leap") == first.room.floors[0].get("leap"),
			"retry moved the holes")
		targets[next.inputs[0][0][1].x] = true
		steps[hash(start.moves)] = true
		var visible := []
		for move: Array in start.moves:
			visible.append([move[1], signf(move[2])])
		openings[hash(visible)] = true
	_check(targets.size() == 2 and steps.size() >= 10 and openings.size() >= 2,
		"same holes should change the visible movements and bridge choice: %s" % targets)
	var replay := Director.new(1, phone, false, 777, 888)
	replay.advance(0)
	_check(replay.room == first.room and replay.inputs == first.inputs, "seed replay changed")
	var mix := Director.new(31, phone, true, 784, 815)
	mix.advance(0)
	var repeat := Director.new(31, phone, true, 784, 815)
	repeat.advance(0)
	var retry := Director.new(31, phone, true, 784, 816, mix.blueprint, mix.room)
	retry.advance(0)
	_check(not mix.room.is_empty() and mix.room == repeat.room and mix.inputs == repeat.inputs
		and not retry.room.is_empty() and retry.blueprint == mix.blueprint and retry.room != mix.room
		and _site(retry.room) == _site(mix.room),
		"an endless replay must reproduce both rolls; a retry must keep the site")


func _check(ok: bool, reason: String) -> bool:
	if not ok:
		_failures += 1
		if _failures < 25:
			printerr(reason)
	return ok
