class_name UnitArt
extends RefCounted
## Crude drawings of every unit, made of circles and polygons (placeholders for Paolo's art).
## One drawing is used everywhere: the battlefield, the buy buttons and the compendium.
##
##   UnitArt.draw(canvas_item, "Gnome", centre, size)
##
## Each drawing is designed in a 46 x 46 box around (0, 0) and scaled to `size`.

const SKIN := Color("#ffcc80")
const OUTLINE := Color(0, 0, 0, 0.55)


static func draw(ci: CanvasItem, unit_name: String, center: Vector2, size: float) -> void:
	var k := size / 46.0
	# A soft shadow on the ground under every unit
	ci.draw_colored_polygon(ellipse(center + Vector2(0, 21) * k, 15 * k, 4 * k), Color(0, 0, 0, 0.25))
	match unit_name:
		"Gnome": gnome(ci, center, k)
		"Elven Archer": archer(ci, center, k)
		"Phoenix": phoenix(ci, center, k)
		"Turtle": turtle(ci, center, k)
		"Harpy": harpy(ci, center, k)
		"Inebriated Goblin": goblin(ci, center, k)
		"Mr Skelly": skelly(ci, center, k)
		"Bulbous Kondor": kondor(ci, center, k)
		_: ci.draw_circle(center, 18 * k, Color.GRAY)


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
	ci.draw_colored_polygon(list, colour)
	list.append(list[0])
	ci.draw_polyline(list, OUTLINE, max(1.0, k))


static func dot(ci: CanvasItem, c: Vector2, k: float, x: float, y: float, r: float, colour: Color) -> void:
	ci.draw_circle(c + Vector2(x, y) * k, r * k, colour)


static func ring(ci: CanvasItem, c: Vector2, k: float, x: float, y: float, r: float, colour: Color) -> void:
	# A filled circle with an outline
	ci.draw_circle(c + Vector2(x, y) * k, r * k, colour)
	ci.draw_arc(c + Vector2(x, y) * k, r * k, 0, TAU, 24, OUTLINE, max(1.0, k))


static func line(ci: CanvasItem, c: Vector2, k: float, a: Array, b: Array, colour: Color, width := 1.5) -> void:
	ci.draw_line(c + Vector2(a[0], a[1]) * k, c + Vector2(b[0], b[1]) * k, colour, width * k)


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
