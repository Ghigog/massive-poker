class_name StatBadge
extends Control
## A number you should keep an eye on: chips, points, essence or the pot.
## Each kind has its own colour and little icon. When the number changes, the badge
## pops and the difference floats up from it (green when it grows, red when it shrinks).

const COLOURS := {"chips": Color("#ffca28"), "points": Color("#7ee787"),
	"essence": Color("#18ffff"), "pot": Color("#ffb300")}
const CAPTIONS := {"chips": "CHIPS", "points": "POINTS", "essence": "ESSENCE", "pot": "POT"}

var kind: String
var value := 0
var shown := false   # the first number appears without fuss
var font := ThemeDB.fallback_font


func _init(badge_kind: String) -> void:
	kind = badge_kind
	custom_minimum_size = Vector2(124, 46)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_value(new_value: int) -> void:
	if new_value == value and shown:
		return
	if shown:
		pop(new_value - value)
	value = new_value
	shown = true
	queue_redraw()


func pop(change: int) -> void:
	pivot_offset = size / 2
	var tween := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	scale = Vector2(1.15, 1.15)
	tween.tween_property(self, "scale", Vector2.ONE, 0.35)
	# The difference floats up and fades
	var label := Label.new()
	label.text = "%+d" % change
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", Color("#7ee787") if change > 0 else Color("#ff6b6b"))
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.position = Vector2(size.x - 40, -6)
	label.z_index = 30
	add_child(label)
	var rise := label.create_tween().set_parallel()
	rise.tween_property(label, "position:y", -30.0, 1.0)
	rise.tween_property(label, "modulate:a", 0.0, 1.0).set_delay(0.4)
	rise.chain().tween_callback(label.queue_free)


func _draw() -> void:
	var colour: Color = COLOURS[kind]
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#1b1f25")
	box.border_color = Color(colour, 0.8)
	box.set_border_width_all(2)
	box.set_corner_radius_all(8)
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	draw_icon(Vector2(22, size.y / 2), colour)
	draw_string(font, Vector2(42, 17), CAPTIONS[kind], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#9aa4b0"))
	draw_string(font, Vector2(42, 38), str(value), HORIZONTAL_ALIGNMENT_LEFT, -1, 21, colour)


func draw_icon(c: Vector2, colour: Color) -> void:
	match kind:
		"chips", "pot":  # a little stack of coins (the pot is a taller pile)
			var coins := 4 if kind == "pot" else 3
			for i in coins:
				var y := c.y + 7 - i * 5
				draw_colored_polygon(UnitArt.ellipse(Vector2(c.x, y + 2), 10, 4), colour.darkened(0.45))
				draw_colored_polygon(UnitArt.ellipse(Vector2(c.x, y), 10, 4), colour)
		"points":  # a star
			var star := PackedVector2Array()
			for i in 10:
				var radius := 11.0 if i % 2 == 0 else 4.5
				star.append(c + Vector2.from_angle(-PI / 2 + PI * i / 5) * radius)
			draw_colored_polygon(star, colour)
		"essence":  # a crystal
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -12), c + Vector2(8, -2),
					c + Vector2(0, 12), c + Vector2(-8, -2)]), colour)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -12), c + Vector2(8, -2),
					c + Vector2(0, -2)]), Color(1, 1, 1, 0.45))
