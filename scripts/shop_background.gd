extends Control
## A crude backdrop for the shops (Godot only): the inside of a cosy shop. Wooden walls,
## shelves of potions and swords, hanging lanterns and a big counter. Covers the battlefield
## while a shop is open.

const WALL := Color("#6d4c2f")
const PLANK_LINE := Color("#5a3d25")
const SHELF := Color("#8d6e3f")
const COUNTER := Color("#7b4a26")
const COUNTER_TOP := Color("#a0693a")
const FLOOR := Color("#4e3420")
const POTIONS := [Color("#e53935"), Color("#43a047"), Color("#1e88e5"), Color("#fdd835"), Color("#8e24aa")]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP  # nothing under it can be clicked
	resized.connect(queue_redraw)


func _draw() -> void:
	var w := size.x
	var h := size.y
	# Wooden wall of vertical planks, and a floor
	draw_rect(Rect2(0, 0, w, h), WALL)
	var x := 0.0
	while x < w:
		draw_line(Vector2(x, 0), Vector2(x, h * 0.72), PLANK_LINE, 2)
		x += 48
	draw_rect(Rect2(0, h * 0.72, w, h * 0.28), FLOOR)
	# Two shelves on each side, full of potions and gear
	for side in [0.03, 0.72]:
		for row in [0.22, 0.42]:
			var shelf := Rect2(w * side, h * row, w * 0.25, 10)
			draw_rect(shelf, SHELF)
			for i in 7:
				var spot := Vector2(shelf.position.x + 16 + i * shelf.size.x / 7.0, shelf.position.y)
				if i % 3 == 2:
					draw_sword(spot)
				else:
					draw_potion(spot, POTIONS[(i + int(row * 10)) % POTIONS.size()])
	# Hanging lanterns
	for lx in [0.3, 0.7]:
		var top := Vector2(w * lx, 0)
		draw_line(top, top + Vector2(0, 70), Color("#333333"), 2)
		draw_circle(top + Vector2(0, 85), 34, Color(1, 0.8, 0.3, 0.12))  # glow
		draw_rect(Rect2(top + Vector2(-10, 70), Vector2(20, 28)), Color("#ffca28"))
		draw_rect(Rect2(top + Vector2(-10, 70), Vector2(20, 28)), Color("#5d4037"), false, 2)
	# The counter, with a pile of gold and a sign
	var counter := Rect2(w * 0.12, h * 0.68, w * 0.76, h * 0.16)
	draw_rect(counter, COUNTER)
	draw_rect(Rect2(counter.position - Vector2(10, 12), Vector2(counter.size.x + 20, 14)), COUNTER_TOP)
	for i in 9:
		draw_circle(Vector2(w * 0.8 - (i % 4) * 9, counter.position.y - 16 - (i / 4) * 6), 7, Color("#ffc107"))
	var sign := Rect2(w * 0.5 - 70, h * 0.05, 140, 40)
	draw_rect(sign, Color("#3e2723"))
	draw_rect(sign, Color("#ffca28"), false, 2)
	var font := ThemeDB.fallback_font
	draw_string(font, sign.position + Vector2(0, 28), "SHOP", HORIZONTAL_ALIGNMENT_CENTER, sign.size.x, 24, Color("#ffca28"))


func draw_potion(base: Vector2, colour: Color) -> void:
	# A round bottle with a cork, standing on the shelf.
	draw_circle(base + Vector2(0, -12), 10, colour)
	draw_rect(Rect2(base + Vector2(-3, -30), Vector2(6, 10)), Color(0.85, 0.9, 1, 0.6))
	draw_rect(Rect2(base + Vector2(-4, -34), Vector2(8, 5)), Color("#a1887f"))
	draw_circle(base + Vector2(-3, -15), 3, Color(1, 1, 1, 0.4))  # shine


func draw_sword(base: Vector2) -> void:
	# A sword leaning upright on the shelf.
	draw_rect(Rect2(base + Vector2(-2, -46), Vector2(4, 34)), Color("#cfd8dc"))
	draw_rect(Rect2(base + Vector2(-8, -12), Vector2(16, 4)), Color("#ffb300"))
	draw_rect(Rect2(base + Vector2(-2, -8), Vector2(4, 8)), Color("#5d4037"))
