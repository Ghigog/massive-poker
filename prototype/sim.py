"""Quick balance check: plays many boss fights without the window.

Run from the prototype folder:
    python sim.py            both heroes against boss 1
    python sim.py 1 3        both heroes against boss 1 and boss 3
    python sim.py tune       try starting pool / mana per hand / Gnome cost (Pietr)

Simplified on purpose: no betting or chips, both sides play their best-scoring hand
every poker game (the boss gets rules.BOSS_MANA_RATE of its score). Both sides use
deck.default_deck (20 cards) and play troop and effect cards from a hand of
deck.HAND_SIZE, refilled every poker game (units.ai_play, effects.ai_play_effects).
"""
import random
import statistics
import sys

import deck
import effects
import rules
import shop
import units

MAX_GAMES = 40   # a fight still going after this many poker games counts as a timeout
RUNS = 500       # fights per line in the report
TUNE_RUNS = 200  # fights per setting in tune mode


# ---------- Playing strategies ----------
# (hero, mana, your deck (deck.Deck: play from its hand), armies, level)
# -> (mana left, the cards played)

def smart(hero, mana, hand_deck, army, enemy, level):
    """The same logic as the AI boss (the troop it wants most, else the priciest), but
    like a player it spends all its spare mana fortifying once the field is full."""
    return units.ai_play(hero, mana, hand_deck, army, enemy, [], level, fortifies=99)


STRATEGIES = {"smart": smart}


# ---------- One fight ----------

def best_score(cards):
    return rules.score_hand(rules.best_scoring_hand(cards))[1]


def play(hero_key, strategy, level):
    """One boss fight. hero_key: the hero you play. Both sides use their default deck.
    Returns a dict: result, games (poker games played), hp (yours left) and
    buys: for every poker game, whether you bought at least one troop."""
    hero = units.HEROES[hero_key]
    boss_key = units.OTHER_HERO[hero_key]
    boss = units.HEROES[boss_key]
    your_deck = deck.Deck(deck.default_deck(hero_key))
    boss_deck = deck.Deck(deck.default_deck(boss_key))
    hp, boss_hp = rules.PLAYER_HP, shop.boss_hp(level)
    army, enemy = [], []
    armies = {"you": army, "enemy": enemy}
    chips = {"you": 10 ** 6, "enemy": 10 ** 6}  # no betting in the sim
    hps = {"you": hp, "enemy": boss_hp}

    def boss_turn(boss_mana):
        boss_mana, _ = units.ai_play(boss, boss_mana, boss_deck, enemy, army, [], level)
        return effects.ai_play_effects(boss_deck, boss_mana, "enemy", armies, chips, hps, [], "boss")

    def your_turn(mana):
        mana, played = strategy(hero, mana, your_deck, army, enemy, level)
        before = len(your_deck.played)
        mana = effects.ai_play_effects(your_deck, mana, "you", armies, chips, hps, [], "you")
        return mana, bool(played) or len(your_deck.played) > before

    # Deployment: both sides draw a hand and spend the starting pool on it
    your_deck.refill()
    boss_deck.refill()
    boss_mana = boss_turn(shop.enemy_starting_mana(level) + rules.starting_pool(level))
    mana, _ = your_turn(rules.starting_pool(level))
    buys = []
    poison = units.new_poison()  # the heroes' poison, kept between fights
    result = "timeout"
    for game in range(1, MAX_GAMES + 1):
        cards = rules.make_deck()
        random.shuffle(cards)
        yours, theirs, board = cards[0:2], cards[2:4], cards[4:9]
        your_deck.refill()  # every poker game: back to a hand of HAND_SIZE
        boss_deck.refill()
        boss_mana += best_score(theirs + board) * rules.BOSS_MANA_RATE // 100
        boss_mana = boss_turn(boss_mana)
        mana += best_score(yours + board) + rules.MANA_PER_HAND
        mana, played = your_turn(mana)
        buys.append(played)
        hp, boss_hp = hps["you"], hps["enemy"]  # Firestorm
        # The side that strikes first alternates every fight (you start)
        hp, boss_hp, _ = units.fight_round(army, enemy, hp, boss_hp, [],
                                           you_first=game % 2 == 1, poison=poison)
        hps["you"], hps["enemy"] = hp, boss_hp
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
          f"pool {rules.starting_pool(level)}, +{rules.MANA_PER_HAND}/hand, "
          f"hand of {deck.HAND_SIZE}")
    for hero_key in units.HEROES:
        print(f"  You: {units.HEROES[hero_key]['name']}")
        for name, strategy in STRATEGIES.items():
            results = [play(hero_key, strategy, level) for _ in range(RUNS)]
            win_rate, games, hp_left = summary(results)
            print(f"    {name:9} win {win_rate:3}%   games to win {games:4}   hp left {hp_left:5}"
                  f"   | no buy in {idle_share(results):2}% of games")


def line(label, stats):
    win_rate, games, hp_left = stats
    return f"    {label:34} win {win_rate:3}%  games {games:4}  hp left {hp_left:5}"



# ---------- Tuning the economy ----------

def tune(level=1):
    """Tries starting pools, guaranteed mana per hand and Gnome costs together
    (they affect each other), playing Pietr with the smart strategy."""
    gnome = units.GNOME
    print(f"Boss {level}, Pietr, smart strategy, {TUNE_RUNS} fights each")
    print("pool  +/hand  gnome |  win  games  hp left | no buy")
    original = gnome["cost"], rules.STARTING_POOL, rules.MANA_PER_HAND
    for pool in (200, 355):
        for per_hand in (0, 5, 10):
            for gnome_cost in (20, 25, 30):
                gnome["cost"], rules.STARTING_POOL, rules.MANA_PER_HAND = gnome_cost, pool, per_hand
                results = [play("pietr", smart, level) for _ in range(TUNE_RUNS)]
                win_rate, games, hp_left = summary(results)
                print(f"{pool:4}  {per_hand:6}  {gnome_cost:5} | {win_rate:3}%  {games:5}  "
                      f"{hp_left:7} | {idle_share(results):5}%")
    gnome["cost"], rules.STARTING_POOL, rules.MANA_PER_HAND = original


if __name__ == "__main__":
    if sys.argv[1:2] == ["tune"]:
        tune(int(sys.argv[2]) if len(sys.argv) > 2 else 1)
    else:
        for level in sys.argv[1:] or ["1"]:
            report(int(level))
