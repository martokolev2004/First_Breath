class_name Ch3Props
extends Node3D
## Everything Chapter 3 adds to Ship Valley: survey flags around the lake, the plants
## of the Habitat simulation (drawn from its state, so a reload shows exactly what the
## save holds), the drip manifold and its branches, the feed line to the ship, the
## rover with its landing pod, and the loader pallet at the ramp.

const DEWFAN := Color(0.46, 0.66, 0.42)
const BRUSH := Color(0.2, 0.44, 0.3)
const DRY := Color(0.56, 0.47, 0.3)
const STRESSED := Color(0.66, 0.62, 0.34)

var player: Explorer
var camera: IsoCamera
var _groups: Dictionary = {}
var _rover: Node3D
var _rover_cargo: Node3D
var _rover_wheels: Array[Node3D] = []
var _rover_it: Interactable
var _rover_light: StandardMaterial3D
var _unfold: Dictionary = {}  # patch -> real time of the last watering
var _t := 0.0
var _steel: StandardMaterial3D
var _dark: StandardMaterial3D
var _drip: StandardMaterial3D
var _flag: StandardMaterial3D
var _orange: StandardMaterial3D
var _pod_anim := false


func _ready() -> void:
	name = "Ch3Props"
	_steel = Mats.solid(Color(0.58, 0.58, 0.6), 0.4, 0.6)
	_dark = Mats.solid(Color(0.12, 0.11, 0.11), 0.9)
	_drip = Mats.solid(Color(0.08, 0.09, 0.1), 0.6)
	_flag = Mats.solid(Color(0.35, 0.85, 0.45), 0.6)
	_orange = Mats.solid(Color(1.0, 0.5, 0.12), 0.6)
	Chapter3.fx.connect(_on_fx)
	Mission.effect.connect(_on_effect)
	_sync(true)


func setup(p: Explorer, cam: IsoCamera) -> void:
	player = p
	camera = cam


func _process(delta: float) -> void:
	_t += delta
	if not GameState.active:
		return
	_update_rover(delta)
	_sync(false)


# ----------------------------------------------------------- state groups

func _group(gname: String, sig: String, force: bool) -> Node3D:
	var g: Dictionary = _groups.get(gname, {})
	if not force and not g.is_empty() and str(g["sig"]) == sig:
		return null
	if not g.is_empty():
		(g["node"] as Node3D).queue_free()
	var n := Node3D.new()
	n.name = gname
	add_child(n)
	_groups[gname] = {"node": n, "sig": sig}
	return n


func _fl(flag: String) -> String:
	return "1" if GameState.has_flag(flag) else "0"


func _sync(force: bool) -> void:
	var brief := GameState.has_flag(Chapter3.BRIEF)
	var n := _group("flags", _fl(Chapter3.BRIEF), force)
	if n != null and brief:
		_build_flags(n)
	if not brief:
		return
	var folded := Habitat.is_folded()
	for p in Habitat.PATCH_ORDER:
		var sig := "f%s" % folded
		for k in Habitat.plants_in(p):
			var pl: Dictionary = Habitat.plants_in(p)[k]
			sig += "|%s%.2f%s%s" % [k, snappedf(float(pl["cov"]), 0.02), pl["state"], pl["watered"]]
		n = _group("plants_" + p, sig, force)
		if n != null:
			_build_patch(n, p, folded)
	var hb := Habitat.h()
	var sig2 := _fl(Chapter3.IRR_TALK) + _fl(Chapter3.MANIFOLD_MARK) + _fl(Chapter3.MANIFOLD) + str(hb["branches"]) + str(hb["fault"])
	var j := Works.find_job("install_manifold")
	if not j.is_empty():
		sig2 += "p%.1f" % Works.job_progress(j)
	n = _group("irrigation", sig2, force)
	if n != null:
		_build_irrigation(n)
	n = _group("shore", _fl(Chapter3.COMPARED) + str(hb["canister"]), force)
	if n != null:
		_build_shore(n)
	n = _group("loader", _fl(Chapter3.IRR_TALK) + _fl(Chapter3.POTTED) + _fl(Chapter3.LOADED), force)
	if n != null:
		_build_loader(n)
	var rs := str(Habitat.rover()["state"])
	n = _group("pod", rs, force)
	if n != null:
		_build_pod(n, rs)
	if rs == "active" and _rover == null:
		_build_rover()
	if _rover != null and _rover_cargo != null:
		_rover_cargo.visible = str(Habitat.rover()["cargo"]) == "veil"


# ------------------------------------------------------------------ flags

func _build_flags(n: Node3D) -> void:
	for p in Habitat.PATCH_ORDER:
		var q := Habitat.patch_pos(p)
		var fp := Chapter3.ground(q + Vector2(0.0, -float(Habitat.PATCHES[p]["r"]) * 0.2))
		Build.cyl(n, 0.04, 0.04, 1.8, _steel, fp + Vector3(0, 0.9, 0), Vector3.ZERO, 6)
		Build.box(n, Vector3(0.6, 0.36, 0.03), _flag, fp + Vector3(0.32, 1.6, 0))
		Build.box(n, Vector3(0.4, 0.3, 0.12), Mats.solid(Color(0.85, 0.86, 0.84), 0.5), fp + Vector3(0, 0.55, 0))
		var lab := Build.label3d(n, Habitat.patch_name(p), fp + Vector3(0, 2.3, 0), 40, Color(0.7, 1.0, 0.75), 0.008, true)
		lab.outline_size = 8
		Interactable.make(n, "patch_" + p, "Survey flag: " + Habitat.patch_name(p), fp, 2.2,
			"%s. Survey flag with a soil probe, an anemometer and a light meter." % Habitat.patch_name(p))


# ------------------------------------------------------------------ plants

func _rng_for(p: String, k: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(p + ":" + k)
	return r


func _build_patch(n: Node3D, p: String, folded: bool) -> void:
	var plants := Habitat.plants_in(p)
	if plants.is_empty():
		return
	var c := Habitat.patch_pos(p)
	var pr := float(Habitat.PATCHES[p]["r"])
	var tot := Habitat.total_cov(p)
	if tot > 0.04:
		var tint := Color(0.36, 0.42, 0.26).lerp(Color(0.3, 0.5, 0.28), clampf(tot * 1.5, 0.0, 1.0))
		n.add_child(_ground_patch(c, pr * (0.4 + 0.75 * sqrt(tot)), tint))
	var grow := Time.get_ticks_msec() / 1000.0 - float(_unfold.get(p, -100.0)) < 3.0
	for k in plants:
		var pl: Dictionary = plants[k]
		var cv := float(pl["cov"])
		var st := str(pl["state"])
		var rng := _rng_for(p, k)
		var count := 1 if k == "veil" else clampi(1 + int(cv * 18.0), 1, 16)
		var spread := 0.5 + pr * sqrt(cv) * 1.1
		for i in count:
			var a := rng.randf() * TAU
			var d := sqrt(rng.randf()) * spread if i > 0 else 0.6
			var q := c + Vector2(cos(a), sin(a)) * d
			var scl := rng.randf_range(0.75, 1.15) * (0.55 + 0.6 * minf(cv * 2.5, 1.0))
			var node := Node3D.new()
			node.position = Chapter3.ground(q, -0.02)
			node.rotation.y = rng.randf() * TAU
			n.add_child(node)
			match k:
				"dewfan":
					_dewfan(node, st, folded or st == "seedling", rng)
				"brush":
					_brush(node, st, rng)
				"veil":
					_veil(node, st)
			node.scale = Vector3.ONE * scl
			if grow and not Settings.reduced_motion:
				node.scale = Vector3.ONE * scl * 0.35
				var tw := node.create_tween()
				tw.tween_property(node, "scale", Vector3.ONE * scl, 1.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _tint(base: Color, st: String) -> Color:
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


## Dewfan: a fan of flat grey-green leaves. In harsh light the fan folds shut.
func _dewfan(n: Node3D, st: String, folded: bool, rng: RandomNumberGenerator) -> void:
	var col := _tint(DEWFAN, st)
	var leaf := Mats.solid(col, 0.75)
	var vein := Mats.solid(col.darkened(0.25), 0.8)
	var leaves := 5 + rng.randi() % 3
	for i in leaves:
		var a := (float(i) / float(leaves - 1) - 0.5) * (40.0 if folded else 150.0)
		var tilt := 12.0 if folded else (55.0 if st != "dry" else 80.0)
		var pivot := Node3D.new()
		pivot.rotation_degrees = Vector3(0, 0, a)
		n.add_child(pivot)
		var arm := Node3D.new()
		arm.rotation_degrees = Vector3(-tilt * 0.3, 0, 0)
		pivot.add_child(arm)
		Build.box(arm, Vector3(0.16, 0.5, 0.02), leaf, Vector3(0, 0.27, 0))
		Build.box(arm, Vector3(0.025, 0.48, 0.03), vein, Vector3(0, 0.26, 0.005))
	Build.cyl(n, 0.05, 0.07, 0.08, Mats.solid(Color(0.35, 0.3, 0.22), 0.9), Vector3(0, 0.04, 0), Vector3.ZERO, 8)


## Shelterbrush: low layered domes of tiny stems; denser layers block the wind.
func _brush(n: Node3D, st: String, rng: RandomNumberGenerator) -> void:
	var col := _tint(BRUSH, st)
	var layers := 3
	for i in layers:
		var r := 0.42 - i * 0.11
		var m := Mats.solid(col.lightened(i * 0.08), 0.95)
		Build.sphere(n, r, m, Vector3(rng.randf_range(-0.05, 0.05), 0.12 + i * 0.16, rng.randf_range(-0.05, 0.05)), Vector3(1.0, 0.45, 1.0), 10)
	for i in 4:
		var a := TAU * i / 4.0 + rng.randf()
		Build.segment(n, Vector3(0, 0.05, 0), Vector3(cos(a) * 0.5, 0.35, sin(a) * 0.5), 0.012, Mats.solid(col.darkened(0.3), 0.9))


## Veilbloom: a slender stem with a pale bell that glows faintly.
func _veil(n: Node3D, st: String) -> void:
	var stem := Mats.solid(_tint(Color(0.42, 0.58, 0.48), st), 0.7)
	Build.cyl(n, 0.025, 0.035, 0.9, stem, Vector3(0, 0.45, 0), Vector3.ZERO, 6)
	for s in [-1.0, 1.0]:
		Build.box(n, Vector3(0.3, 0.02, 0.1), stem, Vector3(0.15 * s, 0.3, 0), Vector3(0, 0, 25.0 * s))
	var bell := Mats.emissive(Color(0.88, 0.94, 1.0), 0.5 if st == "thriving" else 0.15)
	Build.sphere(n, 0.17, bell, Vector3(0.06, 0.84, 0), Vector3(1.0, 1.3, 1.0), 12)
	Build.omni(n, Vector3(0.06, 0.9, 0), Color(0.75, 0.9, 1.0), 0.25, 2.5)


func _ground_patch(c: Vector2, radius: float, col: Color) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := maxi(int(radius / 1.0), 2)
	var segs := 32
	var noise := FastNoiseLite.new()
	noise.seed = 23
	noise.frequency = 0.45
	var pts := []
	for ri in rings + 1:
		var row := []
		var r := radius * float(ri) / rings
		for si in segs:
			var a := TAU * si / segs
			var wob := 1.0 + noise.get_noise_2d(cos(a) * 4.0 + c.x, sin(a) * 4.0 + c.y) * 0.35 * (float(ri) / rings)
			var q := c + Vector2(cos(a), sin(a)) * r * wob
			var edge := smoothstep(radius * 0.6, radius, r)
			var shade := col.lerp(Color(0.52, 0.42, 0.33), edge * 0.85) * (1.0 + noise.get_noise_2dv(q * 3.0) * 0.2)
			row.append([Vector3(q.x, Terrain.height(q.x, q.y) + 0.05, q.y), shade])
		pts.append(row)
	for ri in rings:
		for si in segs:
			var s2 := (si + 1) % segs
			var a0: Array = pts[ri][si]
			var a1: Array = pts[ri][s2]
			var b0: Array = pts[ri + 1][si]
			var b1: Array = pts[ri + 1][s2]
			for v: Array in [a0, b0, b1, a0, b1, a1]:
				st.set_color(v[1])
				st.add_vertex(v[0])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Mats.vertex_color(0.95)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


# -------------------------------------------------------------- irrigation

func _line_on_ground(n: Node3D, pts: Array, r: float, mat: Material, lift := 0.08) -> void:
	for i in range(1, pts.size()):
		var a: Vector2 = pts[i - 1]
		var b: Vector2 = pts[i]
		var steps := maxi(int(a.distance_to(b) / 2.0), 1)
		for s in steps:
			var p0 := a.lerp(b, float(s) / steps)
			var p1 := a.lerp(b, float(s + 1) / steps)
			var seg := Build.segment(n, Chapter3.ground(p0, lift), Chapter3.ground(p1, lift), r, mat)
			seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Drip tape follows the shore round the lake, then runs out to the patch.
func branch_path(p: String) -> Array:
	var b := WorldLayout.basin_site()
	var m := Habitat.MANIFOLD
	var t := Habitat.patch_pos(p)
	var a0 := (m - b).angle()
	var a1 := (t - b).angle()
	var da := wrapf(a1 - a0, -PI, PI)
	var pts := [m]
	var steps := int(absf(da) / 0.25)
	for i in range(1, steps + 1):
		var a := a0 + da * float(i) / float(steps)
		pts.append(b + Vector2(cos(a), sin(a)) * 13.0)
	pts.append(t)
	return pts


func _build_irrigation(n: Node3D) -> void:
	if not GameState.has_flag(Chapter3.IRR_TALK):
		return
	var m := Habitat.MANIFOLD
	var mp := Chapter3.ground(m)
	var built := GameState.has_flag(Chapter3.MANIFOLD)
	if not built:
		Build.cyl(n, 0.05, 0.05, 1.6, _steel, mp + Vector3(0, 0.8, 0), Vector3.ZERO, 6)
		Build.box(n, Vector3(0.5, 0.3, 0.03), _orange, mp + Vector3(0.27, 1.42, 0))
		Build.label3d(n, "DRIP MANIFOLD SITE", mp + Vector3(0, 2.2, 0), 32, Color(1.0, 0.75, 0.4), 0.008, true)
		var j := Works.find_job("install_manifold")
		if not j.is_empty() and Works.job_progress(j) > 0.0:
			var pr := Works.job_progress(j)
			n.add_child(_ground_patch(m, 1.0 + 2.0 * pr, Color(0.36, 0.28, 0.23)))
			_line_on_ground(n, [m, m.lerp(Vector2(14.0, 4.0), pr)], 0.06, _dark, 0.06)
	else:
		# Manifold: a squat tank with a small pump, valve wheels and a status lamp.
		Build.box(n, Vector3(1.6, 0.12, 1.2), Mats.solid(Color(0.3, 0.29, 0.28), 0.8), mp + Vector3(0, 0.06, 0))
		Build.static_box(n, Vector3(1.5, 1.0, 1.1), mp + Vector3(0, 0.5, 0))
		Build.cyl(n, 0.42, 0.42, 0.8, Mats.solid(Color(0.85, 0.86, 0.84), 0.45, 0.2), mp + Vector3(-0.3, 0.52, 0), Vector3.ZERO, 16)
		Build.box(n, Vector3(0.5, 0.4, 0.5), _orange, mp + Vector3(0.45, 0.32, 0))
		for i in 3:
			Build.torus(n, 0.08, 0.12, Mats.solid(Color(0.8, 0.2, 0.15), 0.6), mp + Vector3(-0.3 + (i - 1) * 0.3, 1.0, 0.43), Vector3(90, 0, 0))
		var ok := Habitat.manifold_ok()
		var lamp := Mats.emissive(Color(0.3, 1.0, 0.5) if ok else Color(1.0, 0.3, 0.2), 2.0)
		Build.sphere(n, 0.09, lamp, mp + Vector3(0.45, 0.62, 0), Vector3.ONE, 8)
		var txt := "DRIP MANIFOLD\n%.1f / %.1f L/min" % [minf(Habitat.total_demand(), Habitat.CAPACITY), Habitat.CAPACITY] if ok else "DRIP MANIFOLD\nSTOPPED — AIR IN LINE"
		Build.label3d(n, txt, mp + Vector3(0, 1.9, 0), 30, Color(0.6, 1.0, 0.7) if ok else Color(1.0, 0.45, 0.35), 0.008, true)
		# Intake hose into the lake and the feed line to the ship's tank.
		var b := WorldLayout.basin_site()
		_line_on_ground(n, [m, m.lerp(b, 0.25)], 0.05, _dark, 0.06)
		_line_on_ground(n, [m, Vector2(16.0, 8.0), Vector2(14.0, 4.0)], 0.07, Mats.solid(Color(0.75, 0.73, 0.68), 0.5, 0.2), 0.08)
		for p in Habitat.PATCH_ORDER:
			if Habitat.has_branch(p):
				var on := bool(Habitat.branches()[p]["on"])
				_line_on_ground(n, branch_path(p), 0.03, _drip if on else Mats.solid(Color(0.45, 0.3, 0.25), 0.7), 0.05)
				# Drip emitters ring the patch.
				var c := Habitat.patch_pos(p)
				for i in 8:
					var a := TAU * i / 8.0
					var q := c + Vector2(cos(a), sin(a)) * 2.6
					Build.cyl(n, 0.04, 0.04, 0.1, Mats.solid(Color(0.2, 0.5, 0.9), 0.5), Chapter3.ground(q, 0.05), Vector3.ZERO, 6)
	Interactable.make(n, "manifold", "Drip manifold" if built else "Lake shore: manifold site", mp, 2.4,
		"Drip manifold: draws from the lake, feeds the shore patches and the ship tank." if built else "")


func _build_shore(n: Node3D) -> void:
	if not GameState.has_flag(Chapter3.COMPARED):
		return
	var s := Chapter3.lake_shore()
	var sp := Chapter3.ground(s)
	Build.cyl(n, 0.05, 0.05, 1.0, _steel, sp + Vector3(0, 0.5, 0), Vector3.ZERO, 6)
	Build.box(n, Vector3(0.32, 0.22, 0.03), Mats.solid(Color(0.25, 0.6, 1.0), 0.6), sp + Vector3(0.18, 0.9, 0))
	Build.label3d(n, "WATER POINT", sp + Vector3(0, 1.4, 0), 26, Color(0.6, 0.85, 1.0), 0.007, true)
	Interactable.make(n, "lake_shore", "Lake edge", sp, 2.0, "")


func _build_loader(n: Node3D) -> void:
	if not GameState.has_flag(Chapter3.IRR_TALK):
		return
	var lp := Chapter3.ground(Habitat.LOADER)
	var wood := Mats.solid(Color(0.55, 0.42, 0.28), 0.9)
	for i in 3:
		Build.box(n, Vector3(1.6, 0.1, 0.3), wood, lp + Vector3(0, 0.15, -0.5 + i * 0.5))
	for x in [-0.7, 0.0, 0.7]:
		Build.box(n, Vector3(0.14, 0.12, 1.4), wood, lp + Vector3(x, 0.05, 0))
	Build.label3d(n, "LOADER", lp + Vector3(0, 1.3, 0), 28, Color(1.0, 0.8, 0.45), 0.007, true)
	if GameState.has_flag(Chapter3.POTTED) and not GameState.has_flag(Chapter3.LOADED):
		var pot := Node3D.new()
		pot.position = lp + Vector3(0, 0.2, 0)
		n.add_child(pot)
		_pot(pot)
	Interactable.make(n, "loader", "Loader pallet", lp, 2.0, "")


func _pot(n: Node3D) -> void:
	Build.cyl(n, 0.26, 0.2, 0.36, Mats.solid(Color(0.72, 0.42, 0.26), 0.8), Vector3(0, 0.18, 0), Vector3.ZERO, 12)
	Build.cyl(n, 0.24, 0.24, 0.04, Mats.solid(Color(0.3, 0.22, 0.16), 0.95), Vector3(0, 0.35, 0), Vector3.ZERO, 12)
	var v := Node3D.new()
	v.position = Vector3(0, 0.36, 0)
	v.scale = Vector3.ONE * 0.7
	n.add_child(v)
	_veil(v, "thriving")
	Build.box(n, Vector3(0.45, 0.28, 0.32), Mats.solid(Color(0.75, 0.68, 0.5), 0.95), Vector3(0.45, 0.14, 0.0))


# -------------------------------------------------------------- pod, rover

func _build_pod(n: Node3D, rs: String) -> void:
	if not rs in ["landed", "active"]:
		return
	var lp := Chapter3.ground(Habitat.LANDING)
	var pod := Node3D.new()
	pod.position = lp
	n.add_child(pod)
	var shell := Mats.solid(Color(0.9, 0.9, 0.88), 0.45, 0.2)
	var scorch := Mats.solid(Color(0.22, 0.18, 0.16), 0.9)
	Build.cyl(pod, 1.1, 1.5, 1.6, shell, Vector3(0, 0.8, 0), Vector3.ZERO, 16)
	Build.static_box(pod, Vector3(2.4, 2.2, 2.4), Vector3(0, 1.1, 0), Vector3(0, 45, 0))
	Build.cyl(pod, 1.55, 1.55, 0.25, scorch, Vector3(0, 0.12, 0), Vector3.ZERO, 16)
	Build.cyl(pod, 0.6, 1.1, 0.5, shell, Vector3(0, 1.85, 0), Vector3.ZERO, 16)
	Build.box(pod, Vector3(0.3, 0.6, 2.2), _orange, Vector3(0, 0.9, 0), Vector3(0, 45, 0))
	Build.label3d(pod, "R-2", Vector3(0, 1.1, 1.36), 40, Color(0.15, 0.15, 0.15), 0.008)
	var open := rs == "active"
	var door := Node3D.new()
	door.position = Vector3(0, 0.1, 1.3)
	pod.add_child(door)
	Build.box(door, Vector3(1.4, 1.3, 0.08), shell, Vector3(0, 0.65, 0))
	door.rotation_degrees.x = 80.0 if open else 0.0
	# Parachute lying across the ground behind the pod, striped.
	for i in 6:
		var a := -0.9 + i * 0.36
		var q := Habitat.LANDING + Vector2(cos(a), sin(a) - 1.4) * 3.2
		Build.box(n, Vector3(1.3, 0.04, 2.4), Mats.solid(Color(1.0, 0.45, 0.15) if i % 2 == 0 else Color(0.95, 0.95, 0.92), 0.95),
			Chapter3.ground(q, 0.05), Vector3(0, -rad_to_deg(a) + 90.0, 0))
	for i in 3:
		Build.segment(n, lp + Vector3(0, 1.9, 0), Chapter3.ground(Habitat.LANDING + Vector2(-1.5 + i * 1.5, -3.0), 0.05), 0.01, _dark)
	if rs == "landed":
		Interactable.make(n, "rover", "Landing pod R-2", lp + Vector3(0, 0, 1.6), 2.6, "Earth landing pod: one rover inside, intact.")
		if _pod_anim and not Settings.reduced_motion:
			_pod_anim = false
			pod.position.y += 60.0
			var tw := pod.create_tween()
			tw.tween_property(pod, "position:y", lp.y, 3.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_callback(func() -> void:
				if camera != null:
					camera.shake = 0.5
				Audio.play("clunk", -2.0, 0.7))


func _build_rover() -> void:
	_rover = Node3D.new()
	_rover.name = "Rover"
	add_child(_rover)
	var body := Mats.solid(Color(0.88, 0.88, 0.86), 0.45, 0.2)
	var dark := Mats.solid(Color(0.15, 0.15, 0.16), 0.8)
	Build.box(_rover, Vector3(1.3, 0.35, 2.0), body, Vector3(0, 0.62, 0))
	Build.box(_rover, Vector3(1.34, 0.08, 2.04), _orange, Vector3(0, 0.46, 0))
	Build.box(_rover, Vector3(1.15, 0.06, 1.2), dark, Vector3(0, 0.83, 0.25))
	for x in [-0.58, 0.58]:
		Build.box(_rover, Vector3(0.05, 0.18, 1.2), _steel, Vector3(x, 0.92, 0.25))
	# Mast with a camera head facing forward (-z).
	Build.cyl(_rover, 0.04, 0.04, 0.8, _steel, Vector3(0.35, 1.2, -0.75), Vector3.ZERO, 6)
	Build.box(_rover, Vector3(0.3, 0.16, 0.2), dark, Vector3(0.35, 1.65, -0.75))
	_rover_light = Mats.emissive(Color(0.4, 0.95, 1.0), 1.8)
	Build.sphere(_rover, 0.05, _rover_light, Vector3(0.28, 1.66, -0.86), Vector3.ONE, 6)
	Build.sphere(_rover, 0.05, _rover_light, Vector3(0.42, 1.66, -0.86), Vector3.ONE, 6)
	for z in [-0.75, 0.0, 0.75]:
		for x in [-0.78, 0.78]:
			var w := Node3D.new()
			w.position = Vector3(x, 0.3, z)
			_rover.add_child(w)
			Build.cyl(w, 0.3, 0.3, 0.22, dark, Vector3.ZERO, Vector3(0, 0, 90), 12)
			Build.cyl(w, 0.14, 0.14, 0.24, _steel, Vector3.ZERO, Vector3(0, 0, 90), 8)
			_rover_wheels.append(w)
	_rover_cargo = Node3D.new()
	_rover_cargo.position = Vector3(0, 0.86, 0.35)
	_rover.add_child(_rover_cargo)
	_pot(_rover_cargo)
	_rover_cargo.visible = false
	_rover_it = Interactable.make(_rover, "rover", "Rover R-2", Vector3.ZERO, 2.2, "Rover R-2: six wheels, a cargo bed, a follow camera.")
	_rover_it.focus_bias = 1.0
	var rp := Habitat.rover_pos()
	_rover.position = Chapter3.ground(rp)
	_rover.rotation.y = float(Habitat.rover().get("yaw", 0.0))


func _update_rover(delta: float) -> void:
	if _rover == null:
		return
	var r := Habitat.rover()
	var cur := Vector2(_rover.position.x, _rover.position.z)
	var speed := 0.0
	if bool(r["follow"]) and player != null:
		var back := player.global_position + player.global_basis.z * 3.2
		var goal := Vector2(back.x, back.z)
		var to := goal - cur
		var dist := to.length()
		var pdist := cur.distance_to(Vector2(player.global_position.x, player.global_position.z))
		if dist > 0.6 and pdist > 2.6:
			speed = clampf(dist * 1.8, 0.0, 8.0)
			var stepv := to.normalized() * minf(speed * delta, dist)
			var nxt := cur + stepv
			# Never drive into the ship hull.
			if not Works.SHIP_KEEP_OUT.grow(-2.0).has_point(nxt):
				cur = nxt
			var want := atan2(-to.x, -to.y)
			_rover.rotation.y = lerp_angle(_rover.rotation.y, want, clampf(delta * 5.0, 0.0, 1.0))
	if absf(cur.x) > Terrain.BOUND - 2.0 or absf(cur.y) > Terrain.BOUND - 2.0:
		cur = cur.clamp(Vector2.ONE * -(Terrain.BOUND - 2.0), Vector2.ONE * (Terrain.BOUND - 2.0))
	var g := Terrain.height(cur.x, cur.y)
	_rover.position = Vector3(cur.x, g, cur.y)
	# Pitch with the ground along the heading.
	var fwd := Vector2(-sin(_rover.rotation.y), -cos(_rover.rotation.y))
	var pitch := atan2(Terrain.height(cur.x + fwd.x, cur.y + fwd.y) - Terrain.height(cur.x - fwd.x, cur.y - fwd.y), 2.0)
	_rover.rotation.x = lerpf(_rover.rotation.x, pitch, clampf(delta * 4.0, 0.0, 1.0))
	for w in _rover_wheels:
		w.rotation.x -= speed * delta / 0.3
	if _rover_light != null:
		_rover_light.emission_energy_multiplier = 1.8 if bool(r["follow"]) else (0.6 + 0.6 * sin(_t * 3.0))
	Habitat.set_rover_pos(cur, _rover.rotation.y)


# ---------------------------------------------------------------- effects

func _on_fx(kind: String, pos: Vector3) -> void:
	match kind:
		"water", "fill":
			_burst(pos + Vector3(0, 0.6, 0), Color(0.55, 0.8, 1.0, 0.9), 40, 2.2, 0.08)
			if kind == "water":
				var near: Array = Habitat.nearest_patch(Vector2(pos.x, pos.z))
				_unfold[str(near[0])] = Time.get_ticks_msec() / 1000.0
				_sync(true)
		"plant", "sample", "unload":
			_burst(pos + Vector3(0, 0.2, 0), Color(0.5, 0.4, 0.3, 0.9), 30, 1.6, 0.1)
			if kind != "sample":
				var near2: Array = Habitat.nearest_patch(Vector2(pos.x, pos.z))
				_unfold[str(near2[0])] = Time.get_ticks_msec() / 1000.0
		"bleed":
			_burst(pos + Vector3(0, 0.9, 0), Color(0.95, 0.95, 0.95, 0.7), 50, 3.0, 0.14)
		"unpack", "load", "branch":
			_burst(pos + Vector3(0, 0.3, 0), Color(0.8, 0.7, 0.55, 0.8), 30, 2.0, 0.12)


func _burst(pos: Vector3, c: Color, amount: int, speed: float, size: float) -> void:
	var p := CPUParticles3D.new()
	p.amount = amount if not Settings.reduced_motion else amount / 3
	p.lifetime = 1.2
	p.one_shot = true
	p.explosiveness = 0.85
	p.direction = Vector3(0, 1, 0)
	p.spread = 50.0
	p.gravity = Vector3(0, -6, 0)
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = Mats.particle(c)
	p.mesh = q
	p.color = c
	add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(2.0).timeout.connect(p.queue_free)


func _on_effect(e: String) -> void:
	if e == "pod_landed":
		_pod_anim = true
		_sync(true)
