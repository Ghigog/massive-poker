"""Game rules for the poker-troop prototype.

This file has no print() or input(). Functions that need to say something
add text to a `log` list instead, and the window (gui.py) shows it.
"""
import random

# ---------- Settings (placeholder numbers, tune later) ----------

DECAY = 0.30              # 30% of unspent points are lost at the end of each round
PLAYER_HP = 30
ENEMY_HP = 100
ENEMY_DAMAGE_DIVISOR = 5  # enemy damage = enemy hand score // this

HAND_MULTIPLIERS = {
    "high card": 1,
    "pair": 2,
    "two pair": 2,
    "three of a kind": 3,
    "straight": 4,
    "flush": 4,
    "full house": 5,
    "four of a kind": 6,
    "straight flush": 8,
}

TROOP_TYPES = [
    {"name": "Angry Goblin", "cost": 10, "attack": 3, "hp": 5, "cooldown": 1},
    {"name": "Knight-ish", "cost": 25, "attack": 10, "hp": 15, "cooldown": 2},
    {"name": "Phoenix", "cost": 60, "attack": 40, "hp": 20, "cooldown": 4},
]

SUITS = ["S", "H", "D", "C"]  # spades, hearts, diamonds, clubs
SUIT_SYMBOLS = {"S": "♠", "H": "♥", "D": "♦", "C": "♣"}
RANK_NAMES = {11: "J", 12: "Q", 13: "K", 14: "A"}


# ---------- Cards ----------

def make_deck():
    # A card is a tuple: (rank, suit). Ranks go 2..14, where 14 is the ace.
    return [(rank, suit) for suit in SUITS for rank in range(2, 15)]


def card_name(card):
    rank, suit = card
    return RANK_NAMES.get(rank, str(rank)) + SUIT_SYMBOLS[suit]


def show(cards):
    return " ".join(card_name(card) for card in cards)


def draw(deck, discard, count):
    hand = []
    for _ in range(count):
        if not deck:  # deck ran out: shuffle the discard pile back in
            deck.extend(discard)
            discard.clear()
            random.shuffle(deck)
        hand.append(deck.pop())
    return hand


# ---------- Hand scoring ----------

def card_value(card):
    rank = card[0]
    if rank == 14:
        return 11  # ace (placeholder)
    if rank >= 11:
        return 10  # J, Q, K
    return rank


def hand_type(hand):
    ranks = sorted(card[0] for card in hand)
    # How many times each rank appears, biggest first. e.g. full house -> [3, 2]
    counts = sorted([ranks.count(r) for r in set(ranks)], reverse=True)
    is_flush = len(set(card[1] for card in hand)) == 1
    is_straight = len(set(ranks)) == 5 and ranks[-1] - ranks[0] == 4  # ignores A-2-3-4-5 for now

    if is_straight and is_flush:
        return "straight flush"
    if counts[0] == 4:
        return "four of a kind"
    if counts == [3, 2]:
        return "full house"
    if is_flush:
        return "flush"
    if is_straight:
        return "straight"
    if counts[0] == 3:
        return "three of a kind"
    if counts == [2, 2, 1]:
        return "two pair"
    if counts[0] == 2:
        return "pair"
    return "high card"


def score_hand(hand):
    name = hand_type(hand)
    base = sum(card_value(card) for card in hand)  # all 5 cards count, for now
    return name, base * HAND_MULTIPLIERS[name]


# ---------- Troops ----------

class Troop:
    def __init__(self, troop_type):
        self.name = troop_type["name"]
        self.cost = troop_type["cost"]
        self.attack = troop_type["attack"]
        self.hp = troop_type["hp"]
        self.cooldown = troop_type["cooldown"]
        self.charge = 0  # goes up by 1 each round; attacks when it reaches cooldown


def buy_troop(troop_type, troops, points, log):
    if points < troop_type["cost"]:
        log.append("Not enough points.")
        return points
    troops.append(Troop(troop_type))
    log.append(f"{troop_type['name']} joins your army!")
    return points - troop_type["cost"]


def troops_attack(troops, enemy_hp, points, pay_each_attack, log):
    for troop in troops:
        troop.charge += 1
        if troop.charge < troop.cooldown:
            log.append(f"{troop.name} is charging ({troop.charge}/{troop.cooldown}).")
            continue
        if pay_each_attack:
            if points < troop.cost:
                log.append(f"{troop.name} is ready but you can't pay {troop.cost}.")
                continue
            points -= troop.cost
        troop.charge = 0
        enemy_hp -= troop.attack
        log.append(f"{troop.name} hits the enemy for {troop.attack}!")
    return enemy_hp, points


# ---------- Enemy ----------

def enemy_attack(enemy_hand, troops, player_hp, log):
    name, score = score_hand(enemy_hand)
    damage = score // ENEMY_DAMAGE_DIVISOR
    log.append(f"Enemy reveals {show(enemy_hand)}: {name}, score {score}, attacks for {damage}!")

    if troops:  # the first troop in line takes the hit
        target = troops[0]
        target.hp -= damage
        log.append(f"{target.name} takes {damage} damage ({max(target.hp, 0)} hp left).")
        if target.hp <= 0:
            log.append(f"{target.name} has fallen!")
            troops.pop(0)
    else:
        player_hp -= damage
        log.append(f"You take {damage} damage!")
    return player_hp


# ---------- End of round ----------

def decay(points):
    return int(points * (1 - DECAY))
