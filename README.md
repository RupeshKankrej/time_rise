# 🌊 Time Flow

**Time Flow** is a timer that fills your phone with water, built with Flutter.

The time is painted on a sunlit wall and water rises over it as the seconds pass. Tilt the phone and it sloshes; turn the phone over and the timer starts again, like an hourglass.

| Ready | Running | Dark | Time up |
|---|---|---|---|
| ![Ready](docs/screenshots/ready.png) | ![Running](docs/screenshots/running.png) | ![Dark](docs/screenshots/dark.png) | ![Time up](docs/screenshots/finished.png) |

![On a tablet](docs/screenshots/tablet.png)

## ✨ Features

* **💧 Realistic water:** A fragment shader bends the digits under the surface, colours light by depth, and adds moving light, reflections and bubbles.
* **📱 Tilt and slosh:** The surface stays level with the ground using the **accelerometer**, and moves as standing waves, like water in a tank.
* **🔄 Flip to restart:** Turn the phone over to reset and start again.
* **⏱️ Accurate:** The countdown follows the clock, so slow frames cannot make it drift.
* **🎨 Palettes:** Matches your Android wallpaper colour or iPhone's system blue by default, with eight more in settings, each running through two hues. The digits change colour where the water covers them. All follow light and dark mode.
* **➕ Overtime:** Optionally keeps counting after zero.
* **📐 Phones and tablets:** Tablets get landscape and portrait layouts of their own.
* **📳 Vibrates at zero**, and keeps the screen on while the timer runs.
* **♿ Accessible:** Supports screen readers, large text and reduced motion, with digit contrast checked by tests.

## 🛠️ Tech Stack

* **Framework:** Flutter & Dart
* **Rendering:** GLSL fragment shader through `CustomPainter`
* **Sensors:** `sensors_plus`
* **Vibration:** `vibration`
* **Settings:** `shared_preferences`

## 📂 Project Structure

```text
lib/
├── main.dart                   # Entry point, theme, turning with the phone
├── constants/app_colors.dart   # Palettes, three colours each
├── screens/timer_screen.dart   # The screen: sensor, frames, layout
├── utils/
│   ├── flow_timer.dart         # Countdown measured against the clock
│   ├── flip_detector.dart      # Tells when the phone or tablet is turned over
│   ├── form_factor.dart        # Phone or tablet
│   ├── water_physics.dart      # Sloshing as standing waves
│   ├── settings.dart           # What is remembered between launches
│   ├── tilt_filter.dart        # Ignores the tremor of a hand
│   ├── system_bridge.dart      # Wallpaper colour and keeping the screen on
│   └── time_helper.dart        # Time as digits and as words
└── widgets/                    # Water painter, buttons, sheets
shaders/liquid.frag             # The water
```

See [DESIGN.md](DESIGN.md) for the colours and design rules.

## 🚀 Getting Started

1.  Clone the repository:
    ```bash
    git clone https://github.com/RupeshKankrej/time_rise.git
    ```
2.  Install dependencies:
    ```bash
    flutter pub get
    ```
3.  Run it. A real phone is best; without a motion sensor, drag sideways to tilt and flip from settings:
    ```bash
    flutter run
    ```