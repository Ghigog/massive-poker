class_name Compendium
extends Control
## The compendium: a book with every unit, its stats and what it does.
## Your hero's troops on the left page, the boss's on the right. Your stats include
## your shop upgrades. Opened with the book button in the top left corner.
## Click outside the book, the X, or press Escape to close it.
## Units you haven't met yet (not in your deck, never seen on the boss's side) stay hidden.
## describe() and unit_tooltip() also give the hover text for the buy buttons and the field.

const BOOK_SIZE := Vector2(1140, 1000)
const ENTRY_HEIGHT := 200  # picture, name, stats, the ABILITY box, the flavour line
const INK := Color("#3e2723")
const FADED_INK := Color("#6d4c41")
# Stat colours, the same in every entry
const COST_COLOUR := Color("#b8860b")
const ATTACK_COLOUR := Color("#c62828")
const HP_COLOUR := Color("#2e7d32")
const SPEED_COLOUR := Color("#1565c0")
const ROW_COLOUR := Color("#5d4037")
const FAMILIES_PER_PAGE := 1   # each troop with its three variants: 4 entries a page

var game              # the main scene, for your upgrades
var spread := 0       # which spread is open: FAMILIES_PER_PAGE troops a page (tab at the bottom)
var font := ThemeDB.fallback_font
var bold := SystemFont.new()
var italic := FontVariation.new()  # the flavour text (part B #9): the font, slanted


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	bold.font_weight = 700
	italic.base_font = font
	italic.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.22, 1), Vector2.ZERO)
	hide()


# ---------- Unit texts (also used for tooltips) ----------

# Part B #9: every unit has two texts, kept apart on screen: its ABILITY (what it does, with
# that card's numbers, in a labelled box) and its flavour (a joke, in grey italics).

const FLAVOUR := {
	"Gnome": "Cheap and cheerful. Short, but there are lots of them.",
	"Elven Archer": "Elegant, aloof, and never misses a chance to say so.",
	"Phoenix": "A bird made of fire and bad decisions. It keeps coming back.",
	"Turtle": "A monocled gentleman tank. Terribly polite, terribly sturdy.",
	"Mini Battle Frog": "A tiny frog in a tiny helmet, ready for war.",
	"Piranha Plant": "Snaps at anything that comes near its flower pot. Sturdy, for a plant.",
	"Giant Mechanical Bear": "Clanking, steaming, enormous. Nobody knows who winds it up.",
	"Inebriated Goblin": "Brave, mostly because it can't see straight. Hic.",
	"Mr Skelly": "A gentleman skeleton with a top hat and a very large wheel.",
	"Bulbous Kondor": "Big, bulbous and always hungry. Goblins are not safe either.",
	"Harpy": "Has an opinion about everyone, especially Gnomes.",
	"Swarm of Bees": "Angry, buzzing and cheap. Do not poke.",
	"Helicopter": "Whirrs and shoots. Where did the goblins even get this?",
	"Headless Horseman": "Charges in with a joust, head tucked under his arm.",
	"Protective Wall": "Bricks. Stacked. Very effective.",
}


static func card_of(unit_name: String) -> Dictionary:
	# The unit type (troop card) with this name, or the Protective Wall
	if unit_name == Units.PROTECTIVE_WALL["name"]:
		return Units.PROTECTIVE_WALL
	for hero in Units.HEROES.values():
		for t in hero["units"]:
			if t["name"] == unit_name:
				return t
	return {}


static func flavour(card: Dictionary) -> String:
	# The joke (grey italics). A variant: the same troop in other colours.
	if card.has("base"):
		return "A %s in other colours: %s." % [card["base"], variant_difference(card)]
	return FLAVOUR.get(card.get("name", ""), "")


static func ability(card: Dictionary) -> String:
	# What the unit does, with this card's numbers (the ABILITY box).
	var family: String = card.get("base", card.get("name", ""))
	var text := ""
	match family:
		"Elven Archer":
			text = "Back row. Double damage against the Bulbous Kondor."
		"Phoenix":
			text = "Front row: attacks every fight (ATK %d). Back row: breathes fire every %d fights instead: %d damage to every enemy troop, Taunt or not. When it falls: %d%% chance to rise again with half its HP. Double damage against Mr Skelly." % [
					card["attack"], Units.FIRE_COOLDOWN, card.get("fire", 0), Units.REBIRTH_CHANCE]
		"Turtle":
			text = "Its shell blocks the first wheel hit, then cracks."
		"Mini Battle Frog":
			text = "Every %d of its turns it cures all poison on its side, hero included, and still attacks." % Units.CURE_EVERY
		"Inebriated Goblin":
			text = "%d%% chance to miss. Drinking: +%d%% damage, %d%% misses for a fight. A Kondor may throw it at the enemy hero for %dx its ATK." % [
					Units.DRUNK_MISS, Units.DRINK_BONUS, Units.DRINK_MISS, Units.THROW_MULTIPLIER]
		"Mr Skelly":
			text = "Back row. Its wheel hits up to %d front-row troops for %d each. With a Kondor on its side, the wheel rolls into the back row for %d%%." % [
					Units.WHEEL_TARGETS, card["attack"], Units.WHEEL_COMBO]
		"Bulbous Kondor":
			text = "No attack. Every %d fights it throws one of its Goblins at the enemy hero; every %d of its turns it bites the priciest enemy troop (or the hero) for %d." % [
					card["cooldown"], card.get("bite_cooldown", 0), card.get("bite", 0)]
		"Harpy":
			text = "Insults every enemy Gnome and Elven Archer: double damage taken this fight and the next %d. Then pecks one for %d." % [
					Units.WEAKENED_FIGHTS, card["attack"]]
		"Swarm of Bees":
			text = "Every hit adds 1 poison, to troops and heroes alike. It wears off %d ticks after the last sting." % Units.POISON_TURNS
		"Protective Wall":
			text = "From the Protective Wall card. Doesn't attack. Crumbles after the fight."
		_:
			text = "%s, %s row. No special ability." % [card.get("role", "melee").capitalize(),
					" or ".join(PackedStringArray(card.get("rows", ["front"])))]
	if card.get("taunt", false):
		text = "TAUNT: enemies must attack it first. " + text
	return text


static func describe(unit_name: String) -> String:
	# Plain text for tooltips: the ability, then the flavour.
	var card := card_of(unit_name)
	if card.is_empty():
		return ""
	return "ABILITY: %s\n%s" % [ability(card), flavour(card)]


static func short_text(card: Dictionary) -> String:
	# One or two short lines for a hand card (the tooltip has the whole text)
	if not TroopDeck.is_troop(card):
		return card["description"]
	var tricks := {
		"rebirth": "Back row: fire on all foes. May rise again.",
		"drunk": "May miss (hic!).",
		"wheel": "Wheel hits up to 3 front-row troops.",
		"support": "Throws Goblins. Bites every %d rounds." % card.get("bite_cooldown", 0),
		"shell": "Shell blocks one wheel hit.",
		"insult": "Insults Gnomes and Archers.",
		"poison": "Every hit poisons.",
		"cure": "Cures its side's poison.",
	}
	var parts := PackedStringArray()
	if card.get("taunt", false):
		parts.append("Taunt.")
	if tricks.has(card.get("ability", "")):
		parts.append(tricks[card["ability"]])
	if card.has("prefers"):
		parts.append("x2 vs %s." % card["prefers"])
	if parts.is_empty():
		parts.append("%s, %s row." % [card.get("role", "melee").capitalize(), " or ".join(PackedStringArray(card["rows"]))])
	return " ".join(parts)


static func has_taunt(unit_name: String) -> bool:
	if unit_name == Units.PROTECTIVE_WALL["name"]:
		return true
	for hero in Units.HEROES.values():
		for t in hero["units"]:
			if t["name"] == unit_name:
				return t.get("taunt", false)
	return false


static func variant_difference(variant: Dictionary) -> String:
	# "more attack, less HP": how a variant differs from its base troop
	var base: Dictionary = {}
	for hero in Units.HEROES.values():
		for t in hero["units"]:
			if t["name"] == variant["base"]:
				base = t
	var parts := PackedStringArray()
	for stat in [["attack", "attack"], ["hp", "HP"], ["bite", "bite"]]:
		if variant.get(stat[0], 0) > base.get(stat[0], 0):
			parts.append("more " + stat[1])
		elif variant.get(stat[0], 0) < base.get(stat[0], 0):
			parts.append("less " + stat[1])
	return ", ".join(parts)


static func speed_text(cooldown: int) -> String:
	return "acts every round" if cooldown == 1 else "acts every %d rounds" % cooldown


static func unit_tooltip(unit_type: Dictionary, hp_now := -1) -> String:
	# The hover text for a unit: name, role and row, stats, what it does.
	var hp := "HP %d" % unit_type["hp"] if hp_now < 0 else "HP %d/%d" % [hp_now, unit_type["hp"]]
	return "%s  (%s, %s row)\nCost %d  ·  ATK %d  ·  %s  ·  %s\n%s" % [unit_type["name"],
			unit_type.get("role", "melee"), " or ".join(PackedStringArray(unit_type["rows"])),
			unit_type["cost"], unit_type["attack"], hp, speed_text(unit_type["cooldown"]),
			wrap_text(describe(unit_type["name"]), 60)]


static func wrap_text(text: String, width: int) -> String:
	# Tooltips don't wrap on their own: break the text into lines of about `width` letters.
	var lines := PackedStringArray()
	var line := ""
	for word in text.split(" "):
		if line.length() + word.length() > width and line != "":
			lines.append(line)
			line = word
		else:
			line = word if line == "" else line + " " + word
	lines.append(line)
	return "\n".join(lines)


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
		elif tab_rect().has_point(event.position):  # flip to the next spread
			spread = (spread + 1) % spread_count()
			queue_redraw()


func spread_count() -> int:
	var most := 0
	for hero in Units.HEROES.values():
		most = max(most, TroopDeck.families(hero["units"]).size())
	return ceili(most / float(FAMILIES_PER_PAGE))


static func page_units(unit_types: Array, page: int) -> Array:
	# The troops on spread `page`, each followed by its variants
	var result := []
	var groups := TroopDeck.families(unit_types)
	for i in range(page * FAMILIES_PER_PAGE, min(groups.size(), (page + 1) * FAMILIES_PER_PAGE)):
		result += groups[i]
	return result


func tab_rect() -> Rect2:
	# The page-flip tab at the bottom middle of the book
	return Rect2(book_rect().get_center().x - 90, book_rect().end.y - 34, 180, 30)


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

	var hero_key: String = game.hero_key if game else "pietr"
	var boss: String = Units.title(Units.HEROES[Units.OTHER_HERO[hero_key]]["name"])
	var what := "Troops (%d/%d)" % [spread + 1, spread_count()]
	var yours := page_units(Units.HEROES[hero_key]["units"], spread)
	var theirs := page_units(Units.HEROES[Units.OTHER_HERO[hero_key]]["units"], spread)
	draw_page(left, "Your " + what, yours, true)
	draw_page(right, "%s's %s" % [boss, what], theirs, false)
	# The page-flip tab
	var tab := tab_rect()
	draw_rect(tab, Color("#3e2723"))
	draw_string(bold, tab.position + Vector2(0, 21), "Next page  >>" if spread + 1 < spread_count() else "<<  First page",
			HORIZONTAL_ALIGNMENT_CENTER, tab.size.x, 16, Color("#f5ecd7"))


func draw_page(page: Rect2, title: String, unit_types: Array, yours: bool) -> void:
	draw_string(bold, page.position + Vector2(24, 42), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, INK)
	draw_line(page.position + Vector2(24, 54), page.position + Vector2(page.size.x - 24, 54), FADED_INK, 1)
	var y := page.position.y + 70
	for unit_type in unit_types:
		var stats: Dictionary = game.upgraded(unit_type) if yours and game else unit_type
		draw_entry(Vector2(page.position.x + 20, y), page.size.x - 40, stats, yours)
		y += ENTRY_HEIGHT
	if yours and game:
		draw_upgrades(Vector2(page.position.x + 24, page.end.y - 30))


func draw_entry(pos: Vector2, width: float, unit_type: Dictionary, yours: bool) -> void:
	# The picture in a little frame
	var frame := Rect2(pos, Vector2(88, 88))
	draw_rect(frame, Color("#e8dcc0"))
	draw_rect(frame, TroopDeck.SECTION_COLOURS[TroopDeck.section(unit_type)].darkened(0.2), false, 3.0)
	var x := pos.x + 104
	if game and not unit_type["name"] in game.discovered:  # no spoilers
		draw_string(bold, frame.get_center() + Vector2(-10, 14), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, FADED_INK)
		draw_string(bold, Vector2(x, pos.y + 24), "???", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, FADED_INK)
		draw_string(font, Vector2(x, pos.y + 50), "Not discovered yet.", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, FADED_INK)
		draw_line(Vector2(pos.x, pos.y + ENTRY_HEIGHT - 8), Vector2(pos.x + width, pos.y + ENTRY_HEIGHT - 8),
				Color(FADED_INK, 0.3), 1)
		return
	UnitArt.draw(self, unit_type["name"], frame.get_center() - Vector2(0, 2), 68)
	if unit_type.get("tier", 0) >= 3:  # the unlockable variants: a blue shine (part B #2)
		draw_string_outline(bold, Vector2(x, pos.y + 24), unit_type["name"], HORIZONTAL_ALIGNMENT_LEFT,
				-1, 21, 5, Color(0.3, 0.65, 1.0, 0.45))
	draw_string(bold, Vector2(x, pos.y + 24), unit_type["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 21,
			Color("#1565c0") if unit_type.get("tier", 0) >= 3 else INK)
	# Its role and where it stands, next to the name
	var rows := " or ".join(PackedStringArray(unit_type["rows"])) + " row"
	var name_width := bold.get_string_size(unit_type["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
	var where := "· %s · %s" % [unit_type.get("role", "melee"), rows]
	var joke := flavour(unit_type)
	if yours and game and not game.your_cards.is_empty():
		joke += "  In your deck." if unit_type["name"] in game.your_cards.map(func(c): return c["name"]) \
				else "  Not in your deck."
	draw_string(font, Vector2(x + name_width + 12, pos.y + 24), where, HORIZONTAL_ALIGNMENT_LEFT,
			-1, 15, ROW_COLOUR)
	# Stats, each in its own colour
	var speed := speed_text(unit_type["cooldown"])
	var parts := [["Cost %d" % unit_type["cost"], COST_COLOUR], ["ATK %d" % unit_type["attack"], ATTACK_COLOUR],
		["HP %d" % unit_type["hp"], HP_COLOUR], [speed, SPEED_COLOUR]]
	var sx := x
	for part in parts:
		draw_string(bold, Vector2(sx, pos.y + 46), part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, part[1])
		sx += bold.get_string_size(part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 16
	# The ABILITY box: what it does, with the numbers (part B #9)
	var box := Rect2(Vector2(x, pos.y + 56), Vector2(width - 104, 86))
	draw_rect(box, Color("#e9dcbc"))
	draw_rect(box, Color("#a1887f"), false, 1.5)
	draw_string(bold, box.position + Vector2(8, 16), "ABILITY", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#6a1b9a"))
	draw_multiline_string(font, box.position + Vector2(8, 34), ability(unit_type),
			HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 16, 14, 4, INK)
	# The flavour: a joke, in grey italics
	draw_multiline_string(italic, Vector2(x, pos.y + 162), joke, HORIZONTAL_ALIGNMENT_LEFT,
			width - 104, 14, 2, Color("#8d8073"))
	draw_line(Vector2(pos.x, pos.y + ENTRY_HEIGHT - 8), Vector2(pos.x + width, pos.y + ENTRY_HEIGHT - 8),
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
