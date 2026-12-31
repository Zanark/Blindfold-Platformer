extends RefCounted

const Rig = preload("res://simulation/TowerRig.gd")

# One lead per crossing, in travel order. FLOW keeps the authored turns
# together. The others make room for a single rest during the approach.
enum { FLOW, HOLD, GATE, FORK, BACKSTEP, SKIP, ECHO }

# Steering reserve in ticks, wide leads, tower leads, and a clue to read
# before touching the hook. The reserve is not a deadline for the player.
const STORY := {
	"L01": [52, [FORK, FLOW], [FORK, HOLD, FLOW],
		"Check the yellow takeoff marks first."],
	"L02": [48, [FORK, HOLD], [FORK, FLOW, HOLD],
		"Read his direction before aiming."],
	"L03": [44, [FORK, SKIP], [FORK, FLOW, BACKSTEP],
		"Compare the leap with the gap beside it."],
	"L04": [48, [GATE, HOLD], [GATE, HOLD, FLOW],
		"Reel in before crossing a post."],
	"L05": [37, [GATE, FLOW, ECHO], [ECHO, GATE, FLOW, HOLD],
		"Watch for a turn after the red plate."],
	"L06": [36, [GATE, SKIP, FLOW], [HOLD, GATE, SKIP, FLOW],
		"Check the height of both supports."],
	"L07": [31, [GATE, HOLD, FLOW], [BACKSTEP, FLOW, GATE, HOLD],
		"Check the cable as well as his feet."],
	"L08": [48, [HOLD, FLOW], [HOLD, FLOW, SKIP],
		"Let the beam settle before the leap."],
	"L09": [36, [SKIP, FLOW, BACKSTEP], [HOLD, SKIP, FLOW, BACKSTEP],
		"Read the next ledge before the jump."],
	"L10": [31, [GATE, FLOW, SKIP], [GATE, FLOW, HOLD, SKIP],
		"Recheck the wind at each crossing."],
	"L11": [28, [ECHO, FLOW, HOLD], [FLOW, HOLD, ECHO, BACKSTEP],
		"Read THEN before trusting the first turn."],
	"L12": [51, [HOLD, FLOW], [HOLD, FLOW, HOLD],
		"Let the red plate do its part."],
	"L13": [36, [BACKSTEP, FLOW, GATE], [GATE, BACKSTEP, FLOW],
		"Watch his feet on the way back."],
	"L14": [34, [HOLD, BACKSTEP, FLOW], [FLOW, GATE, HOLD, ECHO],
		"Look down from the balcony before aiming."],
	"L15": [50, [HOLD, FLOW], [FLOW, HOLD, FLOW],
		"Look for the bridge the red plate lifts."],
	"L16": [34, [SKIP, ECHO, FLOW], [BACKSTEP, HOLD, SKIP, FLOW],
		"Allow for the wind after you let go."],
	"L17": [44, [FORK, FLOW], [FORK, GATE, FLOW],
		"Check where the steps end."],
	"L18": [36, [GATE, FLOW, BACKSTEP], [GATE, HOLD, FLOW, BACKSTEP],
		"Check the cover on the return trip."],
	"L19": [29, [GATE, ECHO, FLOW], [GATE, HOLD, FLOW, ECHO],
		"Look above the widest gap for support."],
	"L20": [46, [FLOW, HOLD], [HOLD, SKIP, FLOW],
		"Use the takeoff marks to judge distance."],
	"L21": [33, [SKIP, FLOW, ECHO], [HOLD, FLOW, SKIP, ECHO],
		"Compare the heights of successive jumps."],
	"L22": [31, [GATE, HOLD, FLOW], [GATE, FLOW, HOLD, SKIP],
		"Reel high enough to clear the post."],
	"L23": [29, [ECHO, HOLD, FLOW], [BACKSTEP, FLOW, ECHO, HOLD],
		"Check both ends of the dotted arc."],
	"L24": [27, [FLOW, ECHO, SKIP], [FLOW, SKIP, HOLD, ECHO],
		"Keep watching after the first reversal."],
	"L25": [26, [BACKSTEP, HOLD, FLOW], [HOLD, BACKSTEP, FLOW, ECHO],
		"Watch for a change in wind direction."],
	"L26": [47, [HOLD, SKIP], [GATE, FLOW, HOLD, FLOW],
		"Steady the swing before letting go."],
	"L27": [28, [ECHO, FLOW, BACKSTEP], [ECHO, SKIP, BACKSTEP, FLOW],
		"Watch for a jump back toward the start."],
	"L28": [25, [FLOW, HOLD, ECHO], [FLOW, ECHO, HOLD, BACKSTEP],
		"Check the high sills against the wind."],
	"L29": [49, [FLOW, HOLD], [HOLD, FLOW, FLOW],
		"Follow the drop from the balcony."],
	"L30": [58, [HOLD, FLOW], [HOLD, FLOW, FLOW],
		"Let the wide beam come to rest."],
}

# These opening gusts are fixed parts of the site. The later bays already
# carry their own weather. In particular, the window and the walk home ease off.
const OPENING_WIND := {
	"L07": 20, "L10": 26, "L16": 28, "L19": -31, "L21": 30, "L22": -33,
	"L23": 36, "L24": -38, "L25": 44, "L27": 46, "L28": 50,
}

# These two wide exits sit between the start and the far-side turn. Step
# back past the exit before facing it for the last few paces. Otherwise
# changing direction on the far bank already counts as reaching the door.
const LAST_TURN := {"L07": [444, "RIGHT", 1.10], "L13": [425, "LEFT", -1.12]}

const GAPS := "Two gaps"
const PLATES := "Switches"
const TURN := "Backtrack"
const HIGH := "High wire"
const GUSTS := "Crosswind"
const EASY := "Breather"

const SETS := {
	GAPS: [45, [HOLD, FLOW], [HOLD, FLOW], "Compare the two openings with his leap."],
	PLATES: [39, [GATE, SKIP, FLOW], [GATE, SKIP, FLOW, HOLD], "Match the red plate to its bridge."],
	TURN: [34, [HOLD, ECHO, FLOW], [HOLD, ECHO, FLOW, SKIP], "Check which way his feet turn next."],
	HIGH: [36, [SKIP, HOLD, FLOW], [SKIP, HOLD, FLOW, BACKSTEP], "Compare the heights of the supports."],
	GUSTS: [27, [BACKSTEP, FLOW, ECHO], [BACKSTEP, FLOW, ECHO, HOLD], "Recheck the windsock after each ride."],
	EASY: [54, [HOLD, FLOW], [HOLD, FLOW], "Let the cable settle before you drop."],
}

var margin: int
var leads: Array
var trick: String


func _init(id: String, phone: bool, act: String) -> void:
	var card: Array = STORY[id] if act.is_empty() else SETS[act]
	margin = card[0]
	leads = card[2] if phone else card[1]
	trick = card[3]


static func phase(seed_value: int, number: int) -> String:
	# The three middle lessons change order between sets, not between retries.
	var slot := (number - 1) % 6
	match slot:
		0: return GAPS
		4: return GUSTS
		5: return EASY
	var group := (number - 1) / 6
	var direction := 1 if hash([seed_value, group]) % 2 else -1
	var start := hash(seed_value) + group
	return [PLATES, TURN, HIGH][posmod(start + direction * (slot - 1), 3)]


static func stage_story(site: Dictionary, phone: bool) -> void:
	var opening: Dictionary = site.room.floors[0]
	if not phone and LAST_TURN.has(site.room.id):
		opening.moves.append(LAST_TURN[site.room.id].duplicate())
	var wind: int = OPENING_WIND.get(site.room.id, 0)
	if not wind:
		return
	opening.draft = wind
	# Aim the private demonstration upwind, including both the suspended
	# part of the swing and the remaining fall. Rehearsal decides if it works.
	var drop := Rig.DECK - Rig.RAIL_Y - Rig.SLING - Rig.HEIGHT + float(opening.crane.get("rise", 0))
	site.inputs[0][-2][1].x -= roundf(drop * wind / Rig.GRAVITY)
