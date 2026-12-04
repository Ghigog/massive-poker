"""Quick balance check: plays many boss fights without the window.

Run from the prototype folder:
    python sim.py            both heroes against boss 1
    python sim.py 1 3        both heroes against boss 1 and boss 3
    python sim.py cards      the unlockable cards: how much each one helps (and stat variants)
    python sim.py tune       try starting pool / points per hand / Gnome cost (Pietr)
    python sim.py stances    always charge / always shield wall vs always normal

Simplified on purpose: no betting or chips, both sides play their best-scoring hand
every poker game (the boss gets rules.BOSS_POINT_RATE of its score). Both sides
deploy the hero's opening army (units.HEROES), then pick up to deck.PICKS different
troops from their troop deck after every poker game, with a buying strategy.
"""
import random
import statistics
import sys

import deck
import rules
import shop
import units

MAX_GAMES = 40   # a fight still going after this many poker games counts as a timeout
RUNS = 500       # fights per line in the report
CARD_RUNS = 400  # fights per line in cards mode
TUNE_RUNS = 200  # fights per setting in tune mode


# ---------- Buying strategies ----------
# (hero, points, choices: the different units left in your deck, armies, level)
# -> (points left, the troop types picked: at most deck.PICKS, each uses one card)

def smart(hero, points, choices, army, enemy, level):
    """The same logic as the AI boss: the troop it wants most, else the priciest."""
    return units.ai_buy(hero, points, choices, army, enemy, [], level, deck.PICKS)


def priciest(hero, points, choices, army, enemy, level):
    return buy_in_order(points, sorted(choices, key=lambda c: -c["cost"]), army)


def cheapest(hero, points, choices, army, enemy, level):
    return buy_in_order(points, sorted(choices, key=lambda c: c["cost"]), army)


def buy_in_order(points, choices, army):
    """Pick the first deck.PICKS types and buy them round and round while points last."""
    types, picked = choices[:deck.PICKS], []
    while any(points >= card["cost"] for card in types):
        for card in types:
            if points >= card["cost"]:
                points = units.buy_unit(card, army, points, [], "You")
                if card not in picked:
                    picked.append(card)
    return points, picked


STRATEGIES = {"smart": smart, "priciest": priciest, "cheapest": cheapest}


# ---------- One fight ----------

def best_score(cards):
    return rules.score_hand(rules.best_scoring_hand(cards))[1]


def sim_unlocks(hero_key, level):
    """Your unlocks by this boss, played simply: after every boss beaten you unlock one
    card from the shop's offer, the priciest."""
    unlocked = []
    for beaten in range(1, level):
        cards = deck.offer(hero_key, beaten, unlocked)
        if cards:
            unlocked.append(max(cards, key=lambda t: t["cost"])["name"])
    return unlocked


def play(hero_key, strategy, level, unlocked=None, stance="normal"):
    """One boss fight. hero_key: the hero you play. unlocked: names of your unlocked cards
    (default: sim_unlocks, one per boss beaten).
    Returns a dict: result, games (poker games played), hp (yours left) and
    buys: for every poker game, whether you bought at least one troop."""
    hero = units.HEROES[hero_key]
    boss_key = units.OTHER_HERO[hero_key]
    boss = units.HEROES[boss_key]
    if unlocked is None:
        unlocked = sim_unlocks(hero_key, level)
    your_deck = deck.Deck(deck.deck_cards(hero_key, unlocked))
    boss_deck = deck.Deck(deck.boss_deck_cards(boss_key, level))
    hp, boss_hp = rules.PLAYER_HP, shop.boss_hp(level)
    army, enemy = [], []
    # Deployment: both sides spend the starting pool before any cards are dealt
    boss_points = units.ai_deploy(boss, shop.enemy_starting_points(level) + rules.starting_pool(level),
                                  enemy, army, boss_deck.card_types(), [], level)
    points = units.ai_deploy(hero, rules.starting_pool(level), army, enemy,
                             your_deck.card_types(), [], level)
    buys = []
    poison = units.new_poison()  # the heroes' poison, kept between fights
    result = "timeout"
    for game in range(1, MAX_GAMES + 1):
        cards = rules.make_deck()
        random.shuffle(cards)
        yours, theirs, board = cards[0:2], cards[2:4], cards[4:9]
        boss_points += best_score(theirs + board) * rules.BOSS_POINT_RATE // 100
        boss_points, bought = units.ai_buy(boss, boss_points, boss_deck.choices(), enemy, army,
                                           [], level, deck.PICKS)
        for card in bought:
            boss_deck.take(card, [])
        points += best_score(yours + board) + rules.POINTS_PER_HAND
        points, bought = strategy(hero, points, your_deck.choices(), army, enemy, level)
        for card in bought:
            your_deck.take(card, [])
        buys.append(bool(bought))
        # The side that strikes first alternates every fight (you start)
        units.set_stance(army, stance)
        hp, boss_hp, _ = units.fight_round(army, enemy, hp, boss_hp, [],
                                           you_first=game % 2 == 1, poison=poison)
        if boss_hp <= 0:
            result = "win"
            break
        if hp <= 0:
            result, hp = "lose", 0
            break
    return {"result": result, "games": len(buys), "hp": hp, "buys": buys}


def summary(results):
    """(win %, median poker games to win, median hp left after a win)"""
    wins = [r for r in results if r["result"] == "win"] or [{"games": 0, "hp": 0}]
    win_rate = 100 * sum(1 for r in results if r["result"] == "win") // len(results)
    return win_rate, statistics.median(r["games"] for r in wins), statistics.median(r["hp"] for r in wins)


def idle_share(results):
    """% of poker games where you bought nothing."""
    idle = sum(r["buys"].count(False) for r in results)
    return 100 * idle // max(1, sum(len(r["buys"]) for r in results))


def report(level):
    print(f"--- Boss {level}: boss HP {shop.boss_hp(level)}, your HP {rules.PLAYER_HP}, "
          f"pool {rules.starting_pool(level)}, +{rules.POINTS_PER_HAND}/hand, "
          f"pick {deck.PICKS} troops")
    for hero_key in units.HEROES:
        boss_key = units.OTHER_HERO[hero_key]
        print(f"  You: {units.HEROES[hero_key]['name']}  (boss extras: "
              f"{', '.join(deck.boss_unlocks(boss_key, level)) or 'none'}; your unlocks: "
              f"one random offer per boss, e.g. {', '.join(sim_unlocks(hero_key, level)) or 'none'})")
        for name, strategy in STRATEGIES.items():
            results = [play(hero_key, strategy, level) for _ in range(RUNS)]
            win_rate, games, hp_left = summary(results)
            print(f"    {name:9} win {win_rate:3}%   games to win {games:4}   hp left {hp_left:5}"
                  f"   | no buy in {idle_share(results):2}% of games")


# ---------- The unlockable cards ----------

# For each unlockable card: the starting card of about the same price, as a yardstick.
# An unlocked card should be a bit better than 2 more copies of its yardstick
# (it cost chips), but not much better.
YARDSTICK = {"Mini Battle Frog": "Gnome", "Piranha Plant": "Elven Archer",
             "Giant Mechanical Bear": "Phoenix", "Swarm of Bees": "Inebriated Goblin",
             "Helicopter": "Mr Skelly", "Headless Horseman": "Bulbous Kondor"}
# Stat variants tried for every card: (attack change, hp change)
VARIANTS = [(0, 0), (-1, 0), (1, 0), (0, -4), (0, 4)]


def card_result(hero_key, level, unlocked=(), extra=None):
    """Your results with some unlocked cards. extra: a starting card to add 2 copies of
    instead (the yardstick)."""
    saved = dict(deck.STARTING_DECK[hero_key])
    if extra:
        deck.STARTING_DECK[hero_key][extra] = saved.get(extra, 0) + deck.UNLOCK_COPIES
    results = [play(hero_key, smart, level, list(unlocked)) for _ in range(CARD_RUNS)]
    deck.STARTING_DECK[hero_key] = saved
    return summary(results)


def line(label, stats):
    win_rate, games, hp_left = stats
    return f"    {label:34} win {win_rate:3}%  games {games:4}  hp left {hp_left:5}"


def cards(levels=(2, 3)):
    """Each unlockable card, unlocked on its own, against its yardstick and no unlock."""
    for level in levels:
        print(f"--- Boss {level} (smart strategy, {CARD_RUNS} fights per line) ---")
        for hero_key in units.HEROES:
            print(f"  You: {units.HEROES[hero_key]['name']}")
            print(line("no unlocks", card_result(hero_key, level)))
            for card in deck.boss_extras(hero_key):  # the cards with a yardstick
                yardstick = YARDSTICK[card["name"]]
                print(line(f"+2 {yardstick} (yardstick)", card_result(hero_key, level, extra=yardstick)))
                original = card["attack"], card["hp"]
                for attack, hp in VARIANTS:
                    card["attack"], card["hp"] = original[0] + attack, original[1] + hp
                    label = (f"+2 {card['name']} {card['attack']}/{card['hp']}/"
                             f"cd{card['cooldown']}")
                    print(line(label, card_result(hero_key, level, [card["name"]])))
                card["attack"], card["hp"] = original


# ---------- Tuning the economy ----------

def tune(level=1):
    """Tries starting pools, guaranteed points per hand and Gnome costs together
    (they affect each other), playing Pietr with the smart strategy."""
    gnome = units.GNOME
    print(f"Boss {level}, Pietr, smart strategy, {TUNE_RUNS} fights each")
    print("pool  +/hand  gnome |  win  games  hp left | no buy")
    original = gnome["cost"], rules.STARTING_POOL, rules.POINTS_PER_HAND
    for pool in (200, 355):
        for per_hand in (0, 5, 10):
            for gnome_cost in (20, 25, 30):
                gnome["cost"], rules.STARTING_POOL, rules.POINTS_PER_HAND = gnome_cost, pool, per_hand
                results = [play("pietr", smart, level) for _ in range(TUNE_RUNS)]
                win_rate, games, hp_left = summary(results)
                print(f"{pool:4}  {per_hand:6}  {gnome_cost:5} | {win_rate:3}%  {games:5}  "
                      f"{hp_left:7} | {idle_share(results):5}%")
    gnome["cost"], rules.STARTING_POOL, rules.POINTS_PER_HAND = original


def stances(levels=(1, 3)):
    """Always fighting in one stance (units.STANCES) against always normal."""
    for level in levels:
        print(f"--- Boss {level}: one stance in every fight ({CARD_RUNS} fights per line) ---")
        for hero_key in units.HEROES:
            for stance in units.STANCES:
                results = [play(hero_key, smart, level, stance=stance) for _ in range(CARD_RUNS)]
                print(line(f"{units.HEROES[hero_key]['name']}: {stance}", summary(results)))


if __name__ == "__main__":
    if sys.argv[1:2] == ["stances"]:
        stances([int(level) for level in sys.argv[2:]] or (1, 3))
    elif sys.argv[1:2] == ["tune"]:
        tune(int(sys.argv[2]) if len(sys.argv) > 2 else 1)
    elif sys.argv[1:2] == ["cards"]:
        cards([int(level) for level in sys.argv[2:]] or (2, 3))
    else:
        for level in sys.argv[1:] or ["1"]:
            report(int(level))
