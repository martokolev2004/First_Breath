class_name MiningUnit
extends Node3D
## MX-3 "Burrow", the mining unit Earth sent with the Halcyon-3. Faces -Z.
## A low tracked carrier with a cutter drum on a boom at the front, a conveyor spine that
## runs over the hull to a hopper at the back, and an orange hull. It was knocked off its
## mounts at landing: one track is thrown, the boom hangs, the cutter drum is cracked and
## lies on the floor, and a tarp covers the burnt drive bay. Chapter 4 repairs it piece by
## piece; `st` says which pieces are fixed (core, motor, track, ram: bool; drum: "cracked",
## "temp" or "cast"). Built from primitives; no collision of its own.

const PAINT := Color(0.86, 0.38, 0.14)

var _drum_node: Node3D
var _boom: Node3D
var _lamps: Array[StandardMaterial3D] = []
var spinning := false
var _t := 0.0


func _init(damaged := true, st := {}) -> void:
	var s := {"core": not damaged, "motor": not damaged, "track": not damaged, "ram": not damaged,
		"drum": "temp" if not damaged else "cracked"}
	for k in st:
		s[k] = st[k]
	_build(s)


func _process(delta: float) -> void:
	_t += delta
	if spinning and _drum_node != null:
		_drum_node.rotation.x -= delta * 6.0
	if spinning and not _lamps.is_empty():
		for l in _lamps:
			l.emission_energy_multiplier = 1.6 + 0.6 * sin(_t * 8.0)


func _build(s: Dictionary) -> void:
	var paint := Mats.solid(PAINT, 0.5, 0.2)
	var dark := Mats.solid(Color(0.14, 0.14, 0.15), 0.7, 0.3)
	var steel := Mats.solid(Color(0.55, 0.56, 0.58), 0.35, 0.7)
	var scorch := Mats.solid(Color(0.12, 0.1, 0.09), 0.95)
	var track_ok := bool(s["track"])
	var damaged := not (bool(s["core"]) and bool(s["motor"]) and track_ok and bool(s["ram"]) and str(s["drum"]) != "cracked")
	var body := Node3D.new()
	add_child(body)
	if not track_ok:
		body.rotation_degrees = Vector3(0, 0, -4.0)  # sits low on the side with the thrown track
	# Tracks.
	for side in [-1.0, 1.0]:
		var tr := Node3D.new()
		tr.position = Vector3(1.15 * side, 0.42, 0)
		body.add_child(tr)
		Build.box(tr, Vector3(0.55, 0.7, 3.6), dark, Vector3.ZERO)
		for k in 5:
			Build.cyl(tr, 0.26, 0.26, 0.58, steel, Vector3(0, -0.08, -1.4 + k * 0.7), Vector3(0, 0, 90), 10)
		if not track_ok and side < 0:
			tr.position += Vector3(-0.35, -0.12, 0.3)
			tr.rotation_degrees = Vector3(0, 6, -14)
	# Hull and engine deck.
	Build.box(body, Vector3(1.9, 0.9, 3.2), paint, Vector3(0, 1.15, 0.1))
	Build.box(body, Vector3(1.95, 0.08, 3.25), dark, Vector3(0, 0.72, 0.1))
	Build.box(body, Vector3(1.5, 0.45, 1.2), Mats.solid(Color(0.3, 0.31, 0.33), 0.6), Vector3(0, 1.8, 0.9))
	for k in 4:
		Build.box(body, Vector3(1.3, 0.04, 0.08), dark, Vector3(0, 2.04, 0.5 + k * 0.25))
	# Conveyor spine and hopper.
	Build.box(body, Vector3(0.55, 0.12, 3.6), steel, Vector3(0, 1.72, -0.3), Vector3(-6, 0, 0))
	for k in 9:
		Build.cyl(body, 0.06, 0.06, 0.5, dark, Vector3(0, 1.8, -1.9 + k * 0.4), Vector3(0, 0, 90), 6)
	Build.box(body, Vector3(1.4, 0.7, 0.9), paint, Vector3(0, 1.75, 1.75))
	Build.box(body, Vector3(1.2, 0.05, 0.7), Mats.solid(Color(0.35, 0.3, 0.26), 1.0), Vector3(0, 2.08, 1.75))
	# Sensor bar and lamps: dead until the control core is in.
	Build.box(body, Vector3(1.2, 0.18, 0.2), dark, Vector3(0, 1.72, -1.4))
	for x in [-0.4, 0.4]:
		if bool(s["core"]):
			var lm := Mats.emissive(Color(1.0, 0.9, 0.6), 1.6)
			_lamps.append(lm)
			Build.box(body, Vector3(0.22, 0.12, 0.05), lm, Vector3(x, 1.72, -1.52))
		else:
			Build.box(body, Vector3(0.22, 0.12, 0.05), Mats.solid(Color(0.3, 0.3, 0.28), 0.3), Vector3(x, 1.72, -1.52))
	if bool(s["core"]):
		Build.box(body, Vector3(0.18, 0.1, 0.03), Mats.emissive(Color(0.3, 1.0, 0.5), 1.4), Vector3(0.96, 1.5, -0.6), Vector3(0, 90, 0))
	Build.label3d(body, "MX-3", Vector3(0.96, 1.2, 0.3), 60, Color(0.12, 0.12, 0.12), 0.008).rotation_degrees = Vector3(0, 90, 0)
	# Boom: hangs to the floor on a broken ram until the ram is replaced.
	_boom = Node3D.new()
	_boom.position = Vector3(0, 1.3, -1.5)
	_boom.rotation_degrees = Vector3(-10 if bool(s["ram"]) else 28, 0, 0)
	body.add_child(_boom)
	Build.box(_boom, Vector3(0.6, 0.45, 1.8), paint, Vector3(0, 0, -0.9))
	Build.segment(_boom, Vector3(0, -0.3, -0.1), Vector3(0, -0.15, -1.1), 0.07,
		Mats.solid(Color(0.25, 0.5, 0.8), 0.4, 0.5) if bool(s["ram"]) else steel)
	match str(s["drum"]):
		"temp":
			_drum_node = _drum(_boom, Vector3(0, 0, -1.9), Mats.solid(Color(0.62, 0.64, 0.66), 0.5, 0.5), steel)
		"cast":
			_drum_node = _drum(_boom, Vector3(0, 0, -1.9), Mats.solid(Color(0.13, 0.17, 0.15), 0.35, 0.8),
				Mats.solid(Color(0.3, 0.55, 0.42), 0.25, 0.8))
		_:
			# Cracked cutter drum lying on the floor in front, teeth missing.
			var d := Node3D.new()
			d.position = Vector3(0.7, 0.45, -3.7)
			d.rotation_degrees = Vector3(0, 30, 12)
			add_child(d)
			_drum(d, Vector3.ZERO, dark, steel)
			Build.box(d, Vector3(0.05, 0.9, 0.95), scorch, Vector3(0.15, 0, 0), Vector3(0, 0, 20))
	if not bool(s["motor"]):
		# Tarp over the drive bay, tied down, with scorch marks spreading from under it.
		var tarp := Mats.solid(Color(0.22, 0.32, 0.45), 0.95)
		Build.box(body, Vector3(2.1, 0.06, 1.6), tarp, Vector3(0, 2.1, 0.7), Vector3(4, 0, 0))
		for side in [-1.0, 1.0]:
			Build.box(body, Vector3(0.05, 0.9, 1.5), tarp, Vector3(1.05 * side, 1.68, 0.7), Vector3(0, 0, 8.0 * side))
		Build.box(body, Vector3(1.2, 0.02, 0.9), scorch, Vector3(0.3, 0.75, -0.2))
	else:
		# New motor housing, clean paint on the drive bay.
		Build.box(body, Vector3(0.9, 0.3, 0.7), Mats.solid(Color(0.85, 0.86, 0.84), 0.4, 0.3), Vector3(0, 2.18, 0.75))
	if damaged:
		# Loose parts and a toolbox left beside it.
		Build.box(self, Vector3(0.5, 0.3, 0.3), Mats.solid(Color(0.75, 0.18, 0.14), 0.5), Vector3(-1.9, 0.15, -1.6))
		Build.cyl(self, 0.18, 0.18, 0.12, steel, Vector3(-1.7, 0.06, -2.4), Vector3.ZERO, 12)
		Build.cyl(self, 0.05, 0.05, 1.1, dark, Vector3(-2.1, 0.05, -0.5), Vector3(90, 30, 0), 6)


func _drum(parent: Node3D, at: Vector3, body_mat: Material, teeth: Material) -> Node3D:
	var holder := Node3D.new()
	holder.position = at
	parent.add_child(holder)
	Build.cyl(holder, 0.45, 0.45, 1.3, body_mat, Vector3.ZERO, Vector3(0, 0, 90), 14)
	for k in 10:
		var a := TAU * k / 10.0
		for side in [-0.4, 0.0, 0.4]:
			Build.box(holder, Vector3(0.08, 0.16, 0.1), teeth, Vector3(side + 0.1 * sin(a * 2.0), cos(a) * 0.5, sin(a) * 0.5), Vector3(rad_to_deg(a), 0, 0))
	return holder
