# Endless ambient music: layers (v2)

Files go in `audio/music/` (OGG). Script goes in `scripts/audio/ambient_music.gd`, autoload as `Music`.

Two modes:
- menu: menu_pad (56 s, slow, wide, no beat) + rain + vinyl + ghost notes often.
- stage: pad_sub (42 s, darker) + drums + hats (both fade out now and then) + rain + vinyl, ghost notes rarely.
  Everything is quieter and duller than the menu so sound effects stay clear.

API: `Music.start("menu")`, `Music.start("stage", 3.0)` (crossfades), `Music.stop(2.0)`,
`Music.duck()` for big sound effects (pulls the music bus down about 4 dB for a moment).
Optional: an audio bus named `Music`; put the volume slider on it.
Untested in Godot. Smoke test it.

Every start() begins at a random point: beat layers share one random whole-bar offset, rain and vinyl start at random positions.
