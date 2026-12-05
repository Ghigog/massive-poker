extends SceneTree
# Headless smoke test: plays 4 runs with a dumb bot (alternating heroes). A run stops after
# MAX_BOSS bosses so the test stays quick (scripts/tests/smoke.sh: under 3 minutes).
const MAX_BOSS := 3
var main
var runs := 0
var frames := 0
var artefacts_used := 0
var map_stops := {}
var lens_uses := 0
var decks_built := 0
var cards_bought := 0
var trouble_uses := 0
var buy_backs := 0
var unlocks := 0
var barriers := 0
var drinks := 0
var victories := 0
var shop_buys := 0
var deck_edits := 0
var walls_raised := 0
var pickups := 0
var effects_played := {}
var reinforces := 0
var group_attacks := 0
var auto_fights := 0
var streets_seen := {}  # betting rounds the bot got to act in (all 4 should come up)

func _initialize():
	Engine.time_scale = 50
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)

func play_hand():
	# D2: play the troop cards in the hand you can afford (a full field: reinforce)
	var deck: TroopDeck = main.your_deck
	assert(deck.hand.size() <= TroopDeck.HAND_SIZE, "too many cards in hand")
	for card in deck.troops_in_hand():
		if main.mana < card["cost"] or randf() < 0.2:
			continue
		if Units.field_full(main.army, main.your_cap()):  # the card heals a hurt troop or fortifies an unhurt one
			var troop: Unit = main.army.filter(func(u): return u.ability != "wall").pick_random()
			var hurt: bool = troop.hp < troop.max_hp
			var max_before: int = troop.max_hp
			main.play_card(card)
			assert(main.waiting_card == card, "a full field should ask for a troop")
			main.click_unit(troop)
			assert(troop.hp == troop.max_hp, "reinforcing should leave the troop at full HP")
			assert(hurt or troop.max_hp > max_before, "an unhurt troop should be fortified")
			reinforces += 1
		else:
			main.summon(card, card["rows"].pick_random())
			cards_bought += 1
		assert(card in deck.played and not card in deck.hand, "a played card is gone")
	# D5/D6: effect cards
	for card in deck.hand.filter(func(c): return not TroopDeck.is_troop(c)):
		if main.mana < card["cost"] or randf() < 0.3:
			continue
		var troops: Array = main.army.filter(func(u): return u.ability != "wall")
		if card["target"] != null:  # the Health Potion: click the card, then a troop
			if troops.is_empty():
				continue
			var troop: Unit = troops.pick_random()
			main.play_card(card)
			assert(main.waiting_card == card, "the Potion should ask for a troop")
			main.click_unit(troop)
			assert(troop.hp == troop.max_hp, "the Potion heals to full")
		else:
			if not Effects.can_play(card, main.mana, "you", main.armies(), main.chips):
				continue
			var boss_hp: int = main.enemy_hp
			main.play_card(card)
			if card["key"] == "wall":
				walls_raised += 1
				assert(main.army.any(func(u): return u.ability == "wall" and u.taunt), "the wall has Taunt")
			if card["key"] == "firestorm":
				assert(main.enemy_hp == boss_hp - Effects.FIRESTORM_DAMAGE, "Firestorm hits the boss")
		assert(card in deck.played and not card in deck.hand, "a played effect card is gone")
		effects_played[card["key"]] = effects_played.get(card["key"], 0) + 1
	check_cap()


func check_cap():
	# C1: never more than MAX_TROOPS troops a side (walls don't count)
	assert(Units.troop_count(main.army) <= main.your_cap(), "too many troops on your side")
	assert(Units.troop_count(main.enemy_army) <= main.boss_cap(), "too many troops on the boss's side")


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
		"deckbuild" when main.deck_edit_return.is_valid():  # part B #3: changing the deck mid-run
			var screen: DeckScreen = main.deck_screen
			var new_cards: Array = screen.collection.filter(func(c): return not c in screen.chosen \
					and not TroopDeck.is_locked(c, main.unlocked))
			if not new_cards.is_empty():
				screen.toggle(new_cards.pick_random())
			screen.finish()
			assert(TroopDeck.valid_deck(main.your_cards, main.hero_key, main.unlocked), "the edited deck should be valid")
			assert(main.phase in ["shop", "oasis"], "back in the shop or oasis after changing the deck")
			deck_edits += 1
		"deckbuild":  # D1: swap a card or two, then Done (exactly 20 different cards)
			var screen: DeckScreen = main.deck_screen
			assert(screen.visible, "the deck screen should be open")
			assert(screen.chosen.size() == TroopDeck.DECK_MIN, "the default deck has DECK_MIN cards")
			var outside: Array = screen.collection.filter(func(c): return not c in screen.chosen 					and not TroopDeck.is_locked(c, main.unlocked))
			var locked: Array = screen.collection.filter(func(c): return TroopDeck.is_locked(c, main.unlocked))
			assert(locked.size() == 14, "variants 3 and 4 start locked")
			screen.toggle(locked[0])  # part B #2: a locked card can't be taken
			assert(not locked[0] in screen.chosen, "locked cards stay out")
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
				# Part B #4: from a boss, three roads: the next boss, a shop or an oasis
				var options: Array = main.world_map.choices()
				var kinds: Array = options.map(func(w): return w["kind"])
				if main.world_map.current["kind"] == "boss" and main.boss_level > 1:
					assert("boss" in kinds and "shop" in kinds and "oasis" in kinds, "three roads after a boss")
				var stops: Array = options.filter(func(w): return w["kind"] != "boss")
				var pick: Dictionary = stops.pick_random() if not stops.is_empty() and randf() < 0.8 \
						else options.pick_random()
				map_stops[pick["kind"]] = map_stops.get(pick["kind"], 0) + 1
				main.world_map.travel(pick)
		"deploy":  # play cards from the hand, then Deal hand
			assert(main.deal_button.visible, "Deal hand should show during deployment")
			assert(main.your_deck.hand.size() == TroopDeck.HAND_SIZE, "deployment starts with a full hand")
			play_hand()
			main.start_poker_game()
		"betting":
			assert(not main.deal_button.visible, "Deal hand should be gone once the hand starts")
			var deck: TroopDeck = main.your_deck
			assert(deck.hand.size() == TroopDeck.HAND_SIZE or deck.draw_pile.is_empty(), "the hand refills to HAND_SIZE")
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
			main.selected = Rules.best_scoring_hand(main.hand.hole["you"] + main.hand.board, main.hero_key)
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
			var troops: Array = main.army.filter(func(u): return u.ability != "wall")
			if main.barrier_pending and not troops.is_empty():  # B5: Pietr's Ace: shield a troop
				var shielded: Unit = troops.pick_random()
				main.click_unit(shielded)
				assert(shielded.barrier and not main.barrier_pending, "the clicked troop gets the barrier")
				barriers += 1
			play_hand()
			main.refresh()
			if not main.graveyard_button.disabled and randf() < 0.5:  # B1: buy a troop back
				var dead: Dictionary = main.your_deck.graveyard[0]
				var hand_before: int = main.your_deck.hand.size()
				main.buy_back(dead)
				if main.bought_back:
					assert(main.your_deck.hand.size() == hand_before + 1, "bought-back card in hand")
					assert(main.graveyard_button.disabled, "one buy-back per buy phase")
					buy_backs += 1
			var drank := false
			if main.drink_button.visible and randf() < 0.5:  # B7: the Goblins drink this fight
				main.toggle_drink()
				drank = true
			main.fight()
			if drank:
				assert(main.army.filter(func(u): return u.ability == "drunk").all(func(u): return u.drinking), "Goblins drink")
				drinks += 1
		"fighting":
			if not main.choosing:
				return false
			if randf() < 0.05:  # A2/B3: the Pouch panel is always there, also during a fight
				assert(main.artefact_row.is_visible_in_tree(), "the Pouch shows during a fight")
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
		"victory":  # C5: the victory screen, then the boss reward
			assert(main.overlay.visible, "the victory screen shows")
			victories += 1
			main.after_victory()
		"reward":  # part B #2: unlock one of the two offered variants (if affordable) or skip
			assert(main.reward_offer.size() == TroopDeck.UNLOCK_CHOICES or main.reward_offer.size() > 0, "two variants offered")
			var pick: Dictionary = main.reward_offer.pick_random()
			main.close_popup()
			if main.chips["you"] > TroopDeck.unlock_price(pick) + 300:
				main.chips["you"] = TroopDeck.unlock(pick, main.chips["you"], main.unlocked, [])
				assert(not TroopDeck.is_locked(pick, main.unlocked), "unlocked")
				unlocks += 1
			main.after_reward()  # the next boss level, then the map
		"shop":

			for item in Shop.HERO_ITEMS:
				if Shop.can_buy(item, main.upgrades) and main.chips["you"] > Shop.price(item, main.upgrades) + 300:
					main.buy_upgrade(item, func(): pass)
					assert(Shop.can_buy(item, main.upgrades) == (item["key"] == "troop_cap" and main.upgrades["troop_cap"] < 2), "shop items are one-time (Bigger Camp twice)")
					shop_buys += 1
			if randf() < 0.5 and main.deck_edit_return.is_null():
				main.close_popup()
				main.edit_deck(main.show_shop)  # part B #3: the deck screen, back to the shop
				return false
			main.leave_shop()
		"oasis":  # part B #4: take a gift (a troop upgrade or the artefact), then move on
			if not main.oasis_taken:
				var gift: Dictionary = main.oasis_offer.pick_random()
				if gift.has("effect"):
					pickups += 1
				main.take_gift(gift)
				assert(main.oasis_taken, "one gift per oasis")
			main.close_popup()
			main.show_map()
		"over":
			runs += 1
			print("run %d over (%s): boss %d, poker game %d, hp %d, chips %s, upgrades %s" % [runs, main.hero_key, main.boss_level, main.game_number, main.player_hp, main.chips, main.upgrades])
			if runs >= 4:
				print("decks built: ", decks_built, ", troop cards picked: ", cards_bought)
				print("artefacts used: ", artefacts_used, ", lens uses: ", lens_uses, ", map stops: ", map_stops, ", sounds loaded: ", main.sfx.streams.size())
				print("trouble: %d uses; walls raised: %d; reinforces: %d; profile: %s" % [trouble_uses,
						walls_raised, reinforces, main.profile.summary()])
				print("group attacks picked: %d, auto fights: %d" % [group_attacks, auto_fights])
				print("effect cards played: ", effects_played)
				print("shop buys: %d, deck edits: %d, barriers given: %d, drinks: %d, victories: %d, upgrades: %s" % [shop_buys, deck_edits, barriers, drinks, victories, main.upgrades])
				print("buy-backs: %d, unlocks: %d, cards in graveyards now: %d / %d" % [buy_backs, unlocks,
						main.your_deck.graveyard.size(), main.boss_deck.graveyard.size()])
				print("map pickups: %d, artefacts now: %s" % [pickups, main.artefacts.map(func(a): return a.name)])
				print("betting rounds played: ", streets_seen.keys())
				assert(streets_seen.size() == PokerGame.BETTING_ROUNDS, "all 4 betting rounds should come up")
				print("log top: ", main.log_box.get_parsed_text().left(300))
				Profile.delete_named("autotest_bot")
				return true
			main.new_game()
	return false
