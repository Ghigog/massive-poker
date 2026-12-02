extends Control
## The game window. Port of prototype/gui.py.
## The rules live in rules.gd, the betting in poker_game.gd, units in units.gd.
## This script only builds the UI (in code, no scene editing needed) and reacts to clicks.
##
## Each poker game goes through phases:
##   "betting" -> "build" (pick your scoring cards) -> "buy" (units) -> "fighting"
## plus "shop" between bosses and "over" at the end.

const CARD_BG := Color.WHITE
const HIGHLIGHT_BG := Color.GOLD
const GLOW_COLOURS := [Color("#ff8f00"), Color("#ffa000"), Color("#ffb300"), Color("#ffca28"),
	Color("#ffd54f"), Color("#ffca28"), Color("#ffb300"), Color("#ffa000")]
const GLOW_SPEED := 0.24       # seconds between glow colour changes
const WINDOW_BG := Color("#2b2f36")
const BUTTON_BG := Color("#3d434c")
const TABLE_GREEN := Color("#2e7d32")
const EMPTY_SLOT := Color("#1b5e20")
const NO_BORDER := Color(0, 0, 0, 0)
const TURN_DELAY := 0.8        # seconds between two units' turns (divided by the speed)
const FIGHT_SPEEDS := [1, 2, 5]

# ---------- Game state ----------
var boss_level := 1
var chips := {}
var essence := 0
var player_hp := 0
var enemy_hp := 0
var points := 0
var enemy_points := 0
var army := []
var enemy_army := []
var game_number := 0
var upgrades := {}
var dealer := "enemy"
var fight_token := 0   # changes on New game, so an unfinished fight stops
var fight_count := 0   # who strikes first alternates with every fight
var hand: PokerGame
var phase := "betting"
var selected := []     # the cards you clicked to build your hand
var best_cards := []   # the cards that make your best hand right now
var speed := 1
var turn_queue := []
var glow_time := 0.0

# ---------- UI nodes ----------
var status_label: Label
var upgrades_label: Label
var enemy_bar: HpBar
var player_bar: HpBar
var enemy_info: Label
var player_info: Label
var enemy_slots := []
var board_slots := []
var player_slots := []
var field: BattleField
var hand_label: Label
var fold_button: Button
var call_button: Button
var raise_button: Button
var confirm_button: Button
var fight_button: Button
var unit_buttons := []
var log_box: RichTextLabel
var log_styles := []
var overlay: ColorRect
var popup_box: VBoxContainer


func _ready() -> void:
	build_layout()
	build_overlay()
	setup_log_styles()
	new_game()


func _process(delta: float) -> void:
	# The best cards' borders slowly "breathe" through the gold colours
	glow_time += delta
	var colour: Color = GLOW_COLOURS[int(glow_time / GLOW_SPEED) % GLOW_COLOURS.size()]
	for slot in enemy_slots + board_slots + player_slots:
		if slot["glow"]:
			slot["style"].border_color = colour


# ---------- Layout (built once) ----------

func build_layout() -> void:
	var background := ColorRect.new()
	background.color = WINDOW_BG
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 4)
	margin.add_child(page)

	status_label = make_label(page, 17, true)
	upgrades_label = make_label(page, 13)
	upgrades_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	# Enemy: name, HP bar, chips and points, hidden cards
	var enemy_row := make_row(page)
	var enemy_name := make_label(enemy_row, 16, true, "Goblin King")
	enemy_name.custom_minimum_size.x = 120
	enemy_bar = HpBar.new()
	enemy_row.add_child(enemy_bar)
	enemy_info = make_label(enemy_row, 14)
	enemy_info.custom_minimum_size.x = 220
	for i in 2:
		enemy_slots.append(make_slot(enemy_row))

	# The table: 5 shared cards on green felt
	var table := PanelContainer.new()
	table.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var felt := StyleBoxFlat.new()
	felt.bg_color = TABLE_GREEN
	felt.set_content_margin_all(8)
	felt.set_corner_radius_all(6)
	table.add_theme_stylebox_override("panel", felt)
	page.add_child(table)
	var board_row := HBoxContainer.new()
	table.add_child(board_row)
	for i in 5:
		board_slots.append(make_slot(board_row))

	# The field of play
	field = BattleField.new()
	field.game = self
	page.add_child(field)
	var enemy_help := PackedStringArray()
	for t in Units.ENEMY_UNITS:
		enemy_help.append("%s (%d): %s" % [t["name"], t["cost"], Units.SPECIALS[t["name"]]])
	var help_label := make_label(page, 12, false, "Goblin King's units:   " + "   ".join(enemy_help))
	help_label.add_theme_color_override("font_color", Color("#ce93d8"))
	help_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	# You: name, HP bar, chips and points, your 2 cards
	var player_row := make_row(page)
	var player_name := make_label(player_row, 16, true, "You")
	player_name.custom_minimum_size.x = 120
	player_bar = HpBar.new()
	player_row.add_child(player_bar)
	player_info = make_label(player_row, 14)
	player_info.custom_minimum_size.x = 340
	for i in 2:
		player_slots.append(make_slot(player_row))

	hand_label = make_label(page, 17, true)

	var actions := make_row(page)
	fold_button = make_button(actions, "Fold", func(): player_bet("fold"))
	call_button = make_button(actions, "Check", func(): player_bet("call"))
	raise_button = make_button(actions, "Bet", func(): player_bet("raise"))
	confirm_button = make_button(actions, "Confirm hand", confirm_hand)
	fight_button = make_button(actions, "Fight!", fight)

	var unit_row := make_row(page)
	for unit_type in Units.PLAYER_UNITS:
		var text := "Buy %s (%d pts)\natk %d | hp %d | every %d rnd\n%s" % [unit_type["name"],
				unit_type["cost"], unit_type["attack"], unit_type["hp"], unit_type["cooldown"],
				Units.SPECIALS[unit_type["name"]]]
		var button := make_button(unit_row, text, func(): buy(unit_type))
		button.custom_minimum_size.x = 300
		unit_buttons.append(button)

	var controls := make_row(page)
	make_button(controls, "New game", new_game)
	make_label(controls, 14, false, "   Fight speed:")
	var group := ButtonGroup.new()
	for s in FIGHT_SPEEDS:
		var button := make_button(controls, "x%d" % s, func(): speed = s)
		button.custom_minimum_size.x = 44
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = s == 1

	log_box = RichTextLabel.new()
	log_box.bbcode_enabled = true
	log_box.scroll_following = true
	log_box.selection_enabled = true
	log_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_box.custom_minimum_size = Vector2(0, 150)
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["Consolas", "Courier New", "monospace"])
	var mono_bold := SystemFont.new()
	mono_bold.font_names = mono.font_names
	mono_bold.font_weight = 700
	log_box.add_theme_font_override("normal_font", mono)
	log_box.add_theme_font_override("bold_font", mono_bold)
	log_box.add_theme_font_size_override("normal_font_size", 14)
	log_box.add_theme_font_size_override("bold_font_size", 14)
	log_box.add_theme_color_override("default_color", Color("#c9d1d9"))
	var log_bg := StyleBoxFlat.new()
	log_bg.bg_color = Color("#0d1117")
	log_bg.set_content_margin_all(6)
	log_box.add_theme_stylebox_override("normal", log_bg)
	page.add_child(log_box)


func make_row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	return row


func make_label(parent: Control, font_size: int, bold := false, text := "") -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("#e6e6e6"))
	if bold:
		label.add_theme_constant_override("outline_size", 1)
		label.add_theme_color_override("font_outline_color", Color("#e6e6e6"))
	parent.add_child(label)
	return label


func make_button(parent: Control, text: String, on_press: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(110, 32)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(on_press)
	parent.add_child(button)
	return button


func make_slot(parent: Control) -> Dictionary:
	# One card. The 9 cards are made once and only updated afterwards.
	var button := Button.new()
	button.custom_minimum_size = Vector2(58, 78)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 22)
	var style := StyleBoxFlat.new()
	style.set_border_width_all(4)
	style.set_corner_radius_all(6)
	style.border_color = NO_BORDER
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, style)
	parent.add_child(button)
	var slot := {"button": button, "style": style, "card": null, "clickable": false, "glow": false}
	button.pressed.connect(func(): click_slot(slot))
	return slot


func build_overlay() -> void:
	# A dark layer with a centred panel, used for the shop and the row choice.
	overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.6)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.hide()
	add_child(overlay)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	var panel := PanelContainer.new()
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = WINDOW_BG
	panel_style.set_border_width_all(2)
	panel_style.border_color = Color.GOLD
	panel_style.set_corner_radius_all(8)
	panel_style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)
	popup_box = VBoxContainer.new()
	popup_box.add_theme_constant_override("separation", 6)
	panel.add_child(popup_box)


func open_popup(title: String) -> void:
	for child in popup_box.get_children():
		popup_box.remove_child(child)
		child.queue_free()
	make_label(popup_box, 17, true, title)
	overlay.show()


func close_popup() -> void:
	overlay.hide()


# ---------- Shop ----------

func show_shop() -> void:
	phase = "shop"
	open_popup("Shop - you have %d essence" % essence)
	for item in Shop.SHOP_ITEMS:
		var text := "%s (%d essence)\n%s" % [item["name"], item["cost"], item["description"]]
		var button := make_button(popup_box, text, func(): buy_upgrade(item))
		button.custom_minimum_size.x = 380
		button.disabled = essence < item["cost"]
	make_button(popup_box, "Continue to next boss", leave_shop)
	refresh()


func buy_upgrade(item: Dictionary) -> void:
	var log := []
	essence = Shop.buy_upgrade(item, essence, upgrades, log)
	write_log(log)
	show_shop()  # rebuild, so the buttons match the essence left


func leave_shop() -> void:
	close_popup()
	boss_level += 1
	start_next_boss()


# ---------- Game flow ----------

func new_game() -> void:
	close_popup()
	boss_level = 1
	chips = {"you": PokerGame.STARTING_CHIPS, "enemy": Shop.boss_chips(boss_level)}
	essence = 0
	player_hp = Rules.PLAYER_HP
	enemy_hp = Shop.boss_hp(boss_level)
	points = 0
	enemy_points = Shop.enemy_starting_points(boss_level)
	army = []
	enemy_army = []
	game_number = 0
	upgrades = {}
	for item in Shop.SHOP_ITEMS:
		upgrades[item["key"]] = 0
	dealer = "enemy"  # swaps before every poker game, so you deal first
	fight_token += 1  # stops a fight that was still playing
	fight_count = 0
	field.marked = null
	log_box.clear()
	start_poker_game()


func start_poker_game() -> void:
	game_number += 1
	dealer = PokerGame.OTHER[dealer]
	selected = []
	var log := ["--- Poker game %d ---" % game_number]
	hand = PokerGame.new(chips, dealer, log)
	phase = "betting"
	enemy_turns(log)
	write_log(log)
	refresh()


func player_bet(action: String) -> void:
	var log := []
	hand.act("you", action, log)
	enemy_turns(log)
	write_log(log)
	refresh()


func enemy_turns(log: Array) -> void:
	# Let the enemy act until it's your turn or the betting is over.
	while not hand.betting_done:
		var who := hand.to_act
		if chips[who] == 0:
			hand.act(who, "call", log)  # all-in: nothing left to decide
		elif who == "enemy":
			hand.act("enemy", hand.enemy_choice(), log)
		else:
			return  # your turn: wait for a button click
	after_betting(log)


func after_betting(log: Array) -> void:
	hand.finish(log)
	enemy_scores_and_shops(log)
	if hand.folded == "you":
		Units.fold_penalty(army, log)
	elif hand.folded == "enemy":
		Units.fold_penalty(enemy_army, log)
		points += Rules.FOLD_CONSOLATION
		log.append("The Goblin King folded, so you get +%d points." % Rules.FOLD_CONSOLATION)

	if hand.folded != null:
		log.append("A fold ended the hand: no hand scoring this game.")
		phase = "buy"
	else:
		log.append("Click your cards and table cards to build a hand, then Confirm.")
		phase = "build"


func enemy_scores_and_shops(log: Array) -> void:
	# After a fold nobody scores, but the enemy can still spend points it saved
	if hand.folded == "you":
		enemy_points += Rules.FOLD_CONSOLATION
		log.append("You folded, so the Goblin King gets +%d points." % Rules.FOLD_CONSOLATION)
	if hand.folded == null:
		var cards := Rules.best_scoring_hand(hand.hole["enemy"] + hand.board)
		var scored := Rules.score_hand(cards)
		var score: int = scored[1]
		if hand.winner == "enemy":
			var bonus := hand.final_pot / 10
			score += bonus
			log.append("The Goblin King won the poker hand: +%d bonus points." % bonus)
		enemy_points += score
		log.append("The Goblin King scores a %s: +%d points." % [scored[0], score])
	enemy_points = Units.enemy_shopping(enemy_points, enemy_army, army, log)


func click_slot(slot: Dictionary) -> void:
	if slot["card"] != null and slot["clickable"]:
		toggle_card(slot["card"])


func toggle_card(card: Vector2i) -> void:
	if phase != "build":
		return
	if card in selected:
		selected.erase(card)
	elif selected.size() < 5:
		selected.append(card)
	refresh()


func confirm_hand() -> void:
	var scored := Rules.score_hand(selected)
	var score: int = scored[1]
	if hand.winner == "you":
		var bonus := hand.final_pot / 10
		score += bonus
		write_log(["You won the poker hand: +%d bonus points." % bonus])
	score = int(score * (100 + upgrades["point_bonus"]) / 100.0)
	points += score
	write_log(["You play a %s (%s): +%d points." % [scored[0], Rules.cards_text(selected), score]])
	phase = "buy"
	refresh()


func buy(unit_type: Dictionary) -> void:
	if unit_type["rows"].size() > 1:
		ask_row(unit_type)  # e.g. the Phoenix: front or back?
	else:
		buy_in_row(unit_type, unit_type["rows"][0])


func ask_row(unit_type: Dictionary) -> void:
	# Pick the row for a unit that can stand in either. Cancel skips the purchase.
	open_popup("Where should your %s stand?" % unit_type["name"])
	for row in unit_type["rows"]:
		var button := make_button(popup_box, Units.ROW_HELP[row], func():
			close_popup()
			buy_in_row(unit_type, row))
		button.custom_minimum_size.x = 420
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	make_button(popup_box, "Cancel", close_popup)


func buy_in_row(unit_type: Dictionary, row: String) -> void:
	var log := []
	points = Units.buy_unit(upgraded(unit_type), army, points, log, "You", row)
	write_log(log)
	refresh()


func upgraded(unit_type: Dictionary) -> Dictionary:
	# A copy of the unit type with your shop upgrades added (e.g. gnome_attack).
	var boosted := unit_type.duplicate()
	var prefix: String = unit_type["key"]
	boosted["attack"] += upgrades.get(prefix + "_attack", 0)
	boosted["hp"] += upgrades.get(prefix + "_hp", 0)
	if unit_type.get("ability") == "rebirth":
		boosted["rebirth"] = Units.REBIRTH_CHANCE + upgrades.get(prefix + "_rebirth", 0)
	return boosted


func fight() -> void:
	# Units take turns one at a time: your 1st, their 1st, your 2nd, their 2nd...
	var you_first := fight_count % 2 == 0  # who strikes first alternates every fight
	fight_count += 1
	turn_queue = Units.turn_order(army, enemy_army, you_first)
	phase = "fighting"
	var first := "You strike" if you_first else "The Goblin King strikes"
	write_log(["--- Fight! ---", "%s first this time." % first])
	refresh()
	play_turns(fight_token)


func play_turns(token: int) -> void:
	while true:
		if token != fight_token:
			return  # New game was clicked mid-fight
		if enemy_hp <= 0 or player_hp <= 0 or turn_queue.is_empty():
			end_fight()
			return
		var unit: Unit = turn_queue.pop_front()
		# Units that are still charging up don't make you wait
		if take_turn(unit):
			await get_tree().create_timer(TURN_DELAY / speed).timeout


func take_turn(unit: Unit) -> bool:
	# One unit's turn. Returns true if something happened worth watching.
	var mine := unit in army
	if not mine and not unit in enemy_army:
		return false  # died (or got thrown) before its turn

	# Remember where everyone stood and how healthy they were, to show the damage after
	var spots := field.compute_spots()
	var old_hp := {}
	for other in army + enemy_army:
		old_hp[other] = other.hp
	var old_player_hp := player_hp
	var old_enemy_hp := enemy_hp

	var log := []
	if mine:
		var result := Units.unit_turn(unit, army, enemy_army, enemy_hp, "the Goblin King", log)
		enemy_hp = result[0]
		essence += result[1]
	else:
		player_hp = Units.unit_turn(unit, enemy_army, army, player_hp, "you", log)[0]
	field.marked = null
	refresh()
	if log.is_empty():
		return false

	write_log(log)
	field.marked = spots[unit]
	for other in old_hp:
		if other.hp < old_hp[other]:
			field.float_damage(spots[other], old_hp[other] - other.hp, speed)
	if player_hp < old_player_hp:
		field.float_damage(BattleField.PLAYER_HERO_SPOT, old_player_hp - player_hp, speed)
	if enemy_hp < old_enemy_hp:
		field.float_damage(BattleField.ENEMY_HERO_SPOT, old_enemy_hp - enemy_hp, speed)
	return true


func end_fight() -> void:
	field.marked = null
	# The boss is beaten at 0 HP, or when it has no chips left to bet
	if enemy_hp <= 0 or chips["enemy"] == 0:
		var log := []
		if enemy_hp > 0:
			log.append("The Goblin King is out of chips!")
		boss_defeated(log)
	elif player_hp <= 0:
		finish(["You have been defeated. Game over!"])
	elif chips["you"] == 0:
		finish(["You're out of chips. Game over!"])
	else:
		start_poker_game()


func boss_defeated(log: Array) -> void:
	essence += Shop.BOSS_ESSENCE
	log.append("Boss %d defeated!" % boss_level)
	log.append("The boss drops a suspicious sack of loot.")
	log.append("You loot %d essence." % Shop.BOSS_ESSENCE)
	log.append("Visit the shop to buy questionable upgrades.")
	write_log(log)
	show_shop()


func start_next_boss() -> void:
	army.clear()
	enemy_army.clear()
	points = 0
	enemy_points = Shop.enemy_starting_points(boss_level)
	player_hp = Rules.PLAYER_HP + upgrades["max_hp"]
	enemy_hp = Shop.boss_hp(boss_level)
	chips["enemy"] = Shop.boss_chips(boss_level)  # each boss brings more chips
	write_log(["Boss %d appears with %d chips!" % [boss_level, chips["enemy"]]])
	start_poker_game()


func finish(log: Array) -> void:
	phase = "over"
	write_log(log)
	refresh()


# ---------- Drawing ----------

func refresh() -> void:
	var phase_text: String = {"betting": hand.street_name().capitalize(), "build": "Build your hand",
		"buy": "Buy units, then Fight!", "fighting": "Fight!", "shop": "Visit the Shop",
		"over": "Game over"}[phase]
	status_label.text = "Boss %d   |   Poker game %d   |   %s   |   Pot: %d" % [boss_level,
			game_number, phase_text, hand.pot]

	enemy_bar.set_hp(enemy_hp, Shop.boss_hp(boss_level))
	player_bar.set_hp(player_hp, Rules.PLAYER_HP + upgrades["max_hp"])
	enemy_info.text = "Chips: %d    Points: %d" % [chips["enemy"], enemy_points]
	player_info.text = "Chips: %d    Points: %d    Essence: %d" % [chips["you"], points, essence]

	show_cards()
	update_hand_label()
	update_buttons()
	update_upgrade_display()
	field.refresh()


func update_upgrade_display() -> void:
	var active := PackedStringArray()
	for key in upgrades:
		if upgrades[key]:
			active.append("%s: %d" % [key, upgrades[key]])
	upgrades_label.text = "Upgrades: " + (" | ".join(active) if not active.is_empty() else "none")


func show_cards() -> void:
	# Your best pick of cards (most points) gets the glowing border
	best_cards = Rules.best_scoring_hand(hand.hole["you"] + hand.board)
	# Enemy cards stay hidden unless there was a showdown
	var reveal := hand.betting_done and hand.folded == null
	for i in 2:
		set_card(enemy_slots[i], hand.hole["enemy"][i], reveal, false)
	# Table slots that haven't been dealt yet are shown empty
	for i in 5:
		set_card(board_slots[i], hand.board[i] if i < hand.board.size() else null)
	for i in 2:
		set_card(player_slots[i], hand.hole["you"][i])


func set_card(slot: Dictionary, card, face_up := true, clickable := true) -> void:
	var text := ""
	var colour := Color.BLACK
	var bg := EMPTY_SLOT
	if card != null and face_up:
		text = Rules.card_name(card)
		colour = Color("#d32f2f") if Rules.is_red(card) else Color.BLACK
		bg = HIGHLIGHT_BG if card in selected else CARD_BG
	elif card != null:
		text = "?"
		colour = Color.GRAY
		bg = CARD_BG
	slot["card"] = card
	slot["clickable"] = clickable
	var button: Button = slot["button"]
	button.text = text
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color",
			"font_focus_color"]:
		button.add_theme_color_override(state, colour)
	var style: StyleBoxFlat = slot["style"]
	style.bg_color = bg

	var glowing: bool = card != null and face_up and card in best_cards
	if not glowing:
		style.border_color = NO_BORDER
	elif not slot["glow"]:
		style.border_color = GLOW_COLOURS[0]  # _process keeps it pulsing
	slot["glow"] = glowing


func update_hand_label() -> void:
	var text := ""
	if phase == "build":
		if selected.is_empty():
			text = "Click 1 to 5 cards to build your hand"
		else:
			var scored := Rules.score_hand(selected)
			text = "%s: +%d points" % [scored[0].capitalize(), scored[1]]
	elif phase == "betting":
		var cards: Array = hand.hole["you"] + hand.board
		var best := Rules.best_hand(cards) if cards.size() >= 5 else cards
		text = "Best hand so far: %s" % Rules.hand_type(best)
	hand_label.text = text


func update_buttons() -> void:
	var your_turn := phase == "betting" and hand.to_act == "you"
	if hand.can_check("you"):
		call_button.text = "Check"
		raise_button.text = "Bet %d" % hand.bet_size()
	else:
		call_button.text = "Call %d" % hand.to_call("you")
		raise_button.text = "Raise %d" % hand.bet_size()
	fold_button.disabled = not your_turn
	call_button.disabled = not your_turn
	raise_button.disabled = not (your_turn and hand.can_raise("you"))
	confirm_button.disabled = not (phase == "build" and not selected.is_empty())
	fight_button.disabled = phase != "buy"
	for i in unit_buttons.size():
		var cost: int = Units.PLAYER_UNITS[i]["cost"]
		unit_buttons[i].disabled = not (phase == "buy" and points >= cost)


# ---------- Message log ----------

func setup_log_styles() -> void:
	# [pattern, colour, bold, background]. Later styles win where they overlap.
	var unit_names := PackedStringArray()
	for t in Units.PLAYER_UNITS:
		unit_names.append(t["name"])
	var enemy_names := PackedStringArray(["Goblin King"])
	for t in Units.ENEMY_UNITS:
		enemy_names.append(t["name"])
	var styles := [
		["^--- .* ---$", "#ffffff", true, "#30363d"],
		["\\b(" + "|".join(PackedStringArray(Rules.HAND_ORDER)) + ")\\b", "#79c0ff", true, ""],
		["(10|[2-9JQKA])[♥♦]", "#ff8a80", false, ""],
		["\\b(" + "|".join(unit_names) + ")\\b", "#56d364", false, ""],
		["\\b(" + "|".join(enemy_names) + ")\\b", "#d2a8ff", false, ""],
		["\\d+ chips|pot of \\d+|Blinds", "#e3b341", false, ""],
		["\\+\\d+ points", "#7ee787", true, ""],
		["\\d+ damage", "#ff7b72", true, ""],
		["\\(rolled [^)]*\\)", "#f2cc60", false, ""],
		["Super effective!|rises from the ashes|has fallen!|hiccups|launches the wheel!|" +
			"rolls the wheel down the Kondor's back!|did not survive|" +
			"lunges across the battlefield|Chomp!", "#ffa657", true, ""],
		["You win!|Game over!", "#000000", true, "#ffd700"],
		["\\d+ essence", "#18ffff", true, ""],
		["\\bshop\\b", "#e3b341", true, ""],
	]
	for style in styles:
		var regex := RegEx.new()
		regex.compile("(?i)" + style[0])
		log_styles.append({"regex": regex, "colour": style[1], "bold": style[2], "bg": style[3]})


func write_log(lines: Array) -> void:
	for line in lines:
		log_box.append_text(colour_line(line) + "\n")


func colour_line(line: String) -> String:
	# Gives every character the look of the last style that matched it, then
	# turns runs of same-looking characters into BBCode.
	var looks := []
	looks.resize(line.length())
	looks.fill(null)
	for style in log_styles:
		for found in style["regex"].search_all(line):
			for i in range(found.get_start(), found.get_end()):
				looks[i] = style
	var out := ""
	var start := 0
	while start < line.length():
		var end := start
		while end < line.length() and looks[end] == looks[start]:
			end += 1
		var text := line.substr(start, end - start).replace("[", "[lb]")
		var look = looks[start]
		if look != null:
			if look["bold"]:
				text = "[b]%s[/b]" % text
			text = "[color=%s]%s[/color]" % [look["colour"], text]
			if look["bg"] != "":
				text = "[bgcolor=%s]%s[/bgcolor]" % [look["bg"], text]
		out += text
		start = end
	return out
