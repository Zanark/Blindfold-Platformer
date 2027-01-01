extends RefCounted

const EASY := "Easy"
const NORMAL := "Normal"
const HARD := "Hard"
const MODES := [EASY, NORMAL, HARD]
const CRANE_USES := 3


static func next(mode: String) -> String:
	return MODES[(MODES.find(mode) + 1) % MODES.size()]
