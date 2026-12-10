class_name Ch4Interior
extends Node3D
## Chapter 4 inside the ship: the MX-3's stall in the garage (the unit shows each repair as
## it is made, and is gone while it is out at the mine), crate C-7 with the spare motor in
## the cargo hold, and R-2's storm spot. (The foundry is a module outside: FoundryModule.)

var _groups: Dictionary = {}
var _miner: MiningUnit
var _t := 0.0
var _steel: StandardMaterial3D
var _dark: StandardMaterial3D
var _hazard: StandardMaterial3D


func _ready() -> void:
	name = "Ch4Interior"
	_steel = Mats.solid(Color(0.55, 0.56, 0.58), 0.4, 0.6)
	_dark = Mats.solid(Color(0.14, 0.14, 0.15), 0.7, 0.3)
	_hazard = Mats.solid(Color(0.9, 0.7, 0.15), 0.7)
	_build_stall()
	_build_crate_area()
	Chapter4.fx.connect(_on_fx)
	_sync(true)


func _process(delta: float) -> void:
	_t += delta
	if not GameState.active:
		return
	_sync(false)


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
		"MX-3 \"Burrow\", the Meridian's mining unit. It cuts rock with a drum on its boom and carries ore up a conveyor to its hopper.")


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


# ------------------------------------------------------------ cargo hold

func _build_crate_area() -> void:
	Interactable.make(self, "motor_crate", "Crate C-7", Chapter4.MOTOR_CRATE + Vector3(1.0, 0, 0), 1.4,
		"Crate C-7 from the Meridian's manifest: MX-3 spares, drive motor.")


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
