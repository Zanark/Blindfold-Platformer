extends RefCounted

const Rig = preload("res://simulation/TowerRig.gd")
# Keep both rigs in their own coordinates. The tower snakes across two
# adjacent bays, then changes height at the outside end of that pair.
const BAY := 208
const BELT_TICKS := 68
const RIDE_TICKS := 112
const SHAFTS := ["ladder", "pulley", "lift"]


static func span(room: Dictionary) -> int:
	var first: Dictionary = room.floors.front()
	return BAY if first.exit > first.start.x else -BAY


static func offset(room: Dictionary, index: int) -> Vector2i:
	if not room.get("paired", false):
		return Vector2i(room.get("run", 0), room.pitch) * index
	var column := ((index + 1) >> 1) % 2
	return Vector2i(column * span(room), (index >> 1) * room.pitch)


static func extent(room: Dictionary) -> Vector2i:
	var last := offset(room, room.floors.size() - 1)
	if room.get("paired", false):
		last.x = span(room)
	return last


static func link(room: Dictionary, index: int) -> String:
	if index < 0 or index + 1 >= room.floors.size():
		return ""
	if not room.get("paired", false):
		return "tram" if room.get("run", 0) != 0 else "lift"
	if index % 2 == 0:
		return "belt"
	return SHAFTS[(str(room.id).to_int() - 1 + (index >> 1)) % SHAFTS.size()]


static func duration(room: Dictionary, index: int) -> int:
	return BELT_TICKS if room.get("paired", false) and index % 2 == 0 else RIDE_TICKS


static func rungs(room: Dictionary, index: int) -> int:
	var rise: float = room.pitch + room.floors[index + 1].start.y - Rig.DECK
	return maxi(1, roundi(absf(rise) / 12.0))


static func progress(room: Dictionary, index: int, tick: int) -> float:
	if tick < 0:
		return 0.0
	var t := float(tick) / duration(room, index)
	if link(room, index) == "ladder":
		var count := rungs(room, index)
		var step := t * count
		return (floorf(step) + smoothstep(0.0, 1.0, fmod(step, 1.0))) / count
	return smoothstep(0.0, 1.0, t)
