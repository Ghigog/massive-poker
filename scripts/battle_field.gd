class_name BattleField
extends Control
## The field of play: your army and hero on the left, the boss's on the right.
## The heroes are Pietr and the Goblin King: either can be you (blue) or the boss.
## Placeholder shapes until Paolo's art arrives. Reads the armies from the main scene.

const FIELD_W := 1260
const FIELD_H := 270
const UNIT_SIZE := 64
const STEP := UNIT_SIZE + 14        # space between two units side by side
const MIDDLE := FIELD_W / 2         # the line between the two armies
const HERO_Y := (FIELD_H - 220) / 2  # the heroes are drawn for a 220 high field: centre them
# Where damage numbers pop up over each hero (top-left of a unit-sized box)
const PLAYER_HERO_SPOT := Vector2(15 + 45 - UNIT_SIZE / 2, 60 + HERO_Y)
const ENEMY_HERO_SPOT := Vector2(FIELD_W - 121 + 55 - UNIT_SIZE / 2, 70 + HERO_Y)
const ENEMY_HERO_RECT := Rect2(FIELD_W - 125, 15 + HERO_Y, 122, 170)  # click here to target the boss
# Under each unit, from the top: HP bar, ATK / HP numbers, charge tag, bite dots
const LABELS_BELOW := 48
const FLOAT_RISE := 44              # pixels a damage number rises
const FLOAT_TIME := 0.66            # seconds it takes (divided by the fight speed)
# Formation: each row is split into bands (Units.BANDS: cheap melee nearest the middle, then
# melee, tanks...). A band stacks up to PER_COLUMN units per column, vertically centred
# (a lone Kondor stands in the middle). Crowded rows squeeze their columns together.
const PER_COLUMN := 2
const ROW_STEP := UNIT_SIZE + LABELS_BELOW + 4  # vertical distance between units in a column
const BAND_GAP := 8                 # extra space between two bands
const MIN_STEP := 24                # columns never squeeze closer than this


# The four areas: [x of the edge nearest the middle, direction, width in pixels].
# Direction -1 grows to the left (your side), +1 to the right (enemy side).
const ZONES := {
	"you front": [MIDDLE - 16, -1, 300],
	"you back": [MIDDLE - 322, -1, 180],
	"enemy front": [MIDDLE + 16, 1, 300],
	"enemy back": [MIDDLE + 322, 1, 180],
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





func compute_spots() -> Dictionary:
	# unit -> top-left position on the field, by formation (see the constants at the top).
	var spots := {}
	for zone in ZONES:
		var parts: PackedStringArray = zone.split(" ")
		var near_x: int = ZONES[zone][0]
		var direction: int = ZONES[zone][1]
		var zone_width: int = ZONES[zone][2]
		# Columns of each band, from the middle of the field outwards
		var columns := []   # each column: the units in it, top to bottom
		var gaps := []      # extra gap before each column (a new band starts)
		var row_units := Units.formation(armies()[parts[0]], parts[1])
		for b in Units.BANDS[parts[1]]:
			var slots := row_units.filter(func(unit): return Units.band(unit) == b)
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
				var unit: Unit = column[slot]
				var y := FIELD_H / 2.0 - (UNIT_SIZE + LABELS_BELOW) / 2.0 + 4 + (slot - (column.size() - 1) / 2.0) * ROW_STEP
				var x := near_x - 5 - UNIT_SIZE - offset if direction < 0 else near_x + 5 + offset
				spots[unit] = Vector2(x, y) + jitter(unit)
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
			if reinforcing() and unit in game.army and unit.ability != "wall":
				text = "Click: " + Units.preview_text(unit) + "\n\n" + text  # #2
			if unit.weakened:
				text += "\nInsulted: takes double damage for %d more fights." % (unit.weakened - 1)
			if unit.poison:
				text += "\nPoisoned: takes %d damage at the start of its next %d turn(s), then it wears off." % [unit.poison, unit.poison_turns]
			if unit.stunned:
				text += "\nGrounded by the storm: sits out the next fight."
			if unit.berserk:
				text += "\nBerserk (Jungle Juice): +%d%% damage this fight." % Units.JUICE_BONUS
			if game.phase != "fighting":
				var wait := Units.fights_until_attack(unit)
				text += "\nAttacks in the next fight." if wait == 1 else \
						"\nCharging: sits out the next %d fight(s)." % (wait - 1)
			if game.phase == "fighting" and unit.acted:
				text += "\nHas acted this fight."
			return text
	return ""


func reinforcing() -> bool:
	# A troop card is waiting for you to click one of your troops (the field is full)
	return game.waiting_card != null and TroopDeck.is_troop(game.waiting_card) 			and game.phase in ["deploy", "buy"]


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
	var clickable: bool = reinforcing() or not targets.is_empty() or (game.phase == "fighting" and game.choosing) 			or (game.phase in ["deploy", "buy"] and not game.fresh_troops.is_empty()) \
			or (game.phase == "buy" and game.barrier_pending)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if clickable else Control.CURSOR_ARROW
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var spots := compute_spots()
		for unit in spots:
			if Rect2(spots[unit], Vector2.ONE * UNIT_SIZE).has_point(event.position):
				unit_clicked.emit(unit)
				return
		if ENEMY_HERO_RECT.has_point(event.position):
			hero_clicked.emit()





# ---------- Drawing ----------

func _draw() -> void:
	var height := field_height()
	draw_grass(height)
	draw_dashed_line(Vector2(MIDDLE, 0), Vector2(MIDDLE, height), Color("#558b2f"), 3, 8)

	if game.hero_key == "pietr":
		draw_pietr(Vector2(15, 40 + HERO_Y), YOUR_COLOUR, "YOU")
		draw_king(Vector2(FIELD_W - 121, 30 + HERO_Y), boss_colour(), "GOBLIN KING", -1)
	else:
		draw_king(Vector2(5, 30 + HERO_Y), YOUR_COLOUR, "YOU", 1)
		draw_pietr(Vector2(FIELD_W - 105, 40 + HERO_Y), boss_colour(), "PIETR")
	# The Magic Mushroom (shop): it blocks the next attack on that hero, once per boss
	if game.poison.get("you_mushroom", false):
		draw_mushroom(PLAYER_HERO_SPOT + Vector2(UNIT_SIZE + 8, 40))
	if game.poison.get("enemy_mushroom", false):
		draw_mushroom(ENEMY_HERO_SPOT + Vector2(-10, 40))
	# Poisoned heroes (Bees): a green drop with the damage they take at the end of a fight
	if game.poison["you"]:
		draw_poison(PLAYER_HERO_SPOT + Vector2(UNIT_SIZE + 6, 4), game.poison["you"])
	if game.poison["enemy"]:
		draw_poison(ENEMY_HERO_SPOT + Vector2(-6, 4), game.poison["enemy"])

	for zone in ZONES:
		var near_x: int = ZONES[zone][0]
		var direction: int = ZONES[zone][1]
		var width: int = ZONES[zone][2]
		var left := near_x - width if direction < 0 else near_x
		var rect := Rect2(left, 4, width, height - 8)
		draw_rect(rect, Color(1, 1, 1, 0.08))  # see-through, so the grass shows
		draw_rect(rect, Color(0.15, 0.3, 0.05, 0.45), false, 1.0)
		var row_name: String = zone.split(" ")[1]
		text_centered(Vector2(left + width / 2.0, 11), row_name.to_upper() + " ROW", 11, Color("#2e4d12"))

	var spots := compute_spots()
	for unit in spots:
		draw_unit(unit, spots[unit])

	# Boost tags (#2, C4): drawn last so the troop below can't cover them
	if reinforcing():
		for unit in spots:
			if unit in game.army and unit.ability != "wall":
				draw_boost(unit, spots[unit] + Vector2(0, UNIT_SIZE + 27), UNIT_SIZE)

	# The troop limit, always shown (C3): "Troops 4 / 6" in each side's top corner
	if game.phase in ["deploy", "dealing", "betting", "build", "buy", "fighting"]:
		draw_troop_count(Vector2(8, 22), Units.troop_count(game.army), game.your_cap(), HORIZONTAL_ALIGNMENT_LEFT)
		draw_troop_count(Vector2(FIELD_W - 8, 22), Units.troop_count(game.enemy_army), game.boss_cap(),
				HORIZONTAL_ALIGNMENT_RIGHT)

	# The boss's new troops (F7): a pulsing orange glow and a NEW tag until the fight starts
	new_units = new_units.filter(func(u): return u in game.enemy_army)
	if not new_units.is_empty():
		var glow := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 150.0)
		for unit in new_units:
			if not spots.has(unit):
				continue
			var box := Rect2(spots[unit] - Vector2(5, 5), Vector2.ONE * (UNIT_SIZE + 10))
			draw_rect(box, Color(1, 0.55, 0.1, glow), false, 3.0)
			var tag := Rect2(box.position + Vector2(box.size.x - 26, -8), Vector2(30, 14))
			draw_rect(tag, Color("#ff6d00"))
			draw_string(font, tag.position + Vector2(0, 11), "NEW", HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, 11, Color.WHITE)
		queue_redraw()  # keeps the glow pulsing

	# Your troops played since the last fight (#3): a white dashed outline, click to take
	# one back or move it
	if game.phase in ["deploy", "buy"] and game.waiting_card == null and game.pending_artefact == null:
		for unit in game.fresh_troops:
			if spots.has(unit):
				var box := Rect2(spots[unit] - Vector2(4, 4), Vector2.ONE * (UNIT_SIZE + 8))
				var corners := [box.position, box.position + Vector2(box.size.x, 0), box.end,
						box.position + Vector2(0, box.size.y), box.position]
				for i in 4:
					draw_dashed_line(corners[i], corners[i + 1], Color(1, 1, 1, 0.8), 1.5, 5.0)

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
	if unit.weakened > 0:  # insulted: takes double damage for a while
		draw_circle(pos + Vector2(s - 4, 4), 9, Color("#c62828"))
		text_centered(pos + Vector2(s - 4, 4), "x2", 11, Color.WHITE)
	if unit.poison:  # poisoned: takes this much at the start of its turn
		draw_poison(pos + Vector2(s - 4, s - 8), unit.poison)
	if unit.berserk:  # Jungle Juice: a red "!!" over its head
		draw_circle(pos + Vector2(s / 2, -2), 8, Color("#d50000"))
		text_centered(pos + Vector2(s / 2, -2), "!!", 11, Color.WHITE)
	if unit.fortified:  # fortified (C1): a green "+N" badge
		draw_circle(pos + Vector2(4, 4), 9, Color("#2e7d32"))
		text_centered(pos + Vector2(4, 4), "+%d" % unit.fortified, 10, Color.WHITE)
	if game.preview.has("order") and game.preview["order"].has(unit):  # #4: its turn next fight
		var spot := pos + Vector2(-4, s / 2 - 6)
		draw_circle(spot, 9, Color("#fafafa"))
		draw_arc(spot, 9, 0, TAU, 20, Color("#1565c0") if mine else Color("#c62828"), 2.0)
		text_centered(spot, str(game.preview["order"][unit]), 11, Color.BLACK)
	var drunk: bool = unit.drinking or (mine and game.drink_order and unit.ability == "drunk")
	if drunk:  # B7: a Goblin that drinks this fight: a foaming mug
		var mug := pos + Vector2(s - 10, 14)
		draw_rect(Rect2(mug, Vector2(10, 12)), Color("#ffb300"))
		draw_rect(Rect2(mug - Vector2(1, 3), Vector2(12, 4)), Color.WHITE)
		draw_arc(mug + Vector2(11, 6), 3.5, -PI / 2, PI / 2, 8, Color("#ffb300"), 2.0)
	if unit.barrier:  # Pietr's Ace (B5): a shimmering bubble, it takes no damage this fight
		var shimmer := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 200.0)
		draw_circle(center, s * 0.58, Color(0.5, 0.9, 1.0, 0.18))
		draw_arc(center, s * 0.58, 0, TAU, 36, Color(0.6, 0.95, 1.0, shimmer), 2.5)
		queue_redraw()
	if unit.taunt:  # Taunt: the enemy must attack it first
		draw_taunt(pos + Vector2(4, s - 8))
	if game.phase == "fighting" and unit.acted and unit.ability != "wall":  # done: greyed out
		draw_rect(Rect2(pos, Vector2.ONE * s), Color(0, 0, 0, 0.35))

	# Small HP bar under the unit
	var bottom := pos.y + s
	draw_rect(Rect2(pos.x, bottom + 4, s, 5), Color("#333333"))
	draw_rect(Rect2(pos.x, bottom + 4, s * max(unit.hp, 0) / max(1, unit.max_hp), 5), Color("#e53935"))

	draw_stats(unit, Vector2(pos.x, bottom + 11), s)
	if reinforcing() and mine and unit.ability != "wall":
		pass  # #2/C4: the boost tag goes here, drawn after every unit (on top of them)
	elif unit.ability != "wall":  # a wall never attacks
		draw_charge([unit], Vector2(pos.x, bottom + 27), s)
	# The Kondor's bite has its own timer: small red dots under the charge tag
	for dot in unit.bite_cooldown:
		var fill := Color("#ff1744") if dot < unit.bite_charge else Color("#555555")
		draw_circle(Vector2(pos.x + 3 + dot * 7 + 2.5, bottom + 45), 2.5, fill)


func draw_troop_count(at: Vector2, count: int, cap: int, align: int) -> void:
	# A little dark pill: "Troops 4 / 6", gold when the field is full
	var text := "Troops %d / %d" % [count, cap]
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 14
	var x := at.x if align == HORIZONTAL_ALIGNMENT_LEFT else at.x - w
	var pill := Rect2(Vector2(x, at.y - 16), Vector2(w, 22))
	draw_rect(pill, Color(0, 0, 0, 0.45))
	draw_string(font, Vector2(x + 7, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14,
			Color.GOLD if count >= cap else Color.WHITE)


func draw_boost(unit: Unit, at: Vector2, width: float) -> void:
	# A troop card waits for one of your troops (full field, #2): what it would give this one,
	# "Heal +8" (hurt: heals to full) or "+4 max HP" (unhurt: fortify). Hover for the whole line.
	var font := get_theme_default_font()
	var p := Units.reinforce_preview(unit)
	var text := ("Heal +%d" if p[0] == "heal" else "+%d max HP") % (p[2] - p[1])
	var w: float = max(width, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 10)
	var tag := Rect2(at + Vector2((width - w) / 2, 0), Vector2(w, 16))
	draw_rect(tag, Color("#2e7d32"))
	draw_rect(tag, Color("#a5d6a7"), false, 1.0)
	draw_string(font, tag.position + Vector2(0, 12), text, HORIZONTAL_ALIGNMENT_CENTER, w, 12, Color.WHITE)


func draw_stats(unit: Unit, at: Vector2, width: float) -> void:
	# ATK and HP under the unit (#7), so you don't have to hover: a red sword and a green heart
	var attack := str(unit.attack if unit.ability != "support" else unit.bite)
	var stats := [["sword", attack, UnitArt.ATTACK_COLOUR], ["heart", str(max(unit.hp, 0)), UnitArt.HP_COLOUR]]
	var row_w := 0.0
	for s in stats:
		row_w += 11 + font.get_string_size(s[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var tag_w: float = max(width, row_w + 9 + 8)
	draw_rect(Rect2(at + Vector2((width - tag_w) / 2, 0), Vector2(tag_w, 14)), Color(0, 0, 0, 0.65))
	UnitArt.stat_row(self, font, at + Vector2(width / 2, 7), 12, stats)


func draw_charge(stack: Array, at: Vector2, width: float) -> void:
	# When the troops attack (F6). Between fights: READY (they attack in the next fight),
	# "2 ready" (part of a crowd) or "in 2" (charging: sits out until then). In a fight the
	# units that are done are greyed out; the ones that only charged say so.
	var text := ""
	var colour := Color("#69f0ae")
	if stack.all(func(u): return u.stunned):  # Storm: sits out the next fight
		text = "GROUNDED"
		colour = Color("#90caf9")
	elif game.phase == "fighting":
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
	# The tag grows past the unit's width for long words (GROUNDED), centred under it
	var tag_width: float = max(width, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 8)
	var tag := Rect2(at + Vector2((width - tag_width) / 2, 0), Vector2(tag_width, 13))
	draw_rect(tag, Color(0, 0, 0, 0.65))
	draw_string(font, tag.position + Vector2(0, 10.5), text, HORIZONTAL_ALIGNMENT_CENTER, tag_width, 10, colour)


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


func draw_mushroom(at: Vector2) -> void:
	# A little red-capped Magic Mushroom with white spots
	draw_rect(Rect2(at + Vector2(-4, -2), Vector2(8, 12)), Color("#f5f0e1"))
	draw_circle(at + Vector2(0, -3), 11, Color("#d32f2f"))
	draw_rect(Rect2(at + Vector2(-12, -3), Vector2(24, 4)), Color("#f5f0e1"))
	for spot in [Vector2(-5, -8), Vector2(4, -10), Vector2(0, -4)]:
		draw_circle(at + spot, 2.2, Color.WHITE)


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
