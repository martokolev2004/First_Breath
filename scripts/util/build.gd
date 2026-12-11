class_name Build
extends RefCounted
## Small helpers to assemble authored models from primitives. Rotations are in degrees.


static func mesh_instance(parent: Node, mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


static func box(parent: Node, size: Vector3, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return mesh_instance(parent, b, mat, pos, rot)


static func cyl(parent: Node, top_r: float, bottom_r: float, h: float, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, segs := 16) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = top_r
	c.bottom_radius = bottom_r
	c.height = h
	c.radial_segments = segs
	c.rings = 1
	return mesh_instance(parent, c, mat, pos, rot)


static func sphere(parent: Node, r: float, mat: Material, pos := Vector3.ZERO, scl := Vector3.ONE, segs := 16) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = segs
	s.rings = maxi(segs / 2, 4)
	return mesh_instance(parent, s, mat, pos, Vector3.ZERO, scl)


static func torus(parent: Node, inner: float, outer: float, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 28
	t.ring_segments = 8
	return mesh_instance(parent, t, mat, pos, rot, scl)


## A cylinder spanning from a to b (in the parent's space).
static func segment(parent: Node, a: Vector3, b: Vector3, r: float, mat: Material) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = maxf(a.distance_to(b), 0.01)
	c.radial_segments = 6
	c.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.material_override = mat
	var y := (b - a).normalized()
	var ref := Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT
	var x := y.cross(ref).normalized()
	var z := x.cross(y).normalized()
	mi.transform = Transform3D(Basis(x, y, z), (a + b) * 0.5)
	parent.add_child(mi)
	return mi


static func static_box(parent: Node, size: Vector3, pos: Vector3, rot := Vector3.ZERO, layer := 1) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = layer
	sb.collision_mask = 0
	sb.position = pos
	sb.rotation_degrees = rot
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	sb.add_child(cs)
	parent.add_child(sb)
	return sb


static func label3d(parent: Node, text: String, pos: Vector3, font_size := 32, color := Color.WHITE, pixel := 0.006, billboard := false) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = font_size
	l.pixel_size = pixel
	l.modulate = color
	l.outline_size = 6
	l.outline_modulate = Color(0, 0, 0, 0.8)
	l.position = pos
	if billboard:
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(l)
	return l


static func omni(parent: Node, pos: Vector3, color: Color, energy: float, range_m: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = range_m
	parent.add_child(l)
	return l


static func spot(parent: Node, pos: Vector3, rot: Vector3, color: Color, energy: float, range_m: float, angle: float) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.position = pos
	l.rotation_degrees = rot
	l.light_color = color
	l.light_energy = energy
	l.spot_range = range_m
	l.spot_angle = angle
	parent.add_child(l)
	return l


static func dust_particles(amount: int, extents: Vector3, color: Color, speed: float, size: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.direction = Vector3(1.0, 0.05, 0.35)
	p.spread = 25.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = Mats.particle(Color.WHITE)
	p.mesh = q
	p.color = color
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0))
	ramp.set_color(1, Color(1, 1, 1, 0))
	ramp.add_point(0.2, Color(1, 1, 1, 1))
	ramp.add_point(0.8, Color(1, 1, 1, 1))
	p.color_ramp = ramp
	return p


## Merges a model's plain parts into fewer meshes so it costs a handful of draw calls
## instead of hundreds. Under each node, sibling MeshInstance3D leaves that share a material
## become one mesh. Anything a script may still touch is left alone: nodes the root's script
## holds in a variable (or in an array / dictionary variable), nodes given a name, and
## anything with children of its own.
## `holder` is the object whose variables are checked (root itself by default); `extra`
## lists more nodes (or arrays of them) to leave alone.
static func merge_static(root: Node, holder: Object = null, extra: Array = []) -> void:
	var keep := {}
	var vals: Array = extra.duplicate()
	var h: Object = root if holder == null else holder
	for prop in h.get_property_list():
		if int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			vals.append(h.get(str(prop["name"])))
	for v: Variant in vals:
		var xs: Array = []
		if v is Array:
			xs = v
		elif v is Dictionary:
			xs = (v as Dictionary).values()
		else:
			xs = [v]
		for x: Variant in xs:
			if typeof(x) == TYPE_OBJECT and is_instance_valid(x) and x is Node:
				keep[(x as Node).get_instance_id()] = true
	_merge_under(root, keep)


static func _merge_under(p: Node, keep: Dictionary) -> void:
	var groups := {}  # material id -> [material, [MeshInstance3D...]]
	for c in p.get_children():
		if c.get_child_count() > 0:
			_merge_under(c, keep)
			continue
		if not (c is MeshInstance3D) or keep.has(c.get_instance_id()) or not str(c.name).begins_with("@"):
			continue
		var mi := c as MeshInstance3D
		if mi.mesh == null or not mi.visible or mi.mesh.get_surface_count() != 1 or mi.get_surface_override_material(0) != null:
			continue
		var mat: Material = mi.material_override if mi.material_override != null else mi.mesh.surface_get_material(0)
		var key := "%d_%d" % [mat.get_instance_id() if mat != null else 0, mi.cast_shadow]
		if not groups.has(key):
			groups[key] = [mat, []]
		(groups[key][1] as Array).append(mi)
	for key: String in groups:
		var list: Array = groups[key][1]
		if list.size() < 2:
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for mi: MeshInstance3D in list:
			st.append_from(mi.mesh, 0, mi.transform)
		var out := MeshInstance3D.new()
		out.mesh = st.commit()
		out.material_override = groups[key][0]
		out.cast_shadow = (list[0] as MeshInstance3D).cast_shadow
		for mi: MeshInstance3D in list:
			mi.free()
		p.add_child(out)
