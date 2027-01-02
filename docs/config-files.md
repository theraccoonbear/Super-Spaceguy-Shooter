# Config files

Game data that isn't code lives in small `key=value` files (`;` starts a comment, no spaces around `=`), embedded at build time and parsed by one shared loader, `CFG_Parse$` / `CFG_Get$` in `src/sys/config.bas`:

| File | Holds |
|---|---|
| `assets/gamevalues.ini` | Text substitution tokens for `assets/gametext.txt` (names of the emperor, planets, ships). Only text tokens: `tools/bake_speech_dict` and the unused-token check read it with `gametext.txt` |
| `assets/config/economy.ini` | Credits earned per drone downed, boss, stage clear and asteroid event, with the economy maths; fuel and shield prices, the per-dock fuel surcharge and the margin on the next jump's quote; the pilot assumptions of the level cost calculator (`lvc_*`) |
| `assets/config/upgrades.ini` | The dock's upgrade table: names, prices per level, effect values per level, and each upgrade's description |
| `assets/config/abilities.ini` | Active ability behaviour: nova charges, radius and boss damage; roll cooldowns, length and speed; the first-purchase hints |
| `assets/config/narrator.ini` | The narrator faces' master switch (`enabled`, shipped `0` = off; `--narrator-dev` forces them on), whole-number scale, corner, margin and whether a listening face stays up, with per-character overrides (`<id>.scale`, `<id>.corner`); see [narrator.md](narrator.md#size-and-position) |
| `assets/config/gigs.ini` | Odd jobs in the planet cantina (#271): each job's pay, tip and payslip word, the payslip's verdicts, how many made-up deductions it has and what they cost, the dishwasher shift's belt speeds, window, length and the cook's lines, the delivery ride's route, speeds, cooling and stars (#624), the list of jobs, the job board's panel lines (#538), and the dock row's info lines (#611). On-screen text only, never spoken |
| `assets/payslip_deductions.txt`, `assets/payslip_smallprint.txt` | The payslip's made-up deductions and the small print at its bottom (#630): plain text, one per line, with how to add one at the top. A new line needs nothing else; `gig_test` fails on one that doesn't fit |
| `assets/config/venues.ini` | The planets' cantinas (#615), one `[section]` each: which planet has which, the band, its song, the lines, names and voices of its people, who stands where and how big, and the furniture; see [narrator.md](narrator.md#the-cantinas) |

A new file needs an `$EMBED` line in `sss.bas` and a `CFG_Parse$` call next to the others.

**Dock background:** `assets/dock_bg.png`, a 320x240 PNG (the game's resolution; other sizes are scaled to fit), embedded at build time. Replace the file and rebuild to change it. The list sits on a see-through panel over the right two-thirds.

**Narrator faces:** one folder per character, `assets/narrators/<id>/`, holding 32x32 PNG layers with alpha (`base.png`, `eyes.png`, `mouth.png`, optional `overlay.png`), embedded at build time. Replace the files and rebuild; the cell orders, which sounds use which mouth, and how to add a character are in [narrator.md](narrator.md).

**Cantina pictures:** one folder per venue, `assets/cantina/<venue>/`, every file optional; sizes, cell orders and how to add a venue are in [narrator.md](narrator.md#the-cantinas).
