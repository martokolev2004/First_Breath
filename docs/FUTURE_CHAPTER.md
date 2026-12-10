# Chapter 4 "Deep Iron": the mine (implemented)

This was the design note for Chapter 4; it is now built in `scripts/autoload/chapter4.gd`,
`scripts/world/ch4_interior.gd` and `scripts/world/ch4_props.gd`. The notes below are kept as
the original design.

This chapter comes after the garden around the lake is established. It turns the
broken MX-3 mining unit in the garage into a working machine, opens a mine for a new
material found on this planet, and unlocks a furnace room aboard the ship.

## What already exists (teaser)

- The MX-3 "Burrow" stands in its own stall in the north part of the garage
  (`ShipLayout.MINER`), behind hazard tape with an "OUT OF SERVICE" sign.
- Inspecting it lists the damage: thrown left track, snapped boom ram, cracked cutter
  drum on the deck, burnt drive bay under a tarp, missing control core.
- The model is `scripts/world/mining_unit.gd` (`MiningUnit.new(damaged)`); the undamaged
  version (`damaged = false`) is already buildable for the repaired state.

## 1. Repairing the MX-3

Repair is a chain of small jobs, each with a visible change on the model:

1. **Control core** — Earth sends instructions for a replacement core; it is printed at
   the workshop fabricator from salvaged ship parts (the parts side quest feeds this).
2. **Drive motor** — the burnt motor is swapped for a spare that Earth's manifest lists
   in one of the cargo-hold crates.
3. **Track** — the heavy unit (KT-0417-B) lifts the MX-3 so E-1 can refit the track.
4. **Cutter drum** — the cracked drum cannot be fixed with ship materials. It needs the
   new material itself, so the first drum is a temporary one, weaker and slower, until
   the furnace can cast a proper one. This makes the mine and the furnace one loop.
5. **Boom ram** — new hydraulic line from the parts stock; a test cycle in the garage
   with the boom raising and the drum spinning.

## 2. The new material

Working name: **"ferrolite"** — a dark, heavy ore with a faint green sheen, laced with
glassy veins. On this planet it is what iron is on Earth: the base of building.

Uses (later chapters):
- Structural beams and plates for new buildings outside the ship.
- A proper cutter drum for the MX-3.
- Pipe reinforcement that survives storms (no more sand-scored joints).
- Frames for greenhouses and windbreaks for the far beds.

## 3. How the mine is found

The discovery is a short investigation, not a marker on the map:

1. **First hint** — during the deep-cave work, the scanner reports "dense magnetic
   reading below" in the lower chamber. VESTA logs it but nothing can reach it.
2. **Survey** — E-1 places three seismic stakes on the surface (like the bore-site
   choice in chapter 2: the player picks where). The return echo is shown on the
   terminal as a cross-section; good placements narrow the vein down.
3. **Surface sign** — on the map, a rust-coloured outcrop on a ridge north-east of the
   lake, with green-sheened pebbles at its base. Scanning the pebbles confirms the ore.
4. **Earth's decision** — mission control approves a mine site only after the survey
   shows a vein thick enough to be worth it. Choosing a poor site is allowed but yields
   less per run.

## 4. What the mine looks like

- **Entrance** — the MX-3 cuts a sloped drift into the outcrop. It starts as a raw cut
  in the rock; each stage adds timber-style ferrolite supports, cable trays and lamps.
- **Inside** — a single descending tunnel with side chambers where the vein is richest.
  Walls show the green-sheened veins; the MX-3's drum leaves curved scoring marks.
- **Head-frame** — outside, a small loading platform with a chute where the MX-3 tips
  its hopper; the rover collects ore here and brings it to the ship's cargo pad.
- **Hazards** — dust (reduces scanner range), loose ceiling (needs supports before the
  next cut), and storms that bury the entrance in sand until cleared.

## 5. The furnace room

- **Where** — a new sealed compartment next to the workshop (to be added to the ship
  layout with a door marked "AUX ENG — SEALED"). It opens when Earth sends the
  furnace plan.
- **What** — an induction furnace fed from the ship's reactor, a crucible on a crane,
  moulds for plates, rods and the cutter drum, and a quench tank.
- **Loop** — ore in → smelt (takes game hours, uses a lot of power, can't run during
  storms because the reactor load is limited) → cast → finished parts go to the
  fabricator or out to building sites.
- **Night shift** — power is cheaper at night when the grow lamps and pump are off,
  which ties the furnace into the day/night rhythm.

## 6. Open questions

- Should the MX-3 be driven by the player (like the rover) or given jobs (like the
  heavy unit)? Jobs fit the existing Works system better.
- How much ferrolite does one mine run give, and what is the first thing to build with
  it? A storm shelter for the far beds is a good first goal.
- Does the mine run out, forcing a second site later?
