class_name HandCard
extends Button
## A card in your hand (Godot only): it looks like a card. Name at the top, the picture in
## the middle (UnitArt: Paolo's PNG once there is one, else the placeholder drawing),
## ATK / HP / mana cost underneath, then a short line about what it does. The border
## colour is the card's type (TroopDeck.SECTION_COLOURS). main.gd decides whether it can
## be played and what a click does.

const SIZE := Vector2(150, 146)
const PICTURE_H := 60

var card: Dictionary
var stats: Dictionary  # the card with your shop upgrades (what the troop will have)


func _init(hand_card: Dictionary, upgraded: Dictionary) -> void:
	card = hand_card
	stats = upgraded
	custom_minimum_size = SIZE
	focus_mode = Control.FOCUS_NONE
	clip_contents = true
	tooltip_text = Compendium.unit_tooltip(stats) if TroopDeck.is_troop(card) else \
			"%s (%d mana)\n%s" % [card["name"], card["cost"], card["description"]]
	var colour: Color = TroopDeck.SECTION_COLOURS[TroopDeck.section(card)]
	var looks := {"normal": Color("#263238"), "hover": Color("#37474f"), "pressed": Color("#1c262b"),
		"disabled": Color("#1c262b")}
	for state in looks:
		var box := StyleBoxFlat.new()
		box.bg_color = looks[state]
		box.set_corner_radius_all(8)
		box.set_border_width_all(3)
		box.border_color = colour if state != "disabled" else colour.darkened(0.5)
		add_theme_stylebox_override(state, box)
	build()


func build() -> void:
	var face := VBoxContainer.new()
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.position = Vector2(5, 4)
	face.size = SIZE - Vector2(10, 8)
	face.add_theme_constant_override("separation", 1)
	add_child(face)
	var title := label(face, card["name"], 13)
	title.custom_minimum_size.y = 17
	DeckScreen.shine(title, card)  # unlockable variants: blue shine (part B #2)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	# The picture, in a little frame: a placeholder until Paolo's art arrives
	var picture := Control.new()
	picture.custom_minimum_size = Vector2(0, PICTURE_H)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.draw.connect(func():
		var frame := Rect2(Vector2(14, 0), Vector2(picture.size.x - 28, PICTURE_H))
		picture.draw_rect(frame, Color(1, 1, 1, 0.06))
		var middle := frame.get_center()
		if TroopDeck.is_troop(card):
			UnitArt.draw(picture, card["name"], middle, 52)
		else:
			UnitArt.draw_effect(picture, card["key"], middle, 46))
	face.add_child(picture)
	var row := Control.new()
	row.custom_minimum_size = Vector2(0, 16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.draw.connect(func():
		var list := []
		if TroopDeck.is_troop(card):
			list = [["sword", str(stats["attack"] if stats.get("ability") != "support" else stats.get("bite", 0)),
					UnitArt.ATTACK_COLOUR], ["heart", str(stats["hp"]), UnitArt.HP_COLOUR]]
		list.append(["crystal", str(card["cost"]), UnitArt.MANA_COLOUR])
		UnitArt.stat_row(row, ThemeDB.fallback_font, Vector2(row.size.x / 2, 8), 13, list))
	face.add_child(row)
	var text := label(face, Compendium.short_text(card), 11)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.max_lines_visible = 3
	text.add_theme_constant_override("line_spacing", -4)
	text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text.add_theme_color_override("font_color", Color("#cfd8dc"))


func label(parent: Control, text: String, font_size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	parent.add_child(l)
	return l
