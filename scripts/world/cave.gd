class_name CaveWorld
extends Node3D
## The wet cavity under the test site. Entered through the gap beside the ravine rockfall.
## Layout (local metres, y up): entrance shelf at y 0, two ledges down to the cavern floor
## at y -6.6 (one-way grip descents), the drill head and the dripping seep under the back overhang,
## and a drivable ramp along the north wall back up to a short lip below the entrance.
## Cold: charge drains faster here. Lamp glints, scrape marks and the drill's
## intermittent beacon lead the way; there is no objective marker to the drill head.

signal transition_requested(scene: String, spawn: String)

const FLOOR_Y := -6.6
const LEDGE_A_Y := -2.2
const LEDGE_B_Y := -4.4
const LANDING_Y := -1.0
const ENTRY := Vector3(0.0, 0.0, 0.0)
const EXIT := Vector3(-4.6, 0.0, -1.6)
const DRILL_HEAD := Vector3(26.5, FLOOR_Y, 3.0)
const ICE := Vector3(28.0, FLOOR_Y, -4.6)
const RAMP_LOW := Vector3(18.0, FLOOR_Y, 10.5)
const RAMP_HIGH := Vector3(-2.0, LANDING_Y, 10.5)
const COLD_DRAIN := 1.6
## The deep hall: a sloping passage from the east side of the cavern floor down to a
## lower hall with crystal clusters and an underground river. Colder still.
const DEEP_Y := -9.8
const PASS_X0 := 34.0
const PASS_X1 := 44.0
const PASS_Z0 := 4.0
const PASS_Z1 := 8.0
const HALL_X1 := 58.0
const HALL_Z0 := -6.0
const HALL_Z1 := 12.0
const DEEP_DRAIN := 2.3
const CRYSTALS := Vector3(48.0, DEEP_Y, -4.6)
const STREAM := Vector3(51.5, DEEP_Y, 3.0)
const GLINTS := [Vector3(3.0, 0.05, 1.8), Vector3(7.5, LEDGE_A_Y + 0.05, -2.2), Vector3(13.0, LEDGE_B_Y + 0.05, 2.2),
	Vector3(18.5, FLOOR_Y + 0.05, -1.5), Vector3(22.0, FLOOR_Y + 0.05, 4.2), Vector3(24.5, FLOOR_Y + 0.05, -0.5),
	Vector3(10.0, -3.9, 12.45), Vector3(2.0, -1.65, 12.45)]

var camera: IsoCamera
var player: Explorer
var env: Environment
var _glints: Array[StandardMaterial3D] = []
var _head_node: Node3D
var _head_lamp: StandardMaterial3D
var _ice_mat: StandardMaterial3D  # the seep's pool water
var _drips: Array[Dictionary] = []
var _fall_mat: StandardMaterial3D
var _carry: Node3D
var _t := 0.0
var _ping_t := 0.0
var _rock: StandardMaterial3D
var _rock_dark: StandardMaterial3D
var _crystal_mats: Array[StandardMaterial3D] = []
var _melt_mat: StandardMaterial3D


func _ready() -> void:
	name = "Cave"
	_rock = Mats.solid(Color(0.36, 0.3, 0.27), 0.95)
	_rock_dark = Mats.solid(Color(0.2, 0.17, 0.16), 1.0)
	_build_env()
	_build_shelves()
	_build_rock()
	_build_walls()
	_build_formations()
	_build_ramp()
	_build_marks()
	_build_items()
	_build_deep()
	GameState.flag_changed.connect(_on_flag)


func setup(p: Explorer, cam: IsoCamera) -> void:
	player = p
	camera = cam
	player.model.headlamp.light_energy = 3.4
	player.model.headlamp.spot_range = 16.0
	# A soft suit glow so E-1 and the ground right around it stay readable in the dark.
	var glow := OmniLight3D.new()
	glow.name = "CaveGlow"
	glow.light_color = Color(0.75, 0.85, 1.0)
	glow.light_energy = 1.1
	glow.omni_range = 6.5
	glow.position = Vector3(0, 1.6, 0)
	glow.shadow_enabled = false
	player.add_child(glow)
	_update_carry()


func get_spawn(_spawn: String) -> Dictionary:
	return {"pos": ENTRY + Vector3(0.5, 0.05, 0.8), "yaw": -PI / 2.0, "name": "entry"}


func validate_position(pos: Vector3) -> Vector3:
	if is_nan(pos.x) or pos.y < DEEP_Y - 1.0 or pos.y > 1.5 or pos.x < -8.0 or pos.x > HALL_X1 + 1.0 or pos.z < -9.0 or pos.z > 14.0:
		return get_spawn("entry")["pos"]
	return pos + Vector3(0, 0.1, 0)


func is_charging() -> bool:
	return false


# ---------------------------------------------------------------- building

func _build_env() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.012, 0.018)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.35, 0.42, 0.55)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.08, 0.1, 0.14)
	env.fog_density = 0.01
	we.environment = env
	add_child(we)
	# Daylight falling through the entrance gap.
	Build.spot(self, Vector3(-3.5, 6.0, -1.0), Vector3(-75, -20, 0), Color(1.0, 0.85, 0.7), 2.4, 12.0, 30.0)
	var beam := Build.cyl(self, 0.4, 1.6, 6.0, Mats.beam(Color(1.0, 0.88, 0.7), 0.06), Vector3(-3.8, 3.0, -1.2))
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Soft cold light pooling in the cavern (no shadows), so the rock shapes read.
	for fp in [Vector3(4.0, 2.5, 0.0), Vector3(13.0, 0.0, 0.5), Vector3(24.0, -3.0, 2.0), Vector3(8.0, -1.0, 11.0), Vector3(30.0, -3.0, 9.0)]:
		var fl := Build.omni(self, fp, Color(0.55, 0.68, 0.9), 1.1, 13.0)
		fl.shadow_enabled = false
	# Dim cold light from cracks high above: gives the rock its shape and shadows.
	var sky := DirectionalLight3D.new()
	sky.light_color = Color(0.6, 0.72, 0.95)
	sky.light_energy = 0.45
	sky.shadow_enabled = true
	sky.rotation_degrees = Vector3(-58, -35, 0)
	add_child(sky)
	# Faint light off the wet rock and the pool at the back.
	Build.omni(self, ICE + Vector3(0, 1.5, 0.5), Color(0.55, 0.75, 0.95), 0.6, 6.0)
	var motes := Build.dust_particles(30 if not Settings.reduced_motion else 12, Vector3(14, 3, 9), Color(0.8, 0.9, 1.0, 0.25), 0.1, 0.05)
	motes.position = Vector3(12, -3, 2)
	add_child(motes)


## A solid block whose top surface is at `top` (collision only: the rock you see is
## the sculpted cave surface built in _build_rock()).
func _block(x0: float, x1: float, z0: float, z1: float, top: float, bottom := -8.0, _mat: Material = null) -> void:
	var size := Vector3(x1 - x0, top - bottom, z1 - z0)
	var c := Vector3((x0 + x1) * 0.5, (top + bottom) * 0.5, (z0 + z1) * 0.5)
	Build.static_box(self, size, c)


## Invisible guard so the explorer cannot drive off a drop (only the grip points go down).
func _guard(a: Vector3, b: Vector3, h := 2.0) -> void:
	var mid := (a + b) * 0.5
	var d := b - a
	var len2 := Vector2(d.x, d.z).length()
	var yaw := rad_to_deg(atan2(d.x, d.z))
	Build.static_box(self, Vector3(0.3, h, len2), mid + Vector3(0, h * 0.5, 0), Vector3(0, yaw, 0))


func _build_shelves() -> void:
	_block(-8.0, 34.0, -10.0, 15.0, FLOOR_Y, FLOOR_Y - 2.0, _rock_dark)  # cavern floor
	_block(-6.0, 4.0, -3.0, 3.0, 0.0)  # entrance shelf
	_block(-6.0, -2.0, 3.0, 6.0, 0.0)  # shelf corner above the lip
	_block(4.0, 10.0, -3.0, 3.0, LEDGE_A_Y)
	_block(10.0, 16.0, -3.0, 3.0, LEDGE_B_Y)
	_block(-6.0, -2.0, 6.0, 13.0, LANDING_Y)  # landing at the top of the ramp
	# Guards on the shelf and ledge edges.
	_guard(Vector3(4.0, 0.0, -3.0), Vector3(4.0, 0.0, 3.0))
	_guard(Vector3(10.0, LEDGE_A_Y, -3.0), Vector3(10.0, LEDGE_A_Y, 3.0))
	_guard(Vector3(16.0, LEDGE_B_Y, -3.0), Vector3(16.0, LEDGE_B_Y, 3.0))
	for x in [[-6.0, 4.0, 0.0], [4.0, 10.0, LEDGE_A_Y], [10.0, 16.0, LEDGE_B_Y]]:
		# On the entrance shelf the south edge is open where the corner above the lip joins it.
		var x0: float = maxf(float(x[0]), -2.0)
		_guard(Vector3(x0, x[2], 3.0), Vector3(x[1], x[2], 3.0))
		_guard(Vector3(x[0], x[2], -3.0), Vector3(x[1], x[2], -3.0))
	_guard(Vector3(-6.0, 0.0, 6.0), Vector3(-2.0, 0.0, 6.0))  # shelf edge above the lip
	_guard(Vector3(-2.0, 0.0, 3.0), Vector3(-2.0, 0.0, 6.0))
	_guard(Vector3(-6.0, 0.0, -3.0), Vector3(-6.0, 0.0, 6.0), 4.0)
	# The floor region is closed off from the space under the ledges.
	_guard(Vector3(16.0, FLOOR_Y, -9.5), Vector3(16.0, FLOOR_Y, 8.6), 3.0)
	_guard(Vector3(-2.0, LANDING_Y, 6.0), Vector3(-2.0, LANDING_Y, 8.7))
	_guard(Vector3(-6.0, LANDING_Y, 6.0), Vector3(-6.0, LANDING_Y, 13.0), 3.0)
	_guard(Vector3(-6.0, LANDING_Y, 13.0), Vector3(-2.0, LANDING_Y, 13.0), 3.0)
	_guard(Vector3(-2.0, LANDING_Y, 12.3), Vector3(-2.0, LANDING_Y, 13.0))


func _build_walls() -> void:
	# Back walls (north and west in the camera's view) are tall; front edges stay low.
	var rng := RandomNumberGenerator.new()
	rng.seed = 808
	_block(-9.0, -8.0, -10.0, 15.0, 6.0, FLOOR_Y - 2.0)
	_block(-8.0, 34.0, -11.0, -10.0, 6.0, FLOOR_Y - 2.0)
	_block(-8.0, -6.0, -10.0, -3.0, 3.0)
	_block(34.0, 35.0, -10.0, PASS_Z0 - 0.3, FLOOR_Y + 1.5, FLOOR_Y - 2.0)
	_block(34.0, 35.0, PASS_Z1 + 0.3, 15.0, FLOOR_Y + 1.5, FLOOR_Y - 2.0)
	_block(-8.0, 34.0, 15.0, 16.0, FLOOR_Y + 1.5, FLOOR_Y - 2.0)
	Build.static_box(self, Vector3(1, 14, PASS_Z0 - 0.3 + 10.5), Vector3(34.5, 0, (PASS_Z0 - 0.3 - 10.5) * 0.5))
	Build.static_box(self, Vector3(1, 14, 15.5 - PASS_Z1 - 0.3), Vector3(34.5, 0, (15.5 + PASS_Z1 + 0.3) * 0.5))
	Build.static_box(self, Vector3(42, 14, 1), Vector3(13, 0, 15.5))
	for i in 34:
		var t := float(i) / 33.0
		var p := Vector3(lerpf(-7.0, 33.0, t), FLOOR_Y, -9.6 + rng.randf_range(0, 1.2))
		if p.x < 16.0:
			p.y = [0.0, LEDGE_A_Y, LEDGE_B_Y][clampi(int((p.x + 6.0) / 7.3), 0, 2)] if p.x > -6.0 else 0.0
			p.z = -3.6 - rng.randf_range(0, 5.0)
		var s := rng.randf_range(1.2, 2.6)
		RockFactory.place(self, p, Vector3(s, s * rng.randf_range(1.2, 2.2), s), rng.randf_range(0, 360), i % 8, false, Color(0.55, 0.5, 0.5))
	for i in 10:
		var p := Vector3(-7.4, rng.randf_range(-1.0, 1.5), lerpf(-8.0, 13.0, float(i) / 9.0))
		var s := rng.randf_range(1.2, 2.2)
		RockFactory.place(self, p, Vector3(s, s * 1.6, s), rng.randf_range(0, 360), (i + 3) % 8, false, Color(0.55, 0.5, 0.5))
	# The seep: an overhang at the back of the cavern, its underside wet, water
	# collecting on stalactite tips and falling drop by drop into a small rimstone pool.
	var flow := Mats.solid(Color(0.3, 0.24, 0.2), 0.12)
	for k in 7:
		var x := ICE.x - 3.0 + k * 1.0
		var h := 1.4 + fmod(k * 0.73, 1.0) * 1.4
		Build.box(self, Vector3(0.95, h, 0.35), flow, Vector3(x, FLOOR_Y + 3.0 - h * 0.5, ICE.z - 1.75 - fmod(k * 0.37, 0.4)), Vector3(0, k * 11.0, 3.0 - k))
	for k in 4:
		RockFactory.place(self, Vector3(ICE.x - 3.0 + k * 2.0, FLOOR_Y + 3.3 + fmod(k * 0.7, 0.6), ICE.z - 2.2), Vector3(2.6, 0.9, 2.4), k * 47.0, (k + 2) % 8, false, Color(0.5, 0.46, 0.46))
	# The lip the drops fall from reaches out over the pool.
	RockFactory.place(self, Vector3(ICE.x + 0.2, FLOOR_Y + 3.35, ICE.z - 0.9), Vector3(3.4, 0.7, 1.8), 21.0, 5, false, Color(0.42, 0.37, 0.35))
	_build_seep()
	Build.static_box(self, Vector3(7.0, 3.0, 1.6), Vector3(ICE.x, FLOOR_Y + 1.5, ICE.z - 1.8))


## Rimstone pool under the overhang and the drops that feed it.
func _build_seep() -> void:
	var rim := Mats.solid(Color(0.66, 0.6, 0.52), 0.35)
	var pool := ICE + Vector3(0.2, 0, -0.75)
	var ring := Build.torus(self, 0.8, 1.0, rim, Vector3(pool.x, FLOOR_Y + 0.03, pool.z), Vector3.ZERO, Vector3(1.0, 0.5, 0.8))
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ice_mat = Mats.glass(Color(0.3, 0.5, 0.62), 0.7)
	_ice_mat.roughness = 0.01
	var water := Build.cyl(self, 0.82, 0.82, 0.02, _ice_mat, Vector3(pool.x, FLOOR_Y + 0.06, pool.z), Vector3.ZERO, 20)
	water.scale = Vector3(1.0, 1.0, 0.8)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var drop_mat := Mats.glass(Color(0.75, 0.9, 1.0), 0.8)
	drop_mat.emission_enabled = true
	drop_mat.emission = Color(0.5, 0.75, 0.95)
	drop_mat.emission_energy_multiplier = 0.6
	var tip_mat := Mats.solid(Color(0.4, 0.34, 0.3), 0.1)
	var spots := [Vector3(-0.35, 0, 0.1), Vector3(0.35, 0, -0.2), Vector3(0.6, 0, 0.25)]
	for i in spots.size():
		var top := pool + (spots[i] as Vector3)
		top.y = FLOOR_Y + 2.85 - i * 0.12
		Build.cyl(self, 0.06, 0.008, 0.4, tip_mat, top + Vector3(0, 0.2, 0), Vector3.ZERO, 6)
		var d := Build.sphere(self, 0.035, drop_mat, top, Vector3.ONE, 8)
		d.scale = Vector3(1, 1.3, 1) * 0.01
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var rmat := Mats.beam(Color(0.8, 0.95, 1.0), 0.5)
		var rip := Build.torus(self, 0.9, 1.0, rmat, Vector3(top.x, FLOOR_Y + 0.08, top.z), Vector3.ZERO, Vector3(0.01, 0.01, 0.01))
		rip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_drips.append({"top": top, "drop": d, "ripple": rip, "rmat": rmat, "t": i * 1.1, "period": 2.6 + i * 0.7})


## Each drop swells on its tip, lets go, falls and rings the pool.
func _update_drips(delta: float) -> void:
	for dr in _drips:
		var per: float = dr["period"]
		dr["t"] = fmod(float(dr["t"]) + delta, per)
		var t: float = dr["t"]
		var top: Vector3 = dr["top"]
		var d: MeshInstance3D = dr["drop"]
		var fall_t := 0.72
		var grow_end := per - fall_t
		var fall_h := top.y - (FLOOR_Y + 0.08)
		if t < grow_end:
			var g := t / grow_end
			d.position = top - Vector3(0, 0.03 * g, 0)
			d.scale = Vector3(1, 1.0 + 0.5 * g, 1) * maxf(g, 0.01)
		else:
			var ft := (t - grow_end) / fall_t
			d.scale = Vector3(0.8, 1.6, 0.8)
			d.position = top - Vector3(0, fall_h * ft * ft, 0)
			if t + delta >= per:
				d.scale = Vector3.ONE * 0.01
				if player != null:
					var dist := player.global_position.distance_to(top)
					Audio.play("drip", clampf(-6.0 - dist * 1.5, -30.0, -6.0), 0.9 + randf() * 0.25)
		var rip: MeshInstance3D = dr["ripple"]
		var since := t  # seconds since the last drop landed
		var rk := clampf(since / 0.9, 0.0, 1.0)
		var sc := 0.04 + rk * 0.3
		rip.scale = Vector3(sc, 0.02, sc) if rk < 1.0 else Vector3.ONE * 0.001
		(dr["rmat"] as StandardMaterial3D).albedo_color.a = 0.5 * (1.0 - rk)


func _build_ramp() -> void:
	var a := RAMP_LOW
	var b := RAMP_HIGH
	var length := Vector2(a.x - b.x, a.y - b.y).length()
	var pitch := rad_to_deg(atan2(b.y - a.y, a.x - b.x))
	var mid := (a + b) * 0.5
	var w := 3.6
	Build.static_box(self, Vector3(length, 0.4, w), mid + Vector3(0, -0.2, 0), Vector3(0, 0, -pitch))
	# Side walls of the ramp (rock on the north side, guard on the south side).
	Build.static_box(self, Vector3(length, 3.0, 0.6), mid + Vector3(0, 1.2, w * 0.5 + 0.3), Vector3(0, 0, -pitch))
	Build.static_box(self, Vector3(length, 3.0, 0.3), mid + Vector3(0, 1.2, -w * 0.5 - 0.15), Vector3(0, 0, -pitch))
	# Pale chalk arrows on the ramp: "this way up".
	var chalk := Mats.emissive(Color(0.9, 0.95, 1.0), 0.6)
	for i in 5:
		var t := 0.15 + i * 0.18
		var p := a.lerp(b, t) + Vector3(0, 0.03, 0)
		var holder := Node3D.new()
		holder.position = p
		holder.rotation_degrees = Vector3(0, -90, -pitch)
		add_child(holder)
		Build.box(holder, Vector3(0.08, 0.02, 0.5), chalk, Vector3(0.17, 0, -0.06), Vector3(0, 40, 0))
		Build.box(holder, Vector3(0.08, 0.02, 0.5), chalk, Vector3(-0.17, 0, -0.06), Vector3(0, -40, 0))
	Interactable.make(self, "", "Rock ramp", a.lerp(b, 0.2), 3.0,
		"A ramp of fallen slabs along the north wall. Gentle enough to drive up — the way back to the surface.", false).scan_range = 18.0


func _build_marks() -> void:
	# Scrape marks where the drill head bounced down the ledges.
	var scrape := Mats.solid(Color(0.6, 0.55, 0.5), 0.9)
	var marks := [[Vector3(2.5, 0.01, 0.2), 30.0], [Vector3(6.8, LEDGE_A_Y + 0.01, 0.6), 10.0],
		[Vector3(12.6, LEDGE_B_Y + 0.01, 0.2), -15.0], [Vector3(19.0, FLOOR_Y + 0.01, 1.4), 20.0],
		[Vector3(22.8, FLOOR_Y + 0.01, 2.4), 5.0]]
	for m in marks:
		for k in 3:
			var p: Vector3 = m[0] + Vector3(0, 0, (k - 1) * 0.18)
			Build.box(self, Vector3(1.4, 0.02, 0.05), scrape, p, Vector3(0, float(m[1]), 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Interactable.make(self, "", "Scrape marks", Vector3(6.8, LEDGE_A_Y, 0.6), 2.0,
		"Fresh scrapes, bright against the dark rock: something hard and heavy bounced down here, ledge by ledge.", false).scan_range = 10.0
	# Mineral glints that flare when the headlamp touches them.
	for p in GLINTS:
		var mat := Mats.emissive(Color(0.75, 0.95, 1.0), 0.2)
		var pos: Vector3 = p
		Build.box(self, Vector3(0.12, 0.2, 0.12), mat, pos + Vector3(0, 0.1, 0), Vector3(20, 35, 10))
		Build.box(self, Vector3(0.08, 0.14, 0.08), mat, pos + Vector3(0.12, 0.07, 0.05), Vector3(-15, 10, 25))
		_glints.append(mat)


func _build_items() -> void:
	# Grip descents and the lip climb.
	Interactable.make(self, "cave_exit", "Entrance gap", EXIT, 1.8, "Daylight through the gap. The way out to the valley.")
	Interactable.make(self, "cave_down_1", "Ledge edge (grip points)", Vector3(3.3, 0.0, 0.0), 1.5,
		"Solid knobs on the drop: I can grip and lower myself to the ledge below. There is no climbing back up here.")
	Interactable.make(self, "cave_down_2", "Ledge edge (grip points)", Vector3(9.3, LEDGE_A_Y, 0.0), 1.5, "")
	Interactable.make(self, "cave_down_3", "Ledge edge (grip points)", Vector3(15.3, LEDGE_B_Y, 0.0), 1.5, "")
	Interactable.make(self, "cave_lip_up", "Short lip", Vector3(-4.0, LANDING_Y, 6.9), 1.5,
		"A one-metre lip up to the entrance shelf. Climbable.")
	var knob := Mats.solid(Color(0.86, 0.78, 0.66), 0.8)
	for e in [[4.0, 0.0, LEDGE_A_Y], [10.0, LEDGE_A_Y, LEDGE_B_Y], [16.0, LEDGE_B_Y, FLOOR_Y], [-4.0, 0.0, LANDING_Y]]:
		var steps := 3
		for i in steps:
			var y := lerpf(float(e[1]) - 0.2, float(e[2]) + 0.3, float(i) / (steps - 1))
			if float(e[0]) == -4.0:
				Build.box(self, Vector3(0.4, 0.14, 0.25), knob, Vector3(-4.0 + (i - 1) * 0.3, y, 6.1))
			else:
				Build.box(self, Vector3(0.25, 0.14, 0.4), knob, Vector3(float(e[0]) + 0.05, y, (i - 1) * 0.35))
	# Drill head (until picked up), with its beacon.
	_head_node = Node3D.new()
	_head_node.position = DRILL_HEAD
	add_child(_head_node)
	Build.cyl(_head_node, 0.03, 0.32, 0.75, Mats.solid(Color(0.62, 0.62, 0.66), 0.3, 0.8), Vector3(0, 0.3, 0), Vector3(0, 0, 70), 10)
	_head_lamp = Mats.emissive(Color(1.0, 0.3, 0.2), 0.0)
	Build.sphere(_head_node, 0.07, _head_lamp, Vector3(-0.1, 0.45, 0.1), Vector3.ONE, 8)
	Interactable.make(_head_node, "drill_head", "Drill head", Vector3.ZERO, 1.8,
		"The heavy unit's drill head: tungsten crown, three teeth chipped. Its beacon pings every few seconds.")
	_head_node.visible = not GameState.has_flag(Chapter2.HEAD)
	Interactable.make(self, "ice_sample", "Dripping seep", ICE, 2.0,
		"Water seeps through the rock and drips from the overhang, one drop every few seconds, into a small stone pool. Out of the sun it does not boil away.")


# ------------------------------------------------------------- sculpted rock

const ROCK_X0 := -11.0
const ROCK_X1 := 61.0
const ROCK_Z0 := -14.0
const ROCK_Z1 := 18.0
const ROCK_STEP := 0.25

var _noise: FastNoiseLite
var _fine: FastNoiseLite


func _ramp_h(x: float) -> float:
	return lerpf(LANDING_Y, FLOOR_Y, clampf((x - RAMP_HIGH.x) / (RAMP_LOW.x - RAMP_HIGH.x), 0.0, 1.0))


## Nominal level of the cave at (x, z): the walkable shelves match their collision
## exactly; walls rise from the level beside them; the chasm drops below the floor.
## Returns [height, kind] with kind 0 = walkable, 1 = wall, 2 = chasm.
func _level(x: float, z: float) -> Array:
	# Walkable places, in the same layout as the collision blocks.
	if z >= -3.0 and z <= 3.0:
		if x >= -6.0 and x < 4.0:
			return [0.0, 0]
		if x >= 4.0 and x < 10.0:
			return [LEDGE_A_Y, 0]
		if x >= 10.0 and x < 16.0:
			return [LEDGE_B_Y, 0]
	if x >= -6.0 and x < -2.0 and z > 3.0 and z < 6.0:
		return [0.0, 0]
	if x >= -6.0 and x < -2.0 and z >= 6.0 and z <= 13.0:
		return [LANDING_Y, 0]
	if z >= 8.7 and z <= 12.3 and x >= -2.0 and x <= 18.0:
		return [_ramp_h(x), 0]
	if x >= 16.0 and x <= 34.0 and z >= -10.0 and z <= 15.0:
		return [FLOOR_Y, 0]
	# The crevasse between the ledges and the ramp.
	if x >= -2.0 and x < 16.0 and z > 3.0 and z < 8.7:
		var edge := minf(minf(z - 3.0, 8.7 - z), x + 2.0)
		return [FLOOR_Y - 1.6 + clampf(1.0 - edge, 0.0, 1.0) * 0.8, 2]
	# Walls: rise from the level they border. Back walls (far from the camera) are tall,
	# the front rims stay low so they never hide the explorer.
	if x < -6.0:
		var base := LANDING_Y if z >= 6.0 else 0.0
		return [base + minf((-6.0 - x) * 2.6, 6.5), 1]
	if z < -3.0 and x < 16.0:
		var lvl := 0.0 if x < 4.0 else (LEDGE_A_Y if x < 10.0 else LEDGE_B_Y)
		return [lvl + minf((-3.0 - z) * 2.6, 7.0 - lvl * 0.3), 1]
	if x > PASS_X0:
		return _deep_level(x, z)
	if z < -10.0:
		return [FLOOR_Y + minf((-10.0 - z) * 2.6, 12.0), 1]
	if x > 34.0:
		return [FLOOR_Y + minf((x - 34.0) * 1.4, 2.2), 1]
	if z > 15.0:
		return [FLOOR_Y + minf((z - 15.0) * 1.4, 2.2), 1]
	if z > 12.3 and x >= -2.0 and x < 18.0:
		return [_ramp_h(x) + minf((z - 12.3) * 2.0, 2.0), 1]
	if z > 13.0 and x < -2.0:
		return [LANDING_Y + minf((z - 13.0) * 2.0, 2.0), 1]
	return [FLOOR_Y, 0]


func _pass_h(x: float) -> float:
	return lerpf(FLOOR_Y, DEEP_Y, clampf((x - PASS_X0) / (PASS_X1 - PASS_X0), 0.0, 1.0))


## Centre line of the underground river across the deep hall.
static func stream_x(z: float) -> float:
	return STREAM.x + sin(z * 0.33) * 1.3


func _deep_level(x: float, z: float) -> Array:
	if x <= PASS_X1 and z >= PASS_Z0 and z <= PASS_Z1:
		return [_pass_h(x), 0]
	if x >= PASS_X1 and x <= HALL_X1 and z >= HALL_Z0 and z <= HALL_Z1:
		if absf(x - stream_x(z)) < 0.9:
			return [DEEP_Y - 0.25, 3]  # the river's channel
		return [DEEP_Y, 0]
	if z < HALL_Z0 and x >= PASS_X1 - 2.0:
		return [DEEP_Y + minf((HALL_Z0 - z) * 2.6, 15.0), 1]  # tall back wall of the hall
	if x > HALL_X1:
		return [DEEP_Y + minf((x - HALL_X1) * 1.4, 2.2), 1]
	if z > HALL_Z1 and x >= PASS_X1:
		return [DEEP_Y + minf((z - HALL_Z1) * 1.4, 2.2), 1]
	if z > PASS_Z1:
		return [_pass_h(x) + minf((z - PASS_Z1) * 1.4, 2.2), 1]
	# The rock between the cavern, the passage and the hall.
	var dc := x - PASS_X0
	var dp := PASS_Z0 - z
	var dh := PASS_X1 - x
	var base := FLOOR_Y
	var d := dc
	if dp < d:
		base = _pass_h(x)
		d = dp
	if dh < d:
		base = DEEP_Y
		d = dh
	return [base + minf(maxf(d, 0.0) * 1.6, 2.6), 1]


func rock_height(x: float, z: float) -> float:
	# Jag the borders between levels a little so the drops read as broken rock.
	var jx := _noise.get_noise_2d(x * 3.0, z * 3.0 + 40.0) * 0.22
	var jz := _noise.get_noise_2d(x * 3.0 + 70.0, z * 3.0) * 0.22
	var l := _level(x + jx, z + jz)
	var h: float = l[0]
	match int(l[1]):
		0:
			# Walkable: only a fine texture, so wheels stay on the collision surface.
			h += _fine.get_noise_2d(x * 4.0, z * 4.0) * 0.05 + _noise.get_noise_2d(x * 1.6 + 300.0, z * 1.6) * 0.12
		1:
			h += _noise.get_noise_2d(x * 0.9, z * 0.9) * 1.1 + _fine.get_noise_2d(x * 3.0, z * 3.0) * 0.35
		2:
			h += _noise.get_noise_2d(x * 1.3, z * 1.3) * 0.5
		3:
			h += _fine.get_noise_2d(x * 4.0, z * 4.0) * 0.03
	return h


func _rock_color(x: float, z: float, h: float, ny: float) -> Color:
	var n := _fine.get_noise_2d(x * 2.0, z * 2.0) * 0.5 + 0.5
	var c := Color(0.58, 0.52, 0.5).lerp(Color(0.44, 0.39, 0.37), n)
	# Steep faces: darker with pale mineral banding.
	var steep := 1.0 - smoothstep(0.45, 0.85, ny)
	var band := absf(sin(h * 5.5 + _noise.get_noise_2d(x, z) * 3.0))
	c = c.lerp(Color(0.33, 0.29, 0.28), steep * 0.55)
	c = c.lerp(Color(0.72, 0.7, 0.68), steep * smoothstep(0.9, 1.0, band) * 0.6)
	# Damp, darker rock toward the seep at the back of the cavern.
	var di := Vector2(x - ICE.x, z - ICE.z).length()
	c = c.lerp(Color(0.28, 0.23, 0.2), (1.0 - smoothstep(2.0, 8.0, di)) * 0.6)
	# Pale mineral crust on the high back-wall tops.
	c = c.lerp(Color(0.62, 0.58, 0.54), smoothstep(2.0, 6.0, h) * 0.3)
	# The deep hall: bluish, with a teal cast near the crystals.
	if x > PASS_X0:
		c = c.lerp(Color(0.42, 0.46, 0.55), 0.45)
		var dcr := Vector2(x - CRYSTALS.x, z - CRYSTALS.z).length()
		c = c.lerp(Color(0.4, 0.62, 0.66), (1.0 - smoothstep(1.0, 7.0, dcr)) * 0.4)
		return c
	# The crevasse bottom is darkest.
	c = c.darkened(clampf((FLOOR_Y - h) * 0.4, 0.0, 0.5))
	return c


func _build_rock() -> void:
	_noise = FastNoiseLite.new()
	_noise.seed = 4242
	_noise.frequency = 0.18
	_noise.fractal_octaves = 3
	_fine = FastNoiseLite.new()
	_fine.seed = 99
	_fine.frequency = 0.35
	var nx := int((ROCK_X1 - ROCK_X0) / ROCK_STEP) + 1
	var nz := int((ROCK_Z1 - ROCK_Z0) / ROCK_STEP) + 1
	var hs := PackedFloat32Array()
	hs.resize(nx * nz)
	for iz in nz:
		for ix in nx:
			hs[iz * nx + ix] = rock_height(ROCK_X0 + ix * ROCK_STEP, ROCK_Z0 + iz * ROCK_STEP)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in nz:
		for ix in nx:
			var x := ROCK_X0 + ix * ROCK_STEP
			var z := ROCK_Z0 + iz * ROCK_STEP
			var h := hs[iz * nx + ix]
			var hl := hs[iz * nx + maxi(ix - 1, 0)]
			var hr := hs[iz * nx + mini(ix + 1, nx - 1)]
			var hd := hs[maxi(iz - 1, 0) * nx + ix]
			var hu := hs[mini(iz + 1, nz - 1) * nx + ix]
			var nrm := Vector3(hl - hr, 2.0 * ROCK_STEP, hd - hu).normalized()
			st.set_color(_rock_color(x, z, h, nrm.y))
			st.set_normal(nrm)
			st.add_vertex(Vector3(x, h, z))
	for iz in nz - 1:
		for ix in nx - 1:
			var a := iz * nx + ix
			var b := a + 1
			var c := a + nx
			var d := c + 1
			st.add_index(a)
			st.add_index(b)
			st.add_index(c)
			st.add_index(b)
			st.add_index(d)
			st.add_index(c)
	var mi := MeshInstance3D.new()
	mi.name = "CaveRock"
	mi.mesh = st.commit()
	mi.material_override = Mats.vertex_color(0.95)
	add_child(mi)


## Stalagmites, stalactites, calcite straws and rubble, kept off the drivable paths.
func _build_formations() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	var stone := Mats.solid(Color(0.42, 0.37, 0.34), 0.9)
	var pale := Mats.solid(Color(0.56, 0.52, 0.5), 0.85)
	var calcite := Mats.solid(Color(0.74, 0.7, 0.62), 0.3)
	# Stalagmite clusters along the cavern edges (never on the routes).
	var clusters := [Vector3(32.5, 0, 10.0), Vector3(31.5, 0, -8.5), Vector3(20.0, 0, -9.0), Vector3(33.0, 0, 1.0),
		Vector3(24.0, 0, 14.0), Vector3(29.5, 0, 13.5), Vector3(17.2, 0, -8.0), Vector3(33.0, 0, -4.0)]
	for cpos in clusters:
		var cp: Vector3 = cpos
		for k in rng.randi_range(3, 6):
			var off := Vector3(rng.randf_range(-1.4, 1.4), 0, rng.randf_range(-1.2, 1.2))
			var h := rng.randf_range(0.8, 2.8)
			var r := h * rng.randf_range(0.12, 0.2)
			var p := cp + off
			p.y = rock_height(p.x, p.z) + h * 0.5 - 0.1
			Build.cyl(self, r * 0.08, r, h, stone if k % 3 else pale, p, Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6)), 7)
	# Small stalagmites at the back edge of the shelves and ledges.
	for x in [-4.5, 1.5, 6.5, 8.8, 12.5, 14.8]:
		var lvl := 0.0 if x < 4.0 else (LEDGE_A_Y if x < 10.0 else LEDGE_B_Y)
		var h := rng.randf_range(0.5, 1.1)
		Build.cyl(self, 0.02, h * 0.16, h, stone, Vector3(x, lvl + h * 0.5, -3.3), Vector3.ZERO, 7)
	# Stalactites hanging from rock lips along the back walls.
	for i in 22:
		var t := float(i) / 21.0
		var p: Vector3
		if i < 6:
			p = Vector3(-7.0, 0, lerpf(-8.0, 12.0, t * 3.5))
			p.y = 4.2
		else:
			p = Vector3(lerpf(-5.0, 33.0, (t - 0.27) / 0.73), 0, -4.2 if lerpf(-5.0, 33.0, (t - 0.27) / 0.73) < 16.0 else -10.8)
			p.y = (5.0 if p.x < 16.0 else FLOOR_Y + 6.0)
		var lip := Vector3(rng.randf_range(1.6, 2.6), 0.6, rng.randf_range(1.2, 2.0))
		RockFactory.place(self, p + Vector3(0, 0.3, 0), lip, rng.randf_range(0, 360), i % 8, false, Color(0.5, 0.46, 0.45))
		for k in rng.randi_range(2, 4):
			var h := rng.randf_range(0.6, 1.8)
			var q := p + Vector3(rng.randf_range(-0.8, 0.8), -h * 0.5, rng.randf_range(-0.5, 0.5))
			Build.cyl(self, h * 0.14, 0.015, h, pale if k == 0 else stone, q, Vector3.ZERO, 6)
	# Seep: little calcite stalagmites grown by the drips, and wet puddles on the floor.
	for k in 14:
		var p := ICE + Vector3(rng.randf_range(-4.0, 4.0), 0, rng.randf_range(-2.4, -1.2))
		if absf(p.x - ICE.x) < 1.3:
			continue
		var h := rng.randf_range(0.2, 0.7)
		Build.cyl(self, 0.015, h * 0.22, h, calcite, p + Vector3(0, h * 0.5 - 0.05, 0), Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6)), 7).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var puddle := Mats.glass(Color(0.65, 0.82, 0.95), 0.45)
	puddle.roughness = 0.02
	for q in [Vector3(30.5, 0, -1.5), Vector3(23.0, 0, -5.5), Vector3(31.0, 0, 6.0)]:
		var pq: Vector3 = q
		pq.y = FLOOR_Y + 0.03
		var d := Build.cyl(self, 1.0, 1.0, 0.02, puddle, pq, Vector3.ZERO, 18)
		d.scale = Vector3(rng.randf_range(1.0, 1.8), 1, rng.randf_range(0.7, 1.2))
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Pebbles everywhere on the walkable rock (tiny, no collision).
	for i in 160:
		var p := Vector3(rng.randf_range(-6.0, 34.0), 0, rng.randf_range(-9.5, 14.5))
		var lv: Array = _level(p.x, p.z)
		if int(lv[1]) != 0:
			continue
		p.y = rock_height(p.x, p.z)
		var sc := rng.randf_range(0.08, 0.26)
		RockFactory.place(self, p, Vector3(sc, sc * 0.6, sc), rng.randf_range(0, 360), i % 8, false, Color(0.55, 0.5, 0.48))
	# A few solid boulders on the cavern floor, beside the routes (they block).
	for bp in [Vector3(24.0, FLOOR_Y, 11.8), Vector3(31.0, FLOOR_Y, 2.5), Vector3(24.5, FLOOR_Y, -7.5), Vector3(19.5, FLOOR_Y, -4.5)]:
		var b: Vector3 = bp
		RockFactory.place(self, b, Vector3(1.5, 1.1, 1.3), rng.randf_range(0, 360), rng.randi() % 8, true, Color(0.52, 0.47, 0.45))
	# Rubble: in the crevasse and along wall feet (no collision; off the paths).
	for i in 40:
		var p := Vector3(rng.randf_range(-1.5, 15.5), 0, rng.randf_range(3.6, 8.2))
		p.y = rock_height(p.x, p.z)
		var sc := rng.randf_range(0.3, 1.0)
		RockFactory.place(self, p, Vector3(sc, sc * 0.7, sc), rng.randf_range(0, 360), i % 8, false, Color(0.48, 0.43, 0.42))
	for i in 26:
		var p := Vector3(rng.randf_range(17.0, 33.5), 0, 0.0)
		p.z = -9.6 + rng.randf_range(0.0, 1.0) if i % 2 == 0 else 14.6 - rng.randf_range(0.0, 1.0)
		p.y = FLOOR_Y
		var sc := rng.randf_range(0.25, 0.7)
		RockFactory.place(self, p, Vector3(sc, sc * 0.7, sc), rng.randf_range(0, 360), i % 8, false, Color(0.48, 0.43, 0.42))


# ------------------------------------------------------------------ climbs

func climb_path(id: String) -> Dictionary:
	var e := Vector3(1, 0, 0)
	var yaw_east := atan2(-e.x, -e.z)
	match id:
		"cave_down_1":
			return {"points": [Vector3(3.7, 0.1, 0.0), Vector3(4.3, -0.4, 0.0), Vector3(4.4, LEDGE_A_Y + 0.3, 0.0), Vector3(5.0, LEDGE_A_Y + 0.1, 0.0)], "yaw": yaw_east}
		"cave_down_2":
			return {"points": [Vector3(9.7, LEDGE_A_Y + 0.1, 0.0), Vector3(10.3, LEDGE_A_Y - 0.4, 0.0), Vector3(10.4, LEDGE_B_Y + 0.3, 0.0), Vector3(11.0, LEDGE_B_Y + 0.1, 0.0)], "yaw": yaw_east}
		"cave_down_3":
			return {"points": [Vector3(15.7, LEDGE_B_Y + 0.1, 0.0), Vector3(16.3, LEDGE_B_Y - 0.4, 0.0), Vector3(16.4, FLOOR_Y + 0.3, 0.0), Vector3(17.0, FLOOR_Y + 0.1, 0.0)], "yaw": yaw_east}
		"cave_lip_up":
			return {"points": [Vector3(-4.0, LANDING_Y + 0.4, 6.4), Vector3(-4.0, 0.4, 6.0), Vector3(-4.0, 0.1, 5.2)], "yaw": 0.0}
	return {"points": [], "yaw": 0.0}


# ------------------------------------------------------------------ update

func _process(delta: float) -> void:
	_t += delta
	var lamp_pos := player.global_position if player != null else Vector3.ZERO
	var fwd := -player.global_basis.z if player != null else Vector3.FORWARD
	for i in _glints.size():
		var gp: Vector3 = GLINTS[i]
		var to := gp - lamp_pos
		var d := to.length()
		var lit := clampf(1.0 - d / 9.0, 0.0, 1.0) * clampf(fwd.dot(to.normalized()) * 1.5 + 0.3, 0.0, 1.0)
		var sparkle := 0.0 if Settings.reduced_flashes else 0.6 * maxf(sin(_t * 5.0 + i * 1.7), 0.0)
		_glints[i].emission_energy_multiplier = 0.15 + lit * (2.2 + sparkle)
	if _head_node.visible:
		_ping_t += delta
		var on := fmod(_ping_t, 3.0) < 0.35
		_head_lamp.emission_energy_multiplier = (2.5 if on else 0.2) if not Settings.reduced_flashes else 1.2
		if _ping_t >= 3.0:
			_ping_t = fmod(_ping_t, 3.0)
			if player != null:
				var dist := player.global_position.distance_to(DRILL_HEAD)
				Audio.play("radio_blip", clampf(-4.0 - dist * 0.5, -22.0, -4.0), 1.6)
	_update_drips(delta)
	for i in _crystal_mats.size():
		_crystal_mats[i].emission_energy_multiplier = 1.1 + (0.0 if Settings.reduced_flashes else 0.35 * sin(_t * 0.9 + i * 1.3))
	if _melt_mat != null:
		_melt_mat.uv1_offset.y = fmod(_t * 0.55, 1.0)
	if _fall_mat != null:
		_fall_mat.uv1_offset.y = fmod(-_t * 1.4, 1.0)
	if player != null:
		var near := absf(player.global_position.x - stream_x(player.global_position.z))
		var on := player.global_position.x > PASS_X0
		Audio.set_loop("water_loop", on, clampf(-8.0 - near * 1.6, -30.0, -8.0))
	if player != null:
		GameState.env_drain = DEEP_DRAIN if player.global_position.x > PASS_X1 - 2.0 else COLD_DRAIN


## Seconds of the 3 s beacon cycle, for the HUD ping display.
func beacon_phase() -> float:
	return fmod(_ping_t, 3.0)


func tick_second() -> void:
	pass


func scan_fx(origin: Vector3) -> void:
	var mat := Mats.beam(Color(0.45, 0.95, 1.0), 0.4)
	var ring := Build.torus(self, 0.95, 1.0, mat, origin + Vector3(0, 0.3, 0), Vector3.ZERO, Vector3(1, 0.1, 1))
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(18, 0.1, 18), 1.2).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float) -> void: mat.albedo_color.a = v, 0.4, 0.0, 1.2)
	tw.chain().tween_callback(ring.queue_free)


func _update_carry() -> void:
	if player == null:
		return
	var show := Chapter2.carrying_head()
	if show and _carry == null:
		_carry = Ch2Props.carried_head(player)
	elif not show and _carry != null:
		_carry.queue_free()
		_carry = null


func _on_flag(flag: String) -> void:
	if flag == Chapter2.HEAD:
		_head_node.visible = false
		_update_carry()


# --------------------------------------------------------------- deep hall

func _build_deep() -> void:
	# Collision: the sloping passage, the hall floor and its walls.
	var a := Vector3(PASS_X1, DEEP_Y, (PASS_Z0 + PASS_Z1) * 0.5)
	var b := Vector3(PASS_X0, FLOOR_Y, a.z)
	var length := Vector2(a.x - b.x, a.y - b.y).length()
	var pitch := rad_to_deg(atan2(b.y - a.y, a.x - b.x))
	var w := PASS_Z1 - PASS_Z0
	Build.static_box(self, Vector3(length + 0.4, 0.4, w), (a + b) * 0.5 + Vector3(0, -0.2, 0), Vector3(0, 0, -pitch))
	_block(PASS_X1, HALL_X1, HALL_Z0, HALL_Z1, DEEP_Y, DEEP_Y - 2.0)
	var hm := (PASS_X0 + PASS_X1) * 0.5
	Build.static_box(self, Vector3(PASS_X1 - PASS_X0, 6.0, 0.4), Vector3(hm, FLOOR_Y, PASS_Z0 - 0.2))
	Build.static_box(self, Vector3(PASS_X1 - PASS_X0, 6.0, 0.4), Vector3(hm, FLOOR_Y, PASS_Z1 + 0.2))
	var hx := (PASS_X1 + HALL_X1) * 0.5
	Build.static_box(self, Vector3(HALL_X1 - PASS_X1 + 1.0, 14.0, 0.6), Vector3(hx, DEEP_Y, HALL_Z0 - 0.3))
	Build.static_box(self, Vector3(HALL_X1 - PASS_X1 + 1.0, 6.0, 0.6), Vector3(hx, DEEP_Y, HALL_Z1 + 0.3))
	Build.static_box(self, Vector3(0.6, 6.0, HALL_Z1 - HALL_Z0), Vector3(HALL_X1 + 0.3, DEEP_Y, (HALL_Z0 + HALL_Z1) * 0.5))
	Build.static_box(self, Vector3(0.4, 6.0, PASS_Z0 - HALL_Z0), Vector3(PASS_X1 - 0.2, DEEP_Y, (HALL_Z0 + PASS_Z0) * 0.5))
	Build.static_box(self, Vector3(0.4, 6.0, HALL_Z1 - PASS_Z1), Vector3(PASS_X1 - 0.2, DEEP_Y, (PASS_Z1 + HALL_Z1) * 0.5))
	# Light: a cold blue fill, teal from the crystals, a pale glow over the stream.
	for fp in [Vector3(39.0, -5.5, 6.0), Vector3(50.0, -6.5, 4.0), Vector3(55.0, -6.5, 9.0)]:
		var fl := Build.omni(self, fp, Color(0.5, 0.62, 0.92), 1.0, 12.0)
		fl.shadow_enabled = false
	Build.omni(self, CRYSTALS + Vector3(0, 2.2, 1.2), Color(0.35, 0.95, 0.85), 2.2, 10.0).shadow_enabled = false
	Build.omni(self, Vector3(STREAM.x, DEEP_Y + 1.5, -2.0), Color(0.6, 0.85, 1.0), 1.2, 9.0).shadow_enabled = false
	# Chalk arrows down the passage.
	var chalk := Mats.emissive(Color(0.9, 0.95, 1.0), 0.6)
	for i in 4:
		var p := b.lerp(a, 0.15 + i * 0.22) + Vector3(0, 0.03, 0)
		var holder := Node3D.new()
		holder.position = p
		holder.rotation_degrees = Vector3(0, 90, pitch)
		add_child(holder)
		Build.box(holder, Vector3(0.08, 0.02, 0.5), chalk, Vector3(0.17, 0, -0.06), Vector3(0, 40, 0))
		Build.box(holder, Vector3(0.08, 0.02, 0.5), chalk, Vector3(-0.17, 0, -0.06), Vector3(0, -40, 0))
	_build_stream()
	_build_crystals()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	# Stalagmites along the hall's edges and pebbles on its floor.
	var stone := Mats.solid(Color(0.4, 0.4, 0.44), 0.9)
	for cp in [Vector3(56.5, 0, -4.5), Vector3(56.8, 0, 10.5), Vector3(45.5, 0, 11.0), Vector3(54.0, 0, -5.0)]:
		var c: Vector3 = cp
		for k in rng.randi_range(3, 5):
			var h := rng.randf_range(0.7, 2.4)
			var p := c + Vector3(rng.randf_range(-1.0, 1.0), 0, rng.randf_range(-0.8, 0.8))
			p.y = DEEP_Y + h * 0.5 - 0.1
			Build.cyl(self, h * 0.012, h * 0.17, h, stone, p, Vector3(rng.randf_range(-5, 5), 0, rng.randf_range(-5, 5)), 7)
	for i in 70:
		var p := Vector3(rng.randf_range(PASS_X1 + 0.5, HALL_X1 - 0.5), 0, rng.randf_range(HALL_Z0 + 0.5, HALL_Z1 - 0.5))
		if absf(p.x - stream_x(p.z)) < 1.3:
			continue
		p.y = rock_height(p.x, p.z)
		var sc := rng.randf_range(0.08, 0.24)
		RockFactory.place(self, p, Vector3(sc, sc * 0.6, sc), rng.randf_range(0, 360), i % 8, false, Color(0.5, 0.5, 0.55))
	# Wet stalactites along the back wall.
	var icicle := Mats.solid(Color(0.36, 0.32, 0.3), 0.15)
	for i in 16:
		var x := lerpf(PASS_X1 + 1.0, HALL_X1 - 1.0, float(i) / 15.0)
		var h := rng.randf_range(0.5, 1.6)
		Build.cyl(self, h * 0.1, 0.01, h, icicle, Vector3(x, DEEP_Y + 4.2 - h * 0.5, HALL_Z0 - 0.9 - rng.randf_range(0, 0.5)), Vector3.ZERO, 6)
	Interactable.make(self, "", "Sloping passage", b.lerp(a, 0.25), 2.5,
		"A smooth tongue of rock slopes down from the cavern floor into the dark. Cold air flows up it. Gentle enough to drive.", false).scan_range = 14.0
	Interactable.make(self, "deep_crystals", "Crystal cluster", CRYSTALS + Vector3(0.5, 0, 1.6), 2.2,
		"Six-sided crystals as long as my arm, glowing teal. They grew in still water, very slowly, a long time ago.")
	Interactable.make(self, "ice_stream", "Underground river", STREAM + Vector3(stream_x(STREAM.z) - STREAM.x + 1.6, 0, 0), 2.2,
		"Running water, cold and clear, falling out of the back wall and sliding away into a sink at the far end. The seep above drains down to this.")


## The underground river: dark clear water in its channel with a fast moving surface,
## a small waterfall where it leaves the back wall and a dark sink where it goes under.
func _build_stream() -> void:
	var ice := Mats.glass(Color(0.16, 0.32, 0.42), 0.85)
	ice.roughness = 0.02
	ice.emission_enabled = true
	ice.emission = Color(0.08, 0.2, 0.3)
	ice.emission_energy_multiplier = 0.4
	_melt_mat = Mats.beam(Color(0.75, 0.92, 1.0), 0.3)
	_melt_mat.uv1_scale = Vector3(1, 6, 1)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mt := SurfaceTool.new()
	mt.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 48
	for i in n:
		var z0 := lerpf(HALL_Z0 - 0.2, HALL_Z1 + 0.2, float(i) / n)
		var z1 := lerpf(HALL_Z0 - 0.2, HALL_Z1 + 0.2, float(i + 1) / n)
		var y := DEEP_Y - 0.1
		var q := [Vector3(stream_x(z0) - 0.95, y, z0), Vector3(stream_x(z0) + 0.95, y, z0),
			Vector3(stream_x(z1) - 0.95, y, z1), Vector3(stream_x(z1) + 0.95, y, z1)]
		for v in [q[0], q[2], q[1], q[1], q[2], q[3]]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
		var v0 := float(i) / n
		var v1 := float(i + 1) / n
		var m := [Vector3(stream_x(z0) - 0.8, y + 0.02, z0), Vector3(stream_x(z0) + 0.8, y + 0.02, z0),
			Vector3(stream_x(z1) - 0.8, y + 0.02, z1), Vector3(stream_x(z1) + 0.8, y + 0.02, z1)]
		var uv := [Vector2(0, v0), Vector2(1, v0), Vector2(0, v1), Vector2(1, v1)]
		for k in [0, 2, 1, 1, 2, 3]:
			mt.set_normal(Vector3.UP)
			mt.set_uv(uv[k])
			mt.add_vertex(m[k])
	var mi := MeshInstance3D.new()
	mi.name = "River"
	mi.mesh = st.commit()
	mi.material_override = ice
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var tex := NoiseTexture2D.new()
	var nz := FastNoiseLite.new()
	nz.frequency = 0.06
	tex.noise = nz
	tex.seamless = true
	tex.width = 64
	tex.height = 64
	_melt_mat.albedo_texture = tex
	var melt := MeshInstance3D.new()
	melt.name = "RiverSurface"
	melt.mesh = mt.commit()
	melt.material_override = _melt_mat
	melt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(melt)
	# Waterfall out of a crack in the back wall.
	var top := stream_x(HALL_Z0)
	_fall_mat = Mats.beam(Color(0.7, 0.88, 1.0), 0.4)
	_fall_mat.albedo_texture = tex
	_fall_mat.uv1_scale = Vector3(1, 3, 1)
	var fall := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.1, 3.4)
	fall.mesh = q
	fall.material_override = _fall_mat
	fall.position = Vector3(top, DEEP_Y + 1.6, HALL_Z0 - 0.5)
	fall.rotation_degrees = Vector3(-18, 0, 0)
	fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fall)
	RockFactory.place(self, Vector3(top, DEEP_Y + 3.4, HALL_Z0 - 1.1), Vector3(2.2, 0.6, 1.4), 30.0, 3, false, Color(0.4, 0.38, 0.4))
	var spray := Build.dust_particles(18 if not Settings.reduced_motion else 6, Vector3(0.5, 0.1, 0.3), Color(0.85, 0.95, 1.0, 0.35), 0.12, 0.3)
	spray.position = Vector3(top, DEEP_Y + 0.05, HALL_Z0 + 0.1)
	spray.direction = Vector3(0, 1, 0.4)
	spray.gravity = Vector3(0, -1.5, 0)
	add_child(spray)
	# The sink: a dark hole at the south edge where the stream disappears.
	var sink := Build.cyl(self, 1.1, 0.9, 0.05, Mats.solid(Color(0.02, 0.03, 0.05), 1.0), Vector3(stream_x(HALL_Z1), DEEP_Y - 0.08, HALL_Z1 + 0.4), Vector3.ZERO, 16)
	sink.scale = Vector3(1.0, 1.0, 0.7)
	# Wet, dark stones along both banks.
	var rime := Mats.solid(Color(0.24, 0.22, 0.22), 0.15)
	for i in 40:
		var z := lerpf(HALL_Z0 + 0.3, HALL_Z1 - 0.3, float(i) / 39.0)
		var side := -1.0 if i % 2 == 0 else 1.0
		var p := Vector3(stream_x(z) + side * (0.92 + fmod(i * 0.37, 0.12)), rock_height(stream_x(z) + side * 0.95, z) + 0.01, z)
		Build.box(self, Vector3(0.14, 0.03, 0.42), rime, p, Vector3(0, fmod(i * 23.0, 30.0) - 15.0, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Teal crystal clusters: the big one by the back wall and smaller ones around the hall.
func _build_crystals() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6061
	var clusters := [[CRYSTALS, 1.0], [Vector3(55.5, DEEP_Y, -3.0), 0.7], [Vector3(57.0, DEEP_Y, 5.5), 0.6],
		[Vector3(45.0, DEEP_Y, -5.0), 0.55], [Vector3(46.5, DEEP_Y, 10.8), 0.5], [Vector3(41.0, -8.3, 3.6), 0.4]]
	for ci in clusters.size():
		var c: Vector3 = clusters[ci][0]
		var big: float = clusters[ci][1]
		var mat := Mats.glass(Color(0.45, 0.95, 0.88), 0.8)
		mat.emission_enabled = true
		mat.emission = Color(0.2, 0.85, 0.75)
		mat.emission_energy_multiplier = 1.1
		mat.roughness = 0.1
		_crystal_mats.append(mat)
		var core := Mats.emissive(Color(0.6, 1.0, 0.95), 1.6)
		for k in int(5 + big * 8):
			var h := rng.randf_range(0.5, 2.2) * big + 0.3
			var r := h * rng.randf_range(0.1, 0.16)
			var tilt := Vector3(rng.randf_range(-35, 35), rng.randf_range(0, 360), rng.randf_range(-35, 35))
			if k == 0:
				h = 2.6 * big + 0.4
				r = h * 0.14
				tilt = Vector3(-8, 15, 6)
			var holder := Node3D.new()
			holder.position = c + Vector3(rng.randf_range(-0.9, 0.9) * big, 0.05, rng.randf_range(-0.7, 0.7) * big)
			holder.rotation_degrees = tilt
			add_child(holder)
			var body := Build.cyl(holder, r, r, h, mat, Vector3(0, h * 0.5, 0), Vector3.ZERO, 6)
			body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			Build.cyl(holder, 0.0, r * 0.98, r * 2.0, mat, Vector3(0, h + r, 0), Vector3.ZERO, 6).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			Build.cyl(holder, r * 0.35, r * 0.35, h * 0.9, core, Vector3(0, h * 0.5, 0), Vector3.ZERO, 6).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# A dark ore seam in the rock behind the big cluster (later chapter).
		if ci == 0:
			var seam := Mats.solid(Color(0.16, 0.2, 0.17), 0.4, 0.6)
			for s in 5:
				Build.box(self, Vector3(1.2, 0.18, 0.3), seam, c + Vector3(-1.5 + s * 0.8, 1.2 + sin(s) * 0.3, -1.3), Vector3(0, 0, 10 - s * 6))
