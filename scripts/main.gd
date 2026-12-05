extends Control
## The game window and the game flow (the old prototype/gui.py lived on only here).
## The rules live in rules.gd, the betting in poker_game.gd, units in units.gd.
## This script only builds the UI (in code, no scene editing needed) and reacts to clicks.
##
## The game opens on the main menu ("menu"): pick or create a profile (profile.gd: what
## carries over between runs), then start a run. A run starts with picking your hero
## ("choose"): Pietr or the Goblin King. The other one is the boss. 6 bosses make a biome,
## the 6th is the final boss; after it the next, harder biome begins. Then the world map ("map"): pick a waypoint to reach the next boss.
## Each boss starts with "deploy": both sides get the starting pool, the boss buys its army
## and you buy troops from your whole deck, then Deal hand (only shown during deployment)
## deals the first poker game. Unspent mana carries over.
## Then each poker game goes through phases:
##   "dealing" -> "betting" -> "build" (pick your scoring cards) -> "buy" (play cards) -> "fighting"
## plus "shop" between bosses and "over" at the end.
## Cards come from your 20-card deck (troop_deck.gd, built on the deck screen): you hold a
## hand of 6, refilled every poker game, and play them with mana before a fight.
##
## Cards on screen are CardView nodes (card_view.gd). The game logic changes first, then
## present() writes the log and animates the cards to match, and only then does the game
## go on. While that happens `busy` is true and the buttons wait.
## Sounds (sfx.gd) are played right where things happen on screen.

# Card animations: slow on purpose, so every step is easy to follow.
# All of them are divided by the speed setting (x1, x2, x5), like the fight.
const DEAL_TIME := 0.5      # a card flying from the deck to its spot
const DEAL_GAP := 0.25      # between two cards leaving the deck
const FLIP_TIME := 0.35     # turning a card over
const CLEAR_TIME := 0.4     # old cards fading away before the next deal
const ENEMY_THINK := 0.6    # the Goblin King's pause before each betting action
const WINDOW_BG := Color("#2b2f36")
const TABLE_GREEN := Color("#2e7d32")
const EMPTY_SLOT := Color("#1b5e20")
const TURN_DELAY := 0.8     # seconds between two units' turns (divided by the speed)
# Button colours: how risky an action is, from safe (green) to everything (red)
const SAFE_COLOUR := Color("#2e7d32")      # check / call
const FOLD_COLOUR := Color("#546e7a")
const SIDE_PANEL_W := 140             # the panels at the sides: troop decks, pouch, boss stats
const BLOCK_BUTTON := Vector2(120, 42)
const FOLD_W := 76
const FOLD_GAP := 22
const BLOCK_W := FOLD_W + FOLD_GAP + 2 * 120 + 4  # both side blocks of your row: the same width
const HP_BAR_W := 230  # buttons in the betting and action blocks
const PANEL_BG := Color("#1e272e")
const PANEL_BORDER := Color("#455a64")
const BET_COLOURS := {"min": Color("#9e9d24"), "half pot": Color("#ef6c00"),
	"pot": Color("#d84315"), "all-in": Color("#b71c1c")}
const GO_COLOUR := Color("#1565c0")        # confirm hand, deal cards
const FIGHT_COLOUR := Color("#6a1b9a")
const BET_PILES := {"min": "small", "half pot": "medium", "pot": "large", "all-in": "large"}
const FIGHT_SPEEDS := [1, 2, 5]
const MAX_LOG_LINES := 400
# Look for Trouble (trouble.gd) is being redesigned as a risky move: hidden until then.
const TROUBLE_ENABLED := false

# The sound of a unit's turn: the first pattern found in its log lines. [pattern, sound]
const TURN_SOUNDS := [
	["throws an", "throw"], ["lunges across|Chomp!", "bite"],
	["rolls the wheel down", "wheel_combo"], ["launches the wheel", "wheel"],
	["hiccups", "miss"], ["hits (you|the Goblin King|Pietr) for", "hero_hit"],
	["shell blocks the wheel", "hit_super"], ["screeches insults", "pot_lose"],
	["Super effective!", "hit_super"], [" hits ", "hit"],
]
# ...and what came of it, played a moment later
const OUTCOME_SOUNDS := [
	["rises from the ashes", "rebirth"], ["drops \\d+ chips", "essence"], ["has fallen!", "death"],
]

# ---------- Game state ----------
var boss_level := 1
var chips := {}
var player_hp := 0
var enemy_hp := 0
var mana := 0
var enemy_mana := 0
var army := []
var enemy_army := []
var game_number := 0
var boss_first_game := 0  # C5: game_number when this boss began (for the victory screen)
var upgrades := {}
var dealer := "enemy"
var fight_token := 0   # changes on New game, so an unfinished fight stops
var fight_count := 0   # who strikes first alternates with every fight
var poison := Units.new_poison()  # the heroes' poison (Bees), until cured or the next boss
var hand: PokerGame    # null during deployment
var phase := "menu"
var selected := []     # the cards you clicked to build your hand
var best_cards := []   # the cards that make your best hand right now
var speed := 1
var fight_side := "you"    # whose group attack is next in a fight
var choosing := false       # your turn in a fight: waiting for you to pick troops, then a target
var chosen_group := []      # your troops picked to attack (all ready units of one type)
var auto_fight := false     # Auto: the AI picks your attacks for the rest of this fight
var busy := false      # true while cards animate: the buttons wait
var artefacts := []    # your Artefacts, found on the map
var pending_artefact = null  # an artefact waiting for you to click a troop
var waiting_card = null    # a card waiting for you to click one of your troops: a troop card
var preview := {}  # #4: the next fight as Auto would play it (Units.preview_fight), in the buy phase
var bought_back := false  # B1: one buy-back from the graveyard per buy phase
var graveyard_button: Button  # B1: in your troop deck panel
var drink_order := false  # B7: you told your Goblins to drink: they do when the fight starts
var drink_button: Button
var barrier_pending := false  # B5: Pietr won the pot with an Ace: click a troop to shield it
var fresh_troops := {}  # your troops played since the last fight -> their card (#3: take back or move)
                           # on a full field (heal / fortify, C1) or the Health Potion
var shop_kind := ""    # which shop is open: "hero" (the Dwarf Shop is gone, part B #4)
var hero_key := "pietr"         # the hero you play (Units.HEROES)
var boss_key := "goblin_king"   # the other one: the boss
var oasis_offer := []  # part B #4: what this oasis offers (troop upgrades, the artefact)
var oasis_taken := false  # one pick per oasis
var oasis_name := ""
var reward_offer := []  # part B #2: the locked variants offered after this boss
var deck_edit_return := Callable()  # where the deck screen goes back to mid-run (shop, oasis)
var unlocked := []     # part B #2: variants (tiers 3-4) unlocked this run, by name
var your_cards := []   # the 20 cards you picked on the deck screen (whole run)
var your_deck: TroopDeck
var boss_deck: TroopDeck
var discovered := []   # names of the units you've met this run (the compendium hides the rest)
var paused_time_scale := 0.0  # while the pause menu is open: the time scale to go back to
var profile: Profile   # the player's saved progress (null until one is picked)

var trouble_wait := 0  # poker games until Look for Trouble can be used again
var trouble_cards := []   # the 3 face-down cards while Look for Trouble is open
var trouble_views := []

# ---------- UI nodes ----------
var sfx: Sfx
var status_label: Label
var enemy_bar: HpBar
var player_bar: HpBar
var badges := {}        # "enemy chips", "enemy mana", "you chips", "you mana", "pot"
var enemy_views := []   # CardView nodes: the enemy's 2 cards
var board_views := []   # the 5 table cards
var player_views := []  # your 2 cards
var deck: Control       # the pile the cards fly out of
var troop_piles := {}  # "enemy" / "you": each side's troop deck on the board, with counters (#5, #6)
var enemy_pile: ChipPile  # the boss's bet this round: a small, medium or large pile of chips
var enemy_bet := {}       # {"street", "size", "amount"} of the boss's last bet or raise
var field: BattleField
var artefact_row: VBoxContainer  # inside the Pouch panel (B3)
var boss_stats_label: Label  # B4: the boss panel, top right
var hand_label: Label
var fold_button: Button
var call_button: Button
var bet_buttons := {}   # bet option -> Button
var confirm_button: Button
var deal_button: Button  # deployment only: deals the first hand of a boss
var raise_box: HBoxContainer   # the custom bet: a slider and its "Raise to N" button
var raise_slider: HSlider
var raise_button: Button
var fight_button: Button
var auto_button: Button
var best_button: Button  # B5: picks and confirms your best scoring hand in one click
var sell_button: Button  # B1: the last resort, sell HP for chips
var new_game_button: Button
var trouble_button: Button

var sound_button: Button
var unit_row: HBoxContainer  # the troop cards you can buy (rebuilt when they change)
var unit_row_key := ""       # what the row shows right now, to rebuild only on changes
var enemy_name_label: Label
var player_name_label: Label
var log_box: RichTextLabel
var log_lines := []     # coloured lines, newest first
var log_styles := []
var turn_sounds := []   # TURN_SOUNDS and OUTCOME_SOUNDS with compiled patterns
var outcome_sounds := []
var overlay: ColorRect
var popup_box: VBoxContainer
var world_map: WorldMap
var menu_background: Control
var shop_background: Control
var compendium: Compendium
var deck_screen: DeckScreen


func _ready() -> void:
	sfx = Sfx.new()
	add_child(sfx)
	build_layout()
	world_map = WorldMap.new()  # covers the whole window while it's shown
	add_child(world_map)
	world_map.waypoint_chosen.connect(on_waypoint_chosen)
	world_map.compendium_requested.connect(func(): compendium.open())  # C6
	menu_background = preload("res://scripts/menu_background.gd").new()  # hides the field in menus
	add_child(menu_background)
	shop_background = preload("res://scripts/shop_background.gd").new()  # behind the shops
	add_child(shop_background)
	build_overlay()
	deck_screen = DeckScreen.new()  # the deck builder (D1), once per run
	deck_screen.done.connect(deck_chosen)
	add_child(deck_screen)
	compendium = Compendium.new()  # on top of everything
	compendium.game = self
	add_child(compendium)
	for pair in TURN_SOUNDS:
		turn_sounds.append([RegEx.create_from_string(pair[0]), pair[1]])
	for pair in OUTCOME_SOUNDS:
		outcome_sounds.append([RegEx.create_from_string(pair[0]), pair[1]])
	reset_run()
	show_main_menu()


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

	# Top: the compendium (a book) on the left, where we are in the middle
	var top := HBoxContainer.new()
	page.add_child(top)
	var book := make_button(top, "Compendium", func(): compendium.open())
	book.custom_minimum_size = Vector2(150, 36)
	book.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var book_icon := Control.new()
	book_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	book_icon.position = Vector2(20, 18)
	book_icon.draw.connect(func(): Compendium.draw_book_icon(book_icon, Vector2.ZERO))
	book.add_child(book_icon)
	status_label = make_label(top, 17, true)
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var balance := Control.new()  # as wide as the book button, so the status is centred
	balance.custom_minimum_size.x = 150
	top.add_child(balance)

	# The boss (B4): its troop deck (left), name / HP / chips / mana / hidden cards (middle,
	# lined up with yours) and a panel for its stats and bonuses (right)
	var enemy_area := make_area(page)
	var enemy_deck := make_panel(enemy_area, "Boss's troop deck", SIDE_PANEL_W)
	troop_piles["enemy"] = make_troop_pile(enemy_deck, "enemy")
	add_spacer(enemy_area)
	var enemy_row := make_core_row(enemy_area)
	var enemy_id := make_id_box(enemy_row)
	enemy_name_label = make_label(enemy_id, 16, true, "Goblin King")
	enemy_bar = HpBar.new()
	enemy_bar.custom_minimum_size.x = HP_BAR_W
	enemy_id.add_child(enemy_bar)
	var enemy_money := make_id_box(enemy_row)
	add_badge(enemy_money, "enemy chips", "chips")
	add_badge(enemy_money, "enemy mana", "mana")
	for i in 2:
		enemy_views.append(make_slot(enemy_row))
	var pile_spot := Control.new()  # takes no room, so the row stays lined up with yours
	enemy_row.add_child(pile_spot)
	enemy_pile = ChipPile.new()  # the boss's bet this betting round
	enemy_pile.position = Vector2(4, 0)
	pile_spot.add_child(enemy_pile)
	add_spacer(enemy_area)
	var boss_box := make_panel(enemy_area, "Boss", SIDE_PANEL_W)
	boss_stats_label = make_label(boss_box, 12, false)
	boss_stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	boss_stats_label.custom_minimum_size.x = SIDE_PANEL_W - 12
	boss_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	# The table: the deck and 5 shared cards on green felt
	var table := PanelContainer.new()
	table.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var felt := StyleBoxFlat.new()
	felt.bg_color = TABLE_GREEN
	felt.set_content_margin_all(8)
	felt.set_corner_radius_all(6)
	table.add_theme_stylebox_override("panel", felt)
	page.add_child(table)
	var board_row := HBoxContainer.new()
	board_row.add_theme_constant_override("separation", 8)
	table.add_child(board_row)
	deck = make_deck(board_row)
	var gap := Control.new()
	gap.custom_minimum_size.x = 24
	board_row.add_child(gap)
	for i in 5:
		board_views.append(make_slot(board_row))
	var pot_gap := Control.new()
	pot_gap.custom_minimum_size.x = 16
	board_row.add_child(pot_gap)
	add_badge(board_row, "pot", "pot")

	# The field of play
	field = BattleField.new()
	field.game = self
	field.unit_clicked.connect(click_unit)
	field.hero_clicked.connect(func(): if phase == "fighting" and choosing: choose_target(Units.HERO))
	page.add_child(field)

	# What to do / your best hand / the battle preview, over your side
	var hand_row := make_row(page)
	hand_label = make_label(hand_row, 17, true)
	hand_label.mouse_filter = Control.MOUSE_FILTER_PASS  # for the battle preview's tooltip

	# You (B2): betting on the left (Fold set apart, so it isn't hit by mistake), then name /
	# HP / chips / mana / your 2 cards, then the hand and fight buttons on the right
	var player_area := make_area(page)
	var betting := HBoxContainer.new()
	betting.add_theme_constant_override("separation", FOLD_GAP)
	betting.custom_minimum_size.x = BLOCK_W
	player_area.add_child(betting)
	fold_button = make_button(betting, "Fold", func(): player_bet("fold"))
	fold_button.custom_minimum_size = Vector2(FOLD_W, 0)
	fold_button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	colour_button(fold_button, FOLD_COLOUR)
	var bet_box := VBoxContainer.new()
	bet_box.add_theme_constant_override("separation", 4)
	betting.add_child(bet_box)
	var bet_grid := make_grid(bet_box)
	call_button = make_button(bet_grid, "Check", func(): player_bet("call"))
	call_button.custom_minimum_size = BLOCK_BUTTON
	colour_button(call_button, SAFE_COLOUR)
	for option in PokerGame.BET_OPTIONS:  # min, half pot, pot, all-in: riskier and redder
		var button := make_button(bet_grid, "", func(): player_bet("raise", option))
		button.custom_minimum_size = BLOCK_BUTTON
		button.add_theme_font_size_override("font_size", 13)
		colour_button(button, BET_COLOURS[option])
		bet_buttons[option] = button
	raise_box = HBoxContainer.new()  # any amount: slider + "Bet N" / "Raise to N"
	raise_box.add_theme_constant_override("separation", 4)
	bet_box.add_child(raise_box)
	raise_slider = HSlider.new()
	raise_slider.custom_minimum_size = Vector2(BLOCK_BUTTON.x, 24)
	raise_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	raise_slider.focus_mode = Control.FOCUS_NONE
	raise_slider.value_changed.connect(func(_v): update_raise_button())
	raise_box.add_child(raise_slider)
	raise_button = make_button(raise_box, "Raise to", func(): player_bet("raise", int(raise_slider.value)))
	raise_button.custom_minimum_size = Vector2(BLOCK_BUTTON.x, 32)
	raise_button.tooltip_text = "No-Limit: bet or raise any amount from the minimum raise to all-in."
	colour_button(raise_button, BET_COLOURS["half pot"])

	add_spacer(player_area)
	var player_row := make_core_row(player_area)
	var player_id := make_id_box(player_row)
	player_name_label = make_label(player_id, 16, true, "You")
	player_bar = HpBar.new()
	player_bar.custom_minimum_size.x = HP_BAR_W
	player_id.add_child(player_bar)
	var player_money := make_id_box(player_row)
	add_badge(player_money, "you chips", "chips")
	add_badge(player_money, "you mana", "mana")
	for i in 2:
		player_views.append(make_slot(player_row))
	add_spacer(player_area)

	var action_side := HBoxContainer.new()  # as wide as the betting block: the cards stay centred
	action_side.custom_minimum_size.x = BLOCK_W
	action_side.alignment = BoxContainer.ALIGNMENT_END
	player_area.add_child(action_side)
	var actions := make_grid(action_side)
	confirm_button = make_button(actions, "Confirm hand", confirm_hand)
	best_button = make_button(actions, "Auto-confirm\nbest hand", confirm_best_hand)
	best_button.tooltip_text = "Picks your best scoring hand (the cards glowing gold) and confirms it."
	fight_button = make_button(actions, "Fight!", try_fight)
	auto_button = make_button(actions, "Auto", fight_automatically)
	auto_button.tooltip_text = "Let your troops pick their own targets for the rest of this fight."
	deal_button = make_button(actions, "Deal hand", start_poker_game)
	sell_button = make_button(actions, "Sell %d HP\n+%d chips" % [Rules.SELL_HP, Rules.SELL_HP_CHIPS],
			func(): sell_hp())
	sell_button.tooltip_text = "Last resort: you're almost out of chips. Sell %d of your HP for %d chips.\nIf you don't, it happens by itself when the fight starts (never below %d HP)." % [
			Rules.SELL_HP, Rules.SELL_HP_CHIPS, Rules.SELL_HP + 1]
	for pair in [[confirm_button, GO_COLOUR], [best_button, GO_COLOUR], [fight_button, FIGHT_COLOUR],
			[auto_button, FIGHT_COLOUR], [deal_button, GO_COLOUR], [sell_button, Color("#ad1457")]]:
		pair[0].custom_minimum_size = BLOCK_BUTTON
		colour_button(pair[0], pair[1])
	drink_button = make_button(actions, "Drink!", toggle_drink)
	drink_button.custom_minimum_size = BLOCK_BUTTON
	drink_button.tooltip_text = "Make your Goblins drink for the next fight: +%d%% damage, but they miss %d%% of the time (instead of %d%%)." % [
			Units.DRINK_BONUS, Units.DRINK_MISS, Units.DRUNK_MISS]
	colour_button(drink_button, Color("#8d6e63"))
	actions.add_child(make_gamble_pile())  # Look for Trouble: hidden for now

	# Bottom (B3): your artefact pouch, your hand of cards (built by update_unit_row), your
	# troop deck
	var bottom := make_area(page)
	var pouch := make_panel(bottom, "Pouch", SIDE_PANEL_W)
	pouch.custom_minimum_size.y = HandCard.SIZE.y - 28
	artefact_row = VBoxContainer.new()
	artefact_row.add_theme_constant_override("separation", 4)
	pouch.add_child(artefact_row)
	add_spacer(bottom)
	unit_row = HBoxContainer.new()
	unit_row.add_theme_constant_override("separation", 4)
	unit_row.custom_minimum_size.y = HandCard.SIZE.y
	bottom.add_child(unit_row)
	add_spacer(bottom)
	var your_deck_box := make_panel(bottom, "Your troop deck", SIDE_PANEL_W)
	troop_piles["you"] = make_troop_pile(your_deck_box, "you")
	graveyard_button = make_button(your_deck_box, "Buy back...", show_graveyard)
	graveyard_button.custom_minimum_size = Vector2(SIDE_PANEL_W - 12, 26)
	graveyard_button.add_theme_font_size_override("font_size", 12)
	graveyard_button.tooltip_text = "Once per buy phase: buy one troop card back from your graveyard into your hand, for %d chips per mana of its cost." % TroopDeck.BUY_BACK_RATE
	colour_button(graveyard_button, Color("#5d4037"))

	var controls := make_row(page)
	new_game_button = make_button(controls, "Menu", show_pause_menu)
	new_game_button.tooltip_text = "Pause: resume, go back to the main menu or quit (Esc)."
	sound_button = make_button(controls, "Sound: on", toggle_sound)
	var volume := HSlider.new()  # the master volume, remembered between sessions
	volume.min_value = 0
	volume.max_value = 100
	volume.value = sfx.volume * 100
	volume.custom_minimum_size = Vector2(90, 0)
	volume.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	volume.focus_mode = Control.FOCUS_NONE
	volume.tooltip_text = "Volume"
	volume.value_changed.connect(func(v): sfx.set_volume(v / 100.0))
	volume.drag_ended.connect(func(_changed): volume_set(volume.value))
	controls.add_child(volume)
	make_label(controls, 14, false, "   Speed:")
	var group := ButtonGroup.new()
	for s in FIGHT_SPEEDS:
		var button := make_button(controls, "x%d" % s, func(): speed = s)
		button.custom_minimum_size.x = 44
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = s == 1


	log_box = RichTextLabel.new()
	log_box.bbcode_enabled = true
	log_box.selection_enabled = true
	log_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_box.custom_minimum_size = Vector2(0, 60)  # small, so a crowded field still fits the window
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


func make_area(parent: Control) -> HBoxContainer:
	# A full-width row: something at each side, the middle centred between spacers.
	var area := HBoxContainer.new()
	area.add_theme_constant_override("separation", 8)
	parent.add_child(area)
	return area


func add_spacer(parent: Control) -> void:
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(spacer)


func make_core_row(parent: Control) -> HBoxContainer:
	# The middle of a hero's row: name and HP, chips and mana, 2 cards. Same width for both
	# heroes, so the boss's cards sit right above yours.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(row)
	return row


func make_id_box(parent: Control) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	parent.add_child(box)
	return box


func make_grid(parent: Control) -> GridContainer:
	# Two columns of buttons (the betting and action blocks)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(grid)
	return grid


func make_panel(parent: Control, title: String, width: int) -> VBoxContainer:
	# A side panel (B3/B4): dark, rounded, a small title in capitals. Returns its content box.
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = width
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_BG
	style.border_color = PANEL_BORDER
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(6)
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	panel.add_child(box)
	var heading := make_label(box, 11, true, title.to_upper())
	heading.add_theme_color_override("font_color", Color("#90a4ae"))
	return box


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


func add_badge(parent: Control, key: String, kind: String) -> void:
	badges[key] = StatBadge.new(kind)
	parent.add_child(badges[key])


func colour_button(button: Button, colour: Color) -> void:
	# A solid coloured button: brighter under the mouse, faded when it can't be used.
	var looks := {"normal": colour, "hover": colour.lightened(0.15), "pressed": colour.darkened(0.2),
		"disabled": Color(colour.darkened(0.5), 0.45)}
	for state in looks:
		var box := StyleBoxFlat.new()
		box.bg_color = looks[state]
		box.set_corner_radius_all(6)
		box.set_content_margin_all(4)
		button.add_theme_stylebox_override(state, box)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.35))


func make_slot(parent: Control) -> CardView:
	# An empty spot (dark green) with a card on top of it that can come and go.
	var spot := Panel.new()
	spot.custom_minimum_size = CardView.CARD_SIZE
	var style := StyleBoxFlat.new()
	style.bg_color = EMPTY_SLOT
	style.set_corner_radius_all(7)
	spot.add_theme_stylebox_override("panel", style)
	parent.add_child(spot)
	var view := CardView.new()
	spot.add_child(view)
	view.clicked.connect(click_card)
	return view


func make_deck(parent: Control) -> Control:
	# A small pile of face-down cards on the table. New cards fly out of it.
	var pile := Control.new()
	pile.custom_minimum_size = CardView.CARD_SIZE + Vector2(6, 6)
	for i in 3:
		var back := CardView.new()
		back.position = Vector2(i * 3, i * 3)
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back.show()
		pile.add_child(back)
	parent.add_child(pile)
	return pile


func make_troop_pile(parent: Control, who: String) -> Control:
	# A side's troop deck in its panel (B3/B4): a pile of card backs and how many cards are
	# left to draw and played. The boss's also shows its troop cards in hand, face down.
	var pile := Control.new()
	pile.custom_minimum_size = Vector2(SIDE_PANEL_W - 12, 98 if who == "enemy" else 92)
	pile.mouse_filter = Control.MOUSE_FILTER_PASS  # for the tooltip
	pile.draw.connect(func(): draw_troop_pile(pile, who))
	parent.add_child(pile)
	return pile


func draw_troop_pile(pile: Control, who: String) -> void:
	var deck_of: TroopDeck = boss_deck if who == "enemy" else your_deck
	if deck_of == null or not phase in ["deploy", "dealing", "betting", "build", "buy", "fighting"]:
		pile.tooltip_text = ""
		return
	var font := pile.get_theme_default_font()
	var white := Color.WHITE
	var grey := Color("#b0bec5")
	var left := deck_of.draw_pile.size()
	var card := Vector2(40, 56) if who == "enemy" else Vector2(46, 64)
	for i in clampi(ceili(left / 5.0), 1, 4):  # a thicker pile for more cards
		draw_card_back(pile, Rect2(Vector2(2 + i * 3, 10 - i * 3), card), left == 0)
	var tip := "%s troop deck: %d cards left to draw, %d played, %d in the graveyard (shuffled in when the deck runs out)." % [
			"The boss's" if who == "enemy" else "Your", left, deck_of.played.size(), deck_of.graveyard.size()]
	if who == "enemy":
		pile.draw_string(font, Vector2(0, 80), "Deck %d" % left, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, white)
		var troops := deck_of.troops_in_hand().size()
		for i in troops:  # its troop cards in hand, face down
			draw_card_back(pile, Rect2(Vector2(58 + i * 12, 10), Vector2(30, 44)), false)
		pile.draw_string(font, Vector2(58, 80), "Hand: %d troop%s" % [troops, "" if troops == 1 else "s"],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 12, white)
		pile.draw_string(font, Vector2(0, 96), "Graveyard %d" % deck_of.graveyard.size(),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 12, grey)
		tip += "\nIn its hand, face down: %d troop card(s)." % troops
	else:
		var x := 66
		pile.draw_string(font, Vector2(x, 16), "Deck %d" % left, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, white)
		pile.draw_string(font, Vector2(x, 33), "Played %d" % deck_of.played.size(),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 12, grey)
		pile.draw_string(font, Vector2(x, 49), "Hand %d" % deck_of.hand.size(),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 12, grey)
		pile.draw_string(font, Vector2(x, 65), "Grave %d" % deck_of.graveyard.size(),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 12, grey)
		if Units.field_full(army, your_cap()):  # C1: troop cards now heal or fortify
			pile.draw_string(font, Vector2(0, 88), "Field full: cards boost", HORIZONTAL_ALIGNMENT_LEFT,
					-1, 11, Color("#a5d6a7"))
	pile.tooltip_text = tip


func draw_card_back(canvas: Control, box: Rect2, empty: bool) -> void:
	# A small face-down troop card (purple, unlike the blue poker cards); an empty deck is
	# just its outline.
	if empty:
		canvas.draw_rect(box, Color(1, 1, 1, 0.3), false, 1.0)
		return
	canvas.draw_rect(box, Color("#4a148c"))
	canvas.draw_rect(box.grow(-3), Color("#7b1fa2"), false, 1.0)
	canvas.draw_rect(box, Color("#e1bee7"), false, 1.5)


func make_gamble_pile() -> Control:
	# "Look for Trouble" (trouble.gd): pick 1 of 3 face-down cards. Highest wins big,
	# anything else loses your whole army.
	trouble_button = Button.new()
	trouble_button.custom_minimum_size = Vector2(230, 44)
	trouble_button.focus_mode = Control.FOCUS_NONE
	trouble_button.pressed.connect(open_trouble)
	trouble_button.tooltip_text = ("High risk, high reward: pick 1 of 3 face-down cards.\n" +
			"Highest card: +%d mana, +%d chips and all your HP back.\n" % [Trouble.WIN_MANA, Trouble.WIN_CHIPS] +
			"Otherwise your whole army runs away. Once every %d poker games." % Trouble.COOLDOWN)
	colour_button(trouble_button, Color("#5e35b1"))
	trouble_button.visible = TROUBLE_ENABLED
	return trouble_button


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
	unpause()
	for child in popup_box.get_children():
		popup_box.remove_child(child)
		child.queue_free()
	make_label(popup_box, 17, true, title)
	overlay.show()


func close_popup() -> void:
	unpause()
	overlay.hide()


func unpause() -> void:
	if paused_time_scale > 0:
		Engine.time_scale = paused_time_scale
		paused_time_scale = 0.0


func volume_set(value: float) -> void:
	# Let go of the volume slider: remember it, and play a sound to hear the new volume.
	sfx.set_volume(value / 100.0, true)
	sfx.play("chips")


func toggle_sound() -> void:
	sound_button.text = "Sound: on" if sfx.toggle() else "Sound: off"


# ---------- Shop ----------

func your_cap() -> int:
	# Your troop cap: MAX_TROOPS + Bigger Camp (part B #3)
	return Shop.troop_cap(upgrades)


func boss_cap() -> int:
	# The boss's troop cap: MAX_TROOPS + its bonus (part B #11)
	return Shop.troop_cap(Shop.boss_upgrades(boss_level))


func show_shop() -> void:
	# The shop (part B #3): every general upgrade, each bought once (Bigger Camp twice), as
	# many as you can afford; and you can change your deck here. Paid with chips.
	phase = "shop"
	shop_kind = "hero"
	open_popup("")
	var head := HBoxContainer.new()  # C7: "SHOP" and your chips, with a chip icon
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 10)
	popup_box.add_child(head)
	var title := make_label(head, 26, true, "SHOP")
	title.add_theme_color_override("font_color", Color.GOLD)
	make_label(head, 16, false, "   you have")
	head.add_child(chip_icon())
	var have := make_label(head, 18, true, str(chips["you"]))
	have.add_theme_color_override("font_color", Color("#ffca28"))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	popup_box.add_child(grid)
	for item in Shop.HERO_ITEMS:
		grid.add_child(make_shop_tile(item))
	make_button(popup_box, "Change your deck (%d cards)" % your_cards.size(), func():
		close_popup()
		edit_deck(show_shop))
	make_button(popup_box, "Continue", leave_shop)
	refresh()


func edit_deck(back: Callable) -> void:
	# The deck screen again, in the middle of a run (shop, oasis): add unlocked cards, take
	# others out. At least DECK_MIN cards. Back to where you were when you're done.
	deck_edit_return = back
	phase = "deckbuild"
	refresh()
	deck_screen.open(TroopDeck.collection(hero_key), your_cards, unlocked)


func chip_icon() -> Control:
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(18, 22)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.draw.connect(func(): UnitArt.chip_stack(icon, Vector2(9, 13)))
	return icon


func make_shop_tile(item: Dictionary) -> Button:
	# C7: one shop item: its icon, its name, what it does, and its cost with a chip icon.
	var cost := Shop.price(item, upgrades)
	var owned := not Shop.can_buy(item, upgrades)
	var tile := Button.new()
	tile.custom_minimum_size = Vector2(210, 176)
	tile.focus_mode = Control.FOCUS_NONE
	tile.disabled = owned or chips["you"] <= cost
	tile.pressed.connect(func(): buy_upgrade(item, show_shop))
	for state in ["normal", "hover", "pressed", "disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("#3e2723") if state != "hover" else Color("#4e342e")
		box.border_color = Color("#ffca28") if state == "hover" else Color("#8d6e63")
		box.set_border_width_all(2)
		box.set_corner_radius_all(8)
		tile.add_theme_stylebox_override(state, box)
	var face := VBoxContainer.new()
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.position = Vector2(8, 8)
	face.size = tile.custom_minimum_size - Vector2(16, 16)
	face.add_theme_constant_override("separation", 3)
	tile.add_child(face)
	var picture := Control.new()
	picture.custom_minimum_size = Vector2(0, 58)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.draw.connect(func(): UnitArt.shop_icon(picture, item["key"], Vector2(picture.size.x / 2, 30)))
	face.add_child(picture)
	var name_label := make_label(face, 17, true, item["name"])
	name_label.add_theme_color_override("font_color", Color("#ffe082"))
	var text := make_label(face, 12, false, item["description"])
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(194, 34)
	text.add_theme_color_override("font_color", Color("#d7ccc8"))
	var price_row := HBoxContainer.new()
	price_row.alignment = BoxContainer.ALIGNMENT_CENTER
	price_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.add_child(price_row)
	if owned:
		var done := make_label(price_row, 15, true, "BOUGHT")
		done.add_theme_color_override("font_color", Color("#81c784"))
	else:
		price_row.add_child(chip_icon())
		var price := make_label(price_row, 18, true, str(cost))
		price.add_theme_color_override("font_color", Color("#ffca28") if chips["you"] > cost else Color("#e57373"))
	for child in face.get_children():
		if child is Control:
			child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if tile.disabled:
		tile.modulate.a = 0.75 if owned else 0.6
	return tile


func buy_upgrade(item: Dictionary, reopen: Callable) -> void:
	var log := []
	var before: int = chips["you"]
	chips["you"] = Shop.buy_upgrade(item, chips["you"], upgrades, log)
	if chips["you"] < before:
		sfx.play("shop_buy")
	write_log(log)
	reopen.call()  # rebuild, so the buttons match the chips left


func leave_shop() -> void:
	# The shop is a stop on the map (part B #4): back on the road
	close_popup()
	show_map()


func show_oasis() -> void:
	# Part B #4: a peaceful oasis on the map. Take one: a free troop upgrade (two offered)
	# or the artefact; and you can change your deck here.
	phase = "oasis"
	open_popup("%s: an oasis. Rest a while." % oasis_name)
	make_label(popup_box, 13, false, "Take one gift:" if not oasis_taken else "You took your gift.")
	for gift in oasis_offer:
		var is_artefact: bool = gift.has("effect")
		var text := "%s\n%s" % [gift["name"], gift["description"]]
		var button := make_button(popup_box, text, func(): take_gift(gift))
		button.custom_minimum_size.x = 420
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.disabled = oasis_taken
		if is_artefact:
			button.add_theme_color_override("font_color", Color("#80deea"))
	make_button(popup_box, "Change your deck (%d cards)" % your_cards.size(), func():
		close_popup()
		edit_deck(show_oasis))
	make_button(popup_box, "Move on", func():
		close_popup()
		show_map())
	refresh()


func take_gift(gift: Dictionary) -> void:
	if oasis_taken:
		return
	oasis_taken = true
	var log := []
	if gift.has("effect"):  # an artefact
		Artefact.find(gift, artefacts, log)
		sfx.play("artefact")
	else:
		Shop.take_upgrade(gift, upgrades, log)
		sfx.play("shop_buy")
	write_log(log)
	close_popup()
	show_oasis()


func next_boss() -> void:
	# After a boss's reward: the next boss level, and a new biome after the final boss.
	boss_level += 1
	if Shop.boss_in_biome(boss_level) == 1:  # the final boss is beaten: a new biome
		world_map.biome = Shop.biome(boss_level)
		world_map.first_level = boss_level
		world_map.reset()
		write_log(["--- Biome %d: everything gets tougher! ---" % Shop.biome(boss_level)])
	show_map()


# ---------- Main menu and profiles ----------

func show_main_menu() -> void:
	# The first screen: pick a profile (or make one), then start a run.
	# Going back here during a run gives that run up.
	fight_token += 1  # stops a fight that was still playing
	phase = "menu"
	world_map.hide()
	refresh()
	open_popup("Massive Poker")
	if profile == null:
		show_profiles()
		return
	make_label(popup_box, 15, false, "Profile: %s\n%s" % [profile.name, profile.summary()])
	var start := make_button(popup_box, "New run", new_game)
	start.custom_minimum_size = Vector2(320, 48)
	colour_button(start, GO_COLOUR)
	make_button(popup_box, "Switch profile", func():
		open_popup("Profiles")
		show_profiles())
	make_button(popup_box, "Save and quit game", save_and_quit)


func show_pause_menu() -> void:
	# The Menu button (or Esc) during a run. Your profile (heroes, stats) is saved all the
	# time; a run in progress isn't, so leaving it ends it.
	if phase == "over":
		show_main_menu()  # the run is over anyway
		return
	if overlay.visible or phase in ["menu", "choose"]:
		return
	open_popup("Paused")
	paused_time_scale = Engine.time_scale
	Engine.time_scale = 0  # a fight in progress waits
	var resume := make_button(popup_box, "Resume", close_popup)
	resume.custom_minimum_size = Vector2(320, 48)
	colour_button(resume, GO_COLOUR)
	make_button(popup_box, "Main menu (ends this run)", show_main_menu)
	make_button(popup_box, "Save and quit game (ends this run)", save_and_quit)
	make_label(popup_box, 12, false, "Your heroes and stats are saved; the run in progress isn't.")


func save_and_quit() -> void:
	if profile != null:
		profile.save()
	get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if paused_time_scale > 0:
		close_popup()  # Esc again: resume
	elif phase == "menu" and profile != null:
		show_main_menu()  # back from the profiles screen
	else:
		show_pause_menu()


func show_profiles() -> void:
	# Also the "Switch profile" screen; Back returns to the main menu.
	make_label(popup_box, 14, false, "Pick your profile, or make a new one.")
	for profile_name in Profile.list_names():
		var row := HBoxContainer.new()
		popup_box.add_child(row)
		var pick := make_button(row, profile_name, func():
			profile = Profile.load_named(profile_name)
			show_main_menu())
		pick.custom_minimum_size.x = 260
		make_button(row, "Delete", func(): confirm_delete(profile_name))
	var row := HBoxContainer.new()
	popup_box.add_child(row)
	var name_box := LineEdit.new()
	name_box.placeholder_text = "New profile name"
	name_box.custom_minimum_size.x = 260
	name_box.max_length = 20
	row.add_child(name_box)
	make_button(row, "Create", func():
		var profile_name := name_box.text.strip_edges()
		if Profile.valid_name(profile_name) and not profile_name in Profile.list_names():
			profile = Profile.create(profile_name)
			show_main_menu())
	if profile != null:
		make_button(popup_box, "Back", show_main_menu)
	else:
		make_button(popup_box, "Quit game", save_and_quit)


func confirm_delete(profile_name: String) -> void:
	open_popup("Delete profile \"%s\"? Its heroes and stats are gone for good." % profile_name)
	make_button(popup_box, "Yes, delete it", func():
		Profile.delete_named(profile_name)
		if profile != null and profile.name == profile_name:
			profile = null
		show_main_menu())
	make_button(popup_box, "Cancel", show_main_menu)


# ---------- Game flow ----------

func new_game() -> void:
	# A new run (from the main menu).
	close_popup()
	reset_run()
	show_hero_choice()


func reset_run() -> void:
	# Everything back to the start of a run.
	boss_level = 1
	chips = {"you": PokerGame.STARTING_CHIPS, "enemy": Shop.boss_chips(boss_level)}
	player_hp = Rules.PLAYER_HP
	enemy_hp = Shop.boss_hp(boss_level)
	mana = 0
	enemy_mana = 0
	army = []
	fresh_troops = {}
	enemy_army = []
	game_number = 0
	upgrades = {}
	for item in Shop.SHOP_ITEMS:
		upgrades[item["key"]] = 0
	dealer = "enemy"  # swaps before every poker game, so you deal first
	fight_token += 1  # stops a fight that was still playing
	fight_count = 0
	poison = Units.new_poison()
	artefacts = []  # found on the map (A1)
	your_cards = []
	unlocked = []

	trouble_wait = 0
	world_map.biome = 1
	world_map.first_level = 1
	your_deck = null
	boss_deck = null
	discovered = []
	field.marked = null
	log_lines.clear()
	log_box.text = ""


func show_hero_choice() -> void:
	# The first thing in a run: which hero do you play? The other one is the boss.
	phase = "choose"
	refresh()
	open_popup("Choose your hero")
	for key in Units.HEROES:
		var hero: Dictionary = Units.HEROES[key]
		var other: Dictionary = Units.HEROES[Units.OTHER_HERO[key]]
		var text := "%s\n%d troops (%s...) + %d effect cards: you build a deck of %d or more.\nYou fight %s." % [
				Units.title(hero["name"]), hero["units"].size(), hero["units"][0]["name"],
				Effects.EFFECT_CARDS.size(), TroopDeck.DECK_MIN, other["name"]]
		var button := make_button(popup_box, text, func(): choose_hero(key))
		button.custom_minimum_size = Vector2(520, 76)
		if not key in profile.heroes:
			button.text = "%s\n(locked)" % Units.title(hero["name"])
			button.disabled = true


func choose_hero(key: String) -> void:
	close_popup()
	hero_key = key
	boss_key = Units.OTHER_HERO[key]
	profile.runs += 1
	profile.save()
	player_name_label.text = "You (%s)" % ("Pietr" if key == "pietr" else "King")
	enemy_name_label.text = boss_label()
	setup_log_styles()
	world_map.boss_name = boss_label()
	world_map.hero_key = key
	world_map.reset()
	write_log(["You play %s. Beware, %s!" % [Units.HEROES[key]["name"], boss_name()]])
	show_deck_screen()


func show_deck_screen() -> void:
	# Once per run, after choosing your hero (D1): pick 20 or more of your 30 cards.
	phase = "deckbuild"
	discover(TroopDeck.collection(hero_key).map(func(c): return c["name"]))
	refresh()
	deck_screen.open(TroopDeck.collection(hero_key), TroopDeck.default_deck(hero_key), unlocked)


func deck_chosen(cards: Array) -> void:
	your_cards = cards
	write_log(["Your deck: %d cards." % cards.size()])
	if deck_edit_return.is_valid():  # changed in the middle of a run: back to the shop or oasis
		var back := deck_edit_return
		deck_edit_return = Callable()
		back.call()
		return
	show_map()


func discover(names: Array) -> void:
	# The compendium shows a unit once you've met it.
	for unit_name in names:
		if not unit_name in discovered:
			discovered.append(unit_name)


func boss_name() -> String:
	# How the logs call the boss: "the Goblin King" or "Pietr"
	return Units.HEROES[boss_key]["name"]


func boss_label() -> String:
	# Short, for labels: "Goblin King" or "Pietr"
	return boss_name().trim_prefix("the ")


func show_map() -> void:
	# Between bosses: the world map. Picking a waypoint starts the next boss.
	phase = "map"
	refresh()
	world_map.show_map()


func on_waypoint_chosen(waypoint: Dictionary) -> void:
	write_log(["You arrive at %s." % waypoint["name"]])
	match waypoint["kind"]:
		"shop":
			show_shop()
		"oasis":
			oasis_name = waypoint["name"]
			oasis_offer = Shop.oasis_offer(hero_key, artefacts.map(func(a): return a.name))
			oasis_taken = false
			show_oasis()
		_:
			start_next_boss()


func start_deployment() -> void:
	# Before the first hand of each boss: a pool of mana for both sides. The boss buys its
	# army now, you buy yours from your whole deck, then Deal hand starts the first game.
	# A new boss: the heroes' poison is gone, the Magic Mushroom (shop) grows back
	poison = Units.new_poison(upgrades.get("mushroom", 0) > 0,
			Shop.boss_upgrades(boss_level).get("mushroom", 0) > 0)
	busy = true
	phase = "deploy"
	selected = []
	pending_artefact = null
	waiting_card = null
	refresh()
	await clear_cards()
	hand = null
	boss_first_game = game_number  # C5: the victory screen counts this boss's poker games
	var pool := Rules.starting_pool(boss_level)
	mana += pool
	sfx.play("boss_appear")
	var log := ["--- Deployment: boss %d ---" % boss_level]
	# Both decks start full again: yours from the deck screen, the boss's default deck
	your_deck = TroopDeck.new(your_cards)
	boss_deck = TroopDeck.new(Shop.boss_cards(boss_key, boss_level))  # B11: bigger and stronger later
	your_deck.refill()  # your first hand of 6, for deployment
	boss_deck.refill()
	enemy_mana += pool + Shop.enemy_starting_mana(boss_level)  # the same pool, give or take
	var enemy_before := enemy_army.duplicate()
	boss_plays(log)
	show_summons(enemy_before)
	log.append("You get +%d mana: play cards from your hand, then Deal hand." % pool)
	write_log(log)
	busy = false
	refresh()


func start_poker_game() -> void:
	busy = true
	game_number += 1
	trouble_wait = max(0, trouble_wait - 1)
	dealer = PokerGame.OTHER[dealer]
	selected = []
	enemy_bet = {}
	pending_artefact = null
	waiting_card = null
	phase = "dealing"
	refresh()
	await clear_cards()
	var log := ["--- Poker game %d ---" % game_number]
	barrier_pending = false
	bought_back = false  # B1: a new buy phase comes
	fresh_troops = {}  # deployed troops stay once the first hand is dealt
	your_deck.refill()  # back to a hand of 6 (D2)
	boss_deck.refill()
	hand = PokerGame.new(chips, dealer, log)
	hand.enemy_hp_share = enemy_hp / float(Shop.boss_hp(boss_level))
	for artefact in artefacts:
		artefact.tick()  # recharging artefacts (the Lens) count poker games
	phase = "betting"
	await present(log)
	await enemy_turns()
	busy = false
	refresh()


func player_bet(action: String, option: Variant = "min") -> void:
	busy = true
	var log := []
	var to_call := hand.to_call("you")
	hand.act("you", action, log, option)
	play_bet_sound("you", action, to_call)
	if action == "fold":
		show_fold_stamp(player_views)
	await present(log)
	await enemy_turns()
	busy = false
	refresh()


func enemy_turns() -> void:
	# The enemy acts, with a short pause each time, until it's your turn or betting ends.
	while not hand.betting_done:
		var who := hand.to_act
		var log := []
		if chips[who] == 0:
			hand.act(who, "call", log)  # all-in: nothing left to decide
		elif who == "enemy":
			await wait(timed(ENEMY_THINK))
			var choice := hand.enemy_choice()
			var to_call := hand.to_call("enemy")
			hand.act("enemy", choice[0], log, choice[1])
			if choice[0] == "raise":  # the pile shows how big the bet was meant to be
				enemy_bet = {"street": hand.street, "size": BET_PILES[choice[1]],
						"amount": hand.street_bets["enemy"]}  # its total this round
			play_bet_sound("enemy", choice[0], to_call)
			if choice[0] == "fold":
				show_fold_stamp(enemy_views)
		else:
			return  # your turn: wait for a button click
		await present(log)
	var results := []
	var enemy_before := enemy_army.duplicate()
	after_betting(results)
	await present(results)  # at a showdown, the enemy's cards turn over
	show_winner()
	if hand.winner == "you":
		sfx.play("pot_win")
	elif hand.winner == "enemy":
		sfx.play("pot_lose")
	show_summons(enemy_before)


func show_summons(enemy_before: Array) -> void:
	# The boss's new troops (F7): they glow with a NEW tag until the fight, and a "+3 Goblin"
	# line rises over its side of the field.
	var summoned := enemy_army.filter(func(u): return not u in enemy_before)
	if summoned.is_empty():
		return
	field.new_units += summoned
	field.announce_summons(summoned)
	sfx.play("enemy_recruit", 0.7)


func show_fold_stamp(views: Array) -> void:
	# A big red FOLD next to the folder's cards that pops in, waits and fades away. The
	# folded cards stay greyed out until the next deal (update_card_flags).
	var stamp := pop_label("FOLD", 56, Color("#ff3030"), Color("#3a0000"))
	var cards: Control = views[views.size() - 1]
	stamp.global_position = cards.global_position + Vector2(cards.size.x + 16, (cards.size.y - stamp.size.y) / 2)
	stamp.rotation = -0.15
	animate_pop(stamp, 1.2)


func show_banner(text: String, colour: Color) -> void:
	# A big message over the table cards (who won the poker game), like the FOLD stamp.
	var banner := pop_label(text, 40, colour, Color(0, 0, 0, 0.9))
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.reset_size()
	banner.pivot_offset = banner.size / 2
	var middle: Control = board_views[2]
	banner.global_position = middle.global_position + middle.size / 2 - banner.size / 2
	animate_pop(banner, 2.0)


func pop_label(text: String, font_size: int, colour: Color, outline: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", colour)
	label.add_theme_constant_override("outline_size", 10)
	label.add_theme_color_override("font_outline_color", outline)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.z_index = 30  # above the cards
	add_child(label)
	label.reset_size()
	label.pivot_offset = label.size / 2
	return label


func animate_pop(label: Label, hold: float) -> void:
	# Pops in big, waits, fades away (not slowed by the fight speed: it's about the cards).
	label.scale = Vector2(2, 2)
	var tween := create_tween()
	tween.tween_property(label, "scale", Vector2.ONE, 0.15)
	tween.tween_interval(hold)
	tween.tween_property(label, "modulate:a", 0.0, 0.5)
	tween.tween_callback(label.queue_free)


func show_winner() -> void:
	# After the betting: a banner saying who took the pot, and with what (F1, F2).
	if hand.winner == "you":
		var how := "%s folds!" % Units.title(boss_name()) if hand.folded else \
				"with %s" % hand_name("you")
		show_banner("You win the pot!\n%s" % how, Color("#66ff66"))
	elif hand.winner == "enemy" and hand.folded == null:  # (your fold has its FOLD stamp)
		show_banner("%s wins the pot\nwith %s" % [Units.title(boss_name()), hand_name("enemy")],
				Color("#ff5050"))
	elif hand.winner == "tie":
		show_banner("Split pot!\nBoth have %s" % hand_name("you"), Color("#ffd54f"))


func hand_name(who: String) -> String:
	# "a Flush", "Two pair": the best poker hand of one side, for the banners
	var name := Rules.hand_type(Rules.best_hand(hand.hole[who] + hand.board))
	return name.capitalize() if name in ["two pair"] else "a " + name.capitalize()


func play_bet_sound(who: String, action: String, to_call: int) -> void:
	# to_call: what the player had to pay before acting (0 means a call was a check)
	if action == "fold":
		sfx.play("fold")
	elif chips[who] == 0:
		sfx.play("chips_big")  # all-in
	elif action == "raise" or to_call > 0:
		sfx.play("chips")
	else:
		sfx.play("check")


func after_betting(log: Array) -> void:
	hand.finish(log)
	if Rules.MANA_PER_HAND:
		mana += Rules.MANA_PER_HAND
		log.append("Your troops forage: +%d mana." % Rules.MANA_PER_HAND)
	enemy_scores_and_shops(log)
	if hand.folded == "you":
		Units.fold_penalty(army, log)
	elif hand.folded == "enemy":
		Units.fold_penalty(enemy_army, log)
		mana += Rules.FOLD_CONSOLATION
		log.append("%s folded, so you get +%d mana." % [Units.title(boss_name()), Rules.FOLD_CONSOLATION])

	barrier_pending = winning_ace("you")  # B5: you click the troop to shield (by the fight)
	if barrier_pending:
		log.append("Your Ace won the pot! Click one of your troops to give it a barrier for the next fight.")
	if hand.folded != null:
		log.append("Folded: no hand scoring this time.")
		phase = "buy"
	else:
		phase = "build"


func enemy_scores_and_shops(log: Array) -> void:
	# After a fold nobody scores, but the enemy can still spend mana it saved
	if hand.folded == "you":
		enemy_mana += Rules.FOLD_CONSOLATION
		log.append("You folded, so %s gets +%d mana." % [boss_name(), Rules.FOLD_CONSOLATION])
	if hand.folded == null:
		var cards := Rules.best_scoring_hand(hand.hole["enemy"] + hand.board, boss_key)
		var scored := Rules.score_hand(cards, boss_key)  # its hero's passive too (pairs x2)
		var score: int = scored[1] * Rules.BOSS_MANA_RATE / 100  # the boss's handicap
		if hand.winner == "enemy":
			var bonus := Rules.pot_bonus(hand.final_pot, true)  # halved, capped
			score += bonus
			log.append("%s won the poker hand: +%d bonus mana." % [Units.title(boss_name()), bonus])
		enemy_mana += score
		log.append("%s scores a %s: +%d mana." % [Units.title(boss_name()), scored[0], score])
	boss_plays(log)
	if winning_ace("enemy"):  # Pietr as the boss: a barrier on its priciest troop
		var unit := Units.ai_barrier(enemy_army)
		if unit != null:
			Units.give_barrier(unit, log, Units.title(boss_name()))


func winning_ace(who: String) -> bool:
	# Pietr's passive: who won the pot at the showdown with an Ace among the 5 winning cards
	if hand == null or hand.folded != null or hand.winner != who:
		return false
	var key := hero_key if who == "you" else boss_key
	return Rules.gives_barrier(key, Rules.best_hand(hand.hole[who] + hand.board))


func click_card(view: CardView) -> void:
	if view.clickable:
		toggle_card(view.card)


func toggle_card(card: Vector2i) -> void:
	if phase != "build":
		return
	if card in selected:
		selected.erase(card)
		sfx.play("card_deselect")
	elif selected.size() < 5:
		selected.append(card)
		sfx.play("card_select")
	refresh()


func confirm_best_hand() -> void:
	# B5: for the lazy: the best scoring hand (what glows gold), confirmed at once.
	if phase != "build" or busy or best_cards.is_empty():
		return
	selected = best_cards.duplicate()
	confirm_hand()


func pot_bonus() -> int:
	# Mana for winning the pot (added to your hand score)
	return Rules.pot_bonus(hand.final_pot) if hand != null and hand.winner == "you" else 0


func hand_mana(cards: Array) -> int:
	# What scoring these cards really gives you: hand score + pot bonus, then the shop's
	# mana bonus % (#1: the build label showed only the hand score)
	var score: int = Rules.score_hand(cards, hero_key)[1] + pot_bonus()  # with your passive
	return int(score * (100 + upgrades["mana_bonus"]) / 100.0)


func confirm_hand() -> void:
	var scored := Rules.score_hand(selected)
	if pot_bonus() > 0:
		write_log(["You won the poker hand: +%d bonus mana." % pot_bonus()])
	var score := hand_mana(selected)
	mana += score
	write_log(["You play a %s (%s): +%d mana." % [scored[0], Rules.cards_text(selected), score]])
	sfx.play("hand_" + scored[0].replace(" ", "_"))  # better hands climb higher
	phase = "buy"
	refresh()


func play_card(card: Dictionary) -> void:
	# Click a card in your hand (D2): a troop card summons one troop (with a full field it
	# heals or fortifies one of yours: click the troop next). An effect card does its trick
	# at once, or (the Health Potion) on the troop you click next.
	if not phase in ["deploy", "buy"] or busy or mana < card["cost"]:
		return
	if not TroopDeck.is_troop(card):
		if card["target"] != null:
			waiting_card = null if waiting_card == card else card  # click again: cancel
			pending_artefact = null
			refresh()
		elif Effects.can_play(card, mana, "you", armies(), chips):
			play_effect_card(card)
		return
	if Units.field_full(army, your_cap()):
		waiting_card = null if waiting_card == card else card  # click again: cancel
		pending_artefact = null
		refresh()
		return
	if card["rows"].size() > 1:
		ask_row(card)  # e.g. the Phoenix: front or back?
	else:
		summon(card, card["rows"][0])


func ask_row(card: Dictionary) -> void:
	# Pick the row for a unit that can stand in either. Cancel keeps the card.
	open_popup("Where should your %s stand?" % card["name"])
	for row in card["rows"]:
		var help: String = Units.ROW_HELP[row]
		if card.get("fire", 0) > 0:  # the Phoenix (part B #6): the row changes how it fights
			help = "Front row: attacks every fight (ATK %d)." % card["attack"] if row == "front" else \
					"Back row: breathes fire every %d fights: %d damage to every enemy troop." % [Units.FIRE_COOLDOWN, card["fire"]]
		var button := make_button(popup_box, help, func():
			close_popup()
			summon(card, row))
		button.custom_minimum_size.x = 420
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	make_button(popup_box, "Cancel", close_popup)


func summon(card: Dictionary, row: String) -> void:
	# Play a troop card: one troop on the field; the card is gone for this boss fight.
	var log := []
	var before := mana
	mana = Units.buy_unit(upgraded(card), army, mana, log, "You", row, your_cap())  # says so if it can't
	if mana < before:
		your_deck.play(card)
		your_deck.summoned(card, army.back())  # B1: its card goes to the graveyard when it dies
		fresh_troops[army.back()] = card  # can still be taken back or moved before the fight
		# Each unit has its own sound (recruit_gnome...), with a plain one as a fallback
		var sound: String = "recruit_" + card.get("base_key", card["key"])
		sfx.play(sound if sfx.streams.has(sound) else "recruit")
	write_log(log)
	refresh()


func ask_take_back(unit: Unit) -> void:
	# #3: a troop you played since the last fight: take it back (mana and card back) or,
	# if it can stand in either row, move it. Gone once the fight starts.
	open_popup("Your %s" % unit.name)
	var back := make_button(popup_box, "Take it back (+%d mana, card back in your hand)" % unit.cost, func():
		close_popup()
		take_back(unit))
	back.custom_minimum_size.x = 420
	if unit.rows.size() > 1:
		var other: String = unit.rows.filter(func(r): return r != unit.row)[0]
		make_button(popup_box, "Move it to the %s row" % other, func():
			close_popup()
			var log := []
			Units.move_row(unit, log, "You")
			write_log(log)
			refresh())
	make_button(popup_box, "Cancel", close_popup)


func take_back(unit: Unit) -> void:
	var log := []
	mana = Units.take_back(unit, army, mana, log, "You")
	your_deck.take_back(fresh_troops[unit])
	fresh_troops.erase(unit)
	sfx.play("card_deselect")
	write_log(log)
	refresh()


func reinforce_troop(unit: Unit) -> void:
	# Field full: the chosen card heals the troop to full, or fortifies it if it's unhurt.
	var card: Dictionary = waiting_card
	waiting_card = null
	if not card in your_deck.hand or mana < card["cost"]:
		refresh()
		return
	var log := []
	var preview := Units.reinforce_preview(unit)
	mana = Units.reinforce(unit, card, mana, log, "You")
	var spots := field.compute_spots()
	if spots.has(unit):  # #2: what it did, rising from the troop
		var text := ("+%d HP" if preview[0] == "heal" else "+%d max HP") % (preview[2] - preview[1])
		field.float_text(spots[unit], text, Color("#69f0ae"), 1.4)
	your_deck.play(card)
	sfx.play("artefact")
	write_log(log)
	refresh()


func upgraded(unit_type: Dictionary) -> Dictionary:
	# A copy of the unit type with your shop upgrades added (e.g. gnome_attack).
	return Shop.upgraded(unit_type, upgrades)


# ---------- Artefacts ----------

func choose_artefact(artefact: Artefact) -> void:
	# Click an artefact, then a troop. Clicking the artefact again cancels.
	# Table artefacts (the Lens of Truth) work at once, during the betting.
	if artefact.target == "table":
		var log := []
		if artefact.play(hand, army, log):
			sfx.play("artefact")
		write_log(log)
		refresh()
		return
	if pending_artefact == artefact:
		pending_artefact = null
	else:
		pending_artefact = artefact
		waiting_card = null
		write_log(["%s: %s Click the troop (or the artefact again to cancel)." % [artefact.name,
				artefact.description]])
	refresh()


func click_unit(unit: Unit) -> void:
	if phase == "fighting" and choosing:
		if unit in army and not unit.acted:
			choose_group(unit)
		elif unit in enemy_army:
			choose_target(unit)
		return
	if waiting_card != null and unit in army and unit.ability != "wall" and phase in ["deploy", "buy"]:
		if TroopDeck.is_troop(waiting_card):
			reinforce_troop(unit)
		else:
			var card: Dictionary = waiting_card
			waiting_card = null
			play_effect_card(card, unit)  # the Health Potion
		return
	if barrier_pending and unit in army and unit.ability != "wall" and phase in ["build", "buy"]:
		barrier_pending = false  # B5: Pietr's Ace shields the troop you clicked
		var log := []
		Units.give_barrier(unit, log, "Pietr")
		sfx.play("artefact")
		write_log(log)
		refresh()
		return
	if pending_artefact == null and fresh_troops.has(unit) and phase in ["deploy", "buy"] and not busy:
		ask_take_back(unit)
		return
	if pending_artefact == null or not unit in army or not phase in ["deploy", "buy"]:
		return
	var log := []
	if pending_artefact.play(unit, army, log):
		if pending_artefact.used:
			artefacts.erase(pending_artefact)  # one-use: it vanishes
		pending_artefact = null
		sfx.play("artefact")
	write_log(log)
	refresh()


func update_artefacts() -> void:
	# Your artefacts in the Pouch panel, bottom left (B3; rebuilt on every refresh: it's tiny).
	for child in artefact_row.get_children():
		artefact_row.remove_child(child)
		child.queue_free()
	if artefacts.is_empty():
		var empty := make_label(artefact_row, 12, false, "Empty. Artefacts are found on the world map.")
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.custom_minimum_size.x = SIDE_PANEL_W - 12
		empty.add_theme_color_override("font_color", Color("#b0bec5"))
	for artefact in artefacts:
		var usable: bool = phase in ["deploy", "buy"] and not busy
		if artefact.target == "table":  # the Lens: during the betting, when it's charged
			usable = phase == "betting" and not busy and artefact.ready() and not hand.revealed
		var status: String = "used this hand" if artefact.charge else \
				("use while betting" if artefact.target == "table" else artefact.target)
		var button := make_button(artefact_row, "%s\n%s" % [artefact.name, status],
				func(): choose_artefact(artefact))
		button.custom_minimum_size = Vector2(SIDE_PANEL_W - 12, 40)
		button.add_theme_font_size_override("font_size", 12)
		button.tooltip_text = artefact.description
		button.disabled = not usable
		if artefact == pending_artefact:
			button.modulate = Color(1.4, 1.2, 0.5)  # glows while waiting for a target
	var targets := []
	if pending_artefact != null:
		targets = army.filter(func(unit): return pending_artefact.can_target(unit))
	elif waiting_card != null:  # the troops a card can heal or fortify
		targets = army.filter(func(unit): return unit.ability != "wall")
	field.targets = targets


# ---------- Fighting ----------

func boss_plays(log: Array) -> void:
	# The boss plays cards from its hand of 6: troops first, then effects (they're gone for
	# this boss fight).
	var before := hp_snapshot()
	enemy_mana = Units.ai_play(boss_key, enemy_mana, boss_deck, enemy_army, army, log, boss_level, 1, boss_cap())[0]
	var hps := {"you": player_hp, "enemy": enemy_hp}
	enemy_mana = Effects.ai_play_effects(boss_deck, enemy_mana, "enemy", armies(), chips, hps, log,
			Units.title(boss_name()))
	player_hp = hps["you"]
	enemy_hp = hps["enemy"]
	show_damage(before)


func armies() -> Dictionary:
	return {"you": army, "enemy": enemy_army}


func play_effect_card(card: Dictionary, target: Unit = null) -> void:
	# Your effect card (D5/D6): it works at once, then it's gone for this boss fight.
	if not Effects.can_play(card, mana, "you", armies(), chips, target):
		return
	var log := []
	var before := hp_snapshot()
	var hps := {"you": player_hp, "enemy": enemy_hp}
	mana = Effects.play_effect(card, mana, "you", armies(), chips, hps, log, "You", target)
	player_hp = hps["you"]
	enemy_hp = hps["enemy"]
	your_deck.play(card)
	show_damage(before)
	sfx.play("artefact")
	write_log(log)
	refresh()


func hp_snapshot() -> Dictionary:
	# Everyone's HP (troops and both heroes), to show what an effect card did
	var hps := {"you": player_hp, "enemy": enemy_hp}
	for unit in army + enemy_army:
		hps[unit] = unit.hp
	return hps


func show_damage(before: Dictionary) -> void:
	# Red numbers over everyone who lost HP since the snapshot (effect cards)
	var spots := field.compute_spots()
	for unit in army + enemy_army:
		if before.has(unit) and unit.hp < before[unit] and spots.has(unit):
			field.float_damage(spots[unit], before[unit] - unit.hp, speed)
	if player_hp < before["you"]:
		field.float_damage(BattleField.PLAYER_HERO_SPOT, before["you"] - player_hp, speed)
	if enemy_hp < before["enemy"]:
		field.float_damage(BattleField.ENEMY_HERO_SPOT, before["enemy"] - enemy_hp, speed)


func show_graveyard() -> void:
	# B1: your dead troops' cards. Buy one back into your hand (once per buy phase).
	open_popup("Your graveyard: buy one troop back (%d chips per mana)" % TroopDeck.BUY_BACK_RATE)
	if your_deck.hand.size() >= TroopDeck.HAND_SIZE:
		make_label(popup_box, 13, false, "Your hand is full (%d cards)." % TroopDeck.HAND_SIZE)
	for card in TroopDeck.display_order(your_deck.graveyard):
		var price := TroopDeck.buy_back_price(card)
		var button := make_button(popup_box, "%s  (%d mana)  ·  %d chips" % [card["name"], card["cost"], price],
				func():
					close_popup()
					buy_back(card))
		button.custom_minimum_size.x = 380
		button.disabled = not your_deck.can_buy_back(card, chips["you"] - 1)  # keep 1 chip
	make_button(popup_box, "Close", close_popup)


func buy_back(card: Dictionary) -> void:
	var log := []
	var before: int = chips["you"]
	chips["you"] = your_deck.buy_back(card, chips["you"], log)
	if chips["you"] < before:
		bought_back = true
		sfx.play("chips")
	write_log(log)
	refresh()


func toggle_drink() -> void:
	# B7: your Goblins drink when the fight starts (click again: they don't)
	drink_order = not drink_order
	sfx.play("card_select" if drink_order else "card_deselect")
	refresh()


func sell_hp() -> void:
	# B1: the last resort. Almost out of chips: sell some HP for chips (see Rules.sell_hp).
	var log := []
	var result := Rules.sell_hp(chips["you"], player_hp, log)
	if result[1] < player_hp:
		field.float_damage(BattleField.PLAYER_HERO_SPOT, player_hp - result[1], speed)
		sfx.play("chips_big")
	chips["you"] = result[0]
	player_hp = result[1]
	write_log(log)
	refresh()


func try_fight() -> void:
	# The Fight! button (F8): if you can still summon troops, ask first.
	var affordable := affordable_troops()
	if affordable.is_empty():
		fight()
		return
	var names := PackedStringArray(affordable.map(func(t): return t["name"]))
	open_popup("You still have %d mana: enough for %s.\nFight anyway?" % [mana, ", ".join(names)])
	make_button(popup_box, "Keep summoning", close_popup)
	make_button(popup_box, "Fight anyway", func():
		close_popup()
		fight())


func affordable_troops() -> Array:
	# The troop cards in your hand you could still summon now (the field has room)
	if not phase in ["deploy", "buy"] or Units.field_full(army, your_cap()) or your_deck == null:
		return []
	return your_deck.troops_in_hand().filter(func(c): return mana >= c["cost"])


func fight() -> void:
	# Group attacks, the sides taking turns (see Units): on your turn you click one of your
	# troops (all ready units of that type attack), then its target.
	var drinks := []  # B7: Goblins drink: yours if you said so, the boss's when it's losing
	if drink_order:
		Units.drink(army, drinks, "You")
	drink_order = false
	if Units.has_goblins(enemy_army) and Units.ai_drinks(enemy_hp, Shop.boss_hp(boss_level), player_hp,
			Rules.PLAYER_HP + upgrades["max_hp"]):
		Units.drink(enemy_army, drinks, Units.title(boss_name()))
	write_log(drinks)
	if barrier_pending:  # B5: you didn't pick: your priciest troop gets the barrier
		barrier_pending = false
		var shielded := Units.ai_barrier(army)
		if shielded != null:
			var log := []
			Units.give_barrier(shielded, log, "Pietr")
			write_log(log)
	if Rules.can_sell_hp(chips["you"], player_hp):
		sell_hp()  # B1: you didn't click it, so the game does (or you'd lose on chips)
	var you_first := fight_count % 2 == 0  # who strikes first alternates every fight
	fight_count += 1

	phase = "fighting"
	pending_artefact = null
	waiting_card = null
	auto_fight = false
	field.new_units = []  # the boss's new troops stop glowing
	fresh_troops = {}  # #3: they stay now
	chosen_group = []
	var first := "You strike" if you_first else "%s strikes" % Units.title(boss_name())
	var lines := ["--- Fight! ---", "%s first this time. Click one of your troops, then its target." % first]

	Units.begin_fight(army, enemy_army, poison, lines)  # troops still charging sit this one out
	write_log(lines)
	sfx.play("fight_start")
	fight_side = "you" if you_first else "enemy"
	refresh()
	var token := fight_token  # New game during the pause below cancels this fight
	await wait(0.6)
	next_attack(token)


func next_attack(token: int) -> void:
	# Whose group attack is next: yours (wait for clicks, unless Auto) or the boss's.
	if token != fight_token:
		return  # back to the menu mid-fight
	var mine := Units.ready_groups(army)
	var theirs := Units.ready_groups(enemy_army)
	if enemy_hp <= 0 or player_hp <= 0 or (mine.is_empty() and theirs.is_empty()):
		end_fight()
		return
	if (fight_side == "you" and mine.is_empty()) or (fight_side == "enemy" and theirs.is_empty()):
		fight_side = Units.other_side(fight_side)  # nobody left to act on this side
	if fight_side == "you" and not auto_fight:
		choosing = true
		refresh()
		return
	var choice := Units.ai_choice(army, enemy_army) if fight_side == "you" \
			else Units.ai_choice(enemy_army, army)
	play_group(choice[0], choice[1], token)


func play_group(units: Array, target: Variant, token: int) -> void:
	# Every unit of the group attacks the target, until it falls (the rest stay ready for a
	# later turn), all at once: one combined smash with one damage number per victim and
	# one log line. Then it's the other side's turn.
	choosing = false
	chosen_group = []
	var defenders := enemy_army if fight_side == "you" else army
	# Remember where everyone stood and how healthy they were, to show the damage after
	var spots := field.compute_spots()
	var old_hp := {}
	for other in army + enemy_army:
		old_hp[other] = other.hp
	var old_player_hp := player_hp
	var old_enemy_hp := enemy_hp
	var log := []
	var acted := []
	for unit in units:
		if target is Unit and not target in defenders:
			break  # it has fallen: the others weren't needed
		if not unit in army and not unit in enemy_army:
			continue  # died on the way (poison)
		run_turn(unit, target, log)
		acted.append(unit)
		if enemy_hp <= 0 or player_hp <= 0:
			break
	field.marked = null
	refresh()
	if not log.is_empty():
		log = combine_log(log, acted.size() > 1)
		write_log(log)
		play_turn_sounds(log)
		field.marked = spots[acted[0]] if not acted.is_empty() and spots.has(acted[0]) else null
		var damage_at := {}  # spot -> damage: a stack shows one number for the whole crowd
		for other in old_hp:
			if other.hp < old_hp[other] and spots.has(other):
				damage_at[spots[other]] = damage_at.get(spots[other], 0) + old_hp[other] - other.hp
		for spot in damage_at:
			field.float_damage(spot, damage_at[spot], speed)
		if player_hp < old_player_hp:
			field.float_damage(BattleField.PLAYER_HERO_SPOT, old_player_hp - player_hp, speed)
		if enemy_hp < old_enemy_hp:
			field.float_damage(BattleField.ENEMY_HERO_SPOT, old_enemy_hp - enemy_hp, speed)
		await get_tree().create_timer(TURN_DELAY / speed).timeout
	if token != fight_token:
		return
	fight_side = Units.other_side(fight_side)
	next_attack(token)


func run_turn(unit: Unit, target: Variant, log: Array) -> void:
	# One unit's turn (target: what it attacks, see Units.unit_turn), without showing it.
	if unit in army:
		var result := Units.unit_turn(unit, army, enemy_army, enemy_hp, boss_name(), log, poison, "you", target)
		enemy_hp = result[0]
		chips["you"] += result[1]  # chips dropped by enemy units yours killed
	else:
		player_hp = Units.unit_turn(unit, enemy_army, army, player_hp, "you", log, poison, "enemy", target)[0]


func combine_log(lines: Array, many: bool) -> Array:
	# A group attack's log in a few lines: "Gnomes smash Swarm of Bees: 4 hits, 12 damage!"
	# instead of one line per hit. many: several units attacked (else one unit hit several
	# targets of the same kind, like the wheel). Repeated lines get a count, and only the latest poison
	# count of each target is kept.
	var hit := RegEx.create_from_string("^(.+?) hits (.+?) for (\\d+) damage[.!](.*)$")
	var poisoned := RegEx.create_from_string("^(.+?) (?:is|are) poisoned! \\(")
	var out := []    # [kind, key, text]
	var where := {}  # key -> index in out
	var hits := {}   # key -> [attacker, target, count, damage, extra]
	var repeats := {}
	for line in lines:
		var m := hit.search(line)
		var key: String = line
		if m:
			key = "hit|%s|%s" % [m.get_string(1), m.get_string(2)]
			if not hits.has(key):
				hits[key] = [m.get_string(1), m.get_string(2), 0, 0, m.get_string(4).strip_edges()]
			hits[key][2] += 1
			hits[key][3] += int(m.get_string(3))
		else:
			var p := poisoned.search(line)
			if p:
				key = "poison|" + p.get_string(1)
		if where.has(key):
			repeats[key] = repeats.get(key, 1) + 1
			if key.begins_with("poison|"):
				out[where[key]] = line  # the latest count
			continue
		where[key] = out.size()
		out.append(line)
	for key in where:
		if hits.has(key):
			var h: Array = hits[key]
			if h[2] == 1:
				continue  # a single hit keeps its own line
			var who: String = plural(h[0]) if many else h[0]
			var whom: String = h[1] if many else plural(h[1])
			var text := "%s smash %s: %d hits, %d damage!" % [who, whom, h[2], h[3]]
			if h[4] != "":
				text += " " + h[4]
			out[where[key]] = text
		elif repeats.get(key, 1) > 1 and not key.begins_with("poison|"):
			out[where[key]] = "%s (x%d)" % [out[where[key]], repeats[key]]
	return out


func plural(unit_name: String) -> String:
	# Units.title-style plural for log lines: Gnome -> Gnomes, Swarm of Bees -> Swarms of Bees.
	if " of " in unit_name:
		var parts := unit_name.split(" of ", true, 1)
		return parts[0] + "s of " + parts[1]
	return unit_name + "s"


func fight_automatically() -> void:
	# The Auto button: the AI picks your attacks for the rest of this fight.
	auto_fight = true
	if choosing:
		next_attack(fight_token)


func choose_group(unit: Unit) -> void:
	# Your turn: you clicked one of your ready troops. Troops with an area or automatic
	# attack go at once; the others wait for you to click a target.
	var group: Array = Units.ready_groups(army).get(unit.name, [])
	if group.is_empty():
		return
	sfx.play("card_select")
	var options := Units.targets(unit, enemy_army)
	if not Units.needs_target(unit) or options.is_empty():
		play_group(group, null, fight_token)
		return
	if options == [Units.HERO]:  # nobody left to fight: straight at the enemy hero
		play_group(group, Units.HERO, fight_token)
		return
	chosen_group = group
	refresh()


func choose_target(target: Variant) -> void:
	# Your turn: you clicked an enemy troop (or the enemy hero) for your chosen troops.
	if chosen_group.is_empty() or not target in Units.targets(chosen_group[0], enemy_army):
		return
	play_group(chosen_group, target, fight_token)


func attack_targets() -> Array:
	# What the field outlines in red: the targets your chosen troops can attack.
	if not choosing or chosen_group.is_empty():
		return []
	return Units.targets(chosen_group[0], enemy_army)


func play_turn_sounds(log: Array) -> void:
	# At most two sounds per turn: the action (hit, wheel, throw...), then what came of it.
	var text := "\n".join(PackedStringArray(log))
	for pair in turn_sounds:
		if pair[0].search(text):
			sfx.play(pair[1])
			break
	for pair in outcome_sounds:
		if pair[0].search(text):
			sfx.play(pair[1], 0.3 / speed)
			break


func end_fight() -> void:
	field.marked = null
	if player_hp > 0 and enemy_hp > 0:  # poisoned heroes suffer at the end of a fight
		var log := []
		var hps := Units.poison_heroes(poison, player_hp, enemy_hp, boss_name(), log)
		if player_hp > hps[0]:
			field.float_damage(BattleField.PLAYER_HERO_SPOT, player_hp - hps[0], speed)
		if enemy_hp > hps[1]:
			field.float_damage(BattleField.ENEMY_HERO_SPOT, enemy_hp - hps[1], speed)
		player_hp = hps[0]
		enemy_hp = hps[1]
		write_log(log)
	var settle := []
	Units.end_of_fight(army, enemy_army, settle)  # insults wear off, walls crumble
	write_log(settle)
	# Out of chips ends the run even if the boss fell in the same fight:
	# you couldn't post the blinds against the next boss
	if chips["you"] == 0:
		finish(["You're out of chips. Game over!"])
	# The boss is beaten at 0 HP, or when it has no chips left to bet
	elif enemy_hp <= 0 or chips["enemy"] == 0:
		var log := []
		if enemy_hp > 0:
			log.append("%s is out of chips!" % Units.title(boss_name()))
		boss_defeated(log)
	elif player_hp <= 0:
		finish(["You have been defeated. Game over!"])
	else:
		start_poker_game()


func boss_defeated(log: Array) -> void:
	var loot := Shop.boss_loot(boss_level)
	chips["you"] += loot
	if Shop.is_final_boss(boss_level):
		log.append("The FINAL boss of biome %d is defeated! You win the biome!" % Shop.biome(boss_level))
		profile.final_wins += 1
	else:
		log.append("Boss %d defeated!" % boss_level)
	log.append("You loot %d chips." % loot)
	profile.best_boss = max(profile.best_boss, boss_level)
	profile.save()
	write_log(log)
	sfx.play("boss_defeated")
	sfx.play("essence", 1.2)
	show_victory(loot)


func show_victory(loot: int) -> void:
	# C5: a victory screen, away from the battlefield: what you won and how it went. Then the
	# boss reward (unlock a variant) and the map.
	phase = "victory"
	open_popup("")
	var title := make_label(popup_box, 44, true, "VICTORY!")
	title.add_theme_color_override("font_color", Color.GOLD)
	title.add_theme_color_override("font_outline_color", Color("#5d4037"))
	title.add_theme_constant_override("outline_size", 8)
	var who := "The FINAL boss, %s," % Units.title(boss_name()) if Shop.is_final_boss(boss_level) \
			else "%s (boss %d of %d)" % [Units.title(boss_name()), Shop.boss_in_biome(boss_level), Shop.BOSSES_PER_BIOME]
	make_label(popup_box, 18, true, "%s is defeated!" % who)
	if Shop.is_final_boss(boss_level):
		make_label(popup_box, 16, false, "You win biome %d!" % Shop.biome(boss_level))
	var loot_label := make_label(popup_box, 22, true, "Loot: +%d chips" % loot)
	loot_label.add_theme_color_override("font_color", Color("#ffca28"))
	var standing := Units.troop_count(army)
	make_label(popup_box, 15, false, "Poker games: %d   ·   Your HP: %d / %d   ·   Troops still standing: %d" % [
			game_number - boss_first_game, player_hp, Rules.PLAYER_HP + upgrades["max_hp"], standing])
	var go := make_button(popup_box, "Continue", after_victory)
	go.custom_minimum_size = Vector2(220, 44)
	refresh()


func after_victory() -> void:
	close_popup()
	show_unlock_reward()


func show_unlock_reward() -> void:
	# Part B #2: the boss reward: unlock one of two locked variants for chips, or skip. Then
	# the map.
	reward_offer = TroopDeck.unlock_offer(hero_key, unlocked)
	var offer := reward_offer
	if offer.is_empty():
		after_reward()
		return
	phase = "reward"
	refresh()
	open_popup("Boss reward: unlock one variant (for this run)")
	make_label(popup_box, 13, false, "It goes into your collection: add it to your deck at a shop or an oasis.")
	for card in offer:
		var price := TroopDeck.unlock_price(card)
		var button := make_button(popup_box, "%s  (%s variant)\nATK %d  ·  HP %d  ·  %d mana  ·  unlock: %d chips" % [
				card["name"], card["base"], card.get("bite", card["attack"]), card["hp"], card["cost"], price],
				func():
					close_popup()
					var log := []
					chips["you"] = TroopDeck.unlock(card, chips["you"], unlocked, log)
					write_log(log)
					sfx.play("chips")
					after_reward())
		button.custom_minimum_size.x = 440
		DeckScreen.shine_button(button, card)
		button.disabled = chips["you"] <= price
	make_button(popup_box, "No thanks", func():
		close_popup()
		after_reward())


func after_reward() -> void:
	next_boss()


func start_next_boss() -> void:
	army.clear()
	enemy_army.clear()
	mana = 0
	enemy_mana = 0
	player_hp = Rules.PLAYER_HP + upgrades["max_hp"]
	enemy_hp = Shop.boss_hp(boss_level)
	chips["enemy"] = Shop.boss_chips(boss_level)  # each boss brings more chips
	var who := "The FINAL boss" if Shop.is_final_boss(boss_level) else "Boss %d" % boss_level
	var lines := ["%s appears with %d chips and %d HP!" % [who, chips["enemy"], enemy_hp]]
	if boss_level > 1:  # a fresh stake for every new boss
		chips["you"] += Shop.NEW_BOSS_CHIPS
		lines.append("A new challenger! You get %d chips to stake." % Shop.NEW_BOSS_CHIPS)
		sfx.play("chips_big")
	write_log(lines)
	start_deployment()


func finish(log: Array) -> void:
	phase = "over"
	profile.best_boss = max(profile.best_boss, boss_level)
	profile.save()
	log.append("Click Menu to go back to the main menu.")
	write_log(log)
	sfx.play("game_over")
	refresh()


# ---------- Drawing ----------

func refresh() -> void:
	menu_background.visible = phase in ["menu", "choose", "deckbuild", "oasis", "victory", "reward"]
	shop_background.visible = phase == "shop"
	overlay.color.a = 0.2 if menu_background.visible or shop_background.visible else 0.6  # let the scene show
	var phase_text: String = {"menu": "Main menu", "choose": "Choose your hero", "map": "World map",
		"deckbuild": "Build your deck",
		"deploy": "Play cards from your hand, then Deal hand",
		"dealing": "Dealing...", "betting": hand.street_name().capitalize() if hand else "",
		"build": "Build your hand", "buy": "Play cards, then Fight!",
		"fighting": fight_hint(),
		"shop": "Visit the Shop", "oasis": "Oasis", "reward": "Boss reward", "victory": "Victory!", "over": "Game over"}[phase]
	var boss_text := "FINAL BOSS" if Shop.is_final_boss(boss_level) else \
			"Boss %d/%d" % [Shop.boss_in_biome(boss_level), Shop.BOSSES_PER_BIOME]
	status_label.text = "Biome %d   ·   %s   ·   Hand %d   ·   %s" % [Shop.biome(boss_level),
			boss_text, game_number, phase_text]

	enemy_bar.set_hp(enemy_hp, Shop.boss_hp(boss_level))
	player_bar.set_hp(player_hp, Rules.PLAYER_HP + upgrades["max_hp"])
	badges["enemy chips"].set_value(chips["enemy"])
	badges["enemy mana"].set_value(enemy_mana)
	badges["you chips"].set_value(chips["you"])
	badges["you mana"].set_value(mana)
	badges["pot"].set_value(hand.pot if hand else 0)
	var betting_now: bool = hand != null and not hand.betting_done and not enemy_bet.is_empty() \
			and enemy_bet["street"] == hand.street
	enemy_pile.show_bet(enemy_bet["size"] if betting_now else "", enemy_bet.get("amount", 0))

	if your_deck != null:  # B1: dead troops' cards go to the graveyard
		your_deck.bury(army)
		boss_deck.bury(enemy_army)
	for pile in troop_piles.values():
		pile.queue_redraw()
	update_boss_panel()
	preview = {}
	if phase == "buy" and not busy and not (army.is_empty() and enemy_army.is_empty()):
		preview = Units.preview_fight(army, enemy_army, fight_count % 2 == 0, poison, player_hp,
				enemy_hp, boss_name())
	update_card_flags()
	update_hand_label()
	update_buttons()
	update_artefacts()
	discover(enemy_army.map(func(unit): return unit.name))  # seen on the boss's side
	field.refresh()


func update_boss_panel() -> void:
	# B4: the boss's stats, top right, with its bonuses (part B #11).
	if boss_deck == null or phase in ["menu", "choose", "deckbuild"]:
		boss_stats_label.text = ""
		return
	var lines := []
	lines.append("FINAL BOSS" if Shop.is_final_boss(boss_level) else
			"Boss %d of %d" % [Shop.boss_in_biome(boss_level), Shop.BOSSES_PER_BIOME])
	lines.append("Biome %d" % Shop.biome(boss_level))
	lines.append("Max HP %d" % Shop.boss_hp(boss_level))
	lines.append("Hand mana: %d%%" % Rules.BOSS_MANA_RATE)
	lines.append("Troops %d / %d" % [Units.troop_count(enemy_army), boss_cap()])
	var bonus := Shop.boss_upgrades(boss_level)  # B11: what this boss has on top
	var parts := PackedStringArray()
	if bonus.get("unit_hp_pct", 0):
		parts.append("units +%d%% HP" % bonus["unit_hp_pct"])
	if bonus.get("unit_atk_pct", 0):
		parts.append("+%d%% ATK" % bonus["unit_atk_pct"])
	if bonus.get("mushroom", 0):
		parts.append("Mushroom")
	if bonus.get("extra_cards", 0):
		parts.append("+%d rare cards" % bonus["extra_cards"])
	lines.append("Bonuses: " + (", ".join(parts) if not parts.is_empty() else "none"))
	boss_stats_label.text = "\n".join(PackedStringArray(lines))


func fight_hint() -> String:
	if not choosing:
		return "Fight!"
	if chosen_group.is_empty():
		return "Your turn: click one of your troops"
	return "Click a target for your %s (%d)" % [chosen_group[0].name, chosen_group.size()]


# ---------- Cards on screen ----------

func timed(seconds: float) -> float:
	# Animation times follow the speed setting (x1, x2, x5).
	return seconds / speed


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func all_views() -> Array:
	return enemy_views + board_views + player_views


func deck_spot() -> Vector2:
	return deck.global_position + Vector2(3, 3)


func shown_cards() -> Array:
	# Your cards and the table cards that are face up on screen right now
	# (the game may already know the next card while it's still flying in).
	var cards := []
	for view in player_views + board_views:
		if view.card != null and view.face_up:
			cards.append(view.card)
	return cards


func present(log: Array) -> void:
	# Shows what just happened: the log lines first, then the cards catch up.
	write_log(log)
	log.clear()
	refresh()
	await animate_cards()


func wanted_cards() -> Array:
	# What each spot should show now: [view, card, face up], in dealing order.
	var reveal := hand.betting_done and hand.folded == null  # showdown
	var wanted := []
	for i in 2:
		wanted.append([player_views[i], hand.hole["you"][i], true])
		wanted.append([enemy_views[i], hand.hole["enemy"][i], reveal])
	for i in 5:
		wanted.append([board_views[i], hand.board[i] if i < hand.board.size() else null, true])
	return wanted


func animate_cards() -> void:
	# Makes the screen match the game, one step at a time: new cards fly in from the
	# deck face down, one after another, then the ones you may see turn over.
	var arriving := []
	for want in wanted_cards():
		var view: CardView = want[0]
		if want[1] != null and view.card == null:
			view.card = want[1]
			arriving.append(view)
	for view in arriving:
		view.fly_in(deck_spot(), timed(DEAL_TIME))
		sfx.play("card_deal")
		await wait(timed(DEAL_GAP))
	if not arriving.is_empty():
		await wait(timed(DEAL_TIME - DEAL_GAP))  # the last card lands
	for want in wanted_cards():
		var view: CardView = want[0]
		if view.card != null and view.face_up != want[2]:
			sfx.play("card_flip")
			await view.flip(want[2], timed(FLIP_TIME))
	update_card_flags()
	update_hand_label()


func clear_cards() -> void:
	# The last poker game's cards fade away before the next deal.
	var any := false
	for view in all_views():
		if view.card != null:
			view.clear_away(timed(CLEAR_TIME))
			any = true
	if any:
		await wait(timed(CLEAR_TIME + 0.1))


func update_card_flags() -> void:
	# Selection, glow and clicking follow the game (the cards themselves don't move here).
	best_cards = Rules.best_scoring_hand(shown_cards(), hero_key) if not shown_cards().is_empty() else []
	var winning_cards := []  # after a showdown: the cards that make the winner's hand, outlined
	if hand and hand.betting_done and hand.folded == null and hand.winner in ["you", "enemy"]:
		var best := Rules.best_hand(hand.hole[hand.winner] + hand.board)
		winning_cards = Rules.scoring_cards(best, Rules.hand_type(best))  # a pair: just the pair
	var can_pick := phase == "build" and not busy
	for view in all_views():
		var mine: bool = not view in enemy_views
		var has_card: bool = view.card != null and view.face_up
		view.set_selected(has_card and view.card in selected)
		view.glow = has_card and mine and view.card in best_cards
		view.set_clickable(can_pick and mine and has_card)
		view.mark = Color(0, 0, 0, 0)
		if view.card in winning_cards and view.face_up:  # the winning poker hand
			view.mark = Color("#66ff66") if hand.winner == "you" else Color("#ff3030")
		# Folded cards turn grey (self_modulate: clear_away animates modulate)
		var folder = hand.folded if hand else null
		var folded: bool = (folder == "you" and view in player_views) or (folder == "enemy" and view in enemy_views)
		view.self_modulate = Color(0.45, 0.45, 0.45) if folded else Color.WHITE
		view.queue_redraw()
	var coming := hand.upcoming_board() if hand and hand.revealed and not hand.betting_done else []
	for i in 5:
		var view: CardView = board_views[i]
		var shown := 5 - coming.size()
		view.set_ghost(coming[i - shown] if i >= shown and view.card == null else null)


func charge_summary(units: Array) -> String:
	# "5 attack, 2 charging": who will act in the next fight (F6)
	var ready := units.filter(func(u): return Units.fights_until_attack(u) == 1).size()
	var text := "%d attack" % ready
	if ready < units.size():
		text += ", %d charging" % (units.size() - ready)
	return text


func update_hand_label() -> void:
	var text := ""
	if pending_artefact != null:
		text = "%s: click one of your back-row troops" % pending_artefact.name
	elif waiting_card != null and not TroopDeck.is_troop(waiting_card):
		text = "%s: click one of your troops. Card again: cancel" % waiting_card["name"]
	elif waiting_card != null:
		text = "Field full: click a troop to boost it with %s (green tag: what it gets). Card again: cancel" % 				waiting_card["name"]
	elif barrier_pending and phase == "buy" and not army.is_empty():
		text = "Your Ace won the pot: click one of your troops to give it a barrier for the next fight (else your priciest gets it)"
	elif phase == "deploy":
		text = "Spend your starting mana on cards from your hand, then Deal hand"
		if not fresh_troops.is_empty():
			text += "\nClick a troop you played (dashed outline) to take it back or move it"
	elif phase == "build":
		if selected.is_empty():
			text = "Click 1 to 5 cards to build your hand"
		else:
			var scored := Rules.score_hand(selected)
			text = "%s: +%d mana" % [scored[0].capitalize(), hand_mana(selected)]
			var extras := []
			if hero_key == "goblin_king" and scored[0] in Rules.PAIR_HANDS:
				extras.append("x%d pairs (Goblin King)" % Rules.PAIR_MULTIPLIER)
			if pot_bonus() > 0:
				extras.append("pot bonus +%d" % pot_bonus())
			if upgrades["mana_bonus"] > 0:
				extras.append("+%d%% Combat Training" % upgrades["mana_bonus"])
			if not extras.is_empty():
				text += " (%d %s)" % [scored[1], ", ".join(extras)]
	elif phase == "buy" and not army.is_empty():
		text = "Next fight: %s  ·  %s: %s" % [charge_summary(army), Units.title(boss_name()),
				charge_summary(enemy_army)]
		if not preview.is_empty():  # #4: an estimate (the tooltip says so)
			text = "Your damage next fight: ~%d  ·  Boss: ~%d     (%s  ·  boss: %s)" % [
					roundi(preview["you"]), roundi(preview["enemy"]), charge_summary(army),
					charge_summary(enemy_army)]
		if not fresh_troops.is_empty():  # #3: players didn't know they could
			text += "\nClick a troop you just played (dashed outline) to take it back or move it, before Fight!"
	elif phase == "betting":
		var cards := shown_cards()
		if not cards.is_empty():
			var best := Rules.best_hand(cards) if cards.size() >= 5 else cards
			text = "Best hand so far: %s" % Rules.hand_type(best)
	hand_label.text = text
	hand_label.tooltip_text = "An estimate: the next fight played %d times with the Auto button's picks for both sides.\nThe numbers on the troops are the order they'd attack in. Your own picks (and luck) can change it." % 			Units.PREVIEW_TRIES if not preview.is_empty() else ""


func bet_word() -> String:
	# "Bet" when nobody has put chips in this betting round yet, else "Raise to"
	var nothing_in: bool = hand.street_bets["you"] == 0 and hand.street_bets["enemy"] == 0
	return "Bet" if nothing_in else "Raise to"


func update_raise_button() -> void:
	if hand != null:
		raise_button.text = "%s %d" % [bet_word(), int(raise_slider.value)]


func update_buttons() -> void:
	var your_turn := phase == "betting" and hand != null and hand.to_act == "you" and not busy
	var can_raise := your_turn and hand.can_raise("you")
	var can_check := hand == null or hand.can_check("you")
	call_button.text = "Check" if can_check else "Call %d" % hand.to_call("you")
	for option in bet_buttons:
		# "Bet 20" or "Raise to 60" (No-Limit wording: the total you put in this round),
		# under the size name, and how much of your chips it costs
		var text: String = option.capitalize()
		if can_raise:
			var cost: int = hand.to_call("you") + hand.raise_amount("you", option)
			text += "\n%s %d  (%d%%)" % [bet_word(), hand.raise_to("you", option),
					round(100.0 * cost / max(1, chips["you"]))]
		bet_buttons[option].text = text
		bet_buttons[option].disabled = not can_raise
	# The custom amount: any total from the minimum raise up to all-in
	raise_box.visible = phase == "betting"  # takes no room outside the betting
	raise_box.modulate.a = 1.0 if can_raise else 0.0  # keeps its place while betting
	raise_slider.editable = can_raise
	raise_button.disabled = not can_raise
	if can_raise:
		var limits: Array = hand.raise_limits("you")
		raise_slider.min_value = limits[0]
		raise_slider.max_value = limits[1]
		raise_slider.step = 1
		raise_slider.value = clamp(raise_slider.value, limits[0], limits[1])
		update_raise_button()
	fold_button.disabled = not your_turn
	call_button.disabled = not your_turn
	confirm_button.disabled = busy or not (phase == "build" and not selected.is_empty())
	best_button.disabled = busy or phase != "build" or best_cards.is_empty()
	deal_button.visible = phase == "deploy"  # gone once the boss fight is under way
	deal_button.disabled = busy
	fight_button.disabled = busy or phase != "buy"
	auto_button.disabled = not (phase == "fighting" and choosing)
	sell_button.visible = phase in ["build", "buy"] and Rules.can_sell_hp(chips["you"], player_hp)
	sell_button.disabled = busy
	drink_button.visible = phase == "buy" and Units.has_goblins(army)
	drink_button.text = "Goblins drink!\n(click: sober)" if drink_order else "Drink!"
	graveyard_button.visible = your_deck != null and phase in ["deploy", "dealing", "betting", "build", "buy", "fighting"]
	graveyard_button.text = "Bought back" if bought_back else "Graveyard: buy back"
	graveyard_button.disabled = busy or phase != "buy" or bought_back or your_deck == null \
			or your_deck.graveyard.is_empty()
	new_game_button.disabled = busy
	var shopping := phase in ["deploy", "buy"] and not busy

	trouble_button.disabled = not TROUBLE_ENABLED or not shopping or trouble_wait > 0 \
			or overlay.visible
	trouble_button.text = "Look for Trouble!" if trouble_wait == 0 else \
			"Look for Trouble\n(ready in %d hands)" % trouble_wait
	update_unit_row()


# ---------- Look for Trouble ----------

func open_trouble() -> void:
	# Three face-down cards: click one. Highest of the three wins.
	trouble_cards = Trouble.deal()
	open_popup("Look for Trouble: pick a card! The highest of the three wins.")
	make_label(popup_box, 13, false, "Win: +%d mana, +%d chips, all your HP back.   Lose: your whole army runs away."
			% [Trouble.WIN_MANA, Trouble.WIN_CHIPS])
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	popup_box.add_child(row)
	trouble_views = []
	for i in 3:
		var spot := Control.new()
		spot.custom_minimum_size = CardView.CARD_SIZE + Vector2(0, 34)  # room to lift the card
		row.add_child(spot)
		var view := CardView.new()
		view.position = Vector2(0, 34)
		spot.add_child(view)
		view.show_card(trouble_cards[i], false)
		view.set_clickable(true)
		view.clicked.connect(func(_v): pick_trouble(i))
		trouble_views.append(view)
	refresh()


func pick_trouble(pick: int) -> void:
	if trouble_views.is_empty() or not trouble_views[0].clickable:
		return  # already picked
	for view in trouble_views:
		view.set_clickable(false)
	trouble_views[pick].set_selected(true)
	var log := []
	var won := Trouble.resolve(trouble_cards, pick, army, log)
	for view in trouble_views:
		sfx.play("card_flip")
		await view.flip(true, timed(FLIP_TIME))
	trouble_wait = Trouble.COOLDOWN
	if won:
		mana += Trouble.WIN_MANA
		chips["you"] += Trouble.WIN_CHIPS
		player_hp = Rules.PLAYER_HP + upgrades["max_hp"]
		sfx.play("pot_win")
	else:
		sfx.play("death")
	write_log(log)
	make_label(popup_box, 16, true, "You win!" if won else "Your army ran away...")
	make_button(popup_box, "Continue", func():
		close_popup()
		refresh())
	refresh()


func update_unit_row() -> void:
	# Your hand (D2): up to 6 cards, played before a fight with mana. Rebuilt only when
	# what it shows changes (refresh runs on every unit's turn).
	var shopping := phase in ["deploy", "buy"] and not busy
	var cards: Array = TroopDeck.display_order(your_deck.hand) if your_deck != null else []
	var key := "%s|%s|%d|%s|%s|%s" % [phase, shopping, mana, cards.map(func(c): return c["name"]),
			Units.field_full(army, your_cap()), waiting_card != null]
	if your_deck != null:
		key += "|%d|%d" % [your_deck.draw_pile.size(), your_deck.played.size()]
	if key == unit_row_key:
		return
	unit_row_key = key
	for child in unit_row.get_children():
		unit_row.remove_child(child)
		child.queue_free()
	if your_deck == null:
		return
	# Troops first, then effect cards, with a labelled divider between them (#7)
	var troops := cards.filter(func(c): return TroopDeck.is_troop(c))
	var effects := cards.filter(func(c): return not TroopDeck.is_troop(c))
	for card in troops:
		unit_row.add_child(make_hand_card(card, shopping))
	if not troops.is_empty() and not effects.is_empty():
		unit_row.add_child(make_hand_divider())
	for card in effects:
		unit_row.add_child(make_hand_card(card, shopping))


func make_hand_divider() -> Control:
	# A gold line with "EFFECTS" written up it, between the troop and effect cards of your hand.
	var divider := Control.new()
	divider.custom_minimum_size = Vector2(22, HandCard.SIZE.y)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	divider.draw.connect(func():
		var colour: Color = TroopDeck.SECTION_COLOURS["effect"]
		divider.draw_line(Vector2(4, 4), Vector2(4, HandCard.SIZE.y - 4), colour, 2)
		var font := divider.get_theme_default_font()
		divider.draw_set_transform(Vector2(18, HandCard.SIZE.y / 2 + 30), -PI / 2)
		divider.draw_string(font, Vector2.ZERO, "EFFECTS", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, colour)
		divider.draw_set_transform(Vector2.ZERO))
	return divider


func make_hand_card(card: Dictionary, shopping: bool) -> Button:
	# One card of your hand (#5: HandCard draws it like a card); click to play it.
	var troop := TroopDeck.is_troop(card)
	var button := HandCard.new(card, upgraded(card) if troop else card)
	button.pressed.connect(func(): play_card(card))
	var playable := troop
	if not troop:  # the Potion needs a troop of yours; the others their own rules
		playable = army.any(func(u): return u.ability != "wall") if card["target"] != null \
				else Effects.can_play(card, mana, "you", armies(), chips)
	button.disabled = not shopping or mana < card["cost"] or not playable
	if button.disabled:
		button.modulate.a = 0.45
	if card == waiting_card:
		button.modulate = Color(1.4, 1.2, 0.5)  # waiting for you to click a troop
	elif not button.disabled and not Units.field_full(army, your_cap()):
		# F8: troops you can still summon glow, so you don't forget
		var glow := button.create_tween().set_loops()
		glow.tween_property(button, "self_modulate", Color(1.5, 1.35, 0.7), 0.6)
		glow.tween_property(button, "self_modulate", Color.WHITE, 0.6)
	return button


# ---------- Message log ----------

func setup_log_styles() -> void:
	# [pattern, colour, bold, background]. Later styles win where they overlap.
	# Your troops in green, the boss and its troops in purple
	log_styles.clear()
	var unit_names := PackedStringArray()
	for t in Units.HEROES[hero_key]["units"]:
		unit_names.append(t["name"])
	var enemy_names := PackedStringArray([boss_label()])
	for t in Units.HEROES[boss_key]["units"]:
		enemy_names.append(t["name"])
	var styles := [
		["^--- .* ---$", "#ffffff", true, "#30363d"],
		["\\b(" + "|".join(PackedStringArray(Rules.HAND_ORDER)) + ")\\b", "#79c0ff", true, ""],
		["(10|[2-9JQKA])[♥♦]", "#ff8a80", false, ""],
		["\\b(" + "|".join(unit_names) + ")\\b", "#56d364", false, ""],
		["\\b(" + "|".join(enemy_names) + ")\\b", "#d2a8ff", false, ""],
		["\\d+ chips|pot of \\d+|Blinds", "#e3b341", false, ""],
		["\\+\\d+ mana", "#64b5f6", true, ""],
		["\\d+ damage", "#ff7b72", true, ""],
		["\\(rolled [^)]*\\)", "#f2cc60", false, ""],
		["Super effective!|rises from the ashes|has fallen!|hiccups|launches the wheel!|" +
			"rolls the wheel down the Kondor's back!|did not survive|" +
			"lunges across the battlefield|Chomp!|Forward March!", "#ffa657", true, ""],
		["You win!|Game over!", "#000000", true, "#ffd700"],
		["\\bshop\\b", "#e3b341", true, ""],
	]
	for style in styles:
		var regex := RegEx.new()
		regex.compile("(?i)" + style[0])
		log_styles.append({"regex": regex, "colour": style[1], "bold": style[2], "bg": style[3]})


func write_log(lines: Array) -> void:
	# Newest line at the top: every line goes above the previous ones.
	if lines.is_empty():
		return
	for line in lines:
		log_lines.push_front(colour_line(line))
	log_lines.resize(min(log_lines.size(), MAX_LOG_LINES))
	log_box.text = "\n".join(PackedStringArray(log_lines))
	log_box.scroll_to_line(0)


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
