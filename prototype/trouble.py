"""Look for Trouble: the high-risk, high-reward gamble pile.

Three cards of different ranks are dealt face down and you pick one. If it's the highest
of the three (a 1 in 3 chance), you win big: points, all your HP back and chips. If not,
your whole army runs away. Usable once every COOLDOWN poker games, while you deploy or buy.

No print() or input(): messages go into a `log` list.
"""
import random

import rules

COOLDOWN = 4         # poker games between two uses
WIN_POINTS = 150     # what a win gives: points...
WIN_CHIPS = 200      # ...chips, and all your HP back


def deal():
    """Three face-down cards, all of different ranks (so there's always one highest)."""
    ranks = random.sample(range(2, 15), 3)
    return [(rank, random.choice(rules.SUITS)) for rank in ranks]


def is_win(cards, pick):
    return cards[pick][0] == max(card[0] for card in cards)


def resolve(cards, pick, army, log):
    """Turns the cards over. A win returns True (the caller adds WIN_POINTS, WIN_CHIPS and
    heals the hero); a loss empties the army and returns False."""
    log.append(f"You pick {rules.card_name(cards[pick])}. The cards: {rules.show(cards)}.")
    if is_win(cards, pick):
        log.append(f"Trouble found, trouble beaten! +{WIN_POINTS} points, +{WIN_CHIPS} chips "
                   f"and all your HP back.")
        return True
    log.append(f"Trouble found you instead... your whole army ({len(army)} troops) runs away!")
    army.clear()
    return False
