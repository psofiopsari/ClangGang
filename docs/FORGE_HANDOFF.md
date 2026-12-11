# The Forge: Handoff for Claude Code (Godot 4, 2D)

A **new, separate project**. Do not touch the Click Boy, marble or golf projects. Build it in its own folder and tell me where it is.

If a web prototype of this game exists (a single HTML page, "The Forge: Shelf Prototype"), its behaviour is the reference for feel. This document is the source of truth where they differ.

## The game in one paragraph

You click a **forge** to roll a **weapon** made of **three stacked parts** (top, middle, bottom). Each part is a **shape** with a colour and a rarity. A **shelf** of slots asks for specific things ("two red parts", "a double on top", "three legendary parts"). You fill the shelf by forging, **rerolling single parts** to fix near misses, **saving parts on a bench**, and spending gold on **relics and parts** at a **shop that opens every 10 forges**. Top shelf slots are meant to feel almost impossible, but are always possible, and the game shows the odds.

## Names (use these everywhere in code and text)

- A weapon has three **parts**: **top**, **middle**, **bottom**, stacked in a column.
- Each part has: **shape**, **colour**, **rarity**, and optionally a **second shape** (a "double").
- The **shelf** has **slots**. The **anvil** holds the current weapon. The **bench** stores parts. The **shop** sells relics and parts.

## Parts

### Shape (rolled per part)
| Shape | Chance |
|---|---|
| Circle | 31.67% |
| Square | 31.67% |
| Triangle | 31.67% |
| **Star** | **5%** |

All values in one config table. The star is a normal shape that slots can ask for ("a star on top"). A flag `STAR_IS_WILDCARD` (default **false**) makes it match any shape.

### Colour (rolled per shape)
Red, blue, green, yellow, equally likely, plus **rainbow**: a rare chance (placeholder **3%**) that the shape is a **swirl of all colours**. **Rainbow is a wildcard**: it satisfies any colour a slot asks for. Draw it with a shader (animated colour swirl across the shape) or a cheap gradient cycle.

### Rarity (rolled per part, five tiers)
Common, uncommon, rare, epic, legendary. Placeholder weights: **60 / 25 / 10 / 4 / 1**. Show rarity with an outline and glow that grows by tier (none, thin, bright, strong, animated gold pulse). Keep colours readable on the shape.

### Double (rare bonus roll)
Every part has a **0.5% chance (1 in 200)** to roll a **second shape** on the same part.
- The two shapes sit **side by side inside the same slot** (smaller), so the part still takes **one** position and the weapon is still three parts tall.
- A double **counts as both shapes** when a shelf slot is matched (one double top can satisfy "a circle and a triangle", or "two circles").
- The second shape rolls its own shape and colour; the part's rarity is shared. (Placeholder rule, tell me if you change it.)
- Everything is the same size so a double fits one bench slot too.

Every roll is independent. Everything has a chance, however small.

## The forge

- A big **Forge** button, also **Space**. A **Bazaar-style cooldown overlay** (a dark fill rising from the bottom of the button) shows the short cooldown (placeholder 0.7 s).
- Forging puts a new weapon on the anvil. **If a weapon is already on the anvil, forging again sells it automatically.** There is **no separate Sell button**.
- Under the weapon, always show a hint: "Forging again sells this weapon for 7 gold."
- When a weapon sells, a **gold number floats up** over the gold counter ("+7": hops up, fades). Glow and a soft sound.
- Count total forges and elapsed time (starts at the first forge). Show both.

## Rerolling a part

- **Click a part** on the anvil to reroll **only that part** (shape, colour, rarity, double chance all re-roll).
- Rerolls are **unlimited**: the first costs a **free charge**, then **gold**.
- **Free charges:** start with 2, refill **1 every 10 s**, cap 2. Show them as 2 pips with a thin fill bar for the next charge (same overlay style).
- **Gold reroll cost:** 5 (placeholder).
- Not enough gold and no charge: denied sound, shake, nothing else.
- Hover tooltip on a part shows its traits and the reroll cost ("Reroll: free" or "Reroll: 5 gold").

## Selling and gold

Each part has a value from its rarity: **common 1, uncommon 2, rare 4, epic 8, legendary 16**. A weapon sells for the **sum of its parts' values plus bonuses**:
- Star shape: **+4**
- Rainbow colour: **+4**
- Double: **+6**

All placeholders in the config. Start with **10 gold**. The weapon's sell price must always be visible on the anvil hint.

## The shelf

- A grid of **slots** in rows, hardest on the top row. Each slot shows its **requirement text** and its **odds** ("about 1 in 140 per forge"), computed by **Monte Carlo at startup** (60,000 samples) and recomputed when odds-changing relics are owned. Label them as "per forge, before rerolls and relics".
- When the weapon on the anvil **satisfies an empty slot, that slot glows green and pulses.** (I like this a lot, keep it.) Click the slot to place the weapon there. The weapon then shows (small) in the slot and the anvil is empty.
- Slots are **data-driven**: each is a list of conditions combined with AND. Condition types: shape at position, colour at position, rarity (at least X) at position or anywhere, count of a colour/shape/rarity, all parts the same colour, all different shapes, has a double, has a star, has rainbow. Doubles count as both shapes, rainbow counts as any colour.
- Starting shelf, **8 slots**, placeholders, hardest first:
  1. Three legendary parts (practically a mountain)
  2. A rainbow part and a star part
  3. A double on top
  4. Three parts of one colour, all rare or better
  5. Three different shapes
  6. Two red parts
  7. A rare or better part in the middle
  8. A circle on top
- **Win:** every slot filled. Show forges and time, a "Play again" button. Different weapons, relics and a fresh roll each run.
- Future (not now): each run deals a different shelf. Build the slot data so this is easy later.

## The bench

- Starts with **1 slot**. Relics can add slots.
- **Drag a part** from the weapon on the anvil **onto the bench** to save it. Drag a bench part **onto a part of the weapon** to **swap** them (the replaced part goes to the bench slot).
- Parts bought in the shop can also go straight to the bench.
- This is intentionally a scarce, precious resource: one slot means every save is a decision.
- Flag `BENCH_SHOP_PARTS_ONLY` (default **false**). If true, only shop-bought parts can be stored. Tell me which default felt better.
- Bench slot shows the part's traits in a tooltip.

## The shop (every 10 forges)

- After every **10th forge** a **shop opens** (pauses forging). Show a counter ("Shop in 4 forges").
- It offers **3 relics and 3 parts**, picked randomly each time, not all the same each time. Buying a part puts it on the bench (if there is room), otherwise it is refused ("Bench full").
- Part prices by rarity: **6 / 12 / 25 / 50 / 100**, rainbow and star and double add to the price (placeholder +50% each). A bought part is generated at a chosen rarity and traits and is shown fully, so I can aim at a stuck slot.
- Relic prices 30 to 80.
- A **Close** button leaves the shop. **Relics owned are shown in a small row, not a big list.** The relic list is never shown in full during the forge phase.
- Shop sounds: open, buy, denied, close.

## Relics (rule-changing, not flat luck)

Starting set, placeholder numbers:
- **Lucky Anvil:** every 3rd forge has at least one rare or better part.
- **Dye Lock:** rerolling a part keeps its colour.
- **Echo:** after a reroll, each neighbouring part has a 30% chance to copy the new part's colour.
- **Cheap Hands:** gold rerolls cost 2.
- **Quick Hands:** free charges refill every 5 s.
- **Deep Bench:** +1 bench slot.
- **Star Seeker:** star chance 5% to 10%.
- **Prism:** rainbow chance 3% to 8%.
Relics never repeat once owned. They show a tooltip when hovered. Add more later; keep them rule-changing.

## Tooltips and text

Short, imperative, effect first, digits for numbers. Build all text from the config values, never hard-code numbers. Examples: "Reroll: free", "Forging again sells this weapon for 7 gold", "Shop in 4 forges".

## Look

- Godot 4, 2D, 1920x1080, integer scaling, nearest-neighbour. Procedural shapes (Polygon2D or `_draw`), no art needed. Simple dark UI.
- Layout: shelf on the left, anvil and forge in the centre, bench and owned relics on the right. Stats (gold, forges, time) above the anvil.
- Simple UI, no art needed.

## Basic sounds (required, placeholder)

Add basic sounds from the start so every action has audio feedback. Generate them in code (short synthesized blips, no audio files) through a small audio manager autoload, one function per sound, with a master volume and a mute key (M).

- `forge` (a short thunk, slight pitch variation each time), `reroll` (a quick tick), `sell` (a coin sound), `gold_pop` (soft, for the floating number), `place` (a satisfying shelf click), `slot_fits` (a soft chime when a slot starts glowing green), `bench_save`, `bench_swap`, `shop_open`, `buy`, `denied` (low buzz, used for not enough gold or full bench), `charge_ready` (a free reroll recharged), `relic_gain`, `win` (a short fanfare).
- **Rarity sounds on forge:** common is quiet, uncommon and rare get a brighter chime, epic and legendary get a bigger rising chime. A rainbow, star or double adds a sparkle. Rare rolls should sound exciting, common ones should stay in the background.
- Cap how many sounds can play at once, and keep the repeating ones (forge, reroll) quiet and varied so they do not get annoying.

## Random and testing

- Use a **seeded random stream** (one seed per run, shown on screen), separate streams for forging and for the shop, so a seed can be replayed.
- Add a **debug panel** (F1): force a roll, add gold, open the shop, set the seed, show the odds for every slot. This is how I will test the hard slots.

## Build order

1. Parts, weapon roll and drawing (shapes, colours, rarities, double, rainbow shader, glow), a debug view to look at rolls.
2. The forge, anvil, auto-sell, gold, floating numbers, cooldown overlay, forge counter and timer.
3. Part reroll with free charges and gold.
4. The shelf with data-driven slots, odds estimation, green-glow and placing, win screen.
5. The bench with drag and swap.
6. The shop every 10 forges with relics and parts, owned-relic row.
7. Relic effects, sounds, tooltips and polish. Debug panel can come earlier if it helps.

Playtest after each step and tell me what felt good or bad.

## Questions the playtest should answer

- Do I want one more forge? Does a near miss push me to reroll or to forge again?
- Is the economy readable? Do I always know where my gold came from and what I can afford?
- Does the shop every 10 forges feel like a rhythm, or an interruption?
- Does the bench make hard slots reachable without removing the gamble?
- Do the top slots feel impossible but fair? Which odds are too low or too high?
