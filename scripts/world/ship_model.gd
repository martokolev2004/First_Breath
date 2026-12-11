class_name ShipModel
extends RefCounted
## The settlement lander "Halcyon-3", built from primitives. Used by the exterior and the intro.
## The outside follows the plan of the rooms inside (interior coordinates = these + PLAN_OFFSET):
##   - fuselage over the main deck (x -8.5..15.8) with the science hall in its forward half,
##   - the cargo hangar aft (x -20.7..-8.2): garage north, cargo hold south, its roller door in
##     the south wall, the engine block on top at the back,
##   - the glass grow room against the south side of the forward fuselage,
##   - the cargo ramp on the south flank at x = 3.
## Look: light ceramic-white hull with a dark heat-shield belly, slate panels, orange
## safety markings and copper bands, so it reads clearly against the rust-coloured sand.

const HULL := Color(0.86, 0.87, 0.88)
const PANEL := Color(0.30, 0.32, 0.35)
const COPPER := Color(0.72, 0.42, 0.22)
const ACCENT := Color(0.95, 0.45, 0.12)
const DARK := Color(0.12, 0.12, 0.13)
const SHIELD := Color(0.3, 0.28, 0.27)

## Interior coordinates = exterior (ship-local) coordinates + this.
const PLAN_OFFSET := Vector2(0.5, 0.7)
## Footprints on the ground (x, z), matching the rooms inside.
const FUSELAGE := Rect2(-8.5, -5.9, 24.3, 10.4)
const NOSE_END := 21.0
const HANGAR := Rect2(-20.7, -10.7, 12.5, 14.85)
const GREENHOUSE := Rect2(7.8, 0.5, 10.3, 6.9)
## Fuselage section: centre line and radii (an ellipse, wider than tall).
const AXIS_Y := 3.9
const AXIS_Z := -0.7
const RAD_Z := 5.2
const RAD_Y := 4.42
const HANGAR_H := 6.4
## Garage door in the hangar's south wall (x of its centre, z of the wall): the heavy unit,
## R-2 and the MX-3 use it. It opens into the cargo hold, in line with the garage opening.
const GARAGE_DOOR := Vector2(-11.35, 4.15)
const GARAGE_W := 3.9
## Nozzle exit centres in the body's space (the intro hangs flames off these): four bells in
## the engine block on top of the hangar, firing aft.
const NOZZLES := [Vector3(-23.2, 7.8, -8.4), Vector3(-23.2, 7.8, -5.0), Vector3(-23.2, 7.8, -1.6), Vector3(-23.2, 7.8, 1.8)]


## Half-width of the fuselage at height y (0 above or below it).
static func hull_half_width(y: float) -> float:
	var k := (y - AXIS_Y) / RAD_Y
	return RAD_Z * sqrt(maxf(1.0 - k * k, 0.0))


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
	var sy := RAD_Y / RAD_Z
	var fx0 := FUSELAGE.position.x
	var fx1 := FUSELAGE.end.x
	var flen := fx1 - fx0
	var fcx := (fx0 + fx1) * 0.5

	# Fuselage over the main deck and science hall, and the nose with the cockpit.
	Build.cyl(body, RAD_Z, RAD_Z, flen, hull, Vector3(fcx, AXIS_Y, AXIS_Z), Vector3(0, 0, 90), 40).scale = Vector3(sy, 1, 1)
	Build.sphere(body, RAD_Z, hull, Vector3(fx1, AXIS_Y, AXIS_Z), Vector3((NOSE_END - fx1) / RAD_Z, sy, 1.0), 32)
	# Heat-shield belly: a dark shell dropped a little, so only the underside shows.
	Build.cyl(body, RAD_Z + 0.04, RAD_Z + 0.04, flen - 0.2, shield, Vector3(fcx, AXIS_Y - 1.0, AXIS_Z), Vector3(0, 0, 90), 40).scale = Vector3(sy, 1, 1)
	Build.sphere(body, RAD_Z + 0.02, shield, Vector3(fx1 - 0.3, AXIS_Y - 0.85, AXIS_Z), Vector3((NOSE_END - fx1 - 0.4) / RAD_Z, sy, 1.0), 32)
	# Panel seams, copper bands and the bulkhead line between the deck and the science hall.
	for x in [-5.0, -1.5, 2.0, 7.8, 12.0]:
		Build.cyl(body, RAD_Z + 0.02, RAD_Z + 0.02, 0.06, panel, Vector3(x, AXIS_Y, AXIS_Z), Vector3(0, 0, 90), 40).scale = Vector3(sy, 1, 1)
	for x in [-7.6, 7.6]:
		Build.cyl(body, RAD_Z + 0.07, RAD_Z + 0.07, 0.45, copper, Vector3(x, AXIS_Y, AXIS_Z), Vector3(0, 0, 90), 40).scale = Vector3(sy, 1, 1)
	# Orange safety stripe along each flank, slate service panels.
	for s in [-1.0, 1.0]:
		var zs: float = AXIS_Z + s * (hull_half_width(6.0) + 0.02)
		Build.box(body, Vector3(flen - 1.0, 0.32, 0.08), accent, Vector3(fcx, 6.0, zs), Vector3(-38.0 * s, 0, 0))
		var zp: float = AXIS_Z + s * (hull_half_width(3.0) + 0.02)
		Build.box(body, Vector3(3.0, 1.2, 0.08), panel, Vector3(-4.6, 3.0, zp))
		for k in 3:
			Build.box(body, Vector3(0.5, 0.12, 0.1), accent, Vector3(-5.6 + k * 1.0, 3.7, zp + 0.03 * s))
	# Windows where the rooms are: the deck (south, by the workshop), the science hall
	# (north) and the cockpit canopy on the nose. Warm when the ship has power.
	var win := Mats.emissive(Color(1.0, 0.82, 0.55), 0.7 if damaged else 1.6)
	var wy := 4.6
	var wz := hull_half_width(wy) + 0.02
	for x in [-6.4, -4.8, -3.2, 5.0, 6.4]:
		Build.box(body, Vector3(0.8, 0.6, 0.1), win, Vector3(x, wy, AXIS_Z + wz), Vector3(-12.0, 0, 0))
		Build.box(body, Vector3(0.96, 0.76, 0.06), panel, Vector3(x, wy, AXIS_Z + wz - 0.03), Vector3(-12.0, 0, 0))
	var sci := Mats.emissive(Color(0.65, 0.9, 1.0), 0.6 if damaged else 1.4)
	for x in [8.8, 10.2, 11.6, 13.0, 14.4]:
		Build.box(body, Vector3(0.9, 0.7, 0.1), sci, Vector3(x, wy, AXIS_Z - wz), Vector3(12.0, 0, 0))
		Build.box(body, Vector3(1.06, 0.86, 0.06), panel, Vector3(x, wy, AXIS_Z - wz + 0.03), Vector3(12.0, 0, 0))
	var canopy := Mats.solid(Color(0.06, 0.1, 0.14), 0.08, 0.85)
	Build.sphere(body, 2.4, canopy, Vector3(17.6, 7.0, AXIS_Z), Vector3(1.3, 0.55, 1.2), 24)
	Build.box(body, Vector3(0.1, 1.1, 0.12), panel, Vector3(18.8, 7.4, AXIS_Z), Vector3(0, 0, -55))
	# Nose sensor and reaction-control blocks.
	Build.cyl(body, 0.25, 0.4, 0.6, panel, Vector3(NOSE_END + 0.2, AXIS_Y, AXIS_Z), Vector3(0, 0, -90), 12)
	for s in [-1.0, 1.0]:
		var zr: float = AXIS_Z + s * (hull_half_width(AXIS_Y) - 0.4)
		Build.box(body, Vector3(1.1, 0.8, 0.5), panel, Vector3(17.0, AXIS_Y, zr))
		for dy in [-0.22, 0.22]:
			Build.cyl(body, 0.09, 0.13, 0.3, dark, Vector3(17.0, AXIS_Y + dy, zr + 0.35 * s), Vector3(90 * s, 0, 0), 8)

	# The cargo hangar aft: garage (north) and cargo hold (south) behind one roller door.
	_hangar(body, hull, panel, copper, accent, dark, shield)
	# Engine block above the garage door: thrust frame, four bell nozzles with glowing
	# throats, a tail fin and the nav light.
	var hz := HANGAR.position.y + HANGAR.size.y * 0.5
	Build.box(body, Vector3(5.9, 2.8, 12.6), panel, Vector3(-17.95, HANGAR_H + 1.4, hz))
	Build.box(body, Vector3(6.0, 0.3, 12.7), copper, Vector3(-17.95, HANGAR_H + 0.15, hz))
	Build.box(body, Vector3(0.3, 2.9, 12.8), dark, Vector3(-20.9, HANGAR_H + 1.4, hz))
	var glow := Mats.emissive(Color(1.0, 0.55, 0.22), 0.0)
	glow.albedo_color = Color(0.09, 0.08, 0.08)
	for n: Vector3 in NOZZLES:
		var c := n + Vector3(1.15, 0, 0)
		Build.cyl(body, 1.3, 0.75, 2.3, metal, c, Vector3(0, 0, 90), 20)
		Build.torus(body, 1.18, 1.36, copper, n + Vector3(0.05, 0, 0), Vector3(0, 0, 90))
		Build.cyl(body, 1.12, 1.12, 0.05, glow, n + Vector3(-0.04, 0, 0), Vector3(0, 0, 90), 20)
	Build.box(body, Vector3(4.5, 3.2, 0.3), panel, Vector3(-17.6, HANGAR_H + 4.3, hz), Vector3(0, 0, 14))
	Build.box(body, Vector3(1.4, 0.5, 0.32), accent, Vector3(-18.6, HANGAR_H + 5.8, hz), Vector3(0, 0, 14))
	# Radiator panels on the spine.
	var top := AXIS_Y + RAD_Y
	for s in [-1.0, 1.0]:
		Build.box(body, Vector3(4.8, 0.12, 1.4), panel, Vector3(-3.2, top - 0.1, AXIS_Z + 0.9 * s), Vector3(9.0 * s, 0, 0))
		for k in 6:
			Build.box(body, Vector3(0.08, 0.06, 1.3), chrome, Vector3(-5.2 + k * 0.8, top - 0.02, AXIS_Z + 0.9 * s), Vector3(9.0 * s, 0, 0))

	# Antenna mount on top: sheared bracket and torn cable (a visible clue) running down the
	# north flank toward the ledge.
	Build.box(body, Vector3(1.6, 0.5, 1.6), copper, Vector3(2.0, top + 0.1, AXIS_Z))
	Build.box(body, Vector3(0.25, 0.9, 0.12), panel, Vector3(1.6, top + 0.6, AXIS_Z + 0.4), Vector3(0, 0, 25))
	Build.box(body, Vector3(0.25, 0.6, 0.12), panel, Vector3(2.4, top + 0.5, AXIS_Z - 0.4), Vector3(0, 0, -35))
	var cable := Mats.solid(Color(0.15, 0.15, 0.15), 0.7)
	var c1 := Vector3(3.2, 7.6, AXIS_Z - hull_half_width(7.6) - 0.05)
	var c2 := Vector3(4.2, 5.4, AXIS_Z - hull_half_width(5.4) - 0.05)
	Build.segment(body, Vector3(2.2, top + 0.35, AXIS_Z + 0.2), c1, 0.05, cable)
	Build.segment(body, c1, c2, 0.05, cable)

	# Landing legs: the ship came down belly first, so only the stubs show, and the nose leg
	# on the north side is buckled outward (a clue that it skidded).
	var legs := [Vector3(13.5, 0, 3.6), Vector3(13.5, 0, -5.0), Vector3(-6.5, 0, 3.6), Vector3(-6.5, 0, -5.0)]
	for i in legs.size():
		var s: float = signf(legs[i].z - AXIS_Z)
		var hip: Vector3 = legs[i] + Vector3(0, 1.9, 0)
		var foot: Vector3 = legs[i] + Vector3(0, 0.2, s * 1.4)
		if damaged and i == 1:
			foot = legs[i] + Vector3(1.6, 0.35, -1.6)
		var knee: Vector3 = hip.lerp(foot, 0.55)
		Build.box(body, Vector3(1.4, 0.8, 0.9), panel, hip + Vector3(0, 0.1, 0))
		Build.segment(body, hip, knee, 0.24, hull)
		Build.segment(body, knee, foot, 0.16, chrome)
		Build.cyl(body, 0.3, 0.3, 0.5, accent, knee)
		Build.cyl(body, 0.75, 0.95, 0.28, dark, foot - Vector3(0, 0.12, 0), Vector3.ZERO, 16)
		Build.cyl(body, 0.97, 0.97, 0.08, accent, foot - Vector3(0, 0.02, 0), Vector3.ZERO, 16)

	# Name and registry.
	for s in [-1.0, 1.0]:
		# On the clear stretch of hull between the hangar and the airlock, above the windows.
		var zn: float = AXIS_Z + s * (hull_half_width(6.4) + 0.04)
		var name_l := Build.label3d(body, "HALCYON-3", Vector3(-3.4, 6.4, zn), 130, Color(0.2, 0.22, 0.25), 0.008)
		name_l.outline_size = 0
		name_l.rotation_degrees = Vector3(-34.0 * s, 0.0 if s > 0 else 180.0, 0)
		var reg := Build.label3d(body, "H-3", Vector3(-17.4, HANGAR_H + 4.4, hz + 0.17 * s), 110, ACCENT, 0.008)
		reg.outline_size = 0
		reg.rotation_degrees = Vector3(0, 0.0 if s > 0 else 180.0, 0)
	if damaged:
		# Scorch streaks from the entry along the flanks and the hangar.
		var scorch := Mats.solid(Color(0.24, 0.2, 0.17), 1.0)
		for k in 6:
			var s2 := 1.0 if k % 2 == 0 else -1.0
			var y := 2.0 + 0.25 * k
			Build.box(body, Vector3(2.5 + k * 0.6, 0.2 + 0.08 * k, 0.06), scorch, Vector3(15.0 - k * 4.0, y, AXIS_Z + s2 * (hull_half_width(y) + 0.03)), Vector3(25.0 * s2, 0, 6))

	# The glass grow room against the south side of the forward fuselage.
	var grow := _greenhouse(body, hull, panel, copper, damaged)

	# Hull side door for the ramp: an airlock collar that stands proud of the belly
	# shield, with a lit interior and hazard-striped jambs.
	var door_glow := Build.box(root, Vector3(2.8, 2.3, 0.1), Mats.emissive(Color(0.95, 0.85, 0.65), 0.0), Vector3(3.0, 2.4, 4.47))
	Build.box(root, Vector3(3.9, 0.45, 0.75), hull, Vector3(3.0, 3.78, 4.47))
	Build.box(root, Vector3(3.6, 0.12, 0.8), copper, Vector3(3.0, 3.52, 4.51))
	for s in [-1.0, 1.0]:
		Build.box(root, Vector3(0.42, 2.75, 0.75), hull, Vector3(3.0 + 1.62 * s, 2.35, 4.47))
		Build.box(root, Vector3(0.1, 2.5, 0.78), accent, Vector3(3.0 + 1.38 * s, 2.3, 4.49))
		Build.box(root, Vector3(0.06, 2.2, 0.5), dark, Vector3(3.0 + 1.3 * s, 2.4, 4.35))
	name_plate(root, "AIRLOCK", Vector3(3.0, 3.8, 4.85), 2.0)
	var door_panel: Node3D = null
	if with_ramp:
		# A hatch slab that slides up into the collar (the exterior drives it as E-1 nears).
		door_panel = Node3D.new()
		door_panel.name = "Hatch"
		root.add_child(door_panel)
		door_panel.position = Vector3(3.0, 2.35, 4.65)
		Build.box(door_panel, Vector3(2.75, 2.25, 0.14), hull, Vector3.ZERO)
		Build.box(door_panel, Vector3(2.75, 0.2, 0.18), accent, Vector3(0, -0.98, 0.02))
		for k in 3:
			Build.box(door_panel, Vector3(2.3, 0.05, 0.17), panel, Vector3(0, -0.45 + k * 0.5, 0.02))
		Build.omni(root, Vector3(3.0, 2.6, 4.95), Color(1.0, 0.86, 0.62), 0.0, 5.0).name = "DoorLight"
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
		var flood := Build.spot(root, Vector3(3.0, 5.6, 5.4), Vector3(-75, 0, 0), Color(1.0, 0.88, 0.7), 3.0, 14.0, 40.0)
		lights.append(flood)
	var nav := Build.omni(body, Vector3(-18.0, HANGAR_H + 6.6, hz), Color(1.0, 0.25, 0.2), 1.0, 6.0)
	Build.sphere(body, 0.18, Mats.emissive(Color(1.0, 0.25, 0.2), 3.0), Vector3(-19.4, HANGAR_H + 6.15, hz), Vector3.ONE, 8)
	Build.merge_static(root, null, [door_glow, door_panel, lights, nav, ramp_node, glow, garage_door, grow])
	return {"root": root, "body": body, "door_glow": door_glow, "hatch": door_panel, "lights": lights, "nav": nav, "ramp": ramp_node, "engine_glow": glow, "garage": garage_door, "grow": grow}


## The hangar block: hull-white walls with panel bands, a copper strip, portholes, a belly
## skirt, and the stencils for what is inside (garage north, cargo hold south).
static func _hangar(body: Node3D, hull: Material, panel: Material, copper: Material, accent: Material, dark: Material, shield: Material) -> void:
	var r := HANGAR
	var cx := r.position.x + r.size.x * 0.5
	var cz := r.position.y + r.size.y * 0.5
	Build.box(body, Vector3(r.size.x, HANGAR_H, r.size.y), hull, Vector3(cx, HANGAR_H * 0.5, cz))
	Build.box(body, Vector3(r.size.x + 0.1, 1.0, r.size.y + 0.1), shield, Vector3(cx, 0.45, cz))
	# Chamfered roof edges.
	for s in [-1.0, 1.0]:
		Build.box(body, Vector3(r.size.x, 0.7, 0.9), hull, Vector3(cx, HANGAR_H - 0.05, cz + s * (r.size.y * 0.5 - 0.2)), Vector3(45.0 * s, 0, 0))
	Build.box(body, Vector3(r.size.x + 0.04, 0.12, r.size.y + 0.04), copper, Vector3(cx, HANGAR_H - 1.3, cz))
	for x in [-17.6, -14.4, -11.2]:
		Build.box(body, Vector3(0.06, HANGAR_H - 1.0, r.size.y + 0.04), panel, Vector3(x, HANGAR_H * 0.5 + 0.4, cz))
	# Collar where the hangar meets the fuselage.
	Build.cyl(body, RAD_Z + 0.25, RAD_Z + 0.25, 0.7, panel, Vector3(r.end.x + 0.05, AXIS_Y, AXIS_Z), Vector3(0, 0, 90), 40).scale = Vector3(RAD_Y / RAD_Z, 1, 1)
	var port := Mats.emissive(Color(1.0, 0.82, 0.55), 0.9)
	for s in [-1.0, 1.0]:
		var z: float = cz + s * (r.size.y * 0.5 + 0.03)
		for x in [-19.2, -17.2, -15.2]:
			Build.cyl(body, 0.32, 0.32, 0.08, port, Vector3(x, 4.6, z), Vector3(90, 0, 0), 12)
			Build.torus(body, 0.3, 0.42, panel, Vector3(x, 4.6, z), Vector3(90, 0, 0))
		for k in 5:
			Build.box(body, Vector3(0.5, 0.14, 0.06), accent, Vector3(-19.8 + k * 0.7, 1.4, z + 0.02 * s), Vector3(0, 0, 35))


## The grow room: a glass block with white ribs and a pitched glass roof, its grow lights
## glowing through. Returns the node (its light material is in meta "light").
static func _greenhouse(body: Node3D, hull: Material, panel: Material, copper: Material, damaged: bool) -> Node3D:
	var g := Node3D.new()
	g.name = "GrowRoom"
	body.add_child(g)
	var r := GREENHOUSE
	var cx := r.position.x + r.size.x * 0.5
	var cz := r.position.y + r.size.y * 0.5
	var h := 4.2
	var glass := Mats.glass(Color(0.7, 0.92, 0.85), 0.5)
	var light := Mats.emissive(Color(0.85, 0.55, 1.0), 0.4 if damaged else 1.2)
	g.set_meta("light", light)
	# Plinth, walls of glass and the pitched roof.
	Build.box(g, Vector3(r.size.x + 0.2, 0.6, r.size.y + 0.2), panel, Vector3(cx, 0.3, cz))
	Build.box(g, Vector3(r.size.x, h - 0.6, r.size.y), glass, Vector3(cx, 0.6 + (h - 0.6) * 0.5, cz))
	var pitch := 18.0
	var half := r.size.y * 0.5
	var rise := tan(deg_to_rad(pitch)) * half * 0.5
	Build.box(g, Vector3(r.size.x, 0.08, half * 1.06), glass, Vector3(cx, h + rise, cz + half * 0.5), Vector3(-pitch, 0, 0))
	# Ribs along the length and across, white like the hull.
	for k in 7:
		var x := r.position.x + r.size.x * float(k) / 6.0
		Build.box(g, Vector3(0.14, h - 0.6, 0.14), hull, Vector3(x, 0.6 + (h - 0.6) * 0.5, r.end.y))
		Build.box(g, Vector3(0.14, 0.14, half * 1.06), hull, Vector3(x, h + rise, cz + half * 0.5), Vector3(-pitch, 0, 0))
	Build.box(g, Vector3(r.size.x + 0.1, 0.16, 0.16), copper, Vector3(cx, h, r.end.y))
	Build.box(g, Vector3(0.14, h - 0.6, r.size.y), hull, Vector3(r.end.x, 0.6 + (h - 0.6) * 0.5, cz))
	# What shows through the glass: grow racks under violet light, green on the shelves.
	var leaf := Mats.solid(Color(0.3, 0.62, 0.32), 0.8)
	for row in 2:
		var z := r.position.y + 2.2 + row * 2.6
		Build.box(g, Vector3(r.size.x - 1.6, 0.1, 0.9), panel, Vector3(cx, 1.2, z))
		Build.box(g, Vector3(r.size.x - 1.6, 0.06, 0.9), light, Vector3(cx, 3.2, z))
		for k in 10:
			Build.sphere(g, 0.28, leaf, Vector3(r.position.x + 1.2 + k * 0.85, 1.45, z), Vector3(1.0, 0.6, 1.0), 8)
	Build.omni(g, Vector3(cx, 2.6, cz + 1.0), Color(0.85, 0.6, 1.0), 0.5 if damaged else 1.2, 9.0)
	name_plate(g, "GROW ROOM", Vector3(cx, h - 0.38, r.end.y + 0.1), 3.2)
	return g


## Garage door in the hangar's south wall (in the cargo hold, in line with the opening to the
## garage): hull-white jambs and lintel, hazard-striped edges, a lit bay behind, a roller
## shutter (meta "shutter"; the exterior rolls it up) and a short steel apron down to the sand.
static func _garage(root: Node3D, hull: Material, panel: Material, accent: Material, dark: Material, copper: Material) -> Node3D:
	var gx := GARAGE_DOOR.x
	var wz := GARAGE_DOOR.y
	var w := GARAGE_W
	var dh := 4.2
	var yellow := Mats.solid(Color(0.96, 0.78, 0.12), 0.6)
	var g := Node3D.new()
	g.name = "Garage"
	root.add_child(g)
	# Lit bay seen through the open door.
	Build.box(g, Vector3(w, dh, 0.1), Mats.emissive(Color(0.95, 0.85, 0.65), 0.35), Vector3(gx, dh * 0.5, wz + 0.08))
	Build.box(g, Vector3(w, 0.1, 0.6), Mats.solid(Color(0.35, 0.34, 0.33), 0.7), Vector3(gx, 0.1, wz + 0.4))
	# Collar: lintel, jambs and a copper band.
	Build.box(g, Vector3(w + 1.2, 0.7, 0.8), hull, Vector3(gx, dh + 0.35, wz + 0.4))
	Build.box(g, Vector3(w + 0.9, 0.14, 0.85), copper, Vector3(gx, dh - 0.02, wz + 0.42))
	for sd: float in [-1.0, 1.0]:
		Build.box(g, Vector3(0.6, dh, 0.8), hull, Vector3(gx + (w * 0.5 + 0.3) * sd, dh * 0.5, wz + 0.4))
		for k in 8:
			Build.box(g, Vector3(0.06, 0.32, 0.04), yellow if k % 2 == 0 else dark, Vector3(gx + (w * 0.5 + 0.06) * sd, 0.3 + k * 0.5, wz + 0.82), Vector3(0, 0, 35.0 * sd))
		Build.box(g, Vector3(0.18, 0.18, 0.12), dark, Vector3(gx + (w * 0.5 + 0.3) * sd, dh - 0.4, wz + 0.82))
	Build.box(g, Vector3(w + 1.2, 0.08, 0.06), accent, Vector3(gx, dh + 0.02, wz + 0.82))
	name_plate(g, "GARAGE", Vector3(gx, dh + 0.38, wz + 0.81), 2.4)
	var lamp := Mats.emissive(Color(1.0, 0.62, 0.1), 0.0)
	g.set_meta("lamp", lamp)
	for sd: float in [-1.0, 1.0]:
		Build.box(g, Vector3(0.14, 0.14, 0.04), lamp, Vector3(gx + (w * 0.5 + 0.3) * sd, dh - 0.4, wz + 0.9))
	# Steel apron down to the sand, ribbed.
	var top := Vector3(gx, 0.12, wz + 0.8)
	var foot := Vector3(gx, Terrain.height(gx, wz + 3.0) - 0.04, wz + 3.0)
	var ang := rad_to_deg(atan2(top.y - foot.y, foot.z - top.z))
	Build.box(g, Vector3(w, 0.12, top.distance_to(foot)), panel, (top + foot) * 0.5, Vector3(ang, 0, 0))
	for k in 5:
		Build.box(g, Vector3(w - 0.1, 0.04, 0.06), dark, top.lerp(foot, (k + 0.5) / 5.0) + Vector3(0, 0.07, 0), Vector3(ang, 0, 0))
	# The roller shutter: slats on a node the exterior moves up and squashes into its drum.
	var shutter := Node3D.new()
	shutter.name = "Shutter"
	shutter.position = Vector3(gx, dh * 0.5, wz + 0.72)
	g.add_child(shutter)
	Build.box(shutter, Vector3(w, dh, 0.08), hull, Vector3.ZERO)
	for k in 14:
		Build.box(shutter, Vector3(w - 0.05, 0.04, 0.1), panel, Vector3(0, -dh * 0.5 + 0.1 + k * 0.3, 0.02))
	Build.box(shutter, Vector3(w, 0.18, 0.12), accent, Vector3(0, -dh * 0.5 + 0.05, 0.02))
	g.set_meta("shutter", shutter)
	g.set_meta("shutter_y", dh * 0.5)
	g.set_meta("shutter_h", dh)
	return g


## A name plate flush on a south-facing wall: dark panel, thin light rim, white letters
## just in front, so it reads from the isometric camera and never floats in the air.
static func name_plate(parent: Node3D, text: String, pos: Vector3, w: float) -> void:
	Build.box(parent, Vector3(w + 0.08, 0.5, 0.03), Mats.solid(Color(0.9, 0.9, 0.88), 0.5), pos)
	Build.box(parent, Vector3(w, 0.42, 0.04), Mats.solid(Color(0.16, 0.17, 0.19), 0.6, 0.2), pos + Vector3(0, 0, 0.01))
	var l := Build.label3d(parent, text, pos + Vector3(0, 0, 0.04), 64, Color(0.96, 0.94, 0.9), 0.0055)
	l.outline_size = 0
