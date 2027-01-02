# The Forge (Godot 4.7, 2D)

Built from `../FORGE_HANDOFF.md`. Open this folder in Godot 4.7 and press Play (starts fullscreen; F11 toggles).

Keys: Space forge, click a part to strike it, drag parts to/from the bench, M mute, F1 debug panel, Esc closes the shop.

## Files
- `scripts/cfg.gd` every number (chances, prices, relic values, colours) and the flags `STAR_IS_WILDCARD`, `BENCH_SHOP_PARTS_ONLY`. All text is built from these.
- `scripts/part.gd`, `scripts/roller.gd` parts and rolls (seeded: one forge stream and one shop stream per run).
- `scripts/shelf_data.gd` data-driven slots (conditions combined with AND), their text and matching.
- `scripts/odds.gd` exact odds per slot (see note below).
- `scripts/game.gd` (autoload `Game`) all run state and rules. `scripts/sfx.gd` (autoload `Sfx`) synthesised sounds.
- `scripts/ui/` the screen, built in code.

## Tests
    Godot_console.exe --headless --path . -s res://tests/roll_test.gd
    Godot_console.exe --headless --path . -s res://tests/smoke_test.gd
Without `--headless` and with `-- --shot=C:/abs/path.png` the smoke test also saves screenshots.

## Changes from the handoff
- Odds are computed EXACTLY (all part outcomes, grouped by what each slot cares about) instead of
  60,000-sample Monte Carlo: Monte Carlo took about 11 s at startup in GDScript and could never see
  "3 legendary parts" (1 in 1,000,000). Exact takes about 0.5 s. The debug panel's
  "Check odds by sampling" still runs the 60,000-sample check side by side.
- Saving a part to the bench leaves its anvil spot empty; click the empty spot to forge a part there
  (costs a strike), or drag a bench part into it.
- Double: the second shape rolls its own shape and colour, rarity is shared (as proposed).

## Economy and chances (added after the first build)
- Forging costs `FORGE_COST` (6) gold; an average totem sells for about 7. Start gold is 30.
  The forge right after placing a totem on the shelf is free. If gold plus the totem's sale
  can't cover a forge, it takes what you have, so you are never stuck.
- Slot odds show as exact percentages with 2 decimals (tiny ones keep 2 significant digits,
  e.g. 0.0001%); the tooltip adds "about 1 in N".
- Every part tile (anvil, bench, shop) writes its own chance to roll on its bottom edge:
  rarity x colour x shape x (single, or double x second colour x second shape), with your
  relics (Star Seeker, Prism) included. The tooltip shows the breakdown.

## Feel pass (rarity, tooltips, sounds)
- Tooltips are designed cards (`scripts/ui/tooltip_card.gd`): accent line and title in the
  rarity colour, tag line, sell value and chance to roll with their breakdowns, notes, and
  key hints (Click / Drag). Used by parts, shelf slots, relics and the strike meter.
- Rare, epic and legendary tiles name their rarity in a pill at the top. Legendary tiles have
  a molten orange wash, a wide breathing glow and twinkles. The right column has a rarity legend
  (each part, and each forge = at least one of the 3 parts).
- Rarity colours follow Diablo: common grey, uncommon blue, rare yellow, epic purple,
  legendary orange, mythic red (`Cfg.RARITY_COLORS`; every frame, pill, word and burst uses them).
- Forging plays one of 5 hammer strikes (`clang_0..4` in `sfx.gd`, some "cling-CLANG" double
  hits), never the same twice in a row, with a random pitch.
- Epic parts: sparks, a ring, "Epic", a small shake. Legendary parts: a deep double clang
  and a chime run, an orange screen flash, a strong shake, a big spark burst and "LEGENDARY!".
  Also when a strike lands one.

## Stages and Pristine
- A run is 10 stages (`scripts/stages.gd`). Each stage's shelf is a pyramid: 1 top slot,
  2 middle, 3 bottom. Clearing a stage pays 20 + 10 x stage gold and deals the next;
  gold, relics and the bench stay. Clearing stage 10 wins. Enter continues.
- Every seed deals different slots, but each row draws from a fixed difficulty band
  (d = -log10 of the chance per forge; `BAND_FIRST` at stage 1, `BAND_LAST` at stage 10,
  straight line between). Stage 1 is about 1 in 3 / 1 in 10 / 1 in 50; stage 10 about
  1 in 100-300 / 1 in 2,000-5,000 / 1 in 100,000.
- Candidate slots and their exact odds are in `data/slot_pool.json`, built by
  `tools/build_pool.gd` (about 2 minutes; re-run after changing roll chances in cfg.gd).
  A slot never asks about the same thing twice, and a stage never repeats a condition.
- PRISTINE: no part of the totem has been on the bench or came from the shop (strikes
  are fine).
- STRAIGHT FORGE: stricter, no strikes either (`Game.is_straight()`, `anvil_struck`). Kept
  for the Hall of Fame, the album and relics (Handoff 2). Top slots are Pristine from stage 3, the
  middle row from 6, one bottom slot from 9; a Pristine slot's band is 0.4 easier. The
  anvil shows whether the totem is Pristine; slots show a PRISTINE tab.
- Slot text: same-part conditions merge ("an epic+ blue part on top"); "+" = or better.
- Look: `scripts/ui/ui.gd` holds the shared styles (panels, cards, pills, chunky buttons,
  difficulty colours). Shapes have no outline (soft shadow and shading instead) and pop
  in when forged or struck (`PartTile.pop`).

## Mythic
- A sixth rarity above Legendary: red (`ff2a3d`), 0.1% per part (1 in 1,000; common went
  59.9%), worth 40 gold, shop chance 0.5% at 250 gold. "Legendary+" now includes Mythic.
- Look: a crimson frame with a heartbeat glow and embers rising off the tile. Rolling one:
  a red screen flash, a heavy shake, a big red-and-orange burst, "MYTHIC!" and a deep boom
  under the legendary strike. F1 debug has a "Mythic" button to force one.
- The slot pool was rebuilt with Mythic in it, so seeds now deal different shelves than before.

## Prices, Mythic odds, Pristine placement (update)
- Sell value = 1 / sqrt(how rare the part is) (`Cfg.VALUE_SCALE`, `Part.value_of`), using the
  base odds so relics don't change prices: common 1, rare 3, legendary 10, mythic 14,
  legendary star 45, legendary double 141. Shop parts cost 4x their value (at least 6).
- Mythic is 0.5% per part (1 in 200); common 59.5%.
- Pristine slots: a number per stage (`Stages.PRISTINE_COUNT`: 0, 0, 1, 1, 2, 2, 2, 3, 3, 3)
  on RANDOM slots, so an easy bottom slot can be Pristine too.

## Economy (update)
- Forge cost 4 (was 6): a typical totem sells for 5, the average for 8, so forging is a small steady earner.
- (Old: a stage paid 20 + 10 x stage. Replaced by slot gold and the forge target below.)

## Relics

16 rule-changing relics (prices 30 to 80, numbers in `cfg.gd`). The starting 8 from the
handoff (Lucky Anvil, Dye Lock, Echo, Cheap Hands, Quick Hands, Deep Bench, Star Seeker,
Prism), plus:
- **Mould** (45): striking a part keeps its shape.
- **Whetstone** (75): a strike never lowers rarity.
- **Second Wind** (45): placing a totem refills all free strikes.
- **Third Hand** (50): +1 free strike (3 in all).
- **Showcase** (55): placing a totem also pays its sell value.
- **Haggler** (40): shop prices -25% (offers already on display are re-priced).
- **Shop Bell** (35): the shop opens every 7 forges instead of 10.
- **Hot Iron** (30): the forge is ready again in 0.3 s instead of 0.7 s.

None of the new ones change what a forge rolls, so the shown chances stay exact.
With more than 9 relics the badges shrink to fit two rows. The debug panel (F1) can
give any relic, or all of them.

## Performance

Working out a shelf's chances takes 0.5 s (1.4 s with Lucky Anvil), which used to freeze
the game on a new stage and on buying Lucky Anvil, Star Seeker or Prism. Now
(`Game.refresh_odds`): a new stage shows the slot pool's stored chances at once; when
relics change them, the work runs on a background thread and the numbers update about
2 s later; results are cached per slot and relic set. Tests set `odds_in_background =
false`. `tests/perf_probe.gd` times it.

A part bought in the shop sells for at most 60 gold (`SHOP_VALUE_MAX`), so shop prices
top out at 240 and a shop part never resells for more than it cost.

## Slot gold, forge targets and the score

- **Every slot pays when you fill it**: 2 + 5 x d gold, d = how hard it is (d 1 = 1 in 10
  per forge, d 3 = 1 in 1,000), from its chance without relics. A coin and the amount show
  in the slot's top-left corner; the tooltip says "Pays when filled". (`Stages.SLOT_GOLD`)
- **Forge target per stage** (30, 32, 35, 38, 42, 46, 50, 55, 60, 65 after a playtest averaging about 38 forges a stage;
  `Stages.FORGE_TARGET`): the top bar shows "forges this stage / target" (red when over).
  Clearing a stage under target pays 3 gold per forge saved (`TARGET_BONUS`); over target
  costs nothing. Clearing a stage no longer pays a flat reward.
- **The score**: each part put in a slot by rarity (`SCORE_RARITY`), +100 per rainbow, +150 per wild shape, +500 per double (each half of a double counts), and 20 per unused forge. The Hall of Fame's Runs page lists every finished run. The win screen shows it big, the
  best so far (or "New best!"), each stage's forges against its target and bonus, the
  time and the run number. Enter plays again.
- **Run records** for leaderboards later: every win is saved to `user://forge_runs.json`
  (last 100): forges, time, run number, date, each stage {forges, target, bonus} and the
  relics owned (`Game.save_run`, `load_runs`). Tests don't write it (`save_records`).

## Safety net for fitting totems

Player presses go through `Game.try_forge` / `try_strike` (`forge()` / `strike()` never ask):
- For 0.4 s after a totem starts fitting a slot, Forge and strike presses are ignored
  (spam clicks, a held Space). Nothing is shown. (`FIT_PAUSE`)
- After that, while it fits, the first Forge or strike press only warns: the fitting slots
  hop and flare, and the Forge button's second line reads "Fits a slot · press again".
  A second press within 1.5 s goes ahead. (`FIT_CONFIRM`, signal `fit_warned`)
- A fitting slot pops up with a small overshoot, then stays 6 px higher and 3.5% bigger
  with a wider, brighter green glow and a soft shadow on the shelf (`ShelfSlot._animate_fit`).

## Chance rules, wild shape and odds (Handoff 2, step 2)
- Every chance group adds up to 100% (`scripts/chances.gd`, a "mods" dictionary: rarity,
  shape, colour, double, lucky). Shape and colour relics RAISE one option and the others
  SHRINK IN PROPORTION (`Chances.raise`): Star Seeker and Prism now give +5 points.
  Rarity relics take from common (`Chances.from_common`), never below `COMMON_FLOOR` 10%.
- WILD SHAPE (`WILD_CHANCE` 2%, placeholder; shop 5%): counts as every shape. Drawn as a
  wobbling, glowing blob that morphs circle, square, triangle, star, always a bit rounder
  than the real shape so it never passes for one (`PartDraw.wild_points`).
- CHANCES panel (right, `OddsPanel`): live rarity / shape / colour chances per part, double
  as its own line; raised = green ▲, shrunk = dim ▼, common shows "floor" when maxed.
  Hover a line: chance without relics and at least one in a forge of 3.
- ODDS LINE under the Forge button (`OddsLine`): how rare the anvil totem is ("One in
  4,100": its rarities and rare extras with the odds in effect). Fades after 2 s unless
  rarer than 1 in 1,000, then it stays in gold.
- `data/slot_pool.json` was rebuilt with the wild shape (`tools/build_pool.gd`, about 4.5 min).

## Strikes, bench, bin and shop peek (Handoff 2, step 3)
- A STRIKE rerolls one part or MOVES a part to or from the bench (`Game._pay_strike`):
  a free charge first, then gold. Each paid strike on the same totem costs more:
  `STRIKE_PRICES` 5, 7, 10, 14, then x`STRIKE_PRICE_GROWTH` 1.4 (20, 27, ...); a new forge
  resets it (`paid_strikes`). Cheap Hands: each paid strike 3 less (at least 1).
  Rearranging the bench itself is free.
- The BENCH sits right under the Forge button (`BenchRow`); the right column is Chances
  and Relics. Anvil tiles are 128 px.
- The BIN (`BinZone`) appears at the end of the bench row while a bench part is dragged;
  drop it in to sell the part at its full value (`Game.bin_bench`, signal `binned`).
- SHOP: your bench and the bin are in the shop too (drag bench parts and bin them there,
  to make room before buying). PEEK: hold Tab, or click the eye under the shop, and the shop fades out (click again to come back). The pyramid stays clear beside the shop; the rest blurs.

## Stages, pyramids and the forge limit (Handoff 2, step 4)
- All 10 PYRAMIDS are dealt at the start of the run from the seed (`Game.pyramids`,
  `Stages.generate_run`) and never change; relics never touch them.
- Difficulty is picked by COMBINED ODDS (the slot pool's `odds`). Bands climb on a curve
  (`DIFFICULTY_CURVE` 1.4: gentle early, steep late), and each stage's top slot is at
  least `TOP_STEP` (0.25 of a power of ten) rarer than the last one's. Stage 10 now tops
  out around 1 in 3-8 million (`BAND_LAST`). The pool also has FOUR OF A KIND slots
  ("4 stars"), which need a double.
- STAGE DOTS: hover one to see that stage's top slot, its odds per forge, the odds with
  your relics now, and its forge limit.
- FORGE LIMIT per stage (`Stages.FORGE_LIMIT` 45..70, placeholders). The stats bar shows
  FORGES LEFT (amber at 5, red at 0). Each unused forge pays `LEFTOVER_BONUS` 3 gold.
  Out of forges: Forge turns into END RUN (press twice); strikes and placing still work,
  and placing the last totem with slots unfilled ends the run. A lost run is not saved
  as a record. Flags: `LIMIT_ENDS_RUN` (true), `LIMIT_CARRIES` (false: unused forges
  don't carry over).
- FORGE COST 10 (was 4): the average totem sells for about 9, so forging alone loses
  gold; slots, the leftover bonus and rare parts pay. `tools/economy_report.gd` prints it.

## Relics (Handoff 2, step 5)
- 28 relics in `Cfg.RELICS`: the handoff's 26 plus Deep Bench (the project's name for
  Deep Pockets) and Haggler (a shop-price relic that already worked). Each has a TIER
  (Common/Uncommon/Rare/Legendary: frame colour, shop odds `RELIC_TIER_WEIGHTS` 50/30/15/5,
  price `RELIC_TIER_PRICES` 30/45/65/100), STACKS or is UNIQUE (owned uniques leave the
  shop; stacks show "x2"), and a TRIGGER its text starts with (On forge, On strike, On
  sell, On place, Per stage, Active). All numbers are in cfg.gd; texts are built from them.
- Percentage relics multiply what is left (Quick Strike 0.9 per copy, Pocket Furnace
  1 - 0.9^copies). Rarity relics take from common, never below the 10% floor.
- Every chance relic is in the exact odds (`Game.mods()`, `Odds`), including Gilded Edge
  (a double rolls one rarity higher) and Mirror Anvil (20%: middle copies top). Both act on
  forges only; strikes roll without them. Triangle Truth: exactly red triangles count as
  every shape (not rainbow ones) and shimmer like the wild shape.
- VISIBLE: `Game.relic_fired(id, where, text)` flashes the relic icon and pops its number
  where it acted (gold, a part, a slot, the bench, the charges, the forge count). Pocket
  Furnace's double is big, gold, with a burst.
- Head Start takes one requirement out of a slot (only slots with 2+, the slot keeps its
  gold) and shows it struck through in green. Colour Lock asks for a colour at each stage
  start (keys 1-4). Wild Card is a button in the relic row: click it, then a part (once per
  stage; flag `WILD_CARD_BREAKS_STRAIGHT`). Perfect Pitch: after placing a straight forge
  that fits another slot, click a second slot (or forge to skip). Hot Hand's free forges
  still use the limit (flag `HOT_HAND_COUNTS`).
- The old relics are in `Cfg.RELICS_DISABLED` and still work if moved back: Lucky Anvil
  (old: every 3rd forge rare+), Star Seeker (old: +5 points), Prism, Dye Lock, Echo, Cheap
  Hands, Quick Hands, Mould, Whetstone, Second Wind, Third Hand, Showcase, Shop Bell, Hot Iron.

## Hall of Fame and the album (Handoff 2, step 6)
Trophies only: no gold, no power, nothing changes in play. Both are saved between sessions
(`user://forge_hall.json`, `user://forge_album.json`; tests never touch them, `Hall.enabled`).
- FLUKES: a STRAIGHT forge (no strikes, no bench parts) rarer than `Cfg.HALL_ODDS` (1 in
  100,000), with the odds in effect for that roll (relics that helped make it less rare),
  gets a pop-up: the totem, "That was a one in 190,000 forge!" and an optional Save to
  Hall of Fame. The party grows with the odds: a sparkle burst; fireworks below
  `HALL_FIREWORKS` (1 in 10 million); a full-screen flash and banner below `HALL_BANNER`
  (1 in a billion). The fanfare comes with the sounds (step 7). A saved entry keeps the
  totem, its odds, the date and the run; the totem still sells as normal.
- THE ALBUM: fixed, named totems in `data/album.json` (10 starters; 40 more proposed in
  `docs/ALBUM_PROPOSALS.md`, not built). Only a straight forge fills one, matching each
  part exactly (shape, colour, lowest rarity; singles only unless the entry says double;
  the wild shape and rainbow only fill entries asking for them). Unfound entries show
  silhouettes: the shapes in grey, "?" where any shape fits; hover shows the chance per forge.
- UNLOCKS (cosmetic, by entries found, in the same file): 1 Ember workshop (warmer
  background), 3 Gilded anvil (gold anvil frame), 5 Drifting sparks (background), 7 Chiming
  forge (step 7, sounds), the whole album a golden frame around the screen.
- The Hall of Fame button (bottom of the right panel) or H opens both.

## Sounds (Handoff 2, step 7)
All synthesised in `scripts/sfx.gd`; repeating ones vary in pitch, are quiet, and are capped
(3 copies of one sound at once; relic_flash also at most every 0.06 s). New: bench_move (a
part to or from the bench, or rearranging), bin_sell, relic_flash (any relic acting),
relic_active_ready (Wild Card at a stage start), relic_active_use, hall_fireworks (a fanfare
in three layers that stack with the fluke's tier, fireworks crackle from tier 2, a boom at
tier 3), album_found, stage_clear, stage_start, forge_limit_warning (at 5 forges left and at
1), and forge_chime (the album's Chiming forge unlock). `strike` already existed.
Listen: `--headless --path . -s res://tools/export_sfx.gd` writes every sound to `.sfx_preview/`.
