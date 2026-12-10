class_name ShipLayout
extends RefCounted
## Fixed positions inside the ship interior (room is x -8..8, z -5..5, floor y=0).
## The ramp is in the south (+z) wall, matching the exterior ramp position.

const ROOM_MIN := Vector2(-8.0, -5.0)
const ROOM_MAX := Vector2(8.0, 5.0)
const CRADLE := Vector3(-6.2, 0.0, 3.0)
const AUX_PANEL := Vector3(-3.0, 0.0, -3.9)
const TERMINAL := Vector3(2.0, 0.0, -3.9)
const LAB := Vector3(11.0, 0.0, -3.3)  # in the science hall (east wing)
const SCI_DOOR := Vector3(8.15, 0.0, -1.5)  # powered door from the main deck to the science hall
const GROW_DOOR := Vector3(10.25, 0.0, 0.8)  # glass door from the science hall into the grow room
const GROW_TRAY := Vector3(12.0, 0.0, 1.45)  # nursery tray on the first rack (aisle side)
const SEED_BANK := Vector3(16.9, 0.0, 6.4)
const WORKBENCH := Vector3(-1.6, 0.0, 3.6)
const RAMP_X := 3.5
const RAMP_HALF_WIDTH := 1.3
const RAMP_CONTROL := Vector3(5.5, 0.0, 3.9)
const BAY_Z_MIN := -3.0
const BAY_Z_MAX := 1.0
const BAY_DOOR := Vector3(-7.2, 0.0, -1.0)
const HEAVY_ROBOT := Vector3(-15.0, 0.0, -1.6)  # its own marked stall in the garage
## West block behind the shutter: the garage (z < HOLD_Z) and the cargo hold (z > HOLD_Z).
const BAY_X_MIN := -20.2
## Outer garage door in the cargo hold's south wall (the exterior shows it in the hangar's
## south wall at ShipModel.GARAGE_DOOR); vehicles cross the hold to the garage opening.
const OUTER_DOOR_X := -10.85
const OUTER_DOOR_W := 3.9
const HOLD_Z := 1.8
const GARAGE_Z_MIN := -10.0  # the garage reaches north past the deck for a second stall
const MINER := Vector3(-15.0, 0.0, -7.3)  # MX-3, damaged at landing, waits for repair
const ROVER_GARAGE := Vector3(-10.1, 0.0, -7.0)  # where R-2 waits out a storm, beside the MX-3
const SPAWN_START := Vector3(-6.2, 0.0, 3.0)
const SPAWN_RAMP := Vector3(3.5, 0.0, 3.0)
const MARKERS := [Vector3(-5.5, 0.0, 1.8), Vector3(-4.9, 0.0, 0.5), Vector3(-4.3, 0.0, -0.8),
	Vector3(-3.7, 0.0, -2.0), Vector3(-3.2, 0.0, -3.0)]
const CEILING_LIGHTS := [Vector3(-5.0, 3.6, -1.5), Vector3(-1.0, 3.6, -1.5), Vector3(3.0, 3.6, -1.5), Vector3(6.0, 3.6, 0.5)]
