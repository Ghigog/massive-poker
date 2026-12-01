"""Tkinter window for the poker-troop prototype.

Run from the project folder:  python prototype/gui.py
The rules live in rules.py, the betting in poker.py and the units in units.py.
This file only draws things and reacts to clicks.

Each poker game goes through phases:
  "betting" -> "build" (pick your scoring cards) -> "buy" (units) -> Fight!
"""
from asyncio import log
import re
import tkinter as tk

import poker
import rules
import units
import shop

CARD_FONT = ("Arial", 18, "bold")
CARD_BG = "white"
HIGHLIGHT_BG = "gold"
TABLE_GREEN = "#2e7d32"
EMPTY_SLOT = "#1b5e20"
BAR_W, BAR_H = 260, 18
FIELD_W, FIELD_H = 880, 220
UNIT_SIZE = 46
MIDDLE = FIELD_W // 2 - 20  # the line between the two armies

# How each unit is drawn on the field: (colour, letter, shape)
UNIT_LOOKS = {
    "Goblin": ("#66bb6a", "G", "circle"),
    "Knight": ("#b0bec5", "K", "square"),
    "Phoenix": ("#ff7043", "P", "triangle"),
    "Gnome": ("#f48fb1", "g", "circle"),
    "Trebuchet": ("#a1887f", "T", "square"),
    "Dragon": ("#c62828", "D", "triangle"),
}

# Colours for the message log: (tag name, pattern to find, how it looks).
# The patterns are "regular expressions": a mini-language for finding text.
# \d+ means "one or more digits", | means "or", \b means "edge of a word".
HAND_NAMES = "|".join(rules.HAND_ORDER)
LOG_STYLES = [
    ("header", r"^--- .* ---$", {"foreground": "white", "background": "#30363d",
                                 "font": ("Consolas", 10, "bold")}),
    ("hand", rf"\b({HAND_NAMES})\b", {"foreground": "#79c0ff",
                                      "font": ("Consolas", 10, "bold")}),
    ("red_card", r"(10|[2-9JQKA])[♥♦]", {"foreground": "#ff8a80"}),
    ("you_unit", r"\b(Goblin|Knight|Phoenix)\b", {"foreground": "#56d364"}),
    ("enemy_unit", r"\b(Gnome|Trebuchet|Dragon)\b", {"foreground": "#d2a8ff"}),
    ("chips", r"\d+ chips|pot of \d+|Blinds", {"foreground": "#e3b341"}),
    ("points", r"\+\d+ points|\d+ unspent points decay", {"foreground": "#7ee787",
                                                           "font": ("Consolas", 10, "bold")}),
    ("damage", r"\d+ damage", {"foreground": "#ff7b72", "font": ("Consolas", 10, "bold")}),
    ("roll", r"\(rolled [^)]*\)", {"foreground": "#f2cc60",
                                   "font": ("Consolas", 10, "italic")}),
    ("special", r"Super effective!|rises from the ashes|dodges|has fallen!",
     {"foreground": "#ffa657", "font": ("Consolas", 10, "bold")}),
    ("result", r"You win!|Game over!", {"foreground": "black", "background": "gold",
                                        "font": ("Consolas", 12, "bold")}),
    ("shop", r"\bshop\b", {"foreground": "#e3b341", "font": ("Consolas", 10, "bold")}),
]


class GameWindow:
    def __init__(self, root):
        self.root = root
        root.title("Massive Poker - prototype")
        self.pay_each_attack = tk.BooleanVar(value=False)  # linked to the checkbox
        self.build_layout()
        self.new_game()

    # ---------- Layout (built once) ----------

    def build_layout(self):
        self.status_label = tk.Label(self.root, font=("Arial", 13, "bold"))
        self.status_label.pack(pady=4)

        self.upgrades_label = tk.Label(self.root, justify="left", anchor="w", font=("Consolas", 10))
        self.upgrades_label.pack(fill="x", padx=6)

        # Enemy: name, HP bar, chips and points, hidden cards
        enemy_row = tk.Frame(self.root)
        enemy_row.pack(pady=2)
        tk.Label(enemy_row, text="Enemy", font=("Arial", 12, "bold"), width=6).pack(side="left")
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
        enemy_help = "   ".join(f"{t['name']} ({t['cost']}): {units.SPECIALS[t['name']]}"
                               for t in units.ENEMY_UNITS)
        tk.Label(self.root, text="Enemy units:   " + enemy_help, fg="#6a1b9a").pack()

        # You: name, HP bar, chips and points, your 2 cards
        player_row = tk.Frame(self.root)
        player_row.pack(pady=2)
        tk.Label(player_row, text="You", font=("Arial", 12, "bold"), width=6).pack(side="left")
        self.player_bar = self.make_bar(player_row)
        self.player_info = tk.Label(player_row, width=24)
        self.player_info.pack(side="left")
        self.player_cards = tk.Frame(player_row)
        self.player_cards.pack(side="left", padx=10)

        self.hand_label = tk.Label(self.root, font=("Arial", 13, "bold"))
        self.hand_label.pack(pady=2)

        actions = tk.Frame(self.root)
        actions.pack(pady=4)
        self.fold_button = tk.Button(actions, text="Fold", width=10,
                                     command=lambda: self.player_bet("fold"))
        self.call_button = tk.Button(actions, width=10, command=lambda: self.player_bet("call"))
        self.raise_button = tk.Button(actions, width=10, command=lambda: self.player_bet("raise"))
        self.confirm_button = tk.Button(actions, text="Confirm hand", width=14,
                                        command=self.confirm_hand)
        self.fight_button = tk.Button(actions, text="Fight!", width=10, command=self.fight)
        for button in (self.fold_button, self.call_button, self.raise_button,
                       self.confirm_button, self.fight_button):
            button.pack(side="left", padx=4)

        unit_frame = tk.Frame(self.root)
        unit_frame.pack(pady=4)
        self.unit_buttons = []
        for unit_type in units.PLAYER_UNITS:
            text = (f"Buy {unit_type['name']} ({unit_type['cost']} pts)\n"
                    f"atk {unit_type['attack']} | hp {unit_type['hp']} | "
                    f"every {unit_type['cooldown']} rnd\n{units.SPECIALS[unit_type['name']]}")
            # t=unit_type freezes the current unit into this button's command
            button = tk.Button(unit_frame, text=text, width=30,
                               command=lambda t=unit_type: self.buy(t))
            button.pack(side="left", padx=4)
            self.unit_buttons.append(button)

        controls = tk.Frame(self.root)
        controls.pack(pady=2)
        tk.Checkbutton(controls, text="Pay unit cost every attack",
                       variable=self.pay_each_attack).pack(side="left", padx=8)
        tk.Button(controls, text="New game", width=12, command=self.new_game).pack(side="left")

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
        tk.Label(
            self.shop_window,
            text=f"You have {self.chips['you']} chips",
            font=("Arial", 12, "bold")
        ).pack(pady=8)

        for item in shop.SHOP_ITEMS:
            text = (
                f"{item['name']} ({item['cost']} chips)\n"
                f"{item['description']}"
            )

            button = tk.Button(self.shop_window, text=text, width=40, command=lambda i=item: self.buy_upgrade(i))

            if self.chips["you"] < item["cost"]:
                button.config(state="normal" if self.chips["you"] >= item["cost"] else "disabled")

            button.pack(padx=10, pady=3)

        tk.Button(
            self.shop_window,
            text="Continue to next boss",
            command=self.leave_shop
        ).pack(pady=10)

        self.refresh()

    def hide_shop(self):
        if hasattr(self, "shop_window"):
            self.shop_window.destroy()

    def leave_shop(self):
        self.hide_shop()
        self.boss_level += 1
        self.start_next_boss()

    def make_bar(self, parent):
        bar = tk.Canvas(parent, width=BAR_W, height=BAR_H, bg="#444", highlightthickness=0)
        bar.pack(side="left", padx=6)
        return bar

    def buy_upgrade(self, item):
        log = []
        self.chips["you"] = shop.buy_upgrade(item, self.chips["you"], self.upgrades, log)
        self.write_log(log)
        self.refresh()
        for widget in self.shop_window.winfo_children():
            if isinstance(widget, tk.Button):
                text = widget.cget("text")
                for item in shop.SHOP_ITEMS:
                    if text.startswith(item["name"]):
                        widget.config(
                        state="normal"
                        if self.chips["you"] >= item["cost"]
                        else "disabled"
                    )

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
        self.chips = {"you": poker.STARTING_CHIPS, "enemy": poker.STARTING_CHIPS}
        self.player_hp = rules.PLAYER_HP
        self.boss_level = 1
        self.enemy_hp = shop.boss_hp(self.boss_level)
        self.points = 0
        self.enemy_points = 0
        self.army = []        # your units
        self.enemy_army = []  # the enemy's units
        self.game_number = 0
        self.upgrades = {
                    "point_bonus": 0,
                    "max_hp": 0,
        
                    "goblin_attack": 0,
                    "goblin_hp": 0,
        
                    "knight_attack": 0,
                    "knight_hp": 0,
        
                    "phoenix_attack": 0,
                    "phoenix_rebirth": 0,
                }
        self.dealer = "enemy"  # swaps before every poker game, so you deal first
        self.clear_log()
        self.start_poker_game()

    def start_poker_game(self):
        self.game_number += 1
        self.dealer = poker.OTHER[self.dealer]
        self.selected = []  # the cards you clicked to build your hand
        log = [f"--- Poker game {self.game_number} ---"]
        self.hand = poker.PokerGame(self.chips, self.dealer, log)
        if self.game_number == 1:
            self.enemy_points = shop.enemy_starting_points(
                self.boss_level
            )
        self.phase = "betting"
        self.enemy_turns(log)
        self.write_log(log)
        self.refresh()

    def player_bet(self, action):
        log = []
        self.hand.act("you", action, log)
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
                self.hand.act("enemy", self.hand.enemy_choice(), log)
            else:
                return  # your turn: wait for a button click
        self.after_betting(log)

    def after_betting(self, log):
        self.hand.finish(log)
        self.enemy_scores_and_shops(log)
        if self.hand.folded == "you":
            units.fold_penalty(self.army, log)

        elif self.hand.folded == "enemy":
            units.fold_penalty(self.enemy_army, log)
        
        if self.hand.folded is not None:
            log.append("The hand ended with a fold: no points this game.")
            self.phase = "buy"
        else:
            log.append("Click your cards and table cards to build a hand, then Confirm.")
            self.phase = "build"

    def enemy_scores_and_shops(self, log):
        if self.hand.folded is not None:
            log.append("A fold ended the hand: no points are awarded.")
            return
        cards = rules.best_scoring_hand(self.hand.hole["enemy"] + self.hand.board)
        name, score = rules.score_hand(cards)
        if self.hand.winner == "enemy":
            bonus = self.hand.final_pot // 10
            score += bonus
            self.write_log([f"The enemy won the poker hand: +{bonus} bonus points."])
        self.enemy_points += score
        log.append(f"The enemy scores a {name}: +{score} points.")
        self.enemy_points = units.enemy_shopping(self.enemy_points, self.enemy_army,
                                                 self.army, log)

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
        log = []
        self.points = units.buy_unit(unit_type, self.army, self.points, log, "You")
        self.write_log(log)
        self.refresh()

    def fight(self):
        log = []
        # 1. Your army attacks (the enemy only gets hit once its army is gone)
        self.enemy_hp, self.points = units.army_attack(
            self.army, self.enemy_army, self.enemy_hp, "the Enemy", log,
            self.points, self.pay_each_attack.get())
        
        if self.enemy_hp <= 0:
            reward = 100 + self.boss_level * 25
            self.chips["you"] += reward
            log.append(f"Boss {self.boss_level} defeated!")
            log.append("The boss drops a suspicious sack of loot.")
            log.append(f"You loot {reward} chips.")
            log.append("Visit the shop to buy questionable upgrades.")
            self.write_log(log)
            self.show_shop()
            return

        # 2. The enemy's army strikes back
        self.player_hp, _ = units.army_attack(self.enemy_army, self.army, self.player_hp,
                                              "you", log)
        if self.player_hp <= 0:
            self.finish(log + ["You have been defeated. Game over!"])
            return

        # 3. Unspent points decay, for both sides
        before = self.points
        self.points = rules.decay(self.points)
        self.enemy_points = rules.decay(self.enemy_points)
        if before > self.points:
            log.append(f"{before - self.points} unspent points decay.")

        # 4. Out of chips means out of the game
        if self.chips["you"] == 0:
            self.finish(log + ["You're out of chips. Game over!"])
            return
        if self.chips["enemy"] == 0:
            self.finish(log + ["The enemy is out of chips. You win!"])
            return

        self.write_log(log)
        self.start_poker_game()


    def start_next_boss(self):
        self.army.clear()
        self.enemy_army.clear()
        self.points = 0
        self.enemy_points = 0
        self.player_hp = (rules.PLAYER_HP + self.upgrades["max_hp"])
        self.enemy_hp = shop.boss_hp(self.boss_level)
        self.write_log([f"Boss {self.boss_level} appears!"])
        self.start_poker_game()


    def finish(self, log):
        self.phase = "over"
        self.write_log(log)
        self.refresh()

    # ---------- Drawing ----------

    def refresh(self):
        hand = self.hand
        phase_text = {"betting": hand.street_name().title(), "build": "Build your hand",
                      "buy": "Buy units, then Fight!", "shop": "Visit the Shop", "over": "Game over"}[self.phase]
        self.status_label.config(
            text=f"Boss {self.boss_level}   |   Poker game {self.game_number}   |   {phase_text}   |   Pot: {hand.pot}")

        self.draw_bar(self.enemy_bar, self.enemy_hp, self.boss_level)
        self.draw_bar(self.player_bar, self.player_hp, rules.PLAYER_HP + self.upgrades["max_hp"])
        self.enemy_info.config(text=f"Chips: {self.chips['enemy']}    "
                                    f"Points: {self.enemy_points}")
        self.player_info.config(text=f"Chips: {self.chips['you']}    Points: {self.points}")

        self.show_cards()
        self.update_hand_label()
        self.update_buttons()
        self.update_upgrade_display()
        self.draw_field()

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

    def show_cards(self):
        for frame in (self.enemy_cards, self.board_frame, self.player_cards):
            for widget in frame.winfo_children():
                widget.destroy()

        # Enemy cards stay hidden unless there was a showdown
        reveal = self.hand.betting_done and not self.hand.folded
        for card in self.hand.hole["enemy"]:
            self.make_card(self.enemy_cards, card, face_up=reveal, clickable=False)

        # Table slots that haven't been dealt yet are shown empty
        board = self.hand.board
        for i in range(5):
            self.make_card(self.board_frame, board[i] if i < len(board) else None)

        for card in self.hand.hole["you"]:
            self.make_card(self.player_cards, card)

    def make_card(self, parent, card, face_up=True, clickable=True):
        if card is None:
            text, colour, bg = "", "black", EMPTY_SLOT
        elif face_up:
            text = rules.card_name(card)
            colour = "red" if card[1] in ("H", "D") else "black"
            bg = HIGHLIGHT_BG if card in self.selected else CARD_BG
        else:
            text, colour, bg = "?", "grey", CARD_BG
        label = tk.Label(parent, text=text, fg=colour, bg=bg, font=CARD_FONT,
                         width=4, height=2, relief="raised", borderwidth=3)
        label.pack(side="left", padx=4)
        if card is not None and clickable:
            # c=card freezes this card into the click handler
            label.bind("<Button-1>", lambda event, c=card: self.toggle_card(c))

    def update_hand_label(self):
        if self.phase == "build":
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
        if hand.can_check("you"):
            self.call_button.config(text="Check")
            self.raise_button.config(text=f"Bet {hand.bet_size()}")
        else:
            self.call_button.config(text=f"Call {hand.to_call('you')}")
            self.raise_button.config(text=f"Raise {hand.bet_size()}")

        set_enabled(self.fold_button, your_turn)
        set_enabled(self.call_button, your_turn)
        set_enabled(self.raise_button, your_turn and hand.can_raise("you"))
        set_enabled(self.confirm_button, self.phase == "build" and self.selected)
        set_enabled(self.fight_button, self.phase == "buy")
        for button, unit_type in zip(self.unit_buttons, units.PLAYER_UNITS):
            set_enabled(button, self.phase == "buy" and self.points >= unit_type["cost"])

    # ---------- The field ----------

    def draw_field(self):
        canvas = self.field
        canvas.delete("all")
        per_row = 5
        biggest = max(len(self.army), len(self.enemy_army))
        rows = (biggest + per_row - 1) // per_row
        height = max(FIELD_H, 20 + rows * (UNIT_SIZE + 26))  # grow if an army is huge
        canvas.config(height=height)
        canvas.create_rectangle(0, 0, FIELD_W, height, fill="#7cb342", width=0)  # grass
        canvas.create_line(MIDDLE, 0, MIDDLE, height, fill="#558b2f", width=3, dash=(8, 6))

        self.draw_player_hero(canvas, 15, 40)
        self.draw_enemy_hero(canvas, FIELD_W - 130, 30)

        # The front of each army stands nearest the middle line
        step = UNIT_SIZE + 10
        for i, unit in enumerate(self.army):
            row, col = divmod(i, per_row)
            x = MIDDLE - 20 - UNIT_SIZE - col * step
            self.draw_unit(canvas, unit, x, 15 + row * (UNIT_SIZE + 26))
        for i, unit in enumerate(self.enemy_army):
            row, col = divmod(i, per_row)
            x = MIDDLE + 20 + col * step
            self.draw_unit(canvas, unit, x, 15 + row * (UNIT_SIZE + 26))

    def draw_unit(self, canvas, unit, x, y):
        colour, letter, shape = UNIT_LOOKS[unit.name]
        x2, y2 = x + UNIT_SIZE, y + UNIT_SIZE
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

    def draw_player_hero(self, canvas, x, y):
        canvas.create_oval(x + 25, y, x + 65, y + 40, fill="#ffcc80", width=2)        # head
        canvas.create_rectangle(x + 20, y + 42, x + 70, y + 110, fill="#1e88e5", width=2)  # body
        canvas.create_polygon(x + 20, y, x + 45, y - 30, x + 70, y,
                              fill="#1565c0", outline="black", width=2)            # silly hat
        canvas.create_text(x + 45, y + 130, text="YOU", fill="white",
                           font=("Arial", 12, "bold"))

    def draw_enemy_hero(self, canvas, x, y):
        canvas.create_oval(x, y, x + 110, y + 130, fill="#8e24aa", width=3)  # body
        for eye_x in (x + 25, x + 65):
            canvas.create_oval(eye_x, y + 35, eye_x + 20, y + 55, fill="white")
            canvas.create_oval(eye_x + 4, y + 42, eye_x + 12, y + 50, fill="black")  # looks left
        canvas.create_arc(x + 25, y + 75, x + 85, y + 115, start=20, extent=140,
                          style="arc", width=3)  # grumpy mouth
        canvas.create_text(x + 55, y + 150, text="THE ENEMY", fill="white",
                           font=("Arial", 12, "bold"))

    # ---------- Message log ----------

    def write_log(self, lines):
        self.log_box.config(state="normal")
        for line in lines:
            row = int(self.log_box.index("end-1c").split(".")[0])  # the line we write on
            self.log_box.insert("end", line + "\n")
            # Colour every piece of the line that matches one of the styles
            for tag, pattern, _ in LOG_STYLES:
                for match in re.finditer(pattern, line, re.IGNORECASE):
                    self.log_box.tag_add(tag, f"{row}.{match.start()}", f"{row}.{match.end()}")
        self.log_box.see("end")  # scroll to the newest line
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
