extends RefCounted

const Rig = preload("res://simulation/TowerRig.gd")
const Flight = preload("res://simulation/Flight.gd")
const Rhythm = preload("res://campaign/RoomRhythm.gd")
const TAKES := 7
const MIN_REST := 20
const MAX_PACE := 1.55

var _rng := RandomNumberGenerator.new()
var _time := 0
var _moves: Array = []


func _init(roll: int) -> void:
	_rng.seed = roll


# A long, otherwise empty runway has space for two plausible bridges. Both
# openings stay put on a retry. Which one he jumps is a separate roll.
static func twin(landing: Dictionary) -> Vector2:
	if landing.moves.size() != 1 or landing.moves[0][1] not in ["LEFT", "RIGHT"]:
		return Vector2.ZERO
	for key in ["leap", "tray", "stop", "balcony", "shelves", "cuts", "hatch", "draft"]:
		if landing.has(key):
			return Vector2.ZERO
	var gap: Vector2 = landing.gap
	var width := int(landing.crane.width)
	var reach := Vector2(92, 215) if landing.crane.has("rise") else Vector2(71, 245)
	var lo := minf(landing.start.x, landing.exit)
	var hi := maxf(landing.start.x, landing.exit)
	var first := 1 if hi - gap.y > gap.x - lo else -1
	for side: int in [first, -first]:
		var center := roundi((gap.x + gap.y) * 0.5) + side * maxi(50, width - 3)
		if center >= maxf(lo + 27, reach.x) and center <= minf(hi - 27, reach.y):
			return Vector2(center - 12, center + 12)
	return Vector2.ZERO


func arrange(source: Dictionary, inputs: Array, take: int, lead: int, margin: int,
		previous: Array = []) -> Dictionary:
	var landing := source.duplicate(true)
	var path := inputs.duplicate(true)
	var extra := twin(source) if lead == Rhythm.FORK else Vector2.ZERO
	if extra != Vector2.ZERO:
		landing.leap = extra
	# Site the gate before rolling either the stride or the choice of gap.
	var marker := _marker(landing)
	if lead == Rhythm.FORK and _can_switch(landing) and (extra != Vector2.ZERO or take < 4):
		_twist(landing, path, take)
	_time = 0
	_moves = []
	var original: Array = landing.moves
	var first := int(original[0][0])
	var opening := _opening(landing, lead, marker, margin, take, previous)
	var rest := _rng.randi_range(23, 30) + margin / 5
	if lead in [Rhythm.GATE, Rhythm.FORK]:
		rest += 14
	elif opening == Rhythm.FLOW:
		rest = 0
	var preserve := take == TAKES - 1 and extra == Vector2.ZERO
	var inserted := 0
	for i in original.size():
		var row: Array = original[i]
		var action: String = row[1]
		var speed := float(row[2])
		var steps := _length(landing, i)
		var last := i == original.size() - 1
		if action in ["LEFT", "RIGHT"]:
			if take < 4 and steps > 12:
				# Retiming the run must not move the next takeoff.
				var pace := absf(speed) * _rng.randf_range(0.99, 1.19)
				pace = clampf(pace, 1.18 if last else 0.87, MAX_PACE)
				if landing.has("tray"):
					var lead_in: float = landing.tray.x - landing.plate.x if speed > 0 \
						else landing.plate.y - landing.tray.y
					if lead_in > 0:
						pace = minf(pace, maxf(absf(speed), lead_in / (Flight.TRAY_TICKS + 1)))
				var ticks := maxi(8, roundi(absf(speed) * steps / pace))
				speed *= float(steps) / ticks
				steps = ticks
			if i == 0 and rest > 0:
				_approach(landing, lead, opening, marker, speed, steps, rest, first if preserve else 0)
				inserted = _time - steps
			else:
				_segment(action, speed, steps)
			continue
		var impulse := float(row[3]) if row.size() >= 4 else 157.0
		if action == "JUMP" and take < 3:
			impulse = clampf(impulse + _rng.randi_range(-9, 10), 95, 194)
		var flight := ceili(120 * impulse / Rig.GRAVITY) + 14 if action == "JUMP" else 36
		if last and take < 4 and absf(speed) < 1.18 and steps > flight + 15:
			_segment(action, speed, flight, impulse)
			_segment(_direction(speed), signf(speed) * 1.28, steps - flight)
		else:
			_segment(action, speed, steps, impulse)

	# Borrow the whole flourish, not just its rest, from the initial run-up.
	var start := maxi(1, first - inserted) if preserve else _start_tick(landing, path, margin)
	if not preserve and landing.get("hatch", 0) >= path.back()[0] - 8:
		# He crosses this cover *before* the drop, then doubles back.
		start = maxi(24, first - inserted)
	for move: Array in _moves:
		move[0] += start
	landing.moves = _moves
	if landing.has("gate"):
		landing.gate.start += start
		landing.gate.finish += start
	if extra != Vector2.ZERO:
		_steps(landing)
	return {"floor": landing, "inputs": path}


static func _steps(landing: Dictionary) -> void:
	# Break up a long approach with real raised treads. Leave the end of the
	# runway clear for either takeoff and for the overhang of a dropped beam.
	var facing := signi(landing.exit - roundi(landing.start.x))
	var edge := minf(landing.gap.x, landing.leap.x) if facing > 0 else maxf(landing.gap.y, landing.leap.y)
	var room := floori(absf(edge - landing.start.x)) - 30
	if room < 12:
		return
	var count := 3 if room >= 42 else 1
	var width := mini(22, room / count)
	var start := roundi(landing.start.x) + 8 * facing
	var end := start + facing * width * count
	landing.cuts = [Vector2(mini(start, end) + 3, maxi(start, end) - 3)]
	landing.shelves = []
	for i in count:
		var side := start + i * width * facing
		var x := mini(side, side + width * facing)
		var y := int(Rig.DECK) - (16 if i == 1 else 8)
		landing.shelves.append(Rect2(x, y, width, 8))
		if landing.has("gate") and x <= landing.gate.x and landing.gate.x < x + width:
			landing.gate.y = y


func _can_switch(landing: Dictionary) -> bool:
	if not landing.has("leap") or landing.has("balcony") or landing.has("tray") \
			or landing.has("stop") or landing.has("shelves") or landing.has("cuts"):
		return false
	var low := minf(landing.gap.x, landing.leap.x)
	var high := maxf(landing.gap.y, landing.leap.y)
	return minf(landing.start.x, landing.exit) + 12 < low and maxf(landing.start.x, landing.exit) - 12 > high \
		and landing.crane.width >= landing.leap.y - landing.leap.x + 4


func _twist(landing: Dictionary, path: Array, take: int) -> void:
	var direction := signf(landing.exit - landing.start.x)
	var swap := _rng.randi_range(0, 1) == 1 if take < 4 else take == 4
	var skipped: Vector2 = landing.gap if swap else landing.leap
	var covered: Vector2 = landing.leap if swap else landing.gap
	var target := roundf((covered.x + covered.y) * 0.5)
	var near_edge := skipped.x if direction > 0 else skipped.y
	var run_up := absf(near_edge - landing.start.x) - _rng.randi_range(5, 9)
	var ticks := maxi(12, roundi(run_up / _rng.randf_range(0.86, 1.29)))
	var strength := _rng.randi_range(132, 180)
	var stride := (skipped.y - skipped.x + _rng.randi_range(14, 18)) / (0.30 * strength)
	var drop := 112 + roundi(absf(landing.crane.x - target) * 0.72)
	var first := maxi(74, drop - roundi(absf(covered.x - landing.start.x) * 0.5) + 44)
	landing.moves = [[first, _direction(direction), direction * run_up / ticks],
		[first + ticks, "JUMP", direction * stride, strength]]
	path.assign([[0, Vector2(target, landing.crane.cable)], [drop, "RELEASE"]])


func _runway(landing: Dictionary, direction: int) -> float:
	var x := float(landing.start.x)
	if landing.has("balcony") and landing.start.y == landing.balcony.position.y:
		return landing.balcony.end.x - x if direction > 0 else x - landing.balcony.position.x
	var tower: bool = landing.crane.has("rise")
	var distance := (249 if tower else 320) - x if direction > 0 else x - (60 if tower else 0)
	var voids: Array = landing.get("cuts", []).duplicate()
	for key in ["gap", "leap", "tray"]:
		if landing.has(key):
			voids.append(landing[key])
	for span: Vector2 in voids:
		var dx := span.x - x if direction > 0 else x - span.y
		if dx >= 0:
			distance = minf(distance, dx)
	return distance


func _marker(landing: Dictionary) -> float:
	var speed := float(landing.moves[0][2])
	var space := minf(24.0, _runway(landing, int(signf(speed))) - 13.0)
	# A safe place for a shoe may still be under the end of a falling beam.
	for key in ["gap", "leap"]:
		if landing.has(key):
			var hole: Vector2 = landing[key]
			var ahead: float = ((hole.x + hole.y) * 0.5 - landing.start.x) * signf(speed)
			if ahead > 0:
				space = minf(space, ahead - landing.crane.width * 0.5 - 9.0)
	var ticks := mini(_length(landing, 0) - 8, floori(space / absf(speed)))
	return absf(speed) * ticks if ticks >= 7 else 0.0


# Compare what the visor shows, not the exact clock, speed or jump height.
static func _gesture(moves: Array, facing: int) -> int:
	if moves.is_empty():
		return -1
	if moves[0][1] == "JUMP":
		return Rhythm.SKIP if moves[0][2] * facing > 0 else Rhythm.ECHO
	if moves[0][2] * facing < 0:
		return Rhythm.BACKSTEP
	if moves[0][1] == "WAIT" or (moves.size() > 1 and moves[1][1] == "WAIT"):
		return Rhythm.HOLD
	return Rhythm.ECHO if moves.any(func(m: Array): return m[1] == "WAIT") else Rhythm.FLOW


func _opening(landing: Dictionary, lead: int, marker: float, margin: int, take: int, previous: Array) -> int:
	var facing := int(signf(landing.moves[0][2]))
	var last := _gesture(previous, facing)
	var calm: bool = margin >= Rhythm.SETS[Rhythm.EASY][0]
	var back := not calm and _runway(landing, -facing) >= 13
	var choices := [Rhythm.HOLD]
	if lead == Rhythm.FLOW:
		choices.push_front(Rhythm.FLOW)
	elif lead not in [Rhythm.GATE, Rhythm.FORK] and (lead != Rhythm.HOLD or take >= 4):
		choices.append(Rhythm.FLOW)
	if back:
		choices.append(Rhythm.BACKSTEP)
	if take < 4:
		# Leave the fork's yellow marks on the decisive jump. Walk over plates.
		if marker >= 8 and lead != Rhythm.FORK and not landing.has("tray"):
			choices.append(Rhythm.SKIP)
		if not calm and (marker >= 8 or (back and lead != Rhythm.FORK)):
			choices.append(Rhythm.ECHO)
	choices.erase(last)
	if choices.is_empty():
		return Rhythm.HOLD if lead in [Rhythm.GATE, Rhythm.FORK] else Rhythm.FLOW
	if take >= 4:
		return choices.front()
	if lead in choices:
		choices.append(lead)
	return choices[_rng.randi_range(0, choices.size() - 1)]


func _approach(landing: Dictionary, lead: int, opening: int, marker: float, speed: float, steps: int,
		rest: int, budget: int) -> void:
	var facing := int(signf(speed))
	var gate := lead in [Rhythm.GATE, Rhythm.FORK]
	var approach := clampi(roundi(marker / absf(speed)), 0, steps - 1)
	var to_stop := approach
	var back := 0.0
	if opening == Rhythm.BACKSTEP or (opening == Rhythm.ECHO and marker < 8):
		back = minf(_runway(landing, -facing) - 3, _rng.randi_range(13, 21))
		to_stop += roundi(back / absf(speed))
		if opening == Rhythm.BACKSTEP:
			var away := 20
			if budget > 0:
				# Even a short final take can fit a grounded turn before the gate.
				var available := budget - 1 - MIN_REST + approach
				away = clampi(floori((available - marker / MAX_PACE) * 0.5), 1, away)
				back = minf(back, away * MAX_PACE)
				to_stop = mini(to_stop, available - away)
			_segment(_direction(-speed), -facing * back / away, away)
		else:
			_segment("JUMP", -facing * back / 34.0, 34, _rng.randi_range(85, 101))
	elif opening == Rhythm.ECHO:
		_segment(_direction(speed), facing * marker / 20.0, 20)
		if lead == Rhythm.FORK:
			_segment(_direction(-speed), -facing * marker / 20.0, 20)
		else:
			_segment("JUMP", -facing * marker / 34.0, 34, _rng.randi_range(85, 101))
		if not gate:
			marker = 0.0
			approach = 0
			to_stop = 0

	# Rejoin the authored line at the same stop and the same next takeoff.
	if opening == Rhythm.SKIP:
		_segment("JUMP", facing * marker / 35.0, 35, _rng.randi_range(89, 107))
	elif to_stop > 0:
		_segment(_direction(speed), facing * (marker + back) / to_stop, to_stop)
	if budget > 0:
		rest = clampi(budget - 1 - (_time - approach), MIN_REST, rest)
	if gate:
		landing.gate = {"x": landing.start.x + facing * (marker + Flight.GATE_CLEARANCE), "y": landing.start.y,
			"facing": facing, "start": _time, "finish": _time + rest}
	_segment("WAIT", 0.0, rest)
	_segment(_direction(speed), (speed * steps - facing * marker) / (steps - approach), steps - approach)


func _start_tick(landing: Dictionary, path: Array, margin: int) -> int:
	# Work back from the first approach to the timber, not the last cue.
	# This is only a scheduling estimate. The real flight still has to pass.
	var aim: Vector2 = path[-2][1]
	var drop := Rig.DECK - Rig.RAIL_Y - Rig.SLING - Rig.HEIGHT + float(landing.crane.get("rise", 0))
	var fall := ceili(60.0 * sqrt(2.0 * maxf(drop - aim.y, 0.0) / Rig.GRAVITY))
	var target := aim.x + drop * float(landing.get("draft", 0)) / Rig.GRAVITY
	var x := float(landing.start.x)
	var approach := 0
	for i in _moves.size():
		var row: Array = _moves[i]
		var speed := float(row[2])
		var end := int(_moves[i + 1][0]) if i + 1 < _moves.size() else _time
		var distance: float = absf(target - x) - landing.crane.width * 0.5
		if speed * (target - x) > 0 and absf(speed) * (end - row[0]) >= distance:
			approach = row[0] + maxi(0, floori(distance / absf(speed)))
			break
		x += speed * (end - row[0])
	return maxi(24, path.back()[0] + fall + margin + _rng.randi_range(-4, 5) - approach)


func _segment(action: String, speed: float, ticks: int, impulse := 157.0) -> void:
	var row := [_time, action, speed]
	if action == "JUMP":
		row.append(impulse)
	_moves.append(row)
	_time += ticks


static func _direction(speed: float) -> String:
	return "RIGHT" if speed > 0 else "LEFT"


static func _length(landing: Dictionary, i: int) -> int:
	var rows: Array = landing.moves
	if i + 1 < rows.size():
		return rows[i + 1][0] - rows[i][0]
	var here := float(landing.start.x)
	for j in i:
		here += (rows[j + 1][0] - rows[j][0]) * rows[j][2]
	return maxi(1, ceili(absf(landing.exit - here) / absf(rows[i][2])))
