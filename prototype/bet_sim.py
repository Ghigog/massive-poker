"""Betting sim (B4): is folding over and over while you're ahead a dominant strategy?

Run from the prototype folder:
    python bet_sim.py            boss 1 and boss 3
    python bet_sim.py 1 3 5      those bosses

Unlike sim.py this plays the real poker of every game (poker.PokerGame: No-Limit, 4
betting rounds, the boss's betting AI), with chips, folds and their costs, then the cards
and the fight like sim.py (both sides: units.ai_play + effects.ai_play_effects, your
side fortifying freely). A fight ends when a hero drops or a side runs out of chips.

What a fold does (as in the game, main.gd after_betting): nobody scores that poker game,
the other side gets rules.FOLD_CONSOLATION mana, every troop of the folder takes
units.FOLD_DAMAGE, and the folder loses what it already put in the pot. Your forage
(rules.MANA_PER_HAND) comes either way.

Your betting strategies (the boss always uses its own AI):
    caller       check or call every bet, never raise or fold
    sensible     raise with strong hands, call with fair ones, fold weak hands to big bets
    fold_ahead   like sensible, but fold every hand at once while you're "ahead" (your
                 hero has a bigger share of its HP left and at least as many troops)
    always_fold  fold every hand at once (the extreme case)
"""
import random
import statistics
import sys

import deck
import effects
import poker
import rules
import shop
import units

RUNS = 300
MAX_GAMES = 40


def best_score(cards, hero_key=None):
    """The mana of the best pick (with hero_key's passive: the Goblin King's pairs x2)."""
    return rules.score_hand(rules.best_scoring_hand(cards, hero_key), hero_key)[1]


def strength(hand):
    """Your hand strength 0-3, judged like the boss judges its own (poker.py)."""
    saved = hand.hole["enemy"]
    hand.hole["enemy"] = hand.hole["you"]
    value = hand.enemy_hand_strength()
    hand.hole["enemy"] = saved
    return value


def sensible(hand, state):
    s = strength(hand)
    call = hand.to_call("you")
    if hand.can_raise("you") and s >= 2 and hand.street_bets["you"] <= hand.street_bets["enemy"]:
        return "raise", "half pot" if s == 2 else "pot"
    if call == 0:
        return "check", "min"
    price = call / (hand.pot + call)
    return ("call", "min") if poker.EQUITY[s] >= price else ("fold", "min")


def caller(hand, state):
    return "call", "min"


def fold_ahead(hand, state):
    if state["ahead"]():
        return ("check", "min") if hand.can_check("you") else ("fold", "min")
    return sensible(hand, state)


def always_fold(hand, state):
    return ("check", "min") if hand.can_check("you") else ("fold", "min")


STRATEGIES = {"caller": caller, "sensible": sensible, "fold_ahead": fold_ahead,
              "always_fold": always_fold}


def play(hero_key, bet, level):
    """One boss fight with real betting. Returns result, games, folds (yours)."""
    hero, boss_key = units.HEROES[hero_key], units.OTHER_HERO[hero_key]
    boss = units.HEROES[boss_key]
    your_deck = deck.Deck(deck.default_deck(hero_key))
    boss_deck = deck.Deck(deck.default_deck(boss_key))
    army, enemy = [], []
    armies = {"you": army, "enemy": enemy}
    chips = {"you": poker.STARTING_CHIPS, "enemy": shop.boss_chips(level)}
    hps = {"you": rules.PLAYER_HP, "enemy": shop.boss_hp(level)}
    poison = units.new_poison()

    def ahead():
        return (hps["you"] / rules.PLAYER_HP > hps["enemy"] / shop.boss_hp(level)
                and len(army) >= len(enemy))

    def turns(mana, boss_mana):
        boss_mana, _ = units.ai_play(boss, boss_mana, boss_deck, enemy, army, [], level)
        boss_mana = effects.ai_play_effects(boss_deck, boss_mana, "enemy", armies, chips, hps, [], "boss")
        mana, _ = units.ai_play(hero, mana, your_deck, army, enemy, [], level, fortifies=99)
        mana = effects.ai_play_effects(your_deck, mana, "you", armies, chips, hps, [], "You")
        return mana, boss_mana

    your_deck.refill()
    boss_deck.refill()
    mana, boss_mana = turns(rules.starting_pool(level),
                            rules.starting_pool(level) + shop.enemy_starting_mana(level))
    dealer, folds, result = "enemy", 0, "timeout"
    for game in range(1, MAX_GAMES + 1):
        your_deck.bury(army)  # dead troops' cards to the graveyard
        boss_deck.bury(enemy)
        your_deck.refill()
        boss_deck.refill()
        dealer = poker.OTHER[dealer]
        log = []
        hand = poker.PokerGame(chips, dealer, log)
        hand.enemy_hp_share = hps["enemy"] / shop.boss_hp(level)
        while not hand.betting_done:
            who = hand.to_act
            if chips[who] == 0:
                hand.act(who, "call", log)
            elif who == "enemy":
                action, option = hand.enemy_choice()
                hand.act("enemy", action, log, option or "min")
            else:
                action, option = bet(hand, {"ahead": ahead})
                hand.act("you", action, log, option)
        hand.finish(log)
        mana += rules.MANA_PER_HAND
        if hand.folded == "you":
            folds += 1
            boss_mana += rules.FOLD_CONSOLATION
            units.fold_penalty(army, [])
        elif hand.folded == "enemy":
            mana += rules.FOLD_CONSOLATION
            units.fold_penalty(enemy, [])
        else:
            bonus = rules.pot_bonus(hand.final_pot)
            mana += best_score(hand.hole["you"] + hand.board, hero_key) + (bonus if hand.winner == "you" else 0)
            boss_mana += (best_score(hand.hole["enemy"] + hand.board, boss_key) * rules.BOSS_MANA_RATE // 100
                          + (rules.pot_bonus(hand.final_pot, boss=True) if hand.winner == "enemy" else 0))
        mana, boss_mana = turns(mana, boss_mana)
        if hand.folded is None and hand.winner in ("you", "enemy"):  # Pietr's Aces: a barrier
            key = hero_key if hand.winner == "you" else boss_key
            if rules.gives_barrier(key, rules.best_hand(hand.hole[hand.winner] + hand.board)):
                unit = units.ai_barrier(armies[hand.winner])
                if unit:
                    units.give_barrier(unit, [], key)
        if units.ai_drinks(hps["you"], rules.PLAYER_HP, hps["enemy"], shop.boss_hp(level)):
            units.drink(army, [], "you")  # drinking (part B #7): when losing
        if units.ai_drinks(hps["enemy"], shop.boss_hp(level), hps["you"], rules.PLAYER_HP):
            units.drink(enemy, [], "boss")
        chips["you"], hps["you"] = rules.sell_hp(chips["you"], hps["you"], [])  # the last resort
        hps["you"], hps["enemy"], _ = units.fight_round(army, enemy, hps["you"], hps["enemy"], [],
                                                        you_first=game % 2 == 1, poison=poison)
        if chips["you"] == 0 or hps["you"] <= 0:
            result = "lose"
            break
        if chips["enemy"] == 0 or hps["enemy"] <= 0:
            result = "win"
            break
    return {"result": result, "games": game, "folds": folds}


def report(level):
    print(f"--- Boss {level}: real betting, {RUNS} fights per line ---")
    for hero_key in units.HEROES:
        for name, bet in STRATEGIES.items():
            results = [play(hero_key, bet, level) for _ in range(RUNS)]
            wins = sum(r["result"] == "win" for r in results)
            games = statistics.median(r["games"] for r in results)
            folds = statistics.mean(r["folds"] / r["games"] for r in results)
            print(f"  {units.HEROES[hero_key]['name']:16} {name:12} win {100 * wins // RUNS:3}%"
                  f"   games {games:4}   you fold {100 * folds:3.0f}% of poker games")


if __name__ == "__main__":
    for level in sys.argv[1:] or ["1", "3"]:
        report(int(level))
