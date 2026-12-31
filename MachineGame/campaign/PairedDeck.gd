extends RefCounted

const Mix = preload("res://campaign/Mix.gd")
const Rhythm = preload("res://campaign/RoomRhythm.gd")
const Figure = Mix.Figure
const ROWS := 8
const TOWER_SPAN := 60 + 249

# Answers in physical floor order. A kick uses the timber for takeoff;
# a vault needs it at touchdown. Save the long return trips for the turns.
const STORY := {
	"L01": [Figure.VAULT, Figure.KICK, Figure.BRIDGE],
	"L02": [Figure.KICK, Figure.DOUBLE, Figure.VAULT],
	"L03": [Figure.DOUBLE, Figure.KICK, Figure.BRIDGE],
	"L04": [Figure.VAULT, Figure.STEP, Figure.DOUBLE],
	"L05": [Figure.TRAY, Figure.KICK, Figure.DOUBLE, Figure.REWIND],
	"L06": [Figure.KICK, Figure.HIGH_WIRE, Figure.STEP, Figure.DOUBLE],
	"L07": [Figure.TRAY, Figure.KICK, Figure.VAULT, Figure.STEP],
	"L08": [Figure.VAULT, Figure.STEP, Figure.BRIDGE],
	"L09": [Figure.STEP, Figure.DOUBLE, Figure.KICK, Figure.HIGH_WIRE],
	"L10": [Figure.HIGH_WIRE, Figure.KICK, Figure.TRAY, Figure.DOUBLE],
	"L11": [Figure.STEP, Figure.KICK, Figure.DOUBLE, Figure.VAULT],
	"L12": [Figure.KICK, Figure.TRAY, Figure.BRIDGE],
	"L13": [Figure.TRAY, Figure.VAULT, Figure.REWIND],
	"L14": [Figure.STEP, Figure.KICK, Figure.TRAY, Figure.DOUBLE],
	"L15": [Figure.TRAY, Figure.BRIDGE, Figure.VAULT],
	"L16": [Figure.HIGH_WIRE, Figure.VAULT, Figure.KICK, Figure.TRAY],
	"L17": [Figure.STEP, Figure.VAULT, Figure.KICK],
	"L18": [Figure.DOUBLE, Figure.REWIND, Figure.VAULT, Figure.KICK],
	"L19": [Figure.KICK, Figure.DOUBLE, Figure.HIGH_WIRE, Figure.STEP],
	"L20": [Figure.DOUBLE, Figure.KICK, Figure.VAULT],
	"L21": [Figure.STEP, Figure.HIGH_WIRE, Figure.KICK, Figure.VAULT],
	"L22": [Figure.VAULT, Figure.STEP, Figure.TRAY, Figure.KICK],
	"L23": [Figure.KICK, Figure.DOUBLE, Figure.STEP, Figure.HIGH_WIRE],
	"L24": [Figure.TRAY, Figure.KICK, Figure.REWIND, Figure.STEP],
	"L25": [Figure.VAULT, Figure.KICK, Figure.DOUBLE, Figure.HIGH_WIRE],
	"L26": [Figure.VAULT, Figure.BRIDGE, Figure.KICK, Figure.STEP],
	"L27": [Figure.DOUBLE, Figure.TRAY, Figure.KICK, Figure.VAULT],
	"L28": [Figure.HIGH_WIRE, Figure.DOUBLE, Figure.STEP, Figure.KICK],
	"L29": [Figure.VAULT, Figure.KICK, Figure.BRIDGE],
	"L30": [Figure.BRIDGE, Figure.BRIDGE, Figure.BRIDGE],
}


static func expand(site: Dictionary, seed_value: int, number: int) -> void:
	var room: Dictionary = site.room
	var tower: bool = room.pitch != 0
	var act: String = room.get("act", "")
	var rhythm := Rhythm.new(room.id, tower, act)
	var depth := clampf((54 - rhythm.margin) / 29.0, 0.0, 1.0)
	var calm := rhythm.margin >= 44
	var home: bool = act.is_empty() and room.id == "L30"
	var broad := act == Rhythm.EASY or home
	var rng := RandomNumberGenerator.new()
	# An alternate desktop take has no pitch to distinguish its layout.
	var layout: int = room.pitch if tower else hash([room.run, room.floors.front().crane])
	rng.seed = hash(room.id) if act.is_empty() else hash([seed_value, number, layout])
	var floors := []
	var inputs := []
	var original: int = room.floors.size()
	var forms := []
	var shift := 0
	for row in ROWS:
		var facing := signi(room.get("run", 0))
		var entry: int
		var door: int
		# Bar composes eastbound, then mirrors the geometry and motor trace.
		if row < original:
			var first: Dictionary = room.floors[row]
			floors.append(first)
			inputs.append(site.inputs[row])
			if not tower:
				continue
			facing = signi(first.exit - roundi(first.start.x))
			entry = roundi(first.start.x) if facing > 0 else TOWER_SPAN - roundi(first.start.x)
			door = first.exit if facing > 0 else TOWER_SPAN - first.exit
		else:
			if row == original and not broad:
				forms = _deal(rng, calm, act)
				shift = rng.randi_range(2, forms.size() - 2)
			if tower:
				var last: Dictionary = floors.back()
				facing = -signi(last.exit - roundi(last.start.x))
				entry = last.exit if facing > 0 else TOWER_SPAN - last.exit
				door = TOWER_SPAN - rng.randi_range(74, 87)
			else:
				entry = rng.randi_range(30, 50)
				door = rng.randi_range(257, 282)
		for side in range(1 if row < original else 0, 2 if tower else 1):
			var previous: Dictionary = floors.back()
			var figure: int
			if row < original:
				figure = STORY[room.id][row] if act.is_empty() else _remix(previous, act, rng)
			elif broad:
				figure = Figure.BRIDGE
			else:
				figure = forms[(row - original + side * shift) % forms.size()]
			var bar: Mix.Bar
			for roll in 4:
				bar = Mix.Bar.new(rng, tower, facing, depth, calm)
				if side and not calm and previous.has("draft"):
					bar.wind = -previous.draft
				elif act == Rhythm.GUSTS:
					bar.wind = -signi(previous.draft) * rng.randi_range(32, 54)
				bar.compose(figure, entry, door)
				if absf(bar.landing.gap.x + bar.landing.gap.y - previous.gap.x - previous.gap.y) >= 12:
					break
			bar.landing.merge({"id": room.id, "zone": room.zone})
			if broad and row >= original:
				_easy_steps(bar.landing, (row + 3 * side) % ROWS)
			if (side and previous.has("rug")) or (home and row == ROWS - 1 and (side or not tower)):
				var edge: int = bar.landing.exit - 28 * facing
				bar.landing.rug = Vector2(mini(bar.landing.exit, edge), maxi(bar.landing.exit, edge))
			floors.append(bar.landing)
			inputs.append(bar.inputs)
	room.floors = floors
	room.paired = tower
	room.original_count = original
	site.inputs = inputs


# Deal each figure once per lane. Offset the second hand so a belt never
# leads straight into a repeat of the same jump or switch.
static func _deal(rng: RandomNumberGenerator, calm: bool, act: String) -> Array:
	var bag := [Figure.VAULT, Figure.KICK, Figure.DOUBLE, Figure.STEP, Figure.BRIDGE, Figure.TRAY]
	if not calm:
		bag.append_array([Figure.HIGH_WIRE, Figure.REWIND])
	var order := []
	var accent: int = {Rhythm.GAPS: Figure.DOUBLE, Rhythm.PLATES: Figure.TRAY,
		Rhythm.TURN: Figure.REWIND, Rhythm.HIGH: Figure.HIGH_WIRE}.get(act, -1)
	if accent != -1:
		order.append(accent)
		bag.erase(accent)
	while not bag.is_empty():
		order.append(bag.pop_at(rng.randi_range(0, bag.size() - 1)))
	return order


# The last walk and the breather keep the broad beam. Change the low
# treads and the step off the timber without adding a second pit or gale.
static func _easy_steps(landing: Dictionary, pattern: int) -> void:
	var facing := signi(landing.exit - roundi(landing.start.x))
	var treads := []
	if pattern & 1:
		var x: float = landing.start.x + 11 * facing
		treads.append(Rect2(x - 5, Mix.DECK - 8, 10, 8))
	if pattern & 2:
		var x: float = landing.exit - 11 * facing
		treads.append(Rect2(x - 5, Mix.DECK - 6, 10, 6))
	if not treads.is_empty():
		landing.shelves = treads
	if pattern & 4:
		var walk: Array = landing.moves.front()
		var center: float = (landing.gap.x + landing.gap.y) * 0.5
		var ticks := roundi((center - landing.start.x) / walk[2])
		landing.moves.append([walk[0] + ticks, "JUMP", 1.18 * facing, 104])


static func _remix(first: Dictionary, act: String, rng: RandomNumberGenerator) -> int:
	if act == Rhythm.EASY:
		return Figure.BRIDGE
	# Trade an early catch for a late one, or put a launch before a late gap.
	var middle: float = (first.gap.x + first.gap.y) * 0.5
	var early := absf(middle - first.start.x) < absf(first.exit - middle)
	if act == Rhythm.GAPS:
		return Figure.VAULT if early else Figure.KICK
	var choices := [Figure.VAULT, Figure.STEP, Figure.HIGH_WIRE] if early else [Figure.KICK, Figure.DOUBLE]
	if act == Rhythm.PLATES and not first.has("tray"):
		choices.append(Figure.TRAY)
	elif act == Rhythm.TURN and not early:
		choices.append(Figure.REWIND)
	return choices[rng.randi_range(0, choices.size() - 1)]


static func lead(landing: Dictionary) -> int:
	if landing.has("tray") or landing.has("stop"):
		return Rhythm.GATE
	if landing.crane.width >= 56 or landing.has("hatch"):
		return Rhythm.HOLD
	if landing.moves.size() > 2:
		return Rhythm.FLOW
	if landing.id in ["L11", "L27"]:
		return Rhythm.ECHO
	return Rhythm.SKIP if landing.has("leap") else Rhythm.HOLD
