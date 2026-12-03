class_name Trouble
extends RefCounted
## Look for Trouble: the high-risk, high-reward gamble pile. Port of prototype/trouble.py.
##
## Three cards of different ranks are dealt face down and you pick one. If it's the highest
## of the three (a 1 in 3 chance), you win big: points, all your HP back and chips. If not,
## your whole army runs away. Usable once every COOLDOWN poker games, while you deploy or buy.

const COOLDOWN := 4         # poker games between two uses
const WIN_POINTS := 150     # what a win gives: points...
const WIN_CHIPS := 200      # ...chips, and all your HP back


static func deal() -> Array:
	# Three face-down cards, all of different ranks (so there's always one highest).
	var ranks := range(2, 15)
	ranks.shuffle()
	var cards := []
	for i in 3:
		cards.append(Vector2i(ranks[i], randi_range(0, 3)))
	return cards


static func is_win(cards: Array, pick: int) -> bool:
	var best := 0
	for card in cards:
		best = max(best, card.x)
	return cards[pick].x == best


static func resolve(cards: Array, pick: int, army: Array, log: Array) -> bool:
	# Turns the cards over. A win returns true (the caller adds WIN_POINTS, WIN_CHIPS and
	# heals the hero); a loss empties the army and returns false.
	log.append("You pick %s. The cards: %s." % [Rules.card_name(cards[pick]), Rules.cards_text(cards)])
	if is_win(cards, pick):
		log.append("Trouble found, trouble beaten! +%d points, +%d chips and all your HP back."
				% [WIN_POINTS, WIN_CHIPS])
		return true
	log.append("Trouble found you instead... your whole army (%d troops) runs away!" % army.size())
	army.clear()
	return false
