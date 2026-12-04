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
const MESA := Vector2(52, -48)
const MESA_TOP := 5.5
const MESA_R := 8.8
const RAVINE_A := Vector2(-56, 14)
const RAVINE_B := Vector2(-112, -36)
const SKID_A := Vector2(-44, -30)
const SKID_B := Vector2(-6, -3)
const PLATEAU := Vector2(-30, -265)
const SPIRES := [Vector2(-40, -76), Vector2(-33, -80), Vector2(-46, -83)]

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

static var _noise: FastNoiseLite
static var _detail: FastNoiseLite
static var _map_image: Image


static func _n() -> FastNoiseLite:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 1717
		_noise.frequency = 0.018
		_noise.fractal_octaves = 3
		_detail = FastNoiseLite.new()
		_detail.seed = 33
		_detail.frequency = 0.09
	return _noise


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


static func height(x: float, z: float) -> float:
	var n := _n()
	var p := Vector2(x, z)
	var h := n.get_noise_2d(x, z) * 1.3 + _detail.get_noise_2d(x, z) * 0.25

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

	# Dry basin south-east of the ship: the future first lake.
	var db := p.distance_to(BASIN)
	h -= 2.4 * (1.0 - smoothstep(0.0, 17.0, db))

	# Skid trench the ship cut while sliding in from the north-west.
	var sk := seg(p, SKID_A, SKID_B)
	h -= 0.8 * (1.0 - smoothstep(2.0, 5.5, sk.x)) * smoothstep(0.0, 0.15, sk.y)

	# Ship pad: flatten around the hull so the wreck sits on level ground.
	var q := Vector2(x / 1.6, z).length()
	h = lerpf(h, 0.0, 1.0 - smoothstep(12.0, 22.0, q))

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
	return h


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
	return c


# ----------------------------------------------------------------- building

static func build_main(parent: Node3D) -> void:
	var heights := PackedFloat32Array()
	heights.resize(GRID * GRID)
	for zi in GRID:
		for xi in GRID:
			heights[zi * GRID + xi] = height(xi - HALF, zi - HALF)
	var mesh := _grid_mesh(heights, GRID, 1.0, -HALF, -HALF)
	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = mesh
	mi.material_override = Mats.vertex_color(0.97)
	parent.add_child(mi)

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


static func build_far(parent: Node3D) -> void:
	var step := 10.0
	var count := 85
	var origin := -420.0
	var heights := PackedFloat32Array()
	heights.resize(count * count)
	for zi in count:
		for xi in count:
			var x := origin + xi * step
			var z := origin + zi * step
			var h := height(x, z)
			if absf(x) < HALF - 1 and absf(z) < HALF - 1:
				h -= 3.0
			heights[zi * count + xi] = h
	var mi := MeshInstance3D.new()
	mi.name = "FarTerrain"
	mi.mesh = _grid_mesh(heights, count, step, origin, origin)
	mi.material_override = Mats.vertex_color(1.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


static func _grid_mesh(heights: PackedFloat32Array, count: int, step: float, ox: float, oz: float) -> ArrayMesh:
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
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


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
