extends RefCounted

const WALNUT_LIGHT := Color("#694630")
const WALNUT_DARK := Color("#302018")
const METAL_LIGHT := Color("#e2d0b1")
const METAL_DARK := Color("#8d7b62")
const INNER_LIGHT := Color("#b8aa94")
const INNER_DARK := Color("#817766")
const INK := Color("#302820")


# The pilot lamp indicates power, not whether the optional picture filter is enabled.
@warning_ignore("unused_parameter")
static func paint(canvas: CanvasItem, area: Vector2, screen: Rect2, left: Array[Rect2],
		right: Array[Rect2], scale: float, crt: bool, channel: String) -> void:
	if not area.is_finite() or area.x <= 0.0 or area.y <= 0.0:
		return
	if not screen.has_area() or not screen.position.is_finite() or not screen.size.is_finite():
		return
	var view := Rect2(Vector2.ZERO, area)
	var aperture := screen.intersection(view)
	if not aperture.has_area():
		return
	var requested := scale if is_finite(scale) and scale > 0.0 else 1.0
	var u := minf(requested, minf(minf(area.x, area.y) / 230.0, aperture.size.y / 96.0))
	var left_rail := _bounds(left, view)
	var right_rail := _bounds(right, view)
	var content := aperture
	if left_rail.has_area():
		content = content.merge(left_rail)
	if right_rail.has_area():
		content = content.merge(right_rail)
	var stacked := area.x <= area.y
	var spacious := clampf((aperture.size.y / u - 150.0) / 280.0, 0.0, 1.0)
	var top := lerpf(5.5, 12.0, spacious) * u
	var base := lerpf(17.0, 24.0, spacious) * u
	var shoulder := 9.0 * u if stacked else 14.0 * u
	var tail := shoulder if stacked else 44.0 * u
	if not stacked:
		tail = maxf(shoulder, aperture.end.x + 123.0 * u - content.end.x)
	var fit := Rect2(
		Vector2(minf(8.0 * u, maxf(0.0, content.position.x - 4.0 * u)), 2.0 * u),
		Vector2.ZERO)
	fit.end = Vector2(
		area.x - minf(8.0 * u, maxf(0.0, area.x - content.end.x - 4.0 * u)),
		area.y - 2.0 * u)
	var body := content.grow_individual(shoulder, top, tail, base).intersection(fit)
	if not body.has_area():
		return
	var radius := lerpf(9.0, 15.0, spacious) * u
	_face(canvas, body, radius, Color("#281b15"), Color("#160f0c"), aperture)
	var wood := body.grow(-1.25 * u)
	_face(canvas, wood, radius - u, Color("#9b704d"), Color("#3d2c22"), aperture)
	wood = wood.grow_individual(-u, -1.5 * u, -u, -2.0 * u)
	_face(canvas, wood, radius - 2.0 * u, WALNUT_LIGHT, WALNUT_DARK, aperture)
	_woodgrain(canvas, wood, aperture, radius, u)

	var trim_left := minf(8.0 * u, maxf(0.0, aperture.position.x - wood.position.x))
	var trim_right := minf(9.0 * u, maxf(0.0, wood.end.x - aperture.end.x))
	var trim_top := top * 0.62
	var trim_bottom := 6.0 * u
	if stacked:
		if right_rail.has_area():
			trim_top = minf(trim_top, maxf(0.0, aperture.position.y - right_rail.end.y - 4.0 * u))
		if left_rail.has_area():
			trim_bottom = minf(trim_bottom, maxf(0.0, left_rail.position.y - aperture.end.y - 4.0 * u))
	elif left_rail.has_area():
		trim_left = minf(trim_left, maxf(0.0, aperture.position.x - left_rail.end.x - u))
	if not stacked and right_rail.has_area():
		trim_right = minf(trim_right, maxf(0.0, right_rail.position.x - aperture.end.x - u))
	var bezel := aperture.grow_individual(trim_left, trim_top, trim_right, trim_bottom).intersection(wood)
	_face(canvas, bezel, 8.0 * u, Color("#4c3a2a"), Color("#261913"), aperture)
	_face(canvas, bezel.grow(-0.9 * u), 7.0 * u, METAL_LIGHT, METAL_DARK, aperture)
	var well := aperture.grow_individual(trim_left * 0.48, trim_top * 0.45,
		trim_right * 0.45, trim_bottom * 0.48).intersection(wood)
	_face(canvas, well, 3.0 * u, Color("#413931"), Color("#292722"), aperture)
	_face(canvas, well.grow(-0.9 * u), 2.0 * u, Color("#1b1a17"), Color("#171a18"), aperture)

	if stacked:
		_shelf(canvas, wood, aperture, right_rail, right, u)
		_shelf(canvas, wood, aperture, left_rail, left, u)
		if left_rail.has_area() and left_rail.position.y >= aperture.end.y:
			var spare := wood.end.x - left_rail.end.x
			_speaker(canvas, Rect2(left_rail.end.x + 9.0 * u, left_rail.position.y + 4.0 * u,
				spare - 15.0 * u, left_rail.size.y - 8.0 * u), u)
	else:
		_sockets(canvas, left_rail, left, wood, aperture, u)
		var bank := Rect2(aperture.end.x + trim_right, wood.position.y + 1.5 * u,
			wood.end.x - aperture.end.x - trim_right - 3.0 * u, wood.size.y - 3.0 * u)
		_hardware(canvas, bank, right_rail, right, aperture, u, channel)

	var band_end := wood.end.y
	if stacked and left_rail.has_area():
		band_end = minf(band_end, left_rail.position.y - 5.0 * u)
	var lip := maxf(aperture.end.y, bezel.end.y)
	var nameplate := Rect2(aperture.position.x + 12.0 * u, lip + 0.75 * u,
		aperture.size.x - 24.0 * u, band_end - lip - 2.0 * u)
	if stacked and nameplate.size.y < 9.0 * u and left_rail.has_area():
		nameplate = Rect2(wood.position.x + 6.0 * u, left_rail.position.y + 6.0 * u,
			left_rail.position.x - wood.position.x - 14.0 * u, left_rail.size.y - 12.0 * u)
	_badge(canvas, nameplate, u, channel)


static func _bounds(rects: Array[Rect2], view: Rect2) -> Rect2:
	var bounds := Rect2()
	for rect in rects:
		if not rect.has_area() or not rect.position.is_finite() or not rect.size.is_finite():
			continue
		var visible := rect.intersection(view)
		if visible.has_area():
			bounds = bounds.merge(visible) if bounds.has_area() else visible
	return bounds


static func _shelf(canvas: CanvasItem, wood: Rect2, aperture: Rect2, rail: Rect2,
		buttons: Array[Rect2], u: float) -> void:
	if not rail.has_area():
		return
	var shelf := Rect2(wood.position.x + 3.0 * u, rail.position.y - 4.0 * u,
		wood.size.x - 6.0 * u, rail.size.y + 8.0 * u).intersection(wood)
	_face(canvas, shelf, 5.0 * u, Color("#3a251b"), Color("#261911"), aperture)
	_face(canvas, shelf.grow(-u), 4.0 * u, METAL_LIGHT, METAL_DARK, aperture)
	_sockets(canvas, rail, buttons, shelf, aperture, u)


static func _sockets(canvas: CanvasItem, rail: Rect2, buttons: Array[Rect2], surface: Rect2,
		aperture: Rect2, u: float) -> void:
	if not rail.has_area():
		return
	var recess := rail.grow(3.0 * u).intersection(surface)
	_face(canvas, recess, 5.0 * u, Color("#513d2e"), Color("#b09a78"), aperture)
	_face(canvas, recess.grow(-u), 4.0 * u, Color("#241b16"), Color("#43352b"), aperture)
	for button in buttons:
		if button.has_area():
			_face(canvas, button.grow(1.0 * u).intersection(recess), 3.0 * u,
				Color("#100e0d"), Color("#615142"), aperture)


static func _hardware(canvas: CanvasItem, bank: Rect2, rail: Rect2, buttons: Array[Rect2],
		aperture: Rect2, u: float, channel: String) -> void:
	if not bank.has_area():
		return
	_face(canvas, bank, 6.0 * u, Color("#3d2d23"), Color("#211a16"))
	_face(canvas, bank.grow(-u), 5.0 * u, METAL_LIGHT, METAL_DARK)
	var face := bank.grow(-2.2 * u)
	_face(canvas, face, 4.0 * u, INNER_LIGHT, INNER_DARK)
	_brush(canvas, face.grow(-3.0 * u), u, 25, true)
	_sockets(canvas, rail, buttons, bank, aperture, u)
	var margin := minf(8.0 * u, face.size.x * 0.12)
	var top_end := rail.position.y - 5.0 * u if rail.has_area() else face.position.y + face.size.y * 0.52
	var bottom_start := rail.end.y + 5.0 * u if rail.has_area() else top_end + 4.0 * u
	var upper := Rect2(face.position.x + margin, face.position.y + 4.0 * u,
		face.size.x - 2.0 * margin, top_end - face.position.y - 4.0 * u)
	if upper.size.y >= 72.0 * u:
		_engrave(canvas, Rect2(upper.position, Vector2(upper.size.x, 11.0 * u)),
			"CHANNEL", u, Color("#453a30"))
		upper = upper.grow_individual(0, -11.0 * u, 0, 0)
	var radius := minf(27.0 * u, minf(upper.size.x, upper.size.y) * 0.42)
	if radius >= 17.0 * u:
		_dial(canvas, upper.get_center(), radius, u, channel)
	var lower := Rect2(face.position.x + margin, bottom_start,
		face.size.x - 2.0 * margin, face.end.y - bottom_start - 3.0 * u)
	if lower.size.y > 70.0 * u:
		lower.position.y += (lower.size.y - 70.0 * u) * 0.35
		lower.size.y = 70.0 * u
	if lower.size.y >= 6.0 * u:
		_speaker(canvas, lower, u)
	elif rail.has_area():
		var beside := Rect2(face.position.x + u, rail.position.y + 6.0 * u,
			rail.position.x - face.position.x - 5.0 * u, rail.size.y - 12.0 * u)
		_speaker(canvas, beside.intersection(face), u)


static func _dial(canvas: CanvasItem, center: Vector2, radius: float, u: float,
		channel: String) -> void:
	canvas.draw_circle(center + Vector2(0, 1.4 * u), radius * 0.83, Color("#48382b"), true, -1, true)
	canvas.draw_circle(center, radius * 0.8, Color("#211b17"), true, -1, true)
	canvas.draw_circle(center, radius * 0.73, Color("#bda788"), true, -1, true)
	canvas.draw_circle(center, radius * 0.66, Color("#4c4136"), true, -1, true)
	for i in 12:
		var angle := lerpf(-PI * 1.24, PI * 0.24, float(i) / 11.0)
		var ray := Vector2.from_angle(angle)
		canvas.draw_line(center + ray * radius * 0.87, center + ray * radius,
			INK, (1.3 if i % 3 == 0 else 0.75) * u, true)
	for i in 36:
		var ray := Vector2.from_angle(TAU * float(i) / 36.0)
		var tone := Color("#9d8a71") if ray.y < 0.0 else Color("#67574a")
		canvas.draw_line(center + ray * radius * 0.56, center + ray * radius * 0.66,
			tone, 0.8 * u, true)
	canvas.draw_circle(center, radius * 0.55, Color("#aa9578"), true, -1, true)
	canvas.draw_circle(center, radius * 0.49, Color("#302820"), true, -1, true)
	canvas.draw_arc(center, radius * 0.44, -PI, -0.3, 14, Color("#65584a"), u, true)
	var slot := 0
	for character in channel.left(8):
		if character.is_valid_int():
			slot = (slot * 10 + character.to_int()) % 12
	var ray := Vector2.from_angle(lerpf(-PI * 1.24, PI * 0.24, float(slot) / 11.0))
	canvas.draw_line(center + ray * radius * 0.30, center + ray * radius * 0.53,
		Color("#f2dbac"), 2.0 * u, true)


static func _speaker(canvas: CanvasItem, grille: Rect2, u: float) -> void:
	if grille.size.x < 6.0 * u or grille.size.y < 6.0 * u:
		return
	_face(canvas, grille, 3.5 * u, Color("#514336"), Color("#d0b996"))
	var well := grille.grow(-u)
	_face(canvas, well, 2.5 * u, Color("#211a16"), Color("#3b3028"))
	var louvres := well.grow_individual(-2.0 * u, -1.5 * u, -2.0 * u, -1.5 * u)
	if not louvres.has_area():
		return
	var rows := clampi(floori(louvres.size.y / (4.8 * u)), 1, 13)
	for i in rows:
		var y := louvres.position.y + (float(i) + 0.5) * louvres.size.y / float(rows)
		var from := Vector2(louvres.position.x, y)
		var to := Vector2(louvres.end.x, y)
		canvas.draw_line(from + Vector2(0, u), to + Vector2(0, u), Color("#67574a"), 0.8 * u, true)
		canvas.draw_line(from, to, Color("#120f0e"), 1.8 * u, true)


static func _badge(canvas: CanvasItem, band: Rect2, u: float, channel: String) -> void:
	if band.size.x < 42.0 * u or band.size.y < 7.0 * u:
		return
	var wide := band.size.x >= 152.0 * u
	var width := minf(band.size.x - 13.0 * u, (133.0 if wide else 87.0) * u)
	var plate := Rect2(band.position.x, band.get_center().y - minf(7.5 * u, band.size.y * 0.5),
		width, minf(15.0 * u, band.size.y))
	_face(canvas, plate, 1.6 * u, METAL_LIGHT, METAL_DARK)
	_face(canvas, plate.grow(-0.8 * u), 1.0 * u, Color("#c5b495"), Color("#ab9778"))
	_engrave(canvas, plate.grow_individual(-2.0 * u, 0, -2.0 * u, 0),
		"RELAY  C-79" if plate.size.x >= 62.0 * u else "C-79", u, INK)
	var lamp := Vector2(band.end.x - 5.0 * u, band.get_center().y)
	var tuning := channel.strip_edges().to_upper().left(8)
	if wide and not tuning.is_empty():
		var readout := Rect2(band.end.x - 80.0 * u, plate.position.y, 61.0 * u, plate.size.y)
		if readout.position.x > plate.end.x + 3.0 * u:
			_face(canvas, readout, 2.0 * u, Color("#241b16"), Color("#3e2d22"))
			_engrave(canvas, readout.grow(-u), "CH  " + tuning, u, Color("#ebc991"))
	if lamp.x > plate.end.x + 3.0 * u:
		canvas.draw_circle(lamp, 4.3 * u, Color("#241918"), true, -1, true)
		canvas.draw_circle(lamp, 3.0 * u, Color("#a83b25"), true, -1, true)
		canvas.draw_circle(lamp - Vector2(0.45, 0.65) * u, 1.6 * u, Color("#ff9861"), true, -1, true)


static func _engrave(canvas: CanvasItem, box: Rect2, text: String, u: float, ink: Color) -> void:
	var font := ThemeDB.fallback_font
	if font == null or not box.has_area():
		return
	var size := mini(roundi(11.0 * u), floori(box.size.y))
	var minimum := maxi(1, roundi(7.0 * u))
	while size >= minimum:
		var measured := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
		if measured.x <= box.size.x and measured.y <= box.size.y + u:
			var baseline := box.get_center() + Vector2(-measured.x * 0.5,
				(font.get_ascent(size) - font.get_descent(size)) * 0.5)
			canvas.draw_string(font, baseline.round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)
			return
		size -= 1


static func _woodgrain(canvas: CanvasItem, wood: Rect2, aperture: Rect2, radius: float,
		u: float) -> void:
	var edge := wood.grow(-0.85 * u)
	if not edge.has_area():
		return
	# Grain stays away from both the rounded corners and the picture cutout.
	var clearance := aperture.grow(maxf(1.0, u))
	var middle := Rect2(edge.position.x + radius, edge.position.y,
		edge.size.x - 2.0 * radius, edge.size.y)
	var top := Rect2(middle.position, Vector2(middle.size.x, minf(edge.end.y, clearance.position.y) - edge.position.y))
	var bottom := Rect2(middle.position.x, maxf(edge.position.y, clearance.end.y),
		middle.size.x, edge.end.y - maxf(edge.position.y, clearance.end.y))
	var y0 := maxf(edge.position.y + radius, clearance.position.y)
	var y1 := minf(edge.end.y - radius, clearance.end.y)
	_brush(canvas, top, u, 6, false)
	_brush(canvas, bottom, u, 7, false)
	_brush(canvas, Rect2(edge.position.x, y0, clearance.position.x - edge.position.x, y1 - y0), u, 25, false)
	_brush(canvas, Rect2(clearance.end.x, y0, edge.end.x - clearance.end.x, y1 - y0), u, 25, false)


static func _brush(canvas: CanvasItem, zone: Rect2, u: float, limit: int, metal: bool) -> void:
	if zone.size.x < 2.0 * u or zone.size.y < 2.0 * u:
		return
	var count := clampi(ceili(zone.size.y / (3.2 if metal else 4.1) / u), 1, limit)
	var pitch := zone.size.y / float(count)
	var segments := clampi(ceili(zone.size.x / (42.0 * u)), 2, 8)
	for row in count:
		var phase := float(row) * 2.39
		var center := zone.position.y + (float(row) + 0.5) * pitch
		var from := zone.position.x + (0.50 + sin(phase) * 0.36) * 0.22 * zone.size.x
		var to := zone.end.x - (0.52 + cos(phase) * 0.39) * 0.22 * zone.size.x
		var path := PackedVector2Array()
		for i in segments + 1:
			var t := float(i) / float(segments)
			var ripple := 0.0 if metal else sin(t * TAU * 1.4 + phase) * minf(3.2 * u, pitch * 0.34)
			path.append(Vector2(lerpf(from, to, t), center + ripple))
		var tone := Color(1.0, 0.92, 0.77, 0.10) if row % 3 == 0 else Color(0.10, 0.05, 0.02, 0.16)
		canvas.draw_polyline(path, tone, (0.65 if metal else 0.9) * u, true)


static func _face(canvas: CanvasItem, box: Rect2, radius: float, top: Color, bottom: Color,
		hole := Rect2()) -> void:
	if not box.has_area():
		return
	var outline := _outline(box, radius)
	if not box.intersects(hole):
		_shade(canvas, outline, box, top, bottom)
		return
	# Partition the rounded face into disjoint bands. No draw spans even a cutout corner.
	if box.position.y < hole.position.y:
		_shade(canvas, _clip(outline, 1, hole.position.y, true), box, top, bottom)
	if box.end.y > hole.end.y:
		_shade(canvas, _clip(outline, 1, hole.end.y, false), box, top, bottom)
	var middle := _clip(_clip(outline, 1, hole.position.y, false), 1, hole.end.y, true)
	if box.position.x < hole.position.x:
		_shade(canvas, _clip(middle, 0, hole.position.x, true), box, top, bottom)
	if box.end.x > hole.end.x:
		_shade(canvas, _clip(middle, 0, hole.end.x, false), box, top, bottom)


static func _outline(box: Rect2, radius: float) -> PackedVector2Array:
	var r := clampf(radius, 0.0, minf(box.size.x, box.size.y) * 0.49)
	if r < 0.25:
		return PackedVector2Array([box.position, Vector2(box.end.x, box.position.y),
			box.end, Vector2(box.position.x, box.end.y)])
	var points := PackedVector2Array()
	var centers := [Vector2(box.end.x - r, box.position.y + r), box.end - Vector2(r, r),
		Vector2(box.position.x + r, box.end.y - r), box.position + Vector2(r, r)]
	for corner in 4:
		for step in 7:
			var turn := (float(corner - 1) + float(step) / 6.0) * PI * 0.5
			points.append(centers[corner] + Vector2.from_angle(turn) * r)
	return points


static func _clip(points: PackedVector2Array, axis: int, boundary: float, before: bool) -> PackedVector2Array:
	var result := PackedVector2Array()
	if points.is_empty():
		return result
	var previous := points[-1]
	var previous_in := previous[axis] <= boundary if before else previous[axis] >= boundary
	for point in points:
		var inside := point[axis] <= boundary if before else point[axis] >= boundary
		if previous_in != inside:
			var crossing := previous.lerp(point, (boundary - previous[axis]) / (point[axis] - previous[axis]))
			crossing[axis] = boundary
			if (not inside or crossing != point) and (result.is_empty() or result[-1] != crossing):
				result.append(crossing)
		if inside:
			result.append(point)
		previous = point
		previous_in = inside
	if result.size() > 1 and result[0] == result[-1]:
		result.remove_at(result.size() - 1)
	return result


static func _shade(canvas: CanvasItem, shape: PackedVector2Array, box: Rect2,
		top: Color, bottom: Color) -> void:
	if shape.size() < 3:
		return
	var colors := PackedColorArray()
	for point in shape:
		colors.append(top.lerp(bottom, (point.y - box.position.y) / box.size.y))
	canvas.draw_polygon(shape, colors)
