"""Decks of cards (not the poker deck).

Each hero has a collection of 30 unique cards: its 21 troops (7 types + 2 variants of each,
units.py) and the 9 effect cards (effects.py). At the start of a run each side builds a
deck of at least DECK_MIN different cards from its collection (no maximum): you on the deck screen, the AI boss
with default_deck. Both decks are used from boss 1 on; there are no unlocks for now.

Playing cards (D2): you hold a hand of up to HAND_SIZE cards. At each new boss the deck is
shuffled and you draw a hand (for deployment); at the start of every poker game the hand
is refilled to HAND_SIZE. Before a fight you play cards from your hand with mana: a troop
card summons one troop (or, with a full field, heals or fortifies one: units.reinforce),
an effect card does its trick (D5/D6). A played card is gone for the rest of that boss
fight; unplayed cards stay in your hand. The next boss starts with the full deck again.

No print() or input(): messages go into a `log` list.
"""
import random

import effects
import units

DECK_MIN = 20          # the fewest cards a deck may have (all different, no maximum)
HAND_SIZE = 6          # cards in your hand: refilled at the start of every poker game
# The default deck (the boss's, and yours until you change it): everything but these
# three effect cards and the third variants (20 cards)
DEFAULT_LEFT_OUT = (["Chips to Mana", "Earthquake", "Gale"]
                    + [c["name"] for c in units.PIETR_VARIANTS_3 + units.GOBLIN_VARIANTS_3])


class Deck:
    """A side's deck during a boss fight: the draw pile, the hand and the played cards."""

    def __init__(self, cards):
        self.cards = list(cards)
        self.reset()

    def reset(self):
        """A new boss: every card back, shuffled, nothing in hand."""
        self.draw_pile = list(self.cards)
        random.shuffle(self.draw_pile)
        self.hand = []
        self.played = []

    def refill(self):
        """Draw until the hand holds HAND_SIZE cards (or the draw pile is empty)."""
        while len(self.hand) < HAND_SIZE and self.draw_pile:
            self.hand.append(self.draw_pile.pop())

    def play(self, card):
        """A card from the hand is played: gone for the rest of this boss fight."""
        self.hand.remove(card)
        self.played.append(card)

    def take_back(self, card):
        """A troop taken back before the fight (units.take_back): its card returns to the hand."""
        self.played.remove(card)
        self.hand.append(card)

    def troops_in_hand(self):
        return [c for c in self.hand if is_troop(c)]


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
    """Every card a hero can put in its deck: its 21 troops and the 9 effect cards."""
    return list(units.HEROES[hero_key]["units"]) + list(effects.EFFECT_CARDS)


def default_deck(hero_key):
    """A ready-made deck of DECK_MIN cards: the whole collection but DEFAULT_LEFT_OUT."""
    cards = [c for c in collection(hero_key) if c["name"] not in DEFAULT_LEFT_OUT]
    assert len(cards) == DECK_MIN
    return cards


def valid_deck(cards, hero_key):
    """At least DECK_MIN different cards, all from the hero's collection."""
    names = [c["name"] for c in cards]
    owned = [c["name"] for c in collection(hero_key)]
    return len(cards) >= DECK_MIN and len(set(names)) == len(names) and all(n in owned for n in names)
