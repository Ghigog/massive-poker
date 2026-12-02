extends SceneTree
# Headless smoke test: plays full runs with a dumb bot. Delete when not needed.
var main
var runs := 0
var frames := 0
var artefacts_used := 0

func _initialize():
	Engine.time_scale = 50
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)

func _process(_delta):
	frames += 1
	if frames > 200000:
		print("frame limit hit")
		return true
	main.speed = 5
	if main.busy:
		return false  # cards are animating
	match main.phase:
		"map":
			if main.world_map.state == "choosing":
				main.world_map.travel(main.world_map.choices().pick_random())
		"deploy":
			if main.points >= Units.PLAYER_UNITS[0]["cost"]:
				main.buy_in_row(Units.PLAYER_UNITS[0], "front")
			main.start_poker_game()
		"betting":
			if main.hand.to_act == "you":
				var r := randf()
				if r < 0.05:
					main.player_bet("fold")
				elif r < 0.3 and main.hand.can_raise("you"):
					main.player_bet("raise", PokerGame.BET_OPTIONS.pick_random())
				else:
					main.player_bet("call")
		"build":
			main.selected = Rules.best_scoring_hand(main.hand.hole["you"] + main.hand.board)
			main.confirm_hand()
		"buy":
			for t in Units.PLAYER_UNITS:
				if main.points >= t["cost"] and randf() < 0.7:
					main.buy_in_row(t, t["rows"].pick_random())
			var backs := Units.row_of(main.army, "back")
			if not main.artefacts.is_empty() and not backs.is_empty():
				main.choose_artefact(main.artefacts[0])
				main.click_unit(backs[0])
				assert(backs[0].row == "front", "artefact should move the troop forward")
				artefacts_used += 1
			main.fight()
		"shop":
			for item in Shop.SHOP_ITEMS:
				if main.essence >= item["cost"]:
					main.buy_upgrade(item)
			main.leave_shop()
		"over":
			runs += 1
			print("run %d over: boss %d, poker game %d, hp %d, chips %s, essence %d, upgrades %s" % [runs, main.boss_level, main.game_number, main.player_hp, main.chips, main.essence, main.upgrades])
			if runs >= 4:
				print("artefacts used: ", artefacts_used, ", sounds loaded: ", main.sfx.streams.size())
				print("log top: ", main.log_box.get_parsed_text().left(300))
				return true
			main.new_game()
	return false
