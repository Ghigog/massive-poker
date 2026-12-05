class_name TroopDeck
extends RefCounted
## Decks of cards (not the poker deck). Port of prototype/deck.py.
##
## Each hero has a collection of 30 unique cards: its 21 troops (7 types + 2 variants of each,
## units.gd) and the 9 effect cards (effects.gd). At the start of a run each side builds a
## deck of at least DECK_MIN different cards from its collection (no maximum): you on the deck screen
## (deck_screen.gd), the AI boss with default_deck. Both decks are used from boss 1 on;
## there are no unlocks for now.
##
## Playing cards (D2): you hold a hand of up to HAND_SIZE cards. At each new boss the deck
## is shuffled and you draw a hand (for deployment); at the start of every poker game the
## hand is refilled to HAND_SIZE. Before a fight you play cards from your hand with mana: a
## troop card summons one troop (or, with a full field, heals or fortifies one:
## Units.reinforce), an effect card does its trick (D5/D6). A played card is gone for the
## rest of that boss fight; unplayed cards stay in your hand. The next boss starts with the
## full deck again.
##
## Graveyard (part B #1): a troop that dies sends its card to the graveyard (bury). The new
## troop drawn from it later starts fresh: no fortify or other boosts. When the draw pile is
## empty, the graveyard is shuffled in as the new draw pile. Once per buy phase you may buy
## one troop card back from the graveyard into your hand (if it has room) for BUY_BACK_RATE x
## its mana cost in chips. Effect cards never go to the graveyard: played is played.

const DECK_MIN := 20       # the fewest cards a deck may have (all different, no maximum)
const HAND_SIZE := 6       # cards in your hand: refilled at the start of every poker game
const UNLOCK_CHOICES := 2  # part B #2: locked variants offered after each boss (unlock one)
const UNLOCK_BASE := 100   # unlock price: UNLOCK_BASE + UNLOCK_RATE x the card's mana cost
const UNLOCK_RATE := 2
const BUY_BACK_RATE := 2   # chips per mana of cost, to buy a troop card back from the graveyard
# The default deck (the boss's, and yours until you change it): everything but these
# three effect cards and the locked variants (tiers 3 and 4): 20 cards
const DEFAULT_LEFT_OUT := ["Chips to Mana", "Earthquake", "Gale"]

var cards := []         # all the deck's cards
var draw_pile := []
var hand := []
var played := []        # gone for the rest of this boss fight
var graveyard := []     # troop cards whose troop died (bury)
var on_field := []      # [card, unit] for each troop summoned from this deck, alive or not


func _init(deck_cards: Array) -> void:
	cards = deck_cards.duplicate()
	reset()


func reset() -> void:
	# A new boss: every card back, shuffled, nothing in hand.
	draw_pile = cards.duplicate()
	draw_pile.shuffle()
	hand = []
	played = []
	graveyard = []
	on_field = []


func refill() -> void:
	# Draw until the hand holds HAND_SIZE cards. An empty draw pile takes the graveyard,
	# shuffled.
	while hand.size() < HAND_SIZE:
		if draw_pile.is_empty() and not graveyard.is_empty():
			draw_pile = graveyard
			graveyard = []
			draw_pile.shuffle()
		if draw_pile.is_empty():
			break
		hand.append(draw_pile.pop_back())


func summoned(card: Dictionary, unit: Unit) -> void:
	# A troop card was played and its troop is on the field.
	on_field.append([card, unit])


func bury(army: Array) -> Array:
	# Troops that left the army (died) send their card to the graveyard. Returns them.
	var buried := []
	for pair in on_field.duplicate():
		if not pair[1] in army:
			on_field.erase(pair)
			played.erase(pair[0])
			graveyard.append(pair[0])
			buried.append(pair[0])
	return buried


func can_buy_back(card: Dictionary, chips: int) -> bool:
	return card in graveyard and hand.size() < HAND_SIZE and chips >= buy_back_price(card)


func buy_back(card: Dictionary, chips: int, log: Array) -> int:
	# A troop card from the graveyard back into the hand, for chips. Returns chips.
	if not can_buy_back(card, chips):
		return chips
	graveyard.erase(card)
	hand.append(card)
	log.append("You buy back %s for %d chips." % [card["name"], buy_back_price(card)])
	return chips - buy_back_price(card)


static func buy_back_price(card: Dictionary) -> int:
	return BUY_BACK_RATE * card["cost"]


func play(card: Dictionary) -> void:
	# A card from the hand is played: gone for the rest of this boss fight.
	hand.erase(card)
	played.append(card)


func take_back(card: Dictionary) -> void:
	# A troop taken back before the fight (Units.take_back): its card returns to the hand.
	played.erase(card)
	hand.append(card)
	on_field = on_field.filter(func(pair): return pair[0] != card)


func troops_in_hand() -> Array:
	return hand.filter(func(c): return is_troop(c))


static func unique(cards: Array) -> Array:
	var found := []
	for card in cards:
		if not card in found:
			found.append(card)
	found.sort_custom(func(a, b): return a["cost"] < b["cost"])
	return found


static func is_troop(card: Dictionary) -> bool:
	# Troop cards summon a unit; the others are effect cards.
	return card.get("kind", "troop") != "effect"


static func unit_type(hero_key: String, unit_name: String) -> Dictionary:
	for t in Units.HEROES[hero_key]["units"]:
		if t["name"] == unit_name:
			return t
	return {}


static func collection(hero_key: String) -> Array:
	# Every card of a hero: its 28 troops (7 types x 4) and the 9 effect cards. Variants 3
	# and 4 are locked until unlocked (is_locked).
	return Units.HEROES[hero_key]["units"] + Effects.EFFECT_CARDS


static func is_locked(card: Dictionary, unlocked: Array) -> bool:
	# A tier 3 or 4 variant that hasn't been unlocked this run (unlocked: card names).
	return card.get("tier", 0) >= 3 and not card["name"] in unlocked


static func owned(hero_key: String, unlocked: Array) -> Array:
	# The cards you may put in your deck now.
	return collection(hero_key).filter(func(c): return not is_locked(c, unlocked))


static func unlock_price(card: Dictionary) -> int:
	return UNLOCK_BASE + UNLOCK_RATE * card["cost"]


static func unlock_offer(hero_key: String, unlocked: Array) -> Array:
	# The boss reward: UNLOCK_CHOICES random locked variants (fewer if few are left).
	var still_locked := collection(hero_key).filter(func(c): return is_locked(c, unlocked))
	still_locked.shuffle()
	return still_locked.slice(0, UNLOCK_CHOICES)


static func unlock(card: Dictionary, chips: int, unlocked: Array, log: Array) -> int:
	# Pay chips to unlock a variant for this run (keep at least 1 chip). Returns chips.
	if chips <= unlock_price(card) or card["name"] in unlocked:
		log.append("Not enough chips (you need to keep at least 1 chip).")
		return chips
	unlocked.append(card["name"])
	log.append("Unlocked %s for %d chips: add it to your deck at a shop or an oasis." % [
			card["name"], unlock_price(card)])
	return chips - unlock_price(card)


static func default_deck(hero_key: String) -> Array:
	# A ready-made deck of DECK_MIN cards: the whole collection but DEFAULT_LEFT_OUT and the
	# locked variants (tiers 3 and 4).
	return collection(hero_key).filter(func(c): return not c["name"] in DEFAULT_LEFT_OUT and c.get("tier", 0) < 3)


static func valid_deck(cards: Array, hero_key: String, unlocked := []) -> bool:
	# At least DECK_MIN different cards, all from the hero's collection and not locked.
	var yours: Array = owned(hero_key, unlocked).map(func(c): return c["name"])
	var names := []
	for c in cards:
		if c["name"] in names or not c["name"] in yours:
			return false
		names.append(c["name"])
	return cards.size() >= DECK_MIN


# ---------- Display order (Godot only: the deck screen, your hand, the compendium) ----------

const SECTIONS := ["melee", "ranged", "tank", "support", "effect"]  # in this order
const SECTION_TITLES := {"melee": "Melee", "ranged": "Ranged", "tank": "Tanks", "support": "Support",
	"effect": "Effect cards"}
# Each section's card border colour (deck screen, hand, compendium frames)
const SECTION_COLOURS := {"melee": Color("#e53935"), "ranged": Color("#43a047"), "tank": Color("#1e88e5"),
	"support": Color("#ab47bc"), "effect": Color("#fdd835")}


static func section(card: Dictionary) -> String:
	# Which group a card is shown in: its troop role, or "effect"
	return card.get("role", "melee") if is_troop(card) else "effect"


static func variant_rank(card: Dictionary) -> int:
	# 0: a base troop (or an effect card), 1: its first variant, 2 and 3: the locked tiers
	if not card.has("base"):
		return 0
	return card.get("tier", 2) - 1


static func family_name(card: Dictionary) -> String:
	return card.get("base", card["name"])


static func display_order(cards: Array) -> Array:
	# Grouped by section, then by troop (cheapest first) with its variants right after it:
	# Gnome, Gnome Brawler, Gnome Shieldbearer, Elven Archer...
	var sorted := cards.duplicate()
	sorted.sort_custom(func(a, b):
		var ka := [SECTIONS.find(section(a)), a["cost"], family_name(a), variant_rank(a)]
		var kb := [SECTIONS.find(section(b)), b["cost"], family_name(b), variant_rank(b)]
		for i in ka.size():
			if ka[i] != kb[i]:
				return ka[i] < kb[i]
		return false)
	return sorted


static func families(cards: Array) -> Array:
	# The cards (in display order) split by troop: [[Gnome, Gnome Brawler, ...], [...]]
	var groups := []
	for card in display_order(cards):
		if groups.is_empty() or family_name(groups[-1][0]) != family_name(card):
			groups.append([])
		groups[-1].append(card)
	return groups
