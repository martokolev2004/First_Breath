class_name ShipModel
extends RefCounted
## The settlement lander "Halcyon-3", built from primitives. Used by the exterior and the intro.
## Hull axis runs along X; the cargo ramp door is on the south (+z) side at x = 3.

const HULL := Color(0.68, 0.66, 0.62)
const PANEL := Color(0.60, 0.59, 0.56)
const COPPER := Color(0.72, 0.42, 0.22)
const DARK := Color(0.12, 0.12, 0.13)


static func build(parent: Node3D, damaged: bool, with_ramp: bool) -> Dictionary:
	var root := Fadeable.new()
	root.name = "Ship"
	parent.add_child(root)
	var hull := Mats.solid(HULL, 0.7, 0.15)
	var panel := Mats.solid(PANEL, 0.6, 0.2)
	var copper := Mats.solid(COPPER, 0.35, 0.6)
	var dark := Mats.solid(DARK, 0.8)
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	if damaged:
		body.rotation_degrees = Vector3(2.5, 0, -1.5)
	# Hull, nose and bands.
	Build.cyl(body, 4.0, 4.0, 20.0, hull, Vector3(0, 3.8, 0), Vector3(0, 0, 90), 28)
	Build.sphere(body, 4.0, hull, Vector3(10.0, 3.8, 0), Vector3(1.5, 1.0, 1.0), 28)
	for x in [-7.0, -1.0, 5.0]:
		Build.cyl(body, 4.08, 4.08, 0.5, copper, Vector3(x, 3.8, 0), Vector3(0, 0, 90), 28)
	# Dirt and scorch strip along the belly.
	Build.cyl(body, 4.03, 4.03, 19.0, Mats.solid(Color(0.5, 0.37, 0.28), 1.0), Vector3(0, 3.6, 0), Vector3(0, 0, 90), 28).scale = Vector3(1, 1, 0.6)
	# Cockpit glazing.
	var glass := Mats.emissive(Color(0.2, 0.42, 0.55), 0.4)
	Build.box(body, Vector3(1.6, 0.8, 4.4), glass, Vector3(13.6, 5.3, 0), Vector3(0, 0, -38))
	# Engine bells.
	for z in [-1.9, 1.9]:
		for y in [2.6, 5.0]:
			Build.cyl(body, 1.25, 0.8, 2.2, dark, Vector3(-11.0, y, z), Vector3(0, 0, 90), 16)
	# Fins.
	Build.box(body, Vector3(4.5, 0.3, 3.0), panel, Vector3(-8.0, 3.2, 5.0), Vector3(0, 0, 0))
	Build.box(body, Vector3(4.5, 0.3, 3.0), panel, Vector3(-8.0, 3.2, -5.0), Vector3(0, 0, 0))
	Build.box(body, Vector3(4.5, 3.0, 0.3), panel, Vector3(-8.0, 8.4, 0), Vector3(0, 0, 0))
	# Antenna mount on top: sheared bracket and torn cable (a visible clue).
	Build.box(body, Vector3(1.6, 0.5, 1.6), copper, Vector3(2.0, 7.95, 0))
	Build.box(body, Vector3(0.25, 0.9, 0.12), panel, Vector3(1.6, 8.45, 0.4), Vector3(0, 0, 25))
	Build.box(body, Vector3(0.25, 0.6, 0.12), panel, Vector3(2.4, 8.35, -0.4), Vector3(0, 0, -35))
	var cable := Mats.solid(Color(0.15, 0.15, 0.15), 0.7)
	Build.segment(body, Vector3(2.2, 8.2, 0.2), Vector3(3.2, 7.4, -1.8), 0.05, cable)
	Build.segment(body, Vector3(3.2, 7.4, -1.8), Vector3(3.9, 5.9, -3.3), 0.05, cable)
	# Landing legs (one buckled when damaged).
	var legs := [Vector3(7, 0, 3.6), Vector3(7, 0, -3.6), Vector3(-6, 0, 3.6), Vector3(-6, 0, -3.6)]
	for i in legs.size():
		var foot: Vector3 = legs[i] + Vector3(0, 0, signf(legs[i].z) * 1.6)
		var top: Vector3 = legs[i] + Vector3(0, 2.6, 0)
		if damaged and i == 1:
			foot = legs[i] + Vector3(1.4, 0.4, -0.6)
		Build.segment(body, top, foot, 0.22, panel)
		Build.cyl(body, 0.7, 0.8, 0.2, dark, foot)
	# Hull side door for the ramp.
	var door_glow := Build.box(root, Vector3(3.0, 2.6, 0.3), Mats.emissive(Color(0.95, 0.85, 0.65), 0.0), Vector3(3.0, 2.1, 3.85))
	Build.box(root, Vector3(3.6, 0.25, 0.4), copper, Vector3(3.0, 3.5, 3.9))
	var lights := []
	var ramp_node: MeshInstance3D = null
	if with_ramp:
		var a := Terrain.RAMP_TOP
		var b := Terrain.RAMP_FOOT
		var length := a.distance_to(b)
		var angle := rad_to_deg(atan2(a.y - b.y, b.z - a.z))
		ramp_node = Build.box(root, Vector3(3.0, 0.18, length), panel, (a + b) * 0.5, Vector3(angle, 0, 0))
		for side in [-1.0, 1.0]:
			Build.box(root, Vector3(0.12, 0.25, length), copper, (a + b) * 0.5 + Vector3(1.5 * side, 0.1, 0), Vector3(angle, 0, 0))
		var flood := Build.spot(root, Vector3(3.0, 5.6, 5.0), Vector3(-75, 0, 0), Color(1.0, 0.88, 0.7), 3.0, 14.0, 40.0)
		lights.append(flood)
	var nav := Build.omni(body, Vector3(-8.0, 10.0, 0), Color(1.0, 0.25, 0.2), 1.0, 6.0)
	return {"root": root, "body": body, "door_glow": door_glow, "lights": lights, "nav": nav, "ramp": ramp_node}
