class_name HeavyRobot
extends Node3D
## KT-0417-B, the heavy industrial unit: wide treads, a cab, a folding drill arm with a
## telescoping bit, four stabilizer legs and a work lamp. Faces -Z (drill arm side).
## set_activity() drives the visible state: idle, travel, stabilize, drill, sample,
## cool, dig, haul, lay, recharge. Built from primitives; no collision of its own.

const PAINT := Color(0.8, 0.62, 0.26)

var _bit_holder: Node3D
var _bit: Node3D
var _head: MeshInstance3D
var _legs: Array[Node3D] = []
var _lamp: StandardMaterial3D
var _beacon: StandardMaterial3D
var _dust: CPUParticles3D
var _spray: CPUParticles3D
var _bucket: Node3D
var _activity := "idle"
var _t := 0.0
var _leg := 0.0
var _drill := 0.0
var _has_head := true
var _awake := true


func _ready() -> void:
	var paint := Mats.solid(PAINT, 0.55, 0.2)
	var dark := Mats.solid(Color(0.16, 0.16, 0.16), 0.85)
	var steel := Mats.solid(Color(0.55, 0.55, 0.56), 0.4, 0.6)
	var stripe := Mats.solid(Color(0.1, 0.1, 0.1), 0.8)
	for s in [-1.0, 1.0]:
		Build.box(self, Vector3(0.75, 0.95, 3.3), dark, Vector3(1.15 * s, 0.48, 0))
		for z in [-1.3, 0.0, 1.3]:
			Build.cyl(self, 0.38, 0.38, 0.78, steel, Vector3(1.15 * s, 0.45, z), Vector3(0, 0, 90), 12)
	Build.box(self, Vector3(1.9, 1.1, 2.8), paint, Vector3(0, 1.45, 0.1))
	Build.box(self, Vector3(1.5, 0.9, 1.1), paint, Vector3(0, 2.45, 0.6))
	Build.box(self, Vector3(1.3, 0.5, 0.06), Mats.solid(Color(0.08, 0.1, 0.12), 0.1, 0.4), Vector3(0, 2.55, 0.04))
	for i in 5:
		Build.box(self, Vector3(0.25, 0.12, 0.05), stripe, Vector3(-0.6 + i * 0.3, 1.2, -1.32), Vector3(0, 0, 40))
	# Stabilizer legs at the four corners (lowered while working).
	for c in [Vector2(-1.25, -1.5), Vector2(1.25, -1.5), Vector2(-1.25, 1.5), Vector2(1.25, 1.5)]:
		var leg := Node3D.new()
		leg.position = Vector3(c.x * 1.18, 1.0, c.y)
		add_child(leg)
		Build.box(leg, Vector3(0.18, 0.7, 0.18), steel, Vector3(0, -0.35, 0))
		Build.box(leg, Vector3(0.45, 0.08, 0.45), dark, Vector3(0, -0.72, 0))
		_legs.append(leg)
	# Drill arm: fixed upper boom, telescoping bit holder.
	Build.segment(self, Vector3(0, 2.0, -1.2), Vector3(0, 2.9, -2.1), 0.18, paint)
	Build.box(self, Vector3(0.3, 0.3, 0.3), steel, Vector3(0, 2.9, -2.1))
	_bit_holder = Node3D.new()
	_bit_holder.position = Vector3(0, 2.9, -2.2)
	add_child(_bit_holder)
	Build.box(_bit_holder, Vector3(0.22, 1.6, 0.22), steel, Vector3(0, -0.8, 0))
	_bit = Node3D.new()
	_bit.position = Vector3(0, -1.6, 0)
	_bit_holder.add_child(_bit)
	Build.cyl(_bit, 0.12, 0.12, 0.5, dark, Vector3(0, -0.25, 0), Vector3.ZERO, 8)
	_head = Build.cyl(_bit, 0.02, 0.3, 0.75, Mats.solid(Color(0.62, 0.62, 0.66), 0.3, 0.8), Vector3(0, -0.85, 0), Vector3(180, 0, 0), 10)
	for k in 3:
		Build.box(_bit, Vector3(0.05, 0.6, 0.12), steel, Vector3(0, -0.8, 0), Vector3(0, k * 60.0, 12))
	# Small dozer blade at the front for digging and hauling.
	_bucket = Node3D.new()
	_bucket.position = Vector3(0, 0.55, 1.95)
	add_child(_bucket)
	Build.box(_bucket, Vector3(2.6, 0.7, 0.12), steel, Vector3(0, 0, 0.1), Vector3(-12, 0, 0))
	Build.box(_bucket, Vector3(0.12, 0.12, 0.6), dark, Vector3(-0.9, 0.15, -0.25))
	Build.box(_bucket, Vector3(0.12, 0.12, 0.6), dark, Vector3(0.9, 0.15, -0.25))
	# Lamps.
	_lamp = Mats.emissive(Color(1.0, 0.65, 0.15), 0.5)
	Build.sphere(self, 0.1, _lamp, Vector3(0.55, 3.0, 0.6), Vector3.ONE, 8)
	_beacon = Mats.emissive(Color(1.0, 0.85, 0.3), 0.0)
	Build.box(self, Vector3(0.5, 0.06, 0.25), _beacon, Vector3(0, 2.95, 0.9))
	for side in [-0.96, 0.96]:
		var lbl := Build.label3d(self, Mission.HEAVY_SERIAL, Vector3(side, 1.5, 0.1), 60, Color(0.12, 0.1, 0.08), 0.006)
		lbl.rotation_degrees = Vector3(0, 90 if side > 0 else -90, 0)
		lbl.outline_size = 0
	var back := Build.label3d(self, Mission.HEAVY_SERIAL, Vector3(0, 1.5, 1.52), 50, Color(0.12, 0.1, 0.08), 0.006)
	back.outline_size = 0
	# Dust at the drill bit and at the blade.
	_dust = Build.dust_particles(60 if not Settings.reduced_motion else 24, Vector3(0.6, 0.2, 0.6), Color(0.75, 0.6, 0.45, 0.7), 1.8, 0.35)
	_dust.position = Vector3(0, 0.1, -2.2)
	_dust.direction = Vector3(0, 1, 0)
	_dust.spread = 60.0
	_dust.emitting = false
	add_child(_dust)
	_spray = Build.dust_particles(40 if not Settings.reduced_motion else 16, Vector3(1.2, 0.2, 0.3), Color(0.7, 0.55, 0.42, 0.6), 1.2, 0.3)
	_spray.position = Vector3(0, 0.3, 2.4)
	_spray.emitting = false
	add_child(_spray)
	set_activity(_activity)


func set_awake(on: bool) -> void:
	_awake = on
	if _lamp != null:
		_lamp.emission_energy_multiplier = 1.4 if on else 0.3


func set_drill_head(on: bool) -> void:
	_has_head = on
	if _head != null:
		_head.visible = on


func set_activity(a: String) -> void:
	_activity = a
	if _dust == null:
		return
	var drilling := a == "drill"
	_dust.emitting = drilling
	_spray.emitting = a in ["dig", "haul"]


func _process(delta: float) -> void:
	_t += delta
	var legs_down := _activity in ["stabilize", "drill", "sample", "cool"]
	_leg = move_toward(_leg, 1.0 if legs_down else 0.0, delta * 1.2)
	for l in _legs:
		l.position.y = 1.0 - _leg * 0.45
	var drill_target := 0.0
	match _activity:
		"drill":
			drill_target = 1.0
		"sample", "stabilize":
			drill_target = 0.25
	_drill = move_toward(_drill, drill_target, delta * 0.5)
	_bit_holder.position.y = 2.9 - _drill * 2.6
	if _activity == "drill":
		_bit.rotation.y += delta * 14.0
	elif _activity == "cool":
		_bit.rotation.y += delta * 2.0
	_bucket.rotation_degrees.x = -18.0 + (sin(_t * 2.5) * 8.0 if _activity in ["dig", "haul"] else 0.0)
	var blink := Settings.reduced_flashes or fmod(_t, 1.0) < 0.5
	_beacon.emission_energy_multiplier = (1.8 if blink else 0.3) if (_awake and _activity != "idle") else 0.0
	if _activity in ["dig", "haul", "lay", "drill"] and not Settings.reduced_motion:
		position.y += 0.0  # body vibration is in the dust; keep the hull steady for readability
