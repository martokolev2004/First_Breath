class_name ScienceWing
extends Node3D
## The east wing of the deck, through a powered door in the main room's east wall:
## - the science hall: the laboratory (bench, microscope, centrifuge, spectrometer, fume
##   hood, robot arm, sample fridge, analysis screen), a hologram table, three aquariums
##   and three terrariums;
## - the grow room behind a glass partition: hydroponic racks with seed trays, grow lamps,
##   a water tank and the seed bank. It stays locked until there is water.
## The door opens once auxiliary power is on.

const X0 := 8.3
const X1 := 16.3
const Z0 := -5.0
const PART_Z := 0.8
const Z1 := 5.0
## The grow room reaches past the hall, east and south, so E-1 can drive between the racks.
const GX1 := 18.6
const GZ1 := 8.6

var _powered := false
var _door_l: Node3D
var _door_r: Node3D
var _door_body: StaticBody3D
var _door_lamp: StandardMaterial3D
var _lights: Array[OmniLight3D] = []
var _glow: Array = []  # [material, energy when powered]
var _lab_screen: StandardMaterial3D
var _lab_text: Label3D
var _rotor: Node3D
var _holo: Node3D
var _holo_mat: StandardMaterial3D
var _arm: Node3D
var _arm_fore: Node3D
var _core_vials: Array[MeshInstance3D] = []
var _ice_vial: MeshInstance3D
var _grow_leds: Array[StandardMaterial3D] = []
var _t := 0.0
# Grow room (opens in Chapter 3 once the ship tank has water).
var _gr_lock: StandardMaterial3D
var _gr_label: Label3D
var _gr_door: Node3D
var _gr_door_body: StaticBody3D
var _gr_open := false
var _tank_label: Label3D
var _tank_water: MeshInstance3D
var _tray: Node3D
var _tray_sig := ""
var _tray_light: OmniLight3D
var _beds: Node3D
const RACKS_Z := [2.65, 5.1]
var _germ: Node3D  # starter seedlings in the lab propagator
var _germ_sig := "?"
var _germ_lamp: StandardMaterial3D
var _lab_burst := 0.0  # seconds of fast analysis after E-1 loads samples
var _drawer: Node3D  # seed bank drawer that slides out when E-1 takes seeds
var _drawer_t := 0.0
var _mist: CPUParticles3D  # nursery tray mister


func _ready() -> void:
	name = "ScienceWing"
	_build_shell()
	_build_door()
	_build_lab()
	_build_holo()
	_build_tanks()
	_build_grow_room()
	set_power(GameState.has_flag(Mission.AUX), false)
	refresh_grow(false)


# ------------------------------------------------------------------ building

func _build_shell() -> void:
	var floor_mat := Mats.solid(Color(0.34, 0.37, 0.38), 0.75, 0.2)
	var wall_mat := Mats.solid(Color(0.78, 0.8, 0.8), 0.55, 0.1)
	var line_mat := Mats.solid(Color(0.24, 0.27, 0.28), 0.9)
	var cx := (X0 + X1) * 0.5
	var cz := (Z0 + Z1) * 0.5
	Build.box(self, Vector3(X1 - X0 + 0.2, 0.2, Z1 - Z0 + 0.3), floor_mat, Vector3(cx, -0.1, cz))
	Build.static_box(self, Vector3(X1 - X0 + 1.0, 0.2, Z1 - Z0 + 0.6), Vector3(cx, -0.1, cz))
	for x in range(9, 17):
		Build.box(self, Vector3(0.04, 0.01, Z1 - Z0), line_mat, Vector3(x, 0.005, cz))
	# North wall full height; east and south low, the same cutaway as the main deck.
	Build.box(self, Vector3(X1 - X0 + 0.45, 4.0, 0.3), wall_mat, Vector3(cx + 0.07, 2.0, Z0 - 0.15))
	var hz := (Z0 + PART_Z) * 0.5
	Build.box(self, Vector3(0.3, 0.7, PART_Z - Z0 + 0.3), wall_mat, Vector3(X1 + 0.15, 0.35, hz))
	Build.static_box(self, Vector3(X1 - X0 + 0.6, 5, 0.4), Vector3(cx, 2.5, Z0 - 0.2))
	Build.static_box(self, Vector3(0.4, 5, PART_Z - Z0 + 0.6), Vector3(X1 + 0.2, 2.5, hz))
	# Grow room annex: floor, a full-height back wall to the north-east and west, low
	# cutaway walls to the east and south.
	var gfloor := Mats.solid(Color(0.3, 0.34, 0.32), 0.8, 0.15)
	Build.box(self, Vector3(GX1 - X1 + 0.1, 0.2, Z1 - PART_Z), gfloor, Vector3((X1 + GX1) * 0.5 + 0.05, -0.1, (PART_Z + Z1) * 0.5))
	Build.box(self, Vector3(GX1 - X0 + 0.2, 0.2, GZ1 - Z1 + 0.15), gfloor, Vector3((X0 + GX1) * 0.5, -0.1, (Z1 + GZ1) * 0.5 + 0.075))
	Build.static_box(self, Vector3(GX1 - X0 + 1.0, 0.2, GZ1 - PART_Z + 0.6), Vector3((X0 + GX1) * 0.5, -0.1, (PART_Z + GZ1) * 0.5))
	Build.box(self, Vector3(GX1 - X1 + 0.3, 4.0, 0.3), wall_mat, Vector3((X1 + GX1) * 0.5 + 0.15, 2.0, PART_Z - 0.15))
	Build.box(self, Vector3(0.3, 0.7, GZ1 - PART_Z + 0.3), wall_mat, Vector3(GX1 + 0.15, 0.35, (PART_Z + GZ1) * 0.5))
	Build.box(self, Vector3(GX1 - X0 + 0.45, 0.7, 0.3), wall_mat, Vector3((X0 + GX1) * 0.5 + 0.07, 0.35, GZ1 + 0.15))
	Build.box(self, Vector3(0.3, 4.0, GZ1 - Z1), wall_mat, Vector3(X0 - 0.15, 2.0, (Z1 + GZ1) * 0.5))
	Build.static_box(self, Vector3(GX1 - X1 + 0.4, 5, 0.4), Vector3((X1 + GX1) * 0.5, 2.5, PART_Z - 0.2))
	Build.static_box(self, Vector3(0.4, 5, GZ1 - PART_Z + 0.6), Vector3(GX1 + 0.2, 2.5, (PART_Z + GZ1) * 0.5))
	Build.static_box(self, Vector3(GX1 - X0 + 0.6, 5, 0.4), Vector3((X0 + GX1) * 0.5, 2.5, GZ1 + 0.2))
	Build.static_box(self, Vector3(0.4, 5, GZ1 - Z1 + 0.4), Vector3(X0 - 0.2, 2.5, (Z1 + GZ1) * 0.5))
	Build.box(self, Vector3(GX1 - X0, 0.12, 0.2), Mats.solid(Color(0.45, 0.8, 0.4), 0.5), Vector3((X0 + GX1) * 0.5, 0.75, PART_Z + 0.02))
	Build.box(self, Vector3(X1 - X0, 0.12, 0.2), Mats.solid(Color(0.3, 0.75, 0.55), 0.5), Vector3(cx, 0.75, Z0 + 0.02))
	Build.label3d(self, "SCIENCE HALL", Vector3(14.2, 3.5, Z0 + 0.02), 46, Color(0.7, 1.0, 0.85))
	for p in [Vector3(10.5, 3.3, -2.6), Vector3(14.2, 3.3, -2.6)]:
		_lights.append(Build.omni(self, p, Color(0.85, 0.95, 1.0), 0.0, 8.0))
	# Glass partition to the grow room, with a locked door at x 9.5–11.
	var glass := Mats.glass(Color(0.6, 0.9, 0.8), 0.2)
	var frame := Mats.solid(Color(0.2, 0.22, 0.23), 0.5, 0.4)
	Build.box(self, Vector3(X1 - 11.1, 3.0, 0.06), glass, Vector3((11.1 + X1) * 0.5, 1.5, PART_Z))
	Build.box(self, Vector3(9.4 - X0, 3.0, 0.06), glass, Vector3((X0 + 9.4) * 0.5, 1.5, PART_Z))
	for x in [X0 + 0.05, 9.4, 11.1, 13.0, 14.7, X1 - 0.05]:
		Build.box(self, Vector3(0.12, 3.1, 0.12), frame, Vector3(x, 1.55, PART_Z))
	Build.box(self, Vector3(X1 - X0, 0.14, 0.14), frame, Vector3(cx, 3.1, PART_Z))
	Build.box(self, Vector3(X1 - X0, 0.1, 0.12), frame, Vector3(cx, 0.05, PART_Z))
	_gr_door = Node3D.new()
	_gr_door.position = Vector3(10.25, 0, PART_Z)
	add_child(_gr_door)
	Build.box(_gr_door, Vector3(1.6, 2.6, 0.08), Mats.glass(Color(0.55, 0.85, 1.0), 0.32), Vector3(0, 1.3, 0))
	for k in 4:
		Build.box(_gr_door, Vector3(1.6, 0.1, 0.1), Mats.solid(Color(0.9, 0.7, 0.15), 0.7), Vector3(0, 0.3 + k * 0.7, 0.02))
	_gr_lock = Mats.emissive(Color(1.0, 0.25, 0.15), 2.0)
	Build.box(self, Vector3(0.2, 0.2, 0.14), _gr_lock, Vector3(11.3, 1.5, PART_Z - 0.06))
	# Partition collision either side of the door; the door itself has its own body.
	Build.static_box(self, Vector3(9.45 - X0, 4.0, 0.2), Vector3((X0 + 9.45) * 0.5, 2.0, PART_Z))
	Build.static_box(self, Vector3(X1 - 11.05, 4.0, 0.2), Vector3((11.05 + X1) * 0.5, 2.0, PART_Z))
	_gr_door_body = Build.static_box(self, Vector3(1.6, 4.0, 0.2), Vector3(10.25, 2.0, PART_Z))
	_gr_label = Build.label3d(self, "GROW ROOM · LOCKED — NEEDS WATER", Vector3(12.3, 3.45, PART_Z + 0.08), 30, Color(0.85, 1.0, 0.6))
	Interactable.make(self, "grow_room", "Grow room door", Vector3(10.25, 0, PART_Z - 0.8), 1.4,
		"Grow room: hydroponic racks, seed trays and grow lamps. Locked until there is water.")


func _build_door() -> void:
	var d := ShipLayout.SCI_DOOR
	var frame := Mats.solid(Color(0.2, 0.22, 0.23), 0.5, 0.4)
	for s in [-1.0, 1.0]:
		Build.box(self, Vector3(0.4, 2.9, 0.25), frame, d + Vector3(0, 1.45, 1.13 * s))
	Build.box(self, Vector3(0.4, 0.35, 2.5), frame, d + Vector3(0, 2.95, 0))
	var leaf := Mats.solid(Color(0.62, 0.66, 0.66), 0.4, 0.4)
	var stripe := Mats.solid(Color(0.3, 0.75, 0.55), 0.5)
	_door_l = Node3D.new()
	_door_l.position = d + Vector3(0, 0, -0.5)
	add_child(_door_l)
	_door_r = Node3D.new()
	_door_r.position = d + Vector3(0, 0, 0.5)
	add_child(_door_r)
	for leaf_node: Node3D in [_door_l, _door_r]:
		Build.box(leaf_node, Vector3(0.12, 2.7, 1.0), leaf, Vector3(0, 1.35, 0))
		Build.box(leaf_node, Vector3(0.14, 0.12, 1.0), stripe, Vector3(0, 1.3, 0))
		Build.box(leaf_node, Vector3(0.14, 0.6, 0.5), Mats.glass(Color(0.6, 0.9, 1.0), 0.35), Vector3(0, 1.9, 0))
	_door_lamp = Mats.emissive(Color(1.0, 0.25, 0.15), 2.0)
	Build.box(self, Vector3(0.1, 0.14, 0.3), _door_lamp, d + Vector3(0.22, 2.6, 0))
	_door_body = Build.static_box(self, Vector3(0.4, 4.0, 2.0), d + Vector3(0, 2.0, 0))
	var door_sign := Build.label3d(self, "SCIENCE HALL", d + Vector3(0.25, 3.35, 0), 30, Color(0.7, 1.0, 0.85))
	door_sign.rotation_degrees = Vector3(0, 90, 0)


func _build_lab() -> void:
	var cab := Mats.solid(Color(0.82, 0.84, 0.85), 0.45, 0.1)
	var top := Mats.solid(Color(0.93, 0.94, 0.95), 0.25, 0.1)
	var dark := Mats.solid(Color(0.14, 0.15, 0.16), 0.5, 0.3)
	var steel := Mats.solid(Color(0.6, 0.62, 0.64), 0.3, 0.7)
	var copper := Mats.solid(Color(0.72, 0.42, 0.22), 0.35, 0.6)
	var glass := Mats.glass(Color(0.75, 0.92, 1.0), 0.22)
	var bz := Z0 + 0.5
	var y := 0.95
	# Bench along the north wall.
	Build.box(self, Vector3(4.2, 0.85, 0.85), cab, Vector3(11.0, 0.45, bz))
	Build.box(self, Vector3(4.2, 0.1, 0.8), dark, Vector3(11.0, 0.05, bz + 0.05))
	Build.box(self, Vector3(4.3, 0.07, 0.95), top, Vector3(11.0, 0.91, bz + 0.03))
	Build.box(self, Vector3(4.3, 0.03, 0.04), copper, Vector3(11.0, 0.93, bz + 0.5))
	for k in 5:
		Build.box(self, Vector3(0.03, 0.6, 0.02), Mats.solid(Color(0.6, 0.62, 0.63), 0.5), Vector3(9.3 + k * 0.85, 0.5, bz + 0.43))
	Build.static_box(self, Vector3(4.2, 1.0, 0.95), Vector3(11.0, 0.5, bz))
	# Propagator: two seed trays under a clear lid and a pink grow-light bar, where the
	# starter plants germinate before they go outside.
	var mx := 9.45
	Build.box(self, Vector3(0.7, 0.08, 0.6), dark, Vector3(mx, y + 0.04, bz))
	for s2 in [-1.0, 1.0]:
		Build.box(self, Vector3(0.3, 0.07, 0.5), Mats.solid(Color(0.85, 0.86, 0.87), 0.5), Vector3(mx + 0.16 * s2, y + 0.11, bz))
		Build.box(self, Vector3(0.27, 0.02, 0.46), Mats.solid(Color(0.3, 0.22, 0.16), 1.0), Vector3(mx + 0.16 * s2, y + 0.15, bz))
		Build.segment(self, Vector3(mx + 0.33 * s2, y + 0.08, bz), Vector3(mx + 0.33 * s2, y + 0.55, bz), 0.012, steel)
	Build.box(self, Vector3(0.7, 0.24, 0.58), Mats.glass(Color(0.85, 0.95, 1.0), 0.16), Vector3(mx, y + 0.27, bz))
	_germ_lamp = Mats.emissive(Color(1.0, 0.45, 0.85), 0.0)
	Build.box(self, Vector3(0.68, 0.04, 0.08), _germ_lamp, Vector3(mx, y + 0.56, bz))
	_germ = Node3D.new()
	_germ.position = Vector3(mx, y + 0.16, bz)
	add_child(_germ)
	# Centrifuge with a spinning rotor under a glass dome.
	var cx := 10.3
	Build.cyl(self, 0.28, 0.3, 0.25, Mats.solid(Color(0.95, 0.95, 0.96), 0.3), Vector3(cx, y + 0.12, bz), Vector3.ZERO, 20)
	_rotor = Node3D.new()
	_rotor.position = Vector3(cx, y + 0.3, bz)
	add_child(_rotor)
	for k in 6:
		var a := TAU * k / 6.0
		Build.cyl(_rotor, 0.03, 0.03, 0.12, Mats.solid(Color(0.4, 0.75, 1.0), 0.3), Vector3(cos(a) * 0.15, 0, sin(a) * 0.15), Vector3(0, 0, 35), 8)
	Build.cyl(_rotor, 0.05, 0.05, 0.06, steel, Vector3.ZERO, Vector3.ZERO, 10)
	Build.sphere(self, 0.27, glass, Vector3(cx, y + 0.25, bz), Vector3(1, 0.55, 1), 16)
	_glow_add(_emit(Vector3(0.18, 0.03, 0.01), Color(0.4, 1.0, 0.6), Vector3(cx, y + 0.12, bz + 0.3)), 1.5)
	# Spectrometer with a glowing slit and a small readout.
	var sx := 11.2
	Build.box(self, Vector3(0.65, 0.35, 0.45), dark, Vector3(sx, y + 0.18, bz))
	_glow_add(_emit(Vector3(0.4, 0.03, 0.02), Color(0.7, 0.4, 1.0), Vector3(sx, y + 0.26, bz + 0.23)), 3.0)
	_glow_add(_emit(Vector3(0.18, 0.1, 0.02), Color(0.4, 0.9, 1.0), Vector3(sx + 0.18, y + 0.12, bz + 0.23)), 1.2)
	# Robot arm on a turntable: base, upper arm, forearm and gripper.
	_arm = Node3D.new()
	_arm.position = Vector3(12.0, y, bz + 0.1)
	add_child(_arm)
	Build.cyl(_arm, 0.12, 0.14, 0.1, dark, Vector3(0, 0.05, 0), Vector3.ZERO, 16)
	Build.segment(_arm, Vector3(0, 0.1, 0), Vector3(0, 0.45, 0.12), 0.04, Mats.solid(Color(0.95, 0.6, 0.2), 0.4))
	_arm_fore = Node3D.new()
	_arm_fore.position = Vector3(0, 0.45, 0.12)
	_arm.add_child(_arm_fore)
	Build.sphere(_arm_fore, 0.05, dark, Vector3.ZERO, Vector3.ONE, 8)
	Build.segment(_arm_fore, Vector3.ZERO, Vector3(0, -0.12, 0.28), 0.03, Mats.solid(Color(0.95, 0.6, 0.2), 0.4))
	for s in [-1.0, 1.0]:
		Build.box(_arm_fore, Vector3(0.015, 0.07, 0.02), steel, Vector3(0.03 * s, -0.17, 0.3))
	# Fume hood: a glass box with a dark frame and a lit interior.
	var hx := 12.65
	Build.box(self, Vector3(0.95, 0.08, 0.7), dark, Vector3(hx, y + 0.85, bz - 0.02))
	Build.box(self, Vector3(0.9, 0.8, 0.65), glass, Vector3(hx, y + 0.42, bz - 0.02))
	Build.cyl(self, 0.12, 0.12, 0.25, steel, Vector3(hx, y + 1.0, bz - 0.15), Vector3.ZERO, 12)
	Build.segment(self, Vector3(hx, y + 1.1, bz - 0.15), Vector3(hx, 3.9, Z0 + 0.1), 0.08, steel)
	_glow_add(_emit(Vector3(0.8, 0.03, 0.04), Color(0.9, 1.0, 0.95), Vector3(hx, y + 0.8, bz + 0.25)), 2.0)
	for k in 3:
		Build.cyl(self, 0.04, 0.05, 0.16, Mats.glass(Color(0.6, 1.0, 0.7), 0.5), Vector3(hx - 0.2 + k * 0.2, y + 0.08, bz), Vector3.ZERO, 8)
	# Analysis screen and a reagent shelf on the wall.
	Build.box(self, Vector3(2.3, 1.15, 0.08), dark, Vector3(10.5, 2.15, Z0 + 0.05))
	_lab_screen = Mats.emissive(Color(0.3, 0.9, 0.6), 0.0)
	_lab_screen.albedo_color = Color(0.03, 0.05, 0.04)
	Build.box(self, Vector3(2.15, 1.0, 0.04), _lab_screen, Vector3(10.5, 2.15, Z0 + 0.1))
	_lab_text = Build.label3d(self, "", Vector3(10.5, 2.15, Z0 + 0.14), 32, Color(0.75, 1.0, 0.85), 0.0045)
	Build.box(self, Vector3(1.4, 0.05, 0.25), steel, Vector3(12.6, 2.0, Z0 + 0.14))
	var reagent := [Color(0.9, 0.3, 0.3), Color(0.3, 0.6, 1.0), Color(1.0, 0.85, 0.3), Color(0.5, 1.0, 0.6), Color(0.85, 0.5, 1.0)]
	for k in 5:
		Build.cyl(self, 0.06, 0.07, 0.22, Mats.glass(reagent[k], 0.65), Vector3(12.05 + k * 0.27, 2.14, Z0 + 0.14), Vector3.ZERO, 10)
	Build.label3d(self, "LAB", Vector3(9.1, 2.85, Z0 + 0.12), 40, Color(0.8, 1.0, 0.85))
	# Sample fridge: tall white cabinet with a lit glass door and the stored samples.
	var fx := 13.75
	Build.box(self, Vector3(0.8, 2.0, 0.7), cab, Vector3(fx, 1.0, Z0 + 0.4))
	Build.static_box(self, Vector3(0.8, 2.0, 0.7), Vector3(fx, 1.0, Z0 + 0.4))
	Build.box(self, Vector3(0.66, 1.6, 0.03), Mats.glass(Color(0.6, 0.85, 1.0), 0.3), Vector3(fx, 1.1, Z0 + 0.76))
	_glow_add(_emit(Vector3(0.6, 0.02, 0.02), Color(0.5, 0.8, 1.0), Vector3(fx, 1.86, Z0 + 0.74)), 2.0)
	for shelf in 3:
		Build.box(self, Vector3(0.62, 0.02, 0.5), steel, Vector3(fx, 0.55 + shelf * 0.5, Z0 + 0.45))
	for k in 3:
		var v := Build.cyl(self, 0.05, 0.05, 0.3, Mats.solid(Color(0.5, 0.36, 0.26), 0.9), Vector3(fx - 0.18 + k * 0.18, 1.22, Z0 + 0.5), Vector3.ZERO, 10)
		_core_vials.append(v)
	_ice_vial = Build.cyl(self, 0.07, 0.07, 0.22, Mats.emissive(Color(0.6, 0.9, 1.0), 1.2), Vector3(fx, 0.7, Z0 + 0.5), Vector3.ZERO, 12)
	Build.label3d(self, "SAMPLES", Vector3(fx, 2.15, Z0 + 0.78), 24, Color(0.75, 0.9, 1.0))
	Interactable.make(self, "lab", "Laboratory", ShipLayout.LAB, 1.5, "Laboratory: analysers, sample fridge and the analysis screen.")


func _build_holo() -> void:
	var p := Vector3(13.2, 0, -2.2)
	var dark := Mats.solid(Color(0.14, 0.15, 0.16), 0.5, 0.3)
	Build.cyl(self, 0.45, 0.55, 0.85, dark, p + Vector3(0, 0.42, 0), Vector3.ZERO, 24)
	Build.torus(self, 0.5, 0.56, Mats.solid(Color(0.72, 0.42, 0.22), 0.35, 0.6), p + Vector3(0, 0.86, 0))
	Build.static_box(self, Vector3(1.0, 1.0, 1.0), p + Vector3(0, 0.5, 0))
	var disc := Mats.emissive(Color(0.4, 0.9, 1.0), 0.0)
	Build.cyl(self, 0.42, 0.42, 0.03, disc, p + Vector3(0, 0.88, 0), Vector3.ZERO, 24)
	_glow_add(disc, 0.8)
	_holo = Node3D.new()
	_holo.position = p + Vector3(0, 1.45, 0)
	add_child(_holo)
	_holo_mat = Mats.beam(Color(0.45, 0.95, 1.0), 0.0)
	Build.cyl(self, 0.05, 0.4, 0.55, _holo_mat, p + Vector3(0, 1.17, 0), Vector3.ZERO, 20)
	# The hologram: the valley's globe with a ring and a core-sample column.
	Build.sphere(_holo, 0.32, _holo_mat, Vector3.ZERO, Vector3.ONE, 12)
	Build.torus(_holo, 0.42, 0.45, _holo_mat, Vector3.ZERO, Vector3(20, 0, 0))
	Build.cyl(_holo, 0.06, 0.06, 0.9, _holo_mat, Vector3(0.55, 0, 0), Vector3.ZERO, 10)
	for mi in _holo.get_children():
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Interactable.make(self, "catalogue", "Plant catalogue", p + Vector3(0, 0, 0.9), 1.3,
		"The holo projector: every plant line the Meridian has sent, as a turning model.")


func _build_tanks() -> void:
	var dark := Mats.solid(Color(0.16, 0.17, 0.18), 0.6, 0.3)
	var copper := Mats.solid(Color(0.72, 0.42, 0.22), 0.35, 0.6)
	var glass := Mats.glass(Color(0.6, 0.85, 1.0), 0.26)
	var sand := Mats.solid(Color(0.62, 0.52, 0.4), 1.0)
	var soil := Mats.solid(Color(0.3, 0.22, 0.16), 1.0)
	# Aquariums along the east wall: a tall column, a long tank and a cube.
	var col := Vector3(15.55, 0, -4.2)
	Build.cyl(self, 0.5, 0.55, 0.3, dark, col + Vector3(0, 0.15, 0), Vector3.ZERO, 20)
	Build.cyl(self, 0.46, 0.46, 2.3, glass, col + Vector3(0, 1.45, 0), Vector3.ZERO, 20)
	Build.cyl(self, 0.5, 0.5, 0.1, copper, col + Vector3(0, 2.65, 0), Vector3.ZERO, 20)
	Build.cyl(self, 0.44, 0.44, 0.08, sand, col + Vector3(0, 0.34, 0), Vector3.ZERO, 20)
	Build.static_box(self, Vector3(1.0, 2.0, 1.0), col + Vector3(0, 1.0, 0))
	_tank(Vector3(15.6, 0.0, -2.5), Vector3(0.9, 1.0, 1.9), glass, dark, copper, sand, 0.0)
	_tank(Vector3(15.6, 0.0, -0.95), Vector3(0.8, 0.8, 0.8), glass, dark, copper, sand, 0.0)
	Build.label3d(self, "AQUARIUMS · DRY", Vector3(15.9, 2.3, -2.5), 26, Color(0.75, 0.9, 1.0), 0.006, true)
	Interactable.make(self, "aquarium", "Aquariums and terrariums", Vector3(14.5, 0, -1.6), 1.4,
		"Three aquariums and three terrariums, dry and on standby.")
	# Terrariums on a bench along the glass partition.
	Build.box(self, Vector3(3.6, 0.7, 0.75), dark, Vector3(13.6, 0.35, 0.25))
	Build.static_box(self, Vector3(3.6, 1.0, 0.75), Vector3(13.6, 0.5, 0.25))
	for k in 3:
		var p := Vector3(12.45 + k * 1.15, 0.7, 0.25)
		_tank(p, Vector3(1.0, 0.65, 0.65), glass, dark, copper, soil, 0.0)
		for st in 2:
			Build.sphere(self, 0.06 + 0.03 * st, Mats.solid(Color(0.5, 0.46, 0.42), 0.9), p + Vector3(-0.25 + st * 0.4, 0.3, 0.05 * st), Vector3(1.3, 0.7, 1.0), 8)
		Build.segment(self, p + Vector3(0.3, 0.27, 0.1), p + Vector3(0.38, 0.55, 0.05), 0.012, Mats.solid(Color(0.4, 0.32, 0.22), 0.9))
	Build.label3d(self, "TERRARIUMS · EMPTY", Vector3(13.6, 1.85, 0.25), 24, Color(0.8, 1.0, 0.75), 0.006, true)


func _tank(p: Vector3, sz: Vector3, glass: Material, dark: Material, copper: Material, bed: Material, _unused: float) -> void:
	Build.box(self, Vector3(sz.x + 0.08, 0.18, sz.z + 0.08), dark, p + Vector3(0, 0.09, 0))
	Build.box(self, sz, glass, p + Vector3(0, 0.18 + sz.y * 0.5, 0))
	Build.box(self, Vector3(sz.x - 0.06, 0.08, sz.z - 0.06), bed, p + Vector3(0, 0.22, 0))
	# Thin rim at the top instead of a lid, so the tank reads as open glass.
	var ty := 0.2 + sz.y
	for s in [-1.0, 1.0]:
		Build.box(self, Vector3(sz.x + 0.08, 0.05, 0.05), copper, p + Vector3(0, ty, (sz.z * 0.5 + 0.02) * s))
		Build.box(self, Vector3(0.05, 0.05, sz.z + 0.08), copper, p + Vector3((sz.x * 0.5 + 0.02) * s, ty, 0))
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			Build.box(self, Vector3(0.04, sz.y, 0.04), dark, p + Vector3((sz.x * 0.5) * cx, 0.18 + sz.y * 0.5, (sz.z * 0.5) * cz))
	if p.y < 0.1:
		Build.static_box(self, Vector3(sz.x + 0.1, 1.2, sz.z + 0.1), p + Vector3(0, 0.6, 0))


func _build_grow_room() -> void:
	var post := Mats.solid(Color(0.85, 0.87, 0.88), 0.4, 0.3)
	var tray := Mats.solid(Color(0.22, 0.28, 0.25), 0.7)
	var pod := Mats.solid(Color(0.86, 0.8, 0.68), 0.9)
	var dark := Mats.solid(Color(0.16, 0.17, 0.18), 0.6, 0.3)
	var soil := Mats.solid(Color(0.3, 0.22, 0.16), 1.0)
	var paint := Mats.solid(Color(0.45, 0.8, 0.4), 0.7)
	# Two long three-tier hydroponic racks with wide aisles between them.
	var x0 := 10.2
	var x1 := 15.2
	for rz in RACKS_Z:
		for x in [x0, (x0 + x1) * 0.5, x1]:
			for dz in [-0.3, 0.3]:
				Build.box(self, Vector3(0.06, 2.4, 0.06), post, Vector3(x, 1.2, rz + dz))
		for tier in 3:
			var ty := 0.45 + tier * 0.75
			Build.box(self, Vector3(x1 - x0 + 0.1, 0.08, 0.66), tray, Vector3((x0 + x1) * 0.5, ty, rz))
			for k in 15:
				Build.cyl(self, 0.05, 0.05, 0.06, pod, Vector3(x0 + 0.2 + k * 0.33, ty + 0.07, rz + (0.13 if k % 2 == 0 else -0.13)), Vector3.ZERO, 8)
			var led := Mats.emissive(Color(0.95, 0.35, 0.9), 0.0)
			Build.box(self, Vector3(x1 - x0 - 0.1, 0.04, 0.1), led, Vector3((x0 + x1) * 0.5, ty + 0.6, rz))
			_grow_leds.append(led)
		Build.static_box(self, Vector3(x1 - x0 + 0.3, 2.5, 0.75), Vector3((x0 + x1) * 0.5, 1.25, rz))
	# Painted aisle lines on the floor.
	for z: float in [1.55, 4.2, 6.55]:
		Build.box(self, Vector3(7.6, 0.01, 0.06), paint, Vector3(13.0, 0.012, z))
	# Raised soil beds along the south wall: the ship's first real garden.
	for k in 3:
		var bx := 9.9 + k * 2.75
		Build.box(self, Vector3(2.4, 0.45, 1.1), Mats.solid(Color(0.52, 0.42, 0.3), 0.8), Vector3(bx, 0.225, 7.75))
		Build.box(self, Vector3(2.25, 0.04, 0.95), soil, Vector3(bx, 0.46, 7.75))
		Build.static_box(self, Vector3(2.4, 0.8, 1.1), Vector3(bx, 0.4, 7.75))
	_beds = Node3D.new()
	add_child(_beds)
	Build.label3d(self, "GARDEN BEDS", Vector3(12.65, 1.1, 8.2), 26, Color(0.85, 1.0, 0.7), 0.006, true)
	# Water tank feeding the racks, in the east bay.
	var tank := Vector3(17.5, 0, 1.9)
	Build.cyl(self, 0.6, 0.65, 0.2, dark, tank + Vector3(0, 0.1, 0), Vector3.ZERO, 20)
	Build.cyl(self, 0.56, 0.56, 1.9, Mats.glass(Color(0.5, 0.8, 1.0), 0.25), tank + Vector3(0, 1.15, 0), Vector3.ZERO, 20)
	Build.cyl(self, 0.6, 0.6, 0.08, Mats.solid(Color(0.72, 0.42, 0.22), 0.35, 0.6), tank + Vector3(0, 2.12, 0), Vector3.ZERO, 20)
	Build.static_box(self, Vector3(1.3, 2.2, 1.3), tank + Vector3(0, 1.1, 0))
	_tank_label = Build.label3d(self, "WATER · 0 L", tank + Vector3(0, 2.45, 0), 24, Color(0.7, 0.9, 1.0), 0.006, true)
	var wm := Mats.solid(Color(0.25, 0.55, 0.85), 0.1, 0.2)
	_tank_water = Build.cyl(self, 0.52, 0.52, 1.35, wm, tank + Vector3(0, 0.9, 0), Vector3.ZERO, 20)
	_tank_water.visible = false
	var pipe := Mats.solid(Color(0.6, 0.62, 0.64), 0.3, 0.7)
	for rz in RACKS_Z:
		Build.segment(self, tank + Vector3(-0.55, 0.25, 0), Vector3(x1 + 0.1, 0.25, rz), 0.04, pipe)
	# Potting bench and the seed bank along the east wall.
	var pb := Vector3(17.9, 0, 4.4)
	Build.box(self, Vector3(0.8, 0.85, 1.8), Mats.solid(Color(0.55, 0.45, 0.34), 0.8), pb + Vector3(0, 0.42, 0))
	Build.box(self, Vector3(0.85, 0.06, 1.85), Mats.solid(Color(0.85, 0.86, 0.85), 0.4), pb + Vector3(0, 0.88, 0))
	Build.static_box(self, Vector3(0.8, 1.0, 1.8), pb + Vector3(0, 0.5, 0))
	for k in 3:
		Build.cyl(self, 0.13, 0.1, 0.18, Mats.solid(Color(0.72, 0.42, 0.26), 0.8), pb + Vector3(0, 1.0, -0.6 + k * 0.6), Vector3.ZERO, 10)
	Build.box(self, Vector3(0.5, 0.25, 0.4), Mats.solid(Color(0.75, 0.68, 0.5), 0.95), pb + Vector3(0.05, 1.03, 0.0))
	Build.label3d(self, "POTTING", pb + Vector3(0, 1.45, 0), 22, Color(0.9, 1.0, 0.7), 0.006, true)
	var sb := Vector3(18.05, 0, 6.4)
	Build.box(self, Vector3(0.9, 1.7, 1.0), Mats.solid(Color(0.82, 0.84, 0.85), 0.45), sb + Vector3(0, 0.85, 0))
	Build.static_box(self, Vector3(0.9, 1.8, 1.0), sb + Vector3(0, 0.9, 0))
	for k in 4:
		Build.box(self, Vector3(0.04, 0.3, 0.85), dark, sb + Vector3(-0.46, 0.3 + k * 0.38, 0))
	Build.box(self, Vector3(0.04, 0.08, 0.3), Mats.emissive(Color(0.5, 0.85, 1.0), 1.5), sb + Vector3(-0.47, 1.6, 0))
	_drawer = Node3D.new()
	_drawer.position = sb + Vector3(-0.46, 1.06, 0)
	add_child(_drawer)
	Build.box(_drawer, Vector3(0.7, 0.26, 0.8), Mats.solid(Color(0.75, 0.8, 0.85), 0.4, 0.3), Vector3(0.36, 0, 0))
	Build.box(_drawer, Vector3(0.04, 0.3, 0.85), dark, Vector3(0, 0, 0))
	for k in 6:
		Build.cyl(_drawer, 0.04, 0.04, 0.1, Mats.solid([Color(0.9, 0.85, 0.5), Color(0.55, 0.8, 0.5), Color(0.85, 0.5, 0.45)][k % 3], 0.5), Vector3(0.2 + (k / 3) * 0.25, 0.14, -0.25 + (k % 3) * 0.25), Vector3.ZERO, 8)
	Build.label3d(self, "SEED BANK", sb + Vector3(0, 1.95, 0), 24, Color(0.9, 1.0, 0.7), 0.006, true)
	for lp in [Vector3(12.7, 2.9, 1.6), Vector3(12.7, 2.9, 4.2), Vector3(12.7, 2.9, 6.8), Vector3(17.0, 2.9, 4.0)]:
		_lights.append(Build.omni(self, lp, Color(0.95, 0.65, 1.0), 0.0, 6.5))
	# Nursery tray at the front of the first rack, where the Veilbloom is raised.
	var tp := ShipLayout.GROW_TRAY
	var tz: float = RACKS_Z[0] - 0.55
	Build.box(self, Vector3(0.9, 0.12, 0.5), soil, Vector3(tp.x, 0.95, tz))
	Build.label3d(self, "NURSERY", Vector3(tp.x, 1.12, tz - 0.26), 18, Color(0.9, 1.0, 0.7), 0.005)
	_tray = Node3D.new()
	_tray.position = Vector3(tp.x, 1.01, tz)
	add_child(_tray)
	_tray_light = Build.omni(self, Vector3(tp.x, 1.7, tz - 0.2), Color(0.95, 0.5, 1.0), 0.0, 3.0)
	_mist = CPUParticles3D.new()
	_mist.position = Vector3(tp.x, 1.3, tz)
	_mist.emitting = false
	_mist.one_shot = true
	_mist.amount = 40
	_mist.lifetime = 1.6
	_mist.explosiveness = 0.6
	_mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_mist.emission_box_extents = Vector3(0.4, 0.05, 0.2)
	_mist.direction = Vector3(0, -1, 0)
	_mist.spread = 40.0
	_mist.initial_velocity_min = 0.1
	_mist.initial_velocity_max = 0.3
	_mist.gravity = Vector3(0, 0.05, 0)
	_mist.scale_amount_min = 0.5
	_mist.scale_amount_max = 1.2
	var qm := QuadMesh.new()
	qm.size = Vector2(0.12, 0.12)
	qm.material = Mats.particle(Color(0.9, 0.95, 1.0, 0.5))
	_mist.mesh = qm
	add_child(_mist)
	Interactable.make(self, "grow_tray", "Nursery tray", tp, 1.3, "Nursery tray on the first rack: heated soil, a lamp of its own.")
	Interactable.make(self, "seed_bank", "Seed bank", ShipLayout.SEED_BANK, 1.3, "Seed bank: the Meridian's foundation lines in cold storage.")


## Garden beds fill in once the grow room has water.
func _refresh_beds(open: bool) -> void:
	for c in _beds.get_children():
		c.queue_free()
	if not open:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var greens := [Color(0.46, 0.66, 0.42), Color(0.25, 0.5, 0.32), Color(0.5, 0.7, 0.4)]
	for k in 3:
		var bx := 9.9 + k * 2.75
		for i in 7:
			var q := Vector3(bx - 0.95 + i * 0.32, 0.48, 7.75 + rng.randf_range(-0.3, 0.3))
			var m := Mats.solid(greens[(i + k) % 3], 0.7)
			var h := rng.randf_range(0.12, 0.3)
			for s2 in 4:
				var a := TAU * s2 / 4.0 + rng.randf()
				Build.sphere(_beds, 0.5, m, q + Vector3(cos(a) * 0.06, h * 0.5, sin(a) * 0.06), Vector3(0.07, h, 0.035), 6).rotation = Vector3(sin(a) * 0.5, a, cos(a) * 0.5)


func _emit(sz: Vector3, c: Color, pos: Vector3) -> StandardMaterial3D:
	var m := Mats.emissive(c, 0.0)
	Build.box(self, sz, m, pos)
	return m


func _glow_add(m: StandardMaterial3D, energy: float) -> void:
	_glow.append([m, energy])


# ------------------------------------------------------------------ state

func set_power(on: bool, animate: bool) -> void:
	_powered = on
	for l in _lights:
		l.light_energy = 1.0 if on else 0.0
	for g in _glow:
		(g[0] as StandardMaterial3D).emission_energy_multiplier = float(g[1]) if on else 0.0
	for m in _grow_leds:
		m.emission_energy_multiplier = (1.4 if GameState.has_flag("ch3_greenhouse_open") else 0.35) if on else 0.0
	_holo_mat.albedo_color.a = 0.08 if on else 0.0
	_door_lamp.albedo_color = Color(0.3, 1.0, 0.5) if on else Color(1.0, 0.25, 0.15)
	_door_lamp.emission = _door_lamp.albedo_color
	_door_body.collision_layer = 0 if on else 1
	var d := ShipLayout.SCI_DOOR
	var zl := d.z - (1.45 if on else 0.5)
	var zr := d.z + (1.45 if on else 0.5)
	if animate:
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_door_l, "position:z", zl, 1.2).set_trans(Tween.TRANS_SINE)
		tw.tween_property(_door_r, "position:z", zr, 1.2).set_trans(Tween.TRANS_SINE)
	else:
		_door_l.position.z = zl
		_door_r.position.z = zr
	refresh()


## Grow room: unlocked once the drip manifold feeds the ship tank.
func refresh_grow(animate := false) -> void:
	var open := GameState.has_flag("ch3_greenhouse_open")
	_gr_door_body.collision_layer = 0 if open else 1
	_gr_lock.albedo_color = Color(0.3, 1.0, 0.5) if open else Color(1.0, 0.25, 0.15)
	_gr_lock.emission = _gr_lock.albedo_color
	_gr_label.text = "GROW ROOM · OPEN" if open else "GROW ROOM · LOCKED — NEEDS WATER"
	_tank_label.text = ("WATER · %d L" % (180 if Habitat.greenhouse_fed() else 120)) if open else "WATER · 0 L"
	_tank_water.visible = open
	var x := 10.25 - (1.55 if open else 0.0)
	if animate and open != _gr_open:
		create_tween().tween_property(_gr_door, "position:x", x, 1.4).set_trans(Tween.TRANS_SINE)
	else:
		_gr_door.position.x = x
	_gr_open = open
	_refresh_beds(open)
	for m in _grow_leds:
		m.emission_energy_multiplier = (1.4 if open else 0.35) if _powered else 0.0
	_refresh_tray()


func _refresh_tray() -> void:
	var v: Dictionary = Habitat.h()["veil"]
	var st := str(v["stage"])
	var sig := "%s%.2f%s%s%.1f%s" % [st, snappedf(float(v["grow"]), 0.05), Chapter3.tray()["k"], Chapter3.tray()["taken"], snappedf(Chapter3.tray_progress(), 0.1), Chapter3.tree_pot()]
	if sig == _tray_sig:
		return
	_tray_sig = sig
	for c in _tray.get_children():
		c.queue_free()
	var tr: Dictionary = Chapter3.tray()
	var tk := str(tr["k"])
	var in_tray := tk != "" and not bool(tr["taken"]) and Chapter3.tree_pot() == ""
	_tray_light.light_energy = 0.8 if (st in ["growing", "ready"] or in_tray) and _powered else 0.0
	if not st in ["growing", "ready"]:
		if in_tray:
			# A later species raised in the tray: its real model, growing with the batch.
			var pn := Node3D.new()
			pn.scale = Vector3.ONE * (0.15 + 0.35 * Chapter3.tray_progress()) * ((0.05 if tk == "stiltpalm" else 0.12) if tk in PlantModels.TREES else 1.0)
			_tray.add_child(pn)
			if Chapter3.potted(tk):
				# A sapling pot instead of a tray of plugs: a sand urn for the palm, a tub for the rest.
				var palm := tk == "stiltpalm"
				var pm := Mats.solid(Color(0.86, 0.72, 0.5), 0.75) if palm else Mats.solid(Color(0.18, 0.22, 0.2), 0.4, 0.7)
				var ph := 0.3 if palm else 0.2
				Build.cyl(_tray, 0.11 if palm else 0.17, 0.09 if palm else 0.14, ph, pm, Vector3(0, ph * 0.5, 0), Vector3.ZERO, 14)
				Build.cyl(_tray, 0.1 if palm else 0.155, 0.1 if palm else 0.155, 0.02, Mats.solid(Color(0.88, 0.76, 0.5) if palm else Color(0.28, 0.2, 0.15), 0.95), Vector3(0, ph, 0), Vector3.ZERO, 14)
				pn.position.y = ph
				pn.scale *= 1.6
			var rng := RandomNumberGenerator.new()
			rng.seed = 31
			PlantModels.build(tk, pn, "thriving", false, rng)
		return
	var g := clampf(float(v["grow"]), 0.05, 1.0)
	var stem := Mats.solid(Color(0.42, 0.58, 0.48), 0.7)
	var n := Node3D.new()
	n.scale = Vector3.ONE * (0.25 + 0.75 * g) * 0.6
	_tray.add_child(n)
	Build.cyl(n, 0.025, 0.035, 0.9, stem, Vector3(0, 0.45, 0), Vector3.ZERO, 6)
	for s in [-1.0, 1.0]:
		Build.box(n, Vector3(0.3, 0.02, 0.1), stem, Vector3(0.15 * s, 0.3, 0), Vector3(0, 0, 25.0 * s))
	if g > 0.6:
		Build.sphere(n, 0.17, Mats.emissive(Color(0.88, 0.94, 1.0), 0.6 * g), Vector3(0.06, 0.84, 0), Vector3(1.0, 1.3, 1.0), 12)


## Analysis screen and fridge follow the stored samples.
func refresh() -> void:
	var core := GameState.has_flag(Chapter2.CORE_STORED)
	var ice := GameState.has_flag(Chapter2.ICE_STORED)
	for v in _core_vials:
		v.visible = core
	_ice_vial.visible = ice
	_lab_screen.emission_energy_multiplier = 0.7 if _powered else 0.0
	if not _powered:
		_lab_text.text = ""
		return
	var lines := ["SAMPLE ANALYSIS"]
	lines.append("CORES: 3 · DRY · BASALT, CLAY" if core else "CORES: —")
	lines.append("WATER: H2O + CHLORIDE SALTS" if ice else "WATER: —")
	lines.append("ORGANICS: INCONCLUSIVE" if ice else ("AWAITING SAMPLES" if not core else "ANALYSERS RUNNING"))
	_lab_text.text = "\n".join(lines)


## Starter seedlings: none, sprouting (grow with germination), or gone once collected.
func _refresh_germ() -> void:
	var g := Chapter3.germ_progress()
	var sown := GameState.has_flag(Chapter3.STARTER_SOWN)
	var taken := GameState.has_flag(Chapter3.STARTERS_TAKEN)
	var sig := "%s%s%.2f" % [sown, taken, snappedf(g, 0.1)]
	if sig == _germ_sig:
		return
	_germ_sig = sig
	for c in _germ.get_children():
		c.queue_free()
	_germ_lamp.emission_energy_multiplier = 1.6 if (sown and not taken and _powered) else 0.0
	if not sown or taken:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for side in [-1.0, 1.0]:
		var col := Color(0.46, 0.66, 0.42) if side < 0 else Color(0.25, 0.5, 0.32)
		var m := Mats.solid(col, 0.7)
		for k in 6:
			var q := Vector3(0.16 * side + rng.randf_range(-0.1, 0.1), 0, rng.randf_range(-0.19, 0.19))
			var h := 0.02 + 0.12 * g * rng.randf_range(0.7, 1.1)
			Build.segment(_germ, q, q + Vector3(0, h, 0), 0.006, m)
			if g > 0.25:
				for s2 in [-1.0, 1.0]:
					Build.sphere(_germ, 0.5, m, q + Vector3(0.02 * s2, h, 0), Vector3(0.05, 0.012, 0.03) * (0.5 + g), 6)


func _process(delta: float) -> void:
	if not _powered:
		return
	_t += delta
	if fmod(_t, 1.0) < delta:
		_refresh_tray()
		_refresh_germ()
	var busy := GameState.has_flag(Chapter2.CORE_STORED) or GameState.has_flag(Chapter2.ICE_STORED)
	if Settings.reduced_motion:
		return
	_lab_burst = maxf(_lab_burst - delta, 0.0)
	var fast := 4.0 if _lab_burst > 0.0 else 1.0
	_rotor.rotation.y += delta * (25.0 if busy or _lab_burst > 0.0 else 1.5) * (2.0 if _lab_burst > 0.0 else 1.0)
	_holo.rotation.y = _t * 0.5
	_holo_mat.albedo_color.a = 0.08 + 0.025 * sin(_t * 3.0)
	_arm.rotation.y = sin(_t * 0.6 * fast) * 0.9
	_arm_fore.rotation.x = 0.3 + sin(_t * 0.9 * fast) * 0.35
	if _drawer_t > 0.0:
		_drawer_t = maxf(_drawer_t - delta, 0.0)
		# Out over the first half second, held, then back in.
		var e := smoothstep(3.0, 2.5, _drawer_t) * smoothstep(0.0, 0.6, _drawer_t)
		_drawer.position.x = 18.05 - 0.46 - 0.55 * e


## E-1 just used something in the wing: give the machine a visible reaction.
func on_action(id: String) -> void:
	match id:
		"lab":
			_lab_burst = 5.0
			_lab_screen.emission_energy_multiplier = 1.4 if _powered else 0.0
		"seed_bank":
			_drawer_t = 3.0
		"grow_tray":
			_mist.restart()
			_mist.emitting = true
