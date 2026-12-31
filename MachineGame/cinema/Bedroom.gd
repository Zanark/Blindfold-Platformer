extends Node3D

const People := preload("res://art/People.gd")

# The floor is y=0. The camera stays on the open (+z) side of the cutaway.
const KAI := Vector3(-18, 0, 15)
const MILO := Vector3(29, 0, 11)
const ROOM := Vector3(5, 0, 12)
const LCD := Vector3(17, 14, 0.25)
const MAP := Vector3(0, 50, -38)
const RADIO := Vector3(38, 39, -23)
const STOP := 118.0
const LEFT_PIER := 124.0
const RIGHT_PIER := 204.0
const CHANNEL := (LEFT_PIER + RIGHT_PIER) * 0.5
const WATER := -21.0
const INK := Color("282341")
const PLUM := Color("563957")
const WOOD := Color("96505c")
const OAK := Color("c87562")
const HONEY := Color("efab73")
const PAPER := Color("ffe7b4")
const SUN := Color("fff3ce")
const BLUE := Color("38507a")
const SEA := Color("3d8fa0")
const MINT := Color("96dac6")
const RED := Color("dd4350")
const DEEP := Color("17223e")

var _people := People.new()
var _camera := Camera3D.new()
var _kai := Sprite3D.new()
var _milo := Sprite3D.new()
var _kai_shadow: Sprite3D
var _milo_shadow: Sprite3D
var _screen: Sprite3D
var _lamp: Sprite3D
var _light: Sprite3D
var _quilt: Sprite3D
var _dusk: Sprite3D
var _sparkle: Sprite3D
var _west := Node3D.new()
var _east := Node3D.new()
var _barrier := Node3D.new()
var _gate_sign: Sprite3D
var _ferry := Node3D.new()
var _paint := StandardMaterial3D.new()
var _blocks := SurfaceTool.new()


func _ready() -> void:
	_camera.name = "Camera3D"
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	_camera.near = 1.0
	_camera.far = 1200.0
	_camera.environment = Environment.new()
	_camera.environment.background_mode = Environment.BG_COLOR
	_camera.environment.background_color = DEEP
	add_child(_camera)
	_camera.current = true
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_paint.vertex_color_use_as_albedo = true
	_paint.vertex_color_is_srgb = true
	_blocks.begin(Mesh.PRIMITIVE_TRIANGLES)
	_seascape()
	_bedroom()
	_balcony()
	_piers()
	_bake(self)
	_gate()
	_leaf(_west, LEFT_PIER, 1)
	_leaf(_east, RIGHT_PIER, -1)
	_boat()
	_kai.name = "Kai"
	_milo.name = "Milo"
	_mount(_kai, self, 2.0)
	_mount(_milo, self, 1.85)
	var shadow := _canvas(26, 10)
	_oval(shadow, 13, 5, 13, 5, Color("814357"))
	_kai_shadow = _picture(shadow, Vector3.ZERO, true)
	_milo_shadow = _picture(shadow, Vector3.ZERO, true)
	_screen = _picture(_practice(), Vector3.ZERO, false, 0.25)
	_dusk = Sprite3D.new()
	_mount(_dusk, _camera, 1.0)
	_dusk.texture = ImageTexture.create_from_image(_canvas(1, 1, Color.WHITE))
	_dusk.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_dusk.position.z = -2.0
	present("idle", 0, 0, 1.6, false)


# Each pose is seekable, including backwards from a close-up to the idle room.
func present(shot: String, progress: float, seconds: float, aspect: float, reduced: bool) -> void:
	var p := clampf(progress, 0.0, 1.0) if shot != "idle" else 0.0
	var t := seconds if not reduced else 0.0
	if reduced:
		p = _still(shot, p)
	var ratio := maxf(0.3, aspect)
	# Milo is beyond the stop before it closes. Both banks are clear before lifting.
	var crossing := p if shot == "start" else (1.0 if shot == "home" else 0.0)
	var close := smoothstep(0.40, 0.55, crossing)
	_barrier.rotation_degrees.x = -90.0 * (1.0 - close)
	_gate_sign.visible = close >= 0.98
	var lift := smoothstep(0.59, 0.78, crossing)
	_west.rotation_degrees.z = 74.0 * lift
	_east.rotation_degrees.z = -74.0 * lift
	_ferry.position = Vector3(CHANNEL, WATER + 0.4 * sin(t * 2.2),
		-140 + 55 * smoothstep(0.1, 0.69, crossing) + 96 * smoothstep(0.72, 1.0, crossing))
	_sparkle.position.x = 100 + roundf(3.0 * sin(t * 1.7) * (1.0 - p))
	var night := smoothstep(0.81, 0.99, p) if shot == "exit" else 0.0
	_light.visible = night < 0.05
	_lamp.modulate = Color.WHITE if _light.visible else Color("9381ab")
	_dusk.visible = night > 0.0
	_dusk.modulate = Color(0.05, 0.07, 0.22, 0.62 * night)
	_quilt.visible = false
	_screen.visible = false
	var extent := maxf(171.0, 155.0 / ratio)
	var baseline := lerpf(0.53, 0.64, smoothstep(0.55, 1.2, ratio))
	var step := floori(t * 6) % 4
	var bounce := 6.0 * _arc(fposmod(t, 1.4) / 0.69)
	match shot:
		"start":
			_depart(p, ratio, extent, baseline, step, bounce)
		"home":
			_reunion(p, ratio, t)
		"exit":
			_bedtime(p, ratio, extent, baseline, step, bounce)
		_:
			_focus(shot, p, ratio, extent, baseline, step, bounce)
	_dusk.scale = Vector3(_camera.size * ratio + 2, _camera.size + 2, 1)


func _still(shot: String, p: float) -> float:
	match shot:
		"start":
			if p < 0.2:
				return 0.0
			if p < 0.55:
				return 0.46
			return 0.87 if p < 0.83 else 1.0
		"home":
			return 0.0 if p < 0.25 else (0.31 if p < 0.6 else 1.0)
		"exit":
			return 0.0 if p < 0.25 else (0.22 if p < 0.6 else maxf(0.89, p))
		_:
			return 0.0 if p < 0.5 else 1.0


func _focus(shot: String, p: float, ratio: float, extent: float, baseline: float, step: int, bounce: float) -> void:
	var anchor := ROOM
	var size := extent
	var pitch := 13.0
	var pan := smoothstep(0.0, 0.88, p)
	var m := MILO
	match shot:
		"tutorial":
			anchor = KAI + LCD
			size = maxf(17, 30.0 / ratio)
			pitch = 0.0
		"levels":
			anchor = MAP
			size = maxf(46, 84.0 / ratio)
			pitch = 24.0
			m.x -= 5 * pan
		"settings":
			anchor = RADIO
			size = maxf(47, 51.0 / ratio)
			pitch = 32.0
			m += Vector3(7, 0, 11) * pan
		_:
			pan = 0.0
	var zoom := smoothstep(0.11, 1.0, p)
	_frame(ROOM.lerp(anchor, pan), lerpf(extent, size, zoom),
			lerpf(18, 0, pan), lerpf(13, pitch, pan), lerpf(baseline, 0.43, pan))
	m.y = bounce * (1.0 - pan)
	_actor(_kai, KAI, "watch", step if pan < 0.6 else 0)
	_actor(_milo, m, "jump" if m.y > 1.5 else "play", step if pan < 0.6 else 1)
	if shot == "tutorial" and pan >= 0.65:
		# The buttons and case are part of Kai's watch frame; detail only its 7x4 LCD.
		_screen.visible = true
		_screen.basis = _kai.basis
		_screen.position = KAI + _kai.basis * LCD


func _depart(p: float, ratio: float, extent: float, baseline: float, step: int, bounce: float) -> void:
	var run := smoothstep(0.01, 0.63, p)
	var chase := smoothstep(0.19, 0.65, p)
	var m := MILO.lerp(Vector3(RIGHT_PIER + 22, 0, 0), run)
	var k := KAI.lerp(Vector3(STOP - 38, 0, 11), chase)
	var pan := smoothstep(0, 0.65, p)
	var focus := (m + k) * 0.5 + Vector3(-0.5, 0, -1) * (1.0 - pan)
	_frame(focus, lerpf(extent, maxf(131, 210.0 / ratio), pan),
			lerpf(18, 13, pan), lerpf(13, 12, pan), lerpf(baseline, 0.52, pan))
	var hops := clampf((p - 0.03) / 0.6, 0, 1) * 5
	m.y = bounce * (1.0 - smoothstep(0, 0.05, p)) + 9 * _arc(fposmod(hops, 1.0))
	k.y = 4.5 * _arc((p - 0.1) / 0.09)
	var pose := "watch"
	if p > 0.10:
		pose = "shock" if p < 0.21 else ("walk" if p < 0.6 else "reach")
	_actor(_kai, k, pose, step if p < 0.1 else floori(chase * 19) % 4)
	_actor(_milo, m, "jump" if m.y > 1.5 else "play", step if p < 0.04 else floori(hops * 4) % 4)


func _reunion(p: float, ratio: float, seconds: float) -> void:
	# Return from the garden steps on the opposite side of the house.
	var meet := smoothstep(0.0, 0.24, p)
	var inside := smoothstep(0.32, 0.9, p)
	var k := Vector3(-93 - 3 * meet, 0, 25).lerp(Vector3(22, 0, 12), inside)
	var m := Vector3(-151 + 12 * meet, 0, 16).lerp(Vector3(-21, 0, 21), inside)
	var turn := inside > 0.0 and inside < 1.0
	_frame((k + m) * 0.5, maxf(lerpf(114, 99, inside), lerpf(134, 112, inside) / ratio),
			lerpf(-12, 13, inside), 14.0, 0.56)
	var step := floori(inside * 19) % 4
	m.y = 1.4 * absf(sin(inside * PI * 9))
	if p >= 0.96:
		var beat := floori(seconds * 3.7)
		_actor(_kai, k, "dance", beat, true)
		_actor(_milo, m, "dance", beat + 1)
		return
	_actor(_kai, k, "follow" if turn else "hand", step, not turn)
	var pose := "walk" if p < 0.14 else ("reach" if p < 0.24 else "hand")
	_actor(_milo, m, "follow" if turn else pose, floori(meet * 7) + step)


func _bedtime(p: float, ratio: float, extent: float, baseline: float, step: int, bounce: float) -> void:
	var pan := smoothstep(0.1, 0.85, p)
	var origin := ROOM.lerp(Vector3(-49, 20, -14), pan)
	_frame(origin, lerpf(extent, maxf(87, 96.0 / ratio), pan),
			lerpf(18, 3, pan), lerpf(13, 33, pan), lerpf(baseline, 0.46, pan))
	_tuck_in(_kai, KAI, -63, p, step, 0.0)
	_tuck_in(_milo, MILO, -35, p - 0.07, step, bounce)
	var pull := smoothstep(0.78, 0.89, p)
	_quilt.visible = pull > 0.0
	_quilt.scale.y = maxf(0.001, pull * 0.62)
	_quilt.position = Vector3(-49, 15, 4) + _quilt.basis.y * 10


func _tuck_in(actor: Sprite3D, start: Vector3, x: float, p: float, step: int, bounce: float) -> void:
	var walk := smoothstep(0.16, 0.5, p)
	var climb := smoothstep(0.42, 0.60, p)
	var lean := smoothstep(0.56, 0.71, p)
	var at := start.lerp(Vector3(x, 0, 14), walk)
	at.z = lerpf(at.z, 1.0 if actor == _kai else 3.0, climb)
	at.y = 14.5 * climb + 8.0 * _arc(climb) + bounce * (1.0 - smoothstep(-0.07, 0.08, p))
	at.y += 1.4 * absf(sin(walk * PI * 5))
	var pose := "watch" if actor == _kai else ("jump" if at.y > 1.5 else "play")
	if p >= 0.06:
		pose = "off"
	if lean > 0.1:
		pose = "sleep"
	_actor(actor, at, pose, step if p < 0.12 else floori(walk * 12), p > 0.15 and p < 0.34, lean)


func _arc(u: float) -> float:
	return maxf(0.0, 4.0 * u * (1.0 - u))


func _frame(at: Vector3, height: float, yaw: float, pitch: float, screen_y: float) -> void:
	_camera.rotation_degrees = Vector3(-pitch, yaw, 0)
	_camera.size = height
	_camera.position = at + _camera.basis.z * 360 + _camera.basis.y * (screen_y - 0.5) * height


func dialogue_anchors() -> Dictionary:
	var size := get_viewport().get_visible_rect().size
	var kai := _kai.to_global(Vector3.UP * 3 * _kai.pixel_size)
	var milo := _milo.to_global(Vector3.UP * 3 * _milo.pixel_size)
	return {"kai": _camera.unproject_position(kai) / size, "milo": _camera.unproject_position(milo) / size}


func _actor(actor: Sprite3D, feet: Vector3, pose: String, step: int, left := false, lean := 0.0) -> void:
	actor.texture = _people.frame("kai" if actor == _kai else "milo", pose, step % 4)
	actor.flip_h = left
	actor.rotation_degrees = Vector3(-60 * lean, _camera.rotation_degrees.y * (1.0 - lean), 0)
	actor.position = feet + actor.basis.y * (16.0 * actor.pixel_size)
	var shade := _kai_shadow if actor == _kai else _milo_shadow
	shade.visible = feet.y < 11.0
	shade.position = Vector3(feet.x, 0.45 if actor == _kai else 0.5, feet.z)
	shade.scale.x = 0.89 - 0.022 * feet.y


# Batch the solids by rigid part. Winding keeps shared internal faces out of view.
func _face(corner: Vector3, u: Vector3, v: Vector3, tint: Color) -> void:
	_blocks.set_color(tint)
	for point in [corner, corner + u, corner + u + v, corner, corner + u + v, corner + v]:
		_blocks.add_vertex(point)


func _box(x: float, y: float, z: float, w: float, h: float, d: float, tint: Color) -> void:
	var a := Vector3(x, y, z)
	var dx := Vector3.RIGHT * w
	var dy := Vector3.UP * h
	var dz := Vector3.BACK * d
	var shade := tint.lerp(INK, 0.32)
	_face(a + dz, dy, dx, tint)
	_face(a, dx, dy, shade)
	_face(a + dx, dz, dy, shade)
	_face(a, dy, dz, shade)
	_face(a + dy, dx, dz, tint.lerp(SUN, 0.28))
	_face(a, dz, dx, tint.lerp(INK, 0.55))


func _bake(parent: Node3D) -> void:
	var model := MeshInstance3D.new()
	model.mesh = _blocks.commit()
	model.material_override = _paint
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(model)
	_blocks.begin(Mesh.PRIMITIVE_TRIANGLES)


func _mount(sprite: Sprite3D, parent: Node3D, pixel: float) -> void:
	sprite.pixel_size = pixel
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.shaded = false
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(sprite)


func _picture(img: Image, at: Vector3, flat := false, pixel := 1.0, parent: Node3D = self) -> Sprite3D:
	var layer := Sprite3D.new()
	_mount(layer, parent, pixel)
	layer.texture = ImageTexture.create_from_image(img)
	layer.position = at
	if flat:
		layer.rotation_degrees.x = -90
	return layer


func _canvas(w: int, h: int, tint := Color.TRANSPARENT) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(tint)
	return img


func _rect(img: Image, x: int, y: int, w: int, h: int, tint: Color) -> void:
	img.fill_rect(Rect2i(x, y, w, h), tint)


func _oval(img: Image, x: int, y: int, rx: int, ry: int, tint: Color) -> void:
	for line in range(-ry, ry):
		var span := roundi(rx * sqrt(1.0 - pow((line + 0.5) / ry, 2)))
		if span > 0:
			_rect(img, x - span, y + line, 2 * span, 1, tint)


func _bedroom() -> void:
	_box(-84, -10, -44, 160, 9.9, 81, WOOD)
	_box(-84, -11, 37, 160, 11, 2, PLUM)
	_box(-84, -3, 39, 160, 2, 1, OAK)
	_box(-84, 0, -44, 4, 74, 46, WOOD)
	_box(-80, 0, -44, 8, 74, 3, OAK)
	_box(-72, 0, -44, 38, 31, 3, OAK)
	_box(-72, 65, -44, 38, 9, 3, OAK)
	_box(-34, 0, -44, 107, 74, 3, Color("e99a7b"))
	_box(-80, 0, -41, 152, 14, 1, WOOD)
	_box(-80, 14, -41, 152, 2, 2, HONEY)
	_box(-85, 70, -45, 162, 6, 8, PLUM)
	_box(-80, 68, -41, 151, 2, 3, OAK)
	_box(-85, 70, -37, 6, 6, 75, PLUM)
	# The near jamb of each door is cut away with the fourth wall.
	_box(-85, 0, 2, 6, 70, 3, PLUM)
	_box(-84, 66, 5, 4, 4, 31, OAK)
	_box(-84, 0, 5, 4, 0.2, 31, HONEY)
	_box(71, 0, -41, 5, 74, 20, WOOD)
	_box(69, 0, -21, 8, 65, 5, PLUM)
	_box(69, 65, -21, 8, 9, 47, PLUM)
	_box(70, 62, -16, 6, 3, 41, OAK)
	_box(71, 0, -16, 4, 0.2, 38, HONEY)
	for x in [-79, -5, 66]:
		_box(x, WATER, 24, 8, 11, 8, INK)
	_floor()
	_window()
	_bed()
	_desk()


func _floor() -> void:
	var boards := _canvas(160, 81, HONEY)
	for i in 9:
		var y := i * 9
		_rect(boards, 0, y, 160, 8, HONEY.lerp(OAK, (i * 3 % 5) * 0.055))
		_rect(boards, 0, y + 8, 160, 1, OAK)
		for x in range(11 + i * 21 % 39, 160, 48):
			_rect(boards, x, y, 1, 8, OAK)
	_rect(boards, 0, 0, 157, 12, OAK)
	_rect(boards, 0, 12, 66, 36, OAK)
	for y in range(49, 81):
		var x := 12 + floori((y - 49) * 0.5)
		var shine := HONEY if y % 9 == 8 else Color("ffc988")
		_rect(boards, x, y, 13, 1, shine)
		_rect(boards, x + 15, y, 12, 1, shine)
	_picture(boards, Vector3(-4, 0, -3.5), true)
	var rug := _canvas(98, 34)
	_oval(rug, 49, 17, 49, 17, WOOD)
	_oval(rug, 49, 17, 46, 16, Color("dd735a"))
	_oval(rug, 49, 17, 41, 13, PAPER)
	_oval(rug, 49, 17, 39, 12, Color("f48b60"))
	_picture(rug, Vector3(5, 0.17, 17), true)


func _window() -> void:
	for x in [-74, -54, -34]:
		_box(x, 30, -41, 2, 36, 2, PAPER)
	_box(-74, 53, -41, 42, 2, 1, PAPER)
	_box(-76, 28, -41, 46, 3, 7, HONEY)
	_box(-78, 64, -38, 50, 2, 2, PLUM)
	var cloth := _canvas(48, 36)
	for y in 36:
		var fold := roundi(4 + absf(y - 24.0) * 0.28)
		for side in [0, 1]:
			var x := 0 if side == 0 else 48 - fold
			_rect(cloth, x, y, fold, 1, BLUE)
			_rect(cloth, x + 1, y, 2, 1, Color("787bb3"))
			if y in [23, 24]:
				_rect(cloth, x, y, fold, 1, HONEY)
	_picture(cloth, Vector3(-53, 46, -35))


func _bed() -> void:
	for x in [-79, -24]:
		_box(x, 0, -37, 5, 23, 4, WOOD)
		_box(x, 0, 0, 5, 8, 5, PLUM)
	_box(-74, 5, -37, 50, 17, 4, OAK)
	_box(-79, 5, -33, 60, 3, 38, PLUM)
	_box(-78, 8, -33, 58, 6, 36, PAPER)
	for x in [-75, -47]:
		_box(x, 14, -32, 24, 2, 11, SUN)
	_box(-79, 8, 3, 60, 6, 2, BLUE)
	_box(-79, 10, 5, 60, 1, 0.5, MINT)
	var cover := _canvas(60, 20, Color("5279a4"))
	_rect(cover, 0, 0, 60, 4, MINT)
	_rect(cover, 0, 4, 60, 1, PAPER)
	_rect(cover, 0, 17, 60, 2, BLUE)
	for x in range(3, 60, 9):
		_rect(cover, x, 7, 2, 8, Color("659ab5"))
	_picture(cover, Vector3(-49, 14.15, -7), true)
	_quilt = _picture(cover, Vector3.ZERO)
	_quilt.rotation_degrees.x = -60


func _desk() -> void:
	_box(-16, 17, -38, 80, 3, 20, WOOD)
	_box(-16, 20, -38, 80, 1, 20, HONEY)
	for x in [-14, 57]:
		_box(x, 0, -37, 5, 17, 17, WOOD)
	_box(39, 3, -37, 18, 14, 16, OAK)
	for y in [6, 13]:
		_box(45, y, -21, 5, 1, 1, PAPER)
	_box(-28, 32, -41, 56, 36, 2, WOOD)
	_picture(_chart(), MAP, false, 0.5)
	var pool := _canvas(40, 54)
	_oval(pool, 20, 27, 20, 27, Color("f5ad76"))
	_oval(pool, 20, 28, 16, 23, Color("ffca80"))
	_oval(pool, 20, 28, 12, 17, Color("ffdd90"))
	_light = _picture(pool, Vector3(49, 39, -40.5))
	_box(42, 21, -34, 12, 2, 9, PLUM)
	_box(47, 23, -31, 2, 15, 2, WOOD)
	var silk := _canvas(22, 15)
	for row in 15:
		var w := 6 + floori(row * 0.37)
		_rect(silk, 11 - w, row, w * 2, 1, WOOD)
		if row in [0, 14]:
			continue
		_rect(silk, 12 - w, row, w * 2 - 2, 1, Color("ffaf51"))
		_rect(silk, 13 - w, row, w, 1, Color("ffe483"))
		_rect(silk, 9, row, 2, 1, SUN)
	_rect(silk, 1, 12, 20, 2, SUN)
	_lamp = _picture(silk, Vector3(48, 43.5, -27))
	_box(18, 21, -30, 23, 14, 8, PLUM)
	_box(36, 35, -29, 1, 9, 1, INK)
	var dial := _canvas(44, 24, Color("dc7257"))
	_rect(dial, 1, 1, 42, 2, HONEY)
	_oval(dial, 12, 13, 9, 9, PLUM)
	for y in range(7, 20, 3):
		_rect(dial, 6, y, 12, 1, WOOD)
	_rect(dial, 23, 5, 18, 7, INK)
	_rect(dial, 24, 6, 16, 4, MINT)
	_rect(dial, 29, 6, 1, 5, RED)
	for x in [27, 37]:
		_oval(dial, x, 17, 4, 4, PLUM)
		_oval(dial, x, 16, 3, 3, PAPER)
	_picture(dial, Vector3(29.5, 28, -21.7), false, 0.5)
	for i in 3:
		_box(-10 + 2 * (i % 2), 21 + 2 * i, -34, 13, 2, 9, [BLUE, PAPER, RED][i])


func _chart() -> Image:
	var page := _canvas(106, 64, PAPER)
	for y in 64:
		var left := 35 + roundi(10 * sin(y * 0.12) + 4 * sin(y * 0.29))
		var width := 26 + roundi(7 * cos(y * 0.22))
		_rect(page, left, y, width, 1, SEA)
		_rect(page, left + 1, y, width - 2, 1, Color("86cebd"))
	for x in [6, 19, 76, 88]:
		for y in [5, 20, 48]:
			_rect(page, x, y, 9, 10, Color("efbd82"))
	_rect(page, 36, 0, 1, 64, HONEY)
	_rect(page, 72, 0, 1, 64, HONEY)
	for i in 28:
		var x := 12 + 3 * i
		var y := 45 - i + roundi(6 * sin(i * 0.51))
		_rect(page, x, y, 2, 2, WOOD)
		if i % 9 == 0:
			_oval(page, x, y, 4, 4, RED)
			_rect(page, x - 1, y - 1, 2, 2, SUN)
	for x in [3, 103]:
		_oval(page, x, 3, 2, 2, BLUE)
	return page


func _practice() -> Image:
	var screen := _canvas(56, 32, Color("246e76"))
	_rect(screen, 0, 24, 21, 8, MINT)
	_rect(screen, 37, 24, 19, 8, MINT)
	_rect(screen, 43, 4, 3, 20, SEA)
	_rect(screen, 12, 3, 39, 2, MINT)
	_rect(screen, 28, 5, 1, 10, SUN)
	_rect(screen, 20, 15, 18, 3, HONEY)
	_rect(screen, 7, 16, 8, 7, SUN)
	_rect(screen, 10, 18, 5, 2, BLUE)
	for x in [7, 12]:
		_rect(screen, x, 23, 3, 1, HONEY)
	return screen


func _seascape() -> void:
	var sky := _canvas(980, 288, Color("746397"))
	for i in range(0, 92, 2):
		_rect(sky, 0, 180 + i, 980, 2, Color("746397").lerp(Color("ffc484"), smoothstep(0, 88, i)))
	_oval(sky, 488, 250, 11, 11, SUN)
	for i in 14:
		var x := 8 + i * 68
		var y := 222 + (i * 31) % 28
		_rect(sky, x, y, 50, 1, PAPER)
		_rect(sky, x + 6, y - 2, 27, 2, Color("ffd4a3"))
		_rect(sky, x + 10, y - 4, 9, 2, Color("ffd4a3"))
	_picture(sky, Vector3(100, 202, -240), false, 2)
	var shore := _canvas(980, 67)
	for x in range(0, 960, 12):
		var row := 39 + (x * 5) % 16
		_rect(shore, x, row, 12, 67 - row, Color("aa748b"))
		if x % 5 == 0:
			_rect(shore, x + 2, row - 6, 3, 6, Color("aa748b"))
	for x in range(0, 960, 17):
		var row := 51 + (x * 7) % 11
		_rect(shore, x, row, 17, 67 - row, Color("785e80"))
		_rect(shore, x + 4, row + 3, 4, 2, HONEY)
	_picture(shore, Vector3(100, WATER + 42, -170), false, 1.5)
	var sea := _canvas(1000, 800, DEEP)
	for i in range(0, 256, 2):
		var c := Color("6bbab7").lerp(DEEP, smoothstep(0, 237, i))
		_rect(sea, 0, i, 1000, 2, c)
	for i in 530:
		var x := (i * 433) % 970
		var y := (i * 17 + (i % 3) * 7) % 195
		var c := sea.get_pixel(x, y).lerp(MINT, 0.20)
		_rect(sea, x, y, 3 + i % 17, 1, c)
	_picture(sea, Vector3(100, WATER, 610), true, 2)
	var glints := _canvas(800, 300)
	for i in 210:
		var x := (i * 313) % 780
		var y := (i * 19 + (i % 3) * 7) % 295
		_rect(glints, x, y, 3 + i % 8, 2, Color("ffda9e") if x > 381 and x < 428 else MINT)
	_sparkle = _picture(glints, Vector3(100, WATER + 0.2, -35), true)
	_lighthouse()


func _lighthouse() -> void:
	var tower := _canvas(42, 66)
	_rect(tower, 0, 59, 42, 7, PLUM)
	_rect(tower, 8, 55, 25, 4, BLUE)
	for i in range(18, 55):
		var w := 5 + floori((i - 18) * 0.11)
		_rect(tower, 21 - w, i, w * 2, 1, PAPER if i % 20 < 10 else Color("bb5d68"))
		_rect(tower, 21 + w - 3, i, 3, 1, WOOD)
	_rect(tower, 12, 16, 18, 3, PLUM)
	_rect(tower, 16, 8, 10, 8, PLUM)
	_rect(tower, 17, 9, 7, 6, SUN)
	for i in 7:
		_rect(tower, 20 - i, 2 + i, 2 + 2 * i, 1, RED)
	_picture(tower, Vector3(226, WATER + 26.4, -115), false, 0.8)


func _balcony() -> void:
	_box(-161, -7, 3, 77, 5, 34, BLUE)
	_box(-161, -2, 3, 77, 2, 34, MINT)
	_box(-161, -4, 37, 77, 1, 1, SEA)
	for x in [-158, -92]:
		_box(x, WATER, 24, 6, 14, 6, BLUE)
	for x in range(-161, -86, 9):
		_box(x, 0, 3, 2, 14, 2, SEA)
	_box(-161, 14, 2, 77, 2, 4, PAPER)
	for i in 5:
		_box(-167 - 6 * i, -19, 6, 6, 16 - 3 * i, 30, SEA)
	_box(-300, -19, 6, 109, 4, 30, SEA)
	_box(-300, -7, 6, 109, 1, 2, MINT)
	for x in range(-295, -191, 17):
		_box(x, -15, 6, 2, 8, 2, SEA)
	_box(-159, 16, 3, 2, 28, 2, BLUE)
	_box(-162, 44, 1, 8, 10, 6, PAPER)
	_box(-163, 54, 0, 10, 2, 8, SEA)
	for x in [-153, -104]:
		_box(x, 16, 1, 17, 5, 6, WOOD)
		for offset in [2, 6, 11]:
			_box(x + offset, 21, 2, 4, 3 + offset % 4, 4, SEA)
			_box(x + offset + 1, 24 + offset % 4, 3, 2, 2, 2, HONEY if offset == 6 else RED)


func _piers() -> void:
	for side in [0, 1]:
		var x := 76 if side == 0 else int(RIGHT_PIER)
		var width := int(LEFT_PIER) - x if side == 0 else 192
		_box(x, -8, -18, width, 6, 36, BLUE)
		_box(x, -2, -18, width, 2, 36, HONEY)
		_box(x, -4, 18, width, 1, 0.5, WOOD)
		for post in range(x + 8, x + width, 18):
			_box(post, WATER, 9, 5, 13, 6, INK)
			_box(post, 0, -18, 3, 13, 3, BLUE)
		_box(x, 11, -15, width, 2, 1, PAPER)
		_box(x, 4, -15, width, 1, 1, BLUE)
	for post in [116, 206]:
		_box(post, 0, -17, 4, 17, 4, PLUM)
		_box(post - 1, 17, -18, 6, 2, 6, BLUE)
		_box(post, 19, -17, 4, 4, 4, RED)
		_box(post + 1, 20, -13, 2, 2, 0.5, PAPER)


func _gate() -> void:
	_box(STOP - 2, 0, -10, 4, 18, 4, INK)
	_box(STOP - 1, 13, -7, 2, 3, 2, HONEY)
	_bake(self)
	add_child(_barrier)
	_barrier.name = "WestStop"
	_barrier.position = Vector3(STOP, 15, -6)
	for i in 6:
		_box(-1, -2, i * 4, 2, 4, 4, PAPER if i % 2 == 0 else RED)
	_bake(_barrier)
	var sign := _canvas(16, 25, INK)
	for i in range(1, 24):
		for x in range(1, 15):
			sign.set_pixel(x, i, RED if (i + x) % 8 < 4 else SUN)
	_oval(sign, 8, 8, 8, 8, INK)
	_oval(sign, 8, 8, 7, 7, RED)
	_rect(sign, 4, 7, 8, 2, SUN)
	_gate_sign = _picture(sign, Vector3(STOP + 2, 15, 18.5))


func _leaf(hinge: Node3D, x: float, direction: int) -> void:
	add_child(hinge)
	hinge.name = "WestLeaf" if direction > 0 else "EastLeaf"
	hinge.position.x = x
	var width := (RIGHT_PIER - LEFT_PIER) / 2.0 - 0.5
	var start := 0.0 if direction == 1 else -width
	_box(start, -4, -16, width, 3, 32, BLUE)
	_box(start, -1, -16, width, 1, 32, OAK)
	_box(start, 9, -12, width, 2, 2, HONEY)
	for i in 4:
		_box(start + i * 12 + 1, 0, -12, 2, 9, 2, BLUE)
	for i in 6:
		_box(start + 2 + i * 6, -3, 16, 3, 2, 0.5, HONEY)
	_bake(hinge)


func _boat() -> void:
	add_child(_ferry)
	_ferry.name = "Ferry"
	_box(-19, 0, -24, 38, 7, 40, RED)
	_box(-16, 0, 16, 32, 7, 5, WOOD)
	_box(-12, 0, 21, 24, 7, 4, RED)
	_box(-20, 7, -24, 40, 2, 42, INK)
	_box(-16, 7, 18, 32, 2, 5, BLUE)
	_box(-12, 7, 23, 24, 2, 3, INK)
	_box(-17, 9, -22, 34, 10, 35, PAPER)
	_box(-18, 19, -23, 36, 2, 37, SEA)
	_box(-12, 21, -10, 24, 8, 16, PAPER)
	_box(-13, 29, -11, 26, 2, 18, RED)
	_box(-4, 21, -20, 8, 12, 7, RED)
	_box(-4, 33, -20, 8, 3, 7, INK)
	_box(-1, 31, 1, 2, 6, 2, WOOD)
	_box(-4, 37, 0, 8, 1, 3, PAPER)
	for i in 5:
		_box(-14 + 6 * i, 12, 13, 4, 5, 0.3, BLUE)
	for i in 3:
		_box(-10 + i * 7, 23, 6, 6, 5, 0.3, BLUE)
	for side in [-1, 1]:
		for i in 5:
			_box(side * (23 + i * 2) - 1, 0.4, -28 - 10 * i, 2, 0.5, 8, PAPER)
	_bake(_ferry)
