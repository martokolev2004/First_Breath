class_name ShipModel
extends RefCounted
## The settlement lander "Halcyon-3", built from primitives. Used by the exterior and the intro.
## Hull axis runs along X (nose at +X); the cargo ramp door is on the south (+z) side at x = 3.
## Look: light ceramic-white hull with a dark heat-shield belly, slate panels, orange
## safety markings and copper bands, so it reads clearly against the rust-coloured sand.

const HULL := Color(0.86, 0.87, 0.88)
const PANEL := Color(0.30, 0.32, 0.35)
const COPPER := Color(0.72, 0.42, 0.22)
const ACCENT := Color(0.95, 0.45, 0.12)
const DARK := Color(0.12, 0.12, 0.13)
const SHIELD := Color(0.3, 0.28, 0.27)

## Nozzle exit centres in the body's space (the intro hangs flames off these).
## The garage door: a roller shutter in a collar on the south flank, west of the ramp. The heavy
## unit and R-2 drive in here before a storm.
const GARAGE_X := -3.6
const NOZZLES := [Vector3(-12.3, 2.5, -1.9), Vector3(-12.3, 2.5, 1.9), Vector3(-12.3, 5.1, -1.9), Vector3(-12.3, 5.1, 1.9)]


static func build(parent: Node3D, damaged: bool, with_ramp: bool) -> Dictionary:
	var root := Fadeable.new()
	root.name = "Ship"
	parent.add_child(root)
	var hull := Mats.solid(HULL, 0.45, 0.15)
	var panel := Mats.solid(PANEL, 0.55, 0.35)
	var copper := Mats.solid(COPPER, 0.35, 0.6)
	var accent := Mats.solid(ACCENT, 0.5, 0.1)
	var dark := Mats.solid(DARK, 0.8)
	var shield := Mats.solid(SHIELD, 0.95)
	var metal := Mats.solid(Color(0.24, 0.24, 0.26), 0.3, 0.85)
	var chrome := Mats.solid(Color(0.7, 0.72, 0.75), 0.2, 0.9)
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	if damaged:
		body.rotation_degrees = Vector3(2.5, 0, -1.5)

	# Hull and nose.
	Build.cyl(body, 4.0, 4.0, 20.0, hull, Vector3(0, 3.8, 0), Vector3(0, 0, 90), 32)
	Build.sphere(body, 4.0, hull, Vector3(10.0, 3.8, 0), Vector3(1.5, 1.0, 1.0), 32)
	# Heat-shield belly: a dark cylinder dropped a little, so only the underside shows.
	Build.cyl(body, 4.04, 4.04, 19.6, shield, Vector3(0.2, 2.9, 0), Vector3(0, 0, 90), 32)
	Build.sphere(body, 4.02, shield, Vector3(9.6, 3.05, 0), Vector3(1.4, 1.0, 1.0), 32)
	# Panel seams and bands.
	for x in [-9.0, -4.0, -2.5, 1.0, 7.5]:
		Build.cyl(body, 4.02, 4.02, 0.06, panel, Vector3(x, 3.8, 0), Vector3(0, 0, 90), 32)
	for x in [-7.0, 4.6]:
		Build.cyl(body, 4.07, 4.07, 0.45, copper, Vector3(x, 3.8, 0), Vector3(0, 0, 90), 32)
	# Orange safety stripe along each flank and a slate service panel.
	for s in [-1.0, 1.0]:
		Build.box(body, Vector3(15.5, 0.32, 0.08), accent, Vector3(-0.5, 6.0, 3.36 * s), Vector3(-33.0 * s, 0, 0))
		Build.box(body, Vector3(3.0, 1.2, 0.08), panel, Vector3(-4.8, 3.0, 3.93 * s))
		for k in 3:
			Build.box(body, Vector3(0.5, 0.12, 0.1), accent, Vector3(-5.8 + k * 1.0, 3.7, 3.96 * s))
	# Cabin windows (warm when the ship has power) and the cockpit canopy.
	var win := Mats.emissive(Color(1.0, 0.82, 0.55), 0.7 if damaged else 1.6)
	for s in [-1.0, 1.0]:
		for x in [6.2, 7.4, 8.6]:
			Build.box(body, Vector3(0.7, 0.55, 0.1), win, Vector3(x, 5.3, 3.74 * s), Vector3(-22.0 * s, 0, 0))
			Build.box(body, Vector3(0.86, 0.7, 0.06), panel, Vector3(x, 5.3, 3.71 * s), Vector3(-22.0 * s, 0, 0))
	var canopy := Mats.solid(Color(0.06, 0.1, 0.14), 0.08, 0.85)
	Build.sphere(body, 2.2, canopy, Vector3(12.4, 5.25, 0), Vector3(1.25, 0.62, 1.15), 24)
	Build.box(body, Vector3(0.1, 1.0, 0.12), panel, Vector3(13.4, 5.9, 0), Vector3(0, 0, -50))
	# Nose sensor and reaction-control blocks.
	Build.cyl(body, 0.25, 0.4, 0.6, panel, Vector3(15.9, 3.8, 0), Vector3(0, 0, -90), 12)
	for s in [-1.0, 1.0]:
		Build.box(body, Vector3(1.1, 0.8, 0.5), panel, Vector3(9.5, 3.8, 3.95 * s))
		for dy in [-0.22, 0.22]:
			Build.cyl(body, 0.09, 0.13, 0.3, dark, Vector3(9.5, 3.8 + dy, 4.3 * s), Vector3(90 * s, 0, 0), 8)

	# Engine section: thrust frame and four bell nozzles with a glowing throat.
	Build.cyl(body, 3.6, 4.05, 1.0, panel, Vector3(-10.45, 3.8, 0), Vector3(0, 0, 90), 32)
	Build.cyl(body, 3.3, 3.3, 0.3, dark, Vector3(-11.0, 3.8, 0), Vector3(0, 0, 90), 32)
	var glow := Mats.emissive(Color(1.0, 0.55, 0.22), 0.0)
	glow.albedo_color = Color(0.09, 0.08, 0.08)
	for n: Vector3 in NOZZLES:
		var c := n + Vector3(1.15, 0, 0)
		Build.cyl(body, 1.3, 0.75, 2.3, metal, c, Vector3(0, 0, 90), 20)
		Build.torus(body, 1.18, 1.36, copper, n + Vector3(0.05, 0, 0), Vector3(0, 0, 90))
		Build.cyl(body, 1.12, 1.12, 0.05, glow, n + Vector3(-0.04, 0, 0), Vector3(0, 0, 90), 20)

	# Swept fins with orange tips.
	for s in [-1.0, 1.0]:
		Build.box(body, Vector3(4.5, 0.3, 3.0), panel, Vector3(-8.0, 3.2, 5.0 * s), Vector3(0, 18.0 * s, 0))
		Build.box(body, Vector3(1.4, 0.32, 0.5), accent, Vector3(-8.9, 3.2, 6.35 * s), Vector3(0, 18.0 * s, 0))
	Build.box(body, Vector3(4.5, 3.0, 0.3), panel, Vector3(-8.3, 8.4, 0), Vector3(0, 0, 12))
	Build.box(body, Vector3(1.4, 0.5, 0.32), accent, Vector3(-9.2, 9.85, 0), Vector3(0, 0, 12))

	# Radiator panels on the spine.
	for s in [-1.0, 1.0]:
		Build.box(body, Vector3(4.8, 0.12, 1.4), panel, Vector3(-3.2, 7.78, 0.9 * s), Vector3(9.0 * s, 0, 0))
		for k in 6:
			Build.box(body, Vector3(0.08, 0.06, 1.3), chrome, Vector3(-5.2 + k * 0.8, 7.86, 0.9 * s), Vector3(9.0 * s, 0, 0))

	# Antenna mount on top: sheared bracket and torn cable (a visible clue).
	Build.box(body, Vector3(1.6, 0.5, 1.6), copper, Vector3(2.0, 7.95, 0))
	Build.box(body, Vector3(0.25, 0.9, 0.12), panel, Vector3(1.6, 8.45, 0.4), Vector3(0, 0, 25))
	Build.box(body, Vector3(0.25, 0.6, 0.12), panel, Vector3(2.4, 8.35, -0.4), Vector3(0, 0, -35))
	var cable := Mats.solid(Color(0.15, 0.15, 0.15), 0.7)
	Build.segment(body, Vector3(2.2, 8.2, 0.2), Vector3(3.2, 7.4, -1.8), 0.05, cable)
	Build.segment(body, Vector3(3.2, 7.4, -1.8), Vector3(3.9, 5.9, -3.3), 0.05, cable)

	# Landing legs: hip fairing, main strut with a shock sleeve, a brace and a broad foot
	# pad. One is buckled on the wreck.
	var legs := [Vector3(7, 0, 3.6), Vector3(7, 0, -3.6), Vector3(-6, 0, 3.6), Vector3(-6, 0, -3.6)]
	for i in legs.size():
		var s: float = signf(legs[i].z)
		var foot: Vector3 = legs[i] + Vector3(0, 0.25, s * 1.6)
		var hip: Vector3 = legs[i] + Vector3(0, 2.6, 0)
		var knee: Vector3 = hip.lerp(foot, 0.55)
		if damaged and i == 1:
			foot = legs[i] + Vector3(1.4, 0.4, -0.6)
			knee = hip.lerp(foot, 0.55) + Vector3(0.6, 0.0, s * 0.5)
		Build.box(body, Vector3(1.4, 0.8, 0.9), panel, hip + Vector3(0, 0.1, -s * 0.1))
		Build.segment(body, hip, knee, 0.24, hull)
		Build.segment(body, knee, foot, 0.16, chrome)
		Build.cyl(body, 0.3, 0.3, 0.5, accent, knee)
		Build.segment(body, legs[i] + Vector3(-0.9, 1.3, -s * 0.4), knee, 0.1, panel)
		Build.segment(body, legs[i] + Vector3(0.9, 1.3, -s * 0.4), knee, 0.1, panel)
		Build.cyl(body, 0.75, 0.95, 0.28, dark, foot - Vector3(0, 0.12, 0), Vector3.ZERO, 16)
		Build.cyl(body, 0.97, 0.97, 0.08, accent, foot - Vector3(0, 0.02, 0), Vector3.ZERO, 16)

	# Name and registry.
	for s in [-1.0, 1.0]:
		var name_l := Build.label3d(body, "HALCYON-3", Vector3(-1.0, 5.0, 3.8 * s), 150, Color(0.2, 0.22, 0.25), 0.008)
		name_l.outline_size = 0
		name_l.rotation_degrees = Vector3(-20.0, 0.0 if s > 0 else 180.0, 0)
		var reg := Build.label3d(body, "H-3", Vector3(-8.6, 8.1, 0.17 * s), 110, ACCENT, 0.008)
		reg.outline_size = 0
		reg.rotation_degrees = Vector3(0, 0.0 if s > 0 else 180.0, 0)
	if damaged:
		# Scorch streaks from the entry along the flanks.
		var scorch := Mats.solid(Color(0.24, 0.2, 0.17), 1.0)
		for k in 5:
			var z := 3.7 if k % 2 == 0 else -3.7
			Build.box(body, Vector3(2.5 + k * 0.6, 0.2 + 0.08 * k, 0.06), scorch, Vector3(9.0 - k * 3.6, 2.2 + 0.25 * k, z), Vector3(25.0 * signf(z), 0, 6))

	# Hull side door for the ramp: an airlock collar that stands proud of the belly
	# shield, with a lit interior and hazard-striped jambs.
	var door_glow := Build.box(root, Vector3(2.8, 2.3, 0.1), Mats.emissive(Color(0.95, 0.85, 0.65), 0.0), Vector3(3.0, 2.4, 4.12))
	Build.box(root, Vector3(3.9, 0.45, 0.75), hull, Vector3(3.0, 3.78, 4.12))
	Build.box(root, Vector3(3.6, 0.12, 0.8), copper, Vector3(3.0, 3.52, 4.16))
	for s in [-1.0, 1.0]:
		Build.box(root, Vector3(0.42, 2.75, 0.75), hull, Vector3(3.0 + 1.62 * s, 2.35, 4.12))
		Build.box(root, Vector3(0.1, 2.5, 0.78), accent, Vector3(3.0 + 1.38 * s, 2.3, 4.14))
		Build.box(root, Vector3(0.06, 2.2, 0.5), dark, Vector3(3.0 + 1.3 * s, 2.4, 4.0))
	var door_panel: Node3D = null
	if with_ramp:
		# A hatch slab that slides up into the collar (the exterior drives it as E-1 nears).
		door_panel = Node3D.new()
		door_panel.name = "Hatch"
		root.add_child(door_panel)
		door_panel.position = Vector3(3.0, 2.35, 4.3)
		Build.box(door_panel, Vector3(2.75, 2.25, 0.14), hull, Vector3.ZERO)
		Build.box(door_panel, Vector3(2.75, 0.2, 0.18), accent, Vector3(0, -0.98, 0.02))
		for k in 3:
			Build.box(door_panel, Vector3(2.3, 0.05, 0.17), panel, Vector3(0, -0.45 + k * 0.5, 0.02))
		Build.omni(root, Vector3(3.0, 2.6, 4.6), Color(1.0, 0.86, 0.62), 0.0, 5.0).name = "DoorLight"
	var garage_door: Node3D = null
	if with_ramp:
		garage_door = _garage(root, hull, panel, accent, dark, copper)
	var lights := []
	var ramp_node: MeshInstance3D = null
	if with_ramp:
		var a := Terrain.RAMP_TOP
		var b := Terrain.RAMP_FOOT
		var length := a.distance_to(b)
		var angle := rad_to_deg(atan2(a.y - b.y, b.z - a.z))
		ramp_node = Build.box(root, Vector3(3.0, 0.18, length), panel, (a + b) * 0.5, Vector3(angle, 0, 0))
		for side in [-1.0, 1.0]:
			Build.box(root, Vector3(0.12, 0.25, length), accent, (a + b) * 0.5 + Vector3(1.5 * side, 0.1, 0), Vector3(angle, 0, 0))
		var flood := Build.spot(root, Vector3(3.0, 5.6, 5.0), Vector3(-75, 0, 0), Color(1.0, 0.88, 0.7), 3.0, 14.0, 40.0)
		lights.append(flood)
	var nav := Build.omni(body, Vector3(-8.0, 10.0, 0), Color(1.0, 0.25, 0.2), 1.0, 6.0)
	Build.sphere(body, 0.18, Mats.emissive(Color(1.0, 0.25, 0.2), 3.0), Vector3(-9.8, 10.05, 0), Vector3.ONE, 8)
	return {"root": root, "body": body, "door_glow": door_glow, "hatch": door_panel, "lights": lights, "nav": nav, "ramp": ramp_node, "engine_glow": glow, "garage": garage_door}


## Garage collar on the south flank: hull-white jambs and lintel standing proud of the belly,
## hazard-striped edges, a lit bay behind, a roller shutter (returned; the exterior rolls it up)
## and a short steel apron down to the sand.
static func _garage(root: Node3D, hull: Material, panel: Material, accent: Material, dark: Material, copper: Material) -> Node3D:
	var gx := GARAGE_X
	var yellow := Mats.solid(Color(0.96, 0.78, 0.12), 0.6)
	var g := Node3D.new()
	g.name = "Garage"
	root.add_child(g)
	# Lit bay floor and back wall seen through the open door.
	Build.box(g, Vector3(3.3, 3.7, 0.1), Mats.emissive(Color(0.95, 0.85, 0.65), 0.35), Vector3(gx, 1.9, 1.6))
	Build.box(g, Vector3(3.3, 0.1, 2.8), Mats.solid(Color(0.35, 0.34, 0.33), 0.7), Vector3(gx, 0.05, 3.0))
	for k in 3:
		Build.box(g, Vector3(3.3, 0.02, 0.12), yellow, Vector3(gx, 0.11, 2.0 + k * 0.9))
	# Collar: lintel, jambs and a copper band.
	Build.box(g, Vector3(4.3, 0.6, 2.9), hull, Vector3(gx, 4.05, 3.0))
	Build.box(g, Vector3(4.0, 0.14, 2.95), copper, Vector3(gx, 3.72, 3.02))
	for sd: float in [-1.0, 1.0]:
		Build.box(g, Vector3(0.5, 4.0, 2.9), hull, Vector3(gx + 1.9 * sd, 2.0, 3.0))
		for k in 7:
			Build.box(g, Vector3(0.06, 0.32, 0.04), yellow if k % 2 == 0 else dark, Vector3(gx + 1.66 * sd, 0.3 + k * 0.5, 4.47), Vector3(0, 0, 35.0 * sd))
		# Amber warning lamp on each jamb.
		Build.box(g, Vector3(0.18, 0.18, 0.12), dark, Vector3(gx + 1.9 * sd, 3.45, 4.5))
	Build.box(g, Vector3(4.3, 0.08, 0.06), accent, Vector3(gx, 3.76, 4.48))
	var lbl := Build.label3d(g, "GARAGE", Vector3(gx, 4.05, 4.47), 90, Color(0.22, 0.24, 0.27), 0.008)
	lbl.outline_size = 0
	var lamp := Mats.emissive(Color(1.0, 0.62, 0.1), 0.0)
	g.set_meta("lamp", lamp)
	for sd: float in [-1.0, 1.0]:
		Build.box(g, Vector3(0.14, 0.14, 0.04), lamp, Vector3(gx + 1.9 * sd, 3.45, 4.57))
	# Steel apron down to the sand, ribbed.
	var top := Vector3(gx, 0.12, 4.45)
	var foot := Vector3(gx, Terrain.height(gx, 6.4) - 0.04, 6.4)
	var ang := rad_to_deg(atan2(top.y - foot.y, foot.z - top.z))
	Build.box(g, Vector3(3.3, 0.12, top.distance_to(foot)), panel, (top + foot) * 0.5, Vector3(ang, 0, 0))
	for k in 5:
		Build.box(g, Vector3(3.2, 0.04, 0.06), dark, top.lerp(foot, (k + 0.5) / 5.0) + Vector3(0, 0.07, 0), Vector3(ang, 0, 0))
	# The roller shutter: slats on a node the exterior moves up and squashes into its drum.
	var shutter := Node3D.new()
	shutter.name = "Shutter"
	shutter.position = Vector3(gx, 1.85, 4.42)
	g.add_child(shutter)
	Build.box(shutter, Vector3(3.35, 3.7, 0.08), hull, Vector3.ZERO)
	for k in 12:
		Build.box(shutter, Vector3(3.3, 0.04, 0.1), panel, Vector3(0, -1.7 + k * 0.3, 0.02))
	Build.box(shutter, Vector3(3.35, 0.18, 0.12), accent, Vector3(0, -1.76, 0.02))
	g.set_meta("shutter", shutter)
	Build.static_box(g, Vector3(4.3, 4.2, 2.9), Vector3(gx, 2.1, 3.0))
	return g
