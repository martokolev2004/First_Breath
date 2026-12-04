class_name IsoCamera
extends Camera3D
## Fixed-angle isometric follow camera (orthographic) with zoom and occlusion handling:
## world objects between the camera and the explorer fade out; if terrain hides the
## explorer, the HUD draws a marker at its position (see occluded_by_terrain).

const DIR := Vector3(1.0, 1.22, 1.0)
const DIST := 90.0
const OCCLUDER_MASK := 4
const TERRAIN_MASK := 16

var target: Node3D
var focus := Vector3.ZERO
var zoom := 22.0
var zoom_min := 12.0
var zoom_max := 44.0
var cinematic := false
var allow_zoom := true
var shake := 0.0
var occluded_by_terrain := false

var _faded: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	projection = PROJECTION_ORTHOGONAL
	near = 1.0
	far = 700.0
	size = zoom


func configure(min_z: float, max_z: float, default_z: float) -> void:
	zoom_min = min_z
	zoom_max = max_z
	zoom = clampf(default_z, min_z, max_z)
	size = zoom


func snap() -> void:
	if target != null:
		focus = target.global_position + Vector3(0, 0.6, 0)
	size = zoom
	_apply()


func _process(delta: float) -> void:
	if not cinematic and target != null and is_instance_valid(target):
		focus = focus.lerp(target.global_position + Vector3(0, 0.6, 0), 1.0 - exp(-delta * 5.0))
	if not cinematic:
		size = lerpf(size, zoom, 1.0 - exp(-delta * 8.0))
	shake = maxf(shake - delta * 2.0, 0.0)
	_apply()
	_update_occlusion()


func _apply() -> void:
	var off := Vector3.ZERO
	if shake > 0.0 and not Settings.reduced_motion:
		off = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * shake * 0.3
	global_position = focus + DIR.normalized() * DIST + off
	look_at(focus + off, Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if not allow_zoom or cinematic:
		return
	if event.is_action_pressed("zoom_in"):
		zoom = clampf(zoom - 2.0, zoom_min, zoom_max)
	elif event.is_action_pressed("zoom_out"):
		zoom = clampf(zoom + 2.0, zoom_min, zoom_max)


func _update_occlusion() -> void:
	if target == null or not is_instance_valid(target) or not is_inside_tree():
		return
	var space := get_world_3d().direct_space_state
	if space == null:
		return
	var from := target.global_position + Vector3(0, 0.7, 0)
	var to := from + DIR.normalized() * (DIST - 2.0)
	var hit_now := {}
	var exclude: Array[RID] = []
	if target is CollisionObject3D:
		exclude.append((target as CollisionObject3D).get_rid())
	for i in 5:
		var q := PhysicsRayQueryParameters3D.create(from, to, OCCLUDER_MASK, exclude)
		var r := space.intersect_ray(q)
		if r.is_empty():
			break
		var col: Object = r["collider"]
		if col != null and col.has_meta("fade_target"):
			var fade: Variant = col.get_meta("fade_target")
			if fade != null and is_instance_valid(fade):
				hit_now[fade] = true
		exclude.append(r["rid"])
	for fobj in _faded.keys():
		if not hit_now.has(fobj) and is_instance_valid(fobj):
			(fobj as Fadeable).set_faded(false)
	for fobj in hit_now.keys():
		(fobj as Fadeable).set_faded(true)
	_faded = hit_now
	var q2 := PhysicsRayQueryParameters3D.create(from, to, TERRAIN_MASK)
	occluded_by_terrain = not space.intersect_ray(q2).is_empty()
