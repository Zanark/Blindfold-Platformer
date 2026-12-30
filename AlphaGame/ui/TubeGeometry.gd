extends RefCounted

const PROFILE := Vector4(0.030, 0.050, 0.085, 0.020)
const GUARD := Vector2(10.0, 8.0)


static func from_display(point: Vector2, frame: Rect2, world_size: Vector2) -> Vector2:
	var half := world_size * 0.5
	var p := (point - frame.position) / frame.size * 2.0 - Vector2.ONE
	# Continue the same mapping slightly past the bottom for raised touch drags.
	var edge := Vector2.ONE * (1.0 - PROFILE.w) - Vector2(
		PROFILE.x * p.y * p.y, PROFILE.y * p.x * p.x
	)
	var cube := p * p * p
	var q := p * (Vector2.ONE + (Vector2.ONE / edge - Vector2.ONE) * cube * cube)
	return half + q * (half + GUARD)
