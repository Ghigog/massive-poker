"""Tkinter window for the poker-troop prototype.

Run from the project folder:  python prototype/gui.py
All the game rules live in rules.py. This file only draws things and
reacts to clicks.
"""
import random
import tkinter as tk

import rules

CARD_FONT = ("Arial", 20, "bold")
CARD_BG = "white"
HIGHLIGHT_BG = "gold"


class GameWindow:
    def __init__(self, root):
        self.root = root
        root.title("Massive Poker - prototype")
        self.pay_each_attack = tk.BooleanVar(value=False)  # linked to the checkbox
        self.build_layout()
        self.new_game()

    # ---------- Layout (built once) ----------

    def build_layout(self):
        self.status_label = tk.Label(self.root, font=("Arial", 14))
        self.status_label.pack(pady=6)

        tk.Label(self.root, text="Enemy hand").pack()
        self.enemy_frame = tk.Frame(self.root)
        self.enemy_frame.pack(pady=4)

        tk.Label(self.root, text="Your hand (click a card to highlight it)").pack()
        self.hand_frame = tk.Frame(self.root)
        self.hand_frame.pack(pady=4)

        self.hand_label = tk.Label(self.root, font=("Arial", 14, "bold"))
        self.hand_label.pack(pady=4)

        troop_frame = tk.Frame(self.root)
        troop_frame.pack(pady=6)
        self.troop_buttons = []
        for troop_type in rules.TROOP_TYPES:
            text = (f"Buy {troop_type['name']}\n"
                    f"cost {troop_type['cost']} | atk {troop_type['attack']} | "
                    f"hp {troop_type['hp']} | every {troop_type['cooldown']} rnd")
            # t=troop_type freezes the current troop into this button's command
            button = tk.Button(troop_frame, text=text, width=30,
                               command=lambda t=troop_type: self.buy(t))
            button.pack(side="left", padx=4)
            self.troop_buttons.append(button)

        self.army_label = tk.Label(self.root, justify="left", font=("Consolas", 11))
        self.army_label.pack(pady=4)

        controls = tk.Frame(self.root)
        controls.pack(pady=6)
        tk.Checkbutton(controls, text="Pay troop cost every attack",
                       variable=self.pay_each_attack).pack(side="left", padx=8)
        self.end_button = tk.Button(controls, text="End turn", width=12, command=self.end_turn)
        self.end_button.pack(side="left", padx=4)
        tk.Button(controls, text="New game", width=12, command=self.new_game).pack(side="left", padx=4)

        self.log_box = tk.Text(self.root, width=80, height=12, state="disabled")
        self.log_box.pack(padx=8, pady=8)

    # ---------- Game flow ----------

    def new_game(self):
        self.deck = rules.make_deck()
        random.shuffle(self.deck)
        self.discard = []
        self.player_hp = rules.PLAYER_HP
        self.enemy_hp = rules.ENEMY_HP
        self.points = 0
        self.troops = []
        self.player_hand = []
        self.enemy_hand = []
        self.round_number = 0
        self.game_over = False
        self.clear_log()
        self.end_button.config(state="normal")
        self.start_round()

    def start_round(self):
        self.round_number += 1
        # Old hands go to the discard pile, then deal fresh ones
        self.discard.extend(self.player_hand + self.enemy_hand)
        self.player_hand = rules.draw(self.deck, self.discard, 5)
        self.enemy_hand = rules.draw(self.deck, self.discard, 5)

        name, score = rules.score_hand(self.player_hand)
        self.points += score
        self.hand_label.config(text=f"{name.title()}: +{score} points")
        self.write_log([f"--- Round {self.round_number} ---",
                        f"You have a {name}: +{score} points."])
        self.show_cards()
        self.refresh()

    def buy(self, troop_type):
        log = []
        self.points = rules.buy_troop(troop_type, self.troops, self.points, log)
        self.write_log(log)
        self.refresh()

    def end_turn(self):
        log = []
        # 1. Your troops attack
        self.enemy_hp, self.points = rules.troops_attack(
            self.troops, self.enemy_hp, self.points, self.pay_each_attack.get(), log)
        if self.enemy_hp <= 0:
            log.append("The enemy is defeated. You win!")
            self.finish(log)
            return

        # 2. Enemy attacks
        self.player_hp = rules.enemy_attack(self.enemy_hand, self.troops, self.player_hp, log)
        if self.player_hp <= 0:
            log.append("You have been defeated. Game over!")
            self.finish(log)
            return

        # 3. Unspent points decay, then a new round starts
        before = self.points
        self.points = rules.decay(self.points)
        if before > self.points:
            log.append(f"{before - self.points} unspent points decay.")
        self.write_log(log)
        self.start_round()

    def finish(self, log):
        self.game_over = True
        self.write_log(log)
        self.end_button.config(state="disabled")
        self.show_cards(reveal_enemy=True)
        self.refresh()

    # ---------- Drawing ----------

    def show_cards(self, reveal_enemy=False):
        for frame in (self.enemy_frame, self.hand_frame):
            for widget in frame.winfo_children():
                widget.destroy()

        for i, card in enumerate(self.enemy_hand):
            self.make_card(self.enemy_frame, card, face_up=(i < 2 or reveal_enemy))

        for card in self.player_hand:
            label = self.make_card(self.hand_frame, card)
            # Clicking a card calls toggle_highlight on that card's label
            label.bind("<Button-1>", lambda event, lbl=label: self.toggle_highlight(lbl))

    def make_card(self, parent, card, face_up=True):
        if face_up:
            text = rules.card_name(card)
            colour = "red" if card[1] in ("H", "D") else "black"
        else:
            text, colour = "?", "grey"
        label = tk.Label(parent, text=text, fg=colour, bg=CARD_BG, font=CARD_FONT,
                         width=4, height=2, relief="raised", borderwidth=3)
        label.pack(side="left", padx=4)
        return label

    def toggle_highlight(self, label):
        if label["bg"] == CARD_BG:
            label.config(bg=HIGHLIGHT_BG)
        else:
            label.config(bg=CARD_BG)

    def refresh(self):
        self.status_label.config(
            text=f"Round {self.round_number}    Your HP: {max(self.player_hp, 0)}    "
                 f"Enemy HP: {max(self.enemy_hp, 0)}    Points: {self.points}")

        for button, troop_type in zip(self.troop_buttons, rules.TROOP_TYPES):
            can_buy = self.points >= troop_type["cost"] and not self.game_over
            button.config(state="normal" if can_buy else "disabled")

        if self.troops:
            lines = [f"{t.name:<13} hp {t.hp:>2}  charge {t.charge}/{t.cooldown}"
                     for t in self.troops]
            self.army_label.config(text="Your army:\n" + "\n".join(lines))
        else:
            self.army_label.config(text="Your army: (empty)")

    def write_log(self, lines):
        self.log_box.config(state="normal")
        for line in lines:
            self.log_box.insert("end", line + "\n")
        self.log_box.see("end")  # scroll to the newest line
        self.log_box.config(state="disabled")

    def clear_log(self):
        self.log_box.config(state="normal")
        self.log_box.delete("1.0", "end")
        self.log_box.config(state="disabled")


if __name__ == "__main__":
    root = tk.Tk()
    GameWindow(root)
    root.mainloop()
