"""Your personal deck of troop cards (not the poker deck).

Every card is a troop type. After each poker game you choose up to PICKS different units
from your draw pile, and buy as many of them as your points allow. Each type you pick uses
one card: it goes to the discard pile (the troops stay on the field). So the deck decides
which troops you can get: once your Phoenix cards are used, no Phoenix until the reshuffle.
When the draw pile runs out, the discard pile is shuffled back in.

Each boss starts with a fresh deck: your starting cards, the cards of the units that have
turned up by this boss (from_boss in units.py: boss 1 is Gnomes vs Goblins, then Archers and
Skellies, Phoenixes and Kondors, Turtles and Harpies), and the cards you unlocked.
After a boss you may unlock new cards with chips (units with an "unlock" cost in units.py).
The AI boss gets the unlockable cards on its own as the levels go up, cheapest first.

No print() or input(): messages go into a `log` list.
"""
import random

import units

PICKS = 3              # troop types (cards) you may pick after every poker game
LEVEL_COPIES = 2       # copies of a unit that turns up at a later boss (from_boss)
UNLOCK_COPIES = 2      # copies added to your deck when you unlock a card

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


def deck_cards(hero_key, boss_level, unlocked):
    """The cards a deck starts a boss with. unlocked: names of the unlocked cards."""
    cards = []
    for name, copies in STARTING_DECK[hero_key].items():
        cards += [unit_type(hero_key, name)] * copies
    for t in units.HEROES[hero_key]["units"]:
        if t.get("from_boss", 1) > 1 and units.available(t, boss_level):
            cards += [t] * LEVEL_COPIES
        if t["name"] in unlocked:
            cards += [t] * UNLOCK_COPIES
    return cards


def boss_unlocks(hero_key, boss_level):
    """The AI boss gets one unlockable card per level after the first, cheapest first."""
    return [t["name"] for t in unlockable(hero_key)[:boss_level - 1]]


def unlock(card, chips, unlocked, log):
    """Pay chips to add a card to your deck for the rest of the run. Returns chips left."""
    if card["name"] in unlocked or chips <= card["unlock"]:
        log.append("Can't unlock that (you need to keep at least 1 chip).")
        return chips
    unlocked.append(card["name"])
    log.append(f"Unlocked the {card['name']} card: {UNLOCK_COPIES} copies join your deck.")
    return chips - card["unlock"]
