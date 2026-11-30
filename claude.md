# Card game prototype

## What this is
A poker-hand incremental card game with a silly, Munchkin-style tone. Small team: Kai (rules, economy, Python prototype), Dylan (Godot build, later), Paolo (art). First goal is a simple playable Python prototype, later ported to Godot.

## Core loop (current design)
- One shared deck of 52 cards. The player and the AI each get 5 cards, 2 visible to the opponent.
- Poker hands generate activation points, scored Balatro-style: face cards = 10, number cards = face value, multiplied by hand type (pair x2, three of a kind x3, etc). Placeholder numbers, to be tuned in a sim.
- Points are spent to activate troops from a separate army deck (deck-building comes later).
- Unspent points carry over to the next round, but 30% decays each round.
- Rounds: the player acts, then the enemy gains points and attacks.
- Win by killing the enemy.

## First prototype scope
- Three troops: cheap (attacks every round), medium (every other round), powerful "Phoenix" (long charge time). Each has cost, attack, HP and cooldown.
- Undecided: whether a troop's cost is paid once to place it, or paid again each attack. Plan is to try both.
- No betting in the prototype (it comes later). No map, no environments yet.

## How to work with me
- I'm learning and want to write the code myself. Walk me through step by step and explain new concepts simply. Do not write large chunks of code unless I ask.
- Keep the code simple and readable: plain Python, small functions, no heavy libraries.
- Ask me questions instead of guessing design decisions.
- Keep responses short.

## Current status
Cards, deck building, shuffling and dealing work. Working on reshuffling the discard pile when the deck runs out. Next: hand scoring, then the Troop class.