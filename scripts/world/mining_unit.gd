class_name MiningUnit
extends Node3D
## MX-3 "Burrow", the mining unit the Meridian sent with the Halcyon-3. Faces -Z.
## A low continuous miner: two crawler tracks with real shoes, sprockets and rollers; a wide
## gathering apron at the front with two spinning gathering stars; a cutter boom on twin
## hydraulic rams carrying a broad transverse cutter drum with spiral picks; a chain conveyor
## through the middle of the body that rises at the back into a swivel tail conveyor; a sensor
## mast (it is remote-driven), a dust scrubber on the right, an electrics cabinet and a cable
## reel at the back. It was knocked off its mounts at landing: one track is thrown, the boom
## hangs on a snapped ram, the cutter drum is cracked and lies on the floor, a tarp covers the
## burnt drive bay and the control cabinet stands open and empty. Chapter 4 repairs it piece by
## piece; `st` says which pieces are fixed (core, motor, track, ram: bool; drum: "cracked",
## "temp" or "cast"). Built from primitives; no collision of its own.

const PAINT := Color(0.88, 0.4, 0.13)
const W := 1.25  # half width of the body over the tracks

var spinning := false
var _drum_node: Node3D
var _boom: Node3D
var _stars: Array[Node3D] = []
var _flights: Array[Node3D] = []
var _beacon: Node3D
var _lamps: Array[StandardMaterial3D] = []
var _beacon_mat: StandardMaterial3D
var _t := 0.0


func _init(damaged := true, st := {}) -> void:
	var s := {"core": not damaged, "motor": not damaged, "track": not damaged, "ram": not damaged,
		"drum": "temp" if not damaged else "cracked"}
	for k in st:
		s[k] = st[k]
	_build(s)
	Build.merge_static(self)


func _process(delta: float) -> void:
	_t += delta
	if spinning:
		if _drum_node != null:
			_drum_node.rotation.x -= delta * 7.0
		for st in _stars:
			st.rotation.y += delta * 5.0 * (1.0 if st.position.x < 0.0 else -1.0)
		for k in _flights.size():
			var f := _flights[k]
			f.position.z = fposmod(f.get_meta("z0") - _t * 1.6, 3.2) - 1.7
		for l in _lamps:
			l.emission_energy_multiplier = 1.8 + 0.5 * sin(_t * 9.0)
	if _beacon != null:
		_beacon.rotation.y += delta * (6.0 if spinning else 2.0)


func _build(s: Dictionary) -> void:
	var paint := Mats.solid(PAINT, 0.5, 0.2)
	var paint_dk := Mats.solid(PAINT.darkened(0.25), 0.55, 0.2)
	var dark := Mats.solid(Color(0.13, 0.13, 0.14), 0.75, 0.3)
	var rubber := Mats.solid(Color(0.08, 0.08, 0.08), 0.95)
	var steel := Mats.solid(Color(0.56, 0.57, 0.6), 0.3, 0.8)
	var chrome := Mats.solid(Color(0.82, 0.84, 0.86), 0.15, 0.95)
	var grey := Mats.solid(Color(0.32, 0.33, 0.35), 0.55, 0.4)
	var yellow := Mats.solid(Color(0.96, 0.78, 0.12), 0.6)
	var hose := Mats.solid(Color(0.1, 0.1, 0.1), 0.6)
	var scorch := Mats.solid(Color(0.11, 0.09, 0.08), 0.95)
	var track_ok := bool(s["track"])
	var core := bool(s["core"])
	var damaged := not (core and bool(s["motor"]) and track_ok and bool(s["ram"]) and str(s["drum"]) != "cracked")
	var body := Node3D.new()
	add_child(body)
	if not track_ok:
		body.rotation_degrees = Vector3(0, 0, -4.0)  # sits low on the side with the thrown track

	# ---------------------------------------------------------------- crawler tracks
	for side: float in [-1.0, 1.0]:
		var tr := Node3D.new()
		tr.position = Vector3((W - 0.05) * side, 0.0, 0.25)
		body.add_child(tr)
		_track(tr, dark, rubber, steel, paint_dk, yellow)
		if not track_ok and side < 0.0:
			tr.position += Vector3(-0.4, 0.05, 0.3)
			tr.rotation_degrees = Vector3(0, 7, -16)
			# A run of loose shoes left on the floor where the track came off.
			for k in 6:
				Build.box(self, Vector3(0.6, 0.06, 0.3), rubber, Vector3(-2.0 - 0.05 * k, 0.03, -1.2 + k * 0.34), Vector3(0, 8.0 * k, 0))

	# ---------------------------------------------------------------- main frame and body
	# Low armoured body between the tracks, bevelled front, darker skirt.
	Build.box(body, Vector3(1.75, 0.5, 4.0), grey, Vector3(0, 0.55, 0.25))
	Build.box(body, Vector3(2.5, 0.62, 3.3), paint, Vector3(0, 1.08, 0.6))
	Build.box(body, Vector3(2.5, 0.5, 0.75), paint, Vector3(0, 1.0, -1.25), Vector3(-28, 0, 0))
	Build.box(body, Vector3(2.56, 0.07, 3.36), dark, Vector3(0, 0.78, 0.6))
	# Side access doors with hinges, louvres and the MX-3 lettering.
	for side: float in [-1.0, 1.0]:
		var x := 1.26 * side
		for k in 3:
			var z := -0.3 + k * 0.95
			Build.box(body, Vector3(0.03, 0.42, 0.8), paint_dk, Vector3(x, 1.1, z))
			Build.box(body, Vector3(0.04, 0.06, 0.06), steel, Vector3(x + 0.01 * side, 1.25, z - 0.36))
			Build.box(body, Vector3(0.04, 0.06, 0.06), steel, Vector3(x + 0.01 * side, 0.95, z - 0.36))
			Build.box(body, Vector3(0.05, 0.04, 0.14), chrome, Vector3(x + 0.02 * side, 1.1, z + 0.3))
		for k in 5:
			Build.box(body, Vector3(0.035, 0.03, 0.55), dark, Vector3(x + 0.01 * side, 1.28 - k * 0.07, 2.0))
		var lbl := Build.label3d(body, "MX-3", Vector3(x + 0.03 * side, 1.12, 0.65), 70, Color(0.1, 0.1, 0.1), 0.008)
		lbl.outline_size = 0
		lbl.rotation_degrees = Vector3(0, 90.0 * side, 0)
		var sub := Build.label3d(body, "BURROW", Vector3(x + 0.03 * side, 0.93, 0.65), 34, Color(0.15, 0.15, 0.15), 0.008)
		sub.outline_size = 0
		sub.rotation_degrees = Vector3(0, 90.0 * side, 0)
		# Handrail and step along the track guard.
		Build.segment(body, Vector3(1.2 * side, 1.4, -0.6), Vector3(1.2 * side, 1.62, -0.55), 0.025, yellow)
		Build.segment(body, Vector3(1.2 * side, 1.62, -0.55), Vector3(1.2 * side, 1.62, 1.6), 0.025, yellow)
		Build.segment(body, Vector3(1.2 * side, 1.62, 1.6), Vector3(1.2 * side, 1.4, 1.65), 0.025, yellow)
	# Hazard chevrons on the rear corners.
	for k in 4:
		Build.box(body, Vector3(0.18, 0.55, 0.03), yellow if k % 2 == 0 else dark, Vector3(-1.05 + k * 0.18, 1.08, 2.28), Vector3(0, 0, 30))
		Build.box(body, Vector3(0.18, 0.55, 0.03), yellow if k % 2 == 0 else dark, Vector3(0.51 + k * 0.18, 1.08, 2.28), Vector3(0, 0, -30))

	# ---------------------------------------------------------------- chain conveyor
	# An open trough down the middle of the deck, chain flights running back to the tail.
	Build.box(body, Vector3(0.78, 0.08, 3.6), dark, Vector3(0, 1.38, 0.35))
	for side: float in [-1.0, 1.0]:
		Build.box(body, Vector3(0.06, 0.16, 3.6), steel, Vector3(0.4 * side, 1.44, 0.35))
	for k in 8:
		var f := Node3D.new()
		f.set_meta("z0", k * 0.4)
		f.position = Vector3(0, 1.44, -1.3 + k * 0.4)
		body.add_child(f)
		Build.box(f, Vector3(0.72, 0.05, 0.06), steel, Vector3.ZERO)
		_flights.append(f)
	# Tail conveyor rising off the back on a swivel.
	var tail := Node3D.new()
	tail.position = Vector3(0, 1.42, 2.15)
	tail.rotation_degrees = Vector3(18, 0, 0)
	body.add_child(tail)
	Build.cyl(body, 0.35, 0.4, 0.18, grey, Vector3(0, 1.38, 2.15), Vector3.ZERO, 16)
	Build.box(tail, Vector3(0.7, 0.08, 1.7), dark, Vector3(0, 0, 0.85))
	for side: float in [-1.0, 1.0]:
		Build.box(tail, Vector3(0.06, 0.22, 1.7), paint, Vector3(0.38 * side, 0.06, 0.85))
	Build.cyl(tail, 0.13, 0.13, 0.72, steel, Vector3(0, 0, 1.72), Vector3(0, 0, 90), 10)
	Build.segment(body, Vector3(0, 0.9, 2.3), tail.position + Vector3(0, -0.1, 0.9).rotated(Vector3.RIGHT, deg_to_rad(18.0)), 0.05, steel)
	# Ore heaped in the trough once it has worked.
	if spinning or not damaged:
		for k in 5:
			Build.sphere(body, 0.11, Mats.solid(Color(0.42, 0.28, 0.2), 1.0), Vector3(-0.2 + 0.1 * (k % 3), 1.5, -0.6 + k * 0.5), Vector3(1.2, 0.7, 1.0), 6)

	# ---------------------------------------------------------------- gathering apron
	var apron := Node3D.new()
	apron.position = Vector3(0, 0.22, -2.1)
	body.add_child(apron)
	Build.box(apron, Vector3(2.7, 0.12, 1.3), steel, Vector3(0, 0, 0), Vector3(-6, 0, 0))
	Build.box(apron, Vector3(2.75, 0.06, 0.12), yellow, Vector3(0, -0.05, -0.68))
	for side: float in [-1.0, 1.0]:
		Build.box(apron, Vector3(0.08, 0.3, 1.3), paint_dk, Vector3(1.36 * side, 0.12, 0), Vector3(-6, 0, 0))
		var star := Node3D.new()
		star.position = Vector3(0.62 * side, 0.12, -0.1)
		apron.add_child(star)
		Build.cyl(star, 0.18, 0.2, 0.14, grey, Vector3.ZERO, Vector3.ZERO, 12)
		for k in 4:
			var arm := Build.box(star, Vector3(0.62, 0.08, 0.12), steel, Vector3.ZERO, Vector3(0, 45.0 * k, 0))
			arm.position = Vector3(0.25, 0.0, 0.0).rotated(Vector3.UP, deg_to_rad(45.0 * k))
		_stars.append(star)
	# Apron rams.
	for side: float in [-1.0, 1.0]:
		Build.segment(body, Vector3(0.95 * side, 0.7, -1.2), Vector3(0.95 * side, 0.33, -1.9), 0.06, grey)
		Build.segment(body, Vector3(0.95 * side, 0.48, -1.62), Vector3(0.95 * side, 0.33, -1.9), 0.035, chrome)

	# ---------------------------------------------------------------- cutter boom
	_boom = Node3D.new()
	_boom.position = Vector3(0, 1.45, -1.0)
	_boom.rotation_degrees = Vector3(-8 if bool(s["ram"]) else 26, 0, 0)
	body.add_child(_boom)
	for side: float in [-1.0, 1.0]:
		Build.box(_boom, Vector3(0.34, 0.5, 2.2), paint, Vector3(0.48 * side, 0, -1.0))
		Build.box(_boom, Vector3(0.36, 0.08, 2.2), dark, Vector3(0.48 * side, -0.27, -1.0))
		# Hazard stripes along the arms.
		for k in 4:
			Build.box(_boom, Vector3(0.37, 0.12, 0.2), yellow if k % 2 == 0 else dark, Vector3(0.48 * side, 0.15, -1.7 + k * 0.2))
		Build.cyl(_boom, 0.17, 0.17, 0.4, steel, Vector3(0.48 * side, 0, 0), Vector3(0, 0, 90), 12)
	Build.box(_boom, Vector3(0.62, 0.3, 0.6), grey, Vector3(0, 0.05, -0.35))
	# Gearbox at the drum end, water spray bar over the drum.
	Build.box(_boom, Vector3(0.5, 0.62, 0.5), grey, Vector3(0, -0.05, -2.15))
	Build.box(_boom, Vector3(2.3, 0.06, 0.08), steel, Vector3(0, 0.5, -2.35))
	for k in 6:
		Build.cyl(_boom, 0.03, 0.04, 0.08, chrome, Vector3(-1.0 + k * 0.4, 0.45, -2.4), Vector3(0, 0, 180), 6)
	# Hydraulic hoses down the boom.
	for side: float in [-1.0, 1.0]:
		Build.segment(_boom, Vector3(0.25 * side, 0.27, 0.1), Vector3(0.25 * side, 0.3, -1.9), 0.03, hose)
	# Lifting rams from the deck to the boom.
	for side: float in [-1.0, 1.0]:
		var base := Vector3(0.75 * side, 1.25, -0.2)
		var tip_local := Vector3(0.75 * side, -0.15, -1.3)
		var tip := _boom.position + tip_local.rotated(Vector3.RIGHT, _boom.rotation.x)
		if bool(s["ram"]):
			var mid := base.lerp(tip, 0.55)
			Build.segment(body, base, mid, 0.09, Mats.solid(Color(0.25, 0.48, 0.78), 0.4, 0.5))
			Build.segment(body, mid, tip, 0.05, chrome)
		elif side < 0.0:
			# The snapped ram: the barrel stub on the deck, the rod hanging from the boom.
			Build.segment(body, base, base.lerp(tip, 0.35), 0.09, grey)
			Build.segment(body, tip, tip + Vector3(0.1, -0.5, 0.15), 0.05, chrome)
			Build.cyl(self, 0.22, 0.25, 0.02, Mats.solid(Color(0.15, 0.12, 0.05), 0.2, 0.6), Vector3(-0.6, 0.012, -1.4), Vector3.ZERO, 12)
		else:
			var mid2 := base.lerp(tip, 0.55)
			Build.segment(body, base, mid2, 0.09, grey)
			Build.segment(body, mid2, tip, 0.05, chrome)
	match str(s["drum"]):
		"temp":
			_drum_node = _drum(_boom, Vector3(0, -0.05, -2.45), Mats.solid(Color(0.62, 0.64, 0.66), 0.5, 0.5), steel, 14)
		"cast":
			_drum_node = _drum(_boom, Vector3(0, -0.05, -2.45), Mats.solid(Color(0.13, 0.17, 0.15), 0.35, 0.8),
				Mats.solid(Color(0.36, 0.62, 0.48), 0.25, 0.85), 22)
		_:
			# Cracked cutter drum lying on the floor in front, picks missing, a split down it.
			var d := Node3D.new()
			d.position = Vector3(0.9, 0.5, -4.2)
			d.rotation_degrees = Vector3(0, 30, 10)
			add_child(d)
			_drum(d, Vector3.ZERO, dark, steel, 7)
			Build.box(d, Vector3(0.06, 1.0, 1.02), scorch, Vector3(0.2, 0, 0), Vector3(0, 0, 20))
			for k in 4:
				Build.box(self, Vector3(0.08, 0.05, 0.16), steel, Vector3(0.2 + k * 0.35, 0.03, -3.4 - 0.2 * k), Vector3(0, 40.0 * k, 0))

	# ---------------------------------------------------------------- top deck
	# Drive bay (motor) behind the boom pivot.
	if not bool(s["motor"]):
		# Tarp over the burnt drive bay, tied down, scorch marks spreading out from under it.
		var tarp := Mats.solid(Color(0.22, 0.32, 0.45), 0.95)
		Build.box(body, Vector3(2.0, 0.06, 1.3), tarp, Vector3(0, 1.82, 1.05), Vector3(5, 0, 0))
		for side: float in [-1.0, 1.0]:
			Build.box(body, Vector3(0.05, 0.5, 1.2), tarp, Vector3(1.0 * side, 1.6, 1.05), Vector3(0, 0, 10.0 * side))
			Build.segment(body, Vector3(1.02 * side, 1.84, 0.6), Vector3(1.25 * side, 0.9, 0.55), 0.015, yellow)
			Build.segment(body, Vector3(1.02 * side, 1.84, 1.5), Vector3(1.25 * side, 0.9, 1.55), 0.015, yellow)
		Build.box(body, Vector3(1.3, 0.02, 1.0), scorch, Vector3(0.3, 1.4, 0.2))
		Build.box(body, Vector3(0.6, 0.02, 0.5), scorch, Vector3(-0.6, 1.4, 1.9))
	else:
		# New motor: a clean white housing with cooling fins and a fan grille.
		var mh := Mats.solid(Color(0.88, 0.89, 0.87), 0.4, 0.3)
		Build.box(body, Vector3(1.5, 0.42, 1.1), mh, Vector3(0, 1.62, 1.05))
		for k in 7:
			Build.box(body, Vector3(1.52, 0.04, 0.05), grey, Vector3(0, 1.72, 0.6 + k * 0.15))
		Build.cyl(body, 0.28, 0.28, 0.05, dark, Vector3(0.45, 1.85, 1.05), Vector3.ZERO, 16)
		Build.cyl(body, 0.06, 0.06, 0.06, steel, Vector3(0.45, 1.87, 1.05), Vector3.ZERO, 8)
		Build.segment(body, Vector3(-0.75, 1.5, 0.7), Vector3(-1.1, 1.2, 0.2), 0.04, hose)
	# Dust scrubber: a drum along the right side with its duct to the cutter.
	Build.cyl(body, 0.24, 0.24, 1.5, grey, Vector3(1.0, 1.62, -0.15), Vector3(90, 0, 0), 14)
	Build.cyl(body, 0.26, 0.26, 0.06, dark, Vector3(1.0, 1.62, 0.6), Vector3(90, 0, 0), 14)
	Build.segment(body, Vector3(1.0, 1.62, -0.9), Vector3(0.95, 1.55, -1.35), 0.12, dark)
	# Control cabinet at the rear left: open and empty until the core goes in.
	var cab := Vector3(-0.85, 1.6, 1.95)
	Build.box(body, Vector3(0.7, 0.45, 0.5), grey, cab)
	if core:
		Build.box(body, Vector3(0.66, 0.4, 0.04), paint_dk, cab + Vector3(0, 0, 0.26))
		Build.box(body, Vector3(0.12, 0.06, 0.02), Mats.emissive(Color(0.3, 1.0, 0.5), 1.6), cab + Vector3(0.2, 0.12, 0.29))
		Build.box(body, Vector3(0.12, 0.06, 0.02), Mats.emissive(Color(0.3, 0.8, 1.0), 1.2), cab + Vector3(0.0, 0.12, 0.29))
	else:
		Build.box(body, Vector3(0.6, 0.36, 0.02), dark, cab + Vector3(0, 0, 0.255))
		var door := Build.box(body, Vector3(0.66, 0.4, 0.04), paint_dk, cab + Vector3(-0.55, 0, 0.45))
		door.rotation_degrees = Vector3(0, 70, 0)
		Build.segment(body, cab + Vector3(0.1, 0.0, 0.26), cab + Vector3(0.25, -0.35, 0.5), 0.012, Mats.solid(Color(0.85, 0.2, 0.15), 0.6))
		Build.segment(body, cab + Vector3(-0.1, 0.0, 0.26), cab + Vector3(-0.05, -0.4, 0.45), 0.012, Mats.solid(Color(0.2, 0.4, 0.85), 0.6))
	# Cable reel at the back with the trailing power cable.
	Build.cyl(body, 0.42, 0.42, 0.42, dark, Vector3(0.75, 1.62, 2.05), Vector3(0, 0, 90), 18)
	Build.cyl(body, 0.46, 0.46, 0.05, paint, Vector3(0.97, 1.62, 2.05), Vector3(0, 0, 90), 18)
	Build.cyl(body, 0.46, 0.46, 0.05, paint, Vector3(0.53, 1.62, 2.05), Vector3(0, 0, 90), 18)
	Build.segment(body, Vector3(0.75, 1.3, 2.3), Vector3(0.8, 0.05, 2.9), 0.045, hose)

	# ---------------------------------------------------------------- sensor mast, lamps
	Build.cyl(body, 0.05, 0.06, 0.7, steel, Vector3(-0.7, 1.75, -0.6), Vector3.ZERO, 8)
	var head := Vector3(-0.7, 2.15, -0.6)
	Build.box(body, Vector3(0.42, 0.2, 0.26), dark, head)
	var lens := Mats.emissive(Color(0.35, 0.85, 1.0), 1.4) if core else Mats.solid(Color(0.15, 0.17, 0.2), 0.2, 0.6)
	Build.cyl(body, 0.06, 0.06, 0.04, lens, head + Vector3(-0.1, 0, -0.14), Vector3(90, 0, 0), 10)
	Build.cyl(body, 0.06, 0.06, 0.04, lens, head + Vector3(0.1, 0, -0.14), Vector3(90, 0, 0), 10)
	Build.sphere(body, 0.1, grey, head + Vector3(0, 0.16, 0), Vector3(1, 0.7, 1), 10)
	Build.segment(body, head + Vector3(0.18, 0.1, 0.05), head + Vector3(0.22, 0.65, 0.1), 0.012, dark)
	# Amber beacon: turns when powered.
	var bmat := Mats.emissive(Color(1.0, 0.62, 0.1), 2.2 if core else 0.0)
	if not core:
		bmat.albedo_color = Color(0.45, 0.3, 0.12)
	_beacon_mat = bmat
	Build.cyl(body, 0.09, 0.1, 0.06, dark, Vector3(0.0, 1.73, 1.95), Vector3.ZERO, 10)
	if core:
		_beacon = Node3D.new()
		_beacon.position = Vector3(0.0, 1.85, 1.95)
		body.add_child(_beacon)
		Build.cyl(_beacon, 0.08, 0.09, 0.18, bmat, Vector3.ZERO, Vector3.ZERO, 10)
		Build.box(_beacon, Vector3(0.2, 0.06, 0.02), Mats.emissive(Color(1.0, 0.85, 0.4), 3.0), Vector3(0, 0, 0.09))
	else:
		Build.cyl(body, 0.08, 0.09, 0.18, bmat, Vector3(0.0, 1.85, 1.95), Vector3.ZERO, 10)
	# Head lamps on the front corners and on the boom pivot.
	for p: Vector3 in [Vector3(-1.05, 1.32, -1.5), Vector3(1.05, 1.32, -1.5), Vector3(-0.32, 1.72, -1.05), Vector3(0.32, 1.72, -1.05)]:
		Build.box(body, Vector3(0.2, 0.14, 0.08), dark, p)
		if core:
			var lm := Mats.emissive(Color(1.0, 0.92, 0.7), 1.8)
			_lamps.append(lm)
			Build.box(body, Vector3(0.16, 0.1, 0.02), lm, p + Vector3(0, 0, -0.045))
		else:
			Build.box(body, Vector3(0.16, 0.1, 0.02), Mats.solid(Color(0.3, 0.3, 0.28), 0.3), p + Vector3(0, 0, -0.045))
	# Red tail lights.
	for x: float in [-1.15, 1.15]:
		Build.box(body, Vector3(0.12, 0.08, 0.02), Mats.emissive(Color(1.0, 0.15, 0.1), 1.2 if core else 0.0), Vector3(x, 1.3, 2.28))

	if damaged:
		# Loose parts and a toolbox left beside it.
		Build.box(self, Vector3(0.5, 0.3, 0.3), Mats.solid(Color(0.75, 0.18, 0.14), 0.5), Vector3(-2.2, 0.15, -2.0))
		Build.box(self, Vector3(0.46, 0.04, 0.26), dark, Vector3(-2.2, 0.31, -2.0))
		Build.cyl(self, 0.18, 0.18, 0.12, steel, Vector3(-2.0, 0.06, -2.8), Vector3.ZERO, 12)
		Build.cyl(self, 0.05, 0.05, 1.1, dark, Vector3(-2.4, 0.05, -0.6), Vector3(90, 30, 0), 6)


## A crawler track centred on `tr`: frame, sprocket at the back, idler at the front, road
## wheels, top rollers, and a belt of shoes running round it all. Long axis along Z.
func _track(tr: Node3D, dark: Material, rubber: Material, steel: Material, guard: Material, yellow: Material) -> void:
	var half := 2.0
	var r := 0.36
	var y := r
	Build.box(tr, Vector3(0.36, 0.34, half * 2.0 - 0.4), dark, Vector3(0, y, 0))
	# Sprocket (back) and idler (front).
	for z: float in [half - r, -half + r]:
		Build.cyl(tr, r - 0.06, r - 0.06, 0.5, steel, Vector3(0, y, z), Vector3(0, 0, 90), 14)
		Build.cyl(tr, 0.12, 0.12, 0.54, dark, Vector3(0, y, z), Vector3(0, 0, 90), 10)
	for k in 5:
		Build.cyl(tr, 0.13, 0.13, 0.46, steel, Vector3(0, 0.15, -1.2 + k * 0.6), Vector3(0, 0, 90), 10)
	for k in 2:
		Build.cyl(tr, 0.08, 0.08, 0.3, steel, Vector3(0, 0.66, -0.6 + k * 1.2), Vector3(0, 0, 90), 8)
	# Shoes: straight runs on the ground and over the top, half rings round each end.
	var flat := int((half - r) * 2.0 / 0.26)
	for k in flat + 1:
		var z := -(half - r) + k * 0.26
		Build.box(tr, Vector3(0.6, 0.07, 0.22), rubber, Vector3(0, 0.035, z))
		Build.box(tr, Vector3(0.6, 0.07, 0.22), rubber, Vector3(0, 2.0 * r - 0.035, z))
		Build.box(tr, Vector3(0.62, 0.025, 0.04), steel, Vector3(0, 0.075, z))
	for end: float in [-1.0, 1.0]:
		for k in range(1, 6):
			var a := PI * k / 6.0
			var p := Vector3(0, y - cos(a) * (r - 0.035), end * ((half - r) + sin(a) * (r - 0.035)))
			Build.box(tr, Vector3(0.6, 0.07, 0.22), rubber, p, Vector3(rad_to_deg(a) * -end, 0, 0))
	# Track guard: a painted fender over the top run with a yellow edge.
	Build.box(tr, Vector3(0.66, 0.05, half * 2.0 - 0.3), guard, Vector3(0, 2.0 * r + 0.08, 0))
	Build.box(tr, Vector3(0.67, 0.03, 0.12), yellow, Vector3(0, 2.0 * r + 0.1, -half + 0.2))


## Transverse cutter drum: a barrel with end rings and picks set in two spirals.
func _drum(parent: Node3D, at: Vector3, body_mat: Material, teeth: Material, n_picks: int) -> Node3D:
	var holder := Node3D.new()
	holder.position = at
	parent.add_child(holder)
	Build.cyl(holder, 0.42, 0.42, 2.4, body_mat, Vector3.ZERO, Vector3(0, 0, 90), 18)
	for x: float in [-1.15, 1.15]:
		Build.cyl(holder, 0.5, 0.5, 0.08, body_mat, Vector3(x, 0, 0), Vector3(0, 0, 90), 18)
	Build.cyl(holder, 0.5, 0.5, 0.22, body_mat, Vector3.ZERO, Vector3(0, 0, 90), 18)
	# Two opposite-handed spirals of vanes and picks, meeting in the middle.
	for side: float in [-1.0, 1.0]:
		for k in n_picks:
			var u := float(k) / float(n_picks)
			var x := side * (0.15 + u * 0.95)
			var a := u * TAU * 1.3 * side
			var p := Vector3(x, cos(a) * 0.46, sin(a) * 0.46)
			Build.box(holder, Vector3(0.1, 0.1, 0.16), body_mat, p, Vector3(rad_to_deg(a), 0, 0))
			Build.box(holder, Vector3(0.05, 0.14, 0.06), teeth, Vector3(x, cos(a) * 0.58, sin(a) * 0.58), Vector3(rad_to_deg(a), 0, 0))
	return holder
