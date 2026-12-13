# Border templates (exact sizes, screen pixels at 1920x1080)

Magenta = the box's outer edge. Cyan = an area inside it. Yellow = a part (shape) spot.
Draw your border over the magenta edge; keep the cyan and yellow areas clear.
Remake these with: `--headless --path . -s res://tools/make_border_templates.gd`

| Box | Size | Screen position | What's inside |
|---|---|---|---|
| Left panel (pyramid) | 664 x 1032 | 24, 24 | "STAGE N", progress line, the 6 slots from y 136 |
| Right panel (chances, relics) | 664 x 1032 | 1232, 24 | |
| Top of anvil (stats bar) | 496 x 96 | 712, 24 | 5 blocks (number over caption) |
| Anvil panel | 496 x 420 | 712, 136 | 3 part tiles 112 x 112 at x 192, y 54 / 176 / 298 |
| Anvil part tile | 112 x 112 | 904, 190 / 312 / 434 | the shape art at 3x |
| Pyramid slot | 196 x 290 | rows: (258,136); (153,440) (363,440); (48,744) (258,744) (468,744) | text 12,10 172x104; well 14,118 168x118; chance 0,236 196x54 |
| Pyramid slot well (inner box) | 168 x 118 | 14,118 in the slot | gold pay at its top left; 3 part cells 28 x 28 at x 65, y 11 / 45 / 79 |
| Pyramid slot part cell | 28 x 28 | | an empty spot / a placed part |
| Bench tile | 96 x 96 | under the forge button | |
| Relic icon | 56 x 56 (44 x 44 past 9 relics) | right panel | |
| Hall of Fame button | 240 x 48 | 1256, 986 | |
| Forge button | 384 x 96 | 768, 712 | already art (art/ui/forge_button.png) |

`layout_1920x1080.png` shows every box where it sits on screen.
