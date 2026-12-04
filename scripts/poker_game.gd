class_name PokerGame
extends RefCounted
## One game of heads-up No-Limit Texas Hold'em, with the standard rules. Port of
## prototype/poker.py. The UI asks this class what is allowed, tells it what the player
## did, and reads results.
##
## The rules (as in casino and tournament No-Limit Hold'em, heads-up):
##   - Blinds: the dealer (the button) posts the small blind, the other player the big blind.
##   - 4 betting rounds ("streets"): pre-flop (2 cards each), flop (3 table cards),
##     turn (1 more), river (1 more), then the showdown.
##   - Pre-flop the dealer acts first (and the big blind gets its "option" to raise when the
##     small blind just calls); after the flop the big blind acts first.
##   - Actions: fold, check (nothing to call), call, bet (first chips in on a street) or
##     raise. A bet is at least the big blind. A raise adds at least as much as the last
##     bet or raise on this street (the minimum raise). No limit on the number of raises.
##     All-in for less is always allowed.
##   - A bet the other player can't fully call is given back (the uncalled part).
##   - Best 5-card hand out of 7 wins; a tie splits the pot.

const STARTING_CHIPS := 800
const SMALL_BLIND := 5
const BIG_BLIND := 10           # also the smallest bet
const BETTING_ROUNDS := 4       # pre-flop, flop, turn, river

# The bet buttons (sizes of a bet or raise), plus any amount you pick (raise_to)
const BET_OPTIONS := ["min", "half pot", "pot", "all-in"]

# Enemy AI
const BLUFF_CHANCE := 0.08      # chance to bet big with a weak hand, hoping you fold
const HERO_CALL_CHANCE := 0.20  # chance to call anyway when the price looks too high
# Rough chance to win for each hand strength (0 weak .. 3 monster). The enemy calls
# when this is at least the share of the pot it has to pay ("pot odds").
# Set a bit high on purpose: lower, it folded too easily to big raises.
const EQUITY := [0.3, 0.55, 0.75, 0.9]
# A hurt boss hates folding when it's rich in chips (every fold feeds your troops), and
# guards its chips when it's poor. Up to this much is added to (or taken from) its EQUITY.
const STUBBORN := 0.3
const ENEMY_RAISES := 2         # the boss re-raises at most this often per street (not a
                                # rule: with No-Limit it would go all-in with any strong hand)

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
var enemy_hp_share := 1.0  # boss HP left, 0 to 1: the main scene sets it each game
var revealed := false      # the Lens of Truth showed you the table to come
var street_bets: Dictionary
var last_raise := 0      # the last full bet or raise on this street (sets the minimum raise)
var raises := {}         # bets and raises per player on this street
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
	last_raise = BIG_BLIND  # the big blind counts as the first bet
	to_act = dealer  # pre-flop, the dealer (small blind) acts first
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


func upcoming_board() -> Array:
	# The table cards still to come, in the order they'll be dealt (the Lens of Truth).
	var cards := []
	for i in 5 - board.size():
		cards.append(deck[-1 - i])
	return cards


func min_raise() -> int:
	# The least a bet or raise must add on top of the call: the last bet or raise on this
	# street, and never less than the big blind.
	return max(last_raise, BIG_BLIND)


func to_call(who: String) -> int:
	return street_bets[OTHER[who]] - street_bets[who]


func can_check(who: String) -> bool:
	return to_call(who) == 0


func can_raise(who: String) -> bool:
	# You can bet or raise if you have chips beyond the call and the other player still
	# has chips to answer with.
	return chips[who] > to_call(who) and chips[OTHER[who]] > 0


func all_in() -> bool:
	return chips["you"] == 0 or chips["enemy"] == 0


func raise_amount(who: String, option: Variant) -> int:
	# Chips added on top of the call: for one of the BET_OPTIONS, or for a "raise to" total
	# (an int: your bet on this street after the raise).
	var call := to_call(who)
	var pot_after_call := pot + call
	var amount: int
	if option is int:
		amount = option - street_bets[OTHER[who]]
	else:
		amount = {"min": min_raise(), "half pot": pot_after_call / 2, "pot": pot_after_call,
			"all-in": chips[who]}[option]
	amount = max(amount, min_raise())
	# Never more than you have (that's all-in), or more than the other player could match
	return min(amount, chips[who] - call, chips[OTHER[who]])


func raise_to(who: String, option: Variant) -> int:
	# Your total bet on this street after a bet or raise (what the buttons show).
	return street_bets[OTHER[who]] + raise_amount(who, option)


func raise_limits(who: String) -> Array:
	# The smallest and largest "raise to" totals you may pick (the custom amount).
	return [raise_to(who, "min"), raise_to(who, "all-in")]


# ---------- Betting ----------

func start_street() -> void:
	street_bets = {"you": 0, "enemy": 0}
	last_raise = 0  # no bet yet: the smallest bet is the big blind
	raises = {"you": 0, "enemy": 0}
	acted = {}
	to_act = OTHER[dealer]  # after the flop, the big blind acts first


func act(who: String, action: String, log: Array, option: Variant = "min") -> void:
	# action is "fold", "check", "call" or "raise" (option: one of BET_OPTIONS, or an int:
	# the total to raise to).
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
		var first_bet: bool = max(street_bets["you"], street_bets["enemy"]) == 0  # nothing in yet
		var amount := raise_amount(who, option)
		if amount >= min_raise():  # a full raise sets the next minimum raise
			last_raise = amount
		put(who, to_call(who) + amount)
		raises[who] += 1
		var all_in_text := " (all-in!)" if chips[who] == 0 else ""
		if first_bet:
			log.append("%s bet%s %d.%s" % [name, s, street_bets[who], all_in_text])
		else:
			log.append("%s raise%s to %d.%s" % [name, s, street_bets[who], all_in_text])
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
	if street == BETTING_ROUNDS:  # after the river: the showdown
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

func enemy_choice() -> Array:
	# Returns [action, bet option]. Bets from hand strength, calls when the pot odds
	# are good enough, and now and then bluffs big to push you into folding.
	var strength := enemy_hand_strength()  # 0 weak, 1 okay, 2 strong, 3 monster
	var call := to_call("enemy")
	if can_raise("enemy") and (raises["enemy"] < ENEMY_RAISES or strength == 3):
		var roll := randf()
		if strength == 3:
			return ["raise", "all-in" if street == BETTING_ROUNDS - 1 else "pot"]
		if strength == 2 and roll < 0.7:
			return ["raise", "pot" if roll < 0.3 else "half pot"]
		if strength == 1 and call == 0 and roll < 0.25:
			return ["raise", "min"]
		if randf() < BLUFF_CHANCE:
			return ["raise", ["half pot", "pot"].pick_random()]  # big enough to scare
	if call <= 0:
		return ["check", "min"]
	var price := call / float(pot + call)  # the share of the final pot it has to pay
	if EQUITY[strength] + stubbornness() >= price or randf() < HERO_CALL_CHANCE:
		return ["call", "min"]
	return ["fold", "min"]


func stubbornness() -> float:
	# How much less the boss wants to fold: up to +STUBBORN when it's nearly dead but has
	# most of the chips, down to -STUBBORN when it's nearly dead and poor. Healthy: 0.
	var danger := 1.0 - enemy_hp_share
	var chip_share: float = chips["enemy"] / float(max(1, chips["enemy"] + chips["you"]))
	return STUBBORN * danger * (chip_share - 0.5) * 2.0


func enemy_hand_strength() -> int:
	# 0 weak, 1 okay, 2 strong, 3 monster. Judged from its own 2 cards and the table.
	var cards: Array = hole["enemy"]
	if board.is_empty():  # pre-flop: judge the two cards only
		var pair: bool = cards[0].x == cards[1].x
		var low: int = min(cards[0].x, cards[1].x)
		var high: int = max(cards[0].x, cards[1].x)
		if pair and cards[0].x >= 10:
			return 3
		if pair or low >= 12:
			return 2  # a small pair, or two big cards
		if high >= 11:
			return 1
		return 0
	var level := Rules.HAND_ORDER.find(Rules.hand_type(Rules.best_hand(cards + board)))
	var table_level := Rules.HAND_ORDER.find(Rules.hand_type(board))
	if level <= table_level:
		return 0  # its cards add nothing: everyone has the table's hand
	var strength: int = [0, 1, 2, 2, 3, 3, 3, 3, 3][level]
	# A scary table: 3+ cards of one suit, and it doesn't hold the flush itself
	var suits := board.map(func(card): return card.y)
	for suit in 4:
		if suits.count(suit) >= 3 and level < Rules.HAND_ORDER.find("flush"):
			strength = max(strength - 1, 0)
			break
	return strength


static func who_name(who: String) -> String:
	return "You" if who == "you" else "Enemy"
