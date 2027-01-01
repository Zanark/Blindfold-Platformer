extends RefCounted

const Difficulty = preload("res://campaign/Difficulty.gd")
const NAMES := {
	"net": "Safety Net", "breath": "Breather", "scout": "Scout",
	"beat": "Beat Pad", "patch": "Patch Kit", "spare": "Spare Hook",
}
const MAX_RANK := 3
const PATCH_INTERVAL := [0, 5, 4, 3]

var shields := 0
var _rng := RandomNumberGenerator.new()
var _ranks: Dictionary[String, int] = {}
var _offered_at := 0
var _cards: Array[Dictionary] = []
var _duets := 0
var _mode: String


func _init(seed_value: int, mode := Difficulty.NORMAL) -> void:
	_rng.seed = seed_value
	_mode = mode


func eligible() -> Array[String]:
	var ids: Array[String] = []
	for id: String in NAMES:
		if id in ["net", "spare"] and _mode != Difficulty.NORMAL:
			continue
		if id == "patch" and _mode == Difficulty.EASY:
			continue
		ids.append(id)
	return ids


func rank(id: String) -> int:
	return _ranks.get(id, 0)


func draft(cleared: int) -> Array[Dictionary]:
	if cleared == _offered_at:
		return _cards.duplicate(true)
	# A pending choice belongs to one clear. Reopening it never draws again.
	if cleared < _offered_at or not _cards.is_empty():
		return []
	_offered_at = cleared
	var pool: Array[String] = []
	for id in eligible():
		if rank(id) < MAX_RANK:
			pool.append(id)
	while not pool.is_empty() and _cards.size() < 3:
		var id: String = pool.pop_at(_rng.randi_range(0, pool.size() - 1))
		var level := rank(id) + 1
		_cards.append({"id": id, "name": NAMES[id], "rank": level, "description": _describe(id, level)})
	return _cards.duplicate(true)


func pick(cleared: int, index: int) -> bool:
	if cleared != _offered_at or index < 0 or index >= _cards.size():
		return false
	var card := _cards[index]
	_ranks[card.id] = card.rank
	_cards.clear()
	return true


func _describe(id: String, level: int) -> String:
	var plural := "" if level == 1 else "s"
	match id:
		"net":
			if level == 1:
				return "First fall each room costs no life."
			return "First %d falls each room cost no life." % level
		"breath": return "Pause up to %ds per hook until input." % level
		"scout": return "See %d extra cue%s ahead." % [level, plural]
		"beat": return "Tap %d tick%s earlier or later." % [level, plural]
		"patch": return "Regain 1 life every %d duets." % PATCH_INTERVAL[level]
		"spare": return "+1 rescue this run. No refill."
	return ""


func summary() -> String:
	var parts := PackedStringArray()
	for id: String in NAMES:
		if rank(id) > 0:
			parts.append("%s%d" % [id.capitalize(), rank(id)])
	return "  ".join(parts)


func begin_room() -> void:
	shields = rank("net")


func absorb() -> bool:
	if shields == 0:
		return false
	shields -= 1
	return true


func bank_duet() -> bool:
	var interval: int = PATCH_INTERVAL[rank("patch")]
	if interval == 0:
		return false
	# Progress survives room changes and upgrades, but starts with the kit.
	_duets += 1
	if _duets < interval:
		return false
	_duets = 0
	return true
