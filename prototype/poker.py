"""One game of heads-up, fixed-limit Texas Hold'em.

No tkinter here either: the window asks this class what is allowed,
tells it what the player did, and reads the results.

A poker game has 4 betting rounds ("streets"):
  pre-flop (2 cards each, empty table) -> flop (3 table cards)
  -> turn (4th table card) -> river (5th table card)
"""
import random

import rules

# ---------- Chip settings ----------
# Worst case per game: 2 bets on each street = 20 + 20 + 40 + 40 = 120 chips.
# 1000 / 120 = 8.3, so even losing every game at the maximum lasts 8 games.
STARTING_CHIPS = 1000
SMALL_BLIND = 5
BIG_BLIND = 10
SMALL_BET = 10            # bet size pre-flop and on the flop
BIG_BET = 20              # bet size on the turn and river
MAX_BETS_PER_STREET = 2   # a bet and one raise (the big blind counts as the first bet)

STREETS = ["pre-flop", "flop", "turn", "river"]
NEW_TABLE_CARDS = {"flop": 3, "turn": 1, "river": 1}
OTHER = {"you": "enemy", "enemy": "you"}


class PokerGame:
    def __init__(self, chips, dealer, log):
        self.chips = chips      # {"you": 1500, "enemy": 1500}, shared with the window
        self.dealer = dealer    # the dealer posts the small blind
        self.deck = rules.make_deck()
        random.shuffle(self.deck)
        self.hole = {"you": self.deal(2), "enemy": self.deal(2)}
        self.board = []         # the cards in the middle of the table
        self.pot = 0
        self.street = 0         # index into STREETS
        self.folded = None      # "you" or "enemy" if someone folded
        self.betting_done = False
        self.winner = None
        self.final_pot = 0
        self.start_street()
        # Blinds: forced bets so there is something to play for
        self.put(dealer, SMALL_BLIND)
        self.put(OTHER[dealer], BIG_BLIND)
        self.bets_made = 1
        self.to_act = dealer    # pre-flop, the small blind acts first
        log.append(f"Blinds: {who_name(dealer)} {SMALL_BLIND}, "
                   f"{who_name(OTHER[dealer])} {BIG_BLIND}.")

    # ---------- Helpers ----------

    def deal(self, count):
        return [self.deck.pop() for _ in range(count)]

    def put(self, who, amount):
        """Move chips from a player into the pot (never more than they have)."""
        amount = min(amount, self.chips[who])
        self.chips[who] -= amount
        self.pot += amount
        self.street_bets[who] += amount

    def street_name(self):
        return STREETS[min(self.street, 3)]

    def bet_size(self):
        return SMALL_BET if self.street < 2 else BIG_BET

    def to_call(self, who):
        return self.street_bets[OTHER[who]] - self.street_bets[who]

    def can_check(self, who):
        return self.to_call(who) == 0

    def can_raise(self, who):
        return (self.bets_made < MAX_BETS_PER_STREET
                and self.chips[who] > self.to_call(who)
                and self.chips[OTHER[who]] > 0)

    def all_in(self):
        return self.chips["you"] == 0 or self.chips["enemy"] == 0

    # ---------- Betting ----------

    def start_street(self):
        self.street_bets = {"you": 0, "enemy": 0}
        self.bets_made = 0
        self.acted = set()
        self.to_act = OTHER[self.dealer]  # after the flop, the big blind acts first

    def act(self, who, action, log):
        """action is "fold", "check", "call" or "raise"."""
        name = who_name(who)
        if action == "fold":
            self.folded = who
            log.append(f"{name} fold{'s' if who == 'enemy' else ''}.")
            self.end_betting()
            return
        if action in ("check", "call"):
            amount = self.to_call(who)
            self.put(who, amount)
            if amount == 0:
                log.append(f"{name} check{'s' if who == 'enemy' else ''}.")
            else:
                log.append(f"{name} call{'s' if who == 'enemy' else ''} {amount}.")
        elif action == "raise":
            word = "bet" if self.to_call(who) == 0 else "raise"
            self.put(who, self.to_call(who) + self.bet_size())
            self.bets_made += 1
            log.append(f"{name} {word}{'s' if who == 'enemy' else ''} {self.bet_size()}.")
        self.acted.add(who)
        self.after_action(who, log)

    def after_action(self, who, log):
        other = OTHER[who]
        bets = self.street_bets
        # Called all-in with too few chips: give the bettor back what couldn't be matched
        if bets[who] < bets[other] and self.chips[who] == 0:
            refund = bets[other] - bets[who]
            self.chips[other] += refund
            self.pot -= refund
            bets[other] -= refund

        matched = bets["you"] == bets["enemy"]
        if matched and (len(self.acted) == 2 or self.all_in()):
            self.next_street(log)
        else:
            self.to_act = other

    def next_street(self, log):
        self.street += 1
        if self.street == 4:
            self.end_betting()
            return
        new_cards = self.deal(NEW_TABLE_CARDS[self.street_name()])
        self.board += new_cards
        log.append(f"{self.street_name().title()}: {rules.show(new_cards)}")
        self.start_street()
        if self.all_in():  # nobody can bet any more: just deal the rest
            self.next_street(log)

    def end_betting(self):
        self.betting_done = True
        # Deal any missing table cards, so a hand can still be built after a fold
        self.board += self.deal(5 - len(self.board))

    def finish(self, log):
        """Give out the pot. Returns the winner: "you", "enemy" or "tie"."""
        if self.folded:
            winner = OTHER[self.folded]
        else:
            yours = rules.hand_strength(rules.best_hand(self.hole["you"] + self.board))
            theirs = rules.hand_strength(rules.best_hand(self.hole["enemy"] + self.board))
            log.append(f"Showdown! Enemy had {rules.show(self.hole['enemy'])}.")
            if yours > theirs:
                winner = "you"
            elif theirs > yours:
                winner = "enemy"
            else:
                winner = "tie"

        if winner == "tie":
            half = self.pot // 2
            self.chips["you"] += half
            self.chips["enemy"] += self.pot - half
            log.append(f"Split pot: {half} chips each.")
        else:
            self.chips[winner] += self.pot
            log.append(f"{who_name(winner)} win{'s' if winner == 'enemy' else ''} "
                       f"the pot of {self.pot} chips.")
        self.final_pot = self.pot
        self.winner = winner
        self.pot = 0
        return winner

    # ---------- Enemy brain ----------

    def enemy_choice(self):
        """A simple AI: bet good hands, call okay ones, give up on bad ones."""
        strength = self.enemy_hand_strength()  # 0 = weak, 1 = okay, 2 = strong
        roll = random.random()
        can_check = self.can_check("enemy")
        can_raise = self.can_raise("enemy")

        if can_raise and (strength == 2 or (strength == 1 and roll < 0.2) or roll < 0.08):
            return "raise"  # the last part is an occasional bluff
        if can_check:
            return "check"
        if strength >= 1 or roll < 0.5:
            return "call"
        return "fold"

    def enemy_hand_strength(self):
        hole = self.hole["enemy"]
        if not self.board:  # pre-flop: judge the two cards only
            if hole[0][0] == hole[1][0] or min(hole)[0] >= 12:
                return 2  # a pair, or two big cards
            if max(hole)[0] >= 11:
                return 1
            return 0
        name = rules.hand_type(rules.best_hand(hole + self.board))
        level = rules.HAND_ORDER.index(name)
        return min(level, 2)  # high card 0, pair 1, two pair or better 2


def who_name(who):
    return "You" if who == "you" else "Enemy"
