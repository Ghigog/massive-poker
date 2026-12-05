class_name DeckScreen
extends Control
## The deck screen (D1, Godot only): once per run, after choosing your hero, you pick
## at least TroopDeck.DECK_MIN of the 30 cards in your collection (troops and effect cards).
## Click a card to take it in or out; Done works once DECK_MIN or more are in. Starts with the
## default deck, so you can just press Done. Built in code (no scene).

signal done(cards: Array)

const CARD_SIZE := Vector2(146, 88)
const COLUMNS := 8    # cards a row (two troops with their variants); small sections share a row
const GAP := 6

var collection := []   # every card you could take
var unlocked := []     # part B #2: names of the variants unlocked this run (the rest of tiers 3-4 are locked)
var chosen := []       # the cards in your deck now
var buttons := {}      # card name -> its Button
var counter: Label
var info: RichTextLabel  # part B #9: the hovered card: its ABILITY (boxed) and its flavour (grey italics)
var done_button: Button


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	hide()


func open(cards: Array, starting: Array, unlocked_names := []) -> void:
	collection = TroopDeck.display_order(cards)  # each troop with its variants
	unlocked = unlocked_names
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
	var info_panel := PanelContainer.new()
	var info_style := StyleBoxFlat.new()
	info_style.bg_color = Color("#1e272e")
	info_style.set_corner_radius_all(6)
	info_style.set_content_margin_all(8)
	info_panel.add_theme_stylebox_override("panel", info_style)
	page.add_child(info_panel)
	info = RichTextLabel.new()
	info.bbcode_enabled = true
	info.fit_content = true
	info.scroll_active = false
	info.custom_minimum_size = Vector2(0, 44)
	info.add_theme_font_size_override("normal_font_size", 13)
	info.add_theme_font_size_override("bold_font_size", 13)
	info.add_theme_font_size_override("italics_font_size", 13)
	info_panel.add_child(info)
	show_info({})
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
	button.mouse_entered.connect(func(): show_info(card))
	button.tooltip_text = card_text(card, true)
	var picture := Control.new()
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.position = Vector2(6, 6)
	picture.custom_minimum_size = Vector2(44, 44)
	picture.draw.connect(func():
		if TroopDeck.is_troop(card):
			UnitArt.draw(picture, card["name"], Vector2(22, 24), 42)
		else:
			UnitArt.draw_effect(picture, card["key"], Vector2(22, 24), 38))
	button.add_child(picture)
	var title := Label.new()  # the name: blue shine for the unlockable variants (part B #2)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.position = Vector2(52, 3)
	title.size = Vector2(CARD_SIZE.x - 55, 18)
	title.add_theme_font_size_override("font_size", 12)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.text = card["name"]
	shine(title, card)
	button.add_child(title)
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = Vector2(52, 20)
	label.size = Vector2(CARD_SIZE.x - 56, CARD_SIZE.y - 24)
	label.add_theme_constant_override("line_spacing", -3)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 12)
	label.max_lines_visible = 4  # long effects: the tooltip has the whole text
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.text = card_text(card, false).split("\n", true, 1)[1]  # without the name
	button.clip_contents = true
	button.add_child(label)
	if TroopDeck.is_locked(card, unlocked):  # part B #2: unlocked after a boss, for chips
		var lock := Label.new()
		lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lock.text = "LOCKED"
		lock.add_theme_font_size_override("font_size", 13)
		lock.add_theme_color_override("font_color", Color("#81d4fa"))
		lock.position = Vector2(CARD_SIZE.x - 60, CARD_SIZE.y - 20)
		button.add_child(lock)
		button.tooltip_text = "Locked. After each boss you may unlock one of two offered variants, for chips.\n\n" + button.tooltip_text
	buttons[card["name"]] = button
	return button


func show_info(card: Dictionary) -> void:
	# Part B #9: the ability in a labelled box (with its numbers), the flavour in grey italics
	if card.is_empty():
		info.text = "[color=#90a4ae]Hover a card to see what it does.[/color]"
		return
	if not TroopDeck.is_troop(card):
		info.text = "[b]%s[/b]  ·  %d mana\n[bgcolor=#37474f][color=#e1bee7][b] ABILITY [/b][/color][/bgcolor]  %s" % [
				card["name"], card["cost"], card["description"]]
		return
	info.text = "[b]%s[/b]  ·  %d mana  ·  ATK %d  ·  HP %d\n[bgcolor=#37474f][color=#e1bee7][b] ABILITY [/b][/color][/bgcolor]  %s\n[i][color=#9e9e9e]%s[/color][/i]" % [
			card["name"], card["cost"], card["attack"], card["hp"], Compendium.ability(card), Compendium.flavour(card)]


static func shine(label: Label, card: Dictionary) -> void:
	# The unlockable variants (tiers 3 and 4): a slight blue shine on the name (part B #2)
	if card.get("tier", 0) >= 3:
		label.add_theme_color_override("font_color", Color("#b3e5fc"))
		label.add_theme_color_override("font_outline_color", Color(0.1, 0.55, 1.0, 0.7))
		label.add_theme_constant_override("outline_size", 4)


static func shine_button(button: Button, card: Dictionary) -> void:
	if card.get("tier", 0) >= 3:
		button.add_theme_color_override("font_color", Color("#b3e5fc"))
		button.add_theme_color_override("font_outline_color", Color(0.1, 0.55, 1.0, 0.7))
		button.add_theme_constant_override("outline_size", 4)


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
	if TroopDeck.is_locked(card, unlocked):
		return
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
		if TroopDeck.is_locked(card, unlocked):
			button.modulate = Color(0.6, 0.7, 0.85, 0.35)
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
