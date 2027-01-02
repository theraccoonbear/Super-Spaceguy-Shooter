# Credits and the upgrade dock

The numbers (prices, levels, credit amounts, fuel margins) live in `assets/config/economy.ini`, `upgrades.ini` and `abilities.ini`, which are the source of truth. The values quoted below were accurate when written; if they differ from the `.ini` files, the files win.

Credits (`$`, shown next to the score) are a second currency, separate from score: spending them never lowers your score or rank. Drones downed, bosses, stage clears and the asteroid field (near misses, asteroids a nova pulse destroys, and getting through) earn them. After each planet arrival except the last, the **upgrade dock** opens: buy upgrades for the rest of the run, or leave with one press. Credits and upgrades reset on a new game. At the end of a run, win or death, leftover credits become score (1 point per credit by default, `credit_bonus_rate` in `assets/config/economy.ini`), shown as `CREDITS BONUS +N` on the game-over screen or the title after the outro, and counted in your high score and leaderboard score. A won run also scores every ship left, the one flying included: 2000 points each (one boss's worth, `ship_bonus` in `assets/config/economy.ini`), shown after the credits on the title as a ship icon per ship, `x 2000` and the total. A death, a quit or the tutorial gets no ship bonus.

## Upgrades

| Upgrade | What it does | Levels |
|---|---|---|
| Laser capacitor | Bigger laser bank (LA) that recharges faster | 3 |
| Twin cannons → spread shot | Two parallel shots per trigger pull, then a three-way spread | 2 |
| Rapid fire | Shorter delay between shots | 2 |
| Shield capacity | Bigger shield (SH) | 3 |
| Shield regen | Shields refill on their own after a few seconds without a hit | 2 |
| Hull armour | Less damage from collisions and asteroids | 2 |
| Nova pulse | **Q** / pad **Y**: clears every enemy shot and blasts ships and asteroids near you; a boss loses a few points. Charges per stage refill at every dock | 3 |
| Thrusters | Faster sideways movement | 2 |
| Evasive roll | **E** / pad **X**: a quick sideways dash (the way you're steering) that nothing can hit; level 2 cools down faster | 2 |
| Tractor beam | Pulls power-ups toward the ship | 2 |
| Fuel tank | Bigger fuel tank (the extra room arrives empty: fill it at REFUEL) | 2 |

## Fuel and shields

The first two dock rows sell supplies by the amount. Nothing else refills them: a planet arrival tops up the laser only, and only losing a ship hands you a full tank and full shields.

- **REFUEL**: fuel at `fuel_price` per unit times the dock's surcharge (`fuel_mult`, see below).
- **SHIELDS**: shield points at a flat `shield_price` each.

The highlighted row shows the amount between ◂ ▸ arrows and its cost (red when you can't afford it, `FULL` when nothing is missing). The amount starts at what your credits fill and goes back there after every purchase, so one ENTER means "fill what I can afford"; ← → change it in steps of 10% of the capacity. Under the list, REFUEL shows the price per unit and `NEXT JUMP: ABOUT 73 FU`, the quote: the next level's typical fuel from the level cost calculator (below) x `fuel_margin` (1.15), where a phase of fixed length (the asteroid field, the slingshot) never counts for more than it can burn. It is advice, red while the amount shown would not reach it. When the quote is above the tank the line alternates with `TANK 100: UPGRADE TANK`, or `TANK 160: MAY RUN DRY` once there is no larger tank to buy, and the need tick sits past the end of the FU bar. SHIELDS shows the price and the result (`SHIELD 40 > 100`).

**What a level costs.** `src/gameplay/levelcost.bas` works out each level's minimum, typical and high seconds and fuel, and the credits it earns, from the game's own rules and data files, without playing: open flight burns 0.0185 a frame plus 0.006 while manoeuvring (`PLAYER_FuelBurn!`), the moon slingshot 0.003 plus 0.010 while steering (`SLG_FuelBurn!`), both x the difficulty's `fuel_burn`. The asteroid field lasts 4800 frames, so it burns at most 117.6 on Normal. What depends on the player (how many fighters are shot down, how much of the time is spent steering, how fast bosses are hit) is `lvc_*` in `economy.ini`. `tools/dev test levelcost_test` prints the tables for every difficulty. The dock's quote and its launch gate (below) come from it.

**Fuel prices only go up.** After chapter 1 the Emperor blockades the refinery world, and every dock after that charges more: `fuel_mult` in `economy.ini` is 1.0, 1.4, 1.8, 2.2, 2.6 for docks 1 to 5, and it never eases. REFUEL shows the rise next to the price (`$2.80/U  ▲+40%`), and each dock reads out a news line about the blockade on arrival (shown as a ticker under the list; the `dock_news1`..`dock_news5` blocks in `assets/gametext.txt`).

**Launching low (#592).** The gate is lower than the quote: the calculator's minimum for the level (every drone shot down at once, no steering), or a full tank if that is less. Below it running dry on the way is all but certain; a full tank always launches. Between the gate and the quote the LAUNCH row warns in red (`LOW FUEL: 50 OF 73 FU`, or `TANK FULL: MAY RUN DRY`) and launches. L / pad Y on another row first moves the cursor to LAUNCH (`LAUNCH AGAIN TO RISK IT`), so the warning is always seen. Below the gate with the credits to reach it, LAUNCH points at REFUEL (`NEED 12 MORE FU AT LEAST`). Running dry in flight only means drifting, and losing a ship refills the tank.

**Stranded.** If you try to leave (the LAUNCH row, or L / pad Y) when the fuel in the tank plus all the fuel your credits can buy won't reach the gate, the dock asks what to do: **WORK A SHIFT** in the cantina (below) while this dock still has a job to give, **BURN** a spare ship for a fresh one with a full tank, or **EKE** out a living here. On the last ship with every job worked, only **ABANDON RUN AND EKE OUT A LIVING HERE?** with **[ YES ]** is left. EKE and YES end the run: leftover credits become score as on a death, a short crawl plays (`stranded_final` in `gametext.txt`), and the game-over card reads **STRANDED**. God mode and the tutorial are never warned or stranded. `--scene dock2 --credits 0 --fuel 10` shows it.

**The cantina (#611).** The CANTINA row above LAUNCH opens the planet's cantina; leaving it comes back to the same dock visit. The cook at the bar and the job board give out the same jobs, washing dishes and delivering food by bike (#624):

- **Pay:** 150 minus 5 per mistake, never below 75, times the difficulty's credits multiplier. A broken plate is one mistake; on the ride a spilled item is three, and food gone cold adds one per 2 degrees of warmth under the hot mark; a late delivery pays the least. Stranded, it is at least the credits missing for the launch minimum plus a tip of 25 minus 1 per mistake, never below 10; a second job in the same visit covers only a gap that is still there. The numbers are in `assets/config/gigs.ini`.
- **Each job once per dock.** The pay is credited when the payslip comes up. Clocking out early pays nothing and leaves the job open. The next dock has both again.
- **The payslip.** Its made-up deductions and small print are drawn at random from `assets/payslip_deductions.txt` and `assets/payslip_smallprint.txt` (#630), none twice before the whole list had a turn; `slip_decks` in `sss_settings.ini` keeps the place between sessions; a `--seed` run starts both lists afresh. A changed number of lines starts the list again. The gross is made up to match, so they never change the pay.
- **Never score.** Wages left over at the end of a run do not become score. Other credits are spent first, so what is left of the wages is what the shopping did not need.
- **Story.** A paid shift saves the dock at once: the loadout on arriving there plus the wages. Resuming has the wages, and that dock's shift stays worked (`story_shiftN` in `sss_settings.ini`).

The dock's header bar names the planet next to your credits; a name too long for the space left holds for three seconds, scrolls, holds the end for a second and starts over. The list shows eight rows at a time.

A status box at the bottom left shows the ship's shields (SH), laser (LA) and fuel (FU) as absolute values over bars: a highlighted supply row adds a see-through segment for the amount being bought, and the fuel bar has a white tick at what the next jump needs. In the dock, the two lines under the list say what the highlighted upgrade does and exactly what its next level changes (for example `MAX 100>125, REGEN +20%`), or `MAXED`. The same list is in game on the Controls screen's **SHIP SYSTEMS** pages (pages 3 and 4: ← → or the stick). The first launch after buying the roll or the nova shows its key (`NOVA READY - Q / PAD Y`) for a few seconds. The descriptions sit next to each upgrade in `assets/config/upgrades.ini` (`upgdesc_*`); the hints are in `assets/config/abilities.ini` (`hint_*`).

Tuning lives in purpose-named config files under `assets/config/` (see [Config files](config-files.md)): credit amounts, the economy maths and the fuel and shield prices in `economy.ini`, prices, levels, effects and descriptions in `upgrades.ini`, and nova / roll behaviour in `abilities.ini`. `--scene dockN` opens the dock after stage N, `--credits N` starts with N credits and `--fuel N` with N fuel, to try it out.
