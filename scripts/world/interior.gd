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
var _lab_mat: StandardMaterial3D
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
var _bay_light: OmniLight3D
var _bay_roof: MeshInstance3D
var _heavy: HeavyRobot
var _heavy_body: StaticBody3D
var _bay_door: Node3D
var _crates: Node3D
var _crates_sig := ""
var _cradle_mat: StandardMaterial3D
var _bio_lock: StandardMaterial3D
var _cradle_meter: Node3D
var _cradle_light: SpotLight3D
var _cradle_sparks: CPUParticles3D
var _cradle_label: Label3D
var _t := 0.0
var _grace := 1.0
var _charging := false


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
	var in_bay := GameState.has_flag(Mission.BAY) and pos.x > -14.6 and pos.x <= -7.6 and pos.z > -3.6 and pos.z < 1.6
	if not (in_room or in_bay):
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
	Build.box(self, Vector3(0.3, 0.7, 10.4), wall_mat, Vector3(8.15, 0.35, 0))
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
	Build.static_box(self, Vector3(0.4, 5, 10.6), Vector3(8.2, 2.5, 0))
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
	# Cable from the tower to the pad.
	var cable := Mats.solid(Color(0.1, 0.1, 0.1), 0.7)
	Build.segment(self, tower + Vector3(0.25, 0.2, 0.35), c + Vector3(-0.95, 0.05, 0.35), 0.05, cable)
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
	Interactable.make(self, "", "Charging cradle", ShipLayout.CRADLE, 1.5,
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
		"Main terminal: VESTA, ship status, journal access and the Earth channel.")


func _build_lab_and_aquarium() -> void:
	var steel := Mats.solid(Color(0.6, 0.6, 0.62), 0.35, 0.5)
	var dark := Mats.solid(Color(0.2, 0.2, 0.22), 0.6)
	# Lab bench along the north-east corner.
	Build.box(self, Vector3(2.6, 0.9, 1.0), steel, ShipLayout.LAB + Vector3(0, 0.45, -0.9))
	Build.static_box(self, Vector3(2.6, 1.0, 1.0), ShipLayout.LAB + Vector3(0, 0.5, -0.9))
	Build.cyl(self, 0.15, 0.18, 0.4, dark, ShipLayout.LAB + Vector3(-0.8, 1.1, -0.9))
	Build.box(self, Vector3(0.5, 0.3, 0.4), dark, ShipLayout.LAB + Vector3(0.6, 1.05, -1.0))
	_lab_mat = Mats.emissive(Color(0.3, 0.9, 0.6), 0.0)
	Build.box(self, Vector3(0.7, 0.45, 0.05), _lab_mat, ShipLayout.LAB + Vector3(0.1, 1.5, -1.35), Vector3(-10, 0, 0))
	Build.label3d(self, "LAB", ShipLayout.LAB + Vector3(0, 2.0, -1.38), 30, Color(0.8, 1.0, 0.85))
	Interactable.make(self, "lab", "Laboratory bench", ShipLayout.LAB, 1.5, "Sample analysers on standby. No samples on board.")
	_build_bio_hall()
	# Work area.
	var w := ShipLayout.WORKBENCH
	Build.box(self, Vector3(2.4, 0.85, 0.9), Mats.solid(Color(0.45, 0.36, 0.28), 0.8), w + Vector3(0, 0.42, 0.45))
	Build.static_box(self, Vector3(2.4, 1.0, 0.9), w + Vector3(0, 0.5, 0.45))
	for i in 4:
		Build.box(self, Vector3(0.06, 0.35, 0.06), steel, w + Vector3(-0.8 + i * 0.5, 1.03, 0.7), Vector3(0, 0, 15 * (i - 1.5)))
	Interactable.make(self, "workbench", "Work area", w + Vector3(0, 0, -0.7), 1.5, "Tool rack and spare parts.")


## The biology hall behind a sealed door in the east wall: rows of dry aquariums and
## empty terrariums, ready for later chapters. It stays locked for now; the player sees
## inside through the cutaway and the door's window.
func _build_bio_hall() -> void:
	var d := ShipLayout.BIO_DOOR
	var x0 := 8.3
	var x1 := 15.0
	var z0 := -3.6
	var z1 := 3.4
	var cx := (x0 + x1) * 0.5
	var cz := (z0 + z1) * 0.5
	var floor_mat := Mats.solid(Color(0.3, 0.33, 0.33), 0.8, 0.2)
	var wall_mat := Mats.solid(Color(0.7, 0.72, 0.7), 0.6, 0.1)
	var dark := Mats.solid(Color(0.18, 0.19, 0.2), 0.6, 0.3)
	var copper := Mats.solid(Color(0.72, 0.42, 0.22), 0.35, 0.6)
	var glass := Mats.glass(Color(0.7, 0.9, 1.0), 0.16)
	var sand := Mats.solid(Color(0.62, 0.52, 0.4), 1.0)
	var soil := Mats.solid(Color(0.3, 0.22, 0.16), 1.0)
	Build.box(self, Vector3(x1 - x0, 0.2, z1 - z0), floor_mat, Vector3(cx, -0.1, cz))
	for x in range(9, 15):
		Build.box(self, Vector3(0.04, 0.01, z1 - z0 - 0.2), Mats.solid(Color(0.22, 0.25, 0.25), 0.9), Vector3(x, 0.005, cz))
	# Back wall (north) full height; east and south walls low, like the main deck.
	Build.box(self, Vector3(x1 - x0 + 0.3, 4.0, 0.3), wall_mat, Vector3(cx, 2.0, z0 - 0.15))
	Build.box(self, Vector3(0.3, 0.7, z1 - z0), wall_mat, Vector3(x1 + 0.15, 0.35, cz))
	Build.box(self, Vector3(x1 - x0 + 0.3, 0.7, 0.3), wall_mat, Vector3(cx, 0.35, z1 + 0.15))
	Build.label3d(self, "BIOLOGY HALL", Vector3(cx, 3.3, z0 + 0.02), 44, Color(0.7, 1.0, 0.85))
	# Aquariums along the north wall: a tall column, a long tank and two cubes.
	Build.cyl(self, 0.55, 0.6, 0.3, dark, Vector3(9.4, 0.15, -2.6), Vector3.ZERO, 20)
	Build.cyl(self, 0.52, 0.52, 2.3, glass, Vector3(9.4, 1.45, -2.6), Vector3.ZERO, 20)
	Build.cyl(self, 0.55, 0.55, 0.1, copper, Vector3(9.4, 2.65, -2.6), Vector3.ZERO, 20)
	Build.cyl(self, 0.5, 0.5, 0.08, sand, Vector3(9.4, 0.34, -2.6), Vector3.ZERO, 20)
	_bio_tank(Vector3(11.6, 0, -2.75), Vector3(2.6, 1.1, 0.9), glass, dark, copper, sand)
	_bio_tank(Vector3(13.6, 0, -2.85), Vector3(0.9, 0.9, 0.8), glass, dark, copper, sand)
	_bio_tank(Vector3(14.5, 0, -2.85), Vector3(0.7, 0.7, 0.7), glass, dark, copper, sand)
	Build.label3d(self, "AQUA 1–4 · DRY", Vector3(11.6, 2.4, -3.42), 26, Color(0.75, 0.9, 1.0))
	# Terrariums on two benches in the middle: soil, a few dry stones, dark grow lamps.
	for bz in [-0.3, 1.9]:
		Build.box(self, Vector3(4.8, 0.75, 1.0), dark, Vector3(11.8, 0.375, bz))
		for k in 3:
			var p := Vector3(10.2 + k * 1.6, 0.75, bz)
			_bio_tank(p, Vector3(1.3, 0.75, 0.85), glass, dark, copper, soil)
			for st in 2:
				Build.sphere(self, 0.07 + 0.03 * st, Mats.solid(Color(0.5, 0.46, 0.42), 0.9), p + Vector3(-0.3 + st * 0.5, 0.2, 0.1 * st), Vector3(1.3, 0.7, 1.0), 8)
			Build.box(self, Vector3(1.1, 0.06, 0.18), Mats.solid(Color(0.15, 0.15, 0.17), 0.5), p + Vector3(0, 1.0, -0.25))
	Build.label3d(self, "TERRA 1–6 · EMPTY", Vector3(11.8, 1.6, 2.5), 24, Color(0.8, 1.0, 0.75), 0.006, true)
	# Dim standby light so the room reads through the cutaway.
	Build.omni(self, Vector3(cx, 3.0, cz), Color(0.45, 0.75, 1.0), 0.6, 9.0)
	# Collision: the whole hall is closed off, including the low walls.
	Build.static_box(self, Vector3(x1 - x0 + 0.6, 5, 0.4), Vector3(cx, 2.5, z0 - 0.2))
	Build.static_box(self, Vector3(0.4, 5, z1 - z0), Vector3(x1 + 0.2, 2.5, cz))
	Build.static_box(self, Vector3(x1 - x0 + 0.6, 5, 0.4), Vector3(cx, 2.5, z1 + 0.2))
	# Sealed door in the main deck's east wall: frame, lit glass leaf, red lock light.
	for s in [-1.0, 1.0]:
		Build.box(self, Vector3(0.35, 2.7, 0.25), dark, d + Vector3(0.05, 1.35, 1.1 * s))
	Build.box(self, Vector3(0.35, 0.3, 2.45), dark, d + Vector3(0.05, 2.75, 0))
	Build.box(self, Vector3(0.1, 2.55, 1.95), Mats.glass(Color(0.55, 0.85, 1.0), 0.3), d + Vector3(0.05, 1.3, 0))
	for k in 5:
		Build.box(self, Vector3(0.12, 0.12, 1.95), Mats.solid(Color(0.9, 0.7, 0.15), 0.7), d + Vector3(0.06, 0.2 + k * 0.6, 0), Vector3(0, 0, 0))
	_bio_lock = Mats.emissive(Color(1.0, 0.25, 0.15), 2.0)
	Build.box(self, Vector3(0.14, 0.22, 0.22), _bio_lock, d + Vector3(-0.1, 1.5, 1.35))
	var door_sign := Build.label3d(self, "BIOLOGY HALL\nLOCKED", d + Vector3(0.25, 3.25, 0), 30, Color(1.0, 0.55, 0.4))
	door_sign.rotation_degrees = Vector3(0, 90, 0)
	Interactable.make(self, "aquarium", "Biology hall door", d + Vector3(-0.9, 0, 0), 1.5,
		"Biology hall: sealed. Aquariums and terrariums on standby, all dry.")


func _bio_tank(p: Vector3, sz: Vector3, glass: Material, dark: Material, copper: Material, bed: Material) -> void:
	Build.box(self, Vector3(sz.x + 0.08, 0.18, sz.z + 0.08), dark, p + Vector3(0, 0.09, 0))
	Build.box(self, Vector3(sz.x, sz.y, sz.z), glass, p + Vector3(0, 0.18 + sz.y * 0.5, 0))
	Build.box(self, Vector3(sz.x - 0.06, 0.08, sz.z - 0.06), bed, p + Vector3(0, 0.22, 0))
	Build.box(self, Vector3(sz.x + 0.08, 0.05, sz.z + 0.08), copper, p + Vector3(0, 0.2 + sz.y, 0))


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
	Build.box(self, Vector3(7.0, 0.2, 6.0), Mats.solid(Color(0.3, 0.3, 0.3), 0.8), Vector3(-11.5, -0.1, -1.0))
	Build.box(self, Vector3(7.0, 4.0, 0.3), wall_mat, Vector3(-11.5, 2.0, -4.15))
	# Outer wall with a 4.2 m opening for the heavy unit (the collision stays whole).
	Build.box(self, Vector3(0.3, 4.0, 0.95), wall_mat, Vector3(-15.1, 2.0, -3.58))
	Build.box(self, Vector3(0.3, 4.0, 0.95), wall_mat, Vector3(-15.1, 2.0, 1.58))
	Build.box(self, Vector3(0.3, 0.3, 4.3), wall_mat, Vector3(-15.1, 3.95, -1.0))
	for s in [-1.0, 1.0]:
		Build.box(self, Vector3(0.36, 3.8, 0.12), Mats.solid(Color(0.9, 0.7, 0.15), 0.7), Vector3(-15.05, 1.9, -1.0 + 2.12 * s))
	Build.box(self, Vector3(7.0, 0.7, 0.3), wall_mat, Vector3(-11.5, 0.35, 2.15))
	Build.static_box(self, Vector3(7.0, 5, 0.4), Vector3(-11.5, 2.5, -4.2))
	Build.static_box(self, Vector3(0.4, 5, 6.0), Vector3(-15.2, 2.5, -1.0))
	Build.static_box(self, Vector3(7.0, 5, 0.4), Vector3(-11.5, 2.5, 2.2))
	_bay_light = Build.omni(self, Vector3(-11.5, 3.5, -1.0), Color(1.0, 0.9, 0.75), 0.0, 9.0)
	# Roof over the sealed bay keeps its contents hidden until the shutter opens.
	_bay_roof = Build.box(self, Vector3(7.4, 0.2, 6.6), wall_mat, Vector3(-11.5, 4.1, -1.0))
	# Shutter.
	_shutter = Node3D.new()
	_shutter.position = Vector3(-8.15, 0, -1.0)
	add_child(_shutter)
	var shutter_mat := Mats.solid(Color(0.48, 0.46, 0.44), 0.6, 0.3)
	for i in 8:
		Build.box(_shutter, Vector3(0.2, 0.38, 3.9), shutter_mat, Vector3(0, 0.2 + i * 0.4, 0))
	for i in 6:
		Build.box(_shutter, Vector3(0.22, 0.12, 0.4), Mats.solid(Color(0.9, 0.7, 0.15), 0.7), Vector3(0.02, 0.6, -1.6 + i * 0.65), Vector3(40, 0, 0))
	_shutter_body = Build.static_box(self, Vector3(0.4, 5, 4.0), Vector3(-8.2, 2.5, -1.0))
	Build.label3d(self, "CARGO BAY", Vector3(-7.95, 3.6, -1.0), 30, Color(1.0, 0.85, 0.5)).rotation_degrees = Vector3(0, 90, 0)
	# Heavy robot (leaves through the outer bay doors once it is woken in Chapter 2).
	_heavy = HeavyRobot.new()
	_heavy.position = ShipLayout.HEAVY_ROBOT
	_heavy.rotation_degrees = Vector3(0, 90, 0)  # nose toward the outer bay door
	add_child(_heavy)
	_heavy_body = Build.static_box(self, Vector3(5.6, 3.0, 3.4), ShipLayout.HEAVY_ROBOT + Vector3(0.0, 1.5, 0))
	_bay_door = Node3D.new()
	_bay_door.position = Vector3(-15.1, 0, -1.0)
	add_child(_bay_door)
	for i in 10:
		Build.box(_bay_door, Vector3(0.22, 0.38, 4.2), Mats.solid(Color(0.48, 0.46, 0.44), 0.6, 0.3), Vector3(0.05, 0.2 + i * 0.38, 0))
	_crates = Node3D.new()
	add_child(_crates)
	Interactable.make(self, "cargo_bay", "Cargo bay", ShipLayout.BAY_DOOR, 1.8,
		"Cargo bay. Something large inside: thermal signature cold, mass about nine tonnes.")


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
	_lab_mat.emission_energy_multiplier = 0.8 if on else 0.0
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
		(_term_side_labels[1] as Label3D).text = "EARTH LINK\n" + ("CARRIER  LOCKED\nDESK 3" if GameState.has_flag(Mission.ALIGNED) else "NO CARRIER\nANTENNA ?")
	if not comp:
		_screen_label.text = "VESTA\nSTANDBY\n[ wake ]"
	elif GameState.has_flag(Mission.ALIGNED) and not GameState.has_flag(Mission.CONTACT):
		_screen_label.text = "INCOMING\nTRANSMISSION\nEARTH · DESK 3"
	elif GameState.has_flag(Mission.CONTACT):
		_screen_label.text = "VESTA ONLINE\nEARTH LINK: OK\nBAY: UNLOCKED"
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
	var gone: bool = GameState.active and bool(Works.robot()["awake"])
	_heavy.visible = not gone
	_heavy_body.collision_layer = 0 if gone else 1
	if animate and open:
		Audio.play("servo", 0.0, 0.5)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(_shutter, "position:y", 3.4, 3.0).set_trans(Tween.TRANS_SINE)
		tw.tween_property(_bay_light, "light_energy", 1.6, 2.0)
		tw.chain().tween_callback(func() -> void: Audio.play("clunk", -4.0))
		tw.tween_callback(func() -> void: _bay_roof.visible = false)
	else:
		_bay_roof.visible = not open
		_shutter.position.y = 3.4 if open else 0.0
		_bay_light.light_energy = 1.6 if open else 0.0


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


# ------------------------------------------------------------------- update

func _process(delta: float) -> void:
	_t += delta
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
		if d < 1.1 and GameState.battery() < 100.0:
			_charging = true
			GameState.charge(4.0 * delta)
	var powered := GameState.has_flag(Mission.AUX)
	_cradle_mat.emission_energy_multiplier = (1.5 + 0.8 * sin(_t * 4.0) if _charging else 0.9) if powered else 0.0
	_cradle_meter.scale.y = maxf(GameState.battery() / 100.0, 0.02) if powered else 0.02
	_cradle_light.light_energy = (1.6 + 0.5 * sin(_t * 4.0) if _charging else 0.5) if powered else 0.0
	_cradle_sparks.emitting = _charging and not Settings.reduced_motion
	_cradle_label.text = ("CHARGING  %d%%" % int(GameState.battery())) if _charging else "E-1 CRADLE"


func is_charging() -> bool:
	return _charging


func _heavy_leaves() -> void:
	_heavy.set_awake(true)
	_heavy.visible = true
	_heavy.set_activity("travel")
	Audio.play("servo", 0.0, 0.4)
	var tw := create_tween()
	tw.tween_property(_bay_door, "position:y", 3.9, 2.0).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_heavy, "position:x", -21.0, 4.0).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void: _heavy.visible = false)
	tw.tween_property(_bay_door, "position:y", 0.0, 2.0).set_trans(Tween.TRANS_SINE)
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
		var p := Vector3(-9.2 - (i % 3) * 1.4, 0, -3.0 + int(i / 3) * 1.2)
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
