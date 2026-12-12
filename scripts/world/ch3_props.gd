class_name Ch3Props
extends Node3D
## Everything Chapter 3 adds to Ship Valley: survey flags around the lake, the plants
## of the Habitat simulation (drawn from its state, so a reload shows exactly what the
## save holds), the drip manifold and its branches, the feed line to the ship, the
## rover with its landing pod, and the loader pallet at the ramp.

const DRY := Color(0.56, 0.47, 0.3)
const STRESSED := Color(0.66, 0.62, 0.34)

var player: Explorer
var camera: IsoCamera
var _groups: Dictionary = {}
var _rover: Node3D
var _rover_cargo: Node3D
var _rover_parts: Node3D  # ship parts riding on the bed (side task)
var _rover_parts_n := -1
var _rover_wheels: Array[Node3D] = []
var _rover_it: Interactable
var _rover_light: StandardMaterial3D
## R-2's storm drill as last seen, and its drive through the garage door (0..1).
var _rv_storm_was := "?"
## Storm covers as last built, to animate the throw (on) and the fold (off).
var _cover_seen: Dictionary = {}
var _rv_gar_t := 1.0
var _rv_gar_dir := 0
var _unfold: Dictionary = {}  # patch -> real time of the last watering
var _t := 0.0
var _steel: StandardMaterial3D
var _dark: StandardMaterial3D
var _drip: StandardMaterial3D
var _flag: StandardMaterial3D
var _orange: StandardMaterial3D
var _pod_anim := false
var _sync_t := 0.0
var _sway: Array = []  # [plant node, phase, amplitude]
var _moss: StandardMaterial3D
# Rover arm: shoulder yaw base, upper link, elbow, gripper fingers.
var _arm_base: Node3D
var _arm_upper: Node3D
var _arm_elbow: Node3D
var _arm_grip: Node3D
var _fingers: Array[Node3D] = []
var _arm_now := Vector3.ZERO  # current gripper target, rover-local
var _arm_from := Vector3.ZERO
var _job: Dictionary = {}  # rover errand: drive to a spot, then a list of arm moves
var _carry: Node3D  # pot held by the gripper
var _pad_pot: Node3D
var _carry_kind := ""
var _carry_pot := ""  # which pot the rover's arm is moving: "veil" or a tree species
var _rover_cargo_kind := ""
var _standin: Node3D  # the pot left on the pad until the arm takes it
const ARM_SHOULDER := Vector3(-0.42, 1.02, -0.62)
const ARM_L1 := 0.95
const ARM_L2 := 0.9
const ARM_STOW := Vector3(-0.42, 1.25, -0.1)
const BED := Vector3(0.0, 0.9, 0.38)


func _ready() -> void:
	name = "Ch3Props"
	_steel = Mats.solid(Color(0.58, 0.58, 0.6), 0.4, 0.6)
	_dark = Mats.solid(Color(0.12, 0.11, 0.11), 0.9)
	_drip = Mats.solid(Color(0.08, 0.09, 0.1), 0.6)
	_flag = Mats.solid(Color(0.35, 0.85, 0.45), 0.6)
	_orange = Mats.solid(Color(1.0, 0.5, 0.12), 0.6)
	_moss = StandardMaterial3D.new()
	_moss.vertex_color_use_as_albedo = true
	_moss.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_moss.roughness = 1.0
	_moss.render_priority = -1
	Chapter3.fx.connect(_on_fx)
	Chapter4.fx.connect(_on_fx4)
	Chapter5.fx.connect(_on_fx)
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
	# Rebuilding checks compare every bed's state: a few times a second is plenty.
	_sync_t -= delta
	if _sync_t <= 0.0:
		_sync_t = 0.15
		_sync(false)
	_update_sway()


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
	var n := _group("flags", _fl(Chapter3.BRIEF) + _fl(Chapter3.FAR_TALK) + str(Weather.broken()), force)
	if n != null and brief:
		_build_flags(n)
	if not brief:
		return
	var folded := Habitat.is_folded()
	var night := Habitat.is_night()
	for p in Habitat.PATCH_ORDER:
		var sig := "f%s%s%s" % [folded, night, Weather.is_covered(p)]
		for k in Habitat.plants_in(p):
			var pl: Dictionary = Habitat.plants_in(p)[k]
			sig += "|%s%.2f%s%s" % [k, snappedf(float(pl["cov"]), 0.02), pl["state"], pl["watered"]]
		n = _group("plants_" + p, sig, force)
		if n != null:
			_build_patch(n, p, folded, night)
	_sync_wild(force, folded, night)
	var hb := Habitat.h()
	var sig2 := _fl(Chapter3.IRR_TALK) + _fl(Chapter3.MANIFOLD_MARK) + _fl(Chapter3.MANIFOLD) + str(hb["branches"]) + str(hb["fault"]) \
		+ _fl(Chapter3.FAR_TALK) + _fl(Chapter3.RELAY_MARK) + _fl(Chapter3.RELAY)
	var jr := Works.find_job("install_relay")
	if not jr.is_empty():
		sig2 += "r%.1f" % Works.job_progress(jr)
	var j := Works.find_job("install_manifold")
	if not j.is_empty():
		sig2 += "p%.1f" % Works.job_progress(j)
	n = _group("irrigation", sig2, force)
	if n != null:
		_build_irrigation(n)
		Build.merge_static(n, self)
	n = _group("shore", _fl(Chapter3.COMPARED) + str(hb["canister"]), force)
	if n != null:
		_build_shore(n)
	n = _group("loader", _fl(Chapter3.IRR_TALK) + _fl(Chapter3.POTTED) + _fl(Chapter3.LOADED) + Chapter3.tree_pot() + str(Chapter3.tray()["k"]), force)
	if n != null:
		_build_loader(n)
	var rs := str(Habitat.rover()["state"])
	n = _group("pod", rs + Chapter3.pod_state(), force)
	if n != null:
		_build_pod(n, rs)
	n = _group("park", rs, force)
	if n != null and rs == "active":
		_build_park(n)
	if rs == "active" and _rover == null:
		_build_rover()
	if _rover != null and _rover_cargo != null and _job.is_empty():
		var want := _bed_pot()
		if want != "" and want != _rover_cargo_kind:
			for c in _rover_cargo.get_children():
				c.queue_free()
			_pot(_rover_cargo, want)
			_rover_cargo_kind = want
		_rover_cargo.visible = want != ""
	n = _group("ship_parts", _fl(Chapter3.PARTS_TALK) + str(Chapter3.parts()), force)
	if n != null and GameState.has_flag(Chapter3.PARTS_TALK):
		_build_ship_parts(n)
	var ore := Chapter4.rover_ore() if GameState.has_flag(Chapter4.BRIEF) else 0
	var crates := 1000 if Chapter3.pod_state() == "loaded" else 0
	if _rover_parts != null and _job.is_empty() and Chapter3.parts_in("rover") + ore * 100 + crates != _rover_parts_n:
		_rover_parts_n = Chapter3.parts_in("rover") + ore * 100 + crates
		for c in _rover_parts.get_children():
			c.queue_free()
		if crates > 0:
			var stack := Node3D.new()
			_rover_parts.add_child(stack)
			_crates(stack)
		if ore > 0:
			var pile := Node3D.new()
			_rover_parts.add_child(pile)
			_ore_pile(pile, ore)
		var i := 0
		for k in Chapter3.PART_ORDER:
			if Chapter3.part_state(k) == "rover":
				var holder := Node3D.new()
				holder.position = Vector3((i % 2) * 0.36 - 0.18, 0.02 + (i / 2) * 0.3, 0.0)
				holder.scale = Vector3.ONE * 0.55
				holder.rotation.y = 0.4 * i
				_rover_parts.add_child(holder)
				_part_model(holder, k, false)
				i += 1


# ------------------------------------------------------------------ flags

func _build_flags(n: Node3D) -> void:
	for p in Habitat.visible_patches():
		var q := Habitat.patch_pos(p)
		var fp := Chapter3.ground(Habitat.flag_xz(p))
		if Weather.flag_broken(p):
			# Knocked flat by the storm: pole on the ground, flag torn, sensor box on its side.
			Build.cyl(n, 0.04, 0.04, 1.8, _steel, fp + Vector3(0.9, 0.08, 0.1), Vector3(0, 0, 88), 6)
			Build.box(n, Vector3(0.45, 0.3, 0.03), _flag, fp + Vector3(1.7, 0.06, 0.35), Vector3(80, 20, 0))
		else:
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


## Storm cover: a pale tarp tent pegged over the bed. Thrown on, it flies from E-1 as a
## white bundle, lands in the middle of the bed and pops open into the tent, pegs last.
func _build_cover(n: Node3D, p: String, animate: bool) -> void:
	var c := Habitat.patch_pos(p)
	var pr := float(Habitat.PATCHES[p]["r"])
	var tarp := Mats.solid(Color(0.92, 0.91, 0.86), 0.9)
	var tr := pr * 0.75
	var centre := Chapter3.ground(c, -0.05)
	var dome := Build.sphere(n, 1.0, tarp, centre, Vector3(tr, 0.75, tr), 16)
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# Seams across the tent.
	var seam := Mats.solid(Color(0.75, 0.73, 0.66), 0.9)
	for k in 3:
		var ring := Build.torus(n, 0.98, 1.0, seam, centre, Vector3(90, 60.0 * k, 0), Vector3(tr, 0.75, tr))
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if animate:
			ring.visible = false
			get_tree().create_timer(1.6).timeout.connect(func() -> void:
				if is_instance_valid(ring):
					ring.visible = true)
	var pegs: Array[Node3D] = []
	for k in 6:
		var a := TAU * k / 6.0
		var pg := Chapter3.ground(c + Vector2(cos(a), sin(a)) * tr, 0.05)
		pegs.append(Build.cyl(n, 0.03, 0.03, 0.3, _orange, pg, Vector3.ZERO, 5))
	if not animate:
		return
	# The throw: a bundle arcs from E-1 to the bed, then the tent springs open.
	var from := player.global_position + Vector3(0, 0.9, 0)
	var bundle := Build.sphere(n, 0.28, tarp, from, Vector3(1.0, 0.8, 1.0), 10)
	var land := centre + Vector3(0, 0.3, 0)
	dome.scale = Vector3(0.05, 0.05, 0.05)
	dome.visible = false
	for pg in pegs:
		pg.visible = false
	var tw := bundle.create_tween()
	tw.tween_method(func(u: float) -> void:
		var q := from.lerp(land, u)
		q.y += sin(u * PI) * (2.0 + from.distance_to(land) * 0.15)
		bundle.position = q
		bundle.rotation = Vector3(u * 9.0, u * 5.0, 0), 0.0, 1.0, 0.7)
	tw.tween_callback(func() -> void:
		bundle.queue_free()
		dome.visible = true
		_burst(land, Color(0.95, 0.94, 0.9, 0.8), 22, 1.6, 0.08)
		Audio.play("clunk", -10.0, 1.6))
	var tw2 := dome.create_tween()
	tw2.tween_interval(0.7)
	tw2.tween_property(dome, "scale", Vector3(tr, 0.75, tr), 0.75).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in pegs.size():
		var pg := pegs[i]
		var tw3 := pg.create_tween()
		tw3.tween_interval(1.45 + 0.08 * i)
		tw3.tween_callback(func() -> void: pg.visible = true)


## Taking the cover off: the tent folds down into a bundle that hops back to E-1.
func _fold_cover(n: Node3D, p: String) -> void:
	var c := Habitat.patch_pos(p)
	var tr := float(Habitat.PATCHES[p]["r"]) * 0.75
	var tarp := Mats.solid(Color(0.92, 0.91, 0.86), 0.9)
	var centre := Chapter3.ground(c, -0.05)
	var dome := Build.sphere(n, 1.0, tarp, centre, Vector3(tr, 0.75, tr), 16)
	var tw := dome.create_tween()
	tw.tween_property(dome, "scale", Vector3(0.28, 0.24, 0.28), 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(dome, "position", centre + Vector3(0, 0.3, 0), 0.1)
	var to := player.global_position + Vector3(0, 0.9, 0)
	var start := centre + Vector3(0, 0.3, 0)
	tw.tween_method(func(u: float) -> void:
		var q := start.lerp(to, u)
		q.y += sin(u * PI) * 1.6
		dome.position = q, 0.0, 1.0, 0.55)
	tw.tween_callback(dome.queue_free)


func _build_patch(n: Node3D, p: String, folded: bool, night := false) -> void:
	var plants := Habitat.plants_in(p)
	if plants.is_empty():
		return
	var c := Habitat.patch_pos(p)
	var pr := float(Habitat.PATCHES[p]["r"])
	var tot := Habitat.total_cov(p)
	if tot > 0.02:
		n.add_child(_ground_patch(c, pr * (0.55 + 0.7 * sqrt(tot)), clampf(0.35 + tot * 1.4, 0.0, 1.0)))
	var covered := Weather.is_covered(p)
	var was: bool = _cover_seen.get(p, covered)
	_cover_seen[p] = covered
	var animate := was != covered and player != null and not Settings.reduced_motion \
		and player.global_position.distance_to(Chapter3.ground(c)) < 30.0
	if covered:
		_build_cover(n, p, animate)
		return
	if animate:
		_fold_cover(n, p)
	var grow := Time.get_ticks_msec() / 1000.0 - float(_unfold.get(p, -100.0)) < 3.0
	for k in plants:
		var pl: Dictionary = plants[k]
		var cv := float(pl["cov"])
		var st := str(pl["state"])
		var rng := _rng_for(p, k)
		var tree: bool = k in PlantModels.TREES
		var count := 1 if k == "veil" else clampi(1 + int(cv * 18.0), 1, 16)
		var spread := 0.5 + pr * sqrt(cv) * 1.1
		var palm: bool = k == "stiltpalm"
		if tree:
			# A sapling in the pit grows into a tree; a full grove gets two more round it.
			count = clampi(1 + int(cv * 3.4), 1, 3)
			spread = pr * 0.55
		if palm:
			# A stand of palms: more of them as the patch fills, spread over it.
			count = clampi(1 + int(cv * 5.0), 1, 5)
			spread = pr * 0.8
		for i in count:
			var a := rng.randf() * TAU
			var d := sqrt(rng.randf()) * spread if i > 0 else 0.6
			if tree:
				d = 0.0 if i == 0 else spread * rng.randf_range(0.75, 1.0)
			var q := c + Vector2(cos(a), sin(a)) * d
			var scl := rng.randf_range(0.75, 1.15) * (0.55 + 0.6 * minf(cv * 2.5, 1.0))
			if tree:
				scl = (0.18 + 0.82 * clampf(cv / 0.6, 0.0, 1.0)) * (1.0 if i == 0 else rng.randf_range(0.55, 0.8))
			if palm:
				# Palms keep climbing for as long as the stand fills, the first one tallest.
				scl = palm_scale(cv) * (1.0 if i == 0 else rng.randf_range(0.6, 0.9))
			var node := Node3D.new()
			node.position = Chapter3.ground(q, -0.02)
			node.rotation.y = rng.randf() * TAU
			n.add_child(node)
			PlantModels.build(k, node, st, night, rng, folded)
			node.scale = Vector3.ONE * scl
			if night and k == "brush":
				node.scale = Vector3(scl * 0.9, scl * 0.72, scl * 0.9)  # huddled against the cold
			_sway.append([node, rng.randf() * TAU, float(PlantModels.SWAY.get(k, 0.05))])
			if palm:
				_palm_body(n, node.position, scl)
			if grow and not Settings.reduced_motion:
				node.scale = Vector3.ONE * scl * 0.35
				var tw := node.create_tween()
				tw.tween_property(node, "scale", Vector3.ONE * scl, 1.8).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT).set_delay(rng.randf() * 0.5)


## Plants lean and nod in the wind; stronger on windy patches, never with reduced motion.
func _update_sway() -> void:
	if _sway.is_empty():
		return
	var live: Array = []
	var w := 0.0 if Settings.reduced_motion else 1.0
	for e in _sway:
		if not is_instance_valid(e[0]):
			continue
		var nd: Node3D = e[0]
		live.append(e)
		var ph := float(e[1])
		var amp := float(e[2]) * w
		nd.rotation.z = (sin(_t * 1.6 + ph) + 0.4 * sin(_t * 3.7 + ph * 2.0)) * amp
		nd.rotation.x = sin(_t * 1.1 + ph * 1.3) * amp * 0.6
	_sway = live


## Moss and seedling carpet under a patch: muted greens speckled with sand, fading softly
## into the ground at a patchy edge (no hard rim).
## Wild plots (Wild autoload): one small group each, rebuilt only when that plot changes
## noticeably; groups of plots that died back are dropped.
func _sync_wild(force: bool, folded: bool, night: bool) -> void:
	if not Wild.unlocked():
		return
	var seen := {}
	for pl: Dictionary in Wild.plots():
		var key := "wild_%d_%d" % [int(float(pl["x"]) * 10.0), int(float(pl["z"]) * 10.0)]
		seen[key] = true
		var steps := 30.0 if str(pl["k"]) == "stiltpalm" else 8.0  # a palm's height shows every bit of growth
		var sig := "%s|%d|%s|%s%s" % [pl["k"], int(float(pl["cov"]) * steps), pl["state"], folded, night]
		var n := _group(key, sig, force)
		if n != null:
			_build_wild(n, pl, folded, night)
	for key in _groups.keys():
		if str(key).begins_with("wild_") and not seen.has(key):
			(_groups[key]["node"] as Node3D).queue_free()
			_groups.erase(key)


## Height share of a Stiltpalm at cover cv: a knee-high sprout grows to full height (~14 m).
static func palm_scale(cv: float) -> float:
	return 0.05 + 0.95 * pow(clampf(cv / 0.8, 0.0, 1.0), 1.15)


## A trunk E-1 bumps into instead of driving through.
func _palm_body(n: Node3D, at: Vector3, scl: float) -> void:
	if scl < 0.12:
		return
	var r := 0.3 * scl + 0.1
	Build.static_box(n, Vector3(r * 2.0, 2.0, r * 2.0), at + Vector3(0, 1.0, 0))


func _build_wild(n: Node3D, pl: Dictionary, folded: bool, night: bool) -> void:
	var k := str(pl["k"])
	var c := Vector2(float(pl["x"]), float(pl["z"]))
	var cv := float(pl["cov"])
	var st := str(pl["state"])
	var rng := _rng_for("wild%d,%d" % [int(c.x * 10.0), int(c.y * 10.0)], k)
	var water := Wild.aquatic(k)
	if not water and cv > 0.03:
		n.add_child(_ground_patch(c, 0.7 + 1.1 * sqrt(cv), clampf(0.3 + cv * 1.4, 0.0, 1.0), 18))
	var count := 1 + int(cv * 3.0) if not water else 1 + int(cv * 5.0)
	if k == "stiltpalm":
		count = 1
	for i in count:
		var a := rng.randf() * TAU
		var d := 0.0 if i == 0 else sqrt(rng.randf()) * (0.4 + 0.9 * sqrt(cv))
		var q := c + Vector2(cos(a), sin(a)) * d
		var node := Node3D.new()
		if water:
			node.position = Vector3(q.x, Terrain.height(q.x, q.y) + maxf(Works.water_depth(q), 0.0) + 0.02, q.y)
		else:
			node.position = Chapter3.ground(q, -0.02)
		node.rotation.y = rng.randf() * TAU
		n.add_child(node)
		PlantModels.build(k, node, st, night, rng, folded)
		var scl := rng.randf_range(0.75, 1.1) * (0.5 + 0.6 * minf(cv * 2.5, 1.0))
		if k == "stiltpalm":
			scl = palm_scale(cv) * rng.randf_range(0.85, 1.05)
			_palm_body(n, node.position, scl)
		node.scale = Vector3.ONE * scl
		_sway.append([node, rng.randf() * TAU, float(PlantModels.SWAY.get(k, 0.05))])


func _ground_patch(c: Vector2, radius: float, density_or_tint: Variant, segs := 56) -> MeshInstance3D:
	var density := 1.0 if density_or_tint is Color else float(density_or_tint)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := maxi(int(radius / 0.4), 4) if segs > 30 else 3
	var noise := FastNoiseLite.new()
	noise.seed = int(c.x * 13.0 + c.y * 7.0)
	noise.frequency = 0.9
	var moss_a := Color(0.36, 0.43, 0.24)
	var moss_b := Color(0.28, 0.38, 0.22)
	var sand := Color(0.6, 0.48, 0.36)
	if density_or_tint is Color:  # plain dug earth
		moss_a = density_or_tint
		moss_b = (density_or_tint as Color).darkened(0.15)
		sand = moss_a
	var pts := []
	for ri in rings + 1:
		var row := []
		var r := radius * float(ri) / rings
		for si in segs:
			var a := TAU * si / segs
			var q := c + Vector2(cos(a), sin(a)) * r
			var n1 := noise.get_noise_2dv(q)
			var n2 := noise.get_noise_2dv(q * 3.1 + Vector2(40, 40))
			var edge := 1.0 - smoothstep(radius * 0.35, radius * (1.0 + 0.25 * n1), r)
			var col := moss_a.lerp(moss_b, 0.5 + 0.5 * n2).lerp(sand, clampf(0.25 - n2 * 0.5, 0.0, 0.6) * (1.0 - density * 0.5))
			col.a = clampf(edge * (0.75 + 0.35 * n1) * (0.55 + 0.45 * density), 0.0, 0.92)
			row.append([Vector3(q.x, Terrain.height(q.x, q.y) + 0.04, q.y), col])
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
				st.set_normal(Vector3.UP)
				st.add_vertex(v[0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _moss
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


## Drip tape follows the shore round the lake, then runs out to the patch. Far beds are
## fed from the relay instead, in a straight run.
func branch_path(p: String) -> Array:
	if Habitat.is_far(p):
		return [Habitat.RELAY, Habitat.patch_pos(p)]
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
	_build_relay(n)
	Interactable.make(n, "manifold", "Drip manifold" if built else "Lake shore: manifold site", mp, 2.4,
		"Drip manifold: draws from the lake, feeds the shore patches and the ship tank." if built else "")


## The relay line: from the manifold along the north shore to a small pump east of the
## lake, which feeds the far beds.
func relay_path() -> Array:
	var b := WorldLayout.basin_site()
	var m := Habitat.MANIFOLD
	var t := Habitat.RELAY
	var a0 := (m - b).angle()
	var a1 := (t - b).angle()
	var da := wrapf(a1 - a0, -PI, PI)
	var pts := [m]
	var steps := int(absf(da) / 0.25)
	for i in range(1, steps + 1):
		var a := a0 + da * float(i) / float(steps)
		pts.append(b + Vector2(cos(a), sin(a)) * 14.0)
	pts.append(t)
	return pts


func _build_relay(n: Node3D) -> void:
	if not GameState.has_flag(Chapter3.FAR_TALK):
		return
	var rp := Chapter3.ground(Habitat.RELAY)
	var built := GameState.has_flag(Chapter3.RELAY)
	if not GameState.has_flag(Chapter3.RELAY_MARK) or not built:
		Build.cyl(n, 0.05, 0.05, 1.6, _steel, rp + Vector3(0, 0.8, 0), Vector3.ZERO, 6)
		Build.box(n, Vector3(0.5, 0.3, 0.03), _orange, rp + Vector3(0.27, 1.42, 0))
		Build.label3d(n, "RELAY SITE", rp + Vector3(0, 2.2, 0), 32, Color(1.0, 0.75, 0.4), 0.008, true)
		var j := Works.find_job("install_relay")
		if not j.is_empty() and Works.job_progress(j) > 0.0:
			var pts := relay_path()
			var cut := int(round((pts.size() - 1) * Works.job_progress(j)))
			if cut >= 1:
				_line_on_ground(n, pts.slice(0, cut + 1), 0.06, _dark, 0.06)
	else:
		_line_on_ground(n, relay_path(), 0.05, Mats.solid(Color(0.75, 0.73, 0.68), 0.5, 0.2), 0.07)
		# Relay pump: a low housing on a pad, a pressure tank and a lamp.
		Build.box(n, Vector3(1.3, 0.1, 1.0), Mats.solid(Color(0.3, 0.29, 0.28), 0.8), rp + Vector3(0, 0.05, 0))
		Build.static_box(n, Vector3(1.2, 0.8, 0.9), rp + Vector3(0, 0.4, 0))
		Build.box(n, Vector3(0.7, 0.5, 0.6), _orange, rp + Vector3(0.2, 0.35, 0))
		Build.cyl(n, 0.28, 0.28, 0.7, Mats.solid(Color(0.85, 0.86, 0.84), 0.45, 0.2), rp + Vector3(-0.35, 0.45, 0), Vector3.ZERO, 14)
		var ok := Habitat.relay_ok()
		Build.sphere(n, 0.08, Mats.emissive(Color(0.3, 1.0, 0.5) if ok else Color(1.0, 0.3, 0.2), 2.0), rp + Vector3(0.2, 0.68, 0), Vector3.ONE, 8)
		var fl := Habitat.relay_flow()
		Build.label3d(n, "RELAY\n%.1f / %.1f L/min" % [float(fl[0]), Habitat.RELAY_CAP] if ok else "RELAY\nNO FLOW", rp + Vector3(0, 1.7, 0), 28,
			Color(0.6, 1.0, 0.7) if ok else Color(1.0, 0.45, 0.35), 0.008, true)
	Interactable.make(n, "relay", "Relay line" if built else "Relay site", rp, 2.2,
		"Relay pump: carries %.1f L/min from the manifold to the far beds." % Habitat.RELAY_CAP if built else "")


func _build_shore(n: Node3D) -> void:
	if not GameState.has_flag(Chapter3.COMPARED):
		return
	var s := Chapter3.lake_shore()
	var sp := Chapter3.ground(s)
	Build.cyl(n, 0.05, 0.05, 1.0, _steel, sp + Vector3(0, 0.5, 0), Vector3.ZERO, 6)
	Build.box(n, Vector3(0.32, 0.22, 0.03), Mats.solid(Color(0.25, 0.6, 1.0), 0.6), sp + Vector3(0.18, 0.9, 0))
	Build.label3d(n, "WATER POINT", sp + Vector3(0, 1.4, 0), 26, Color(0.6, 0.85, 1.0), 0.007, true)
	Interactable.make(n, "lake_shore", "Lake edge", sp, 2.0, "")


## Cargo pad beside the ramp foot: a roller conveyor runs down from the ship's hatch
## along the ramp edge to a steel deck with a beacon. Cargo for the rover arrives here.
func _build_loader(n: Node3D) -> void:
	if not GameState.has_flag(Chapter3.IRR_TALK):
		return
	var lp := Chapter3.ground(Habitat.LOADER)
	var deck := Mats.solid(Color(0.42, 0.44, 0.47), 0.5, 0.5)
	# Deck on four feet, hazard-striped rim.
	Build.box(n, Vector3(1.9, 0.14, 1.9), deck, lp + Vector3(0, 0.22, 0))
	for k in 8:
		var col := _orange if k % 2 == 0 else _dark
		var t := -0.83 + k * 0.237
		Build.box(n, Vector3(0.24, 0.05, 0.1), col, lp + Vector3(t, 0.3, 0.92))
		Build.box(n, Vector3(0.24, 0.05, 0.1), col, lp + Vector3(t, 0.3, -0.92))
	for x in [-0.8, 0.8]:
		for z in [-0.8, 0.8]:
			Build.box(n, Vector3(0.16, 0.3, 0.16), _dark, lp + Vector3(x, 0.08, z))
	# Conveyor from the hatch collar down along the ramp's east edge.
	var top := Vector3(Terrain.RAMP_X + 1.95, 1.45, 4.3)
	var bot := Vector3(lp.x - 0.2, lp.y + 0.36, lp.z - 0.95)
	var frame := Mats.solid(Color(0.3, 0.31, 0.33), 0.5, 0.6)
	var dir := (bot - top)
	var len := dir.length()
	for s2 in [-1.0, 1.0]:
		var off := Vector3(0.3 * s2, 0, 0)
		Build.segment(n, top + off, bot + off, 0.04, frame)
	var slope := rad_to_deg(atan2(top.y - bot.y, bot.z - top.z))
	Build.box(n, Vector3(0.5, 0.025, len), Mats.solid(Color(0.13, 0.13, 0.14), 0.9), top.lerp(bot, 0.5) + Vector3(0, 0.075, 0), Vector3(slope, 0, 0))
	var rollers := int(len / 0.35)
	for i in rollers + 1:
		var q := top.lerp(bot, float(i) / rollers)
		Build.cyl(n, 0.045, 0.045, 0.56, _steel, q + Vector3(0, 0.02, 0), Vector3(0, 0, 90), 8)
	for i in 4:
		var q := top.lerp(bot, 0.15 + i * 0.25)
		Build.segment(n, q + Vector3(0, -0.04, 0), Vector3(q.x, Terrain.height(q.x, q.z), q.z), 0.035, frame)
	# Collision: an upright wall under the belt, flat on the ground and stopping short of
	# the deck, so nothing can wedge itself between the tilted belt, the ramp and the pad.
	var ta := Vector2(top.x, top.z)
	var tb := Vector2(bot.x, bot.z) - Vector2(bot.x - top.x, bot.z - top.z).normalized() * 0.35
	var flat := ta.distance_to(tb)
	var mid2 := (ta + tb) * 0.5
	var yaw := rad_to_deg(atan2(tb.x - ta.x, tb.y - ta.y))
	Build.static_box(n, Vector3(0.6, 1.4, flat), Vector3(mid2.x, Terrain.height(mid2.x, mid2.y) + 0.6, mid2.y), Vector3(0, yaw, 0))
	# Fill the narrow wedge between the ramp's east edge and that wall, so E-1 cannot drive
	# into it and jam: a solid block from the ramp edge to the wall's west face, up to where
	# the gap is wide enough to turn round in.
	var along := (tb - ta).normalized()
	var west := Vector2(-along.y, along.x) if along.y > 0.0 else Vector2(along.y, -along.x)
	var edge_x := Terrain.RAMP_X + 1.52
	var z_end := ta.y + (tb.y - ta.y) * 0.75
	var w0 := ta + west * 0.3
	var w1 := w0 + along * ((z_end - ta.y) / maxf(along.y, 0.01))
	var pts := PackedVector3Array()
	for y in [-0.3, 1.3]:
		pts.append(Vector3(edge_x, y, ta.y))
		pts.append(Vector3(maxf(w0.x, edge_x + 0.05), y, w0.y))
		pts.append(Vector3(w1.x, y, w1.y))
		pts.append(Vector3(edge_x, y, w1.y))
	var fill := StaticBody3D.new()
	fill.collision_mask = 0
	var fcs := CollisionShape3D.new()
	var fsh := ConvexPolygonShape3D.new()
	fsh.points = pts
	fcs.shape = fsh
	fill.add_child(fcs)
	n.add_child(fill)
	# Beacon post.
	Build.cyl(n, 0.04, 0.05, 1.3, _steel, lp + Vector3(0.85, 0.75, 0.85), Vector3.ZERO, 6)
	var veil_on := GameState.has_flag(Chapter3.POTTED) and not GameState.has_flag(Chapter3.LOADED)
	var tree_on := Chapter3.tree_pot() == "pad"
	var on := veil_on or tree_on
	Build.sphere(n, 0.09, Mats.emissive(Color(1.0, 0.65, 0.2), 2.5 if on else 0.3), lp + Vector3(0.85, 1.45, 0.85), Vector3.ONE, 8)
	Build.label3d(n, "CARGO PAD", lp + Vector3(0, 1.6, 0), 26, Color(1.0, 0.8, 0.45), 0.007, true)
	_pad_pot = null
	if on:
		_pad_pot = Node3D.new()
		n.add_child(_pad_pot)
		_pad_pot.position = lp + Vector3(0, 0.29, 0)
		_pot(_pad_pot, "veil" if veil_on else str(Chapter3.tray()["k"]))
		# Each new pot rolls out of the hatch and down the belt the first time it is seen.
		var key := "veil" if veil_on else "tree%s" % str(Chapter3.tray()["ready"])
		var hb: Dictionary = Habitat.h()
		var fresh := (not GameState.has_flag("ch3_pot_out")) if veil_on else str(hb.get("pot_shown", "")) != key
		if not veil_on:
			hb["pot_shown"] = key
		if fresh and not Settings.reduced_motion:
			# First time E-1 sees it: the pot rolls out of the hatch and down the belt.
			_pad_pot.position = top + Vector3(0, 0.05, 0)
			var tw := _pad_pot.create_tween()
			tw.tween_interval(0.8)
			tw.tween_property(_pad_pot, "position", bot + Vector3(0, 0.05, 0), 3.2)
			tw.tween_property(_pad_pot, "position", lp + Vector3(0, 0.29, 0), 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_callback(func() -> void: Audio.play("clunk", -8.0, 1.3))
		GameState.set_flag("ch3_pot_out")
	Interactable.make(n, "loader", "Cargo pad", lp, 2.2, "")


## Ship parts out in the valley: each lies in a little scar of disturbed sand with a
## blinking recovery beacon stuck beside it.
func _build_ship_parts(n: Node3D) -> void:
	for k in Chapter3.PART_ORDER:
		if Chapter3.part_state(k) != "field":
			continue
		var q: Vector2 = Chapter3.PARTS[k]["pos"]
		var gp := Chapter3.ground(q)
		n.add_child(_ground_patch(q, 2.2, Color(0.42, 0.3, 0.22)))
		var holder := Node3D.new()
		holder.position = gp
		holder.rotation.y = float(absi(hash(k)) % 628) / 100.0
		n.add_child(holder)
		_part_model(holder, k, true)
		var bp := gp + Vector3(1.1, 0, 0.6)
		Build.cyl(n, 0.025, 0.03, 1.1, _steel, bp + Vector3(0, 0.55, 0), Vector3.ZERO, 6)
		var lamp := Build.sphere(n, 0.07, Mats.emissive(Color(1.0, 0.55, 0.2), 2.5), bp + Vector3(0, 1.15, 0), Vector3.ONE, 8)
		if not Settings.reduced_motion:
			var tw := lamp.create_tween().set_loops()
			tw.tween_property(lamp, "scale", Vector3.ONE * 0.4, 0.5)
			tw.tween_property(lamp, "scale", Vector3.ONE, 0.5)
		Interactable.make(n, "part_" + k, str(Chapter3.PARTS[k]["name"]), gp, 2.6,
			"%s, thrown clear in the landing. Too heavy for E-1; R-2's arm can lift it." % Chapter3.PARTS[k]["name"])


## Simple models of the five pieces. `scorched` adds a soot smudge where it fell.
func _part_model(n: Node3D, k: String, scorched: bool) -> void:
	var hull := Mats.solid(Color(0.86, 0.86, 0.84), 0.5, 0.2)
	var soot := Mats.solid(Color(0.14, 0.12, 0.11), 0.95)
	var metal := Mats.solid(Color(0.55, 0.56, 0.58), 0.35, 0.7)
	match k:
		"plate":
			Build.box(n, Vector3(1.6, 0.06, 1.1), hull, Vector3(0, 0.2, 0), Vector3(8, 0, 14))
			Build.box(n, Vector3(1.1, 0.02, 0.7), soot, Vector3(-0.2, 0.25, 0.1), Vector3(8, 0, 14))
			Build.box(n, Vector3(0.5, 0.06, 0.4), _orange, Vector3(0.45, 0.3, -0.3), Vector3(8, 0, 14))
		"strut":
			Build.cyl(n, 0.09, 0.09, 1.8, metal, Vector3(0, 0.15, 0), Vector3(0, 0, 84), 10)
			Build.cyl(n, 0.32, 0.36, 0.12, _dark, Vector3(0.9, 0.15, 0), Vector3(0, 0, 84), 14)
			Build.cyl(n, 0.05, 0.12, 0.25, metal, Vector3(-0.95, 0.14, 0), Vector3(0, 0, 70), 8)
		"radiator":
			for i in 6:
				Build.box(n, Vector3(0.04, 0.5, 0.9), metal, Vector3(-0.3 + i * 0.12, 0.22, 0), Vector3(0, 0, 12))
			Build.cyl(n, 0.04, 0.04, 0.8, _orange, Vector3(0, 0.05, 0.42), Vector3(0, 0, 90), 6)
		"nav":
			Build.box(n, Vector3(0.7, 0.4, 0.6), hull, Vector3(0, 0.22, 0), Vector3(0, 0, 10))
			Build.sphere(n, 0.26, Mats.solid(Color(0.15, 0.2, 0.26), 0.15, 0.6), Vector3(0.1, 0.48, 0), Vector3(1, 0.7, 1), 12)
			Build.cyl(n, 0.015, 0.015, 0.6, metal, Vector3(-0.25, 0.65, 0.2), Vector3(0, 0, -25), 5)
		"ore":
			_ore_pile(n, 3)
		"crates":
			_crates(n)
		"core":
			Build.box(n, Vector3(0.8, 0.55, 0.55), Mats.solid(Color(0.3, 0.32, 0.35), 0.6, 0.4), Vector3(0, 0.28, 0))
			for z2 in [-0.2, 0.2]:
				Build.box(n, Vector3(0.82, 0.06, 0.06), _orange, Vector3(0, 0.45, z2))
			Build.box(n, Vector3(0.2, 0.2, 0.02), Mats.emissive(Color(0.3, 0.9, 1.0), 0.6), Vector3(0.2, 0.32, 0.28))
	if scorched:
		Build.sphere(n, 0.5, soot, Vector3(0.1, -0.35, 0.1), Vector3(1.4, 0.5, 1.2), 8)


## A heap of ferrolite chunks, `count` of them (capped), on its own origin.
## Three strapped supply crates from the Meridian (on the pod floor, on R-2's bed, on the pad).
func _crates(n: Node3D) -> void:
	var wood := Mats.solid(Color(0.78, 0.74, 0.62), 0.8)
	var strap := Mats.solid(Color(0.15, 0.35, 0.75), 0.6)
	var spots := [[Vector3(-0.2, 0.15, -0.15), Vector3(0.42, 0.3, 0.42), 10.0],
		[Vector3(0.22, 0.15, 0.1), Vector3(0.4, 0.3, 0.38), -12.0], [Vector3(0.0, 0.43, 0.0), Vector3(0.34, 0.26, 0.34), 30.0]]
	for sp: Array in spots:
		var c := Node3D.new()
		c.position = sp[0]
		c.rotation_degrees.y = float(sp[2])
		n.add_child(c)
		var sz: Vector3 = sp[1]
		Build.box(c, sz, wood, Vector3.ZERO)
		Build.box(c, Vector3(sz.x + 0.01, sz.y + 0.01, 0.05), strap, Vector3.ZERO)
		Build.box(c, Vector3(0.05, sz.y + 0.01, sz.z + 0.01), strap, Vector3.ZERO)
		Build.box(c, Vector3(sz.x * 0.5, 0.005, sz.z * 0.4), _orange, Vector3(0, sz.y * 0.5 + 0.003, 0))


func _ore_pile(n: Node3D, count: int) -> void:
	var rock := Mats.solid(Color(0.16, 0.19, 0.17), 0.35, 0.8)
	var sheen := Mats.solid(Color(0.3, 0.55, 0.42), 0.25, 0.8)
	for i in mini(count, 8):
		var a := i * 2.4
		var rr := 0.12 + 0.12 * float(i % 3)
		Build.sphere(n, 0.13 + 0.03 * float(i % 2), rock if i % 3 != 0 else sheen,
			Vector3(cos(a) * rr, 0.1 + 0.07 * int(i / 4.0), sin(a) * rr * 0.8), Vector3(1.2, 0.8, 1.0), 6)


## What R-2's bed carries as a pot: "veil", a tree species, or "" for none.
func _bed_pot() -> String:
	match str(Habitat.rover()["cargo"]):
		"veil":
			return "veil"
		"tree":
			var k := str(Chapter3.tray()["k"])
			return k if k != "" else "parasol"
	return ""


## A pot ready for transplant: the Veilbloom's clay pot with its soil sack, a tall sand-filled
## urn for the Stiltpalm, or a broad ferrolite tub for the shade trees. The sapling stands in it.
func _pot(n: Node3D, kind := "") -> void:
	if kind == "":
		kind = _bed_pot() if _bed_pot() != "" else ("veil" if Chapter3.tree_pot() == "" else str(Chapter3.tray()["k"]))
	if kind == "stiltpalm":
		var clay := Mats.solid(Color(0.86, 0.72, 0.5), 0.75)
		var band := Mats.solid(Color(0.55, 0.36, 0.24), 0.8)
		Build.cyl(n, 0.17, 0.13, 0.12, clay, Vector3(0, 0.06, 0), Vector3.ZERO, 14)
		Build.cyl(n, 0.23, 0.17, 0.3, clay, Vector3(0, 0.27, 0), Vector3.ZERO, 14)
		Build.cyl(n, 0.19, 0.23, 0.16, clay, Vector3(0, 0.5, 0), Vector3.ZERO, 14)
		Build.cyl(n, 0.21, 0.21, 0.04, band, Vector3(0, 0.6, 0), Vector3.ZERO, 14)
		Build.cyl(n, 0.235, 0.235, 0.035, band, Vector3(0, 0.3, 0), Vector3.ZERO, 14)
		Build.cyl(n, 0.18, 0.18, 0.02, Mats.solid(Color(0.9, 0.78, 0.52), 0.95), Vector3(0, 0.6, 0), Vector3.ZERO, 14)
		var pv := Node3D.new()
		pv.position = Vector3(0, 0.6, 0)
		pv.scale = Vector3.ONE * 0.075
		n.add_child(pv)
		var rng := RandomNumberGenerator.new()
		rng.seed = 77
		PlantModels.build("stiltpalm", pv, "thriving", false, rng)
		return
	if kind in ["parasol", "spire"]:
		var tub := Mats.solid(Color(0.18, 0.22, 0.2), 0.4, 0.7)
		Build.cyl(n, 0.34, 0.28, 0.34, tub, Vector3(0, 0.17, 0), Vector3.ZERO, 16)
		Build.cyl(n, 0.355, 0.355, 0.05, Mats.solid(Color(0.3, 0.55, 0.42), 0.25, 0.8), Vector3(0, 0.33, 0), Vector3.ZERO, 16)
		Build.cyl(n, 0.31, 0.31, 0.03, Mats.solid(Color(0.28, 0.2, 0.15), 0.95), Vector3(0, 0.335, 0), Vector3.ZERO, 16)
		for a in 4:
			var ang := TAU * a / 4.0
			Build.box(n, Vector3(0.05, 0.3, 0.03), _orange, Vector3(cos(ang) * 0.31, 0.16, sin(ang) * 0.31), Vector3(0, -rad_to_deg(ang), 0))
		var tv := Node3D.new()
		tv.position = Vector3(0, 0.34, 0)
		tv.scale = Vector3.ONE * (0.11 if kind == "parasol" else 0.1)
		n.add_child(tv)
		var rng2 := RandomNumberGenerator.new()
		rng2.seed = 78
		PlantModels.build(kind, tv, "thriving", false, rng2)
		return
	Build.cyl(n, 0.26, 0.2, 0.36, Mats.solid(Color(0.72, 0.42, 0.26), 0.8), Vector3(0, 0.18, 0), Vector3.ZERO, 12)
	Build.cyl(n, 0.24, 0.24, 0.04, Mats.solid(Color(0.3, 0.22, 0.16), 0.95), Vector3(0, 0.35, 0), Vector3.ZERO, 12)
	var v := Node3D.new()
	v.position = Vector3(0, 0.36, 0)
	v.scale = Vector3.ONE * 0.7
	n.add_child(v)
	PlantModels.veil(v, "thriving")
	Build.box(n, Vector3(0.45, 0.28, 0.32), Mats.solid(Color(0.75, 0.68, 0.5), 0.95), Vector3(0.45, 0.14, 0.0))


# -------------------------------------------------------------- pod, rover

func _build_pod(n: Node3D, rs: String) -> void:
	if not rs in ["landed", "active"]:
		return
	var lp := Chapter3.ground(Habitat.LANDING)
	var ps := Chapter3.pod_state()
	if rs == "active" and ps == "gone":
		# Cut up and carted off: a scorched ring and a stack of panels is all that is left.
		Build.cyl(n, 1.55, 1.55, 0.02, Mats.solid(Color(0.22, 0.18, 0.16), 0.9), lp + Vector3(0, 0.01, 0), Vector3.ZERO, 16)
		return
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
	if rs == "active" and ps == "full":
		var inside := Node3D.new()
		inside.position = Vector3(0, 0.15, 0.55)
		pod.add_child(inside)
		_crates(inside)
	if rs == "active":
		var it := Interactable.make(n, "pod", "Landing pod", lp + Vector3(0, 0, 1.9), 2.4,
			"Meridian landing pod: %s" % ("three supply crates still strapped down inside." if ps == "full" else "empty now."))
		it.focus_bias = -0.3
		if Works.has_open("salvage_pod"):
			# Cut lines sprayed on the shell, ready for the heavy unit.
			for k in 3:
				Build.box(pod, Vector3(0.03, 1.4, 0.03), Mats.emissive(Color(1.0, 0.5, 0.1), 0.6), Vector3(cos(k * 2.1) * 1.32, 0.8, sin(k * 2.1) * 1.32))
	if rs == "landed":
		Interactable.make(n, "rover", "Landing pod R-2", lp + Vector3(0, 0, 1.6), 2.6, "Meridian landing pod: one rover inside, intact.")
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
	var body := Mats.solid(Color(0.9, 0.9, 0.87), 0.4, 0.2)
	var dark := Mats.solid(Color(0.15, 0.15, 0.16), 0.8)
	var glass := Mats.solid(Color(0.08, 0.12, 0.16), 0.1, 0.7)
	# Chassis: a rounded tub with a sloped nose, an orange belt line and a cargo bed.
	Build.box(_rover, Vector3(1.2, 0.34, 1.9), body, Vector3(0, 0.66, 0.05))
	Build.box(_rover, Vector3(1.1, 0.22, 0.5), body, Vector3(0, 0.62, -0.98), Vector3(-28, 0, 0))
	Build.box(_rover, Vector3(1.24, 0.07, 1.94), _orange, Vector3(0, 0.5, 0.05))
	Build.box(_rover, Vector3(1.05, 0.05, 1.15), dark, Vector3(0, 0.85, 0.38))
	for x in [-0.55, 0.55]:
		Build.box(_rover, Vector3(0.06, 0.16, 1.15), _steel, Vector3(x, 0.92, 0.38))
	Build.box(_rover, Vector3(1.05, 0.16, 0.06), _steel, Vector3(0, 0.92, 0.95))
	# Headlights and a dark sensor visor on the nose.
	for x in [-0.36, 0.36]:
		Build.box(_rover, Vector3(0.2, 0.08, 0.04), Mats.emissive(Color(1.0, 0.95, 0.8), 1.4), Vector3(x, 0.66, -1.2))
	Build.box(_rover, Vector3(0.5, 0.1, 0.05), glass, Vector3(0, 0.78, -1.08), Vector3(-28, 0, 0))
	# Rocker beams and six wheels under orange fenders.
	for x in [-0.72, 0.72]:
		Build.box(_rover, Vector3(0.08, 0.1, 1.7), _steel, Vector3(x, 0.45, 0.0))
	for z in [-0.72, 0.0, 0.72]:
		for x in [-0.78, 0.78]:
			var w := Node3D.new()
			w.position = Vector3(x, 0.28, z)
			_rover.add_child(w)
			Build.cyl(w, 0.28, 0.28, 0.24, dark, Vector3.ZERO, Vector3(0, 0, 90), 14)
			Build.cyl(w, 0.13, 0.13, 0.26, _steel, Vector3.ZERO, Vector3(0, 0, 90), 8)
			for k in 4:
				Build.box(w, Vector3(0.25, 0.06, 0.06), Mats.solid(Color(0.22, 0.22, 0.23), 0.9), Vector3.ZERO, Vector3(k * 45.0, 0, 0))
			_rover_wheels.append(w)
			Build.box(_rover, Vector3(0.28, 0.05, 0.46), _orange, Vector3(x, 0.6, z))
	# Mast with a camera head facing forward (-z), and a whip antenna.
	Build.cyl(_rover, 0.035, 0.045, 0.75, _steel, Vector3(0.38, 1.2, -0.7), Vector3.ZERO, 6)
	Build.box(_rover, Vector3(0.34, 0.18, 0.2), body, Vector3(0.38, 1.64, -0.72))
	Build.box(_rover, Vector3(0.3, 0.1, 0.03), glass, Vector3(0.38, 1.64, -0.83))
	_rover_light = Mats.emissive(Color(0.4, 0.95, 1.0), 1.8)
	Build.sphere(_rover, 0.045, _rover_light, Vector3(0.3, 1.65, -0.85), Vector3.ONE, 6)
	Build.sphere(_rover, 0.045, _rover_light, Vector3(0.46, 1.65, -0.85), Vector3.ONE, 6)
	Build.cyl(_rover, 0.008, 0.012, 0.9, _dark, Vector3(0.48, 1.3, 0.85), Vector3.ZERO, 4)
	Build.box(_rover, Vector3(0.28, 0.18, 0.3), Mats.solid(Color(0.75, 0.68, 0.5), 0.95), Vector3(0.32, 0.97, 0.7))
	_build_arm(body, dark)
	_rover_cargo = Node3D.new()
	_rover_cargo.position = BED
	_rover.add_child(_rover_cargo)
	_pot(_rover_cargo, _bed_pot() if _bed_pot() != "" else "veil")
	_rover_cargo_kind = _bed_pot() if _bed_pot() != "" else "veil"
	_rover_cargo.visible = false
	_rover_parts = Node3D.new()
	_rover_parts.position = BED
	_rover.add_child(_rover_parts)
	_rover_parts_n = -1
	_rover_it = Interactable.make(_rover, "rover", "Rover R-2", Vector3.ZERO, 2.2, "Rover R-2: six wheels, a cargo bed, a folding arm, a follow camera.")
	_rover_it.focus_bias = 1.0
	var rp := Habitat.rover_pos()
	_rover.position = Chapter3.ground(rp)
	_rover.rotation.y = float(Habitat.rover().get("yaw", 0.0))


## A static R-2 (no arm, no interaction) for the garage, where it waits out storms.
static func rover_shell(parent: Node3D) -> void:
	var body := Mats.solid(Color(0.9, 0.9, 0.87), 0.4, 0.2)
	var dark := Mats.solid(Color(0.15, 0.15, 0.16), 0.8)
	var steel := Mats.solid(Color(0.58, 0.58, 0.6), 0.4, 0.6)
	var orange := Mats.solid(Color(1.0, 0.5, 0.12), 0.6)
	var glass := Mats.solid(Color(0.08, 0.12, 0.16), 0.1, 0.7)
	Build.box(parent, Vector3(1.2, 0.34, 1.9), body, Vector3(0, 0.66, 0.05))
	Build.box(parent, Vector3(1.1, 0.22, 0.5), body, Vector3(0, 0.62, -0.98), Vector3(-28, 0, 0))
	Build.box(parent, Vector3(1.24, 0.07, 1.94), orange, Vector3(0, 0.5, 0.05))
	Build.box(parent, Vector3(1.05, 0.05, 1.15), dark, Vector3(0, 0.85, 0.38))
	for x: float in [-0.55, 0.55]:
		Build.box(parent, Vector3(0.06, 0.16, 1.15), steel, Vector3(x, 0.92, 0.38))
	Build.box(parent, Vector3(0.5, 0.1, 0.05), glass, Vector3(0, 0.78, -1.08), Vector3(-28, 0, 0))
	for x: float in [-0.72, 0.72]:
		Build.box(parent, Vector3(0.08, 0.1, 1.7), steel, Vector3(x, 0.45, 0.0))
	for z: float in [-0.72, 0.0, 0.72]:
		for x: float in [-0.78, 0.78]:
			Build.cyl(parent, 0.28, 0.28, 0.24, dark, Vector3(x, 0.28, z), Vector3(0, 0, 90), 14)
			Build.cyl(parent, 0.13, 0.13, 0.26, steel, Vector3(x, 0.28, z), Vector3(0, 0, 90), 8)
			Build.box(parent, Vector3(0.28, 0.05, 0.46), orange, Vector3(x, 0.6, z))
	Build.cyl(parent, 0.035, 0.045, 0.75, steel, Vector3(0.38, 1.2, -0.7), Vector3.ZERO, 6)
	Build.box(parent, Vector3(0.34, 0.18, 0.2), body, Vector3(0.38, 1.64, -0.72))
	Build.box(parent, Vector3(0.3, 0.1, 0.03), glass, Vector3(0.38, 1.64, -0.83))
	Build.sphere(parent, 0.045, Mats.emissive(Color(0.4, 0.95, 1.0), 0.8), Vector3(0.3, 1.65, -0.85), Vector3.ONE, 6)
	Build.label3d(parent, "R-2", Vector3(0.61, 0.66, 0.1), 40, Color(0.15, 0.15, 0.15), 0.007).rotation_degrees = Vector3(0, 90, 0)


## Painted bay beside the ramp where the rover waits while E-1 is inside.
func _build_park(n: Node3D) -> void:
	var c := Habitat.ROVER_PARK
	var paint := Mats.solid(Color(0.95, 0.8, 0.35), 0.8)
	for s2 in [-1.0, 1.0]:
		_line_on_ground(n, [c + Vector2(1.05 * s2, -1.4), c + Vector2(1.05 * s2, 1.4)], 0.05, paint, 0.03)
	_line_on_ground(n, [c + Vector2(-1.05, -1.4), c + Vector2(1.05, -1.4)], 0.05, paint, 0.03)
	var lbl := Build.label3d(n, "R-2", Chapter3.ground(c + Vector2(0, 0.9), 0.06), 60, Color(0.95, 0.8, 0.35, 0.8), 0.01)
	lbl.rotation_degrees = Vector3(-90, 0, 0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	# A small call post beside the bay: park R-2 here or call it out again.
	var post := Chapter3.ground(c + Vector2(1.7, 1.2))
	Build.cyl(n, 0.05, 0.06, 1.0, _steel, post + Vector3(0, 0.5, 0), Vector3.ZERO, 8)
	Build.box(n, Vector3(0.28, 0.2, 0.12), _dark, post + Vector3(0, 1.05, 0))
	Build.sphere(n, 0.05, Mats.emissive(Color(0.95, 0.8, 0.35), 1.5), post + Vector3(0, 1.2, 0), Vector3.ONE, 8)
	Interactable.make(n, "rover_bay", "R-2 bay", post, 2.2, "R-2's bay beside the ramp. The call post parks the rover here, or calls it out to follow you.")


## A two-link arm on a turret at the front-left corner; folded flat when idle.
func _build_arm(body: Material, dark: Material) -> void:
	Build.cyl(_rover, 0.16, 0.18, 0.12, dark, ARM_SHOULDER + Vector3(0, -0.1, 0), Vector3.ZERO, 12)
	_arm_base = Node3D.new()
	_arm_base.position = ARM_SHOULDER
	_rover.add_child(_arm_base)
	Build.box(_arm_base, Vector3(0.2, 0.16, 0.2), _orange, Vector3.ZERO)
	_arm_upper = Node3D.new()
	_arm_base.add_child(_arm_upper)
	Build.box(_arm_upper, Vector3(0.1, 0.1, ARM_L1), body, Vector3(0, 0, -ARM_L1 * 0.5))
	Build.cyl(_arm_upper, 0.07, 0.07, 0.16, dark, Vector3.ZERO, Vector3(0, 0, 90), 10)
	_arm_elbow = Node3D.new()
	_arm_elbow.position = Vector3(0, 0, -ARM_L1)
	_arm_upper.add_child(_arm_elbow)
	Build.cyl(_arm_elbow, 0.06, 0.06, 0.15, _orange, Vector3.ZERO, Vector3(0, 0, 90), 10)
	Build.box(_arm_elbow, Vector3(0.08, 0.08, ARM_L2), _steel, Vector3(0, 0, -ARM_L2 * 0.5))
	_arm_grip = Node3D.new()
	_arm_grip.position = Vector3(0, 0, -ARM_L2)
	_arm_elbow.add_child(_arm_grip)
	Build.box(_arm_grip, Vector3(0.2, 0.08, 0.08), dark, Vector3.ZERO)
	for s2 in [-1.0, 1.0]:
		var fz := Node3D.new()
		fz.position = Vector3(0.09 * s2, 0, 0)
		_arm_grip.add_child(fz)
		Build.box(fz, Vector3(0.03, 0.05, 0.2), _steel, Vector3(0, 0, -0.1))
		_fingers.append(fz)
	_arm_now = ARM_STOW
	_arm_from = ARM_STOW
	_arm_pose(ARM_STOW)


## Two-link IK: point the gripper at a rover-local target, elbow up, gripper down.
func _arm_pose(target: Vector3) -> void:
	var d := target - ARM_SHOULDER
	_arm_base.rotation.y = atan2(-d.x, -d.z)
	var f := Vector2(d.x, d.z).length()
	var h := d.y
	var dist := clampf(Vector2(f, h).length(), 0.15, ARM_L1 + ARM_L2 - 0.02)
	var c2 := clampf((dist * dist - ARM_L1 * ARM_L1 - ARM_L2 * ARM_L2) / (2.0 * ARM_L1 * ARM_L2), -1.0, 1.0)
	var t2 := acos(c2)
	var phi := atan2(h, f)
	_arm_upper.rotation.x = phi + atan2(ARM_L2 * sin(t2), ARM_L1 + ARM_L2 * cos(t2))
	_arm_elbow.rotation.x = -t2
	_arm_grip.rotation.x = -(_arm_upper.rotation.x + _arm_elbow.rotation.x) - PI * 0.5


func _set_fingers(open: bool) -> void:
	for i in _fingers.size():
		_fingers[i].position.x = (0.15 if open else 0.09) * (-1.0 if i == 0 else 1.0)


## Rover errand: drive beside `at` (world), then run arm `moves`:
## each is [rover-local target or Callable returning one, seconds, event].
func _start_job(at: Vector3, moves: Array) -> void:
	if _rover == null:
		return
	_job = {"at": Vector2(at.x, at.z), "moves": moves, "i": -1, "t": 0.0, "drive": true}


func _world_to_rover(p: Vector3) -> Vector3:
	return _rover.global_transform.affine_inverse() * p


func _run_job(delta: float) -> bool:
	if _job.is_empty():
		return false
	var cur := Vector2(_rover.position.x, _rover.position.z)
	if bool(_job["drive"]):
		# Stop so the target sits ~1.3 m off the arm's side of the nose.
		var at: Vector2 = _job["at"]
		var to := at - cur
		var dist := to.length()
		var want := atan2(-to.x, -to.y) - 0.55
		_rover.rotation.y = lerp_angle(_rover.rotation.y, want, clampf(delta * 4.0, 0.0, 1.0))
		_job["dt"] = float(_job.get("dt", 0.0)) + delta
		# (A small margin: stepping exactly to 1.9 m can leave it a hair short for ever.)
		if dist > 1.95:
			var stepv := to.normalized() * minf(2.5 * delta, dist - 1.9)
			_rover.position = Chapter3.ground(cur + stepv)
			for w in _rover_wheels:
				w.rotation.x -= 2.5 * delta / 0.28
		elif absf(angle_difference(_rover.rotation.y, want)) < 0.05:
			_job["drive"] = false
		if float(_job["dt"]) > 12.0:
			_job["drive"] = false  # never let the approach hold R-2 for good
		_set_rv(Vector2(_rover.position.x, _rover.position.z), _rover.rotation.y)
		return true
	var moves: Array = _job["moves"]
	var i := int(_job["i"])
	if i >= 0:
		var mv: Array = moves[i]
		_job["t"] = float(_job["t"]) + delta
		var k := clampf(float(_job["t"]) / float(mv[1]), 0.0, 1.0)
		var tgt: Vector3 = (mv[0] as Callable).call() if mv[0] is Callable else mv[0]
		_arm_now = _arm_from.lerp(tgt, k * k * (3.0 - 2.0 * k))
		_arm_pose(_arm_now)
		if k < 1.0:
			return true
		_arm_event(str(mv[2]))
	i += 1
	if i >= moves.size():
		_job = {}
		_sync(true)
		return false
	_job["i"] = i
	_job["t"] = 0.0
	_arm_from = _arm_now
	return true


func _arm_event(e: String) -> void:
	match e:
		"open":
			_set_fingers(true)
		"grip_pad":
			_set_fingers(false)
			if _standin != null:
				_standin.queue_free()
				_standin = null
			_carry = Node3D.new()
			add_child(_carry)
			_pot(_carry, _carry_pot)
			Audio.play("clunk", -10.0, 1.5)
		"grip_part":
			_set_fingers(false)
			if _standin != null:
				_standin.queue_free()
				_standin = null
			_carry = Node3D.new()
			add_child(_carry)
			_carry.scale = Vector3.ONE * 0.6
			_part_model(_carry, _carry_kind, false)
			Audio.play("clunk", -10.0, 1.1)
		"drop_part":
			_set_fingers(true)
			if _carry != null:
				_carry.queue_free()
				_carry = null
			_rover_parts_n = -1
			Audio.play("clunk", -8.0, 0.9)
		"grip_bed":
			_set_fingers(false)
			_rover_cargo.visible = false
			_carry = Node3D.new()
			add_child(_carry)
			_pot(_carry, _carry_pot)
		"drop_bed":
			_set_fingers(true)
			if _carry != null:
				_carry.queue_free()
				_carry = null
			if _carry_pot != _rover_cargo_kind:
				for c in _rover_cargo.get_children():
					c.queue_free()
				_pot(_rover_cargo, _carry_pot)
				_rover_cargo_kind = _carry_pot
			_rover_cargo.visible = true
			Audio.play("clunk", -8.0, 1.2)
		"drop_ground":
			_set_fingers(true)
			if _carry != null:
				var c := _carry
				_carry = null
				var tw := c.create_tween()
				tw.tween_property(c, "scale", Vector3.ONE * 0.05, 0.6).set_delay(0.3)
				tw.tween_callback(c.queue_free)
				_burst(c.global_position, Color(0.5, 0.4, 0.3, 0.9), 24, 1.4, 0.1)
		"stow":
			_set_fingers(false)


var _pipes: Array = []
var _pipes_at := -100.0


## How far R-2 is lifted by the main pipe under it (x), from its distance to the nearest
## laid segment: full height over the pipe, none a wheel's width away.
func _pipe_bump(q: Vector2) -> Vector2:
	if _t - _pipes_at > 2.0:
		_pipes = Works.pipe_segments()
		_pipes_at = _t
	var best := 99.0
	for sg: Array in _pipes:
		var a: Vector2 = sg[0]
		var b: Vector2 = sg[1]
		var ab := b - a
		var u := clampf((q - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		best = minf(best, q.distance_to(a + ab * u))
	if best >= 1.0:
		return Vector2.ZERO
	return Vector2(0.34 * cos(best / 1.0 * PI * 0.5), best)


## R-2 driving itself to the garage before a storm and back to its bay after it.
## The model follows the logic position; through the door it plays a short drive.
func _storm_drill(delta: float) -> bool:
	var st := Weather.rover_storm()
	if st != _rv_storm_was:
		if _rv_storm_was != "?" and not Settings.reduced_motion:
			if st == "in":
				_rv_gar_t = 0.0
				_rv_gar_dir = 1
			elif st == "out" and _rv_storm_was == "in":
				_rv_gar_t = 0.0
				_rv_gar_dir = -1
		_rv_storm_was = st
	if _rv_gar_t < 1.0:
		_rv_gar_t = minf(_rv_gar_t + delta / 4.0, 1.0)
		var u := _rv_gar_t if _rv_gar_dir > 0 else 1.0 - _rv_gar_t
		u = u * u * (3.0 - 2.0 * u)
		var at: Array = Ch2Props.along([WorldLayout.GARAGE_FRONT, WorldLayout.GARAGE_IN], u)
		var q: Vector2 = at[0]
		var dir: Vector2 = at[1] * float(_rv_gar_dir)
		_rover.visible = true
		_rover_it.visible = false
		var yv := Chapter3.ground(q).y if not Works.in_ship(q, -0.3) else 0.12
		_rover.position = Vector3(q.x, yv, q.y)
		_rover.rotation.y = lerp_angle(_rover.rotation.y, atan2(-dir.x, -dir.y), 1.0 - exp(-delta * 6.0))
		_rover.rotation.x = 0.0
		for w in _rover_wheels:
			w.rotation.x -= 2.0 * delta / 0.3
		return true
	if st == "in":
		_rover.visible = false
		_rover_it.visible = false
		return true
	_rover.visible = true
	_rover_it.visible = true
	if st == "":
		return false
	# Driving itself: follow the logic position.
	var want := Habitat.rover_pos()
	var cur := Vector2(_rover.position.x, _rover.position.z)
	var d := want - cur
	if d.length() > 10.0:
		cur = want
	else:
		cur += d * clampf(delta * 3.0, 0.0, 1.0)
	_rover.position = Chapter3.ground(cur)
	if d.length() > 0.2:
		_rover.rotation.y = lerp_angle(_rover.rotation.y, atan2(-d.x, -d.y), clampf(delta * 5.0, 0.0, 1.0))
	for w in _rover_wheels:
		w.rotation.x -= d.length() * 3.0 * delta / 0.3
	_rover_light.emission_energy_multiplier = 0.6 + 0.6 * sin(_t * 6.0)
	return true


## R-2 is on its way through the garage door (the exterior opens the shutter).
func garage_busy() -> bool:
	return _rv_gar_t < 1.0 or (Weather.rover_storm() == "going" and Habitat.rover_pos().distance_to(WorldLayout.GARAGE_FRONT) < 6.0)


var _rv_written := Vector2.INF  # where this node last put R-2 in the saved state


func _set_rv(q: Vector2, yaw: float) -> void:
	Habitat.set_rover_pos(q, yaw)
	_rv_written = q


func _update_rover(delta: float) -> void:
	if _rover == null:
		return
	if _carry != null:
		_carry.global_position = _arm_grip.global_position - Vector3(0, 0.5, 0)
		_carry.rotation.y = _rover.rotation.y
	if _run_job(delta):
		return
	if _storm_drill(delta):
		return
	var r := Habitat.rover()
	var cur := Vector2(_rover.position.x, _rover.position.z)
	if _rv_written != Vector2.INF and Habitat.rover_pos().distance_to(_rv_written) > 0.5:
		# Moved from outside (a jump, a test): the saved position wins.
		cur = Habitat.rover_pos()
		_rover.rotation.y = float(r.get("yaw", _rover.rotation.y))
	var speed := 0.0
	var park: Array = r.get("goto", [])
	if not park.is_empty():
		# Driving itself into its bay, then waiting there.
		var goal := Vector2(float(park[0]), float(park[1]))
		var to := goal - cur
		var dist := to.length()
		if dist > 0.15:
			speed = clampf(dist * 1.8, 1.2, 6.0)
			cur += to.normalized() * minf(speed * delta, dist)
			if dist > 1.2:
				_rover.rotation.y = lerp_angle(_rover.rotation.y, atan2(-to.x, -to.y), clampf(delta * 5.0, 0.0, 1.0))
		else:
			_rover.rotation.y = lerp_angle(_rover.rotation.y, float(park[2]), clampf(delta * 4.0, 0.0, 1.0))
			if absf(angle_difference(_rover.rotation.y, float(park[2]))) < 0.05:
				r["goto"] = []
	elif bool(r["follow"]) and player != null:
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
			if not Works.in_ship(nxt, 0.4):
				cur = nxt
			var want := atan2(-to.x, -to.y)
			_rover.rotation.y = lerp_angle(_rover.rotation.y, want, clampf(delta * 5.0, 0.0, 1.0))
	if absf(cur.x) > Terrain.BOUND - 2.0 or absf(cur.y) > Terrain.BOUND - 2.0:
		cur = cur.clamp(Vector2.ONE * -(Terrain.BOUND - 2.0), Vector2.ONE * (Terrain.BOUND - 2.0))
	var g := Terrain.height(cur.x, cur.y)
	# Climbing over the pipe: the front wheels ride up, the body pitches, then it drops down.
	var bump := _pipe_bump(cur)
	_rover.position = Vector3(cur.x, g + bump.x, cur.y)
	# Pitch with the ground along the heading.
	var fwd := Vector2(-sin(_rover.rotation.y), -cos(_rover.rotation.y))
	var pitch := atan2(Terrain.height(cur.x + fwd.x, cur.y + fwd.y) - Terrain.height(cur.x - fwd.x, cur.y - fwd.y), 2.0)
	if bump.x > 0.01:
		# Nose up while the front is over the pipe, nose down as it comes off it.
		var ahead := _pipe_bump(cur + fwd * 0.7).x - _pipe_bump(cur - fwd * 0.7).x
		pitch += atan2(ahead, 1.4)
	_rover.rotation.x = lerpf(_rover.rotation.x, pitch, clampf(delta * 8.0, 0.0, 1.0))
	for w in _rover_wheels:
		w.rotation.x -= speed * delta / 0.3
	if _rover_light != null:
		_rover_light.emission_energy_multiplier = 1.8 if bool(r["follow"]) else (0.6 + 0.6 * sin(_t * 3.0))
	_set_rv(cur, _rover.rotation.y)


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
			if kind == "unload":
				_carry_pot = _bed_pot() if _bed_pot() != "" else "veil"
			if kind == "unload" and _rover != null and not Settings.reduced_motion:
				var spot := Chapter3.ground(Vector2(pos.x, pos.z))
				var above := func() -> Vector3: return _world_to_rover(spot + Vector3(0, 1.1, 0))
				var down := func() -> Vector3: return _world_to_rover(spot + Vector3(0, 0.55, 0))
				_start_job(spot, [
					[BED + Vector3(0, 1.0, 0), 0.8, "open"],
					[BED + Vector3(0, 0.5, 0), 0.5, "grip_bed"],
					[BED + Vector3(0, 1.0, 0), 0.5, ""],
					[above, 1.0, ""],
					[down, 0.6, "drop_ground"],
					[above, 0.5, ""],
					[ARM_STOW, 0.8, "stow"],
				])
			if kind != "sample":
				var near2: Array = Habitat.nearest_patch(Vector2(pos.x, pos.z))
				_unfold[str(near2[0])] = Time.get_ticks_msec() / 1000.0
		"bleed":
			_burst(pos + Vector3(0, 0.9, 0), Color(0.95, 0.95, 0.95, 0.7), 50, 3.0, 0.14)
		"crate_load":
			_burst(pos + Vector3(0, 0.5, 0), Color(0.85, 0.8, 0.7, 0.8), 18, 1.3, 0.1)
			if _rover != null and not Settings.reduced_motion:
				var inside := pos + Vector3(0, 0.6, 0.6)
				var stand := func() -> Vector3: return _world_to_rover(inside + Vector3(0, 0.7, 0.6))
				var grab := func() -> Vector3: return _world_to_rover(inside)
				_carry_kind = "crates"
				_start_job(pos, [
					[ARM_STOW + Vector3(0, 0.5, -0.3), 0.6, "open"],
					[stand, 0.9, ""],
					[grab, 0.6, "grip_part"],
					[stand, 0.6, ""],
					[BED + Vector3(0, 1.0, 0), 1.0, ""],
					[BED + Vector3(0, 0.5, 0), 0.5, "drop_part"],
					[ARM_STOW, 0.8, "stow"],
				])
		"crate_unload":
			_burst(pos + Vector3(0, 0.4, 0), Color(0.85, 0.8, 0.7, 0.8), 22, 1.5, 0.1)
			Audio.play("clunk", -8.0, 0.9)
		"load":
			_burst(pos + Vector3(0, 0.3, 0), Color(0.8, 0.7, 0.55, 0.8), 16, 1.2, 0.1)
			if _rover != null and not Settings.reduced_motion:
				var pad := pos + Vector3(0, 0.29, 0)
				_rover_cargo.visible = false
				var stand := func() -> Vector3: return _world_to_rover(pad + Vector3(0, 1.0, 0))
				var grab := func() -> Vector3: return _world_to_rover(pad + Vector3(0, 0.5, 0))
				_start_job(pos, [
					[ARM_STOW + Vector3(0, 0.5, -0.3), 0.6, "open"],
					[stand, 0.9, ""],
					[grab, 0.6, "grip_pad"],
					[stand, 0.6, ""],
					[BED + Vector3(0, 1.0, 0), 1.0, ""],
					[BED + Vector3(0, 0.5, 0), 0.5, "drop_bed"],
					[BED + Vector3(0, 1.0, 0), 0.4, ""],
					[ARM_STOW, 0.8, "stow"],
				])
				_standin = Node3D.new()
				add_child(_standin)
				_standin.position = pad
				_carry_pot = _bed_pot() if _bed_pot() != "" else "veil"
				_pot(_standin, _carry_pot)
		"part_load":
			_burst(pos + Vector3(0, 0.3, 0), Color(0.8, 0.7, 0.55, 0.8), 20, 1.4, 0.1)
			if _rover != null and not Settings.reduced_motion:
				var k := ""
				for kk in Chapter3.PART_ORDER:
					if Chapter3.part_state(kk) == "rover" and Vector2(pos.x, pos.z).distance_to(Chapter3.PARTS[kk]["pos"]) < 1.0:
						k = kk
				var stand := func() -> Vector3: return _world_to_rover(pos + Vector3(0, 1.0, 0))
				var grab := func() -> Vector3: return _world_to_rover(pos + Vector3(0, 0.45, 0))
				_carry_kind = k
				_start_job(pos, [
					[ARM_STOW + Vector3(0, 0.5, -0.3), 0.6, "open"],
					[stand, 0.9, ""],
					[grab, 0.6, "grip_part"],
					[stand, 0.6, ""],
					[BED + Vector3(0, 1.0, 0), 1.0, ""],
					[BED + Vector3(0, 0.55, 0), 0.5, "drop_part"],
					[ARM_STOW, 0.8, "stow"],
				])
				_standin = Node3D.new()
				add_child(_standin)
				_standin.position = pos
				_part_model(_standin, k, true)
		"part_unload":
			_burst(pos + Vector3(0, 0.4, 0), Color(0.8, 0.7, 0.55, 0.8), 24, 1.6, 0.1)
		"unpack", "branch":
			_burst(pos + Vector3(0, 0.3, 0), Color(0.8, 0.7, 0.55, 0.8), 30, 2.0, 0.12)


## Chapter 4 effects that involve the rover: ore from the chute onto its bed, and off it.
func _on_fx4(kind: String, pos: Vector3) -> void:
	match kind:
		"ore_load":
			_burst(pos + Vector3(0, 0.6, 0), Color(0.3, 0.35, 0.3, 0.8), 24, 1.6, 0.1)
			Audio.play("clunk", -8.0, 0.7)
			if _rover != null and not Settings.reduced_motion:
				var stand := func() -> Vector3: return _world_to_rover(pos + Vector3(0, 1.2, 0))
				var grab := func() -> Vector3: return _world_to_rover(pos + Vector3(0, 0.6, 0))
				_carry_kind = "ore"
				_start_job(pos, [
					[ARM_STOW + Vector3(0, 0.5, -0.3), 0.6, "open"],
					[stand, 0.8, ""],
					[grab, 0.5, "grip_part"],
					[stand, 0.5, ""],
					[BED + Vector3(0, 1.0, 0), 0.9, ""],
					[BED + Vector3(0, 0.55, 0), 0.4, "drop_part"],
					[ARM_STOW, 0.7, "stow"],
				])
		"ore_unload":
			_burst(pos + Vector3(0, 0.4, 0), Color(0.3, 0.35, 0.3, 0.8), 24, 1.6, 0.1)
			Audio.play("clunk", -8.0, 0.8)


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
