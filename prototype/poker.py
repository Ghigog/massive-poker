"""One game of heads-up, fixed-limit Texas Hold'em.

No tkinter here either: the window asks this class what is allowed,
tells it what the player did, and reads the results.

A poker game has 2 betting rounds ("streets"), to keep it quick:
  pre-flop (2 cards each, empty table) -> flop (3 table cards)
  then the turn and river are dealt together and it goes straight to the showdown.
"""
import random

import rules

# ---------- Chip settings ----------
# Bets come in sizes (see BET_OPTIONS), so one all-in can now decide a lot of chips.
STARTING_CHIPS = 800
SMALL_BLIND = 5
BIG_BLIND = 10
SMALL_BET = 10            # minimum bet pre-flop
BIG_BET = 20              # minimum bet on the flop
BETTING_ROUNDS = 2        # pre-flop and flop; then the last 2 table cards come at once
MAX_BETS_PER_STREET = 2   # a bet and one raise (the big blind counts as the first bet)

# The bet buttons. A raise is always at least the minimum bet.
BET_OPTIONS = ["min", "half pot", "pot", "all-in"]

# ---------- Enemy AI settings ----------
BLUFF_CHANCE = 0.08       # chance to bet big with a weak hand, hoping you fold
HERO_CALL_CHANCE = 0.20   # chance to call anyway when the price looks too high
# Rough chance to win for each hand strength (0 weak .. 3 monster). The enemy calls
# when this is at least the share of the pot it has to pay ("pot odds"). Set a bit high
# on purpose: with lower numbers it folded too easily to big raises (an easy exploit).
EQUITY = [0.3, 0.55, 0.75, 0.9]
# A hurt boss hates folding when it's rich in chips (every fold feeds your troops), and
# guards its chips when it's poor. Up to this much is added to (or taken from) its EQUITY.
STUBBORN = 0.3

STREETS = ["pre-flop", "flop", "turn", "river"]
NEW_TABLE_CARDS = {"flop": 3, "turn": 1, "river": 1}
OTHER = {"you": "enemy", "enemy": "you"}


class PokerGame:
    def __init__(self, chips, dealer, log):
        self.chips = chips      # {"you": 800, "enemy": 800}, shared with the window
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
        self.enemy_hp_share = 1.0  # boss HP left, 0 to 1: the window sets it each game
        self.revealed = False      # the Lens of Truth showed you the table to come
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

    def upcoming_board(self):
        """The table cards still to come, in the order they'll be dealt (the Lens of Truth)."""
        return [self.deck[-1 - i] for i in range(5 - len(self.board))]

    def bet_size(self):
        return SMALL_BET if self.street == 0 else BIG_BET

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

    def raise_amount(self, who, option):
        """Chips added on top of the call for one of the BET_OPTIONS."""
        call = self.to_call(who)
        pot_after_call = self.pot + call
        sizes = {"min": self.bet_size(), "half pot": pot_after_call // 2,
                 "pot": pot_after_call, "all-in": self.chips[who]}
        amount = max(sizes[option], self.bet_size())
        # Never more than you have, or more than the other player could match
        return min(amount, self.chips[who] - call, self.chips[OTHER[who]])

    # ---------- Betting ----------

    def start_street(self):
        self.street_bets = {"you": 0, "enemy": 0}
        self.bets_made = 0
        self.acted = set()
        self.to_act = OTHER[self.dealer]  # after the flop, the big blind acts first

    def act(self, who, action, log, option="min"):
        """action is "fold", "check", "call" or "raise" (option: one of BET_OPTIONS)."""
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
            amount = self.raise_amount(who, option)
            self.put(who, self.to_call(who) + amount)
            self.bets_made += 1
            all_in = " (all-in!)" if self.chips[who] == 0 else ""
            log.append(f"{name} {word}{'s' if who == 'enemy' else ''} {amount}.{all_in}")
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
        if self.street == BETTING_ROUNDS:  # the rest of the table at once, then the showdown
            new_cards = self.deal(5 - len(self.board))
            self.board += new_cards
            log.append(f"Turn and river: {rules.show(new_cards)}")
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
        """Returns (action, bet option). Bets from hand strength, calls when the pot odds
        are good enough, and now and then bluffs big to push you into folding."""
        strength = self.enemy_hand_strength()  # 0 weak, 1 okay, 2 strong, 3 monster
        call = self.to_call("enemy")
        if self.can_raise("enemy"):
            roll = random.random()
            if strength == 3:
                return "raise", "all-in" if self.street == BETTING_ROUNDS - 1 else "pot"
            if strength == 2 and roll < 0.7:
                return "raise", "pot" if roll < 0.3 else "half pot"
            if strength == 1 and call == 0 and roll < 0.25:
                return "raise", "min"
            if random.random() < BLUFF_CHANCE:
                return "raise", random.choice(["half pot", "pot"])  # big enough to scare
        if call <= 0:
            return "check", None
        price = call / (self.pot + call)  # the share of the final pot it has to pay
        if EQUITY[strength] + self.stubbornness() >= price or random.random() < HERO_CALL_CHANCE:
            return "call", None
        return "fold", None

    def stubbornness(self):
        """How much less the boss wants to fold: up to +STUBBORN when it's nearly dead
        but has most of the chips, down to -STUBBORN when it's nearly dead and poor.
        A healthy boss plays normally (0)."""
        danger = 1 - self.enemy_hp_share
        chip_share = self.chips["enemy"] / max(1, self.chips["enemy"] + self.chips["you"])
        return STUBBORN * danger * (chip_share - 0.5) * 2

    def enemy_hand_strength(self):
        """0 weak, 1 okay, 2 strong, 3 monster. Judged from its own 2 cards and the table."""
        hole = self.hole["enemy"]
        if not self.board:  # pre-flop: judge the two cards only
            pair = hole[0][0] == hole[1][0]
            if pair and hole[0][0] >= 10:
                return 3
            if pair or min(hole)[0] >= 12:
                return 2  # a small pair, or two big cards
            if max(hole)[0] >= 11:
                return 1
            return 0
        level = rules.HAND_ORDER.index(rules.hand_type(rules.best_hand(hole + self.board)
                                                       if len(self.board) >= 3 else hole))
        table_level = rules.HAND_ORDER.index(rules.hand_type(self.board))
        if level <= table_level:
            return 0  # its cards don't add anything: everyone has the table's hand
        strength = [0, 1, 2, 2, 3, 3, 3, 3, 3][level]
        # A scary table: 3+ cards of one suit, and it doesn't hold the flush itself
        suits = [card[1] for card in self.board]
        if max(suits.count(suit) for suit in suits) >= 3 and level < rules.HAND_ORDER.index("flush"):
            strength = max(strength - 1, 0)
        return strength


def who_name(who):
    return "You" if who == "you" else "Enemy"
