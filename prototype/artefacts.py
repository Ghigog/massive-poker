"""Artefacts: free, one-use cards that vanish after being played.

You get one at the start of every boss (see ARTEFACTS_PER_BOSS). Unused ones carry over.
No print() or input(): messages go into a `log` list, like the other rule files.

To add a new artefact: write an effect function and add an entry to ARTEFACT_TYPES.
An effect gets (unit, army, log) and returns True if it worked.
"target" says what the player has to click before the effect happens:
  "back troop" - one of your back-row troops
"""
import random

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


ARTEFACT_TYPES = [
    {"name": "Forward March!", "description": "Move one of your troops from the back row "
                                               "to the front row.",
     "target": "back troop", "effect": forward_march},
]


class Artefact:
    def __init__(self, artefact_type):
        self.name = artefact_type["name"]
        self.description = artefact_type["description"]
        self.target = artefact_type["target"]
        self.effect = artefact_type["effect"]
        self.used = False

    def play(self, unit, army, log):
        """Uses the artefact on a unit. Returns True if it worked (and is now used up)."""
        if self.used:
            return False
        self.used = self.effect(unit, army, log)
        return self.used


def new_artefacts(count=ARTEFACTS_PER_BOSS):
    """Random artefacts for the start of a boss (only one type exists so far)."""
    return [Artefact(random.choice(ARTEFACT_TYPES)) for _ in range(count)]
