class_name MiningUnit
extends Node3D
## MX-3 "Burrow", the mining unit Earth sent with the Halcyon-3. Faces -Z.
## A low tracked carrier with a cutter drum on a boom at the front, a conveyor spine that
## runs over the hull to a hopper at the back, and an orange hull. It was knocked off its
## mounts at landing: one track is thrown, the boom hangs, the cutter drum is cracked and
## lies on the floor, and a tarp covers the burnt drive bay. A later chapter repairs it.
## Built from primitives; no collision of its own.

const PAINT := Color(0.86, 0.38, 0.14)


func _init(damaged := true) -> void:
	_build(damaged)


func _build(damaged: bool) -> void:
	var paint := Mats.solid(PAINT, 0.5, 0.2)
	var dark := Mats.solid(Color(0.14, 0.14, 0.15), 0.7, 0.3)
	var steel := Mats.solid(Color(0.55, 0.56, 0.58), 0.35, 0.7)
	var scorch := Mats.solid(Color(0.12, 0.1, 0.09), 0.95)
	var body := Node3D.new()
	add_child(body)
	if damaged:
		body.rotation_degrees = Vector3(0, 0, -4.0)  # sits low on the side with the thrown track
	# Tracks.
	for s in [-1.0, 1.0]:
		var tr := Node3D.new()
		tr.position = Vector3(1.15 * s, 0.42, 0)
		body.add_child(tr)
		Build.box(tr, Vector3(0.55, 0.7, 3.6), dark, Vector3.ZERO)
		for k in 5:
			Build.cyl(tr, 0.26, 0.26, 0.58, steel, Vector3(0, -0.08, -1.4 + k * 0.7), Vector3(0, 0, 90), 10)
		if damaged and s < 0:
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
	# Sensor bar and lamps (dead).
	Build.box(body, Vector3(1.2, 0.18, 0.2), dark, Vector3(0, 1.72, -1.4))
	for s in [-0.4, 0.4]:
		Build.box(body, Vector3(0.22, 0.12, 0.05), Mats.solid(Color(0.3, 0.3, 0.28), 0.3), Vector3(s, 1.72, -1.52))
	Build.label3d(body, "MX-3", Vector3(0.96, 1.2, 0.3), 60, Color(0.12, 0.12, 0.12), 0.008).rotation_degrees = Vector3(0, 90, 0)
	# Boom: hangs to the floor on a broken ram.
	var boom := Node3D.new()
	boom.position = Vector3(0, 1.3, -1.5)
	boom.rotation_degrees = Vector3(28 if damaged else -10, 0, 0)
	body.add_child(boom)
	Build.box(boom, Vector3(0.6, 0.45, 1.8), paint, Vector3(0, 0, -0.9))
	Build.segment(boom, Vector3(0, -0.3, -0.1), Vector3(0, -0.15, -1.1), 0.07, steel)
	if not damaged:
		_drum(boom, Vector3(0, 0, -1.9), dark, steel)
	else:
		# Cracked cutter drum lying on the floor in front, teeth missing.
		var d := Node3D.new()
		d.position = Vector3(0.7, 0.45, -3.7)
		d.rotation_degrees = Vector3(0, 30, 12)
		add_child(d)
		_drum(d, Vector3.ZERO, dark, steel)
		Build.box(d, Vector3(0.05, 0.9, 0.95), scorch, Vector3(0.15, 0, 0), Vector3(0, 0, 20))
		# Tarp over the drive bay, tied down, with scorch marks spreading from under it.
		var tarp := Mats.solid(Color(0.22, 0.32, 0.45), 0.95)
		Build.box(body, Vector3(2.1, 0.06, 1.6), tarp, Vector3(0, 2.1, 0.7), Vector3(4, 0, 0))
		for s in [-1.0, 1.0]:
			Build.box(body, Vector3(0.05, 0.9, 1.5), tarp, Vector3(1.05 * s, 1.68, 0.7), Vector3(0, 0, 8.0 * s))
		Build.box(body, Vector3(1.2, 0.02, 0.9), scorch, Vector3(0.3, 0.75, -0.2))
		# Loose parts and a toolbox left beside it.
		Build.box(self, Vector3(0.5, 0.3, 0.3), Mats.solid(Color(0.75, 0.18, 0.14), 0.5), Vector3(-1.9, 0.15, -1.6))
		Build.cyl(self, 0.18, 0.18, 0.12, steel, Vector3(-1.7, 0.06, -2.4), Vector3.ZERO, 12)
		Build.cyl(self, 0.05, 0.05, 1.1, dark, Vector3(-2.1, 0.05, -0.5), Vector3(90, 30, 0), 6)


func _drum(parent: Node3D, at: Vector3, dark: Material, steel: Material) -> void:
	Build.cyl(parent, 0.45, 0.45, 1.3, dark, at, Vector3(0, 0, 90), 14)
	for k in 10:
		var a := TAU * k / 10.0
		for side in [-0.4, 0.0, 0.4]:
			Build.box(parent, Vector3(0.08, 0.16, 0.1), steel, at + Vector3(side + 0.1 * sin(a * 2.0), cos(a) * 0.5, sin(a) * 0.5), Vector3(rad_to_deg(a), 0, 0))
