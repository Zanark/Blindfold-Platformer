extends RefCounted

const IDS: Array[String] = ["L01", "L04", "L05", "L06"]

# Frozen BP-13 layout rows. Coordinates are logical pixels, not art placements.
const _LAYOUTS := {
	"L01": {
		"id": "L01",
		"decks": [[0, 128, 112], [160, 320, 112]],
		"exit": [304, 112],
		"boxes": {"B1": ["rack", 72, 56]},
		"tell": "Last stripe at x112. One unambiguous target. The star fragment exits into the drain only after contact.",
	},
	"L04": {
		"id": "L04",
		"decks": [[0, 128, 96], [216, 320, 96]],
		"exit": [304, 96],
		"boxes": {"B1": ["rack", 88, 56]},
		"tell": "Show the far girder above the fall line; leave room around (152,112). The overhead hat is not a ceiling.",
	},
	"L05": {
		"id": "L05",
		"decks": [[0, 80, 96], [128, 176, 96], [264, 320, 96]],
		"exit": [304, 96],
		"boxes": {"B1": ["rack", 40, 48], "B2": ["timed", 184, 116, 320]},
		"tray": {"pads": [[184, 116]], "dock_x": 248, "speed": 0.5},
		"glass_x": 232,
		"tell": "Reveal the loaded chute before play. Ghost the pending descent at t284; solid automatic dispatch at t320. Leave the upper bank and lower locker simultaneously visible.",
	},
	"L06": {
		"id": "L06",
		"decks": [[0, 176, 96], [264, 320, 96]],
		"exit": [304, 96],
		"boxes": {"B1": ["rack", 96, 48]},
		"tray": {"pads": [[184, 116]], "dock_x": 248, "speed": 0.5},
		"glass_x": 232,
		"tell": "Match L05 at and beyond x128 but remove the chute. Last stripe x176; box and tray remain separately identifiable before the glass.",
	},
}


func get_layout(id: String) -> Dictionary:
	var layout: Dictionary = _LAYOUTS.get(id, {})
	return layout.duplicate(true)
