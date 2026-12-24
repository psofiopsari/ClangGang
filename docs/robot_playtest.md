# Robot playtest

The robot played whole runs with the real game rules. It only measured: nothing in the game was changed.

## Three players

No free relics. They buy what they can afford. Careless buys anything; normal and careful skip the relics that looked weak in the first 1,306 relic test runs.

| Player | Runs | Wins | Average stage | Average slots filled (of 60) | Forges per run |
|---|---|---|---|---|---|
| Careless | 300 | 0 (0.0%) | 3.3 | 18.9 | 85 |
| Normal | 273 | 0 (0.0%) | 5.4 | 31.3 | 115 |
| Careful | 264 | 1 (0.4%) | 5.5 | 32.1 | 114 |
| Relic test (6 random relics) | 3015 | 90 (3.0%) | 5.8 | 33.6 | 126 |

## Where runs die

Of the runs that reach a stage, how many are lost there.

| Stage | Careless | Normal | Careful | Relic test |
|---|---|---|---|---|
| 1 | 11% | 1% | 1% | 2% |
| 2 | 19% | 3% | 2% | 2% |
| 3 | 34% | 5% | 4% | 6% |
| 4 | 62% | 24% | 25% | 24% |
| 5 | 76% | 34% | 30% | 24% |
| 6 | 85% (only 13 runs) | 47% | 44% | 39% |
| 7 | 100% (only 2 runs) | 56% | 56% | 35% |
| 8 | - | 83% | 69% | 51% |
| 9 | - | 100% (only 5 runs) | 60% (only 10 runs) | 50% |
| 10 | - | - | 75% (only 4 runs) | 41% |

Slots still empty when a run was lost: top 92%, middle 7%, bottom 1%. In 92% of lost runs the top slot was the only one missing. 39% of the empty slots were Pristine.

## Slot rules that end runs

Top slots only: how often a run that met this rule in its top slot died there, against what is usual for the same stages.

| Rule in the top slot | Seen | Died | Usual | Compared |
|---|---|---|---|---|
| a rarity or lower in one spot | 336 | 7% | 3% | x2.0 |
| nothing above a rarity | 843 | 9% | 5% | x1.7 |
| 3 different shapes | 393 | 8% | 5% | x1.5 |
| 3 different colours | 734 | 23% | 15% | x1.5 |
| none of a shape | 767 | 7% | 5% | x1.3 |
| a double | 3434 | 34% | 27% | x1.3 |
| a mix of rarities | 454 | 17% | 14% | x1.2 |
| a colour in one spot | 2806 | 21% | 18% | x1.2 |
| a rarity in one spot | 3160 | 19% | 18% | x1.1 |
| a shape in one spot | 1794 | 14% | 14% | x1.0 |
| exactly N of a colour | 865 | 8% | 8% | x1.0 |
| 2-3 of one colour | 3251 | 20% | 20% | x1.0 |
| a colour and shape together | 4245 | 16% | 17% | x1.0 |
| 2-3 of one shape | 3687 | 19% | 20% | x0.9 |
| exactly N of a shape | 1336 | 8% | 9% | x0.9 |
| parts of a rarity or better | 2934 | 19% | 21% | x0.9 |
| exactly N of a rarity | 3007 | 18% | 22% | x0.8 |
| all same rarity | 475 | 4% | 5% | x0.7 |
| rarer going up | 1135 | 6% | 9% | x0.7 |
| 2 or more doubles | 796 | 26% | 37% | x0.7 |
| rarer going down | 753 | 10% | 15% | x0.7 |
| all same shape | 1340 | 5% | 8% | x0.6 |
| top and bottom same shape and colour | 213 | 3% | 4% | x0.6 |
| none of a colour | 642 | 3% | 6% | x0.5 |
| all same colour | 1456 | 4% | 9% | x0.5 |

## Gold

Normal and careful players, average gold per stage (runs that cleared the stage).

| Stage | Sales | Slots | Leftover forges | Other in | Relics | Parts | Potions | Strikes | Rerolls | Gold after |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | 39 | 37 | 72 | 0 | -18 | 0 | -1 | -3 | 0 | 156 |
| 2 | 53 | 42 | 73 | 2 | -97 | -5 | -1 | -6 | -6 | 212 |
| 3 | 83 | 51 | 73 | 6 | -136 | -7 | 0 | -23 | -17 | 242 |
| 4 | 192 | 65 | 62 | 8 | -195 | -14 | 0 | -87 | -35 | 238 |
| 5 | 300 | 79 | 63 | 16 | -183 | -10 | 0 | -239 | -32 | 228 |
| 6 | 358 | 93 | 65 | 19 | -178 | -21 | 0 | -270 | -35 | 244 |
| 7 | 516 | 109 | 58 | 29 | -198 | -16 | 0 | -388 | -60 | 305 |
| 8 | 936 | 151 | 54 | 61 | -226 | -46 | -2 | -772 | -150 | 393 |

Unspent gold when a run was lost (normal and careful): average 86, half of them had 23 or less.

## Relics

How many more slots a run fills with the relic than without it. From the relic test: 3015 runs, 6 random relics each, random shopping. "Sure" means it is very unlikely to be luck; "maybe" could still be luck; "no clear effect" means too close to zero to tell.

| Relic | Tier | Slots | Give or take | How sure | Note |
|---|---|---|---|---|---|
| Umbrella | Legendary | +4.8 | 1.6 | sure |  |
| Basil | Rare | +4.6 | 1.7 | sure |  |
| Walkie Talkie | Uncommon | +3.9 | 1.0 | sure |  |
| Small Hammer | Rare | +2.9 | 1.5 | sure | check yourself: the robot plans simple bench moves only |
| Price Tag | Rare | +1.4 | 1.5 | no clear effect | check yourself: needs doubles sold on purpose |
| Receipt | Uncommon | +1.0 | 1.0 | no clear effect |  |
| Chameleon | Uncommon | +1.0 | 1.0 | no clear effect |  |
| Toaster | Rare | +1.0 | 1.5 | no clear effect | check yourself: the robot doesn't see strikes getting hotter |
| Toolbox | Uncommon | +0.9 | 1.0 | no clear effect | check yourself: needs a full bench on purpose |
| Ladybug | Rare | +0.8 | 1.4 | no clear effect |  |
| Top Hat | Uncommon | +0.8 | 1.0 | no clear effect |  |
| Bullseye | Rare | +0.8 | 1.6 | no clear effect |  |
| Belt | Rare | +0.8 | 1.5 | no clear effect |  |
| Piggy Bank | Common | +0.7 | 0.8 | no clear effect |  |
| Disco Ball | Legendary | +0.7 | 1.6 | no clear effect |  |
| Lollipop | Legendary | +0.6 | 1.6 | no clear effect | check yourself: the robot doesn't save the free buy for the dearest thing |
| Snowball | Rare | +0.5 | 1.5 | no clear effect |  |
| Ink Bottle | Uncommon | +0.5 | 1.0 | no clear effect |  |
| Wishbone | Rare | +0.4 | 1.4 | no clear effect |  |
| Medal | Uncommon | +0.4 | 1.0 | no clear effect |  |
| Battery | Rare | +0.3 | 1.5 | no clear effect |  |
| Pineapple | Rare | +0.3 | 1.4 | no clear effect |  |
| Nyx | Common | +0.3 | 0.8 | no clear effect |  |
| Domino | Rare | +0.2 | 1.4 | no clear effect |  |
| Traffic Cone | Rare | +0.2 | 1.4 | no clear effect |  |
| Instant Coffee | Rare | +0.1 | 1.5 | no clear effect |  |
| Paycheck | Common | +0.1 | 0.8 | no clear effect |  |
| Bowling Pin | Common | +0.1 | 0.8 | no clear effect |  |
| Treasure Map | Rare | +0.1 | 1.5 | no clear effect | check yourself: needs you to sit on gold; the robot spends it |
| Pizza Slice | Common | +0.0 | 0.8 | no clear effect |  |
| Free Sample | Uncommon | +0.0 | 1.0 | no clear effect |  |
| Old Boot | Common | +0.0 | 0.8 | no clear effect |  |
| Twin Yolk | Rare | -0.0 | 1.4 | no clear effect |  |
| Metronome | Common | -0.0 | 0.8 | no clear effect | check yourself: only good with on-forge relics |
| Gold Tooth | Uncommon | -0.0 | 1.0 | no clear effect |  |
| Coupon | Common | -0.1 | 0.8 | no clear effect |  |
| Chili Pepper | Uncommon | -0.1 | 1.0 | no clear effect |  |
| Crown Temple | Rare | -0.1 | 1.5 | no clear effect |  |
| Clay | Uncommon | -0.1 | 1.0 | no clear effect |  |
| Hourglass | Legendary | -0.2 | 1.6 | no clear effect |  |
| Beach Ball | Rare | -0.2 | 1.4 | no clear effect |  |
| Oven Mitt | Rare | -0.3 | 1.4 | no clear effect | check yourself: fills the bench by itself, which the robot can't plan for |
| Matchbox | Rare | -0.3 | 1.5 | no clear effect |  |
| Rubber Duck | Uncommon | -0.3 | 1.0 | no clear effect |  |
| Sticky Note | Common | -0.3 | 0.8 | no clear effect |  |
| Blue Crayon | Uncommon | -0.4 | 1.0 | no clear effect |  |
| Wishing Well | Rare | -0.4 | 1.4 | no clear effect |  |
| Ketchup | Rare | -0.5 | 1.4 | no clear effect |  |
| Funnel | Common | -0.6 | 0.8 | no clear effect | check yourself: needs recycling for strikes; the robot never does that |
| Parcel | Uncommon | -0.6 | 1.0 | no clear effect |  |
| Apple | Common | -0.6 | 0.8 | no clear effect |  |
| Sheriff | Uncommon | -0.7 | 1.0 | no clear effect |  |
| Cherries | Uncommon | -0.8 | 1.0 | no clear effect | check yourself: needs doubles parked on the bench; the robot uses them |
| Spellbook | Legendary | -0.8 | 1.5 | no clear effect |  |
| Comet | Legendary | -0.9 | 1.5 | no clear effect |  |
| Red Crayon | Uncommon | -0.9 | 1.0 | no clear effect |  |
| Teapot | Common | -1.0 | 0.8 | maybe | check yourself: depends on how many potions you use |
| High Heel | Common | -1.0 | 0.8 | maybe |  |
| Dirty Sock | Common | -1.1 | 0.8 | maybe | check yourself: only good with on-fill relics |
| Early Bird | Rare | -1.1 | 1.4 | no clear effect | check yourself: more shops made this random buyer waste more gold |
| Yellow Crayon | Uncommon | -1.1 | 0.9 | maybe |  |
| Green Crayon | Uncommon | -1.2 | 1.0 | maybe |  |
| Cauldron | Legendary | -1.4 | 1.5 | no clear effect | check yourself: needs mythics sold on purpose |
| Trophy | Rare | -1.4 | 1.3 | maybe |  |
| Tuning Fork | Rare | -1.4 | 1.4 | maybe |  |
| Four-Leaf Clover | Legendary | -1.5 | 1.4 | maybe | check yourself: depends on the other relics |
| Sourdough | Rare | -1.6 | 1.3 | maybe | check yourself: needs parts kept for the stage end |
| Jackpot | Legendary | -1.6 | 1.5 | maybe | check yourself: only good with start-of-stage relics |
| Anchor | Legendary | -2.3 | 1.5 | maybe | check yourself: the robot doesn't see that strikes are safer |

With 69 relics, about 3 would show "maybe" by pure luck.

### By tier

| Tier | Average slots | Relics |
|---|---|---|
| Common | -0.3 | 14 |
| Uncommon | +0.1 | 19 |
| Rare | +0.3 | 26 |
| Legendary | -0.3 | 10 |

## Gold from relics

Average gold made or saved per run while owned, all copies together (all players). Only relics whose gold the game counts.

| Relic | Gold per run |
|---|---|
| Gold Tooth | 962 |
| Bowling Pin | 821 |
| Coupon | 701 |
| Medal | 347 |
| Ink Bottle | 142 |
| Paycheck | 119 |

## Pairs

Checked 2311 pairs. With that many, only a very strong signal counts (about 4.3 times the noise).

**Pairs that are almost surely stronger together:** none found

Clues only (most of these are probably luck):

| Pair | Extra slots | Times seen | Signal |
|---|---|---|---|
| Anchor + Comet | +8.9 | 19 | 3.8 |
| Blue Crayon + Early Bird | +5.9 | 41 | 3.7 |
| Toolbox + Teapot | +2.6 | 188 | 3.5 |
| Green Crayon + Basil | +4.5 | 53 | 3.2 |
| Dirty Sock + Walkie Talkie | +2.3 | 192 | 3.1 |
| Toolbox + Tuning Fork | +4.7 | 45 | 3.1 |
| Gold Tooth + Free Sample | +2.9 | 120 | 3.1 |
| Comet + Green Crayon | +4.4 | 50 | 3.0 |
| Basil + Old Boot | +3.0 | 104 | 3.0 |
| Crown Temple + Toaster | +5.4 | 32 | 3.0 |

## Potions

"Finished a slot": the totem fitted a slot right after the potion. The robot rarely buys potions, so these numbers are small: don't judge a potion by them. Potions that don't change a part always show 0%.

| Potion | Bought | Used | Finished a slot |
|---|---|---|---|
| Mirror | 5 | 4 | 75% |
| Booster | 7 | 4 | 75% |
| Rainbow | 65 | 57 | 56% |
| Green | 41 | 17 | 53% |
| Star | 56 | 31 | 52% |
| Soap | 3 | 4 | 50% |
| Circle | 47 | 25 | 48% |
| Echo | 49 | 39 | 44% |
| Joker | 60 | 52 | 42% |
| Tint | 47 | 19 | 42% |
| Triangle | 49 | 22 | 41% |
| Blue | 37 | 21 | 33% |
| Square | 46 | 30 | 33% |
| Red | 41 | 21 | 29% |
| Yellow | 48 | 29 | 28% |
| Downgrade | 62 | 27 | 26% |
| Wish | 1 | 15 | 7% |
| Smudge | 2 | 1 | 0% |
| Mulligan | 1 | 9 | 0% |
| Double | 0 | 8 | 0% |
| Extra Time | 6 | 7 | 0% |
| Refill | 56 | 33 | 0% |
| Gamble | 50 | 55 | 0% |
| Midas | 48 | 50 | 0% |

## What the robot can't tell you

- It is weaker than you: it doesn't save for a plan, build around a combo or remember what worked. Trust the comparisons, not its win rate.
- It doesn't know if something is fun, clear or boring.
- A relic marked "check yourself" may be better than its number, because the robot doesn't play for it.
- Stages 9 and 10 have few runs, so the numbers there are rough.
- Potions: it hardly buys them, so it says little about them.
- 19 early runs had a potion the game refused (nothing was spent). They are still counted.
