# Product

<!-- impeccable:product-schema 1 -->

## Platform

adaptive

## Users
Someone timing themselves with a phone, in two situations that matter equally: a 15 to 60 minute focus session with the phone standing on a desk and glanced at from a distance, and short everyday timers (tea, cooking, stretching) set often and quickly.

## Product Purpose
A countdown timer that shows time as a liquid filling the phone. Success: the remaining time is readable at a glance, setting a duration is quick, and the liquid is believable enough to be a pleasure to tilt.

## Positioning
The phone itself is the vessel. Tilt it and the liquid moves; flip it and the timer restarts, like an hourglass.

## Capabilities and Constraints
- Flutter app for iPhone and Android phones, locked to portrait; the content turns with the phone when it is flipped.
- Also tablets, in landscape and portrait, rotating with the system.
- Accelerometer drives tilt and flip. It must stay usable without one (simulators).
- The liquid level tracks elapsed time.
- At zero: vibrate and wait. Counting overtime is an option in settings, off by default.
- Settings lets the user pick the colour palette. The default follows the system palette on both Android and iPhone.
- No play or pause on screen by default; a setting shows them.
- Settings opens from one small floating button in a corner.
- New dependencies need the owner's approval.

## Brand Commitments
- Name: Time Flow. Colours are open.
- Keep the digits giant and the screen bare.

## Product Principles
1. The time is the biggest thing on the screen and always readable, above and below the surface.
2. The liquid is the progress bar; it is never decoration that disagrees with the clock.
3. As few controls as possible while the timer runs.
4. The clock is the truth: the countdown must match real time.

## Accessibility & Inclusion
Respect reduced motion, keep good contrast in every palette, support screen readers and large text. Flipping has a button equivalent: automatic with a screen reader, optional for everyone else.
