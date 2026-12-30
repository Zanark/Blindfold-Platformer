extends RefCounted

const Base = preload("res://data/CampaignBase.gd")
const Market = preload("res://data/CampaignMarket.gd")
const Roof = preload("res://data/CampaignRoof.gd")
const Garden = preload("res://data/CampaignGarden.gd")

const IDS: Array[String] = [
	"L01", "L02", "L03", "L04", "L05", "L06", "L07", "L08", "L09", "L10",
	"L11", "L12", "L13", "L14", "L15", "L16", "L17", "L18", "L19", "L20",
	"L21", "L22", "L23", "L24", "L25", "L26", "L27", "L28", "L29", "L30",
]
const ZONES := ["home", "works", "sewer", "plant", "return", "market", "roof", "garden", "bedroom"]

var _rooms: Dictionary = {}
var error := ""


func _init() -> void:
	for segment: Dictionary in [Base.ROOMS, Market.ROOMS, Roof.ROOMS, Garden.ROOMS]:
		for id: String in segment:
			if id not in IDS or _rooms.has(id):
				error = "Unexpected or repeated room ID: " + id
				return
			_rooms[id] = segment[id]
	for id in IDS:
		if not _rooms.has(id):
			error = "Missing room " + id
			return
		error = _validate(id, _rooms[id])
		if not error.is_empty():
			error = id + ": " + error
			return


func get_layout(id: String) -> Dictionary:
	var room: Dictionary = _rooms.get(id, {})
	return room.duplicate(true)


func describe(id: String) -> Dictionary:
	var room: Dictionary = _rooms.get(id, {})
	return {
		"id": id, "title": room.get("name", id), "zone": room.get("zone", ""),
		"effort": room.get("effort", 0),
	}


static func _validate(id: String, room: Dictionary) -> String:
	if room.get("id") != id or room.get("zone") not in ZONES:
		return "Room metadata does not match the route."
	for key in ["name", "tip", "after"]:
		if not room.get(key) is String or str(room[key]).strip_edges().is_empty():
			return "Missing " + key + "."
	var boxes: Variant = room.get("boxes")
	if not boxes is Dictionary or not boxes.has("B1") or boxes.size() > 2:
		return "Each room needs one or two authored supplies."
	for box: String in boxes:
		var definition: Variant = boxes[box]
		if box not in ["B1", "B2"] or not definition is Array or definition.size() < 3:
			return "Malformed supply."
		if definition[0] not in ["rest", "rack", "timed", "reserve", "gift"]:
			return "Unsupported supply state."
		if definition[0] in ["timed", "reserve", "gift"] and definition.size() != 4:
			return "Incomplete supply trigger."
	if id == "L30":
		if not room.get("gift") is Dictionary or room.get("exit") != null or room.get("decks") != []:
			return "The final handoff must be stationary."
		return ""
	if room.has("gift") or not room.get("exit") is Array or room["exit"].size() != 2:
		return "A moving room needs a safe exit."
	var decks: Variant = room.get("decks")
	if not decks is Array:
		return "Missing decks."
	var start := false
	var exit := false
	for deck: Variant in decks:
		if not deck is Array or deck.size() != 3 or deck[0] < 0 or deck[1] > 320 or deck[0] >= deck[1]:
			return "Invalid steel span."
		if deck[0] <= 16 and deck[1] > 16:
			start = true
		if deck[0] <= room["exit"][0] and deck[1] > room["exit"][0] and deck[2] == room["exit"][1]:
			exit = true
	return "" if start and exit else "The approach or exit lacks support."
