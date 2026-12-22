# Translation review sheets

One sheet per language. Each row is one text from the game: the English, our current translation, and where it appears.

| File | Language |
|---|---|
| `pt_BR.csv` | Português (Brasil) |
| `es.csv` | Español |
| `fr.csv` | Français |
| `it.csv` | Italiano |
| `zh_CN.csv` | 简体中文 (Simplified Chinese) |

**pt_BR is your own language, Eddie, so you can review that one yourself.**

## Sending a sheet to a native speaker
1. Download the sheet for their language (for example `fr.csv`).
2. Send it by e-mail or chat. They can open it in Excel, or in Google Sheets (File > Import > Upload).
3. Ask them to fill in the two reviewer columns (below) and send the file back, still as CSV (Excel: "Save as CSV UTF-8"; Google Sheets: File > Download > CSV).

## What the reviewer fills in
- **reviewer_ok**: write `yes` if the translation is good.
- **reviewer_fix**: if it is not good, write the better text here. Leave `translation` as it is.
- Leave both empty if they are not sure.

Tips for reviewers:
- Keep `{0}`, `{1}`... exactly as they are. The game puts names or numbers there (they can move inside the sentence).
- Some texts start with a space (the **notes** column says so). Keep that space.
- Buttons are narrow on phones: shorter is better. The **notes** column flags texts that may be too long, or that we were unsure about.
- **where_used** says where the text appears (button, shop tip, tutorial, results screen...).

## After the review
Put the returned file in this folder with the same name (for example `docs/i18n-review/fr.csv`) and tell Claudio. Claudio imports the fixes into the game (with `tools/import_review.py`), which checks each fix and lists anything it could not use.
