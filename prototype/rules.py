"""Game rules for the poker-troop prototype.

This file has no print() or input(). Functions that need to say something
add text to a `log` list instead, and the game (Godot) shows it.
Betting (chips, pot, blinds) lives in poker.py, units and fighting in units.py.
"""
from itertools import combinations

# ---------- Settings (placeholder numbers, tune later) ----------

PLAYER_HP = 240              # your hero's HP (boss HP is in shop.py; part B #11: was 200)
FOLD_CONSOLATION = 10       # mana for the player who did NOT fold (placeholder)
STARTING_POOL = 200         # mana to deploy troops before the first hand of boss 1, for you
POOL_GROWTH = 100           # AND the boss, and how many more each later boss (see starting_pool).
                            # Sim: boss 1 ~91-96% wins, boss 3 ~72-84% (no unlocks or upgrades)
BOSS_MANA_RATE = 50        # % of its hand score the AI boss gets: the player's edge. The armies
                            # are even, so this decides the difficulty (sim: 50 -> ~93% wins at boss 1)
MANA_PER_HAND = 10        # guaranteed mana every poker game, even after a fold (sim: python sim.py tune)
# Last resort (playtest round 2, part B #1): losing every chip on one hand (even with a full
# house, against a better one) ended the run. With LAST_RESORT_CHIPS or fewer you may sell
# SELL_HP of your hero's HP for SELL_HP_CHIPS chips; the game does it for you before the
# fight if you haven't. Never kills you: not offered at SELL_HP HP or less. Player only.
LAST_RESORT_CHIPS = 10
SELL_HP = 10
SELL_HP_CHIPS = 100

# Hero passives (part B #5), tied to poker; the boss has its hero's passive too.
# The Goblin King: every scoring hand that contains a pair scores PAIR_MULTIPLIER x mana.
# Pietr: winning the pot at the showdown with an Ace among the 5 winning cards gives one of
# his troops a barrier for the next fight (gives_barrier; units.py).
PAIR_HANDS = ("pair", "two pair", "three of a kind", "full house", "four of a kind")
PAIR_MULTIPLIER = 2

# Each hand type gives: (base mana, multiplier).
# Mana = (base + value of the scoring cards) x multiplier.
# Only the cards that make the hand score (a pair scores 2 cards, not 5).
# The order here is also the poker ranking, weakest first.
HAND_SCORING = {
    "high card": (0, 1),       # 1 card, value halved -> 1 to 5 mana: can't buy anything
    "pair": (5, 2),            # 18 (pair of 2s) to 54 (pair of aces)
    "two pair": (10, 2),
    "three of a kind": (10, 3),
    "straight": (15, 4),
    "flush": (15, 4),
    "full house": (20, 5),
    "four of a kind": (30, 6),
    "straight flush": (50, 8),
}
HAND_ORDER = list(HAND_SCORING)  # ["high card", "pair", ...]

SUITS = ["S", "H", "D", "C"]  # spades, hearts, diamonds, clubs
SUIT_SYMBOLS = {"S": "♠", "H": "♥", "D": "♦", "C": "♣"}
RANK_NAMES = {11: "J", 12: "Q", 13: "K", 14: "A"}


# The pot bonus: the winner of the pot gets pot // POT_BONUS_DIVISOR mana, at most POT_BONUS_CAP
# (a huge all-in pot gave the boss 160 mana at once); the boss gets half of it, like its hand.
POT_BONUS_DIVISOR = 10
POT_BONUS_CAP = 50


def pot_bonus(pot, boss=False):
    bonus = min(pot // POT_BONUS_DIVISOR, POT_BONUS_CAP)
    return bonus * BOSS_MANA_RATE // 100 if boss else bonus


def can_sell_hp(chips, hp):
    """The last resort: almost out of chips, and enough HP to sell without dying."""
    return chips <= LAST_RESORT_CHIPS and hp > SELL_HP


def sell_hp(chips, hp, log):
    """Sell SELL_HP of your HP for SELL_HP_CHIPS chips (if allowed). Returns (chips, hp)."""
    if not can_sell_hp(chips, hp):
        return chips, hp
    log.append(f"Last resort: you sell {SELL_HP} HP for {SELL_HP_CHIPS} chips.")
    return chips + SELL_HP_CHIPS, hp - SELL_HP


def starting_pool(boss_level):
    """Mana to deploy troops with before the first hand of a boss (you and the boss)."""
    return STARTING_POOL + POOL_GROWTH * (boss_level - 1)


# ---------- Cards ----------

def make_deck():
    # A card is a tuple: (rank, suit). Ranks go 2..14, where 14 is the ace.
    return [(rank, suit) for suit in SUITS for rank in range(2, 15)]


def card_name(card):
    rank, suit = card
    return RANK_NAMES.get(rank, str(rank)) + SUIT_SYMBOLS[suit]


def show(cards):
    return " ".join(card_name(card) for card in cards)


# ---------- Hand scoring ----------

def card_value(card):
    rank = card[0]
    if rank == 14:
        return 11  # ace (placeholder)
    if rank >= 11:
        return 10  # J, Q, K
    return rank


def hand_type(hand):
    """Name of the poker hand made by 1 to 5 cards."""
    ranks = sorted(card[0] for card in hand)
    # How many times each rank appears, biggest first. e.g. full house -> [3, 2]
    counts = sorted([ranks.count(r) for r in set(ranks)], reverse=True)
    # Straights and flushes need all 5 cards
    five_cards = len(hand) == 5
    is_flush = five_cards and len(set(card[1] for card in hand)) == 1
    is_straight = five_cards and len(set(ranks)) == 5 and ranks[-1] - ranks[0] == 4
    if ranks == [2, 3, 4, 5, 14]:  # ace can also be low: A-2-3-4-5
        is_straight = True

    if is_straight and is_flush:
        return "straight flush"
    if counts[0] == 4:
        return "four of a kind"
    if counts[:2] == [3, 2]:
        return "full house"
    if is_flush:
        return "flush"
    if is_straight:
        return "straight"
    if counts[0] == 3:
        return "three of a kind"
    if counts[:2] == [2, 2]:
        return "two pair"
    if counts[0] == 2:
        return "pair"
    return "high card"


def scoring_cards(hand, name):
    """The cards that actually make the hand. Extra cards don't score."""
    if name in ("straight", "flush", "full house", "straight flush"):
        return list(hand)
    if name == "high card":
        return [max(hand)]  # the highest card only
    ranks = [card[0] for card in hand]
    return [card for card in hand if ranks.count(card[0]) >= 2]


def score_hand(hand, hero_key=None):
    """Returns (hand name, mana) for the cards the player picked. hero_key: whose hand it
    is, for the Goblin King's passive (pairs x PAIR_MULTIPLIER)."""
    name = hand_type(hand)
    base, mult = HAND_SCORING[name]
    value = sum(card_value(card) for card in scoring_cards(hand, name))
    if name == "high card":
        value = value // 2
    mana = (base + value) * mult
    if hero_key == "goblin_king" and name in PAIR_HANDS:
        mana *= PAIR_MULTIPLIER
    return name, mana


def gives_barrier(hero_key, winning_cards):
    """Pietr's passive: an Ace among the cards that won the pot."""
    return hero_key == "pietr" and any(card[0] == 14 for card in winning_cards)


# ---------- Showdown (who wins the pot) ----------

def hand_strength(hand):
    """A value you can compare with > : bigger means a better 5-card poker hand."""
    name = hand_type(hand)
    ranks = [card[0] for card in hand]
    # Most common ranks first, then highest. Full house 9-9-3-3-3 -> [3, 9]
    tiebreak = sorted(set(ranks), key=lambda r: (ranks.count(r), r), reverse=True)
    if name in ("straight", "straight flush") and sorted(ranks) == [2, 3, 4, 5, 14]:
        tiebreak = [5]  # A-2-3-4-5 is the lowest straight
    return (HAND_ORDER.index(name), tiebreak)


def best_hand(cards):
    """Best 5-card poker hand out of 5 to 7 cards."""
    return list(max(combinations(cards, 5), key=hand_strength))


# ---------- Enemy scoring ----------

def best_scoring_hand(cards, hero_key=None):
    """The pick of 1 to 5 cards worth the most mana (for hero_key's passive). The enemy uses
    this, and your gold glow."""
    options = [list(c) for n in range(1, 6) for c in combinations(cards, n)]
    return max(options, key=lambda hand: pick_order(hand, hero_key))


def pick_order(hand, hero_key=None):
    """Most mana first. On a tie (a J and a Q are both worth 10), the higher poker
    hand wins (the Q), and then the pick with fewer cards."""
    name, mana = score_hand(hand, hero_key)
    ranks = sorted((card[0] for card in scoring_cards(hand, name)), reverse=True)
    return (mana, HAND_ORDER.index(name), ranks, -len(hand))
