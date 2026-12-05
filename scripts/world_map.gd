class_name WorldMap
extends Control
## The world map: a top-down land with places joined by dirt roads, one map per biome.
## You start at home (Pietr: a gnome village, the King: a goblin camp), then the first boss.
## Between each boss and the next (part B #4), three roads lead on: straight to the next
## boss, via a shop (general upgrades, change your deck) or via an oasis (a free troop
## upgrade or the artefact, change your deck). From boss 3 on, a branch may pass both a shop
## and an oasis. All branches meet again at the next boss; the 6th is the final boss.
## Click a glowing place and your hero walks there. Boss camps are goblin tents (Pietr) or
## gnome houses (the King). Crude placeholder drawing (circles and triangles) until real art.

signal waypoint_chosen(waypoint: Dictionary)
signal compendium_requested  # C6: the Compendium button on the map

const MIN_ZOOM := 0.55  # C1: mouse wheel zooms between these (0.55: the whole biome)
const MAX_ZOOM := 1.6
const DRAG_START := 6.0 # pixels the mouse must move before a press becomes a drag

const STEP_GAP := 230.0       # distance between two steps of the journey, left to right
const FIRST_X := 150.0
const MIDDLE_Y := 560.0       # the journey runs along this line
const FORK_Y := 165.0         # how far the two waypoints of a fork sit from the middle
const WALK_TIME := 1.4        # seconds the hero takes to walk to a waypoint
const ARRIVE_PAUSE := 0.5     # a short look around before the fight starts
const SHOP_NAMES := ["Ironbeard's Forge", "Stonehammer Smithy", "Anvil Hall"]
const OASIS_NAMES := ["Palm Oasis", "Quiet Spring", "Mossy Glade", "Willow Rest", "Fern Hollow", "Lily Pond"]
# Place names per boss level (level 0 is where you start)
const PLACES := [["Gnome Village"], ["Goblin Camp"], ["Mushroom Swamp", "Old Forest"],
	["Troll Bridge", "Cursed Mine"], ["Haunted Ruins", "Frozen Pass"],
	["Dragon's Teeth", "Bog of Regret"], ["Goblin Throne", "Goblin Palace"]]
# The same journey the other way round, when you play the Goblin King
const KING_PLACES := [["Goblin Camp"], ["Gnome Hamlet"], ["Mushroom Swamp", "Old Forest"],
	["Troll Bridge", "Cursed Mine"], ["Haunted Ruins", "Frozen Pass"],
	["Dragon's Teeth", "Bog of Regret"], ["Pietr's Village", "Pietr's Tower"]]
const GROUND := Color("#8fbf5a")
# Later biomes: a new land each time, with its own ground colour and place names
const BIOMES := [
	{"name": "The Green Shire", "ground": Color("#8fbf5a")},
	{"name": "The Frozen North", "ground": Color("#c5d3dc"),
		"places": ["Snowy Hamlet", "Icicle Cave", "Frost Fang", "Glacier Gate", "Yeti Pass", "Ice Throne"]},
	{"name": "The Scorched Sands", "ground": Color("#d8b26e"),
		"places": ["Oasis", "Dune Sea", "Sun Temple", "Scorpion Pit", "Mirage", "Sand Palace"]},
	{"name": "The Cursed Marsh", "ground": Color("#7d8f6a"),
		"places": ["Bog Hut", "Fog Fen", "Witch Pond", "Rotten Grove", "Bone Mire", "Marsh Crown"]},
]
const ROAD := Color("#c8a165")
const ROAD_EDGE := Color("#8d6e3f")

var nodes := []        # every place on this biome's map: {name, kind, level, pos, col}
var edges := []        # the roads: [from, to] (you walk from left to right)
var decor := []        # trees, rocks, ponds, mountains: [kind, position, size]
var current: Dictionary
var visited := []      # waypoints walked through, in order
var state := "hidden"  # "choosing", "walking" or "hidden"
var hovered = null
var hero_pos := Vector2.ZERO:
	set(value):
		hero_pos = value
		queue_redraw()
var view_x := 0.0:     # the map point at the screen's top-left corner (C1: drag to scroll)
	set(value):
		view_x = value
		queue_redraw()
var view_y := 0.0:
	set(value):
		view_y = value
		queue_redraw()
var zoom := 1.0:       # C1: the mouse wheel zooms in and out
	set(value):
		zoom = value
		queue_redraw()
var press_at = null    # where the left button went down (a short click travels, a drag scrolls)
var dragging := false
var font := ThemeDB.fallback_font
var boss_name := "Goblin King"   # the boss on this run (set by the main scene)
var hero_key := "pietr"          # who walks the map: "pietr" or "goblin_king" (main scene)
var biome := 1          # which biome the map shows (set by the main scene before reset)
var first_level := 1    # the boss level of the biome's first boss


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var book := Button.new()  # C6: the compendium on the map too
	book.text = "Compendium"
	book.focus_mode = Control.FOCUS_NONE
	book.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	book.position = Vector2(-160, 20)
	book.custom_minimum_size = Vector2(140, 36)
	book.pressed.connect(func(): compendium_requested.emit())
	add_child(book)
	mouse_filter = Control.MOUSE_FILTER_STOP  # the game underneath can't be clicked
	hide()


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()  # the glowing waypoints pulse


# ---------- The journey ----------

func reset() -> void:
	nodes.clear()
	edges.clear()
	decor.clear()
	build_biome()
	current = nodes[0]
	visited = [current]
	hero_pos = current["pos"]
	view_x = 0.0
	view_y = 0.0
	zoom = 1.0


func build_biome() -> void:
	# Home, then boss 1. Between each boss and the next: straight on (a road with nothing on
	# it), a top branch starting with a shop and a bottom branch starting with an oasis; from
	# boss 3 on, each branch may also pass the other kind of place. Levels count on from the
	# biome's first boss (biome 2 starts at boss 7).
	var rng := RandomNumberGenerator.new()
	rng.seed = biome * 7919 + (1 if hero_key == "goblin_king" else 0)  # the same map every game
	var offset := first_level - 1
	var home := add_node("start", offset, place_names(0)[0], 0, MIDDLE_Y, rng)
	var boss := add_node("boss", 1 + offset, place_names(1)[0], 1, MIDDLE_Y, rng)
	edges.append([home, boss])
	var col := 1
	for b in range(1, Shop.BOSSES_PER_BIOME):
		var top := ["shop"]
		var bottom := ["oasis"]
		if b >= 3:
			if rng.randf() < 0.5:
				top.append("oasis")
			if rng.randf() < 0.5:
				bottom.append("shop")
		var length := maxi(top.size(), bottom.size())
		var next := add_node("boss", b + 1 + offset, place_names(b + 1)[0], col + length + 1, MIDDLE_Y, rng)
		edges.append([boss, next])  # straight on
		for branch in [[top, -FORK_Y], [bottom, FORK_Y]]:
			var from: Dictionary = boss
			for i in branch[0].size():
				var kind: String = branch[0][i]
				var names: Array = SHOP_NAMES if kind == "shop" else OASIS_NAMES
				var spot := add_node(kind, b + 1 + offset, names[rng.randi() % names.size()],
						col + 1 + i, MIDDLE_Y + branch[1], rng)
				edges.append([from, spot])
				from = spot
			edges.append([from, next])
		boss = next
		col += length + 1
	for c in col + 1:
		make_decor(c)


func add_node(kind: String, level: int, place: String, col: int, y: float,
		rng: RandomNumberGenerator) -> Dictionary:
	# level: the boss there, or (shop, oasis) the boss the road leads to
	var pos := Vector2(FIRST_X + col * STEP_GAP + rng.randf_range(-20, 20), y + rng.randf_range(-30, 30))
	var node := {"name": place, "kind": kind, "level": level, "pos": pos, "col": col}
	nodes.append(node)
	return node


func place_names(step_level: int) -> Array:
	# step_level: 0 for the start, then 1, 2... for the bosses of this biome.
	var land: Dictionary = BIOMES[min(biome, BIOMES.size()) - 1]
	if land.has("places"):
		var places: Array = land["places"]
		return [places[min(step_level, places.size() - 1)]]
	var names: Array = KING_PLACES if hero_key == "goblin_king" else PLACES
	return names[step_level] if step_level < names.size() else ["Wilds %d" % step_level]


func make_decor(n: int) -> void:
	# Scenery between step n and step n + 1, kept clear of waypoints and roads.
	var rng := RandomNumberGenerator.new()
	rng.seed = n * 977 + 5
	var left := FIRST_X + (n - 0.5) * STEP_GAP
	for i in 34:
		var pos := Vector2(left + rng.randf() * STEP_GAP, rng.randf_range(150, 1000))
		if near_road(pos, 46.0):
			continue
		var roll := rng.randf()
		if roll < 0.55:
			decor.append(["tree", pos, rng.randf_range(12, 22)])
		elif roll < 0.7:
			decor.append(["bush", pos, rng.randf_range(7, 11)])
		elif roll < 0.82:
			decor.append(["rock", pos, rng.randf_range(5, 9)])
		elif roll < 0.93:
			decor.append(["mountain", pos, rng.randf_range(28, 46)])
		else:
			decor.append(["pond", pos, rng.randf_range(22, 36)])


func near_road(pos: Vector2, distance: float) -> bool:
	for road in roads():
		var closest := Geometry2D.get_closest_point_to_segment(pos, road[0]["pos"], road[1]["pos"])
		if pos.distance_to(closest) < distance:
			return true
	return false


func roads() -> Array:
	return edges


func choices() -> Array:
	# The places you can walk to from where you are
	return edges.filter(func(road): return road[0] == current).map(func(road): return road[1])


func show_map() -> void:
	choices()
	state = "choosing"
	hovered = null
	view_x = max(0.0, current["pos"].x - 260.0 / zoom)
	view_y = current["pos"].y - (size.y if size.y > 0 else 1040.0) / (2 * zoom)  # you, mid-height
	show()


func travel(waypoint: Dictionary) -> void:
	# The hero walks to the waypoint, then the map closes and the fight begins.
	if state != "choosing" or not waypoint in choices():
		return
	state = "walking"
	hovered = null
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(self, "hero_pos", waypoint["pos"], WALK_TIME)
	tween.tween_property(self, "view_x", max(0.0, waypoint["pos"].x - 260.0 / zoom), WALK_TIME)
	tween.tween_property(self, "view_y", waypoint["pos"].y - size.y / (2 * zoom), WALK_TIME)
	await tween.finished
	current = waypoint
	visited.append(waypoint)
	await get_tree().create_timer(ARRIVE_PAUSE).timeout
	state = "hidden"
	hide()
	waypoint_chosen.emit(waypoint)


# ---------- Clicking ----------

func waypoint_at(screen_pos: Vector2):
	if state != "choosing":
		return null
	for waypoint in choices():
		if waypoint["pos"].distance_to(to_map(screen_pos)) < 38:
			return waypoint
	return null


func to_map(screen_pos: Vector2) -> Vector2:
	# A point on the screen -> the same point on the map (scroll and zoom, C1)
	return screen_pos / zoom + Vector2(view_x, view_y)


func map_xform(offset := Vector2.ZERO, rotation := 0.0, scale := Vector2.ONE) -> void:
	# Draw in map coordinates (scrolled and zoomed), with an extra offset/rotation/scale
	draw_set_transform((offset - Vector2(view_x, view_y)) * zoom, rotation, scale * zoom)


func scroll_to(view: Vector2) -> void:
	# Keep some of the map on screen
	view_x = clamp(view.x, -400.0, FIRST_X + STEP_GAP * 16)
	view_y = clamp(view.y, -400.0, 900.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if press_at != null and (dragging or event.position.distance_to(press_at) > DRAG_START):
			dragging = true  # C1: drag to scroll around the map
			scroll_to(Vector2(view_x, view_y) - event.relative / zoom)
			mouse_default_cursor_shape = Control.CURSOR_DRAG
			return
		hovered = waypoint_at(event.position)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hovered != null \
				else Control.CURSOR_ARROW
	elif event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and event.pressed:
			# C1: zoom around the mouse pointer
			var before := to_map(event.position)
			zoom = clamp(zoom * (1.12 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1 / 1.12),
					MIN_ZOOM, MAX_ZOOM)
			scroll_to(before - event.position / zoom)
		elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			press_at = event.position
			dragging = false
		elif event.button_index == MOUSE_BUTTON_LEFT:  # released: a click travels, a drag doesn't
			var was_drag := dragging
			press_at = null
			dragging = false
			if not was_drag:
				var waypoint = waypoint_at(event.position)
				if waypoint != null:
					travel(waypoint)


# ---------- Drawing ----------

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BIOMES[min(biome, BIOMES.size()) - 1]["ground"])
	map_xform()  # everything below is drawn in map coordinates (scrolled and zoomed)

	for item in decor:
		if item[0] == "pond":
			draw_pond(item[1], item[2])
	draw_roads()
	for item in decor:
		match item[0]:
			"tree": draw_tree(item[1], item[2])
			"bush": draw_circle(item[1], item[2], Color("#5b8f2e"))
			"rock": draw_circle(item[1], item[2], Color("#9e9e9e"))
			"mountain": draw_mountain(item[1], item[2])
	for waypoint in nodes:
		draw_waypoint(waypoint)
	draw_hero(hero_pos)

	draw_set_transform(Vector2.ZERO)
	draw_banner()


func draw_roads() -> void:
	var walked := []  # the roads already travelled
	for i in visited.size() - 1:
		walked.append([visited[i], visited[i + 1]])
	for road in roads():
		var from: Dictionary = road[0]
		var to: Dictionary = road[1]
		var open: bool = from == current and state == "choosing"
		if road in walked or open:
			draw_line(from["pos"], to["pos"], ROAD_EDGE, 16)
			draw_line(from["pos"], to["pos"], ROAD, 11)
		elif from["col"] >= current["col"]:
			draw_dashed_line(from["pos"], to["pos"], Color(ROAD_EDGE, 0.55), 4, 10)  # later


func draw_waypoint(waypoint: Dictionary) -> void:
	var pos: Vector2 = waypoint["pos"]
	var open: bool = state == "choosing" and waypoint in choices()
	var done: bool = waypoint in visited and waypoint != current
	if open:  # glowing ring that pulses
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 250.0)
		var radius := 34.0 + 4.0 * pulse + (4.0 if waypoint == hovered else 0.0)
		draw_circle(pos, radius, Color(1, 0.84, 0.2, 0.25 + 0.25 * pulse))
		draw_arc(pos, radius, 0, TAU, 40, Color.GOLD, 3.0)
	match waypoint["kind"]:
		"start": draw_goblin_home(pos) if hero_key == "goblin_king" else draw_village(pos)
		"shop": draw_forge(pos)
		"oasis": draw_oasis(pos)
		_: draw_camp(pos, waypoint["level"], done)
	var title: String = waypoint["name"]
	var sub: String = {"start": "Start", "shop": "Shop", "oasis": "Oasis"}.get(waypoint["kind"],
			boss_title(waypoint["level"]))
	label(pos + Vector2(0, 48), title, 15, Color.WHITE)
	label(pos + Vector2(0, 66), sub, 12, Color("#fff59d") if open else Color("#e0e0e0"))


func draw_oasis(pos: Vector2) -> void:
	# A peaceful pond with two palm trees: rest, change your deck, take an upgrade.
	var pond := PackedVector2Array()
	for k in 20:
		var a := TAU * k / 20
		pond.append(pos + Vector2(cos(a) * 26, 8 + sin(a) * 12))
	draw_colored_polygon(pond, Color("#4fc3f7"))
	for palm in [Vector2(-22, -4), Vector2(20, -8)]:
		var base: Vector2 = pos + palm
		draw_line(base + Vector2(0, 14), base + Vector2(3, -14), Color("#8d6e63"), 4)
		for leaf in [Vector2(-14, -6), Vector2(14, -6), Vector2(-8, -16), Vector2(10, -16)]:
			draw_line(base + Vector2(3, -14), base + Vector2(3, -14) + leaf, Color("#2e7d32"), 4)


func boss_title(level: int) -> String:
	if Shop.is_final_boss(level):
		return "FINAL BOSS: %s" % boss_name
	return "%s %d/%d" % [boss_name, Shop.boss_in_biome(level), Shop.BOSSES_PER_BIOME]


func draw_village(pos: Vector2) -> void:
	for house in [[-22, 6], [0, -8], [22, 6]]:
		var base := pos + Vector2(house[0], house[1])
		draw_rect(Rect2(base - Vector2(10, 4), Vector2(20, 16)), Color("#d7ccc8"))
		draw_colored_polygon(PackedVector2Array([base + Vector2(-13, -4), base + Vector2(0, -16),
				base + Vector2(13, -4)]), Color("#c62828"))
		draw_rect(Rect2(base + Vector2(-3, 4), Vector2(6, 8)), Color("#5d4037"))


func draw_forge(pos: Vector2) -> void:
	# A stout stone smithy with a smoking chimney and an anvil out front.
	draw_rect(Rect2(pos + Vector2(-22, -10), Vector2(44, 28)), Color("#8d8d8d"))
	draw_colored_polygon(PackedVector2Array([pos + Vector2(-26, -10), pos + Vector2(0, -28),
			pos + Vector2(26, -10)]), Color("#5d4037"))
	draw_rect(Rect2(pos + Vector2(10, -30), Vector2(7, 14)), Color("#616161"))   # chimney
	for puff in 3:
		draw_circle(pos + Vector2(14 + puff * 4, -36 - puff * 7), 4 + puff, Color(0.85, 0.85, 0.85, 0.7))
	draw_rect(Rect2(pos + Vector2(-6, 2), Vector2(12, 16)), Color("#ff9800"))  # glowing door
	draw_colored_polygon(PackedVector2Array([pos + Vector2(-30, 10), pos + Vector2(-16, 10),
			pos + Vector2(-19, 14), pos + Vector2(-20, 20), pos + Vector2(-26, 20), pos + Vector2(-27, 14)]),
			Color("#424242"))  # anvil


func draw_goblin_home(pos: Vector2) -> void:
	# Where the Goblin King starts: three little patched tents and a campfire.
	for tent in [[-22, 6], [0, -8], [22, 6]]:
		var base := pos + Vector2(tent[0], tent[1])
		draw_colored_polygon(PackedVector2Array([base + Vector2(-12, 10), base + Vector2(0, -12),
				base + Vector2(12, 10)]), Color("#6d8a3a"))
		draw_colored_polygon(PackedVector2Array([base + Vector2(-3, 10), base + Vector2(0, 2),
				base + Vector2(3, 10)]), Color("#212121"))
	draw_circle(pos + Vector2(0, 18), 5, Color("#ff9800"))  # campfire
	draw_circle(pos + Vector2(0, 16), 2.5, Color("#ffeb3b"))


func draw_camp(pos: Vector2, level: int, done: bool) -> void:
	# The boss's home in its colour with a crown flag: a goblin tent (Pietr's run) or a
	# gnome house (the King's run). Grey and crossed out once beaten.
	var colour := Color(BattleField.BOSS_COLOURS[min(Shop.boss_in_biome(max(level, 1)), BattleField.BOSS_COLOURS.size()) - 1])
	if done:
		colour = Color("#9e9e9e")
	draw_circle(pos + Vector2(3, 5), 26, Color(0, 0, 0, 0.25))  # shadow
	if hero_key == "goblin_king":
		draw_gnome_house(pos, colour, done)
		return
	draw_colored_polygon(PackedVector2Array([pos + Vector2(-26, 18), pos + Vector2(0, -22),
			pos + Vector2(26, 18)]), colour)
	draw_colored_polygon(PackedVector2Array([pos + Vector2(-7, 18), pos + Vector2(0, 2),
			pos + Vector2(7, 18)]), Color("#212121"))  # tent door
	draw_line(pos + Vector2(0, -22), pos + Vector2(0, -38), Color("#5d4037"), 2)
	draw_colored_polygon(PackedVector2Array([pos + Vector2(0, -38), pos + Vector2(14, -34),
			pos + Vector2(0, -29)]), Color.GOLD)  # flag
	if done:
		draw_line(pos + Vector2(-18, -14), pos + Vector2(18, 16), Color("#c62828"), 4)
		draw_line(pos + Vector2(18, -14), pos + Vector2(-18, 16), Color("#c62828"), 4)


func draw_gnome_house(pos: Vector2, roof: Color, done: bool) -> void:
	# A round-doored gnome cottage with a roof in the boss's colour and a crown flag.
	draw_rect(Rect2(pos + Vector2(-18, -4), Vector2(36, 22)), Color("#efe6d8"))
	draw_colored_polygon(PackedVector2Array([pos + Vector2(-24, -2), pos + Vector2(0, -24),
			pos + Vector2(24, -2)]), roof)
	draw_circle(pos + Vector2(0, 12), 6, Color("#5d4037"))  # round door
	draw_rect(Rect2(pos + Vector2(-6, 12), Vector2(12, 6)), Color("#5d4037"))
	draw_line(pos + Vector2(0, -24), pos + Vector2(0, -38), Color("#5d4037"), 2)
	draw_colored_polygon(PackedVector2Array([pos + Vector2(0, -38), pos + Vector2(14, -34),
			pos + Vector2(0, -29)]), Color.GOLD)  # flag
	if done:
		draw_line(pos + Vector2(-18, -14), pos + Vector2(18, 16), Color("#c62828"), 4)
		draw_line(pos + Vector2(18, -14), pos + Vector2(-18, 16), Color("#c62828"), 4)


func draw_tree(pos: Vector2, radius: float) -> void:
	draw_circle(pos + Vector2(4, 5), radius, Color(0, 0, 0, 0.18))  # shadow
	draw_circle(pos, radius, Color("#2e7d32"))
	draw_circle(pos - Vector2(radius, radius) * 0.25, radius * 0.55, Color("#43a047"))


func draw_mountain(pos: Vector2, height: float) -> void:
	var left := pos + Vector2(-height, height * 0.6)
	var right := pos + Vector2(height, height * 0.6)
	var top := pos + Vector2(0, -height * 0.7)
	draw_colored_polygon(PackedVector2Array([left, top, right]), Color("#8d8d8d"))
	draw_colored_polygon(PackedVector2Array([top, right, pos + Vector2(height * 0.2, height * 0.6)]),
			Color("#6d6d6d"))  # the shaded side
	draw_colored_polygon(PackedVector2Array([top, top.lerp(left, 0.3), top.lerp(right, 0.3)]),
			Color.WHITE)  # snow cap


func draw_pond(pos: Vector2, radius: float) -> void:
	map_xform(pos, 0, Vector2(1.4, 0.8))  # an oval
	draw_circle(Vector2.ZERO, radius + 3, Color("#6d9c44"))
	draw_circle(Vector2.ZERO, radius, Color("#4fa3e0"))
	draw_circle(Vector2(-radius * 0.3, -radius * 0.3), radius * 0.3, Color(1, 1, 1, 0.25))
	map_xform()


func draw_hero(pos: Vector2) -> void:
	# You: a little blue figure with a pointy hat (Pietr) or a small Goblin King, bobbing
	# as it walks.
	var bob := sin(Time.get_ticks_msec() / 90.0) * 2.5 if state == "walking" else 0.0
	var p := pos + Vector2(26, -30 + bob)  # stands beside the waypoint, not on top of it
	draw_circle(pos + Vector2(26, -8), 10, Color(0, 0, 0, 0.25))
	if hero_key == "goblin_king":
		draw_walking_king(p, bob)
		return
	draw_rect(Rect2(p + Vector2(-8, 4), Vector2(16, 20)), Color("#1e88e5"))
	draw_circle(p, 8, Color("#ffcc80"))
	draw_colored_polygon(PackedVector2Array([p + Vector2(-9, -4), p + Vector2(0, -20),
			p + Vector2(9, -4)]), Color("#1565c0"))


func draw_walking_king(p: Vector2, bob: float) -> void:
	# A small purple grump with a gold crown, waddling side to side as he walks.
	var tilt := bob * 0.06
	map_xform(p + Vector2(0, 8), tilt, Vector2(1, 1.15))  # the map scrolls and zooms
	draw_circle(Vector2.ZERO, 13, Color("#7b1fa2"))
	draw_arc(Vector2.ZERO, 13, 0, TAU, 24, Color.BLACK, 1.5)
	for eye_x in [-5, 5]:
		draw_circle(Vector2(eye_x, -3), 3, Color.WHITE)
		draw_circle(Vector2(eye_x + 1, -3), 1.3, Color.BLACK)
	draw_arc(Vector2(0, 8), 5, deg_to_rad(-160), deg_to_rad(-20), 8, Color.BLACK, 1.5)  # grumpy
	var crown := PackedVector2Array([Vector2(-8, -10), Vector2(-8, -19), Vector2(-4, -14),
			Vector2(0, -21), Vector2(4, -14), Vector2(8, -19), Vector2(8, -10)])
	draw_colored_polygon(crown, Color.GOLD)
	map_xform()  # back to map coordinates


func label(center: Vector2, text: String, font_size: int, colour: Color) -> void:
	# Centred text with a dark outline, readable on any background.
	var pos := Vector2(center.x - 100, center.y)
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, 200, font_size, 4, Color(0, 0, 0, 0.7))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, 200, font_size, colour)


func draw_banner() -> void:
	draw_rect(Rect2(0, 0, size.x, 78), Color(0, 0, 0, 0.55))
	var road := "The Road to the Goblin Throne" if boss_name == "Goblin King" else "The Road to Pietr's Village"
	road = "Biome %d: %s  ·  %s" % [biome, BIOMES[min(biome, BIOMES.size()) - 1]["name"], road]
	draw_string(font, Vector2(24, 34), road, HORIZONTAL_ALIGNMENT_LEFT,
			-1, 24, Color.GOLD)
	var hint := "Your hero is on the way..."
	if state == "choosing":
		var options := choices()
		var level: int = options[0]["level"]
		hint = "Click the glowing place to travel to %s." % boss_title(level)
		if options.size() > 1:
			hint = "Pick a road to %s: straight on, a shop (upgrades) or an oasis (a gift)." % boss_title(level)
		elif options[0]["kind"] != "boss":
			hint = "On to the %s, then %s." % [options[0]["kind"], boss_title(level)]
	draw_string(font, Vector2(24, 62), hint + "   (Drag to look around, mouse wheel to zoom.)",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#e0e0e0"))
