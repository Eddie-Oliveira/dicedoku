# Dicedoku — Architecture (v0.13-dev)

Godot 4.8 project in `godot/`. Exported to the web and hosted on GitHub Pages. Version: `config/version` in
`godot/project.godot`.

## Folders

| Folder | Responsibility |
|---|---|
| `godot/core/` | Pure rules, no UI or network: `drng.gd` (seeded RNG, web parity), `puzzle.gd` (generator, per-seat transform), `rules.gd` (constants, shop, combos), `player_state.gd`, `game.gd` (a match), `bot.gd`, `lang.gd` (translation lookup) |
| `godot/ui/` | Interface, built in code (below) |
| `godot/net/` | `firebase.gd` (REST client), `auth.gd` (device id, optional sign-in), `online.gd` (room, seats, action log, polling) |
| `godot/i18n/` | `source_en.json` and one table per language (see `TRANSLATIONS.md`) |
| `godot/tests/` | Headless tests (`run_tests.gd` runs all `test_*.gd`), `shots.gd` (screenshots), `sim_balance.gd`, `fake_backend.gd`, `fixtures_web_v081.json` |
| `godot/assets/` | Art, sounds, music, fonts (see `docs/assets/ASSETS.md`) |
| `tools/` | `extract_strings.py`, `make_review_sheets.py`, `import_review.py`, `make_sfx.py`, `make_music.py` |
| `prototype-web/` | Frozen web v0.8.1, reference only |

## UI components (`godot/ui/`)

| File | Contents |
|---|---|
| `main.gd` | What stays here: screen flow (home, pass, game, results), lobby, game screen (dice tray, shop, party), slide-up drawer and tab bar, tutorial, bot stepping, save/continue, rematch, input, online hookup |
| `kit.gd` (`Kit`) | Palette, theme, font, texture cache, widget builders (`lbl`, `btn`, `option`, `portrait`), text scale and minimum font size (17), dice number tuning |
| `prefs.gd` (`Prefs`) | Per-device settings and first-run flags |
| `fx.gd` (`Fx`) | Full-screen layer for animations, sound effects and music; honors volume and reduce motion |
| `board_view.gd` (`BoardView`) | Sudoku board, redrawn in place (below) |
| `settings_view.gd` (`SettingsView`) | Settings panel in the drawer |
| `tuner_view.gd` (`TunerView`) | Dice number tuner, button only in editor debug runs |
| `online_view.gd` (`OnlineView`) | Online room screen before the start |

**Board redraw.** `BoardView.view()` builds the tiles only when the seat, board number, grid size, tile size or
game seed changes (`key`). Otherwise it restyles the existing nodes (text, tile, dot, colors, font). `clear(true)`
detaches the board before the page is rebuilt so it is not freed. `builds` counts full builds (tests).

## Action flow
Every change to a match is an action dictionary passed to `Game.apply(act)`; it returns `{ok, msg, fx}`.

| Action | Fields |
|---|---|
| roll, lock, end | none |
| hold, upg | `i` (die index) |
| place | `i`, `c` (tile) |
| hint | `i` |
| buy | `id`, `t` (target seat, -1 = next rival) |
| memo | `c` |
| botify | `s` (seat) turns a human seat into a normal bot |

- UI taps build actions; `main.act()` applies them (and saves or sends).
- Bots: `Bot.next_action(game)` returns an action; bots never touch `Game.rng`.
- Dice use a seeded RNG (`dice_seed`), so replaying a log rebuilds the same match.
- `fx` is a list of events (`roll`, `hit`, `board`, `win`...) that `Fx.play_fx` animates.
- Multi-board (Blitz): `Game.new(..., boards)`; board `b` uses seed `game_seed + 1000003 * b`;
  `PlayerState.boards` and `board_ix` hold each seat's boards.
- Ranking: `Game.ranking()` and `places()` share `_rank_key` (equal keys = shared place).

## Saved files (`user://`)

| File | Contents |
|---|---|
| `save_game.json` | `{v: 1, setup: {n, seed, dice_seed, givens, mode, boards, seats}, acts: [...]}`. Written after every successful action of a local game; "Continue game" replays it. Removed at results. Not written online or in the tutorial |
| `settings.cfg` | `[prefs]`: lang, sfx_volume (0.8), music_volume (0.5), text_size (0-2), reduce_motion, tutorial_done, tutorial_offered, tips_seen. The old `muted` flag maps to sfx 0 |
| `device.cfg` | Device uid and sign-in refresh token |
| `my_rooms.cfg` | Rooms this device created, with creation time |
| `dice_tune.cfg` | Saved dice tuner values |

## Online (Firebase Realtime Database)
URL: `https://dicedoku-ac99f-default-rtdb.firebaseio.com`. The same database serves stable and dev.

### Data layout

```
rooms/CODE                 5 letters (no I or O)
  cfg      size, givens, mode, boards, seed, dice_seed, host, created, v (2)
  started  bool
  seats/jNNN...            {name, pet, cls, uid, bot}; key order = seat order (max 4)
  acts/a000000, a000001..  ordered action log; each action has "by" (sender uid)
  seen/<uid>               server timestamp of the player's last heartbeat
```

### Identity
- `Auth.API_KEY` is the feature flag. Empty (current): the uid is a random device token and requests are unsigned.
- With a key (and Anonymous sign-in enabled in Firebase): anonymous sign-in through Identity Toolkit, token
  refresh, `auth=<ID token>` on every request, and the uid is Firebase's.
- Rejoin: `join()` finds a seat with this uid. A started game refuses any other device.

### Moves
- `Online.act()` applies locally, adds `by`, and queues a PUT to `acts/a%06d`.
- **`valid_sender`:** every device skips a logged action unless `by` is the uid of the seat whose turn it is. On a
  bot turn, and for `botify`, any seated human's uid is accepted. Skipped actions still use their slot. Rooms
  with `cfg.v` below 2 accept unsigned actions.
- **Create-only writes:** header `if-match: null_etag`. On 412 (or 401/403/409) the queue is dropped and
  `resync()` rebuilds the game from the room and replays the log. Other failures retry after 1.5 s.
- `firebase.gd` retries network errors and 5xx 3 times. If all 3 fail on a create-only write, it tries a plain
  shallow read of the same path: only if that works (network fine, so the browser blocks the header) does it
  switch to plain writes for the rest of the session; if the network is down it just reports the failure.
- With sign-in on (`Auth.API_KEY` set), main.gd signs in before creating or joining a room and gives `Online`
  the Firebase uid (`_signed_in()`); the live CI test still writes without sign-in, so it must be updated when
  the rules are published.

### Polling (`Online.interval()`)

| Situation | Seconds |
|---|---|
| A rival is playing | 1.2 |
| A rival is playing, 30 s with no action | 3 |
| My turn (nothing waiting to send) | 6 |
| Lobby | 2.5 |
| App in the background | 15 |
| Game over | stops |

### Heartbeat, bot runner, idle seats
- During a game each device writes `seen/<uid>` and reads all of `seen` every 15 s.
- `bot_runner()`: the host, unless its heartbeat is over 45 s behind the newest one; then the first human seat
  (seat order) that is still fresh.
- Idle seat: after 90 s without an action, the bot runner gets a button that sends `botify`.

### Room deletion
- The bot runner deletes the room 20 s after the game ends, or on leaving a finished game.
- `create()` records the room in `my_rooms.cfg` and calls `cleanup_old_rooms()`, which deletes this device's
  rooms older than 6 h and removes them from the file.

### Database rules (`docs/tech/firebase-rules.json`)
Not to be published yet. The rules require sign-in: join only as yourself, actions only with your own `by` and
never overwritten, host-only start and room settings, own `seen` only, delete by the host or anyone once a room
is 6 h old.

Order:
1. Enable Anonymous sign-in in Firebase and set `Auth.API_KEY`.
2. Test on `/dev/`, then promote that build to `stable`.
3. Only then publish the rules. Older builds send no token and would be locked out.

Before step 3, also check:
- `Online.uid` is copied from `auth.uid` before the first sign-in finishes, so a device's first session would not
  match `auth.uid`.
- `tests/test_firebase_live.gd` (run in CI) uses no sign-in and would be refused.
- The rules check seat and sender identity, not whose turn it is; `valid_sender` does that on each device.
- A stand-in bot runner cannot delete a room under 6 h old.

Server-side validation (Cloud Functions) is still needed before money or rankings.

## CI (`.github/workflows/`)

| Job (`tests.yml`) | When | What |
|---|---|---|
| `godot-tests` | every push, PR, or by hand | i18n check, docs-version check, headless Godot 4.8 tests; fails on any failure or SCRIPT ERROR; results as annotations |
| `screenshots` | `main` only | Renders key screens (720x1280) and force-pushes them to branch `ci-shots` |
| `web` | `main` only, after tests | Exports `stable` to the site root and `main` to `/dev/`, deploys one GitHub Pages site |

- **i18n check:** runs `tools/extract_strings.py`; fails if `godot/i18n/source_en.json` changes.
- **Docs-version check:** the first line of `docs/design/GDD.md` and the text of `docs/RELEASES.md` must contain
  `v<config/version>`.
- Other workflows: `fonts.yml` (Chinese font subset), `balance.yml` (balance study).

## Translation review
- `python3 tools/make_review_sheets.py` writes `docs/i18n-review/<code>.csv` for native speakers.
- `python3 tools/import_review.py <code>` (`--dry-run` to preview) writes their fixes into
  `godot/i18n/<code>.json`, skipping fixes with wrong placeholders or edge spaces. Details: `TRANSLATIONS.md`.

## Links
- Players: https://eddie-oliveira.github.io/dicedoku/ (branch `stable`)
- Testing: https://eddie-oliveira.github.io/dicedoku/dev/ (branch `main`)

## Promote main to stable
Only after Eddie has playtested `/dev/` and CI on `main` is green: fast-forward `stable` to `main`
(`git push origin main:stable`, which fails if it is not a fast-forward). Then the next run on `main` (or a manual
run of the workflow) redeploys the site with the new stable at the root. Only runs on `main` may deploy Pages.
Add a CHANGELOG entry and a line in `docs/RELEASES.md`.
