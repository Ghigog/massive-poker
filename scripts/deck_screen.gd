class_name DeckScreen
extends Control
## The deck screen (D1, Godot only): once per run, after choosing your hero, you pick
## at least TroopDeck.DECK_MIN of the 30 cards in your collection (troops and effect cards).
## Click a card to take it in or out; Done works once DECK_MIN or more are in. Starts with the
## default deck, so you can just press Done. Built in code (no scene).

signal done(cards: Array)

const CARD_SIZE := Vector2(176, 104)
const COLUMNS := 6    # cards a row; small sections share a row
const GAP := 6

var collection := []   # every card you could take
var chosen := []       # the cards in your deck now
var buttons := {}      # card name -> its Button
var counter: Label
var done_button: Button


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	hide()


func open(cards: Array, starting: Array) -> void:
	collection = TroopDeck.display_order(cards)  # each troop with its variants
	chosen = starting.duplicate()
	for child in get_children():
		remove_child(child)
		child.queue_free()
	buttons = {}
	build()
	show()
	update()


func build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#2b2f36")
	style.set_corner_radius_all(10)
	style.set_content_margin_all(16)
	style.set_border_width_all(2)
	style.border_color = Color("#ffca28")
	panel.add_theme_stylebox_override("panel", style)
	centre.add_child(panel)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	panel.add_child(page)
	var title := Label.new()
	title.text = "Build your deck: pick at least %d of your %d cards" % [TroopDeck.DECK_MIN, collection.size()]
	title.add_theme_font_size_override("font_size", 22)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(title)
	var help := Label.new()
	help.text = "Click a card to take it in or out. Each card can be played once per boss (troops summon a unit, effects do their trick)."
	help.add_theme_font_size_override("font_size", 13)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(help)
	# Two blocks (#7): troops, then effect cards, under their own titles with a line between.
	# Inside, one box per section (melee, ranged, tanks, support): a coloured header over its
	# cards. Small sections sit side by side.
	var troop_sections := TroopDeck.SECTIONS.filter(func(s): return s != "effect")
	add_block(page, "Troops", troop_sections)
	page.add_child(HSeparator.new())
	add_block(page, "Effects", ["effect"])
	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 16)
	page.add_child(bottom)
	counter = Label.new()
	counter.add_theme_font_size_override("font_size", 18)
	bottom.add_child(counter)
	done_button = Button.new()
	done_button.text = "Done"
	done_button.custom_minimum_size = Vector2(140, 40)
	done_button.focus_mode = Control.FOCUS_NONE
	done_button.pressed.connect(finish)
	bottom.add_child(done_button)


func add_block(page: VBoxContainer, title: String, sections: Array) -> void:
	var cards := collection.filter(func(c): return TroopDeck.section(c) in sections)
	var heading := Label.new()
	heading.text = "%s (%d)" % [title, cards.size()]
	heading.add_theme_font_size_override("font_size", 20)
	page.add_child(heading)
	var flow := HFlowContainer.new()
	flow.custom_minimum_size.x = COLUMNS * CARD_SIZE.x + (COLUMNS - 1) * GAP
	flow.add_theme_constant_override("h_separation", GAP)
	flow.add_theme_constant_override("v_separation", 4)
	page.add_child(flow)
	for section in sections:
		var in_section := cards.filter(func(c): return TroopDeck.section(c) == section)
		if not in_section.is_empty():
			flow.add_child(make_section(section, in_section, sections.size() > 1))


func make_section(section: String, cards: Array, with_header := true) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	var header := Label.new()
	header.text = "%s (%d)" % [TroopDeck.SECTION_TITLES[section], cards.size()]
	header.add_theme_font_size_override("font_size", 16)
	header.add_theme_color_override("font_color", TroopDeck.SECTION_COLOURS[section])
	header.visible = with_header  # the Effects block has its own title
	box.add_child(header)
	var grid := GridContainer.new()
	grid.columns = min(COLUMNS, cards.size())
	grid.add_theme_constant_override("h_separation", GAP)
	grid.add_theme_constant_override("v_separation", GAP)
	box.add_child(grid)
	for card in cards:
		grid.add_child(make_card(card))
	return box


func make_card(card: Dictionary) -> Button:
	var button := Button.new()
	button.custom_minimum_size = CARD_SIZE
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(func(): toggle(card))
	button.tooltip_text = card_text(card, true)
	var picture := Control.new()
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.position = Vector2(6, 6)
	picture.custom_minimum_size = Vector2(52, 52)
	picture.draw.connect(func():
		if TroopDeck.is_troop(card):
			UnitArt.draw(picture, card["name"], Vector2(26, 26), 48)
		else:
			UnitArt.draw_effect(picture, card["key"], Vector2(26, 26), 44))
	button.add_child(picture)
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = Vector2(62, 6)
	label.size = Vector2(CARD_SIZE.x - 68, CARD_SIZE.y - 12)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 12)
	label.max_lines_visible = 5  # long effects: the tooltip has the whole text
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.text = card_text(card, false)
	button.clip_contents = true
	button.add_child(label)
	buttons[card["name"]] = button
	return button


static func card_text(card: Dictionary, long: bool) -> String:
	# Name, mana cost and what it does (troops: attack and HP)
	var text := "%s\n%d mana\n" % [card["name"], card["cost"]]
	if TroopDeck.is_troop(card):
		text += "ATK %d  HP %d" % [card["attack"], card["hp"]]
		if long:
			text += "\n" + Compendium.describe(card["name"])
	else:
		text += card["description"]
	return text


func toggle(card: Dictionary) -> void:
	if card in chosen:
		chosen.erase(card)
	else:
		chosen.append(card)
	update()


func update() -> void:
	for card in collection:
		var button: Button = buttons[card["name"]]
		var taken: bool = card in chosen
		button.modulate = Color.WHITE if taken else Color(1, 1, 1, 0.4)
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#37474f") if taken else Color("#263238")
		style.set_corner_radius_all(6)
		style.set_border_width_all(3 if taken else 1)
		style.border_color = TroopDeck.SECTION_COLOURS[TroopDeck.section(card)]
		for state in ["normal", "hover", "pressed"]:
			button.add_theme_stylebox_override(state, style)
	counter.text = "%d cards in your deck (at least %d)" % [chosen.size(), TroopDeck.DECK_MIN]
	done_button.disabled = chosen.size() < TroopDeck.DECK_MIN


func finish() -> void:
	if chosen.size() < TroopDeck.DECK_MIN:
		return
	hide()
	# In the screen's order (grouped by troop, effects last)
	done.emit(collection.filter(func(c): return c in chosen))
