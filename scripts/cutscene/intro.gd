extends Node3D
## Opening, in five short shots (about 35 s, skippable at any time):
##   0. Separation: the colony ship MERIDIAN in high orbit, its colonists asleep; the
##      settlement lander unclamps from its belly, drops clear and lights its engines.
##   1. Space: the lander drifts toward a rust-coloured world under a field of stars.
##   2. Entry: plasma glow around the nose as it hits the atmosphere.
##   3. Storm: descent through a dust storm over the real valley, with warnings.
##   4. Touchdown: the lander hits, skids along the trench to where the game starts,
##      dust bursts up, then darkness and the reboot text.
## Skipping or finishing both emit `finished` exactly once.

signal finished

const SKID_DIR := Vector3(0.815, 0.0, 0.58)  # direction the ship slides in, from the skid trench
const SKID_SIDE := Vector3(-0.58, 0.0, 0.815)  # horizontal, square to the trench
const TOUCHDOWN := 1.8
const SKID_TIME := 2.4

var _done := false
var _stage := ""
var _ship: Node3D
var _cam: Camera3D
var _env_space: Environment
var _env_entry: Environment
var _env_storm: Environment
var _we: WorldEnvironment
var _sun: DirectionalLight3D
var _space_root: Node3D
var _storm_root: Node3D
var _plasma: MeshInstance3D
var _plasma_mat: StandardMaterial3D
var _plasma_light: OmniLight3D
var _engine_mat: StandardMaterial3D
var _flame_outer: StandardMaterial3D
var _flame_inner: StandardMaterial3D
var _flames: Array = []
var _trail: CPUParticles3D
var _kick: CPUParticles3D
var _debris: CPUParticles3D
var _sparks: CPUParticles3D
var _plow: CPUParticles3D
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _impact_light: OmniLight3D
var _ring_t := -1.0
var _engine_power := 0.0
var _thrust_light: OmniLight3D
var _streaks: CPUParticles3D
var _storm_dust: CPUParticles3D
var _burst: CPUParticles3D
var _canvas: CanvasLayer
var _warn_box: VBoxContainer
var _flash: ColorRect
var _black: ColorRect
var _caption: Label
var _skip_hint: Label
var _t := 0.0
var _stage_t := 0.0
var _shake := 0.0
var _rng := RandomNumberGenerator.new()
var _ground_cam := false
var _colony: Node3D
var _ring_node: Node3D
var _clamps: Array = []
var _rcs: Array = []
var _blinks: Array = []
const DOCK := Vector3(67, -30, 0)  # the lander's place under the colony ship (colony frame)
const COLONY_AT := Vector3(-60, 40, -40)


func _ready() -> void:
	_build()
	_run()


# ------------------------------------------------------------------ building

func _build() -> void:
	_we = WorldEnvironment.new()
	add_child(_we)
	_env_space = _make_space_env()
	_env_entry = _make_sky_env(Color(0.08, 0.05, 0.07), Color(0.75, 0.38, 0.2), 0.0)
	_env_storm = _make_sky_env(Color(0.42, 0.3, 0.24), Color(0.78, 0.55, 0.38), 0.0045)
	_we.environment = _env_space

	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-20, -60, 0)
	_sun.light_color = Color(1.0, 0.92, 0.82)
	_sun.light_energy = 0.85
	add_child(_sun)

	_space_root = Node3D.new()
	add_child(_space_root)
	_build_stars()
	_build_planet()

	_storm_root = Node3D.new()
	_storm_root.visible = false
	add_child(_storm_root)

	_ship = Node3D.new()
	add_child(_ship)
	var parts := ShipModel.build(_ship, false, false)
	_engine_mat = parts["engine_glow"]
	_thrust_light = Build.omni(_ship, Vector3(-24, 7.8, -3.3), Color(1.0, 0.6, 0.3), 0.0, 50.0)
	# Engine flames: an outer soft cone and a hot inner core per nozzle.
	_flame_outer = _flame_mat(Color(0.45, 0.7, 1.0, 0.45))
	_flame_inner = _flame_mat(Color(0.85, 0.95, 1.0, 0.9))
	_flames = []
	for n: Vector3 in ShipModel.NOZZLES:
		var f := Node3D.new()
		f.position = n
		_ship.add_child(f)
		for fm: MeshInstance3D in [
				Build.cyl(f, 0.08, 1.05, 7.0, _flame_outer, Vector3(-3.5, 0, 0), Vector3(0, 0, 90), 16),
				Build.cyl(f, 0.05, 0.6, 3.6, _flame_inner, Vector3(-1.8, 0, 0), Vector3(0, 0, 90), 12)]:
			fm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_flames.append(f)
	# Smoke and fire trail behind the engines, left in world space.
	_trail = _puffs(120 if Settings.reduced_motion else 260, 2.6, Color(0.42, 0.36, 0.32, 0.55), 2.0, 7.0)
	_trail.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_trail.emission_sphere_radius = 1.8
	_trail.position = Vector3(-23.0, 7.8, -3.3)
	_trail.direction = Vector3(-1, 0, 0)
	_trail.spread = 12.0
	_trail.initial_velocity_min = 6.0
	_trail.initial_velocity_max = 12.0
	_trail.gravity = Vector3(0, 0.6, 0)
	_ship.add_child(_trail)

	# Plasma sheath for atmospheric entry: a glowing shell around the nose.
	_plasma_mat = StandardMaterial3D.new()
	_plasma_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_plasma_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_plasma_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_plasma_mat.albedo_color = Color(1.0, 0.55, 0.25, 0.0)
	_plasma_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_plasma = Build.sphere(_ship, 9.0, _plasma_mat, Vector3(14.0, 3.9, -0.7), Vector3(1.9, 0.9, 1.0), 20)
	_plasma.visible = false
	_plasma_light = Build.omni(_ship, Vector3(20, 3.9, -0.7), Color(1.0, 0.55, 0.25), 0.0, 50.0)

	# Speed streaks in the ship's own frame (air rushing past during entry and descent).
	_streaks = CPUParticles3D.new()
	_streaks.amount = 60 if Settings.reduced_motion else 160
	_streaks.lifetime = 0.6
	_streaks.local_coords = true
	_streaks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_streaks.emission_box_extents = Vector3(6, 14, 14)
	_streaks.position = Vector3(40, 3.8, 0)
	_streaks.direction = Vector3(-1, 0, 0)
	_streaks.spread = 3.0
	_streaks.gravity = Vector3.ZERO
	_streaks.initial_velocity_min = 120.0
	_streaks.initial_velocity_max = 160.0
	var q := QuadMesh.new()
	q.size = Vector2(5.0, 0.08)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	qm.vertex_color_use_as_albedo = true
	qm.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = qm
	_streaks.mesh = q
	_streaks.color = Color(1.0, 0.7, 0.45, 0.55)
	_streaks.emitting = false
	_ship.add_child(_streaks)

	_cam = Camera3D.new()
	_cam.fov = 50.0
	_cam.near = 0.5
	_cam.far = 6000.0
	add_child(_cam)
	_cam.make_current()

	_build_colony()
	_build_ui()


func _flame_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = c
	return m


## Soft world-space puffs that grow from size_from to size_to and fade out.
func _puffs(amount: int, life: float, c: Color, size_from: float, size_to: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.emitting = false
	var q := QuadMesh.new()
	q.size = Vector2(size_to, size_to)
	q.material = Mats.particle(Color.WHITE)
	p.mesh = q
	p.color = c
	var curve := Curve.new()
	curve.add_point(Vector2(0, size_from / size_to))
	curve.add_point(Vector2(1, 1))
	p.scale_amount_curve = curve
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = g
	p.damping_min = 1.0
	p.damping_max = 2.5
	return p


## Engine state: power 0..1 and the flame tint (blue in vacuum, orange in air).
func _set_engines(power: float, outer: Color, inner: Color) -> void:
	_engine_power = power
	_flame_outer.albedo_color = outer
	_flame_inner.albedo_color = inner
	_thrust_light.light_color = Color(outer.r, outer.g, outer.b)


func _make_space_env() -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.005, 0.006, 0.012)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.35, 0.38, 0.5)
	env.ambient_light_energy = 0.25
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	return env


func _make_sky_env(top: Color, horizon: Color, fog: float) -> Environment:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = top
	sm.sky_horizon_color = horizon
	sm.ground_bottom_color = horizon.darkened(0.5)
	sm.ground_horizon_color = horizon
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.58, 0.46)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	if fog > 0.0:
		env.fog_enabled = true
		env.fog_light_color = Color(0.72, 0.52, 0.38)
		env.fog_density = fog
		env.fog_sky_affect = 0.8
	return env


func _build_stars() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mm.mesh = q
	mm.instance_count = 1800
	for i in mm.instance_count:
		var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		var s := rng.randf_range(1.2, 3.2) if rng.randf() < 0.92 else rng.randf_range(4.0, 7.0)
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(s, s, s)), d * 2500.0))
		var tint := Color(1, 1, 1).lerp(Color(0.7, 0.8, 1.0) if rng.randf() < 0.5 else Color(1.0, 0.85, 0.7), rng.randf())
		mm.set_instance_color(i, tint * rng.randf_range(0.5, 1.0))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_space_root.add_child(mmi)


func _build_planet() -> void:
	# Equirectangular surface texture sampled from 3D noise, so it wraps without seams.
	var w := 384
	var h := 192
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var n := FastNoiseLite.new()
	n.seed = 7
	n.frequency = 1.6
	n.fractal_octaves = 5
	var n2 := FastNoiseLite.new()
	n2.seed = 19
	n2.frequency = 4.0
	for y in h:
		var lat := PI * (float(y) / float(h - 1) - 0.5)
		for x in w:
			var lon := TAU * float(x) / float(w)
			var p := Vector3(cos(lat) * cos(lon), sin(lat), cos(lat) * sin(lon))
			var v := n.get_noise_3dv(p) * 0.5 + 0.5
			var c := Color(0.36, 0.2, 0.14).lerp(Color(0.78, 0.48, 0.3), smoothstep(0.3, 0.7, v))
			c = c.lerp(Color(0.92, 0.74, 0.56), smoothstep(0.62, 0.8, n2.get_noise_3dv(p) * 0.5 + 0.5) * 0.5)
			c = c.lerp(Color(0.92, 0.9, 0.88), smoothstep(0.82, 0.95, absf(p.y)))  # polar frost
			img.set_pixel(x, y, c)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.roughness = 1.0
	mat.metallic_specular = 0.0
	var planet := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 700.0
	sm.height = 1400.0
	sm.radial_segments = 96
	sm.rings = 48
	planet.mesh = sm
	planet.material_override = mat
	planet.position = Vector3(900, -760, -200)
	planet.rotation_degrees = Vector3(12, 30, -8)
	_space_root.add_child(planet)
	# Thin dusty atmosphere: a rim glow on a slightly larger shell.
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never;
uniform vec4 tint : source_color = vec4(1.0, 0.6, 0.35, 1.0);
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	ALBEDO = tint.rgb * f * 0.6;
}
"""
	var am := ShaderMaterial.new()
	am.shader = sh
	var atm := MeshInstance3D.new()
	var asm := SphereMesh.new()
	asm.radius = 730.0
	asm.height = 1460.0
	asm.radial_segments = 96
	asm.rings = 48
	atm.mesh = asm
	atm.material_override = am
	atm.position = planet.position
	_space_root.add_child(atm)


func _build_storm() -> void:
	Terrain.build_far(_storm_root)
	Terrain.build_main(_storm_root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 70:
		var p := Vector2(rng.randf_range(-100, 100), rng.randf_range(-100, 100))
		var lane := Terrain.seg(p, Terrain.SKID_A - Vector2(SKID_DIR.x, SKID_DIR.z) * 260.0, Vector2.ZERO).x
		if Vector2(p.x / 1.6, p.y).length() < 20.0 or lane < 22.0:
			continue
		var s := rng.randf_range(1.0, 3.5)
		RockFactory.place(_storm_root, Vector3(p.x, Terrain.height(p.x, p.y) - s * 0.25, p.y), Vector3(s, s * 0.7, s), rng.randf_range(0, 360), i % 8, false)
	# Boulders around the antenna rock step so its stepped cliff edge reads as rock.
	for i in 16:
		var ang := TAU * float(i) / 16.0 + rng.randf_range(-0.1, 0.1)
		var q := Terrain.MESA + Vector2(cos(ang), sin(ang)) * (Terrain.MESA_R + 0.6)
		var s2 := rng.randf_range(2.6, 3.8)
		RockFactory.place(_storm_root, Vector3(q.x, Terrain.height(q.x, q.y) - 0.6, q.y), Vector3(s2, s2 * 1.1, s2), rng.randf_range(0, 360), i % 8, false)
	_storm_dust = Build.dust_particles(120 if Settings.reduced_motion else 420, Vector3(60, 25, 60),
		Color(0.85, 0.65, 0.48, 0.5), 10.0 if Settings.reduced_motion else 26.0, 0.9)
	_storm_root.add_child(_storm_dust)
	_burst = CPUParticles3D.new()
	_burst.amount = 160 if Settings.reduced_motion else 420
	_burst.lifetime = 4.5
	_burst.one_shot = true
	_burst.explosiveness = 0.85
	_burst.emitting = false
	_burst.local_coords = false
	_burst.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_burst.emission_box_extents = Vector3(12, 1, 6)
	_burst.direction = Vector3(0, 1, 0)
	_burst.spread = 75.0
	_burst.gravity = Vector3(0, -2.0, 0)
	_burst.initial_velocity_min = 4.0
	_burst.initial_velocity_max = 24.0
	_burst.damping_min = 2.0
	_burst.damping_max = 4.0
	_burst.scale_amount_min = 1.0
	_burst.scale_amount_max = 4.5
	var q := QuadMesh.new()
	q.size = Vector2(2.4, 2.4)
	q.material = Mats.particle(Color.WHITE)
	_burst.mesh = q
	_burst.color = Color(0.72, 0.55, 0.42, 0.75)
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.9))
	ramp.set_color(1, Color(1, 1, 1, 0))
	_burst.color_ramp = ramp
	_storm_root.add_child(_burst)
	var sand := Color(0.8, 0.6, 0.44, 0.7)
	var lots := not Settings.reduced_motion
	# Ground dust blown up by the engines just before touchdown.
	_kick = _puffs(240 if lots else 90, 2.2, sand, 2.0, 10.0)
	_kick.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_kick.emission_box_extents = Vector3(14, 0.5, 8)
	_kick.direction = Vector3(0, 1, 0)
	_kick.spread = 80.0
	_kick.initial_velocity_min = 6.0
	_kick.initial_velocity_max = 16.0
	_kick.gravity = Vector3(0, -1.5, 0)
	_storm_root.add_child(_kick)
	# Sand ploughed up at the nose while the hull skids.
	_plow = _puffs(260 if lots else 100, 2.6, sand, 2.5, 11.0)
	_plow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_plow.emission_box_extents = Vector3(4, 0.5, 5)
	_plow.direction = Vector3(0, 1, 0)
	_plow.spread = 60.0
	_plow.initial_velocity_min = 3.0
	_plow.initial_velocity_max = 10.0
	_plow.gravity = Vector3(0, -1.0, 0)
	_storm_root.add_child(_plow)
	# Debris: chunks of hull plating and rock thrown out on impact.
	_debris = CPUParticles3D.new()
	_debris.amount = 40 if Settings.reduced_motion else 90
	_debris.lifetime = 3.0
	_debris.one_shot = true
	_debris.explosiveness = 0.95
	_debris.emitting = false
	_debris.local_coords = false
	_debris.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_debris.emission_box_extents = Vector3(8, 1, 4)
	_debris.direction = Vector3(0, 1, 0)
	_debris.spread = 55.0
	_debris.gravity = Vector3(0, -14.0, 0)
	_debris.initial_velocity_min = 8.0
	_debris.initial_velocity_max = 22.0
	_debris.scale_amount_min = 0.3
	_debris.scale_amount_max = 1.4
	_debris.particle_flag_align_y = true
	var bm := BoxMesh.new()
	bm.size = Vector3(0.5, 0.9, 0.25)
	bm.material = Mats.vertex_color(0.8)
	_debris.mesh = bm
	var dg := Gradient.new()
	dg.set_color(0, Color(0.25, 0.2, 0.17))
	dg.set_color(1, Color(0.85, 0.86, 0.87))
	_debris.color_initial_ramp = dg
	_storm_root.add_child(_debris)
	# Sparks where the belly scrapes the rock.
	_sparks = CPUParticles3D.new()
	_sparks.amount = 60 if Settings.reduced_motion else 160
	_sparks.lifetime = 0.7
	_sparks.local_coords = false
	_sparks.emitting = false
	_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_sparks.emission_box_extents = Vector3(5, 0.3, 2.5)
	_sparks.direction = Vector3(0, 1, 0)
	_sparks.spread = 60.0
	_sparks.gravity = Vector3(0, -9.8, 0)
	_sparks.initial_velocity_min = 5.0
	_sparks.initial_velocity_max = 14.0
	var sq := QuadMesh.new()
	sq.size = Vector2(0.3, 0.3)
	var spm := Mats.particle(Color.WHITE)
	spm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sq.material = spm
	_sparks.mesh = sq
	_sparks.color = Color(1.0, 0.75, 0.35)
	_storm_root.add_child(_sparks)
	# Shockwave ring of dust racing outward from the impact.
	_ring_mat = _flame_mat(Color(0.95, 0.8, 0.62, 0.0))
	_ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	_ring = Build.torus(_storm_root, 0.82, 1.0, _ring_mat, Vector3.ZERO, Vector3.ZERO, Vector3(1, 0.35, 1))
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.visible = false
	_impact_light = Build.omni(_storm_root, Vector3.ZERO, Color(1.0, 0.7, 0.4), 0.0, 60.0)


func _build_ui() -> void:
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
	_caption.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_caption.position.y -= 150
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.add_theme_font_size_override("font_size", 26)
	_caption.add_theme_color_override("font_color", Color(0.95, 0.85, 0.7))
	_caption.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_caption.add_theme_constant_override("outline_size", 6)
	_caption.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_caption.grow_vertical = Control.GROW_DIRECTION_BOTH
	_canvas.add_child(_caption)
	_skip_hint = Label.new()
	_skip_hint.text = "[Space / Enter / Esc] Skip"
	_skip_hint.add_theme_color_override("font_color", Color(1.0, 0.75, 0.35))
	_skip_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip_hint.position += Vector2(-260, -48)
	_canvas.add_child(_skip_hint)


# ------------------------------------------------------------------ sequence

func _wait(sec: float) -> bool:
	await get_tree().create_timer(sec).timeout
	return not _done


func _say(text: String, hold: float) -> void:
	_caption.text = text
	_caption.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_caption, "modulate:a", 1.0, 0.6)
	tw.tween_interval(hold)
	tw.tween_property(_caption, "modulate:a", 0.0, 0.8)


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
		tw.tween_property(_flash, "color:a", 0.2, 0.08)
		tw.tween_property(_flash, "color:a", 0.0, 0.35)


## A short cut between shots: through bright orange, or plain black with reduced flashes.
func _cut(dur := 0.35) -> void:
	_flash.color = Color(0, 0, 0, 0) if Settings.reduced_flashes else Color(1.0, 0.7, 0.45, 0)
	var tw := create_tween()
	tw.tween_property(_flash, "color:a", 1.0, dur)
	await tw.finished


func _uncut(dur := 0.5) -> void:
	var tw := create_tween()
	tw.tween_property(_flash, "color:a", 0.0, dur)


func _run() -> void:
	# 0. Separation from the colony ship.
	_stage = "separation"
	_stage_t = 0.0
	_ship.position = COLONY_AT + DOCK
	_ship.rotation_degrees = Vector3.ZERO
	_set_engines(0.0, Color(0.45, 0.7, 1.0, 0.45), Color(0.85, 0.95, 1.0, 0.9))
	var fade := create_tween()
	fade.tween_property(_black, "color:a", 0.0, 1.5)
	_say("COLONY SHIP MERIDIAN · HIGH ORBIT\nTwo thousand colonists asleep", 3.0)
	if not await _wait(3.6):
		return
	_release()
	_say("The settlement lander goes down first:\nto make the ground ready for them", 3.2)
	if not await _wait(5.2):
		return
	# 1. Space.
	await _cut(0.3)
	if _done:
		return
	_colony.visible = false
	_stage = "space"
	_stage_t = 0.0
	_ship.position = Vector3.ZERO
	_ship.rotation_degrees = Vector3(0, 0, -6)
	_set_engines(1.0, Color(0.45, 0.7, 1.0, 0.45), Color(0.85, 0.95, 1.0, 0.9))
	_uncut(0.4)
	_say("HALCYON-3 · SETTLEMENT LANDER\nFinal approach", 2.2)
	if not await _wait(3.4):
		return
	# 2. Entry.
	await _cut()
	if _done:
		return
	_stage = "entry"
	_stage_t = 0.0
	_space_root.visible = false
	_we.environment = _env_entry
	_sun.rotation_degrees = Vector3(-30, 140, 0)
	_sun.light_color = Color(1.0, 0.75, 0.55)
	_sun.light_energy = 1.1
	_ship.position = Vector3.ZERO
	_ship.rotation_degrees = Vector3(0, 0, -22)
	_plasma.visible = true
	_streaks.emitting = true
	_set_engines(0.0, Color(0.45, 0.7, 1.0, 0.45), Color(0.85, 0.95, 1.0, 0.9))
	_trail.color = Color(1.0, 0.55, 0.25, 0.5)
	_trail.emitting = true
	_shake = 0.5
	_uncut()
	_say("Atmospheric entry", 1.6)
	if not await _wait(1.2):
		return
	_warn("NAVIGATION: STAR FIX LOST")
	if not await _wait(3.4):
		return
	# 3. Storm descent over the valley.
	await _cut()
	if _done:
		return
	_build_storm()
	_stage = "storm"
	_stage_t = 0.0
	_storm_root.visible = true
	_plasma.visible = false
	_plasma_light.light_energy = 0.0
	_we.environment = _env_storm
	_sun.rotation_degrees = Vector3(-38, 40, 0)
	_sun.light_color = Color(1.0, 0.8, 0.62)
	_sun.light_energy = 0.9
	_set_engines(1.0, Color(1.0, 0.5, 0.18, 0.5), Color(1.0, 0.88, 0.6, 0.9))
	_trail.restart()
	_trail.color = Color(0.36, 0.31, 0.28, 0.6)
	_trail.emitting = true
	_streaks.color = Color(0.9, 0.72, 0.55, 0.35)
	_uncut()
	_warn("DUST DENSITY: EXTREME")
	if not await _wait(2.2):
		return
	_warn("ALTIMETER: NO RETURN")
	if not await _wait(2.2):
		return
	_warn("BRACE FOR IMPACT")
	_shake = 0.7
	if not await _wait(1.8):
		return
	# 4. Touchdown and skid, seen from the ground.
	_stage = "touchdown"
	_stage_t = 0.0
	_ground_cam = true
	_streaks.emitting = false
	if not await _wait(TOUCHDOWN):
		return
	_impact()
	if not await _wait(3.6):
		return
	var dark := create_tween()
	dark.tween_property(_black, "color:a", 1.0, 0.8)
	if not await _wait(1.0):
		return
	for c in _warn_box.get_children():
		c.queue_free()
	_caption.modulate.a = 1.0
	_caption.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_caption.text = "..."
	if not await _wait(1.4):
		return
	_caption.text = "EMERGENCY POWER: 3%\nEXPLORER UNIT E-1: REBOOT"
	Audio.play("beep")
	if not await _wait(2.2):
		return
	_finish()


## The clamps let go: a clunk, thruster puffs, and the lander starts to sink.
func _release() -> void:
	Audio.play("clunk", -2.0)
	Audio.play("servo", -6.0, 0.7)


## The colony ship MERIDIAN: a long spine with the drive at the stern, a slowly turning
## habitat ring where the colonists sleep, solar wings, lit window rows, blinking running
## lights, and the docking cradle underneath that holds the settlement lander.
func _build_colony() -> void:
	_colony = Node3D.new()
	_colony.position = COLONY_AT
	_space_root.add_child(_colony)
	var hull := Mats.solid(Color(0.78, 0.79, 0.8), 0.5, 0.3)
	var panel := Mats.solid(Color(0.32, 0.34, 0.37), 0.55, 0.4)
	var dark := Mats.solid(Color(0.12, 0.12, 0.14), 0.7, 0.3)
	var copper := Mats.solid(ShipModel.COPPER, 0.35, 0.6)
	var accent := Mats.solid(ShipModel.ACCENT, 0.5, 0.1)
	var solar := Mats.solid(Color(0.1, 0.16, 0.32), 0.25, 0.6)
	var win := Mats.emissive(Color(1.0, 0.85, 0.6), 1.8)
	# Spine and modules along it.
	Build.cyl(_colony, 9.0, 9.0, 300.0, hull, Vector3(0, 0, 0), Vector3(0, 0, 90), 24)
	for x in [-110.0, -60.0, 40.0, 95.0]:
		Build.box(_colony, Vector3(26.0, 22.0, 22.0), panel, Vector3(x, 0, 0))
		Build.box(_colony, Vector3(26.2, 2.0, 22.2), copper, Vector3(x, 8.0, 0))
	Build.sphere(_colony, 14.0, hull, Vector3(150.0, 0, 0), Vector3(1.6, 1.0, 1.0), 24)
	Build.sphere(_colony, 6.0, Mats.solid(Color(0.06, 0.1, 0.14), 0.08, 0.85), Vector3(168.0, 5.0, 0), Vector3(1.4, 0.6, 1.0), 16)
	# Drive section at the stern: a thrust frame and three huge bells, glowing faintly.
	Build.cyl(_colony, 22.0, 16.0, 24.0, panel, Vector3(-160.0, 0, 0), Vector3(0, 0, 90), 24)
	var bell_glow := Mats.emissive(Color(0.5, 0.75, 1.0), 1.2)
	for a in 3:
		var ang := TAU * float(a) / 3.0
		var c := Vector3(-186.0, sin(ang) * 11.0, cos(ang) * 11.0)
		Build.cyl(_colony, 6.0, 9.0, 18.0, dark, c, Vector3(0, 0, 90), 20)
		Build.cyl(_colony, 8.4, 8.4, 0.4, bell_glow, c + Vector3(-9.0, 0, 0), Vector3(0, 0, 90), 20)
	# Solar wings.
	for s in [-1.0, 1.0]:
		for x in [-120.0, -80.0]:
			Build.box(_colony, Vector3(2.0, 2.0, 70.0), panel, Vector3(x, 0, s * 44.0))
			Build.box(_colony, Vector3(30.0, 0.6, 60.0), solar, Vector3(x, 0, s * 50.0))
			for k in 6:
				Build.box(_colony, Vector3(30.2, 0.7, 0.4), panel, Vector3(x, 0, s * (24.0 + k * 10.0)))
	# The habitat ring where the colonists sleep, on four spokes, turning slowly.
	_ring_node = Node3D.new()
	_ring_node.position = Vector3(-25.0, 0, 0)
	_colony.add_child(_ring_node)
	Build.torus(_ring_node, 58.0, 72.0, hull, Vector3.ZERO, Vector3(0, 0, 90), Vector3(1, 0.55, 1))
	Build.torus(_ring_node, 64.5, 65.5, copper, Vector3(0.0, 0, 0), Vector3(0, 0, 90), Vector3(1, 0.62, 1))
	for k in 4:
		var ang := TAU * float(k) / 4.0
		var d := Vector3(0, sin(ang), cos(ang))
		Build.segment(_ring_node, d * 9.0, d * 58.0, 2.2, panel)
	for k in 48:
		var ang := TAU * float(k) / 48.0
		var d := Vector3(0, sin(ang), cos(ang))
		Build.box(_ring_node, Vector3(1.0, 1.6, 2.6), win, d * 65.0 + Vector3(4.2, 0, 0), Vector3(rad_to_deg(ang), 0, 0))
	# Window rows along the spine.
	for k in 40:
		var x := -100.0 + k * 6.0
		if absf(x - 40.0) < 14.0 or absf(x + 60.0) < 14.0 or absf(x - 95.0) < 14.0:
			continue
		Build.box(_colony, Vector3(2.0, 0.9, 0.3), win, Vector3(x, 3.0, 8.9))
	# Running lights.
	for p: Vector3 in [Vector3(170, 0, 0), Vector3(-170, 22, 0), Vector3(-120, 0, 85), Vector3(-80, 0, -85)]:
		var m := Mats.emissive(Color(1.0, 0.3, 0.25) if p.z >= 0.0 else Color(0.4, 1.0, 0.5), 0.2)
		Build.sphere(_colony, 1.2, m, p, Vector3.ONE, 8)
		_blinks.append(m)
	var name_l := Build.label3d(_colony, "MERIDIAN", Vector3(95.0, 2.0, 11.2), 900, Color(0.2, 0.22, 0.25), 0.02)
	name_l.outline_size = 0
	# Docking cradle under the spine: a truss down to the lander's back, with four clamps.
	var cradle := Vector3(DOCK.x, DOCK.y + 13.4, -0.7)
	Build.box(_colony, Vector3(40.0, 3.0, 6.0), panel, Vector3(DOCK.x, -10.5, 0))
	for x in [-12.0, 0.0, 12.0]:
		Build.box(_colony, Vector3(1.4, 12.0, 1.4), dark, Vector3(DOCK.x + x, -14.0, -0.7))
	Build.box(_colony, Vector3(34.0, 1.2, 3.0), accent, Vector3(DOCK.x, cradle.y + 2.4, -0.7))
	for x in [-14.0, -2.0, 6.0, 14.0]:
		for s in [-1.0, 1.0]:
			var cl := Node3D.new()
			cl.position = Vector3(DOCK.x + x, cradle.y + 2.0, -0.7 + s * 2.2)
			cl.rotation_degrees = Vector3(0, 90, 0)
			_colony.add_child(cl)
			Build.box(cl, Vector3(0.8, 3.6, 0.8), copper, Vector3(0, -1.6, 0))
			_clamps.append(cl)
	# Thruster puffs on the lander's back when it lets go (the lander is not a child of
	# the colony; the puffs ride on the lander).
	for p: Vector3 in [Vector3(14, 8.4, -0.7), Vector3(-6, 8.4, -0.7), Vector3(-18, 6.6, -3.3)]:
		var r := _puffs(18, 0.7, Color(0.9, 0.92, 1.0, 0.6), 0.4, 2.2)
		r.position = p
		r.direction = Vector3(0, 1, 0)
		r.spread = 15.0
		r.initial_velocity_min = 6.0
		r.initial_velocity_max = 9.0
		r.local_coords = true
		_ship.add_child(r)
		_rcs.append(r)


func _impact() -> void:
	_stage = "skid"
	_stage_t = 0.0
	_shake = 3.0
	Audio.play("impact")
	_set_engines(0.0, Color(1.0, 0.5, 0.18, 0.0), Color(1.0, 0.88, 0.6, 0.0))
	var at := _ship.global_position
	_burst.global_position = at + Vector3(0, 0.5, 0)
	_burst.restart()
	_burst.emitting = true
	_debris.global_position = at + Vector3(0, 1.0, 0)
	_debris.restart()
	_debris.emitting = true
	_kick.emitting = false
	_plow.emitting = true
	_sparks.emitting = true
	_ring.global_position = at + Vector3(0, 0.6, 0)
	_ring.visible = true
	_ring_t = 0.0
	_impact_light.global_position = at + Vector3(0, 4, 0)
	_impact_light.light_energy = 0.0 if Settings.reduced_flashes else 9.0
	# The engines die; the wreck keeps smoking from the stern.
	_trail.color = Color(0.36, 0.33, 0.31, 0.4)
	_trail.direction = Vector3(-0.3, 1, 0)
	_trail.initial_velocity_min = 1.5
	_trail.initial_velocity_max = 4.0
	_trail.gravity = Vector3(0.6, 1.2, 0.4)
	if not Settings.reduced_flashes:
		_flash.color = Color(1.0, 0.9, 0.8, 0.7)
		var wf := create_tween()
		wf.tween_property(_flash, "color:a", 0.0, 0.5)


# ------------------------------------------------------------------ per frame

func _ship_on_approach(t: float) -> Vector3:
	## Glide path for the storm/touchdown shots: t = 0 high above the far end of the
	## skid trench, t = 1 touching the ground where the trench begins.
	var touch := Vector3(Terrain.SKID_A.x, Terrain.height(Terrain.SKID_A.x, Terrain.SKID_A.y), Terrain.SKID_A.y)
	var start := touch - SKID_DIR * 260.0 + Vector3(0, 110, 0)
	var p := start.lerp(touch, t)
	p.y = lerpf(start.y, touch.y, 1.0 - pow(1.0 - t, 1.6))
	# Never let the hull dip into a hill on the way in.
	var clearance := lerpf(8.0, 0.0, smoothstep(0.85, 1.0, t))
	p.y = maxf(p.y, _ground_under_hull(p) + clearance)
	return p


## Highest ground under the hull's length (nose, middle and tail) at this position.
func _ground_under_hull(p: Vector3) -> float:
	var g := -INF
	for k in [-21.0, -13.0, -6.0, 0.0, 6.0, 13.0, 20.0]:
		var q: Vector3 = p + SKID_DIR * float(k)
		g = maxf(g, Terrain.height(q.x, q.z))
	return g


func _process(delta: float) -> void:
	_t += delta
	_stage_t += delta
	_shake = maxf(_shake - delta * 0.9, 0.0)
	var calm := Settings.reduced_motion
	var yaw_in := -rad_to_deg(atan2(SKID_DIR.z, SKID_DIR.x))
	var look := Vector3.ZERO
	if _ring_node != null and _colony.visible:
		_ring_node.rotation.x += delta * (0.05 if calm else 0.12)
		for i in _blinks.size():
			(_blinks[i] as StandardMaterial3D).emission_energy_multiplier = 3.0 if fmod(_t * 0.8 + i * 0.37, 1.0) < 0.15 else 0.2
	match _stage:
		"separation":
			# Docked, then unclamped: the lander sinks clear, nudged by its thrusters, and
			# lights the main engines once it is well below the colony ship.
			var rel := maxf(_stage_t - 3.6, 0.0)
			var drop := 0.6 * rel * rel + 0.8 * rel
			var fwd := maxf(rel - 3.0, 0.0)
			_ship.position = COLONY_AT + DOCK + Vector3(fwd * fwd * 2.2, -drop, 0)
			_ship.rotation_degrees = Vector3(0, 0, -minf(rel * 1.2, 6.0))
			if rel > 3.0:
				_engine_power = minf((rel - 3.0) * 0.8, 1.0)
			for i in _clamps.size():
				var cl: Node3D = _clamps[i]
				cl.rotation_degrees.z = lerpf(0.0, 55.0 if i % 2 == 0 else -55.0, clampf(rel / 1.2, 0.0, 1.0))
			for r: CPUParticles3D in _rcs:
				r.emitting = rel > 0.05 and rel < 2.5
			# Camera: a wide view of the colony ship, easing in to follow the lander down.
			var e := smoothstep(2.0, 8.0, _stage_t)
			var wide := COLONY_AT + Vector3(120, -60, 340)
			var near := _ship.position + Vector3(30, -8, 75)
			_cam.global_position = wide.lerp(near, e)
			look = (COLONY_AT + Vector3(10, -15, 0)).lerp(_ship.position + Vector3(4, 2, 0), e)
		"space":
			_ship.position = Vector3(_stage_t * 9.0, -_stage_t * 1.5, 0)
			_ship.rotation_degrees = Vector3(0, 0, -6 - _stage_t * 0.6)
			var orbit := 0.0 if calm else _stage_t * 2.5
			var off := Vector3(-34, 9, 30).rotated(Vector3.UP, deg_to_rad(orbit))
			_cam.global_position = _ship.position + off
			look = _ship.position + Vector3(14, -3, 0)
		"entry":
			_ship.position = Vector3(_stage_t * 30.0, -_stage_t * 12.0, 0)
			var a := clampf(_stage_t / 1.2, 0.0, 1.0)
			var flick := 0.75 + 0.25 * sin(_t * 37.0) * sin(_t * 13.0)
			_plasma_mat.albedo_color.a = 0.55 * a * flick
			_plasma.scale = Vector3(1.0, 1.0, 1.0) * (1.0 + 0.05 * sin(_t * 23.0))
			_plasma_light.light_energy = 6.0 * a * flick
			_cam.global_position = _ship.position + Vector3(-10, 4, 34)
			look = _ship.position + Vector3(6, 2, 0)
		"storm":
			var t := clampf(_stage_t / 6.8, 0.0, 0.93)
			_ship.position = _ship_on_approach(t)
			_ship.rotation_degrees = Vector3(0, yaw_in, -10 + sin(_t * 2.7) * (0.0 if calm else 3.0))
			_storm_dust.global_position = _ship.position
			var cp := _ship.position - SKID_DIR * 38.0 + Vector3(0, 12, 0) + SKID_SIDE * 26.0
			cp.y = maxf(cp.y, Terrain.height(cp.x, cp.z) + 4.0)
			_cam.global_position = cp
			look = _ship.position + SKID_DIR * 10.0
		"touchdown":
			var t2 := lerpf(0.93, 1.0, clampf(_stage_t / TOUCHDOWN, 0.0, 1.0))
			_ship.position = _ship_on_approach(t2)
			# Nose pitches up as the pilot flares, the engines roar at full power.
			_ship.rotation_degrees = Vector3(0, yaw_in, lerpf(-6.0, 7.0, clampf(_stage_t / TOUCHDOWN, 0.0, 1.0)))
			_engine_power = 1.25
			_storm_dust.global_position = _ship.position
			var ground := Terrain.height(_ship.position.x, _ship.position.z)
			if _ship.position.y - ground < 40.0:
				_kick.global_position = Vector3(_ship.position.x, ground + 0.3, _ship.position.z)
				_kick.emitting = true
			_shake = maxf(_shake, 0.5)
			_cam.global_position = _side_cam(0.0)
			look = _ship.position + Vector3(0, 3, 0)
		"skid":
			# Slide along the trench and swing round to the resting pose at the origin.
			var k := 1.0 - pow(1.0 - clampf(_stage_t / SKID_TIME, 0.0, 1.0), 2.4)
			var from := Vector3(Terrain.SKID_A.x, 0, Terrain.SKID_A.y)
			var p := from.lerp(Vector3.ZERO, k)
			p.y = _ground_under_hull(p) if k < 0.98 else 0.0
			# A couple of bounces in the first moments of the slide.
			var hop := 0.0 if calm else absf(sin(_stage_t * 9.0)) * 1.6 * maxf(0.0, 1.0 - _stage_t / 0.9)
			_ship.position = p + Vector3(0, hop, 0)
			_ship.rotation_degrees = Vector3(2.5 * k, lerpf(yaw_in, 0.0, k), lerpf(7.0, -1.5, minf(_stage_t / 0.5, 1.0)))
			var slide := 1.0 - k
			var nose := _ship.global_transform * Vector3(19.0, 0.0, -0.7)
			var belly := _ship.global_transform * Vector3(0.0, 0.0, 0.0)
			_plow.global_position = Vector3(nose.x, Terrain.height(nose.x, nose.z) + 0.3, nose.z)
			_sparks.global_position = Vector3(belly.x, Terrain.height(belly.x, belly.z) + 0.3, belly.z)
			_plow.emitting = slide > 0.08
			_sparks.emitting = slide > 0.25
			_cam.global_position = _side_cam(k)
			look = _ship.position + Vector3(0, 3, 0)
	# Engines: flicker the flames and nozzle glow with the power level.
	var flick := 0.85 + 0.15 * sin(_t * 41.0) * sin(_t * 17.0)
	for f: Node3D in _flames:
		f.visible = _engine_power > 0.02
		var w := clampf(_engine_power, 0.0, 1.3) * (0.9 + 0.1 * sin(_t * 53.0 + f.position.y))
		f.scale = Vector3(w * flick * (1.0 + 0.25 * maxf(_engine_power - 1.0, 0.0) * 4.0), w, w)
	_engine_mat.emission_energy_multiplier = 4.0 * _engine_power * flick
	_thrust_light.light_energy = 4.0 * _engine_power * flick
	# Impact light and shockwave ring fade out.
	if _impact_light != null:
		_impact_light.light_energy = maxf(_impact_light.light_energy - delta * 10.0, 0.0)
	if _ring_t >= 0.0:
		_ring_t += delta
		var r := clampf(_ring_t / 1.1, 0.0, 1.0)
		_ring.scale = Vector3(1.0, 0.35, 1.0) * lerpf(2.0, 45.0, 1.0 - pow(1.0 - r, 2.0))
		_ring_mat.albedo_color.a = 0.55 * (1.0 - r)
		if r >= 1.0:
			_ring.visible = false
			_ring_t = -1.0
	var off2 := Vector3.ZERO
	if not calm:
		off2 = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), 0) * _shake * 0.5
	_cam.global_position += off2
	if _cam.global_position.distance_to(look) > 0.1:
		_cam.look_at(look + off2 * 0.5, Vector3.UP)


## Ground camera for the touchdown and skid: low beside the trench near the impact
## point (k = 0), dollying round to a three-quarter view of the resting wreck (k = 1).
func _side_cam(k: float) -> Vector3:
	var touch := Vector3(Terrain.SKID_A.x, 0, Terrain.SKID_A.y)
	var a := touch + SKID_SIDE * 34.0 + SKID_DIR * 26.0
	var b := Vector3(12.0, 0, 30.0)
	var e := smoothstep(0.0, 1.0, k)
	var p := a.lerp(b, e)
	p.y = Terrain.height(p.x, p.z) + lerpf(3.5, 6.5, e)
	return p


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("cutscene_skip"):
		get_viewport().set_input_as_handled()
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	finished.emit()
