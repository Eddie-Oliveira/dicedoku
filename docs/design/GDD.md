# Dicedoku — Game Design Document (rules as of v0.13-dev)

This describes how the game plays now. Sources: `godot/core/{rules,game,bot,puzzle}.gd`, `godot/net/`, `godot/ui/`,
`CHANGELOG.md`. Design intentions that differ from the code are in `docs/design/v0.13.md`.

## Idea
Each player fills their own sudoku board using dice. You roll, hold and lock dice, then place them on the grid.
A correct die fills its tile and earns gold; a wrong one costs a mistake. Gold buys dice, help and curses from
Rook, the raccoon merchant. The best score wins: few turns and few mistakes.

## Modes

| Mode | Board | Numbers shown at the start | Boards |
|---|---|---|---|
| Blitz 4x4 | 4x4 (2x2 boxes) | 6 | 3 in a row |
| 9x9 Cozy | 9x9 | 42 (extra 9s and 8s, for beginners) | 1 |
| 9x9 Adventurer | 9x9 | 36 | 1 |
| 9x9 Hero | 9x9 | 32 | 1 |
| 9x9 Legend | 9x9 | 28 | 1 |

- In 9x9 modes the shown numbers are spread evenly over 1-9.
- Everyone gets the same puzzle, shuffled: numbers and rows sit in different places, so it is equally hard but
  nobody can copy. Every seat starts with the same number of 7s, 8s and 9s.
- Shown numbers look carved into the stone.

### Blitz: three boards
- You play 3 boards in order. All players get the same 3 puzzles (each in their own shuffle).
- Fill board 1 or 2 and the next one appears at once ("Board 2/3!").
- Dice, gold, hints, wards, waiting curses, quill memos left, turn count and mistakes carry over. The grid and
  its memos start fresh.
- Locked dice you have not placed yet can go on the new board.
- You finish after board 3.

## Heroes
- 1 to 4 seats. Each seat is a person or a bot.
- A person picks a name, a race (Cat, Dog, Fox, Bunny, Bear, Mouse) and a class (Wizard, Knight, Rogue, Bard,
  Cleric, Ranger).
- A bot gets a random race, class and name.
- Race and class are looks only; class skills do not exist yet.

## Dice

| Rule | Value |
|---|---|
| Starting dice, 4x4 | 5 x d4 |
| Starting dice, 9x9 | 5 x d6 |
| Most dice you can own | 9 |
| Most dice you can hold | 5 |
| Rolls per turn | 3 |

- Faces: d4 shows 1-4, d6 1-6, d8 1-8, d10 0-9. There is no d20.
- Upgrade path: d4 > d6 > d8 > d10.
- **Wild:** the d10's 0. It goes on any empty tile and is always right.
- **Dead face:** a number bigger than the board. It cannot be placed. (The current modes cannot roll one.)
- **Finished number:** all tiles of that number are filled. The die cannot be held or placed; reroll it.
  A Mirror die stays usable while one of its other numbers is still open.

## A turn
1. **Roll.** Curses waiting for you hit on your first roll. Held dice keep their value.
2. **Hold** the dice you like and roll again (3 rolls in all). **Lock** to stop early; after the last roll the
   dice lock by themselves.
3. **Place** each locked die on an empty tile. Right number: the tile fills. Wrong: 1 mistake and the tile stays
   empty. Each die is used once.
4. **Shop** whenever you like on your turn, then **End turn**.

Tiles allowed by sudoku rules glow and show a small dot once you pick a die.

A **hint** places the die you picked on the first tile where it fits. It uses up 1 hint.

### Gold and mistakes

| Event | Result |
|---|---|
| Right number | +1 gold (+3 in all with a Golden die) |
| Wrong number | 1 mistake (none with a Safe die) |
| 3 mistakes | You are out |
| Each roll you did not use (when you lock or end your turn) | +1 gold |
| A turn where you placed nothing | +1 gold ("Rook tips you") |

### Combos
Checked when you end your turn, on your first five dice.

| Combo | Hints |
|---|---|
| Five of a kind | 2 |
| Run of 4 (for example 2-3-4-5) | 1 |
| Three of a kind (9x9 only) | 1 |

## Score, ties and rematch
- **Score = turns + 2 x mistakes. Lower is better.**
- The game goes on until everyone has finished or is out.
- Order of results: finished players, then players still playing, then players who are out.

| Between two finished players | Who is ahead |
|---|---|
| 1st check | Lower score |
| 2nd check | Fewer mistakes |
| 3rd check | More gold left |
| Still equal | Shared place (1st, 1st, 3rd) |

- **Who finished first does not matter.**
- Players who did not finish are ordered by progress (boards, then tiles filled), then fewer mistakes, then more
  gold; all equal means a shared place.
- Every finished player in 1st place gets a trophy. If nobody finished, there is no trophy.
- **Rematch** (games on one device only): same mode, players, races, classes and bot levels, new puzzle. The
  starting player moves on by one each rematch (the old 2nd seat starts).

## Rook's shop

Each turn the shop has a fixed stock. It depends on the game and your turn number, so every player sees the same
stock on the same turn.

| Board | Stock |
|---|---|
| 9x9 | Whetstone + 1 curse or Ward + 1 to 3 other items |
| 4x4 | 1 curse or Ward + 1 to 3 other items (no Whetstone, no dice bigger than d4) |

Each item can be bought once per turn. The Whetstone can be used as often as you can pay.

| Item | Cost | Effect |
|---|---|---|
| Whetstone (9x9 only) | 3 | Upgrade one die one step (d10 is the top) |
| Extra d4 | 2 | Add a d4 |
| Extra d6 (9x9 only) | 4 | Add a d6 |
| Extra d8 (9x9 only) | 6 | Add a d8 |
| Extra d10 (9x9 only) | 8 | Add a d10 |
| Mirror die | 6 | Can be placed as its value, one less or one more |
| Safe die | 5 | A wrong tile costs no mistake |
| Golden die | 5 | +2 gold for each right number |
| Loaded die | 7 | Rolls twice and keeps a number your board still needs |
| Hint scroll | 6 | +1 hint |
| Extra roll | 3 | +1 roll this turn (not after locking) |
| Scribe's quill | 4 | Memo the possible numbers on 3 tiles you choose |

- Mirror, Safe, Golden and Loaded dice are d6s on 9x9 and d4s on 4x4 ("Mirror d4" and so on). Same price.
- With 9 dice you cannot buy more.

### Curses and Ward

| Item | Cost | Effect on the rival |
|---|---|---|
| Hex | 4 | 1 roll fewer on their next turn (never below 1) |
| Blight | 5 | When they lock, 2 of their unused dice turn into 1s |
| Shackle | 10 | They can hold only 1 die that turn |
| Ward | 3 | For you: blocks the next curse aimed at you |

You choose the rival (by default the next player). The curse waits until that rival's next turn.

## Playing on one device
With two or more people, a "Pass the device" screen hides the board between turns and names any curses waiting.
With one person it is skipped.

## Bots

| Level | How it plays |
|---|---|
| Easy | Places numbers it can prove, but about 1 time in 4 when stuck it guesses. Buys dice until it owns 7. Uses the Whetstone only when a number it still needs is bigger than all its dice. Never curses. |
| Normal | Places only numbers it can prove. Guesses only after 3 turns without placing. Holds up to 4 dice. Buys no extra dice; sharpens its 5 with the Whetstone. Curses the next rival. |
| Hard | Knows the answer. Holds the numbers with the fewest open tiles first. Buys dice until it owns 9. Curses the leading rival (Hex first, then Shackle, then Blight). |

- All bots use a hint as soon as they can, and never guess when they have 2 mistakes.
- Bots do not buy Ward, hint scrolls, quills or extra rolls.
- Measured on 9x9 Adventurer, playing alone, 16 games each:

| Level | Average turns |
|---|---|
| Easy | 15.1 (0.44 mistakes a game, never out) |
| Normal | 10.9 |
| Hard | 9.7 |

## Save and continue
- A game on one device is saved after every action.
- **Continue game** on the home screen picks it up exactly where it was, with the same dice to come.
- The save is removed when the results appear.
- Starting a new game while one is saved asks for a second tap on Start (a warning appears first). Playing the tutorial never touches the saved game.
- Online games and the tutorial are not saved.

## Learning the game
- **First launch:** the home screen offers the tutorial ("Show me" or "I know how to play"). After you answer it
  is not offered again.
- **Tutorial** (also a button on the home screen): one guided 4x4 turn with Rook in 12 steps. Only the expected
  action works; you can skip it.
- **Shop tips:** the first time an item shows up in a shop you open, a one-line tip appears under it. Once per
  device (the extra dice share one tip).
- **How to play:** a tab on the home screen.

## Settings and accessibility
Settings are a tab on the home screen and a button in the game. They are saved on the device.

| Setting | Choices | Default |
|---|---|---|
| Language | English, Português (Brasil), Español, Français, Italiano, 简体中文 | Device language |
| Text size | Normal, Large (x1.15), Extra large (x1.3) | Normal |
| Sound effects | 0-100% | 80% |
| Music (tavern loop) | 0-100% | 50% |
| Reduce motion | No flying, shaking or flashing effects | Off |

Nothing depends on colour alone:

| State | Marker |
|---|---|
| Held die | Gold rim, padlock badge, word "held" |
| Picked die | Green rim, tick badge, word "picked" |
| Allowed tile | Glow and a dot |

## Online rooms
- The host creates a room and shares its 5-letter code. Up to 4 seats, at least 2 to start.
- The host can add bots, change their level or remove them before the start.
- Create and Join use the first player's name, race and class from the home screen.
- Everyone plays the same game. Only the player whose turn it is can act. There is no rematch button online.

| Rule | How it works |
|---|---|
| Your device | Each device keeps its own ID. You can rejoin a started game only from that device; typing the same name does not work. |
| Signed moves | Every move says who sent it. Moves from the wrong device are ignored on all screens. |
| Who runs the bots | The host. If the host has been gone 45 seconds, the next person in seat order who is still there takes over. |
| Away player | After 90 seconds with no move, whoever runs the bots can hand that seat to a normal bot. |
| Room clean-up | The room is deleted about 20 seconds after the game ends. Rooms left behind are deleted later, when the same device creates a new room (after 6 hours). |

This stops a cheater from changing other screens, but it is not proof against cheating. A server check is needed
before money or rankings. Technical layout: `docs/tech/ARCHITECTURE.md`.

## Look and sound
Cozy tavern interface over an inked dungeon map: stone tiles (5 floor variants), parchment panels, wood buttons,
gem dice and cute pastel heroes. Sound effects and a tavern music loop. Portrait screen, 720x1280. Details:
`docs/assets/STYLE.md`.
