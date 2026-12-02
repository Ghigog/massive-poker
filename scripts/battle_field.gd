class_name BattleField
extends Control
## The field of play: your army on the left, the Goblin King's on the right.
## Placeholder shapes until Paolo's art arrives. Reads the armies from the main scene.

const FIELD_W := 1260
const FIELD_H := 220
const UNIT_SIZE := 46
const STEP := UNIT_SIZE + 10        # space between two units side by side
const MIDDLE := FIELD_W / 2         # the line between the two armies
# Where damage numbers pop up over each hero (top-left of a unit-sized box)
const PLAYER_HERO_SPOT := Vector2(15 + 45 - UNIT_SIZE / 2, 60)
const ENEMY_HERO_SPOT := Vector2(FIELD_W - 121 + 55 - UNIT_SIZE / 2, 70)
const FLOAT_RISE := 44              # pixels a damage number rises
const FLOAT_TIME := 0.66            # seconds it takes (divided by the fight speed)

# The four areas: [x of the edge nearest the middle, direction, columns].
# Direction -1 grows to the left (your side), +1 to the right (enemy side).
const ZONES := {
	"you front": [MIDDLE - 20, -1, 5],
	"you back": [MIDDLE - 330, -1, 3],
	"enemy front": [MIDDLE + 20, 1, 5],
	"enemy back": [MIDDLE + 330, 1, 3],
}

# The boss gets scarier as you go: purple, blue, teal, orange, red, then black
const BOSS_COLOURS := ["#8e24aa", "#3949ab", "#00897b", "#f4511e", "#c62828", "#212121"]

# How each unit is drawn: [colour, letter, shape]
const UNIT_LOOKS := {
	"Gnome": ["#64b5f6", "G", "circle"],
	"Elven Archer": ["#aed581", "A", "square"],
	"Phoenix": ["#ff7043", "P", "triangle"],
	"Inebriated Goblin": ["#66bb6a", "g", "circle"],
	"Mr Skelly": ["#eeeeee", "S", "square"],
	"Bulbous Kondor": ["#9575cd", "K", "triangle"],
}

signal unit_clicked(unit: Unit)

var game  # the main scene: army, enemy_army, boss_level
var marked = null  # top-left of the unit whose turn it is (gold ring), or null
var targets := []  # units an artefact can be used on: outlined, clickable
var font := ThemeDB.fallback_font


func _init() -> void:
	custom_minimum_size = Vector2(FIELD_W, FIELD_H)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	clip_contents = true


func armies() -> Dictionary:
	return {"you": game.army, "enemy": game.enemy_army}


func field_height() -> int:
	# Grow the field if one area holds more units than fit in one line
	var lines := 1
	for zone in ZONES:
		var parts: PackedStringArray = zone.split(" ")
		var count := Units.row_of(armies()[parts[0]], parts[1]).size()
		var columns: int = ZONES[zone][2]
		lines = max(lines, (count + columns - 1) / columns)
	return max(FIELD_H, 40 + lines * (UNIT_SIZE + 26))


func compute_spots() -> Dictionary:
	# unit -> top-left position on the field. The first unit stands nearest the middle.
	var spots := {}
	for zone in ZONES:
		var parts: PackedStringArray = zone.split(" ")
		var near_x: int = ZONES[zone][0]
		var direction: int = ZONES[zone][1]
		var columns: int = ZONES[zone][2]
		var zone_units := Units.row_of(armies()[parts[0]], parts[1])
		for i in zone_units.size():
			var line := i / columns
			var col := i % columns
			var x := near_x - 5 - UNIT_SIZE - col * STEP if direction < 0 else near_x + 5 + col * STEP
			spots[zone_units[i]] = Vector2(x, 30 + line * (UNIT_SIZE + 26))
	return spots


func refresh() -> void:
	custom_minimum_size.y = field_height()
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not targets.is_empty() 			else Control.CURSOR_ARROW
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var spots := compute_spots()
		for unit in spots:
			if Rect2(spots[unit], Vector2.ONE * UNIT_SIZE).has_point(event.position):
				unit_clicked.emit(unit)
				return


# ---------- Drawing ----------

func _draw() -> void:
	var height := field_height()
	draw_rect(Rect2(0, 0, FIELD_W, height), Color("#7cb342"))  # grass
	draw_dashed_line(Vector2(MIDDLE, 0), Vector2(MIDDLE, height), Color("#558b2f"), 3, 8)

	draw_player_hero(Vector2(15, 40))
	draw_enemy_hero(Vector2(FIELD_W - 121, 30))

	for zone in ZONES:
		var near_x: int = ZONES[zone][0]
		var direction: int = ZONES[zone][1]
		var width: int = ZONES[zone][2] * STEP
		var left := near_x - width if direction < 0 else near_x
		var rect := Rect2(left, 6, width, height - 12)
		draw_rect(rect, Color("#8bc34a"))
		draw_rect(rect, Color("#558b2f"), false, 1.0)
		var row_name: String = zone.split(" ")[1]
		text_centered(Vector2(left + width / 2.0, 16), row_name.to_upper() + " ROW", 11, Color("#33691e"))

	var spots := compute_spots()
	for unit in spots:
		draw_unit(unit, spots[unit])

	# An artefact is waiting for a target: outline the troops it can be used on
	for unit in targets:
		if spots.has(unit):
			draw_rect(Rect2(spots[unit] - Vector2(5, 5), Vector2.ONE * (UNIT_SIZE + 10)),
					Color("#18ffff"), false, 2.0)

	if marked != null:
		draw_rect(Rect2(marked - Vector2(4, 4), Vector2.ONE * (UNIT_SIZE + 8)), Color.GOLD, false, 3.0)


func text_centered(center: Vector2, text: String, font_size: int, colour: Color) -> void:
	draw_string(font, Vector2(center.x - 150, center.y + font_size * 0.35), text,
			HORIZONTAL_ALIGNMENT_CENTER, 300, font_size, colour)


func draw_unit(unit: Unit, pos: Vector2) -> void:
	var look: Array = UNIT_LOOKS[unit.name]
	var colour := Color(look[0])
	var shape: String = look[2]
	var s := float(UNIT_SIZE)
	var center := pos + Vector2(s / 2, s / 2)
	if shape == "circle":
		draw_circle(center, s / 2, colour)
		draw_arc(center, s / 2, 0, TAU, 32, Color.BLACK, 2.0)
	elif shape == "square":
		draw_rect(Rect2(pos, Vector2(s, s)), colour)
		draw_rect(Rect2(pos, Vector2(s, s)), Color.BLACK, false, 2.0)
	else:
		var points := PackedVector2Array([pos + Vector2(s / 2, 0), pos + Vector2(s, s), pos + Vector2(0, s)])
		draw_colored_polygon(points, colour)
		points.append(points[0])
		draw_polyline(points, Color.BLACK, 2.0)
	var text_y := pos.y + s * (0.65 if shape == "triangle" else 0.5)
	text_centered(Vector2(center.x, text_y), look[1], 18, Color.BLACK)

	# Small HP bar under the unit
	var bottom := pos.y + s
	draw_rect(Rect2(pos.x, bottom + 4, s, 5), Color("#333333"))
	draw_rect(Rect2(pos.x, bottom + 4, s * max(unit.hp, 0) / unit.max_hp, 5), Color("#e53935"))

	# Charge dots: one per round of cooldown, yellow once charged
	for dot in unit.cooldown:
		var fill := Color.YELLOW if dot < unit.charge else Color("#555555")
		draw_circle(Vector2(pos.x + dot * 9 + 3, bottom + 15), 3, fill)
	# The Kondor's bite has its own timer: smaller red dots after the yellow ones
	for dot in unit.bite_cooldown:
		var fill := Color("#ff1744") if dot < unit.bite_charge else Color("#555555")
		draw_circle(Vector2(pos.x + unit.cooldown * 9 + 3 + dot * 7 + 2.5, bottom + 15.5), 2.5, fill)


func draw_player_hero(p: Vector2) -> void:
	draw_rect(Rect2(p.x + 20, p.y + 42, 50, 68), Color("#1e88e5"))            # body
	draw_rect(Rect2(p.x + 20, p.y + 42, 50, 68), Color.BLACK, false, 2.0)
	draw_circle(p + Vector2(45, 20), 20, Color("#ffcc80"))                    # head
	draw_arc(p + Vector2(45, 20), 20, 0, TAU, 32, Color.BLACK, 2.0)
	var hat := PackedVector2Array([p + Vector2(20, 0), p + Vector2(45, -30), p + Vector2(70, 0)])
	draw_colored_polygon(hat, Color("#1565c0"))                                # silly hat
	hat.append(hat[0])
	draw_polyline(hat, Color.BLACK, 2.0)
	text_centered(p + Vector2(45, 130), "YOU", 15, Color.WHITE)


func draw_enemy_hero(p: Vector2) -> void:
	var level: int = min(game.boss_level, BOSS_COLOURS.size()) - 1  # past the last colour, stay black
	var center := p + Vector2(55, 65)
	draw_set_transform(center, 0, Vector2(1, 65.0 / 55.0))  # squash a circle into an oval
	draw_circle(Vector2.ZERO, 55, Color(BOSS_COLOURS[level]))                 # body
	draw_arc(Vector2.ZERO, 55, 0, TAU, 48, Color.BLACK, 3.0)
	draw_set_transform(Vector2.ZERO)
	for eye_x in [p.x + 35, p.x + 75]:
		draw_circle(Vector2(eye_x, p.y + 45), 10, Color.WHITE)
		draw_circle(Vector2(eye_x - 2, p.y + 46), 4, Color.BLACK)                  # looks left
	draw_arc(p + Vector2(55, 105), 28, deg_to_rad(-160), deg_to_rad(-20), 16, Color.BLACK, 3.0)  # grumpy mouth
	var crown := PackedVector2Array([p + Vector2(25, 12), p + Vector2(25, -18), p + Vector2(40, -2),
			p + Vector2(55, -22), p + Vector2(70, -2), p + Vector2(85, -18), p + Vector2(85, 12)])
	draw_colored_polygon(crown, Color.GOLD)                                    # wonky crown
	crown.append(crown[0])
	draw_polyline(crown, Color.BLACK, 2.0)
	text_centered(p + Vector2(55, 150), "GOBLIN KING", 15, Color.WHITE)


# ---------- Floating damage numbers ----------

func float_damage(spot: Vector2, damage: int, speed: int) -> void:
	# A red number that rises from the spot and then disappears.
	var label := Label.new()
	label.text = "-%d" % damage
	label.add_theme_font_size_override("font_size", 26)
	label.add_theme_color_override("font_color", Color("#ff1744"))
	label.add_theme_color_override("font_shadow_color", Color.BLACK)
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size = Vector2(80, 30)
	label.position = spot + Vector2(UNIT_SIZE / 2.0 - 40, -15)
	add_child(label)
	var tween := create_tween()
	tween.tween_property(label, "position:y", label.position.y - FLOAT_RISE, FLOAT_TIME / speed)
	tween.tween_callback(label.queue_free)
