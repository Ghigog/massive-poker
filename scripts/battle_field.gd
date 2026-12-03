class_name BattleField
extends Control
## The field of play: your army and hero on the left, the boss's on the right.
## The heroes are Pietr and the Goblin King: either can be you (blue) or the boss.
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
const YOUR_COLOUR := Color("#1e88e5")

signal unit_clicked(unit: Unit)

var game  # the main scene: army, enemy_army, boss_level
var marked = null  # top-left of the unit whose turn it is (gold ring), or null
var targets := []  # units an artefact can be used on: outlined, clickable
var font := ThemeDB.fallback_font
var grass_height := 0        # the grass below is made once per field height
var grass_patches := []      # [centre, radius, colour]: lighter and darker patches
var blade_points := PackedVector2Array()   # every grass blade: start, end, start, end...
var blade_colours := PackedColorArray()
var flowers := []            # [position, colour]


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
	draw_grass(height)
	draw_dashed_line(Vector2(MIDDLE, 0), Vector2(MIDDLE, height), Color("#558b2f"), 3, 8)

	if game.hero_key == "pietr":
		draw_pietr(Vector2(15, 40), YOUR_COLOUR, "YOU")
		draw_king(Vector2(FIELD_W - 121, 30), boss_colour(), "GOBLIN KING", -1)
	else:
		draw_king(Vector2(5, 30), YOUR_COLOUR, "YOU", 1)
		draw_pietr(Vector2(FIELD_W - 105, 40), boss_colour(), "PIETR")

	for zone in ZONES:
		var near_x: int = ZONES[zone][0]
		var direction: int = ZONES[zone][1]
		var width: int = ZONES[zone][2] * STEP
		var left := near_x - width if direction < 0 else near_x
		var rect := Rect2(left, 6, width, height - 12)
		draw_rect(rect, Color(1, 1, 1, 0.08))  # see-through, so the grass shows
		draw_rect(rect, Color(0.15, 0.3, 0.05, 0.45), false, 1.0)
		var row_name: String = zone.split(" ")[1]
		text_centered(Vector2(left + width / 2.0, 16), row_name.to_upper() + " ROW", 11, Color("#2e4d12"))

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


# ---------- Grass ----------

func make_grass(height: int) -> void:
	# Random but always the same (fixed seed), so the grass doesn't jump around on redraws.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	grass_height = height
	grass_patches.clear()
	blade_points.clear()
	blade_colours.clear()
	flowers.clear()
	var greens := [Color("#558b2f"), Color("#689f38"), Color("#7cb342"), Color("#9ccc65"), Color("#4e7d23")]
	for i in 26:
		var light := rng.randf() < 0.5
		grass_patches.append([Vector2(rng.randf() * FIELD_W, rng.randf() * height),
				rng.randf_range(40, 110), Color(1, 1, 0.6, 0.07) if light else Color(0, 0.15, 0, 0.08)])
	for i in FIELD_W * height / 260:  # one tuft for every ~260 square pixels
		var root := Vector2(rng.randf() * FIELD_W, rng.randf() * height)
		for blade in 3:
			var tip := root + Vector2(rng.randf_range(-4, 4), -rng.randf_range(4, 9))
			blade_points.append(root + Vector2(blade - 1, 0))
			blade_points.append(tip)
			var colour: Color = greens[rng.randi() % greens.size()]
			blade_colours.append(colour)
	for i in 30:
		flowers.append([Vector2(rng.randf() * FIELD_W, rng.randf() * height),
				[Color("#fff9c4"), Color("#ffffff"), Color("#f8bbd0")][rng.randi() % 3]])


func draw_grass(height: int) -> void:
	if height != grass_height:
		make_grass(height)
	draw_rect(Rect2(0, 0, FIELD_W, height), Color("#6fa83a"))
	for patch in grass_patches:
		draw_circle(patch[0], patch[1], patch[2])
	draw_multiline_colors(blade_points, blade_colours, 1.2)
	for flower in flowers:
		draw_circle(flower[0], 2.0, flower[1])
		draw_circle(flower[0], 0.8, Color("#ffb300"))


func text_centered(center: Vector2, text: String, font_size: int, colour: Color) -> void:
	draw_string(font, Vector2(center.x - 150, center.y + font_size * 0.35), text,
			HORIZONTAL_ALIGNMENT_CENTER, 300, font_size, colour)


func draw_unit(unit: Unit, pos: Vector2) -> void:
	var s := float(UNIT_SIZE)
	var center := pos + Vector2(s / 2, s / 2)
	# A coloured base shows whose side a unit is on: blue for you, red for the boss
	var mine: bool = unit in game.army
	draw_colored_polygon(UnitArt.ellipse(center + Vector2(0, s * 0.42), s * 0.42, s * 0.14),
			Color(0.12, 0.53, 0.9, 0.55) if mine else Color(0.78, 0.16, 0.16, 0.55))
	UnitArt.draw(self, unit.name, center, s)
	if unit.ability == "shell" and not unit.shell:
		UnitArt.turtle_cracks(self, center, s / 46.0)
	if unit.weakened:  # insulted: takes double damage for a while
		draw_circle(pos + Vector2(s - 4, 4), 9, Color("#c62828"))
		text_centered(pos + Vector2(s - 4, 4), "x2", 11, Color.WHITE)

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


func boss_colour() -> Color:
	var level: int = min(game.boss_level, BOSS_COLOURS.size()) - 1  # past the last colour, stay black
	return Color(BOSS_COLOURS[level])


func draw_pietr(p: Vector2, colour: Color, label: String) -> void:
	# Pietr: a stout fellow in a tunic and a silly hat.
	draw_rect(Rect2(p.x + 20, p.y + 42, 50, 68), colour)                      # body
	draw_rect(Rect2(p.x + 20, p.y + 42, 50, 68), Color.BLACK, false, 2.0)
	draw_circle(p + Vector2(45, 20), 20, Color("#ffcc80"))                    # head
	draw_arc(p + Vector2(45, 20), 20, 0, TAU, 32, Color.BLACK, 2.0)
	var hat := PackedVector2Array([p + Vector2(20, 0), p + Vector2(45, -30), p + Vector2(70, 0)])
	draw_colored_polygon(hat, colour.darkened(0.25))                          # silly hat
	hat.append(hat[0])
	draw_polyline(hat, Color.BLACK, 2.0)
	text_centered(p + Vector2(45, 130), label, 15, Color.WHITE)


func draw_king(p: Vector2, colour: Color, label: String, look: int) -> void:
	# The Goblin King: a big round grump with a wonky crown. look: -1 left, 1 right.
	var center := p + Vector2(55, 65)
	draw_set_transform(center, 0, Vector2(1, 65.0 / 55.0))  # squash a circle into an oval
	draw_circle(Vector2.ZERO, 55, colour)                                     # body
	draw_arc(Vector2.ZERO, 55, 0, TAU, 48, Color.BLACK, 3.0)
	draw_set_transform(Vector2.ZERO)
	for eye_x in [p.x + 35, p.x + 75]:
		draw_circle(Vector2(eye_x, p.y + 45), 10, Color.WHITE)
		draw_circle(Vector2(eye_x + 2 * look, p.y + 46), 4, Color.BLACK)
	draw_arc(p + Vector2(55, 105), 28, deg_to_rad(-160), deg_to_rad(-20), 16, Color.BLACK, 3.0)  # grumpy mouth
	var crown := PackedVector2Array([p + Vector2(25, 12), p + Vector2(25, -18), p + Vector2(40, -2),
			p + Vector2(55, -22), p + Vector2(70, -2), p + Vector2(85, -18), p + Vector2(85, 12)])
	draw_colored_polygon(crown, Color.GOLD)                                    # wonky crown
	crown.append(crown[0])
	draw_polyline(crown, Color.BLACK, 2.0)
	text_centered(p + Vector2(55, 150), label, 15, Color.WHITE)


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
