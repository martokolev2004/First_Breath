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

## Chapter 2 — The Dry Bore

### Structure
- New autoloads:
  - `Works`: the work system. It owns storage, crates, the heavy unit, the job queue, power, the
    route rules, the pump and the lake. Its state is in `GameState.data["works"]`.
  - `Chapter2`: Chapter 2 objectives, prompts, availability and actions.
    `Mission` hands control to it once `chapter1_complete` is set.
- New scene `cave` (the cavity under the ravine). It is built from code like the other worlds.
- New world pieces:
  - `WorldLayout`: the deterministic positions for survey points, crates, rocks, the intake and the
    basin, shared by the world, the tests and the route checks.
  - `HeavyRobot` (model and activity animations) and `Ch2Props` (markers, crates, ghost or laid
    pipe, pump, switch, strainer, gauge and lake).
- New UI:
  - `RouteView` (B), the construction view.
  - Terminal tabs: status, queue, fabrication, water.
  - The WORK panel on the HUD.
  - The resting banner.

### Decisions
- **Jobs are real work.** Every job has phases (travel, work states, cooling, recharging) and
  advances only with game time. While resting, time runs ×30. Resting stops on any fault, when
  nothing is busy, or on Esc.
- **Materials are used once.**
  - A job reserves its inputs only when all of them are available.
  - Storage gives them up only when the job completes.
  - A save taken mid-job therefore holds the reservation, not a deduction. A reload continues
    the job and charges the materials exactly once (this is tested).
- **Every blocked job says why** in the WORK panel and the queue. The reasons:
  - the robot is dormant;
  - the drill head is missing;
  - no route is confirmed;
  - the basin is not dug;
  - the rockfall is not cleared;
  - inputs are missing, listed by name.
- **Route validation is written out per segment and per anchor.**
  - A segment longer than 24 m or steeper than 25 % is refused.
  - So is an anchor on ground steeper than 20°, or one near a boulder or inside the ship's area.
  - The route must reach inside the basin ring.
  - The cost and the capacity follow from the route's length and the number of anchors.
- **Pump faults have a cause and a recovery.**
  - At 150 m³ the strainer clogs: clear it, then restart the pump.
  - Running the fabricator at the same time as the pump goes over the 12 kW limit and trips the
    pump: let the fabricator finish, then reset.
- **Essential cargo is recoverable.**
  - The impeller crate (C-4) can always be reached on drivable ground (tested).
  - Delivered crates can be reclaimed.
  - The samples (core and ice) are stored in the lab and survive a reload.
- **The cavity has no objective marker.** The guides are:
  - lamp glints on the walls;
  - scrape marks;
  - the drill head's intermittent ping (an HUD pulse every 3 s).
  The ledges are one-way down. The way out is a ramp along the north wall, then a short lip.
  The cold drains charge ×1.6, and the HUD shows what the trip home needs.
- Save format version 2. Version-1 saves load with Chapter 2 state empty. When JSON turns ints
  into floats, the number types are treated as compatible. Without that, a reload reset the job
  ids and made duplicate ids.

### Verification
- `tests/test_runner.tscn` runs 121 headless checks; all pass. The Chapter 2 checks cover:
  - job phases;
  - a missing impeller that waits, then recovers after the crate is reclaimed;
  - invalid routes (through the ship, too long, short of the basin, through a boulder);
  - the clog and the power trip, each with its recovery;
  - a save during a queued job followed by a reload (materials used once);
  - crate reachability;
  - loading version-1 saves.
- `tests/playthrough_ch2.tscn` (70 checks, all pass) plays the whole chapter in a real window
  with simulated input and takes screenshots c2_01–c2_19:
  - the survey and the bore;
  - the cavity descent and the ramp return;
  - towing;
  - the route view;
  - resting;
  - the pump faults and the lake;
  - the chapter card.

- `tests/playthrough.tscn` (Chapter 1) still passes: 51 checks.
- Fixes found by the rendered run:
  - after clearing, the rockfall no longer takes focus from the intake strainer;
  - the passing heavy unit no longer takes focus from the pump switch (`focus_bias`);
  - the WORK panel no longer covers the radio box;
  - the lake grows from the basin centre to its real shoreline;
  - the construction view no longer draws boulders outside its frame;
  - the cavity has a soft suit glow around E-1.

### Still to check on a real machine
- How the cavity reads: is it too dark, and are the glints and ping clear enough without a marker?
- How the heavy unit's activity animations look, and how the dust looks while drilling.
- How placing anchors in the route view feels with a mouse.
- How the lake looks as it fills, and the pipe's look along the valley.
- Pacing: how long the jobs take with and without resting.

### Playtest feedback (Chapter 2, round 1)
- **Fixed: stuck on the entrance shelf after climbing the lip.** A guard along the shelf's south
  edge also covered the corner above the lip, cutting it off from the exit. The guard now stops
  where the corner joins the shelf. The rendered playthrough now drives from the lip to the exit
  instead of teleporting.
- **The test bores were redesigned.** Earth no longer hands over three fixed survey points.
  - It marks a **prospect zone**: a staked, dashed ring, 10 m in radius.
  - Inside it, the player drives around reading a live surface moisture index and picks **three
    bore sites**: at least 6 m apart, on ground under 12°.
  - Each site queues its own test bore. All three come up dry.
  - Each core is collected from the tray beside its hole.
  - The readings depend on how close a site is to the hidden hollow, which runs from the ravine
    gap into the zone. The bore with the strongest echo is the one to scan.
  - The probe goes to the closest point on the hollow's line, so where the player drilled shapes
    where the drill head is lost.
  - The seeded rock layout is unchanged. Rocks that fell inside the zone are dropped after their
    random values are drawn, so every other rock stays where it was.
- **New heavy unit model.**
  - Tracks with turning road wheels.
  - A yellow hull with an engine deck, exhaust and a sensor head with a spinning lidar.
  - A folding lattice drill mast that stands up over the hole.
  - A rotary head that slides down the mast, adding rods from a side rack.
  - The bit at the foot of the string.
  - Hydraulic outriggers, a rear dozer blade, a core tray, lamps, a beacon and a status strip.
  - Effects: dust and cuttings while drilling, vapour while cooling, exhaust while working.
  - The unit turns so the mast is over the hole.
  - Folded, the unit still fits the cargo bay door.
- **The cavity is sculpted rock instead of boxes.**
  - The rock is one height-shaped surface: broken ledge drops, jagged walls rising from each
    level, a crevasse between the ledges and the ramp, mineral banding and frost toward the ice.
  - Added stalagmite clusters, stalactites under rock lips, ice crystals, frozen puddles, pebbles,
    rubble and a few solid boulders.
  - The walkable surfaces follow their unchanged collision within a few centimetres.
  - Lighting: soft cold fill lights and a dim directional light, so the shapes read.
- Verification after this round:
  - `test_runner`: 125 checks pass.
  - `playthrough_ch2`: 74 checks pass. It now covers picking three bore sites in the zone, and it
    drives from the lip to the cavity exit.

### Playtest feedback (Chapter 2, round 2)
- **Landing intro reworked.**
  - New lander look, shared with the wreck outside:
    - a light ceramic hull with a dark heat-shield belly, so it stands out from the sand;
    - slate panels and orange safety stripes;
    - cabin windows and a dark canopy;
    - a thrust frame with four metal bell nozzles and a glowing throat;
    - swept fins, radiators, and legs with braces, shock sleeves and broad foot pads;
    - the name HALCYON-3 on both flanks.
  - Engine flames: blue in space, orange in the air.
  - Trails: a fire trail during entry and a smoke trail during the descent.
  - Touchdown and impact:
    - sand blown up just before touchdown, and a flare as the ship lands;
    - on impact: a dust burst, thrown debris, a shockwave ring, a light flash and camera shake;
    - the hull bounces and skids, with sparks and ploughed sand;
    - afterwards the wreck keeps smoking from the stern.
  - The ground camera starts low beside the trench and dollies round to the resting wreck.
  - With reduced motion or reduced flashes on, these effects are toned down.
- **Comms monitor.** Earth transmissions open as a full-screen video call:
  - **Main feed:** the person speaking, with their name, role and location on a coloured plate.
  - **"On the channel":** a card for each participant. The active one is lit and marked
    "▶ SPEAKING".
  - **Transcript:** every earlier line, with the speaker's name in their colour.
  - **Telling speakers apart:** each person has a different drawn face as well as a colour.
    - VESTA is a ring-and-core emblem.
    - E-1 is its robot head.
    - Voss has a headset.
    - Oduya has a beard and glasses.
  - The short radio subtitles in the HUD also show a small portrait, name and role.
- **Main terminal model.**
  - A console with three screens and a backlit keyboard deck.
  - Two server racks with blinking LEDs.
  - VESTA's turning emblem, and a floor light strip.
  - The terminal menu is dressed as the console's big monitor.
- **Charging cradle.** A round docking pad with glowing guide rings, a charging tower with a level
  meter, and an arm with a light over the pad. Charge sparkles and "CHARGING n%" show while docked.
- **Biology hall.** The single dry aquarium is replaced by a locked hall east of the main deck:
  - four aquariums, including a tall column tank, and six terrariums on two benches;
  - a sealed glass door with a red lock light;
  - the door interaction (`aquarium` id) now describes the hall. The hall is ready for a later
    chapter.
- **Heavy unit leaving the bay.**
  - The outer bay wall was a solid box: the opening in the wall was only painted on.
  - The wall now has a real 4.2 m × 3.8 m opening, and the door lifts clear of the unit
    (3.54 m tall).
  - The unit is parked nose-first toward that door, so it drives out forwards.
  - Outside, its path goes round a corner of a keep-out box around the ship instead of straight
    through the hull (`Works.next_waypoint`).
- Verification after this round:
  - `test_runner`: 128 checks pass. New checks: the heavy unit's path round the ship.
  - `playthrough`: 51 checks pass.
  - `playthrough_ch2`: 74 checks pass.
  - `preview --part=intro` and the new `--part=ship` render the landing, the console, the cradle,
    the biology hall, the unit leaving the bay, the terminal monitor and the comms screen.

### Playtest feedback (Chapter 2, round 3)
- **Science wing replaces the locked biology hall.**
  - A powered door in the main deck's east wall opens once auxiliary power is on (`ShipLayout.SCI_DOOR`).
  - **Science hall:**
    - The laboratory moved here (`ShipLayout.LAB`). It has a bench with a microscope, a
      centrifuge whose rotor spins faster while samples are analysed, a spectrometer, a moving
      robot arm and a fume hood.
    - On the wall: the analysis screen and a reagent shelf. The screen lists the stored cores
      and ice.
    - A sample fridge shows those samples as vials.
  - **Hologram table:** a turning globe, a ring and a core column.
  - **Tanks:** three aquariums along the east wall, and three terrariums on a bench along the
    glass partition.
  - **Grow room** behind the glass partition, for growing plants inside the ship at first:
    - two three-tier hydroponic racks of seed trays;
    - grow lamp bars, on standby;
    - an empty water tank piped to the racks;
    - the seed bank.
  - The grow room stays locked ("needs water") for a later chapter. Its door interaction is
    `grow_room`.
  - Save positions inside the hall are valid once power is on.
- Verification after this round:
  - `test_runner`: 128 checks pass.
  - `playthrough`: 51 checks pass.
  - `playthrough_ch2`: 74 checks pass. It stores the samples at the lab in the science hall.

### Playtest feedback (Chapter 2, round 4)
- **The dry basin was not readable.** Players saw a big flat patch with an "EXCAVATE" flag and
  did not know what it was.
  - From the water briefing on, the basin now has a ring of blue-pennant stakes where the shore
    will be, and a large "DRY BASIN — future lake" sign over it.
  - The dug floor is a dark soil patch that hugs the ground and grows with excavation, instead
    of a flat disc that was hidden under the bowl.

## Chapter 3 — "Something Green"

- **Habitat simulation** (`scripts/autoload/habitat.gd`, autoload `Habitat`, saved under `habitat`):
  - Seven named shore patches (North Shore, Inlet Flats, West Shelf, South Bank, Spoil Lee,
    East Flat, Far Dunes), joined by edges. Each has base moisture, wind exposure, glare and a
    radius.
  - Moisture = lake dampness (scaled by how full the lake is) − glare + drip water (by the share
    of demand met) + hand water (decays over 6 h) + Dewfan shade. Exposure = wind − Shelterbrush
    cover here and in neighbouring patches.
  - Species: Dewfan (tough, folds in harsh light 10:30–16:30, holds moisture), Shelterbrush
    (needs damp ground, cuts wind in layers), Veilbloom (rare, needs shelter and steady water,
    never spreads).
  - Plant states: seedling (until watered), thriving, stressed, dry, recovering. A plant short of
    water or exposed beyond its tolerance counts dry minutes after a starter grace period; past
    the recovery window (relaxed 6 h, standard 4 h, hard 2 h) it loses a share of its cover per
    minute (×0.5 / ×1 / ×1.6). Back in good conditions it recovers at half growth.
  - Spread: an established, thriving common plant can seed a neighbouring patch, only where the
    plant can live there. Random rolls come from the habitat's own saved random state, in fixed
    5-minute steps run from `Works.step`, so the same save gives the same shore.
  - Drip irrigation: a 5 L/min manifold (0.5 L/min to the ship tank first). Branch demand grows
    with plant cover. When branches ask for more than that, water is shared by priority × demand
    and never exceeds capacity; valves can be closed. Drip tape reaches 34 m.
  - Greenhouse Veilbloom (8 h under lamps while the tank is fed), the rover (scheduled → landed →
    active, follow flag, cargo, saved position), the first-survey snapshot and comparison lines.
- **Mission** (`scripts/autoload/chapter3.gd`, autoload `Chapter3`): objectives derived from
  state; Earth dialogues with a new speaker, Dr. Mei Sato (botany, own portrait); ground samples →
  lab comparison screen → planting with suitability in the prompt → canister and hand watering →
  manifold job (heavy unit, `install_manifold`) → drip branches → grow room opens → Veilbloom sown
  → rover lands at the next 06:30 → unpack → pot → load at the ramp pallet → plant out at a
  suitable flag with the rover alongside → scheduled manifold airlock 45 min later → first spread
  → scan it → Earth verifies → `chapter3_complete` and `checkpoint_ch3`.
- **World**: `Ch3Props` (survey flags, plants drawn from the simulation with unfolding leaves when
  watered, folded Dewfan at midday, dry/stressed tints, green ground patches, manifold with status
  label, drip lines round the shore, feed line, water point, loader pallet, landing pod with
  parachute, six-wheel rover that follows and pitches with the ground). Rocks are kept off the
  shore places.
- **Ship**: the grow room door slides open when the tank is fed; the tank shows water; grow lamps
  brighten; nursery tray shows the Veilbloom growing; seed bank interaction.
- **Time**: terminal "Rest until morning" (reserves and forecast before, ×240 time, a summary of
  jobs, lake, greenhouse and every patch afterwards; stops early at a fault).
- **Map**: layers 1–4 — greenery, water (moisture and drip supply %), wildlife (none yet),
  comparison with the first survey.
- **Terminal**: "Irrigation & shore" page with valves, priorities and patch readings.
- Save format version 3; version-2 saves load with an empty habitat.
- Dev menu: "Chapter 2 complete (start Chapter 3)".
- Automatic pump (from the botany briefing on): it restarts below 90% of the lake target and
  rests above 130%, so the shore is not left dry while the player is away.
- The basin sign, map label and scan text read "First lake" once there is water in it.
- Checks: `test_runner` 197/197; `playthrough` 51/51; `playthrough_ch2` 74/74;
  `playthrough_ch3` 41/41 (17 screenshots, software rendering at 1280×720).
- Known: around the lake the map is crowded at whole-valley scale (shore flags, manifold,
  rover and old crate rings overlap). A zoomed shore inset would help.

## Feedback round — base, map, rover, plants

- **Entry and exit**: outside, the ramp now meets an airlock collar that stands proud of the hull,
  with a lit interior. Its hatch slides up as E-1 comes within ~11 m of the ramp foot and closes
  again when it drives away. Fades are shorter (0.16 s out, 0.28 s in), and the terrain meshes are
  computed once on a worker thread at start-up and reused (the first trip outside no longer waits
  for them; later trips reuse the cached meshes).
- **Map**: ground E-1 has not seen stays dark (a 64×64 explored grid saved in `seen`, revealed
  within 24 m of E-1's tracks, rebuilt from the trail for older saves). Landmarks, clues and
  planting patches appear only once seen. Distinct icons, labels on dark pills nudged apart so
  they do not overlap, a legend drawn with the real icons (only for what is on the map), a north
  arrow, a 50 m scale bar and a faint 50 m grid.
- **Cargo pad**: the loader pallet became a steel cargo pad beside the ramp foot with a hazard rim,
  a beacon and a roller conveyor from the hatch. The first time E-1 sees the potted Veilbloom it
  rolls down the belt onto the pad.
- **Rover R-2**: new model (sloped nose, headlights, visor, rocker beams, fendered wheels, mast
  camera, whip antenna) and a two-link folding arm (IK, gripper fingers). Loading: the rover drives
  beside the pad, unfolds the arm, grips the pot and sets it on its bed. Planting out: it lifts
  the pot off the bed and sets it down at the site. When E-1 goes inside, a following rover parks
  in its painted bay on the other side of the ramp.
- **Plants**: Dewfan is a rosette of tapered, arching leaves with a young inner whorl; Shelterbrush
  a dense mound of rounded clumps with wiry seed-tipped twigs; Veilbloom a curved stem, two leaves
  and a drooping glowing bell. All sway in the wind (off with reduced motion) and pop in with an
  elastic grow. The ground under a patch is a soft moss carpet speckled with sand that fades into
  the ground (transparent edge, no hard rim).
- **Starters in the lab first**: after the comparison, E-1 sows Dewfan and Shelterbrush in the lab
  propagator (two trays under a clear lid and a pink lamp). They germinate for 45 game minutes
  (counts as a job for "Rest until jobs finish"), then E-1 collects the seedling trays and plants
  them at the shore.
- **Ship interior**: the grow room is twice the size (x 8.3–18.6, z 0.8–8.6) with two long racks and
  wide aisles, painted aisle lines, three garden beds that fill in once there is water, the tank,
  a potting bench and the seed bank in an east bay. The west block behind the shutter is now a
  12 m garage with the heavy unit's own painted stall and charging post, plus a separate cargo hold
  (numbered floor slots for crates, a parts rack) through a wide opening, so crates never take
  the heavy unit's place. The work area is a proper workshop: steel bench with drawers, vice,
  fabricator with a glowing build plate, work lamp, red tool cabinet, parts bins and a marked zone.
- Checks: `test_runner` 210/210; `playthrough` 51/51; `playthrough_ch2` 74/74; `playthrough_ch3` 45/45.

## Feedback round — longer chapters (part 1)

- **Deeper cave**: east of the cavity floor a sloping passage leads down to a lower hall
  (`Cave.DEEP_Y`, colder: drain ×2.3). Teal crystal prisms beside a dark ore seam (scan/E: journal
  reading, hint for the future mine) and a frozen ice stream with a meltwater trickle, cascade and
  sink. Chalk arrows, stalagmites, icicles, lights.
- **Pipe route**: the Long Dune (`Terrain.ridge`) west of the basin rises above `Works.LIFT_MAX`
  (2.6 m over the intake): segments over it are refused ("too high to pump over"). Its saddle is
  blocked by four boulders; a route through it queues `clear_boulders` (needs the drill) before
  the pipe goes in. The construction view draws the crest, the saddle and the boulders.
- **Lake care**: slower pump (14 m³/min); after the first clog silt builds up in the strainer
  (warning at 80%, clog at 100%; "clean the strainer" resets it). Evaporation by daylight,
  strongest at noon, none at night.
- **Day/night**: `Habitat.is_night()`; no growth at night, drying at half speed; planting and
  planting-out refused in the dark with time to sunrise; colder outside at night (drain ×1.5,
  HUD cold panel); Dewfan folds, Shelterbrush huddles, Veilbloom glows brighter.
- **Stuck at the cargo pad**: the tilted conveyor collider was a wedge E-1 could get trapped under
  (probe: zero movement in all 8 directions beside the ramp). It is now an upright wall that stops
  short of the pad, and the narrow wedge between the ramp's east edge and that wall is filled.
- **Safety net**: the pause menu has "Stuck? Move E-1 to a safe spot" (ramp foot outside, cave
  entry, start spot aboard); time, charge and progress are kept.
- **R-2 bay**: a call post beside the bay parks R-2 there (it drives in and waits) or calls it out
  to follow again.
- **Garage**: the broken MX-3 mining unit (teaser); design of the mine/furnace chapter in
  `docs/FUTURE_CHAPTER.md`.

## Feedback round — longer chapters (part 2)

- **Lake balance**: evaporation was 0.6 m³/min (~860 m³/day); with the strainer now silting up, a
  stopped pump emptied the lake overnight and killed the shore. Now 0.12 m³/min (~170 m³/day), and
  the rest summary warns when the pump is stopped or the strainer is nearly full.
- **Storms** (`Weather` autoload, state in `GameState.data["weather"]`): first forecast 90 min after
  Earth verifies the shore, then every 30–50 h. Forecast 4 h ahead, 90 min of storm (drain ×2.5,
  dust particles, fog, dim sun). Preparation checklist in the objective; aftermath report in the
  journal; repairs (sand drifts on the pipe cut its capacity 30 % each, broken survey flags read
  nothing, covers off, pump reopened, filters cleaned).
- **Chapter 3 continues** after the first survey: nursery trays in the lab; Saltcress (unlocked at
  verification) and Glowmoss (with the far-bed plan); far beds Gravel Fan and Crater Rim; the relay
  job (`install_relay`) and its 1.6 L/min cap; goal 40 % of the survey ground (`Habitat.GOAL`),
  then a daylight final survey of every green bed; dialogues `ch3_far` and `ch3_final`. In tests the
  goal takes ~50 game hours, 9 trays and 2 storms.
- **Ship parts side task**: five parts (`Chapter3.PARTS`) with beacons; R-2 lifts them (arm
  animation), unloads at the cargo pad, the work area salvages each (alloy, polymer, boards) with a
  journal note. All five: flag `ch3_parts_salvaged`, the core frame is kept for the MX-3.

## Chapter 4 — Deep Iron

- **`Chapter4` autoload** (state in `GameState.data["mine"]`): routing before Chapter 3/2 in
  `Mission`; objective chain, scan readings, map markers, storm hooks, job hooks.
- **MX-3 repair** (`repair_steps()`): core (fab `fab_mx_core`), motor (crate C-7), track (robot job
  `mx_track`: the heavy unit lifts the machine with strops), temporary drum (`fab_temp_drum`), ram,
  test. `MiningUnit` shows every stage (lamps, tarp, motor housing, boom, drum).
- **Survey**: three stakes, echo from the distance to the vein, quality from their spread; Earth
  approves the rust outcrop; the journal gets a cross-section.
- **Mine**: head-frame (robot job `build_headframe`, staged model), drift in stages (supports
  needed for stage 2, sand after storms), chute → R-2 (6 ore) → loader → hold.
- **Furnace room** (`Ch4Interior`) in aux engineering: sealed door until Earth's talk, induction
  furnace (40 min per ingot, ×1.6 at night, paused in storms), casting table with moulds (beams,
  cutter drum, plates), stock racks.
- **Windbreaks** at the far beds halve storm exposure and replace the covers there.
- **Fallback**: a cargo rack can be stripped at the work area (3 times) when stock is short.
- New save slot `checkpoint_ch4`.
- Tests: `test_runner` covers the whole chapter; new `playthrough_ch4`.

## Feedback round — paths, garage, covers, pod

- **Path finding** (`Pathfinder`, grid A* with 1.2 m clearance): the heavy unit, R-2 on orders and
  the MX-3 route round plants (planted beds), the lake, rocks, the ship, the outcrop and the
  head-frame; if the straight line is blocked they take the shortest free path, and replan when the
  goal moves. `Works.path_blockers()` / `Works.next_waypoint()`.
- **Garage door**: a roller shutter with amber lamps on the ship's flank (`ShipModel._garage`).
  It rolls up while the heavy unit drives in for a storm (7 s eased drive pad → door → bay), and
  while R-2 goes in or out.
- **Bed covers**: E-1 throws a white bundle that lands, springs open into the dome and pegs down;
  after the storm it folds up and hops back.
- **MX-3 model** rebuilt: crawler tracks, armoured body, chain conveyor, gathering apron, boom with
  rams, spiral-pick cutter drum, scrubber, cable reel, beacon; every repair stage still shown.
- **Landing pod**: three supply crates inside (alloy ×2, polymer ×2, boards ×1). R-2 lifts them out
  with its arm, the loader unloads them to stock; then the empty pod is cut up by the heavy unit
  (`salvage_pod`: alloy ×2, polymer ×1) and leaves a scorch ring.
- **R-2 storm drill** (`Weather`): on the forecast R-2 drives home by itself and parks in its own
  painted spot in the garage; after the storm it drives back out to its bay.
- **Pipe crossing**: R-2 lifts and pitches over a laid pipe instead of passing through it.
- Tests: `test_runner` `_drills()` section; visual preview `tests/preview_drills.tscn`.

## Feedback round — foundry module, head-frame build, R-2 call

- **Foundry outside** (`FoundryModule`, built by `Ch4Props`): after the ferrolite talk Earth sends a
  prefabricated module. Robot job `foundry_pad` levels a pad at `Chapter4.FOUNDRY_SITE` (57, 9);
  `DROP_DELAY` minutes later the module lands (flag `ch4_foundry_landed`, parachute descent
  animation when E-1 is near); robot job `foundry_hookup` bolts it down and lays the power cable to
  the ship (flag `ch4_foundry_ready`). The module sits on a base tilted to the ground's slope; from
  outside it is closed, inside the roof and upper south/east walls hide. Furnace with stack and
  smoke, gantry crane, casting table, moulds, quench, stock racks, and an ore hopper on the east
  wall (`foundry_hopper`: R-2 tips ore in directly). Path blocker r 5.6 once landed.
  The interior foundry room and its door in the hold were removed.
- **Head-frame build animation**: footings drilled, beams swung up on a cable from the heavy unit's
  mast with a hook block, weld sparks and glow.
- **[R]** calls R-2 to follow / wait from anywhere outside; R-2 follows on its own after loading ore,
  crates or parts. The storm drill restores follow afterwards.
- **Automatic pump and the fabricator**: in automatic mode (from Chapter 3) the pump now pauses
  while the fabricator needs the power and restarts by itself afterwards, instead of tripping its
  breaker and staying off until reset by hand. A trip left over in an older save clears itself.
- **Ore goes straight to the foundry**: Earth's foundry talk now follows the first cut (the MX-3's
  sensor log), not the first haul. The ore waits in the chute until the module is set up, then R-2
  takes it from the chute to the foundry hopper next door; no more detour through the ship's hold.
  (The cargo pad still accepts ore.)
- **Low lake objective** (all chapters, from the first full lake on): when the lake drops below 60 %
  of its target and the pump is not filling it, the objective panel says so first and what to do:
  clear the strainer, reset the pump after a power trip, start the pump, or wait for the fabricator
  (automatic mode). Not during a storm or its warning. `Chapter3.low_lake_objective()`, called from
  `Mission.objective()`.

## Stage 1 polish — opening, ship, lab, workshop, less text

- **Title menu** shows the save's chapter name and objective; the subtitle no longer speaks of
  chapter 1 only (`GameState.CHAPTER_NAMES`).
- **Opening**: starts in high orbit at the colony ship *Meridian* (two thousand colonists asleep);
  the settlement lander unclamps from its cradle, fires its engines and drops toward the planet,
  then the old approach and storm landing follow. About 34 s; Skip still works (`intro.gd`).
- **Meridian in the sky**: two passes a day the colony ship crosses the top of the screen outside
  (`hud.gd meridian_pass()`); the first sighting gets a line from VESTA explaining that Earth's
  deliveries come down from her.
- **Ship outside matches inside** (`ship_model.gd`): one elliptical fuselage over the deck, a
  hangar block at the stern over the garage and hold, a glass greenhouse over the grow room. The
  garage door is in the hangar's **south** wall, both outside (`ShipModel.GARAGE_DOOR`) and inside
  (`ShipLayout.OUTER_DOOR_X`), so the isometric camera always sees it. Collision and the robots'
  keep-out area follow the three footprints (`Works.SHIP_KEEP_OUT`, `Works.in_ship()`).
- **Plant catalogue**: the holo projector in the science hall ([E] "Plant catalogue") lists every
  species Earth has sent with its Latin name, what it does, its traits, where it grows, and a turning
  3D model by day or by night (`PlantCatalog`, models in `PlantModels`). Saltcress and Glowmoss now
  have their own models (they were invisible outside before).
- **Workshop**: an open-frame printer whose head traces layers while the part grows, a robot arm
  welding a motor housing on a jig, a welding cart with gas bottles, tools on the cabinet and a job
  screen. Working at the bench speeds everything up for a few seconds.
- **Machines answer [E]** (`world.on_action(id)` from `main.gd`): lab analysers race, the seed bank
  drawer slides out, the nursery tray mists and shows the model of the species it raises, the pump
  switch lever throws with the pump.
- **Less text**: the objective panel keeps the title; its hint shows for 12 s when the objective
  changes and then folds away. Prompts and refusals show their first sentence. Warnings and good news
  stay 10 s or more, repeats are dropped, at most three toasts with plain notes making room first.
- **Map** zooms to the ship, E-1 and every known place; unexplored ground is shaded, not black.

## Lab choice and title scene

- **Lab: choose what to grow.** Once the samples are compared, [E] at the lab opens the plant
  catalogue. With an empty nursery tray it opens in choose mode (`PlantCatalog.pick_mode`,
  signal `picked`): browse the unlocked species and press *Grow this in the nursery tray*.
  `Chapter3.tray_choices()` lists what fits the tray (Veilbloom is grown in the grow room);
  `Chapter3.next_tray_species()` is marked ★ and listed first. `Mission.act("lab", {"species": k})`
  sows a chosen species, `{"auto": true}` sows the suggested one (used by tests).
- **Title scene** (`TitleBackdrop`): a live 3D view of the ship in the valley at dusk, stars and
  the Meridian crossing the sky, the camera slowly swinging. It follows the save: from chapter 2 the
  lake, from chapter 3 the plants grown so far.

## Chapter 5 — Canopy

### Structure
- `Chapter5` autoload (`scripts/autoload/chapter5.gd`): flags, objectives, prompts and dialogue for
  the chapter; state in `GameState.data["canopy"]` (pits, second lake, flow, glassgrass cuttings).
- `Habitat` gains four patches (West Grove, Low Grove, Bend Grove, Low Shore) that open with chapter
  5, five species (Parasol, Spire, Glassgrass, Shadefern, Hushcap), shade and a valley-wide green
  measure (`valley_percent`, weighted by patch area).
- `Works` gains two heavy-unit jobs: `dig_pit` and `cut_channel`.
- Terrain: a lower hollow south of the first lake (`Terrain.LOWER`); `Ch5Props` draws the shimmer,
  pits, the spillway channel in stages, the second lake and its flow.

### Decisions
- Trees go only into planting pits (1 plate each): a reason to keep the foundry running.
- Understorey needs shade (Parasol cover ≥ 0.3 in the patch). A Parasol adds moisture; a Spire
  lowers exposure for its own patch and its neighbours.
- The spillway only takes water above the first lake's target, so the first lake never runs dry
  because of it; the automatic pump keeps filling while the second lake wants water.
- Glassgrass is native and spreads 2.5× faster than other species; it does most of the greening
  in the background, trees and understorey add the rest.
- The 50% goal counts all 13 patches by area, so the new groves have to be planted.

### Verification
- `test_runner`: the full chapter (shimmer, study, cuttings, pits, plate shortage, tree refusing
  ground without a pit, drip branch, spillway, second lake, moisture on its shore, shade,
  understorey refusing open ground, Spire windbreak, goal, save/reload, final call).
- `playthrough_ch5`: rendered route through the whole chapter with screenshots.

## Chapter 5 follow-up — wild growth, Mirrorleaf, spillway rework, bridge

- **Wild** autoload (`scripts/autoload/wild.gd`): free planting with [E] on open ground (Explorer
  `interact_ground`), plots in `GameState.data["wild"]`, logistic growth on the nearest patch's
  moisture and wind, slow seeding from plots and patch rims that leans toward green neighbours so
  patches bridge together. Counted in the valley share. Drawn by `Ch3Props._sync_wild`.
- **Mirrorleaf** (aquatic pioneer): planted in lake shallows (depth 0.06–1.3 m), not at flags.
- **Lower hollow**: lobed outline (`Terrain.lower_shape`), floor levelled before dishing so every
  water level gives one smooth shoreline; lake mesh follows the real contour (UV-based water shader).
- **Runnel** (`Terrain.GULLY`): a dry cut from under the first lake through its south rim to the
  hollow, so the spillway visibly draws from lake one and falls into lake two. The spillway is one
  swept, vertex-coloured mesh with a scrolling flow ribbon that ends at the lake surface (spray there).
- **Current**: `Chapter5.current_at` pushes E-1 downstream and toward the nearer bank (`knock`).
  The channel is a wall of path blockers for the heavy unit except at the bridge.
- **Bridge** job `build_bridge` (3 plates): abutments, deck, ramps with colliders, rails; the heavy
  unit stands on it via `Chapter5.deck_lift`.
- Foundry exterior cleanup (pad stripes only during build, smaller flush labels and roll-up drum).

## Stiltpalm — a desert palm

- Species `stiltpalm` (Habitat): `tree`, `sand`, `seeds`; need 0.05, takes any wind, slow rate
  (about two game weeks to full size). Not in `Chapter5.TREES`, so no planting pit.
- Sand plants get a moisture floor (0.12) and an exposure cap (0.85) both in patches
  (`Habitat.moisture_for` / `exposure_for`) and on open ground (`Wild.env_for`), and are not
  refused as "too far from water". Palms keep 3.2 m apart and self-seed a few metres away.
- Model (`PlantModels.stiltpalm`, 14 m at scale 1): stilt roots, ringed S-curved trunk, a stray
  mid-trunk tuft, drooping teal-to-rose fronds, twisted spike, glowing seed lanterns.
  Height follows cover (`Ch3Props.palm_scale`); a stand at a patch shows up to five palms.
  Trunks have colliders; wild palms are path blockers for the heavy unit.

## Performance, side objectives, spillway mouth

- **Lag**: a grown valley drew 4,500–8,500 meshes a frame (every plant and machine was dozens of
  small parts). `PlantModels.build` now bakes each plant into a few meshes (`PlantModels.bake`:
  plain materials become vertex colours, one mesh per roughness/metal; glowing or see-through parts
  keep their own material). `Build.merge_static` merges sibling leaf meshes that share a material
  in the heavy unit, MX-3, ship, foundry and irrigation, leaving alone anything a script holds,
  any named node and anything with children. About 1,500 draw calls in the same scene.
  `Ch3Props` checks bed signatures every 0.15 s instead of every frame; `Works.next_waypoint` hands
  the pathfinder its blocker list only when the list changed.
- **Side objectives** (`Mission.side_objectives` → `Chapter5.side_objectives`): shown under the
  main objective in the HUD. The bridge can be ordered while the trees grow; the Stiltpalm is
  an optional line until the first one is planted.
- **Spillway mouth**: the lining and flow ribbon start at the first lake's visible shore and flare
  over their first 2.8 m; the channel rebuilds when the first lake's level changes. Runnel banks
  are gentler (0.34 m/m plus a little curve) and blend into the ground with a smooth minimum.
- **Bridge** moved down the channel (`BRIDGE_U` 0.62), clear of South Bank and Spoil Lee; its label
  sits over the crossing.

## Expedition archive (journal with pictures)

- VESTA's status lines (`Mission.say` with speaker VESTA) are shown as they happen but no longer
  logged; old saves keep them, the view hides them (`JournalView.shown`).
- Every discovery note (`kind == "note"`) gets a picture: `Main._on_journal_added` waits for the
  scene to settle (no fade, a world on screen), hides the UI for one frame, grabs the viewport and
  saves a 640×360 JPEG under `user://snaps/<campaign seed>/<entry id>.jpg` (`Snapshots`). A short
  shutter flash and a note in the HUD follow. Skipped when headless.
- The picture is taken with its own close camera (`Main._snap_camera`), one of three styles picked
  from the entry id: through E-1's lens (viewfinder brackets and a record dot drawn on the image),
  over its shoulder, or a low shot of E-1 with the place behind it. Indoors always the lens.
  Floating 3D labels are hidden for the shot.
- The journal view ("Expedition archive") lists entries newest first with the picture beside each
  discovery; clicking a picture opens it large. Filters: All, Discoveries, Radio.

## Potted tree saplings, bridge crossing

- Tree saplings grow longer in the tray (`Chapter3.SAPLING_MINUTES`: Parasol and Spire 240 game
  minutes, Stiltpalm 300; `Chapter3.grow_minutes`). Potted species (`Chapter3.POT_TREES`) do not go
  into E-1's hands: when ready, [E] at the lab sets `tray.pot = "pad"` and the pot rolls down to the
  cargo pad. [E] at the pad with R-2 within 9 m sets `pot = "rover"` and the rover's cargo to
  `"tree"`. Planting (grove pit or open sand) needs R-2 within 8 m (`Chapter3.pot_problem`);
  afterwards the bed is cleared (`Chapter3.pot_planted`). While R-2 carries a tree it takes no
  parts or ore.
- Pots (`Ch3Props._pot`): Stiltpalm in a banded sand urn; Parasol and Spire in a ferrolite tub
  with a copper rim and orange straps. The lab shows the pot under the growing sapling.
- The water hazard measures depth from where E-1 stands and is off on the bridge
  (`Chapter5.on_bridge`), so crossing no longer warns or slows E-1. The first lake's depth no
  longer reaches into the spillway runnel beyond its shore (`Works.lake1_radius`).
- Mirrorleaf seeds a little more readily (same boost as native species).

## Chapter 1: cradle repair, hull survey, hand-over-hand climb

- The cradle's feed lead is burnt at the start (`Mission.cradle_ok()` false until `CRADLE_FIXED`;
  old saves past the ramp count as repaired). After VESTA wakes: spare lead at the workshop
  (`SPARE_LEAD`), [E] at the cradle (`CRADLE_FIXED`), charge to 90% (`Mission.check_charge`, called
  while charging, raises `CHARGED`); the ramp waits for `CHARGED`. The interior shows a melted stub,
  a charred loose end, a spitting spark and "CRADLE FAULT" until the new copper-sleeved lead is in.
- Outside, before the antenna hunt: four hull damage points (`Mission.HULL_POINTS`, spots in
  `Mission.HULL_SPOTS`): buckled nose leg, scorched north flank, torn antenna cable, engine bells.
  Each adds a discovery note (with a snapshot); all four raise `SURVEYED`. The Meridian call waits
  for the survey. `dev_jump` sets the new flags.
- Climbing (`Explorer.climb`): wall segments go hold by hold (about 0.5 m each: reach, pull,
  short hang), arms alternating (`ExplorerModel.set_climb_reach`), a small sway and a clunk per
  hold; at the top both arms pull E-1 up and over the lip.

## Cave water, sample vials, landing crates, cave mouth, [B] callout

- No ice on a scorching planet: the cavern's "sheltered ice" is now a **dripping seep**
  (`CaveWorld._build_seep`): wet flowstone under the overhang, stalactite tips where drops swell,
  fall and ring a rimstone pool (`_update_drips`, `drip` sound). The deep hall's frozen stream is
  an **underground river**: dark clear water with a fast surface, a waterfall out of the back
  wall with spray, wet banks, a `water_loop` sound that grows as E-1 nears it. Action ids and
  flags (`ice_sample`, `ice_stream`, `Chapter2.ICE`) are unchanged so saves keep working; all texts
  (labels, journal, VESTA, Oduya, lab, works panel) speak of seep water and the river.
- Sample animation (`ExplorerModel.sample(kind)`, `"anim": "sample"` + `"sample"` in the act
  result, `main._do_sample` locks controls while it plays): the right arm unfolds with an empty
  vial; "drip" lets four drops fall into it, "river" dips and fills it, "crystal" clips a teal
  shard in; the vial caps and glows, the arm folds and the vial goes into the lit back compartment.
- Cargo crates exist from the landing (`Ch2Props.build_field_crates`, also built by the exterior
  in Chapter 1): tilted, half dug in, each with a skid furrow toward the ship. Scan-only until the
  ship asks for them. Towing (`Exterior._tow_drag`): ×0.5 speed, down to ×0.35 of that on slopes,
  a heaving pull, extra charge drain; the dragged crate rocks and throws dust.
- The cave mouth is a visible dark arch about 2.9 m wide and 2 m high with damp ground leading in;
  the lintel slab sits back so the iso camera sees the opening. No frost.
- An objective can carry `"key"`: the HUD shows it in a pulsing callout while playing. The pipe
  route objective uses it ("Press [B] …") until the route is confirmed.

## Performance: tiled ground, graphics quality

- Measured (software renderer, so only the ratios matter): scripts take 1–10 ms a frame and no
  nodes pile up over time; the cost was drawing. The exterior drew about 1.2 million primitives:
  the valley terrain (97k triangles) and the 2 m ring around it (135k) as single meshes, about
  5,400 stones and outer rocks in eight MultiMeshes drawn whole, and all of it again for the sun's
  shadow splits.
- `Terrain._tile_arrays`: the valley grid and the 2 m ring are cut into 32×32-quad tiles (shared
  edge vertices, no seams; ring tiles hidden under the valley are dropped), built on the worker
  thread. Off-screen tiles are culled and only near tiles go into the shadow map.
- `Exterior._scatter_tiles`: stones (40 m tiles) and outer rocks (80 m tiles) are one MultiMesh
  per tile.
- `Settings.graphics` (0 Low, 1 Medium default, 2 High) and `Settings.auto_graphics`:
  `Settings.apply_shadows(world)` runs on every world load and on change (Low no shadows, Medium
  sun shadows to 70 m with 2 splits, High as built with 4 splits); MSAA 2× only on High;
  `Settings.detail(n)` scales the stone counts (30 / 65 / 100 %). `Main._watch_perf` lowers the
  quality one step when play runs under 24 fps for 8 s. Playthroughs turn the automatic step off.
- Frame rate in the same software-rendered scenes (before → High / Medium / Low): valley Ch1
  1.1 → 2.3 / 6.4 / 14 fps, valley Ch5 1.8 → 3.4 / 8.4 / 13.4, cave 2.6 → 4.9 / 10.9 / 16.8.
