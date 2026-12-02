class_name PokerGame
extends RefCounted
## One game of heads-up, fixed-limit Texas Hold'em. Port of prototype/poker.py.
## The UI asks this class what is allowed, tells it what the player did, and reads results.
##
## 4 betting rounds ("streets"): pre-flop -> flop (3 cards) -> turn (1) -> river (1)

# Worst case per game: 20 + 20 + 40 + 40 = 120 chips, so 800 lasts at least 6 games.
const STARTING_CHIPS := 800
const SMALL_BLIND := 5
const BIG_BLIND := 10
const SMALL_BET := 10           # bet size pre-flop and on the flop
const BIG_BET := 20             # bet size on the turn and river
const MAX_BETS_PER_STREET := 2  # a bet and one raise (the big blind counts as the first bet)

const STREETS := ["pre-flop", "flop", "turn", "river"]
const NEW_TABLE_CARDS := {"flop": 3, "turn": 1, "river": 1}
const OTHER := {"you": "enemy", "enemy": "you"}

var chips: Dictionary    # {"you": 800, "enemy": 800}, shared with the main scene
var dealer: String       # the dealer posts the small blind
var deck: Array
var hole: Dictionary
var board := []          # the cards in the middle of the table
var pot := 0
var street := 0          # index into STREETS
var folded = null        # "you" or "enemy" if someone folded
var betting_done := false
var winner = null
var final_pot := 0
var street_bets: Dictionary
var bets_made := 0
var acted: Dictionary    # used as a set: who has acted this street
var to_act: String


func _init(shared_chips: Dictionary, dealer_name: String, log: Array) -> void:
	chips = shared_chips
	dealer = dealer_name
	deck = Rules.make_deck()
	deck.shuffle()
	hole = {"you": deal(2), "enemy": deal(2)}
	start_street()
	# Blinds: forced bets so there is something to play for
	put(dealer, SMALL_BLIND)
	put(OTHER[dealer], BIG_BLIND)
	bets_made = 1
	to_act = dealer  # pre-flop, the small blind acts first
	log.append("Blinds: %s %d, %s %d." % [who_name(dealer), SMALL_BLIND,
			who_name(OTHER[dealer]), BIG_BLIND])


# ---------- Helpers ----------

func deal(count: int) -> Array:
	var cards := []
	for i in count:
		cards.append(deck.pop_back())
	return cards


func put(who: String, amount: int) -> void:
	# Move chips from a player into the pot (never more than they have).
	amount = min(amount, chips[who])
	chips[who] -= amount
	pot += amount
	street_bets[who] += amount


func street_name() -> String:
	return STREETS[min(street, 3)]


func bet_size() -> int:
	return SMALL_BET if street < 2 else BIG_BET


func to_call(who: String) -> int:
	return street_bets[OTHER[who]] - street_bets[who]


func can_check(who: String) -> bool:
	return to_call(who) == 0


func can_raise(who: String) -> bool:
	return bets_made < MAX_BETS_PER_STREET and chips[who] > to_call(who) and chips[OTHER[who]] > 0


func all_in() -> bool:
	return chips["you"] == 0 or chips["enemy"] == 0


# ---------- Betting ----------

func start_street() -> void:
	street_bets = {"you": 0, "enemy": 0}
	bets_made = 0
	acted = {}
	to_act = OTHER[dealer]  # after the flop, the big blind acts first


func act(who: String, action: String, log: Array) -> void:
	# action is "fold", "check", "call" or "raise".
	var name := who_name(who)
	var s := "s" if who == "enemy" else ""
	if action == "fold":
		folded = who
		log.append("%s fold%s." % [name, s])
		end_betting()
		return
	if action == "check" or action == "call":
		var amount := to_call(who)
		put(who, amount)
		if amount == 0:
			log.append("%s check%s." % [name, s])
		else:
			log.append("%s call%s %d." % [name, s, amount])
	elif action == "raise":
		var word := "bet" if to_call(who) == 0 else "raise"
		put(who, to_call(who) + bet_size())
		bets_made += 1
		log.append("%s %s%s %d." % [name, word, s, bet_size()])
	acted[who] = true
	after_action(who, log)


func after_action(who: String, log: Array) -> void:
	var other: String = OTHER[who]
	# Called all-in with too few chips: give the bettor back what couldn't be matched
	if street_bets[who] < street_bets[other] and chips[who] == 0:
		var refund: int = street_bets[other] - street_bets[who]
		chips[other] += refund
		pot -= refund
		street_bets[other] -= refund

	var matched: bool = street_bets["you"] == street_bets["enemy"]
	if matched and (acted.size() == 2 or all_in()):
		next_street(log)
	else:
		to_act = other


func next_street(log: Array) -> void:
	street += 1
	if street == 4:
		end_betting()
		return
	var new_cards := deal(NEW_TABLE_CARDS[street_name()])
	board += new_cards
	log.append("%s: %s" % [street_name().capitalize(), Rules.cards_text(new_cards)])
	start_street()
	if all_in():  # nobody can bet any more: just deal the rest
		next_street(log)


func end_betting() -> void:
	betting_done = true
	# Deal any missing table cards, so a hand can still be built after a fold
	board += deal(5 - board.size())


func finish(log: Array) -> String:
	# Give out the pot. Returns the winner: "you", "enemy" or "tie".
	var result: String
	if folded != null:
		result = OTHER[folded]
	else:
		var yours := Rules.hand_strength(Rules.best_hand(hole["you"] + board))
		var theirs := Rules.hand_strength(Rules.best_hand(hole["enemy"] + board))
		log.append("Showdown! Enemy had %s." % Rules.cards_text(hole["enemy"]))
		var comparison := Rules.compare(yours, theirs)
		if comparison > 0:
			result = "you"
		elif comparison < 0:
			result = "enemy"
		else:
			result = "tie"

	if result == "tie":
		var half := pot / 2
		chips["you"] += half
		chips["enemy"] += pot - half
		log.append("Split pot: %d chips each." % half)
	else:
		chips[result] += pot
		log.append("%s win%s the pot of %d chips." % [who_name(result),
				"s" if result == "enemy" else "", pot])
	final_pot = pot
	winner = result
	pot = 0
	return result


# ---------- Enemy brain ----------

func enemy_choice() -> String:
	# A simple AI: bet good hands, call okay ones, give up on bad ones.
	var strength := enemy_hand_strength()  # 0 = weak, 1 = okay, 2 = strong
	var roll := randf()
	var can_raise_now := can_raise("enemy")
	if can_raise_now and (strength == 2 or (strength == 1 and roll < 0.2) or roll < 0.08):
		return "raise"  # the last part is an occasional bluff
	if can_check("enemy"):
		return "check"
	if strength >= 1 or roll < 0.5:
		return "call"
	return "fold"


func enemy_hand_strength() -> int:
	var cards: Array = hole["enemy"]
	if board.is_empty():  # pre-flop: judge the two cards only
		var low: int = min(cards[0].x, cards[1].x)
		var high: int = max(cards[0].x, cards[1].x)
		if cards[0].x == cards[1].x or low >= 12:
			return 2  # a pair, or two big cards
		if high >= 11:
			return 1
		return 0
	var hand_name := Rules.hand_type(Rules.best_hand(cards + board))
	return min(Rules.HAND_ORDER.find(hand_name), 2)  # high card 0, pair 1, two pair+ 2


static func who_name(who: String) -> String:
	return "You" if who == "you" else "Enemy"
