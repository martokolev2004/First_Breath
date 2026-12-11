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
const SWAY := {"dewfan": 0.07, "brush": 0.025, "veil": 0.1, "saltcress": 0.03, "glowmoss": 0.0,
	"parasol": 0.012, "spire": 0.008, "glassgrass": 0.09, "shadefern": 0.05, "hushcap": 0.0, "mirrorleaf": 0.02, "stiltpalm": 0.006}
## Trees: one model is a whole tree (a few metres tall at full size).
const TREES := ["parasol", "spire", "stiltpalm"]
## The Stiltpalm's full height (metres, at scale 1).
const PALM_H := 14.0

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
	"parasol": {"latin": "Umbraculum latum",
		"what": "A low tree with a wide, flat teal crown and hanging tassels.",
		"traits": ["Tree: needs a planting pit at a grove", "Its shade cools and dampens the ground", "Tassels glow softly at night", "Water: damp ground · Wind: medium"]},
	"spire": {"latin": "Columnaris ventifrangens",
		"what": "A tall, narrow tree of stacked dark tiers on a rust-red trunk.",
		"traits": ["Tree: needs a planting pit at a grove", "A living windbreak for its grove and neighbours", "Amber buds along the tiers", "Water: medium · Wind: takes a lot"]},
	"glassgrass": {"latin": "Vitrigramen indigenum",
		"what": "Clear, glassy blades that ring faintly in the wind. Native.",
		"traits": ["Was here first: woken by lake water", "Spreads on its own, fast, to damp ground", "Catches the light; glints at dawn", "Water: low · Wind: takes a lot"]},
	"shadefern": {"latin": "Umbrifilix plumosa",
		"what": "Arching emerald fronds that unroll only in shade.",
		"traits": ["Understorey: grows only under a grown tree", "Spreads under the canopy", "Curls its fronds at night", "Water: medium · Wind: little"]},
	"mirrorleaf": {"latin": "Specularia natans",
		"what": "Round silver-teal leaves that float flat on the water, with a pale spike above.",
		"traits": ["Water plant: plant it anywhere in the shallows", "Spreads along the shore on its own", "Leaves mirror the sky; the spike glows at night", "Water: lives in it · Wind: takes a lot"]},
	"stiltpalm": {"latin": "Arenipalma altissima",
		"what": "A palm on stilt roots: a ringed, wandering violet trunk and drooping teal-to-rose fronds.",
		"traits": ["No pit, no drip line: plant it in bare sand", "Keeps growing for weeks, up to about 14 m", "Seed lanterns glow at night; drops seeds round itself", "Water: almost none · Wind: takes any"]},
	"hushcap": {"latin": "Silentipileus pallidus",
		"what": "Pale lavender caps on soft stems, gills faintly lit beneath.",
		"traits": ["Understorey: grows only under a grown tree", "Gills glow at night", "Feeds on fallen Parasol tassels", "Water: low · Wind: some"]},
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
	var first := n.get_child_count()
	_build_parts(k, n, st, night, rng, folded)
	bake(n, first)


## The shared material for baked plant parts: colour comes from the vertices.
static var _vc_mats := {}


## Merges the many small part meshes hung off `n` (from child index `first` on) into a few
## meshes: one per plain material look (roughness, metal), colour baked into the vertices,
## and one per special material (glowing, see-through). A plant model is dozens of parts;
## drawn one by one, a valley full of them is thousands of draw calls a frame.
static func bake(n: Node3D, first := 0) -> void:
	var parts: Array = []  # [MeshInstance3D, Transform3D relative to n]
	var kids := n.get_children().slice(first)
	for c in kids:
		_collect(c, Transform3D.IDENTITY, parts)
	if parts.size() < 2:
		return
	var groups := {}  # key -> {mat, v, nr, col, idx}
	for e: Array in parts:
		var mi: MeshInstance3D = e[0]
		var xf: Transform3D = e[1]
		var nb := xf.basis.inverse().transposed()
		for s in mi.mesh.get_surface_count():
			var mat: Material = mi.material_override if mi.material_override != null else mi.mesh.surface_get_material(s)
			var key: String
			var col := Color.WHITE
			var sm := mat as StandardMaterial3D
			if sm != null and not sm.emission_enabled and sm.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED \
					and sm.albedo_texture == null and sm.cull_mode == BaseMaterial3D.CULL_BACK:
				key = "vc%.2f_%.2f" % [sm.roughness, sm.metallic]
				col = sm.albedo_color
				if not _vc_mats.has(key):
					var vm := StandardMaterial3D.new()
					vm.vertex_color_use_as_albedo = true
					vm.vertex_color_is_srgb = true
					vm.roughness = sm.roughness
					vm.metallic = sm.metallic
					_vc_mats[key] = vm
				mat = _vc_mats[key]
			else:
				key = "m%d" % mat.get_instance_id() if mat != null else "none"
			if not groups.has(key):
				groups[key] = {"mat": mat, "v": PackedVector3Array(), "nr": PackedVector3Array(), "col": PackedColorArray(), "idx": PackedInt32Array()}
			var g: Dictionary = groups[key]
			var arr := mi.mesh.surface_get_arrays(s)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			var base: int = (g["v"] as PackedVector3Array).size()
			var gv: PackedVector3Array = g["v"]
			var gn: PackedVector3Array = g["nr"]
			var gc: PackedColorArray = g["col"]
			var gi: PackedInt32Array = g["idx"]
			for i in vs.size():
				gv.append(xf * vs[i])
				gn.append((nb * ns[i]).normalized() if i < ns.size() else Vector3.UP)
				gc.append(col)
			if arr[Mesh.ARRAY_INDEX] != null:
				for ix: int in arr[Mesh.ARRAY_INDEX]:
					gi.append(base + ix)
			else:
				for i in vs.size():
					gi.append(base + i)
			g["v"] = gv
			g["nr"] = gn
			g["col"] = gc
			g["idx"] = gi
	for e: Array in parts:
		if is_instance_valid(e[0]):
			(e[0] as Node).free()
	for c in kids:
		if is_instance_valid(c) and c.get_child_count() == 0 and not (c is VisualInstance3D):
			c.free()
	for key: String in groups:
		var g: Dictionary = groups[key]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = g["v"]
		arr[Mesh.ARRAY_NORMAL] = g["nr"]
		arr[Mesh.ARRAY_COLOR] = g["col"]
		arr[Mesh.ARRAY_INDEX] = g["idx"]
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var out := MeshInstance3D.new()
		out.mesh = am
		out.material_override = g["mat"]
		n.add_child(out)


static func _collect(c: Node, parent_xf: Transform3D, parts: Array) -> void:
	if not (c is Node3D):
		return
	var xf := parent_xf * (c as Node3D).transform
	if c is MeshInstance3D and (c as MeshInstance3D).mesh != null and (c as MeshInstance3D).visible:
		parts.append([c, xf])
	for cc in c.get_children():
		_collect(cc, xf, parts)


static func _build_parts(k: String, n: Node3D, st: String, night: bool, rng: RandomNumberGenerator, folded := false) -> void:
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
		"parasol":
			parasol(n, st, night, rng)
		"spire":
			spire(n, st, night, rng)
		"glassgrass":
			glassgrass(n, st, night, rng)
		"shadefern":
			shadefern(n, st, night, rng)
		"hushcap":
			hushcap(n, st, night, rng)
		"mirrorleaf":
			mirrorleaf(n, st, night, rng)
		"stiltpalm":
			stiltpalm(n, st, night, rng)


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


const PARASOL := Color(0.15, 0.44, 0.47)
const SPIRE := Color(0.12, 0.33, 0.27)
const FERN := Color(0.16, 0.5, 0.3)


## Parasol: a short, leaning grey-violet trunk that forks into a wide, flat crown of
## overlapping teal pads, with tassels hanging from the rim (they glow at night).
static func parasol(n: Node3D, st: String, night: bool, rng: RandomNumberGenerator) -> void:
	var bark := Mats.solid(Color(0.42, 0.38, 0.44), 0.9)
	var col := tint(PARASOL, st)
	var lean := Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25))
	var fork := Vector3(0, 1.9, 0) + lean
	Build.cyl(n, 0.16, 0.26, 0.5, bark, Vector3(0, 0.25, 0), Vector3.ZERO, 8)
	Build.segment(n, Vector3(0, 0.3, 0), fork, 0.17, bark)
	var crown_y := 2.75
	var arms := 5
	var rims: Array[Vector3] = []
	for i in arms:
		var a := TAU * i / arms + rng.randf_range(-0.2, 0.2)
		var tip := Vector3(cos(a) * 1.5, crown_y - 0.15, sin(a) * 1.5) + lean * 0.5
		Build.segment(n, fork, tip, 0.08, bark)
		rims.append(tip)
	# The crown: a broad flat pad with smaller pads round its rim, darker underneath.
	var dry := st == "dry"
	var pad := Mats.solid(col, 0.85)
	var under := Mats.solid(col.darkened(0.45), 0.9)
	var centre := Vector3(0, crown_y, 0) + lean * 0.5
	Build.sphere(n, 1.0, under, centre + Vector3(0, -0.12, 0), Vector3(2.3, 0.22, 2.3), 18)
	Build.sphere(n, 1.0, pad, centre, Vector3(2.2, 0.32, 2.2) * (0.85 if dry else 1.0), 18)
	for i in 8:
		var a := TAU * i / 8.0 + rng.randf() * 0.3
		var d := rng.randf_range(1.5, 2.1)
		var q := centre + Vector3(cos(a) * d, rng.randf_range(-0.05, 0.12), sin(a) * d)
		Build.sphere(n, 1.0, Mats.solid(col.lightened(rng.randf_range(-0.04, 0.12)), 0.85), q, Vector3(0.9, 0.22, 0.9), 12)
	Build.sphere(n, 1.0, Mats.solid(col.lightened(0.1), 0.8), centre + Vector3(0, 0.2, 0), Vector3(1.2, 0.18, 1.2), 14)
	# Tassels.
	if dry:
		return
	var lit := Mats.emissive(Color(0.75, 1.0, 0.85), 2.2 if night else 0.25)
	var cord := Mats.solid(col.darkened(0.2), 0.9)
	for i in 14:
		var a := TAU * i / 14.0 + rng.randf() * 0.2
		var d := rng.randf_range(1.9, 2.3)
		var top := centre + Vector3(cos(a) * d, -0.1, sin(a) * d)
		var drop := rng.randf_range(0.5, 0.9)
		Build.segment(n, top, top + Vector3(0, -drop, 0), 0.015, cord)
		Build.sphere(n, 0.06, lit, top + Vector3(0, -drop - 0.04, 0), Vector3(1, 1.4, 1), 6)
	if night:
		Build.omni(n, centre + Vector3(0, -0.6, 0), Color(0.7, 1.0, 0.85), 0.5, 5.0)


## Spire: a tall, tapering rust-red trunk carrying stacked tiers of dark foliage that narrow
## to a point, with amber buds along the tiers.
static func spire(n: Node3D, st: String, night: bool, rng: RandomNumberGenerator) -> void:
	var bark := Mats.solid(Color(0.55, 0.26, 0.18), 0.85)
	var col := tint(SPIRE, st)
	var h := 6.2
	Build.cyl(n, 0.07, 0.24, h, bark, Vector3(0, h * 0.5, 0), Vector3.ZERO, 8)
	var tiers := 7
	var bud := Mats.emissive(Color(1.0, 0.7, 0.3), 1.6 if night else 0.4)
	for i in tiers:
		var t := float(i) / (tiers - 1)
		var y := 1.3 + t * (h - 1.5)
		var r := lerpf(1.05, 0.25, t) * (0.8 if st == "dry" else 1.0)
		var c := col.lightened(0.02 + t * 0.14 + rng.randf_range(-0.03, 0.03))
		# Each tier a little lopsided, so the column does not read as a stack of plates.
		var off := Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12))
		Build.sphere(n, 1.0, Mats.solid(c, 0.9), Vector3(0, y, 0) + off, Vector3(r * rng.randf_range(0.9, 1.1), 0.46 + 0.12 * (1.0 - t), r * rng.randf_range(0.9, 1.1)), 12)
		Build.sphere(n, 1.0, Mats.solid(c.darkened(0.35), 0.95), Vector3(0, y - 0.18, 0), Vector3(r * 0.92, 0.2, r * 0.92), 10)
		if st != "dry":
			for k in 3:
				var a := TAU * k / 3.0 + i * 0.9
				Build.sphere(n, 0.05, bud, Vector3(cos(a) * r * 0.9, y + 0.05, sin(a) * r * 0.9), Vector3.ONE, 5)
	Build.sphere(n, 0.12, Mats.solid(col.lightened(0.25), 0.8), Vector3(0, h + 0.1, 0), Vector3(1, 2.2, 1), 8)
	# Root flare.
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		Build.segment(n, Vector3(0, 0.35, 0), Vector3(cos(a) * 0.55, 0.0, sin(a) * 0.55), 0.07, bark)


## Glassgrass: a tuft of thin clear blades, leaning out; they catch the light, and glint
## faint cyan at night.
static func glassgrass(n: Node3D, st: String, night: bool, rng: RandomNumberGenerator) -> void:
	var clear := Mats.glass(Color(0.62, 0.92, 0.8).lerp(Color(0.7, 0.62, 0.45), 0.6 if st == "dry" else 0.0), 0.72)
	clear.emission_enabled = true
	clear.emission = Color(0.5, 0.95, 1.0)
	clear.emission_energy_multiplier = 0.9 if night else 0.12
	var blades := 16 + rng.randi() % 6
	for i in blades:
		var a := rng.randf() * TAU
		var lean := rng.randf_range(8.0, 34.0)
		var length := rng.randf_range(0.35, 0.6) * (0.55 if st == "seedling" else 1.0)
		var yaw := Node3D.new()
		yaw.rotation.y = a
		yaw.position = Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12))
		n.add_child(yaw)
		var arm := Node3D.new()
		arm.rotation_degrees = Vector3(lean, 0, 0)
		yaw.add_child(arm)
		var pm := PrismMesh.new()
		pm.size = Vector3(0.035, length, 0.008)
		Build.mesh_instance(arm, pm, clear, Vector3(0, length * 0.5, 0))
	Build.sphere(n, 0.09, Mats.solid(Color(0.5, 0.56, 0.5), 0.6), Vector3(0, 0.02, 0), Vector3(1, 0.4, 1), 8)


## Shadefern: arching fronds of paired leaflets; at night they curl in toward the crown.
static func shadefern(n: Node3D, st: String, night: bool, rng: RandomNumberGenerator) -> void:
	var col := tint(FERN, st)
	var fronds := 6 + rng.randi() % 3
	for i in fronds:
		var yaw := Node3D.new()
		yaw.rotation.y = TAU * i / fronds + rng.randf_range(-0.2, 0.2)
		n.add_child(yaw)
		var arm := Node3D.new()
		arm.rotation_degrees = Vector3(20.0 if night else rng.randf_range(42.0, 58.0), 0, 0)
		yaw.add_child(arm)
		var length := rng.randf_range(0.55, 0.8)
		var rib := Mats.solid(col.darkened(0.3), 0.8)
		Build.box(arm, Vector3(0.015, length, 0.015), rib, Vector3(0, length * 0.5, 0))
		var leaflets := 7
		for k in leaflets:
			var t := float(k + 1) / (leaflets + 1)
			var w := 0.14 * (1.0 - t * 0.7)
			for s2 in [-1.0, 1.0]:
				var lf := Node3D.new()
				lf.position = Vector3(0, length * t, 0)
				lf.rotation_degrees = Vector3(0, 0, 70.0 * s2)
				arm.add_child(lf)
				Build.sphere(lf, 0.5, Mats.solid(col.lightened(t * 0.15), 0.8), Vector3(0, w * 0.5, 0), Vector3(0.05, w, 0.02), 6)


## Hushcap: a cluster of pale lavender caps on soft stems; their gills glow at night.
static func hushcap(n: Node3D, st: String, night: bool, rng: RandomNumberGenerator) -> void:
	var cap := Mats.solid(tint(Color(0.78, 0.72, 0.86), st), 0.6)
	var stem := Mats.solid(Color(0.9, 0.88, 0.82), 0.7)
	var gill := Mats.emissive(Color(0.75, 0.6, 1.0), 1.8 if night else 0.15)
	var count := 3 + rng.randi() % 3
	for i in count:
		var a := rng.randf() * TAU
		var d := 0.0 if i == 0 else rng.randf_range(0.12, 0.3)
		var h := rng.randf_range(0.18, 0.34) * (0.6 if st == "seedling" else 1.0)
		var r := rng.randf_range(0.09, 0.16)
		var base := Vector3(cos(a) * d, 0, sin(a) * d)
		Build.cyl(n, 0.025, 0.035, h, stem, base + Vector3(0, h * 0.5, 0), Vector3.ZERO, 6)
		Build.sphere(n, r, cap, base + Vector3(0, h + r * 0.15, 0), Vector3(1, 0.5, 1), 10)
		Build.cyl(n, r * 0.9, r * 0.3, 0.03, gill, base + Vector3(0, h - 0.01, 0), Vector3.ZERO, 10)
	if night and st in ["thriving", "recovering"]:
		Build.omni(n, Vector3(0, 0.25, 0), Color(0.75, 0.6, 1.0), 0.25, 1.6)


## Mirrorleaf: a raft of round, flat leaves on the water, each with a slit to its centre,
## silvered on top so they mirror the sky; a pale spike stands up from the middle and
## glows at night.
static func mirrorleaf(n: Node3D, st: String, night: bool, rng: RandomNumberGenerator) -> void:
	var top := tint(Color(0.5, 0.72, 0.68), st)
	var leaf_mat := Mats.solid(top, 0.18, 0.55)
	var rim := Mats.solid(top.darkened(0.35), 0.6)
	var leaves := 4 + rng.randi() % 4
	for i in leaves:
		var a := TAU * i / leaves + rng.randf_range(-0.3, 0.3)
		var d := 0.0 if i == 0 else rng.randf_range(0.16, 0.34)
		var r := rng.randf_range(0.11, 0.19) * (0.6 if st == "seedling" else 1.0)
		var holder := Node3D.new()
		holder.position = Vector3(cos(a) * d, 0.0, sin(a) * d)
		holder.rotation.y = rng.randf() * TAU
		n.add_child(holder)
		Build.cyl(holder, r, r, 0.012, leaf_mat, Vector3.ZERO, Vector3.ZERO, 16)
		Build.cyl(holder, r * 1.02, r * 1.02, 0.006, rim, Vector3(0, -0.006, 0), Vector3.ZERO, 16)
		# The notch: a thin dark wedge from the rim to the centre.
		Build.box(holder, Vector3(0.012, 0.014, r), rim, Vector3(0, 0.001, r * 0.5))
	var spike := Mats.solid(Color(0.92, 0.95, 0.88), 0.5)
	spike.emission_enabled = true
	spike.emission = Color(0.75, 1.0, 0.9)
	spike.emission_energy_multiplier = 1.4 if night else 0.1
	if st != "seedling":
		Build.cyl(n, 0.012, 0.016, 0.22, Mats.solid(top.darkened(0.2), 0.7), Vector3(0, 0.11, 0), Vector3.ZERO, 6)
		Build.sphere(n, 0.035, spike, Vector3(0, 0.24, 0), Vector3(0.8, 1.6, 0.8), 8)


## Stiltpalm: a desert palm from the dune-world line. It stands on a cage of stilt roots;
## its ringed violet trunk wanders up in a slow S; a stray tuft sprouts halfway; the crown
## is long drooping fronds, teal at the base fading to rose at the tips, a twisted spike in
## the middle and seed lanterns hanging under it that glow at night.
static func stiltpalm(n: Node3D, st: String, night: bool, rng: RandomNumberGenerator) -> void:
	var dry := st == "dry"
	var bark := Mats.solid(Color(0.6, 0.52, 0.66).lerp(DRY, 0.5 if dry else 0.0), 0.8)
	var ring := Mats.solid(Color(0.34, 0.27, 0.42), 0.85)
	var h := PALM_H
	var segs := 11
	var ph := rng.randf() * TAU
	var lean := rng.randf_range(0.5, 0.9)
	var pts: Array[Vector3] = []
	for i in segs + 1:
		var t := float(i) / segs
		pts.append(Vector3(sin(t * 2.4 + ph) * lean * t, h * t, cos(t * 1.7 + ph) * lean * 0.7 * t))
	# Stilt roots: five slanted props from a metre up the trunk down into the sand.
	for k in 5:
		var a := TAU * k / 5.0 + rng.randf_range(-0.2, 0.2)
		var foot := Vector3(cos(a) * 1.05, -0.05, sin(a) * 1.05)
		Build.segment(n, Vector3(0, 1.25, 0), foot, 0.075, bark)
		Build.sphere(n, 0.12, ring, foot + Vector3(0, 0.04, 0), Vector3(1, 0.5, 1), 6)
	# The trunk: ringed segments, swelling a little between the rings, thinning upward.
	for i in segs:
		var a2 := pts[i]
		var b2 := pts[i + 1]
		var r := lerpf(0.3, 0.16, float(i) / segs)
		Build.segment(n, a2, b2, r, bark)
		Build.sphere(n, r * 1.22, ring, b2, Vector3(1, 0.32, 1), 10)
	# The odd one: a little tuft of fronds two-thirds of the way up, off to one side.
	var mid := pts[int(segs * 0.62)]
	_palm_fronds(n, mid, 3, 1.1, rng.randf() * TAU, st, rng)
	# Crown.
	var top := pts[segs]
	Build.sphere(n, 0.36, ring, top, Vector3(1, 0.7, 1), 10)
	_palm_fronds(n, top + Vector3(0, 0.1, 0), 9, 4.2, rng.randf() * TAU, st, rng)
	if not dry:
		# A twisted spike out of the crown.
		var spike := Mats.solid(Color(0.86, 0.72, 0.82), 0.6)
		var prev := top
		for i in 6:
			var t := float(i + 1) / 6.0
			var q := top + Vector3(sin(t * 6.0) * 0.12, t * 1.6, cos(t * 6.0) * 0.12)
			Build.segment(n, prev, q, lerpf(0.08, 0.02, t), spike)
			prev = q
		# Seed lanterns on thin stalks under the crown.
		var glow := Mats.emissive(Color(1.0, 0.62, 0.35) if rng.randf() < 0.5 else Color(0.45, 0.95, 1.0), 2.2 if night else 0.35)
		var stalk := Mats.solid(Color(0.4, 0.3, 0.36), 0.8)
		for k in 5:
			var a3 := TAU * k / 5.0 + rng.randf_range(-0.3, 0.3)
			var hang := top + Vector3(cos(a3) * 0.7, -rng.randf_range(0.7, 1.3), sin(a3) * 0.7)
			Build.segment(n, top + Vector3(cos(a3) * 0.25, -0.1, sin(a3) * 0.25), hang, 0.015, stalk)
			Build.sphere(n, 0.15, glow, hang, Vector3(1, 1.3, 1), 8)


## A whorl of drooping fronds at `at`: each a chain of blades bending further down toward
## the tip, colour running from teal to rose.
static func _palm_fronds(n: Node3D, at: Vector3, count: int, length: float, a0: float, st: String, rng: RandomNumberGenerator) -> void:
	var dry := st == "dry"
	var base_c := Color(0.16, 0.58, 0.54)
	var tip_c := Color(0.86, 0.42, 0.62)
	var parts := 5
	for i in count:
		var a := a0 + TAU * i / count + rng.randf_range(-0.15, 0.15)
		var elev := deg_to_rad(rng.randf_range(38.0, 58.0)) - (0.5 if dry else 0.0)
		var droop := deg_to_rad(rng.randf_range(20.0, 28.0)) + (0.15 if dry else 0.0)
		var p := at
		var seg := length / parts
		for k in parts:
			var e := elev - droop * k
			var dir := Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e))
			var q := p + dir * seg
			var t := float(k) / (parts - 1)
			var c := base_c.lerp(tip_c, t)
			if dry:
				c = DRY.lerp(Color(0.45, 0.35, 0.25), t)
			elif st == "stressed":
				c = c.lerp(STRESSED, 0.5)
			var piv := Node3D.new()
			piv.position = (p + q) * 0.5
			piv.basis = Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)
			n.add_child(piv)
			var w := lerpf(0.55, 0.25, t) * (length / 4.2 + 0.4) * 0.75
			Build.sphere(piv, 0.5, Mats.solid(c, 0.7), Vector3.ZERO, Vector3(w, 0.05, seg * 1.15), 8)
			p = q
