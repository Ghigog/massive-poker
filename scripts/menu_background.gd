extends Control
## A crude backdrop for the main menu and the hero choice (Godot only): a night sky, a
## poker table on a hill, Gnomes on the left facing Goblins on the right, some cards and chips.
## Covers the battlefield while the menu is open.

const SKY_TOP := Color("#141a33")
const SKY_BOTTOM := Color("#3b2a4f")
const HILL := Color("#1f3a24")
const FELT := Color("#1d6b3a")
const WOOD := Color("#5a3a1e")
const CHIP_COLOURS := [Color("#c62828"), Color("#1565c0"), Color("#f9a825"), Color("#eeeeee")]

var stars := []  # [position (0-1), size]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP  # nothing under it can be clicked
	var rng := RandomNumberGenerator.new()
	rng.seed = 7  # the same sky every time
	for i in 70:
		stars.append([Vector2(rng.randf(), rng.randf() * 0.55), rng.randf_range(0.8, 2.2)])
	resized.connect(queue_redraw)


func _draw() -> void:
	var w := size.x
	var h := size.y
	# Sky: a few bands from dark to purple
	var bands := 12
	for i in bands:
		draw_rect(Rect2(0, h * i / bands, w, h / bands + 1), SKY_TOP.lerp(SKY_BOTTOM, float(i) / bands))
	for star in stars:
		draw_circle(Vector2(star[0].x * w, star[0].y * h), star[1], Color(1, 1, 0.85, 0.8))
	draw_circle(Vector2(w * 0.84, h * 0.16), 38, Color("#f5ecc4"))
	draw_circle(Vector2(w * 0.86, h * 0.145), 34, SKY_TOP.lerp(SKY_BOTTOM, 0.2))  # crescent
	# Hills
	draw_colored_polygon(UnitArt.ellipse(Vector2(w * 0.2, h * 1.05), w * 0.45, h * 0.42, 40), HILL.darkened(0.25))
	draw_colored_polygon(UnitArt.ellipse(Vector2(w * 0.8, h * 1.08), w * 0.5, h * 0.45, 40), HILL.darkened(0.15))
	draw_rect(Rect2(0, h * 0.78, w, h * 0.22), HILL)
	# The poker table in the middle
	var table := Vector2(w * 0.5, h * 0.86)
	draw_colored_polygon(UnitArt.ellipse(table, w * 0.2, h * 0.09, 40), WOOD)
	draw_colored_polygon(UnitArt.ellipse(table, w * 0.185, h * 0.075, 40), FELT)
	for i in 5:  # the table cards
		var card := Rect2(table + Vector2((i - 2) * 34 - 13, -22), Vector2(26, 36))
		draw_rect(card, Color.WHITE)
		draw_rect(card, Color("#333333"), false, 1.5)
		draw_circle(card.get_center(), 5, Color("#c62828") if i % 2 == 0 else Color("#222222"))
	for i in 6:  # chip stacks
		var side := -1 if i < 3 else 1
		var base := table + Vector2(side * (w * 0.13 + (i % 3) * 16), 18)
		for j in 3 + i % 3:
			draw_colored_polygon(UnitArt.ellipse(base - Vector2(0, j * 4), 9, 4, 12), CHIP_COLOURS[(i + j) % 4])
	# The two armies glaring at each other across the table
	for i in 5:
		var row := i % 2
		var x := w * (0.07 + i * 0.045)
		var y := h * (0.8 + row * 0.07)
		UnitArt.draw(self, "Gnome", Vector2(x, y), 46)
		UnitArt.draw(self, "Inebriated Goblin", Vector2(w - x, y), 46)
	UnitArt.draw(self, "Bulbous Kondor", Vector2(w * 0.85, h * 0.64), 70)
	UnitArt.draw(self, "Phoenix", Vector2(w * 0.15, h * 0.62), 64)
