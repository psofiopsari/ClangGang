# Border templates

Draw each border at the "draw at" size, with 1 px lines. The game shows it at exactly
3x, so one border pixel = 3x3 screen pixels = one outline pixel of an anvil shape.
Magenta = the box edge (your border goes here). Cyan = areas inside to keep clear.
Yellow = where a part (shape) sits. Remake with
`--headless --path . -s res://tools/make_border_templates.gd`.

| Box | Draw at | On screen (3x) | Screen position | Inside (in draw-size pixels) |
|---|---|---|---|---|
| Left panel (pyramid) | 221 x 344 | 663 x 1032 | 24, 24 | slots start 37 px down |
| Right panel | 221 x 344 | 663 x 1032 | 1233, 24 | |
| Top of anvil (stats bar) | 165 x 32 | 495 x 96 | 712, 24 | 5 blocks of 33 x 32 |
| Anvil panel | 165 x 140 | 495 x 420 | 712, 136 | 3 part tiles 37 x 37 at x 64, y 18 / 58 / 98 |
| Anvil part tile | 37 x 37 | 111 x 111 | | |
| Pyramid box | 65 x 97 | 195 x 291 | rows: (258,136); (153,442) (363,442); (48,748) (258,748) (468,748) | text 4,3 57x35; inner box 4,39 57x39; chance 0,78 65x19 |
| Pyramid inner box | 57 x 39 | 171 x 117 | 4,39 inside the box | gold amount top left; part cells 11 x 11 at x 23, y 3 / 14 / 25 |
| Pyramid part cell | 11 x 11 | 33 x 33 | | |
| Bench tile | 32 x 32 | 96 x 96 | under the forge button | |
| Relic icon | 19 x 19 | 57 x 57 | right panel | 15 x 15 (45) once past 9 relics |
| Hall of Fame button | 80 x 16 | 240 x 48 | 1257, 986 | |
| Forge button | 128 x 32 | 384 x 96 | 768, 712 | already your art |

`layout_1920x1080.png` (screen size) shows every box where it sits.
| Shop panel | 384 x 284 | 1152 x 852 | 384, 114 (centred) | template shop_panel_draw_384x284.png: cyan = contents (art 14,14 to 370,270), yellow bands = header, relic shelf, parts shelf, bench; pink lines = the shelf lines. Finished art: art/borders/shop_panel_384x284.png (drawn at 3x, replaces the beige paper). |
