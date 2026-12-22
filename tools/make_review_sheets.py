"""Builds the native-speaker review sheets docs/i18n-review/<lang>.csv (one row per English source string).
Columns: id, english, translation, where_used, reviewer_ok, reviewer_fix, notes. UTF-8 with BOM (Excel / Google Sheets).
A sheet that already has reviewer input is never overwritten unless --force is given.
Run from the repo root: python3 tools/make_review_sheets.py [--force] [lang ...]"""
import csv, json, os, re, sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
G = os.path.join(ROOT, "godot")
OUT = os.path.join(ROOT, "docs", "i18n-review")
LANGS = ["pt_BR", "es", "fr", "it", "zh_CN"]
COLS = ["id", "english", "translation", "where_used", "reviewer_ok", "reviewer_fix", "notes"]
FILES = ["ui/main.gd", "ui/kit.gd", "ui/fx.gd", "ui/settings_view.gd", "ui/tuner_view.gd", "ui/online_view.gd",
         "ui/prefs.gd", "core/game.gd", "core/rules.gd", "net/online.gd"]
KEYED_EN = {"HERO_TITLE": "{0} {1}"}

SCREENS = {"show_lobby": "lobby", "_fill_lobby_tabs": "lobby", "show_results": "results screen", "show_pass": "pass-the-device screen",
           "_shop": "shop", "_on_buy": "shop", "_tut_panel": "tutorial", "tut_allows": "tutorial", "_on_join_online": "lobby",
           "_on_create_online": "lobby", "_fill_drawer": "game screen", "_fill_drawer_body": "game screen"}

# where_used for strings the code search cannot place
MANUAL_WHERE = {
    "Golden d4": "die name (4x4 boards)", "Loaded d4": "die name (4x4 boards)", "Mirror d4": "die name (4x4 boards)",
    "Safe d4": "die name (4x4 boards)", "HERO_TITLE": "hero title: race + class ({0}=race, {1}=class)",
    "Blight": "curse name", "Hex": "curse name (also a shop item)", "Shackle": "curse name (also a shop item)",
    "Hero": "default player name (tutorial)", "Player": "default player name", "easy": "bot level", "normal": "bot level",
    "hard": "bot level", "Curse": "curse name (generic)", "a curse": "game message", "unused rolls": "game message",
    "end of turn": "game message", " held": "die caption (after die name, e.g. 'd6 held')",
    " picked": "die caption (after die name, e.g. 'd6 picked')", " done": "die caption (after die name)",
    " wild": "die caption (after die name)",
}

# Notes for every language
NOTES_ALL = {
    'Music: "Tavern loop", made for Dicedoku.': "Track title kept in English on purpose.",
    "HERO_TITLE": "Word order of race and class: please check it reads naturally.",
    "{0} the {1}": "Name + hero title: check articles / word order.",
    "Rematch (next player starts)": "Button: keep it short.",
    "Continue game": "Button: keep it short.",
    "I know how to play": "Button: keep it short.",
    "Show me": "Button: keep it short.",
}
# Language-specific notes: things the translator was unsure about
NOTES = {
    "pt_BR": {
        "Show me": "'Mostre' chosen for width; 'Me mostre' or 'Mostrar' also possible.",
        "Rematch (next player starts)": "Shortened to 'próximo começa' (without 'jogador') for button width.",
        " held": "Caption after die name ('d6 Espelhado segurado'). Check it sounds natural.",
        "Shared victory! Equal score, mistakes and gold.": "'Vitória dividida' vs 'Vitória compartilhada': which feels better?",
        "Loaded d6": "Loaded die word 'Viciado': check.", " Loaded": "Loaded die word 'Viciado': check.",
        "Loaded d4": "Loaded die word 'Viciado': check.",
        "Tip: a hint shows the right tile for the die you picked.": "'Dica' means both tip and hint, so reworded to 'usar uma dica'.",
    },
    "es": {
        "Continue game": "'Seguir partida' chosen (shorter than 'Continuar partida').",
        " held": "Caption after die name ('d6 Espejo retenido'). Check it sounds natural.",
        "Show me": "'Enséñame' (could also be 'Muéstrame').",
        "Rematch (next player starts)": "May be long for a button.",
    },
    "fr": {
        "Continue game": "'Reprendre' chosen for width (without 'la partie').",
        "Rematch (next player starts)": "May be long for a button.",
        "Board {0}/{1}!": "Board translated as 'grille' (sudoku grid).",
        "Blitz 4x4 (3 boards)": "Board translated as 'grille'.",
        "Reset": "'Réinitialiser' is long for a button (dev tool only).",
        "Reduce motion (no flying, shaking or flashing effects)": "Checkbox label; long but wraps.",
        " held": "Caption after die name ('d6 miroir gardé').",
    },
    "it": {
        "Tip: Shackle stops a rival from holding their best dice.": "Shackle = 'Catene' (plural), so the verb is plural.",
        "Rematch (next player starts)": "May be long for a button.",
        "Reduce motion (no flying, shaking or flashing effects)": "Shortened to 'niente voli, scosse o lampi': check wording.",
        "Board {0}/{1}!": "Board translated as 'griglia'.",
        " held": "Caption after die name ('d6 specchio tenuto').",
    },
    "zh_CN": {
        "Board {0}/{1}!": "Board counted with '盘' (第 2/3 盘): check.",
        "Blitz 4x4 (3 boards)": "Board counted with '盘': check.",
        "Tip: on 9x9 only a d10 can roll 7, 8 or 9. Sharpen your dice early.": "'Sharpen' rendered as 'upgrade with the Whetstone (磨刀石)'.",
        "Ties: fewer mistakes win, then more gold left. Finishing first does not matter.": "Check the tie rule reads clearly.",
        "Shared victory! Equal score, mistakes and gold.": "'共同胜利': check.",
        " held": "Caption after die name ('d6 保留').", " picked": "Caption after die name ('d6 已选').",
        "Loaded d6": "Loaded die '灌铅': check.", "Tip: a hint shows the right tile for the die you picked.": "Tips use 小贴士 because 提示 already means hint.", " Loaded": "Loaded die '灌铅': check.", "Loaded d4": "Loaded die '灌铅': check.",
    },
}

def find_sites(texts):
    out = {}
    for f in FILES:
        t = open(os.path.join(G, f), encoding="utf-8").read()
        for s in texts:
            lit = '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'
            for m in re.finditer(re.escape(lit), t):
                ls = t.rfind("\n", 0, m.start()) + 1
                le = t.find("\n", m.end())
                fn = re.findall(r"^func (\w+)", t[:m.start()], re.M)
                out.setdefault(s, []).append((f, fn[-1] if fn else "", t[ls:le].strip(), t[ls:m.start()]))
    return out


def where(s, sites):
    if s.startswith("Tip:"):
        return "shop tip"
    if s in MANUAL_WHERE:
        return MANUAL_WHERE[s]
    for f, fn, line, before in sites.get(s, []):
        if '"allow":' in line:
            return "tutorial step"
        if line.startswith('["'):
            return "How to play (help text)"
        if f == "core/rules.gd":
            if "PET_NAMES" in line: return "race name"
            if "CLASS_NAMES" in line: return "class name"
            if "CURSES" in line: return "curse name"
            if "GOLD_RULES" in line: return "shop (how to earn gold)"
            if before.endswith('"n": '): return "shop item name"
            if before.endswith('"d": '): return "shop item description"
        if f == "ui/kit.gd" and "KIND_TAGS" in line:
            return "die caption (after die name)"
        if f in ("ui/settings_view.gd", "ui/prefs.gd"):
            return "settings"
        if f == "ui/tuner_view.gd":
            return "dev tool (dice tuner)"
        if f == "net/online.gd":
            return "online error message"
        if f == "ui/main.gd" and '"name":' in line:
            return "lobby (game mode)"
        if "SEAT_TYPES" in line:
            return "lobby (seat type)"
        scr = "online room" if f == "ui/online_view.gd" else SCREENS.get(fn, "game screen")
        if fn == "show_lobby" and s in ("Show me", "I know how to play") or s.startswith("New here?"):
            scr = "lobby, first-run tutorial offer"
        if re.search(r"\b(Kit\.)?btn\($", before) or "btn(Lang." in before:
            return "button (" + scr + ")"
        if "panel(" in before:
            return "panel title (" + scr + ")"
        if "toast(" in before:
            return "pop-up message"
        if "float_text(" in before:
            return "floating text (game)"
        if f == "core/game.gd":
            return "game message"
        if "placeholder_text" in before:
            return "text field hint (" + scr + ")"
        return "label (" + scr + ")"
    return "game message"


def build(lang, src, sites, force):
    path = os.path.join(OUT, lang + ".csv")
    if os.path.exists(path) and not force:
        with open(path, encoding="utf-8-sig", newline="") as fh:
            if any((r.get("reviewer_ok") or "").strip() or (r.get("reviewer_fix") or "").strip() for r in csv.DictReader(fh)):
                print(f"{lang}: sheet has reviewer input, not overwritten (use --force)")
                return
    tb = json.load(open(os.path.join(G, "i18n", lang + ".json"), encoding="utf-8"))
    rows = []
    for i, s in enumerate(src, 1):
        tr = tb.get(s, "")
        w = where(s, sites)
        notes = [n for n in (NOTES_ALL.get(s), NOTES.get(lang, {}).get(s)) if n]
        en = KEYED_EN.get(s, s)
        if tr == "":
            notes.append("MISSING translation")
        elif w.startswith("button") and len(tr) > max(len(en) * 1.3, len(en) + 5) and len(tr) > 14:
            notes.append(f"Possibly long for a button ({len(tr)} chars vs {len(en)} in English).")
        if en.startswith(" ") or en.endswith(" "):
            notes.append("Starts or ends with a space: keep it in any fix.")
        if s != en:
            notes.append(f"Internal key; English text is '{en}'.")
        rows.append([i, s, tr, w, "", "", " ".join(dict.fromkeys(notes))])
    os.makedirs(OUT, exist_ok=True)
    with open(path, "w", encoding="utf-8-sig", newline="") as fh:
        wr = csv.writer(fh)
        wr.writerow(COLS)
        wr.writerows(rows)
    print(f"{lang}: {len(rows)} rows -> {os.path.relpath(path, ROOT)}")


def main():
    args = sys.argv[1:]
    force = "--force" in args
    langs = [a for a in args if a != "--force"] or LANGS
    src = json.load(open(os.path.join(G, "i18n", "source_en.json"), encoding="utf-8"))
    sites = find_sites(src)
    for l in langs:
        build(l, src, sites, force)


if __name__ == "__main__":
    main()
