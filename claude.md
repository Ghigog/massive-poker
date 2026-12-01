# Card game prototype

## What this is
A poker-hand incremental card game with a silly, Munchkin-style tone. Small team: Kai (rules, economy, Python prototype), Dylan (Godot build, later), Paolo (art). First goal is a simple playable Python prototype, later ported to Godot.

## Core loop (current design)
- Heads-up Texas Hold'em against the AI. Each poker game uses a fresh 52-card deck: 2 hole cards each (enemy's hidden), then flop (3), turn (1), river (1) on the table.
- 4 betting rounds per poker game (pre-flop, flop, turn, river). Fixed limit: blinds 5/10, bets 10 (pre-flop, flop) and 20 (turn, river), max one bet + one raise per round. Start with 1500 chips: worst case loss is 120 per game, so at least 12 games.
- Chips and points are separate. Chips are only for betting; the pot goes to the best 7-card poker hand (or to whoever didn't fold).
- After the betting, the player clicks 1-5 cards (own + table) to build a hand, then confirms to score points. Folding = no points that game.
- Points, Balatro-style: only the scoring cards count. (base + card values) x mult. Face cards 10, ace 11, numbers face value. High card = one card, value halved (1-5 pts), so it can't buy anything; a pair is the minimum for a Goblin.
- Points are spent on troops. Unspent points lose 30% after each poker game.
- Fight: troops attack, then the enemy attacks with its best 7-card hand (score // 4). Enemy hits the first troop in line, or the player if there are no troops. A folded enemy doesn't attack.
- Win: enemy HP 0 or enemy out of chips. Lose: your HP 0 or you're out of chips.
- Numbers are placeholders. Enemy HP 500 came from a quick sim (median ~12 poker games).

## First prototype scope
- Three troops: Angry Goblin (cheap, every round), Knight-ish (every other round), Phoenix (long charge). Each has cost, attack, HP and cooldown.
- Undecided: troop cost paid once, or every attack. The GUI has a checkbox to try both.
- No map, no environments, no deck-building yet.

## Files
- `prototype/rules.py`: cards, hand scoring, showdown ranking, troops, enemy attack. No print/input.
- `prototype/poker.py`: one Hold'em game: blinds, betting rounds, pot, simple enemy betting AI.
- `prototype/gui.py`: Tkinter window (HP bars, table, clickable cards, troops drawn on the field). Run `python prototype/gui.py`.
- `cardgame.py`: the older terminal version (5-card hands, no betting). Kept for reference, out of date.

## How to work with me
- I'm learning and want to write the code myself. Walk me through step by step and explain new concepts simply. Do not write large chunks of code unless I ask.
- Keep the code simple and readable: plain Python, small functions, no heavy libraries.
- Ask me questions instead of guessing design decisions.
- Keep responses short.

## Current status
Hold'em version playable in the GUI (Dec 2026). Known issues to tune:
- Enemy damage is spiky: a flush or better can nearly one-shot the player (60 HP).
- Enemy AI is very basic (doesn't consider pot odds or the player's bets).
- Next ideas: tune numbers with a sim, cap enemy damage, enemy troops, deck-building.
