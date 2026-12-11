class_name HeavyRobot
extends Node3D
## KT-0417-B, the heavy industrial unit. Faces -Z.
## - Two track assemblies (sprocket, idler, road wheels that turn while driving).
## - A yellow hull with an engine deck, exhaust stack, sensor head with a spinning lidar.
## - A folding lattice drill mast at the front: it lies back over the hull while driving and
##   stands up over the hole to drill. A rotary head slides down the mast, adding rods from
##   the rack on the side; the bit (drill head) is at the bottom of the string.
## - Four hydraulic outriggers, a rear dozer blade, a core tray, lamps and a beacon.
## set_activity() drives the visible state (idle, travel, stabilize, drill, sample, cool,
## dig, haul, lay, recharge); set_progress() moves the drilling within a phase.
## Built from primitives; no collision of its own. Fits the cargo bay door when folded.

const PAINT := Color(0.86, 0.64, 0.2)
## Horizontal distance from the unit's centre to the drill string when the mast is up.
const DRILL_REACH := 2.45
const PIVOT := Vector3(0.0, 2.45, -2.2)
const RODS := 4

var _body: Node3D
var _mast: Node3D
var _carriage: Node3D
var _rod: MeshInstance3D
var _bit: Node3D
var _head: Node3D
var _rack_rods: Array[MeshInstance3D] = []
var _wheels: Array[Node3D] = []
var _outriggers: Array[Node3D] = []
var _blade: Node3D
var _lidar: Node3D
var _core: Node3D
var _lamp: StandardMaterial3D
var _eyes: StandardMaterial3D
var _beacon: StandardMaterial3D
var _status: StandardMaterial3D
var _work_lamps: StandardMaterial3D
var _dust: CPUParticles3D
var _cuttings: CPUParticles3D
var _steam: CPUParticles3D
var _spray: CPUParticles3D
var _exhaust: CPUParticles3D
var _activity := "idle"
var _progress := 0.0
var _t := 0.0
var _fold := 1.0  # 1 = mast folded back over the hull, 0 = upright
var _leg := 0.0
var _carriage_y := 3.3
var _has_head := true
var _awake := true


func _ready() -> void:
	var paint := Mats.solid(PAINT, 0.5, 0.25)
	var paint_dark := Mats.solid(PAINT.darkened(0.35), 0.6, 0.2)
	var dark := Mats.solid(Color(0.14, 0.14, 0.15), 0.85)
	var rubber := Mats.solid(Color(0.08, 0.08, 0.08), 0.95)
	var steel := Mats.solid(Color(0.56, 0.57, 0.58), 0.35, 0.7)
	var chrome := Mats.solid(Color(0.8, 0.82, 0.84), 0.2, 0.9)
	var black := Mats.solid(Color(0.06, 0.06, 0.06), 0.8)
	_build_tracks(rubber, steel, dark)
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	_build_hull(paint, paint_dark, dark, steel, black)
	_build_sensor_head(paint, dark, black)
	_build_outriggers(paint_dark, steel, chrome, dark)
	_build_blade(steel, dark, black)
	_build_mast(paint, steel, chrome, dark)
	_build_rack_and_tray(steel, dark)
	_build_particles()
	Build.merge_static(self)
	set_activity(_activity)


# ------------------------------------------------------------------ building

func _build_tracks(rubber: Material, steel: Material, dark: Material) -> void:
	for s: float in [-1.0, 1.0]:
		var x := 1.22 * s
		# Track belt: straight runs plus rounded ends.
		Build.box(self, Vector3(0.68, 0.1, 3.7), rubber, Vector3(x, 0.05, 0))
		Build.box(self, Vector3(0.68, 0.1, 3.7), rubber, Vector3(x, 1.0, 0))
		for z in [-1.85, 1.85]:
			Build.cyl(self, 0.52, 0.52, 0.68, rubber, Vector3(x, 0.52, z), Vector3(0, 0, 90), 16)
		# Grousers on the top run.
		for i in 12:
			Build.box(self, Vector3(0.7, 0.06, 0.1), dark, Vector3(x, 1.08, -1.65 + i * 0.3))
		# Side frame.
		Build.box(self, Vector3(0.5, 0.5, 3.3), dark, Vector3(x, 0.52, 0))
		# Sprocket (rear), idler (front) and road wheels, all turning while driving.
		var wheel_list := [[Vector3(x, 0.52, 1.85), 0.42], [Vector3(x, 0.52, -1.85), 0.4]]
		for i in 4:
			wheel_list.append([Vector3(x, 0.32, -1.05 + i * 0.7), 0.27])
		for wd: Array in wheel_list:
			var holder := Node3D.new()
			holder.position = wd[0] + Vector3(0.36 * s, 0, 0)
			add_child(holder)
			var r: float = wd[1]
			Build.cyl(holder, r, r, 0.08, steel, Vector3.ZERO, Vector3(0, 0, 90), 14)
			for k in 3:
				Build.box(holder, Vector3(0.1, r * 1.7, 0.09), dark, Vector3(0.03 * s, 0, 0), Vector3(k * 60.0, 0, 0))
			_wheels.append(holder)


func _build_hull(paint: Material, paint_dark: Material, dark: Material, steel: Material, black: Material) -> void:
	# Lower hull and the yellow upper body.
	Build.box(_body, Vector3(1.8, 0.55, 4.0), dark, Vector3(0, 1.05, 0.1))
	Build.box(_body, Vector3(2.7, 0.95, 3.5), paint, Vector3(0, 1.72, 0.35))
	# Sloped front plate and a bumper with hazard stripes.
	Build.box(_body, Vector3(2.7, 0.7, 0.5), paint, Vector3(0, 1.55, -1.55), Vector3(-30, 0, 0))
	Build.box(_body, Vector3(2.5, 0.3, 0.25), black, Vector3(0, 1.0, -1.9))
	for i in 6:
		Build.box(_body, Vector3(0.18, 0.28, 0.02), Mats.solid(Color(0.95, 0.75, 0.15), 0.6), Vector3(-1.0 + i * 0.4, 1.0, -2.03), Vector3(0, 0, 35))
	# Raised engine deck at the rear with a grille and the exhaust stack.
	Build.box(_body, Vector3(2.3, 0.45, 1.5), paint_dark, Vector3(0, 2.42, 1.25))
	for i in 7:
		Build.box(_body, Vector3(1.9, 0.04, 0.08), black, Vector3(0, 2.66, 0.65 + i * 0.2))
	Build.cyl(_body, 0.12, 0.14, 1.1, steel, Vector3(0.95, 2.95, 1.7), Vector3.ZERO, 10)
	Build.cyl(_body, 0.16, 0.16, 0.08, dark, Vector3(0.95, 3.5, 1.7), Vector3(0, 0, 0), 10)
	# Side skirts, panel seams and handrails.
	for s: float in [-1.0, 1.0]:
		Build.box(_body, Vector3(0.06, 0.5, 3.3), paint_dark, Vector3(1.36 * s, 1.55, 0.35))
		for z in [-0.6, 0.5, 1.5]:
			Build.box(_body, Vector3(0.03, 0.8, 0.03), dark, Vector3(1.37 * s, 1.75, z))
		Build.segment(_body, Vector3(1.25 * s, 2.25, -0.9), Vector3(1.25 * s, 2.25, 0.4), 0.025, steel)
		var lbl := Build.label3d(_body, Mission.HEAVY_SERIAL, Vector3(1.4 * s, 1.82, 0.35), 64, Color(0.1, 0.08, 0.06), 0.006)
		lbl.rotation_degrees = Vector3(0, 90 if s > 0 else -90, 0)
		lbl.outline_size = 0
	var back := Build.label3d(_body, Mission.HEAVY_SERIAL, Vector3(0, 1.75, 2.11), 52, Color(0.1, 0.08, 0.06), 0.006)
	back.outline_size = 0
	# Headlights and the status strip.
	_lamp = Mats.emissive(Color(1.0, 0.9, 0.7), 0.4)
	for x in [-0.95, 0.95]:
		Build.box(_body, Vector3(0.35, 0.18, 0.06), _lamp, Vector3(x, 1.62, -1.83), Vector3(-30, 0, 0))
	_status = Mats.emissive(Color(0.3, 1.0, 0.55), 0.5)
	Build.box(_body, Vector3(1.6, 0.05, 0.05), _status, Vector3(0, 2.21, 2.1))
	# Beacon on the engine deck.
	_beacon = Mats.emissive(Color(1.0, 0.65, 0.1), 0.0)
	Build.cyl(_body, 0.08, 0.12, 0.2, dark, Vector3(-0.8, 2.74, 1.75), Vector3.ZERO, 10)
	Build.sphere(_body, 0.13, _beacon, Vector3(-0.8, 2.9, 1.75), Vector3(1, 0.8, 1), 10)


func _build_sensor_head(paint: Material, dark: Material, black: Material) -> void:
	# The unit's "face": a sensor head on the left of the front deck.
	var head := Node3D.new()
	head.position = Vector3(-0.85, 2.2, -0.7)
	_body.add_child(head)
	Build.box(head, Vector3(0.85, 0.6, 0.8), paint, Vector3(0, 0.32, 0))
	Build.box(head, Vector3(0.75, 0.3, 0.05), black, Vector3(0, 0.36, -0.41))
	_eyes = Mats.emissive(Color(0.4, 0.95, 1.0), 0.3)
	for x in [-0.18, 0.18]:
		Build.cyl(head, 0.08, 0.08, 0.04, _eyes, Vector3(x, 0.36, -0.44), Vector3(90, 0, 0), 12)
	_lidar = Node3D.new()
	_lidar.position = Vector3(0, 0.7, 0)
	head.add_child(_lidar)
	Build.cyl(_lidar, 0.16, 0.18, 0.18, dark, Vector3.ZERO, Vector3.ZERO, 14)
	Build.box(_lidar, Vector3(0.1, 0.08, 0.04), Mats.emissive(Color(0.4, 0.95, 1.0), 1.2), Vector3(0, 0.02, -0.17))


func _build_outriggers(paint_dark: Material, steel: Material, chrome: Material, dark: Material) -> void:
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var root := Node3D.new()
		root.position = Vector3(1.15 * c.x, 1.45, 1.55 * c.y + (0.2 if c.y > 0 else 0.0))
		_body.add_child(root)
		# Beam (slides out), hydraulic cylinder and foot pad (lowered when working).
		var beam := Node3D.new()
		beam.name = "Beam"
		root.add_child(beam)
		Build.box(beam, Vector3(0.45, 0.22, 0.26), paint_dark, Vector3(0.2 * c.x, 0, 0))
		Build.cyl(beam, 0.11, 0.11, 0.45, dark, Vector3(0.38 * c.x, 0.05, 0), Vector3.ZERO, 10)
		var rod := Node3D.new()
		rod.name = "Rod"
		rod.position = Vector3(0.38 * c.x, 0, 0)
		beam.add_child(rod)
		Build.cyl(rod, 0.06, 0.06, 1.0, chrome, Vector3(0, -0.5, 0), Vector3.ZERO, 8)
		Build.cyl(rod, 0.22, 0.24, 0.08, steel, Vector3(0, -1.02, 0), Vector3.ZERO, 12)
		_outriggers.append(root)


func _build_blade(steel: Material, dark: Material, black: Material) -> void:
	_blade = Node3D.new()
	_blade.position = Vector3(0, 0.75, 2.45)
	_body.add_child(_blade)
	Build.box(_blade, Vector3(3.0, 0.8, 0.14), steel, Vector3(0, 0, 0.12), Vector3(14, 0, 0))
	Build.box(_blade, Vector3(3.0, 0.08, 0.2), dark, Vector3(0, -0.4, 0.2))
	for i in 7:
		Build.box(_blade, Vector3(0.2, 0.5, 0.02), Mats.solid(Color(0.95, 0.75, 0.15), 0.6) if i % 2 == 0 else black,
			Vector3(-1.2 + i * 0.4, 0.05, 0.22), Vector3(14, 0, 0))
	for x in [-1.0, 1.0]:
		Build.box(_blade, Vector3(0.14, 0.14, 0.7), dark, Vector3(x, 0.15, -0.3))


func _build_mast(paint: Material, steel: Material, chrome: Material, dark: Material) -> void:
	# Hinge brackets on the front deck.
	for x: float in [-0.35, 0.35]:
		Build.box(_body, Vector3(0.12, 0.45, 0.4), dark, PIVOT + Vector3(x, -0.2, 0))
	# Raise/fold ram.
	Build.segment(_body, Vector3(0.0, 2.2, -0.9), PIVOT + Vector3(0, 0.0, 0.25), 0.07, chrome)
	_mast = Node3D.new()
	_mast.name = "Mast"
	_mast.position = PIVOT
	_body.add_child(_mast)
	var bottom := -2.0
	var top := 3.6
	var h := top - bottom
	# Two box rails and diagonal bracing: a lattice tower.
	for x: float in [-0.28, 0.28]:
		Build.box(_mast, Vector3(0.12, h, 0.12), paint, Vector3(x, (top + bottom) * 0.5, 0.1))
	var n := 8
	for i in n:
		var y0 := bottom + h * float(i) / n
		var y1 := bottom + h * float(i + 1) / n
		Build.segment(_mast, Vector3(-0.28, y0, 0.12), Vector3(0.28, y1, 0.12), 0.025, paint)
		Build.box(_mast, Vector3(0.56, 0.05, 0.05), paint, Vector3(0, y0, 0.12))
	# Crown block with sheave and two work lamps.
	Build.box(_mast, Vector3(0.75, 0.3, 0.45), dark, Vector3(0, top + 0.1, 0.0))
	Build.cyl(_mast, 0.18, 0.18, 0.14, steel, Vector3(0, top + 0.1, -0.2), Vector3(0, 0, 90), 12)
	_work_lamps = Mats.emissive(Color(1.0, 0.95, 0.8), 0.0)
	for x in [-0.3, 0.3]:
		Build.box(_mast, Vector3(0.22, 0.14, 0.08), _work_lamps, Vector3(x, top - 0.05, -0.24), Vector3(-40, 0, 0))
	# Rod guide at the foot of the mast.
	Build.box(_mast, Vector3(0.5, 0.12, 0.4), dark, Vector3(0, bottom + 0.1, -0.15))
	# Rotary head on a carriage that slides down the rails.
	_carriage = Node3D.new()
	_carriage.position = Vector3(0, _carriage_y, 0)
	_mast.add_child(_carriage)
	Build.box(_carriage, Vector3(0.7, 0.45, 0.5), Mats.solid(Color(0.75, 0.3, 0.12), 0.5, 0.3), Vector3(0, 0, -0.15))
	Build.cyl(_carriage, 0.16, 0.16, 0.4, dark, Vector3(0, 0.35, -0.2), Vector3.ZERO, 12)
	# Drill string: a rod from the rotary head down; the bit (drill head) at its foot.
	_rod = Build.cyl(_mast, 0.07, 0.07, 1.0, steel, Vector3(0, 0, -0.25), Vector3.ZERO, 8)
	_bit = Node3D.new()
	_mast.add_child(_bit)
	_head = Node3D.new()
	_bit.add_child(_head)
	var tungsten := Mats.solid(Color(0.62, 0.62, 0.66), 0.3, 0.8)
	Build.cyl(_head, 0.2, 0.12, 0.35, tungsten, Vector3(0, 0.1, 0), Vector3.ZERO, 12)
	for k in 4:
		Build.box(_head, Vector3(0.06, 0.12, 0.1), dark, Vector3(0, -0.1, 0), Vector3(0, k * 45.0, 0))
	_update_string()


func _build_rack_and_tray(steel: Material, dark: Material) -> void:
	# Rod rack along the right side: one rod leaves per rod added to the string.
	for i in RODS:
		var r := Build.cyl(_body, 0.06, 0.06, 2.6, steel, Vector3(1.48, 1.95 + i * 0.13, 0.2), Vector3(90, 0, 0), 8)
		_rack_rods.append(r)
	for z in [-0.8, 1.2]:
		Build.box(_body, Vector3(0.18, 0.7, 0.08), dark, Vector3(1.48, 2.1, z))
	# Core tray on the left side behind the sensor head.
	Build.box(_body, Vector3(0.4, 0.12, 1.4), dark, Vector3(-1.52, 2.05, 0.5))
	_core = Node3D.new()
	_body.add_child(_core)
	Build.cyl(_core, 0.08, 0.08, 1.2, Mats.solid(Color(0.55, 0.45, 0.38), 0.95), Vector3(-1.52, 2.17, 0.5), Vector3(90, 0, 0), 10)
	_core.visible = false


func _puffs(amount: int, extents: Vector3, color: Color, speed: float, size: float, life: float) -> CPUParticles3D:
	var p := Build.dust_particles(amount if not Settings.reduced_motion else maxi(amount / 3, 4), extents, color, speed, size)
	p.lifetime = life
	p.preprocess = 0.0
	p.emitting = false
	add_child(p)
	return p


func _build_particles() -> void:
	var hole := Vector3(0, 0.15, -DRILL_REACH)
	_dust = _puffs(70, Vector3(0.4, 0.1, 0.4), Color(0.78, 0.62, 0.46, 0.75), 2.2, 0.55, 2.2)
	_dust.position = hole
	_dust.direction = Vector3(0, 1, 0)
	_dust.spread = 70.0
	_dust.gravity = Vector3(0.4, -0.3, 0.2)
	_cuttings = _puffs(40, Vector3(0.15, 0.05, 0.15), Color(0.45, 0.33, 0.25, 1.0), 3.0, 0.12, 0.9)
	_cuttings.position = hole
	_cuttings.direction = Vector3(0, 1, 0)
	_cuttings.spread = 80.0
	_cuttings.gravity = Vector3(0, -9.0, 0)
	_steam = _puffs(40, Vector3(0.25, 0.1, 0.25), Color(0.92, 0.95, 1.0, 0.55), 1.0, 0.7, 3.0)
	_steam.position = hole + Vector3(0, 0.4, 0)
	_steam.direction = Vector3(0, 1, 0)
	_steam.spread = 20.0
	_steam.gravity = Vector3(0.3, 0.4, 0.1)
	_spray = _puffs(50, Vector3(1.4, 0.2, 0.3), Color(0.72, 0.56, 0.42, 0.65), 1.4, 0.45, 2.5)
	_spray.position = Vector3(0, 0.3, 2.9)
	_spray.direction = Vector3(0, 0.6, 1)
	_exhaust = _puffs(20, Vector3(0.05, 0.05, 0.05), Color(0.25, 0.22, 0.2, 0.5), 1.2, 0.4, 2.5)
	_exhaust.position = Vector3(0.95, 3.6, 1.7)
	_exhaust.direction = Vector3(0, 1, 0)
	_exhaust.spread = 15.0
	_exhaust.gravity = Vector3(0.5, 0.3, 0.3)


# ------------------------------------------------------------------- state

func set_awake(on: bool) -> void:
	_awake = on


func set_drill_head(on: bool) -> void:
	_has_head = on
	if _head != null:
		_head.visible = on


func set_progress(p: float) -> void:
	_progress = clampf(p, 0.0, 1.0)


func set_activity(a: String) -> void:
	_activity = a
	if _dust == null:
		return
	var deep := a == "drill"
	_dust.emitting = deep
	_cuttings.emitting = deep
	_steam.emitting = a == "cool"
	_spray.emitting = a in ["dig", "haul"]
	_exhaust.emitting = _awake and a in ["travel", "drill", "dig", "haul", "lay", "build"]


func mast_up() -> bool:
	return _activity in ["stabilize", "drill", "sample", "cool"]


## Rods in the string for the current drilling progress (the rest wait in the rack).
func _rods_used() -> int:
	match _activity:
		"drill":
			return mini(int(_progress * RODS) + 1, RODS)
		"sample", "cool":
			return RODS
	return 0


func _update_string() -> void:
	# The bit sits under the guide when idle; while drilling it goes below the ground
	# (the ground is DRILL_REACH ahead and PIVOT.y below the hinge).
	var ground_y := -PIVOT.y
	var bit_y := -2.15
	if _activity == "drill":
		var depth := lerpf(0.2, 9.2, _progress)
		bit_y = ground_y - depth
	elif _activity in ["sample"]:
		bit_y = ground_y - 9.2 * (1.0 - _progress)
	var top := _carriage_y - 0.2
	var h := maxf(top - bit_y, 0.2)
	_rod.scale = Vector3(1, h, 1)
	_rod.position = Vector3(0, bit_y + h * 0.5, -0.25)
	_bit.position = Vector3(0, bit_y, -0.25)


func _process(delta: float) -> void:
	_t += delta
	var up := mast_up()
	# Outriggers go down first, then the mast rises; reverse when packing up.
	_leg = move_toward(_leg, 1.0 if up else 0.0, delta * 0.9)
	if up and _leg > 0.6:
		_fold = move_toward(_fold, 0.0, delta * 0.5)
	elif not up:
		_fold = move_toward(_fold, 1.0, delta * 0.5)
	_mast.rotation.x = deg_to_rad(90.0 * _fold)
	# Folded, the mast also slides back so it does not overhang the front.
	_mast.position = PIVOT + Vector3(0, 0, 1.2 * smoothstep(0.0, 1.0, _fold))
	for o in _outriggers:
		var side := signf(o.position.x)
		var beam := o.get_node("Beam") as Node3D
		beam.position.x = side * 0.45 * _leg
		var rod := beam.get_node("Rod") as Node3D
		rod.position.y = lerpf(0.7, -0.35, _leg)
	# Rotary head: slides down the mast as the bit goes deeper, then returns for the next rod.
	var target := 3.3
	match _activity:
		"drill":
			var cycle := fmod(_progress * RODS, 1.0)
			target = lerpf(3.3, -1.3, cycle)
		"sample":
			target = lerpf(-1.3, 3.3, _progress)
	var rate := 6.0 if absf(target - _carriage_y) > 2.0 else 1.5
	_carriage_y = move_toward(_carriage_y, target, delta * rate)
	_carriage.position.y = _carriage_y
	_update_string()
	if _activity == "drill":
		_bit.rotation.y += delta * 16.0
		_rod.rotation.y += delta * 16.0
		_carriage.rotation.y = sin(_t * 30.0) * 0.01
	elif _activity == "cool":
		_bit.rotation.y += delta * 2.0
	var used := _rods_used()
	for i in _rack_rods.size():
		_rack_rods[i].visible = i >= used
	_core.visible = (_activity == "sample" and _progress > 0.5) or _activity == "cool"
	# Tracks turn while driving.
	if _activity in ["travel", "lay"]:
		for wh in _wheels:
			wh.rotation.x -= delta * 4.0
	# Blade works when digging or hauling.
	var dig := _activity in ["dig", "haul"]
	_blade.position.y = 0.45 if dig else 0.75
	_blade.rotation_degrees.x = (sin(_t * 2.2) * 6.0) if dig else 0.0
	# Body shudders slightly under load.
	if not Settings.reduced_motion and _activity in ["drill", "dig", "haul"]:
		_body.position = Vector3(sin(_t * 41.0) * 0.012, absf(sin(_t * 37.0)) * 0.015, cos(_t * 33.0) * 0.01)
	else:
		_body.position = Vector3.ZERO
	# Lights.
	_lidar.rotation.y += delta * (3.0 if _awake else 0.0)
	_eyes.emission_energy_multiplier = (1.6 + 0.3 * sin(_t * 2.0)) if _awake else 0.15
	_lamp.emission_energy_multiplier = 1.4 if _awake else 0.2
	_work_lamps.emission_energy_multiplier = 2.2 if up and _fold < 0.5 else 0.0
	var blink := Settings.reduced_flashes or fmod(_t, 0.8) < 0.4
	_beacon.emission_energy_multiplier = (2.2 if blink else 0.3) if (_awake and _activity not in ["idle", "recharge"]) else 0.0
	if not _awake:
		_status.emission_energy_multiplier = 0.0
	elif _activity == "recharge":
		_status.albedo_color = Color(0.3, 1.0, 0.55)
		_status.emission = Color(0.3, 1.0, 0.55)
		_status.emission_energy_multiplier = 0.8 + 0.6 * sin(_t * 4.0)
	else:
		var working := _activity != "idle"
		var c := Color(1.0, 0.7, 0.2) if working else Color(0.3, 1.0, 0.55)
		_status.albedo_color = c
		_status.emission = c
		_status.emission_energy_multiplier = 1.0
