---
name: Time Flow
description: The time painted on a sunlit wall, with real-looking water rising over it.
fonts:
  digits: Anybody (variable, bundled, SIL Open Font License)
  interface: the system font (San Francisco, Roboto)
seeds:
  system: "Android wallpaper accent, or #007AFF on iPhone"
  pool: "#12B5D0"
  tea: "#E07A1F"
  lime: "#63B32E"
  rose: "#E8477C"
  grape: "#8456EC"
luminance:
  light: { wall: 0.88, ink: 0.008, shallow: 0.62, deep: 0.32 }
  dark: { wall: 0.02, ink: 0.88, shallow: 0.36, deep: 0.16 }
---

# Design

## The idea

The phone is a glass tank in front of a sunlit wall, with the time painted on the
wall. Water rises over it as time passes, so elapsed time is something you see
before you read it.

The wall is plain on purpose: soft daylight from the top left, crossed by faint
window bars. No pattern may compete with the digits or the water. Pool tiles,
ribbed glass, sand and terrazzo were tried and set aside.

## Colour

Every palette is made from one seed colour by `PoolColors.from`. Four roles,
each with a **fixed luminance**, so only the hue changes and contrast holds for
any seed, even one from a wallpaper:

| Role | Used for |
|---|---|
| wall | the wall, small label backgrounds |
| ink | painted digits, icons, the main button |
| shallow | light scattered in the water, surface glow |
| deep | what colour survives going down through the water |

- Android's wallpaper accent is muted, so its saturation is raised to at least
  0.65 unless it is truly grey.
- Palettes: System (default), Pool, Tea, Lime, Rose, Grape.
- Each follows the phone's light or dark mode: a pale wall with dark paint, or
  a dark wall with pale paint.
- `test/contrast_test.dart` measures the rendered pixels. Digits must stay at or
  above 3:1 on dry wall and under water. Never tune a colour by eye without it.
- Sheets use a Material colour scheme from the same seed.

## Type

- Digits: Anybody at weight 850. The font's own width axis fits them to the
  screen; they are never stretched. One line per unit, two digits per line, equal
  cells so the time does not shift as it counts.
- Digits stand on an invisible grid of about 32 px (`gridUnit`).
- "TIME UP" uses weight 650 and gets smaller rather than narrower than width 85.
- Everything else is the system font in Material text styles.

## Water

All in `shaders/liquid.frag`, one pass.

- The surface is one line, with a bright lip and a thin dark edge below it. Do not
  add a second line for depth: it reads as two layers of water.
- Below it, digits bend, shift slightly, darken with depth and catch light
  focused by the ripples: soft near the surface, sharp a little below, faint in
  the deep. Keep it subtle; an even, bright net looks like cells, not water. Bubbles rise. Water climbs the glass at the sides.
- `WaterPhysics` moves it as four standing waves. The shader draws the same
  formula, so change both together.
- The water is the progress bar. It starts below the bottom edge and ends
  just past the top, so the screen is full exactly when time is up.
- It never stands still: light and ripples move in every state, and the net of
  light rises and leans with the surface.

## Controls

- By default the only button is settings, bottom right. Turning the phone over
  starts and restarts.
- "Show play and pause" in settings adds a solid ink main button in the middle and
  a "Reset" button on the left when paused or finished. They also appear with a
  screen reader, and whenever the timer is paused.
- Flat fills only: the water is the one shiny thing.
- Tap the time for exact hours, minutes and seconds, typed or stepped with plus
  and minus. Presets show when ready or finished.

## Motion

- Full frame rate while water moves, about 30 fps once calm, none when the app
  is off screen. The phone may lock itself unless the timer is running.
- Reduced motion: flat, still water that steps once a second.
- Text on the main screen grows to 1.5 times at most so it never covers the
  digits. Sheets grow in full.
