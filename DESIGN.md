---
name: Time Flow
description: The time painted on a sunlit wall, with real-looking water rising over it.
fonts:
  digits: Anybody (variable, bundled, SIL Open Font License)
  interface: the system font (San Francisco, Roboto)
palettes: # wall, water near the surface, water far down
  system: "accent, accent, accent with hue +10 and saturation x0.78"
  lagoon: ["#F6E9D0", "#10B5A6", "#0B3F8F"]
  atlantic: ["#E3ECF9", "#22B8E8", "#2A2FA8"]
  sunset: ["#FFE7D6", "#FF6A2B", "#8E1452"]
  absinthe: ["#EFF4D8", "#5FB02E", "#0B5A4A"]
  berry: ["#FCE4E2", "#F0406A", "#5A1270"]
  whisky: ["#F8E8C8", "#E08A10", "#7A2408"]
  dusk: ["#ECE4FA", "#A04BEF", "#2A1C86"]
  ink: ["#E8ECF0", "#5D7FA3", "#101E33"]
luminance:
  light: { wall: 0.85, ink: 0.012, wetInk: 0.95, shallow: 0.165, deep: 0.042 }
  dark: { wall: 0.013, ink: 0.87, wetInk: 0.95, shallow: 0.15, deep: 0.028 }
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

A palette is three colours: the wall, the water near the surface and the water
far down. The water always runs between **two hues**; one hue in two shades looks
like flat candy.

| Role | Used for |
|---|---|
| wall | the wall, small label backgrounds |
| ink | painted digits, icons, the main button |
| wetInk | the digits where water covers them, always pale |
| shallow, deep | the water, top to bottom |

- The digits turn from ink to pale at the surface. That is what lets the water be
  deep in colour: dark digits under water would force it to stay pastel.
- Each role has a **fixed luminance** and the palette gives only hue and
  saturation, so contrast holds for any colours, even from a wallpaper.
- Dark walls take the hue of the deep water, never of the light wall, which turns
  brown when darkened.
- Android's wallpaper accent is muted, so its saturation is raised to at least
  0.65 unless it is truly grey.
- Nine choices in a grid of three by three, System first and by default.
- Each follows the phone's light or dark mode: a pale wall with dark paint, or
  a dark wall with pale paint. The water is nearly the same in both.
- `test/contrast_test.dart` measures the rendered pixels. Digits must stay at or
  above 3:1 on dry wall and under water. Never tune a colour by eye without it.
- Sheets use a Material colour scheme made from the shallow water.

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
- Below it, digits shift slightly, colour deepens, and a soft shimmer fades out
  below the surface. Bubbles rise. Water climbs the glass at the sides.
- **The light belongs to the room.** It never moves with a tilt: no streaks, shafts
  or curtains that swing with the water.
- **Water stays level with the ground.** The surface follows a tilt at once and only
  about a fifth of the movement turns into swinging, which dies out within
  seconds. More than that looks like jelly.
- **Small shakes do nothing.** `TiltFilter` ignores movement under about 3.5
  degrees, so the tremor of a hand does not stir the water.
- `WaterPhysics` moves it as four standing waves. The shader draws the same
  formula, so change both together.
- The water is the progress bar. It starts below the bottom edge and ends
  just past the top, so the screen is full exactly when time is up.
- It never stands still: ripples, shimmer and bubbles move in every state.

## Controls

- By default the only button is settings, bottom right. Turning the phone over
  starts and restarts.
- "Show play and pause" in settings adds a solid ink main button in the middle and
  a "Reset" button on the left when paused or finished. They also appear with a
  screen reader, and whenever the timer is paused.
- Flat fills only: the water is the one shiny thing.
- Tap the time for exact hours, minutes and seconds, typed or stepped with plus
  and minus. Quick times are in the same sheet, never on the main screen.

## Tablets

From 600 px on the shortest side (`form_factor.dart`):

- The app rotates with the system. In landscape the time is one line with colons;
  in portrait it is stacked like on a phone.
- Controls are 1.3 times larger.
- A flip is turning the tablet opposite to how it was last held. A quarter turn
  only changes the layout.
- The picture is turned by the system. The app turns it only if the system has not
  after 1.2 s, for when rotation is locked.

## Motion

- Full frame rate while water moves, about 30 fps once calm, none when the app
  is off screen. The phone may lock itself unless the timer is running.
- Reduced motion: flat, still water that steps once a second.
- Text on the main screen grows to 1.5 times at most so it never covers the
  digits. Sheets grow in full.
