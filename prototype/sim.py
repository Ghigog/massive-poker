"""Quick balance check: plays many boss fights without the window.

Run from the prototype folder:
    python sim.py            both heroes against boss 1
    python sim.py 1 3        both heroes against boss 1 and boss 3
    python sim.py tune       try starting pool / mana per hand / Gnome cost (Pietr)
    python sim.py stats 1 3  per troop: fights survived on average and share of its side's damage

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
RUNS = 300       # fights per line in the report
TUNE_RUNS = 200  # fights per setting in tune mode


# ---------- Playing strategies ----------
# (hero, mana, your deck (deck.Deck: play from its hand), armies, level)
# -> (mana left, the cards played)

def smart(hero, mana, hand_deck, army, enemy, level, cap=units.MAX_TROOPS):
    """The same logic as the AI boss (the troop it wants most, else the priciest), but
    like a player it spends all its spare mana fortifying once the field is full."""
    return units.ai_play(hero, mana, hand_deck, army, enemy, [], level, fortifies=99, cap=cap)


STRATEGIES = {"smart": smart}


# ---------- One fight ----------

def best_score(cards, hero_key=None):
    """The mana of the best pick (with hero_key's passive: the Goblin King's pairs x2)."""
    return rules.score_hand(rules.best_scoring_hand(cards, hero_key), hero_key)[1]


def shield(hero_key, winner_army, cards):
    """Pietr's passive: the pot's winner had an Ace among its 5 best cards: a barrier on its
    priciest troop for the next fight (the sim has no betting: the best hand wins)."""
    best = rules.best_hand(cards)
    if rules.gives_barrier(hero_key, best):
        unit = units.ai_barrier(winner_army)
        if unit:
            units.give_barrier(unit, [], hero_key)


def play(hero_key, strategy, level, upgrades=None, your_cards=None):
    """One boss fight. hero_key: the hero you play. upgrades: yours (shop, oasis; run mode),
    your_cards: your deck (default: the default deck). The boss has its bonuses for this
    level (shop.boss_upgrades, boss_cards).
    Returns a dict: result, games (poker games played), hp (yours left) and
    buys: for every poker game, whether you bought at least one troop."""
    upgrades = upgrades or {}
    hero = units.HEROES[hero_key]
    boss_key = units.OTHER_HERO[hero_key]
    boss = units.HEROES[boss_key]
    cards_in = your_cards or deck.default_deck(hero_key)
    your_deck = deck.Deck([shop.upgraded(c, upgrades) if deck.is_troop(c) else c for c in cards_in])
    boss_deck = deck.Deck(shop.boss_cards(boss_key, level))
    bonuses = shop.boss_upgrades(level)
    your_cap, boss_cap = shop.troop_cap(upgrades), shop.troop_cap(bonuses)
    mana_rate = 100 + upgrades.get("mana_bonus", 0)
    hp, boss_hp = rules.PLAYER_HP + upgrades.get("max_hp", 0), shop.boss_hp(level)
    max_hp = hp
    army, enemy = [], []
    armies = {"you": army, "enemy": enemy}
    chips = {"you": 10 ** 6, "enemy": 10 ** 6}  # no betting in the sim
    hps = {"you": hp, "enemy": boss_hp}

    def boss_turn(boss_mana):
        boss_mana, _ = units.ai_play(boss, boss_mana, boss_deck, enemy, army, [], level, cap=boss_cap)
        return effects.ai_play_effects(boss_deck, boss_mana, "enemy", armies, chips, hps, [], "boss")

    def your_turn(mana):
        mana, played = strategy(hero, mana, your_deck, army, enemy, level, your_cap)
        before = len(your_deck.played)
        mana = effects.ai_play_effects(your_deck, mana, "you", armies, chips, hps, [], "you")
        return mana, bool(played) or len(your_deck.played) > before

    # Deployment: both sides draw a hand and spend the starting pool on it
    your_deck.refill()
    boss_deck.refill()
    boss_mana = boss_turn(shop.enemy_starting_mana(level) + rules.starting_pool(level))
    mana, _ = your_turn(rules.starting_pool(level))
    buys = []
    # The heroes' poison (kept between fights) and their Magic Mushrooms
    poison = units.new_poison(upgrades.get("mushroom", 0) > 0, bonuses.get("mushroom", 0) > 0)
    result = "timeout"
    for game in range(1, MAX_GAMES + 1):
        cards = rules.make_deck()
        random.shuffle(cards)
        yours, theirs, board = cards[0:2], cards[2:4], cards[4:9]
        your_deck.bury(army)  # dead troops' cards to the graveyard (reshuffled when the pile is empty)
        boss_deck.bury(enemy)
        your_deck.refill()  # every poker game: back to a hand of HAND_SIZE
        boss_deck.refill()
        boss_mana += best_score(theirs + board, boss_key) * rules.BOSS_MANA_RATE // 100
        boss_mana = boss_turn(boss_mana)
        mana += best_score(yours + board, hero_key) * mana_rate // 100 + rules.MANA_PER_HAND
        mana, played = your_turn(mana)
        # Who wins the pot (no betting: the better hand); Pietr's Aces give a barrier
        yours_best, theirs_best = rules.best_hand(yours + board), rules.best_hand(theirs + board)
        if rules.hand_strength(yours_best) > rules.hand_strength(theirs_best):
            shield(hero_key, army, yours + board)
        elif rules.hand_strength(theirs_best) > rules.hand_strength(yours_best):
            shield(boss_key, enemy, theirs + board)
        buys.append(played)
        hp, boss_hp = hps["you"], hps["enemy"]  # Firestorm
        # The side that strikes first alternates every fight (you start)
        # Drinking (part B #7): each side's Goblins drink when that side is losing on HP
        if units.ai_drinks(hps["you"], max_hp, hps["enemy"], shop.boss_hp(level)):
            units.drink(army, [], "you")
        if units.ai_drinks(hps["enemy"], shop.boss_hp(level), hps["you"], max_hp):
            units.drink(enemy, [], "boss")
        TRACK["seen"].update(army + enemy)
        hp, boss_hp, _ = units.fight_round(army, enemy, hp, boss_hp, [],
                                           you_first=game % 2 == 1, poison=poison)
        for unit in army + enemy:  # made it through this fight
            unit.sim_fights = getattr(unit, "sim_fights", 0) + 1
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



# ---------- Troop stats: fights survived and damage share ----------
# Counted by wrapping the damage functions of units.py (only in stats mode).

TRACK = {"seen": set(), "damage": {}}


def credit(unit, amount):
    if unit.ability == "wall" or amount <= 0:
        return
    key = units.family(unit)
    TRACK["damage"][key] = TRACK["damage"].get(key, 0) + amount


def install_tracking():
    hit, hit_hero, throw = units.hit, units.hit_hero, units.kondor_throw

    def tracked_hit(unit, target, damage, defenders, log):
        before = target.hp
        loot = hit(unit, target, damage, defenders, log)
        credit(unit, before - max(target.hp, 0))  # a reborn Phoenix: counts as 0
        return loot

    def tracked_hit_hero(unit, army, hero_hp, *args, **kwargs):
        after = hit_hero(unit, army, hero_hp, *args, **kwargs)
        credit(unit, hero_hp - after)
        return after

    def tracked_throw(kondor, army, hero_hp, hero_name, log, *args):
        after = throw(kondor, army, hero_hp, hero_name, log, *args)
        credit(kondor, hero_hp - after)
        return after

    units.hit, units.hit_hero, units.kondor_throw = tracked_hit, tracked_hit_hero, tracked_throw


def troop_stats(levels):
    install_tracking()
    for level in levels:
        print(f"--- Boss {level}: per troop, {RUNS} fights per hero ---")
        fights, damage = {}, {}
        for hero_key in units.HEROES:
            TRACK["damage"] = {}
            for _ in range(RUNS):
                TRACK["seen"] = set()
                play(hero_key, smart, level)
                for unit in TRACK["seen"]:
                    key = units.family(unit)
                    fights.setdefault(key, []).append(getattr(unit, "sim_fights", 0))
            for name, amount in TRACK["damage"].items():
                damage[name] = damage.get(name, 0) + amount
        sides = {"pietr": [u["name"] for u in units.PIETR_UNITS[:7]],
                 "goblin_king": [u["name"] for u in units.GOBLIN_UNITS[:7]]}
        for side, names in sides.items():
            total = sum(damage.get(n, 0) for n in names) or 1
            print(f"  {units.HEROES[side]['name']}'s troops   fights survived (avg)   damage share")
            for name in names:
                if name in fights:
                    print(f"    {name:24} {statistics.mean(fights[name]):5.2f}   ({len(fights[name]):5} units)"
                          f"   {100 * damage.get(name, 0) / total:5.1f}%")
            every = [f for n in names for f in fights.get(n, [])]
            print(f"    {'average':24} {statistics.mean(every):5.2f}")


# ---------- A whole run (part B #11): does a player buying normally keep pace? ----------
# Between bosses the player gets the boss loot and (from boss 2) the new boss's stake, ignores
# betting wins and losses, and:
#   - unlocks the cheaper of the two offered variants and adds it to the deck (keeping 400 chips)
#   - stops at an oasis after odd bosses (a random troop upgrade), at a shop after even ones,
#     and at both from boss 3 on
#   - at a shop buys upgrades in SHOP_PRIORITY order while keeping KEEP_CHIPS chips

KEEP_CHIPS = 400
SHOP_PRIORITY = ["Sharp Steel", "Thick Hides", "Bigger Camp", "Healthy Breakfast",
                 "Combat Training", "Magic Mushroom"]


def shop_visit(chips, upgrades):
    for name in SHOP_PRIORITY:
        item = next(i for i in shop.HERO_ITEMS if i["name"] == name)
        while shop.can_buy(item, upgrades) and chips - shop.price(item, upgrades) >= KEEP_CHIPS:
            chips = shop.buy_upgrade(item, chips, upgrades, [])
    return chips


def play_run(hero_key):
    """One biome: bosses 1 to 6. Returns [(level, result, games), ...] until a loss."""
    upgrades = {item["key"]: 0 for item in shop.SHOP_ITEMS}
    cards, unlocked, chips = list(deck.default_deck(hero_key)), [], 800
    results = []
    for level in range(1, shop.BOSSES_PER_BIOME + 1):
        if level > 1:
            chips += shop.NEW_BOSS_CHIPS
        fight = play(hero_key, smart, level, upgrades, cards)
        results.append((level, fight["result"], fight["games"]))
        if fight["result"] != "win":
            break
        chips += shop.boss_loot(level)
        offer = sorted(deck.unlock_offer(hero_key, unlocked), key=deck.unlock_price)
        if offer and chips - deck.unlock_price(offer[0]) >= KEEP_CHIPS:
            chips = deck.unlock(offer[0], chips, unlocked, [])
            cards.append(offer[0])
        if level % 2 == 1 or level >= 3:  # an oasis
            shop.take_upgrade(random.choice(shop.TROOP_UPGRADES[hero_key]), upgrades, [])
        if level % 2 == 0 or level >= 3:  # a shop
            chips = shop_visit(chips, upgrades)
    return results


def run_report(runs=RUNS):
    """python sim.py run: whole runs, both heroes; per boss: reached, won, median games."""
    for hero_key in units.HEROES:
        per_level = {}
        for _ in range(runs):
            for level, result, games in play_run(hero_key):
                per_level.setdefault(level, []).append((result, games))
        print(f"  {units.HEROES[hero_key]['name']}: {runs} runs")
        for level in sorted(per_level):
            fights = per_level[level]
            wins = [g for r, g in fights if r == "win"]
            print(f"    boss {level}: reached {100 * len(fights) // runs:3}%   won {100 * len(wins) // max(1, len(fights)):3}%"
                  f"   poker games (wins) median {statistics.median(wins) if wins else 0:4}")


# ---------- Retune (part B #10): scale every troop's ATK and HP ----------

def scale_troops(atk_pct, hp_pct):
    """Changes every troop's attack (bite and fire too) and HP in place, by percent."""
    for hero in units.HEROES.values():
        for t in hero["units"]:
            for stat in ("attack", "bite", "fire"):
                if t.get(stat):
                    t[stat] = max(1, round(t[stat] * atk_pct / 100))
            t["hp"] = max(1, round(t["hp"] * hp_pct / 100))


def retune(atk_pct, hp_pct, levels):
    """python sim.py retune ATK% HP% [levels]: fights survived and games with scaled troops."""
    scale_troops(atk_pct, hp_pct)
    print(f"=== troops at ATK {atk_pct}% HP {hp_pct}% ===")
    for level in levels:
        report(level)
    troop_stats(levels)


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
    if sys.argv[1:2] == ["run"]:
        run_report()
    elif sys.argv[1:2] == ["retune"]:
        retune(int(sys.argv[2]), int(sys.argv[3]), [int(level) for level in sys.argv[4:]] or [1, 3, 6])
    elif sys.argv[1:2] == ["stats"]:
        troop_stats([int(level) for level in sys.argv[2:]] or [1])
    elif sys.argv[1:2] == ["tune"]:
        tune(int(sys.argv[2]) if len(sys.argv) > 2 else 1)
    else:
        for level in sys.argv[1:] or ["1"]:
            report(int(level))
