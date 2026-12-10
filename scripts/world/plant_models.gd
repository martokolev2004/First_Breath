class_name PlantModels
extends RefCounted
## Models of every plant species, shared by the beds outside, the nursery tray and the lab's
## plant catalogue. Each builder hangs one plant off `n`'s origin (ground at y = 0).
## st: "thriving", "seedling", "stressed", "recovering" or "dry"; night: the night pose
## (Dewfan folds, Shelterbrush huddles, Saltcress pulls in, Veilbloom and Glowmoss glow).

const DEWFAN := Color(0.46, 0.66, 0.42)
const BRUSH := Color(0.2, 0.44, 0.3)
const SALT := Color(0.62, 0.3, 0.36)
const MOSS := Color(0.16, 0.36, 0.32)
const DRY := Color(0.56, 0.47, 0.3)
const STRESSED := Color(0.66, 0.62, 0.34)

## How much each species nods in the wind.
const SWAY := {"dewfan": 0.07, "brush": 0.025, "veil": 0.1, "saltcress": 0.03, "glowmoss": 0.0}

## What the lab's catalogue says about each species: a working name, the foundation line's
## Latin name, a one-line description and its traits (short, for the catalogue panel).
const INFO := {
	"dewfan": {"latin": "Cerafolia roris",
		"what": "A rosette of broad grey-green leaves that drinks the morning dew.",
		"traits": ["Tough: the first to try on new ground", "Folds its leaves shut in glare and at night", "Spreads on its own", "Water: low · Wind: takes a lot"]},
	"brush": {"latin": "Stratofrutex lenis",
		"what": "A low, dense mound of small clumps and wiry twigs.",
		"traits": ["Breaks the wind for the plants behind it", "Huddles lower on cold nights", "Spreads on its own", "Water: needs damp ground · Wind: medium"]},
	"veil": {"latin": "Campanula velata",
		"what": "A slender stem with a pale bell that glows faintly.",
		"traits": ["Rare and slow: never spreads", "Glows brighter at night", "Needs shelter and steady water", "Water: steady · Wind: little"]},
	"saltcress": {"latin": "Halocrassa nivea",
		"what": "Fleshy red fingers tipped with white salt crystals.",
		"traits": ["Lives on dry, salty, open ground", "Pushes salt out through its tips", "Pulls its fingers in at night", "Water: very low · Wind: takes the most"]},
	"glowmoss": {"latin": "Bryolux humida",
		"what": "A soft teal cushion speckled with points of light.",
		"traits": ["Carpets damp ground fast", "Its specks glow at night", "Keeps the soil moist for its neighbours", "Water: medium · Wind: some"]},
}


static func tint(base: Color, st: String) -> Color:
	match st:
		"dry":
			return DRY
		"stressed":
			return base.lerp(STRESSED, 0.65)
		"recovering":
			return base.lerp(STRESSED, 0.3)
		"seedling":
			return base.lerp(DRY, 0.35)
	return base


## Builds species k on n. folded: Dewfan's shut pose (night, glare or seedling).
static func build(k: String, n: Node3D, st: String, night: bool, rng: RandomNumberGenerator, folded := false) -> void:
	match k:
		"dewfan":
			dewfan(n, st, folded or night or st == "seedling", rng)
		"brush":
			brush(n, st, rng)
		"veil":
			veil(n, st, night)
		"saltcress":
			saltcress(n, st, night, rng)
		"glowmoss":
			glowmoss(n, st, night, rng)


## Leaf: a tapered ellipsoid with a darker midrib, hung from `parent`'s origin along +y.
static func leaf(parent: Node3D, length: float, width: float, col: Color) -> void:
	Build.sphere(parent, 0.5, Mats.solid(col, 0.7), Vector3(0, length * 0.5, 0), Vector3(width, length, width * 0.18), 10)
	Build.box(parent, Vector3(0.012, length * 0.9, 0.012), Mats.solid(col.darkened(0.3), 0.8), Vector3(0, length * 0.48, width * 0.05))


## Dewfan: a rosette of broad, arching grey-green leaves. In harsh light it folds shut.
static func dewfan(n: Node3D, st: String, folded: bool, rng: RandomNumberGenerator) -> void:
	var col := tint(DEWFAN, st)
	var leaves := 7 + rng.randi() % 3
	for i in leaves:
		var a := TAU * float(i) / leaves + rng.randf_range(-0.2, 0.2)
		var tilt := 14.0 if folded else (rng.randf_range(48.0, 62.0) if st != "dry" else 80.0)
		var yaw := Node3D.new()
		yaw.rotation.y = a
		n.add_child(yaw)
		var arm := Node3D.new()
		arm.rotation_degrees = Vector3(tilt, 0, 0)
		yaw.add_child(arm)
		leaf(arm, rng.randf_range(0.42, 0.56), 0.2, col.lightened(rng.randf_range(-0.05, 0.12)))
	# A short inner whorl of young leaves.
	for i in 3:
		var yaw2 := Node3D.new()
		yaw2.rotation.y = TAU * i / 3.0 + 0.5
		n.add_child(yaw2)
		var arm2 := Node3D.new()
		arm2.rotation_degrees = Vector3(18.0, 0, 0)
		yaw2.add_child(arm2)
		leaf(arm2, 0.26, 0.13, col.lightened(0.18))
	Build.sphere(n, 0.07, Mats.solid(Color(0.36, 0.3, 0.22), 0.9), Vector3(0, 0.02, 0), Vector3(1, 0.5, 1), 8)


## Shelterbrush: a low, dense mound of small rounded clumps with wiry twigs poking out.
static func brush(n: Node3D, st: String, rng: RandomNumberGenerator) -> void:
	var col := tint(BRUSH, st)
	var blobs := 9 + rng.randi() % 4
	for i in blobs:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * 0.38
		var r := rng.randf_range(0.13, 0.22) * (1.0 - d * 0.6)
		var y := 0.1 + (0.38 - d) * 0.55 + rng.randf() * 0.05
		var c := col.lightened(rng.randf_range(-0.06, 0.16) + (y - 0.1) * 0.25)
		Build.sphere(n, r, Mats.solid(c, 0.95), Vector3(cos(a) * d, y, sin(a) * d), Vector3(1.0, 0.8, 1.0), 8)
	var twig := Mats.solid(col.darkened(0.45).lerp(Color(0.4, 0.32, 0.22), 0.4), 0.9)
	for i in 7:
		var a := TAU * i / 7.0 + rng.randf()
		var tip := Vector3(cos(a) * rng.randf_range(0.35, 0.55), rng.randf_range(0.3, 0.55), sin(a) * rng.randf_range(0.35, 0.55))
		Build.segment(n, Vector3(cos(a) * 0.12, 0.12, sin(a) * 0.12), tip, 0.01, twig)
		Build.sphere(n, 0.025, Mats.solid(Color(0.85, 0.78, 0.45), 0.8), tip, Vector3.ONE, 5)


## Veilbloom: a slender curved stem, two leaves and a pale drooping bell that glows faintly.
static func veil(n: Node3D, st: String, night := false) -> void:
	var stem := Mats.solid(tint(Color(0.42, 0.58, 0.48), st), 0.7)
	var p0 := Vector3(0, 0, 0)
	var p1 := Vector3(0.03, 0.45, 0)
	var p2 := Vector3(0.12, 0.82, 0)
	var p3 := Vector3(0.2, 0.88, 0)
	Build.segment(n, p0, p1, 0.03, stem)
	Build.segment(n, p1, p2, 0.025, stem)
	Build.segment(n, p2, p3, 0.02, stem)
	for s2 in [-1.0, 1.0]:
		var lf := Node3D.new()
		lf.position = Vector3(0.0, 0.18 + (0.1 if s2 > 0 else 0.0), 0)
		lf.rotation_degrees = Vector3(0, 90.0 * s2, 55.0 * s2)
		n.add_child(lf)
		leaf(lf, 0.34, 0.14, tint(Color(0.4, 0.6, 0.45), st))
	var glow := (0.55 if st == "thriving" else 0.18) * (2.2 if night else 1.0)
	var bell := Mats.emissive(Color(0.9, 0.95, 1.0), glow)
	Build.sphere(n, 0.15, bell, p3 + Vector3(0.02, -0.1, 0), Vector3(1.0, 1.25, 1.0), 12)
	Build.sphere(n, 0.1, Mats.emissive(Color(0.7, 0.9, 1.0), glow * 1.6), p3 + Vector3(0.02, -0.2, 0), Vector3(1.0, 0.5, 1.0), 10)
	Build.omni(n, p3 + Vector3(0, -0.1, 0), Color(0.75, 0.9, 1.0), 0.25, 2.5)


## Saltcress: a tuft of fleshy red fingers, each tipped with a white bead of salt. At night
## the fingers pull in close and the beads frost over.
static func saltcress(n: Node3D, st: String, night: bool, rng: RandomNumberGenerator) -> void:
	var col := tint(SALT, st)
	var salt := Mats.solid(Color(0.96, 0.95, 0.92), 0.35, 0.1)
	var count := 9 + rng.randi() % 4
	for i in count:
		var a := TAU * float(i) / count + rng.randf_range(-0.25, 0.25)
		var lean := rng.randf_range(10.0, 22.0) if night else rng.randf_range(26.0, 44.0)
		var length := rng.randf_range(0.22, 0.38) * (0.6 if st == "seedling" else 1.0)
		var yaw := Node3D.new()
		yaw.rotation.y = a
		n.add_child(yaw)
		var arm := Node3D.new()
		arm.rotation_degrees = Vector3(lean, 0, 0)
		yaw.add_child(arm)
		var c := col.lightened(rng.randf_range(-0.08, 0.14))
		var cap := CapsuleMesh.new()
		cap.radius = 0.035
		cap.height = length
		cap.radial_segments = 8
		cap.rings = 2
		Build.mesh_instance(arm, cap, Mats.solid(c, 0.55), Vector3(0, length * 0.5, 0))
		if st != "dry":
			Build.sphere(arm, 0.032 if not night else 0.04, salt, Vector3(0, length + 0.01, 0), Vector3.ONE, 6)
	Build.sphere(n, 0.08, Mats.solid(col.darkened(0.35), 0.8), Vector3(0, 0.02, 0), Vector3(1, 0.45, 1), 8)


## Glowmoss: a low teal cushion of rounded lobes, speckled with tiny points of light that
## barely show by day and glow at night.
static func glowmoss(n: Node3D, st: String, night: bool, rng: RandomNumberGenerator) -> void:
	var col := tint(MOSS, st)
	var lobes := 6 + rng.randi() % 3
	for i in lobes:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * 0.34
		var r := rng.randf_range(0.14, 0.22)
		Build.sphere(n, r, Mats.solid(col.lightened(rng.randf_range(-0.05, 0.12)), 0.95), Vector3(cos(a) * d, r * 0.3, sin(a) * d), Vector3(1.0, 0.45, 1.0), 10)
	var lit := st in ["thriving", "recovering"]
	var e := (2.4 if night else 0.35) * (1.0 if lit else 0.3)
	var speck := Mats.emissive(Color(0.45, 1.0, 0.8), e)
	for i in 18:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * 0.42
		Build.sphere(n, 0.018, speck, Vector3(cos(a) * d, 0.09 + rng.randf() * 0.04, sin(a) * d), Vector3.ONE, 4)
	if night and lit:
		Build.omni(n, Vector3(0, 0.3, 0), Color(0.45, 1.0, 0.8), 0.3, 2.0)
