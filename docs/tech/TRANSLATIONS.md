# Translations

Languages: English (source), Português (Brasil) `pt_BR`, Español `es`, Français `fr`, Italiano `it`, 简体中文 `zh_CN`.

- Code: `godot/core/lang.gd`. Source strings are the English text; `Lang.t("Roll")` looks it up, `Lang.f("{0} cleared the dungeon!", [name])` formats with `{0}`, `{1}`... (translations may reorder them). `lbl()`, `btn()`, `toast()` and floating texts translate automatically. Ambiguous keys live in `Lang.KEYED` (e.g. `HERO_TITLE`).
- Tables: `godot/i18n/<code>.json` map every English source string to its translation (273 strings in v0.13). Missing entries fall back to English. Files are UTF-8, `ensure_ascii=False`, 1-space indent, keys sorted, trailing newline.
- The player picks the language on the home screen or in Settings (saved in `user://settings.cfg`); first launch follows the device locale.

## Adding or changing text
1. Write the English text in the code (inside `Lang.t` / `Lang.f`, or `lbl`/`btn`/`toast`).
2. Run `python3 tools/extract_strings.py` and commit `godot/i18n/source_en.json` (CI fails if it is out of date).
3. Add the new strings to every `godot/i18n/<code>.json` (keep `{n}` placeholders and leading/trailing spaces). `tests/test_i18n.gd` checks completeness and placeholders.
4. When `zh_CN.json` changes, the `fonts` workflow rebuilds `godot/assets/fonts/NotoSansSC-subset.ttf` (Noto Sans SC, SIL Open Font License, see `OFL-NotoSansSC.txt`) with only the characters used, and commits it. Then run the `tests` workflow by hand (bot commits don't trigger it).

## Terminology (reuse these words)
| English | pt_BR | es | fr | it | zh_CN |
|---|---|---|---|---|---|
| tile | casa | casilla | case | casella | 格子 |
| board (v0.13) | tabuleiro | tablero | grille | griglia | 棋盘 / 盘 (count) |
| turn / mistakes / gold | turno / erros / ouro | turno / errores / oro | tour / erreurs / or | turno / errori / oro | 回合 / 失误 / 金币 |
| hold / held | segurar | retener | garder | tenere | 保留 |
| Mirror / Safe / Golden / Loaded | Espelhado / Seguro / Dourado / Viciado | Espejo / Seguro / Dorado / Cargado | miroir / sûr / doré / pipé | specchio / sicuro / d'oro / truccato | 镜像 / 安全 / 黄金 / 灌铅 |
| Hex / Blight / Shackle / Ward | Feitiço / Praga / Grilhão / Amuleto | Maleficio / Plaga / Grillete / Amuleto | Maléfice / Fléau / Entrave / Talisman | Maleficio / Piaga / Catene / Amuleto | 妖咒 / 枯萎 / 枷锁 / 护符 |
| Whetstone / quill | Pedra de afiar / pena | Piedra de afilar / pluma | Pierre à aiguiser / plume | Pietra per affilare / piuma | 磨刀石 / 羽笔 |
| Blitz | Relâmpago | Relámpago | Éclair | Lampo | 闪电战 |
| Tip: (shop tips) | Dica: | Consejo: | Astuce : | Consiglio: | 小贴士： (提示 already means "hint") |

## v0.13 strings (2026-12-22)
38 new strings, translated in all five languages: Settings screen (Settings, Music, Sound effects, Text size with Normal / Large / Extra large, Reduce motion, music credit), Blitz 4x4 (3 boards) and "Board {0}/{1}!", Continue game, Rematch (next player starts), shared victory and the tie rule, the first-run tutorial offer (New here? / Show me / I know how to play), 13 shop tips ("Tip: ..."), the die captions " held" / " picked", the 4x4 dice names (Mirror / Safe / Golden / Loaded d4) and "  -  out after 3 mistakes" on the results screen. Old keys "Blitz 4x4", "Could not rejoin", "Sound: on/off" are no longer in the source; they remain in the tables (harmless, unused).

## Native review
Translations are machine quality (translation agent, 2026-10-30 and 2026-12-22). Review sheets for native speakers live in `docs/i18n-review/` (see its README, written for non-technical reviewers):
- `<code>.csv`: one row per source string; columns `id, english, translation, where_used, reviewer_ok, reviewer_fix, notes`; UTF-8 with BOM so Excel and Google Sheets open it correctly. `notes` flags uncertain choices and texts that may be long for a button.
- Regenerate after adding strings: `python3 tools/make_review_sheets.py` (it refuses to overwrite a sheet that already has reviewer input unless `--force`).
- Import a returned sheet: put it back as `docs/i18n-review/<code>.csv`, then `python3 tools/import_review.py <code>` (`--dry-run` to preview). Every non-empty `reviewer_fix` is written into `godot/i18n/<code>.json`; fixes whose `{n}` placeholders or leading/trailing spaces differ from the English, or whose English is no longer in the game, are skipped and listed (exit code 1). Then run the tests and, for zh_CN, let the `fonts` workflow rebuild the font.
- Points to check first: hero title word order, articles in "{0} the {1}", curse names, short button labels (fr "Réinitialiser", the Rematch button in fr/es/it), the Loaded-die word, " held" captions, the word for "board", and zh_CN overall. pt_BR can be reviewed by Eddie.
