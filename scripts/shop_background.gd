extends Control
## A crude backdrop for the shops (Godot only): the inside of a cosy shop. Wooden walls,
## shelves of potions and swords, hanging lanterns, a big counter and the shopkeeper, a
## stout dwarf behind the counter with something to say on every visit. Covers the
## battlefield while a shop is open.

const WALL := Color("#6d4c2f")
const PLANK_LINE := Color("#5a3d25")
const SHELF := Color("#8d6e3f")
const COUNTER := Color("#7b4a26")
const COUNTER_TOP := Color("#a0693a")
const FLOOR := Color("#4e3420")
const POTIONS := [Color("#e53935"), Color("#43a047"), Color("#1e88e5"), Color("#fdd835"), Color("#8e24aa")]
const GREETINGS := ["Welcome, welcome! Chips only.", "No refunds. No exceptions.",
	"Mind the potions. Some bite.", "Ah, a hero! Prices just went up.",
	"Back again? Survived, did you?", "Everything's on sale. Nothing's cheap."]

var greeting := ""  # what the shopkeeper says this visit


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP  # nothing under it can be clicked
	resized.connect(queue_redraw)
	visibility_changed.connect(func():  # a new line each time the shop opens
		if visible:
			greeting = GREETINGS.pick_random()
			queue_redraw())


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
	# The shopkeeper stands behind the counter (drawn first, so the counter hides his legs)
	draw_shopkeeper(Vector2(w * 0.2, h * 0.68))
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


func draw_shopkeeper(base: Vector2) -> void:
	# A stout dwarf: green apron, huge ginger beard, red nose, little red fez. `base` is the
	# middle of the counter top in front of him. His hands rest on the counter.
	var skin := Color("#ffcc80")
	var beard := Color("#e65100")
	draw_rect(Rect2(base + Vector2(-62, -120), Vector2(124, 130)), Color("#6d4c41"))   # coat
	draw_rect(Rect2(base + Vector2(-40, -112), Vector2(80, 122)), Color("#2e7d32"))   # apron
	draw_circle(base + Vector2(0, -165), 42, skin)                                     # head
	draw_colored_polygon(PackedVector2Array([base + Vector2(-42, -165), base + Vector2(42, -165),
			base + Vector2(30, -95), base + Vector2(0, -62), base + Vector2(-30, -95)]), beard)
	draw_colored_polygon(PackedVector2Array([base + Vector2(-22, -142), base + Vector2(0, -150),
			base + Vector2(22, -142), base + Vector2(0, -132)]), beard.darkened(0.2))  # moustache
	draw_circle(base + Vector2(-14, -175), 5, Color.WHITE)                              # eyes
	draw_circle(base + Vector2(14, -175), 5, Color.WHITE)
	draw_circle(base + Vector2(-13, -174), 2.5, Color.BLACK)
	draw_circle(base + Vector2(15, -174), 2.5, Color.BLACK)
	draw_line(base + Vector2(-22, -186), base + Vector2(-7, -183), beard.darkened(0.3), 4)  # brows
	draw_line(base + Vector2(7, -183), base + Vector2(22, -186), beard.darkened(0.3), 4)
	draw_circle(base + Vector2(0, -158), 9, Color("#ef5350"))                          # nose
	draw_colored_polygon(PackedVector2Array([base + Vector2(-20, -203), base + Vector2(20, -203),
			base + Vector2(15, -228), base + Vector2(-15, -228)]), Color("#c62828"))   # fez
	draw_line(base + Vector2(0, -228), base + Vector2(14, -214), Color("#ffca28"), 3)  # tassel
	for side in [-1, 1]:                                                               # hands
		draw_circle(base + Vector2(side * 58, -8), 15, skin)
	# Speech bubble, up between the shelves
	if greeting == "":
		return
	var font := ThemeDB.fallback_font
	var text_width := font.get_string_size(greeting, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var bubble := Rect2(base + Vector2(-140, -420), Vector2(text_width + 32, 46))
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#fff8e1")
	box.set_corner_radius_all(14)
	box.set_border_width_all(2)
	box.border_color = Color("#3e2723")
	draw_colored_polygon(PackedVector2Array([bubble.position + Vector2(120, 44),
			bubble.position + Vector2(150, 44), base + Vector2(-4, -236)]), Color("#3e2723", 0.85))  # tail
	draw_style_box(box, bubble)
	draw_string(font, bubble.position + Vector2(16, 30), greeting, HORIZONTAL_ALIGNMENT_LEFT, -1, 18,
			Color("#3e2723"))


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
