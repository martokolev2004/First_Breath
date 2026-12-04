# First Breath

A small, cozy terraforming game made in Godot 4. A little explorer robot wakes up inside a crashed
settlement lander and has to restore contact with Earth.

**Current state: Chapter 1, "The Last Signal", is the only chapter. It is ready for playtesting.**
Chapter 2 has not been built yet. Work on it waits for playtest feedback.

All art and audio are generated in code from primitives and synthesised waveforms. There are no
imported asset files.

## Requirements

- Godot **4.3** (stable, standard build, not .NET). Newer 4.x versions should also work.
- Renderer: Compatibility (OpenGL 3.3). It runs on integrated graphics.

## Launch

From the repository folder:

```bash
godot --path .
```

Or open `project.godot` in the Godot editor and press **F5**.

Development mode adds an F1 stage-jump menu and keeps its saves in a separate folder:

```bash
godot --path . -- --dev
```

## Controls

| Action | Keys |
|---|---|
| Drive (relative to the camera: W moves up the screen) | W A S D / arrow keys |
| Interact / use | E |
| Scan | Q |
| Map | M |
| Journal | J |
| Zoom | Mouse wheel, + / - |
| Pause menu (save, load, settings) | Esc |
| Advance dialogue | E / Space / Enter |
| Skip dialogue | Tab |
| Skip cutscene | Space / Esc / Enter |
| Dish alignment | A/D azimuth, W/S elevation, E lock, Esc leave |
| Dev menu (only with `--dev`) | F1 |

The **Controls** screen on the title menu and in the pause menu shows the same list.

## Chapter 1 endpoint

Chapter 1 ends when you **inspect the heavy robot (serial KT-0417-B) in the cargo bay** after the
Earth transmission. The game then:

- shows a "Chapter 1 complete" card;
- writes the `checkpoint_ch1` save;
- lets you keep driving around the valley.

## Expected playtest route (about 10–15 minutes)

1. **Title → New Game.** Pick a difficulty; Standard is the default. Watch or skip the landing (Space).
2. **Inside the dark ship.** Follow the amber floor chevrons to the **AUX POWER** panel and pull the lever (E).
   The lights come on and dust floats in the beams.
3. Use the **main terminal** (E) to wake VESTA.
4. Use the **ramp control** (E). The ramp opens. Drive south down the ramp to go outside.
5. **Valley reveal.** A short shot shows the valley and the Wind Plateau on the horizon. It can be skipped.
6. **Find the antenna.**
   - Press **Q** to scan. You get an approximate bearing north-east (a wedge, not a waypoint).
   - Follow the drag marks and inspect the three debris clues: bracket, cable spool, white shell.
     Each clue narrows the wedge.
7. The antenna sits on a rock step. The face toward the ship is too steep to drive.
   Use the **handholds** at the base (E) to climb.
8. At the antenna:
   - **E** braces the mast;
   - **E** again starts dish alignment;
   - aim north-east and high: azimuth about 50°, elevation about 35°;
   - lock when the signal reaches at least 90%. A radio burst plays.
9. **Return** down the gentle scree slope on the east side, then drive back up the ramp into the ship.
10. Use the **terminal**: a transmission from Earth (Dr. Amara Voss and Dr. Tomas Oduya). You can play it or skip it.
    It unlocks the cargo bay.
11. Inspect the **heavy robot** in the cargo bay. **Chapter 1 complete.**
12. *Optional save check:* Esc → Save. Quit to the title, then Continue or Load.
    Contact, the antenna repair and the journal stay as they were, and nothing plays again.

An amber arrow points to the next exact target, with the distance. It is off during the antenna
search, where you follow the scanner and the clues instead. You can turn it off in Settings.

Battery: you start at 64%. It drains slowly outside. The charging cradle inside the ship refills it
once power is on. If the battery runs out, E-1 switches to reserve mode: slow driving and no scanning
or climbing, but it can still drive home.

## Saves and settings

- Saves are JSON files in the Godot user folder under `saves/`. Dev mode uses `dev_saves/`.
- Slots: `autosave`, `slot_1`–`slot_3`, `checkpoint_ch1`.
- Saves are written safely (temp file → verify → backup → replace). Damaged or newer-version slots
  are shown as unavailable with a reason.
- Settings are separate from campaigns and live in `settings.cfg`:
  - volumes;
  - reduced motion;
  - reduced flashes;
  - instant text;
  - objective markers;
  - fullscreen.

## Automated checks

```bash
godot --headless --path . res://tests/test_runner.tscn
```

`test_runner` runs 50 headless logic checks. Exit code 0 means they all passed. It covers:
- effects happen only once;
- save/load round trips;
- damaged saves;
- terrain slopes;
- antenna lock;
- reserve mode.

```bash
xvfb-run -a godot --path . --resolution 1280x720 res://tests/playthrough.tscn -- --shots=/tmp/shots
```

`playthrough` plays the whole chapter route with simulated input in a real window (51 checks) and
saves screenshots to `--shots`. It uses the isolated `test` save profile.

## Project layout

```
scenes/            main, intro, interior, exterior (each one root node + script)
scripts/autoload/  Audio, Settings, GameState, SaveSystem, Mission
scripts/world/     terrain, ship model/layout, interior, exterior, antenna rig, interactables
scripts/player/    explorer controller + model, isometric camera
scripts/ui/        HUD, dialogue, map, journal, menus, theme
scripts/cutscene/  landing intro
tests/             headless logic tests, rendered playthrough, visual preview
docs/              implementation log
```
