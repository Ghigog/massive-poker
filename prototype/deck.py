"""Your personal deck of troop cards (not the poker deck).

Every card is a troop type. After each poker game you choose up to PICKS different units
from your draw pile, and buy as many of them as your points allow. Each type you pick uses
one card: it goes to the discard pile (the troops stay on the field). So the deck decides
which troops you can get: once your Phoenix cards are used, no Phoenix until the reshuffle.
When the draw pile runs out, the discard pile is shuffled back in.

Each boss starts with a fresh deck: your starting cards (Gnomes or Goblins) and the cards
you unlocked this run. After a boss the unlock shop offers OFFER_SIZE cards (see offer):
cheap tiers first, pricier tiers after later bosses. Unlocks last one run.

The AI boss doesn't unlock: its deck grows on a schedule. The units that turn up by this
boss (from_boss in units.py: Archers and Skellies at boss 2, Phoenixes and Kondors at 3,
Turtles and Harpies at 4), plus one of its BOSS_EXTRAS per level after the first.

No print() or input(): messages go into a `log` list.
"""
import random

import units

PICKS = 3              # troop types (cards) you may pick after every poker game
LEVEL_COPIES = 2       # copies of a unit that turns up at a later boss (from_boss)
UNLOCK_COPIES = 2      # copies added to your deck when you unlock a card
OFFER_SIZE = 3         # cards the unlock shop shows after a boss

# Starting decks, by unit name: how many copies
STARTING_DECK = {
    "pietr": {"Gnome": 6},
    "goblin_king": {"Inebriated Goblin": 6},
}


class Deck:
    def __init__(self, cards):
        self.draw_pile = list(cards)
        random.shuffle(self.draw_pile)
        self.discard_pile = []

    def choices(self):
        """The different units you can pick from the draw pile, cheapest first."""
        return unique(self.draw_pile)

    def count(self, card):
        return self.draw_pile.count(card)

    def take(self, card, log):
        """Play a card: it goes from the draw pile to the discard pile. An empty draw pile
        takes the shuffled discard pile."""
        self.draw_pile.remove(card)
        self.discard_pile.append(card)
        if not self.draw_pile:
            self.draw_pile, self.discard_pile = self.discard_pile, []
            random.shuffle(self.draw_pile)
            log.append("The discard pile is shuffled back into the deck.")

    def card_types(self):
        """Every different troop in the whole deck, cheapest first (the deployment shop)."""
        return unique(self.draw_pile + self.discard_pile)


def unique(cards):
    found = []
    for card in sorted(cards, key=lambda c: c["cost"]):
        if card not in found:
            found.append(card)
    return found


def unit_type(hero_key, name):
    return next(t for t in units.HEROES[hero_key]["units"] if t["name"] == name)


def unlockable(hero_key):
    """The cards a hero can unlock, cheapest first."""
    return sorted((t for t in units.HEROES[hero_key]["units"] if "unlock" in t),
                  key=lambda t: t["cost"])


def deck_cards(hero_key, unlocked):
    """Your deck at the start of a boss: starting cards + unlocked cards (names)."""
    cards = []
    for name, copies in STARTING_DECK[hero_key].items():
        cards += [unit_type(hero_key, name)] * copies
    for t in units.HEROES[hero_key]["units"]:
        if t["name"] in unlocked:
            cards += [t] * UNLOCK_COPIES
    return cards


def boss_deck_cards(hero_key, boss_level):
    """The AI boss's deck: starting cards, the units that have turned up by this boss
    (from_boss) and its free extras (boss_unlocks)."""
    cards = deck_cards(hero_key, boss_unlocks(hero_key, boss_level))
    for t in units.HEROES[hero_key]["units"]:
        if t.get("from_boss", 1) > 1 and units.available(t, boss_level):
            cards += [t] * LEVEL_COPIES
    return cards


def boss_extras(hero_key):
    """The unlockable cards without a from_boss (Frog, Piranha, Bear...), cheapest first."""
    return [t for t in unlockable(hero_key) if "from_boss" not in t]


def boss_unlocks(hero_key, boss_level):
    """The AI boss gets one of its extras per level after the first, cheapest first."""
    return [t["name"] for t in boss_extras(hero_key)[:boss_level - 1]]


def max_tier(boss_beaten):
    """The priciest tier the unlock shop offers after this boss: 2 up to boss 2, then 3."""
    return 2 if boss_beaten <= 2 else 3


def offer(hero_key, boss_beaten, unlocked):
    """The cards the unlock shop shows after a boss: up to OFFER_SIZE cards you haven't
    unlocked, up to max_tier. Tier-1 cards always come first, the rest are random."""
    cards = [t for t in unlockable(hero_key)
             if t["name"] not in unlocked and t["tier"] <= max_tier(boss_beaten)]
    first = [t for t in cards if t["tier"] == 1]
    others = [t for t in cards if t["tier"] > 1]
    random.shuffle(others)
    return (first + others)[:OFFER_SIZE]


def unlock(card, chips, unlocked, log):
    """Pay chips to add a card to your deck for the rest of the run. Returns chips left."""
    if card["name"] in unlocked or chips <= card["unlock"]:
        log.append("Can't unlock that (you need to keep at least 1 chip).")
        return chips
    unlocked.append(card["name"])
    log.append(f"Unlocked the {card['name']} card: {UNLOCK_COPIES} copies join your deck.")
    return chips - card["unlock"]
