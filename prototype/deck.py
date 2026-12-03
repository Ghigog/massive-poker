"""Your personal deck of troop cards (not the poker deck).

Every card is a troop. After each poker game you draw HAND_SIZE cards and may buy
each of them once with your points, as before. When the fight starts, all drawn cards
(bought or not) go to the discard pile. Troops you bought stay on the field.
When the draw pile runs out, the discard pile is shuffled back in.

Each boss starts with a fresh deck: your starting cards, the cards of units that turn up
at this boss (the Turtle and the Harpy, from boss 2), and the cards you unlocked.
After a boss you may unlock new cards with chips (units with an "unlock" cost in units.py).
The AI boss gets the unlockable cards on its own as the levels go up, cheapest first.

No print() or input(): messages go into a `log` list.
"""
import random

import units

HAND_SIZE = 3          # cards drawn after every poker game
LEVEL_COPIES = 2       # copies of a unit that turns up at a later boss (Turtle, Harpy)
UNLOCK_COPIES = 2      # copies added to your deck when you unlock a card

# Starting decks, by unit name: how many copies
STARTING_DECK = {
    "pietr": {"Gnome": 4, "Elven Archer": 2, "Phoenix": 2},
    "goblin_king": {"Inebriated Goblin": 4, "Mr Skelly": 2, "Bulbous Kondor": 2},
}


class Deck:
    def __init__(self, cards):
        self.draw_pile = list(cards)
        random.shuffle(self.draw_pile)
        self.discard_pile = []
        self.hand = []

    def draw(self, log, count=HAND_SIZE):
        """Draw cards into the hand. An empty draw pile takes the shuffled discard pile."""
        for _ in range(count):
            if not self.draw_pile:
                if not self.discard_pile:
                    break
                self.draw_pile, self.discard_pile = self.discard_pile, []
                random.shuffle(self.draw_pile)
                log.append("The discard pile is shuffled back into the deck.")
            self.hand.append(self.draw_pile.pop())
        return self.hand

    def discard_hand(self):
        self.discard_pile += self.hand
        self.hand = []

    def card_types(self):
        """Every different troop in the deck, cheapest first (the deployment shop)."""
        cards = self.draw_pile + self.discard_pile + self.hand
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
