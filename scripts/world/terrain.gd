class_name Terrain
extends RefCounted
## Authored height field for Ship Valley and its surroundings.
## The 3D mesh, the collision shape and the map image all sample this one
## function, so what the player sees, walks on and reads on the map agree.

const HALF := 110
const GRID := 221  # vertices per side, 1 m spacing, -110..110
const BOUND := 102.0

const SHIP := Vector2(0, 0)
const BASIN := Vector2(26, 24)
## Lower hollow south of the basin: the second lake (Chapter 5) fills it.
const LOWER := Vector2(30, 63)
const LOWER_R := 16.0
const LOWER_DEPTH := 2.6
## Dry runnel from the first basin, through its southern rim, down to the lower hollow:
## the spillway (Chapter 5) is cut along it.
const GULLY := [Vector2(28.3, 31.6), Vector2(30.0, 37.0), Vector2(30.7, 45.0), Vector2(30.5, 54.5), Vector2(30.3, 58.0)]
const GULLY_FLOOR := [-0.26, -0.32, -0.38, -0.48, -1.4]
const MESA := Vector2(52, -48)
const MESA_TOP := 5.5
const MESA_R := 8.8
const RAVINE_A := Vector2(-56, 14)
const RAVINE_B := Vector2(-112, -36)
const SKID_A := Vector2(-44, -30)
const SKID_B := Vector2(-6, -3)
const PLATEAU := Vector2(-30, -265)
const SPIRES := [Vector2(-40, -76), Vector2(-33, -80), Vector2(-46, -83)]
## The Long Dune: a sand ridge between the ravine and the basin, crossed by one low saddle
## (choked with boulders until the heavy unit clears it). The pump cannot lift water over
## its crest, so the pipe goes through the saddle or around the dune's north end.
const RIDGE_X := -30.0
const RIDGE_Z0 := -10.0
const RIDGE_Z1 := 22.0
const RIDGE_H := 3.6
const RIDGE_W := 14.0
const SADDLE_Z := 6.0

# Clue trail from the ship to the antenna ledge.
const DRAG_PATH := [Vector2(9, -5), Vector2(15, -11), Vector2(21, -17), Vector2(27, -24),
	Vector2(33, -30), Vector2(38, -35), Vector2(43, -39.5)]
const CLUE_BRACKET := Vector2(18.5, -15.5)
const CLUE_SPOOL := Vector2(30.5, -28.0)
const CLUE_COVER := Vector2(40.0, -38.5)

# Ship ramp (exterior). The ramp runs from the hull door down to the ground on the south (+z) side.
const RAMP_X := 3.0
const RAMP_TOP := Vector3(3.0, 1.25, 3.9)
const RAMP_FOOT := Vector3(3.0, 0.05, 8.9)
const SPAWN_OUTSIDE := Vector2(3.0, 11.5)

# Small impact craters scattered over the valley floor: (x, z, radius).
const CRATERS := [Vector3(-22, 38, 6.5), Vector3(48, 46, 5.0), Vector3(-58, -20, 4.0),
	Vector3(62, 8, 7.5), Vector3(-30, -52, 5.5), Vector3(14, 62, 4.0), Vector3(-68, 46, 6.0),
	Vector3(78, -22, 4.5), Vector3(-8, -70, 5.0), Vector3(36, -76, 3.5), Vector3(-46, 70, 3.8),
	Vector3(70, 60, 5.2)]

static var _noise: FastNoiseLite
static var _detail: FastNoiseLite
static var _hills: FastNoiseLite
static var _map_image: Image
static var _cave_c := WorldLayout.cave_gap()
static var _cave_f := WorldLayout.cave_face()


static func _n() -> FastNoiseLite:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 1717
		_noise.frequency = 0.018
		_noise.fractal_octaves = 3
		_detail = FastNoiseLite.new()
		_detail.seed = 33
		_detail.frequency = 0.09
		_hills = FastNoiseLite.new()
		_hills.seed = 909
		_hills.frequency = 0.011
		_hills.fractal_octaves = 2
	return _noise


## 0 where the ground must stay as authored (ship pad, ledge, scree route,
## basin floor, ravine), 1 in open country where dunes and hills may roll.
static func detail_mask(p: Vector2) -> float:
	var m := smoothstep(14.0, 24.0, Vector2(p.x / 1.6, p.y).length())
	m *= smoothstep(MESA_R + 2.0, MESA_R + 10.0, p.distance_to(MESA))
	m *= smoothstep(5.0, 10.0, seg(p, ramp_a(), ramp_b()).x)
	m *= smoothstep(6.0, 15.0, p.distance_to(BASIN))
	m *= smoothstep(9.0, 14.0, seg(p, RAVINE_A, RAVINE_B).x)
	m *= smoothstep(3.0, 9.0, seg(p, DRAG_PATH[0], DRAG_PATH[DRAG_PATH.size() - 1]).x)
	m *= smoothstep(6.0, 14.0, seg(p, SKID_A - (SKID_B - SKID_A) * 2.0, SKID_B).x)
	return m


## Gentle relief allowed almost everywhere, including the drive routes: only the
## hull footprint, the ramp foot and the authored rock step / scree route stay smooth.
static func light_mask(p: Vector2) -> float:
	var m := smoothstep(8.5, 14.0, Vector2(p.x / 1.6, p.y).length())
	m *= smoothstep(MESA_R + 0.5, MESA_R + 4.0, p.distance_to(MESA))
	m *= smoothstep(3.6, 6.0, seg(p, ramp_a(), ramp_b()).x)
	m *= smoothstep(2.5, 5.0, p.distance_to(MESA + to_ship_dir() * 11.2))
	m *= smoothstep(3.0, 7.0, seg(p, SKID_A, SKID_B).x)
	return m


## Wind-blown dune ripples, crest height 0..1 (also used to tint crests).
static func dune(x: float, z: float) -> float:
	_n()
	var warp := _detail.get_noise_2d(x * 0.35, z * 0.35) * 0.9
	var phase := (x * 0.82 + z * 0.57) / 9.0 + warp
	var w := 0.5 + 0.5 * sin(phase * TAU)
	return pow(w, 1.6)


static func crater_offset(p: Vector2) -> float:
	var h := 0.0
	for cv in CRATERS:
		var c: Vector3 = cv
		var d: float = p.distance_to(Vector2(c.x, c.y)) / c.z
		if d < 1.8:
			var bowl: float = -0.9 * c.z * 0.18 * (1.0 - smoothstep(0.0, 1.0, d))
			var rim: float = 0.5 * c.z * 0.12 * exp(-pow((d - 1.0) / 0.25, 2.0))
			h += bowl + rim
	return h


static func seg(p: Vector2, a: Vector2, b: Vector2) -> Vector2:
	## Returns (distance to segment, t along the segment).
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return Vector2(p.distance_to(a + ab * t), t)


static func ramp_dir() -> Vector2:
	return Vector2(0.9, 0.44).normalized()


static func ramp_a() -> Vector2:
	return MESA + ramp_dir() * 8.0


static func ramp_b() -> Vector2:
	return MESA + ramp_dir() * 32.0


static func to_ship_dir() -> Vector2:
	return (SHIP - MESA).normalized()


static func climb_base() -> Vector3:
	var p := MESA + to_ship_dir() * 11.2
	return Vector3(p.x, height(p.x, p.y), p.y)


static func climb_top() -> Vector3:
	var p := MESA + to_ship_dir() * 7.4
	return Vector3(p.x, height(p.x, p.y), p.y)


static func antenna_pos() -> Vector3:
	var p := MESA + Vector2(-0.5, -1.5)
	return Vector3(p.x, height(p.x, p.y), p.y)


## Height the Long Dune adds at (x, z).
static func ridge(x: float, z: float) -> float:
	var along := smoothstep(RIDGE_Z0 - 6.0, RIDGE_Z0, z) * (1.0 - smoothstep(RIDGE_Z1, RIDGE_Z1 + 5.0, z))
	if along <= 0.0:
		return 0.0
	var cx := RIDGE_X + sin(z * 0.11) * 2.0
	var prof := 1.0 - smoothstep(0.0, RIDGE_W, absf(x - cx))
	var saddle := 1.0 - smoothstep(1.0, 6.0, absf(z - SADDLE_Z))
	return RIDGE_H * prof * along * (1.0 - 0.9 * saddle)


static func height(x: float, z: float) -> float:
	var n := _n()
	var p := Vector2(x, z)
	var h := n.get_noise_2d(x, z) * 1.3 + _detail.get_noise_2d(x, z) * 0.25
	var dm0 := detail_mask(p)
	if dm0 > 0.0:
		var hills := _hills.get_noise_2d(x, z)
		h += dm0 * (maxf(hills, -0.2) * 4.5 + dune(x, z) * 0.55 * (0.6 + 0.4 * _noise.get_noise_2d(z, x)) + crater_offset(p))

	# Valley rim: higher to the north and west, lower toward the south-east.
	var c := Vector2(x, z + 5.0)
	var r := c.length()
	var nw := 0.0
	if r > 0.001:
		nw = clampf((-c.y - c.x) / r * 0.7071, -1.0, 1.0)
	var rim_h := 9.0 + 6.0 * nw
	h += rim_h * smoothstep(74.0, 104.0, r)
	h += (4.0 + 5.0 * nw) * smoothstep(104.0, 170.0, r)

	# Low plain far to the south (only seen from a distance in Chapter 1).
	if z > 60.0:
		h = lerpf(h, -7.0 + n.get_noise_2d(x * 0.5, z * 0.5) * 2.0, smoothstep(118.0, 200.0, z))

	h += ridge(x, z)

	# Skid trench the ship cut while sliding in from the north-west.
	var sk := seg(p, SKID_A, SKID_B)
	h -= 0.8 * (1.0 - smoothstep(2.0, 5.5, sk.x)) * smoothstep(0.0, 0.15, sk.y)

	# Ship pad: flatten around the hull so the wreck sits on level ground.
	# Pad over the whole footprint (hangar aft, fuselage, nose, grow room) and a margin.
	var dx := maxf(maxf(-21.5 - x, x - 21.5), 0.0)
	var dz := maxf(maxf(-11.5 - z, z - 8.0), 0.0)
	var q := Vector2(dx, dz).length()
	h = lerpf(h, 0.0, 1.0 - smoothstep(2.0, 9.0, q))
	var lm := light_mask(p)
	if lm > 0.0:
		h += lm * (dune(x, z) * 0.3 + _hills.get_noise_2d(x * 3.0, z * 3.0) * 0.55)

	# Antenna ledge: a mesa with a steep face toward the ship and a scree ramp to the east.
	var dm := p.distance_to(MESA)
	var mesa_h := MESA_TOP * (1.0 - smoothstep(MESA_R, MESA_R + 1.2, dm))
	var rp := seg(p, ramp_a(), ramp_b())
	var ramp_h := MESA_TOP * (1.0 - rp.y) * (1.0 - smoothstep(2.8, 4.2, rp.x))
	h += maxf(mesa_h, ramp_h)

	# Dry ravine to the west, cut through the rim.
	var rv := seg(p, RAVINE_A, RAVINE_B)
	var k := (1.0 - smoothstep(4.5, 8.5, rv.x)) * smoothstep(-0.02, 0.06, rv.y)
	h = lerpf(h, -2.5 - 3.0 * rv.y + n.get_noise_2d(x * 2.0, z * 2.0) * 0.4, k)

	# Wind Plateau on the northern horizon.
	var dp := p.distance_to(PLATEAU)
	var ph := 32.0 * (1.0 - smoothstep(50.0, 62.0, dp)) + n.get_noise_2d(x * 0.3, z * 0.3) * 2.0
	h = maxf(h, ph)

	# Dry basin south-east of the ship: the future first lake. Carved last, so nothing
	# above (the plateau floor in particular) fills it back in.
	var db := p.distance_to(BASIN)
	h -= 2.4 * (1.0 - smoothstep(0.0, 17.0, db))
	# The runnel: a flat floor about three metres wide with sloping sides, only ever cutting.
	var gd := INF
	var gf := 0.0
	for gi in GULLY.size() - 1:
		var gs := seg(p, GULLY[gi], GULLY[gi + 1])
		if gs.x < gd:
			gd = gs.x
			gf = lerpf(GULLY_FLOOR[gi], GULLY_FLOOR[gi + 1], gs.y)
	if gd < 6.0:
		# Soft banks: a gentle slope that steepens a little further out, blended into the
		# ground with a smooth minimum so the cut has no hard crease where it meets it.
		var gw := maxf(gd - 1.5, 0.0)
		var gcarve := gf + gw * 0.34 + gw * gw * 0.03 + n.get_noise_2d(x * 2.0, z * 2.0) * 0.04
		var gsk := 0.45 * smoothstep(6.0, 4.5, gd)
		if gsk > 0.001:
			var ghh := clampf(0.5 + 0.5 * (gcarve - h) / gsk, 0.0, 1.0)
			h = lerpf(gcarve, h, ghh) - gsk * ghh * (1.0 - ghh)
		else:
			h = minf(h, gcarve)
	# The lower hollow: its floor is levelled first (so the shoreline at any water level is
	# one smooth lobed curve instead of the dune noise), then dished.
	var ld := lower_dist(p)
	h = lerpf(h, -0.2 + n.get_noise_2d(x * 1.5, z * 1.5) * 0.06, 1.0 - smoothstep(0.4, 0.95, ld))
	h -= LOWER_DEPTH * (1.0 - smoothstep(0.0, 1.0, ld))

	# Hollow in front of the cavity mouth: the ground dips toward the opening and runs
	# on down under the rock outcrop.
	var cm := p - _cave_c
	if cm.length_squared() < 64.0:
		var u := cm.dot(-_cave_f)
		var v := cm.dot(Vector2(-_cave_f.y, _cave_f.x))
		h -= 1.4 * (1.0 - smoothstep(1.0, 2.7, absf(v))) * smoothstep(-3.8, 0.6, u) * (1.0 - smoothstep(3.5, 5.5, u))
	return h


## The lower hollow is not round: a lobed bowl (wider to the west, narrower where the
## spillway comes in from the north). 0 at its centre, 1 at its rim.
static func lower_shape(a: float) -> float:
	return 1.0 + 0.14 * sin(2.0 * a + 4.9) + 0.08 * sin(3.0 * a + 5.0) + 0.04 * sin(5.0 * a + 0.3)


static func lower_dist(p: Vector2) -> float:
	var d := p - LOWER
	return d.length() / (LOWER_R * lower_shape(atan2(d.y, d.x)))


static func slope_at(x: float, z: float) -> float:
	var hx := height(x + 0.5, z) - height(x - 0.5, z)
	var hz := height(x, z + 0.5) - height(x, z - 0.5)
	return Vector3(-hx, 1.0, -hz).normalized().y


static func ground_color(x: float, z: float, h: float, ny: float) -> Color:
	var n := _n()
	var v := n.get_noise_2d(x * 4.0 + 500.0, z * 4.0) * 0.5 + 0.5
	var c := Color(0.63, 0.47, 0.36).lerp(Color(0.55, 0.40, 0.31), v)
	var db := Vector2(x, z).distance_to(BASIN)
	c = c.lerp(Color(0.57, 0.50, 0.44), (1.0 - smoothstep(10.0, 17.0, db)) * 0.85)
	var sk := seg(Vector2(x, z), SKID_A, SKID_B)
	c = c.lerp(Color(0.45, 0.34, 0.28), (1.0 - smoothstep(1.5, 4.5, sk.x)) * 0.5)
	c = c.lerp(Color(0.43, 0.32, 0.27), smoothstep(0.82, 0.55, ny))
	c = c.lerp(Color(0.72, 0.58, 0.47), smoothstep(4.0, 16.0, h) * 0.45)
	var p := Vector2(x, z)
	var dmask := maxf(detail_mask(p), light_mask(p) * 0.7)
	if dmask > 0.0:
		# Pale sand on dune crests, darker coarse grit in the troughs.
		var d := dune(x, z)
		c = c.lerp(Color(0.74, 0.58, 0.45), d * 0.35 * dmask)
		c = c.lerp(Color(0.42, 0.31, 0.25), (1.0 - d) * 0.22 * dmask)
		# Dark basalt patches and crater floors.
		var patch := smoothstep(0.25, 0.55, _detail.get_noise_2d(x * 0.35 + 200.0, z * 0.35))
		c = c.lerp(Color(0.34, 0.26, 0.23), patch * 0.45 * dmask)
		var co := crater_offset(p)
		c = c.lerp(Color(0.38, 0.29, 0.25), clampf(-co * 0.6, 0.0, 0.6))
		c = c.lerp(Color(0.78, 0.63, 0.5), clampf(co * 1.2, 0.0, 0.4))
	# Dried mud cracks on the basin floor.
	var bdist := p.distance_to(BASIN)
	if bdist < 15.0:
		var cell := absf(_detail.get_noise_2d(x * 1.4, z * 1.4))
		c = c.lerp(Color(0.36, 0.3, 0.26), (1.0 - smoothstep(0.0, 0.06, cell)) * (1.0 - smoothstep(9.0, 15.0, bdist)) * 0.7)
	# Fine speckle so flat ground never reads as a plain colour.
	var sp := _detail.get_noise_2d(x * 6.0, z * 6.0)
	c = c * (1.0 + sp * 0.12)
	return c


# ----------------------------------------------------------------- building

# The terrain never changes during a run, so its meshes and height map are built once
# and reused every time the player steps outside (this is most of the exit load time).
static var _main_heights := PackedFloat32Array()
## The valley ground is cut into square tiles so only the tiles in view are drawn
## (and only those near E-1 go into the sun's shadow map).
static var _main_mesh: Array = []  # of ArrayMesh tiles
static var _ring_meshes: Dictionary = {}


static var _warm_task := -1


## Start building the terrain meshes on a worker thread (pure maths plus mesh arrays),
## so the first trip outside does not wait for them.
static func warm_up() -> void:
	if _main_mesh.is_empty() and _warm_task < 0:
		_n()  # noise objects are created here, on the main thread
		_warm_task = WorkerThreadPool.add_task(_warm, false, "terrain warm-up")


static var _warm_arrays: Dictionary = {}


## Runs on a worker thread: pure maths into packed arrays; meshes are made on the main thread.
static func _warm() -> void:
	var hts := PackedFloat32Array()
	hts.resize(GRID * GRID)
	for zi in GRID:
		for xi in GRID:
			hts[zi * GRID + xi] = height(xi - HALF, zi - HALF)
	_warm_arrays = {
		"main": _tile_arrays(_grid_arrays(hts, GRID, 1.0, -HALF, -HALF), GRID, 1.0, -HALF, TILE_CELLS, 0.0),
		"MidTerrain": _tile_arrays(_ring_arrays(-MID_HALF, 2.0, MID_COUNT, HALF - 1.0), MID_COUNT, 2.0, -MID_HALF, TILE_CELLS, HALF - 1.0),
		"FarTerrain": _ring_arrays(-420.0, 10.0, 85, MID_HALF - 2.0),
		"heights": hts,
	}


static func _wait_warm() -> void:
	if _warm_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_warm_task)
		_warm_task = -1
	if not _warm_arrays.is_empty():
		_main_heights = _warm_arrays["heights"]
		_main_mesh = (_warm_arrays["main"] as Array).map(func(a: Array) -> ArrayMesh: return _wrap(a))
		_ring_meshes["MidTerrain"] = (_warm_arrays["MidTerrain"] as Array).map(func(a: Array) -> ArrayMesh: return _wrap(a))
		_ring_meshes["FarTerrain"] = [_wrap(_warm_arrays["FarTerrain"])]
		_warm_arrays = {}


static func build_main(parent: Node3D) -> void:
	_wait_warm()
	if _main_mesh.is_empty():
		_main_heights.resize(GRID * GRID)
		for zi in GRID:
			for xi in GRID:
				_main_heights[zi * GRID + xi] = height(xi - HALF, zi - HALF)
		_main_mesh = _tiles(_grid_arrays(_main_heights, GRID, 1.0, -HALF, -HALF), GRID, 1.0, -HALF, TILE_CELLS, 0.0)
	var heights := _main_heights
	var root := Node3D.new()
	root.name = "Terrain"
	parent.add_child(root)
	for m in _main_mesh:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = Mats.vertex_color(0.97)
		root.add_child(mi)

	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	body.collision_layer = 1 | 16
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := HeightMapShape3D.new()
	shape.map_width = GRID
	shape.map_depth = GRID
	shape.map_data = heights
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)


const MID_HALF := 260.0
const MID_COUNT := int(MID_HALF * 2.0 / 2.0) + 1
const TILE_CELLS := 32


## Cut a square grid (as made by _grid_arrays) into tiles of `cells` × `cells` quads.
## Tiles share their edge vertices (same heights and normals), so there are no seams.
## With hole > 0, tiles lying wholly inside |x|,|z| < hole (sunk under the valley) are left out.
static func _tiles(arrays: Array, count: int, step: float, origin: float, cells: int, hole: float) -> Array:
	return _tile_arrays(arrays, count, step, origin, cells, hole).map(func(a: Array) -> ArrayMesh: return _wrap(a))


static func _tile_arrays(arrays: Array, count: int, step: float, origin: float, cells: int, hole: float) -> Array:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var out := []
	var z0 := 0
	while z0 < count - 1:
		var z1 := mini(z0 + cells, count - 1)
		var x0 := 0
		while x0 < count - 1:
			var x1 := mini(x0 + cells, count - 1)
			var inside := hole > 0.0
			if inside:
				for c in [[x0, z0], [x1, z1], [x0, z1], [x1, z0]]:
					var cx := origin + int(c[0]) * step
					var cz := origin + int(c[1]) * step
					if absf(cx) >= hole - step or absf(cz) >= hole - step:
						inside = false
			if not inside:
				var w := x1 - x0 + 1
				var h := z1 - z0 + 1
				var v := PackedVector3Array()
				var n := PackedVector3Array()
				var col := PackedColorArray()
				v.resize(w * h)
				n.resize(w * h)
				col.resize(w * h)
				for zi in h:
					for xi in w:
						var src := (z0 + zi) * count + x0 + xi
						v[zi * w + xi] = verts[src]
						n[zi * w + xi] = normals[src]
						col[zi * w + xi] = colors[src]
				var idx := PackedInt32Array()
				idx.resize((w - 1) * (h - 1) * 6)
				var k := 0
				for zi in h - 1:
					for xi in w - 1:
						var a := zi * w + xi
						var b := a + 1
						var c2 := a + w
						var d := c2 + 1
						idx[k] = a; idx[k + 1] = b; idx[k + 2] = c2
						idx[k + 3] = b; idx[k + 4] = d; idx[k + 5] = c2
						k += 6
				var arr := []
				arr.resize(Mesh.ARRAY_MAX)
				arr[Mesh.ARRAY_VERTEX] = v
				arr[Mesh.ARRAY_NORMAL] = n
				arr[Mesh.ARRAY_COLOR] = col
				arr[Mesh.ARRAY_INDEX] = idx
				out.append(arr)
			x0 = x1
		z0 = z1
	return out

## Ground beyond the playable square: a detailed 2 m ring out to 260 m (same relief and
## colours as the valley, so its edge does not show), then a coarse ring to the horizon.
## Each ring sits well below the ring inside it, so it never pokes through.
static func build_far(parent: Node3D) -> void:
	_wait_warm()
	_add_ring(parent, "MidTerrain", -MID_HALF, 2.0, MID_COUNT, HALF - 1.0)
	_add_ring(parent, "FarTerrain", -420.0, 10.0, 85, MID_HALF - 2.0)


static func _add_ring(parent: Node3D, node_name: String, origin: float, step: float, count: int, hole: float) -> void:
	if not _ring_meshes.has(node_name):
		_ring_meshes[node_name] = _tiles(_ring_arrays(origin, step, count, hole), count, step, origin, TILE_CELLS, hole) if step < 5.0 else [_ring_mesh(origin, step, count, hole)]
	var root := Node3D.new()
	root.name = node_name
	parent.add_child(root)
	for m in _ring_meshes[node_name]:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = Mats.vertex_color(1.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)


static func _ring_mesh(origin: float, step: float, count: int, hole: float) -> ArrayMesh:
	return _wrap(_ring_arrays(origin, step, count, hole))


static func _ring_arrays(origin: float, step: float, count: int, hole: float) -> Array:
	var heights := PackedFloat32Array()
	heights.resize(count * count)
	for zi in count:
		for xi in count:
			var x := origin + xi * step
			var z := origin + zi * step
			var h := height(x, z)
			if absf(x) < hole and absf(z) < hole:
				h -= 14.0
			heights[zi * count + xi] = h
	return _grid_arrays(heights, count, step, origin, origin)


static func _grid_mesh(heights: PackedFloat32Array, count: int, step: float, ox: float, oz: float) -> ArrayMesh:
	return _wrap(_grid_arrays(heights, count, step, ox, oz))


static func _wrap(arrays: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _grid_arrays(heights: PackedFloat32Array, count: int, step: float, ox: float, oz: float) -> Array:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	verts.resize(count * count)
	normals.resize(count * count)
	colors.resize(count * count)
	for zi in count:
		for xi in count:
			var i := zi * count + xi
			var x := ox + xi * step
			var z := oz + zi * step
			var h := heights[i]
			var hl := heights[zi * count + maxi(xi - 1, 0)]
			var hr := heights[zi * count + mini(xi + 1, count - 1)]
			var hd := heights[maxi(zi - 1, 0) * count + xi]
			var hu := heights[mini(zi + 1, count - 1) * count + xi]
			var nrm := Vector3(hl - hr, 2.0 * step, hd - hu).normalized()
			verts[i] = Vector3(x, h, z)
			normals[i] = nrm
			colors[i] = ground_color(x, z, h, nrm.y)
	var idx := PackedInt32Array()
	idx.resize((count - 1) * (count - 1) * 6)
	var w := 0
	for zi in count - 1:
		for xi in count - 1:
			var a := zi * count + xi
			var b := a + 1
			var c := a + count
			var d := c + 1
			idx[w] = a; idx[w + 1] = b; idx[w + 2] = c
			idx[w + 3] = b; idx[w + 4] = d; idx[w + 5] = c
			w += 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = idx
	return arrays


## A patch of real valley ground with sunlight baked into the vertex colours, for
## scenes with no sun of their own (the ship interior shows it around the hull).
## Covers [x0, x0 + size] x [z0, z0 + size] in valley coordinates, with its origin there.
static func build_lit_patch(x0: float, z0: float, size: int, step: float) -> MeshInstance3D:
	var count := int(size / step) + 1
	var heights := PackedFloat32Array()
	heights.resize(count * count)
	for zi in count:
		for xi in count:
			heights[zi * count + xi] = height(x0 + xi * step, z0 + zi * step)
	var mesh := _grid_mesh(heights, count, step, x0, z0)
	var arrays := mesh.surface_get_arrays(0)
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var light := Vector3(-0.6, 1.0, 0.5).normalized()
	for i in colors.size():
		var shade := clampf(0.45 + 0.75 * normals[i].dot(light), 0.35, 1.15)
		var c := colors[i] * shade
		c.a = 1.0
		colors[i] = c
	arrays[Mesh.ARRAY_COLOR] = colors
	var lit := ArrayMesh.new()
	lit.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	var mi := MeshInstance3D.new()
	mi.name = "ValleyGround"
	mi.mesh = lit
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Top-down shaded map of the playable valley (cached).
static func map_image() -> Image:
	if _map_image != null:
		return _map_image
	var size := GRID
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var light := Vector3(-1.0, 1.4, -1.0).normalized()
	for zi in size:
		for xi in size:
			var x := float(xi - HALF)
			var z := float(zi - HALF)
			var h := height(x, z)
			var hx := height(x + 1.0, z) - height(x - 1.0, z)
			var hz := height(x, z + 1.0) - height(x, z - 1.0)
			var nrm := Vector3(-hx, 2.0, -hz).normalized()
			var shade := clampf(0.55 + 0.6 * nrm.dot(light), 0.35, 1.2)
			var col := ground_color(x, z, h, nrm.y) * shade
			col.a = 1.0
			img.set_pixel(xi, zi, col)
	_map_image = img
	return img
