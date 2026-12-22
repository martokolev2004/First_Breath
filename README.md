# First Breath

A small, cozy terraforming game made in Godot 4. A settlement lander separates from the colony ship
*Meridian* to prepare the ground for the sleeping colonists. A little explorer robot wakes up inside
the crashed lander and has to restore contact with the colony ship in orbit. Plans for later chapters are in
`docs/ROADMAP.md`.

**Current state: Chapters 1–5 ("The Last Signal", "The Dry Bore", "Something Green", "Deep Iron", "Canopy") are playable.**
Chapter 5 is ready for playtesting. Chapter 6 has not been built yet.

All art and audio are generated in code from primitives and synthesised waveforms. There are no
imported asset files.

## After `git pull`: refresh the class list

Godot keeps its list of script classes in `.godot/`, which is not in git. After a pull that adds
new scripts, run the game through `./run.sh` (it refreshes the list, then starts the game), or
refresh it once by hand:

```bash
./godot/Godot_v4.3-stable_linux.x86_64 --headless --import --path First_Breath
```

Without this you get errors like `Identifier "WorldLayout" not declared in the current scope`.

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
| Expedition archive (journal with E-1's pictures) | J |
| Zoom | Mouse wheel, + / - |
| Pause menu (save, load, settings) | Esc |
| Advance dialogue | E / Space / Enter |
| Skip dialogue | Tab |
| Skip cutscene | Space / Esc / Enter |
| Dish alignment | A/D azimuth, W/S elevation, E lock, Esc leave |
| Construction view (Chapter 2, after the water briefing) | B (left click: anchor, right click / Backspace: remove last) |
| Stop resting (time acceleration) | Esc |
| Map layers (Chapter 3): greenery, water, wildlife, compare with first survey | 1 – 4 while the map is open |
| Dev menu (only with `--dev`) | F1 |

The **Controls** screen on the title menu and in the pause menu shows the same list.

## Chapter 1 endpoint

Chapter 1 ends when you **inspect the heavy robot (serial KT-0417-B) in the cargo bay** after the
Meridian transmission. The game then:

- shows a "Chapter 1 complete" card;
- writes the `checkpoint_ch1` save;
- lets you keep driving around the valley.

## Chapter 2 endpoint

Chapter 2 ends when the Meridian **verifies the lake** over the main terminal (after you read the lake
gauge). The game shows a "Chapter 2 complete" card, writes `checkpoint_ch2`, and lets you keep
exploring. The Meridian schedules a rover delivery.

## Chapter 3 endpoint

Chapter 3 ends when the **final survey** (every green bed read by daylight, 40 % of the survey
ground green) is sent from the main terminal. The game shows a "Chapter 3 complete" card, writes
`checkpoint_ch3`, and Chapter 4 begins.

## Chapter 4 endpoint

Chapter 4 ends when the windbreaks stand at both far beds and you **report to the Meridian** from the main
terminal. The game shows a "Chapter 4 complete — Deep Iron" card, writes `checkpoint_ch4`, and the
mine keeps running.

## Chapter 5 endpoint

Chapter 5 ends when trees give shade, the understorey grows under them, the second lake is filling and
**half the valley is green**; then **report to the Meridian**. The game shows a "Chapter 5 complete —
Canopy" card and writes `checkpoint_ch5`. The valley keeps growing on its own.

## Expected playtest route — Chapter 1 (about 15–25 minutes)

1. **Title → New Game.** The title screen shows the ship in the valley; once you have a save it
   also shows the lake and the plants you have grown so far. Pick a difficulty; Standard is the default. Watch or skip the landing (Space).
2. **Inside the dark ship.** Follow the amber floor chevrons to the **AUX POWER** panel and pull the lever (E).
   The lights come on and dust floats in the beams.
3. Use the **main terminal** (E) to wake VESTA. VESTA reports a fault: the **charging cradle's
   feed lead** burnt through at landing, and it will not open the ramp below 90% charge.
4. **Fix the cradle.** Take a spare power lead from the **workshop** parts bins (E), then replace the
   burnt lead at the **cradle** (E): the pad lights up green. Park on the pad until the meter reads 90%.
5. Use the **ramp control** (E). The ramp opens. Drive south down the ramp to go outside.
6. **Valley reveal.** A short shot shows the valley and the Wind Plateau on the horizon. It can be skipped.
7. **Hull survey.** VESTA wants eyes on four damage points before the antenna hunt: the buckled nose
   leg (north side, front), the scorched north flank, the torn antenna cable, and the engine bells at
   the stern. [E] at each; each one goes into the expedition archive with a picture.
8. **Find the antenna.**
   - Press **Q** to scan. You get an approximate bearing north-east (a wedge, not a waypoint).
   - Follow the drag marks and inspect the three debris clues: bracket, cable spool, white shell.
     Each clue narrows the wedge.
9. The antenna sits on a rock step. The face toward the ship is too steep to drive.
   Use the **handholds** at the base (E) to climb: E-1 goes up hold by hold, arms taking turns.
10. At the antenna:
   - **E** braces the mast;
   - **E** again starts dish alignment;
   - aim north-east and high: azimuth about 50°, elevation about 35°;
   - lock when the signal reaches at least 90%. A radio burst plays.
11. **Return** down the gentle scree slope on the east side, then drive back up the ramp into the ship.
12. Use the **terminal**: a transmission from the Meridian (Dr. Amara Voss and Dr. Tomas Oduya, crew awake in orbit) opens on the full-screen comms
    monitor. The person speaking fills the feed with their name and role, and the transcript keeps earlier lines.
    You can play it or skip it.
    It unlocks the cargo bay.
13. Inspect the **heavy robot** in the cargo bay. **Chapter 1 complete.**
14. *Optional save check:* Esc → Save. Quit to the title, then Continue or Load.
    Contact, the antenna repair and the journal stay as they were, and nothing plays again.

An amber arrow points to the next exact target, with the distance. It is off during the antenna
search, where you follow the scanner and the clues instead. You can turn it off in Settings.

Battery: you start at 64%. It drains slowly outside. The charging cradle inside the ship refills it
once power is on. If the battery runs out, E-1 switches to reserve mode: slow driving and no scanning
or climbing, but it can still drive home.

## Expected playtest route — Chapter 2 (about 25–40 minutes)

Continue from Chapter 1 (or load `checkpoint_ch1`; with `--dev`, F1 → "Chapter 1 complete").

**Part 4 — Choose the bore sites**
1. **Main terminal**: The Meridian marks a prospect zone and sends the heavy unit's wake codes.
2. **Cargo bay**: wake the heavy unit. It drives out and parks west of the ship (yellow pad).
3. The **prospect zone** is the staked, dashed ring west of the ship, south of the ravine mouth.
   Inside it, the prompt shows the live **surface moisture index** under E-1. Press **E** where you
   want a bore. You choose **three sites**, at least 6 m apart, on level ground.
4. Each site queues a test bore. The heavy unit goes to each in turn:
   - it lowers its outriggers and raises its drill mast;
   - the rotary head drives the drill string down, rod by rod (dust and cuttings);
   - it pulls the core and cools the drill (vapour).
   The WORK panel (bottom right) shows each state. Meanwhile you can tow cargo crates home (Part 6).
   To skip waiting: main terminal → **Rest until jobs finish** (time ×30; stops at any fault; Esc stops).
5. All three bores are **dry**. Take each **core** from the tray beside its hole. One bore echoed
   strongest (the one nearest the hollow): **scan (Q)** there. A hollow runs under the valley.
   The heavy unit probes above it, and its **drill head falls into the cavity**.

**Part 5 — Down into the ravine**
6. A **gap opens beside the ravine rockfall**: a dark mouth in the rock, wide enough for E-1. Roll in (E).
7. The cavity is dark and cold (charge drains ×1.6; the HUD shows what the trip home needs).
   No marker here: follow the **lamp glints**, the **scrape marks** and the **drill's intermittent
   signal** (a red pulse every 3 s). The ledges go **down only** (grip points, E).
8. On the floor: pick up the **drill head**, then collect water at the **dripping seep** under the
   overhang: E-1 holds a vial under the drips, it fills drop by drop, seals and goes into the
   sample compartment on its back (organics: "inconclusive").
9. The way back is the **ramp along the north wall** (chalk arrows), then a short **lip** (E), then the exit.
10. Give the drill head to the heavy unit (E on it), store the samples in the **lab** (science hall, through the east door), and report to
    the Meridian at the terminal.

**Part 6 — Bring water home**
11. **Cargo**: six crates were thrown clear in the landing and lie around the valley from the first
    day, dug in at the end of their skid furrows (the map shows manifest estimates). E hitches one;
    there is no rover yet, so E-1 drags it: about half speed, slower uphill, in heaves, and it
    drains charge. Drive it up the ship's ramp to unload it in the bay. Crate **C-4 holds the pump impeller**.
    The **work area** reclaims parts from unloaded crates (and can salvage a few spare fittings).
12. **Markers**: plant one at the **dry basin** (excavation) and one at the **ravine rockfall**
    (clearing the intake site). Both queue heavy-unit jobs.
    Optional: the cavity goes deeper. Past the floor a **sloping passage** east (chalk arrows) leads
    down to a lower hall with a **crystal cluster** and the **underground river** the seep drains
    into (E samples each into a vial; scan for journal readings). It is colder down there.
13. **Construction view (B)** (a pulsing "Press [B]" callout stays on screen until the route is planned): place anchors from the fixed intake to inside the basin ring.
    Every segment/anchor problem is written out (too long, too steep, too high to pump over, boulder,
    ship, outside the basin). The **Long Dune** west of the basin is too high for the pump: go
    through its low **saddle**, where boulders must be cleared first (the heavy unit does it, with
    its drill, before laying the pipe).
    The panel shows length, capacity and cost (polymer, alloy). **Confirm** queues pipe fabrication
    and the installation; a ghost pipe appears in the valley.
14. **Terminal → Fabrication**: queue the **pump unit**. Without the impeller it waits and says so.
15. When the basin is dug, the rockfall is cleared and the parts exist, the heavy unit lays the pipe
    segment by segment and installs the pump.
16. **Pump switch** at the intake: start it. The basin fills slowly. At about 150 m³ the **intake
    strainer clogs** — clear it (E) and restart. After that silt builds up in the strainer again
    (the prompt shows the %); clean it before it blocks. By day the sun **evaporates** the lake a
    little (the gauge shows the loss); at night it does not. Running the fabricator at the same time as the pump
    overloads the power and trips it — reset once the fabricator is idle.
17. At 420 m³ read the **lake gauge**, then report at the terminal. **Chapter 2 complete.**

## Expected playtest route — Chapter 3 (about 25–40 minutes)

1. **Main terminal**: Dr. Mei Sato (botany) joins the channel. Seven green **survey flags** now stand
   around the lake. Each one reads moisture, wind and glare.
2. Take **ground samples** (E) at two different flags.
3. **Laboratory** (science hall): compare the samples with the foundation profiles. Dewfan and
   Shelterbrush are viable; the comparison screen explains why.
   From then on the **Plant catalogue** (holo projector in the science hall, or E at the lab) shows
   every species the Meridian has sent: name, traits, where it grows, and a 3D model by day and by night.
4. **Sow the starter seeds** in the lab propagator (E at the lab again). They germinate under the
   lamp for 45 game minutes (Esc → Rest until jobs finish skips ahead). Then **collect the seedling
   trays** and take them outside.
5. Plant **Dewfan**, then **Shelterbrush**, each at a flag you choose. The prompt says how well the
   ground suits the plant (good / fair / poor and why). Poor sites are allowed; starters get a grace
   period, but they will not thrive there.
6. Fill the **canister** at the WATER POINT on the lake edge and **water both seedlings**. Their
   leaves unfold. [Q] near a flag shows the plant's state, cover, moisture and wind.
7. Report at the terminal. Mark the **drip manifold** site at the lake shore. The heavy unit installs
   it (2 pipe polymer, 1 control board) and lays a feed line to the ship.
8. Press E at each planted flag to **connect a drip branch**. The terminal page **Irrigation &
   shore** shows demand vs the manifold's 5 L/min. When grown plants ask for more, the water is shared
   by priority (Low / Normal / High) and valves can be closed.
9. The **grow room** opens (water in the ship tank). Sow the **Veilbloom** at the nursery tray. The Meridian
   schedules the **rover** for the next 06:30.
10. Terminal → **Rest until morning** (shows reserves and forecast first, a summary afterwards). The
    rover pod lands beside the ship and the Veilbloom finishes growing.
11. Open the pod: the **rover follows you**. The **call post beside its bay** (by the ramp) parks
    it there ("Park R-2 here") or calls it out again; E beside the rover also makes it wait. Pot the Veilbloom in the grow room: it rolls out of the hatch
    on a conveyor to the **CARGO PAD** by the ramp. Bring the rover there and load it: its arm unfolds
    and lifts the pot onto its bed. While you are inside, the rover waits in its painted bay beside
    the ramp.
12. Lead the rover to a sheltered, damp flag (drip water and Shelterbrush help) and **plant the
    Veilbloom** for good. An unsuitable site is refused with the reason.
13. About 45 minutes later the **manifold loses pressure**. Bleed it at the lake (E). Dry plants hold
    for a recovery window (relaxed 6 h, standard 4 h, hard 2 h) and then lose cover.
14. Rest until the plants **spread** into a neighbouring patch on their own (only where the ground
    suits them). Map [M] layers 1–4 show greenery, water, wildlife and a comparison with the first
    survey.
15. **Scan** the new growth, then report at the terminal. The Meridian verifies the shore and sends a new
    seed line, **Saltcress** (salt- and wind-tolerant), and a weather warning.
16. **Nursery trays** (lab): sow a tray, wait ~45 min, collect the seedlings and plant them at a bare
    flag by daylight. Nursery plugs need no first watering. E at the lab with an empty tray opens the
    catalogue in choose mode: browse the plants and press *Grow this in the nursery tray*. The one
    the valley needs most is marked ★ and listed first. Veilbloom is raised in the grow room instead.
17. **Dust storms** arrive every day or two, forecast 4 hours ahead. Prepare: send the heavy unit
    into the garage (E at it), **cover** each planted bed (E at its flag), **close the pump** (its
    switch at the intake). Then wait inside. Uncovered beds lose about a third of their cover; a
    heavy unit left outside loses charge and needs its filters cleaned; an open pump sucks sand.
    Afterwards: dig **sand drifts** off the pipe (they choke its flow), set up **knocked-down survey
    flags**, take the covers off, reopen the pump.
18. Report again: The Meridian stakes two **far beds** out east (Gravel Fan, Crater Rim) and sends
    **Glowmoss** (ground cover for damp ground). Mark the **relay site**; the heavy unit lays the relay
    line (2 pipe polymer, 1 alloy). Far beds get drip tape from the relay, which carries only
    **1.6 L/min**, shared by priority.
19. Goal: **40 % of all the survey ground green** (scan [Q] or the map shows the %). Keep the nursery
    busy, keep the water shared well, protect the beds from storms.
20. **Final survey**: read every green bed by daylight ([Q] near its flag or E), then send it from the
    terminal. **Chapter 3 complete.**

**Side task — ship parts** (after the Veilbloom is planted): five pieces of the ship lie out in the
valley (south-west, south, south-east, east, north), each with a blinking beacon. Bring R-2: its arm
lifts a part onto its bed. Unload at the **cargo pad**, then **salvage** each at the work area for
alloy, polymer and control boards. The avionics core frame is set aside for the broken MX-3.

**Day and night** (all chapters): nights are colder (charge drains faster outside), plants close
and do not grow at night but dry out more slowly, and planting is only possible by daylight.

## Expected playtest route — Chapter 4 "Deep Iron" (about 30–45 minutes)

1. **Report to the Meridian** at the main terminal: the engineers want the broken **MX-3** running.
2. **Repair the MX-3** in the garage, six steps, [E] at the machine shows the next one:
   control core (printed: 2 control boards, 1 alloy; needs the core frame from the ship parts),
   drive motor (carry it from crate **C-7** in the cargo hold), track (the heavy unit lifts the
   machine while the track goes back on), temporary cutter drum (printed, 2 alloy), boom ram
   (1 polymer), test run. Short of stock? The work area can strip a cargo rack (up to 3 times).
3. **Seismic survey**: three stakes around the survey ring east of the lake. Each echo is louder
   near the ore; the spread of the stakes decides the survey quality. The Meridian approves the site:
   the **rust outcrop**. Scan the **green-sheened pebbles** below it.
4. **The mine**: send the MX-3 out ([E] at it), build the **head-frame** with its ore chute
   (heavy unit, 1 alloy), then order the **drift** cut stage by stage. The second stage needs
   **support beams**. After a storm the drift mouth is sanded and must be cleared.
5. **Report the first cut** to the Meridian: the ore waits in the chute.
6. **Foundry module**: The Meridian drops a prefabricated foundry. The heavy unit levels a **pad** on the
   plain north-east of the ship, the module comes down under a **parachute**, then the heavy unit
   bolts it down and lays a **power cable** to the ship. **Haul the ore**: call R-2 from its bay
   (or press **[R]** outside: follow / wait), lead it to the chute (6 ore a trip) and on to the
   foundry's **hopper** next door, no detour through the ship. Inside: smelt ore into **ferrolite ingots**
   (2 ore per ingot, faster at night on the cheap power tariff, paused during storms). Pick a mould
   on the rack and cast: **support beams**, the **cutter drum** (3 ingots; the MX-3 then cuts much
   faster) and **plates**.
7. **Windbreaks**: plates on posts on the windward side of Gravel Fan and Crater Rim (2 plates
   each, by daylight). Sheltered beds need no storm covers.
8. Report to the Meridian. **Chapter 4 complete.**

## Expected playtest route — Chapter 5 "Canopy" (about 30–60 minutes, mostly waiting for growth)

1. **Report to the Meridian**: the colony wants half the valley green. Tree saplings (**Parasol**,
   low and wide; **Spire**, a tall windbreak) can now be raised in the lab tray. Three grove flags
   appear (West Grove, Low Grove, Bend Grove) plus Low Shore.
2. **The shimmer** on the south-west shore of the first lake: [E] cuts three blades. Study them at
   the **lab**: **Glassgrass** is native, the first life found on the planet. Plant the cuttings at
   any damp flag; from there it spreads on its own.
3. **Planting pits**: trees need a pit. [E] at a grove flag orders one (1 ferrolite plate, by
   daylight); the heavy unit digs it. No plates? Cast them in the foundry.
4. **First tree**: raise a Parasol in the lab tray and plant it in the West Grove pit. The grove is
   dry: give it a drip branch at the terminal (Irrigation page).
   Tree saplings take hours in the tray (Parasol and Spire about 4 hours, Stiltpalm 5). When one is
   ready, [E] at the lab pots it: Parasol and Spire go in a dark ferrolite tub with orange straps,
   the Stiltpalm in a sand-coloured urn. The pot rolls down to the **cargo pad**; bring R-2 there
   and [E] at the pad: its arm lifts the pot onto its bed. Lead R-2 to the planting spot and plant
   with R-2 beside you (within 8 m). R-2 carries one load at a time.
5. **The spillway**: The Meridian calls about the full lake. [E] at the spillway site south of the
   lake orders the channel (4 plates). Once cut, water above the first lake's target runs down
   into the **second lake** in the lower hollow; Low Grove, Bend Grove and Low Shore get damp.
   The channel follows a dry runnel from under the first lake, through the gate, down into the
   hollow. Its current is strong: E-1 driving into it is pushed downstream and loses control for a
   moment, and the heavy unit cannot cross it at all. **[E] at the bridge stakes** orders a
   ferrolite **bridge** (3 plates), wide enough for the heavy unit too. The bridge is a side
   objective, shown under the main one: it can be built any time while the plants grow.
   On the bridge E-1 is out of the water: no current, no wading warning, full speed.
6. **Shade and understorey**: a grown Parasol casts shade. Then **Shadefern** and **Hushcap**
   can be raised; they only grow under trees. A Spire shelters its neighbours from wind.
7. **Green the valley** to 50% (the objective shows the share), then report to the Meridian.
   **Chapter 5 complete.**

**Free planting and wild growth (from chapter 5 on).** With a sapling tray in hand, [E] on open
ground plants it right there (not only at flags); the prompt says how well it will do. **Mirrorleaf**,
a floating water plant, goes into the shallows of either lake wherever E-1 stands. Planted spots
and green patches seed new plots around them over the days, so patches creep outwards and slowly
join up. Trees still need a pit at a grove flag; they grow over weeks, from sapling to full crown.

**Stiltpalm (from chapter 5 on).** A strange desert palm on stilt roots, raised in the lab tray
like the others. It needs no pit and almost no water: plant it at the Far Dunes (or any sandy
flag) or anywhere on bare sand, even far from the lakes. It climbs for about two weeks of game
time to some 14 m, drops seeds a few metres away so a stand of palms slowly forms, and its seed
lanterns glow at night. E-1 and the heavy unit go round the trunks.

If E-1 ever gets wedged somewhere: **Esc → "Stuck? Move E-1 to a safe spot"** puts it back at the
ramp foot (or the cave entry / the start spot aboard). Nothing else changes.

## Saves and settings

- Saves are JSON files in the Godot user folder under `saves/`. Dev mode uses `dev_saves/`.
- Slots: `autosave`, `slot_1`–`slot_3`, `checkpoint_ch1`, `checkpoint_ch2`, `checkpoint_ch3`.
- Save format version 3. Older saves still load; data of later chapters starts empty.
- The habitat simulation (plants, irrigation, greenhouse, rover) runs in fixed 5-minute steps with
  its own saved random state: the same save and the same choices give the same shoreline.
- Jobs, reservations, the robot's position, crates, the route and the lake are saved; a reload
  mid-job continues the job and uses its materials once, on completion.
- Saves are written safely (temp file → verify → backup → replace). Damaged or newer-version slots
  are shown as unavailable with a reason.
- Settings are separate from campaigns and live in `settings.cfg`:
  - volumes;
  - reduced motion;
  - reduced flashes;
  - instant text;
  - objective markers;
  - fullscreen;
  - **graphics quality** (Low / Medium / High, default Medium) and "lower the quality by itself
    when the game stutters" (on by default). Low turns shadows off and places fewer stones: use it
    on office or laptop graphics. If the game runs below about 24 fps for 8 seconds while playing,
    it drops one step and says so.

## Automated checks

```bash
godot --headless --path . res://tests/test_runner.tscn
```

`test_runner` runs 210 headless logic checks. Exit code 0 means they all passed. It covers:
- effects happen only once;
- save/load round trips;
- damaged saves;
- terrain slopes;
- antenna lock;
- reserve mode;
- Chapter 2: bore sites (outside the zone, too close, a fourth one), job states, invalid routes,
  a missing part, clog and power trips, a save during a queued job (materials used once),
  reachable cargo, loading version-1 saves;
- the map's explored ground (starts around the ship, grows where E-1 drives, rebuilt for old saves);
- Chapter 3: samples, starters germinating in the lab before planting, suitability, hand watering, drip capacity shared by priority, greenhouse,
  rover delivery window, unsuitable sites refused, an irrigation failure restored from the same save
  on standard, hard and relaxed, deterministic spread only into suitable patches, the rare plant
  staying put, a measurable change of the shore, loading version-2 saves;
- every script compiles.

```bash
xvfb-run -a godot --path . --resolution 1280x720 res://tests/playthrough.tscn -- --shots=/tmp/shots
```

`playthrough` plays the whole Chapter 1 route with simulated input in a real window and
saves screenshots to `--shots`. It uses the isolated `test` save profile.

```bash
xvfb-run -a godot --path . --resolution 1280x720 res://tests/playthrough_ch2.tscn -- --shots=/tmp/shots
```

`playthrough_ch2` plays Chapter 2 from the end of Chapter 1 the same way (cavity descent and ramp
return, towing, construction view, resting, pump faults, lake, chapter card).

```bash
xvfb-run -a godot --path . --resolution 1280x720 res://tests/playthrough_ch3.tscn -- --shots=/tmp/shots
```

`playthrough_ch3` plays Chapter 3 from the end of Chapter 2 (sampling, germinating the starters
in the lab, planting, watering, drip branches, grow room, rest until morning, rover follow and the
arm loading the pot, the irrigation failure, spread,
map layers, chapter card).

```bash
xvfb-run -a godot --path . --resolution 1280x720 res://tests/playthrough_ch4.tscn -- --shots=/tmp/shots
```

`playthrough_ch4` plays Chapter 4 from the end of Chapter 3 (MX-3 repair stages, the heavy unit
lifting it, the survey stakes, head-frame and drift, R-2 hauling ore, furnace and casting,
windbreaks, map, chapter card).

```bash
xvfb-run -a godot --path . --resolution 1280x720 res://tests/playthrough_ch5.tscn -- --shots=/tmp/shots
```

`playthrough_ch5` plays Chapter 5 from the end of Chapter 4 (the shimmer, the lab study, planting
pits dug by the heavy unit, the first Parasol, the spillway channel, the second lake, shade and
understorey, the green valley, map, chapter card).

```bash
xvfb-run -a godot --path . --resolution 1280x720 res://tests/preview_drills.tscn -- --shots=/tmp/shots
```

`preview_drills` shows the new MX-3, the landing pod crates and its salvage, the bed covers being
thrown, R-2 and the heavy unit going into the garage for a storm, and R-2 over the pipe.

## Project layout

```
scenes/            main, intro, interior, exterior, cave (each one root node + script)
scripts/autoload/  Audio, Settings, GameState, SaveSystem, Mission, Works (jobs, storage,
                   route rules, power, water), Chapter2 / Chapter3 (chapter objectives and
                   actions), Habitat (shore patches, plants, drip irrigation, rover)
scripts/world/     terrain, world layout, ship model/layout, interior, exterior, cave,
                   Chapter 2 and 3 props, science wing, heavy robot, antenna rig, interactables
scripts/player/    explorer controller + model, isometric camera
scripts/ui/        HUD, dialogue, map, construction (route) view, journal, menus, theme
scripts/cutscene/  landing intro
tests/             headless logic tests, rendered playthrough, visual preview
docs/              implementation log
```
