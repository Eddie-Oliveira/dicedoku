"""Imports native-speaker fixes from the review sheets into the translation tables.
Reads docs/i18n-review/<lang>.csv and writes every non-empty reviewer_fix into godot/i18n/<lang>.json.
A fix is skipped (and reported) when its {n} placeholders or leading/trailing spaces differ from the English,
or when its English text is no longer in godot/i18n/source_en.json.
Run from the repo root:
  python3 tools/import_review.py pt_BR            (one language; no argument = all five)
  python3 tools/import_review.py --dry-run fr     (report only, write nothing)
  --review-dir DIR / --i18n-dir DIR               (use other folders, e.g. for testing on copies)
Exit code 1 if anything was skipped."""
import argparse, csv, json, os, re, sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
LANGS = ["pt_BR", "es", "fr", "it", "zh_CN"]
KEYED_EN = {"HERO_TITLE": "{0} {1}", "NAME_THE_HERO": "{0} the {1}"}  # mirrors Lang.KEYED in godot/core/lang.gd


def placeholders(s):
    return sorted(re.findall(r"\{\d+\}", s))


def edges(s):
    return (s.startswith(" "), s.endswith(" "))


def import_lang(lang, review_dir, i18n_dir, dry_run):
    sheet = os.path.join(review_dir, lang + ".csv")
    table = os.path.join(i18n_dir, lang + ".json")
    if not os.path.exists(sheet):
        print(f"{lang}: no sheet at {sheet}, nothing to do")
        return 0
    src = json.load(open(os.path.join(i18n_dir, "source_en.json"), encoding="utf-8"))
    src_set = set(src)
    tb = json.load(open(table, encoding="utf-8"))
    changed, same, skipped, ok_marks = [], 0, [], 0
    with open(sheet, encoding="utf-8-sig", newline="") as fh:
        rows = list(csv.DictReader(fh))
    for r in rows:
        key = r.get("english") or ""
        fix = (r.get("reviewer_fix") or "").replace("\r\n", "\n")
        okv = (r.get("reviewer_ok") or "").strip().lower()
        if okv in ("yes", "y", "ok", "sim", "sí", "si", "oui", "是", "x"):
            ok_marks += 1
        if fix.strip() == "":
            if okv in ("no", "não", "nao", "non", "否"):
                skipped.append((r.get("id"), key, "marked not OK but reviewer_fix is empty"))
            continue
        if key not in src_set:
            skipped.append((r.get("id"), key, "English text is no longer in the game (sheet is out of date)"))
            continue
        en = KEYED_EN.get(key, key)
        if placeholders(fix) != placeholders(en):
            skipped.append((r.get("id"), key, f"placeholders differ: English has {placeholders(en)}, fix has {placeholders(fix)}"))
            continue
        if edges(fix) != edges(en):
            skipped.append((r.get("id"), key, "leading/trailing spaces differ from the English (keep a space where the English has one)"))
            continue
        if tb.get(key) == fix:
            same += 1
            continue
        changed.append((key, tb.get(key, ""), fix))
        tb[key] = fix
    for key, old, new in changed:
        print(f"{lang}: {key!r}\n      {old!r}\n   -> {new!r}")
    for rid, key, why in skipped:
        print(f"{lang}: SKIPPED row {rid} {key!r}: {why}")
    if changed and not dry_run:
        if list(src) == sorted(src):
            tb = {k: tb[k] for k in sorted(tb)}
        with open(table, "w", encoding="utf-8") as fh:
            fh.write(json.dumps(tb, ensure_ascii=False, indent=1) + "\n")
    verb = "would update" if dry_run else "updated"
    print(f"{lang}: {verb} {len(changed)}, already same {same}, skipped {len(skipped)}, marked OK {ok_marks} of {len(rows)} rows")
    return len(skipped)


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("langs", nargs="*", default=LANGS)
    ap.add_argument("--review-dir", default=os.path.join(ROOT, "docs", "i18n-review"))
    ap.add_argument("--i18n-dir", default=os.path.join(ROOT, "godot", "i18n"))
    ap.add_argument("--dry-run", action="store_true")
    a = ap.parse_args()
    bad = 0
    for lang in a.langs:
        if lang not in LANGS:
            print(f"unknown language {lang!r} (use one of {', '.join(LANGS)})")
            bad += 1
            continue
        bad += import_lang(lang, a.review_dir, a.i18n_dir, a.dry_run)
    if bad == 0:
        print("Next: run the i18n tests (godot/tests/run_tests.gd) before committing.")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
