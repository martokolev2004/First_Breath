extends Node3D
## Ship interior: a closer cutaway room with the charging cradle, auxiliary power panel,
## main terminal, lab bench, dry aquarium, work area, ramp hatch and the cargo bay.
## Visual state always mirrors GameState flags; changes animate, loads apply instantly.

signal transition_requested(scene: String, spawn: String)


var camera: IsoCamera
var player: Explorer
var env: Environment
var _emergency: Array[OmniLight3D] = []
var _ceiling: Array[Dictionary] = []
var _markers: Array[StandardMaterial3D] = []
var _screen_mat: StandardMaterial3D
var _screen_label: Label3D
var _term_keys: StandardMaterial3D
var _term_side: Array = []
var _term_side_labels: Array = []
var _term_leds: Array[StandardMaterial3D] = []
var _term_emblem: Node3D
var _term_core: StandardMaterial3D
var _term_strip: StandardMaterial3D
var _term_glow: OmniLight3D
var _ramp_btn_mat: StandardMaterial3D
var _ramp_label: Label3D
var _lever: Node3D
var _panel_lamp: StandardMaterial3D
var _hatch: Node3D
var _hatch_closed_body: StaticBody3D
var _ramp_body: StaticBody3D
var _ramp_area: Area3D
var _outside_light: SpotLight3D
var _outside_glow: MeshInstance3D
var _outside_dust: CPUParticles3D
var _shutter: Node3D
var _shutter_body: StaticBody3D
var _garage_leds: Array[StandardMaterial3D] = []
var _garage_screen: StandardMaterial3D
var _crane: Node3D
var _bay_light: OmniLight3D
var _bay_roof: MeshInstance3D
var _heavy: HeavyRobot
var _heavy_body: StaticBody3D
var _hold_light: OmniLight3D
var _work_light: OmniLight3D
var _fab_glow: StandardMaterial3D
var _fab_part: MeshInstance3D
var _fab_gantry: Node3D
var _fab_head: Node3D
var _fab_nozzle: StandardMaterial3D
var _fab_status: StandardMaterial3D
var _job_screen: StandardMaterial3D
var _weld_glow: StandardMaterial3D
var _arm: Node3D
var _arm_shoulder: Node3D
var _arm_elbow: Node3D
var _spark: StandardMaterial3D
var _spark_ball: MeshInstance3D
var _spark_light: OmniLight3D
var _burst := 0.0  # seconds of busy workshop after E-1 works at the bench
var _bay_door: Node3D
var _crates: Node3D
var _crates_sig := ""
var _cradle_mat: StandardMaterial3D
var _wing: ScienceWing
var _cradle_meter: Node3D
var _cradle_light: SpotLight3D
var _cradle_sparks: CPUParticles3D
var _cradle_label: Label3D
var _t := 0.0
var _grace := 1.0
var _charging := false
var _cable_bad: Node3D  # the burnt feed lead (chapter 1, until replaced)
var _cable_good: Node3D
var _fault_sparks: CPUParticles3D


func _ready() -> void:
	name = "Interior"
	_build_env()
	_build_room()
	_build_cradle()
	_build_markers()
	_build_aux_panel()
	_build_terminal()
	_build_lab_and_aquarium()
	_build_ramp()
	_build_bay()
	_build_ceiling_lights()
	GameState.flag_changed.connect(_on_flag)
	_apply_power(false)
	_apply_computer()
	_apply_ramp(false)
	_apply_bay(false)


func setup(p: Explorer, cam: IsoCamera) -> void:
	player = p
	camera = cam
	_apply_power(false)
	_sync_crates()


func get_spawn(spawn: String) -> Dictionary:
	if spawn == "ramp_inside":
		return {"pos": ShipLayout.SPAWN_RAMP + Vector3(0, 0.05, 0), "yaw": 0.0, "name": spawn}
	var to_marker: Vector3 = ShipLayout.MARKERS[0] - ShipLayout.CRADLE
	return {"pos": ShipLayout.SPAWN_START + Vector3(0, 0.05, 0), "yaw": atan2(-to_marker.x, -to_marker.z), "name": "start"}


func validate_position(pos: Vector3) -> Vector3:
	if is_nan(pos.x):
		return get_spawn("start")["pos"]
	var in_room := pos.x > -7.6 and pos.x < 7.6 and pos.z > -4.6 and pos.z < 4.6
	var in_bay := GameState.has_flag(Mission.BAY) and pos.x > ShipLayout.BAY_X_MIN + 0.5 and (
		(pos.x <= -7.6 and pos.z > -4.5 and pos.z < 4.4) or (pos.x < -8.8 and pos.z > ShipLayout.GARAGE_Z_MIN + 0.5 and pos.z < 4.4))
	var in_wing := GameState.has_flag(Mission.AUX) and pos.x >= 7.6 and pos.x < 15.9 and pos.z > -4.6 and pos.z < 0.3
	if GameState.has_flag("ch3_greenhouse_open") and pos.x > 8.6 and pos.x < ScienceWing.GX1 - 0.3 and pos.z >= 0.3 and pos.z < ScienceWing.GZ1 - 0.3:
		in_wing = true
	if not (in_room or in_bay or in_wing):
		return get_spawn("ramp_inside" if GameState.has_flag(Mission.RAMP) else "start")["pos"]
	pos.y = 0.05
	return pos


# ---------------------------------------------------------------- building

func _build_env() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.02, 0.025)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.3, 0.28)
	env.ambient_light_energy = 0.08
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	add_child(we)


func _build_room() -> void:
	var floor_mat := Mats.solid(Color(0.36, 0.35, 0.34), 0.8, 0.2)
	var wall_mat := Mats.solid(Color(0.74, 0.72, 0.67), 0.6, 0.1)
	var rib_mat := Mats.solid(Color(0.55, 0.53, 0.5), 0.5, 0.3)
	var copper := Mats.solid(Color(0.72, 0.42, 0.22), 0.35, 0.6)
	var dust_mat := Mats.solid(Color(0.6, 0.45, 0.33), 1.0)
	# Floor with grating stripes and a dusting of storm dust.
	Build.box(self, Vector3(16.4, 0.2, 10.4), floor_mat, Vector3(0, -0.1, 0))
	Build.static_box(self, Vector3(30, 0.2, 10.4), Vector3(-3, -0.1, 0))
	for x in range(-7, 8, 2):
		Build.box(self, Vector3(0.05, 0.01, 10.0), Mats.solid(Color(0.28, 0.27, 0.27), 0.9), Vector3(x, 0.005, 0))
	for p in [Vector3(-2, 0.012, 2.5), Vector3(4, 0.012, -1.5), Vector3(-6, 0.012, -2.5)]:
		Build.cyl(self, 1.2, 1.4, 0.01, dust_mat, p, Vector3.ZERO, 12).scale = Vector3(1.4, 1, 0.8)
	# Back walls (north, west) full height; front walls (south, east) low cutaway.
	Build.box(self, Vector3(16.4, 4.0, 0.3), wall_mat, Vector3(0, 2.0, -5.15))
	Build.box(self, Vector3(0.3, 4.0, 2.0), wall_mat, Vector3(-8.15, 2.0, -4.0))
	Build.box(self, Vector3(0.3, 4.0, 4.0), wall_mat, Vector3(-8.15, 2.0, 3.0))
	Build.box(self, Vector3(0.3, 0.8, 4.0), wall_mat, Vector3(-8.15, 3.6, -1.0))
	Build.box(self, Vector3(10.2, 0.7, 0.3), wall_mat, Vector3(-2.9, 0.35, 5.15))
	Build.box(self, Vector3(3.2, 0.7, 0.3), wall_mat, Vector3(6.4, 0.35, 5.15))
	# East wall, with the doorway to the science hall at z -2.5..-0.5.
	Build.box(self, Vector3(0.3, 0.7, 2.7), wall_mat, Vector3(8.15, 0.35, -3.85))
	Build.box(self, Vector3(0.3, 0.7, 5.7), wall_mat, Vector3(8.15, 0.35, 2.35))
	for x in [-6.0, -2.0, 2.0, 6.0]:
		Build.box(self, Vector3(0.35, 4.0, 0.15), rib_mat, Vector3(x, 2.0, -4.95))
	Build.box(self, Vector3(16.4, 0.15, 0.2), copper, Vector3(0, 0.75, -4.95))
	Build.label3d(self, "HALCYON-3  ·  DECK 1", Vector3(-5.5, 3.4, -4.98), 40, Color(0.9, 0.8, 0.6))
	# Collisions (full height, even where the visible wall is low).
	Build.static_box(self, Vector3(16.6, 5, 0.4), Vector3(0, 2.5, -5.2))
	Build.static_box(self, Vector3(0.4, 5, 2.0), Vector3(-8.2, 2.5, -4.0))
	Build.static_box(self, Vector3(0.4, 5, 4.0), Vector3(-8.2, 2.5, 3.0))
	Build.static_box(self, Vector3(10.2, 5, 0.4), Vector3(-2.9, 2.5, 5.2))
	Build.static_box(self, Vector3(3.2, 5, 0.4), Vector3(6.4, 2.5, 5.2))
	Build.static_box(self, Vector3(0.4, 5, 2.8), Vector3(8.2, 2.5, -3.9))
	Build.static_box(self, Vector3(0.4, 5, 5.8), Vector3(8.2, 2.5, 2.4))
	# Emergency lighting.
	for p in [Vector3(-6.5, 3.2, -4.3), Vector3(5.5, 3.2, -4.3), Vector3(-1.0, 3.2, 4.0)]:
		_emergency.append(Build.omni(self, p, Color(1.0, 0.2, 0.12), 0.9, 9.0))
		Build.box(self, Vector3(0.3, 0.15, 0.15), Mats.emissive(Color(1.0, 0.2, 0.1), 1.5), p + Vector3(0, 0.2, -0.4))


func _build_cradle() -> void:
	var c := ShipLayout.CRADLE
	var copper := Mats.solid(Color(0.72, 0.42, 0.22), 0.35, 0.6)
	var dark := Mats.solid(Color(0.16, 0.16, 0.17), 0.6, 0.4)
	var steel := Mats.solid(Color(0.55, 0.56, 0.58), 0.3, 0.7)
	var stripe := Mats.solid(Color(0.9, 0.7, 0.15), 0.7)
	_cradle_mat = Mats.emissive(Color(0.3, 1.0, 0.6), 0.0)
	# Round docking pad: stepped base, glowing guide rings and two contact rails.
	Build.cyl(self, 1.05, 1.15, 0.08, dark, c + Vector3(0, 0.04, 0), Vector3.ZERO, 32)
	Build.cyl(self, 0.9, 0.95, 0.05, steel, c + Vector3(0, 0.1, 0), Vector3.ZERO, 32)
	Build.torus(self, 0.86, 0.94, _cradle_mat, c + Vector3(0, 0.12, 0), Vector3.ZERO, Vector3(1, 0.3, 1))
	Build.torus(self, 0.42, 0.48, _cradle_mat, c + Vector3(0, 0.12, 0), Vector3.ZERO, Vector3(1, 0.3, 1))
	for s in [-1.0, 1.0]:
		Build.box(self, Vector3(0.08, 0.04, 0.9), copper, c + Vector3(0.22 * s, 0.13, 0))
	# Hazard chevrons on the floor around the pad.
	for i in 8:
		var a := TAU * i / 8.0
		Build.box(self, Vector3(0.3, 0.012, 0.1), stripe, c + Vector3(cos(a) * 1.3, 0.006, sin(a) * 1.3), Vector3(0, -rad_to_deg(a) + 45, 0))
	# Charging tower on the wall side with a level meter and an arm over the pad.
	var tower := c + Vector3(-1.35, 0, 0)
	Build.box(self, Vector3(0.5, 2.3, 1.1), dark, tower + Vector3(0, 1.15, 0))
	Build.box(self, Vector3(0.54, 0.08, 1.14), copper, tower + Vector3(0, 2.3, 0))
	Build.static_box(self, Vector3(0.5, 2.3, 1.1), tower + Vector3(0, 1.15, 0))
	Build.box(self, Vector3(0.04, 1.5, 0.22), Mats.solid(Color(0.05, 0.05, 0.05), 0.4), tower + Vector3(0.27, 1.2, 0))
	_cradle_meter = Node3D.new()
	_cradle_meter.position = tower + Vector3(0.3, 0.47, 0)
	add_child(_cradle_meter)
	Build.box(_cradle_meter, Vector3(0.03, 1.46, 0.16), _cradle_mat, Vector3(0, 0.73, 0))
	# The arm: two segments and a downward emitter head with a light.
	Build.segment(self, tower + Vector3(0, 2.2, 0), c + Vector3(-0.35, 2.55, 0), 0.08, steel)
	Build.segment(self, c + Vector3(-0.35, 2.55, 0), c + Vector3(0, 2.35, 0), 0.07, steel)
	Build.cyl(self, 0.22, 0.12, 0.2, dark, c + Vector3(0, 2.25, 0), Vector3.ZERO, 16)
	Build.cyl(self, 0.18, 0.18, 0.02, _cradle_mat, c + Vector3(0, 2.14, 0), Vector3.ZERO, 16)
	_cradle_light = Build.spot(self, c + Vector3(0, 2.1, 0), Vector3(-90, 0, 0), Color(0.4, 1.0, 0.7), 0.0, 4.0, 30.0)
	# Feed lead from the tower to the pad: burnt through at landing (a melted stub at the tower,
	# a charred loose end on the floor), replaced in chapter 1 by a fresh copper-sleeved lead.
	var a0 := tower + Vector3(0.25, 0.2, 0.35)
	var a1 := c + Vector3(-0.95, 0.05, 0.35)
	_cable_bad = Node3D.new()
	add_child(_cable_bad)
	var char_mat := Mats.solid(Color(0.06, 0.05, 0.05), 0.95)
	var melt := Mats.solid(Color(0.22, 0.14, 0.08), 0.9)
	Build.segment(_cable_bad, a0, a0.lerp(a1, 0.3) + Vector3(0, -0.12, 0), 0.05, char_mat)
	Build.sphere(_cable_bad, 0.09, melt, a0.lerp(a1, 0.3) + Vector3(0, -0.12, 0))
	Build.segment(_cable_bad, a0.lerp(a1, 0.55) + Vector3(0.05, -0.15, 0.12), a1, 0.05, char_mat)
	Build.sphere(_cable_bad, 0.07, melt, a0.lerp(a1, 0.55) + Vector3(0.05, -0.15, 0.12))
	Build.box(_cable_bad, Vector3(0.36, 0.01, 0.3), Mats.solid(Color(0.08, 0.07, 0.06), 1.0), a0.lerp(a1, 0.42) + Vector3(0, -0.17, 0.05))
	_cable_good = Node3D.new()
	add_child(_cable_good)
	Build.segment(_cable_good, a0, a1, 0.055, Mats.solid(Color(0.12, 0.12, 0.13), 0.6))
	for k in 3:
		Build.cyl(_cable_good, 0.075, 0.075, 0.08, copper, a0.lerp(a1, 0.2 + 0.3 * k), Vector3(0, 0, 90) if absf(a1.x - a0.x) > absf(a1.z - a0.z) else Vector3(90, 0, 0), 10)
	_fault_sparks = Build.dust_particles(18, Vector3(0.1, 0.05, 0.1), Color(1.0, 0.7, 0.25, 0.95), 1.4, 0.04)
	_fault_sparks.position = a0 + Vector3(0, -0.05, 0)
	_fault_sparks.direction = Vector3(0.4, 1, 0)
	_fault_sparks.spread = 45.0
	_fault_sparks.lifetime = 0.5
	_fault_sparks.emitting = false
	add_child(_fault_sparks)
	# Charge sparkles while docked.
	_cradle_sparks = Build.dust_particles(40, Vector3(0.6, 0.1, 0.6), Color(0.5, 1.0, 0.75, 0.8), 0.6, 0.08)
	_cradle_sparks.position = c + Vector3(0, 0.2, 0)
	_cradle_sparks.direction = Vector3(0, 1, 0)
	_cradle_sparks.spread = 10.0
	_cradle_sparks.lifetime = 1.6
	_cradle_sparks.preprocess = 0.0
	_cradle_sparks.emitting = false
	add_child(_cradle_sparks)
	_cradle_label = Build.label3d(self, "E-1 CRADLE", tower + Vector3(0.3, 2.6, 0), 28, Color(0.9, 0.8, 0.6))
	_cradle_label.rotation_degrees = Vector3(0, 90, 0)
	_cradle_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	Interactable.make(self, "cradle", "Charging cradle", ShipLayout.CRADLE + Vector3(-0.8, 0, 0.3), 1.5,
		"My charging cradle. It recharges me whenever ship power is on and I park on the pad.", false).scan_range = 8.0


func _build_markers() -> void:
	for i in ShipLayout.MARKERS.size():
		var p: Vector3 = ShipLayout.MARKERS[i]
		var nxt: Vector3 = ShipLayout.MARKERS[mini(i + 1, ShipLayout.MARKERS.size() - 1)] if i < ShipLayout.MARKERS.size() - 1 else ShipLayout.AUX_PANEL
		var dir := (nxt - p).normalized()
		var yaw := rad_to_deg(atan2(dir.x, dir.z))
		var mat := Mats.emissive(Color(1.0, 0.62, 0.18), 1.5)
		var holder := Node3D.new()
		holder.position = p + Vector3(0, 0.02, 0)
		holder.rotation_degrees = Vector3(0, yaw, 0)
		add_child(holder)
		Build.box(holder, Vector3(0.08, 0.02, 0.55), mat, Vector3(0.17, 0, -0.06), Vector3(0, 40, 0))
		Build.box(holder, Vector3(0.08, 0.02, 0.55), mat, Vector3(-0.17, 0, -0.06), Vector3(0, -40, 0))
		_markers.append(mat)


func _build_aux_panel() -> void:
	var p := ShipLayout.AUX_PANEL
	var panel := Mats.solid(Color(0.3, 0.3, 0.32), 0.6, 0.3)
	var stripe := Mats.solid(Color(0.9, 0.7, 0.15), 0.7)
	Build.box(self, Vector3(1.4, 1.8, 0.3), panel, Vector3(p.x, 1.3, -4.85))
	for i in 5:
		Build.box(self, Vector3(0.18, 0.08, 0.02), stripe, Vector3(p.x - 0.5 + i * 0.25, 2.25, -4.69), Vector3(0, 0, 40))
	Build.label3d(self, "AUX POWER", Vector3(p.x, 2.45, -4.68), 30, Color(1.0, 0.85, 0.5))
	_panel_lamp = Mats.emissive(Color(1.0, 0.3, 0.15), 1.5)
	Build.sphere(self, 0.06, _panel_lamp, Vector3(p.x + 0.45, 1.9, -4.68), Vector3.ONE, 8)
	_lever = Node3D.new()
	_lever.position = Vector3(p.x, 1.3, -4.66)
	add_child(_lever)
	Build.box(_lever, Vector3(0.08, 0.55, 0.08), Mats.solid(Color(0.8, 0.78, 0.72), 0.4), Vector3(0, 0.27, 0.05))
	Build.sphere(_lever, 0.08, Mats.solid(Color(0.85, 0.2, 0.1), 0.5), Vector3(0, 0.55, 0.05), Vector3.ONE, 10)
	_lever.rotation_degrees = Vector3(-15, 0, 0)
	Interactable.make(self, "aux_power", "Auxiliary power panel", Vector3(p.x, 0, p.z), 1.6,
		"Auxiliary power panel. Manual lever, independent of the ship computer.")


func _build_terminal() -> void:
	var p := ShipLayout.TERMINAL
	var desk := Mats.solid(Color(0.24, 0.25, 0.28), 0.45, 0.4)
	var trim := Mats.solid(Color(0.72, 0.42, 0.22), 0.35, 0.6)
	var black := Mats.solid(Color(0.05, 0.05, 0.06), 0.3, 0.5)
	var cyan := Color(0.3, 0.8, 1.0)
	# Console desk with a sloped, backlit control deck.
	Build.box(self, Vector3(3.4, 0.82, 0.9), desk, Vector3(p.x, 0.41, -4.5))
	Build.box(self, Vector3(3.5, 0.06, 1.0), trim, Vector3(p.x, 0.84, -4.48))
	Build.box(self, Vector3(3.0, 0.06, 0.55), black, Vector3(p.x, 0.93, -4.22), Vector3(14, 0, 0))
	Build.static_box(self, Vector3(3.4, 1.0, 0.9), Vector3(p.x, 0.5, -4.5))
	_term_keys = Mats.emissive(Color(1.0, 0.7, 0.35), 0.0)
	for row in 3:
		for k in 10:
			Build.box(self, Vector3(0.2, 0.02, 0.1), _term_keys, Vector3(p.x - 1.17 + k * 0.26, 0.97 + row * 0.03, -4.36 + row * 0.13), Vector3(14, 0, 0))
	# Main screen in a thick bezel, flanked by two angled side screens.
	Build.box(self, Vector3(2.3, 1.45, 0.12), black, Vector3(p.x, 1.85, -4.95), Vector3(-6, 0, 0))
	_screen_mat = Mats.emissive(Color(0.25, 0.55, 0.8), 0.0)
	_screen_mat.albedo_color = Color(0.04, 0.05, 0.06)
	Build.box(self, Vector3(2.1, 1.25, 0.08), _screen_mat, Vector3(p.x, 1.85, -4.88), Vector3(-6, 0, 0))
	_screen_label = Build.label3d(self, "", Vector3(p.x, 1.88, -4.8), 34, Color(0.75, 0.95, 1.0), 0.0045)
	_screen_label.rotation_degrees = Vector3(-6, 0, 0)
	_term_side = []
	_term_side_labels = []
	for sd: float in [-1.0, 1.0]:
		var c := Vector3(p.x + 1.55 * sd, 1.75, -4.72)
		var yaw := -28.0 * sd
		Build.box(self, Vector3(1.0, 0.82, 0.1), black, c + Vector3(0, 0, -0.04), Vector3(-6, yaw, 0))
		var m := Mats.emissive(Color(1.0, 0.65, 0.3) if sd < 0 else cyan, 0.0)
		m.albedo_color = Color(0.04, 0.04, 0.05)
		Build.box(self, Vector3(0.88, 0.7, 0.06), m, c + Vector3(0.0, 0, 0.02), Vector3(-6, yaw, 0))
		_term_side.append(m)
		var nrm := Vector3(sin(deg_to_rad(yaw)), 0.0, cos(deg_to_rad(yaw)))
		var l := Build.label3d(self, "", c + nrm * 0.1, 28, Color(1.0, 0.9, 0.7) if sd < 0 else Color(0.85, 1.0, 1.0), 0.0045)
		l.rotation_degrees = Vector3(-6, yaw, 0)
		_term_side_labels.append(l)
		# Server rack with status LEDs and a cable run up the wall.
		var rx := p.x + 2.35 * sd
		Build.box(self, Vector3(0.55, 2.4, 0.65), desk, Vector3(rx, 1.2, -4.65))
		Build.box(self, Vector3(0.47, 2.2, 0.02), black, Vector3(rx, 1.2, -4.31))
		for r in 9:
			var led := Mats.emissive(Color(0.4, 1.0, 0.6) if (r + int(sd)) % 3 != 0 else Color(1.0, 0.6, 0.2), 0.0)
			Build.box(self, Vector3(0.06, 0.04, 0.02), led, Vector3(rx - 0.15 + (r % 3) * 0.15, 0.5 + r * 0.22, -4.29))
			_term_leds.append(led)
		Build.segment(self, Vector3(rx, 2.4, -4.8), Vector3(rx - 0.4 * sd, 3.9, -4.95), 0.06, black)
	# VESTA's emblem above the screens: a slowly turning ring around a core.
	_term_emblem = Node3D.new()
	_term_emblem.position = Vector3(p.x, 2.95, -4.85)
	add_child(_term_emblem)
	_term_core = Mats.emissive(cyan, 0.0)
	Build.torus(_term_emblem, 0.26, 0.31, _term_core, Vector3.ZERO, Vector3(90, 0, 0))
	Build.torus(_term_emblem, 0.16, 0.19, _term_core, Vector3.ZERO, Vector3(90, 0, 0))
	Build.sphere(_term_emblem, 0.08, _term_core, Vector3.ZERO, Vector3.ONE, 10)
	Build.label3d(self, "VESTA", Vector3(p.x + 0.55, 2.95, -4.84), 30, Color(0.75, 0.95, 1.0), 0.005)
	# Light strip on the floor in front of the console.
	_term_strip = Mats.emissive(cyan, 0.0)
	Build.box(self, Vector3(3.4, 0.02, 0.08), _term_strip, Vector3(p.x, 0.01, -3.96))
	_term_glow = Build.omni(self, Vector3(p.x, 1.6, -4.0), Color(0.45, 0.8, 1.0), 0.0, 4.5)
	Interactable.make(self, "terminal", "Main terminal", Vector3(p.x, 0, p.z), 1.6,
		"Main terminal: VESTA, ship status, journal access and the Meridian channel.")


func _build_lab_and_aquarium() -> void:
	var steel := Mats.solid(Color(0.6, 0.6, 0.62), 0.35, 0.5)
	_wing = ScienceWing.new()
	add_child(_wing)
	_build_workshop(steel)
	var w := ShipLayout.WORKBENCH
	Interactable.make(self, "workbench", "Workshop", w + Vector3(0, 0, -0.7), 1.5, "Workshop: bench, vise, fabricator, tool cabinet and the spare-parts bins.")


## Workshop in the south-west of the deck: a long steel bench with a vise, a parts
## fabricator, a tool cabinet, parts bins, a work lamp and a marked floor zone.
func _build_workshop(steel: Material) -> void:
	var w := ShipLayout.WORKBENCH
	var dark := Mats.solid(Color(0.16, 0.16, 0.17), 0.6, 0.3)
	var red := Mats.solid(Color(0.75, 0.18, 0.14), 0.45, 0.3)
	var hazard := Mats.solid(Color(0.9, 0.7, 0.15), 0.7)
	var top := Mats.solid(Color(0.7, 0.72, 0.74), 0.3, 0.6)
	var wood := Mats.solid(Color(0.5, 0.38, 0.26), 0.8)
	# Floor zone.
	var zc := w + Vector3(-0.2, 0, 0.0)
	var zs := Vector2(5.4, 3.0)
	for s2 in [-1.0, 1.0]:
		Build.box(self, Vector3(zs.x, 0.01, 0.1), hazard, zc + Vector3(0, 0.006, zs.y * 0.5 * s2))
		Build.box(self, Vector3(0.1, 0.01, zs.y), hazard, zc + Vector3(zs.x * 0.5 * s2, 0.006, 0))
	Build.box(self, Vector3(zs.x - 0.2, 0.004, zs.y - 0.2), Mats.solid(Color(0.3, 0.3, 0.31), 0.9), zc + Vector3(0, 0.003, 0))
	# Long bench against the south wall: legs, drawers, steel top.
	var b := w + Vector3(0, 0, 0.75)
	Build.box(self, Vector3(3.6, 0.08, 0.85), top, b + Vector3(0, 0.88, 0))
	Build.box(self, Vector3(3.5, 0.06, 0.8), wood, b + Vector3(0, 0.3, 0))
	for x in [-1.7, 1.7]:
		for z in [-0.36, 0.36]:
			Build.box(self, Vector3(0.07, 0.86, 0.07), dark, b + Vector3(x, 0.43, z))
	Build.box(self, Vector3(1.0, 0.55, 0.78), dark, b + Vector3(1.1, 0.55, 0))
	for k in 3:
		Build.box(self, Vector3(0.9, 0.14, 0.02), Mats.solid(Color(0.4, 0.42, 0.44), 0.4, 0.5), b + Vector3(1.1, 0.38 + k * 0.17, -0.4))
		Build.box(self, Vector3(0.2, 0.03, 0.03), steel, b + Vector3(1.1, 0.4 + k * 0.17, -0.42))
	Build.static_box(self, Vector3(3.7, 1.0, 0.9), b + Vector3(0, 0.5, 0))
	# Vice at the west end, a part clamped in it.
	Build.box(self, Vector3(0.25, 0.14, 0.3), Mats.solid(Color(0.25, 0.4, 0.6), 0.5, 0.4), b + Vector3(-1.4, 0.99, -0.2))
	Build.box(self, Vector3(0.12, 0.12, 0.2), steel, b + Vector3(-1.4, 1.1, -0.28))
	Build.cyl(self, 0.03, 0.03, 0.3, steel, b + Vector3(-1.4, 0.99, -0.42), Vector3(90, 0, 0), 6)
	# Fabricator: an open-frame printer under a glass lid, so the head can be seen working
	# from above; the part on the build plate grows while the deck has power.
	var fb := b + Vector3(0.1, 0.92, 0.05)
	var frame := Mats.solid(Color(0.88, 0.88, 0.86), 0.4)
	Build.box(self, Vector3(0.74, 0.08, 0.6), frame, fb + Vector3(0, 0.04, 0))
	for x in [-0.34, 0.34]:
		for z in [-0.27, 0.27]:
			Build.box(self, Vector3(0.05, 0.6, 0.05), frame, fb + Vector3(x, 0.34, z))
	Build.box(self, Vector3(0.74, 0.05, 0.6), frame, fb + Vector3(0, 0.66, 0))
	Build.box(self, Vector3(0.64, 0.01, 0.5), Mats.glass(Color(0.6, 0.9, 1.0), 0.18), fb + Vector3(0, 0.69, 0))
	Build.box(self, Vector3(0.64, 0.5, 0.01), Mats.glass(Color(0.6, 0.9, 1.0), 0.15), fb + Vector3(0, 0.36, 0.27))
	Build.box(self, Vector3(0.01, 0.5, 0.5), Mats.glass(Color(0.6, 0.9, 1.0), 0.15), fb + Vector3(0.34, 0.36, 0))
	_fab_glow = Mats.emissive(Color(1.0, 0.55, 0.2), 0.0)
	Build.box(self, Vector3(0.5, 0.02, 0.42), _fab_glow, fb + Vector3(0, 0.09, 0))
	_fab_part = Build.box(self, Vector3(0.16, 0.2, 0.16), Mats.solid(Color(0.95, 0.6, 0.25), 0.5), fb + Vector3(0, 0.1, 0))
	_fab_part.scale = Vector3(1, 0.05, 1)
	_fab_gantry = Node3D.new()
	_fab_gantry.position = fb + Vector3(0, 0.52, 0)
	add_child(_fab_gantry)
	Build.box(_fab_gantry, Vector3(0.66, 0.03, 0.04), dark, Vector3.ZERO)
	_fab_head = Node3D.new()
	_fab_gantry.add_child(_fab_head)
	Build.box(_fab_head, Vector3(0.08, 0.07, 0.07), hazard, Vector3.ZERO)
	Build.cyl(_fab_head, 0.012, 0.02, 0.1, steel, Vector3(0, -0.08, 0), Vector3.ZERO, 6)
	_fab_nozzle = Mats.emissive(Color(1.0, 0.5, 0.15), 0.0)
	Build.sphere(_fab_head, 0.012, _fab_nozzle, Vector3(0, -0.135, 0), Vector3.ONE, 6)
	# Status strip on the printer's front (east) face.
	_fab_status = Mats.emissive(Color(0.4, 1.0, 0.6), 0.0)
	Build.box(self, Vector3(0.02, 0.06, 0.3), _fab_status, fb + Vector3(0.37, 0.12, 0))
	# Loose tools and a part on the bench.
	Build.box(self, Vector3(0.35, 0.04, 0.08), Mats.solid(Color(0.85, 0.3, 0.15), 0.6), b + Vector3(-0.7, 0.94, -0.1), Vector3(0, 25, 0))
	Build.cyl(self, 0.08, 0.08, 0.12, steel, b + Vector3(-0.35, 0.98, 0.1), Vector3.ZERO, 10)
	# Tool tray: spanners laid out by size and a screwdriver set.
	var tt := b + Vector3(-0.95, 0.93, 0.2)
	Build.box(self, Vector3(0.42, 0.03, 0.24), dark, tt)
	for k in 4:
		Build.box(self, Vector3(0.03, 0.015, 0.12 + k * 0.025), steel, tt + Vector3(-0.15 + k * 0.1, 0.022, 0))
	for k in 3:
		Build.cyl(self, 0.012, 0.012, 0.16, [red, hazard, Mats.solid(Color(0.25, 0.4, 0.6), 0.5)][k], b + Vector3(-0.55 + k * 0.05, 0.94, 0.3), Vector3(90, 0, 0), 6)
	# Robot arm at the east end of the bench, welding a motor housing clamped to a jig.
	var wp := b + Vector3(0.78, 0.92, 0.0)
	Build.box(self, Vector3(0.3, 0.04, 0.3), dark, wp + Vector3(0, 0.02, 0))
	Build.cyl(self, 0.09, 0.09, 0.16, Mats.solid(Color(0.4, 0.42, 0.45), 0.4, 0.6), wp + Vector3(0, 0.12, 0), Vector3(90, 0, 0), 12)
	Build.torus(self, 0.08, 0.1, red, wp + Vector3(0, 0.12, 0.0), Vector3(90, 0, 0))
	_weld_glow = Mats.emissive(Color(1.0, 0.75, 0.4), 0.0)
	Build.sphere(self, 0.03, _weld_glow, wp + Vector3(0.05, 0.12, 0.09), Vector3.ONE, 8)
	var arm_mat := Mats.solid(Color(0.95, 0.6, 0.12), 0.45, 0.3)
	_arm = Node3D.new()
	_arm.position = b + Vector3(1.35, 0.92, 0.12)
	add_child(_arm)
	Build.cyl(_arm, 0.1, 0.12, 0.08, dark, Vector3(0, 0.04, 0), Vector3.ZERO, 12)
	_arm_shoulder = Node3D.new()
	_arm_shoulder.position = Vector3(0, 0.1, 0)
	_arm.add_child(_arm_shoulder)
	Build.sphere(_arm_shoulder, 0.06, dark, Vector3.ZERO, Vector3.ONE, 10)
	Build.box(_arm_shoulder, Vector3(0.06, 0.36, 0.07), arm_mat, Vector3(0, 0.18, 0))
	_arm_elbow = Node3D.new()
	_arm_elbow.position = Vector3(0, 0.36, 0)
	_arm_shoulder.add_child(_arm_elbow)
	Build.sphere(_arm_elbow, 0.05, dark, Vector3.ZERO, Vector3.ONE, 10)
	Build.box(_arm_elbow, Vector3(0.05, 0.3, 0.06), arm_mat, Vector3(0, 0.15, 0))
	Build.cyl(_arm_elbow, 0.015, 0.035, 0.08, steel, Vector3(0, 0.34, 0), Vector3.ZERO, 8)
	_spark = Mats.emissive(Color(1.0, 0.85, 0.5), 0.0)
	_spark_ball = Build.sphere(_arm_elbow, 0.035, _spark, Vector3(0, 0.39, 0), Vector3.ONE, 8)
	_spark_light = Build.omni(self, wp + Vector3(-0.05, 0.3, 0.1), Color(0.75, 0.85, 1.0), 0.0, 2.5)
	_arm.rotation_degrees.y = 90.0
	# Work lamp on an arm.
	var lp := b + Vector3(-0.8, 0.92, 0.3)
	Build.cyl(self, 0.08, 0.1, 0.05, dark, lp, Vector3.ZERO, 10)
	Build.segment(self, lp, lp + Vector3(0.1, 0.6, -0.1), 0.02, dark)
	Build.segment(self, lp + Vector3(0.1, 0.6, -0.1), lp + Vector3(0.35, 0.75, -0.4), 0.02, dark)
	Build.cyl(self, 0.06, 0.11, 0.12, hazard, lp + Vector3(0.38, 0.7, -0.44), Vector3(30, 0, 0), 10)
	_work_light = Build.omni(self, lp + Vector3(0.4, 0.6, -0.6), Color(1.0, 0.85, 0.6), 0.0, 4.0)
	# Tool cabinet at the west end: red drawers on castors, tools on top.
	var tc := w + Vector3(-2.6, 0, 0.7)
	Build.box(self, Vector3(0.75, 1.05, 0.6), red, tc + Vector3(0, 0.6, 0))
	for k in 5:
		Build.box(self, Vector3(0.66, 0.16, 0.02), Mats.solid(Color(0.6, 0.12, 0.1), 0.5), tc + Vector3(0, 0.25 + k * 0.19, -0.31))
		Build.box(self, Vector3(0.3, 0.025, 0.03), steel, tc + Vector3(0, 0.3 + k * 0.19, -0.33))
	for x in [-0.3, 0.3]:
		Build.cyl(self, 0.05, 0.05, 0.05, dark, tc + Vector3(x, 0.05, -0.22), Vector3(0, 0, 90), 8)
	Build.static_box(self, Vector3(0.75, 1.2, 0.6), tc + Vector3(0, 0.6, 0))
	# Tools hung on the cabinet's open side: a spanner, a hammer and a coil of cable.
	Build.box(self, Vector3(0.02, 0.5, 0.5), Mats.solid(Color(0.35, 0.36, 0.38), 0.7), tc + Vector3(0.39, 0.75, 0))
	Build.box(self, Vector3(0.03, 0.3, 0.04), steel, tc + Vector3(0.41, 0.78, -0.15), Vector3(20, 0, 0))
	Build.box(self, Vector3(0.03, 0.28, 0.03), wood, tc + Vector3(0.41, 0.75, 0.05))
	Build.box(self, Vector3(0.05, 0.06, 0.14), dark, tc + Vector3(0.42, 0.9, 0.05))
	Build.torus(self, 0.07, 0.1, red, tc + Vector3(0.43, 0.72, 0.19), Vector3(0, 0, 90))
	# Job screen on top of the cabinet, tilted toward the room.
	Build.box(self, Vector3(0.06, 0.3, 0.45), dark, tc + Vector3(0.1, 1.3, 0), Vector3(0, 0, -15))
	_job_screen = Mats.emissive(Color(0.35, 0.75, 1.0), 0.0)
	Build.box(self, Vector3(0.01, 0.24, 0.39), _job_screen, tc + Vector3(0.14, 1.31, 0), Vector3(0, 0, -15))
	# Welding cart beside the bench: two gas bottles, a regulator and a coiled hose.
	var wc := w + Vector3(-2.25, 0, -0.55)
	Build.box(self, Vector3(0.6, 0.06, 0.4), dark, wc + Vector3(0, 0.12, 0))
	Build.box(self, Vector3(0.5, 0.04, 0.35), dark, wc + Vector3(0, 0.75, 0))
	for x in [-0.26, 0.26]:
		Build.box(self, Vector3(0.04, 0.9, 0.04), dark, wc + Vector3(x, 0.5, -0.17))
		Build.cyl(self, 0.06, 0.06, 0.04, dark, wc + Vector3(x, 0.06, 0.15), Vector3(0, 0, 90), 8)
	for k in 2:
		var gx := -0.12 + k * 0.24
		var bottle := Mats.solid([Color(0.2, 0.5, 0.3), Color(0.55, 0.55, 0.6)][k], 0.5, 0.3)
		Build.cyl(self, 0.1, 0.1, 0.95, bottle, wc + Vector3(gx, 0.62, -0.02), Vector3.ZERO, 12)
		Build.sphere(self, 0.1, bottle, wc + Vector3(gx, 1.1, -0.02), Vector3(1, 0.6, 1), 10)
		Build.cyl(self, 0.03, 0.03, 0.08, steel, wc + Vector3(gx, 1.2, -0.02), Vector3.ZERO, 6)
	Build.box(self, Vector3(0.14, 0.08, 0.08), hazard, wc + Vector3(0, 1.24, -0.02))
	Build.torus(self, 0.1, 0.14, Mats.solid(Color(0.15, 0.15, 0.15), 0.8), wc + Vector3(0, 0.8, 0.0))
	Build.sphere(self, 0.13, Mats.solid(Color(0.2, 0.22, 0.25), 0.4, 0.3), wc + Vector3(0.18, 0.84, 0.08), Vector3(1, 0.8, 0.6), 10)
	Build.static_box(self, Vector3(0.6, 1.3, 0.45), wc + Vector3(0, 0.65, 0))
	# Parts bins on a low rack at the east end.
	var pr := w + Vector3(2.35, 0, 0.7)
	for tier in 2:
		Build.box(self, Vector3(0.9, 0.05, 0.6), steel, pr + Vector3(0, 0.3 + tier * 0.45, 0))
		for k in 3:
			Build.box(self, Vector3(0.26, 0.2, 0.5), Mats.solid([Color(0.25, 0.5, 0.8), Color(0.95, 0.65, 0.15), Color(0.3, 0.65, 0.35)][k], 0.6), pr + Vector3(-0.3 + k * 0.3, 0.43 + tier * 0.45, 0))
	for x in [-0.43, 0.43]:
		Build.box(self, Vector3(0.05, 0.95, 0.05), steel, pr + Vector3(x, 0.47, 0.27))
		Build.box(self, Vector3(0.05, 0.95, 0.05), steel, pr + Vector3(x, 0.47, -0.27))
	Build.static_box(self, Vector3(0.95, 1.0, 0.65), pr + Vector3(0, 0.5, 0))
	Build.label3d(self, "WORKSHOP", w + Vector3(0, 2.0, 1.0), 34, Color(1.0, 0.85, 0.5), 0.007, true)



## Workshop machines at work: the printer head traces layers and the part grows, the robot
## arm swings between its rest pose and the jig and welds in short bursts. Working at the
## bench (on_action) runs everything fast for a few seconds.
func _update_workshop(delta: float, powered: bool) -> void:
	_burst = maxf(_burst - delta, 0.0)
	var busy := _burst > 0.0
	var still := Settings.reduced_motion and not busy
	_job_screen.emission_energy_multiplier = (1.4 if busy else 0.9) if powered else 0.0
	_fab_status.emission_energy_multiplier = (2.0 if busy or fmod(_t, 1.0) < 0.6 else 0.6) if powered else 0.0
	if not powered or still:
		_fab_nozzle.emission_energy_multiplier = 0.0
		_spark.emission_energy_multiplier = 0.0
		_weld_glow.emission_energy_multiplier = 0.0
		_spark_light.light_energy = 0.0
		return
	var speed := 3.0 if busy else 1.0
	var ft := _t * speed
	_fab_head.position.x = sin(ft * 2.6) * 0.2
	_fab_gantry.position.z = (ShipLayout.WORKBENCH.z + 0.8) + sin(ft * 1.1) * 0.15
	var grow := fmod(_t * (0.25 if busy else 0.05), 1.0)
	_fab_part.scale.y = maxf(grow, 0.05)
	_fab_part.position.y = ShipLayout.WORKBENCH.y + 1.02 + 0.1 * _fab_part.scale.y
	_fab_nozzle.emission_energy_multiplier = 2.5
	# Arm cycle: reach the jig, weld, return, rest.
	var cyc := fmod(_t * (0.5 if busy else 0.16), 1.0)
	var reach := smoothstep(0.0, 0.2, cyc) * (1.0 - smoothstep(0.7, 0.9, cyc))
	_arm.rotation_degrees.y = lerpf(90.0, 0.0, reach)
	_arm_shoulder.rotation_degrees.z = lerpf(-10.0, 40.0, reach)
	_arm_elbow.rotation_degrees.z = lerpf(-20.0, 95.0, reach) + (sin(_t * 9.0) * 4.0 if reach > 0.95 else 0.0)
	var welding := reach > 0.95
	var flick := randf() if welding else 0.0
	_spark.emission_energy_multiplier = 3.0 + flick * 5.0 if welding else 0.0
	_spark_ball.scale = Vector3.ONE * (0.6 + flick) if welding else Vector3.ONE * 0.3
	_weld_glow.emission_energy_multiplier = 2.0 if welding else maxf(_weld_glow.emission_energy_multiplier - delta * 0.8, 0.0)
	_spark_light.light_energy = (0.6 + flick * (2.0 if Settings.reduced_flashes else 3.5)) * (0.4 if Settings.reduced_flashes else 1.0) if welding else 0.0


## E-1 just did something at a machine in here; animate the matching prop.
func on_action(id: String) -> void:
	match id:
		"workbench":
			_burst = 6.0
	if _wing != null and _wing.has_method("on_action"):
		_wing.on_action(id)


func _build_ramp() -> void:
	var panel := Mats.solid(Color(0.6, 0.59, 0.56), 0.6, 0.2)
	var copper := Mats.solid(Color(0.72, 0.42, 0.22), 0.35, 0.6)
	var hinge := Vector3(ShipLayout.RAMP_X, 0.0, 5.0)
	_hatch = Node3D.new()
	_hatch.position = hinge
	add_child(_hatch)
	Build.box(_hatch, Vector3(2.6, 0.15, 3.6), panel, Vector3(0, 0, 1.8))
	for s in [-1.0, 1.0]:
		Build.box(_hatch, Vector3(0.1, 0.2, 3.6), copper, Vector3(1.25 * s, 0.08, 1.8))
	for i in 5:
		Build.box(_hatch, Vector3(2.2, 0.04, 0.08), Mats.solid(Color(0.4, 0.4, 0.4), 0.8), Vector3(0, 0.09, 0.5 + i * 0.7))
	_hatch_closed_body = Build.static_box(self, Vector3(2.8, 4.0, 0.4), Vector3(ShipLayout.RAMP_X, 2.0, 5.2))
	_ramp_body = Build.static_box(self, Vector3(2.6, 0.15, 3.6), hinge + Vector3(0, -0.5, 1.73), Vector3(16, 0, 0))
	for s in [-1.0, 1.0]:
		Build.static_box(self, Vector3(0.3, 3.0, 4.0), Vector3(ShipLayout.RAMP_X + 1.45 * s, 1.0, 7.0))
	# The valley floor around the hull (interior coordinates = valley + this offset),
	# so the open hatch looks out onto real ground rather than into a void.
	var ground := Terrain.build_lit_patch(-50.0, -40.0, 100, 1.0)
	ground.position = Vector3(0.5, -1.3, 0.7)
	add_child(ground)
	# Daylight outside the hatch.
	_outside_glow = Build.box(self, Vector3(6, 0.1, 4), Mats.emissive(Color(0.72, 0.5, 0.36), 0.0), Vector3(ShipLayout.RAMP_X, -1.3, 9.6))
	_outside_glow.visible = false
	_outside_light = Build.spot(self, Vector3(ShipLayout.RAMP_X, 3.5, 9.5), Vector3(-35, 0, 0), Color(1.0, 0.82, 0.64), 0.0, 14.0, 35.0)
	_outside_dust = Build.dust_particles(40, Vector3(1.4, 1.2, 1.5), Color(1.0, 0.82, 0.6, 0.5), 0.3, 0.06)
	_outside_dust.position = Vector3(ShipLayout.RAMP_X, 1.4, 5.8)
	_outside_dust.direction = Vector3(0, 0.2, -1)
	_outside_dust.emitting = false
	add_child(_outside_dust)
	# Ramp control post.
	var rc := ShipLayout.RAMP_CONTROL
	Build.cyl(self, 0.12, 0.18, 1.1, Mats.solid(Color(0.3, 0.3, 0.32), 0.5, 0.3), rc + Vector3(0, 0.55, 0))
	Build.box(self, Vector3(0.45, 0.35, 0.3), Mats.solid(Color(0.3, 0.3, 0.32), 0.5, 0.3), rc + Vector3(0, 1.2, 0), Vector3(-30, 0, 0))
	_ramp_btn_mat = Mats.emissive(Color(1.0, 0.25, 0.15), 1.5)
	Build.cyl(self, 0.07, 0.07, 0.05, _ramp_btn_mat, rc + Vector3(0, 1.36, 0.08), Vector3(-30, 0, 0))
	_ramp_label = Build.label3d(self, "", rc + Vector3(0, 1.75, 0), 26, Color(1, 0.9, 0.7), 0.005, true)
	Build.static_box(self, Vector3(0.5, 1.4, 0.5), rc + Vector3(0, 0.7, 0))
	Interactable.make(self, "ramp_control", "Ramp control", rc + Vector3(-0.9, 0, -0.4), 1.5,
		"Cargo ramp hydraulics. Interlocked by VESTA until the ship computer releases it.")
	_ramp_area = Area3D.new()
	_ramp_area.collision_layer = 0
	_ramp_area.collision_mask = 2
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(2.6, 3.0, 1.2)
	cs.shape = sh
	_ramp_area.add_child(cs)
	_ramp_area.position = Vector3(ShipLayout.RAMP_X, -0.2, 7.4)
	_ramp_area.body_entered.connect(_on_ramp_exit)
	add_child(_ramp_area)


func _on_ramp_exit(body: Node3D) -> void:
	if body is Explorer and _grace <= 0.0 and GameState.has_flag(Mission.RAMP) and not (body as Explorer).controls_locked:
		transition_requested.emit("exterior", "ramp_outside")


func _build_bay() -> void:
	var wall_mat := Mats.solid(Color(0.6, 0.58, 0.55), 0.7, 0.2)
	var floor_mat := Mats.solid(Color(0.3, 0.3, 0.31), 0.8)
	var hazard := Mats.solid(Color(0.9, 0.7, 0.15), 0.7)
	var dark := Mats.solid(Color(0.14, 0.14, 0.15), 0.7, 0.3)
	var steel := Mats.solid(Color(0.55, 0.56, 0.58), 0.4, 0.6)
	var x0 := ShipLayout.BAY_X_MIN
	var x1 := -8.3
	var cx := (x0 + x1) * 0.5
	var lx := x1 - x0
	var hz := ShipLayout.HOLD_Z
	var gz := ShipLayout.GARAGE_Z_MIN
	var dz := 4.9 - gz
	var mz := (4.9 + gz) * 0.5
	Build.box(self, Vector3(lx, 0.2, dz), floor_mat, Vector3(cx, -0.1, mz))
	Build.static_box(self, Vector3(lx + 1.0, 0.2, dz + 0.4), Vector3(cx, -0.1, mz))
	# North and west walls (full), south wall (low cutaway) with the outer door in the cargo
	# hold, in line with the opening to the garage (the same door the exterior shows); the
	# garage's east wall north of the deck is a low cutaway too.
	Build.box(self, Vector3(lx, 4.0, 0.3), wall_mat, Vector3(cx, 2.0, gz - 0.05))
	Build.box(self, Vector3(0.3, 0.7, -5.0 - gz), wall_mat, Vector3(x1 + 0.15, 0.35, (gz - 5.0) * 0.5))
	Build.static_box(self, Vector3(0.4, 5, -5.0 - gz), Vector3(x1 + 0.2, 2.5, (gz - 5.0) * 0.5))
	var dx := ShipLayout.OUTER_DOOR_X
	var dw := ShipLayout.OUTER_DOOR_W
	var wa := dx - dw * 0.5
	var wb := dx + dw * 0.5
	Build.box(self, Vector3(wa - x0, 0.7, 0.3), wall_mat, Vector3((x0 + wa) * 0.5, 0.35, 4.85))
	Build.box(self, Vector3(x1 - wb, 0.7, 0.3), wall_mat, Vector3((wb + x1) * 0.5, 0.35, 4.85))
	Build.static_box(self, Vector3(lx, 5, 0.4), Vector3(cx, 2.5, 4.9))
	# Door jambs (full height, hazard-striped), a header beam and the low cutaway shutter.
	for s2 in [-1.0, 1.0]:
		Build.box(self, Vector3(0.4, 4.0, 0.36), wall_mat, Vector3(dx + (dw * 0.5 + 0.2) * s2, 2.0, 4.85))
		Build.box(self, Vector3(0.14, 3.7, 0.38), hazard, Vector3(dx + (dw * 0.5 + 0.02) * s2, 1.85, 4.85))
	Build.box(self, Vector3(dw + 0.8, 0.3, 0.36), wall_mat, Vector3(dx, 3.85, 4.85))
	Build.label3d(self, "OUTER DOOR", Vector3(dx, 3.85, 4.66), 30, Color(1.0, 0.85, 0.5)).rotation_degrees = Vector3(0, 180, 0)
	Build.box(self, Vector3(0.3, 4.0, dz), wall_mat, Vector3(x0 - 0.15, 2.0, mz))
	Build.static_box(self, Vector3(lx, 5, 0.4), Vector3(cx, 2.5, gz - 0.1))
	Build.static_box(self, Vector3(0.4, 5, dz + 0.4), Vector3(x0 - 0.2, 2.5, mz))
	# Partition between garage and cargo hold, with a wide opening for loading.
	Build.box(self, Vector3(-12.8 - x0, 2.6, 0.2), wall_mat, Vector3((x0 - 12.8) * 0.5, 1.3, hz))
	Build.box(self, Vector3(0.6, 2.6, 0.2), wall_mat, Vector3(-8.6, 1.3, hz))
	Build.box(self, Vector3(lx, 0.1, 0.24), hazard, Vector3(cx, 2.65, hz))
	Build.static_box(self, Vector3(-12.8 - x0, 4.0, 0.3), Vector3((x0 - 12.8) * 0.5, 2.0, hz))
	Build.static_box(self, Vector3(0.6, 4.0, 0.3), Vector3(-8.6, 2.0, hz))
	for k in 4:
		Build.box(self, Vector3(0.5, 0.12, 0.26), hazard if k % 2 == 0 else dark, Vector3(-12.3 + k * 0.95, 0.02, hz))
	# Garage: the heavy unit's stall, painted on the floor, with a charging post.
	var hp := ShipLayout.HEAVY_ROBOT
	var stall := Vector2(6.4, 4.0)
	for s2 in [-1.0, 1.0]:
		Build.box(self, Vector3(stall.x, 0.012, 0.12), hazard, hp + Vector3(0, 0.006, stall.y * 0.5 * s2))
		Build.box(self, Vector3(0.12, 0.012, stall.y), hazard, hp + Vector3(stall.x * 0.5 * s2, 0.006, 0))
	var tag := Build.label3d(self, "KT-0417-B", hp + Vector3(2.4, 0.02, 1.4), 64, Color(0.9, 0.7, 0.15, 0.85), 0.01)
	tag.rotation_degrees = Vector3(-90, 0, 0)
	var post := hp + Vector3(3.6, 0, -2.6)
	Build.box(self, Vector3(0.5, 1.6, 0.4), dark, post + Vector3(0, 0.8, 0))
	Build.box(self, Vector3(0.36, 0.2, 0.05), Mats.emissive(Color(0.4, 1.0, 0.6), 1.2), post + Vector3(0, 1.3, 0.21))
	Build.segment(self, post + Vector3(0, 1.0, 0.2), hp + Vector3(2.2, 0.9, -1.4), 0.04, dark)
	Build.static_box(self, Vector3(0.5, 1.6, 0.4), post + Vector3(0, 0.8, 0))
	# Tool wall and tyre rack on the north wall.
	Build.box(self, Vector3(3.0, 1.4, 0.06), Mats.solid(Color(0.35, 0.37, 0.38), 0.7), Vector3(-17.6, 2.4, gz + 0.15))
	for k in 7:
		Build.box(self, Vector3(0.06, 0.45, 0.05), steel, Vector3(-18.8 + k * 0.4, 2.4 + (0.15 if k % 2 == 0 else -0.1), gz + 0.2), Vector3(0, 0, 12.0 * (k - 3)))
	Build.label3d(self, "GARAGE", Vector3(-17.0, 3.4, gz + 0.12), 44, Color(1.0, 0.85, 0.5))
	_garage_kit(x0, gz, hz, dark, steel, hazard)
	# Second stall: MX-3, the mining unit, (chapter 4).
	add_child(Ch4Interior.new())
	# Cargo hold: numbered floor slots for the crates, shelves along the north side of
	# the partition is the garage; here a parts rack on the west wall.
	for k in 4:
		for r in 2:
			var sp := _crate_slot(k + r * 4)
			Build.box(self, Vector3(1.4, 0.012, 1.1), Mats.solid(Color(0.36, 0.36, 0.37), 0.8), sp + Vector3(0, 0.004, 0))
			for s2 in [-1.0, 1.0]:
				Build.box(self, Vector3(1.4, 0.014, 0.05), hazard, sp + Vector3(0, 0.008, 0.55 * s2))
	for tier in 3:
		Build.box(self, Vector3(0.6, 0.06, 2.8), steel, Vector3(x0 + 0.4, 0.35 + tier * 0.7, 3.3))
		for k in 3:
			Build.box(self, Vector3(0.45, 0.3, 0.5), Mats.solid(Color(0.3, 0.55, 0.75) if (k + tier) % 2 == 0 else Color(0.85, 0.6, 0.2), 0.7), Vector3(x0 + 0.4, 0.55 + tier * 0.7, 2.4 + k * 0.9))
	for z in [1.95, 4.65]:
		Build.box(self, Vector3(0.06, 2.1, 0.06), steel, Vector3(x0 + 0.4, 1.05, z))
	Build.static_box(self, Vector3(0.8, 2.2, 3.0), Vector3(x0 + 0.4, 1.1, 3.3))
	Build.label3d(self, "CARGO HOLD", Vector3(-14.0, 2.3, hz + 0.14), 40, Color(1.0, 0.85, 0.5))
	_bay_light = Build.omni(self, Vector3(-14.2, 3.5, -1.6), Color(1.0, 0.9, 0.75), 0.0, 11.0)
	_hold_light = Build.omni(self, Vector3(-14.2, 3.2, 3.3), Color(1.0, 0.92, 0.8), 0.0, 8.0)
	# Roof over the sealed west block keeps its contents hidden until the shutter opens.
	_bay_roof = Build.box(self, Vector3(lx + 0.4, 0.2, dz + 0.6), wall_mat, Vector3(cx, 4.1, mz))
	# Shutter from the main deck.
	_shutter = Node3D.new()
	_shutter.position = Vector3(-8.15, 0, -1.0)
	add_child(_shutter)
	var shutter_mat := Mats.solid(Color(0.48, 0.46, 0.44), 0.6, 0.3)
	for i in 8:
		Build.box(_shutter, Vector3(0.2, 0.38, 3.9), shutter_mat, Vector3(0, 0.2 + i * 0.4, 0))
	for i in 6:
		Build.box(_shutter, Vector3(0.22, 0.12, 0.4), hazard, Vector3(0.02, 0.6, -1.6 + i * 0.65), Vector3(40, 0, 0))
	_shutter_body = Build.static_box(self, Vector3(0.4, 5, 4.0), Vector3(-8.2, 2.5, -1.0))
	# Housing the shutter rolls up into, so it never stands above the walls.
	Build.box(self, Vector3(0.5, 0.42, 4.2), wall_mat, Vector3(-8.15, 3.75, -1.0))
	Build.box(self, Vector3(0.52, 0.06, 4.2), hazard, Vector3(-8.15, 3.52, -1.0))
	# Heavy robot (leaves through the outer door once it is woken in Chapter 2).
	_heavy = HeavyRobot.new()
	_heavy.position = hp
	_heavy.rotation_degrees = Vector3(0, 90, 0)  # nose toward the outer door
	add_child(_heavy)
	_heavy_body = Build.static_box(self, Vector3(5.6, 3.0, 3.4), hp + Vector3(0.0, 1.5, 0))
	# The outer door's roller shutter, drawn at cutaway height like the wall it sits in.
	_bay_door = Node3D.new()
	_bay_door.position = Vector3(dx, 0, 4.85)
	add_child(_bay_door)
	Build.box(_bay_door, Vector3(dw, 0.7, 0.2), shutter_mat, Vector3(0, 0.35, 0))
	for i in 3:
		Build.box(_bay_door, Vector3(dw - 0.05, 0.04, 0.22), dark, Vector3(0, 0.15 + i * 0.22, 0))
	_crates = Node3D.new()
	add_child(_crates)
	Interactable.make(self, "cargo_bay", "Garage and cargo hold", ShipLayout.BAY_DOOR, 1.8,
		"Garage and cargo hold. Something large inside: thermal signature cold, mass about nine tonnes.")


## Garage equipment along the west wall and overhead, so the garage looks like a working
## garage even when the machines are out: a battery charging rack, stacked spare track
## sections, a maintenance bench with a parts washer, oil drums, a hose reel, a status
## screen and an overhead crane with a hook between the two stalls.
func _garage_kit(x0: float, gz: float, hz: float, dark: Material, steel: Material, hazard: Material) -> void:
	var wx := x0 + 0.55
	var orange := Mats.solid(Color(0.92, 0.5, 0.15), 0.5, 0.2)
	# Battery charging rack: six packs on two shelves, each with a charge light.
	var bz := gz + 1.6
	for tier in 2:
		Build.box(self, Vector3(0.8, 0.06, 2.4), steel, Vector3(wx, 0.4 + tier * 0.75, bz))
		for k in 3:
			var c := Vector3(wx, 0.62 + tier * 0.75, bz - 0.75 + k * 0.75)
			Build.box(self, Vector3(0.6, 0.38, 0.5), Mats.solid(Color(0.2, 0.32, 0.45), 0.5, 0.3), c)
			var led := Mats.emissive(Color(0.4, 1.0, 0.6) if (k + tier) % 3 != 0 else Color(1.0, 0.75, 0.2), 0.0)
			_garage_leds.append(led)
			Build.box(self, Vector3(0.04, 0.08, 0.2), led, c + Vector3(0.31, 0.08, 0))
	for z in [bz - 1.2, bz + 1.2]:
		Build.box(self, Vector3(0.06, 1.6, 0.06), steel, Vector3(wx, 0.8, z))
	Build.static_box(self, Vector3(0.9, 1.6, 2.5), Vector3(wx, 0.8, bz))
	# Spare track sections stacked on a pallet.
	var tz := gz + 4.1
	Build.box(self, Vector3(1.0, 0.12, 1.2), Mats.solid(Color(0.5, 0.38, 0.25), 0.9), Vector3(wx + 0.1, 0.06, tz))
	for k in 4:
		Build.box(self, Vector3(0.9, 0.13, 1.05), dark, Vector3(wx + 0.1, 0.19 + k * 0.14, tz), Vector3(0, 8.0 * (k % 2), 0))
		for j in 5:
			Build.box(self, Vector3(0.92, 0.04, 0.06), steel, Vector3(wx + 0.1, 0.26 + k * 0.14, tz - 0.42 + j * 0.21), Vector3(0, 8.0 * (k % 2), 0))
	Build.static_box(self, Vector3(1.0, 0.8, 1.2), Vector3(wx + 0.1, 0.4, tz))
	# Maintenance bench with a vice, a parts washer and a lamp.
	var mz := gz + 6.6
	Build.box(self, Vector3(0.9, 0.08, 2.2), Mats.solid(Color(0.62, 0.64, 0.66), 0.35, 0.5), Vector3(wx + 0.05, 0.9, mz))
	Build.box(self, Vector3(0.8, 0.82, 2.0), Mats.solid(Color(0.75, 0.2, 0.15), 0.5, 0.2), Vector3(wx + 0.05, 0.45, mz))
	for k in 4:
		Build.box(self, Vector3(0.02, 0.16, 0.85), dark, Vector3(wx + 0.46, 0.2 + k * 0.19, mz - 0.5))
	Build.box(self, Vector3(0.6, 0.35, 0.7), Mats.solid(Color(0.3, 0.5, 0.35), 0.5, 0.3), Vector3(wx + 0.05, 1.12, mz + 0.55))
	Build.box(self, Vector3(0.5, 0.02, 0.6), Mats.glass(Color(0.5, 0.8, 1.0), 0.5), Vector3(wx + 0.05, 1.3, mz + 0.55))
	Build.box(self, Vector3(0.25, 0.14, 0.3), Mats.solid(Color(0.25, 0.4, 0.6), 0.5, 0.4), Vector3(wx + 0.1, 1.01, mz - 0.7))
	Build.segment(self, Vector3(wx - 0.2, 0.94, mz - 0.1), Vector3(wx - 0.1, 1.6, mz - 0.2), 0.02, dark)
	Build.cyl(self, 0.06, 0.11, 0.12, hazard, Vector3(wx, 1.6, mz - 0.25), Vector3(0, 0, -30), 10)
	Build.static_box(self, Vector3(0.9, 1.0, 2.2), Vector3(wx + 0.05, 0.5, mz))
	# Oil drums by the partition.
	var dz := hz - 0.6
	for k in 3:
		var dc := Vector3(wx + 0.05 + (k % 2) * 0.55, 0.45, dz - 0.6 * k)
		Build.cyl(self, 0.28, 0.28, 0.9, [orange, Mats.solid(Color(0.2, 0.45, 0.65), 0.5, 0.2), orange][k], dc, Vector3.ZERO, 14)
		Build.torus(self, 0.27, 0.3, dark, dc + Vector3(0, 0.2, 0))
		Build.torus(self, 0.27, 0.3, dark, dc + Vector3(0, -0.2, 0))
	Build.static_box(self, Vector3(1.2, 0.9, 1.8), Vector3(wx + 0.3, 0.45, dz - 0.6))
	# Hose reel and status screen on the west wall.
	Build.torus(self, 0.18, 0.36, Mats.solid(Color(0.85, 0.75, 0.15), 0.6), Vector3(x0 + 0.08, 2.2, gz + 4.1), Vector3(0, 0, 90))
	Build.box(self, Vector3(0.06, 0.7, 1.1), dark, Vector3(x0 + 0.05, 2.4, gz + 6.6))
	_garage_screen = Mats.emissive(Color(0.35, 0.8, 1.0), 0.0)
	Build.box(self, Vector3(0.02, 0.58, 0.98), _garage_screen, Vector3(x0 + 0.09, 2.4, gz + 6.6))
	var scr := Build.label3d(self, "BAY STATUS\nCHARGERS  OK\nCRANE  READY", Vector3(x0 + 0.11, 2.4, gz + 6.6), 26, Color(0.85, 0.97, 1.0), 0.004)
	scr.rotation_degrees = Vector3(0, 90, 0)
	# Overhead crane: a beam across the garage between the stalls, a trolley and a hook.
	var cz := -4.6
	Build.box(self, Vector3(-8.5 - x0, 0.22, 0.3), hazard, Vector3((x0 - 8.5) * 0.5, 3.92, cz))
	_crane = Node3D.new()
	_crane.position = Vector3(-15.0, 3.77, cz)
	add_child(_crane)
	Build.box(_crane, Vector3(0.6, 0.2, 0.5), dark, Vector3.ZERO)
	Build.segment(_crane, Vector3(0, -0.1, 0), Vector3(0, -1.2, 0), 0.015, steel)
	Build.box(_crane, Vector3(0.22, 0.22, 0.16), hazard, Vector3(0, -1.3, 0))
	Build.torus(_crane, 0.06, 0.1, steel, Vector3(0, -1.48, 0), Vector3(90, 0, 0))


## Floor slot for the i-th crate in the cargo hold (two rows of four).
func _crate_slot(i: int) -> Vector3:
	return Vector3(-18.5 + (i % 4) * 1.75, 0.0, 2.75 + int(i / 4) * 1.4)


func _build_ceiling_lights() -> void:
	for p in ShipLayout.CEILING_LIGHTS:
		var pos: Vector3 = p
		var fixture_mat := Mats.emissive(Color(1.0, 0.95, 0.85), 0.0)
		Build.box(self, Vector3(0.9, 0.12, 0.4), fixture_mat, pos + Vector3(0, 0.25, 0))
		var light := Build.spot(self, pos, Vector3(-90, 0, 0), Color(1.0, 0.94, 0.85), 0.0, 6.5, 38.0)
		var beam_mat := Mats.beam(Color(1.0, 0.92, 0.8), 0.0)
		var beam := Build.cyl(self, 0.25, 2.4, 3.6, beam_mat, Vector3(pos.x, pos.y - 1.75, pos.z))
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.visible = false
		var motes := Build.dust_particles(36 if not Settings.reduced_motion else 14, Vector3(0.9, 1.4, 0.9), Color(1.0, 0.92, 0.8, 0.8), 0.12, 0.045)
		motes.position = Vector3(pos.x, 1.6, pos.z)
		motes.direction = Vector3(0.3, -0.2, 0.1)
		motes.emitting = false
		add_child(motes)
		_ceiling.append({"light": light, "fixture": fixture_mat, "beam": beam, "beam_mat": beam_mat, "motes": motes})


# ------------------------------------------------------------ state → view

func _apply_power(animate: bool) -> void:
	var on := GameState.has_flag(Mission.AUX)
	for l in _emergency:
		l.light_energy = 0.35 if on else 0.9
	env.ambient_light_energy = 0.32 if on else 0.08
	env.ambient_light_color = Color(0.7, 0.68, 0.66) if on else Color(0.5, 0.3, 0.28)
	_panel_lamp.albedo_color = Color(0.3, 1.0, 0.5) if on else Color(1.0, 0.3, 0.15)
	_panel_lamp.emission = _panel_lamp.albedo_color
	_wing.set_power(on, animate)
	_cradle_mat.emission_energy_multiplier = 0.9 if on else 0.0
	for m in _markers:
		m.emission_energy_multiplier = 0.25 if on else 1.5
	if player != null:
		player.model.headlamp.light_energy = 0.7 if on else 2.4
	if animate:
		_lever.rotation_degrees = Vector3(-15, 0, 0)
		var tw := create_tween()
		tw.tween_property(_lever, "rotation_degrees:x", 75.0, 0.35).set_trans(Tween.TRANS_BACK)
		tw.tween_callback(func() -> void: Audio.play("lever"))
		tw.tween_interval(0.4)
		tw.tween_callback(func() -> void: Audio.play("power_up"))
		for i in _ceiling.size():
			tw.tween_interval(0.45)
			tw.tween_callback(_light_on.bind(i, true))
		tw.tween_callback(_power_settled)
	else:
		_lever.rotation_degrees = Vector3(75 if on else -15, 0, 0)
		for i in _ceiling.size():
			_light_on(i, on, false)
		Audio.set_loop("hum_loop", on, -14.0)


func _power_settled() -> void:
	Audio.set_loop("hum_loop", true, -14.0)
	_apply_computer()


func _light_on(i: int, on: bool, flicker := true) -> void:
	var c: Dictionary = _ceiling[i]
	var light: SpotLight3D = c["light"]
	var target := 2.2 if on else 0.0
	(c["beam"] as MeshInstance3D).visible = on
	(c["motes"] as CPUParticles3D).emitting = on
	(c["beam_mat"] as StandardMaterial3D).albedo_color.a = 0.07 if on else 0.0
	(c["fixture"] as StandardMaterial3D).emission_energy_multiplier = 2.0 if on else 0.0
	if on and flicker and not Settings.reduced_flashes:
		light.light_energy = target
		var tw := create_tween()
		tw.tween_property(light, "light_energy", 0.3, 0.06)
		tw.tween_property(light, "light_energy", target, 0.05)
		tw.tween_property(light, "light_energy", 0.6, 0.08)
		tw.tween_property(light, "light_energy", target, 0.1)
		Audio.play("clunk", -10.0, 1.6)
	else:
		light.light_energy = target


func _apply_computer() -> void:
	var power := GameState.has_flag(Mission.AUX)
	var comp := GameState.has_flag(Mission.COMPUTER)
	var lvl := 0.0 if not power else (0.35 if not comp else 1.0)
	_term_keys.emission_energy_multiplier = 0.9 * lvl
	_term_strip.emission_energy_multiplier = 1.6 * lvl
	_term_core.emission_energy_multiplier = 2.5 * lvl if comp else 0.0
	_term_glow.light_energy = 0.9 * lvl
	for m: StandardMaterial3D in _term_side:
		m.emission_energy_multiplier = 0.35 * lvl
	for l: Label3D in _term_side_labels:
		l.text = ""
	if not power:
		_screen_mat.emission_energy_multiplier = 0.0
		_screen_label.text = ""
		return
	_screen_mat.emission_energy_multiplier = 0.25 if not comp else 0.5
	if comp:
		(_term_side_labels[0] as Label3D).text = "SHIP SYSTEMS\nHULL  OK\nREACTOR  COLD\nAUX  ON"
		(_term_side_labels[1] as Label3D).text = "MERIDIAN LINK\n" + ("CARRIER  LOCKED\nDESK 3" if GameState.has_flag(Mission.ALIGNED) else "NO CARRIER\nANTENNA ?")
	if not comp:
		_screen_label.text = "VESTA\nSTANDBY\n[ wake ]"
	elif GameState.has_flag(Mission.ALIGNED) and not GameState.has_flag(Mission.CONTACT):
		_screen_label.text = "INCOMING\nTRANSMISSION\nMERIDIAN · MISSION DECK"
	elif GameState.has_flag(Mission.CONTACT):
		_screen_label.text = "VESTA ONLINE\nMERIDIAN LINK: OK\nBAY: UNLOCKED"
	else:
		_screen_label.text = "VESTA ONLINE\nANTENNA:\nNO SIGNAL"
	_apply_ramp_label()


func _apply_ramp_label() -> void:
	var open := GameState.has_flag(Mission.RAMP)
	var ready := GameState.has_flag(Mission.COMPUTER)
	if open:
		_ramp_label.text = "RAMP OPEN"
		_ramp_btn_mat.albedo_color = Color(0.3, 1.0, 0.5)
	elif ready:
		_ramp_label.text = "RAMP READY"
		_ramp_btn_mat.albedo_color = Color(1.0, 0.75, 0.2)
	else:
		_ramp_label.text = "RAMP LOCKED"
		_ramp_btn_mat.albedo_color = Color(1.0, 0.25, 0.15)
	_ramp_btn_mat.emission = _ramp_btn_mat.albedo_color


func _apply_ramp(animate: bool) -> void:
	var open := GameState.has_flag(Mission.RAMP)
	_apply_ramp_label()
	_hatch_closed_body.collision_layer = 0 if open else 1
	_ramp_body.collision_layer = 1 if open else 0
	_outside_dust.emitting = open
	var glow_mat: StandardMaterial3D = _outside_glow.material_override
	if animate and open:
		_hatch.rotation_degrees = Vector3(-90, 0, 0)
		Audio.play("servo", 0.0, 0.6)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(_hatch, "rotation_degrees:x", 16.0, 3.0).set_trans(Tween.TRANS_SINE)
		tw.tween_property(_outside_light, "light_energy", 3.0, 3.0)
		tw.tween_method(func(v: float) -> void: glow_mat.emission_energy_multiplier = v, 0.0, 1.0, 3.0)
		tw.chain().tween_callback(func() -> void: Audio.play("clunk", -4.0))
	else:
		_hatch.rotation_degrees = Vector3(16.0 if open else -90.0, 0, 0)
		_outside_light.light_energy = 3.0 if open else 0.0
		glow_mat.emission_energy_multiplier = 1.0 if open else 0.0


func _apply_bay(animate: bool) -> void:
	var open := GameState.has_flag(Mission.BAY)
	_shutter_body.collision_layer = 0 if open else 1
	_heavy.set_awake(open)
	var gone: bool = GameState.active and bool(Works.robot()["awake"]) and not Works.in_garage()
	_heavy.visible = not gone
	_heavy_body.collision_layer = 0 if gone else 1
	if animate and open:
		Audio.play("servo", 0.0, 0.5)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(_shutter, "position:y", 3.5, 3.0).set_trans(Tween.TRANS_SINE)
		tw.tween_property(_shutter, "scale:y", 0.08, 3.0).set_trans(Tween.TRANS_SINE)
		tw.tween_property(_bay_light, "light_energy", 1.6, 2.0)
		tw.tween_property(_hold_light, "light_energy", 1.2, 2.0)
		tw.chain().tween_callback(func() -> void: Audio.play("clunk", -4.0))
		tw.tween_callback(func() -> void: _bay_roof.visible = false)
	else:
		_bay_roof.visible = not open
		_shutter.position.y = 3.5 if open else 0.0
		_shutter.scale.y = 0.08 if open else 1.0
		_bay_light.light_energy = 1.6 if open else 0.0
		_hold_light.light_energy = 1.2 if open else 0.0


func _on_flag(flag: String) -> void:
	match flag:
		Mission.AUX:
			_apply_power(true)
		Mission.COMPUTER, Mission.ALIGNED, Mission.CONTACT:
			_apply_computer()
			if flag == Mission.COMPUTER:
				Audio.play("beep")
		Mission.RAMP:
			_apply_ramp(true)
		Mission.BAY:
			_apply_bay(true)
		"ch2_heavy_awake":
			_heavy_leaves()
		Chapter2.CORE_STORED, Chapter2.ICE_STORED:
			_wing.refresh()
		Chapter3.GREENHOUSE, Chapter3.SOWN, Chapter3.VEIL_READY, Chapter3.POTTED, Chapter3.FAILED, Chapter3.RESTORED:
			_wing.refresh_grow(true)


# ------------------------------------------------------------------- update

func _process(delta: float) -> void:
	_t += delta
	if _heavy != null and GameState.active:
		var gone_now: bool = bool(Works.robot()["awake"]) and not Works.in_garage()
		if _heavy.visible == gone_now:
			_heavy.visible = not gone_now
			_heavy_body.collision_layer = 0 if gone_now else 1
	if _work_light != null:
		var powered := GameState.active and GameState.has_flag(Mission.AUX)
		_work_light.light_energy = 0.9 if powered else 0.0
		_fab_glow.emission_energy_multiplier = (0.8 + 0.6 * sin(_t * 2.0)) if powered else 0.0
		_update_workshop(delta, powered)
		for i in _garage_leds.size():
			var blink := Settings.reduced_flashes or fmod(_t * 0.8 + i * 0.37, 2.0) < 1.5
			_garage_leds[i].emission_energy_multiplier = (1.8 if blink else 0.4) if powered else 0.0
		_garage_screen.emission_energy_multiplier = 0.8 if powered else 0.0
		if powered and not Settings.reduced_motion:
			_crane.position.x = -15.0 + sin(_t * 0.12) * 4.0
	_grace = maxf(_grace - delta, 0.0)
	if not GameState.has_flag(Mission.AUX):
		# Chase pattern on the emergency markers toward the panel.
		for i in _markers.size():
			var phase := fmod(_t * 1.6 - i * 0.35, 1.75)
			var e := 1.6 if Settings.reduced_flashes else (2.6 if phase < 0.35 else 0.9)
			_markers[i].emission_energy_multiplier = e
	elif GameState.has_flag(Mission.ALIGNED) and not GameState.has_flag(Mission.CONTACT):
		var blink := Settings.reduced_flashes or fmod(_t, 1.2) < 0.7
		_screen_mat.emission_energy_multiplier = 0.9 if blink else 0.3
	if GameState.has_flag(Mission.AUX):
		var comp_on := GameState.has_flag(Mission.COMPUTER)
		for i in _term_leds.size():
			var on := Settings.reduced_flashes or fmod(_t * (0.7 + 0.13 * (i % 5)) + i * 0.37, 1.0) < 0.6
			_term_leds[i].emission_energy_multiplier = (2.0 if on else 0.2) if comp_on else 0.3
		if comp_on and not Settings.reduced_motion:
			_term_emblem.rotation.y = _t * 0.6
			_term_emblem.rotation.z = sin(_t * 0.8) * 0.25
	_charging = false
	if player != null and GameState.has_flag(Mission.AUX):
		var d := Vector2(player.global_position.x - ShipLayout.CRADLE.x, player.global_position.z - ShipLayout.CRADLE.z).length()
		if d < 1.1 and GameState.battery() < 100.0 and Mission.cradle_ok():
			_charging = true
			GameState.charge(4.0 * delta)
			Mission.check_charge()
	var fixed := Mission.cradle_ok()
	var powered := GameState.has_flag(Mission.AUX) and fixed
	_cable_bad.visible = not fixed
	_cable_good.visible = fixed
	# A dead pad with a fault light: the odd spark spits from the melted stub.
	_fault_sparks.emitting = GameState.has_flag(Mission.AUX) and not fixed and not Settings.reduced_motion and fmod(_t, 2.3) < 0.25
	_cradle_mat.emission_energy_multiplier = (1.5 + 0.8 * sin(_t * 4.0) if _charging else 0.9) if powered else 0.0
	_cradle_meter.scale.y = maxf(GameState.battery() / 100.0, 0.02) if powered else 0.02
	_cradle_light.light_energy = (1.6 + 0.5 * sin(_t * 4.0) if _charging else 0.5) if powered else 0.0
	_cradle_sparks.emitting = _charging and not Settings.reduced_motion
	if GameState.has_flag(Mission.AUX) and not fixed:
		_cradle_label.text = "CRADLE FAULT"
		_cradle_label.modulate = Color(1.0, 0.45, 0.3)
	else:
		_cradle_label.text = ("CHARGING  %d%%" % int(GameState.battery())) if _charging else "E-1 CRADLE"
		_cradle_label.modulate = Color(0.9, 0.8, 0.6)


func is_charging() -> bool:
	return _charging


func _heavy_leaves() -> void:
	_heavy.set_awake(true)
	_heavy.visible = true
	_heavy.set_activity("travel")
	Audio.play("servo", 0.0, 0.4)
	# Out through the hold: turn toward the opening, roll east to it, then south and out of
	# the outer door, which rolls up (sinks out of the cutaway) and closes behind.
	var tw := create_tween()
	tw.tween_property(_bay_door, "position:y", -0.72, 1.6).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_heavy, "rotation_degrees:y", -90.0, 1.4).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_heavy, "position:x", ShipLayout.OUTER_DOOR_X, 2.0).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_heavy, "rotation_degrees:y", -180.0, 1.2).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_heavy, "position:z", 10.5, 3.5).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void: _heavy.visible = false)
	tw.tween_property(_bay_door, "position:y", 0.0, 1.6).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void: Audio.play("clunk", -6.0))
	_heavy_body.collision_layer = 0


## Recovered crates stand in the cargo bay until their parts are reclaimed.
func _sync_crates() -> void:
	var sig := str(Works.w()["crates"]) if GameState.active else ""
	if sig == _crates_sig:
		return
	_crates_sig = sig
	for c in _crates.get_children():
		c.queue_free()
	if not GameState.active:
		return
	var i := 0
	for k in WorldLayout.CRATES:
		var st := Works.crate_state(k)
		if st != "delivered" and st != "reclaimed":
			continue
		var p := _crate_slot(i)
		var mat := Mats.solid(Color(0.86, 0.84, 0.78) if st == "delivered" else Color(0.5, 0.48, 0.45), 0.6, 0.1)
		Build.box(_crates, Vector3(1.1, 0.8 if st == "delivered" else 0.25, 0.8), mat, p + Vector3(0, 0.4 if st == "delivered" else 0.12, 0))
		var l := Build.label3d(_crates, k.insert(1, "-") + ("" if st == "delivered" else " (empty)"), p + Vector3(0, 1.1, 0), 30, Color(1.0, 0.9, 0.7), 0.005, true)
		l.modulate.a = 1.0 if st == "delivered" else 0.6
		i += 1


func tick_second() -> void:
	_sync_crates()


func scan_fx(origin: Vector3) -> void:
	var mat := Mats.beam(Color(0.45, 0.95, 1.0), 0.4)
	var ring := Build.torus(self, 0.95, 1.0, mat, origin + Vector3(0, 0.2, 0), Vector3.ZERO, Vector3(1, 0.1, 1))
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(10, 0.1, 10), 1.0).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float) -> void: mat.albedo_color.a = v, 0.4, 0.0, 1.0)
	tw.chain().tween_callback(ring.queue_free)
