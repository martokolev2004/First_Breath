# Implementation log: Chapter 1

## Decisions

- **Godot 4.3, Compatibility renderer.** It runs on modest hardware and inside the headless/Xvfb test
  environment. All visuals are procedural (primitives, an icosphere rock factory, a height-field
  terrain). All audio is synthesised at start-up into `AudioStreamWAV`. There are no external assets.
- **One gameplay service.** The `Mission` autoload answers `availability(id)` (empty means allowed,
  otherwise a readable reason) and runs `act(id)`. Every effect is guarded by a flag set through
  `GameState.set_flag`, which returns true only the first time. That is how dialogue, journal
  entries and repairs happen exactly once, whether the player plays or skips them.
- **The objective comes from flags, not stored text**, so an old save always shows the correct goal.
- **Worlds react to `flag_changed`.**
  - Live changes animate: lights coming on, the ramp opening, the mast bracing.
  - A loaded save applies the same state instantly.
- **Camera.** Fixed-angle orthographic isometric follow camera with zoom.
  - Tall objects between the camera and the robot fade out.
  - When terrain hides the robot, the HUD draws a marker over it.
  - Movement is camera-relative.
- **Scanner bearing.** The antenna scan is a deliberately imprecise wedge (±48°) that narrows to ±14°
  as the three clues are found. It turns into an exact marker only once the antenna has been seen.
  It is never a waypoint.
- **Climb.** There is one handhold climb up the steep rock face, with an alternative way back down
  the scree slope on the east. Climbing is disabled in reserve mode, and the slope stays drivable.
- **Battery.**
  - Gentle by default: it starts at 64% and drains slowly while moving and scanning.
  - Difficulty only scales the drain.
  - At 0% the robot enters reserve mode, which still lets it drive home.
  - The cradle inside recharges once auxiliary power is on.
- **Saves.**
  - JSON with a version number. Writes are safe (temp → verify → `.bak` → rename).
  - A missing main file is recovered from its backup.
  - Continue chooses the most recent valid slot.
  - The RNG state is saved so randomness continues the same way after a reload.
  - Dev and test runs use separate save folders.
- **Accessibility settings.**
  - Reduced motion lowers shake and wobble and the number of particles.
  - Reduced flashes replaces the white impact flash with a fade.
  - Instant text.
  - Warnings carry a "WARNING" prefix, not only a colour.

## Verification done

- `tests/test_runner.tscn`: 50/50 headless logic checks pass.
- `tests/playthrough.tscn`: 47/47 checks pass over the full route with rendered output under
  Xvfb (llvmpipe). Screenshots were inspected for:
  - intro;
  - dark interior;
  - power on;
  - reveal;
  - clues;
  - map;
  - climb;
  - alignment;
  - contact;
  - heavy robot;
  - chapter card.

## Unresolved / to check in a real playtest

- **Visuals and performance have only been checked with software rendering** (llvmpipe, 1280×720).
  Real-GPU frame rate, shadows and colour balance still need a look on real hardware.
- **Audio was not heard.**
  - The container has no sound device. The `ERROR: Condition "status < 0"` line printed at start-up
    comes from the audio driver falling back to the dummy driver under Xvfb.
  - Volume balance of the synthesised sounds needs a listen.
- **Feel and pacing need a human:** turning speed, camera zoom limits, climb timing, and the
  alignment controls.
- The map is a simple top-down render. Greenery, water and wildlife layers are placeholders for later
  chapters.
- Gamepad input is not mapped yet. Keyboard and mouse only.
- Chapter 2 ("The Dry Bore") is intentionally not started.
- Fixed after first playtest: title-menu screens (difficulty, load, settings, controls) were drawn under the title screen, so New Game appeared to do nothing. The playthrough test now clicks the real buttons with mouse events.
- Playtest feedback round 1:
  - **Landing intro rebuilt** in four shots:
    - space: star field, a textured planet with a rim of atmosphere;
    - atmospheric entry with a plasma glow;
    - descent through the dust storm over the real valley terrain;
    - ground-level touchdown with the ship skidding along the trench and a dust burst.
  - **Exterior camera moved closer.** Default zoom 13 (was 22), range 7–30.
  - **Terrain given relief:**
    - rolling hills, wind-ripple dunes and twelve small craters with rims;
    - darker basalt patches and colour speckle;
    - about 2,000 small stones drawn with MultiMesh, plus more boulders.
    - The ship pad, the rock step, the scree route, the drag-mark path, the basin and the ravine
      are kept as authored, so the route and its tests are unchanged.
  - Dust particles are soft round puffs instead of squares.
  - `tests/preview.tscn` renders the intro at fixed times plus a few exterior views, for visual
    checks.
- Playtest feedback round 2:
  - **Fixed: the game looked frozen at the Earth transmission.**
    - The dialogue box was placed off screen, so the game waited for input the player could not see.
    - It now uses explicit bottom-centre offsets.
    - The playthrough checks that the box is inside the viewport and that E advances it.
  - **Objective markers.**
    - A bobbing amber arrow with the distance hovers over the next exact target.
    - When the target is off screen, an arrow sits on the screen edge.
    - When the target is in the other scene, the arrow points to the ramp.
    - There is no marker during the antenna search: the scanner wedge stays the guide, as the
      design requires.
    - Markers can be turned off in Settings ("Objective markers").
  - **More relief on the formerly flat ground:**
    - light ripples and bumps on the drive routes and around the ship;
    - mud-crack tint in the dry basin;
    - crash debris and a scorch mark around the hull;
    - denser stones.
    - Only the hull footprint, the ramp foot and the rock step / scree route stay smooth.
- Playtest feedback round 3:
  - **Intro: the lander no longer passes through hills.** The glide path keeps the whole hull above
    the ground, and the landing trench is kept smooth. The storm camera stays above the terrain.
    Boulders now ring the stepped edge of the rock step.
  - **Ship interior: the open hatch looked onto a flat square in a black void.** The interior now
    sits on a patch of real valley ground with baked sunlight.
  - **Valley reveal: the ground beyond the playable square looked empty.**
    - A detailed 2 m ring now reaches 260 m, with the same relief and colours as the valley,
      plus about 2,800 stones and boulders.
    - Only the horizon beyond that uses coarse 10 m terrain.
