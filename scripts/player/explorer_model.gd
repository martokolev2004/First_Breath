class_name ExplorerModel
extends Node3D
## E-1: a small tracked explorer with a rounded ivory-and-copper body, asymmetric lenses,
## folding arms and a visible sample compartment. Faces -Z. All animation is procedural.

const IVORY := Color(0.92, 0.88, 0.79)
const COPPER := Color(0.76, 0.44, 0.22)
const DARK := Color(0.17, 0.16, 0.16)
const LENS := Color(0.5, 0.95, 1.0)

const TRACK_STRAIGHT := 0.72
const TRACK_R := 0.15
const TRACK_YC := 0.17
const CLEATS := 14

var body_pivot: Node3D
var head_yaw: Node3D
var head_pitch: Node3D
var headlamp: SpotLight3D
var dust: CPUParticles3D
var outdoor := false

var _iris_big: MeshInstance3D
var _iris_small: MeshInstance3D
var _iris_mat: StandardMaterial3D
var _compartment_mat: StandardMaterial3D
var _cleats_l: Array[MeshInstance3D] = []
var _cleats_r: Array[MeshInstance3D] = []
var _arms: Array[Dictionary] = []
var _phase_l := 0.0
var _phase_r := 0.0
var _perimeter := 0.0
var _lean := Vector2.ZERO
var _prev_speed := 0.0
var _look_target: Variant = null
var _head := Vector2.ZERO  # yaw, pitch (radians)
var _idle_t := 0.0
var _expr := Vector3.ZERO  # extra head pitch, yaw, roll from expressions
var _arm_target := 0.0
var _arm := 0.0
var _climb_target := 0.0
var _climb := 0.0
var _reach_target := 0.0  # climbing: +1 left arm up, -1 right arm up
var _reach := 0.0
var _focus := 1.0
var _grip := 0.0
var _boot := 1.0
var _sampling := false


func _ready() -> void:
	_perimeter = 2.0 * TRACK_STRAIGHT + TAU * TRACK_R
	var ivory := Mats.solid(IVORY, 0.42, 0.05)
	var copper := Mats.solid(COPPER, 0.32, 0.65)
	var dark := Mats.solid(DARK, 0.85)
	var cleat_mat := Mats.solid(Color(0.24, 0.22, 0.21), 0.9)

	for side in [-1.0, 1.0]:
		var x: float = 0.34 * side
		Build.box(self, Vector3(0.2, 0.22, TRACK_STRAIGHT), dark, Vector3(x, TRACK_YC, 0))
		for zc in [-TRACK_STRAIGHT * 0.5, TRACK_STRAIGHT * 0.5]:
			Build.cyl(self, TRACK_R * 0.85, TRACK_R * 0.85, 0.215, copper, Vector3(x, TRACK_YC, zc), Vector3(0, 0, 90), 12)
		Build.cyl(self, 0.07, 0.07, 0.22, copper, Vector3(x, TRACK_YC, 0), Vector3(0, 0, 90), 10)
		var arr: Array[MeshInstance3D] = []
		for i in CLEATS:
			arr.append(Build.box(self, Vector3(0.235, 0.035, 0.075), cleat_mat, Vector3(x, 0, 0)))
		if side < 0.0:
			_cleats_l = arr
		else:
			_cleats_r = arr

	body_pivot = Node3D.new()
	body_pivot.name = "Body"
	body_pivot.position = Vector3(0, 0.3, 0)
	add_child(body_pivot)
	Build.box(body_pivot, Vector3(0.52, 0.12, 0.78), copper, Vector3(0, 0.0, 0))
	Build.sphere(body_pivot, 0.4, ivory, Vector3(0, 0.32, 0.02), Vector3(1.0, 0.78, 1.1), 20)
	Build.torus(body_pivot, 0.37, 0.43, copper, Vector3(0, 0.27, 0.02), Vector3.ZERO, Vector3(1.04, 0.6, 1.14))
	# Sample compartment on the back, with a little window.
	Build.box(body_pivot, Vector3(0.32, 0.24, 0.12), copper, Vector3(0, 0.33, 0.44))
	_compartment_mat = Mats.emissive(Color(0.3, 0.85, 0.75), 0.35)
	Build.box(body_pivot, Vector3(0.22, 0.14, 0.03), _compartment_mat, Vector3(0, 0.34, 0.505))
	Build.box(body_pivot, Vector3(0.04, 0.04, 0.03), Mats.emissive(Color(1.0, 0.6, 0.2), 1.2), Vector3(0.12, 0.42, 0.505))

	# Neck and head.
	Build.cyl(body_pivot, 0.05, 0.07, 0.24, dark, Vector3(0, 0.66, -0.06))
	head_yaw = Node3D.new()
	head_yaw.position = Vector3(0, 0.78, -0.06)
	body_pivot.add_child(head_yaw)
	head_pitch = Node3D.new()
	head_yaw.add_child(head_pitch)
	Build.sphere(head_pitch, 0.2, ivory, Vector3(0, 0.08, 0), Vector3(1.35, 0.82, 1.0), 18)
	Build.box(head_pitch, Vector3(0.42, 0.04, 0.1), copper, Vector3(0, 0.22, -0.1), Vector3(-12, 0, 0))
	# Asymmetric lenses: one big, one small.
	Build.cyl(head_pitch, 0.105, 0.115, 0.12, dark, Vector3(-0.11, 0.09, -0.17), Vector3(90, 0, 0), 18)
	Build.cyl(head_pitch, 0.065, 0.072, 0.1, dark, Vector3(0.14, 0.11, -0.16), Vector3(90, 0, 0), 14)
	_iris_mat = Mats.emissive(LENS, 2.2)
	_iris_big = Build.cyl(head_pitch, 0.06, 0.06, 0.02, _iris_mat, Vector3(-0.11, 0.09, -0.235), Vector3(90, 0, 0), 16)
	_iris_small = Build.cyl(head_pitch, 0.034, 0.034, 0.02, _iris_mat, Vector3(0.14, 0.11, -0.215), Vector3(90, 0, 0), 12)
	Build.torus(head_pitch, 0.1, 0.12, copper, Vector3(-0.11, 0.09, -0.225), Vector3(90, 0, 0), Vector3(1, 1, 1))
	# Whip antenna.
	Build.cyl(head_pitch, 0.008, 0.012, 0.32, dark, Vector3(0.18, 0.32, 0.08), Vector3(0, 0, -12), 6)
	Build.sphere(head_pitch, 0.025, Mats.emissive(Color(1.0, 0.55, 0.2), 1.5), Vector3(0.21, 0.48, 0.08), Vector3.ONE, 8)
	headlamp = SpotLight3D.new()
	headlamp.position = Vector3(0.0, 0.05, -0.22)
	headlamp.rotation_degrees = Vector3(-14, 0, 0)
	headlamp.light_color = Color(0.85, 0.95, 1.0)
	headlamp.light_energy = 1.0
	headlamp.spot_range = 10.0
	headlamp.spot_angle = 32.0
	head_pitch.add_child(headlamp)

	# Folding arms.
	for side in [-1.0, 1.0]:
		var shoulder := Node3D.new()
		shoulder.position = Vector3(0.43 * side, 0.36, -0.06)
		body_pivot.add_child(shoulder)
		Build.sphere(shoulder, 0.06, copper, Vector3.ZERO, Vector3.ONE, 10)
		Build.box(shoulder, Vector3(0.07, 0.07, 0.3), ivory, Vector3(0, 0, -0.15))
		var elbow := Node3D.new()
		elbow.position = Vector3(0, 0, -0.3)
		shoulder.add_child(elbow)
		Build.sphere(elbow, 0.045, copper, Vector3.ZERO, Vector3.ONE, 8)
		Build.box(elbow, Vector3(0.06, 0.06, 0.26), dark, Vector3(0, 0, -0.13))
		var wrist := Node3D.new()
		wrist.position = Vector3(0, 0, -0.27)
		elbow.add_child(wrist)
		var f1 := Node3D.new()
		var f2 := Node3D.new()
		wrist.add_child(f1)
		wrist.add_child(f2)
		Build.box(f1, Vector3(0.02, 0.05, 0.1), copper, Vector3(0.03, 0, -0.05))
		Build.box(f2, Vector3(0.02, 0.05, 0.1), copper, Vector3(-0.03, 0, -0.05))
		_arms.append({"shoulder": shoulder, "elbow": elbow, "wrist": wrist, "f1": f1, "f2": f2, "side": side})

	dust = Build.dust_particles(28, Vector3(0.3, 0.05, 0.1), Color(0.72, 0.56, 0.42, 0.5), 0.6, 0.35)
	dust.position = Vector3(0, 0.08, 0.5)
	dust.lifetime = 1.4
	dust.preprocess = 0.0
	dust.direction = Vector3(0, 0.6, 1)
	dust.spread = 35.0
	dust.gravity = Vector3(0, 0.15, 0)
	dust.emitting = false
	add_child(dust)
	_apply_arms()
	_place_cleats()


# --------------------------------------------------------------- per frame

func update_motion(speed: float, turn: float, delta: float) -> void:
	_phase_l += (speed - turn * 0.34) * delta
	_phase_r += (speed + turn * 0.34) * delta
	_place_cleats()
	var accel := (speed - _prev_speed) / maxf(delta, 0.001)
	_prev_speed = speed
	var k := 0.4 if Settings.reduced_motion else 1.0
	var target := Vector2(clampf(accel * 0.018, -0.12, 0.12), clampf(-turn * speed * 0.045, -0.12, 0.12)) * k
	_lean = _lean.lerp(target, 1.0 - exp(-delta * 6.0))
	body_pivot.rotation.x = _lean.x + _climb * deg_to_rad(-12.0)
	body_pivot.rotation.z = _lean.y
	# Slight engine vibration while moving.
	body_pivot.position.y = 0.3 + (0.0 if Settings.reduced_motion else sin(Time.get_ticks_msec() * 0.05) * 0.004 * minf(absf(speed), 1.0))
	dust.emitting = outdoor and absf(speed) > 0.7


func _process(delta: float) -> void:
	_idle_t += delta
	# Head: look at the focused target, otherwise idle curiosity.
	var want := Vector2.ZERO
	if _look_target != null:
		var local := to_local(_look_target as Vector3) - head_yaw.position - body_pivot.position
		var yaw := atan2(-local.x, -local.z)
		var pitch := atan2(local.y, Vector2(local.x, local.z).length())
		want = Vector2(clampf(yaw, -1.1, 1.1), clampf(pitch, -0.5, 0.6))
	else:
		var amt := 0.3 if Settings.reduced_motion else 1.0
		want = Vector2(sin(_idle_t * 0.37) * 0.35 + sin(_idle_t * 1.3) * 0.05, sin(_idle_t * 0.23) * 0.08) * amt
	_head = _head.lerp(want, 1.0 - exp(-delta * 4.0))
	head_yaw.rotation.y = _head.x + _expr.y
	head_pitch.rotation.x = _head.y + _expr.x
	head_pitch.rotation.z = _expr.z + (0.0 if Settings.reduced_motion else sin(_idle_t * 0.5) * 0.06)
	# Lens focus.
	var f := _focus * _boot
	_iris_big.scale = Vector3(f, 1, f)
	_iris_small.scale = Vector3(f * (0.9 + 0.1 * sin(_idle_t * 2.1)), 1, f)
	_iris_mat.emission_energy_multiplier = 2.2 * _boot
	_focus = lerpf(_focus, 1.0, 1.0 - exp(-delta * 2.0))
	# Arms.
	_arm = move_toward(_arm, _arm_target, delta * 2.6)
	_climb = move_toward(_climb, _climb_target, delta * 3.0)
	_reach = move_toward(_reach, _reach_target, delta * 7.0)
	_apply_arms()


func set_look_target(p: Variant) -> void:
	_look_target = p


func set_compartment_glow(on: bool) -> void:
	_compartment_mat.emission_energy_multiplier = 1.4 if on else 0.35


func _apply_arms() -> void:
	var t := _arm
	var c := _climb
	# Hand over hand: one arm reaches up for the next hold while the other pulls.
	var pump := _reach * 0.45 * c
	for a in _arms:
		var sh: Node3D = a["shoulder"]
		var el: Node3D = a["elbow"]
		var folded_s := deg_to_rad(80.0)
		var folded_e := deg_to_rad(-165.0)
		var deployed_s := deg_to_rad(-12.0)
		var deployed_e := deg_to_rad(-8.0)
		var climb_s := deg_to_rad(65.0) + pump * float(a["side"])
		var climb_e := deg_to_rad(25.0)
		var s := lerpf(folded_s, deployed_s, t)
		var e := lerpf(folded_e, deployed_e, t)
		s = lerpf(s, climb_s, c)
		e = lerpf(e, climb_e, c)
		sh.rotation.x = s
		el.rotation.x = e
		sh.rotation.y = float(a["side"]) * deg_to_rad(10.0) * t
		var open := deg_to_rad(25.0) * (1.0 - _grip)
		(a["f1"] as Node3D).rotation.y = open
		(a["f2"] as Node3D).rotation.y = -open


func _place_cleats() -> void:
	for i in CLEATS:
		var off := float(i) * _perimeter / CLEATS
		_set_cleat(_cleats_l[i], _phase_l + off)
		_set_cleat(_cleats_r[i], _phase_r + off)


func _set_cleat(m: MeshInstance3D, s: float) -> void:
	s = fposmod(s, _perimeter)
	var hl := TRACK_STRAIGHT * 0.5
	var r := TRACK_R
	var y := 0.0
	var z := 0.0
	var ang := 0.0
	if s < TRACK_STRAIGHT:
		y = TRACK_YC + r
		z = hl - s
	elif s < TRACK_STRAIGHT + PI * r:
		var a := (s - TRACK_STRAIGHT) / r
		y = TRACK_YC + r * cos(a)
		z = -hl - r * sin(a)
		ang = a
	elif s < 2.0 * TRACK_STRAIGHT + PI * r:
		y = TRACK_YC - r
		z = -hl + (s - TRACK_STRAIGHT - PI * r)
		ang = PI
	else:
		var a2 := (s - 2.0 * TRACK_STRAIGHT - PI * r) / r
		y = TRACK_YC - r * cos(a2)
		z = hl + r * sin(a2)
		ang = PI + a2
	m.position = Vector3(m.position.x, y, z)
	m.rotation.x = -ang


# ------------------------------------------------------------ expressions

func react(kind: String) -> void:
	var tw := create_tween()
	var k := 0.4 if Settings.reduced_motion else 1.0
	match kind:
		"happy":
			Audio.play("chirp_happy")
			_focus = 1.35
			tw.tween_property(self, "_expr", Vector3(0.35 * k, 0, 0), 0.15)
			tw.tween_property(self, "_expr", Vector3(-0.1 * k, 0, 0), 0.15)
			tw.tween_property(self, "_expr", Vector3(0.2 * k, 0, 0), 0.12)
			tw.tween_property(self, "_expr", Vector3.ZERO, 0.25)
		"fail":
			Audio.play("chirp_sad")
			_focus = 0.6
			tw.tween_property(self, "_expr", Vector3(-0.25 * k, 0.35 * k, 0), 0.12)
			tw.tween_property(self, "_expr", Vector3(-0.25 * k, -0.35 * k, 0), 0.16)
			tw.tween_property(self, "_expr", Vector3(-0.25 * k, 0.2 * k, 0), 0.14)
			tw.tween_property(self, "_expr", Vector3(-0.3 * k, 0, 0), 0.2)
			tw.tween_interval(0.3)
			tw.tween_property(self, "_expr", Vector3.ZERO, 0.4)
		"curious":
			Audio.play("chirp_curious")
			_focus = 1.25
			tw.tween_property(self, "_expr", Vector3(0.1, 0, 0.35 * k), 0.25)
			tw.tween_interval(0.6)
			tw.tween_property(self, "_expr", Vector3.ZERO, 0.35)


func scan_pulse() -> void:
	_focus = 1.5
	var tw := create_tween()
	var k := 0.4 if Settings.reduced_motion else 1.0
	tw.tween_property(self, "_expr", Vector3(0.15, -0.6 * k, 0), 0.25)
	tw.tween_property(self, "_expr", Vector3(0.15, 0.6 * k, 0), 0.5)
	tw.tween_property(self, "_expr", Vector3.ZERO, 0.25)


func deploy_tool(hold := 1.0) -> void:
	_arm_target = 1.0
	Audio.play("servo", -4.0)
	var tw := create_tween()
	tw.tween_interval(0.35)
	tw.tween_property(self, "_grip", 1.0, 0.2)
	tw.tween_interval(hold)
	tw.tween_property(self, "_grip", 0.0, 0.2)
	tw.tween_callback(func() -> void: _arm_target = 0.0)


## Take a sample into a vial: the right arm unfolds holding an empty vial; drips fall
## into it ("drip"), it is dipped and fills fast ("river"), or a shard is clipped into
## it ("crystal"). The vial glows as it seals, the arm folds back and the vial goes
## into the lit compartment on E-1's back. Awaitable; about four seconds.
func sample(kind: String) -> void:
	if _sampling:
		return
	_sampling = true
	var arm: Dictionary = _arms[1]
	var wrist: Node3D = arm["wrist"]
	var vial := Node3D.new()
	vial.position = Vector3(0, -0.02, -0.1)
	vial.scale = Vector3.ONE * 2.2  # big enough to read from the iso camera
	wrist.add_child(vial)
	var glass := Mats.glass(Color(0.85, 0.95, 1.0), 0.35)
	Build.cyl(vial, 0.032, 0.032, 0.12, glass, Vector3.ZERO, Vector3.ZERO, 10).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cap := Build.cyl(vial, 0.036, 0.036, 0.025, Mats.solid(Color(0.85, 0.5, 0.2), 0.5), Vector3(0, 0.072, 0), Vector3.ZERO, 10)
	cap.visible = false
	var col := Color(0.55, 0.8, 1.0) if kind != "crystal" else Color(0.4, 1.0, 0.9)
	var fill_mat := Mats.emissive(col, 0.3)
	fill_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fill_mat.albedo_color = Color(col.r, col.g, col.b, 0.85)
	var fill := Node3D.new()
	fill.position = Vector3(0, -0.055, 0)
	vial.add_child(fill)
	if kind == "crystal":
		Build.box(fill, Vector3(0.025, 0.09, 0.025), fill_mat, Vector3(0, 0.045, 0), Vector3(0, 30, 8))
	else:
		Build.cyl(fill, 0.027, 0.027, 0.1, fill_mat, Vector3(0, 0.05, 0), Vector3.ZERO, 10)
	fill.scale = Vector3(1, 0.01, 1)
	_arm_target = 1.0
	_look_target = null
	Audio.play("servo", -4.0)
	_expr = Vector3(-0.35, 0, 0)  # look down at the vial
	await get_tree().create_timer(0.55).timeout
	_grip = 1.0
	match kind:
		"drip":
			var drops := 4 if not Settings.reduced_motion else 3
			for i in drops:
				await get_tree().create_timer(0.45).timeout
				await _falling_drop(vial, col)
				Audio.play("drip", -4.0, 0.9 + i * 0.07)
				var tw := create_tween()
				tw.tween_property(fill, "scale", Vector3(1, float(i + 1) / drops, 1), 0.2)
		"river":
			var dip := create_tween()
			dip.tween_property(self, "_expr", Vector3(-0.5, 0, 0), 0.3)
			await dip.finished
			Audio.play("drip", -6.0, 0.7)
			var fl := create_tween()
			fl.tween_property(fill, "scale", Vector3.ONE, 0.9)
			await get_tree().create_timer(0.4).timeout
			Audio.play("drip", -8.0, 0.85)
			await fl.finished
		"crystal":
			Audio.play("clunk", -14.0, 2.2)
			await get_tree().create_timer(0.3).timeout
			var cr := create_tween()
			cr.tween_property(fill, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			await cr.finished
	# Seal and glow.
	cap.visible = true
	Audio.play("beep", -8.0, 1.3)
	var glow := create_tween()
	glow.tween_property(fill_mat, "emission_energy_multiplier", 2.4, 0.25)
	glow.tween_property(fill_mat, "emission_energy_multiplier", 1.0, 0.35)
	await glow.finished
	_expr = Vector3.ZERO
	# Into the compartment on the back.
	set_compartment_glow(true)
	_arm_target = 0.0
	Audio.play("servo", -6.0, 0.9)
	var stow := create_tween()
	stow.tween_interval(0.45)
	stow.tween_property(vial, "scale", Vector3.ONE * 0.01, 0.2)
	await stow.finished
	vial.queue_free()
	_grip = 0.0
	Audio.play("confirm", -10.0, 1.2)
	await get_tree().create_timer(0.5).timeout
	set_compartment_glow(false)
	react("happy")
	_sampling = false


## One drop falls from the rock above into the held vial.
func _falling_drop(vial: Node3D, col: Color) -> void:
	var m := Mats.glass(col.lightened(0.3), 0.85)
	var d := Build.sphere(self, 0.045, m, Vector3.ZERO, Vector3(1, 1.5, 1), 8)
	d.top_level = true
	var end := vial.global_position + Vector3(0, 0.13, 0)
	d.global_position = end + Vector3(0, 1.1, 0)
	var tw := create_tween()
	tw.tween_property(d, "global_position", end, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	d.queue_free()


func set_climbing(on: bool) -> void:
	_climb_target = 1.0 if on else 0.0
	_grip = 1.0 if on else 0.0
	if not on:
		_reach_target = 0.0


## Which arm reaches up for the next hold (+1 or -1).
func set_climb_reach(side: float) -> void:
	_reach_target = side


func boot_flicker() -> void:
	## Lenses flicker on, used when the explorer first wakes.
	_boot = 0.0
	var tw := create_tween()
	var flicker := not Settings.reduced_flashes
	if flicker:
		tw.tween_property(self, "_boot", 0.8, 0.08)
		tw.tween_property(self, "_boot", 0.1, 0.1)
		tw.tween_interval(0.25)
		tw.tween_property(self, "_boot", 0.9, 0.08)
		tw.tween_property(self, "_boot", 0.3, 0.12)
	tw.tween_property(self, "_boot", 1.0, 0.6)
	tw.tween_callback(func() -> void: Audio.play("chirp_curious"))
