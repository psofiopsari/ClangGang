# Night proposals (2026-12-20)

Design only: nothing below is built. Pick, change or drop each one.

## Slot rules about HOW a totem was forged (9, 10, 11)

The robot can't rate these (it only measures parts), so each one has a pricing idea.

### 9a. "Untouched"
- **Text on the slot:** "Untouched: no strikes" (plus its part rule, e.g. "Untouched: 2 circles").
- **Check:** the totem was placed with zero strikes (the game already tracks `anvil_struck`). Potions count as touching too, like Pristine.
- **Pricing:** easy to measure exactly. With no strikes, forges per fill = 1 / the part rule's raw per-forge odds (`Odds.slot_odds`). So put a part rule there whose raw odds fit the row's target, about 3-5x easier than a normal slot's rule.
- **Feel:** a gamble slot. You hope a forge lands it straight away. Pristine already works close to this, so maybe only from stage 4 on.

### 9b. "Hammered"
- **Text:** "Hammered: 3+ strikes".
- **Check:** at least 3 strikes on this totem (free or paid; bench moves count, since they're strikes).
- **Pricing:** it costs strikes, not luck. The part rule is one row easier than the row it sits in, and the slot pays +1 strike's gold back.
- **Feel:** rewards players who build gold for strikes. Pairs well with Bellows.

### 10. "Early bird" (name to change: Early Bird is a relic)
- **Text:** "In your first 5 forges".
- **Check:** the totem must be placed within the stage's first 5 forges; after that the slot turns grey ("too late") for this stage.
- **Pricing:** take the part rule's measured forges-per-fill and require a fill chance of about 50% within 5 forges, so roughly "1 in 7 forges" rules.
- **Feel:** a race at the start of each stage. **Risk:** it's the one rule that can be lost for good in a stage, so maybe it shouldn't count toward the 6 (a bonus slot that pays gold).

### 11. "From the bench"
- **Text:** "Uses a bench part".
- **Check:** at least one part of the totem came from the bench this totem (moved onto the anvil). It can never be Pristine.
- **Pricing:** the robot already plays with the bench, so its "bench" numbers are a fair guide. Treat it as the part rule plus one bench move (a strike).
- **Feel:** gives the bench a purpose beyond storage.

## Twists (12, 13, 14)

### 12. Twist slots (one per stage at most, never on top)
- **"Counts twice":** filling it counts as 2 of the 6, so the stage needs 5 totems. Its rule is one row harder.
- **"Pays triple":** triple gold, same row difficulty, plus one odd extra rule (e.g. "and the middle part is Common").
- **Look:** a gold "x2" or "x3" badge on the slot frame.
- **Pricing:** "Counts twice" saves a whole slot, so it should be about as hard as the two easiest slots together. "Pays triple" is only gold, so normal difficulty.

### 13. "Worth 30+"
- **Text:** "A totem worth 30+ gold".
- **Check:** `totem_price()` of the placed totem ≥ 30 (before Midas).
- **Pricing:** can be measured exactly. A part's value depends only on rarity, so `Odds` can count it like a rarity rule; the robot can rate it once it's added to the pool. Thresholds by stage (e.g. 15 / 30 / 60).
- **Feel:** a "go big" slot with no shape or colour asks.

### 14. "Matches its neighbour"
- **Text:** "Same top shape as the slot on its left" (or same colour, or same bottom part).
- **Check:** compares with the totem already in the neighbouring slot. Until that slot is filled it shows "waiting" and can't be filled.
- **Pricing:** once the neighbour is filled, it's a plain "X on top" rule, which is easy to rate. Give the slot one more part rule so it isn't too easy.
- **Feel:** order matters, so you plan which slot to fill first. Fill a slot with something easy to repeat, then copy it.

## Other open questions (recommendations only)

### "FROM THE SHOP" on part tooltips → "NOT PRISTINE"?
- **Recommend: "NOT PRISTINE".** The player cares about the result (this part breaks Pristine), not where the part came from, and the same word is used on the anvil. Bench parts break Pristine too, so "from the shop" is also incomplete.

### Should crayon and shape relics take chance from Rainbow, Star and Wild?
- **Now:** a crayon raises its colour, and every other colour shrinks in proportion, Rainbow included. One crayon takes Rainbow from 3.00% to about 2.80%; four crayons, roughly 2.3%. Shape relics do the same to Star and Wild.
- **Recommend: leave it.** The loss is small, and it's an honest trade (betting on one colour). If you want it changed, the clean way is for crayons to take only from the other plain colours, with Rainbow, Star and Wild kept fixed. That's a one-line change in `Chances.raise` (a "protected" list). Your call; it's a balance change.

### Treasure Map
- Stays at **+0.25% Mythic per 100 gold** (not your 0.5%), as asked: no balance change without you. The art is still a placeholder.

### Moon size
- **Now:** 11 art px across, about 33 screen px.
- **Options:** 9 px (27 on screen, a far small moon), **13 px (39 on screen, my pick: reads better behind the clouds)**, or 16 px (48 on screen, a big storybook moon). It's one number: `MOON_SIZE` in `scripts/ui/night_sky.gd`.
