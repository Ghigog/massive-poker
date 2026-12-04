"""Decks of cards (not the poker deck).

Each hero has a collection of 23 unique cards: its 14 troops (7 types + a variant of each,
units.py) and the 9 effect cards (effects.py). At the start of a run each side builds a
deck of exactly DECK_SIZE cards from its collection: you on the deck screen, the AI boss
with default_deck. Both decks are used from boss 1 on; there are no unlocks for now.

Playing a card: after each poker game you choose up to PICKS different troops from your
draw pile and buy as many of them as your mana allow; each type you pick uses its card
(to the discard pile). Effect cards can't be played yet (D5/D6). When the draw pile runs
out, the discard pile is shuffled back in. Every boss starts with the full deck again.

No print() or input(): messages go into a `log` list.
"""
import random

import effects
import units

DECK_SIZE = 20         # cards in a deck, all different
PICKS = 3              # troop types (cards) you may pick after every poker game
# The default deck (the boss's, and yours until you change it): everything but these
DEFAULT_LEFT_OUT = ["Chips to Mana", "Earthquake", "Gale"]


class Deck:
    def __init__(self, cards):
        self.draw_pile = list(cards)
        random.shuffle(self.draw_pile)
        self.discard_pile = []

    def choices(self):
        """The different troops you can pick from the draw pile, cheapest first."""
        return unique(c for c in self.draw_pile if is_troop(c))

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
        return unique(c for c in self.draw_pile + self.discard_pile if is_troop(c))


def unique(cards):
    found = []
    for card in sorted(cards, key=lambda c: c["cost"]):
        if card not in found:
            found.append(card)
    return found


def is_troop(card):
    """Troop cards summon a unit; the others are effect cards."""
    return card.get("kind") != "effect"


def unit_type(hero_key, name):
    return next(t for t in units.HEROES[hero_key]["units"] if t["name"] == name)


def collection(hero_key):
    """Every card a hero can put in its deck: its 14 troops and the 9 effect cards."""
    return list(units.HEROES[hero_key]["units"]) + list(effects.EFFECT_CARDS)


def default_deck(hero_key):
    """A ready-made deck of DECK_SIZE cards: the whole collection but DEFAULT_LEFT_OUT."""
    cards = [c for c in collection(hero_key) if c["name"] not in DEFAULT_LEFT_OUT]
    assert len(cards) == DECK_SIZE
    return cards


def valid_deck(cards, hero_key):
    """Exactly DECK_SIZE different cards, all from the hero's collection."""
    names = [c["name"] for c in cards]
    owned = [c["name"] for c in collection(hero_key)]
    return len(cards) == DECK_SIZE and len(set(names)) == len(names) and all(n in owned for n in names)
