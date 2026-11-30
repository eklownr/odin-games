# Odin Breakout

[![build](https://github.com/eklownr/odin-games/actions/workflows/build.yml/badge.svg)](https://github.com/eklownr/odin-games/actions/workflows/build.yml)

## A small Breakout game written in [Odin](https://odin-lang.org/) with [raylib](https://www.raylib.com/). 

<img src="docs/breakout.png" alt="Odin Breakout" width="50%">

## Play

- **Play online:**  https://eklow.itch.io/
- **Downloadable:** ready-made binaries for Windows, macOS and Linux are available under [Releases](https://github.com/eklownr/odin-games/releases).

## Controls

| Key | Action |
| --- | --- |
| `←` / `→` | Move the paddle |
| `P` | Open/close the menu (the game pauses while the menu is open) |
| `Q` | Quit the game |
| `↑` / `↓`, `Enter` / `Space` or mouse click | Navigate and select in the menu |

The menu contains **Continue**, **End Game**, **Next Room** (jump straight to the next room within the current level, `9 → 1` or `18 → 10`) and **Play Again** (full restart in room 2).

There are two levels: rooms **1–9** and rooms **10–18** (level 2 starts in room **11**). Level 2 has darker backgrounds, denser block patterns and a faster ball (400 px/s instead of 300 px/s). It ends with a sword in room 16 and a flying monster in room 18: collect the sword, then hit the monster twice – the first hit turns it red and doubles its speed, the second makes it disappear. In level 1, collect the key in room 7, open the chest in room 9 and choose **Next Level** to continue; "Next Room" stays inside the current level.

