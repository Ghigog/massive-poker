class_name Compendium
extends Control
## The compendium: a book with every unit, its stats and what it does.
## Your troops on the left page, the Goblin King's on the right. Your stats include
## your shop upgrades. Opened with the book button in the top left corner.
## Click outside the book, the X, or press Escape to close it.

const BOOK_SIZE := Vector2(1140, 940)
const ENTRY_HEIGHT := 192
const INK := Color("#3e2723")
const FADED_INK := Color("#6d4c41")
# Stat colours, the same in every entry
const COST_COLOUR := Color("#b8860b")
const ATTACK_COLOUR := Color("#c62828")
const HP_COLOUR := Color("#2e7d32")
const SPEED_COLOUR := Color("#1565c0")
const ROW_COLOUR := Color("#5d4037")

# What each unit does, in plain words. The numbers come from units.gd.
var descriptions := {
	"Gnome": "Cheap and cheerful front-liner. Hates goblins: double damage against the Inebriated Goblin.",
	"Elven Archer": "Stays safe in the back row and fires heavy single arrows. Double damage against the Bulbous Kondor.",
	"Phoenix": "Stands front or back. When it falls it has a %d%% chance to rise again with half its HP. Double damage against Mr Skelly." % Units.REBIRTH_CHANCE,
	"Inebriated Goblin": "Very cheap front-liner. %d%% chance to miss (hic!). A Kondor may throw it straight at you for %dx damage." % [Units.DRUNK_MISS, Units.THROW_MULTIPLIER],
	"Mr Skelly": "Back row. Rolls his wheel over your whole front row. With a Kondor around, the wheel rolls down its back into your back row for %dx damage." % Units.WHEEL_COMBO,
	"Turtle": "A monocled gentleman tank with a thick shell: it shrugs off the first wheel hit (then the shell cracks). Hits for only 1, but has a huge HP pool.",
	"Harpy": "Back row. Doesn't attack: screeches insults at a Gnome or Elven Archer, who then takes double damage for the rest of the fight and the next %d." % Units.WEAKENED_FIGHTS,
	"Bulbous Kondor": "Big, bulbous tank. Doesn't attack: it throws Goblins at you, and every %d rounds bites your priciest troop (or you) for %d." % [Units.KONDOR["bite_cooldown"], Units.KONDOR["bite"]],
}

var game              # the main scene, for your upgrades
var font := ThemeDB.fallback_font
var bold := SystemFont.new()


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	bold.font_weight = 700
	hide()


func open() -> void:
	show()
	queue_redraw()


func book_rect() -> Rect2:
	return Rect2((size - BOOK_SIZE) / 2, BOOK_SIZE)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var close_box := Rect2(book_rect().end.x - 44, book_rect().position.y + 8, 36, 36)
		if not book_rect().has_point(event.position) or close_box.has_point(event.position):
			hide()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		hide()


# ---------- Drawing ----------

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.6))
	var book := book_rect()
	# Leather cover, two parchment pages and a shadow down the spine
	var cover := StyleBoxFlat.new()
	cover.bg_color = Color("#5d4037")
	cover.set_corner_radius_all(14)
	draw_style_box(cover, book)
	var page_w := (book.size.x - 60) / 2
	var left := Rect2(book.position + Vector2(24, 20), Vector2(page_w, book.size.y - 40))
	var right := Rect2(book.position + Vector2(36 + page_w, 20), Vector2(page_w, book.size.y - 40))
	for page in [left, right]:
		draw_rect(page, Color("#f5ecd7"))
	draw_rect(Rect2(left.end.x - 8, left.position.y, 20, left.size.y), Color(0, 0, 0, 0.12))
	# Close button
	var close := Vector2(book.end.x - 26, book.position.y + 26)
	draw_circle(close, 15, Color("#3e2723"))
	draw_line(close + Vector2(-6, -6), close + Vector2(6, 6), Color("#f5ecd7"), 3)
	draw_line(close + Vector2(6, -6), close + Vector2(-6, 6), Color("#f5ecd7"), 3)

	draw_page(left, "Your Troops", Units.PLAYER_UNITS, true)
	draw_page(right, "The Goblin King's Troops", Units.ENEMY_UNITS, false)


func draw_page(page: Rect2, title: String, unit_types: Array, yours: bool) -> void:
	draw_string(bold, page.position + Vector2(24, 42), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, INK)
	draw_line(page.position + Vector2(24, 54), page.position + Vector2(page.size.x - 24, 54), FADED_INK, 1)
	var y := page.position.y + 70
	for unit_type in unit_types:
		var stats: Dictionary = game.upgraded(unit_type) if yours and game else unit_type
		draw_entry(Vector2(page.position.x + 20, y), page.size.x - 40, stats)
		y += ENTRY_HEIGHT
	if yours and game:
		draw_upgrades(Vector2(page.position.x + 24, page.end.y - 30))


func draw_entry(pos: Vector2, width: float, unit_type: Dictionary) -> void:
	# The picture in a little frame
	var frame := Rect2(pos, Vector2(96, 96))
	draw_rect(frame, Color("#e8dcc0"))
	draw_rect(frame, FADED_INK, false, 2.0)
	UnitArt.draw(self, unit_type["name"], frame.get_center() - Vector2(0, 2), 74)
	var x := pos.x + 114
	draw_string(bold, Vector2(x, pos.y + 24), unit_type["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 21, INK)
	# Where it stands, next to the name
	var rows := " or ".join(PackedStringArray(unit_type["rows"])) + " row"
	var name_width := bold.get_string_size(unit_type["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
	var where := "· " + rows
	if unit_type.get("from_boss", 1) > 1:
		where += "  · from boss %d" % unit_type["from_boss"]
	draw_string(font, Vector2(x + name_width + 12, pos.y + 24), where, HORIZONTAL_ALIGNMENT_LEFT,
			-1, 15, ROW_COLOUR)
	# Stats, each in its own colour
	var cooldown: int = unit_type["cooldown"]
	var speed := "acts every round" if cooldown == 1 else "acts every %d rounds" % cooldown
	var parts := [["Cost %d" % unit_type["cost"], COST_COLOUR], ["ATK %d" % unit_type["attack"], ATTACK_COLOUR],
		["HP %d" % unit_type["hp"], HP_COLOUR], [speed, SPEED_COLOUR]]
	var sx := x
	for part in parts:
		draw_string(bold, Vector2(sx, pos.y + 50), part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, part[1])
		sx += bold.get_string_size(part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 16
	draw_multiline_string(font, Vector2(x, pos.y + 76), descriptions.get(unit_type["name"], ""),
			HORIZONTAL_ALIGNMENT_LEFT, width - 114, 15, 5, INK)
	draw_line(Vector2(pos.x, pos.y + ENTRY_HEIGHT - 14), Vector2(pos.x + width, pos.y + ENTRY_HEIGHT - 14),
			Color(FADED_INK, 0.3), 1)


func draw_upgrades(pos: Vector2) -> void:
	var active := PackedStringArray()
	for item in Shop.SHOP_ITEMS:
		if game.upgrades.get(item["key"], 0):
			active.append(item["name"])
	var text := "Your upgrades: " + (", ".join(active) if not active.is_empty() else "none yet")
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, FADED_INK)


static func draw_book_icon(ci: CanvasItem, c: Vector2) -> void:
	# A tiny closed book, for the button that opens the compendium.
	ci.draw_rect(Rect2(c + Vector2(-10, -12), Vector2(20, 24)), Color("#8d6e63"))
	ci.draw_rect(Rect2(c + Vector2(-10, -12), Vector2(4, 24)), Color("#5d4037"))
	ci.draw_rect(Rect2(c + Vector2(-4, -6), Vector2(11, 3)), Color("#ffd54f"))
	ci.draw_rect(Rect2(c + Vector2(9, -11), Vector2(2, 22)), Color("#f5ecd7"))
