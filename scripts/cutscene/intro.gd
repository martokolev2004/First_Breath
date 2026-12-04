extends Node3D
## Opening: a short in-engine shot of the lander descending through a dust-filled sky,
## navigation warnings, a hard landing, then darkness. Skippable at any time.
## Skipping or finishing both emit `finished` exactly once.

signal finished

var _done := false
var _ship: Node3D
var _cam: Camera3D
var _thrust_mat: StandardMaterial3D
var _thrust_light: OmniLight3D
var _streaks: CPUParticles3D
var _canvas: CanvasLayer
var _warn_box: VBoxContainer
var _flash: ColorRect
var _black: ColorRect
var _caption: Label
var _skip_hint: Label
var _t := 0.0
var _shake := 0.0
var _rng := RandomNumberGenerator.new()
var _wobble := 1.0


func _ready() -> void:
	_build()
	_run()


func _build() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.25, 0.14, 0.1)
	sm.sky_horizon_color = Color(0.7, 0.42, 0.25)
	sm.ground_bottom_color = Color(0.2, 0.12, 0.08)
	sm.ground_horizon_color = Color(0.6, 0.38, 0.24)
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.5, 0.4)
	env.ambient_light_energy = 0.5
	env.fog_enabled = true
	env.fog_light_color = Color(0.62, 0.4, 0.26)
	env.fog_density = 0.02
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 40, 0)
	sun.light_color = Color(1.0, 0.7, 0.5)
	sun.light_energy = 0.7
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(6000, 6000)
	ground.mesh = pm
	ground.material_override = Mats.solid(Color(0.55, 0.37, 0.26), 1.0)
	add_child(ground)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 40:
		var p := Vector3(rng.randf_range(-120, 120), 0, rng.randf_range(-160, 60))
		var s := rng.randf_range(2.0, 7.0)
		RockFactory.place(self, p, Vector3(s, s * 0.8, s), rng.randf_range(0, 360), i % 8, false)
	_ship = Node3D.new()
	add_child(_ship)
	ShipModel.build(_ship, false, false)
	_thrust_mat = Mats.emissive(Color(1.0, 0.6, 0.25), 3.0)
	for x in [-6.0, 7.0]:
		Build.cyl(_ship, 0.9, 0.2, 3.5, _thrust_mat, Vector3(x, -1.0, 0), Vector3(180, 0, 0), 12)
	_thrust_light = Build.omni(_ship, Vector3(0, -2.5, 0), Color(1.0, 0.6, 0.3), 3.0, 30.0)
	_streaks = CPUParticles3D.new()
	_streaks.amount = 180 if not Settings.reduced_motion else 60
	_streaks.lifetime = 1.2
	_streaks.local_coords = false
	_streaks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_streaks.emission_box_extents = Vector3(40, 10, 40)
	_streaks.direction = Vector3(0.2, 1, 0)
	_streaks.spread = 5.0
	_streaks.gravity = Vector3.ZERO
	_streaks.initial_velocity_min = 40.0
	_streaks.initial_velocity_max = 60.0
	var q := QuadMesh.new()
	q.size = Vector2(0.12, 2.5)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	qm.albedo_color = Color(0.9, 0.7, 0.5, 0.35)
	q.material = qm
	_streaks.mesh = q
	add_child(_streaks)
	_cam = Camera3D.new()
	_cam.fov = 55.0
	_cam.far = 1500.0
	add_child(_cam)
	_cam.make_current()
	_ship.position = Vector3(0, 220, -40)
	_ship.rotation_degrees = Vector3(0, 30, -8)

	_canvas = CanvasLayer.new()
	_canvas.layer = 5
	add_child(_canvas)
	_flash = ColorRect.new()
	_flash.color = Color(1, 0.25, 0.15, 0)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_flash)
	_warn_box = VBoxContainer.new()
	_warn_box.position = Vector2(48, 48)
	_canvas.add_child(_warn_box)
	_black = ColorRect.new()
	_black.color = Color(0, 0, 0, 1)
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_black)
	_caption = Label.new()
	_caption.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.add_theme_font_size_override("font_size", 26)
	_caption.add_theme_color_override("font_color", Color(0.95, 0.85, 0.7))
	_caption.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_caption.grow_vertical = Control.GROW_DIRECTION_BOTH
	_canvas.add_child(_caption)
	_skip_hint = Label.new()
	_skip_hint.text = "[Space / Enter / Esc] Skip"
	_skip_hint.add_theme_color_override("font_color", Color(1.0, 0.75, 0.35))
	_skip_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip_hint.position += Vector2(-260, -48)
	_canvas.add_child(_skip_hint)


func _wait(sec: float) -> bool:
	await get_tree().create_timer(sec).timeout
	return not _done


func _warn(text: String) -> void:
	var l := Label.new()
	l.text = "WARNING — " + text
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color(1.0, 0.45, 0.3))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 6)
	_warn_box.add_child(l)
	Audio.play("alarm", -4.0)
	if not Settings.reduced_flashes:
		var tw := create_tween()
		tw.tween_property(_flash, "color:a", 0.22, 0.08)
		tw.tween_property(_flash, "color:a", 0.0, 0.35)
	else:
		_flash.color.a = 0.08


func _run() -> void:
	_caption.text = "Halcyon-3 · settlement lander\nAtmospheric entry"
	if not await _wait(1.6):
		return
	var tw := create_tween()
	tw.tween_property(_black, "color:a", 0.0, 1.2)
	tw.parallel().tween_property(_caption, "modulate:a", 0.0, 1.2)
	var fall := create_tween()
	fall.tween_property(_ship, "position", Vector3(6, 26, -16), 8.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	if not await _wait(1.8):
		return
	_warn("NAVIGATION: STAR FIX LOST")
	if not await _wait(1.8):
		return
	_warn("DUST DENSITY: EXTREME")
	_wobble = 2.5
	if not await _wait(1.6):
		return
	_warn("ALTIMETER: NO RETURN")
	if not await _wait(1.4):
		return
	_warn("BRACE FOR IMPACT")
	_shake = 0.6
	if not await _wait(1.9):
		return
	# Impact.
	_ship.position = Vector3(6, 3.5, -16)
	_ship.rotation_degrees = Vector3(4, 30, -10)
	_shake = 2.5
	Audio.play("impact")
	if Settings.reduced_flashes:
		_black.color = Color(0, 0, 0, 0.0)
		var dark := create_tween()
		dark.tween_property(_black, "color:a", 1.0, 0.6)
	else:
		_flash.color = Color(1.0, 0.9, 0.8, 1.0)
		var wf := create_tween()
		wf.tween_property(_flash, "color:a", 0.0, 0.5)
		wf.tween_callback(func() -> void: _black.color.a = 1.0)
	_thrust_mat.emission_energy_multiplier = 0.0
	_thrust_light.light_energy = 0.0
	if not await _wait(1.3):
		return
	_black.color.a = 1.0
	for c in _warn_box.get_children():
		c.queue_free()
	_caption.modulate.a = 1.0
	_caption.text = "..."
	if not await _wait(1.4):
		return
	_caption.text = "EMERGENCY POWER: 3%\nEXPLORER UNIT E-1: REBOOT"
	Audio.play("beep")
	if not await _wait(2.2):
		return
	_finish()


func _process(delta: float) -> void:
	_t += delta
	_shake = maxf(_shake - delta * 1.2, 0.0)
	var wob := 0.0 if Settings.reduced_motion else _wobble
	_ship.rotation_degrees.z = -8.0 + sin(_t * 3.1) * 2.0 * wob
	_ship.rotation_degrees.x = sin(_t * 2.3) * 1.5 * wob
	_thrust_mat.emission_energy_multiplier = (2.5 + sin(_t * 40.0) * 0.8) if _shake < 2.0 else 0.0
	_streaks.position = _ship.position
	var off := Vector3.ZERO
	if not Settings.reduced_motion:
		off = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), 0) * _shake * 0.5
	var cam_pos := _ship.position + Vector3(26, 9, 30)
	_cam.global_position = cam_pos + off
	_cam.look_at(_ship.position + Vector3(0, 2, 0) + off * 0.5, Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("cutscene_skip"):
		get_viewport().set_input_as_handled()
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	finished.emit()
