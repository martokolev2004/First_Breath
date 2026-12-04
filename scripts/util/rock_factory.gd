class_name RockFactory
extends RefCounted
## Faceted low-poly rocks built from a displaced icosphere. Deterministic per variant.

static var _meshes: Array[ArrayMesh] = []
static var _points: Array[PackedVector3Array] = []
const VARIANTS := 8


static func mesh(variant: int) -> ArrayMesh:
	_ensure()
	return _meshes[variant % VARIANTS]


static func hull_points(variant: int) -> PackedVector3Array:
	_ensure()
	return _points[variant % VARIANTS]


static func _ensure() -> void:
	if _meshes.size() == VARIANTS:
		return
	for i in VARIANTS:
		_make(i)


static func _make(seed_v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1000 + seed_v * 77
	var t := (1.0 + sqrt(5.0)) / 2.0
	var verts: Array[Vector3] = [
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var faces := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4],
		[11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
		[4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	for i in verts.size():
		verts[i] = verts[i].normalized()
	var cache := {}
	var nf := []
	for fc in faces:
		var m := []
		for e in [[fc[0], fc[1]], [fc[1], fc[2]], [fc[2], fc[0]]]:
			var key := "%d_%d" % [mini(e[0], e[1]), maxi(e[0], e[1])]
			if not cache.has(key):
				verts.append(((verts[e[0]] + verts[e[1]]) * 0.5).normalized())
				cache[key] = verts.size() - 1
			m.append(cache[key])
		nf.append([fc[0], m[0], m[2]])
		nf.append([fc[1], m[1], m[0]])
		nf.append([fc[2], m[2], m[1]])
		nf.append([m[0], m[1], m[2]])
	for i in verts.size():
		var v := verts[i] * rng.randf_range(0.78, 1.12)
		if v.y < -0.2:
			v.y *= 0.55
		verts[i] = v
	var pv := PackedVector3Array()
	var pn := PackedVector3Array()
	var pc := PackedColorArray()
	var base := Color(0.47, 0.35, 0.29)
	for fc in nf:
		var a: Vector3 = verts[fc[0]]
		var b: Vector3 = verts[fc[1]]
		var c: Vector3 = verts[fc[2]]
		var n := (b - a).cross(c - a).normalized()
		if n.dot((a + b + c) / 3.0) < 0.0:
			var tmp := b
			b = c
			c = tmp
			n = -n
		var shade := rng.randf_range(0.85, 1.12) * lerpf(0.8, 1.08, (a.y + 1.0) * 0.5)
		var col := Color(base.r * shade, base.g * shade, base.b * shade)
		for v in [a, c, b]:
			pv.append(v)
			pn.append(n)
			pc.append(col)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pv
	arrays[Mesh.ARRAY_NORMAL] = pn
	arrays[Mesh.ARRAY_COLOR] = pc
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_meshes.append(am)
	_points.append(PackedVector3Array(verts))


## Places one rock. Larger rocks collide and fade when they hide the explorer.
static func place(parent: Node3D, pos: Vector3, scl: Vector3, yaw_deg: float, variant: int, collide := true, tint := Color(1, 1, 1)) -> Node3D:
	var root := Fadeable.new()
	root.position = pos
	root.rotation_degrees = Vector3(0, yaw_deg, 0)
	parent.add_child(root)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(variant)
	mi.scale = scl
	var mat := Mats.vertex_color(0.92)
	if tint != Color(1, 1, 1):
		mat = mat.duplicate()
		mat.albedo_color = tint
	mi.material_override = mat
	root.add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var shape := ConvexPolygonShape3D.new()
		var pts := PackedVector3Array()
		for p in hull_points(variant):
			pts.append(p * scl)
		shape.points = pts
		cs.shape = shape
		body.add_child(cs)
		root.add_child(body)
		if scl.y > 1.3:
			root.register_body(body)
	return root
