class_name Ch4Interior
extends Node3D
## Chapter 4 inside the ship: the MX-3's stall in the garage (the unit shows each repair as
## it is made, and is gone while it is out at the mine), crate C-7 with the spare motor in
## the cargo hold, and the foundry in its own room south of the cargo hold:
## sealed until Earth sends the plan, then an induction furnace, a casting table, a mould
## rack, a quench tank and racks that show what has been made.

const RX0 := ShipLayout.BAY_X_MIN  # foundry, interior coordinates (south of the cargo hold)
const RX1 := -8.3
const RZ0 := 4.9
const RZ1 := ShipLayout.FOUNDRY_Z_MAX
const DOOR_X0 := ShipLayout.FOUNDRY_DOOR_X0
const DOOR_X1 := ShipLayout.FOUNDRY_DOOR_X1
const QUENCH := Vector3(-10.6, 0.0, 8.6)
const INGOTS := Vector3(-11.2, 0.0, 10.6)
const PLATES := Vector3(-13.4, 0.0, 10.6)
const BEAMS := Vector3(-15.8, 0.0, 10.8)
const DRUM_STAND := Vector3(-18.3, 0.0, 10.4)
const ORE_BIN := Vector3(-11.6, 0.0, 5.8)

var _groups: Dictionary = {}
var _miner: MiningUnit
var _door: Node3D
var _door_body: StaticBody3D
var _melt: StandardMaterial3D
var _mould_glow: StandardMaterial3D
var _room_light: OmniLight3D
var _heat_light: OmniLight3D
var _sparks: CPUParticles3D
var _roof: MeshInstance3D
var _hoist: Node3D
var _screen: StandardMaterial3D
var _t := 0.0
var _steel: StandardMaterial3D
var _dark: StandardMaterial3D
var _hazard: StandardMaterial3D
var _ferro: StandardMaterial3D
var _ferro_edge: StandardMaterial3D


func _ready() -> void:
	name = "Ch4Interior"
	_steel = Mats.solid(Color(0.55, 0.56, 0.58), 0.4, 0.6)
	_dark = Mats.solid(Color(0.14, 0.14, 0.15), 0.7, 0.3)
	_hazard = Mats.solid(Color(0.9, 0.7, 0.15), 0.7)
	_ferro = Mats.solid(Color(0.16, 0.19, 0.17), 0.35, 0.8)
	_ferro_edge = Mats.solid(Color(0.3, 0.55, 0.42), 0.25, 0.8)
	_build_stall()
	_build_room()
	_build_crate_area()
	Chapter4.fx.connect(_on_fx)
	_sync(true)


func _process(delta: float) -> void:
	_t += delta
	if not GameState.active:
		return
	_sync(false)
	var active := Chapter4.smelting() and Chapter4.furnace_rate() > 0.0
	var e := (2.4 + 0.5 * sin(_t * 7.0)) if active else 0.0
	_melt.emission_energy_multiplier = lerpf(_melt.emission_energy_multiplier, e, clampf(delta * 3.0, 0.0, 1.0))
	_heat_light.light_energy = _melt.emission_energy_multiplier * 0.6
	_mould_glow.emission_energy_multiplier = (1.8 + 0.4 * sin(_t * 5.0)) if active and str(Chapter4.furnace()["mode"]) == "cast" else 0.0
	_sparks.emitting = active and not Settings.reduced_motion
	# The crane carries the ladle from the furnace's lip to the casting table while it pours.
	var pour := active and str(Chapter4.furnace()["mode"]) == "cast"
	var hx := Chapter4.CASTING.x if pour else Chapter4.FURNACE.x + 1.4
	_hoist.position.x = lerpf(_hoist.position.x, hx, clampf(delta * 0.8, 0.0, 1.0))


func _group(gname: String, sig: String, force: bool) -> Node3D:
	var g: Dictionary = _groups.get(gname, {})
	if not force and not g.is_empty() and str(g["sig"]) == sig:
		return null
	if not g.is_empty():
		(g["node"] as Node3D).queue_free()
	var n := Node3D.new()
	n.name = gname
	add_child(n)
	_groups[gname] = {"node": n, "sig": sig}
	return n


func _fl(flag: String) -> String:
	return "1" if GameState.has_flag(flag) else "0"


func _lifting() -> bool:
	var j := Works.robot_job()
	return not j.is_empty() and str(j["kind"]) == "mx_track" and str(j["state"]) == "working" and int(j["phase"]) in [1, 2]


func _sync(force: bool) -> void:
	var ch4 := GameState.has_flag(Chapter4.BRIEF)
	var loc := Chapter4.mx_loc() if ch4 else "garage"
	var sig := "%s%s%s%s%s%s%s%s%s" % [loc, _fl(Chapter4.CORE), _fl(Chapter4.MOTOR), _fl(Chapter4.TRACK), _fl(Chapter4.DRUM_TEMP),
		_fl(Chapter4.RAM), _fl(Chapter4.MX_READY), _fl(Chapter4.DRUM_CAST), _lifting()]
	var n := _group("miner", sig, force)
	if n != null:
		_build_miner(n, loc)
	var open := Chapter4.furnace_open() if ch4 else false
	n = _group("door", "1" if open else "0", force)
	if n != null:
		_door.visible = not open
		_door_body.collision_layer = 0 if open else 1
		_room_light.light_energy = 1.4 if open else 0.0
		_roof.visible = not open
		_screen.emission_energy_multiplier = 1.4 if open else 0.0
	var stock := "0"
	if ch4:
		stock = "%d|%d|%d|%d|%s|%d" % [Works.inv("ferrolite"), Works.inv("beam"), Works.inv("plate"), Works.inv("cutter_drum"),
			str(Chapter4.m()["mould"]), Works.inv("ore")]
	n = _group("stock", stock, force)
	if n != null and ch4:
		_build_stock(n)
	var rv := "0"
	if str(Habitat.rover().get("state", "")) == "active":
		rv = "1" + ("in" if Weather.rover_storm() == "in" else "")
	n = _group("r2", rv, force)
	if n != null and rv != "0":
		_build_r2(n, rv == "1in")
	var crate := "0"
	if ch4:
		crate = "%s%s" % [_fl(Chapter4.MOTOR), bool(Chapter4.m()["motor_carry"])]
	n = _group("crate", crate, force)
	if n != null:
		_build_crate(n, ch4 and (GameState.has_flag(Chapter4.MOTOR) or bool(Chapter4.m()["motor_carry"])))


# ------------------------------------------------------------------ R-2

## R-2's storm spot in the garage: a painted box, and R-2 itself while a storm blows.
func _build_r2(n: Node3D, inside: bool) -> void:
	var c := ShipLayout.ROVER_GARAGE
	var paint := Mats.solid(Color(0.95, 0.8, 0.35), 0.8)
	for s2: float in [-1.0, 1.0]:
		Build.box(n, Vector3(2.8, 0.012, 0.08), paint, c + Vector3(0, 0.006, 1.0 * s2))
		Build.box(n, Vector3(0.08, 0.012, 2.0), paint, c + Vector3(1.4 * s2, 0.006, 0))
	var tag := Build.label3d(n, "R-2", c + Vector3(-0.9, 0.02, 0.55), 48, Color(0.95, 0.8, 0.35, 0.85), 0.01)
	tag.rotation_degrees = Vector3(-90, 0, 0)
	if inside:
		var rv := Node3D.new()
		rv.position = c
		rv.rotation_degrees = Vector3(0, 90, 0)
		n.add_child(rv)
		Ch3Props.rover_shell(rv)
		Build.static_box(n, Vector3(2.2, 1.2, 1.6), c + Vector3(0, 0.6, 0))
		Build.label3d(n, "SHELTERING", c + Vector3(0, 2.0, 0), 20, Color(0.6, 0.9, 1.0), 0.006, true)


# ------------------------------------------------------------------ MX-3

func _build_stall() -> void:
	var mp := ShipLayout.MINER
	for s2 in [-1.0, 1.0]:
		Build.box(self, Vector3(6.4, 0.012, 0.12), _hazard, mp + Vector3(0, 0.006, 1.7 * s2))
		Build.box(self, Vector3(0.12, 0.012, 3.4), _hazard, mp + Vector3(3.2 * s2, 0.006, 0))
	var mtag := Build.label3d(self, "MX-3", mp + Vector3(2.4, 0.02, 1.2), 64, Color(0.9, 0.7, 0.15, 0.85), 0.01)
	mtag.rotation_degrees = Vector3(-90, 0, 0)
	Interactable.make(self, "miner", "MX-3 mining unit", mp + Vector3(0.5, 0, 2.2), 2.0,
		"MX-3 \"Burrow\", Earth's mining unit. It cuts rock with a drum on its boom and carries ore up a conveyor to its hopper.")


func _build_miner(n: Node3D, loc: String) -> void:
	var mp := ShipLayout.MINER
	var ready := GameState.has_flag(Chapter4.MX_READY)
	if loc != "garage":
		# Empty stall: oil stains and track marks to the door.
		for k in 6:
			Build.box(n, Vector3(0.5, 0.006, 0.4), Mats.solid(Color(0.2, 0.2, 0.2), 0.9), mp + Vector3(-3.2 - k * 0.9, 0.004, 0.0))
		Build.cyl(n, 0.6, 0.6, 0.006, Mats.solid(Color(0.12, 0.11, 0.1), 0.6), mp + Vector3(0.4, 0.004, 0.3), Vector3.ZERO, 14)
		return
	var st := {
		"core": GameState.has_flag(Chapter4.CORE), "motor": GameState.has_flag(Chapter4.MOTOR), "track": GameState.has_flag(Chapter4.TRACK),
		"ram": GameState.has_flag(Chapter4.RAM),
		"drum": "cast" if GameState.has_flag(Chapter4.DRUM_CAST) else ("temp" if GameState.has_flag(Chapter4.DRUM_TEMP) else "cracked"),
	}
	_miner = MiningUnit.new(true, st)
	_miner.position = mp + (Vector3(0, 0.35, 0) if _lifting() else Vector3.ZERO)
	_miner.rotation_degrees = Vector3(0, 90, 2.0 if _lifting() else 0.0)
	n.add_child(_miner)
	Build.static_box(n, Vector3(5.4, 2.6, 3.0), mp + Vector3(0, 1.3, 0))
	if _lifting():
		# The heavy unit's lifting strop, from its mast over the MX-3's hull.
		Build.segment(n, mp + Vector3(0.0, 2.6, 0.0), ShipLayout.HEAVY_ROBOT + Vector3(0.6, 3.2, -0.8), 0.04, _hazard)
		Build.segment(n, mp + Vector3(1.0, 2.6, 0.0), ShipLayout.HEAVY_ROBOT + Vector3(0.6, 3.2, -0.8), 0.04, _hazard)
	if not ready:
		var tape := Mats.solid(Color(0.95, 0.75, 0.1), 0.7)
		var stands := [mp + Vector3(-3.0, 0, 1.5), mp + Vector3(3.0, 0, 1.5), mp + Vector3(3.0, 0, -1.5)]
		for s: Vector3 in stands:
			Build.cyl(n, 0.04, 0.05, 0.9, _dark, s + Vector3(0, 0.45, 0), Vector3.ZERO, 6)
			Build.cyl(n, 0.15, 0.15, 0.04, _dark, s + Vector3(0, 0.02, 0), Vector3.ZERO, 8)
		for i in range(1, stands.size()):
			Build.segment(n, stands[i - 1] + Vector3(0, 0.85, 0), stands[i] + Vector3(0, 0.85, 0), 0.015, tape)
		var left := Chapter4.repairs_left() if GameState.has_flag(Chapter4.BRIEF) else 6
		Build.label3d(n, "OUT OF SERVICE" if left >= 6 else "UNDER REPAIR  %d/6" % (6 - left), mp + Vector3(3.0, 1.25, 1.5), 22, Color(1.0, 0.55, 0.3), 0.006, true)
	else:
		Build.label3d(n, "READY", mp + Vector3(3.0, 1.25, 1.5), 22, Color(0.5, 1.0, 0.6), 0.006, true)


# ---------------------------------------------------------- foundry

func _build_room() -> void:
	var wall := Mats.solid(Color(0.6, 0.58, 0.55), 0.7, 0.2)
	var floor_mat := Mats.solid(Color(0.27, 0.25, 0.24), 0.85)
	var cx := (RX0 + RX1) * 0.5
	var cz := (RZ0 + RZ1) * 0.5
	var lx := RX1 - RX0
	var lz := RZ1 - RZ0
	var copper := Mats.solid(Color(0.72, 0.42, 0.22), 0.35, 0.6)
	var brick := Mats.solid(Color(0.55, 0.3, 0.2), 0.9)
	# Floor: heat-proof plates with a grating walkway from the door, and a painted kerb.
	Build.box(self, Vector3(lx, 0.2, lz), floor_mat, Vector3(cx, -0.1, cz))
	Build.static_box(self, Vector3(lx + 0.4, 0.2, lz + 0.4), Vector3(cx, -0.1, cz))
	for k in int(lz / 0.6):
		Build.box(self, Vector3(1.3, 0.012, 0.05), _dark, Vector3((DOOR_X0 + DOOR_X1) * 0.5, 0.006, RZ0 + 0.4 + k * 0.6))
	for k in int(lx / 1.5):
		Build.box(self, Vector3(0.04, 0.008, lz - 0.4), Mats.solid(Color(0.22, 0.2, 0.19), 0.9), Vector3(RX0 + 0.75 + k * 1.5, 0.004, cz))
	# Walls: the west one full height (behind, from the camera), south and east low cutaways.
	Build.box(self, Vector3(0.3, 4.0, lz), wall, Vector3(RX0 - 0.15, 2.0, cz))
	Build.box(self, Vector3(lx + 0.3, 0.7, 0.3), wall, Vector3(cx - 0.15, 0.35, RZ1 + 0.15))
	Build.box(self, Vector3(0.3, 0.7, lz), wall, Vector3(RX1 + 0.15, 0.35, cz))
	Build.box(self, Vector3(lx + 0.3, 0.08, 0.34), _hazard, Vector3(cx - 0.15, 0.72, RZ1 + 0.15))
	Build.static_box(self, Vector3(0.4, 5.0, lz + 0.4), Vector3(RX0 - 0.2, 2.5, cz))
	Build.static_box(self, Vector3(lx + 0.4, 5.0, 0.4), Vector3(cx, 2.5, RZ1 + 0.2))
	Build.static_box(self, Vector3(0.4, 5.0, lz + 0.4), Vector3(RX1 + 0.2, 2.5, cz))
	# Heat shield panels and a sign on the west wall.
	for k in 4:
		Build.box(self, Vector3(0.06, 2.4, 1.3), Mats.solid(Color(0.68, 0.66, 0.62), 0.3, 0.7), Vector3(RX0 + 0.03, 1.6, RZ0 + 0.9 + k * 1.5))
	Build.label3d(self, "FOUNDRY", Vector3(RX0 + 0.08, 3.4, cz), 52, Color(1.0, 0.6, 0.3)).rotation_degrees = Vector3(0, 90, 0)
	# Door in the hold's south wall: frame, sign, sealed panel.
	var dc := (DOOR_X0 + DOOR_X1) * 0.5
	for x in [DOOR_X0, DOOR_X1]:
		Build.box(self, Vector3(0.14, 2.6, 0.34), _dark, Vector3(x, 1.3, RZ0))
	Build.box(self, Vector3(DOOR_X1 - DOOR_X0 + 0.14, 0.22, 0.34), _dark, Vector3(dc, 2.6, RZ0))
	Build.label3d(self, "FOUNDRY", Vector3(dc, 2.95, RZ0), 30, Color(1.0, 0.6, 0.3), 0.007, true)
	_door = Node3D.new()
	add_child(_door)
	Build.box(_door, Vector3(DOOR_X1 - DOOR_X0, 2.4, 0.08), Mats.solid(Color(0.42, 0.43, 0.45), 0.5, 0.5), Vector3(dc, 1.2, RZ0))
	for k in 5:
		Build.box(_door, Vector3(DOOR_X1 - DOOR_X0, 0.12, 0.1), _hazard if k % 2 == 0 else _dark, Vector3(dc, 0.3 + k * 0.45, RZ0 - 0.02))
	Build.label3d(_door, "SEALED", Vector3(dc, 1.3, RZ0 - 0.1), 26, Color(1.0, 0.3, 0.2), 0.006, true)
	_door_body = Build.static_box(self, Vector3(DOOR_X1 - DOOR_X0, 4.0, 0.3), Vector3(dc, 2.0, RZ0))
	Interactable.make(self, "furnace_door", "Foundry", Chapter4.FURNACE_DOOR + Vector3(0, 0, -0.7), 1.6,
		"A compartment the ship never opened in flight. The manifest says: induction furnace, inactive.")
	# Roof: hides the dark room until it is opened.
	_roof = Build.box(self, Vector3(lx + 0.6, 0.2, lz + 0.6), wall, Vector3(cx, 4.1, cz))

	# Induction furnace on a brick plinth: coil-wrapped body, crucible glow, lid, pouring lip
	# toward the casting table, an extraction hood and duct to the roof.
	var fp := Chapter4.FURNACE
	Build.box(self, Vector3(2.4, 0.5, 2.4), brick, fp + Vector3(0, 0.25, 0))
	Build.box(self, Vector3(2.5, 0.06, 2.5), _hazard, fp + Vector3(0, 0.52, 0))
	Build.cyl(self, 0.85, 0.95, 1.5, Mats.solid(Color(0.35, 0.36, 0.38), 0.5, 0.5), fp + Vector3(0, 1.3, 0), Vector3.ZERO, 22)
	for k in 7:
		Build.torus(self, 0.88, 1.0, copper, fp + Vector3(0, 0.7 + k * 0.18, 0))
	Build.cyl(self, 0.9, 0.9, 0.1, _dark, fp + Vector3(0, 2.08, 0), Vector3.ZERO, 22)
	_melt = Mats.emissive(Color(1.0, 0.45, 0.12), 0.0)
	Build.cyl(self, 0.62, 0.62, 0.05, _melt, fp + Vector3(0, 2.12, 0), Vector3.ZERO, 20)
	Build.box(self, Vector3(0.5, 0.12, 0.28), _dark, fp + Vector3(1.0, 2.05, 0), Vector3(0, 0, -12))
	Build.cyl(self, 0.7, 0.7, 0.08, _dark, fp + Vector3(-0.55, 2.4, -0.4), Vector3(28, 0, 20), 20)
	Build.cyl(self, 0.8, 0.35, 0.55, Mats.solid(Color(0.5, 0.5, 0.52), 0.5, 0.5), fp + Vector3(0, 3.4, 0), Vector3.ZERO, 18)
	Build.cyl(self, 0.32, 0.32, 0.8, Mats.solid(Color(0.5, 0.5, 0.52), 0.5, 0.5), fp + Vector3(0, 3.8, 0), Vector3.ZERO, 12)
	Build.static_box(self, Vector3(2.4, 2.2, 2.4), fp + Vector3(0, 1.1, 0))
	# Power trunk and control console.
	var con := Vector3(fp.x + 0.2, 0, RZ0 + 0.7)
	Build.segment(self, fp + Vector3(0.3, 0.3, -1.2), con + Vector3(0, 0.3, 0.3), 0.08, _dark)
	Build.box(self, Vector3(1.3, 1.0, 0.5), _dark, con + Vector3(0, 0.5, 0))
	Build.box(self, Vector3(1.3, 0.06, 0.55), _steel, con + Vector3(0, 1.02, 0.05), Vector3(-20, 0, 0))
	_screen = Mats.emissive(Color(0.3, 1.0, 0.5), 0.4)
	Build.box(self, Vector3(0.7, 0.35, 0.03), _screen, con + Vector3(-0.15, 1.3, -0.12), Vector3(-15, 0, 0))
	for k in 4:
		Build.box(self, Vector3(0.08, 0.04, 0.08), Mats.emissive(Color(1.0, 0.4, 0.2) if k == 0 else Color(0.3, 0.8, 1.0), 1.0), con + Vector3(0.35 + (k % 2) * 0.14, 1.08, 0.05 + int(k / 2.0) * 0.12))
	Build.label3d(self, "FURNACE CONTROL", con + Vector3(0, 1.75, -0.1), 18, Color(0.7, 1.0, 0.8), 0.005, true)
	Build.static_box(self, Vector3(1.3, 1.1, 0.6), con + Vector3(0, 0.55, 0))
	# Gantry crane over the furnace and the casting table, with the ladle on its hook.
	var cz2 := (fp.z + Chapter4.CASTING.z) * 0.5
	for x in [fp.x - 1.6, Chapter4.CASTING.x + 1.2]:
		Build.box(self, Vector3(0.18, 3.6, 0.18), _hazard, Vector3(x, 1.8, cz2 - 1.5))
		Build.box(self, Vector3(0.18, 3.6, 0.18), _hazard, Vector3(x, 1.8, cz2 + 1.5))
		Build.box(self, Vector3(0.2, 0.2, 3.2), _hazard, Vector3(x, 3.6, cz2))
	Build.box(self, Vector3(Chapter4.CASTING.x - fp.x + 2.8, 0.24, 0.24), _hazard, Vector3((fp.x + Chapter4.CASTING.x) * 0.5 - 0.2, 3.5, cz2))
	_hoist = Node3D.new()
	_hoist.position = Vector3(fp.x + 1.4, 3.3, cz2)
	add_child(_hoist)
	Build.box(_hoist, Vector3(0.4, 0.3, 0.4), _dark, Vector3.ZERO)
	Build.segment(_hoist, Vector3(0, -0.1, 0), Vector3(0, -1.0, 0), 0.02, _dark)
	Build.cyl(_hoist, 0.28, 0.22, 0.4, Mats.solid(Color(0.3, 0.3, 0.32), 0.5, 0.5), Vector3(0, -1.25, 0), Vector3.ZERO, 14)
	Build.torus(_hoist, 0.27, 0.32, _dark, Vector3(0, -1.06, 0))
	# Casting table with the current mould (built in the stock group).
	var cp2 := Chapter4.CASTING
	Build.box(self, Vector3(1.8, 0.12, 1.3), _steel, cp2 + Vector3(0, 0.84, 0))
	Build.box(self, Vector3(1.6, 0.04, 1.1), Mats.solid(Color(0.4, 0.38, 0.36), 0.6), cp2 + Vector3(0, 0.91, 0))
	for x in [-0.8, 0.8]:
		for z in [-0.55, 0.55]:
			Build.box(self, Vector3(0.1, 0.8, 0.1), _dark, cp2 + Vector3(x, 0.4, z))
	Build.static_box(self, Vector3(1.8, 1.0, 1.3), cp2 + Vector3(0, 0.5, 0))
	_mould_glow = Mats.emissive(Color(1.0, 0.5, 0.15), 0.0)
	# Mould rack against the west wall: three shelves, one per mould.
	var mr := Chapter4.MOULDS
	for tier in 3:
		Build.box(self, Vector3(0.8, 0.05, 1.8), _steel, mr + Vector3(0, 0.35 + tier * 0.6, 0))
	for z in [-0.88, 0.88]:
		for x in [-0.36, 0.36]:
			Build.box(self, Vector3(0.05, 1.7, 0.05), _steel, mr + Vector3(x, 0.85, z))
	for z in [-0.4, 0.4]:
		Build.box(self, Vector3(0.6, 0.14, 0.18), _dark, mr + Vector3(0, 0.45, z))
	Build.cyl(self, 0.32, 0.32, 0.3, _dark, mr + Vector3(0, 1.12, 0), Vector3(0, 0, 0), 16)
	Build.box(self, Vector3(0.6, 0.08, 1.2), _dark, mr + Vector3(0, 1.62, 0))
	Build.label3d(self, "MOULDS", mr + Vector3(0.45, 2.0, 0), 20, Color(1.0, 0.85, 0.5), 0.005, true)
	Build.static_box(self, Vector3(0.9, 1.8, 1.9), mr + Vector3(0, 0.9, 0))
	# Quench tank.
	var qt := QUENCH
	Build.cyl(self, 0.55, 0.55, 0.8, Mats.solid(Color(0.3, 0.35, 0.38), 0.5, 0.5), qt + Vector3(0, 0.4, 0), Vector3.ZERO, 18)
	Build.cyl(self, 0.5, 0.5, 0.02, Mats.glass(Color(0.4, 0.6, 0.7), 0.6), qt + Vector3(0, 0.78, 0), Vector3.ZERO, 18)
	Build.static_box(self, Vector3(1.1, 0.9, 1.1), qt + Vector3(0, 0.45, 0))
	Build.label3d(self, "QUENCH", qt + Vector3(0, 1.1, 0), 18, Color(0.7, 0.9, 1.0), 0.005, true)
	# Store: a pallet for ingots, a beam rack, a plate stand and the drum cradle along the
	# south side; ore bins by the door.
	Build.box(self, Vector3(1.4, 0.12, 1.0), Mats.solid(Color(0.5, 0.4, 0.28), 0.85), INGOTS + Vector3(0, 0.06, 0))
	for x in [-0.8, 0.8]:
		Build.box(self, Vector3(0.08, 0.9, 0.08), _steel, BEAMS + Vector3(x, 0.45, 0))
	Build.box(self, Vector3(1.9, 0.06, 0.5), _steel, BEAMS + Vector3(0, 0.3, 0))
	Build.box(self, Vector3(1.0, 0.08, 0.8), _steel, PLATES + Vector3(0, 0.04, 0))
	for z in [-0.3, 0.3]:
		Build.box(self, Vector3(0.2, 0.5, 0.12), _dark, DRUM_STAND + Vector3(0, 0.25, z * 2.2))
	Build.box(self, Vector3(1.1, 0.12, 0.8), _dark, ORE_BIN + Vector3(0, 0.06, 0))
	for s2 in [-1.0, 1.0]:
		Build.box(self, Vector3(1.1, 0.5, 0.06), _dark, ORE_BIN + Vector3(0, 0.3, 0.4 * s2))
		Build.box(self, Vector3(0.06, 0.5, 0.8), _dark, ORE_BIN + Vector3(0.55 * s2, 0.3, 0))
	Build.label3d(self, "ORE", ORE_BIN + Vector3(0, 0.8, 0.42), 20, Color(1.0, 0.75, 0.5), 0.005, true)
	for p: Vector3 in [INGOTS, PLATES, ORE_BIN]:
		Build.static_box(self, Vector3(1.2, 0.6, 0.9), p + Vector3(0, 0.3, 0))
	Build.static_box(self, Vector3(2.0, 1.0, 0.6), BEAMS + Vector3(0, 0.5, 0))
	Build.static_box(self, Vector3(0.8, 1.2, 1.6), DRUM_STAND + Vector3(0, 0.6, 0))
	_room_light = Build.omni(self, Vector3(cx, 3.6, cz), Color(1.0, 0.92, 0.8), 0.0, 9.0)
	_heat_light = Build.omni(self, fp + Vector3(0.6, 2.8, 0.8), Color(1.0, 0.5, 0.2), 0.0, 6.0)
	_sparks = Build.dust_particles(60, Vector3(0.5, 0.1, 0.5), Color(1.0, 0.7, 0.3, 0.9), 1.4, 0.035)
	_sparks.position = fp + Vector3(0, 2.2, 0)
	_sparks.direction = Vector3(0, 1, 0)
	_sparks.emitting = false
	add_child(_sparks)
	Interactable.make(self, "furnace", "Induction furnace", fp + Vector3(0, 0, 1.6), 1.3,
		"Induction furnace fed from the ship's reactor. Two ore in, one ingot out.")
	Interactable.make(self, "casting", "Casting table", cp2 + Vector3(0, 0, 1.1), 1.1,
		"Casting table under the crane. The mould on it decides what comes out.")
	Interactable.make(self, "moulds", "Mould rack", mr + Vector3(0.95, 0, 0.0), 1.0,
		"Moulds for beams, a cutter drum and plates.")


func _build_stock(n: Node3D) -> void:
	# The mould on the casting table.
	var cp2 := Chapter4.CASTING + Vector3(0, 0.93, 0)
	match str(Chapter4.m()["mould"]):
		"beams":
			for z in [-0.15, 0.15]:
				Build.box(n, Vector3(0.9, 0.12, 0.14), _dark, cp2 + Vector3(0, 0.06, z))
				Build.box(n, Vector3(0.84, 0.02, 0.08), _mould_glow, cp2 + Vector3(0, 0.12, z))
		"drum":
			Build.cyl(n, 0.32, 0.32, 0.2, _dark, cp2 + Vector3(0, 0.1, 0), Vector3.ZERO, 16)
			Build.cyl(n, 0.26, 0.26, 0.02, _mould_glow, cp2 + Vector3(0, 0.21, 0), Vector3.ZERO, 16)
		"plates":
			Build.box(n, Vector3(0.8, 0.08, 0.6), _dark, cp2 + Vector3(0, 0.04, 0))
			Build.box(n, Vector3(0.72, 0.02, 0.52), _mould_glow, cp2 + Vector3(0, 0.09, 0))
	# What has been made: ingots on their pallet, beams on the rack, plates on their stand,
	# the drum in its cradle; ore in the bin by the door.
	for i in mini(Works.inv("ferrolite"), 12):
		var ip := INGOTS + Vector3(-0.45 + (i % 4) * 0.3, 0.17 + int(i / 4.0) * 0.1, -0.2 + (int(i / 4.0) % 2) * 0.2)
		Build.box(n, Vector3(0.26, 0.09, 0.14), _ferro, ip)
		Build.box(n, Vector3(0.26, 0.01, 0.14), _ferro_edge, ip + Vector3(0, 0.05, 0))
	for i in mini(Works.inv("beam"), 6):
		Build.box(n, Vector3(1.8, 0.12, 0.12), _ferro, BEAMS + Vector3(0, 0.39 + int(i / 3.0) * 0.13, -0.16 + (i % 3) * 0.16))
	for i in mini(Works.inv("plate"), 8):
		Build.box(n, Vector3(0.9, 0.03, 0.7), _ferro, PLATES + Vector3(0, 0.1 + i * 0.035, 0))
	if Works.inv("cutter_drum") > 0:
		var d := Node3D.new()
		d.position = DRUM_STAND + Vector3(0, 0.75, 0)
		n.add_child(d)
		Build.cyl(d, 0.45, 0.45, 1.3, _ferro, Vector3.ZERO, Vector3(90, 0, 0), 14)
		for k in 8:
			var a := TAU * k / 8.0
			Build.box(d, Vector3(0.1, 0.16, 0.08), _ferro_edge, Vector3(cos(a) * 0.5, sin(a) * 0.5, 0), Vector3(0, 0, rad_to_deg(a)))
	if Works.inv("ore") > 0:
		for i in mini(Works.inv("ore"), 14):
			Build.sphere(n, 0.11, _ferro, ORE_BIN + Vector3(-0.38 + (i % 5) * 0.19, 0.2 + int(i / 5.0) * 0.08, -0.22 + (i % 3) * 0.22), Vector3(1.2, 0.8, 1.0), 6)


# ------------------------------------------------------------ cargo hold

func _build_crate_area() -> void:
	Interactable.make(self, "motor_crate", "Crate C-7", Chapter4.MOTOR_CRATE + Vector3(0, 0, -0.8), 1.4,
		"Crate C-7 from Earth's manifest: MX-3 spares, drive motor.")


func _build_crate(n: Node3D, empty: bool) -> void:
	var c := Chapter4.MOTOR_CRATE
	var wood := Mats.solid(Color(0.55, 0.42, 0.27), 0.85)
	Build.box(n, Vector3(1.0, 0.7, 0.8), wood, c + Vector3(0, 0.35, 0))
	Build.label3d(n, "C-7", c + Vector3(0, 0.45, -0.41), 40, Color(0.15, 0.12, 0.1), 0.006)
	Build.static_box(n, Vector3(1.0, 0.8, 0.8), c + Vector3(0, 0.4, 0))
	if empty:
		Build.box(n, Vector3(1.0, 0.05, 0.8), wood, c + Vector3(0, 0.75, 0.55), Vector3(70, 0, 0))
		Build.box(n, Vector3(0.9, 0.04, 0.7), Mats.solid(Color(0.85, 0.85, 0.8), 1.0), c + Vector3(0, 0.66, 0))
	else:
		Build.box(n, Vector3(1.02, 0.05, 0.82), wood, c + Vector3(0, 0.72, 0))
		Build.box(n, Vector3(0.7, 0.02, 0.1), Mats.solid(Color(0.9, 0.2, 0.15), 0.7), c + Vector3(0, 0.75, 0))


# --------------------------------------------------------------- effects

func _on_fx(kind: String, _pos: Vector3) -> void:
	match kind:
		"repair":
			Audio.play("servo", -6.0, 1.2)
			_burst(ShipLayout.MINER + Vector3(0, 1.6, 0), Color(1.0, 0.8, 0.4, 0.9))
		"test_cycle":
			Audio.play("servo", -2.0, 0.8)
			if _miner != null and is_instance_valid(_miner):
				_miner.spinning = true
				var tw := _miner.create_tween()
				tw.tween_interval(3.0)
				tw.tween_callback(func() -> void: _miner.spinning = false)
		"mx_leave":
			Audio.play("servo", -4.0, 0.6)
		"smelt", "cast":
			Audio.play("beep", -8.0, 0.7)
		"furnace_done":
			Audio.play("clunk", -8.0, 1.0)
			_burst(Chapter4.FURNACE + Vector3(0, 1.7, 0), Color(0.8, 0.9, 1.0, 0.7))


func _burst(pos: Vector3, c: Color) -> void:
	if Settings.reduced_motion:
		return
	var p := Build.dust_particles(30, Vector3(0.3, 0.2, 0.3), c, 2.0, 0.05)
	p.position = pos
	p.one_shot = true
	p.emitting = true
	add_child(p)
	var tw := p.create_tween()
	tw.tween_interval(2.5)
	tw.tween_callback(p.queue_free)
