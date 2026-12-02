extends SceneTree
# Headless smoke test: plays full runs with a dumb bot. Delete when not needed.
var main
var runs := 0
var frames := 0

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
	match main.phase:
		"betting":
			if main.hand.to_act == "you":
				var r := randf()
				main.player_bet("fold" if r < 0.05 else ("raise" if r < 0.3 and main.hand.can_raise("you") else "call"))
		"build":
			main.selected = Rules.best_scoring_hand(main.hand.hole["you"] + main.hand.board)
			main.confirm_hand()
		"buy":
			for t in Units.PLAYER_UNITS:
				if main.points >= t["cost"] and randf() < 0.7:
					main.buy_in_row(t, t["rows"].pick_random())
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
				print("log tail: ", main.log_box.get_parsed_text().right(400))
				return true
			main.new_game()
	return false
