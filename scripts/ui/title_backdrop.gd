class_name TitleBackdrop
extends SubViewportContainer
## Living picture behind the title menu: the Halcyon-3 in its valley at dusk, stars coming
## out, the colony ship Meridian crossing the sky, dust drifting, the camera gliding slowly
## round the ship. The valley follows the latest save: a lake from Chapter 2 on, green
## beds from Chapter 3 on.

var _vp: SubViewport
var _world: Node3D
var _cam: Camera3D
var _meridian: Node3D
var _progress: Node3D
var _chapter := -1
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_2X
	add_child(_vp)
	_world = Node3D.new()
	_vp.add_child(_world)
	_build()


func _build() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.05, 0.05, 0.13)
	sm.sky_horizon_color = Color(0.85, 0.45, 0.28)
	sm.sky_curve = 0.12
	sm.ground_bottom_color = Color(0.2, 0.1, 0.07)
	sm.ground_horizon_color = Color(0.7, 0.38, 0.24)
	sm.sun_angle_max = 8.0
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.08
	env.fog_enabled = true
	env.fog_light_color = Color(0.75, 0.42, 0.28)
	env.fog_density = 0.011
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	_world.add_child(we)
	# Low sun behind the ship, warm and long-shadowed.
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-9, -55, 0)
	sun.light_color = Color(1.0, 0.68, 0.45)
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	_world.add_child(sun)
	# The valley around the ship, then plain ground to the horizon.
	var count := 101
	var step := 2.6
	var x0 := -130.0
	var hts := PackedFloat32Array()
	hts.resize(count * count)
	for zi in count:
		for xi in count:
			hts[zi * count + xi] = Terrain.height(x0 + xi * step, x0 + zi * step)
	var ground := MeshInstance3D.new()
	ground.mesh = Terrain._grid_mesh(hts, count, step, x0, x0)
	ground.material_override = Mats.vertex_color(0.97)
	_world.add_child(ground)
	var far := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2000, 2000)
	far.mesh = pm
	far.position = Vector3(0, -0.6, 0)
	far.material_override = Mats.solid(Color(0.55, 0.3, 0.2), 1.0)
	_world.add_child(far)
	# The ship, its windows lit.
	ShipModel.build(_world, true, true)
	for p in [Vector3(3.0, 2.6, 6.5), Vector3(-11.3, 2.5, 6.5), Vector3(12.0, 2.5, 5.5)]:
		var l := OmniLight3D.new()
		l.position = p
		l.light_color = Color(1.0, 0.82, 0.55)
		l.light_energy = 1.4
		l.omni_range = 7.0
		_world.add_child(l)
	_stars()
	_build_meridian()
	var dust := Build.dust_particles(70 if not Settings.reduced_motion else 20, Vector3(30, 4, 30), Color(1.0, 0.8, 0.6, 0.5), 1.2, 0.06)
	dust.position = Vector3(0, 2, 10)
	dust.direction = Vector3(1, 0.05, 0.2)
	_world.add_child(dust)
	_progress = Node3D.new()
	_world.add_child(_progress)
	_cam = Camera3D.new()
	_cam.fov = 50.0
	_cam.far = 3000.0
	_world.add_child(_cam)
	_place_camera()


func _stars() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var qm := SphereMesh.new()
	qm.radius = 1.0
	qm.height = 2.0
	qm.radial_segments = 4
	qm.rings = 2
	mm.mesh = qm
	mm.instance_count = 420
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	for i in mm.instance_count:
		var az := rng.randf() * TAU
		var el := deg_to_rad(rng.randf_range(14.0, 80.0))
		var d := Vector3(cos(el) * cos(az), sin(el), cos(el) * sin(az)) * 900.0
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(0.6, 1.8)), d))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var mat := Mats.emissive(Color(1.0, 0.97, 0.9), 2.0)
	mat.disable_fog = true
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world.add_child(mi)


## The colony ship as seen from the ground: a bright point with a faint body and blinking
## running light, far up, sliding across the sky.
func _build_meridian() -> void:
	_meridian = Node3D.new()
	_world.add_child(_meridian)
	var glow := Mats.emissive(Color(1.0, 0.95, 0.85), 4.0)
	glow.disable_fog = true
	Build.sphere(_meridian, 3.2, glow, Vector3.ZERO, Vector3.ONE, 8)
	var body := Mats.emissive(Color(0.6, 0.65, 0.75), 0.8)
	body.disable_fog = true
	Build.box(_meridian, Vector3(26, 1.6, 1.6), body, Vector3.ZERO)
	Build.box(_meridian, Vector3(2.0, 14, 0.6), body, Vector3(-6, 0, 0))
	var blink := Mats.emissive(Color(1.0, 0.3, 0.2), 3.0)
	blink.disable_fog = true
	_meridian.set_meta("blink", blink)
	Build.sphere(_meridian, 1.4, blink, Vector3(13, 0, 0), Vector3.ONE, 6)


## Where the backdrop puts the lake: in front of the ship, where the camera sees it
## (the real lake is further out).
const LAKE_AT := Vector2(5.0, 22.0)


## Show the valley as far as the latest save has come.
func set_chapter(ch: int) -> void:
	if ch == _chapter:
		return
	_chapter = ch
	for c in _progress.get_children():
		c.queue_free()
	if ch >= 2:
		var b := LAKE_AT
		var lake := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 7.0
		cm.bottom_radius = 6.5
		cm.height = 4.0
		cm.radial_segments = 48
		lake.mesh = cm
		# Level with the highest ground under its rim, the body reaching down into the sand.
		var top := -INF
		for k in 24:
			for rr in [0.0, 2.5, 5.0, 7.0]:
				var q: Vector2 = b + Vector2(cos(TAU * k / 24.0), sin(TAU * k / 24.0)) * float(rr)
				top = maxf(top, Terrain.height(q.x, q.y))
		lake.position = Vector3(b.x, top + 0.05 - 2.0, b.y)
		var water := Mats.solid(Color(0.16, 0.36, 0.55), 0.04, 0.4)
		water.emission_enabled = true
		water.emission = Color(0.25, 0.45, 0.65)
		water.emission_energy_multiplier = 0.35
		lake.material_override = water
		var shore := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 6.7
		tm.outer_radius = 8.2
		shore.mesh = tm
		shore.scale = Vector3(1, 0.12, 1)
		shore.position = Vector3(b.x, top + 0.02, b.y)
		shore.material_override = Mats.solid(Color(0.42, 0.3, 0.22), 1.0)
		_progress.add_child(shore)
		_progress.add_child(lake)
	if ch >= 3:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var kinds := ["dewfan", "brush", "dewfan", "brush", "veil"]
		if ch >= 4:
			kinds += ["saltcress", "glowmoss", "dewfan", "brush"]
		for i in kinds.size() * 4:
			var a := rng.randf() * TAU
			var r := rng.randf_range(8.5, 12.0)
			var q := LAKE_AT + Vector2(cos(a), sin(a)) * r
			var n := Node3D.new()
			n.position = Vector3(q.x, Terrain.height(q.x, q.y), q.y)
			n.rotation.y = rng.randf() * TAU
			n.scale = Vector3.ONE * rng.randf_range(2.0, 3.2)
			_progress.add_child(n)
			PlantModels.build(str(kinds[i % kinds.size()]), n, "thriving", false, rng)
	if ch >= 5:
		# Chapter 5 on: groves of Parasols and Spires round the lake, glassgrass at the shore.
		var trng := RandomNumberGenerator.new()
		trng.seed = 11
		# On the far (ship) side of the lake only, so none of them fills the foreground.
		for i in 7:
			var a := -2.7 + i * 0.36 + trng.randf_range(-0.08, 0.08)
			var q := LAKE_AT + Vector2(cos(a), sin(a)) * trng.randf_range(10.5, 13.0)
			var n := Node3D.new()
			n.position = Vector3(q.x, Terrain.height(q.x, q.y) - 0.1, q.y)
			n.rotation.y = trng.randf() * TAU
			n.scale = Vector3.ONE * trng.randf_range(0.8, 1.1)
			_progress.add_child(n)
			PlantModels.build("parasol" if i % 3 != 1 else "spire", n, "thriving", false, trng)
		for i in 24:
			var a := trng.randf() * TAU
			var q := LAKE_AT + Vector2(cos(a), sin(a)) * trng.randf_range(7.2, 8.6)
			var n := Node3D.new()
			n.position = Vector3(q.x, Terrain.height(q.x, q.y), q.y)
			n.scale = Vector3.ONE * 2.2
			_progress.add_child(n)
			PlantModels.glassgrass(n, "thriving", false, trng)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	_place_camera()
	var span := 70.0
	var ph := fmod(_t / span, 1.0)
	_meridian.position = Vector3(lerpf(-520.0, 520.0, ph), 330.0 + sin(ph * PI) * 60.0, -620.0)
	var blink: StandardMaterial3D = _meridian.get_meta("blink")
	blink.emission_energy_multiplier = 3.0 if Settings.reduced_flashes or fmod(_t, 1.4) < 0.25 else 0.0


func _place_camera() -> void:
	# A slow swing in front of the south side, low enough to show the sky above the ship.
	var a := deg_to_rad(68.0 + (0.0 if Settings.reduced_motion else sin(_t * 0.05) * 18.0))
	var focus := Vector3(4.0, 3.0, 4.0)
	var dist := 46.0
	_cam.position = focus + Vector3(cos(a) * dist * 0.75, 7.5, sin(a) * dist)
	# Look past the ship's west end so the ship sits in the right half, clear of the menu.
	_cam.look_at(focus + Vector3(-16.0, 5.0, -6.0), Vector3.UP)
