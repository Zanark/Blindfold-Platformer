extends RefCounted

const Route = preload("res://campaign/Route.gd")
const Rhythm = preload("res://campaign/RoomRhythm.gd")
const Rig = preload("res://simulation/TowerRig.gd")
const HZ := 60.0
const DECK := int(Rig.DECK)
const TOP := int(Rig.DECK - Rig.HEIGHT)
enum Figure { VAULT, KICK, DOUBLE, BALCONY, TRAY, REWIND, STEP, HIGH_WIRE, BRIDGE }

# Kai watches the run. Milo is listening to the game, not to Kai.
const BANTER := {
	"home": [
		"Kai: I locked the little door too.",
		"Kai: Tiny Milo. Life-size hair.",
		"Kai: High tide on the rug again.",
		"Kai: That hop nearly hit my thumb.",
		"Kai: This handheld needs a seat belt.",
		"Kai: Wrong port. That's the charger.",
		"Kai: One hop. Half the harbor.",
	],
	"works": [
		"Kai: Those are some heavy pixels.",
		"Kai: Even the crane can swing.",
		"Kai: Two jobs. One thumb.",
		"Kai: I beep now when I back up.",
		"Kai: The foreman just timed my sneeze.",
		"Kai: Stripes. Crane pajamas.",
		"Kai: Hard hats for elbows, please.",
		"Kai: Found my wages under the sofa.",
		"Kai: That beam's exactly one thumb long.",
	],
	"sewer": [
		"Kai: Brace for the elbow solo.",
		"Kai: My echo got here before I did.",
		"Kai: That's our biscuit tin on drums.",
		"Kai: The drain can carry a tune.",
		"Kai: That pipe looks like my straw.",
		"Kai: Now my shoes go glug.",
		"Kai: Deep breath. Not through the nose.",
		"Kai: Three taps with two feet. Show-off.",
		"Kai: I miss my pillow. It was quieter.",
		"Kai: I'm in a band with a drain.",
		"Kai: Two elbows. Two cymbals. Fair.",
	],
	"plant": [
		"Kai: I named the pumps Hic and Cup.",
		"Kai: Even my pixel socks are wet.",
		"Kai: That thump's my knee.",
		"Kai: My cuff makes a decent towel.",
		"Kai: My sleeve waved without me.",
		"Kai: Found the red dot. It's his hair.",
		"Kai: Steam's good for drawing noses.",
		"Kai: That leak's in perfect time.",
		"Kai: Water's two socks deep.",
	],
	"return": [
		"Kai: I swear that ferry grew a tail.",
		"Kai: At least the front went past.",
		"Kai: My skateboard signed that step.",
		"Kai: How did crumbs get in the buttons?",
		"Kai: That gate gets taller every lap.",
		"Kai: The foghorn needs a bedtime.",
		"Kai: Land! Oh. Edge of the rug.",
	],
	"market": [
		"Kai: One tea for me. One for my knee.",
		"Kai: That wasn't a dance. I sneezed.",
		"Kai: My other knee's a backup dancer.",
		"Kai: Sold out of bells. Still ringing.",
		"Kai: My chair just took a solo.",
		"Kai: Three pixels for a pear?",
		"Kai: Free dance lessons. No refunds.",
	],
	"roof": [
		"Kai: My shadow's better at this.",
		"Kai: Who tuned the gutter?",
		"Kai: The squeaky tile's my sock.",
		"Kai: Two shadows. Four excellent legs.",
		"Kai: We're tall! Wait. Chimneys.",
		"Kai: Rain belongs inside the screen.",
		"Kai: Our lamp's one very busy pixel.",
		"Kai: At least the gutter's in tune.",
		"Kai: The roof's got a drum solo.",
	],
	"garden": [
		"Kai: Six of me. I still do all the work.",
		"Kai: That one looks tired. Must be me.",
		"Kai: Six big brothers. One charger.",
		"Kai: I'm the one with the wet elbow.",
		"Kai: I could start a choir in here.",
		"Kai: Red leaf? Nope. Hair.",
		"Kai: I recognize that nose print.",
	],
	"bedroom": [
		"Kai: My thumb needs a chair.",
		"Kai: Home again. Didn't leave the rug.",
		"Kai: Big finish. Small cramp.",
		"Kai: That last step's my favorite.",
		"Kai: Both knees this time.",
	],
}


static func _banter(seed_value: int, number: int, zone: String) -> String:
	# Each odd-sized set holds at least two chapters' worth. Rotate by half a
	# set per lap, independently of rejected layouts and choreography retries.
	var lines: Array = BANTER[zone]
	var lap := (number - 1) / Route.IDS.size()
	var start := hash([seed_value, zone]) + lap * (lines.size() >> 1)
	return lines[(start + (number - 1) % Route.IDS.size()) % lines.size()]


static func candidate(seed_value: int, number: int, portrait: bool, variant: int) -> Dictionary:
	if number < 1 or variant < 0 or variant > 6:
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, number, portrait, variant])
	var id := Route.IDS[(number - 1) % Route.IDS.size()]
	var zone: String = Route.STORY[id][0]
	var act := Rhythm.phase(seed_value, number)
	var safe := variant == 6 or act == Rhythm.EASY
	var depth := 0.48
	var count := 2
	var opening: int
	match act:
		Rhythm.GAPS:
			opening = Figure.KICK if rng.randi_range(0, 1) else Figure.VAULT
			depth = 0.24
		Rhythm.PLATES: opening = Figure.TRAY
		Rhythm.TURN: opening = Figure.REWIND
		Rhythm.HIGH: opening = Figure.HIGH_WIRE
		Rhythm.GUSTS:
			opening = Figure.DOUBLE if rng.randi_range(0, 1) else Figure.STEP
			depth = 0.94
		Rhythm.EASY:
			opening = Figure.BRIDGE
			depth = 0.0
	if act not in [Rhythm.EASY, Rhythm.GAPS]:
		count += int(act == Rhythm.GUSTS or rng.randf() < 0.56)
		if portrait and count == 3 and rng.randf() < depth:
			count += 1
	var facing := 1 if rng.randi_range(0, 1) else -1
	var wind := 1 if rng.randi_range(0, 1) else -1
	var distance := rng.randi_range(222, 268)
	var pitch := (206 + distance % 8) if rng.randi_range(0, 1) else -distance
	var room := {
		"id": id, "zone": zone, "title": "Bedroom Mix %d" % number, "act": act,
		"line": _banter(seed_value, number, zone),
		"run": 0 if portrait else facing * 320, "pitch": pitch if portrait else 0, "floors": [],
	}
	var inputs := []
	var bag := [Figure.VAULT, Figure.KICK, Figure.DOUBLE, Figure.BALCONY, Figure.TRAY]
	if not safe:
		bag.append_array([Figure.REWIND, Figure.STEP, Figure.HIGH_WIRE])
	elif act == Rhythm.EASY:
		bag = [Figure.VAULT, Figure.KICK]
	bag.erase(opening)
	var bank := rng.randi_range(74, 87)
	var needs_jump := true
	for i in count:
		if i == count - 1 and needs_jump:
			for quiet in [Figure.BALCONY, Figure.TRAY, Figure.REWIND]:
				bag.erase(quiet)
		var figure: int = opening if i == 0 else bag.pop_at(rng.randi_range(0, bag.size() - 1))
		var bar := Bar.new(rng, portrait, facing, depth, safe or (act == Rhythm.GAPS and i == 0))
		if act == Rhythm.GUSTS:
			bar.wind = wind * rng.randi_range(32, 54)
			# On the tower the second rig in each row supplies the opposing gust.
			if not portrait:
				wind *= -1
		var entry := bank if portrait else rng.randi_range(30, 50)
		bank = rng.randi_range(74, 87)
		bar.compose(figure, entry, 309 - bank if portrait else rng.randi_range(257, 282))
		needs_jump = needs_jump and not bar.landing.moves.any(func(m: Array): return m[1] == "JUMP")
		bar.landing.merge({"id": id, "zone": zone})
		room.floors.append(bar.landing)
		inputs.append(bar.inputs)
		if portrait:
			facing = -facing
	return {"room": room, "inputs": inputs}


# Compose in the direction of travel. Only the emitted coordinates and strides
# face west; on the tower the reflection axis bisects the usable deck [60,249].
class Bar:
	var landing := {"moves": []}
	var inputs := []
	var wind := 0
	var _rng: RandomNumberGenerator
	var _phone: bool
	var _dir: int
	var _safe: bool
	var _depth: float
	var _pace: float
	var _center: int
	var _half: int
	var _seat := DECK
	var _lip_y := DECK
	var _x: float
	var _beat := 0
	var _approach := -1

	func _init(rng: RandomNumberGenerator, phone: bool, facing: int, depth: float, safe: bool) -> void:
		_rng = rng
		_phone = phone
		_dir = facing
		_safe = safe
		_depth = depth * 0.25 if safe else depth
		_pace = rng.randf_range(0.84, 1.10) + 0.21 * _depth

	func _at(x: int) -> int:
		return x if _dir > 0 else (309 if _phone else 320) - x

	func _span(a: int, b: int) -> Vector2:
		return Vector2(_at(a), _at(b)) if _dir > 0 else Vector2(_at(b), _at(a))

	func _ledge(a: int, b: int, y: int) -> Rect2:
		return Rect2(_span(a, b).x, y, b - a, 8)

	func compose(figure: int, entry: int, door: int) -> void:
		_x = entry
		landing.start = Vector2(_at(entry), DECK)
		landing.exit = _at(door)
		var radius := _rng.randi_range(12, 15) + roundi(3 * _depth)
		_half = radius + _rng.randi_range(6, 9) + roundi(4 * (1.0 - _depth))
		# Reserve room for the trick on the appropriate bank, including the
		# part of the timber that projects past the edge of the opening.
		match figure:
			Figure.KICK, Figure.REWIND:
				_center = _rng.randi_range(maxi(116, entry + _half + 21), door - (83 if _phone else 114))
			Figure.VAULT, Figure.TRAY:
				_center = _rng.randi_range(entry + (94 if _phone else 121),
					mini(door - _half - 12, 195 if _phone else 220))
			Figure.STEP, Figure.BALCONY:
				var lead := 94 if figure == Figure.STEP else _half + 35
				_center = _rng.randi_range(entry + lead, 182 if _phone else 206)
			Figure.HIGH_WIRE:
				_center = _rng.randi_range(entry + 81, door - 53)
			Figure.DOUBLE:
				_center = _rng.randi_range(entry + _half + 40, door - _half - 36)
			Figure.BRIDGE:
				_center = _rng.randi_range(139, 170)
				_half = radius + 16
		landing.gap = _span(_center - radius, _center + radius)
		var launch := _center + _half - _rng.randi_range(10, 14)
		var kick := figure in [Figure.KICK, Figure.DOUBLE]
		match figure:
			Figure.VAULT, Figure.DOUBLE:
				_vault(entry, launch)
			Figure.BALCONY, Figure.STEP:
				_drop(entry, launch, figure == Figure.STEP)
			Figure.TRAY:
				_tray(entry)
				_run(launch)
			Figure.HIGH_WIRE:
				_high_wire(entry, radius, launch)
			Figure.REWIND:
				_run(_center + _half + _rng.randi_range(4, 11))
				_run(_center - _half - _rng.randi_range(5, 12))
				_run(launch)
			Figure.KICK, Figure.BRIDGE:
				_run(launch)
		if kick or (figure not in [Figure.HIGH_WIRE, Figure.VAULT, Figure.BRIDGE]
				and door - _center - _half >= 42 and _rng.randf() < 0.55):
			_kick(door, 14 if figure == Figure.REWIND else 6)
		_hoist()

	# Horizontal speed is pixels/tick, vertical impulse is pixels/second.
	# Select integer durations first so a later turn never drifts off a lip.
	func _leg(to: float, ticks: int, action := "", impulse := 0) -> void:
		var stride := (to - _x) / ticks
		var edge := _center - _half - 7
		if _approach < 0 and to >= edge:
			_approach = _beat + floori((edge - _x) / stride)
		if action.is_empty():
			action = "RIGHT" if stride * _dir > 0 else "LEFT"
		var move := [_beat, action, stride * _dir]
		if impulse > 0:
			move.append(impulse)
		landing.moves.append(move)
		_beat += ticks
		_x = to

	func _run(to: float) -> void:
		_leg(to, ceili(absf(to - _x) / _pace))

	func _flight(impulse: int, down: float) -> int:
		var descent := sqrt(impulse * impulse + 2.0 * Rig.GRAVITY * down)
		return ceili(HZ * (impulse + descent) / Rig.GRAVITY)

	func _holes(a: int, b: int) -> void:
		var spans := [_span(a, b)]
		if not _safe and b - a >= 37 and _rng.randf() < 0.48 + 0.34 * _depth:
			var island := _rng.randi_range(a + 12, b - 24)
			spans = [_span(a, island), _span(island + _rng.randi_range(8, 12), b)]
		if not landing.has("leap"):
			landing.leap = spans.pop_front()
		if not spans.is_empty():
			if not landing.has("cuts"):
				landing.cuts = []
			landing.cuts.append_array(spans)

	func _vault(entry: int, launch: int) -> void:
		var hop := _rng.randi_range(139, 181)
		var flight := _flight(hop, TOP - DECK)
		var catch_x := _center - _rng.randi_range(5, 10)
		var far := _center - _half - _rng.randi_range(6, 9)
		var takeoff := maxi(entry + 15, mini(far - 19, catch_x - roundi(flight * _rng.randf_range(1.03, 1.63))))
		_holes(takeoff + _rng.randi_range(5, 8), far)
		_run(takeoff)
		_leg(launch, roundi((launch - _x) * flight / (catch_x - _x)), "JUMP", hop)

	func _kick(door: int, runout: int) -> void:
		var hop := _rng.randi_range(116, 166)
		var flight := _flight(hop, DECK - TOP)
		var near := _center + _half + runout + _rng.randi_range(0, 3)
		var target := clampi(int(_x) + roundi(flight * _rng.randf_range(1.10, 1.62)), near + 19, door - 8)
		_holes(near, target - _rng.randi_range(5, 8))
		_leg(target, flight, "JUMP", hop)

	func _tray(entry: int) -> void:
		var press := entry + _rng.randi_range(4, 7)
		var start := press + ceili(24 * _pace) + _rng.randi_range(4, 7)
		var end := mini(_center - _half - 8, start + _rng.randi_range(18, 28))
		landing.plate = _span(press, press + _rng.randi_range(12, 18))
		landing.tray = _span(start, end)
		if _rng.randf() < 0.70:
			_run(end + 4)
			_run(start - _rng.randi_range(5, 13))

	func _drop(entry: int, launch: int, springboard: bool) -> void:
		var lip := _center - _half - _rng.randi_range(8, 12)
		if springboard:
			_lip_y = _rng.randi_range(96, 103)
			var hop := _rng.randi_range(169, 188)
			var takeoff := maxi(entry + 15, lip - _rng.randi_range(49, 66))
			landing.shelves = [_ledge(lip - 26, lip, _lip_y)]
			landing.cuts = [_span(takeoff + 6, lip - 7)]
			_run(takeoff)
			_leg(lip - 0.5, _flight(hop, _lip_y - DECK) + _rng.randi_range(9, 14), "JUMP", hop)
		else:
			_lip_y = _rng.randi_range(81, 97)
			landing.balcony = _ledge(60 if _phone else 0, lip, _lip_y)
			landing.start.y = _lip_y
			_run(lip - 0.5)
		var fall := _flight(0, TOP - _lip_y)
		var catch_x := _center - _rng.randi_range(8, 11)
		_leg(launch, roundi((launch - _x) * fall / (catch_x - _x)), "DROP")

	func _high_wire(entry: int, radius: int, launch: int) -> void:
		# This opening is too wide for a deck bridge. Catch the timber on
		# the two high sills and jump onto the first one from below.
		_seat = _rng.randi_range(102, 111)
		var left := _center - radius
		var right := _center + radius
		var wing := _rng.randi_range(16, 21)
		landing.gap = _span(left - wing, right + wing)
		landing.shelves = [_ledge(left - 28, left, _seat), _ledge(right, right + 27, _seat)]
		var hop := _rng.randi_range(161, 187)
		var flight := _flight(hop, _seat - DECK)
		var target := left - _rng.randi_range(15, 21)
		_run(maxi(entry + 16, target - _rng.randi_range(35, 57)))
		_leg(launch, roundi((launch - _x) * flight / (target - _x)), "JUMP", hop)

	func _obstruction(side: int, travel: int) -> int:
		var offset := _rng.randi_range(_half + 10, travel - _half - 12)
		var x := _center + side * offset
		var y := _rng.randi_range(81, 83)
		var bar := _ledge(mini(x, x + side * 7), maxi(x, x + side * 7), y)
		var occupied: Array = landing.get("cuts", []).duplicate()
		for key in ["leap", "tray", "plate"]:
			if landing.has(key):
				occupied.append(landing[key])
		# Use a shelf above a pit rather than planting a post in empty air.
		if occupied.any(func(h: Vector2): return h.x < bar.end.x + 2 and h.y > bar.position.x - 2):
			if not landing.has("shelves"):
				landing.shelves = []
			landing.shelves.append(bar)
		else:
			landing.stop = bar
		return y

	func _hoist() -> void:
		var high_start := _lip_y < DECK
		var rise := _rng.randi_range(22, 41) if _phone else 0
		var left := _center - (92 if _phone else 73)
		var right := (217 if _phone else 247) - _center
		var post := not _safe and _seat == DECK and _rng.randf() < 0.34 + 0.35 * _depth
		var side := 1 if high_start or _rng.randi_range(0, 1) else -1
		var needed := 2 * _half + 24 if post else 40
		if not high_start and (right if side > 0 else left) < needed:
			side = 1 if right > left else -1
		var reach := mini(right if side > 0 else left, 86 if _phone else 111)
		var travel := _rng.randi_range(mini(needed, reach), reach)
		var origin := _center + side * travel
		var line := _rng.randi_range(26, 43)
		var winch := line
		var spreader := int(Rig.RAIL_Y + Rig.SLING + Rig.HEIGHT)
		if post and travel >= needed:
			var top := _obstruction(side, travel)
			line = _rng.randi_range(35, 45)
			winch = _rng.randi_range(15, top - spreader - 3)
		elif _seat < DECK:
			line = mini(line, _seat - spreader - 4)
			winch = _rng.randi_range(17, 25)
		# A long swing can perch on the launch lip even when the trolley
		# brakes short of it. Reel above that lip before travelling.
		winch = mini(winch, _lip_y - spreader - 3)
		landing.crane = {"x": _at(origin), "width": 2 * _half, "cable": line + rise}
		if _phone:
			landing.crane.rise = rise

		# At rest the loaded line tilts by draft/gravity. After release the
		# same ratio applies to the remaining drop, so aim upwind by both.
		var drop := _seat - spreader
		var target := _at(_center)
		if not wind and not _safe and _rng.randf() < 0.26 + 0.46 * _depth:
			var gust := _rng.randi_range(18, 33 + roundi(22 * _depth))
			wind = gust if _rng.randi_range(0, 1) else -gust
		if wind:
			landing.draft = wind
			target -= roundi((drop + rise) * wind / Rig.GRAVITY)
		var lift := 0
		if winch != line:
			inputs.append([0, Vector2(_at(origin), winch + rise)])
			lift = ceili(HZ * (line - winch) / Rig.LIFT_SPEED) + 12
		inputs.append([lift, Vector2(target, winch + rise)])
		var settle := _rng.randi_range(101, 115) - roundi(5 * _depth)
		if winch + rise < 23:
			settle += 12
		var release := lift + ceili(HZ * absi(target - _at(origin)) / Rig.DRIVE_SPEED) + settle
		inputs.append([release, "RELEASE"])
		if not _safe and _rng.randf() < 0.34 + 0.35 * _depth:
			landing.hatch = release - _rng.randi_range(32, 87)
		var slack := _rng.randi_range(9, 21) + roundi(16 * (1.0 - _depth))
		var start := maxi(29, release + _flight(0, drop - winch) + slack - _approach)
		for move: Array in landing.moves:
			move[0] += start
