"""Quick balance check: plays many boss fights without the window.

Run from the prototype folder:  python sim.py        (boss 1)
                                 python sim.py 1 3    (boss 1 and boss 3)

Simplified on purpose: no betting or chips, both sides play their best-scoring
hand every poker game, and you follow one of the buying strategies below.
"""
import random
import statistics
import sys

import rules
import shop
import units

GNOME, ARCHER, PHOENIX = units.PLAYER_UNITS
MAX_GAMES = 40   # a fight still going after this many poker games counts as a timeout
RUNS = 500       # fights per strategy


def count(army, name):
    return sum(1 for unit in army if unit.name == name)


def buy(unit_type, army, points, row=None):
    return units.buy_unit(unit_type, army, points, [], "You", row)


# ---------- Buying strategies: (points, your army, enemy army) -> points left ----------

def gnomes_only(points, army, enemy):
    while points >= GNOME["cost"]:
        points = buy(GNOME, army, points)
    return points


def phoenix_only(points, army, enemy):
    while points >= PHOENIX["cost"]:
        points = buy(PHOENIX, army, points, "front")
    return points


def mixed(points, army, enemy):
    """Roughly 3 Gnomes to 1 Archer, plus a front Phoenix when rich."""
    while True:
        gnomes, archers = count(army, "Gnome"), count(army, "Elven Archer")
        if points >= PHOENIX["cost"] and count(army, "Phoenix") < (gnomes + archers) // 4:
            points = buy(PHOENIX, army, points, "front")
        elif points >= ARCHER["cost"] and archers < gnomes // 3:
            points = buy(ARCHER, army, points)
        elif points >= GNOME["cost"]:
            points = buy(GNOME, army, points)
        else:
            return points


def counter(points, army, enemy):
    """Archers against a Kondor, a Phoenix against Skellies, Gnomes otherwise."""
    while True:
        if (count(enemy, "Bulbous Kondor") and count(army, "Elven Archer") < 2
                and points >= ARCHER["cost"]):
            points = buy(ARCHER, army, points)
        elif (count(enemy, "Mr Skelly") >= 2 and count(army, "Phoenix") < 1
                and points >= PHOENIX["cost"]):
            points = buy(PHOENIX, army, points, "front")
        elif points >= GNOME["cost"]:
            points = buy(GNOME, army, points)
        else:
            return points


STRATEGIES = {"gnomes only": gnomes_only, "phoenix only": phoenix_only,
              "mixed": mixed, "counter": counter}


# ---------- One fight ----------

def best_score(cards):
    return rules.score_hand(rules.best_scoring_hand(cards))[1]


def play(strategy, level):
    """Returns (result, poker games played, your hp left)."""
    hp, boss_hp = rules.PLAYER_HP, shop.boss_hp(level)
    points, enemy_points = 0, shop.enemy_starting_points(level)
    army, enemy = [], []
    for game in range(1, MAX_GAMES + 1):
        deck = rules.make_deck()
        random.shuffle(deck)
        yours, theirs, board = deck[0:2], deck[2:4], deck[4:9]
        enemy_points += best_score(theirs + board)
        enemy_points = units.enemy_shopping(enemy_points, enemy, army, [])
        points = strategy(points + best_score(yours + board), army, enemy)
        # The side that strikes first alternates every fight (you start)
        hp, boss_hp, _ = units.fight_round(army, enemy, hp, boss_hp, [],
                                           you_first=game % 2 == 1)
        if boss_hp <= 0:
            return "win", game, hp
        if hp <= 0:
            return "lose", game, 0
    return "timeout", MAX_GAMES, hp


def report(level):
    print(f"--- Boss {level}: boss HP {shop.boss_hp(level)}, your HP {rules.PLAYER_HP}")
    for name, strategy in STRATEGIES.items():
        results = [play(strategy, level) for _ in range(RUNS)]
        wins = [r for r in results if r[0] == "win"] or [("win", 0, 0)]
        win_rate = 100 * sum(1 for r in results if r[0] == "win") // RUNS
        games = statistics.median(r[1] for r in wins)
        hp_left = statistics.median(r[2] for r in wins)
        print(f"{name:13} win {win_rate:3}%   games to win (median) {games:4}   "
              f"hp left (median) {hp_left}")


if __name__ == "__main__":
    for level in sys.argv[1:] or ["1"]:
        report(int(level))
