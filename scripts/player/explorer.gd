class_name Explorer
extends CharacterBody3D
## Player controller for E-1. Tracked movement: it turns toward the input direction
## and drives along its facing, so turning has weight. WASD is camera-relative.

signal interact_pressed(target: Interactable)
signal interact_blocked(message: String)
## [E] with nothing in front of E-1: open ground at its feet (free planting).
signal interact_ground(at: Vector2)

const GRAVITY := 18.0
const SPEED := 4.6
const SPEED_INDOOR := 3.0
const RESERVE_FACTOR := 0.4
const TURN_RATE := 3.4
const ACCEL := 6.0
const VERTICAL_REACH := 2.2
const HOP_V := 4.8         # small hop over low things (pipes)
const LOW_MASK := 32       # collision layer of obstacles low enough to hop

var model: ExplorerModel
var camera: Camera3D
var controls_locked := false
var indoor := false
var focus: Interactable
var focus_distance := 0.0
var focus_in_range := false
var focus_vertical := false
var moving_speed := 0.0

var _climbing := false
var speed_factor := 1.0  # set by the world: wading slows E-1, damp motors too
var _stun := 0.0
var _push := Vector3.ZERO
var _hop_cd := 0.0
var _turn := 0.0


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_max_angle = deg_to_rad(40.0)
	floor_snap_length = 0.6
	safe_margin = 0.02
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.15
	col.shape = cap
	col.position = Vector3(0, 0.6, 0)
	add_child(col)
	model = ExplorerModel.new()
	model.name = "Model"
	add_child(model)


func set_indoor(v: bool) -> void:
	indoor = v
	model.outdoor = not v


func set_yaw(yaw: float) -> void:
	rotation = Vector3(0, yaw, 0)


func face(p: Vector3) -> void:
	var d := p - global_position
	d.y = 0
	if d.length() < 0.05:
		return
	var target := atan2(-d.x, -d.z)
	var tw := create_tween()
	tw.tween_property(self, "rotation:y", rotation.y + wrapf(target - rotation.y, -PI, PI), 0.25)


## A low obstacle (a pipe) right ahead, with free space above it: worth a hop.
func _low_ahead(facing: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3(0, 0.2, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + facing * 0.9, LOW_MASK)
	q.exclude = [get_rid()]
	if space.intersect_ray(q).is_empty():
		return false
	var top := from + Vector3(0, 0.55, 0)
	var q2 := PhysicsRayQueryParameters3D.create(top, top + facing * 0.9, 1)
	q2.exclude = [get_rid()]
	return space.intersect_ray(q2).is_empty()


## Knocked back (e.g. a short circuit): no control for a moment, sliding along push.
func knock(push: Vector3, secs: float) -> void:
	_push = push
	_stun = secs


func is_climbing() -> bool:
	return _climbing


func _physics_process(delta: float) -> void:
	if _climbing:
		model.update_motion(0.0, 0.0, delta)
		return
	var input := Vector2.ZERO
	_stun = maxf(_stun - delta, 0.0)
	if not controls_locked and _stun <= 0.0:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := Vector3.ZERO
	if input.length() > 0.05 and camera != null:
		var fwd := -camera.global_basis.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		var right := camera.global_basis.x
		right.y = 0.0
		right = right.normalized()
		dir = (right * input.x - fwd * input.y)
		if dir.length() > 1.0:
			dir = dir.normalized()

	var max_speed := (SPEED_INDOOR if indoor else SPEED) * speed_factor
	if GameState.in_reserve():
		max_speed *= RESERVE_FACTOR
	var target_speed := 0.0
	var turn := 0.0
	if dir.length() > 0.05:
		var target_yaw := atan2(-dir.x, -dir.z)
		var diff := wrapf(target_yaw - rotation.y, -PI, PI)
		var step := clampf(diff, -TURN_RATE * delta, TURN_RATE * delta)
		rotation.y += step
		turn = step / maxf(delta, 0.0001)
		var align := clampf(cos(diff), 0.0, 1.0)
		target_speed = max_speed * dir.length() * maxf(align, 0.12)
	_turn = lerpf(_turn, turn, 1.0 - exp(-delta * 10.0))
	moving_speed = move_toward(moving_speed, target_speed, ACCEL * delta)
	var facing := -global_basis.z
	facing.y = 0.0
	facing = facing.normalized()
	velocity.x = facing.x * moving_speed
	velocity.z = facing.z * moving_speed
	if _stun > 0.0:
		velocity.x = _push.x
		velocity.z = _push.z
		moving_speed = 0.0
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = -0.5
	_hop_cd = maxf(_hop_cd - delta, 0.0)
	if is_on_floor() and _hop_cd <= 0.0 and moving_speed > 1.0 and not indoor and _low_ahead(facing):
		velocity.y = HOP_V
		_hop_cd = 0.7
		Audio.play("servo", -6.0, 1.5)
	move_and_slide()
	var real_speed := Vector2(get_real_velocity().x, get_real_velocity().z).length()
	if real_speed < moving_speed - 0.5:
		moving_speed = maxf(real_speed, 0.0)
	model.update_motion(moving_speed, _turn, delta)
	_drain(delta)
	_update_focus()
	if not controls_locked and Input.is_action_just_pressed("interact"):
		if focus != null and focus_in_range:
			interact_pressed.emit(focus)
		elif focus != null and focus_vertical:
			interact_blocked.emit("%s is out of reach from down here." % focus.display_name)
		elif focus != null:
			interact_blocked.emit("Move closer to %s (%.1f m)." % [focus.display_name, focus_distance])
		elif not indoor:
			interact_ground.emit(Vector2(global_position.x, global_position.z))
		else:
			interact_blocked.emit("Nothing to use here.")


func _drain(delta: float) -> void:
	if not GameState.active:
		return
	var rate := 0.01 if not indoor else 0.0
	if moving_speed > 0.3:
		rate = 0.03 if indoor else 0.1
	if GameState.env_drain > 1.0:
		# Cold places (the cavity): driving costs as much as outside, times the cold factor.
		rate = (0.1 if moving_speed > 0.3 else 0.01) * GameState.env_drain
	GameState.drain(rate * delta)


func _update_focus() -> void:
	var best: Interactable = null
	var best_score := INF
	var best_d := 0.0
	var best_dy := 0.0
	var facing := -global_basis.z
	for n in get_tree().get_nodes_in_group("interactables"):
		var it := n as Interactable
		if it == null or not it.is_visible_in_tree():
			continue
		var d := it.global_position - global_position
		var dy := absf(d.y)
		d.y = 0.0
		var dist := d.length()
		if dist > it.radius + 3.0:
			continue
		var score := dist + it.focus_bias
		if dist > 0.05:
			score -= facing.dot(d / dist) * 0.6
		if dy > VERTICAL_REACH:
			score += 50.0
		if score < best_score:
			best_score = score
			best = it
			best_d = dist
			best_dy = dy
	if best != focus:
		if focus != null and is_instance_valid(focus):
			focus.set_focused(false)
		focus = best
		if focus != null:
			focus.set_focused(true)
	if focus != null:
		focus_distance = best_d
		focus_vertical = best_dy > VERTICAL_REACH
		focus_in_range = best_d <= focus.radius and not focus_vertical
		model.set_look_target(focus.global_position + Vector3(0, 0.6, 0))
	else:
		focus_in_range = false
		focus_vertical = false
		model.set_look_target(null)


## Plays an authored climb along a path of points (grip -> face -> edge -> top).
func climb(points: Array, end_yaw: float) -> void:
	_climbing = true
	velocity = Vector3.ZERO
	moving_speed = 0.0
	if focus != null:
		focus.set_focused(false)
		focus = null
	var tw := create_tween()
	tw.tween_property(self, "rotation:y", rotation.y + wrapf(end_yaw - rotation.y, -PI, PI), 0.3)
	model.set_climbing(true)
	Audio.play("servo", -2.0, 0.9)
	var side := 1.0
	var from := global_position
	var prev_wall := false
	for i in points.size():
		var p: Vector3 = points[i]
		var d := p - from
		var flat := Vector2(d.x, d.z).length()
		var wall := absf(d.y) > 0.6 and absf(d.y) > flat * 1.5
		if wall:
			# On the rock face: hold by hold, one arm reaching while the other pulls, a beat
			# of hanging between each, a little sway from side to side.
			var steps := maxi(int(ceil(absf(d.y) / 0.5)), 2)
			var across := Vector3(cos(end_yaw), 0, -sin(end_yaw))
			for k in steps:
				var f := float(k + 1) / float(steps)
				var q := from.lerp(p, f) + across * (0.05 * side if k < steps - 1 else 0.0)
				var s := side
				tw.tween_callback(func() -> void: model.set_climb_reach(s))
				tw.tween_interval(0.12)  # the hand finds the hold
				tw.tween_property(self, "global_position", q, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				tw.tween_callback(func() -> void: Audio.play("clunk", -14.0, randf_range(1.3, 1.6)))
				tw.tween_interval(0.08)
				side = -side
		elif i == points.size() - 1:
			# Off the wall onto flat ground: a short, settling step.
			tw.tween_property(self, "global_position", p, clampf(d.length() * 0.6, 0.3, 0.8)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		elif prev_wall:
			# Over the lip: both arms pull, the body rises a little and rolls forward onto the top.
			tw.tween_callback(func() -> void: model.set_climb_reach(0.0))
			tw.tween_interval(0.15)
			tw.tween_property(self, "global_position", Vector3(from.x, maxf(from.y, p.y) + 0.2, from.z), 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(self, "global_position", p, 0.45).set_trans(Tween.TRANS_SINE)
			tw.tween_callback(func() -> void: Audio.play("clunk", -8.0, 1.2))
		else:
			# Up to the face, or from the top down to the first hold.
			tw.tween_property(self, "global_position", p, clampf(d.length() * 0.6, 0.35, 1.0)).set_trans(Tween.TRANS_SINE)
			tw.tween_callback(func() -> void: Audio.play("clunk", -10.0, 1.4))
		from = p
		prev_wall = wall
	await tw.finished
	model.set_climbing(false)
	_climbing = false
	velocity = Vector3.ZERO
