extends RefCounted

const LESSONS := [
	{
		"title": "Steer and release",
		"touch": "Hold the beam. Slide right. When the dotted landing turns mint, lift your finger.",
		"keys": "Drag until the outline turns mint, then let go. Or use Left / Right and Space.",
		"result": "Or tap empty space to aim both motors. Tap the beam to let go.",
		"start": Vector2(82, 128), "exit": 224, "gap": Vector2(143, 167),
		"crane": {"x": 109, "width": 58, "cable": 34},
		"moves": [[160, "RIGHT", 0.62]],
	},
	{
		"title": "Clear the post",
		"touch": "Hold the hook. Slide up, then left. Let the swing settle before lifting off.",
		"keys": "Use Up and Down to winch. Lift above the post before moving left.",
		"result": "A slack cable has to tighten before it can lift. The beam still swings after you brake.",
		"start": Vector2(82, 128), "exit": 226, "gap": Vector2(121, 147),
		"crane": {"x": 215, "width": 46, "cable": 50}, "stop": Rect2(179, 90, 8, 7),
		"moves": [[254, "RIGHT", 0.64]],
	},
	{
		"title": "Read the runner",
		"touch": "Watch the visor. The runner jumps the first gap. Cover the landing.",
		"keys": "Watch the visor. The runner jumps the first gap. Catch the landing.",
		"result": "The visor shows the next move, not the answer. Even a lopsided bridge can work.",
		"start": Vector2(82, 128), "exit": 226, "gap": Vector2(147, 175),
		"crane": {"x": 118, "width": 48, "cable": 32},
		"leap": Vector2(110, 130), "moves": [[147, "RIGHT", 0.70], [183, "JUMP", 1.25]],
	},
	{
		"title": "Mind the door",
		"touch": "WAIT gives you time to aim. The signal opens the door. The striped floor slides away.",
		"keys": "WAIT gives you time to aim. The signal opens the door. The striped floor slides away.",
		"result": "After dropping, tap each note on the visor mark for a duet. Missing one never costs a life.",
		"start": Vector2(82, 128), "exit": 226, "gap": Vector2(140, 168),
		"crane": {"x": 112, "width": 50, "cable": 34}, "hatch": 91,
		"gate": {"x": 110, "y": 128, "facing": 1, "start": 62, "finish": 126},
		"moves": [[30, "RIGHT", 0.625], [62, "WAIT", 0.0], [126, "RIGHT", 0.68]],
	},
	{
		"title": "A gust of wind",
		"touch": "The wind blows right. Aim a little left and watch the curved path.",
		"keys": "The wind blows right. Aim a little left and watch the curved path.",
		"result": "Yellow marks show where a jump starts. Milo changes the dance on each try.",
		"start": Vector2(82, 128), "exit": 226, "gap": Vector2(145, 173),
		"crane": {"x": 109, "width": 48, "cable": 31}, "draft": 48,
		"moves": [[145, "RIGHT", 0.72]],
	},
	{
		"title": "The return trip",
		"touch": "The red plate raises its own bridge. Cover the left gap for the turn back.",
		"keys": "The red plate raises its own bridge. Cover the left gap for the turn back.",
		"result": "Practice has its own rescues and lives. Pause to retry, or press R.",
		"start": Vector2(154, 128), "exit": 82, "gap": Vector2(110, 138),
		"crane": {"x": 192, "width": 48, "cable": 36},
		"tray": Vector2(194, 214), "plate": Vector2(162, 188),
		"moves": [[106, "RIGHT", 0.88], [192, "LEFT", -0.90]],
	},
	{
		"title": "Ride the beam",
		"touch": "Tap the pale ring. Keep the beam attached.",
		"keys": "Click the pale ring. Keep the beam attached.",
		"result": "The beam stayed on the cable. When the robot reached the lip, it climbed up.",
		"start": Vector2(98, 128), "exit": 184, "exit_y": 108, "gap": Vector2(104, 230),
		"crane": {"x": 140, "width": 28, "cable": 65},
		"transfer": Vector2(195, 61),
		"shelves": [Rect2(180, 108, 35, 8)],
		"moves": [[24, "JUMP", 1.5, 117], [59, "WAIT", 0.0]],
	},
]

const CABLE_LESSON := 6


static func room(index: int, portrait: bool) -> Dictionary:
	var floors := [LESSONS[index].duplicate(true)]
	if portrait and index == CABLE_LESSON - 1:
		var left := {
			"start": Vector2(224, 128), "exit": 82, "gap": Vector2(141, 165),
			"crane": {"x": 197, "width": 58, "cable": 34},
			"moves": [[160, "LEFT", -0.62]],
		}
		var last := {
			"start": Vector2(82, 128), "exit": 224, "gap": Vector2(124, 148),
			"crane": {"x": 185, "width": 56, "cable": 34},
			"moves": [[160, "RIGHT", 0.62]],
		}
		floors.append_array([left, LESSONS[0].duplicate(true), last])
	for landing: Dictionary in floors:
		landing.merge({"zone": "home", "id": "L01", "hint": "", "robots": true})
		if portrait:
			landing.crane.rise = 25
			landing.crane.cable += 25
	var room := {
		"id": "L01", "zone": "home", "title": LESSONS[index].title, "line": "",
		"pitch": -264 if floors.size() > 1 else 0, "floors": floors, "robots": true,
		"paired": floors.size() > 1,
	}
	return room
