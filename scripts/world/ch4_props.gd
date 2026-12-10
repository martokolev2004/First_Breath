class_name Ch4Props
extends Node3D
## Chapter 4 in the valley: the rust outcrop on the ridge with ferrolite pebbles at its foot,
## the seismic survey ring and its stakes, the drift mouth the MX-3 cuts (raw at first, then
## with ferrolite supports, a spoil heap that grows with every stage, sand after a storm),
## the head-frame with its ore chute, the MX-3 itself, the foundry module (FoundryModule) and
## the windbreaks at the far beds.

var player: Explorer
var _groups: Dictionary = {}
var _mx: MiningUnit
var _mx_sig := ""
var _mx_it: Interactable
var _mx_dust: CPUParticles3D
var _spot_it: Interactable
var _foundry: FoundryModule
## Head-frame build: a beam swung up from the pile, welding sparks and their flash.
var _hf_beam: Node3D
var _hf_sparks: CPUParticles3D
var _hf_flash: OmniLight3D
var _hf_arc: MeshInstance3D
var _hf_hook: MeshInstance3D
var _hf_glow: MeshInstance3D
var _t := 0.0
const HF_PILE := Vector2(3.2, -2.6)
var _steel: StandardMaterial3D
var _dark: StandardMaterial3D
var _rust: StandardMaterial3D
var _ferro: StandardMaterial3D
var _sheen: StandardMaterial3D
var _orange: StandardMaterial3D
var _hazard: StandardMaterial3D


func _ready() -> void:
	name = "Ch4Props"
	_steel = Mats.solid(Color(0.58, 0.58, 0.6), 0.4, 0.6)
	_dark = Mats.solid(Color(0.08, 0.07, 0.07), 0.95)
	_rust = Mats.solid(Color(0.55, 0.26, 0.14), 0.9)
	_ferro = Mats.solid(Color(0.16, 0.19, 0.17), 0.35, 0.8)
	_sheen = Mats.solid(Color(0.3, 0.55, 0.42), 0.25, 0.8)
	_orange = Mats.solid(Color(1.0, 0.5, 0.12), 0.6)
	_hazard = Mats.solid(Color(0.9, 0.7, 0.15), 0.7)
	_build_outcrop()
	_spot_it = Interactable.make(self, "stake_spot", "Seismic stake", Vector3.ZERO, 2.0,
		"A place for a seismic stake. Stakes over dense rock hear a strong echo.")
	_spot_it.focus_bias = 0.8
	_spot_it.visible = false
	_mx_dust = Build.dust_particles(60, Vector3(1.2, 0.8, 1.2), Color(0.45, 0.4, 0.36, 0.6), 1.4, 0.12)
	_mx_dust.position = Chapter4.ground(Chapter4.MOUTH, 1.2)
	_mx_dust.emitting = false
	add_child(_mx_dust)
	_foundry = FoundryModule.new()
	add_child(_foundry)
	Chapter4.fx.connect(_on_fx)
	_sync(true)


func setup(p: Explorer) -> void:
	player = p
	_foundry.setup(p)


func _process(delta: float) -> void:
	_t += delta
	if not GameState.active:
		return
	_sync(false)
	_update_spot()
	_update_mx(delta)
	_update_headframe_work()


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
	if not GameState.has_flag(Chapter4.BRIEF):
		return
	var n := _group("pebbles_it", _fl(Chapter4.BRIEF), force)
	if n != null:
		Interactable.make(n, "pebbles", "Green-sheened pebbles", Chapter4.ground(Chapter4.PEBBLES), 2.4,
			"Pebbles with a green sheen, heavy for their size, below a rust-coloured outcrop.")
	n = _group("survey", _fl(Chapter4.SURVEY_TALK) + _fl(Chapter4.APPROVED) + _fl(Chapter4.STAKED) + str(Chapter4.stakes()), force)
	if n != null and GameState.has_flag(Chapter4.SURVEY_TALK):
		_build_survey(n)
	var j := Works.find_job("build_headframe")
	var hsig := _fl(Chapter4.ORE_FOUND) + _fl(Chapter4.HEADFRAME) + ("%.1f" % Works.job_progress(j) if not j.is_empty() and str(j["state"]) == "working" else "") \
		+ "|%d" % Chapter4.chute()
	n = _group("headframe", hsig, force)
	if n != null and GameState.has_flag(Chapter4.ORE_FOUND):
		_build_headframe(n, j)
	n = _group("drift", _fl(Chapter4.APPROVED) + _fl(Chapter4.MX_OUT) + "%d|%d|%s" % [Chapter4.stage(), int(Chapter4.m()["supported"]), Chapter4.drift_sanded()], force)
	if n != null and GameState.has_flag(Chapter4.APPROVED):
		_build_drift(n)
	n = _group("windbreaks", str(Chapter4.windbreaks()), force)
	if n != null:
		for p in Chapter4.windbreaks():
			_build_windbreak(n, str(p))
	var msig := Chapter4.mx_loc() + _fl(Chapter4.DRUM_CAST)
	if msig != _mx_sig:
		_mx_sig = msig
		_build_mx()


# --------------------------------------------------------------- outcrop

func _build_outcrop() -> void:
	# Rust-red rock standing out of the ridge, streaked darker, with pebbles washed out below.
	var o := Chapter4.OUTCROP
	var spots := [[Vector2(0, 0), Vector3(3.2, 2.6, 2.6), 20.0, 1], [Vector2(-1.8, 2.2), Vector3(2.0, 1.6, 2.2), 70.0, 3],
		[Vector2(1.0, -2.4), Vector3(2.4, 1.9, 1.8), 140.0, 2], [Vector2(-2.6, -1.0), Vector3(1.4, 1.0, 1.3), 210.0, 4],
		[Vector2(2.4, 1.6), Vector3(1.8, 2.2, 1.6), 300.0, 0]]
	for sp in spots:
		var q: Vector2 = o + (sp[0] as Vector2)
		RockFactory.place(self, Vector3(q.x, Terrain.height(q.x, q.y) - 0.3, q.y), sp[1], float(sp[2]), int(sp[3]), true, Color(1.35, 0.62, 0.42))
	for k in 5:
		var q2 := o + Vector2(-1.5 + k * 0.7, -0.4 + 0.3 * sin(k * 1.7))
		Build.box(self, Vector3(0.08, 1.6, 0.5), _ferro, Chapter4.ground(q2, 1.4), Vector3(10, k * 37.0, 8))
	var pb := Chapter4.PEBBLES
	for k in 26:
		var a := k * 2.39
		var r := 0.4 + 0.11 * k
		var q3 := pb + Vector2(cos(a) * r, sin(a) * r * 0.7)
		Build.sphere(self, 0.08 + 0.04 * float(k % 3), _sheen if k % 3 == 0 else _ferro, Chapter4.ground(q3, 0.04), Vector3(1.3, 0.7, 1.0), 6)


# --------------------------------------------------------------- survey

func _build_survey(n: Node3D) -> void:
	var c := Chapter4.SURVEY_CENTER
	if not GameState.has_flag(Chapter4.APPROVED):
		for k in 16:
			var a := TAU * k / 16.0
			var q := c + Vector2(cos(a), sin(a)) * Chapter4.SURVEY_R
			var g := Chapter4.ground(q)
			Build.cyl(n, 0.03, 0.035, 0.7, _steel, g + Vector3(0, 0.35, 0), Vector3.ZERO, 5)
			Build.box(n, Vector3(0.22, 0.14, 0.02), Mats.solid(Color(0.35, 0.85, 0.45), 0.6), g + Vector3(0.11, 0.62, 0))
	for i in Chapter4.stakes().size():
		var q2 := Chapter4.stake_pos(i)
		var e := int((Chapter4.stakes()[i] as Array)[2])
		var g2 := Chapter4.ground(q2)
		Build.cyl(n, 0.04, 0.05, 1.3, _steel, g2 + Vector3(0, 0.55, 0), Vector3.ZERO, 6)
		Build.cyl(n, 0.1, 0.1, 0.12, _orange, g2 + Vector3(0, 1.22, 0), Vector3.ZERO, 10)
		Build.box(n, Vector3(0.3, 0.18, 0.22), Mats.solid(Color(0.2, 0.22, 0.25), 0.6), g2 + Vector3(0.3, 0.09, 0))
		var col := Color(0.4, 1.0, 0.5) if e >= 65 else (Color(1.0, 0.85, 0.3) if e >= 40 else Color(1.0, 0.45, 0.35))
		Build.sphere(n, 0.05, Mats.emissive(col, 1.8), g2 + Vector3(0.3, 0.2, -0.12), Vector3.ONE, 6)
		Build.label3d(n, "%d" % e, g2 + Vector3(0, 1.6, 0), 30, col, 0.008, true)
		Interactable.make(n, "stake_%d" % (i + 1), "Seismic stake %d" % (i + 1), g2, 1.6, "Seismic stake %d. Echo %d." % [i + 1, e])


func _update_spot() -> void:
	var show := GameState.has_flag(Chapter4.SURVEY_TALK) and not GameState.has_flag(Chapter4.STAKED) and player != null and is_instance_valid(player)
	if not show:
		Chapter4.spot = Vector2.INF
		_spot_it.visible = false
		return
	var fwd := -player.global_basis.z
	var p := Vector2(player.global_position.x + fwd.x * 1.2, player.global_position.z + fwd.z * 1.2)
	Chapter4.spot = p
	var inside := Chapter4.in_survey(p)
	_spot_it.visible = inside
	if inside:
		_spot_it.global_position = Chapter4.ground(p)


# ------------------------------------------------------------ head-frame

func _build_headframe(n: Node3D, job: Dictionary) -> void:
	var c := Chapter4.CHUTE
	var g := Chapter4.ground(c)
	var built := GameState.has_flag(Chapter4.HEADFRAME)
	var prog := 1.0 if built else (Works.job_progress(job) if not job.is_empty() else 0.0)
	Interactable.make(n, "chute", "Head-frame and ore chute" if built else "Head-frame site", g + Vector3(0, 0, 2.2), 2.6,
		"Head-frame over the ore chute: the MX-3 tips its hopper here; R-2 loads from the chute." if built else "Level ground beside the outcrop, staked for a head-frame.")
	if not built and not job.is_empty() and str(job["state"]) == "working":
		_build_headframe_work(n)
	if prog <= 0.0:
		for s: Vector2 in [Vector2(-1.4, -1.4), Vector2(1.4, -1.4), Vector2(-1.4, 1.4), Vector2(1.4, 1.4)]:
			var q := c + s
			Build.cyl(n, 0.04, 0.04, 0.8, _steel, Chapter4.ground(q, 0.4), Vector3.ZERO, 5)
			Build.box(n, Vector3(0.2, 0.12, 0.02), _orange, Chapter4.ground(q, 0.72))
		return
	# Footings.
	for s: Vector2 in [Vector2(-1.4, -1.4), Vector2(1.4, -1.4), Vector2(-1.4, 1.4), Vector2(1.4, 1.4)]:
		Build.box(n, Vector3(0.6, 0.3, 0.6), Mats.solid(Color(0.5, 0.5, 0.48), 0.9), Chapter4.ground(c + s, 0.1))
	if prog < 0.35:
		return
	# A-frame legs and cross braces, rising as the frame goes up.
	var h := 5.0 if prog >= 0.75 else lerpf(1.2, 4.6, clampf((prog - 0.35) / 0.4, 0.0, 1.0))
	var top := g + Vector3(0, h, 0)
	for s: Vector2 in [Vector2(-1.4, -1.4), Vector2(1.4, -1.4), Vector2(-1.4, 1.4), Vector2(1.4, 1.4)]:
		Build.segment(n, Chapter4.ground(c + s, 0.25), top + Vector3(s.x * 0.25, 0, s.y * 0.25), 0.09, _hazard)
	for y: float in [1.6, 3.2]:
		if y < h:
			var k := 1.0 - y / h * 0.75
			for e in [[Vector2(-1, -1), Vector2(1, -1)], [Vector2(1, -1), Vector2(1, 1)], [Vector2(1, 1), Vector2(-1, 1)], [Vector2(-1, 1), Vector2(-1, -1)]]:
				var a: Vector2 = (e[0] as Vector2) * 1.4 * k
				var b: Vector2 = (e[1] as Vector2) * 1.4 * k
				Build.segment(n, g + Vector3(a.x, y, a.y), g + Vector3(b.x, y, b.y), 0.05, _hazard)
	if prog < 0.75:
		return
	# Sheave wheel on top, the hopper bin and the chute down to the loading spot.
	Build.torus(n, 0.45, 0.6, _steel, top + Vector3(0, 0.4, 0), Vector3(90, 0, 0))
	Build.box(n, Vector3(0.9, 0.1, 0.9), _hazard, top)
	var bin := g + Vector3(0, 2.6, 0)
	Build.box(n, Vector3(1.8, 1.0, 1.8), Mats.solid(Color(0.45, 0.46, 0.48), 0.6, 0.4), bin)
	Build.box(n, Vector3(1.6, 0.05, 1.6), _dark, bin + Vector3(0, 0.48, 0))
	Build.box(n, Vector3(0.9, 0.12, 2.6), _steel, g + Vector3(0, 1.6, 1.6), Vector3(-30, 0, 0))
	for x in [-0.45, 0.45]:
		Build.box(n, Vector3(0.05, 0.3, 2.6), _steel, g + Vector3(x, 1.72, 1.6), Vector3(-30, 0, 0))
	Build.label3d(n, "ORE", bin + Vector3(0, 0.1, 0.92), 40, Color(0.95, 0.85, 0.4), 0.008)
	if built:
		Build.sphere(n, 0.08, Mats.emissive(Color(1.0, 0.6, 0.2), 2.0), top + Vector3(0, 0.9, 0), Vector3.ONE, 8)
	# Ore waiting in the bin.
	for i in mini(Chapter4.chute(), 12):
		var a2 := i * 2.4
		var r2 := 0.15 + 0.06 * float(i % 5)
		Build.sphere(n, 0.16, _sheen if i % 3 == 0 else _ferro, bin + Vector3(cos(a2) * r2 * 2.0, 0.55 + 0.08 * int(i / 5.0), sin(a2) * r2 * 2.0), Vector3(1.2, 0.8, 1.0), 6)


## While the heavy unit builds: a pile of beams, one swung up on a cable at a time, and
## welding sparks where it is fixed.
func _build_headframe_work(n: Node3D) -> void:
	var c := Chapter4.CHUTE
	var pile := Chapter4.ground(c + HF_PILE)
	for i in 5:
		Build.box(n, Vector3(2.6, 0.16, 0.16), _hazard, pile + Vector3(0, 0.08 + int(i / 3.0) * 0.17, -0.2 + (i % 3) * 0.2))
	for x in [-0.9, 0.9]:
		Build.box(n, Vector3(0.14, 0.1, 0.7), _dark, pile + Vector3(x, 0.03, 0))
	_hf_beam = Node3D.new()
	n.add_child(_hf_beam)
	var raw := Mats.solid(Color(0.75, 0.28, 0.12), 0.6, 0.4)
	Build.box(_hf_beam, Vector3(0.2, 2.4, 0.2), raw, Vector3.ZERO)
	for y in [-1.0, 1.0]:
		Build.box(_hf_beam, Vector3(0.3, 0.06, 0.3), _dark, Vector3(0, y * 1.15, 0))
	# Hook block and cable.
	_hf_arc = Build.segment(n, Vector3.ZERO, Vector3(0, 1, 0), 0.03, _dark)
	_hf_hook = Build.box(n, Vector3(0.32, 0.3, 0.32), _orange, Vector3.ZERO)
	_hf_glow = Build.sphere(n, 0.14, Mats.emissive(Color(0.75, 0.9, 1.0), 4.0), Vector3.ZERO, Vector3.ONE, 8)
	_hf_sparks = Build.dust_particles(60, Vector3(0.08, 0.08, 0.08), Color(1.0, 0.85, 0.4, 1.0), 1.0, 0.06)
	_hf_sparks.lifetime = 0.7
	_hf_sparks.preprocess = 0.0
	_hf_sparks.direction = Vector3(0, 1, 0)
	_hf_sparks.spread = 80.0
	_hf_sparks.initial_velocity_min = 1.5
	_hf_sparks.initial_velocity_max = 3.0
	_hf_sparks.gravity = Vector3(0, -6.0, 0)
	_hf_sparks.emitting = false
	n.add_child(_hf_sparks)
	_hf_flash = Build.omni(n, Vector3.ZERO, Color(0.7, 0.85, 1.0), 0.0, 5.0)


func _update_headframe_work() -> void:
	if _hf_beam == null or not is_instance_valid(_hf_beam):
		return
	var j := Works.find_job("build_headframe")
	var ph := str(Works.robot()["phase"])
	var working := not j.is_empty() and str(j["state"]) == "working" and not Weather.in_storm()
	var c := Chapter4.CHUTE
	var g := Chapter4.ground(c)
	var lifting := working and not ph.begins_with("Setting")
	_hf_beam.visible = lifting
	_hf_arc.visible = lifting
	_hf_hook.visible = lifting
	var weld := false
	var at := g + Vector3(0, 0.3, 0)
	if lifting:
		# A 6 s cycle: hook on at the pile, swing it up, hold while it is welded.
		var u := fmod(_t, 6.0) / 6.0
		var prog := Works.job_progress(j)
		var top_y := 1.2 + 3.6 * clampf((prog - 0.35) / 0.5, 0.0, 1.0)
		var k := 1.4 * (1.0 - top_y / 5.0 * 0.75)
		var corner := Vector2(-1.0, 1.0) if int(_t / 6.0) % 2 == 0 else Vector2(1.0, -1.0)
		var dest := g + Vector3(corner.x * k, top_y - 0.9, corner.y * k)
		if ph.begins_with("Fitting"):
			dest = g + Vector3(0, 1.8, 1.4)
		var src := Chapter4.ground(c + HF_PILE, 0.5)
		var e := smoothstep(0.15, 0.6, u)
		var pos := src.lerp(dest, e) + Vector3(0, sin(e * PI) * 2.2, 0)
		_hf_beam.position = pos
		_hf_beam.rotation = Vector3(deg_to_rad(90.0 * (1.0 - e)), deg_to_rad(_t * 8.0 if e < 1.0 else 0.0), 0)
		# The cable from above (the robot's mast) to the beam's middle.
		var hook := pos + Vector3(0, 1.3, 0)
		_hf_hook.position = hook
		# The cable runs up from the hook block to the heavy unit's mast head.
		var head := Works.robot_pos()
		var mast := Vector3(head.x, Chapter4.ground(head).y + 4.2, head.y)
		var mid := (hook + mast) * 0.5
		_hf_arc.look_at_from_position(mid, mast, Vector3.UP if absf((mast - hook).normalized().y) < 0.99 else Vector3.RIGHT)
		_hf_arc.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		_hf_arc.scale = Vector3(1, hook.distance_to(mast), 1)
		weld = u > 0.62 and u < 0.95
		at = dest + Vector3(0, 0.9, 0)
	elif working:
		# Footings: sparks from the rebar cages as they are tied and welded.
		var s2: Vector2 = [Vector2(-1.4, -1.4), Vector2(1.4, -1.4), Vector2(1.4, 1.4), Vector2(-1.4, 1.4)][int(_t / 3.0) % 4]
		at = Chapter4.ground(c + s2, 0.4)
		weld = fmod(_t, 3.0) > 0.8
	_hf_sparks.position = at
	_hf_sparks.emitting = weld and not Settings.reduced_motion
	_hf_glow.visible = weld and fmod(_t, 0.25) < 0.17
	_hf_glow.position = at
	_hf_flash.position = at + Vector3(0, 0.3, 0)
	var flick := 0.6 + 0.4 * sin(_t * 47.0) * sin(_t * 23.0)
	_hf_flash.light_energy = (2.5 * flick if not Settings.reduced_flashes else 1.2) if weld else 0.0


# ---------------------------------------------------------------- drift

func _build_drift(n: Node3D) -> void:
	var mo := Chapter4.MOUTH
	var g := Chapter4.ground(mo)
	Interactable.make(n, "drift", "Drift mouth" if GameState.has_flag(Chapter4.MX_OUT) else "Drift site", g + Vector3(-1.6, 0, 0), 2.4,
		"The drift into the rust outcrop. The MX-3 cuts it stage by stage.")
	var st := Chapter4.stage()
	if st == 0 and Chapter4.mx_task() != "cut":
		# The Meridian's mark: a painted outline on the rock face.
		for k in 4:
			Build.box(n, Vector3(0.1, 2.4, 0.1), _orange, g + Vector3(0.6, 1.2, -1.5 + k * 1.0))
		Build.box(n, Vector3(0.1, 0.1, 3.0), _orange, g + Vector3(0.6, 2.4, 0))
		return
	# The opening: a dark hole into the hillside with rough rock cheeks.
	Build.box(n, Vector3(2.0, 2.7, 3.0), _dark, g + Vector3(1.6, 1.3, 0))
	for s in [-1.0, 1.0]:
		RockFactory.place(n, g + Vector3(0.9, 0.2, 2.1 * s), Vector3(1.6, 2.6, 1.4), 40.0 * s, 2, true, Color(1.2, 0.7, 0.5))
	RockFactory.place(n, g + Vector3(1.1, 3.0, 0), Vector3(2.2, 1.0, 3.6), 10.0, 1, false, Color(1.2, 0.7, 0.5))
	# Floor of crushed rock leading in, curved drum scoring on the cut face.
	Build.box(n, Vector3(3.4, 0.08, 2.8), Mats.solid(Color(0.3, 0.27, 0.25), 1.0), g + Vector3(-0.8, 0.04, 0))
	for k in 3:
		Build.torus(n, 0.9 + k * 0.3, 0.95 + k * 0.3, Mats.solid(Color(0.2, 0.18, 0.17), 0.9), g + Vector3(0.62, 1.3, 0), Vector3(0, 0, 90), Vector3(1, 1, 1))
	# Supports: a ferrolite frame per supported stage past the first, with lamps.
	var frames := maxi(int(Chapter4.m()["supported"]) - 1, 0)
	for f in frames + 1:
		var x := 0.55 - f * 0.25
		var mat := _ferro if f > 0 else _steel
		for s in [-1.0, 1.0]:
			Build.box(n, Vector3(0.22, 2.6, 0.22), mat, g + Vector3(x, 1.3, 1.25 * s))
		Build.box(n, Vector3(0.26, 0.24, 2.8), mat, g + Vector3(x, 2.62, 0))
		Build.sphere(n, 0.08, Mats.emissive(Color(1.0, 0.85, 0.5), 2.0), g + Vector3(x - 0.15, 2.4, 0), Vector3.ONE, 8)
	Build.label3d(n, "DRIFT 1" + (" · STAGE %d" % st if st > 0 else ""), g + Vector3(0.3, 3.1, 0), 26, Color(1.0, 0.85, 0.5), 0.007, true)
	# Cable tray along the floor to the head-frame.
	Build.segment(n, g + Vector3(-0.2, 0.1, 1.4), Chapter4.ground(Chapter4.CHUTE + Vector2(1.2, -1.4), 0.1), 0.05, _dark)
	# Spoil heap that grows with each stage, south of the mouth.
	if st > 0:
		var sh := Chapter4.ground(mo + Vector2(-2.5, -5.0))
		Build.sphere(n, 1.0 + 0.45 * st, Mats.solid(Color(0.42, 0.33, 0.27), 1.0), sh, Vector3(1.6, 0.45, 1.2), 10)
	if Chapter4.drift_sanded():
		Build.sphere(n, 1.8, Mats.solid(Color(0.78, 0.6, 0.42), 1.0), g + Vector3(-0.2, -0.1, 0), Vector3(1.0, 0.55, 1.4), 10)


# ---------------------------------------------------------------- MX-3

func _build_mx() -> void:
	if _mx != null:
		_mx.queue_free()
		_mx = null
	if Chapter4.mx_loc() == "garage" or not GameState.has_flag(Chapter4.BRIEF):
		return
	_mx = MiningUnit.new(false, {"drum": "cast" if GameState.has_flag(Chapter4.DRUM_CAST) else "temp"})
	add_child(_mx)
	var p := Chapter4.mx_pos()
	_mx.position = Chapter4.ground(p)
	_mx.rotation.y = float(Chapter4.mx()["yaw"])
	_mx_it = Interactable.make(_mx, "mx3", "MX-3", Vector3(0, 0, 0), 3.2, "MX-3 \"Burrow\" at work.")
	_mx_it.focus_bias = 0.5
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(2.6, 2.2, 4.2)
	cs.shape = sh
	cs.position = Vector3(0, 1.1, 0)
	body.add_child(cs)
	_mx.add_child(body)


func _update_mx(delta: float) -> void:
	if _mx == null:
		_mx_dust.emitting = false
		return
	var cutting := Chapter4.mx_task() == "cut" and not Weather.in_storm() and not Chapter4.drift_sanded()
	var want := Chapter4.mx_pos()
	var yaw := float(Chapter4.mx()["yaw"])
	if Chapter4.mx_task() == "cut":
		# Nosed into the cut face, the drum turning.
		want = Chapter4.MOUTH + Vector2(-2.6, 0)
		yaw = -PI * 0.5
	var cur := Vector2(_mx.position.x, _mx.position.z)
	var d := want - cur
	if d.length() > 12.0:
		cur = want
	elif d.length() > 0.02:
		cur += d * clampf(delta * 2.0, 0.0, 1.0)
	_mx.position = Chapter4.ground(cur)
	_mx.rotation.y = lerp_angle(_mx.rotation.y, yaw, clampf(delta * 3.0, 0.0, 1.0))
	_mx.spinning = cutting
	_mx_dust.emitting = cutting and not Settings.reduced_motion


# ------------------------------------------------------------ windbreaks

func _build_windbreak(n: Node3D, p: String) -> void:
	var c := Habitat.patch_pos(p)
	var r := float(Habitat.PATCHES[p]["r"]) * 0.7 + 1.0
	# Storms come from the west: an arc of ferrolite plates on posts on the west side.
	var angles := [150.0, 170.0, 190.0, 210.0]
	var prev := Vector3.ZERO
	for i in angles.size():
		var a := deg_to_rad(float(angles[i]))
		var q := c + Vector2(cos(a), sin(a)) * r
		var g := Chapter4.ground(q)
		Build.box(n, Vector3(0.14, 1.9, 0.14), _ferro, g + Vector3(0, 0.95, 0))
		if i > 0:
			var mid := (prev + g) * 0.5
			var span := Vector2(g.x - prev.x, g.z - prev.z)
			var plate := Build.box(n, Vector3(span.length(), 1.4, 0.06), _ferro, mid + Vector3(0, 0.95, 0))
			plate.rotation.y = -atan2(span.y, span.x)
			var edge := Build.box(n, Vector3(span.length(), 0.05, 0.08), _sheen, mid + Vector3(0, 1.68, 0))
			edge.rotation.y = plate.rotation.y
		prev = g
	Build.label3d(n, "FERROLITE", Chapter4.ground(c + Vector2(-r - 0.1, 0), 1.9), 18, Color(0.6, 0.9, 0.7), 0.006, true)


# --------------------------------------------------------------- effects

func _on_fx(kind: String, pos: Vector3) -> void:
	match kind:
		"stake", "sample", "supports", "windbreak", "drum":
			_burst(pos + Vector3(0, 0.4, 0), Color(0.6, 0.5, 0.4, 0.8))
			Audio.play("clunk", -6.0, 1.0)
		"cut_done":
			_burst(pos + Vector3(0, 2.8, 0), Color(0.3, 0.35, 0.3, 0.8))
			Audio.play("clunk", -4.0, 0.6)


func _burst(pos: Vector3, c: Color) -> void:
	if Settings.reduced_motion:
		return
	var p := Build.dust_particles(30, Vector3(0.4, 0.3, 0.4), c, 1.8, 0.08)
	p.position = pos
	p.one_shot = true
	p.emitting = true
	add_child(p)
	var tw := p.create_tween()
	tw.tween_interval(2.5)
	tw.tween_callback(p.queue_free)
