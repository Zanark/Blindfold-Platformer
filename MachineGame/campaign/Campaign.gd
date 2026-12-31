extends RefCounted

const Route = preload("res://campaign/Route.gd")
const IDS := Route.IDS

# Each entry continues the original walk. Coordinates here face right; the
# car keeps heading outwards, whereas the lift changes banks on every floor.
const EXTENSIONS := {
	# Gatehouse: see one board withdraw, then learn which opening Milo jumps.
	"L01": {
		"bays": [{
			"start": Vector2(36, 128), "exit": 264, "gap": Vector2(146, 174),
			"crane": {"x": 213, "cable": 30, "width": 56}, "hatch": 87,
			"cuts": [Vector2(80, 97)], "shelves": [Rect2(196, 120, 32, 8)],
			"moves": [[83, "RIGHT", 0.78], [127, "JUMP", 1.12, 101], [164, "RIGHT", 0.90]],
			"inputs": [[0, Vector2(160, 30)], [129, "RELEASE"]],
		}],
		"pitch": -274, "lifts": [{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(142, 168),
			"crane": {"x": 202, "rise": 30, "cable": 60, "width": 52}, "hatch": 101,
			"cuts": [Vector2(111, 126)], "shelves": [Rect2(185, 120, 22, 8)],
			"moves": [[118, "RIGHT", 0.65], [150, "JUMP", 1.0, 98]],
			"inputs": [[0, Vector2(155, 60)], [120, "RELEASE"]],
		}],
	},
	"L02": {
		"bays": [{
			"start": Vector2(42, 128), "exit": 260, "gap": Vector2(116, 148),
			"crane": {"x": 201, "cable": 35, "width": 52}, "draft": 18, "hatch": 132,
			"cuts": [Vector2(188, 221)], "shelves": [Rect2(211, 114, 24, 7)],
			"moves": [[111, "RIGHT", 1.0], [249, "JUMP", 1.2, 140]],
			"inputs": [[0, Vector2(129, 35)], [141, "RELEASE"]],
		}],
		"pitch": 209, "lifts": [{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(122, 152),
			"crane": {"x": 197, "rise": 31, "cable": 61, "width": 50}, "draft": -20,
			"cuts": [Vector2(181, 200)], "shelves": [Rect2(195, 116, 20, 7)],
			"moves": [[141, "RIGHT", 0.85], [250, "JUMP", 1.0, 122]],
			"inputs": [[0, Vector2(142, 61)], [144, "RELEASE"]],
		}],
	},
	"L03": {
		"bays": [{
			"start": Vector2(40, 128), "exit": 268, "gap": Vector2(128, 164),
			"crane": {"x": 213, "cable": 27, "width": 50}, "draft": -22, "hatch": 85,
			"cuts": [Vector2(86, 106), Vector2(204, 235)], "shelves": [Rect2(95, 116, 18, 7)],
			"moves": [[95, "RIGHT", 1.0], [125, "JUMP", 1.10, 116], [231, "JUMP", 1.20, 190]],
			"inputs": [[0, Vector2(141, 27)], [129, "RELEASE"]],
		}],
		"pitch": -250, "lifts": [{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(156, 188),
			"crane": {"x": 200, "rise": 28, "cable": 61, "width": 48}, "draft": 18,
			"cuts": [Vector2(110, 135)], "shelves": [Rect2(199, 120, 17, 7)],
			"moves": [[108, "RIGHT", 0.74], [132, "JUMP", 1.22, 165],
				[194, "LEFT", -0.86], [222, "RIGHT", 1.14]],
			"inputs": [[0, Vector2(168, 61)], [116, "RELEASE"]],
		}],
	},
	# Works: the same steel that blocks the low hook can take a running landing.
	"L04": {
		"bays": [{
			"start": Vector2(38, 128), "exit": 266, "gap": Vector2(130, 162),
			"crane": {"x": 230, "cable": 41, "width": 46}, "hatch": 117,
			"cuts": [Vector2(186, 242)],
			"shelves": [Rect2(178, 96, 23, 7), Rect2(229, 109, 25, 6)],
			"moves": [[150, "RIGHT", 1.05], [256, "JUMP", 1.15, 146], [293, "JUMP", 1.32, 118]],
			"inputs": [[0, Vector2(230, 17)], [40, Vector2(146, 17)], [178, "RELEASE"]],
		}],
		"pitch": 212, "lifts": [{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(118, 146),
			"crane": {"x": 212, "rise": 33, "cable": 79, "width": 46}, "hatch": 165,
			"cuts": [Vector2(175, 201)], "shelves": [Rect2(169, 95, 16, 7)],
			"moves": [[189, "RIGHT", 0.85], [256, "JUMP", 0.96, 176]],
			"inputs": [[0, Vector2(212, 43)], [52, Vector2(132, 43)], [181, "RELEASE"]],
		}],
	},
	"L05": {
		"bays": [{
			"start": Vector2(46, 128), "exit": 274, "gap": Vector2(173, 205),
			"crane": {"x": 112, "cable": 34, "width": 46}, "draft": 24,
			"tray": Vector2(85, 113), "plate": Vector2(48, 70), "shelves": [Rect2(126, 110, 25, 7)],
			"moves": [[74, "RIGHT", 1.0], [115, "JUMP", 1.30, 146],
				[160, "LEFT", -0.94], [204, "JUMP", 1.43, 175]],
			"inputs": [[0, Vector2(185, 34)], [154, "RELEASE"]],
		}, {
			"start": Vector2(42, 128), "exit": 261, "gap": Vector2(136, 174),
			"crane": {"x": 225, "cable": 40, "width": 50}, "draft": -26, "hatch": 120,
			"cuts": [Vector2(80, 119)], "shelves": [Rect2(78, 102, 35, 8)],
			"moves": [[91, "RIGHT", 0.90], [112, "JUMP", 1.08, 175],
				[227, "LEFT", -1.02], [274, "JUMP", 1.26, 135]],
			"inputs": [[0, Vector2(159, 40)], [133, "RELEASE"]],
		}],
		"pitch": -256, "lifts": [{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(145, 177),
			"crane": {"x": 206, "rise": 33, "cable": 66, "width": 48}, "draft": -24,
			"cuts": [Vector2(110, 128)], "shelves": [Rect2(105, 111, 23, 7)],
			"moves": [[98, "RIGHT", 0.85], [111, "JUMP", 0.93, 139],
				[146, "LEFT", -0.66], [169, "JUMP", 1.28, 147]],
			"inputs": [[0, Vector2(167, 66)], [125, "RELEASE"]],
		}],
	},
	"L06": {
		"bays": [{
			# The deck is much too far apart. Seat the timber on the high pair.
			"start": Vector2(34, 128), "exit": 266, "gap": Vector2(112, 200),
			"crane": {"x": 235, "cable": 38, "width": 50}, "draft": 18, "hatch": 93,
			"shelves": [Rect2(88, 103, 49, 7), Rect2(175, 103, 40, 7)],
			"moves": [[150, "RIGHT", 1.02], [191, "JUMP", 1.11, 169]],
			"inputs": [[0, Vector2(235, 18)], [38, Vector2(154, 18)], [180, "RELEASE"]],
		}, {
			"start": Vector2(55, 87), "exit": 260, "gap": Vector2(156, 192),
			"crane": {"x": 102, "cable": 17, "width": 46}, "draft": -32,
			"balcony": Rect2(0, 87, 111, 10), "shelves": [Rect2(211, 113, 27, 7)],
			"cuts": [Vector2(120, 139), Vector2(217, 240)],
			"moves": [[94, "LEFT", -0.68], [125, "RIGHT", 1.0],
				[176, "JUMP", 1.31, 116], [246, "JUMP", 1.23, 148]],
			"inputs": [[0, Vector2(174, 17)], [148, "RELEASE"]],
		}],
		"pitch": -264, "lifts": [{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(126, 189),
			"crane": {"x": 214, "rise": 30, "cable": 65, "width": 44}, "hatch": 114,
			"shelves": [Rect2(100, 106, 43, 7), Rect2(173, 106, 34, 7)],
			"moves": [[165, "RIGHT", 0.63], [186, "JUMP", 1.0, 153]],
			"inputs": [[0, Vector2(158, 37)], [175, "RELEASE"]],
		}, {
			"start": Vector2(82, 89), "exit": 226, "gap": Vector2(145, 177),
			"crane": {"x": 214, "rise": 34, "cable": 66, "width": 44}, "draft": -22,
			"balcony": Rect2(60, 89, 57, 10), "stop": Rect2(186, 92, 4, 8),
			"cuts": [Vector2(190, 208)], "shelves": [Rect2(205, 120, 14, 7)],
			"moves": [[128, "RIGHT", 0.82], [170, "DROP", 1.60], [200, "JUMP", 1.18, 136]],
			"inputs": [[0, Vector2(214, 46)], [39, Vector2(166, 46)], [152, "RELEASE"]],
		}],
	},
	"L07": {
		"bays": [{
			"start": Vector2(38, 128), "exit": 262, "gap": Vector2(95, 131),
			"crane": {"x": 222, "cable": 39, "width": 46}, "draft": 32, "hatch": 144,
			"stop": Rect2(148, 87, 8, 7), "shelves": [Rect2(171, 94, 25, 7)],
			"cuts": [Vector2(160, 218)],
			"moves": [[189, "RIGHT", 0.88], [292, "JUMP", 1.10, 187], [346, "JUMP", 1.08, 105]],
			"inputs": [[0, Vector2(222, 16)], [47, Vector2(100, 16)], [196, "RELEASE"]],
		}, {
			"start": Vector2(44, 128), "exit": 268, "gap": Vector2(192, 224),
			"crane": {"x": 101, "cable": 43, "width": 44}, "draft": -33,
			"stop": Rect2(146, 93, 8, 7), "tray": Vector2(88, 114), "plate": Vector2(56, 78),
			"cuts": [Vector2(150, 176)],
			"moves": [[94, "RIGHT", 0.90], [185, "LEFT", -1.04],
				[244, "RIGHT", 1.10], [296, "JUMP", 1.40, 167]],
			"inputs": [[0, Vector2(101, 18)], [42, Vector2(219, 18)], [185, "RELEASE"]],
		}],
		"pitch": -272, "lifts": [{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(142, 176),
			"crane": {"x": 99, "rise": 30, "cable": 71, "width": 44}, "draft": 30,
			"stop": Rect2(126, 86, 6, 7), "shelves": [Rect2(190, 115, 23, 7)],
			"cuts": [Vector2(184, 206)],
			"moves": [[163, "RIGHT", 0.92], [233, "JUMP", 1.11, 158]],
			"inputs": [[0, Vector2(99, 43)], [48, Vector2(152, 43)], [166, "RELEASE"]],
		}],
	},
	# Flood channel: descend the pipes, then climb back onto their crowns.
	"L08": {
		"bays": [{
			"start": Vector2(42, 84), "exit": 264, "gap": Vector2(166, 198),
			"crane": {"x": 232, "cable": 36, "width": 54}, "draft": 19, "hatch": 120,
			"balcony": Rect2(0, 84, 101, 10), "shelves": [Rect2(118, 105, 26, 8)],
			"cuts": [Vector2(104, 153)],
			"moves": [[116, "RIGHT", 1.0], [174, "DROP", 1.45], [245, "JUMP", 1.18, 106]],
			"inputs": [[0, Vector2(179, 36)], [145, "RELEASE"]],
		}],
		"pitch": 210, "lifts": [{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(141, 169),
			"crane": {"x": 204, "rise": 28, "cable": 61, "width": 50}, "hatch": 118,
			"cuts": [Vector2(189, 204)], "shelves": [Rect2(106, 120, 15, 7)],
			"moves": [[130, "RIGHT", 0.88], [224, "JUMP", 1.09, 122]],
			"inputs": [[0, Vector2(155, 61)], [141, "RELEASE"]],
		}],
	},
	"L09": {
		"bays": [{
			"start": Vector2(38, 128), "exit": 268, "gap": Vector2(154, 186),
			"crane": {"x": 223, "cable": 36, "width": 44}, "draft": -29, "hatch": 128,
			"cuts": [Vector2(83, 141)], "tray": Vector2(218, 241), "plate": Vector2(189, 206),
			"shelves": [Rect2(84, 113, 24, 7), Rect2(127, 98, 20, 7)],
			"moves": [[106, "RIGHT", 0.90], [126, "JUMP", 1.13, 140], [163, "JUMP", 1.06, 141]],
			"inputs": [[0, Vector2(175, 36)], [143, "RELEASE"]],
		}, {
			"start": Vector2(44, 128), "exit": 267, "gap": Vector2(112, 146),
			"crane": {"x": 210, "cable": 33, "width": 44}, "draft": 37,
			"cuts": [Vector2(164, 214), Vector2(224, 243)],
			"shelves": [Rect2(175, 100, 29, 7), Rect2(234, 114, 21, 7)],
			"moves": [[127, "RIGHT", 0.92], [220, "JUMP", 1.14, 183], [275, "JUMP", 1.23, 112]],
			"inputs": [[0, Vector2(116, 33)], [150, "RELEASE"]],
		}],
		"pitch": 208, "lifts": [{
			"start": Vector2(82, 94), "exit": 226, "gap": Vector2(154, 188),
			"crane": {"x": 210, "rise": 31, "cable": 68, "width": 44}, "draft": 22,
			"balcony": Rect2(60, 94, 48, 10), "shelves": [Rect2(122, 109, 23, 7)],
			"cuts": [Vector2(111, 147)],
			"moves": [[141, "RIGHT", 0.80], [173, "DROP", 1.40],
				[228, "LEFT", -0.94], [257, "RIGHT", 1.14]],
			"inputs": [[0, Vector2(166, 68)], [138, "RELEASE"]],
		}],
	},
	"L10": {
		"bays": [{
			"start": Vector2(41, 128), "exit": 270, "gap": Vector2(90, 223),
			"crane": {"x": 231, "cable": 48, "width": 44}, "draft": -42, "hatch": 133,
			"shelves": [Rect2(91, 104, 42, 7), Rect2(169, 104, 33, 7)],
			"cuts": [Vector2(230, 242)],
			"moves": [[153, "RIGHT", 1.06], [188, "JUMP", 1.10, 168], [287, "JUMP", 1.34, 125]],
			"inputs": [[0, Vector2(231, 19)], [47, Vector2(152, 19)], [176, "RELEASE"]],
		}, {
			"start": Vector2(40, 128), "exit": 267, "gap": Vector2(175, 213),
			"crane": {"x": 101, "cable": 47, "width": 46}, "draft": 42, "hatch": 164,
			"tray": Vector2(87, 115), "plate": Vector2(45, 66), "cuts": [Vector2(127, 157)],
			"shelves": [Rect2(130, 98, 23, 7)],
			"moves": [[107, "RIGHT", 0.86], [180, "JUMP", 1.09, 176], [253, "JUMP", 1.12, 102],
				[295, "LEFT", -0.87], [339, "JUMP", 1.26, 116]],
			"inputs": [[0, Vector2(101, 20)], [50, Vector2(192, 20)], [186, "RELEASE"]],
		}],
		"pitch": 212, "lifts": [{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(145, 179),
			"crane": {"x": 96, "rise": 33, "cable": 77, "width": 42}, "draft": 38, "hatch": 147,
			"stop": Rect2(121, 86, 6, 7), "shelves": [Rect2(194, 108, 24, 7)],
			"cuts": [Vector2(190, 205)],
			"moves": [[170, "RIGHT", 1.04], [243, "JUMP", 1.03, 165]],
			"inputs": [[0, Vector2(96, 38)], [48, Vector2(159, 38)], [172, "RELEASE"]],
		}],
	},
	"L11": {
		"bays": [{
			"start": Vector2(34, 128), "exit": 266, "gap": Vector2(185, 219),
			"crane": {"x": 100, "cable": 32, "width": 42}, "draft": -38, "hatch": 167,
			"cuts": [Vector2(78, 100), Vector2(131, 161)],
			"shelves": [Rect2(92, 118, 29, 7), Rect2(151, 100, 19, 7)],
			"moves": [[69, "RIGHT", 1.02], [94, "JUMP", 1.16, 139], [137, "JUMP", -0.99, 102],
				[179, "JUMP", 1.22, 123], [218, "JUMP", 1.14, 159]],
			"inputs": [[0, Vector2(208, 32)], [190, "RELEASE"]],
		}, {
			"start": Vector2(44, 128), "exit": 270, "gap": Vector2(128, 162),
			"crane": {"x": 212, "cable": 46, "width": 42}, "draft": 44,
			"stop": Rect2(176, 88, 8, 7), "shelves": [Rect2(235, 98, 16, 7)],
			"cuts": [Vector2(197, 247)],
			"moves": [[150, "RIGHT", 1.15], [257, "LEFT", -0.91],
				[331, "RIGHT", 1.30], [401, "JUMP", 1.32, 174]],
			"inputs": [[0, Vector2(212, 18)], [46, Vector2(138, 18)], [176, "RELEASE"]],
		}],
		"pitch": 207, "lifts": [{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(130, 168),
			"crane": {"x": 214, "rise": 32, "cable": 62, "width": 44}, "draft": -36,
			"cuts": [Vector2(183, 203)], "shelves": [Rect2(177, 108, 33, 7)],
			"moves": [[147, "RIGHT", 0.94], [238, "LEFT", -0.92], [291, "JUMP", 1.32, 184]],
			"inputs": [[0, Vector2(158, 62)], [139, "RELEASE"]],
		}],
	},
	"L12": {
		"bays": [{
			"start": Vector2(42, 128), "exit": 260, "gap": Vector2(125, 153),
			"crane": {"x": 92, "cable": 31, "width": 54}, "draft": 18, "hatch": 95,
			"cuts": [Vector2(68, 85), Vector2(172, 195), Vector2(214, 237)],
			"shelves": [Rect2(191, 120, 17, 7)],
			"moves": [[96, "RIGHT", 0.80], [119, "JUMP", 1.04, 116],
				[216, "JUMP", 1.14, 106], [256, "JUMP", 1.15, 136]],
			"inputs": [[0, Vector2(136, 31)], [113, "RELEASE"]],
		}],
		"pitch": 206, "lifts": [{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(156, 184),
			"crane": {"x": 118, "rise": 25, "cable": 55, "width": 52},
			"cuts": [Vector2(113, 131)], "shelves": [Rect2(121, 117, 20, 7)],
			"moves": [[108, "RIGHT", 0.86], [132, "JUMP", 1.12, 111], [211, "JUMP", 1.04, 99]],
			"inputs": [[0, Vector2(170, 55)], [117, "RELEASE"]],
		}],
	},
	# Pump house: an intact path on the way out can be gone on the way back.
	"L13": {
		"bays": [{
			"start": Vector2(42, 128), "exit": 266, "gap": Vector2(108, 142),
			"crane": {"x": 219, "cable": 29, "width": 46}, "draft": 25, "hatch": 222,
			"shelves": [Rect2(210, 98, 36, 7)],
			"moves": [[123, "RIGHT", 1.40], [250, "LEFT", -1.16],
				[356, "RIGHT", 1.26], [425, "JUMP", 1.10, 188]],
			"inputs": [[0, Vector2(121, 29)], [225, "RELEASE"]],
		}, {
			"start": Vector2(38, 128), "exit": 262, "gap": Vector2(162, 198),
			"crane": {"x": 90, "cable": 42, "width": 46}, "draft": -28,
			"stop": Rect2(120, 87, 8, 7), "cuts": [Vector2(83, 133)],
			"tray": Vector2(227, 249), "plate": Vector2(204, 218),
			"moves": [[135, "RIGHT", 0.85], [181, "JUMP", 1.32, 177], [266, "RIGHT", 0.91]],
			"inputs": [[0, Vector2(90, 16)], [48, Vector2(184, 16)],
				[155, Vector2(184, 53)], [213, "RELEASE"]],
		}],
		"pitch": -230, "lifts": [{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(130, 164),
			"crane": {"x": 210, "rise": 35, "cable": 69, "width": 46}, "draft": 21,
			"cuts": [Vector2(180, 214)], "shelves": [Rect2(186, 98, 28, 7)],
			"moves": [[127, "RIGHT", 0.95], [205, "JUMP", 0.97, 173],
				[251, "LEFT", -0.72], [271, "JUMP", 0.98, 108]],
			"inputs": [[0, Vector2(142, 58)], [132, "RELEASE"]],
		}],
	},
	"L14": {
		"bays": [{
			"start": Vector2(50, 91), "exit": 267, "gap": Vector2(170, 204),
			"crane": {"x": 231, "cable": 32, "width": 46}, "draft": -27, "hatch": 152,
			"balcony": Rect2(0, 91, 100, 10), "shelves": [Rect2(121, 111, 26, 7)],
			"cuts": [Vector2(104, 142)], "tray": Vector2(231, 246), "plate": Vector2(204, 224),
			"moves": [[117, "RIGHT", 0.98], [168, "DROP", 1.48], [226, "RIGHT", 0.90],
				[255, "LEFT", -0.92], [291, "JUMP", 1.24, 166]],
			"inputs": [[0, Vector2(191, 32)], [143, "RELEASE"]],
		}, {
			"start": Vector2(38, 128), "exit": 266, "gap": Vector2(117, 155),
			"crane": {"x": 217, "cable": 42, "width": 48}, "draft": 35, "hatch": 148,
			"cuts": [Vector2(174, 238)],
			"shelves": [Rect2(169, 91, 19, 7), Rect2(209, 113, 41, 7)],
			"moves": [[172, "RIGHT", 1.15], [252, "JUMP", 1.16, 177], [298, "JUMP", 1.28, 111]],
			"inputs": [[0, Vector2(217, 17)], [49, Vector2(130, 17)], [182, "RELEASE"]],
		}],
		"pitch": -260, "lifts": [{
			"start": Vector2(82, 92), "exit": 226, "gap": Vector2(146, 178),
			"crane": {"x": 203, "rise": 28, "cable": 63, "width": 44}, "draft": -27,
			"balcony": Rect2(60, 92, 53, 10), "shelves": [Rect2(204, 118, 14, 7)],
			"cuts": [Vector2(188, 202)],
			"moves": [[120, "RIGHT", 0.85], [156, "DROP", 1.57],
				[192, "LEFT", -0.90], [225, "JUMP", 1.35, 168]],
			"inputs": [[0, Vector2(168, 63)], [134, "RELEASE"]],
		}],
	},
	"L15": {
		"bays": [{
			"start": Vector2(40, 128), "exit": 260, "gap": Vector2(144, 178),
			"crane": {"x": 236, "cable": 37, "width": 54}, "hatch": 147,
			"shelves": [Rect2(85, 108, 56, 7), Rect2(181, 108, 35, 7)],
			"cuts": [Vector2(103, 133), Vector2(185, 210), Vector2(220, 244)],
			"moves": [[126, "RIGHT", 0.92], [160, "JUMP", 1.12, 161], [272, "JUMP", 1.16, 120]],
			"inputs": [[0, Vector2(161, 37)], [174, "RELEASE"]],
		}],
		"pitch": -248, "lifts": [{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(140, 170),
			"crane": {"x": 108, "rise": 27, "cable": 53, "width": 54}, "draft": 18,
			"shelves": [Rect2(99, 110, 42, 7), Rect2(170, 110, 37, 7)],
			"cuts": [Vector2(112, 130), Vector2(185, 202)],
			"moves": [[140, "RIGHT", 0.80], [156, "JUMP", 0.84, 150]],
			"inputs": [[0, Vector2(152, 53)], [146, "RELEASE"]],
		}],
	},
	"L16": {
		"bays": [{
			"start": Vector2(38, 128), "exit": 266, "gap": Vector2(196, 228),
			"crane": {"x": 95, "cable": 31, "width": 44}, "draft": -33,
			"shelves": [Rect2(105, 97, 20, 7), Rect2(156, 109, 29, 7)],
			"cuts": [Vector2(82, 118), Vector2(132, 174)],
			"moves": [[95, "RIGHT", 0.98], [123, "JUMP", 1.22, 183], [169, "JUMP", 1.08, 115]],
			"inputs": [[0, Vector2(95, 14)], [30, Vector2(217, 14)], [191, "RELEASE"]],
		}, {
			"start": Vector2(42, 128), "exit": 262, "gap": Vector2(111, 145),
			"crane": {"x": 205, "cable": 34, "width": 44}, "draft": 38, "hatch": 184,
			"stop": Rect2(163, 87, 8, 7), "shelves": [Rect2(179, 99, 31, 7)],
			"cuts": [Vector2(169, 217), Vector2(226, 243)],
			"moves": [[167, "RIGHT", 0.88], [266, "JUMP", 1.30, 186], [323, "JUMP", 1.25, 112]],
			"inputs": [[0, Vector2(205, 15)], [50, Vector2(122, 15)], [180, "RELEASE"]],
		}],
		"pitch": -272, "lifts": [{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(135, 169),
			"crane": {"x": 214, "rise": 31, "cable": 76, "width": 42}, "draft": -32,
			"shelves": [Rect2(176, 95, 15, 7)], "cuts": [Vector2(178, 207)],
			"moves": [[163, "RIGHT", 0.90], [235, "JUMP", 0.90, 176], [283, "JUMP", 1.07, 108]],
			"inputs": [[0, Vector2(214, 44)], [47, Vector2(160, 44)], [165, "RELEASE"]],
		}],
	},
	# Front crossing: the staircase leads up; the ferry sends him back.
	"L17": {
		"bays": [{
			"start": Vector2(38, 128), "exit": 262, "gap": Vector2(174, 204),
			"crane": {"x": 226, "cable": 34, "width": 50}, "draft": -24,
			"shelves": [Rect2(65, 120, 22, 8), Rect2(87, 112, 23, 8),
				Rect2(110, 104, 23, 8), Rect2(133, 96, 23, 8)],
			"cuts": [Vector2(74, 102), Vector2(115, 143)],
			"moves": [[91, "RIGHT", 0.90], [179, "LEFT", -0.73],
				[220, "RIGHT", 1.15], [314, "JUMP", 1.21, 130]],
			"inputs": [[0, Vector2(193, 34)], [145, "RELEASE"]],
		}],
		"pitch": 209, "lifts": [{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(152, 184),
			"crane": {"x": 208, "rise": 29, "cable": 57, "width": 52}, "draft": 20,
			"shelves": [Rect2(91, 120, 15, 8), Rect2(106, 112, 16, 8), Rect2(122, 104, 14, 8)],
			"cuts": [Vector2(102, 129)],
			"moves": [[112, "RIGHT", 0.79], [224, "JUMP", 1.12, 128]],
			"inputs": [[0, Vector2(163, 57)], [135, "RELEASE"]],
		}],
	},
	"L18": {
		"bays": [{
			"start": Vector2(55, 128), "exit": 267, "gap": Vector2(120, 156),
			"crane": {"x": 218, "cable": 42, "width": 46}, "draft": 36, "hatch": 147,
			"tray": Vector2(174, 198), "plate": Vector2(84, 107),
			"cuts": [Vector2(213, 238)], "shelves": [Rect2(225, 114, 24, 7)],
			"moves": [[134, "RIGHT", 1.03], [281, "LEFT", -1.16],
				[375, "JUMP", 1.44, 171], [445, "JUMP", 1.36, 129]],
			"inputs": [[0, Vector2(132, 42)], [135, "RELEASE"]],
		}, {
			"start": Vector2(40, 88), "exit": 266, "gap": Vector2(164, 198),
			"crane": {"x": 121, "cable": 27, "width": 44}, "draft": 36,
			"balcony": Rect2(0, 88, 82, 10),
			"shelves": [Rect2(118, 101, 43, 7), Rect2(209, 116, 23, 7)],
			"cuts": [Vector2(85, 139), Vector2(214, 232)],
			"moves": [[123, "RIGHT", 1.05], [154, "JUMP", 1.18, 121], [255, "JUMP", 1.0, 112]],
			"inputs": [[0, Vector2(179, 27)], [132, "RELEASE"]],
		}],
		"pitch": 211, "lifts": [{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(124, 156),
			"crane": {"x": 202, "rise": 31, "cable": 66, "width": 46}, "hatch": 243,
			"shelves": [Rect2(198, 101, 21, 7)],
			"moves": [[141, "RIGHT", 1.16], [247, "LEFT", -1.20],
				[310, "RIGHT", 1.15], [355, "JUMP", 0.76, 177]],
			"inputs": [[0, Vector2(140, 66)], [220, "RELEASE"]],
		}, {
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(149, 183),
			"crane": {"x": 100, "rise": 36, "cable": 81, "width": 44}, "draft": -31,
			"cuts": [Vector2(113, 133)], "shelves": [Rect2(126, 104, 15, 7)],
			"moves": [[158, "RIGHT", 0.86], [182, "JUMP", 1.03, 158]],
			"inputs": [[0, Vector2(100, 50)], [48, Vector2(174, 50)], [178, "RELEASE"]],
		}],
	},
	"L19": {
		"bays": [{
			"start": Vector2(38, 128), "exit": 268, "gap": Vector2(98, 211),
			"crane": {"x": 226, "cable": 44, "width": 42}, "draft": 41, "hatch": 126,
			"shelves": [Rect2(87, 102, 38, 7), Rect2(159, 102, 40, 7)],
			"cuts": [Vector2(221, 243)],
			"moves": [[164, "RIGHT", 1.12], [194, "JUMP", 1.06, 183], [305, "JUMP", 1.20, 149]],
			"inputs": [[0, Vector2(226, 17)], [46, Vector2(134, 17)], [176, "RELEASE"]],
		}, {
			"start": Vector2(42, 128), "exit": 267, "gap": Vector2(173, 209),
			"crane": {"x": 100, "cable": 48, "width": 42}, "draft": -39, "hatch": 144,
			"stop": Rect2(136, 87, 8, 7), "tray": Vector2(81, 105), "plate": Vector2(41, 61),
			"cuts": [Vector2(139, 158)],
			"moves": [[114, "RIGHT", 1.08], [180, "JUMP", 1.10, 139],
				[243, "LEFT", -0.90], [260, "JUMP", 1.28, 115]],
			"inputs": [[0, Vector2(100, 17)], [48, Vector2(198, 17)], [192, "RELEASE"]],
		}],
		"pitch": 213, "lifts": [{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(117, 194),
			"crane": {"x": 107, "rise": 35, "cable": 67, "width": 44}, "draft": 31, "hatch": 99,
			"shelves": [Rect2(105, 101, 32, 7), Rect2(171, 101, 36, 7)],
			"moves": [[155, "RIGHT", 0.75], [176, "JUMP", 0.90, 172]],
			"inputs": [[0, Vector2(148, 51)], [145, "RELEASE"]],
		}],
	},
	# Market: a low bounce on the cloth, then a taller one onto the eaves.
	"L20": {
		"bays": [{
			"start": Vector2(39, 128), "exit": 269, "gap": Vector2(149, 181),
			"crane": {"x": 214, "cable": 31, "width": 50}, "draft": 26,
			"cuts": [Vector2(80, 114), Vector2(202, 235)],
			"shelves": [Rect2(91, 112, 32, 7), Rect2(212, 111, 35, 7)],
			"moves": [[101, "RIGHT", 0.95], [127, "JUMP", 1.20, 143], [228, "JUMP", 1.15, 140]],
			"inputs": [[0, Vector2(161, 31)], [126, "RELEASE"]],
		}],
		"pitch": -244, "lifts": [{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(129, 157),
			"crane": {"x": 195, "rise": 25, "cable": 55, "width": 52}, "draft": 18,
			"cuts": [Vector2(180, 195)], "shelves": [Rect2(185, 106, 28, 7)],
			"moves": [[142, "RIGHT", 0.89], [227, "JUMP", 1.35, 126]],
			"inputs": [[0, Vector2(139, 55)], [140, "RELEASE"]],
		}],
	},
	"L21": {
		"bays": [{
			"start": Vector2(36, 128), "exit": 265, "gap": Vector2(176, 210),
			"crane": {"x": 229, "cable": 44, "width": 44}, "draft": -36, "hatch": 167,
			"cuts": [Vector2(72, 101), Vector2(129, 151), Vector2(220, 240)],
			"shelves": [Rect2(85, 110, 26, 7), Rect2(143, 93, 21, 7)],
			"moves": [[119, "RIGHT", 1.0], [141, "JUMP", 1.15, 151],
				[184, "JUMP", 1.08, 169], [269, "JUMP", 1.14, 124]],
			"inputs": [[0, Vector2(199, 44)], [138, "RELEASE"]],
		}, {
			"start": Vector2(48, 128), "exit": 262, "gap": Vector2(111, 143),
			"crane": {"x": 199, "cable": 34, "width": 44}, "draft": 43,
			"tray": Vector2(166, 188), "plate": Vector2(139, 154),
			"cuts": [Vector2(199, 222)], "shelves": [Rect2(209, 105, 30, 7)],
			"moves": [[147, "RIGHT", 0.96], [284, "JUMP", 1.22, 163],
				[332, "JUMP", -1.26, 133], [391, "JUMP", 1.52, 190]],
			"inputs": [[0, Vector2(120, 34)], [155, "RELEASE"]],
		}],
		"pitch": -266, "lifts": [{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(148, 180),
			"crane": {"x": 203, "rise": 32, "cable": 64, "width": 44}, "hatch": 122,
			"cuts": [Vector2(108, 126), Vector2(191, 199)], "shelves": [Rect2(119, 118, 21, 7)],
			"moves": [[116, "RIGHT", 0.77], [133, "JUMP", 1.0, 116], [217, "JUMP", 1.14, 106]],
			"inputs": [[0, Vector2(164, 64)], [130, "RELEASE"]],
		}, {
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(123, 157),
			"crane": {"x": 198, "rise": 34, "cable": 69, "width": 44}, "draft": -39,
			"cuts": [Vector2(183, 207)], "shelves": [Rect2(176, 107, 27, 7)],
			"moves": [[147, "RIGHT", 1.0], [202, "JUMP", 1.18, 160],
				[251, "JUMP", -0.92, 136], [305, "JUMP", 1.24, 161]],
			"inputs": [[0, Vector2(150, 69)], [138, "RELEASE"]],
		}],
	},
	"L22": {
		"bays": [{
			"start": Vector2(36, 128), "exit": 270, "gap": Vector2(137, 175),
			"crane": {"x": 232, "cable": 49, "width": 46}, "draft": 46, "hatch": 146,
			"stop": Rect2(198, 82, 8, 7), "shelves": [Rect2(83, 98, 43, 7)],
			"cuts": [Vector2(76, 114)], "tray": Vector2(216, 239), "plate": Vector2(184, 206),
			"moves": [[162, "RIGHT", 0.90], [190, "JUMP", 1.02, 184]],
			"inputs": [[0, Vector2(232, 14)], [55, Vector2(152, 14)], [192, "RELEASE"]],
		}, {
			"start": Vector2(42, 94), "exit": 266, "gap": Vector2(178, 212),
			"crane": {"x": 114, "cable": 19, "width": 42}, "draft": -46,
			"balcony": Rect2(0, 94, 102, 10), "shelves": [Rect2(131, 95, 30, 7)],
			"cuts": [Vector2(113, 162)],
			"moves": [[119, "RIGHT", 1.12], [163, "JUMP", 1.30, 141],
				[209, "LEFT", -0.82], [225, "JUMP", 1.03, 128], [297, "JUMP", 1.0, 137]],
			"inputs": [[0, Vector2(199, 19)], [164, "RELEASE"]],
		}],
		"pitch": -268, "lifts": [{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(150, 188),
			"crane": {"x": 97, "rise": 31, "cable": 77, "width": 44}, "draft": 28,
			"cuts": [Vector2(117, 141)], "shelves": [Rect2(124, 94, 15, 7)],
			"moves": [[168, "RIGHT", 0.90], [186, "JUMP", 1.0, 182]],
			"inputs": [[0, Vector2(97, 40)], [52, Vector2(169, 40)], [188, "RELEASE"]],
		}],
	},
	# Roofs: the gust changes direction between bays, not during a throw.
	"L23": {
		"bays": [{
			"start": Vector2(40, 128), "exit": 276, "gap": Vector2(140, 176),
			"crane": {"x": 224, "cable": 38, "width": 44}, "draft": 44, "hatch": 140,
			"cuts": [Vector2(68, 124), Vector2(192, 248)],
			"shelves": [Rect2(84, 108, 33, 7), Rect2(199, 108, 33, 7)],
			"moves": [[123, "RIGHT", 0.88], [148, "JUMP", 1.08, 167], [247, "JUMP", 1.18, 166]],
			"inputs": [[0, Vector2(147, 38)], [155, "RELEASE"]],
		}, {
			"start": Vector2(42, 128), "exit": 264, "gap": Vector2(130, 164),
			"crane": {"x": 235, "cable": 40, "width": 44}, "draft": -46, "hatch": 277,
			"tray": Vector2(77, 102), "plate": Vector2(37, 54),
			"stop": Rect2(194, 88, 8, 7), "shelves": [Rect2(227, 109, 24, 7)],
			"moves": [[151, "RIGHT", 1.29], [290, "LEFT", -1.18],
				[400, "JUMP", 1.52, 189], [473, "JUMP", 1.11, 128]],
			"inputs": [[0, Vector2(235, 17)], [46, Vector2(154, 17)], [271, "RELEASE"]],
		}],
		"pitch": -264, "lifts": [{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(130, 164),
			"crane": {"x": 198, "rise": 28, "cable": 65, "width": 42}, "draft": -37,
			"shelves": [Rect2(105, 118, 19, 7), Rect2(177, 115, 24, 7)],
			"cuts": [Vector2(103, 117), Vector2(182, 206)],
			"moves": [[133, "RIGHT", 0.80], [147, "JUMP", 0.81, 129], [214, "JUMP", 1.04, 128]],
			"inputs": [[0, Vector2(156, 65)], [133, "RELEASE"]],
		}, {
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(141, 177),
			"crane": {"x": 99, "rise": 33, "cable": 75, "width": 44}, "draft": 45,
			"stop": Rect2(125, 88, 7, 7), "shelves": [Rect2(191, 105, 19, 7)],
			"cuts": [Vector2(183, 208)],
			"moves": [[157, "RIGHT", 0.96], [222, "JUMP", 1.12, 183],
				[276, "LEFT", -0.92], [289, "JUMP", 0.85, 110]],
			"inputs": [[0, Vector2(99, 42)], [54, Vector2(148, 42)], [164, "RELEASE"]],
		}],
	},
	"L24": {
		"bays": [{
			"start": Vector2(44, 128), "exit": 266, "gap": Vector2(180, 214),
			"crane": {"x": 97, "cable": 35, "width": 44}, "draft": 47, "hatch": 179,
			"shelves": [Rect2(84, 114, 31, 7), Rect2(132, 93, 28, 7)],
			"cuts": [Vector2(73, 96), Vector2(126, 148), Vector2(228, 243)],
			"moves": [[121, "RIGHT", 0.88], [142, "JUMP", 1.05, 146],
				[183, "JUMP", 1.08, 164], [264, "JUMP", 1.23, 130]],
			"inputs": [[0, Vector2(97, 16)], [38, Vector2(185, 16)], [185, "RELEASE"]],
		}, {
			"start": Vector2(46, 90), "exit": 270, "gap": Vector2(139, 175),
			"crane": {"x": 232, "cable": 38, "width": 44}, "draft": -42,
			"balcony": Rect2(0, 90, 118, 10), "stop": Rect2(186, 92, 7, 7),
			"cuts": [Vector2(200, 235)], "shelves": [Rect2(209, 114, 27, 7)],
			"moves": [[95, "RIGHT", 0.83], [141, "JUMP", -1.13, 107], [182, "JUMP", 1.16, 142],
				[250, "DROP", 1.38], [298, "JUMP", 1.15, 140], [340, "JUMP", 1.0, 105]],
			"inputs": [[0, Vector2(232, 17)], [40, Vector2(169, 17)], [189, "RELEASE"]],
		}],
		"pitch": -252, "lifts": [{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(120, 156),
			"crane": {"x": 208, "rise": 31, "cable": 68, "width": 44}, "draft": 41,
			"shelves": [Rect2(182, 104, 28, 7)], "cuts": [Vector2(180, 207)],
			"moves": [[148, "RIGHT", 0.88], [216, "JUMP", 1.19, 173],
				[266, "JUMP", -1.03, 147], [321, "JUMP", 1.20, 171]],
			"inputs": [[0, Vector2(131, 68)], [144, "RELEASE"]],
		}],
	},
	"L25": {
		"bays": [{
			"start": Vector2(35, 128), "exit": 265, "gap": Vector2(105, 205),
			"crane": {"x": 232, "cable": 49, "width": 42}, "draft": 55, "hatch": 145,
			"shelves": [Rect2(85, 99, 47, 7), Rect2(166, 99, 34, 7), Rect2(226, 117, 22, 7)],
			"cuts": [Vector2(216, 241)],
			"moves": [[170, "RIGHT", 1.12], [200, "JUMP", 1.10, 184], [311, "JUMP", 1.03, 110]],
			"inputs": [[0, Vector2(232, 16)], [52, Vector2(142, 16)], [187, "RELEASE"]],
		}, {
			"start": Vector2(38, 128), "exit": 268, "gap": Vector2(168, 204),
			"crane": {"x": 99, "cable": 45, "width": 42}, "draft": -52,
			"stop": Rect2(128, 83, 7, 7), "tray": Vector2(72, 94), "plate": Vector2(39, 56),
			"cuts": [Vector2(120, 141), Vector2(220, 238)], "shelves": [Rect2(234, 112, 20, 7)],
			"moves": [[124, "RIGHT", 0.92], [193, "JUMP", 1.35, 134], [252, "LEFT", -0.84],
				[276, "JUMP", 1.11, 114], [319, "JUMP", 1.18, 122]],
			"inputs": [[0, Vector2(99, 15)], [52, Vector2(202, 15)], [184, "RELEASE"]],
		}],
		"pitch": 212, "lifts": [{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(111, 198),
			"crane": {"x": 213, "rise": 31, "cable": 65, "width": 42}, "draft": -49, "hatch": 119,
			"shelves": [Rect2(102, 103, 33, 7), Rect2(169, 103, 40, 7)],
			"moves": [[146, "RIGHT", 0.78], [163, "JUMP", 0.83, 179]],
			"inputs": [[0, Vector2(159, 45)], [148, "RELEASE"]],
		}, {
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(155, 193),
			"crane": {"x": 100, "rise": 37, "cable": 78, "width": 44}, "draft": 48,
			"stop": Rect2(125, 87, 8, 7), "cuts": [Vector2(118, 136)],
			"moves": [[145, "RIGHT", 0.92], [170, "JUMP", 1.07, 152],
				[238, "LEFT", -0.89], [271, "JUMP", 1.17, 143]],
			"inputs": [[0, Vector2(100, 43)], [61, Vector2(162, 43)], [174, "RELEASE"]],
		}],
	},
	"L26": {
		"bays": [{
			"start": Vector2(42, 128), "exit": 264, "gap": Vector2(146, 176),
			"crane": {"x": 207, "cable": 28, "width": 54}, "draft": 22,
			"shelves": [Rect2(103, 117, 23, 7), Rect2(211, 116, 29, 7)],
			"cuts": [Vector2(85, 114), Vector2(207, 231)],
			"moves": [[114, "RIGHT", 1.0], [144, "JUMP", 1.14, 128], [246, "JUMP", 1.16, 128]],
			"inputs": [[0, Vector2(157, 28)], [138, "RELEASE"]],
		}],
		"pitch": -232, "lifts": [{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(151, 181),
			"crane": {"x": 205, "rise": 30, "cable": 56, "width": 50},
			"shelves": [Rect2(120, 114, 21, 7)], "cuts": [Vector2(112, 132)],
			"moves": [[109, "RIGHT", 0.88], [133, "JUMP", 1.02, 134], [231, "JUMP", 0.84, 94]],
			"inputs": [[0, Vector2(166, 56)], [132, "RELEASE"]],
		}],
	},
	# Glasshouse: six takeoffs in Six Kais, then the last disappearing pane.
	"L27": {
		"bays": [{
			"start": Vector2(35, 128), "exit": 267, "gap": Vector2(181, 217),
			"crane": {"x": 109, "cable": 35, "width": 44}, "draft": -49, "hatch": 206,
			"shelves": [Rect2(90, 112, 28, 7), Rect2(142, 110, 24, 7)],
			"cuts": [Vector2(72, 99), Vector2(127, 155), Vector2(225, 239)],
			"moves": [[103, "RIGHT", 0.98], [127, "JUMP", 1.19, 146], [170, "JUMP", -1.20, 123],
				[219, "JUMP", 1.30, 158], [265, "JUMP", 1.08, 132],
				[310, "JUMP", 0.99, 106], [355, "JUMP", 1.18, 125]],
			"inputs": [[0, Vector2(207, 35)], [189, "RELEASE"]],
		}, {
			"start": Vector2(36, 128), "exit": 266, "gap": Vector2(117, 153),
			"crane": {"x": 204, "cable": 47, "width": 42}, "draft": 51, "hatch": 123,
			"stop": Rect2(168, 84, 8, 7), "tray": Vector2(198, 219), "plate": Vector2(133, 150),
			"shelves": [Rect2(229, 108, 25, 7)],
			"moves": [[168, "RIGHT", 1.06], [275, "JUMP", 1.02, 133],
				[336, "LEFT", -0.93], [400, "JUMP", 1.57, 186]],
			"inputs": [[0, Vector2(204, 15)], [53, Vector2(128, 15)], [178, "RELEASE"]],
		}],
		"pitch": 210, "lifts": [{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(149, 183),
			"crane": {"x": 96, "rise": 35, "cable": 76, "width": 42}, "draft": -49,
			"shelves": [Rect2(123, 94, 14, 7)], "cuts": [Vector2(110, 133), Vector2(193, 203)],
			"moves": [[154, "RIGHT", 0.92], [169, "JUMP", 0.93, 185], [242, "JUMP", 1.09, 120]],
			"inputs": [[0, Vector2(96, 43)], [47, Vector2(185, 43)], [181, "RELEASE"]],
		}, {
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(122, 158),
			"crane": {"x": 210, "rise": 28, "cable": 58, "width": 44}, "draft": 49,
			"shelves": [Rect2(173, 96, 33, 7)], "cuts": [Vector2(184, 209)],
			"moves": [[150, "RIGHT", 0.90], [219, "JUMP", 1.17, 159],
				[259, "JUMP", -0.95, 144], [315, "JUMP", 1.19, 159]],
			"inputs": [[0, Vector2(129, 58)], [142, "RELEASE"]],
		}],
	},
	"L28": {
		"bays": [{
			"start": Vector2(36, 128), "exit": 270, "gap": Vector2(105, 143),
			"crane": {"x": 231, "cable": 47, "width": 44}, "draft": -55, "hatch": 242,
			"shelves": [Rect2(162, 89, 30, 7), Rect2(225, 113, 28, 7)],
			"cuts": [Vector2(220, 241)],
			"moves": [[138, "RIGHT", 1.44], [259, "LEFT", -1.35], [365, "RIGHT", 1.22],
				[425, "JUMP", 1.05, 181], [469, "JUMP", 1.11, 145]],
			"inputs": [[0, Vector2(231, 17)], [54, Vector2(133, 17)], [238, "RELEASE"]],
		}, {
			"start": Vector2(42, 128), "exit": 268, "gap": Vector2(115, 224),
			"crane": {"x": 78, "cable": 43, "width": 42}, "draft": 54, "hatch": 158,
			"shelves": [Rect2(101, 95, 45, 7), Rect2(181, 95, 34, 7)],
			"cuts": [Vector2(231, 246)],
			"moves": [[178, "RIGHT", 1.12], [211, "JUMP", 1.11, 191], [312, "JUMP", 1.27, 121]],
			"inputs": [[0, Vector2(78, 14)], [48, Vector2(156, 14)], [191, "RELEASE"]],
		}],
		"pitch": 207, "lifts": [{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(123, 161),
			"crane": {"x": 212, "rise": 31, "cable": 77, "width": 44}, "draft": 52, "hatch": 135,
			"stop": Rect2(173, 89, 7, 7), "tray": Vector2(193, 209), "plate": Vector2(147, 166),
			"moves": [[171, "RIGHT", 0.94], [274, "LEFT", -0.96], [318, "JUMP", 1.21, 145]],
			"inputs": [[0, Vector2(212, 42)], [49, Vector2(129, 42)], [167, "RELEASE"]],
		}, {
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(117, 195),
			"crane": {"x": 205, "rise": 36, "cable": 65, "width": 42}, "draft": -55, "hatch": 128,
			"shelves": [Rect2(104, 100, 29, 7), Rect2(169, 100, 37, 7)],
			"moves": [[164, "RIGHT", 0.70], [182, "JUMP", 0.75, 185]],
			"inputs": [[0, Vector2(161, 45)], [163, "RELEASE"]],
		}],
	},
	"L29": {
		"bays": [{
			"start": Vector2(48, 91), "exit": 267, "gap": Vector2(130, 162),
			"crane": {"x": 225, "cable": 31, "width": 50}, "draft": -30,
			"balcony": Rect2(0, 91, 110, 10), "shelves": [Rect2(201, 107, 35, 7)],
			"cuts": [Vector2(194, 229)],
			"moves": [[139, "RIGHT", 0.94], [204, "DROP", 1.40], [253, "JUMP", 1.21, 155]],
			"inputs": [[0, Vector2(151, 31)], [163, "RELEASE"]],
		}],
		"pitch": -252, "lifts": [{
			"start": Vector2(82, 96), "exit": 226, "gap": Vector2(138, 170),
			"crane": {"x": 198, "rise": 35, "cable": 60, "width": 48},
			"balcony": Rect2(60, 96, 56, 10), "shelves": [Rect2(199, 117, 18, 7)],
			"cuts": [Vector2(191, 207)],
			"moves": [[130, "RIGHT", 0.87], [169, "DROP", 1.25], [225, "JUMP", 0.91, 125]],
			"inputs": [[0, Vector2(154, 60)], [134, "RELEASE"]],
		}],
	},
	"L30": {
		"bays": [{
			"start": Vector2(36, 128), "exit": 254, "gap": Vector2(152, 180),
			"crane": {"x": 111, "cable": 34, "width": 58}, "rug": Vector2(41, 76),
			"cuts": [Vector2(84, 106)], "shelves": [Rect2(116, 120, 21, 8)],
			"moves": [[105, "RIGHT", 0.90], [149, "JUMP", 1.12, 137], [268, "JUMP", 0.97, 101]],
			"inputs": [[0, Vector2(166, 34)], [123, "RELEASE"]],
		}],
		"pitch": 208, "lifts": [{
			"start": Vector2(82, 128), "exit": 226, "gap": Vector2(145, 171),
			"crane": {"x": 115, "rise": 31, "cable": 61, "width": 56}, "rug": Vector2(82, 111),
			"cuts": [Vector2(114, 129)], "shelves": [Rect2(190, 120, 21, 8)],
			"moves": [[120, "RIGHT", 0.70], [152, "JUMP", 1.05, 123]],
			"inputs": [[0, Vector2(158, 61)], [128, "RELEASE"]],
		}],
	},
}


static func room(index: int, portrait: bool) -> Dictionary:
	var layout := Route.room(index, portrait)
	if layout.is_empty():
		return {}
	layout.run = 0 if portrait else (320 if layout.floors[0].exit > 160 else -320)
	if portrait:
		layout.pitch = EXTENSIONS[layout.id].pitch
	for landing: Dictionary in _continuation(layout, portrait):
		landing.erase("inputs")
		landing.id = layout.id
		landing.zone = layout.zone
		layout.floors.append(landing)
	return layout


static func witness(index: int, portrait: bool) -> Array:
	var traces := Route.witness(index, portrait)
	if not traces.is_empty():
		for landing: Dictionary in _continuation(Route.room(index, portrait), portrait):
			traces.append(landing.inputs)
	return traces


static func _continuation(layout: Dictionary, portrait: bool) -> Array:
	var route: Dictionary = EXTENSIONS[layout.id]
	var additions: Array = (route.lifts if portrait else route.bays).duplicate(true)
	var west: bool = layout.floors.back().exit > 160 if portrait else layout.floors[0].exit < 160
	for landing: Dictionary in additions:
		if west:
			_face_west(landing)
		if portrait:
			west = not west
	return additions


# Reflect around the line midway between the two lift rails, x82 and x226.
static func _face_west(landing: Dictionary) -> void:
	const BOTH_RAILS := 82 + 226
	landing.start.x = BOTH_RAILS - landing.start.x
	landing.exit = BOTH_RAILS - landing.exit
	landing.crane.x = BOTH_RAILS - landing.crane.x
	if landing.has("draft"):
		landing.draft = -landing.draft
	for key in ["gap", "tray", "plate", "rug"]:
		if landing.has(key):
			var span: Vector2 = landing[key]
			landing[key] = Vector2(BOTH_RAILS - span.y, BOTH_RAILS - span.x)
	for i in landing.get("cuts", []).size():
		var cut: Vector2 = landing.cuts[i]
		landing.cuts[i] = Vector2(BOTH_RAILS - cut.y, BOTH_RAILS - cut.x)
	for key in ["balcony", "stop"]:
		if landing.has(key):
			landing[key].position.x = BOTH_RAILS - landing[key].end.x
	for i in landing.get("shelves", []).size():
		landing.shelves[i].position.x = BOTH_RAILS - landing.shelves[i].end.x
	for move: Array in landing.moves:
		if move[1] in ["LEFT", "RIGHT"]:
			move[1] = "RIGHT" if move[1] == "LEFT" else "LEFT"
		move[2] = -move[2]
	for row: Array in landing.inputs:
		if row[1] is Vector2:
			row[1].x = BOTH_RAILS - row[1].x
