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
const ENEMY_HERO_RECT := Rect2(FIELD_W - 125, 15, 122, 170)  # click here to target the boss
const FLOAT_RISE := 44              # pixels a damage number rises
const FLOAT_TIME := 0.66            # seconds it takes (divided by the fight speed)
# Formation: each row is split into bands (Units.BANDS: cheap melee nearest the middle, then
# melee, tanks...). A band stacks up to PER_COLUMN units per column, vertically centred
# (a lone Kondor stands in the middle). Crowded rows squeeze their columns together.
const PER_COLUMN := 3
const ROW_STEP := 60                # vertical distance between units in a column
const BAND_GAP := 8                 # extra space between two bands
const MIN_STEP := 24                # columns never squeeze closer than this
# Big crowds: STACK_AT or more units of one type in a row are drawn as one sprite with a
# count (still separate units in the game: clicks, damage and HP work per unit).
const STACK_AT := 4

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
signal hero_clicked  # the enemy hero (a target in a fight)

var game  # the main scene: army, enemy_army, boss_level
var marked = null  # top-left of the unit whose turn it is (gold ring), or null
var targets := []  # units an artefact can be used on: outlined, clickable
var new_units := []  # the boss's freshly summoned troops: glow with a NEW tag until the fight
var stacks := {}   # unit -> all the units drawn with it as one sprite (itself if alone)
var font := ThemeDB.fallback_font
var grass_height := 0        # the grass below is made once per field height
var grass_patches := []      # [centre, radius, colour]: lighter and darker patches
var blade_points := PackedVector2Array()   # every grass blade: start, end, start, end...
var blade_colours := PackedColorArray()
var flowers := []            # [position, colour]


func _init() -> void:
	custom_minimum_size = Vector2(FIELD_W, FIELD_H)
	tooltip_text = " "  # turns tooltips on: _get_tooltip gives the text for the unit under the mouse
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	clip_contents = true


func armies() -> Dictionary:
	return {"you": game.army, "enemy": game.enemy_army}


func field_height() -> int:
	return FIELD_H  # crowded rows squeeze together instead of growing the field


func make_slots(row_units: Array, band_units: Array) -> Array:
	# The places a band needs: one per unit, but a type with STACK_AT or more units in the
	# row gets a single place (a stack).
	var slots := []
	var stacked := {}  # unit name -> its stack
	for unit in band_units:
		if row_units.filter(func(u): return u.name == unit.name).size() < STACK_AT:
			slots.append([unit])
		elif stacked.has(unit.name):
			stacked[unit.name].append(unit)
		else:
			stacked[unit.name] = [unit]
			slots.append(stacked[unit.name])
	return slots


func compute_spots() -> Dictionary:
	# unit -> top-left position on the field, by formation (see the constants at the top).
	# Also fills in stacks.
	var spots := {}
	stacks = {}
	for zone in ZONES:
		var parts: PackedStringArray = zone.split(" ")
		var near_x: int = ZONES[zone][0]
		var direction: int = ZONES[zone][1]
		var zone_width: int = ZONES[zone][2] * STEP
		# Columns of each band, from the middle of the field outwards
		var columns := []   # each column: the units in it, top to bottom
		var gaps := []      # extra gap before each column (a new band starts)
		var row_units := Units.formation(armies()[parts[0]], parts[1])
		for b in Units.BANDS[parts[1]]:
			var slots := make_slots(row_units, row_units.filter(func(unit): return Units.band(unit) == b))
			for k in range(0, slots.size(), PER_COLUMN):
				gaps.append(BAND_GAP if k == 0 and not columns.is_empty() else 0)
				columns.append(slots.slice(k, k + PER_COLUMN))
		var total_gap := 0
		for gap in gaps:
			total_gap += gap
		var step: float = STEP
		if columns.size() * STEP + total_gap > zone_width:
			step = max(MIN_STEP, float(zone_width - total_gap - UNIT_SIZE) / max(1, columns.size() - 1))
		var offset := 0.0
		for c in columns.size():
			offset += gaps[c]
			var column: Array = columns[c]
			for slot in column.size():
				var group: Array = column[slot]
				var y := FIELD_H / 2.0 - UNIT_SIZE / 2.0 - 8 + (slot - (column.size() - 1) / 2.0) * ROW_STEP
				var x := near_x - 5 - UNIT_SIZE - offset if direction < 0 else near_x + 5 + offset
				for unit in group:  # a stack: all its units share the leader's spot
					spots[unit] = Vector2(x, y) + jitter(group[0])
					stacks[unit] = group
			offset += step
	return spots


func jitter(unit: Unit) -> Vector2:
	# A small fixed nudge per unit, so the army looks like a crowd and not a grid.
	var h := hash(unit.get_instance_id())
	return Vector2(h % 9 - 4, (h / 9) % 7 - 3)


func _get_tooltip(at_position: Vector2) -> String:
	var spots := compute_spots()
	for unit in spots:
		if Rect2(spots[unit], Vector2.ONE * UNIT_SIZE).has_point(at_position):
			var text := Compendium.unit_tooltip(unit_type_of(unit), unit.hp)
			var stack: Array = stacks.get(unit, [unit])
			if stack.size() > 1:
				var ready := stack.filter(func(u): return not u.acted).size()
				text = Compendium.unit_tooltip(unit_type_of(unit), total_hp(stack))
				text += "\nA crowd of %d (HP is the total)." % stack.size()
				if game.phase == "fighting":
					text += " %d ready to attack." % ready
				return text
			if unit.weakened:
				text += "
Insulted: takes double damage for %d more fights." % (unit.weakened - 1)
			if unit.poison:
				text += "
Poisoned: takes %d damage at the start of its next %d turn(s), then it wears off." % [unit.poison, unit.poison_turns]
			if game.phase != "fighting":
				var wait := Units.fights_until_attack(unit)
				text += "\nAttacks in the next fight." if wait == 1 else \
						"\nCharging: sits out the next %d fight(s)." % (wait - 1)
			if game.phase == "fighting" and unit.acted:
				text += "
Has acted this fight."
			return text
	return ""


func unit_type_of(unit: Unit) -> Dictionary:
	# The unit's type, with the unit's own (possibly upgraded) numbers.
	for hero in Units.HEROES.values() + [{"units": [Units.PROTECTIVE_WALL]}]:
		for t in hero["units"]:
			if t["name"] == unit.name:
				var shown: Dictionary = t.duplicate()
				shown["attack"] = unit.attack
				shown["hp"] = unit.max_hp
				return shown
	return {}


func refresh() -> void:
	custom_minimum_size.y = field_height()
	var clickable: bool = not targets.is_empty() or (game.phase == "fighting" and game.choosing)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if clickable else Control.CURSOR_ARROW
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var spots := compute_spots()
		for unit in spots:
			if Rect2(spots[unit], Vector2.ONE * UNIT_SIZE).has_point(event.position):
				unit_clicked.emit(pick_from_stack(stacks.get(unit, [unit])))
				return
		if ENEMY_HERO_RECT.has_point(event.position):
			hero_clicked.emit()


func pick_from_stack(stack: Array) -> Unit:
	# Which unit of a stack a click means: one of yours that can still act, else an enemy
	# your chosen troops can attack (the most hurt one, to finish it off), else the first.
	var ready := stack.filter(func(u): return u in game.army and not u.acted)
	if not ready.is_empty():
		return ready[0]
	var options: Array = game.attack_targets() if game.phase == "fighting" else []
	var hittable := stack.filter(func(u): return u in options)
	if not hittable.is_empty():
		hittable.sort_custom(func(a, b): return a.hp < b.hp)
		return hittable[0]
	return stack[0]


func total_hp(stack: Array) -> int:
	var hp := 0
	for u in stack:
		hp += max(u.hp, 0)
	return hp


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
	# Poisoned heroes (Bees): a green drop with the damage they take at the end of a fight
	if game.poison["you"]:
		draw_poison(PLAYER_HERO_SPOT + Vector2(UNIT_SIZE + 6, 4), game.poison["you"])
	if game.poison["enemy"]:
		draw_poison(ENEMY_HERO_SPOT + Vector2(-6, 4), game.poison["enemy"])

	for zone in ZONES:
		var near_x: int = ZONES[zone][0]
		var direction: int = ZONES[zone][1]
		var width: int = ZONES[zone][2] * STEP
		var left := near_x - width if direction < 0 else near_x
		var rect := Rect2(left, 4, width, height - 8)
		draw_rect(rect, Color(1, 1, 1, 0.08))  # see-through, so the grass shows
		draw_rect(rect, Color(0.15, 0.3, 0.05, 0.45), false, 1.0)
		var row_name: String = zone.split(" ")[1]
		text_centered(Vector2(left + width / 2.0, 11), row_name.to_upper() + " ROW", 11, Color("#2e4d12"))

	var spots := compute_spots()
	for unit in spots:
		var stack: Array = stacks.get(unit, [unit])
		if stack[0] == unit:  # a stack is drawn once, by its leader
			draw_unit(unit, spots[unit], stack)

	# The boss's new troops (F7): a pulsing orange glow and a NEW tag until the fight starts
	new_units = new_units.filter(func(u): return u in game.enemy_army)
	if not new_units.is_empty():
		var glow := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 150.0)
		var tagged := {}  # one NEW tag per stack
		for unit in new_units:
			var leader: Unit = stacks.get(unit, [unit])[0]
			if not spots.has(leader) or tagged.has(leader):
				continue
			tagged[leader] = true
			var box := Rect2(spots[leader] - Vector2(5, 5), Vector2.ONE * (UNIT_SIZE + 10))
			draw_rect(box, Color(1, 0.55, 0.1, glow), false, 3.0)
			var tag := Rect2(box.position + Vector2(box.size.x - 26, -8), Vector2(30, 14))
			draw_rect(tag, Color("#ff6d00"))
			draw_string(font, tag.position + Vector2(0, 11), "NEW", HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, 11, Color.WHITE)
		queue_redraw()  # keeps the glow pulsing

	# An artefact is waiting for a target: outline the troops it can be used on
	for unit in targets:
		if spots.has(unit):
			draw_rect(Rect2(spots[unit] - Vector2(5, 5), Vector2.ONE * (UNIT_SIZE + 10)),
					Color("#18ffff"), false, 2.0)

	# Your turn in a fight: your chosen troops in gold, what they can attack in red
	if game.phase == "fighting" and game.choosing:
		var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 180.0)
		for unit in game.chosen_group:
			if spots.has(unit):
				draw_rect(Rect2(spots[unit] - Vector2(4, 4), Vector2.ONE * (UNIT_SIZE + 8)), Color.GOLD, false, 2.5)
		for target in game.attack_targets():
			if target is Unit and spots.has(target):
				draw_rect(Rect2(spots[target] - Vector2(4, 4), Vector2.ONE * (UNIT_SIZE + 8)),
						Color(1, 0.2, 0.2, pulse), false, 2.5)
			elif not target is Unit:
				draw_rect(ENEMY_HERO_RECT, Color(1, 0.2, 0.2, pulse), false, 3.0)
		queue_redraw()  # keeps the pulse going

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


func draw_unit(unit: Unit, pos: Vector2, stack: Array = []) -> void:
	# stack: all the units drawn as this one sprite (a crowd), or just this unit
	if stack.is_empty():
		stack = [unit]
	var s := float(UNIT_SIZE)
	var center := pos + Vector2(s / 2, s / 2)
	# A coloured base shows whose side a unit is on: blue for you, red for the boss
	var mine: bool = unit in game.army
	draw_colored_polygon(UnitArt.ellipse(center + Vector2(0, s * 0.42), s * 0.42, s * 0.14),
			Color(0.12, 0.53, 0.9, 0.55) if mine else Color(0.78, 0.16, 0.16, 0.55))
	if stack.size() > 1:  # a crowd: two more of them peeking out from behind
		var back := Vector2(-10 if mine else 10, -7)
		UnitArt.draw(self, unit.name, center + back * 2, s * 0.8)
		UnitArt.draw(self, unit.name, center + back, s * 0.9)
	UnitArt.draw(self, unit.name, center, s)
	if unit.ability == "shell" and not unit.shell:
		UnitArt.turtle_cracks(self, center, s / 46.0)
	var poison := 0      # the worst poison in the stack
	var weakened := false
	var all_acted := true
	var hp := 0
	var max_hp := 0
	for u in stack:
		poison = max(poison, u.poison)
		weakened = weakened or u.weakened > 0
		all_acted = all_acted and u.acted
		hp += max(u.hp, 0)
		max_hp += u.max_hp
	if weakened:  # insulted: takes double damage for a while
		draw_circle(pos + Vector2(s - 4, 4), 9, Color("#c62828"))
		text_centered(pos + Vector2(s - 4, 4), "x2", 11, Color.WHITE)
	if poison:  # poisoned: takes this much at the start of its turn
		draw_poison(pos + Vector2(s - 4, s - 8), poison)
	if unit.taunt:  # Taunt: the enemy must attack it first
		draw_taunt(pos + Vector2(4, s - 8))
	if game.phase == "fighting" and all_acted:  # done for this fight: greyed out
		draw_rect(Rect2(pos, Vector2.ONE * s), Color(0, 0, 0, 0.35))
	if stack.size() > 1:  # how many in the crowd (and how many can still attack)
		var ready := stack.filter(func(u): return not u.acted).size()
		var label := "x%d" % stack.size()
		if game.phase == "fighting" and ready > 0 and ready < stack.size():
			label = "%d/%d" % [ready, stack.size()]
		var tag := Rect2(pos + Vector2(-6, -6), Vector2(30, 16))
		draw_rect(tag, Color(0, 0, 0, 0.7))
		draw_string(font, tag.position + Vector2(0, 12.5), label, HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, 12, Color.WHITE)

	# Small HP bar under the unit (the whole crowd's HP for a stack)
	var bottom := pos.y + s
	draw_rect(Rect2(pos.x, bottom + 4, s, 5), Color("#333333"))
	draw_rect(Rect2(pos.x, bottom + 4, s * hp / max(1, max_hp), 5), Color("#e53935"))

	draw_charge(stack, Vector2(pos.x, bottom + 11), s)
	# The Kondor's bite has its own timer: small red dots under the charge tag
	for dot in unit.bite_cooldown:
		var fill := Color("#ff1744") if dot < unit.bite_charge else Color("#555555")
		draw_circle(Vector2(pos.x + 3 + dot * 7 + 2.5, bottom + 29), 2.5, fill)


func draw_charge(stack: Array, at: Vector2, width: float) -> void:
	# When the troops attack (F6). Between fights: READY (they attack in the next fight),
	# "2 ready" (part of a crowd) or "in 2" (charging: sits out until then). In a fight the
	# units that are done are greyed out; the ones that only charged say so.
	var text := ""
	var colour := Color("#69f0ae")
	if game.phase == "fighting":
		if stack.all(func(u): return u.acted and u.charge > 0 and u.charge < u.cooldown):
			text = "charging"
			colour = Color("#bdbdbd")
	else:
		var ready := stack.filter(func(u): return Units.fights_until_attack(u) == 1).size()
		if ready == stack.size():
			text = "READY"
		elif ready > 0:
			text = "%d ready" % ready
		else:
			var soonest: int = stack.map(func(u): return Units.fights_until_attack(u)).min()
			text = "in %d" % soonest
			colour = Color("#bdbdbd")
	if text == "":
		return
	var tag := Rect2(at, Vector2(width, 13))
	draw_rect(tag, Color(0, 0, 0, 0.65))
	draw_string(font, at + Vector2(0, 10.5), text, HORIZONTAL_ALIGNMENT_CENTER, width, 10, colour)


func boss_colour() -> Color:
	# Scarier every boss of a biome: the final boss (6th) is black
	var level: int = min(Shop.boss_in_biome(game.boss_level), BOSS_COLOURS.size()) - 1
	return Color(BOSS_COLOURS[level])


func draw_taunt(at: Vector2) -> void:
	# A small shield badge: this unit has Taunt
	var shield := PackedVector2Array([at + Vector2(-7, -7), at + Vector2(7, -7), at + Vector2(7, 0),
			at + Vector2(0, 8), at + Vector2(-7, 0)])
	draw_colored_polygon(shield, Color("#ffb300"))
	shield.append(shield[0])
	draw_polyline(shield, Color("#3e2723"), 1.5)
	draw_string(font, at + Vector2(-4, 3), "T", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#3e2723"))


func draw_poison(at: Vector2, amount: int) -> void:
	# A green poison badge with the damage it does.
	draw_circle(at, 9, Color("#2e7d32"))
	draw_arc(at, 9, 0, TAU, 16, Color("#b9f6ca"), 1.2)
	text_centered(at, str(amount), 11, Color.WHITE)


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
	float_text(spot, "-%d" % damage, Color("#ff1744"), FLOAT_TIME / speed)


func announce_summons(units: Array) -> void:
	# The boss summoned troops (F7): "+3 Inebriated Goblin" rises over its side of the field.
	var counts := {}
	for unit in units:
		counts[unit.name] = counts.get(unit.name, 0) + 1
	var lines := []
	for unit_name in counts:
		lines.append("+%d %s" % [counts[unit_name], unit_name])
	var label := float_text(Vector2(MIDDLE + FIELD_W / 4.0 - UNIT_SIZE / 2.0, field_height() / 2.0),
			"\n".join(PackedStringArray(lines)), Color("#ffab40"), 2.2)
	label.add_theme_font_size_override("font_size", 22)


func float_text(spot: Vector2, text: String, colour: Color, time: float) -> Label:
	# Text that rises from the spot and then disappears.
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 26)
	label.add_theme_color_override("font_color", colour)
	label.add_theme_color_override("font_shadow_color", Color.BLACK)
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size = Vector2(320, 30)
	label.position = spot + Vector2(UNIT_SIZE / 2.0 - 160, -15)
	add_child(label)
	var tween := create_tween()
	tween.tween_property(label, "position:y", label.position.y - FLOAT_RISE, time)
	tween.tween_callback(label.queue_free)
	return label
