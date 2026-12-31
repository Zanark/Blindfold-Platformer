extends Control

# Close around the outgoing door and reopen around the new landing.
const INK := Color("#18172c")
const BRASS := Color("#ffcb4b")
var _amount := 0.0
var _focus := Vector2.ZERO


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


func frame(amount: float, focus: Vector2) -> void:
	_amount = clampf(amount, 0, 1)
	_focus = focus.clamp(Vector2.ZERO, Vector2.ONE)
	visible = _amount > 0
	queue_redraw()


func _draw() -> void:
	var edge := smoothstep(0.0, 1.0, _amount)
	var at := _focus * size
	var top := (at * edge).round()
	var end := size.lerp(at, edge).round()
	draw_rect(Rect2(0, 0, top.x, size.y), INK)
	draw_rect(Rect2(end.x, 0, size.x - end.x, size.y), INK)
	draw_rect(Rect2(top.x, 0, end.x - top.x, top.y), INK)
	draw_rect(Rect2(top.x, end.y, end.x - top.x, size.y - end.y), INK)
	if end.x > top.x and end.y > top.y:
		var trim := Color(BRASS, sin(PI * edge))
		draw_rect(Rect2(top, end - top), trim, false, maxf(1.0, size.x * 0.003))
