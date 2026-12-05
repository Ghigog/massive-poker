class_name Rules
extends RefCounted
## Cards, hand scoring, showdown ranking. Port of prototype/rules.py.
## No UI here: functions that need to say something append text to a `log` Array.

# ---------- Settings (placeholder numbers, tune later) ----------

const PLAYER_HP := 240   # your hero's HP (boss HP is in shop.gd; part B #11: was 200)
const FOLD_CONSOLATION := 10  # mana for the player who did NOT fold
const STARTING_POOL := 200    # mana to deploy troops before the first hand of boss 1, for you
const POOL_GROWTH := 100      # AND the boss, and how many more each later boss (see starting_pool)
const BOSS_MANA_RATE := 50   # % of its hand score the AI boss gets: the player's edge (sim: ~93% wins at boss 1)
const MANA_PER_HAND := 10   # guaranteed mana every poker game, even after a fold
# Hero passives (part B #5), tied to poker; the boss has its hero's passive too.
# The Goblin King: every scoring hand that contains a pair scores PAIR_MULTIPLIER x mana.
# Pietr: winning the pot at the showdown with an Ace among the 5 winning cards gives one of
# his troops a barrier for the next fight (gives_barrier; units.gd).
const PAIR_HANDS := ["pair", "two pair", "three of a kind", "full house", "four of a kind"]
const PAIR_MULTIPLIER := 2
# Last resort (playtest round 2, part B #1): with LAST_RESORT_CHIPS or fewer you may sell
# SELL_HP of your hero's HP for SELL_HP_CHIPS chips; main.gd does it for you before the
# fight if you haven't. Never kills you: not offered at SELL_HP HP or less. Player only.
const LAST_RESORT_CHIPS := 10
const SELL_HP := 10
const SELL_HP_CHIPS := 100

# Each hand type gives [base mana, multiplier].
# Mana = (base + value of the scoring cards) x multiplier.
const HAND_SCORING := {
	"high card": [0, 1],  # 1 card, value halved -> 1 to 5 mana
	"pair": [5, 2],
	"two pair": [10, 2],
	"three of a kind": [10, 3],
	"straight": [15, 4],
	"flush": [15, 4],
	"full house": [20, 5],
	"four of a kind": [30, 6],
	"straight flush": [50, 8],
}
# Poker ranking, weakest first
const HAND_ORDER := ["high card", "pair", "two pair", "three of a kind", "straight",
	"flush", "full house", "four of a kind", "straight flush"]

const SUITS := ["S", "H", "D", "C"]  # spades, hearts, diamonds, clubs
const SUIT_SYMBOLS := ["♠", "♥", "♦", "♣"]
const RANK_NAMES := {11: "J", 12: "Q", 13: "K", 14: "A"}


# ---------- Cards ----------
# A card is a Vector2i: x = rank (2..14, 14 is the ace), y = suit index into SUITS.

# The pot bonus: the winner of the pot gets pot / POT_BONUS_DIVISOR mana, at most POT_BONUS_CAP
# (a huge all-in pot gave the boss 160 mana at once); the boss gets half of it, like its hand.
const POT_BONUS_DIVISOR := 10
const POT_BONUS_CAP := 50


static func pot_bonus(pot: int, boss := false) -> int:
	var bonus: int = mini(pot / POT_BONUS_DIVISOR, POT_BONUS_CAP)
	return bonus * BOSS_MANA_RATE / 100 if boss else bonus


static func can_sell_hp(chips: int, hp: int) -> bool:
	# The last resort: almost out of chips, and enough HP to sell without dying.
	return chips <= LAST_RESORT_CHIPS and hp > SELL_HP


static func sell_hp(chips: int, hp: int, log: Array) -> Array:
	# Sell SELL_HP of your HP for SELL_HP_CHIPS chips (if allowed). Returns [chips, hp].
	if not can_sell_hp(chips, hp):
		return [chips, hp]
	log.append("Last resort: you sell %d HP for %d chips." % [SELL_HP, SELL_HP_CHIPS])
	return [chips + SELL_HP_CHIPS, hp - SELL_HP]


static func starting_pool(boss_level: int) -> int:
	# Mana to deploy troops with before the first hand of a boss (you and the boss).
	return STARTING_POOL + POOL_GROWTH * (boss_level - 1)


static func make_deck() -> Array:
	var deck := []
	for suit in 4:
		for rank in range(2, 15):
			deck.append(Vector2i(rank, suit))
	return deck


static func card_name(card: Vector2i) -> String:
	return RANK_NAMES.get(card.x, str(card.x)) + SUIT_SYMBOLS[card.y]


static func is_red(card: Vector2i) -> bool:
	return card.y == 1 or card.y == 2


static func cards_text(cards: Array) -> String:
	var names := PackedStringArray()
	for card in cards:
		names.append(card_name(card))
	return " ".join(names)


# ---------- Hand scoring ----------

static func card_value(card: Vector2i) -> int:
	if card.x == 14:
		return 11  # ace
	if card.x >= 11:
		return 10  # J, Q, K
	return card.x


static func ranks_of(hand: Array) -> Array:
	var ranks := []
	for card in hand:
		ranks.append(card.x)
	ranks.sort()
	return ranks


static func unique(list: Array) -> Array:
	var result := []
	for item in list:
		if not item in result:
			result.append(item)
	return result


static func hand_type(hand: Array) -> String:
	# Name of the poker hand made by 1 to 5 cards.
	var ranks := ranks_of(hand)
	# How many times each rank appears, biggest first. e.g. full house -> [3, 2]
	var counts := []
	for rank in unique(ranks):
		counts.append(ranks.count(rank))
	counts.sort()
	counts.reverse()
	counts.append(0)  # so counts[1] always exists

	var suits := {}
	for card in hand:
		suits[card.y] = true
	var five_cards := hand.size() == 5
	var is_flush := five_cards and suits.size() == 1
	var is_straight: bool = five_cards and unique(ranks).size() == 5 and ranks[-1] - ranks[0] == 4
	if ranks == [2, 3, 4, 5, 14]:  # ace can also be low
		is_straight = true

	if is_straight and is_flush:
		return "straight flush"
	if counts[0] == 4:
		return "four of a kind"
	if counts[0] == 3 and counts[1] == 2:
		return "full house"
	if is_flush:
		return "flush"
	if is_straight:
		return "straight"
	if counts[0] == 3:
		return "three of a kind"
	if counts[0] == 2 and counts[1] == 2:
		return "two pair"
	if counts[0] == 2:
		return "pair"
	return "high card"


static func highest_card(hand: Array) -> Vector2i:
	var best: Vector2i = hand[0]
	for card in hand:
		if card.x > best.x or (card.x == best.x and card.y > best.y):
			best = card
	return best


static func scoring_cards(hand: Array, hand_name: String) -> Array:
	# The cards that actually make the hand. Extra cards don't score.
	if hand_name in ["straight", "flush", "full house", "straight flush"]:
		return hand.duplicate()
	if hand_name == "high card":
		return [highest_card(hand)]
	var ranks := ranks_of(hand)
	var result := []
	for card in hand:
		if ranks.count(card.x) >= 2:
			result.append(card)
	return result


static func score_hand(hand: Array, hero_key := "") -> Array:
	# Returns [hand name, mana] for the picked cards. hero_key: whose hand it is, for the
	# Goblin King's passive (pairs x PAIR_MULTIPLIER).
	var hand_name := hand_type(hand)
	var base: int = HAND_SCORING[hand_name][0]
	var mult: int = HAND_SCORING[hand_name][1]
	var value := 0
	for card in scoring_cards(hand, hand_name):
		value += card_value(card)
	if hand_name == "high card":
		value = value / 2
	var mana := (base + value) * mult
	if hero_key == "goblin_king" and hand_name in PAIR_HANDS:
		mana *= PAIR_MULTIPLIER
	return [hand_name, mana]


static func gives_barrier(hero_key: String, winning_cards: Array) -> bool:
	# Pietr's passive: an Ace among the cards that won the pot.
	return hero_key == "pietr" and winning_cards.any(func(card): return card.x == 14)


# ---------- Comparing ----------

static func compare(a, b) -> int:
	# Like Python's tuple comparison: 1 if a > b, -1 if a < b, 0 if equal.
	# Works on ints and (nested) Arrays.
	if a is Array:
		for i in min(a.size(), b.size()):
			var result := compare(a[i], b[i])
			if result != 0:
				return result
		return compare(a.size(), b.size())
	if a > b:
		return 1
	if a < b:
		return -1
	return 0


static func combinations(items: Array, n: int, start := 0) -> Array:
	# All ways to pick n items, like itertools.combinations.
	if n == 0:
		return [[]]
	var result := []
	for i in range(start, items.size() - n + 1):
		for rest in combinations(items, n - 1, i + 1):
			result.append([items[i]] + rest)
	return result


# ---------- Showdown (who wins the pot) ----------

static func hand_strength(hand: Array) -> Array:
	# Compare with Rules.compare(): bigger means a better 5-card poker hand.
	var hand_name := hand_type(hand)
	var ranks := ranks_of(hand)
	# Most common ranks first, then highest. Full house 9-9-3-3-3 -> [3, 9]
	var tiebreak := unique(ranks)
	tiebreak.sort_custom(func(a, b): return ranks.count(a) > ranks.count(b) \
			or (ranks.count(a) == ranks.count(b) and a > b))
	if hand_name in ["straight", "straight flush"] and ranks == [2, 3, 4, 5, 14]:
		tiebreak = [5]  # A-2-3-4-5 is the lowest straight
	return [HAND_ORDER.find(hand_name), tiebreak]


static func best_hand(cards: Array) -> Array:
	# Best 5-card poker hand out of 5 to 7 cards.
	var best := []
	var best_strength := []
	for option in combinations(cards, 5):
		var strength := hand_strength(option)
		if best.is_empty() or compare(strength, best_strength) > 0:
			best = option
			best_strength = strength
	return best


# ---------- Enemy scoring ----------

static func best_scoring_hand(cards: Array, hero_key := "") -> Array:
	# The pick of 1 to 5 cards worth the most mana (for hero_key's passive). The enemy uses
	# this, and your gold glow.
	var best := []
	var best_order := []
	for n in range(1, 6):
		for option in combinations(cards, n):
			var order := pick_order(option, hero_key)
			if best.is_empty() or compare(order, best_order) > 0:
				best = option
				best_order = order
	return best


static func pick_order(hand: Array, hero_key := "") -> Array:
	# Most mana first. On a tie, the higher poker hand, then fewer cards.
	var scored := score_hand(hand, hero_key)
	var ranks := ranks_of(scoring_cards(hand, scored[0]))
	ranks.reverse()
	return [scored[1], HAND_ORDER.find(scored[0]), ranks, -hand.size()]
