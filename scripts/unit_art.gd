class_name UnitArt
extends RefCounted
## Crude drawings of every unit, made of circles and polygons (placeholders for Paolo's art).
## One drawing is used everywhere: the battlefield, the buy buttons and the compendium.
##
##   UnitArt.draw(canvas_item, "Gnome", centre, size)
##
## Each drawing is designed in a 46 x 46 box around (0, 0) and scaled to `size`.
##
## Real art: drop a PNG named after the unit's key (gnome.png, goblin.png, bees.png...) in
## res://assets/units/ and it is used instead of the drawing, scaled to fit the box (square,
## transparent background, facing right, about 128 x 128). Units without a PNG keep their
## drawing, so art can arrive one unit at a time. Credits: assets/units/CREDITS.txt.

const SKIN := Color("#ffcc80")
const OUTLINE := Color(0, 0, 0, 0.55)


const ART_DIR := "res://assets/units/"
static var textures := {}  # unit name -> its PNG (Texture2D), or null if it has none
static var hue := 0.0      # while drawing a variant: how far its colours turn (see tint)


static func texture(unit_name: String) -> Texture2D:
	# The unit's PNG from ART_DIR, if there is one (looked up once).
	if not textures.has(unit_name):
		textures[unit_name] = null
		for hero in Units.HEROES.values():
			for t in hero["units"]:
				var path: String = ART_DIR + t["key"] + ".png"
				if t["name"] == unit_name and ResourceLoader.exists(path):
					textures[unit_name] = load(path)
	return textures[unit_name]


static func variant_of(unit_name: String) -> Dictionary:
	# The unit type of a variant (it has "base" and "hue"), or {} for a base troop.
	for hero in Units.HEROES.values():
		for t in hero["units"]:
			if t["name"] == unit_name and t.has("base"):
				return t
	return {}


static func draw(ci: CanvasItem, unit_name: String, center: Vector2, size: float) -> void:
	var k := size / 46.0
	# A soft shadow on the ground under every unit
	ci.draw_colored_polygon(ellipse(center + Vector2(0, 21) * k, 15 * k, 4 * k), Color(0, 0, 0, 0.25))
	# A variant (Gnome Brawler...) is its base troop's drawing in other colours, unless it
	# has a PNG of its own
	var variant := variant_of(unit_name)
	var art := texture(unit_name)
	var modulate := Color.WHITE
	if art == null and not variant.is_empty():
		art = texture(variant["base"])
		modulate = Color.from_hsv(variant["hue"], 0.45, 1.0)  # a PNG can only be tinted
	if art != null:  # real art: fit it in the box, keeping its shape
		var scale: float = size / max(art.get_width(), art.get_height())
		var box := Vector2(art.get_width(), art.get_height()) * scale
		ci.draw_texture_rect(art, Rect2(center - box / 2, box), false, modulate)
		return
	if not variant.is_empty():
		hue = variant["hue"]
		unit_name = variant["base"]
	draw_base(ci, unit_name, center, k)
	hue = 0.0


static func tint(colour: Color) -> Color:
	# A colour turned round the colour wheel by `hue` (variants). Greys, black, white and
	# skin stay as they are, so faces and outlines look the same.
	if hue == 0.0 or colour.s < 0.25 or colour == SKIN:
		return colour
	var turned := colour
	turned.h = fmod(colour.h + hue, 1.0)
	return turned


static func draw_base(ci: CanvasItem, unit_name: String, center: Vector2, k: float) -> void:
	match unit_name:
		"Gnome": gnome(ci, center, k)
		"Elven Archer": archer(ci, center, k)
		"Phoenix": phoenix(ci, center, k)
		"Turtle": turtle(ci, center, k)
		"Harpy": harpy(ci, center, k)
		"Inebriated Goblin": goblin(ci, center, k)
		"Mr Skelly": skelly(ci, center, k)
		"Bulbous Kondor": kondor(ci, center, k)
		"Mini Battle Frog": frog(ci, center, k)
		"Piranha Plant": piranha(ci, center, k)
		"Giant Mechanical Bear": bear(ci, center, k)
		"Swarm of Bees": bees(ci, center, k)
		"Helicopter": helicopter(ci, center, k)
		"Headless Horseman": horseman(ci, center, k)
		"Protective Wall": wall(ci, center, k)
		_: ci.draw_circle(center, 18 * k, Color.GRAY)


# ---------- Stat icons (field tags, hand cards) ----------

const ATTACK_COLOUR := Color("#ff8a80")
const HP_COLOUR := Color("#69f0ae")
const MANA_COLOUR := Color("#64b5f6")


static func sword(ci: CanvasItem, at: Vector2, colour := ATTACK_COLOUR) -> void:
	# A tiny sword, about 9 x 11, centred left on `at`: blade and crossguard
	ci.draw_line(at + Vector2(1, 5), at + Vector2(7, -5), colour, 2.0)
	ci.draw_line(at + Vector2(0, 1), at + Vector2(5, 4), colour, 2.0)


static func heart(ci: CanvasItem, at: Vector2, colour := HP_COLOUR) -> void:
	# A tiny heart, about 9 x 9: two circles and a point
	ci.draw_circle(at + Vector2(2.5, -1.5), 2.6, colour)
	ci.draw_circle(at + Vector2(6.5, -1.5), 2.6, colour)
	ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-0.2, -0.5), at + Vector2(9.2, -0.5),
			at + Vector2(4.5, 5)]), colour)


static func crystal(ci: CanvasItem, at: Vector2, colour := MANA_COLOUR) -> void:
	# A tiny mana crystal, about 8 x 12
	ci.draw_colored_polygon(PackedVector2Array([at + Vector2(4, -6), at + Vector2(8, -1),
			at + Vector2(4, 6), at + Vector2(0, -1)]), colour)


static func stat_row(ci: CanvasItem, font: Font, center: Vector2, font_size: int, stats: Array) -> float:
	# Icons with numbers side by side, centred on `center`: stats = [[icon, text, colour], ...],
	# icon "sword", "heart" or "crystal". Returns the row's width.
	var gap := 9.0
	var width := 0.0
	for s in stats:
		width += 11 + font.get_string_size(s[1], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	width += gap * (stats.size() - 1)
	var x := center.x - width / 2
	for s in stats:
		var at := Vector2(x, center.y)
		match s[0]:
			"sword": sword(ci, at, s[2])
			"heart": heart(ci, at, s[2])
			"crystal": crystal(ci, at, s[2])
		ci.draw_string(font, at + Vector2(11, font_size * 0.36), s[1], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, s[2])
		x += 11 + font.get_string_size(s[1], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + gap
	return width


# ---------- Helpers ----------

static func ellipse(center: Vector2, rx: float, ry: float, points := 20) -> PackedVector2Array:
	var list := PackedVector2Array()
	for i in points:
		var angle := TAU * i / points
		list.append(center + Vector2(cos(angle) * rx, sin(angle) * ry))
	return list


static func shape(ci: CanvasItem, c: Vector2, k: float, points: Array, colour: Color) -> void:
	# A filled polygon from points in the 46 x 46 design box, with a thin outline.
	var list := PackedVector2Array()
	for p in points:
		list.append(c + Vector2(p[0], p[1]) * k)
	ci.draw_colored_polygon(list, tint(colour))
	list.append(list[0])
	ci.draw_polyline(list, OUTLINE, max(1.0, k))


static func dot(ci: CanvasItem, c: Vector2, k: float, x: float, y: float, r: float, colour: Color) -> void:
	ci.draw_circle(c + Vector2(x, y) * k, r * k, tint(colour))


static func ring(ci: CanvasItem, c: Vector2, k: float, x: float, y: float, r: float, colour: Color) -> void:
	# A filled circle with an outline
	ci.draw_circle(c + Vector2(x, y) * k, r * k, tint(colour))
	ci.draw_arc(c + Vector2(x, y) * k, r * k, 0, TAU, 24, OUTLINE, max(1.0, k))


static func line(ci: CanvasItem, c: Vector2, k: float, a: Array, b: Array, colour: Color, width := 1.5) -> void:
	ci.draw_line(c + Vector2(a[0], a[1]) * k, c + Vector2(b[0], b[1]) * k, tint(colour), width * k)


static func wall(ci: CanvasItem, c: Vector2, k: float) -> void:
	# The Protective Wall: a few rows of grey stones
	for row in 4:
		for i in 3:
			var x := -18 + i * 12 + (6 if row % 2 else 0)
			if x > 12:
				continue
			shape(ci, c, k, [[x, 18 - row * 9], [x + 11, 18 - row * 9], [x + 11, 10 - row * 9], [x, 10 - row * 9]],
					Color("#9e9e9e") if (row + i) % 2 else Color("#bdbdbd"))


# ---------- Effect cards ----------

static func draw_effect(ci: CanvasItem, key: String, c: Vector2, size: float) -> void:
	# A small picture for each effect card (Effects.EFFECT_CARDS), in the 46 x 46 box.
	var k := size / 46.0
	match key:
		"hail":  # a grey cloud and hailstones
			ring(ci, c, k, -6, -8, 9, Color("#90a4ae"))
			ring(ci, c, k, 6, -8, 10, Color("#90a4ae"))
			for p in [[-10, 8], [-2, 14], [6, 6], [12, 14]]:
				ring(ci, c, k, p[0], p[1], 3, Color("#e3f2fd"))
		"storm":  # a dark cloud and a lightning bolt
			ring(ci, c, k, -6, -8, 9, Color("#455a64"))
			ring(ci, c, k, 6, -8, 10, Color("#455a64"))
			shape(ci, c, k, [[0, 0], [-6, 12], [0, 10], [-4, 22], [8, 6], [2, 8], [6, 0]], Color("#ffeb3b"))
		"gale":  # gusts of wind
			for y in [-10, 0, 10]:
				line(ci, c, k, [-16, y], [12, y], Color("#b3e5fc"), 3)
				ring(ci, c, k, 12, y - 3, 3, Color("#b3e5fc"))
		"earthquake":  # cracked ground
			shape(ci, c, k, [[-18, 4], [18, 4], [18, 18], [-18, 18]], Color("#795548"))
			line(ci, c, k, [-2, 4], [4, 10], Color("#212121"), 2)
			line(ci, c, k, [4, 10], [-3, 18], Color("#212121"), 2)
			shape(ci, c, k, [[-14, -6], [-4, -6], [-9, -16]], Color("#8d6e63"))
			shape(ci, c, k, [[4, -2], [16, -2], [10, -14]], Color("#8d6e63"))
		"firestorm":  # a big flame
			shape(ci, c, k, [[-12, 18], [12, 18], [14, 2], [6, -6], [4, -20], [-4, -8], [-10, -14], [-14, 2]], Color("#ff5722"))
			shape(ci, c, k, [[-6, 18], [6, 18], [7, 6], [1, -4], [-6, 6]], Color("#ffca28"))
		"potion":  # a red bottle
			ring(ci, c, k, 0, 6, 12, Color("#e53935"))
			shape(ci, c, k, [[-4, -14], [4, -14], [4, -4], [-4, -4]], Color("#cfd8dc"))
			shape(ci, c, k, [[-5, -19], [5, -19], [5, -14], [-5, -14]], Color("#8d6e63"))
		"juice":  # a green cup with a straw
			shape(ci, c, k, [[-10, -8], [10, -8], [7, 18], [-7, 18]], Color("#7cb342"))
			line(ci, c, k, [4, -8], [10, -20], Color("#ff4081"), 2.5)
			ring(ci, c, k, -2, 2, 3, Color("#c5e1a5"))
		"wall":
			wall(ci, c, k)
		"chips_to_mana":  # a coin turning into a crystal
			ring(ci, c, k, -8, 4, 9, Color("#ffca28"))
			shape(ci, c, k, [[10, -14], [17, -4], [10, 12], [3, -4]], Color("#64b5f6"))
			line(ci, c, k, [-1, -8], [6, -12], Color.WHITE, 2)
		_:
			ring(ci, c, k, 0, 0, 14, Color.GRAY)


# ---------- Your units ----------

static func gnome(ci: CanvasItem, c: Vector2, k: float) -> void:
	shape(ci, c, k, [[-11, 4], [11, 4], [14, 21], [-14, 21]], Color("#1e88e5"))   # tunic
	ring(ci, c, k, 0, -3, 7.5, SKIN)                                                # face
	shape(ci, c, k, [[-8, -1], [8, -1], [0, 15]], Color("#f5f5f5"))                # beard
	dot(ci, c, k, -3, -5, 1.2, Color.BLACK)
	dot(ci, c, k, 3, -5, 1.2, Color.BLACK)
	dot(ci, c, k, 0, -2, 2.2, Color("#ff8a65"))                                     # nose
	shape(ci, c, k, [[-10, -7], [10, -7], [4, -16], [-1, -24]], Color("#e53935"))  # pointy hat


static func archer(ci: CanvasItem, c: Vector2, k: float) -> void:
	shape(ci, c, k, [[-12, 21], [12, 21], [7, -1], [-7, -1]], Color("#43a047"))    # cloak
	shape(ci, c, k, [[-6, -8], [-14, -13], [-5, -4]], SKIN)                          # pointy ears
	shape(ci, c, k, [[6, -8], [14, -13], [5, -4]], SKIN)
	ring(ci, c, k, 0, -8, 8.5, Color("#2e7d32"))                                    # hood
	ring(ci, c, k, 0, -6, 5.5, Color("#ffe0b2"))                                    # face
	dot(ci, c, k, -2, -7, 1.1, Color.BLACK)
	dot(ci, c, k, 2, -7, 1.1, Color.BLACK)
	# The bow: a curve with its string, and an arrow ready to fly
	ci.draw_arc(c + Vector2(8, 6) * k, 14 * k, deg_to_rad(-65), deg_to_rad(65), 16, Color("#6d4c41"), 2.5 * k)
	var top := c + (Vector2(8, 6) + Vector2.from_angle(deg_to_rad(-65)) * 14) * k
	var bottom := c + (Vector2(8, 6) + Vector2.from_angle(deg_to_rad(65)) * 14) * k
	ci.draw_line(top, bottom, Color("#eeeeee"), k)
	line(ci, c, k, [6, 6], [24, 6], Color("#8d6e63"), 1.5)
	shape(ci, c, k, [[24, 3], [24, 9], [28, 6]], Color("#bdbdbd"))                  # arrowhead


static func phoenix(ci: CanvasItem, c: Vector2, k: float) -> void:
	shape(ci, c, k, [[-5, 10], [-18, 21], [-9, 14], [-12, 23], [0, 15], [4, 23], [3, 12]],
			Color("#ff9800"))                                                        # tail flames
	shape(ci, c, k, [[-4, -2], [-23, -14], [-17, -1], [-23, 4], [-6, 7]], Color("#ff7043"))
	shape(ci, c, k, [[4, -2], [23, -14], [17, -1], [23, 4], [6, 7]], Color("#ff7043"))
	shape(ci, c, k, [[-6, 0], [-17, -8], [-13, 1]], Color("#ffd54f"))                # wing glow
	shape(ci, c, k, [[6, 0], [17, -8], [13, 1]], Color("#ffd54f"))
	ci.draw_colored_polygon(ellipse(c + Vector2(0, 4) * k, 8 * k, 11 * k), Color("#f4511e"))  # body
	shape(ci, c, k, [[-3, -14], [0, -23], [3, -14]], Color("#ffd54f"))               # fiery crest
	ring(ci, c, k, 0, -10, 6, Color("#ff7043"))                                      # head
	shape(ci, c, k, [[5, -11], [12, -9], [5, -7]], Color("#ffd54f"))                 # beak
	dot(ci, c, k, 2, -11, 1.3, Color.BLACK)


static func turtle(ci: CanvasItem, c: Vector2, k: float) -> void:
	# A distinguished turtle: thick domed shell, stubby legs, and a monocle.
	for leg in [[-13, 15], [9, 15]]:
		shape(ci, c, k, [[leg[0], leg[1]], [leg[0] + 5, leg[1]], [leg[0] + 5, leg[1] + 7],
				[leg[0], leg[1] + 7]], Color("#9ccc65"))
	ring(ci, c, k, 15, 2, 6.5, Color("#9ccc65"))                                     # head
	ci.draw_colored_polygon(ellipse(c + Vector2(-3, 6) * k, 17 * k, 13 * k), Color("#6d4c41"))  # shell
	ci.draw_colored_polygon(ellipse(c + Vector2(-3, 4) * k, 13 * k, 9 * k), Color("#8d6e63"))
	for plate in [[-9, 3], [-3, 0], [3, 3], [-3, 8]]:                                 # shell plates
		ci.draw_arc(c + Vector2(plate[0], plate[1]) * k, 3.5 * k, 0, TAU, 12, Color("#5d4037"), k)
	dot(ci, c, k, 17, 0, 1.2, Color.BLACK)                                            # eye...
	ci.draw_arc(c + Vector2(17, 0) * k, 3 * k, 0, TAU, 16, Color.GOLD, 1.2 * k)      # ...monocle
	line(ci, c, k, [17, 3], [16, 10], Color.GOLD, 0.8)                                # its chain


static func turtle_cracks(ci: CanvasItem, c: Vector2, k: float) -> void:
	# Drawn over the Turtle once the wheel has broken its shell.
	line(ci, c, k, [-12, -2], [-6, 4], Color.BLACK, 1.3)
	line(ci, c, k, [-6, 4], [-9, 9], Color.BLACK, 1.3)
	line(ci, c, k, [2, -3], [5, 3], Color.BLACK, 1.3)
	line(ci, c, k, [5, 3], [1, 8], Color.BLACK, 1.3)


# ---------- More troops (Pietr: frog, plant, bear; Goblin King: bees, helicopter, horseman) ----------

static func frog(ci: CanvasItem, c: Vector2, k: float) -> void:
	# A tiny frog in a tiny helmet, with a tiny sword.
	shape(ci, c, k, [[-15, 20], [-8, 10], [-4, 20]], Color("#43a047"))              # folded legs
	shape(ci, c, k, [[15, 20], [8, 10], [4, 20]], Color("#43a047"))
	ci.draw_colored_polygon(ellipse(c + Vector2(0, 9) * k, 14 * k, 10 * k), Color("#66bb6a"))  # body
	ci.draw_colored_polygon(ellipse(c + Vector2(0, 12) * k, 8 * k, 6 * k), Color("#c5e1a5"))   # belly
	for x in [-6, 6]:
		ring(ci, c, k, x, -2, 5, Color("#66bb6a"))                                # bulging eyes
		dot(ci, c, k, x, -2, 3, Color.WHITE)
		dot(ci, c, k, x + 1, -2, 1.4, Color.BLACK)
	shape(ci, c, k, [[-9, -6], [9, -6], [6, -12], [-6, -12]], Color("#90a4ae"))     # helmet
	shape(ci, c, k, [[-1, -12], [1, -12], [0, -17]], Color("#b0bec5"))              # its spike
	ci.draw_arc(c + Vector2(0, 4) * k, 6 * k, deg_to_rad(20), deg_to_rad(160), 8, Color.BLACK, k)  # grin
	line(ci, c, k, [13, 6], [22, -10], Color("#cfd8dc"), 2.0)                       # sword
	line(ci, c, k, [10, 4], [16, 8], Color("#6d4c41"), 2.0)                         # hilt


static func piranha(ci: CanvasItem, c: Vector2, k: float) -> void:
	# A snapping red plant in a flower pot.
	shape(ci, c, k, [[-8, 12], [8, 12], [6, 22], [-6, 22]], Color("#a1887f"))       # pot
	shape(ci, c, k, [[-10, 9], [10, 9], [10, 13], [-10, 13]], Color("#8d6e63"))     # rim
	line(ci, c, k, [0, 10], [-1, -3], Color("#2e7d32"), 3.0)                        # stem
	shape(ci, c, k, [[0, 6], [-12, 0], [-3, 9]], Color("#43a047"))                  # leaves
	shape(ci, c, k, [[0, 4], [12, -1], [3, 8]], Color("#43a047"))
	ring(ci, c, k, -2, -11, 10, Color("#e53935"))                                    # head
	for spot in [[-7, -15], [-4, -5], [-9, -9]]:
		dot(ci, c, k, spot[0], spot[1], 1.8, Color.WHITE)
	shape(ci, c, k, [[1, -11], [12, -19], [12, -3]], Color("#4a0e0e"))              # open mouth
	shape(ci, c, k, [[5, -14], [8, -12], [8, -16]], Color.WHITE)                    # teeth
	shape(ci, c, k, [[5, -8], [8, -10], [8, -6]], Color.WHITE)


static func bear(ci: CanvasItem, c: Vector2, k: float) -> void:
	# A clanking metal bear with rivets, a red eye glow and a puff of steam.
	shape(ci, c, k, [[-12, 14], [-5, 14], [-5, 22], [-12, 22]], Color("#546e7a"))   # legs
	shape(ci, c, k, [[5, 14], [12, 14], [12, 22], [5, 22]], Color("#546e7a"))
	ci.draw_colored_polygon(ellipse(c + Vector2(0, 7) * k, 16 * k, 12 * k), Color("#78909c"))  # body
	shape(ci, c, k, [[-6, 2], [6, 2], [6, 13], [-6, 13]], Color("#90a4ae"))         # belly hatch
	for rivet in [[-12, 4], [12, 4], [-10, 12], [10, 12], [-4, 4], [4, 4]]:
		dot(ci, c, k, rivet[0], rivet[1], 1.1, Color("#37474f"))
	ring(ci, c, k, -8, -17, 3.5, Color("#90a4ae"))                                   # ears
	ring(ci, c, k, 8, -17, 3.5, Color("#90a4ae"))
	ring(ci, c, k, 0, -10, 9, Color("#90a4ae"))                                      # head
	ring(ci, c, k, 0, -6, 3.5, Color("#b0bec5"))                                     # snout
	dot(ci, c, k, 0, -7, 1.3, Color.BLACK)
	dot(ci, c, k, -4, -12, 1.8, Color("#ff1744"))                                    # glowing eyes
	dot(ci, c, k, 4, -12, 1.8, Color("#ff1744"))
	dot(ci, c, k, 13, -20, 2.5, Color(1, 1, 1, 0.6))                                 # steam
	dot(ci, c, k, 17, -23, 1.8, Color(1, 1, 1, 0.45))


static func bees(ci: CanvasItem, c: Vector2, k: float) -> void:
	# An angry little swarm: four bees, buzzing about.
	for bee in [[-9, -8], [8, -11], [-4, 8], [10, 7]]:
		var x: float = bee[0]
		var y: float = bee[1]
		ci.draw_colored_polygon(ellipse(c + Vector2(x - 1, y - 4) * k, 3 * k, 2.2 * k), Color(1, 1, 1, 0.75))
		ci.draw_colored_polygon(ellipse(c + Vector2(x + 2, y - 4) * k, 3 * k, 2.2 * k), Color(1, 1, 1, 0.75))
		ci.draw_colored_polygon(ellipse(c + Vector2(x, y) * k, 5 * k, 3.5 * k), Color("#fdd835"))
		line(ci, c, k, [x - 1, y - 3], [x - 1, y + 3], Color.BLACK, 1.2)              # stripes
		line(ci, c, k, [x + 2, y - 3], [x + 2, y + 3], Color.BLACK, 1.2)
		shape(ci, c, k, [[x + 5, y - 1], [x + 8, y], [x + 5, y + 1]], Color.BLACK)   # stinger
		dot(ci, c, k, x - 4, y - 1, 0.8, Color.BLACK)                                 # eye
	# Buzz lines
	ci.draw_arc(c + Vector2(0, -1) * k, 17 * k, deg_to_rad(200), deg_to_rad(250), 6, Color(0, 0, 0, 0.35), k)
	ci.draw_arc(c + Vector2(0, -1) * k, 17 * k, deg_to_rad(20), deg_to_rad(70), 6, Color(0, 0, 0, 0.35), k)


static func helicopter(ci: CanvasItem, c: Vector2, k: float) -> void:
	# An army-green helicopter with a goblin pilot.
	line(ci, c, k, [6, 1], [21, -3], Color("#558b2f"), 3.0)                         # tail boom
	ring(ci, c, k, 21, -3, 3, Color(0.8, 0.8, 0.8, 0.5))                             # tail rotor
	ci.draw_colored_polygon(ellipse(c + Vector2(-3, 3) * k, 12 * k, 9 * k), Color("#689f38"))  # body
	ci.draw_colored_polygon(ellipse(c + Vector2(-8, 1) * k, 5.5 * k, 4.5 * k), Color("#b3e5fc"))  # window
	dot(ci, c, k, -8, 1, 2.5, Color("#7cb342"))                                      # goblin pilot
	dot(ci, c, k, -9, 0, 0.7, Color.BLACK)
	line(ci, c, k, [-3, -6], [-3, -11], Color("#37474f"), 2.0)                       # rotor mast
	line(ci, c, k, [-23, -12], [17, -11], Color("#37474f"), 2.0)                     # rotor blade
	line(ci, c, k, [-9, 11], [-9, 16], Color("#37474f"), 1.5)                        # skid struts
	line(ci, c, k, [3, 11], [3, 16], Color("#37474f"), 1.5)
	line(ci, c, k, [-14, 16], [8, 16], Color("#37474f"), 2.0)                        # skid


static func horseman(ci: CanvasItem, c: Vector2, k: float) -> void:
	# A headless rider on a black horse, lance forward, pumpkin head under his arm.
	for leg in [-9, -4, 5, 10]:
		line(ci, c, k, [leg, 12], [leg, 22], Color("#3e2723"), 2.0)                   # horse legs
	ci.draw_colored_polygon(ellipse(c + Vector2(0, 8) * k, 14 * k, 7 * k), Color("#3e2723"))   # horse
	shape(ci, c, k, [[-11, 5], [-21, -4], [-23, 1], [-15, 10]], Color("#3e2723"))  # horse head
	dot(ci, c, k, -19, -1, 1.2, Color("#ff1744"))                                    # red eye
	shape(ci, c, k, [[12, 5], [20, 12], [14, 12]], Color("#212121"))                 # tail
	shape(ci, c, k, [[-5, -12], [5, -12], [6, 4], [-6, 4]], Color("#4a148c"))       # rider
	shape(ci, c, k, [[5, -12], [12, 2], [6, 4]], Color("#311b92"))                   # cape
	dot(ci, c, k, 0, -12, 2.5, Color("#b71c1c"))                                     # no head!
	ring(ci, c, k, 6, -3, 3.8, Color("#fb8c00"))                                     # pumpkin head
	dot(ci, c, k, 5, -4, 0.8, Color.BLACK)
	dot(ci, c, k, 7.5, -4, 0.8, Color.BLACK)
	line(ci, c, k, [4, -5], [-24, -16], Color("#bdbdbd"), 2.0)                      # joust lance
	shape(ci, c, k, [[-24, -16], [-19, -16], [-21, -12]], Color("#eeeeee"))


# ---------- The Goblin King's units ----------

static func goblin(ci: CanvasItem, c: Vector2, k: float) -> void:
	shape(ci, c, k, [[-9, 6], [9, 6], [11, 21], [-11, 21]], Color("#795548"))       # rags
	shape(ci, c, k, [[-9, -6], [-22, -13], [-9, 0]], Color("#7cb342"))              # big ears
	shape(ci, c, k, [[9, -6], [22, -13], [9, 0]], Color("#7cb342"))
	ring(ci, c, k, 0, -4, 10.5, Color("#7cb342"))                                    # head
	line(ci, c, k, [-7, -7], [-2, -6], Color.BLACK)                                  # sleepy eyes
	line(ci, c, k, [2, -6], [7, -7], Color.BLACK)
	dot(ci, c, k, -4, -5, 1.1, Color.BLACK)
	dot(ci, c, k, 4, -5, 1.1, Color.BLACK)
	ring(ci, c, k, 0, -1, 3, Color("#e57373"))                                       # red nose
	ci.draw_arc(c + Vector2(0, 2) * k, 5 * k, deg_to_rad(20), deg_to_rad(160), 8, Color.BLACK, k)
	shape(ci, c, k, [[11, 3], [17, 3], [17, 17], [11, 17]], Color("#388e3c"))        # bottle
	shape(ci, c, k, [[13, -2], [15, -2], [15, 3], [13, 3]], Color("#388e3c"))
	dot(ci, c, k, 15, -15, 2, Color(1, 1, 1, 0.7))                                   # hic! bubbles
	dot(ci, c, k, 19, -19, 1.4, Color(1, 1, 1, 0.6))


static func harpy(ci: CanvasItem, c: Vector2, k: float) -> void:
	# A shrieking bird-woman with a big mouth for insults.
	shape(ci, c, k, [[-4, -2], [-23, -12], [-18, 2], [-22, 8], [-5, 8]], Color("#ad1457"))  # wings
	shape(ci, c, k, [[4, -2], [23, -12], [18, 2], [22, 8], [5, 8]], Color("#ad1457"))
	ci.draw_colored_polygon(ellipse(c + Vector2(0, 7) * k, 8 * k, 11 * k), Color("#f06292"))  # body
	line(ci, c, k, [-3, 17], [-5, 23], Color("#ffca28"), 2.0)                        # talons
	line(ci, c, k, [3, 17], [5, 23], Color("#ffca28"), 2.0)
	shape(ci, c, k, [[-8, -12], [-4, -22], [0, -14], [4, -22], [8, -12]], Color("#4a148c"))  # wild hair
	ring(ci, c, k, 0, -8, 7, Color("#f8bbd0"))                                       # face
	line(ci, c, k, [-5, -12], [-2, -10], Color.BLACK, 1.2)                           # angry brows
	line(ci, c, k, [5, -12], [2, -10], Color.BLACK, 1.2)
	ci.draw_colored_polygon(ellipse(c + Vector2(0, -4) * k, 3 * k, 2.2 * k), Color("#4a0e0e"))  # shouting mouth
	shape(ci, c, k, [[9, -14], [15, -18], [13, -12]], Color.WHITE)                   # speech spikes:
	shape(ci, c, k, [[10, -8], [17, -8], [12, -5]], Color.WHITE)                     # insults!


static func skelly(ci: CanvasItem, c: Vector2, k: float) -> void:
	# The wheel behind him
	ci.draw_arc(c + Vector2(7, 7) * k, 14 * k, 0, TAU, 28, Color("#8d6e63"), 3 * k)
	for spoke in 4:
		var direction := Vector2.from_angle(PI * spoke / 4)
		ci.draw_line(c + (Vector2(7, 7) - direction * 13) * k, c + (Vector2(7, 7) + direction * 13) * k,
				Color("#8d6e63"), 1.5 * k)
	dot(ci, c, k, 7, 7, 2.5, Color("#5d4037"))
	# The skull, with a dapper little top hat (he is a Mister, after all)
	shape(ci, c, k, [[-8, 3], [4, 3], [3, 10], [-7, 10]], Color("#eeeeee"))          # jaw
	ring(ci, c, k, -2, -4, 10.5, Color("#f5f5f5"))
	dot(ci, c, k, -6, -5, 3, Color("#212121"))                                        # eye sockets
	dot(ci, c, k, 2, -5, 3, Color("#212121"))
	shape(ci, c, k, [[-3, -1], [-1, -1], [-2, 2]], Color("#212121"))                 # nose
	for tooth in 4:
		line(ci, c, k, [-6 + tooth * 3, 5], [-6 + tooth * 3, 9], Color("#9e9e9e"), 1.0)
	shape(ci, c, k, [[-8, -21], [4, -21], [4, -14], [-8, -14]], Color("#212121"))
	line(ci, c, k, [-12, -14], [8, -14], Color("#212121"), 2.5)


static func kondor(ci: CanvasItem, c: Vector2, k: float) -> void:
	shape(ci, c, k, [[-13, -1], [-23, 15], [-10, 16]], Color("#4527a0"))            # wings
	shape(ci, c, k, [[11, 0], [21, 14], [9, 16]], Color("#4527a0"))
	ci.draw_colored_polygon(ellipse(c + Vector2(0, 6) * k, 17 * k, 15 * k), Color("#7e57c2"))  # bulbous body
	ci.draw_colored_polygon(ellipse(c + Vector2(2, 9) * k, 9 * k, 8 * k), Color("#b39ddb"))    # belly
	line(ci, c, k, [-5, 20], [-6, 24], Color("#ff9800"), 2.0)                        # feet
	line(ci, c, k, [5, 20], [6, 24], Color("#ff9800"), 2.0)
	ring(ci, c, k, 6, -9, 6, Color("#f5f5f5"))                                       # neck ruff
	ring(ci, c, k, 9, -14, 5.5, Color("#f48fb1"))                                    # bald pink head
	shape(ci, c, k, [[13, -16], [20, -13], [17, -9], [14, -11]], Color("#ffca28"))   # hooked beak
	dot(ci, c, k, 10, -16, 1.2, Color.BLACK)


# ---------- Shop icons (C7) ----------

static func chip_stack(ci: CanvasItem, c: Vector2, r := 7.0) -> void:
	# A little stack of three gold chips (the cost of a shop item)
	for i in 3:
		var y := c.y + 4 - i * r * 0.5
		ci.draw_colored_polygon(ellipse(Vector2(c.x, y + 2), r, r * 0.4), Color("#ffca28").darkened(0.45))
		ci.draw_colored_polygon(ellipse(Vector2(c.x, y), r, r * 0.4), Color("#ffca28"))


static func shop_icon(ci: CanvasItem, key: String, c: Vector2) -> void:
	# A big (about 48 px) picture for each shop upgrade
	match key:
		"mana_bonus":  # a mana crystal with an up arrow
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-6, -20), c + Vector2(8, -4),
					c + Vector2(-6, 20), c + Vector2(-20, -4)]), MANA_COLOUR)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-6, -20), c + Vector2(8, -4),
					c + Vector2(-6, -4)]), Color(1, 1, 1, 0.45))
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(16, -18), c + Vector2(24, -6),
					c + Vector2(8, -6)]), Color("#69f0ae"))
			ci.draw_rect(Rect2(c + Vector2(13, -6), Vector2(6, 14)), Color("#69f0ae"))
		"max_hp":  # a big heart
			ci.draw_circle(c + Vector2(-9, -6), 11, Color("#e53935"))
			ci.draw_circle(c + Vector2(9, -6), 11, Color("#e53935"))
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-19, -1), c + Vector2(19, -1),
					c + Vector2(0, 20)]), Color("#e53935"))
			ci.draw_circle(c + Vector2(-12, -10), 3, Color(1, 1, 1, 0.5))
		"unit_hp_pct":  # a shield
			var shield := PackedVector2Array([c + Vector2(-17, -18), c + Vector2(17, -18),
					c + Vector2(15, 4), c + Vector2(0, 21), c + Vector2(-15, 4)])
			ci.draw_colored_polygon(shield, HP_COLOUR)
			shield.append(shield[0])
			ci.draw_polyline(shield, Color("#1b5e20"), 3.0)
			ci.draw_line(c + Vector2(0, -12), c + Vector2(0, 12), Color.WHITE, 3)
			ci.draw_line(c + Vector2(-9, -2), c + Vector2(9, -2), Color.WHITE, 3)
		"unit_atk_pct":  # a sword
			ci.draw_line(c + Vector2(-14, 16), c + Vector2(16, -16), Color("#cfd8dc"), 6)
			ci.draw_line(c + Vector2(-14, 16), c + Vector2(16, -16), Color("#90a4ae"), 2)
			ci.draw_line(c + Vector2(-16, 4), c + Vector2(-4, 16), Color("#8d6e63"), 5)
			ci.draw_line(c + Vector2(-20, 20), c + Vector2(-13, 13), Color("#5d4037"), 5)
		"mushroom":  # the Magic Mushroom
			ci.draw_rect(Rect2(c + Vector2(-7, -2), Vector2(14, 22)), Color("#f5f0e1"))
			ci.draw_circle(c + Vector2(0, -4), 20, Color("#d32f2f"))
			ci.draw_rect(Rect2(c + Vector2(-22, -4), Vector2(44, 7)), Color("#f5f0e1"))
			for spot in [Vector2(-9, -14), Vector2(7, -17), Vector2(1, -7), Vector2(-15, -6), Vector2(14, -7)]:
				ci.draw_circle(c + spot, 3.5, Color.WHITE)
		"troop_cap":  # a tent with a flag
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-22, 18), c + Vector2(0, -16),
					c + Vector2(22, 18)]), Color("#a1887f"))
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-6, 18), c + Vector2(0, 4),
					c + Vector2(6, 18)]), Color("#4e342e"))
			ci.draw_line(c + Vector2(0, -16), c + Vector2(0, -26), Color("#4e342e"), 2)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -26), c + Vector2(12, -22),
					c + Vector2(0, -18)]), Color("#e53935"))
		_:
			ci.draw_circle(c, 18, Color("#90a4ae"))

