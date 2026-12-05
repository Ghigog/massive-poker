"""Decks of cards (not the poker deck).

Each hero has a collection of 37 unique cards: its 28 troops (7 types x 4: the base troop
and 3 variants, units.py) and the 9 effect cards (effects.py). Variants 3 and 4 start each
run locked; after each boss you may unlock one of two offered, for chips (unlock_offer,
unlock). At the start of a run each side builds a deck of at least DECK_MIN different
unlocked cards (no maximum): you on the deck screen, the AI boss with default_deck. You can
change your deck again later in the run (shop, oasis).

Playing cards (D2): you hold a hand of up to HAND_SIZE cards. At each new boss the deck is
shuffled and you draw a hand (for deployment); at the start of every poker game the hand
is refilled to HAND_SIZE. Before a fight you play cards from your hand with mana: a troop
card summons one troop (or, with a full field, heals or fortifies one: units.reinforce),
an effect card does its trick (D5/D6). A played card is gone for the rest of that boss
fight; unplayed cards stay in your hand. The next boss starts with the full deck again.

Graveyard (part B #1): a troop that dies sends its card to the graveyard (bury). The new
troop drawn from it later starts fresh: no fortify or other boosts. When the draw pile is
empty, the graveyard is shuffled in as the new draw pile. Once per buy phase you may buy one
troop card back from the graveyard into your hand (if it has room) for BUY_BACK_RATE x its
mana cost in chips. Effect cards never go to the graveyard: played is played.

No print() or input(): messages go into a `log` list.
"""
import random

import effects
import units

DECK_MIN = 20          # the fewest cards a deck may have (all different, no maximum)
HAND_SIZE = 6          # cards in your hand: refilled at the start of every poker game
BUY_BACK_RATE = 2      # chips per mana of cost, to buy a troop card back from the graveyard
# The default deck (the boss's, and yours until you change it): everything but these
# three effect cards and the third variants (20 cards)
DEFAULT_LEFT_OUT = (["Chips to Mana", "Earthquake", "Gale"]
                    + [c["name"] for c in units.PIETR_VARIANTS_3 + units.GOBLIN_VARIANTS_3
                       + units.PIETR_VARIANTS_4 + units.GOBLIN_VARIANTS_4])
# Locked variants (part B #2): after each boss you're offered UNLOCK_CHOICES of them and may
# unlock one for unlock_price chips; it can then go into your deck (deck editing: shop, oasis).
UNLOCK_CHOICES = 2
UNLOCK_BASE = 100      # unlock price: UNLOCK_BASE + UNLOCK_RATE x the card's mana cost
UNLOCK_RATE = 2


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
        self.graveyard = []   # troop cards whose troop died (bury)
        self.on_field = []    # [card, unit] for each troop summoned from this deck, alive or not

    def refill(self):
        """Draw until the hand holds HAND_SIZE cards. An empty draw pile takes the graveyard,
        shuffled."""
        while len(self.hand) < HAND_SIZE:
            if not self.draw_pile and self.graveyard:
                self.draw_pile, self.graveyard = self.graveyard, []
                random.shuffle(self.draw_pile)
            if not self.draw_pile:
                break
            self.hand.append(self.draw_pile.pop())

    def summoned(self, card, unit):
        """A troop card was played and its troop is on the field."""
        self.on_field.append([card, unit])

    def bury(self, army):
        """Troops that left the army (died) send their card to the graveyard. Returns them."""
        buried = []
        for pair in list(self.on_field):
            card, unit = pair
            if unit not in army:
                self.on_field.remove(pair)
                if card in self.played:
                    self.played.remove(card)
                self.graveyard.append(card)
                buried.append(card)
        return buried

    def can_buy_back(self, card, chips):
        return (card in self.graveyard and len(self.hand) < HAND_SIZE
                and chips >= buy_back_price(card))

    def buy_back(self, card, chips, log):
        """A troop card from the graveyard back into the hand, for chips. Returns chips."""
        if not self.can_buy_back(card, chips):
            return chips
        self.graveyard.remove(card)
        self.hand.append(card)
        log.append(f"You buy back {card['name']} for {buy_back_price(card)} chips.")
        return chips - buy_back_price(card)

    def play(self, card):
        """A card from the hand is played: gone for the rest of this boss fight."""
        self.hand.remove(card)
        self.played.append(card)

    def take_back(self, card):
        """A troop taken back before the fight (units.take_back): its card returns to the hand."""
        self.played.remove(card)
        self.hand.append(card)
        self.on_field = [pair for pair in self.on_field if pair[0] != card]

    def troops_in_hand(self):
        return [c for c in self.hand if is_troop(c)]


def buy_back_price(card):
    return BUY_BACK_RATE * card["cost"]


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
    """Every card of a hero: its 28 troops (7 types x 4) and the 9 effect cards. Variants 3
    and 4 are locked until unlocked (is_locked)."""
    return list(units.HEROES[hero_key]["units"]) + list(effects.EFFECT_CARDS)


def is_locked(card, unlocked):
    """A tier 3 or 4 variant that hasn't been unlocked this run (unlocked: card names)."""
    return card.get("tier", 0) >= 3 and card["name"] not in unlocked


def owned(hero_key, unlocked):
    """The cards you may put in your deck now."""
    return [c for c in collection(hero_key) if not is_locked(c, unlocked)]


def unlock_price(card):
    return UNLOCK_BASE + UNLOCK_RATE * card["cost"]


def unlock_offer(hero_key, unlocked):
    """The boss reward: UNLOCK_CHOICES random locked variants (fewer if few are left)."""
    still_locked = [c for c in collection(hero_key) if is_locked(c, unlocked)]
    return random.sample(still_locked, min(UNLOCK_CHOICES, len(still_locked)))


def unlock(card, chips, unlocked, log):
    """Pay chips to unlock a variant for this run (keep at least 1 chip). Returns chips."""
    if chips <= unlock_price(card) or card["name"] in unlocked:
        log.append("Not enough chips (you need to keep at least 1 chip).")
        return chips
    unlocked.append(card["name"])
    log.append(f"Unlocked {card['name']} for {unlock_price(card)} chips: add it to your deck "
               "at a shop or an oasis.")
    return chips - unlock_price(card)


def default_deck(hero_key):
    """A ready-made deck of DECK_MIN cards: the whole collection but DEFAULT_LEFT_OUT."""
    cards = [c for c in collection(hero_key) if c["name"] not in DEFAULT_LEFT_OUT]
    assert len(cards) == DECK_MIN
    return cards


def valid_deck(cards, hero_key, unlocked=()):
    """At least DECK_MIN different cards, all from the hero's collection and not locked."""
    names = [c["name"] for c in cards]
    yours = [c["name"] for c in owned(hero_key, unlocked)]
    return len(cards) >= DECK_MIN and len(set(names)) == len(names) and all(n in yours for n in names)
