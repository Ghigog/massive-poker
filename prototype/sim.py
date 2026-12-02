"""Quick balance check: plays many boss fights without the window.

Run from the prototype folder:  python sim.py        (boss 1)
                                 python sim.py 1 3    (boss 1 and boss 3)
                                 python sim.py tune   (try pool / points per hand / Gnome cost)

Simplified on purpose: no betting or chips, both sides play their best-scoring
hand every poker game, and you follow one of the buying strategies below.
"""
import random
import statistics
import sys

import rules
import shop
import units

GNOME, ARCHER, PHOENIX, TURTLE = units.PLAYER_UNITS
MAX_GAMES = 40   # a fight still going after this many poker games counts as a timeout
RUNS = 500       # fights per strategy
boss_level = 1   # the boss being simulated (some units only exist from boss 2)
TUNE_RUNS = 200  # fights per setting in tune mode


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


def turtle_wall(points, army, enemy):
    """Like "mixed", but from boss 2 a Turtle in front for every 3 other troops."""
    while True:
        others = len(army) - count(army, "Turtle")
        if (units.available(TURTLE, boss_level) and count(army, "Turtle") < (others + 2) // 3
                and points >= TURTLE["cost"]):
            points = buy(TURTLE, army, points)
        else:
            before = len(army)
            points = mixed(points, army, enemy)
            if len(army) == before:
                return points


STRATEGIES = {"gnomes only": gnomes_only, "phoenix only": phoenix_only, "turtle wall": turtle_wall,
              "mixed": mixed, "counter": counter}


# ---------- One fight ----------

def best_score(cards):
    return rules.score_hand(rules.best_scoring_hand(cards))[1]


def play(strategy, level):
    """Returns a dict: result, games (poker games played), hp (yours left) and
    buys: for every poker game, whether you bought at least one troop."""
    global boss_level
    boss_level = level
    hp, boss_hp = rules.PLAYER_HP, shop.boss_hp(level)
    enemy_points = shop.enemy_starting_points(level)
    army, enemy = [], []
    # Deployment: both sides spend the starting pool before any cards are dealt
    enemy_points = units.enemy_deploy(enemy_points + rules.STARTING_POOL, enemy, army, [], level)
    points = strategy(rules.STARTING_POOL, army, enemy)
    deployed = len(army) > 0
    buys = []
    result = "timeout"
    for game in range(1, MAX_GAMES + 1):
        deck = rules.make_deck()
        random.shuffle(deck)
        yours, theirs, board = deck[0:2], deck[2:4], deck[4:9]
        enemy_points += best_score(theirs + board)
        enemy_points = units.enemy_shopping(enemy_points, enemy, army, [], level)
        before = len(army)
        points = strategy(points + best_score(yours + board) + rules.POINTS_PER_HAND,
                          army, enemy)
        buys.append(len(army) > before)
        # The side that strikes first alternates every fight (you start)
        hp, boss_hp, _ = units.fight_round(army, enemy, hp, boss_hp, [],
                                           you_first=game % 2 == 1)
        if boss_hp <= 0:
            result = "win"
            break
        if hp <= 0:
            result, hp = "lose", 0
            break
    return {"result": result, "games": len(buys), "hp": hp, "buys": buys, "deployed": deployed}


def buying_stats(results):
    """How often you sit on your hands: share of poker games with no purchase,
    poker games before the first purchase (0 = bought during deployment),
    and the longest run of poker games without buying."""
    idle = sum(r["buys"].count(False) for r in results)
    total = sum(len(r["buys"]) for r in results)
    first, longest = [], []
    for r in results:
        if r["deployed"]:
            first.append(0)
        else:
            first.append(r["buys"].index(True) + 1 if True in r["buys"] else len(r["buys"]))
        streak = best = 0
        for bought in r["buys"]:
            streak = 0 if bought else streak + 1
            best = max(best, streak)
        longest.append(best)
    return 100 * idle // max(total, 1), statistics.median(first), statistics.median(longest)


def summary(results):
    wins = [r for r in results if r["result"] == "win"] or [{"games": 0, "hp": 0}]
    win_rate = 100 * sum(1 for r in results if r["result"] == "win") // len(results)
    games = statistics.median(r["games"] for r in wins)
    hp_left = statistics.median(r["hp"] for r in wins)
    return win_rate, games, hp_left


def report(level):
    print(f"--- Boss {level}: boss HP {shop.boss_hp(level)}, your HP {rules.PLAYER_HP}, "
          f"pool {rules.STARTING_POOL}, +{rules.POINTS_PER_HAND}/hand, Gnome {GNOME['cost']}")
    for name, strategy in STRATEGIES.items():
        results = [play(strategy, level) for _ in range(RUNS)]
        win_rate, games, hp_left = summary(results)
        idle, first, longest = buying_stats(results)
        print(f"{name:13} win {win_rate:3}%   games to win {games:4}   hp left {hp_left:5}   "
              f"| no buy {idle:2}% of games, first buy after {first} games, "
              f"longest dry run {longest}")


def tune(level=1):
    """Tries starting pools, guaranteed points per hand and Gnome costs together
    (they affect each other) with the "mixed" strategy. Target: a typical player
    buys something every 1-2 poker games, and boss 1 still takes ~9-12 games."""
    print(f"Boss {level}, mixed strategy, {TUNE_RUNS} fights each")
    print("pool  +/hand  gnome |  win  games  hp left | no buy  first  longest dry")
    original = GNOME["cost"], rules.STARTING_POOL, rules.POINTS_PER_HAND
    for pool in (0, 200, 355):
        for per_hand in (0, 5, 10):
            for gnome_cost in (20, 25, 30):
                GNOME["cost"], rules.STARTING_POOL, rules.POINTS_PER_HAND = gnome_cost, pool, per_hand
                results = [play(mixed, level) for _ in range(TUNE_RUNS)]
                win_rate, games, hp_left = summary(results)
                idle, first, longest = buying_stats(results)
                print(f"{pool:4}  {per_hand:6}  {gnome_cost:5} | {win_rate:3}%  {games:5}  "
                      f"{hp_left:7} | {idle:5}%  {first:5}  {longest:11}")
    GNOME["cost"], rules.STARTING_POOL, rules.POINTS_PER_HAND = original


if __name__ == "__main__":
    if sys.argv[1:2] == ["tune"]:
        tune(int(sys.argv[2]) if len(sys.argv) > 2 else 1)
    else:
        for level in sys.argv[1:] or ["1"]:
            report(int(level))
