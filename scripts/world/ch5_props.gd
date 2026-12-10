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
var _wet_r := -1.0
var _flow: CPUParticles3D
var _glint: CPUParticles3D
var _t := 0.0
var _steel: StandardMaterial3D
var _ferro: StandardMaterial3D
var _soil: StandardMaterial3D
var _hazard: StandardMaterial3D
var _water_strip: StandardMaterial3D


func _ready() -> void:
	name = "Ch5Props"
	_steel = Mats.solid(Color(0.58, 0.58, 0.6), 0.4, 0.6)
	_ferro = Mats.solid(Color(0.16, 0.19, 0.17), 0.35, 0.8)
	_soil = Mats.solid(Color(0.26, 0.19, 0.14), 0.95)
	_hazard = Mats.solid(Color(0.9, 0.7, 0.15), 0.7)
	_water_strip = Mats.solid(Color(0.22, 0.42, 0.52), 0.08, 0.2)
	_lake_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = Ch2Props.WATER_SHADER
	_lake_mat.shader = sh
	_lake_mat.set_shader_parameter("calm", 1.0 if not Settings.reduced_motion else 0.25)
	_lake2 = Build.mesh_instance(self, Ch2Props._water_disc(), _lake_mat, Chapter5.ground(Chapter5.LOWER))
	_lake2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lake2.visible = false
	_flow = Build.dust_particles(40 if not Settings.reduced_motion else 14, Vector3(0.4, 0.05, 0.4), Color(0.75, 0.9, 1.0, 0.8), 1.2, 0.08)
	_flow.position = Chapter5.ground(Chapter5.CHANNEL_END, 0.1)
	_flow.direction = Vector3(0, 0.4, 1)
	_flow.gravity = Vector3(0, -4, 0)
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
	n = _group("channel", csig, force)
	if n != null and GameState.has_flag(Chapter5.CHANNEL_TALK):
		_build_channel(n, cj)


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
		PlantModels.glassgrass(node, "thriving", Habitat.is_night(), rng)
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
	var pts: Array[Vector2] = []
	var a := Chapter5.GATE
	var b := Chapter5.CHANNEL_END
	for i in 9:
		var t := float(i) / 8.0
		pts.append(a.lerp(b, t) + Vector2(sin(t * PI * 2.0) * 0.6, 0.0))
	return pts


## Staked line before the cut; while cutting, the trench and plates appear from the lake
## end down; done, a gate with a wheel and water running over the plates.
func _build_channel(n: Node3D, job: Dictionary) -> void:
	var pts := _channel_points()
	var built := GameState.has_flag(Chapter5.CHANNEL)
	var prog := 1.0 if built else (Works.job_progress(job) if not job.is_empty() and str(job["state"]) == "working" else 0.0)
	if prog <= 0.0:
		for i in pts.size():
			if i % 2 == 0:
				Build.cyl(n, 0.03, 0.03, 0.7, _hazard, Chapter5.ground(pts[i] + Vector2(1.1, 0), 0.35), Vector3.ZERO, 5)
				Build.cyl(n, 0.03, 0.03, 0.7, _hazard, Chapter5.ground(pts[i] + Vector2(-1.1, 0), 0.35), Vector3.ZERO, 5)
	var cut := clampf(prog / 0.55, 0.0, 1.0)
	var lined := clampf((prog - 0.5) / 0.35, 0.0, 1.0)
	for i in range(1, pts.size()):
		var t := float(i) / (pts.size() - 1)
		if t > cut + 0.001:
			break
		var a := pts[i - 1]
		var b := pts[i]
		var mid := (a + b) * 0.5
		var len := a.distance_to(b)
		var yaw := atan2(b.x - a.x, b.y - a.y)
		var ya := Terrain.height(a.x, a.y)
		var yb := Terrain.height(b.x, b.y)
		var pitch := atan2(ya - yb, len)
		var holder := Node3D.new()
		holder.position = Vector3(mid.x, (ya + yb) * 0.5 - 0.05, mid.y)
		holder.rotation = Vector3(pitch, yaw, 0)
		n.add_child(holder)
		Build.box(holder, Vector3(1.6, 0.06, len + 0.05), _soil, Vector3(0, 0.0, 0))
		for s2 in [-1.0, 1.0]:
			Build.box(holder, Vector3(0.35, 0.18, len + 0.05), _soil, Vector3(0.95 * s2, 0.06, 0))
		if t <= lined + 0.001:
			Build.box(holder, Vector3(1.2, 0.04, len), _ferro, Vector3(0, 0.05, 0))
			for s2 in [-1.0, 1.0]:
				Build.box(holder, Vector3(0.05, 0.22, len), _ferro, Vector3(0.62 * s2, 0.13, 0))
			if built:
				Build.box(holder, Vector3(1.1, 0.02, len), _water_strip, Vector3(0, 0.1, 0))
	if prog >= 0.85:
		# The gate at the lake end: two posts, a lintel and a wheel.
		var g := Chapter5.ground(pts[0])
		for s2 in [-1.0, 1.0]:
			Build.box(n, Vector3(0.18, 1.4, 0.18), _steel, g + Vector3(0.8 * s2, 0.7, 0))
		Build.box(n, Vector3(1.8, 0.16, 0.22), _steel, g + Vector3(0, 1.42, 0))
		Build.box(n, Vector3(1.3, 0.5 if built else 0.9, 0.06), _ferro, g + Vector3(0, 1.05 if built else 0.5, 0))
		var wheel := Build.torus(n, 0.22, 0.28, Mats.solid(Color(0.85, 0.25, 0.15), 0.6), g + Vector3(0, 1.7, 0), Vector3(90, 0, 0))
		wheel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var label := "SPILLWAY" if built else "SPILLWAY (SITE)"
	var lab := Build.label3d(n, label, Chapter5.ground(pts[0] + Vector2(0, -1.4), 2.3), 36, Color(0.75, 0.9, 1.0), 0.008, true)
	lab.outline_size = 8
	Interactable.make(n, "spillway", "Spillway", Chapter5.ground(pts[0]), 2.6,
		"The spillway from the first lake down to the lower hollow.")


# ------------------------------------------------------------ second lake

func _update_lake2() -> void:
	var lv := Chapter5.lake2_level()
	var on := lv != -INF
	_lake2.visible = on
	_flow.emitting = GameState.has_flag(Chapter5.CHANNEL) and float(Chapter5.c()["flow"]) > 0.05 if GameState.data.has("canopy") else false
	if not on:
		if _wet != null:
			_wet.queue_free()
			_wet = null
			_wet_r = -1.0
		return
	_lake2.position.y = lv
	var r := Chapter5.lake2_radius() + 0.6
	_lake2.scale = Vector3(r, 1.0, r)
	if absf(r - _wet_r) > 0.3:
		_wet_r = r
		_rebuild_wet(r - 0.6)


func _rebuild_wet(radius: float) -> void:
	if _wet != null:
		_wet.queue_free()
		_wet = null
	if radius <= 1.5:
		return
	var c := Chapter5.LOWER
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 64
	var rows := [[radius - 0.8, 0.55], [radius, 0.5], [radius + 0.6, 0.3], [radius + 1.6, 0.0]]
	for ri in rows.size() - 1:
		for si in segs:
			var a0 := TAU * si / segs
			var a1 := TAU * (si + 1) / segs
			var quad := []
			for pr: Array in [[ri, a0], [ri + 1, a0], [ri + 1, a1], [ri, a1]]:
				var rad: float = rows[pr[0]][0]
				var q := c + Vector2(cos(pr[1]), sin(pr[1])) * rad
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
