"""Artefacts: free cards with a special effect, found on the world map (A1).

You start a run with none. The map holds artefacts to pick up (only the Lens of Truth so
far: one per biome, on one branch of the road; skipped if you already have it). Found
artefacts stay for the whole run and can be used once per poker game ("recharge": 1).
In a fight they are also in your pouch (the Pouch button, A2). No print() or input():
messages go into a `log` list, like the other rule files.

To add a new artefact: write an effect function and add an entry to ARTEFACT_TYPES.
An effect gets (target, army, log) and returns True if it worked.
"target" says what the effect works on:
  "table"      - the poker game being played (the target is the PokerGame)
"""
import rules


# ---------- Effects ----------

def lens_of_truth(hand, army, log):
    """Shows you every table card still to come this poker game."""
    if hand is None or hand.betting_done or len(hand.board) == 5:
        log.append("The Lens of Truth has nothing left to show.")
        return False
    hand.revealed = True
    log.append("The Lens of Truth shows the table to come: " + rules.show(hand.upcoming_board()))
    return True


LENS_OF_TRUTH = {"name": "Lens of Truth", "description": "Reveals every table card still to "
                 "come this poker game. Once per poker game.",
                 "target": "table", "effect": lens_of_truth, "recharge": 1}
ARTEFACT_TYPES = [LENS_OF_TRUTH]  # the ones the map can hold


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


def find(artefact_type, owned, log):
    """A map pickup: the artefact joins `owned` (your Artefacts) unless you already have
    one of that kind. Returns True if it was new."""
    if any(a.name == artefact_type["name"] for a in owned):
        return False
    owned.append(Artefact(artefact_type))
    log.append(f"You find the {artefact_type['name']}! {artefact_type['description']}")
    return True
