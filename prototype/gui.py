"""Tkinter window for the poker-troop prototype.

Run from the project folder:  python prototype/gui.py
The rules live in rules.py, the betting in poker.py and the units in units.py.
This file only draws things and reacts to clicks.

Each boss starts with "deploy" (spend the starting pool before any cards are dealt).
Then each poker game goes through phases:
  "betting" -> "build" (pick your scoring cards) -> "buy" (units) -> Fight!
"""

import re
import tkinter as tk

import artefacts
import poker
import rules
import units
import shop

CARD_FONT = ("Arial", 18, "bold")
CARD_BG = "white"
HIGHLIGHT_BG = "gold"
# The best cards get a warm gold border that slowly "breathes" through these colours
GLOW_COLOURS = ["#ff8f00", "#ffa000", "#ffb300", "#ffca28", "#ffd54f", "#ffca28", "#ffb300", "#ffa000"]
GLOW_SPEED = 240  # milliseconds between colour changes
# Window colours: a soft dark grey instead of Tkinter's bright white
WINDOW_BG = "#2b2f36"
WINDOW_FG = "#e6e6e6"
BUTTON_BG = "#3d434c"
# The fight: units act one at a time, with red damage numbers floating up
TURN_DELAY = 800    # ms between two units' turns
FLOAT_TICK = 30     # ms between two steps of a floating number
FLOAT_STEPS = 22    # steps it rises before disappearing (22 x 30 ms, under TURN_DELAY)
FIGHT_SPEEDS = [1, 2, 5]  # the speed buttons; both delays above get divided by the speed
TABLE_GREEN = "#2e7d32"
EMPTY_SLOT = "#1b5e20"
BAR_W, BAR_H = 260, 18
FIELD_W, FIELD_H = 1260, 220
UNIT_SIZE = 46
STEP = UNIT_SIZE + 10       # space between two units side by side
MIDDLE = FIELD_W // 2       # the line between the two armies
# Where damage numbers pop up over each hero (top-left of a unit-sized box)
PLAYER_HERO_SPOT = (15 + 45 - UNIT_SIZE // 2, 60)
ENEMY_HERO_SPOT = (FIELD_W - 121 + 55 - UNIT_SIZE // 2, 70)

# The four areas of the field: (x of the edge nearest the middle, direction, columns).
# Direction -1 means the area grows to the left (your side), +1 to the right (enemy side).
ZONES = {
    ("you", "front"): (MIDDLE - 20, -1, 5),
    ("you", "back"): (MIDDLE - 330, -1, 3),
    ("enemy", "front"): (MIDDLE + 20, 1, 5),
    ("enemy", "back"): (MIDDLE + 330, 1, 3),
}

# The boss gets scarier as you go: purple, blue, teal, orange, red, then black
BOSS_COLOURS = ["#8e24aa", "#3949ab", "#00897b", "#f4511e", "#c62828", "#212121"]

# How each unit is drawn on the field: (colour, letter, shape)
UNIT_LOOKS = {
    "Gnome": ("#64b5f6", "G", "circle"),
    "Elven Archer": ("#aed581", "A", "square"),
    "Phoenix": ("#ff7043", "P", "triangle"),
    "Inebriated Goblin": ("#66bb6a", "g", "circle"),
    "Mr Skelly": ("#eeeeee", "S", "square"),
    "Bulbous Kondor": ("#9575cd", "K", "triangle"),
    "Turtle": ("#26a69a", "T", "circle"),
    "Harpy": ("#f06292", "H", "triangle"),
}

# Colours for the message log: (tag name, pattern to find, how it looks).
# The patterns are "regular expressions": a mini-language for finding text.
# \d+ means "one or more digits", | means "or", \b means "edge of a word".
HAND_NAMES = "|".join(rules.HAND_ORDER)
YOUR_UNITS = "|".join(t["name"] for t in units.PLAYER_UNITS)
ENEMY_NAMES = "|".join(t["name"] for t in units.ENEMY_UNITS) + "|Goblin King"
LOG_STYLES = [
    ("header", r"^--- .* ---$", {"foreground": "white", "background": "#30363d",
                                 "font": ("Consolas", 10, "bold")}),
    ("hand", rf"\b({HAND_NAMES})\b", {"foreground": "#79c0ff",
                                      "font": ("Consolas", 10, "bold")}),
    ("red_card", r"(10|[2-9JQKA])[♥♦]", {"foreground": "#ff8a80"}),
    ("you_unit", rf"\b({YOUR_UNITS})\b", {"foreground": "#56d364"}),
    ("enemy_unit", rf"\b({ENEMY_NAMES})\b", {"foreground": "#d2a8ff"}),
    ("chips", r"\d+ chips|pot of \d+|Blinds", {"foreground": "#e3b341"}),
    ("points", r"\+\d+ points", {"foreground": "#7ee787",
                                  "font": ("Consolas", 10, "bold")}),
    ("damage", r"\d+ damage", {"foreground": "#ff7b72", "font": ("Consolas", 10, "bold")}),
    ("roll", r"\(rolled [^)]*\)", {"foreground": "#f2cc60",
                                   "font": ("Consolas", 10, "italic")}),
    ("special", r"Super effective!|rises from the ashes|has fallen!|hiccups|"
                r"launches the wheel!|rolls the wheel down the Kondor's back!|did not survive|"
                r"lunges across the battlefield|Chomp!",
     {"foreground": "#ffa657", "font": ("Consolas", 10, "bold")}),
    ("result", r"You win!|Game over!", {"foreground": "black", "background": "gold",
                                        "font": ("Consolas", 12, "bold")}),
    ("essence", r"\d+ essence", {"foreground": "#18ffff", "font": ("Consolas", 10, "bold")}),
    ("shop", r"\bshop\b", {"foreground": "#e3b341", "font": ("Consolas", 10, "bold")}),
]


class GameWindow:
    def __init__(self, root):
        self.root = root
        root.title("Massive Poker - prototype")
        self.apply_theme()
        self.build_layout()
        self.best_cards = []   # the cards that make your best hand right now
        self.glow_frames = []  # their borders, which pulse() keeps recolouring
        self.glow_step = 0
        self.unit_spots = {}   # unit -> (x, y) on the field, for the floating numbers
        self.fight_token = 0   # changes on New game, so an unfinished fight stops
        self.float_count = 0
        self.pulse()
        self.new_game()

    # ---------- Layout (built once) ----------

    def apply_theme(self):
        """Default colours for every widget made after this (cards set their own)."""
        self.root.configure(bg=WINDOW_BG)
        self.root.option_add("*Background", WINDOW_BG)
        self.root.option_add("*Foreground", WINDOW_FG)
        self.root.option_add("*Button.Background", BUTTON_BG)
        self.root.option_add("*activeBackground", "#4d545f")
        self.root.option_add("*activeForeground", WINDOW_FG)
        self.root.option_add("*disabledForeground", "#7a808a")
        self.root.option_add("*highlightBackground", WINDOW_BG)

    def build_layout(self):
        self.status_label = tk.Label(self.root, font=("Arial", 13, "bold"))
        self.status_label.pack(pady=4)

        self.upgrades_label = tk.Label(self.root, justify="left", anchor="w", font=("Consolas", 10))
        self.upgrades_label.pack(fill="x", padx=6)

        # Enemy: name, HP bar, chips and points, hidden cards
        enemy_row = tk.Frame(self.root)
        enemy_row.pack(pady=2)
        tk.Label(enemy_row, text="Goblin King", font=("Arial", 12, "bold"), width=11).pack(side="left")
        self.enemy_bar = self.make_bar(enemy_row)
        self.enemy_info = tk.Label(enemy_row, width=24)
        self.enemy_info.pack(side="left")
        self.enemy_cards = tk.Frame(enemy_row)
        self.enemy_cards.pack(side="left", padx=10)

        # The table: 5 shared cards in the middle
        self.board_frame = tk.Frame(self.root, bg=TABLE_GREEN, padx=10, pady=6)
        self.board_frame.pack(pady=4)

        # The field of play: your army on the left, the enemy's on the right
        self.field = tk.Canvas(self.root, width=FIELD_W, height=FIELD_H, highlightthickness=0)
        self.field.pack(pady=(4, 0))
        self.field.bind("<Button-1>", self.click_field)

        # Under the field: your artefacts (left) and the gamble pile (right, not built yet)
        extras = tk.Frame(self.root)
        extras.pack(fill="x", padx=20, pady=(4, 0))
        self.artefact_frame = tk.Frame(extras)
        self.artefact_frame.pack(side="left")
        gamble = tk.Frame(extras, bg="#3a2f45", padx=6, pady=3)
        gamble.pack(side="right")
        tk.Label(gamble, text="?", font=CARD_FONT, width=2, bg="#5e4b6e", fg="#b39ddb",
                 relief="raised", borderwidth=3).pack(side="left")
        tk.Label(gamble, text="Look for Trouble\n(gamble pile, coming soon)", bg="#3a2f45",
                 fg="#b39ddb", justify="left").pack(side="left", padx=6)
        enemy_help = "   ".join(f"{t['name']} ({t['cost']}): {units.SPECIALS[t['name']]}"
                               for t in units.ENEMY_UNITS)
        tk.Label(self.root, text="Goblin King's units:   " + enemy_help, fg="#ce93d8").pack()

        # You: name, HP bar, chips and points, your 2 cards
        player_row = tk.Frame(self.root)
        player_row.pack(pady=2)
        tk.Label(player_row, text="You", font=("Arial", 12, "bold"), width=11).pack(side="left")
        self.player_bar = self.make_bar(player_row)
        self.player_info = tk.Label(player_row, width=36)
        self.player_info.pack(side="left")
        self.player_cards = tk.Frame(player_row)
        self.player_cards.pack(side="left", padx=10)
        self.make_card_slots()

        self.hand_label = tk.Label(self.root, font=("Arial", 13, "bold"))
        self.hand_label.pack(pady=2)

        actions = tk.Frame(self.root)
        actions.pack(pady=4)
        self.fold_button = tk.Button(actions, text="Fold", width=10,
                                     command=lambda: self.player_bet("fold"))
        self.call_button = tk.Button(actions, width=10, command=lambda: self.player_bet("call"))
        # One button per bet size: min, half pot, pot, all-in
        self.bet_buttons = {}
        for option in poker.BET_OPTIONS:
            self.bet_buttons[option] = tk.Button(
                actions, width=11, command=lambda o=option: self.player_bet("raise", o))
        self.confirm_button = tk.Button(actions, text="Confirm hand", width=14,
                                        command=self.confirm_hand)
        self.deal_button = tk.Button(actions, text="Deal cards", width=10,
                                     command=self.start_poker_game)
        self.fight_button = tk.Button(actions, text="Fight!", width=10, command=self.fight)
        for button in (self.fold_button, self.call_button, *self.bet_buttons.values(),
                       self.confirm_button, self.deal_button, self.fight_button):
            button.pack(side="left", padx=4)

        unit_frame = tk.Frame(self.root)
        unit_frame.pack(pady=4)
        self.unit_buttons = []
        for unit_type in units.PLAYER_UNITS:
            text = (f"Buy {unit_type['name']} ({unit_type['cost']} pts)\n"
                    f"atk {unit_type['attack']} | hp {unit_type['hp']} | "
                    f"every {unit_type['cooldown']} rnd\n{units.SPECIALS[unit_type['name']]}")
            # t=unit_type freezes the current unit into this button's command
            button = tk.Button(unit_frame, text=text, width=24,
                               command=lambda t=unit_type: self.buy(t))
            button.pack(side="left", padx=4)
            self.unit_buttons.append(button)

        controls = tk.Frame(self.root)
        controls.pack(pady=2)
        tk.Button(controls, text="New game", width=12, command=self.new_game).pack(side="left")
        # Fight speed: x1, x2 or x5 (radio buttons drawn as toggle buttons)
        tk.Label(controls, text="   Fight speed:").pack(side="left")
        self.speed = tk.IntVar(value=1)
        for speed in FIGHT_SPEEDS:
            tk.Radiobutton(controls, text=f"x{speed}", value=speed, variable=self.speed,
                           indicatoron=False, width=4, selectcolor="#6b7480"
                           ).pack(side="left", padx=1)

        log_frame = tk.Frame(self.root)
        log_frame.pack(padx=8, pady=6)

        self.log_box = tk.Text(log_frame, width=110, height=16, state="disabled",
                            bg="#0d1117", fg="#c9d1d9", font=("Consolas", 12))

        scrollbar = tk.Scrollbar(log_frame)

        self.log_box.pack(side="left")
        scrollbar.pack(side="right", fill="y")

        self.log_box.config(yscrollcommand=scrollbar.set)
        scrollbar.config(command=self.log_box.yview)

        for tag, _, style in LOG_STYLES:
            self.log_box.tag_configure(tag, **style)
        
    def show_shop(self):

        self.phase = "shop"
        self.shop_window = tk.Toplevel(self.root)
        self.shop_window.title(f"Shop - Boss {self.boss_level}")
        self.shop_window.grab_set()
        # Closing the window with the X works like "Continue" (otherwise the game gets stuck)
        self.shop_window.protocol("WM_DELETE_WINDOW", self.leave_shop)
        self.shop_essence_label = tk.Label(self.shop_window, font=("Arial", 12, "bold"))
        self.shop_essence_label.pack(pady=8)

        self.shop_buttons = []  # (button, item) pairs, so we can enable/disable them later
        items = list(shop.ESSENCE_ITEMS)
        if self.boss_level >= shop.DWARF_SHOP_FROM_BOSS:
            items += shop.DWARF_ITEMS  # in Godot these are in the Dwarf Shop on the map
        for item in items:
            text = f"{item['name']} ({item['cost']} essence)\n{item['description']}"
            button = tk.Button(self.shop_window, text=text, width=40,
                               command=lambda i=item: self.buy_upgrade(i))
            button.pack(padx=10, pady=3)
            self.shop_buttons.append((button, item))

        tk.Button(self.shop_window, text="Continue to next boss",
                  command=self.leave_shop).pack(pady=10)

        self.update_shop()
        self.refresh()

    def update_shop(self):
        self.shop_essence_label.config(text=f"You have {self.essence} essence")
        for button, item in self.shop_buttons:
            set_enabled(button, self.essence >= item["cost"])

    def leave_shop(self):
        self.shop_window.destroy()
        self.boss_level += 1
        self.start_next_boss()

    def make_bar(self, parent):
        bar = tk.Canvas(parent, width=BAR_W, height=BAR_H, bg="#444", highlightthickness=0)
        bar.pack(side="left", padx=6)
        return bar

    def buy_upgrade(self, item):
        log = []
        self.essence = shop.buy_upgrade(item, self.essence, self.upgrades, log)
        self.write_log(log)
        self.refresh()
        self.update_shop()

    def update_upgrade_display(self):
        active = []
        for key, value in self.upgrades.items():
            if value:
                active.append(f"{key}: {value}")
        if not active:
            text = "Upgrades: none"
        else:
            text = "Upgrades: " + " | ".join(active)
        self.upgrades_label.config(text=text)

    # ---------- Game flow ----------

    def new_game(self):
        self.boss_level = 1
        self.chips = {"you": poker.STARTING_CHIPS, "enemy": shop.boss_chips(self.boss_level)}
        self.essence = 0  # rare resource, spent in the shop
        self.player_hp = rules.PLAYER_HP
        self.enemy_hp = shop.boss_hp(self.boss_level)
        self.points = 0
        self.enemy_points = shop.enemy_starting_points(self.boss_level)
        self.army = []        # your units
        self.enemy_army = []  # the enemy's units
        self.game_number = 0
        # Every upgrade starts at 0 (keys like "gnome_attack" come from shop.py)
        self.upgrades = {item["key"]: 0 for item in shop.SHOP_ITEMS}
        self.dealer = "enemy"  # swaps before every poker game, so you deal first
        self.fight_token += 1  # stops a fight that was still playing
        self.fight_count = 0   # who strikes first alternates with every fight
        self.artefacts = artefacts.starting_artefacts()  # the Lens of Truth, see artefacts.py
        self.clear_log()
        self.start_deployment()

    def start_deployment(self):
        """Before the first hand of each boss: a pool of points and the troop shop."""
        self.hand = None
        self.selected = []
        self.pending_artefact = None  # an artefact waiting for you to click a troop
        self.points += rules.STARTING_POOL
        self.artefacts += artefacts.new_artefacts()
        self.phase = "deploy"
        log = [f"--- Deployment: boss {self.boss_level} ---"]
        self.enemy_points += rules.STARTING_POOL  # the boss gets the same pool
        self.enemy_points = units.enemy_deploy(self.enemy_points, self.enemy_army, self.army, log,
                                               self.boss_level)
        self.write_log(log + [f"You get +{rules.STARTING_POOL} points to recruit troops before "
                        f"the cards are dealt.",
                        "Your artefacts: " + ", ".join(a.name for a in self.artefacts),
                        "Buy troops, then press Deal cards."])
        self.refresh()

    def start_poker_game(self):
        self.game_number += 1
        self.dealer = poker.OTHER[self.dealer]
        self.selected = []  # the cards you clicked to build your hand
        self.pending_artefact = None
        log = [f"--- Poker game {self.game_number} ---"]
        self.hand = poker.PokerGame(self.chips, self.dealer, log)
        for artefact in self.artefacts:
            artefact.tick()  # recharging artefacts count poker games
        self.hand.enemy_hp_share = self.enemy_hp / shop.boss_hp(self.boss_level)
        self.phase = "betting"
        self.enemy_turns(log)
        self.write_log(log)
        self.refresh()

    def player_bet(self, action, option="min"):
        log = []
        self.hand.act("you", action, log, option)
        self.enemy_turns(log)
        self.write_log(log)
        self.refresh()

    def enemy_turns(self, log):
        """Let the enemy act until it's your turn or the betting is over."""
        while not self.hand.betting_done:
            who = self.hand.to_act
            if self.chips[who] == 0:
                self.hand.act(who, "call", log)  # all-in: nothing left to decide
            elif who == "enemy":
                action, option = self.hand.enemy_choice()
                self.hand.act("enemy", action, log, option or "min")
            else:
                return  # your turn: wait for a button click
        self.after_betting(log)

    def after_betting(self, log):
        self.hand.finish(log)
        if rules.POINTS_PER_HAND:
            self.points += rules.POINTS_PER_HAND
            log.append(f"Your troops forage between hands: +{rules.POINTS_PER_HAND} points.")
        self.enemy_scores_and_shops(log)
        if self.hand.folded == "you":
            units.fold_penalty(self.army, log)

        elif self.hand.folded == "enemy":
            units.fold_penalty(self.enemy_army, log)
            self.points += rules.FOLD_CONSOLATION
            log.append(f"The Goblin King folded, so you get +{rules.FOLD_CONSOLATION} points.")

        if self.hand.folded is not None:
            log.append("A fold ended the hand: no hand scoring this game.")
            self.phase = "buy"
        else:
            log.append("Click your cards and table cards to build a hand, then Confirm.")
            self.phase = "build"

    def enemy_scores_and_shops(self, log):
        # After a fold nobody scores, but the enemy can still spend points it saved
        if self.hand.folded == "you":
            self.enemy_points += rules.FOLD_CONSOLATION
            log.append(f"You folded, so the Goblin King gets +{rules.FOLD_CONSOLATION} points.")
        if self.hand.folded is None:
            cards = rules.best_scoring_hand(self.hand.hole["enemy"] + self.hand.board)
            name, score = rules.score_hand(cards)
            if self.hand.winner == "enemy":
                bonus = self.hand.final_pot // 10
                score += bonus
                log.append(f"The Goblin King won the poker hand: +{bonus} bonus points.")
            self.enemy_points += score
            log.append(f"The Goblin King scores a {name}: +{score} points.")
        self.enemy_points = units.enemy_shopping(self.enemy_points, self.enemy_army,
                                                 self.army, log, self.boss_level)

    def toggle_card(self, card):
        if self.phase != "build":
            return
        if card in self.selected:
            self.selected.remove(card)
        elif len(self.selected) < 5:
            self.selected.append(card)
        self.refresh()

    def confirm_hand(self):
        name, score = rules.score_hand(self.selected)
        if self.hand.winner == "you":
            bonus = self.hand.final_pot // 10
            score += bonus
            self.write_log([f"You won the poker hand: +{bonus} bonus points."])

        score = int(score * (100 + self.upgrades["point_bonus"]) / 100)
        self.points += score
        self.write_log([f"You play a {name} ({rules.show(self.selected)}): +{score} points."])
        self.phase = "buy"
        self.refresh()

    def buy(self, unit_type):
        if len(unit_type["rows"]) > 1:
            self.ask_row(unit_type)  # e.g. the Phoenix: front or back?
        else:
            self.buy_in_row(unit_type, unit_type["rows"][0])

    def ask_row(self, unit_type):
        """A small popup: pick the row for a unit that can stand in either.
        Closing it with the X cancels the purchase."""
        popup = tk.Toplevel(self.root)
        popup.title(f"Place your {unit_type['name']}")
        popup.grab_set()  # the main window waits until you choose
        tk.Label(popup, text=f"Where should your {unit_type['name']} stand?",
                 font=("Arial", 12, "bold")).pack(pady=8)

        def choose(row):
            popup.destroy()
            self.buy_in_row(unit_type, row)

        for row in unit_type["rows"]:
            tk.Button(popup, text=units.ROW_HELP[row], width=50, wraplength=360,
                      command=lambda r=row: choose(r)).pack(padx=10, pady=4)

    def buy_in_row(self, unit_type, row):
        log = []
        self.points = units.buy_unit(self.upgraded(unit_type), self.army, self.points,
                                     log, "You", row)
        self.write_log(log)
        self.refresh()

    def upgraded(self, unit_type):
        """A copy of the unit type with your shop upgrades added (e.g. gnome_attack)."""
        boosted = dict(unit_type)  # a copy, so the original numbers stay untouched
        prefix = unit_type["key"]
        boosted["attack"] += self.upgrades.get(prefix + "_attack", 0)
        boosted["hp"] += self.upgrades.get(prefix + "_hp", 0)
        if unit_type.get("ability") == "rebirth":
            boosted["rebirth"] = units.REBIRTH_CHANCE + self.upgrades.get(prefix + "_rebirth", 0)
        return boosted

    def choose_artefact(self, artefact):
        """Click an artefact, then a troop. Clicking the artefact again cancels.
        Table artefacts (the Lens of Truth) work at once, during the betting."""
        if artefact.target == "table":
            log = []
            artefact.play(self.hand, self.army, log)
            self.write_log(log)
            self.refresh()
            return
        if self.pending_artefact is artefact:
            self.pending_artefact = None
        else:
            self.pending_artefact = artefact
            self.write_log([f"{artefact.name}: {artefact.description} Click the troop "
                            f"(or the artefact again to cancel)."])
        self.refresh()

    def click_field(self, event):
        artefact = self.pending_artefact
        if artefact is None or self.phase not in ("deploy", "buy"):
            return
        for unit, (x, y) in self.unit_spots.items():
            if unit in self.army and x <= event.x <= x + UNIT_SIZE and y <= event.y <= y + UNIT_SIZE:
                log = []
                if artefact.play(unit, self.army, log):
                    if artefact.used:
                        self.artefacts.remove(artefact)  # one-use: it vanishes
                    self.pending_artefact = None
                self.write_log(log)
                self.refresh()
                return

    def fight(self):
        """Units take turns one at a time: your 1st, their 1st, your 2nd, their 2nd..."""
        # The side that strikes first alternates every fight (you start)
        you_first = self.fight_count % 2 == 0
        self.fight_count += 1
        self.turn_queue = units.turn_order(self.army, self.enemy_army, you_first)
        self.phase = "fighting"
        self.pending_artefact = None
        first = "You strike" if you_first else "The Goblin King strikes"
        self.write_log(["--- Fight! ---", f"{first} first this time."])
        self.refresh()
        self.next_turn(self.fight_token)

    def next_turn(self, token):
        if token != self.fight_token:
            return  # New game was clicked mid-fight
        if self.enemy_hp <= 0 or self.player_hp <= 0 or not self.turn_queue:
            self.end_fight()
            return
        unit = self.turn_queue.pop(0)
        acted = self.take_turn(unit)
        # Units that are still charging up don't make you wait
        delay = TURN_DELAY // self.speed.get() if acted else 0
        self.root.after(delay, lambda: self.next_turn(token))

    def take_turn(self, unit):
        """One unit's turn. Returns True if something happened worth watching."""
        if unit in self.army:
            mine = True
        elif unit in self.enemy_army:
            mine = False
        else:
            return False  # died (or got thrown) before its turn

        # Remember where everyone stood and how healthy they were, to show the damage after
        spots = dict(self.unit_spots)
        old_hp = {u: u.hp for u in self.army + self.enemy_army}
        old_player_hp, old_enemy_hp = self.player_hp, self.enemy_hp

        log = []
        if mine:
            self.enemy_hp, essence = units.unit_turn(unit, self.army, self.enemy_army,
                                                     self.enemy_hp, "the Goblin King", log)
            self.essence += essence
        else:
            self.player_hp, _ = units.unit_turn(unit, self.enemy_army, self.army,
                                                self.player_hp, "you", log)
        self.refresh()
        if not log:
            return False

        self.write_log(log)
        self.mark_attacker(spots[unit])
        for other, hp in old_hp.items():
            if other.hp < hp:
                self.float_damage(spots[other], hp - other.hp)
        if self.player_hp < old_player_hp:
            self.float_damage(PLAYER_HERO_SPOT, old_player_hp - self.player_hp)
        if self.enemy_hp < old_enemy_hp:
            self.float_damage(ENEMY_HERO_SPOT, old_enemy_hp - self.enemy_hp)
        return True

    def end_fight(self):
        units.end_of_fight(self.army, self.enemy_army)  # new troops settle in, insults fade
        # Out of chips ends the run even if the boss fell in the same fight:
        # you couldn't post the blinds against the next boss
        if self.chips["you"] == 0:
            self.finish(["You're out of chips. Game over!"])
        # The boss is beaten at 0 HP, or when it has no chips left to bet
        elif self.enemy_hp <= 0 or self.chips["enemy"] == 0:
            log = []
            if self.enemy_hp > 0:
                log.append("The Goblin King is out of chips!")
            self.boss_defeated(log)
        elif self.player_hp <= 0:
            self.finish(["You have been defeated. Game over!"])
        else:
            self.start_poker_game()


    def boss_defeated(self, log):
        self.essence += shop.BOSS_ESSENCE
        log.append(f"Boss {self.boss_level} defeated!")
        log.append("The boss drops a suspicious sack of loot.")
        log.append(f"You loot {shop.BOSS_ESSENCE} essence.")
        log.append("Visit the shop to buy questionable upgrades.")
        self.write_log(log)
        self.show_shop()

    def start_next_boss(self):
        self.army.clear()
        self.enemy_army.clear()
        self.points = 0
        self.enemy_points = shop.enemy_starting_points(self.boss_level)
        self.player_hp = rules.PLAYER_HP + self.upgrades["max_hp"]
        self.enemy_hp = shop.boss_hp(self.boss_level)
        self.chips["enemy"] = shop.boss_chips(self.boss_level)  # each boss brings more chips
        self.write_log([f"Boss {self.boss_level} appears with {self.chips['enemy']} chips!"])
        self.start_deployment()


    def finish(self, log):
        self.phase = "over"
        self.write_log(log)
        self.refresh()

    # ---------- Drawing ----------

    def refresh(self):
        hand = self.hand
        phase_text = {"betting": hand.street_name().title() if hand else "", "build": "Build your hand",
                      "buy": "Buy units, then Fight!", "fighting": "Fight!", "shop": "Visit the Shop",
                      "deploy": "Deploy your troops, then Deal cards", "over": "Game over"}[self.phase]
        pot = hand.pot if hand else 0
        self.status_label.config(
            text=f"Boss {self.boss_level}   |   Poker game {self.game_number}   |   {phase_text}   |   Pot: {pot}")

        self.draw_bar(self.enemy_bar, self.enemy_hp, shop.boss_hp(self.boss_level))
        self.draw_bar(self.player_bar, self.player_hp, rules.PLAYER_HP + self.upgrades["max_hp"])
        self.enemy_info.config(text=f"Chips: {self.chips['enemy']}    "
                                    f"Points: {self.enemy_points}")
        self.player_info.config(text=f"Chips: {self.chips['you']}    Points: {self.points}    "
                                     f"Essence: {self.essence}")

        self.show_cards()
        self.update_hand_label()
        self.update_buttons()
        self.update_upgrade_display()
        self.draw_artefacts()
        self.draw_field()

    def draw_artefacts(self):
        """The row of artefact cards under the field (rebuilt on every refresh: it's tiny)."""
        for widget in self.artefact_frame.winfo_children():
            widget.destroy()
        tk.Label(self.artefact_frame, text="Artefacts:", font=("Arial", 11, "bold")).pack(side="left")
        if not self.artefacts:
            tk.Label(self.artefact_frame, text="none", fg="#7a808a").pack(side="left", padx=4)
        for artefact in self.artefacts:
            chosen = artefact is self.pending_artefact
            if artefact.target == "table":
                usable = self.phase == "betting" and artefact.ready()
            else:
                usable = self.phase in ("deploy", "buy")
            status = f"ready in {artefact.charge}" if artefact.charge else artefact.target
            button = tk.Button(self.artefact_frame, text=f"{artefact.name}\n{status}",
                               width=16, relief="sunken" if chosen else "raised",
                               bg="#b8860b" if chosen else "#5d4037",
                               command=lambda a=artefact: self.choose_artefact(a))
            button.pack(side="left", padx=3)
            set_enabled(button, usable)

    def draw_bar(self, bar, value, maximum):
        bar.delete("all")
        fraction = max(value, 0) / maximum
        if fraction > 0.5:
            colour = "#4caf50"  # green
        elif fraction > 0.25:
            colour = "#ffb300"  # orange
        else:
            colour = "#e53935"  # red
        bar.create_rectangle(0, 0, BAR_W * fraction, BAR_H, fill=colour, width=0)
        bar.create_rectangle(0, 0, BAR_W - 1, BAR_H - 1, outline="black")
        bar.create_text(BAR_W // 2, BAR_H // 2, text=f"{max(value, 0)}/{maximum}", fill="white", font=("Arial", 9, "bold"))

    def make_card_slots(self):
        """The 9 card widgets are made once and only updated afterwards
        (rebuilding them on every click made the window flicker)."""
        self.enemy_slots = [self.make_slot(self.enemy_cards) for _ in range(2)]
        self.board_slots = [self.make_slot(self.board_frame) for _ in range(5)]
        self.player_slots = [self.make_slot(self.player_cards) for _ in range(2)]

    def make_slot(self, parent):
        # Each card sits in a thin frame: invisible, or gold for the best cards
        border = tk.Frame(parent, padx=3, pady=3)
        border.pack(side="left", padx=1)
        label = tk.Label(border, font=CARD_FONT, width=4, height=2, relief="raised", borderwidth=3)
        label.pack()
        slot = {"border": border, "label": label, "card": None, "clickable": False}
        label.bind("<Button-1>", lambda event: self.click_slot(slot))
        return slot

    def click_slot(self, slot):
        if slot["card"] is not None and slot["clickable"]:
            self.toggle_card(slot["card"])

    def show_cards(self):
        if self.hand is None:  # deployment: nothing dealt yet
            self.best_cards, self.glow_frames = [], []
            for slot in self.enemy_slots + self.board_slots + self.player_slots:
                self.set_card(slot, None, clickable=False)
            return
        # Your best pick of cards (most points) gets the glowing border
        self.best_cards = rules.best_scoring_hand(self.hand.hole["you"] + self.hand.board)
        self.glow_frames = []

        # Enemy cards stay hidden unless there was a showdown
        reveal = self.hand.betting_done and not self.hand.folded
        for slot, card in zip(self.enemy_slots, self.hand.hole["enemy"]):
            self.set_card(slot, card, face_up=reveal, clickable=False)

        # Table slots that haven't been dealt yet are shown empty
        board = self.hand.board
        for i, slot in enumerate(self.board_slots):
            self.set_card(slot, board[i] if i < len(board) else None)

        for slot, card in zip(self.player_slots, self.hand.hole["you"]):
            self.set_card(slot, card)

    def set_card(self, slot, card, face_up=True, clickable=True):
        if card is None:
            text, colour, bg = "", "black", EMPTY_SLOT
        elif face_up:
            text = rules.card_name(card)
            colour = "red" if card[1] in ("H", "D") else "black"
            bg = HIGHLIGHT_BG if card in self.selected else CARD_BG
        else:
            text, colour, bg = "?", "grey", CARD_BG
        slot["card"], slot["clickable"] = card, clickable
        slot["label"].config(text=text, fg=colour, bg=bg)

        glowing = card is not None and face_up and card in self.best_cards
        border = slot["border"]
        if glowing:
            self.glow_frames.append(border)
            # keep the current glow colour, so the pulse doesn't jump on every click
            if border.cget("bg") not in GLOW_COLOURS:
                border.config(bg=GLOW_COLOURS[0])
        else:
            border.config(bg=border.master.cget("bg"))

    def pulse(self):
        """Every GLOW_SPEED ms, move the best cards' borders to the next gold colour."""
        colour = GLOW_COLOURS[self.glow_step % len(GLOW_COLOURS)]
        for frame in self.glow_frames:
            frame.config(bg=colour)
        self.glow_step += 1
        self.root.after(GLOW_SPEED, self.pulse)

    def update_hand_label(self):
        if self.pending_artefact is not None:
            text = f"{self.pending_artefact.name}: click one of your back-row troops"
        elif self.phase == "deploy":
            text = "Spend your starting points on troops, then Deal cards"
        elif self.phase == "build":
            if self.selected:
                name, score = rules.score_hand(self.selected)
                text = f"{name.title()}: +{score} points"
            else:
                text = "Click 1 to 5 cards to build your hand"
        elif self.phase == "betting":
            cards = self.hand.hole["you"] + self.hand.board
            best = rules.best_hand(cards) if len(cards) >= 5 else cards
            text = f"Best hand so far: {rules.hand_type(best)}"
        else:
            text = ""
        self.hand_label.config(text=text)

    def update_buttons(self):
        hand = self.hand
        your_turn = self.phase == "betting" and hand.to_act == "you"
        can_raise = your_turn and hand.can_raise("you")
        can_check = hand is None or hand.can_check("you")
        self.call_button.config(text="Check" if can_check else f"Call {hand.to_call('you')}")
        word = "Bet" if can_check else "Raise"
        for option, button in self.bet_buttons.items():
            amount = f" {hand.raise_amount('you', option)}" if can_raise else ""
            button.config(text=f"{option.title()}\n{word}{amount}")
            set_enabled(button, can_raise)

        set_enabled(self.fold_button, your_turn)
        set_enabled(self.call_button, your_turn)
        set_enabled(self.confirm_button, self.phase == "build" and self.selected)
        set_enabled(self.deal_button, self.phase == "deploy")
        set_enabled(self.fight_button, self.phase == "buy")
        shopping = self.phase in ("buy", "deploy")
        for button, unit_type in zip(self.unit_buttons, units.PLAYER_UNITS):
            set_enabled(button, shopping and self.points >= unit_type["cost"]
                        and units.available(unit_type, self.boss_level))

    # ---------- The field ----------

    def draw_field(self):
        canvas = self.field
        canvas.delete("all")
        self.unit_spots = {}
        armies = {"you": self.army, "enemy": self.enemy_army}

        # Grow the field if one area holds more units than fit in one line
        lines = 1
        for (side, row), (_, _, columns) in ZONES.items():
            count = len(units.row_of(armies[side], row))
            lines = max(lines, (count + columns - 1) // columns)
        height = max(FIELD_H, 40 + lines * (UNIT_SIZE + 26))
        canvas.config(height=height)
        canvas.create_rectangle(0, 0, FIELD_W, height, fill="#7cb342", width=0)  # grass
        canvas.create_line(MIDDLE, 0, MIDDLE, height, fill="#558b2f", width=3, dash=(8, 6))

        self.draw_player_hero(canvas, 15, 40)
        self.draw_enemy_hero(canvas, FIELD_W - 121, 30)

        for (side, row), zone in ZONES.items():
            self.draw_zone(canvas, units.row_of(armies[side], row), zone, row, height)

        # An artefact is waiting for a target: outline the troops it can be used on
        if self.pending_artefact is not None:
            for unit in units.row_of(self.army, "back"):
                x, y = self.unit_spots[unit]
                canvas.create_rectangle(x - 4, y - 4, x + UNIT_SIZE + 4, y + UNIT_SIZE + 4,
                                        outline="#18ffff", width=2, dash=(4, 3))

    def draw_zone(self, canvas, zone_units, zone, row, height):
        """One area of the field (e.g. your back row) and the units standing in it."""
        near_x, direction, columns = zone
        width = columns * STEP
        left = near_x - width if direction < 0 else near_x
        canvas.create_rectangle(left, 6, left + width, height - 6, fill="#8bc34a",
                                outline="#558b2f", dash=(4, 4))
        canvas.create_text(left + width / 2, 16, text=row.upper() + " ROW",
                           fill="#33691e", font=("Arial", 9, "bold"))
        # The first unit stands nearest the middle line
        for i, unit in enumerate(zone_units):
            line, col = divmod(i, columns)
            if direction < 0:
                x = near_x - 5 - UNIT_SIZE - col * STEP
            else:
                x = near_x + 5 + col * STEP
            self.draw_unit(canvas, unit, x, 30 + line * (UNIT_SIZE + 26))

    def draw_unit(self, canvas, unit, x, y):
        colour, letter, shape = UNIT_LOOKS[unit.name]
        x2, y2 = x + UNIT_SIZE, y + UNIT_SIZE
        self.unit_spots[unit] = (x, y)
        if shape == "circle":
            canvas.create_oval(x, y, x2, y2, fill=colour, width=2)
        elif shape == "square":
            canvas.create_rectangle(x, y, x2, y2, fill=colour, width=2)
        else:
            canvas.create_polygon(x + UNIT_SIZE / 2, y, x2, y2, x, y2,
                                  fill=colour, outline="black", width=2)
        text_y = y + UNIT_SIZE * (0.65 if shape == "triangle" else 0.5)
        canvas.create_text(x + UNIT_SIZE / 2, text_y, text=letter, font=("Arial", 14, "bold"))

        # Small HP bar under the unit
        canvas.create_rectangle(x, y2 + 4, x2, y2 + 9, fill="#333", width=0)
        hp_width = UNIT_SIZE * max(unit.hp, 0) / unit.max_hp
        canvas.create_rectangle(x, y2 + 4, x + hp_width, y2 + 9, fill="#e53935", width=0)

        # Charge dots: one per round of cooldown, yellow once charged
        for dot in range(unit.cooldown):
            dx = x + dot * 9
            fill = "yellow" if dot < unit.charge else "#555"
            canvas.create_oval(dx, y2 + 12, dx + 6, y2 + 18, fill=fill, width=0)
        # The Kondor's bite has its own timer: smaller red dots after the yellow ones
        for dot in range(unit.bite_cooldown):
            dx = x + unit.cooldown * 9 + 3 + dot * 7
            fill = "#ff1744" if dot < unit.bite_charge else "#555"
            canvas.create_oval(dx, y2 + 13, dx + 5, y2 + 18, fill=fill, width=0)

    def mark_attacker(self, spot):
        """A gold ring around the unit whose turn it is."""
        x, y = spot
        self.field.create_rectangle(x - 4, y - 4, x + UNIT_SIZE + 4, y + UNIT_SIZE + 4,
                                    outline="gold", width=3)

    def float_damage(self, spot, damage):
        """A red number that rises from the spot and then disappears."""
        x, y = spot
        x += UNIT_SIZE / 2
        self.float_count += 1
        tag = f"float{self.float_count}"  # the text and its shadow share a tag
        font = ("Arial", 20, "bold")
        self.field.create_text(x + 2, y + 2, text=f"-{damage}", fill="black", font=font, tags=tag)
        self.field.create_text(x, y, text=f"-{damage}", fill="#ff1744", font=font, tags=tag)
        self.rise(tag, FLOAT_STEPS)

    def rise(self, tag, steps_left):
        if steps_left == 0:
            self.field.delete(tag)
            return
        self.field.move(tag, 0, -2)  # does nothing if the field was redrawn meanwhile
        tick = FLOAT_TICK // self.speed.get()
        self.root.after(tick, lambda: self.rise(tag, steps_left - 1))

    def draw_player_hero(self, canvas, x, y):
        canvas.create_oval(x + 25, y, x + 65, y + 40, fill="#ffcc80", width=2)        # head
        canvas.create_rectangle(x + 20, y + 42, x + 70, y + 110, fill="#1e88e5", width=2)  # body
        canvas.create_polygon(x + 20, y, x + 45, y - 30, x + 70, y,
                              fill="#1565c0", outline="black", width=2)            # silly hat
        canvas.create_text(x + 45, y + 130, text="YOU", fill="white",
                           font=("Arial", 12, "bold"))

    def draw_enemy_hero(self, canvas, x, y):
        level = min(self.boss_level, len(BOSS_COLOURS)) - 1  # past the last colour, stay black
        canvas.create_oval(x, y, x + 110, y + 130, fill=BOSS_COLOURS[level], width=3)  # body
        for eye_x in (x + 25, x + 65):
            canvas.create_oval(eye_x, y + 35, eye_x + 20, y + 55, fill="white")
            canvas.create_oval(eye_x + 4, y + 42, eye_x + 12, y + 50, fill="black")  # looks left
        canvas.create_arc(x + 25, y + 75, x + 85, y + 115, start=20, extent=140,
                          style="arc", width=3)  # grumpy mouth
        canvas.create_polygon(x + 25, y + 12, x + 25, y - 18, x + 40, y - 2, x + 55, y - 22,
                              x + 70, y - 2, x + 85, y - 18, x + 85, y + 12,
                              fill="gold", outline="black", width=2)  # wonky crown
        canvas.create_text(x + 55, y + 150, text="GOBLIN KING", fill="white",
                           font=("Arial", 12, "bold"))

    # ---------- Message log ----------

    def write_log(self, lines):
        self.log_box.config(state="normal")
        # Newest line at the top: every line is inserted above the previous ones
        for line in lines:
            self.log_box.insert("1.0", line + "\n")
            # Colour every piece of the line that matches one of the styles
            for tag, pattern, _ in LOG_STYLES:
                for match in re.finditer(pattern, line, re.IGNORECASE):
                    self.log_box.tag_add(tag, f"1.{match.start()}", f"1.{match.end()}")
        self.log_box.see("1.0")  # scroll to the newest line
        self.log_box.config(state="disabled")

    def clear_log(self):
        self.log_box.config(state="normal")
        self.log_box.delete("1.0", "end")
        self.log_box.config(state="disabled")


def set_enabled(button, enabled):
    button.config(state="normal" if enabled else "disabled")


if __name__ == "__main__":
    root = tk.Tk()
    GameWindow(root)
    root.mainloop()
