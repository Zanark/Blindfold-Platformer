extends RefCounted

const IDS: Array[String] = [
	"L01", "L02", "L03", "L04", "L05", "L06", "L07", "L08", "L09", "L10",
	"L11", "L12", "L13", "L14", "L15", "L16", "L17", "L18", "L19", "L20",
	"L21", "L22", "L23", "L24", "L25", "L26", "L27", "L28", "L29", "L30",
]

# The brothers' story is shared. The two courses have independent clocks and geometry.
const STORY := {
	"L01": ["home", "One Hop Out", "Kai: He still thinks he's dancing on our rug."],
	"L02": ["home", "Outer Walk", "The ferry has the bridge. Milo's stuck on the outer walk."],
	"L03": ["home", "Big Brother", "Kai: Spectator mode. Of course there's no pause button."],
	"L04": ["works", "All Stop", "Kai: I could almost touch him. Then I hit the wire."],
	"L05": ["works", "Double Back", "Milo: Again!    Foreman: He means the dance, right?"],
	"L06": ["works", "High Hook", "Kai taps twice on the controls. Their secret knock."],
	"L07": ["works", "End of the Jib", "The beams run along Milo's walk. None reach Kai's side."],
	"L08": ["sewer", "Flood Channel", "Kai: MILO!    Pipe: MILO!    Kai: Not you."],
	"L09": ["sewer", "Pipe Music", "Kai tries their knock on the handrail."],
	"L10": ["sewer", "High Water", "Two taps come back through the pipe. An echo?"],
	"L11": ["sewer", "Echo Bend", "This time there's a third tap."],
	"L12": ["sewer", "Little Drummer", "Kai grins. His little brother always adds one."],
	"L13": ["plant", "Pump House", "Milo: I hired a drummer.    Kai: That's a pump."],
	"L14": ["plant", "Blue Sleeve", "Kai's blue sleeve is wet to the elbow."],
	"L15": ["plant", "Dry Socks", "Milo's socks are bone dry. Kai would like to file a complaint."],
	"L16": ["plant", "Daylight", "The water sinks. Both walks lead back into the sun."],
	"L17": ["return", "Front Steps", "Across the channel, Kai can see their door."],
	"L18": ["return", "Last Ferry", "The ferry's still passing. Milo isn't waiting."],
	"L19": ["return", "Still Raised", "Kai: The two walks meet at our back balcony. Over the roofs!"],
	"L20": ["market", "Market Bells", "Milo: Now for my impression of my big brother dancing."],
	"L21": ["market", "Awning Drum", "One knee moves.    Kai: I use both knees."],
	"L22": ["market", "The Eaves", "Kai spots their roof above the stalls."],
	"L23": ["roof", "Twin Shadows", "Their shadows reach each other first."],
	"L24": ["roof", "Gutter Duet", "Kai taps twice. Three steps rattle the gutter."],
	"L25": ["roof", "Rain Keys", "Every wet tile squeaks in a different key."],
	"L26": ["roof", "Window Light", "One warm square of light. Their bedroom."],
	"L27": ["garden", "Six Kais", "Six Kais in the glass. Not one of them on the right side."],
	"L28": ["garden", "The Last Pane", "Two taps on the glass. Three from the other side."],
	"L29": ["garden", "Back Balcony", "Opposite ends of one balcony. Almost close enough."],
	"L30": ["bedroom", "One Step Home", "Kai takes Milo's hand. Visor up. Home."],
}

# Inputs are examples, not win conditions. Keep them next to the crossing they exercise.
const LANDSCAPE := {
	"L01": {
		"start": Vector2(38, 128), "exit": 258, "gap": Vector2(138, 168),
		"crane": {"x": 111, "cable": 34, "width": 58},
		"moves": [[68, "RIGHT", 0.90]],
		"inputs": [[0, Vector2(153, 34)], [104, "RELEASE"]],
	},
	"L02": {
		"start": Vector2(251, 128), "exit": 55, "gap": Vector2(137, 171),
		"crane": {"x": 218, "cable": 42, "width": 52},
		"moves": [[78, "LEFT", -0.66]],
		"inputs": [[0, Vector2(154, 42)], [144, "RELEASE"]],
	},
	"L03": {
		"start": Vector2(37, 128), "exit": 258, "gap": Vector2(153, 185),
		"crane": {"x": 120, "cable": 28, "width": 50},
		"leap": Vector2(108, 142),
		"moves": [[69, "RIGHT", 0.75], [155, "JUMP", 1.50]],
		"inputs": [[0, Vector2(169, 28)], [136, "RELEASE"]],
	},
	"L04": {
		"start": Vector2(32, 94), "exit": 254, "gap": Vector2(124, 156),
		"crane": {"x": 227, "cable": 52, "width": 50},
		"balcony": Rect2(0, 94, 104, 10), "stop": Rect2(180, 90, 8, 7),
		"moves": [[172, "RIGHT", 1.20], [232, "DROP", 1.20]],
		"inputs": [[0, Vector2(227, 17)], [48, Vector2(140, 17)], [188, "RELEASE"]],
	},
	"L05": {
		"start": Vector2(154, 128), "exit": 38, "gap": Vector2(91, 123),
		"crane": {"x": 185, "cable": 39, "width": 48},
		"tray": Vector2(194, 222), "plate": Vector2(162, 188),
		"moves": [[54, "RIGHT", 1.0], [144, "LEFT", -1.0], [216, "JUMP", -1.50]],
		"inputs": [[0, Vector2(107, 39)], [175, "RELEASE"]],
	},
	"L06": {
		"start": Vector2(257, 128), "exit": 35, "gap": Vector2(146, 180),
		"crane": {"x": 85, "cable": 45, "width": 48},
		"stop": Rect2(117, 89, 8, 7), "leap": Vector2(76, 102),
		"moves": [[168, "LEFT", -1.05], [289, "JUMP", -1.55]],
		"inputs": [[0, Vector2(85, 19)], [47, Vector2(163, 19)], [186, "RELEASE"]],
	},
	"L07": {
		"start": Vector2(40, 128), "exit": 75, "gap": Vector2(175, 205),
		"crane": {"x": 104, "cable": 38, "width": 46},
		"stop": Rect2(142, 92, 8, 7),
		"tray": Vector2(96, 122), "plate": Vector2(48, 70),
		"moves": [[121, "RIGHT", 1.20], [289, "LEFT", -1.15]],
		"inputs": [[0, Vector2(104, 18)], [38, Vector2(190, 18)], [180, "RELEASE"]],
	},
	"L08": {
		"start": Vector2(42, 92), "exit": 262, "gap": Vector2(126, 154),
		"crane": {"x": 208, "cable": 31, "width": 48},
		"balcony": Rect2(0, 92, 109, 10), "leap": Vector2(202, 230),
		"moves": [[116, "RIGHT", 1.0], [182, "DROP", 1.45], [230, "JUMP", 1.30]],
		"inputs": [[0, Vector2(140, 31)], [138, "RELEASE"]],
	},
	"L09": {
		"start": Vector2(259, 128), "exit": 38, "gap": Vector2(83, 113),
		"crane": {"x": 174, "cable": 29, "width": 42},
		"tray": Vector2(192, 217), "plate": Vector2(232, 252), "leap": Vector2(139, 168),
		"moves": [[88, "LEFT", -1.10], [161, "JUMP", -1.75]],
		"inputs": [[0, Vector2(98, 29)], [158, "RELEASE"]],
	},
	"L10": {
		"start": Vector2(32, 128), "exit": 254, "gap": Vector2(139, 173),
		"crane": {"x": 230, "cable": 46, "width": 46},
		"leap": Vector2(93, 120), "stop": Rect2(193, 84, 8, 7),
		"moves": [[118, "RIGHT", 1.0], [170, "JUMP", 1.65]],
		"inputs": [[0, Vector2(230, 15)], [48, Vector2(156, 15)], [169, "RELEASE"]],
	},
	"L11": {
		"start": Vector2(131, 128), "exit": 38, "gap": Vector2(76, 106),
		"crane": {"x": 201, "cable": 42, "width": 44},
		"stop": Rect2(128, 88, 8, 7), "leap": Vector2(163, 194),
		"moves": [[68, "RIGHT", 1.05], [90, "JUMP", 1.35],
			[161, "LEFT", -1.10], [200, "JUMP", -1.50]],
		"inputs": [[0, Vector2(201, 16)], [40, Vector2(91, 16)], [201, "RELEASE"]],
	},
	"L12": {
		"start": Vector2(105, 128), "exit": 260, "gap": Vector2(168, 202),
		"crane": {"x": 121, "cable": 30, "width": 48},
		"tray": Vector2(113, 139), "plate": Vector2(69, 90),
		"moves": [[50, "LEFT", -1.05], [98, "RIGHT", 1.25], [155, "JUMP", 1.34]],
		"inputs": [[0, Vector2(185, 30)], [142, "RELEASE"]],
	},
	"L13": {
		"start": Vector2(248, 128), "exit": 216, "gap": Vector2(122, 154),
		"crane": {"x": 222, "cable": 45, "width": 50},
		"stop": Rect2(191, 94, 8, 7),
		"moves": [[173, "LEFT", -1.15], [309, "RIGHT", 1.20]],
		"inputs": [[0, Vector2(222, 21)], [43, Vector2(138, 21)], [186, "RELEASE"]],
	},
	"L14": {
		"start": Vector2(54, 84), "exit": 250, "gap": Vector2(135, 169),
		"crane": {"x": 232, "cable": 43, "width": 48},
		"balcony": Rect2(0, 84, 119, 10), "stop": Rect2(193, 92, 8, 7),
		"moves": [[156, "RIGHT", 1.20], [210, "DROP", 1.45]],
		"inputs": [[0, Vector2(232, 18)], [41, Vector2(152, 18)], [176, "RELEASE"]],
	},
	"L15": {
		"start": Vector2(247, 128), "exit": 44, "gap": Vector2(167, 199),
		"crane": {"x": 123, "cable": 37, "width": 50},
		"tray": Vector2(81, 109), "plate": Vector2(133, 153),
		"moves": [[132, "LEFT", -0.98]],
		"inputs": [[0, Vector2(183, 37)], [132, "RELEASE"]],
	},
	"L16": {
		"start": Vector2(42, 128), "exit": 251, "gap": Vector2(184, 214),
		"crane": {"x": 132, "cable": 26, "width": 46},
		"tray": Vector2(92, 120), "plate": Vector2(52, 69), "leap": Vector2(149, 169),
		"moves": [[64, "RIGHT", 1.05], [150, "JUMP", 1.55]],
		"inputs": [[0, Vector2(199, 26)], [139, "RELEASE"]],
	},
	"L17": {
		"start": Vector2(248, 128), "exit": 46, "gap": Vector2(132, 162),
		"crane": {"x": 209, "cable": 39, "width": 50},
		"leap": Vector2(181, 207),
		"moves": [[104, "LEFT", -0.80], [142, "JUMP", -1.65]],
		"inputs": [[0, Vector2(147, 39)], [137, "RELEASE"]],
	},
	"L18": {
		"start": Vector2(84, 88), "exit": 252, "gap": Vector2(140, 174),
		"crane": {"x": 226, "cable": 42, "width": 50},
		"balcony": Rect2(0, 88, 126, 10),
		"moves": [[62, "LEFT", -1.0], [102, "RIGHT", 1.0], [183, "DROP", 1.30]],
		"inputs": [[0, Vector2(157, 42)], [142, "RELEASE"]],
	},
	"L19": {
		"start": Vector2(164, 128), "exit": 254, "gap": Vector2(182, 212),
		"crane": {"x": 106, "cable": 38, "width": 48},
		"stop": Rect2(147, 94, 8, 7),
		"tray": Vector2(77, 106), "plate": Vector2(113, 140),
		"moves": [[78, "LEFT", -0.95], [181, "RIGHT", 1.25]],
		"inputs": [[0, Vector2(106, 21)], [44, Vector2(197, 21)], [188, "RELEASE"]],
	},
	"L20": {
		"start": Vector2(208, 128), "exit": 40, "gap": Vector2(128, 158),
		"crane": {"x": 88, "cable": 38, "width": 52},
		"leap": Vector2(178, 201),
		"moves": [[75, "RIGHT", 0.90], [120, "LEFT", -1.35], [144, "JUMP", -1.55]],
		"inputs": [[0, Vector2(143, 38)], [130, "RELEASE"]],
	},
	"L21": {
		"start": Vector2(39, 92), "exit": 256, "gap": Vector2(156, 188),
		"crane": {"x": 224, "cable": 34, "width": 48},
		"balcony": Rect2(0, 92, 98, 10), "leap": Vector2(109, 135),
		"moves": [[91, "RIGHT", 1.0], [143, "JUMP", 1.45]],
		"inputs": [[0, Vector2(172, 34)], [128, "RELEASE"]],
	},
	"L22": {
		"start": Vector2(37, 128), "exit": 257, "gap": Vector2(124, 156),
		"crane": {"x": 218, "cable": 39, "width": 50},
		"stop": Rect2(179, 90, 8, 7), "leap": Vector2(202, 224),
		"tray": Vector2(93, 111), "plate": Vector2(54, 79),
		"moves": [[134, "RIGHT", 1.0], [279, "JUMP", 1.30]],
		"inputs": [[0, Vector2(218, 18)], [40, Vector2(140, 18)], [171, "RELEASE"]],
	},
	"L23": {
		"start": Vector2(251, 128), "exit": 43, "gap": Vector2(116, 146),
		"crane": {"x": 238, "cable": 41, "width": 50},
		"stop": Rect2(198, 91, 8, 7), "leap": Vector2(159, 184),
		"moves": [[168, "LEFT", -1.0], [225, "JUMP", -1.46]],
		"inputs": [[0, Vector2(238, 18)], [45, Vector2(131, 18)], [181, "RELEASE"]],
	},
	"L24": {
		"start": Vector2(42, 128), "exit": 257, "gap": Vector2(134, 164),
		"crane": {"x": 201, "cable": 33, "width": 48},
		"leap": Vector2(204, 230),
		"moves": [[114, "RIGHT", 1.20], [239, "LEFT", -1.15],
			[313, "RIGHT", 1.45], [370, "JUMP", 1.20]],
		"inputs": [[0, Vector2(149, 33)], [132, "RELEASE"]],
	},
	"L25": {
		"start": Vector2(262, 128), "exit": 44, "gap": Vector2(104, 136),
		"crane": {"x": 176, "cable": 43, "width": 48},
		"tray": Vector2(170, 194), "plate": Vector2(213, 247),
		"moves": [[69, "LEFT", -0.98], [158, "JUMP", -1.28]],
		"inputs": [[0, Vector2(120, 43)], [121, "RELEASE"]],
	},
	"L26": {
		"start": Vector2(36, 92), "exit": 254, "gap": Vector2(116, 148),
		"crane": {"x": 191, "cable": 30, "width": 52},
		"balcony": Rect2(0, 92, 100, 10),
		"tray": Vector2(204, 230), "plate": Vector2(162, 184),
		"moves": [[101, "RIGHT", 1.0], [164, "DROP", 1.48]],
		"inputs": [[0, Vector2(132, 30)], [132, "RELEASE"]],
	},
	"L27": {
		"start": Vector2(255, 128), "exit": 43, "gap": Vector2(156, 184),
		"crane": {"x": 86, "cable": 45, "width": 54},
		"stop": Rect2(121, 95, 8, 7),
		"moves": [[170, "LEFT", -1.05]],
		"inputs": [[0, Vector2(86, 24)], [42, Vector2(170, 24)], [144, "RELEASE"]],
	},
	"L28": {
		"start": Vector2(47, 128), "exit": 253, "gap": Vector2(160, 190),
		"crane": {"x": 130, "cable": 32, "width": 50},
		"leap": Vector2(127, 149),
		"moves": [[50, "RIGHT", 1.10], [90, "LEFT", -0.90],
			[120, "RIGHT", 1.0], [167, "JUMP", 1.50]],
		"inputs": [[0, Vector2(175, 32)], [128, "RELEASE"]],
	},
	"L29": {
		"start": Vector2(248, 128), "exit": 44, "gap": Vector2(145, 173),
		"crane": {"x": 215, "cable": 40, "width": 52},
		"tray": Vector2(84, 110), "plate": Vector2(123, 139),
		"moves": [[117, "LEFT", -0.75]],
		"inputs": [[0, Vector2(159, 40)], [141, "RELEASE"]],
	},
	"L30": {
		"start": Vector2(64, 128), "exit": 238, "gap": Vector2(144, 168),
		"crane": {"x": 119, "cable": 30, "width": 58},
		"moves": [[126, "RIGHT", 0.68]],
		"inputs": [[0, Vector2(156, 30)], [108, "RELEASE"]],
	},
}

# A lift joins each exit to the next start at the same x. Negative pitch climbs.
const TOWER := {
	"L01": {"pitch": -274, "floors": [
		{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(132, 158),
			"crane": {"x": 105, "rise": 26, "cable": 60, "width": 54},
			"moves": [[126, "RIGHT", 0.62]],
			"inputs": [[0, Vector2(145, 60)], [137, "RELEASE"]],
		},
		{
			"start": Vector2(226, 128), "exit": 82, "gap": Vector2(149, 177),
			"crane": {"x": 204, "rise": 40, "cable": 82, "width": 52},
			"moves": [[132, "LEFT", -0.60]],
			"inputs": [[0, Vector2(163, 82)], [158, "RELEASE"]],
		},
	]},
	"L02": {"pitch": 268, "floors": [
		{
			"start": Vector2(226, 128), "exit": 82, "gap": Vector2(126, 154),
			"crane": {"x": 198, "rise": 24, "cable": 61, "width": 48},
			"moves": [[102, "LEFT", -0.65]],
			"inputs": [[0, Vector2(140, 61)], [157, "RELEASE"]],
		},
		{
			"start": Vector2(82, 84), "exit": 226, "gap": Vector2(145, 173),
			"crane": {"x": 203, "rise": 42, "cable": 62, "width": 48},
			"balcony": Rect2(0, 84, 125, 10),
			"moves": [[159, "RIGHT", 1.18], [195, "DROP", 1.18]],
			"inputs": [[0, Vector2(159, 62)], [158, "RELEASE"]],
		},
	]},
	"L03": {"pitch": -252, "floors": [
		{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(147, 175),
			"crane": {"x": 118, "rise": 34, "cable": 62, "width": 48},
			"leap": Vector2(110, 130),
			"moves": [[102, "RIGHT", 0.70], [138, "JUMP", 1.25]],
			"inputs": [[0, Vector2(161, 62)], [137, "RELEASE"]],
		},
		{
			"start": Vector2(226, 128), "exit": 82, "gap": Vector2(124, 154),
			"crane": {"x": 182, "rise": 43, "cable": 75, "width": 46},
			"leap": Vector2(171, 195),
			"moves": [[126, "LEFT", -0.85], [156, "JUMP", -1.40]],
			"inputs": [[0, Vector2(139, 75)], [152, "RELEASE"]],
		},
	]},
	"L04": {"pitch": 278, "floors": [
		{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(120, 148),
			"crane": {"x": 214, "rise": 23, "cable": 72, "width": 46},
			"stop": Rect2(179, 91, 8, 7),
			"moves": [[212, "RIGHT", 0.70]],
			"inputs": [[0, Vector2(214, 36)], [55, Vector2(134, 36)], [201, "RELEASE"]],
		},
		{
			"start": Vector2(226, 128), "exit": 82, "gap": Vector2(156, 184),
			"crane": {"x": 97, "rise": 33, "cable": 83, "width": 48},
			"stop": Rect2(127, 90, 8, 7),
			"moves": [[226, "LEFT", -0.75]],
			"inputs": [[0, Vector2(97, 40)], [65, Vector2(170, 40)], [202, "RELEASE"]],
		},
	]},
	"L05": {"pitch": -257, "floors": [
		{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(144, 172),
			"crane": {"x": 110, "rise": 25, "cable": 52, "width": 46},
			"moves": [[100, "RIGHT", 0.70]],
			"inputs": [[0, Vector2(158, 52)], [137, "RELEASE"]],
		},
		{
			"start": Vector2(226, 128), "exit": 82, "gap": Vector2(112, 140),
			"crane": {"x": 187, "rise": 38, "cable": 72, "width": 48},
			"tray": Vector2(176, 196), "plate": Vector2(211, 224),
			"moves": [[108, "LEFT", -0.68], [196, "JUMP", -0.95]],
			"inputs": [[0, Vector2(126, 72)], [180, "RELEASE"]],
		},
		{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(161, 191),
			"crane": {"x": 124, "rise": 22, "cable": 60, "width": 46},
			"leap": Vector2(132, 149),
			"moves": [[46, "RIGHT", 1.0], [88, "LEFT", -0.75],
				[128, "RIGHT", 0.95], [164, "JUMP", 1.16]],
			"inputs": [[0, Vector2(176, 60)], [154, "RELEASE"]],
		},
	]},
	"L06": {"pitch": -268, "floors": [
		{
			"start": Vector2(226, 128), "exit": 82, "gap": Vector2(113, 143),
			"crane": {"x": 192, "rise": 32, "cable": 61, "width": 46},
			"tray": Vector2(168, 192), "plate": Vector2(199, 219),
			"moves": [[100, "LEFT", -0.80]],
			"inputs": [[0, Vector2(128, 61)], [146, "RELEASE"]],
		},
		{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(146, 174),
			"crane": {"x": 95, "rise": 40, "cable": 75, "width": 44},
			"stop": Rect2(124, 89, 8, 7),
			"moves": [[194, "RIGHT", 0.82]],
			"inputs": [[0, Vector2(95, 46)], [49, Vector2(160, 46)], [184, "RELEASE"]],
		},
	]},
	"L07": {"pitch": -282, "floors": [
		{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(119, 149),
			"crane": {"x": 184, "rise": 20, "cable": 52, "width": 46},
			"leap": Vector2(176, 195),
			"moves": [[146, "RIGHT", 0.76], [249, "JUMP", 1.0]],
			"inputs": [[0, Vector2(134, 52)], [140, "RELEASE"]],
		},
		{
			"start": Vector2(226, 128), "exit": 82, "gap": Vector2(130, 162),
			"crane": {"x": 106, "rise": 37, "cable": 65, "width": 46},
			"leap": Vector2(173, 190),
			"moves": [[66, "LEFT", -0.82], [102, "RIGHT", 0.66],
				[133, "LEFT", -1.20], [151, "JUMP", -1.18]],
			"inputs": [[0, Vector2(146, 65)], [140, "RELEASE"]],
		},
		{
			"start": Vector2(82, 93), "exit": 226, "gap": Vector2(136, 166),
			"crane": {"x": 216, "rise": 28, "cable": 69, "width": 44},
			"balcony": Rect2(0, 93, 119, 10), "stop": Rect2(184, 89, 8, 7),
			"moves": [[196, "RIGHT", 1.0], [232, "DROP", 1.55]],
			"inputs": [[0, Vector2(216, 40)], [46, Vector2(151, 40)], [186, "RELEASE"]],
		},
	]},
	"L08": {"pitch": 288, "floors": [
		{
			"start": Vector2(226, 128), "exit": 82, "gap": Vector2(145, 177),
			"crane": {"x": 94, "rise": 30, "cable": 64, "width": 46},
			"stop": Rect2(126, 84, 8, 7),
			"moves": [[178, "LEFT", -0.87]],
			"inputs": [[0, Vector2(94, 44)], [39, Vector2(161, 44)], [171, "RELEASE"]],
		},
		{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(118, 144),
			"crane": {"x": 198, "rise": 39, "cable": 68, "width": 46},
			"tray": Vector2(186, 208), "plate": Vector2(155, 171),
			"moves": [[176, "RIGHT", 0.88]],
			"inputs": [[0, Vector2(131, 68)], [148, "RELEASE"]],
		},
	]},
	"L09": {"pitch": 270, "floors": [
		{
			"start": Vector2(82, 82), "exit": 226, "gap": Vector2(121, 151),
			"crane": {"x": 183, "rise": 40, "cable": 64, "width": 44},
			"balcony": Rect2(0, 82, 105, 10), "leap": Vector2(176, 194),
			"moves": [[155, "RIGHT", 1.0], [177, "DROP", 1.25], [226, "JUMP", 1.04]],
			"inputs": [[0, Vector2(136, 64)], [140, "RELEASE"]],
		},
		{
			"start": Vector2(226, 128), "exit": 82, "gap": Vector2(109, 137),
			"crane": {"x": 168, "rise": 23, "cable": 59, "width": 44},
			"tray": Vector2(159, 179), "plate": Vector2(206, 221),
			"moves": [[97, "LEFT", -0.95], [155, "JUMP", -1.14]],
			"inputs": [[0, Vector2(123, 59)], [147, "RELEASE"]],
		},
		{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(158, 186),
			"crane": {"x": 97, "rise": 35, "cable": 72, "width": 42},
			"stop": Rect2(130, 89, 8, 7),
			"moves": [[98, "RIGHT", 0.90], [136, "LEFT", -0.80], [166, "RIGHT", 1.40]],
			"inputs": [[0, Vector2(97, 47)], [45, Vector2(172, 47)], [170, "RELEASE"]],
		},
	]},
	"L10": {"pitch": 294, "floors": [
		{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(134, 164),
			"crane": {"x": 214, "rise": 30, "cable": 72, "width": 42},
			"leap": Vector2(106, 121), "stop": Rect2(184, 87, 8, 7),
			"moves": [[161, "RIGHT", 0.80], [187, "JUMP", 1.07]],
			"inputs": [[0, Vector2(214, 43)], [45, Vector2(149, 43)], [159, "RELEASE"]],
		},
		{
			"start": Vector2(226, 128), "exit": 82, "gap": Vector2(115, 145),
			"crane": {"x": 196, "rise": 42, "cable": 82, "width": 42},
			"stop": Rect2(157, 87, 8, 7),
			"tray": Vector2(174, 193), "plate": Vector2(203, 221),
			"moves": [[154, "LEFT", -1.03]],
			"inputs": [[0, Vector2(196, 51)], [50, Vector2(130, 51)], [175, "RELEASE"]],
		},
		{
			"start": Vector2(82, 87), "exit": 226, "gap": Vector2(130, 162),
			"crane": {"x": 212, "rise": 24, "cable": 65, "width": 42},
			"balcony": Rect2(0, 87, 113, 10), "stop": Rect2(177, 82, 8, 7),
			"moves": [[161, "RIGHT", 1.0], [191, "DROP", 1.40]],
			"inputs": [[0, Vector2(212, 41)], [47, Vector2(146, 41)], [159, "RELEASE"]],
		},
	]},
	"L11": {"pitch": 252, "floors": [
		{
			"start": Vector2(226, 128), "exit": 82, "gap": Vector2(138, 168),
			"crane": {"x": 92, "rise": 30, "cable": 68, "width": 42},
			"leap": Vector2(179, 200), "stop": Rect2(119, 85, 8, 7),
			"moves": [[106, "LEFT", -0.85], [130, "RIGHT", 0.72],
				[150, "LEFT", -0.90], [171, "JUMP", -1.15]],
			"inputs": [[0, Vector2(92, 40)], [46, Vector2(153, 40)], [153, "RELEASE"]],
		},
		{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(160, 190),
			"crane": {"x": 114, "rise": 40, "cable": 51, "width": 44},
			"leap": Vector2(111, 129),
			"moves": [[42, "RIGHT", 0.75], [70, "JUMP", 0.96],
				[122, "LEFT", -0.90], [129, "JUMP", -1.10],
				[181, "RIGHT", 1.0], [188, "JUMP", 1.60]],
			"inputs": [[0, Vector2(175, 51)], [173, "RELEASE"]],
		},
		{
			"start": Vector2(226, 128), "exit": 82, "gap": Vector2(113, 147),
			"crane": {"x": 199, "rise": 34, "cable": 72, "width": 44},
			"stop": Rect2(156, 84, 8, 7),
			"tray": Vector2(169, 190), "plate": Vector2(204, 220),
			"moves": [[79, "LEFT", -0.86], [118, "RIGHT", 0.72],
				[152, "LEFT", -1.20], [192, "JUMP", -1.0]],
			"inputs": [[0, Vector2(199, 46)], [42, Vector2(130, 46)], [161, "RELEASE"]],
		},
	]},
	"L12": {"pitch": 246, "floors": [
		{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(146, 174),
			"crane": {"x": 117, "rise": 28, "cable": 64, "width": 46},
			"tray": Vector2(107, 126), "plate": Vector2(82, 97),
			"moves": [[102, "RIGHT", 0.76], [152, "JUMP", 1.0]],
			"inputs": [[0, Vector2(160, 64)], [131, "RELEASE"]],
		},
		{
			"start": Vector2(226, 128), "exit": 82, "gap": Vector2(136, 164),
			"crane": {"x": 199, "rise": 21, "cable": 54, "width": 46},
			"moves": [[130, "LEFT", -1.12], [198, "RIGHT", 0.78], [243, "LEFT", -1.40]],
			"inputs": [[0, Vector2(150, 54)], [140, "RELEASE"]],
		},
	]},
	"L13": {"pitch": -248, "floors": [
		{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(117, 145),
			"crane": {"x": 208, "rise": 28, "cable": 73, "width": 48},
			"stop": Rect2(170, 92, 8, 7),
			"moves": [[219, "RIGHT", 1.15]],
			"inputs": [[0, Vector2(208, 44)], [48, Vector2(131, 44)], [182, "RELEASE"]],
		},
		{
			"start": Vector2(226, 128), "exit": 82, "gap": Vector2(157, 185),
			"crane": {"x": 126, "rise": 35, "cable": 63, "width": 48},
			"leap": Vector2(104, 126),
			"moves": [[150, "LEFT", -0.75], [272, "JUMP", -0.90]],
			"inputs": [[0, Vector2(171, 63)], [130, "RELEASE"]],
		},
	]},
	"L14": {"pitch": -278, "floors": [
		{
			"start": Vector2(82, 82), "exit": 226, "gap": Vector2(141, 169),
			"crane": {"x": 204, "rise": 27, "cable": 58, "width": 48},
			"balcony": Rect2(0, 82, 122, 10),
			"moves": [[99, "LEFT", -0.50], [123, "RIGHT", 0.95], [177, "DROP", 1.40]],
			"inputs": [[0, Vector2(155, 58)], [144, "RELEASE"]],
		},
		{
			"start": Vector2(226, 128), "exit": 82, "gap": Vector2(116, 146),
			"crane": {"x": 211, "rise": 41, "cable": 85, "width": 46},
			"stop": Rect2(158, 95, 8, 7),
			"tray": Vector2(177, 197), "plate": Vector2(204, 223),
			"moves": [[174, "LEFT", -1.06]],
			"inputs": [[0, Vector2(211, 53)], [51, Vector2(131, 53)], [194, "RELEASE"]],
		},
		{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(146, 174),
			"crane": {"x": 201, "rise": 31, "cable": 52, "width": 50},
			"leap": Vector2(113, 132),
			"moves": [[124, "RIGHT", 1.0], [148, "JUMP", 1.25]],
			"inputs": [[0, Vector2(160, 52)], [142, "RELEASE"]],
		},
	]},
	"L15": {"pitch": -260, "floors": [
		{
			"start": Vector2(226, 128), "exit": 82, "gap": Vector2(134, 164),
			"crane": {"x": 102, "rise": 37, "cable": 69, "width": 50},
			"moves": [[74, "LEFT", -0.80], [114, "RIGHT", 0.75], [142, "LEFT", -1.10]],
			"inputs": [[0, Vector2(149, 69)], [136, "RELEASE"]],
		},
		{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(148, 180),
			"crane": {"x": 207, "rise": 32, "cable": 64, "width": 52},
			"tray": Vector2(107, 125), "plate": Vector2(82, 95),
			"moves": [[107, "RIGHT", 0.75]],
			"inputs": [[0, Vector2(164, 64)], [136, "RELEASE"]],
		},
	]},
	"L16": {"pitch": -284, "floors": [
		{
			"start": Vector2(226, 128), "exit": 82, "gap": Vector2(153, 181),
			"crane": {"x": 97, "rise": 29, "cable": 68, "width": 46},
			"stop": Rect2(132, 88, 8, 7), "leap": Vector2(106, 122),
			"moves": [[183, "LEFT", -0.90], [285, "JUMP", -1.0]],
			"inputs": [[0, Vector2(97, 43)], [46, Vector2(167, 43)], [180, "RELEASE"]],
		},
		{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(119, 147),
			"crane": {"x": 208, "rise": 28, "cable": 61, "width": 46},
			"leap": Vector2(179, 196),
			"moves": [[176, "RIGHT", 1.10], [249, "JUMP", 1.04]],
			"inputs": [[0, Vector2(133, 47)], [118, Vector2(133, 100)], [188, "RELEASE"]],
		},
		{
			"start": Vector2(226, 128), "exit": 82, "gap": Vector2(114, 142),
			"crane": {"x": 187, "rise": 37, "cable": 73, "width": 48},
			"tray": Vector2(184, 202), "plate": Vector2(207, 225),
			"moves": [[90, "LEFT", -0.70], [168, "JUMP", -0.98]],
			"inputs": [[0, Vector2(128, 73)], [167, "RELEASE"]],
		},
	]},
	"L17": {"pitch": 258, "floors": [
		{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(143, 175),
			"crane": {"x": 111, "rise": 23, "cable": 56, "width": 50},
			"leap": Vector2(109, 130),
			"moves": [[104, "RIGHT", 0.65], [139, "JUMP", 1.25]],
			"inputs": [[0, Vector2(159, 56)], [130, "RELEASE"]],
		},
		{
			"start": Vector2(226, 128), "exit": 82, "gap": Vector2(151, 177),
			"crane": {"x": 112, "rise": 42, "cable": 72, "width": 48},
			"tray": Vector2(90, 104), "plate": Vector2(119, 134),
			"moves": [[149, "LEFT", -0.85]],
			"inputs": [[0, Vector2(164, 72)], [139, "RELEASE"]],
		},
	]},
	"L18": {"pitch": 276, "floors": [
		{
			"start": Vector2(226, 128), "exit": 82, "gap": Vector2(118, 146),
			"crane": {"x": 205, "rise": 33, "cable": 75, "width": 50},
			"stop": Rect2(167, 93, 8, 7),
			"moves": [[141, "LEFT", -0.90]],
			"inputs": [[0, Vector2(205, 47)], [50, Vector2(132, 47)], [178, "RELEASE"]],
		},
		{
			"start": Vector2(82, 97), "exit": 226, "gap": Vector2(150, 182),
			"crane": {"x": 210, "rise": 24, "cable": 61, "width": 48},
			"balcony": Rect2(0, 97, 132, 10),
			"moves": [[129, "RIGHT", 1.0], [178, "DROP", 1.82]],
			"inputs": [[0, Vector2(166, 61)], [161, "RELEASE"]],
		},
	]},
	"L19": {"pitch": 288, "floors": [
		{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(159, 189),
			"crane": {"x": 116, "rise": 32, "cable": 65, "width": 48},
			"tray": Vector2(108, 126), "plate": Vector2(82, 102),
			"moves": [[61, "RIGHT", 0.77], [118, "LEFT", -0.76], [165, "RIGHT", 1.10]],
			"inputs": [[0, Vector2(174, 65)], [159, "RELEASE"]],
		},
		{
			"start": Vector2(226, 128), "exit": 82, "gap": Vector2(118, 148),
			"crane": {"x": 207, "rise": 38, "cable": 76, "width": 44},
			"leap": Vector2(170, 192), "stop": Rect2(157, 91, 8, 7),
			"moves": [[158, "LEFT", -0.85], [192, "JUMP", -1.50]],
			"inputs": [[0, Vector2(207, 51)], [47, Vector2(133, 51)], [174, "RELEASE"]],
		},
		{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(125, 151),
			"crane": {"x": 193, "rise": 22, "cable": 58, "width": 50},
			"moves": [[150, "RIGHT", 0.82], [251, "LEFT", -1.05], [281, "RIGHT", 1.35]],
			"inputs": [[0, Vector2(138, 58)], [137, "RELEASE"]],
		},
	]},
	"L20": {"pitch": -244, "floors": [
		{
			"start": Vector2(226, 128), "exit": 82, "gap": Vector2(122, 152),
			"crane": {"x": 185, "rise": 25, "cable": 65, "width": 50},
			"tray": Vector2(171, 192), "plate": Vector2(211, 225),
			"moves": [[111, "LEFT", -0.77], [172, "JUMP", -1.02]],
			"inputs": [[0, Vector2(137, 65)], [151, "RELEASE"]],
		},
		{
			"start": Vector2(82, 90), "exit": 226, "gap": Vector2(157, 183),
			"crane": {"x": 210, "rise": 37, "cable": 67, "width": 48},
			"balcony": Rect2(0, 90, 112, 10), "leap": Vector2(122, 140),
			"moves": [[128, "RIGHT", 1.0], [150, "JUMP", 1.15]],
			"inputs": [[0, Vector2(170, 67)], [151, "RELEASE"]],
		},
	]},
	"L21": {"pitch": -266, "floors": [
		{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(119, 147),
			"crane": {"x": 190, "rise": 34, "cable": 65, "width": 48},
			"tray": Vector2(178, 198), "plate": Vector2(157, 170),
			"moves": [[157, "RIGHT", 0.75]],
			"inputs": [[0, Vector2(133, 65)], [146, "RELEASE"]],
		},
		{
			"start": Vector2(226, 128), "exit": 82, "gap": Vector2(152, 178),
			"crane": {"x": 112, "rise": 32, "cable": 60, "width": 46},
			"leap": Vector2(105, 121),
			"moves": [[104, "LEFT", -0.70], [137, "RIGHT", 0.80],
				[159, "LEFT", -1.0], [241, "JUMP", -0.95]],
			"inputs": [[0, Vector2(165, 60)], [140, "RELEASE"]],
		},
	]},
	"L22": {"pitch": -284, "floors": [
		{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(131, 161),
			"crane": {"x": 212, "rise": 25, "cable": 68, "width": 46},
			"stop": Rect2(178, 93, 8, 7),
			"moves": [[182, "RIGHT", 0.90]],
			"inputs": [[0, Vector2(212, 41)], [48, Vector2(146, 41)], [176, "RELEASE"]],
		},
		{
			"start": Vector2(226, 128), "exit": 82, "gap": Vector2(152, 182),
			"crane": {"x": 110, "rise": 39, "cable": 67, "width": 48},
			"tray": Vector2(103, 121), "plate": Vector2(195, 215),
			"moves": [[161, "LEFT", -1.07]],
			"inputs": [[0, Vector2(167, 67)], [143, "RELEASE"]],
		},
		{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(152, 182),
			"crane": {"x": 115, "rise": 32, "cable": 59, "width": 48},
			"leap": Vector2(110, 134),
			"moves": [[53, "RIGHT", 0.72], [85, "LEFT", -0.58],
				[116, "RIGHT", 0.90], [137, "JUMP", 1.40]],
			"inputs": [[0, Vector2(167, 59)], [132, "RELEASE"]],
		},
	]},
	"L23": {"pitch": -268, "floors": [
		{
			"start": Vector2(226, 128), "exit": 82, "gap": Vector2(119, 149),
			"crane": {"x": 205, "rise": 38, "cable": 77, "width": 48},
			"stop": Rect2(163, 91, 8, 7), "leap": Vector2(175, 196),
			"moves": [[144, "LEFT", -0.74], [175, "JUMP", -1.54]],
			"inputs": [[0, Vector2(205, 52)], [46, Vector2(134, 52)], [175, "RELEASE"]],
		},
		{
			"start": Vector2(82, 90), "exit": 226, "gap": Vector2(146, 176),
			"crane": {"x": 210, "rise": 28, "cable": 59, "width": 50},
			"balcony": Rect2(0, 90, 124, 10),
			"moves": [[121, "RIGHT", 1.0], [162, "DROP", 1.55],
				[209, "LEFT", -0.92], [246, "RIGHT", 1.25]],
			"inputs": [[0, Vector2(161, 59)], [148, "RELEASE"]],
		},
	]},
	"L24": {"pitch": -254, "floors": [
		{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(139, 167),
			"crane": {"x": 193, "rise": 34, "cable": 70, "width": 48},
			"moves": [[122, "RIGHT", 1.05], [225, "LEFT", -1.16], [296, "RIGHT", 1.30]],
			"inputs": [[0, Vector2(153, 70)], [124, "RELEASE"]],
		},
		{
			"start": Vector2(226, 128), "exit": 82, "gap": Vector2(120, 152),
			"crane": {"x": 196, "rise": 23, "cable": 51, "width": 48},
			"tray": Vector2(170, 191), "plate": Vector2(199, 219),
			"moves": [[117, "LEFT", -0.87], [175, "JUMP", -0.98]],
			"inputs": [[0, Vector2(136, 51)], [154, "RELEASE"]],
		},
		{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(149, 179),
			"crane": {"x": 92, "rise": 28, "cable": 68, "width": 46},
			"stop": Rect2(122, 85, 8, 7),
			"moves": [[170, "RIGHT", 0.78]],
			"inputs": [[0, Vector2(92, 43)], [43, Vector2(164, 43)], [188, "RELEASE"]],
		},
	]},
	"L25": {"pitch": 272, "floors": [
		{
			"start": Vector2(82, 92), "exit": 226, "gap": Vector2(118, 146),
			"crane": {"x": 189, "rise": 33, "cable": 65, "width": 48},
			"balcony": Rect2(0, 92, 104, 10),
			"tray": Vector2(193, 209), "plate": Vector2(157, 168),
			"moves": [[156, "RIGHT", 1.0], [177, "DROP", 1.32]],
			"inputs": [[0, Vector2(132, 65)], [125, "RELEASE"]],
		},
		{
			"start": Vector2(226, 128), "exit": 82, "gap": Vector2(119, 147),
			"crane": {"x": 181, "rise": 41, "cable": 71, "width": 50},
			"leap": Vector2(169, 189),
			"moves": [[100, "LEFT", -0.84], [134, "JUMP", -1.42]],
			"inputs": [[0, Vector2(133, 71)], [131, "RELEASE"]],
		},
	]},
	"L26": {"pitch": -276, "floors": [
		{
			"start": Vector2(226, 128), "exit": 82, "gap": Vector2(153, 183),
			"crane": {"x": 95, "rise": 25, "cable": 64, "width": 50},
			"stop": Rect2(130, 93, 8, 7),
			"moves": [[195, "LEFT", -0.75]],
			"inputs": [[0, Vector2(95, 40)], [44, Vector2(168, 40)], [194, "RELEASE"]],
		},
		{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(155, 185),
			"crane": {"x": 118, "rise": 32, "cable": 55, "width": 48},
			"leap": Vector2(122, 139),
			"moves": [[101, "RIGHT", 0.89], [138, "JUMP", 1.28],
				[211, "LEFT", -0.80], [253, "RIGHT", 1.10]],
			"inputs": [[0, Vector2(170, 55)], [130, "RELEASE"]],
		},
		{
			"start": Vector2(226, 128), "exit": 82, "gap": Vector2(118, 146),
			"crane": {"x": 176, "rise": 34, "cable": 62, "width": 52},
			"tray": Vector2(173, 193), "plate": Vector2(206, 222),
			"moves": [[114, "LEFT", -0.73]],
			"inputs": [[0, Vector2(132, 62)], [125, Vector2(132, 106)], [194, "RELEASE"]],
		},
	]},
	"L27": {"pitch": 262, "floors": [
		{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(131, 161),
			"crane": {"x": 198, "rise": 30, "cable": 66, "width": 54},
			"moves": [[135, "RIGHT", 0.70]],
			"inputs": [[0, Vector2(146, 66)], [148, "RELEASE"]],
		},
		{
			"start": Vector2(226, 128), "exit": 82, "gap": Vector2(142, 170),
			"crane": {"x": 210, "rise": 32, "cable": 66, "width": 50},
			"leap": Vector2(182, 201),
			"moves": [[135, "LEFT", -0.72], [164, "JUMP", -1.13]],
			"inputs": [[0, Vector2(156, 66)], [145, "RELEASE"]],
		},
	]},
	"L28": {"pitch": 242, "floors": [
		{
			"start": Vector2(226, 128), "exit": 82, "gap": Vector2(132, 162),
			"crane": {"x": 193, "rise": 25, "cable": 59, "width": 52},
			"moves": [[78, "LEFT", -0.95], [121, "RIGHT", 0.70], [165, "LEFT", -1.0]],
			"inputs": [[0, Vector2(147, 59)], [142, "RELEASE"]],
		},
		{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(152, 180),
			"crane": {"x": 124, "rise": 42, "cable": 66, "width": 50},
			"tray": Vector2(109, 127), "plate": Vector2(83, 97),
			"moves": [[110, "RIGHT", 0.72], [179, "JUMP", 0.89]],
			"inputs": [[0, Vector2(166, 66)], [143, "RELEASE"]],
		},
	]},
	"L29": {"pitch": -252, "floors": [
		{
			"start": Vector2(82, 94), "exit": 226, "gap": Vector2(137, 167),
			"crane": {"x": 198, "rise": 34, "cable": 65, "width": 50},
			"balcony": Rect2(0, 94, 120, 10),
			"moves": [[149, "RIGHT", 1.0], [186, "DROP", 1.46]],
			"inputs": [[0, Vector2(152, 65)], [144, "RELEASE"]],
		},
		{
			"start": Vector2(226, 128), "exit": 82, "gap": Vector2(123, 153),
			"crane": {"x": 188, "rise": 25, "cable": 57, "width": 52},
			"tray": Vector2(171, 193), "plate": Vector2(202, 218),
			"moves": [[129, "LEFT", -0.69]],
			"inputs": [[0, Vector2(138, 57)], [156, "RELEASE"]],
		},
	]},
	"L30": {"pitch": 250, "floors": [
		{
			"start": Vector2(226, 128), "exit": 82, "gap": Vector2(143, 167),
			"crane": {"x": 113, "rise": 31, "cable": 60, "width": 56},
			"moves": [[167, "LEFT", -0.71]],
			"inputs": [[0, Vector2(155, 60)], [139, "RELEASE"]],
		},
		{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(129, 153),
			"crane": {"x": 178, "rise": 38, "cable": 69, "width": 58},
			"moves": [[155, "RIGHT", 0.68]],
			"inputs": [[0, Vector2(141, 69)], [130, "RELEASE"]],
		},
	]},
}


static func room(index: int, portrait: bool) -> Dictionary:
	if index < 0 or index >= IDS.size():
		return {}
	var id := IDS[index]
	var story: Array = STORY[id]
	var floors: Array = []
	for source: Dictionary in _crossings(id, portrait):
		var landing := source.duplicate(true)
		landing.erase("inputs")
		landing.id = id
		landing.zone = story[0]
		floors.append(landing)
	return {
		"id": id, "zone": story[0], "title": story[1], "line": story[2],
		"pitch": TOWER[id].pitch if portrait else 0, "floors": floors,
	}


static func witness(index: int, portrait: bool) -> Array:
	if index < 0 or index >= IDS.size():
		return []
	var traces := []
	for source: Dictionary in _crossings(IDS[index], portrait):
		traces.append(source.inputs.duplicate(true))
	return traces


static func _crossings(id: String, portrait: bool) -> Array:
	return TOWER[id].floors if portrait else [LANDSCAPE[id]]
