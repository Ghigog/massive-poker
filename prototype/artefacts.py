"""Artefacts: free cards with a special effect.

Most are one-use and vanish after being played: you get one at the start of every boss
(see ARTEFACTS_PER_BOSS), and unused ones carry over. Some recharge instead
("recharge": poker games until it can be used again), like the Lens of Truth you start with.
No print() or input(): messages go into a `log` list, like the other rule files.

To add a new artefact: write an effect function and add an entry to ARTEFACT_TYPES.
An effect gets (target, army, log) and returns True if it worked.
"target" says what the effect works on:
  "back troop" - one of your back-row troops (the player clicks it)
  "table"      - the poker game being played (the target is the PokerGame)
"""
import random

import rules

ARTEFACTS_PER_BOSS = 1


# ---------- Effects ----------

def forward_march(unit, army, log):
    """Moves a troop from the back row to the end of the front row."""
    if unit.row != "back":
        log.append(f"The {unit.name} is already at the front.")
        return False
    unit.row = "front"
    # Last in the army list = last in its new row, so it is hit after the troops already there
    army.remove(unit)
    army.append(unit)
    log.append(f"Forward March! The {unit.name} moves to the front row.")
    return True


def lens_of_truth(hand, army, log):
    """Shows you every table card still to come this poker game."""
    if hand is None or hand.betting_done or len(hand.board) == 5:
        log.append("The Lens of Truth has nothing left to show.")
        return False
    hand.revealed = True
    log.append("The Lens of Truth shows the table to come: " + rules.show(hand.upcoming_board()))
    return True


ARTEFACT_TYPES = [
    {"name": "Forward March!", "description": "Move one of your troops from the back row "
                                               "to the front row.",
     "target": "back troop", "effect": forward_march},
]


LENS_OF_TRUTH = {"name": "Lens of Truth", "description": "Reveals every table card still to "
                 "come this poker game. Recharges in 10 poker games.",
                 "target": "table", "effect": lens_of_truth, "recharge": 10}


class Artefact:
    def __init__(self, artefact_type):
        self.name = artefact_type["name"]
        self.description = artefact_type["description"]
        self.target = artefact_type["target"]
        self.effect = artefact_type["effect"]
        self.recharge = artefact_type.get("recharge", 0)  # 0: one use, then it vanishes
        self.charge = 0      # poker games until it's ready again
        self.used = False

    def ready(self):
        return not self.used and self.charge == 0

    def play(self, target, army, log):
        """Uses the artefact. Returns True if it worked."""
        if not self.ready() or not self.effect(target, army, log):
            return False
        if self.recharge:
            self.charge = self.recharge
        else:
            self.used = True  # one-use: it vanishes
        return True

    def tick(self):
        """Called at the start of every poker game: recharging artefacts count down."""
        self.charge = max(0, self.charge - 1)


def starting_artefacts():
    """What you have at the start of a run."""
    return [Artefact(LENS_OF_TRUTH)]


def new_artefacts(count=ARTEFACTS_PER_BOSS):
    """Random artefacts for the start of a boss (only one type exists so far)."""
    return [Artefact(random.choice(ARTEFACT_TYPES)) for _ in range(count)]
