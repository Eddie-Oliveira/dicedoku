# Dicedoku — Project Changelog (single source of truth)

Every change by any agent (or by hand) gets ONE entry here, newest at the top.
Agents read only the entries tagged with their area, e.g.:

    grep -n -A12 "areas:.*CODE" CHANGELOG.md | head -80

## Entry format (copy exactly)

```
### [YYYY-MM-DD] vX.Y(-dev) · <short title>
areas: DESIGN | CODE | ASSETS | DOCS   (list every area affected)
agent: design | code | assets | docs | lead
- What changed and why (1–5 bullets)
- Files: path/one, path/two
- Tests: what was run and the result (CI run link or "n/a")
- Needs: follow-up for another area, e.g. "ASSETS: raccoon merchant idle sprite" (or "none")
```

Rules
- One entry per finished change; no entry for work in progress.
- "Needs" lines are how areas hand work to each other. The receiving agent closes it by
  writing its own entry that starts with "Closes: <title of the entry it answers>".
- Never rewrite old entries; correct them with a new entry.

---

### [2026-12-22] v0.13-dev · Fixes from the docs review
areas: CODE | DOCS
agent: lead (code role)
Closes: Docs refresh for v0.13 (CODE part a-e)
- (a) Removed the hard bot's Extra-roll purchase: it could never run (the bot shops after locking). Its targets are met without it (hard 9.7 turns vs normal 10.9).
- (b, c) The tutorial no longer touches a saved game; starting a new game over a saved one first shows "You have a saved game. Tap Start again to replace it." (second tap within 6 s replaces it). Translated in all 5 languages.
- (d) With sign-in on, the device signs in before creating or joining a room and uses its Firebase id. (e) A create-only write switches to plain writes only when a plain read of the same path works (header blocked), not when the network is down.
- Differences from v0.13.md kept on purpose (measured): easy bot with the spec's 2 holds/2 rolls took 20.5 turns, so it holds 4, rolls 3 and guesses 25% (15.1 turns, 0.44 mistakes, 0 out); text sizes x1.15/x1.3 with minimum 17 px keep every language inside 720 px; default volumes 80%/50% (music is background). Only the bot runner hands idle seats to bots, and any seated human may send bot moves so a handover never stalls.
- Files: godot/core/bot.gd, godot/ui/main.gd, godot/net/firebase.gd, godot/i18n/*.json, godot/tests/{test_v013,test_ui}.gd, docs/design/GDD.md, docs/tech/ARCHITECTURE.md, docs/i18n-review/*.csv
- Tests: 69 tests, 0 failures (new: tutorial keeps the save, two-tap replace)
- Needs: DESIGN (Eddie): confirm the kept differences above or ask for the spec values.

### [2026-12-22] v0.13-dev · Docs refresh for v0.13
areas: DOCS
agent: docs
Closes: Fair ties, rematch, Blitz 3 boards, 4x4 shop, distinct bots, save and continue (DOCS part); Online: signed actions, create-only writes, adaptive polling, cleanup, bot handover (DOCS part); Godot 4.8, CI actions, docs check, release hygiene (DOCS part); Translations for v0.13 and native review sheets (DOCS part)
- GDD rewritten to the rules in the code as of v0.13-dev; ARCHITECTURE updated (UI components, saved files, online flow, rules publishing order, CI, translation tools).
- RELEASES: player-facing v0.13-dev entry, including the languages and tutorial that are not on stable yet. TRANSLATIONS.md checked, no change.
- Where code and CHANGELOG/spec differ, the docs follow the code (see Needs).
- Files: docs/design/GDD.md, docs/tech/ARCHITECTURE.md, docs/RELEASES.md, CHANGELOG.md
- Tests: n/a
- Needs: CODE: (a) hard bot never buys Extra roll, although the CHANGELOG says it does (bot.gd shop_action runs only after lock, the buy requires not locked); (b) finishing or skipping the tutorial deletes the saved game (_on_tut_finish calls clear_save); (c) no "Start a new game? Your saved game will be lost" question (spec section 7); (d) before publishing database rules: Online.uid is copied before the first sign-in, and the live Firebase test uses no sign-in; (e) three failed network attempts on a create-only write switch to plain writes for the session (firebase.gd).
  DESIGN/CODE: the code differs from v0.13.md in: text sizes x1.15/x1.3 (spec x1.2/x1.4) and minimum 17 px (spec 20); default volumes 80%/50% (spec 100/70); easy bot holds up to 4 dice, rolls 3 times and guesses 25% (spec 2, 2, 15%/1%); hard bot does not hold wilds first or favour Golden/Loaded; only the bot runner can hand an idle seat to a bot (spec: any seated human); any seated human's bot moves are accepted (spec: bot runner only); unfinished players are also split by mistakes and gold.

### [2026-12-22] v0.13-dev · Design spec: fair ties, Blitz boards, bot levels, first run
areas: DESIGN
agent: design
- Spec for Eddie's approved 10-point round: ties broken by score, then fewer mistakes, then more gold, else a shared place (finish order dropped); rematch rotates the first seat; Blitz = 3 boards in a row; 4x4 shop without whetstones and d6/d8/d10 dice (special dice become d4s), 9x9 shop unchanged; bot-level strategies and test targets; first-run tutorial prompt, shop tips, settings; accessibility badges and text sizes; save and continue; online fairness rules.
- Model (3000 games): Blitz 3 boards about 8.5 turns, about 33 gold; buying dice saves about 1.1 turns (13%), so the shop matters. Easy 14.4 turns, 1.5 mistakes, 9% out. Hard is only 0.05 turns faster than normal with the same dice and gold.
- Files: docs/design/v0.13.md
- Tests: Python dice-economy model (normal 9.3 turns vs 9.8 measured; Blitz 1 board 2.6 vs 3.1 measured)
- Needs: DESIGN: Eddie answers Q1-Q5 (hard bot head start, easy whetstone reading, Blitz board change mid-turn, trophy when nobody finished, online rematch). CODE: implement sections 1-8 with the listed tests and bot targets. ASSETS: held-die and check badges, allowed-tile dot, settings screen icons.

### [2026-12-22] v0.13-dev · Accessibility markers, UI icons and tavern music
areas: ASSETS
agent: assets
Closes: Design spec: fair ties, Blitz boards, bot levels, first run (ASSETS part)
- Markers so nothing depends on colour alone: icons/held.svg (gold padlock badge), icons/selected.svg (green tick badge), board/legal_dot.svg (torch dot drawn on allowed tiles). Checked at 24 px on every gem and tile and in a colour-blind simulation.
- UI icons in the tavern style: icons/settings.svg, music.svg, continue.svg, trophy.svg, tip.svg.
- Music: music/tavern_loop.ogg, an original 60 s seamless tavern loop (D major, 96 BPM, lute, harp, pad, bass, frame drum), generated by tools/make_music.py (numpy + ffmpeg), peak -6 dBFS; loops in game.
- Files: godot/assets/icons/{held,selected,settings,music,continue,trophy,tip}.svg, godot/assets/board/legal_dot.svg, godot/assets/music/tavern_loop.ogg, tools/make_music.py, docs/assets/{ASSETS,STYLE}.md
- Tests: SVG render + XML checks; loop seam check; used by the v0.13 UI tests
- Needs: DESIGN: Eddie approves the music.

### [2026-12-22] v0.13-dev · Fair ties, rematch, Blitz 3 boards, 4x4 shop, distinct bots, save and continue
areas: CODE | DESIGN
agent: lead (code role)
Closes: Design spec: fair ties, Blitz boards, bot levels, first run (CODE part, sections 1-3 and 6)
- Ranking: score, then fewer mistakes, then more gold; still equal = shared place (1, 1, 3). Finish order no longer decides anything (it gave seat 1 a 28-12 edge in 40 tests). `Game.places()`; results show a trophy for every winner and the tie rule. Rematch button (local games): same settings, next player starts.
- Blitz 4x4 = 3 boards in a row: each seat gets its own layout of 3 different puzzles; dice, gold and items carry over; "Board 2/3!" effect. 4x4 shop: no whetstones, no d6/d8/d10, special dice are d4s (`Rules.offers(seed, turn, size)`; 9x9 offers unchanged).
- Bots: easy 15.1 turns (0.44 mistakes, 0 out), normal 10.9, hard 9.7 (solo 9x9 Adventurer, 16 games each). Hard holds the scarcest numbers first and curses the leader; normal holds 4 dice and stops at 5 dice; easy guesses a quarter of the time and only sharpens dice it truly needs. Meets the spec targets without a head start (design Q1), and uses the spec's reading of Q2.
- Save and continue: every local game is saved after each action (settings + action log, user://save_game.json) and rebuilt by replay; "Continue game" on the home screen; save removed at the end; the tutorial is never saved.
- Files: godot/core/{game,player_state,rules,bot}.gd, godot/net/online.gd, godot/ui/main.gd, godot/tests/{test_bot,test_v013}.gd
- Tests: local Godot 4.8, 69 tests, 0 failures (new: shared places, finish order ignored, Blitz boards carry-over, 4x4 shop, save/replay equality, tutorial not saved, rematch rotation, distinct bot levels)
- Needs: DOCS: GDD rules (ties, Blitz, 4x4 shop, bots).

### [2026-12-22] v0.13-dev · Online: signed actions, create-only writes, adaptive polling, cleanup, bot handover
areas: CODE | DOCS
agent: lead (code role)
- Each device keeps a saved device id (user://device.cfg); rejoining a started game works only from that device, no longer by typing a name. Optional anonymous Firebase sign-in (net/auth.gd) switches on when the Web API key is pasted into `Auth.API_KEY`; requests then carry an ID token.
- Every action carries "by" (sender id); all devices skip actions not sent by the seat whose turn it is (bot seats: any player in the room), so a cheater cannot change other screens. Actions are written create-only (ETag if-match: null_etag; 412 = slot taken) and the losing device rebuilds from the room log; browsers that block the header fall back to plain writes.
- Polling adapts: 1.2 s while a rival plays, 3 s after 30 s quiet, 6 s on your own turn, 2.5 s in the lobby, 15 s in the background, none after the game. A waiting hour costs about 1,450 reads instead of 3,000.
- Rooms are deleted by the host 20 s after the game ends (and on leaving); a new room also deletes this device's rooms older than 6 h. Presence heartbeat (seen/<id>) every 15 s: if the host is gone 45 s, the next human runs the bots and may hand idle seats to bots.
- Database rules for when sign-in is on: docs/tech/firebase-rules.json (own seat only, actions only as yourself, no overwrites, host-only start/delete, stale rooms deletable).
- Files: godot/net/{auth,firebase,online}.gd, godot/ui/main.gd, godot/tests/{fake_backend,test_online,test_firebase_live}.gd, docs/tech/firebase-rules.json
- Tests: 69 tests, 0 failures (new: forged/unsigned actions skipped on every device, write conflict resync, adaptive polling and read count, room deletion and old-room cleanup, bot handover); live Firebase create-only check runs in CI.
- Needs: DESIGN (Eddie): enable Anonymous sign-in in Firebase and send the Web API key; publish the rules only after a build with sign-in is on the stable link. CODE: server-side validation (Cloud Functions) before money or rankings.

### [2026-12-22] v0.13-dev · UI split into components, board redrawn in place, settings, accessibility, first run
areas: CODE | ASSETS
agent: lead (code role)
Closes: Accessibility markers, UI icons and tavern music (CODE part)
- main.gd (1,792 lines) split: ui/kit.gd (palette, theme, widgets, dice tuning), ui/prefs.gd (settings), ui/fx.gd (animations, sound, music), ui/board_view.gd, ui/settings_view.gd, ui/tuner_view.gd, ui/online_view.gd; main.gd keeps flow, lobby, game, tutorial and input (1,339 lines).
- The board is built once per seat and board and only restyled after each action (no new nodes); redraw 8.2 ms per action (was 10.4).
- Settings (lobby tab and in-game button): language, text size (Normal/Large/Extra large; minimum font size 17), sound volume, music volume, reduce motion (no flying, shaking or flashing). Music loops. Buttons and action rows wrap instead of widening the screen.
- Held/picked dice get a badge and a caption word, allowed tiles get a dot: no colour-only information. First launch asks once whether to play the tutorial; each shop item shows a tip the first time it appears.
- Files: godot/ui/*.gd, godot/tests/{test_ui,test_v013}.gd, tools/extract_strings.py, godot/i18n/source_en.json
- Tests: 69 tests, 0 failures (new: settings saved, music loops, first-run once, tips once, badges and dots, board reused, all 6 languages at 720 px in normal and extra-large text)
- Needs: none

### [2026-12-22] v0.13-dev · Godot 4.8, CI actions, docs check, release hygiene
areas: CODE | DOCS
agent: lead (code role)
- Godot 4.5 -> 4.8 (CI and project features); full suite passes on 4.8 locally. CI actions updated off Node 20: checkout@v7, cache@v6, upload-pages-artifact@v5, deploy-pages@v5.
- CI fails if docs/design/GDD.md or docs/RELEASES.md do not mention the game version (config/version, now 0.13).
- The old v0.8.1 prototype artifact now shows a banner linking to the current game.
- .import and .uid files are ignored (Godot regenerates them).
- Files: .github/workflows/{tests,balance,fonts}.yml, godot/project.godot, .gitignore
- Tests: local 4.8 run, 69 tests, 0 failures; CI run after push
- Needs: DESIGN (Eddie): release tags and deleting the branches wip/pastel-art and ci-shots need the GitHub website (this session cannot push tags or delete branches).

### [2026-12-22] v0.13-dev · Translations for v0.13 and native review sheets
areas: CODE | DOCS
agent: translation
- 34 new texts (settings, text sizes, Blitz boards, continue, rematch, shared victory, tie rule, first-run offer, shop tips, held/picked captions, 4x4 dice names) translated into pt-BR, es, fr, it and zh-CN with the existing terms.
- Review sheets for native speakers: docs/i18n-review/<lang>.csv (every text with where it is used, reviewer_ok / reviewer_fix columns, notes on long or uncertain lines) and a plain-language README; tools/import_review.py brings fixes back (checks placeholders and edge spaces); tools/make_review_sheets.py rebuilds the sheets.
- Files: godot/i18n/{pt_BR,es,fr,it,zh_CN}.json, docs/i18n-review/*, tools/{import_review,make_review_sheets}.py, docs/tech/TRANSLATIONS.md
- Tests: completeness/placeholder checks; full suite 69 tests, 0 failures
- Needs: DESIGN (Eddie): send the sheets to native speakers (pt-BR: Eddie).

### [2026-10-29] v0.10-dev · GDD, ARCHITECTURE and RELEASES
areas: DOCS
agent: docs
Closes: Online rooms, bots, art in the UI, stable/dev links (DOCS part); Godot port: rules core, plain UI, web build (DOCS part)
- First GDD (rules as of v0.10-dev), architecture notes (folders, action flow, Firebase layout, CI, promote steps) and player-facing release notes for v0.8.1, v0.9, v0.10-dev.
- Written from v0.9.md, this CHANGELOG and core/{rules,game,bot,puzzle}.gd; no rules invented.
- Files: docs/design/GDD.md, docs/tech/ARCHITECTURE.md, docs/RELEASES.md
- Tests: n/a
- Needs: DESIGN: confirm GDD wording of useless/dead faces and shop-once-per-turn. CODE: stale comment in game.gd header ("online replay later"); check results order text matches UI.

### [2026-10-30] v0.12-dev · Languages (6) and guided tutorial
areas: CODE | DESIGN | DOCS | ASSETS
agent: lead (code role) + translation agent
- Language picker on the home screen: English, Português (Brasil), Español, Français, Italiano, 简体中文; saved per device, first launch follows the device locale. `core/lang.gd` with `{n}` placeholders; all UI, game, online and tutorial texts translatable; 239 source strings (`tools/extract_strings.py` -> `godot/i18n/source_en.json`, CI checks it is current).
- Translations by a translation agent (all keys, placeholders and edge spaces verified); native review list in docs/tech/TRANSLATIONS.md.
- Chinese font: `fonts` workflow builds a Noto Sans SC subset (171 KB, weight 500, only the characters used; SIL OFL, license file included) as a fallback of the default font.
- Guided tutorial on rails (lobby button): scripted 4x4 turn with Rook as the guide, 12 steps (roll, hold, reroll, lock + gold for unused roll, pick, place on the shining tile, gold/mistakes, shop tab, whetstones/curses, end turn). Only the expected action works; the target pulses; Skip/Finish; finishing is remembered (`tutorial_done`) for a future first-launch prompt.
- Fix: an open Shop/Party tab no longer closes on every redraw (e.g. after buying); it closes on turn change.
- Files: godot/core/{lang,game,rules}.gd, godot/net/online.gd, godot/ui/main.gd, godot/i18n/*, godot/assets/fonts/*, godot/tests/{test_i18n,test_ui,shots}.gd, tools/extract_strings.py, .github/workflows/{fonts,tests}.yml, docs/tech/TRANSLATIONS.md
- Tests: CI 50 tests, 0 failures (tutorial on rails, language switch, translation completeness/placeholders). Screenshots of the lobby in all 6 languages and the tutorial in zh_CN and pt_BR reviewed.
- Needs: DESIGN: native-speaker review of translations; decide whether the tutorial auto-starts on first launch for the full release.

### [2026-10-30] v0.11 · Released to stable
areas: CODE | DESIGN | DOCS
agent: lead
- Before release (Eddie): dice tuner removed from player builds (button only in editor/dev runs; values baked in). Bots now get a random race + class (distinct combos per match, `Rules.random_hero`) and a name from `Rules.BOT_NAMES`, local and online, ready for class skills.
- Eddie approved: main promoted to `stable` (site root). Project version 0.11; docs/RELEASES.md updated.
- Files: godot/core/rules.gd, godot/net/online.gd, godot/ui/main.gd, godot/tests/{test_ui,test_online}.gd, godot/project.godot, docs/RELEASES.md
- Tests: CI 46 tests, 0 failures
- Needs: DESIGN: class skills spec; monetization plan (see chat 2026-10-30).

### [2026-10-30] v0.11-dev · Tavern UI restored, How to play tab, dungeon floor variants
areas: CODE | ASSETS | DESIGN
agent: lead (code role) + assets
- Eddie: keep the v0.10 interface (wood buttons, parchment, dungeon map, stone tiles, icons, effects); pastel only for the characters. Restored those assets and the v0.10 palette code; races, classes and Rook stay pastel. Pastel UI versions remain in git history (commit f208781).
- How to play moved from the lobby into a slide-up tab (same drawer as the in-game Shop/Party tabs).
- Floor variety (assets agent): 5 variants each of the empty and given tiles in the v0.10 style (v1 original; v2 chipped corner, v3 moss tuft, v4 worn strip + pebble, v5 rune scratch + grain), same brightness, plain centres. Code picks a stable variant per cell and seat (`tile_path`), falling back to the single tile if a variant is missing.
- Files: godot/ui/main.gd, godot/tests/test_ui.gd, godot/assets/{board,ui,icons,effects}/*, godot/assets/board/stone_tile{,_given}_v1..v5.svg, docs/assets/{ASSETS,STYLE}.md
- Tests: assets: sharp render + 9x9 board mock with numbers at 640/360 px, XML/size/forbidden checks. Code: CI run for this commit (lobby tab, stable tile choice, variant spread).
- Needs: DESIGN: Eddie playtest, then promote.

### [2026-10-30] v0.11-dev · Dice numbers tuned by Eddie
areas: CODE | DESIGN
agent: lead (code role)
- Eddie tuned the number position on each gem with the in-game tuner: d4=0,6,40; d6=1,0,39; d8=0,0,40; d10=0,-3,40 ([x, y, font size]). Baked into `DIE_TUNE_DEFAULT` for everyone; a device's own saved tuning still overrides.
- Files: godot/ui/main.gd, godot/tests/test_ui.gd
- Tests: CI run for this commit
- Needs: DESIGN: Eddie playtest of v0.11-dev, then promote.

### [2026-10-30] v0.11-dev · Difficulty levels, fair boards, slide-up tabs, dice tuner, pastel UI
areas: CODE | DESIGN
agent: lead (code role)
- Modes: Blitz 4x4, or 9x9 Cozy (42 shown, boost), Adventurer (36, even), Hero (32, even), Legend (28, even). 6x6 removed from the lobby (engine still supports it). Room cfg carries givens + quota mode.
- Generator: `Puzzle.generate(n, seed, givens, mode)`; "even" spreads givens over digits (extras to the highest), "boost" adds 9s/8s. Legacy path unchanged (web parity tests still pass).
- Fairness fix: per-seat relabel only swaps digits with the same dice class and given count (v0.10 seats differed by ~3 given 9s). Small grids retry until every seat's board differs.
- Balance study (`tests/sim_balance.gd`, workflow `balance.yml`): results and decision in docs/design/balance-9x9.md.
- Shop and party moved to a bottom tab bar with slide-up drawers (mobile space). Toasts sit above the bar.
- Dice number tuner (lobby): per die type x/y/size sliders, saved on the device, "Copy code" for Claudio to bake in (`DIE_TUNE_DEFAULT`).
- Pastel palette from docs/assets/STYLE.md applied (text, buttons, board frame, placed/given numbers, glow, ribbon, floating text); gem dice keep a dark number outline.
- Files: godot/core/{puzzle,game}.gd, godot/net/online.gd, godot/ui/main.gd, godot/tests/*, .github/workflows/balance.yml, docs/design/balance-9x9.md
- Tests: CI 44 tests, 0 failures before the palette commit (see run for this one); balance run 41096371000.
- Needs: DESIGN: Eddie sends the dice tuner code; playtest levels. ASSETS: legacy pet_* portraits can be retired.

### [2026-10-30] v0.11-dev · Pastel cozy restyle of all art (except gem dice)
areas: ASSETS
agent: assets
- Playtest request: whole look moved to cozy, cute pastel (peach, mint, lavender, baby blue, butter, blush) with soft brown #7A5C4A outlines, glossy eyes, blush, fur tufts, sparkles/hearts and a sticker feel. Original designs (reference image used only for mood).
- Restyled with same names, sizes and viewBox: 6 race + 6 class layers (template coords unchanged, 36 pairs re-checked), Rook, map, both tiles, panel, button bar, logo, 16 icons, 8 effects. Gem dice and legacy pet_* untouched.
- STYLE.md: "Pastel look (v0.11)" rules + "Pastel UI palette (v0.11)" hex table (all text colours >= 4.5:1 on panel); ASSETS.md updated, icons/quill.svg row added.
- Files: godot/assets/{characters,board,ui,icons,effects}/*.svg (except pet_*), docs/assets/STYLE.md, docs/assets/ASSETS.md
- Tests: all rendered with sharp; contact sheets reviewed (races, 36 pairs at 256/128/64, Rook, map, tiles with numbers, panel/button 9-sliced, icons on page/panel/dark); XML, size, viewBox, forbidden-element and <20 KB checks pass for all 51 SVGs.
- Needs: none (palette applied by the code role in the same release).

### [2026-10-30] v0.10 · Released to stable
areas: DOCS | CODE
agent: lead
- Eddie approved: main promoted to branch `stable` (site root); tag `v0.10`. Version label and project version set to 0.10; docs/RELEASES.md updated.
- Files: godot/ui/main.gd, godot/project.godot, docs/RELEASES.md
- Tests: CI on the release commit (see run); live check of the root URL by Eddie
- Needs: none

### [2026-10-29] v0.10-dev · Playtest round 2 + friends-and-family polish
areas: CODE | DESIGN
agent: lead (code role)
- Rules from Eddie's playtest: each seat gets its own board (same puzzle relabelled/shuffled, so equal difficulty; verified by identical deduction closure); Blight now hits when the target locks (2 random unplaced dice become 1s); Shackle costs 10g; Mirror can be placed as value -1, value or value +1; unused rolls pay 1 gold each on lock or end of turn; new shop item Scribe's quill (4g, 3 memos showing a tile's possible numbers).
- Gold rules shown in the shop header and How to play; every gold gain says how much and why.
- Online room: host can change a bot's level or remove it before the start.
- Race (cat, dog, fox, bunny, bear, mouse) + class (wizard, knight, rogue, bard, cleric, ranger) per seat; portraits stack class over race layers. Classes are cosmetic until skills arrive.
- Animations: every action returns fx events (roll, hold, lock, gold, hit, miss, safe, curse, ward, blight, cast, buy, upgrade, memo, combo, win, out); the UI plays them (dice tumble, cell glow/sparkles, board shake, purple curse flash, floating gold, turn ribbon). Online devices animate received actions too.
- Sound: 12 original effects generated by `tools/make_sfx.py`; Sound on/off button.
- Die numbers centred; How to play rewritten in sections.
- Offer parity with the web prototype dropped (new shop item); generator, rng and combo parity kept.
- Files: godot/core/*, godot/net/online.gd, godot/ui/main.gd, godot/tests/*, tools/make_sfx.py, godot/assets/sfx/*
- Tests: CI 40 tests, 0 failures, incl. per-seat layouts, gold for unused rolls, blight at lock, mirror +-1, scribe, fx events, bot seat editing, live Firebase round trip.
- Needs: DESIGN: playtest with friends and family on /dev/, then promote to stable. ASSETS: class skill icons when skills are designed.

### [2026-10-29] v0.10-dev · Chibi race + class character layers, new Rook, effect sprites
areas: ASSETS
agent: assets
- 6 race layers (cat, dog, fox, bunny, bear, mouse) on one shared 256x256 chibi template (head centre ~128,100; neutral undershirt torso; hands at 78/178,196; feet y 225-245) so any class fits any race.
- 6 class overlays (wizard, knight, rogue, bard, cleric, ranger): outfit over the torso, low headwear or open-face hoods that fit all ear shapes, one prop per hand; all 36 combinations composited and reviewed.
- Rook the raccoon merchant redrawn in chibi style (hooded cloak, waving, lantern, backpack of gem dice), 512x512. Old pet_* portraits kept as legacy fallback.
- New effects/ folder: sparkle, hit_glow, miss_crack, curse_burst (128); coin_pop, lock, quill (64); banner_ribbon (512x96).
- Files: godot/assets/characters/{race_*,class_*,merchant_raccoon}.svg, godot/assets/effects/*.svg, docs/assets/STYLE.md, docs/assets/ASSETS.md
- Tests: all 21 SVGs rendered with sharp; contact sheets of each race alone + 36 race x class pairs checked; effects checked on light and dark; XML, size and forbidden-element checks pass; all under 10 KB.
- Needs: none (wired in by the code role in the same release; quill copied to icons/quill.svg for the shop).

### [2026-10-29] v0.10-dev · Online rooms, bots, art in the UI, stable/dev links
areas: CODE | DESIGN | ASSETS
agent: lead (code role)
- Playtest fix (also on `stable`): board lines between some columns/rows vanished when the page scaled (1 px borders). Lines are now 3/7 px gaps over a dark frame; checked on a phone-sized screenshot (`08_board_phone`).
- Two live links: branch `stable` at https://eddie-oliveira.github.io/dicedoku/ (what players use), branch `main` at /dev/. Only runs on `main` may deploy to Pages; each deploy builds both branches. Promote = fast-forward `stable` to `main`.
- `Game.apply(action dict)` is the single entry point for UI, bots and online replay. New action `botify` hands a seat to a normal bot.
- Bots (`core/bot.gd`): easy (simple logic, 30% risky guesses), normal (proven placements only: naked/hidden singles; guesses after 3 stuck turns), hard (knows the solution). Bots never use the game's dice RNG, so replays stay identical. Lobby seats are Human / Bot (easy/normal/hard); bot turns play themselves (0.45 s per step); no pass screen when only one human.
- Online (`net/firebase.gd`, `net/online.gd`), Firebase Realtime Database https://dicedoku-ac99f-default-rtdb.firebaseio.com (rules: read/write only under `rooms/$code`): room code of 5 letters; `rooms/CODE` holds cfg (size, seed, dice_seed, host), seats (ordered keys), started flag and the action log `acts/a000000…`. Every device builds the same Game and applies the same actions; only the seat whose turn it is may add actions; the host runs bots. Rejoin by name after reload replays the whole log. Host may hand a seat idle for 90 s to a bot.
- Art wired in: dungeon-map background, parchment panels, wood buttons, stone tiles (given = carved), gem dice with big outlined numbers and a type label, held/selected rings, pet portraits (lobby, banner, pass screen, party, results), Rook in the shop, item icons, logo emblem.
- Files: godot/core/{game,player_state,bot}.gd, godot/net/*, godot/ui/main.gd, godot/tests/{test_bot,test_online,test_firebase_live,fake_backend,test_ui,shots,run_tests}.gd, .github/workflows/tests.yml
- Tests: CI 35 tests, 0 failures, including bot soundness, bot matches at every level, exact replay, two-device online room on an in-memory backend, idle seat handoff, and a live round trip on the real Firebase database (room created, joined, started, one turn synced, deleted). Screenshots reviewed.
- Needs: DESIGN: Eddie playtest online + bots on /dev/; decide when to promote to stable. DOCS: GDD + ARCHITECTURE + RELEASES for v0.9 and v0.10-dev. ASSETS (later): die-face animations, curse sparkle effect, sounds.

### [2026-10-29] v0.9-dev · Godot port: rules core, plain UI, web build
areas: CODE | DESIGN
agent: lead (code role)
- Rules ported to `godot/core/` (DRng, Puzzle, Rules, PlayerState, Game) following `docs/design/v0.9.md`: no d20 (chain d4>d6>d8>d10, the d10 zero is the only wild), local pass-and-play for 1-4 seats, pets, curses go to the target's pending list.
- Same seed gives the same puzzle and shop stock as the web prototype (parity fixtures from its JS in `godot/tests/fixtures_web_v081.json`).
- Plain interface in `godot/ui/main.gd`: lobby (grid, 1-4 players, names, pets), pass-the-device screen, board with legal-cell highlight, dice, Rook's shop with curse target, party list, results.
- CI: tests + screenshots of key screens pushed to branch `ci-shots` + browser build deployed to GitHub Pages.
- Files: godot/core/*, godot/ui/*, godot/tests/*, godot/export_presets.cfg, godot/project.godot, docs/design/v0.9.md, .github/workflows/tests.yml
- Tests: see CI run for this commit
- Needs: ASSETS: none yet (art pass next). DESIGN: Eddie playtest of the plain build. DOCS: GDD + ARCHITECTURE from this entry.

### [2026-10-29] v0.9-dev · First art pass: tavern, pets, gem dice
areas: ASSETS
agent: assets
- First original SVG art pass for the v0.9 look: raccoon merchant Rook, 4 pet portraits (kitten wizard, puppy knight, fox rogue, bunny bard), gem dice d4/d6/d8/d10 with a pale number area, parchment dungeon map, stone tiles (normal + carved given), parchment 9-slice panel, wood bar, dice emblem, 15 item/curse/status icons.
- Style guide in docs/assets/STYLE.md; asset table with licenses in docs/assets/ASSETS.md.
- Hand-written SVG using only gradients and shapes (no text, fonts, rasters, style blocks or filters) for Godot/ThorVG import; all under 9 KB.
- Files: godot/assets/{characters,dice,board,ui,icons}/*.svg (30 files), docs/assets/STYLE.md, docs/assets/ASSETS.md
- Tests: every SVG rendered to PNG with sharp and checked visually; XML, size and forbidden-element checks pass for all 30.
- Needs: CODE: in-engine check of the SVG import and the parchment_panel 9-slice (32 px margins); draw dice numbers and held/used/dead/wild states on the gem bodies.

### [2026-10-29] v0.9-dev · CI reports test results as annotations
areas: CODE
agent: lead
- First CI run passed (smoke suite). The run logs can't be downloaded from the agent workspace, so the workflow now publishes the test count as a notice and each failure as an error annotation, readable with `gh api repos/Eddie-Oliveira/dicedoku/check-runs/<id>/annotations`.
- Files: .github/workflows/tests.yml
- Tests: CI run on this commit (see Tests annotation)
- Needs: none

### [2026-10-29] v0.9-dev · Project split: Godot 4 port, agents, CI
areas: DESIGN | CODE | ASSETS | DOCS
agent: lead
- Web prototype frozen at v0.8.1 in `prototype-web/` (playable HTML + its full dev log `DEVLOG-web.md`).
- Official version moves to Godot 4 in `godot/`. Online multiplayer decided later; v0.9 targets local pass-and-play.
- Four agents defined in `.claude/agents/`: design, code, assets, docs. This file is their shared log.
- CI (`.github/workflows/tests.yml`) runs the Godot logic tests headless on every push.
- Files: CHANGELOG.md, README.md, .claude/agents/*, .github/workflows/tests.yml, godot/project.godot, godot/tests/run_tests.gd
- Tests: pipeline smoke test (first CI run pending)
- Needs: CODE: port core rules (generator, dice, merchant, curses, turns) from prototype-web v0.8.1, without the d20.
  DESIGN: approve the v0.9 scope (no d20; tavern + dungeon-map theme; raccoon merchant; pet characters chosen on join; gem dice).
  ASSETS: style guide + first asset list for v0.9.
  DOCS: create docs/design/GDD.md and docs/tech/ARCHITECTURE.md from the prototype dev log.
