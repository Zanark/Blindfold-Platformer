extends RefCounted

# World pixels and seconds. The twin slings keep the spreader level below the hook.
const GRAVITY := 400.0
const RAIL_Y := 43.0
const MIN_X := 69.0
const MAX_X := 247.0
const MIN_LINE := 14.0
const MAX_LINE := 72.0
const DECK := 128.0
const SLING := 10.0
const HEIGHT := 10.0
const LINKS := 8
const DRIVE_SPEED := 82.0
const LIFT_SPEED := 46.0
const DRIVE_ACCEL := 310.0
const LIFT_ACCEL := 235.0
const DRAG_ACCEL := Vector2(390.0, 300.0)
const DRAG_STEPS := 6
const DT := 1.0 / 120.0


class Hit:
	var point := Vector2.INF
	var time := INF
	var inward := 0


var pivot: Vector2
var hook: Vector2
var velocity := Vector2.ZERO
var load_accel := Vector2(0, GRAVITY)
var cable: float
var width: float
var hooked := true
var obstructed := false
var resting := false
var tension := 0.0
var line := PackedVector2Array()
var target: Vector2
var _previous := PackedVector2Array()
var _motor := Vector2.ZERO
var _held := Vector2.ZERO
var _drag_steps := Vector2i.ZERO
var _stops: Array[Rect2] = []
var _limits := Vector2(MIN_X, MAX_X)
var _pay_out := MAX_LINE
var _supports_load: Callable


func _init(layout: Dictionary, supports_load := Callable()) -> void:
	_supports_load = supports_load
	load_accel.x = layout.get("draft", 0.0)
	var crane: Dictionary = layout.crane
	width = crane.width
	cable = crane.cable
	var rise := float(crane.get("rise", 0))
	pivot = Vector2(crane.x, RAIL_Y - rise)
	_pay_out += rise
	if rise > 0:
		_limits = Vector2(90, 217)
	hook = pivot + Vector2.DOWN * cable
	target = Vector2(pivot.x, cable)
	for i in LINKS + 1:
		line.append(pivot.lerp(hook, float(i) / LINKS))
	_previous = line.duplicate()
	tension = GRAVITY
	for key in ["stop", "balcony"]:
		if layout.has(key):
			_stops.append(layout[key])
	_stops.append_array(layout.get("shelves", []))


func beam() -> Vector2:
	return hook + Vector2.DOWN * (SLING + HEIGHT * 0.5)


func aim(point: Vector2, drag := false) -> void:
	_held = Vector2.ZERO
	_drag_steps = Vector2i.ONE * DRAG_STEPS if drag else Vector2i.ZERO
	target = point.clamp(Vector2(_limits.x, MIN_LINE), Vector2(_limits.y, _pay_out))


func drive(axis: int, direction: int) -> void:
	_held[axis] = direction
	var acceleration := DRIVE_ACCEL if axis == 0 else LIFT_ACCEL
	_drag_steps[axis] = 0
	var position := pivot.x if axis == 0 else cable
	var bounds := _limits if axis == 0 else Vector2(MIN_LINE, _pay_out)
	if direction != 0:
		target[axis] = bounds.x if direction < 0 else bounds.y
	else:
		var stopping_distance := _motor[axis] * absf(_motor[axis]) / (2.0 * acceleration)
		target[axis] = clampf(position + stopping_distance, bounds.x, bounds.y)


func cancel_drive() -> void:
	drive(0, 0)
	drive(1, 0)


func detach() -> void:
	cancel_drive()
	hooked = false
	target.y = MIN_LINE
	obstructed = false


func advance() -> void:
	obstructed = false
	for substep in 2:
		_advance_motor()
		_advance_hook()
		_reeve()
		_drag_steps = (_drag_steps - Vector2i.ONE).max(Vector2i.ZERO)


func _speed(axis: int, current: float, limit: float, acceleration: float) -> float:
	var demand := _held[axis] * limit
	if is_zero_approx(_held[axis]):
		var error := target[axis] - current
		demand = signf(error) * minf(limit, minf(sqrt(2.0 * acceleration * absf(error)), absf(error) / DT))
	return move_toward(_motor[axis], demand, acceleration * DT)


func _advance_motor() -> void:
	# Boost the response to a new finger position, not the whole trip to it.
	_motor.x = _speed(0, pivot.x, DRIVE_SPEED, DRAG_ACCEL.x if _drag_steps.x > 0 else DRIVE_ACCEL)
	_motor.y = _speed(1, cable, LIFT_SPEED, DRAG_ACCEL.y if _drag_steps.y > 0 else LIFT_ACCEL)
	var next := Vector2(pivot.x, cable) + _motor * DT
	next = next.clamp(Vector2(_limits.x, MIN_LINE), Vector2(_limits.y, _pay_out))
	# Interlock the drive at low clearance. Hoisting remains available against a stop.
	if hooked:
		for stop in _stops:
			var left := stop.position.x - width * 0.5
			var right := stop.end.x + width * 0.5
			var clearance := stop.position.y - pivot.y - SLING - HEIGHT - 1.0
			if next.y > clearance and next.x > left and next.x < right:
				obstructed = true
				if pivot.x <= left:
					next.x = left
				elif pivot.x >= right:
					next.x = right
				else:
					next.y = clearance
	_motor = (next - Vector2(pivot.x, cable)) / DT
	pivot.x = next.x
	cable = next.y


func _advance_hook() -> void:
	var before := hook
	tension = 0.0
	resting = false
	velocity.y += GRAVITY * DT
	# The trolley's anti-sway damper engages at a stop, not an instantaneous freeze.
	var drag := 3.5 if absf(_motor.x) < 5.0 else 1.55
	velocity.x *= exp(-drag * DT)
	if hooked:
		velocity.x += load_accel.x * DT
	hook += velocity * DT
	# A stop or the deck can take the weight before the cable comes taut.
	_contacts(before)
	# Unilateral constraint: a rope can transmit tension, never compression.
	var offset := hook - pivot
	if offset.length_squared() > cable * cable:
		var radial := offset.normalized()
		hook = pivot + radial * cable
		var outward := (velocity - Vector2(_motor.x, 0)).dot(radial) - _motor.y
		# Constraint impulse per unit mass. The drum speed is part of the relative velocity.
		tension = maxf(0.0, outward) / DT
		velocity -= radial * tension * DT
		_contacts(before)
		if hook.distance_to(pivot) < cable - 0.001:
			tension = 0.0


func _contacts(before: Vector2) -> void:
	var seat := DECK - SLING - HEIGHT
	resting = hook.y >= seat
	if resting and hooked and _supports_load.is_valid():
		# An opening cannot take the weight just because the drum reached deck height.
		resting = _supports_load.call(Vector2(hook.x, DECK - HEIGHT * 0.5))
	if resting:
		hook.y = seat
		velocity.y = minf(0.0, velocity.y)
		velocity.x = move_toward(velocity.x, 0.0, GRAVITY * DT * 0.8)
	if not hooked:
		return
	for stop in _stops:
		var left := stop.position.x - width * 0.5
		var right := stop.end.x + width * 0.5
		var top := stop.position.y - SLING - HEIGHT
		if hook.y > top and hook.x > left and hook.x < right:
			obstructed = true
			if before.x <= left:
				hook.x = left
				velocity.x = minf(0.0, velocity.x)
			elif before.x >= right:
				hook.x = right
				velocity.x = maxf(0.0, velocity.x)
			else:
				hook.y = top
				velocity.y = minf(0.0, velocity.y)


func _reeve() -> void:
	# A taut, light cable is straight. When the deck carries the load, let the paid-out
	# links fall under gravity, constraining each to the reach of the remaining links.
	var taut := cable - pivot.distance_to(hook) < 0.001
	var segment := cable / LINKS
	line[0] = pivot
	line[LINKS] = hook
	for i in range(1, LINKS):
		var old := line[i]
		if taut:
			line[i] = pivot.lerp(hook, float(i) / LINKS)
		else:
			var free := old + (old - _previous[i]) * 0.975 + Vector2.DOWN * GRAVITY * DT * DT
			var upper := line[i - 1]
			var heading := (free - upper).normalized()
			var point := upper + heading * segment
			var reach := segment * (LINKS - i)
			if i == LINKS - 1 or point.distance_squared_to(hook) > reach * reach:
				# Intersect the current link's circle with the hook's reachable circle.
				var length := maxf(upper.distance_to(hook), 0.0001)
				var axis := (hook - upper) / length
				var along := (length * length + segment * segment - reach * reach) / (2.0 * length)
				var cross := sqrt(maxf(0.0, segment * segment - along * along))
				var normal := axis.orthogonal()
				if normal.dot(heading) < 0:
					normal = -normal
				point = upper + axis * along + normal * cross
			line[i] = point
		_previous[i] = old


func first_hit(origin: Vector2, speed: Vector2, until := INF) -> Vector2:
	return sweep(origin, speed, until).point


func sweep(origin: Vector2, speed: Vector2, until := INF, sliding := false) -> Hit:
	# Sweep the falling load (not the hook) against the deck and expanded stop faces.
	var hit := Hit.new()
	var force := Vector2(0, GRAVITY) if sliding else load_accel
	var deck_time := _descent(origin.y, speed.y, DECK)
	if deck_time <= until:
		hit.time = deck_time
		hit.point = ballistic(origin, speed, force, deck_time)
		hit.point.y = DECK - HEIGHT * 0.5
	for stop in _stops:
		var left := stop.position.x - width * 0.5
		var right := stop.end.x + width * 0.5
		if origin.y + HEIGHT * 0.5 <= stop.position.y:
			var crossing := _descent(origin.y, speed.y, stop.position.y)
			if crossing <= until and crossing < hit.time:
				var point := ballistic(origin, speed, force, crossing)
				if left < point.x and point.x < right:
					hit.time = crossing
					hit.point = Vector2(point.x, stop.position.y - HEIGHT * 0.5)
					hit.inward = 0
		if sliding:
			continue
		for inward: int in [1, -1]:
			var face := left if inward > 0 else right
			var side := _side_time(face - origin.x, speed.x, inward)
			if side < 0.0 or side > until or side >= hit.time:
				continue
			var y := ballistic(origin, speed, force, side).y
			if y + HEIGHT * 0.5 >= stop.position.y and y - HEIGHT * 0.5 <= stop.end.y:
				hit.time = side
				hit.point = Vector2(face, y)
				hit.inward = inward
	return hit


func _side_time(distance: float, speed: float, inward: int) -> float:
	# Wind can reverse a throw. Select the root moving into this face, not away from it.
	if load_accel.x == 0.0:
		return distance / speed if speed * inward > 0.0 else INF
	var square := speed * speed + 2.0 * load_accel.x * distance
	if square < 0.0 or (square == 0.0 and load_accel.x * inward < 0.0):
		return INF
	return (inward * sqrt(square) - speed) / load_accel.x


static func ballistic(origin: Vector2, speed: Vector2, force: Vector2, time: float) -> Vector2:
	return origin + speed * time + force * (0.5 * time * time)


func guide(contact: Vector2, time := -1.0) -> PackedVector2Array:
	var points := PackedVector2Array()
	var origin := beam()
	if time < 0.0:
		time = sweep(origin, velocity).time
	var count := maxi(2, roundi(origin.distance_to(contact) / 7.0))
	for i in range(1, count):
		var t := time * i / count
		points.append(ballistic(origin, velocity, load_accel, t))
	return points


static func _descent(y: float, vertical: float, height: float) -> float:
	var dy := maxf(0.0, height - HEIGHT * 0.5 - y)
	return (sqrt(vertical * vertical + 2.0 * GRAVITY * dy) - vertical) / GRAVITY
