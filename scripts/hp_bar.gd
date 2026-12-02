class_name HpBar
extends Control
## A simple HP bar: green, orange below half, red below a quarter.

var value := 1
var maximum := 1


func _init() -> void:
	custom_minimum_size = Vector2(260, 18)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func set_hp(new_value: int, new_maximum: int) -> void:
	value = new_value
	maximum = new_maximum
	queue_redraw()


func _draw() -> void:
	var fraction: float = max(value, 0) / float(maximum)
	var colour := Color("#4caf50")
	if fraction <= 0.25:
		colour = Color("#e53935")
	elif fraction <= 0.5:
		colour = Color("#ffb300")
	draw_rect(Rect2(Vector2.ZERO, size), Color("#444444"))
	draw_rect(Rect2(0, 0, size.x * fraction, size.y), colour)
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK, false, 1.0)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(0, size.y - 4), "%d/%d" % [max(value, 0), maximum],
			HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, Color.WHITE)
