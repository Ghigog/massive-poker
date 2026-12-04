extends SceneTree
# Headless smoke test: plays 4 runs with a dumb bot (alternating heroes). A run stops after
# MAX_BOSS bosses so the test stays quick (scripts/tests/smoke.sh: under 3 minutes).
const MAX_BOSS := 3
var main
var runs := 0
var frames := 0
var artefacts_used := 0
var dwarf_visits := 0
var lens_uses := 0
var decks_built := 0
var cards_bought := 0
var trouble_uses := 0
var walls_raised := 0
var reinforces := 0
var group_attacks := 0
var auto_fights := 0
var streets_seen := {}  # betting rounds the bot got to act in (all 4 should come up)

func _initialize():
	Engine.time_scale = 50
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)

func check_cap():
	# C1: never more than MAX_TROOPS troops a side (walls don't count)
	assert(Units.troop_count(main.army) <= Units.MAX_TROOPS, "too many troops on your side")
	assert(Units.troop_count(main.enemy_army) <= Units.MAX_TROOPS, "too many troops on the boss's side")


func _process(_delta):
	frames += 1
	if frames > 200000:
		print("frame limit hit")
		return true
	main.speed = 5
	if main.busy:
		return false  # cards are animating
	match main.phase:
		"menu":
			if main.profile == null:  # a throwaway profile, deleted at the end
				main.profile = Profile.create("autotest_bot")
			main.new_game()
		"deckbuild":  # D1: swap a card or two, then Done (exactly 20 different cards)
			var screen: DeckScreen = main.deck_screen
			assert(screen.visible, "the deck screen should be open")
			assert(screen.chosen.size() == TroopDeck.DECK_SIZE, "the default deck should be full")
			var outside: Array = screen.collection.filter(func(c): return not c in screen.chosen)
			if randf() < 0.7 and not outside.is_empty():
				screen.toggle(screen.chosen.pick_random())
				assert(screen.done_button.disabled, "Done needs exactly 20 cards")
				screen.toggle(outside.pick_random())
			screen.finish()
			assert(TroopDeck.valid_deck(main.your_cards, main.hero_key), "the deck should be valid")
			decks_built += 1
		"choose":
			main.choose_hero(["pietr", "goblin_king"][runs % 2])  # take turns
		"map":
			if main.boss_level > MAX_BOSS:  # far enough: end the run here
				main.finish(["Smoke test: boss limit reached."])
				return false
			if main.world_map.state == "choosing":
				main.world_map.travel(main.world_map.choices().pick_random())
		"deploy":  # spend the starting mana on anything in the deck, then Deal hand
			assert(main.deal_button.visible, "Deal hand should show during deployment")
			var types: Array = main.your_deck.card_types()
			if randf() < 0.5:  # Shift+click: as many as the mana allows
				main.buy_in_row(types[0], types[0]["rows"][0], true)
				assert(main.mana < types[0]["cost"] or Units.field_full(main.army), "buy max should spend the mana")
			while main.mana >= types[0]["cost"] and not Units.field_full(main.army):
				var t: Dictionary = types.filter(func(x): return x["cost"] <= main.mana).pick_random()
				main.buy_in_row(t, t["rows"][0])
			check_cap()
			assert(main.picked.is_empty(), "deployment shouldn't use up deck cards")
			main.start_poker_game()
		"betting":
			assert(not main.deal_button.visible, "Deal hand should be gone once the hand starts")
			if main.game_number == 1 and main.boss_level == 1 and main.hand.to_act == "you" \
					and main.hand.street == 0:  # the pause menu stops time
				var scale := Engine.time_scale
				main.show_pause_menu()
				assert(Engine.time_scale == 0 and main.overlay.visible, "pause menu should pause")
				main.close_popup()
				assert(Engine.time_scale == scale, "resume should restore the speed")
			if main.hand.to_act == "you":
				streets_seen[main.hand.street] = true
				var lens: Array = main.artefacts.filter(func(a): return a.target == "table" and a.ready())
				if not lens.is_empty() and main.hand.board.is_empty():
					main.choose_artefact(lens[0])
					lens_uses += 1
				var r := randf()
				if r < 0.05:
					main.player_bet("fold")
				elif r < 0.3 and main.hand.can_raise("you"):
					if randf() < 0.3:  # a custom amount (the slider): any legal "raise to" total
						var limits: Array = main.hand.raise_limits("you")
						var total := randi_range(limits[0], limits[0] + (limits[1] - limits[0]) / 5)
						var other_bet: int = main.hand.street_bets["enemy"]
						var min_inc: int = main.hand.min_raise()
						main.player_bet("raise", total)
						if not main.hand.betting_done and main.hand.street_bets["you"] > other_bet:
							streets_seen[main.hand.street] = true
						assert(total - other_bet >= min_inc or total == limits[1], "raise under the minimum")
					else:
						# all-in only now and then, so the bot doesn't go broke on hand 1
						main.player_bet("raise", "all-in" if randf() < 0.05 else ["min", "half pot", "pot"].pick_random())
				else:
					main.player_bet("call")
		"build":
			main.selected = Rules.best_scoring_hand(main.hand.hole["you"] + main.hand.board)
			main.confirm_hand()
		"buy":
			if main.overlay.visible:  # Look for Trouble was played: close it
				main.close_popup()
				return false
			if not main.trouble_button.disabled and randf() < 0.25:

				main.open_trouble()
				main.pick_trouble(randi() % 3)
				trouble_uses += 1


				return false
			var first: Array = main.your_deck.choices()
			if main.game_number == 1 and randf() < 0.5 and not first.is_empty():
				# Shift+click: as many as the mana allow (the starting pool is spent here)
				main.buy_in_row(first[0], first[0]["rows"][0], true)
				assert(main.mana < first[0]["cost"] or Units.field_full(main.army), "buy max should spend the mana")
			if not main.wall_button.disabled and randf() < 0.3:  # a Protective Wall (Taunt)
				main.raise_wall()
				walls_raised += 1
				assert(main.army.any(func(u): return u.taunt), "the wall should have Taunt")
			for t in main.your_deck.choices():
				if main.mana >= t["cost"] and randf() < 0.7:
					var before: int = main.army.size()
					main.buy_in_row(t, t["rows"].pick_random())
					if main.army.size() > before:
						cards_bought += 1
						if main.mana >= t["cost"] and not Units.field_full(main.army):  # again
							main.buy_in_row(t, t["rows"][0])
							assert(main.army.size() == before + 2, "couldn't buy a picked type twice")
			assert(main.picked.size() <= TroopDeck.PICKS, "picked more than 3 troops")
			for name in main.picked:  # spend the rest on the picked troops while there's room
				var t: Dictionary = TroopDeck.unit_type(main.hero_key, name)
				while main.mana >= t["cost"] and not Units.field_full(main.army):
					main.buy_in_row(t, t["rows"][0])
			check_cap()
			# Field full: a card heals a hurt troop, or fortifies an unhurt one
			if Units.field_full(main.army) and not main.picked.is_empty():
				var card: Dictionary = TroopDeck.unit_type(main.hero_key, main.picked[0])
				if main.mana >= card["cost"]:
					var troop: Unit = main.army.filter(func(u): return u.ability != "wall").pick_random()
					var hurt: bool = troop.hp < troop.max_hp
					var max_before: int = troop.max_hp
					main.buy(card)
					assert(main.reinforce_card == card, "a full field should ask for a troop")
					main.click_unit(troop)
					assert(troop.hp == troop.max_hp, "reinforcing should leave the troop at full HP")
					assert(hurt or troop.max_hp > max_before, "an unhurt troop should be fortified")
					reinforces += 1
			var backs := Units.row_of(main.army, "back")
			var marches: Array = main.artefacts.filter(func(a): return a.target == "back troop")
			if not marches.is_empty() and not backs.is_empty():
				main.choose_artefact(marches[0])
				main.click_unit(backs[0])
				assert(backs[0].row == "front", "artefact should move the troop forward")
				artefacts_used += 1
			main.fight()
		"fighting":
			if not main.choosing:
				return false
			if randf() < 0.1:
				main.fight_automatically()
				auto_fights += 1
				return false
			var ready: Array = main.army.filter(func(u): return not u.acted)
			var unit: Unit = ready.pick_random()
			main.click_unit(unit)  # pick a troop type (area attacks go at once)
			if main.choosing and not main.chosen_group.is_empty():
				assert(main.chosen_group.all(func(u): return u.name == unit.name), "group is one type")
				var options: Array = main.attack_targets()
				if main.enemy_army.any(func(u): return u.taunt):  # Taunt: only those can be hit
					assert(options.all(func(t): return t is Unit and t.taunt), "Taunt units must be hit first")
				else:
					assert(Units.HERO in options, "with no Taunt the hero can be attacked")
				var target = options.pick_random()
				if target is Unit:
					main.click_unit(target)
				else:
					main.choose_target(target)
				assert(main.chosen_group.is_empty(), "the group should have attacked")
			group_attacks += 1
		"shop":

			var dwarf: bool = main.shop_kind == "dwarf"
			assert(main.shop_offer.size() <= Shop.SHOP_OFFER, "too many shop items")
			for item in main.shop_offer:
				if main.chips["you"] > item["cost"] + 300:
					main.buy_upgrade(item, func(): pass)
			if dwarf:
				dwarf_visits += 1
				main.leave_dwarf_shop()
			else:
				main.leave_shop()
		"over":
			runs += 1
			print("run %d over (%s): boss %d, poker game %d, hp %d, chips %s, upgrades %s" % [runs, main.hero_key, main.boss_level, main.game_number, main.player_hp, main.chips, main.upgrades])
			if runs >= 4:
				print("decks built: ", decks_built, ", troop cards picked: ", cards_bought)
				print("artefacts used: ", artefacts_used, ", lens uses: ", lens_uses, ", dwarf shop visits: ", dwarf_visits, ", sounds loaded: ", main.sfx.streams.size())
				print("trouble: %d uses; walls raised: %d; reinforces: %d; profile: %s" % [trouble_uses,
						walls_raised, reinforces, main.profile.summary()])
				print("group attacks picked: %d, auto fights: %d" % [group_attacks, auto_fights])
				print("betting rounds played: ", streets_seen.keys())
				assert(streets_seen.size() == PokerGame.BETTING_ROUNDS, "all 4 betting rounds should come up")
				print("log top: ", main.log_box.get_parsed_text().left(300))
				Profile.delete_named("autotest_bot")
				return true
			main.new_game()
	return false
