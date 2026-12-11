class_name Ch5Props
extends Node3D
## Chapter 5 in the valley: the native glassgrass on the lake shore, planting pits at the
## grove sites (dug by the heavy unit, ringed with a ferrolite root guard), the spillway
## (staked site, channel cut and lined as the job runs, gate, running water) and the second
## lake in the lower hollow.

var player: Explorer
var _groups: Dictionary = {}
var _lake2: MeshInstance3D
var _lake_mat: ShaderMaterial
var _wet: MeshInstance3D
var _flow: CPUParticles3D
var _glint: CPUParticles3D
var _t := 0.0
var _steel: StandardMaterial3D
var _ferro: StandardMaterial3D
var _soil: StandardMaterial3D
var _hazard: StandardMaterial3D
var _water_strip: StandardMaterial3D
var _flow_mat: ShaderMaterial
var _lining: StandardMaterial3D
var _lake_sig := ""
var _swept_cd := 0.0
var _entry := Vector3.ZERO

## Running water in the spillway: streaks and foam moving down the channel (UV.y is metres
## along it, UV.x across), a little brighter at the edges.
const FLOW_SHADER := """
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_opaque;
uniform float speed = 1.6;
uniform float running = 1.0;
void fragment() {
	float t = TIME * speed * running;
	float across = abs(UV.x - 0.5) * 2.0;
	float s1 = sin(UV.y * 3.1 - t * 3.0 + sin(UV.x * 9.0) * 0.6);
	float s2 = sin(UV.y * 7.3 - t * 4.4 + UV.x * 4.0);
	float streak = smoothstep(0.55, 1.0, s1 * 0.6 + s2 * 0.4);
	vec3 col = mix(vec3(0.16, 0.36, 0.42), vec3(0.3, 0.55, 0.58), 0.5 + 0.5 * s1);
	col = mix(col, vec3(0.88, 0.94, 0.95), streak * 0.55 * running + smoothstep(0.75, 1.0, across) * 0.35);
	ALBEDO = col;
	ROUGHNESS = 0.08;
	SPECULAR = 0.7;
	ALPHA = 0.88;
}
"""


func _ready() -> void:
	name = "Ch5Props"
	_steel = Mats.solid(Color(0.58, 0.58, 0.6), 0.4, 0.6)
	_ferro = Mats.solid(Color(0.16, 0.19, 0.17), 0.35, 0.8)
	_soil = Mats.solid(Color(0.26, 0.19, 0.14), 0.95)
	_hazard = Mats.solid(Color(0.9, 0.7, 0.15), 0.7)
	_water_strip = Mats.solid(Color(0.22, 0.42, 0.52), 0.08, 0.2)
	_lake_mat = ShaderMaterial.new()
	var sh := Shader.new()
	# Same water as the first lake, but the radial shading comes from the mesh's UV (the
	# shore is not round), so deep, shallow and the shore band follow the real outline.
	sh.code = Ch2Props.WATER_SHADER.replace("rr = length(VERTEX.xz);", "rr = UV.x;")
	_lake_mat.shader = sh
	_lake_mat.set_shader_parameter("calm", 1.0 if not Settings.reduced_motion else 0.25)
	_lake2 = MeshInstance3D.new()
	_lake2.material_override = _lake_mat
	_lake2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lake2.visible = false
	add_child(_lake2)
	_flow_mat = ShaderMaterial.new()
	var fs := Shader.new()
	fs.code = FLOW_SHADER
	_flow_mat.shader = fs
	_lining = StandardMaterial3D.new()
	_lining.vertex_color_use_as_albedo = true
	_lining.roughness = 0.75
	_lining.metallic = 0.2
	# Spray where the spillway water runs into the lower lake.
	_flow = CPUParticles3D.new()
	_flow.amount = 36 if not Settings.reduced_motion else 12
	_flow.lifetime = 0.9
	_flow.direction = Vector3(0, 1, 0)
	_flow.spread = 55.0
	_flow.initial_velocity_min = 0.8
	_flow.initial_velocity_max = 1.8
	_flow.gravity = Vector3(0, -5.0, 0)
	_flow.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_flow.emission_sphere_radius = 0.35
	_flow.scale_amount_min = 0.04
	_flow.scale_amount_max = 0.09
	var drop := SphereMesh.new()
	drop.radius = 0.5
	drop.height = 1.0
	_flow.mesh = drop
	_flow.material_override = Mats.particle(Color(0.85, 0.95, 1.0, 0.85))
	_flow.emitting = false
	add_child(_flow)
	Chapter5.fx.connect(_on_fx)
	_sync(true)


func setup(p: Explorer) -> void:
	player = p


func _process(delta: float) -> void:
	_t += delta
	if not GameState.active:
		return
	_sync(false)
	_update_lake2()
	_current(delta)


## Driving into the running spillway: the current shoves E-1 downstream and out to the bank,
## with no control for a moment.
func _current(delta: float) -> void:
	_swept_cd = maxf(_swept_cd - delta, 0.0)
	if player == null or not is_instance_valid(player) or player.indoor or player.is_climbing() or _swept_cd > 0.0:
		return
	var p := Vector2(player.global_position.x, player.global_position.z)
	var cur := Chapter5.current_at(p)
	if not bool(cur[1]):
		return
	var push: Vector2 = cur[0]
	player.knock(Vector3(push.x, 0.0, push.y), 0.75)
	_swept_cd = 0.8
	Audio.play("splash" if Audio.has_sound("splash") else "beep", -4.0, 0.8)
	fx_splash(Vector3(player.global_position.x, player.global_position.y + 0.3, player.global_position.z))
	if not GameState.has_flag(Chapter5.SWEPT):
		GameState.set_flag(Chapter5.SWEPT)
		var tip := "Spillway current: E-1 is pushed downstream. Cross on a bridge: [E] at the bridge stakes (plate ×%d)." % int(Chapter5.BRIDGE_COST["plate"])
		if GameState.has_flag(Chapter5.BRIDGE):
			tip = "Spillway current: E-1 is pushed downstream. Use the bridge."
		Mission.toast.emit(tip, "warn")


func fx_splash(at: Vector3) -> void:
	var sp := Build.dust_particles(14, Vector3(0.4, 0.1, 0.4), Color(0.85, 0.95, 1.0, 0.85), 1.4, 0.06)
	sp.one_shot = true
	sp.position = at
	add_child(sp)
	sp.emitting = true
	get_tree().create_timer(2.0).timeout.connect(sp.queue_free)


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
	if not GameState.has_flag(Chapter5.BRIEF):
		return
	var n := _group("glass", _fl(Chapter5.GLASS_FOUND), force)
	if n != null:
		_build_glass(n)
	var psig := str(Chapter5.pits())
	for p in Chapter5.GROVES:
		var j := Chapter5.pit_job(p)
		if not j.is_empty() and str(j["state"]) == "working":
			psig += "|%s%.1f" % [p, Works.job_progress(j)]
	n = _group("pits", psig, force)
	if n != null:
		_build_pits(n)
	var cj := Works.find_job("cut_channel")
	var csig := _fl(Chapter5.CHANNEL_TALK) + _fl(Chapter5.CHANNEL)
	if not cj.is_empty() and str(cj["state"]) == "working":
		csig += "%.2f" % snappedf(Works.job_progress(cj), 0.05)
	if GameState.has_flag(Chapter5.CHANNEL):
		var lv := Chapter5.lake2_level()
		csig += "|%s" % ("-" if lv == -INF else "%.1f" % snappedf(lv, 0.2))
		var l1 := Works.lake_level()
		csig += "|%s" % ("-" if l1 == -INF else "%.1f" % snappedf(l1, 0.2))
	n = _group("channel", csig, force)
	if n != null and GameState.has_flag(Chapter5.CHANNEL_TALK):
		_build_channel(n, cj)
	var bj := Works.find_job("build_bridge")
	var bsig := _fl(Chapter5.CHANNEL) + _fl(Chapter5.BRIDGE)
	if not bj.is_empty() and str(bj["state"]) == "working":
		bsig += "%.1f" % snappedf(Works.job_progress(bj), 0.1)
	n = _group("bridge", bsig, force)
	if n != null and GameState.has_flag(Chapter5.CHANNEL):
		_build_bridge(n, bj)


# ------------------------------------------------------------- glassgrass

## The native tuft at the waterline: clear blades, a faint glint drifting off them.
func _build_glass(n: Node3D) -> void:
	var c := Chapter5.GLASS_SPOT
	var rng := RandomNumberGenerator.new()
	rng.seed = 5521
	for i in 9:
		var a := rng.randf() * TAU
		var d := 0.0 if i == 0 else rng.randf_range(0.5, 1.6)
		var q := c + Vector2(cos(a), sin(a)) * d
		var node := Node3D.new()
		node.position = Chapter5.ground(q, -0.02)
		node.rotation.y = rng.randf() * TAU
		node.scale = Vector3.ONE * rng.randf_range(0.8, 1.2)
		n.add_child(node)
		PlantModels.build("glassgrass", node, "thriving", Habitat.is_night(), rng)
	if not GameState.has_flag(Chapter5.GLASS_FOUND):
		_glint = Build.dust_particles(18, Vector3(1.2, 0.3, 1.2), Color(0.7, 1.0, 1.0, 0.8), 0.25, 0.05)
		_glint.position = Chapter5.ground(c, 0.4)
		n.add_child(_glint)
	Interactable.make(n, "glass_spot", "Shimmering grass", Chapter5.ground(c), 2.4,
		"Thin clear blades at the waterline, ringing faintly in the wind.")


# ------------------------------------------------------------------ pits

## A pit: a dark ring of turned soil inside a ferrolite root-guard ring. While the heavy unit
## digs, a spoil heap grows beside it and the guard goes in last.
func _build_pits(n: Node3D) -> void:
	for p in Chapter5.GROVES:
		var c := Habitat.patch_pos(p)
		var done := Chapter5.has_pit(p)
		var j := Chapter5.pit_job(p)
		var prog := 1.0 if done else (Works.job_progress(j) if not j.is_empty() and str(j["state"]) == "working" else -1.0)
		if prog < 0.0:
			# Site marker: four little pegs with hazard tape round the pit-to-be.
			for k in 4:
				var a := TAU * k / 4.0 + 0.785
				Build.cyl(n, 0.03, 0.03, 0.6, _hazard, Chapter5.ground(c + Vector2(cos(a), sin(a)) * 1.1, 0.3), Vector3.ZERO, 5)
			continue
		var g := Chapter5.ground(c, 0.03)
		Build.cyl(n, 0.95 * minf(prog * 1.6, 1.0), 0.95 * minf(prog * 1.6, 1.0), 0.04, _soil, g, Vector3.ZERO, 20)
		if prog >= 0.5:
			var ring := Build.torus(n, 0.98, 1.1, _ferro, g + Vector3(0, 0.03, 0), Vector3.ZERO, Vector3(1, 0.6, 1))
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not done:
			var heap := clampf(prog * 1.4, 0.2, 1.0)
			Build.sphere(n, 0.7, _soil, Chapter5.ground(c + Vector2(1.9, 0.6), -0.1), Vector3(1.2, 0.5 * heap, 1.0), 10)


# --------------------------------------------------------------- spillway

func _channel_points() -> Array[Vector2]:
	return Chapter5.channel_points()


## Catmull-Rom through the points, every ~0.5 m: [positions, distance along].
static func _smooth(pts: Array[Vector2]) -> Array:
	var out: Array[Vector2] = []
	for i in range(pts.size() - 1):
		var p0 := pts[maxi(i - 1, 0)]
		var p1 := pts[i]
		var p2 := pts[i + 1]
		var p3 := pts[mini(i + 2, pts.size() - 1)]
		var steps := maxi(int(p1.distance_to(p2) / 0.5), 1)
		for k in steps:
			var t := float(k) / steps
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	out.append(pts[pts.size() - 1])
	var dist: Array[float] = [0.0]
	for i in range(1, out.size()):
		dist.append(dist[i - 1] + out[i - 1].distance_to(out[i]))
	return [out, dist]


## Bed height of the water course: never climbs downstream of the gate (over a rise the
## channel runs on a low embankment), and level from the intake under the first lake to the gate.
static func _bed_heights(sm: Array[Vector2]) -> Array[float]:
	var out: Array[float] = []
	out.resize(sm.size())
	var crest := -INF
	for i in range(sm.size() - 1, -1, -1):
		crest = maxf(crest, Terrain.height(sm[i].x, sm[i].y) - 0.06)
		out[i] = crest
	return out


## The spillway: a lined trench raised a little on its own earth berms, so it reads as one
## built channel from under the first lake's surface, through the gate, down to the lower
## lake. While being cut, only the dug (and then lined) stretch shows.
func _build_channel(n: Node3D, job: Dictionary) -> void:
	var cut_pts := _channel_points()
	var built := GameState.has_flag(Chapter5.CHANNEL)
	var prog := 1.0 if built else (Works.job_progress(job) if not job.is_empty() and str(job["state"]) == "working" else 0.0)
	if prog <= 0.0:
		for i in cut_pts.size():
			if i % 2 == 0:
				Build.cyl(n, 0.03, 0.03, 0.7, _hazard, Chapter5.ground(cut_pts[i] + Vector2(1.3, 0), 0.35), Vector3.ZERO, 5)
				Build.cyl(n, 0.03, 0.03, 0.7, _hazard, Chapter5.ground(cut_pts[i] + Vector2(-1.3, 0), 0.35), Vector3.ZERO, 5)
	var cut := clampf(prog / 0.55, 0.0, 1.0)
	var lined := clampf((prog - 0.5) / 0.35, 0.0, 1.0)
	var all := Chapter5.flume_points() if prog >= 0.85 else cut_pts
	var sm_d := _smooth(all)
	var sm: Array[Vector2] = sm_d[0]
	var dist: Array[float] = sm_d[1]
	var beds := _bed_heights(sm)
	# Where the cut line starts and ends along the full course (for the dug/lined share).
	var c0 := 0.0
	var c1 := dist[dist.size() - 1]
	if prog >= 0.85:
		var g0 := (sm as Array).map(func(q: Vector2) -> float: return q.distance_to(Chapter5.GATE))
		c0 = dist[g0.find(g0.min())]
		var g1 := (sm as Array).map(func(q: Vector2) -> float: return q.distance_to(Chapter5.CHANNEL_END))
		c1 = dist[g1.find(g1.min())]
	var soil := Color(0.42, 0.3, 0.22)
	var fresh := Color(0.33, 0.23, 0.17)
	var plate := Color(0.2, 0.23, 0.22)
	var plate_hi := Color(0.32, 0.35, 0.33)
	# Cross-section, left to right: [offset across, height over the bed, colour key];
	# "g" = sits on the ground where it is.
	var prof := [[-1.5, "g", "s"], [-0.9, 0.42, "s"], [-0.66, 0.44, "w"], [-0.56, 0.04, "p"],
		[0.56, 0.04, "p"], [0.66, 0.44, "w"], [0.9, 0.42, "s"], [1.5, "g", "s"]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := []
	var last_i := -1
	# The mouth: the lining starts where the first lake's shore is, not out in the water,
	# and flares open over its first few metres so the lake narrows into the channel.
	var i0 := 0
	var lv1 := Works.lake_level()
	if prog >= 0.85 and lv1 != -INF:
		var shore := _lake1_radius(lv1)
		var bs := WorldLayout.basin_site()
		while i0 < sm.size() / 3 and sm[i0].distance_to(bs) < shore - 0.4:
			i0 += 1
		i0 = maxi(i0 - 1, 0)
	for i in sm.size():
		if i < i0:
			continue
		var flare := 1.0 + 0.9 * (1.0 - smoothstep(0.0, 2.8, dist[i] - dist[i0])) if prog >= 0.85 else 1.0
		var u := 1.0 if prog >= 0.85 and (dist[i] < c0 or dist[i] > c1) else (dist[i] - c0) / maxf(c1 - c0, 0.01)
		if prog < 0.85 and u > cut + 0.001:
			break
		last_i = i
		var tg := (sm[mini(i + 1, sm.size() - 1)] - sm[maxi(i - 1, 0)]).normalized()
		var nrm := Vector2(-tg.y, tg.x)
		var is_lined := prog >= 0.85 or u <= lined
		var row := []
		for pr: Array in prof:
			var q := sm[i] + nrm * float(pr[0]) * flare
			var y: float = (Terrain.height(q.x, q.y) - 0.03) if str(pr[1]) == "g" else beds[i] + float(pr[1])
			if i == i0 and str(pr[2]) != "p":
				y = minf(y, Terrain.height(q.x, q.y) - 0.03)
			var col := soil
			match str(pr[2]):
				"w":
					col = plate_hi if is_lined else fresh.darkened(0.1)
				"p":
					col = plate if is_lined else fresh
			row.append([Vector3(q.x, y, q.y), col])
		rows.append(row)
	for i in range(rows.size() - 1):
		for k in range(prof.size() - 1):
			var a0: Array = rows[i][k]
			var a1: Array = rows[i][k + 1]
			var b0: Array = rows[i + 1][k]
			var b1: Array = rows[i + 1][k + 1]
			for v: Array in [a0, b0, b1, a0, b1, a1]:
				st.set_color(v[1])
				st.add_vertex(v[0])
	if rows.size() > 1:
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = _lining
		n.add_child(mi)
	# Seams between plates: thin dark ribs across the bed every couple of metres.
	if last_i > 0:
		var next := 2.0
		for i in range(last_i + 1):
			if dist[i] < next or i < i0 + 2:
				continue
			next += 2.0
			var u2 := 1.0 if prog >= 0.85 else (dist[i] - c0) / maxf(c1 - c0, 0.01)
			if u2 > lined:
				continue
			var tg2 := (sm[mini(i + 1, sm.size() - 1)] - sm[maxi(i - 1, 0)]).normalized()
			var rib := Build.box(n, Vector3(1.12, 0.03, 0.06), _ferro, Vector3(sm[i].x, beds[i] + 0.06, sm[i].y), Vector3(0, rad_to_deg(atan2(tg2.x, tg2.y)), 0))
			rib.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if built:
		_build_water(n, sm, dist, beds, i0)
	if prog >= 0.85:
		# The gate at the first lake's shore: two posts, a lintel, the raised leaf and a wheel.
		var gi := 0
		var gd := INF
		for i in sm.size():
			if sm[i].distance_to(Chapter5.GATE) < gd:
				gd = sm[i].distance_to(Chapter5.GATE)
				gi = i
		var tg3 := (sm[mini(gi + 1, sm.size() - 1)] - sm[maxi(gi - 1, 0)]).normalized()
		var gate := Node3D.new()
		gate.position = Vector3(sm[gi].x, beds[gi], sm[gi].y)
		gate.rotation.y = atan2(tg3.x, tg3.y)
		n.add_child(gate)
		for s2 in [-1.0, 1.0]:
			Build.box(gate, Vector3(0.18, 1.7, 0.22), _steel, Vector3(0.78 * s2, 0.85, 0))
		Build.box(gate, Vector3(1.8, 0.16, 0.26), _steel, Vector3(0, 1.72, 0))
		Build.box(gate, Vector3(1.2, 0.55, 0.07), _ferro, Vector3(0, 1.35 if built else 0.32, 0))
		var wheel := Build.torus(gate, 0.2, 0.26, Mats.solid(Color(0.85, 0.25, 0.15), 0.6), Vector3(0, 2.0, 0), Vector3(90, 0, 0))
		wheel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var label := "SPILLWAY" if built else "SPILLWAY (SITE)"
	var lab := Build.label3d(n, label, Chapter5.ground(cut_pts[0] + Vector2(-1.8, 0.0), 2.4), 36, Color(0.75, 0.9, 1.0), 0.008, true)
	lab.outline_size = 8
	Interactable.make(n, "spillway", "Spillway", Chapter5.ground(cut_pts[0] + Vector2(-1.4, 0.4)), 2.6,
		"The spillway from the first lake down to the lower hollow.")


## How far the first lake's surface reaches from the basin's centre at level lv (the basin
## floor rises 2.4 m over 17 m, smoothstep; the same shape the lake's disc is sized by).
static func _lake1_radius(lv: float) -> float:
	var b := WorldLayout.basin_site()
	var target := clampf((lv - Terrain.height(b.x, b.y)) / 2.4, 0.0, 1.0)
	var lo := 0.0
	var hi := 17.0
	for i in 20:
		var mid := (lo + hi) * 0.5
		if smoothstep(0.0, 17.0, mid) < target:
			lo = mid
		else:
			hi = mid
	return lo


## The running water: a ribbon a little below the lining's rim, from under the first lake
## to where it meets the second lake's surface (or the hollow's floor while it is empty).
func _build_water(n: Node3D, sm: Array[Vector2], dist: Array[float], beds: Array[float], i0 := 0) -> void:
	var lv := Chapter5.lake2_level()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := []
	var end_i := sm.size() - 1
	var lv1 := Works.lake_level()
	for i in sm.size():
		if i < i0:
			continue
		var y := beds[i] + 0.26
		var flare := 1.0 + 0.9 * (1.0 - smoothstep(0.0, 2.8, dist[i] - dist[i0]))
		if i == i0 and lv1 != -INF:
			y = minf(y, lv1 - 0.08)  # starts under the first lake's surface
		if lv != -INF and i > i0 + 4 and y < lv - 0.05:
			end_i = i
			break
		var tg := (sm[mini(i + 1, sm.size() - 1)] - sm[maxi(i - 1, 0)]).normalized()
		var nrm := Vector2(-tg.y, tg.x)
		var l := sm[i] - nrm * 0.56 * flare
		var r := sm[i] + nrm * 0.56 * flare
		rows.append([Vector3(l.x, y, l.y), Vector3(r.x, y, r.y), dist[i]])
	for i in range(rows.size() - 1):
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		var quad := [[a[0], 0.0, a[2]], [b[0], 0.0, b[2]], [b[1], 1.0, b[2]], [a[1], 1.0, a[2]]]
		for k: int in [0, 1, 2, 0, 2, 3]:
			st.set_uv(Vector2(float(quad[k][1]), float(quad[k][2])))
			st.set_normal(Vector3.UP)
			st.add_vertex(quad[k][0])
	if rows.size() > 1:
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = _flow_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(mi)
	_entry = Vector3(sm[end_i].x, beds[end_i] + 0.3 if lv == -INF else maxf(lv, beds[end_i] + 0.2), sm[end_i].y)


## The spillway bridge: two abutments, a ferrolite deck the heavy unit fits on, ramps down
## to the ground both sides and rails. Before it is ordered: survey stakes and the [E] spot.
func _build_bridge(n: Node3D, job: Dictionary) -> void:
	var built := GameState.has_flag(Chapter5.BRIDGE)
	var prog := 1.0 if built else (Works.job_progress(job) if not job.is_empty() and str(job["state"]) == "working" else 0.0)
	var at := Chapter5.bridge_at()
	var c: Vector2 = at[0]
	var dir: Vector2 = at[1]
	var across := Vector2(-dir.y, dir.x)
	var deck_y := Chapter5.bridge_deck_y()
	var hw := Chapter5.BRIDGE_HALF_W
	var span := Chapter5.BRIDGE_DECK
	var hl := Chapter5.BRIDGE_HALF_L
	var f := Node3D.new()
	f.position = Vector3(c.x, deck_y, c.y)
	f.rotation.y = atan2(across.x, across.y)  # local +z runs across the channel
	n.add_child(f)
	var lab_pos := Vector3(c.x, Chapter5.bridge_deck_y() + 1.5, c.y)
	if prog <= 0.0:
		for sz: float in [-1.0, 1.0]:
			for sx: float in [-1.0, 1.0]:
				var q := c + across * sz * (span + 0.4) + dir * sx * hw
				Build.cyl(n, 0.03, 0.03, 0.8, _hazard, Chapter5.ground(q, 0.4), Vector3.ZERO, 5)
		var tape := Build.box(f, Vector3(0.04, 0.04, 2.0 * hl), _hazard, Vector3(0, -0.2, 0))
		tape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		Interactable.make(n, "bridge_site", "Bridge site", Chapter5.ground(c + across * (hl - 0.6)), 2.4,
			"Where a bridge over the spillway would go.")
		var l0 := Build.label3d(n, "BRIDGE (SITE)", lab_pos, 30, Color(1.0, 0.85, 0.5), 0.008, true)
		l0.outline_size = 8
		return
	var plate := Mats.solid(Color(0.52, 0.5, 0.47), 0.6, 0.5)
	# Abutments: the deck's two feet, one on each bank.
	var ab := clampf(prog / 0.4, 0.0, 1.0)
	for sz: float in [-1.0, 1.0]:
		var foot := c + across * sz * (span + 0.15)
		var gh := Terrain.height(foot.x, foot.y) - deck_y - 0.2
		var hgt := (-0.16 - gh) * ab
		if hgt > 0.02:
			Build.box(f, Vector3(2.0 * hw + 0.2, hgt, 0.6), _ferro, Vector3(0, gh + hgt * 0.5, sz * (span + 0.15)))
	if prog >= 0.4:
		var deck := clampf((prog - 0.4) / 0.4, 0.0, 1.0)
		var dl := 2.0 * span * deck
		Build.box(f, Vector3(2.0 * hw, 0.16, dl), plate, Vector3(0, -0.08, -span + dl * 0.5))
		var k := -span + 0.55
		while k < -span + dl - 0.1:
			var seam := Build.box(f, Vector3(2.0 * hw - 0.1, 0.02, 0.04), _ferro, Vector3(0, 0.005, k))
			seam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			k += 0.55
		if deck >= 1.0:
			Build.static_box(f, Vector3(2.0 * hw, 0.3, 2.0 * span), Vector3(0, -0.15, 0))
			for sz: float in [-1.0, 1.0]:
				var end := c + across * sz * hl
				var drop := deck_y - Terrain.height(end.x, end.y)
				var run := hl - span
				var ang := atan2(drop, run)
				var len := sqrt(drop * drop + run * run)
				var mid := Vector3(0, -drop * 0.5 - 0.08, sz * (span + run * 0.5))
				var rot := Vector3(rad_to_deg(ang) * sz, 0, 0)
				Build.box(f, Vector3(2.0 * hw, 0.16, len + 0.05), plate, mid, rot)
				var toe := Build.box(f, Vector3(2.0 * hw, 0.02, 0.25), _hazard, Vector3(0, -drop + 0.02, sz * (hl - 0.2)))
				toe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				Build.static_box(f, Vector3(2.0 * hw, 0.3, len + 0.05), mid + Vector3(0, -0.07, 0), rot)
	if prog >= 0.8:
		var rails := clampf((prog - 0.8) / 0.2, 0.0, 1.0)
		var red := Mats.solid(Color(0.8, 0.3, 0.15), 0.5, 0.4)
		for sx: float in [-1.0, 1.0]:
			var x := sx * (hw - 0.08)
			var z := -span
			while z <= span + 0.01:
				Build.box(f, Vector3(0.07, 0.75 * rails, 0.07), _steel, Vector3(x, 0.375 * rails, z))
				z += span / 2.0
			if rails >= 1.0:
				Build.box(f, Vector3(0.08, 0.06, 2.0 * span + 0.1), red, Vector3(x, 0.76, 0))
				Build.box(f, Vector3(0.05, 0.04, 2.0 * span), _steel, Vector3(x, 0.4, 0))
	if built:
		Interactable.make(n, "bridge_site", "Spillway bridge", Chapter5.ground(c + across * (hl - 0.4)), 2.2,
			"Ferrolite bridge over the spillway.")
	var l1 := Build.label3d(n, "BRIDGE" if built else "BRIDGE (BUILDING)", lab_pos, 30, Color(0.85, 0.92, 1.0), 0.008, true)
	l1.outline_size = 8


# ------------------------------------------------------------ second lake

func _update_lake2() -> void:
	var lv := Chapter5.lake2_level()
	var on := lv != -INF
	var flowing := GameState.has_flag(Chapter5.CHANNEL) and float(Chapter5.c().get("flow", 0.0)) > 0.05
	_flow.emitting = flowing and not Settings.reduced_motion
	_flow.position = _entry
	_flow_mat.set_shader_parameter("running", 1.0 if flowing else 0.15)
	var sig := "%.2f" % snappedf(lv, 0.05) if on else "-"
	if sig == _lake_sig:
		return
	_lake_sig = sig
	_lake2.visible = on
	if _wet != null:
		_wet.queue_free()
		_wet = null
	if not on:
		return
	# The shore, angle by angle: where the water surface meets the hollow's bank.
	var segs := 96
	var shore: Array[float] = []
	for si in segs:
		var dir := Vector2.RIGHT.rotated(TAU * si / segs)
		var r := 0.0
		while r < Terrain.LOWER_R * 1.4 and Terrain.lower_dist(Chapter5.LOWER + dir * r) < 1.1 and lv - Terrain.height(Chapter5.LOWER.x + dir.x * r, Chapter5.LOWER.y + dir.y * r) > 0.0:
			r += 0.2
		shore.append(r)
	_lake2.position = Vector3(Chapter5.LOWER.x, lv, Chapter5.LOWER.y)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 12
	for ri in rings:
		for si in segs:
			var s2 := (si + 1) % segs
			var quad := []
			for pr: Array in [[ri, si], [ri + 1, si], [ri + 1, s2], [ri, s2]]:
				var f := float(pr[0]) / rings
				var dir2 := Vector2.RIGHT.rotated(TAU * float(pr[1]) / segs)
				# The outer ring runs a little past the shore, under the bank, so the edge is the
				# ground's own contour instead of a polygon.
				var rr := shore[int(pr[1])] * f + (0.35 if pr[0] == rings else 0.0)
				quad.append([Vector3(dir2.x * rr, 0.0, dir2.y * rr), f])
			for k: int in [0, 1, 2, 0, 2, 3]:
				st.set_uv(Vector2(float(quad[k][1]), 0.0))
				st.set_normal(Vector3.UP)
				st.add_vertex(quad[k][0])
	_lake2.mesh = st.commit()
	_rebuild_wet(shore)


## Darker wet sand along the second lake's shore, following its real outline.
func _rebuild_wet(shore: Array[float]) -> void:
	var c := Chapter5.LOWER
	var segs := shore.size()
	if segs == 0:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := [[-0.8, 0.55], [0.0, 0.5], [0.7, 0.3], [1.8, 0.0]]
	for ri in rows.size() - 1:
		for si in segs:
			var s2 := (si + 1) % segs
			var quad := []
			for pr: Array in [[ri, si], [ri + 1, si], [ri + 1, s2], [ri, s2]]:
				var dir := Vector2.RIGHT.rotated(TAU * float(pr[1]) / segs)
				var rad: float = maxf(shore[int(pr[1])] + float(rows[pr[0]][0]), 0.0)
				var q := c + dir * rad
				quad.append([Vector3(q.x, Terrain.height(q.x, q.y) + 0.04, q.y), float(rows[pr[0]][1])])
			for k: int in [0, 1, 2, 0, 2, 3]:
				st.set_color(Color(0.22, 0.16, 0.12, quad[k][1]))
				st.add_vertex(quad[k][0])
	st.generate_normals()
	_wet = MeshInstance3D.new()
	_wet.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.4
	_wet.material_override = m
	_wet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_wet)


func _on_fx(kind: String, pos: Vector3) -> void:
	if kind == "stake":
		Audio.play("clunk", -10.0, 1.3)
	elif kind == "sample":
		Audio.play("beep", -12.0, 1.6)
	if Settings.reduced_motion:
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 24
	p.lifetime = 0.9
	p.explosiveness = 0.9
	p.direction = Vector3.UP
	p.spread = 60.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.2
	p.gravity = Vector3(0, -5, 0)
	p.scale_amount_min = 0.05
	p.scale_amount_max = 0.1
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	p.mesh = mesh
	p.material_override = Mats.particle(Color(0.75, 0.95, 1.0, 0.9) if kind == "sample" else Color(0.45, 0.36, 0.28, 0.9))
	p.position = pos + Vector3(0, 0.3, 0)
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.5).timeout.connect(p.queue_free)
