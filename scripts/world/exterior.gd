extends Node3D
## Ship Valley exterior: terrain, the wrecked ship and its ramp, the antenna ledge with
## its climb grip and scree return route, clue trail, landmarks and the blocked ravine.

signal transition_requested(scene: String, spawn: String)

var antenna: AntennaRig
var sun: DirectionalLight3D
var env: Environment
var ship: Dictionary
var camera: IsoCamera
var player: Explorer
var props: Ch2Props
var props3: Ch3Props
var props4: Ch4Props
var props5: Ch5Props
var _dust: CPUParticles3D
var _ravine: Node3D
var _grace := 1.0
var _nav_t := 0.0
var _splash: CPUParticles3D
var _wading := false
var _short_cool := 0.0
var _tow_t := 0.0
var _was_damp := false


func _ready() -> void:
	name = "Exterior"
	_build_environment()
	Terrain.build_main(self)
	Terrain.build_far(self)
	_build_ship()
	_build_rocks()
	_build_pebbles()
	_build_outer_rocks()
	_build_debris()
	_build_landmarks()
	_build_clues()
	_build_mesa()
	_build_ravine()
	_build_bounds()
	if GameState.has_flag(Mission.CH1):
		props = Ch2Props.new()
		add_child(props)
	else:
		# The cargo crates lie where the landing threw them from the first day on.
		var crates := Node3D.new()
		crates.name = "FieldCrates"
		add_child(crates)
		Ch2Props.build_field_crates(crates, false)
	if GameState.has_flag(Chapter2.CH2):
		props3 = Ch3Props.new()
		add_child(props3)
	if GameState.has_flag(Chapter3.CH3):
		props4 = Ch4Props.new()
		add_child(props4)
	if GameState.has_flag(Chapter4.CH4):
		props5 = Ch5Props.new()
		add_child(props5)
	_dust = Build.dust_particles(70 if Settings.reduced_motion else 170, Vector3(32, 6, 32),
		Color(0.85, 0.7, 0.55, 0.35), 0.8 if Settings.reduced_motion else 2.6, 0.18)
	add_child(_dust)
	_storm = Build.dust_particles(160 if Settings.reduced_motion else 520, Vector3(26, 5, 26),
		Color(0.78, 0.55, 0.36, 0.55), 4.0 if Settings.reduced_motion else 14.0, 0.35)
	_storm.emitting = false
	add_child(_storm)
	GameState.flag_changed.connect(_on_flag)
	Mission.effect.connect(_on_effect)
	update_time()


func setup(p: Explorer, cam: IsoCamera) -> void:
	player = p
	camera = cam
	if props != null:
		props.setup(p)
	if props3 != null:
		props3.setup(p, cam)
	if props4 != null:
		props4.setup(p)
	if props5 != null:
		props5.setup(p)


# ------------------------------------------------------------------ spawning

func get_spawn(spawn: String) -> Dictionary:
	if spawn == "cave_gap":
		var g := WorldLayout.cave_gap() - WorldLayout.ravine_dir() * 2.6
		var d := WorldLayout.ravine_dir()
		return {"pos": Vector3(g.x, Terrain.height(g.x, g.y) + 0.15, g.y), "yaw": atan2(d.x, d.y), "name": spawn}
	# Otherwise: the foot of the ship's ramp.
	var p := Terrain.SPAWN_OUTSIDE
	return {"pos": Vector3(p.x, Terrain.height(p.x, p.y) + 0.15, p.y), "yaw": PI, "name": spawn}


## Returns a safe version of a saved position, or the ramp spawn if it is unusable.
func validate_position(pos: Vector3) -> Vector3:
	if is_nan(pos.x) or absf(pos.x) > Terrain.BOUND - 2.0 or absf(pos.z) > Terrain.BOUND - 2.0:
		return get_spawn("ramp_outside")["pos"]
	var g := Terrain.height(pos.x, pos.z)
	if pos.y < g - 0.3 or pos.y > g + 3.0:
		pos.y = g + 0.15
	# Never restore inside the ship hull.
	if Works.in_ship(Vector2(pos.x, pos.z), 0.3):
		return get_spawn("ramp_outside")["pos"]
	# Never behind the uncleared rockfall wall.
	if not GameState.has_flag("ch2_rockfall_cleared") and Terrain.seg(Vector2(pos.x, pos.z), Terrain.RAVINE_A + WorldLayout.ravine_dir() * 3.0, Terrain.RAVINE_B).x < 8.0:
		return get_spawn("ramp_outside")["pos"]
	return pos


func climb_path(id: String) -> Dictionary:
	var base := Terrain.climb_base()
	var top := Terrain.climb_top()
	var to_mesa := Vector3(Terrain.MESA.x, 0, Terrain.MESA.y) - base
	to_mesa.y = 0
	to_mesa = to_mesa.normalized()
	var face_point := base + to_mesa * 1.0
	var grip_low := Vector3(face_point.x, base.y + 0.4, face_point.z)
	var grip_high := Vector3(face_point.x, top.y + 0.5, face_point.z)
	var edge := Vector3(top.x - to_mesa.x * 0.6, top.y + 0.35, top.z - to_mesa.z * 0.6)
	var land := top + Vector3(0, 0.1, 0)
	var yaw_up := atan2(-to_mesa.x, -to_mesa.z)
	if id == "climb_up":
		return {"points": [grip_low, grip_high, edge, land], "yaw": yaw_up}
	var foot := base + Vector3(0, 0.1, 0) - to_mesa * 0.6
	return {"points": [edge, grip_high, grip_low, foot], "yaw": yaw_up}


# ------------------------------------------------------------- environment

func _build_environment() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.52, 0.42, 0.40)
	sm.sky_horizon_color = Color(0.86, 0.64, 0.48)
	sm.ground_bottom_color = Color(0.3, 0.22, 0.18)
	sm.ground_horizon_color = Color(0.78, 0.58, 0.44)
	sm.sun_angle_max = 20.0
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.6, 0.55)
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.95
	env.fog_enabled = true
	env.fog_light_color = Color(0.7, 0.55, 0.45)
	env.fog_density = 0.0009
	env.fog_sky_affect = 0.4
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.86, 0.72)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 140.0
	add_child(sun)


## Sun and sky follow the shared game clock.
func update_time() -> void:
	var h := GameState.hour_of_day() if GameState.active else 7.5
	var day := sin((h - 6.0) / 12.0 * PI)  # 0 at 6:00 and 18:00, 1 at noon
	var elev := clampf(day, -0.3, 1.0) * 62.0 + 8.0
	var az := lerpf(100.0, 260.0, clampf((h - 6.0) / 12.0, 0.0, 1.0))
	var e := deg_to_rad(elev)
	var a := deg_to_rad(az)
	var to_sun := Vector3(sin(a) * cos(e), sin(e), -cos(a) * cos(e))
	sun.global_transform = Transform3D(Basis.looking_at(-to_sun, Vector3.UP), Vector3.ZERO)
	var light := clampf(day * 1.4 + 0.15, 0.05, 1.0)
	sun.light_energy = 0.95 * light
	env.ambient_light_energy = lerpf(0.22, 0.5, light)
	env.ambient_light_color = Color(0.45, 0.48, 0.65).lerp(Color(0.74, 0.62, 0.56), light)
	if player != null:
		player.model.headlamp.light_energy = lerpf(2.6, 0.7, light)
	# Nights are cold: charge drains faster outside until the sun is back up.
	GameState.env_drain = 1.0 + 0.5 * clampf(-day * 4.0, 0.0, 1.0) if GameState.active else 1.0
	# Dust storm: the sky closes in, the light goes orange and dim, sand streams past.
	var st := Weather.intensity() if GameState.active else 0.0
	env.fog_density = lerpf(0.0009, 0.035, st)
	env.fog_light_color = Color(0.7, 0.55, 0.45).lerp(Color(0.62, 0.42, 0.26), st)
	sun.light_energy *= 1.0 - 0.75 * st
	env.ambient_light_color = env.ambient_light_color.lerp(Color(0.7, 0.5, 0.35), st)
	if _storm != null:
		_storm.emitting = st > 0.05
	if st > 0.0:
		GameState.env_drain = maxf(GameState.env_drain, lerpf(1.0, Weather.STORM_DRAIN, st))


# --------------------------------------------------------------------- ship

func _build_ship() -> void:
	ship = ShipModel.build(self, true, true)
	var root: Fadeable = ship["root"]
	# Collision follows the footprints (a little inside the curved flanks).
	var fr := ShipModel.FUSELAGE
	var fus := Build.static_box(self, Vector3(fr.size.x, 8.0, 9.3), Vector3(fr.position.x + fr.size.x * 0.5, 4.0, ShipModel.AXIS_Z - 0.05))
	root.register_body(fus)
	var nose := Build.static_box(self, Vector3(ShipModel.NOSE_END - fr.end.x - 0.4, 6.0, 6.6), Vector3((ShipModel.NOSE_END + fr.end.x) * 0.5, 3.8, ShipModel.AXIS_Z))
	root.register_body(nose)
	var hr := ShipModel.HANGAR
	var hang := Build.static_box(self, Vector3(hr.size.x, ShipModel.HANGAR_H + 3.0, hr.size.y), Vector3(hr.position.x + hr.size.x * 0.5, (ShipModel.HANGAR_H + 3.0) * 0.5, hr.position.y + hr.size.y * 0.5))
	root.register_body(hang)
	var gr := ShipModel.GREENHOUSE
	var grow := Build.static_box(self, Vector3(gr.size.x, 4.6, gr.size.y), Vector3(gr.position.x + gr.size.x * 0.5, 2.3, gr.position.y + gr.size.y * 0.5))
	root.register_body(grow)
	var a := Terrain.RAMP_TOP
	var b := Terrain.RAMP_FOOT
	var angle := rad_to_deg(atan2(a.y - b.y, b.z - a.z))
	Build.static_box(self, Vector3(3.0, 0.2, a.distance_to(b)), (a + b) * 0.5 + Vector3(0, -0.02, 0), Vector3(angle, 0, 0))
	(ship["door_glow"] as MeshInstance3D).material_override.set("emission_energy_multiplier", 1.6)
	# Ramp trigger: driving up the ramp enters the ship.
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(2.8, 2.5, 1.8)
	cs.shape = sh
	area.add_child(cs)
	area.position = Vector3(Terrain.RAMP_X, 1.6, 4.9)
	area.body_entered.connect(_on_ramp_entered)
	add_child(area)
	Interactable.make(self, "", "Ship hull", Vector3(4.0, 0, -6.9), 2.0,
		"The Halcyon-3. Belly-down, one leg buckled. The antenna mount on top is sheared clean; the torn cable end points north-east.", false).scan_range = 28.0
	Interactable.make(self, "hull_cable", "Torn cable", Mission.HULL_SPOTS["hull_cable"], 2.2,
		"", true)
	Interactable.make(self, "hull_leg", "Buckled landing leg", Mission.HULL_SPOTS["hull_leg"], 2.4,
		"The north nose leg, folded outward on impact.", true)
	Interactable.make(self, "hull_scorch", "Scorched flank", Mission.HULL_SPOTS["hull_scorch"], 2.4,
		"Heat streaks from the entry along the north flank.", true)
	Interactable.make(self, "hull_engines", "Engine nozzles", Mission.HULL_SPOTS["hull_engines"], 2.6,
		"Four engine bells high on the stern, cold and dusty.", true)


func _on_ramp_entered(body: Node3D) -> void:
	if body is Explorer and _grace <= 0.0 and not (body as Explorer).controls_locked:
		# A following rover pulls into its bay beside the ramp and waits there.
		var rv := Habitat.rover()
		if str(rv["state"]) == "active" and bool(rv["follow"]):
			Habitat.set_rover_pos(Habitat.ROVER_PARK, PI)
		transition_requested.emit("interior", "ramp_inside")


# -------------------------------------------------------------------- rocks

func _build_rocks() -> void:
	# Shared with the pipeline route rules, so the rocks you see are the rocks it avoids.
	for rk in WorldLayout.rocks():
		RockFactory.place(self, rk["pos"], rk["scl"], float(rk["yaw"]), int(rk["variant"]), bool(rk["collide"]))


## Thousands of small stones with no collision, so the ground never reads as flat paint.
## Drawn with one MultiMesh per rock shape.
func _build_pebbles() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var mat := Mats.vertex_color(0.95)
	var per := Settings.detail(320 if Settings.reduced_motion else 650)
	for v in 4:
		var xforms: Array[Transform3D] = []
		var tries := 0
		while xforms.size() < per and tries < per * 4:
			tries += 1
			var p := Vector2(rng.randf_range(-100, 100), rng.randf_range(-100, 100))
			if Works.in_ship(p, 1.5):
				continue  # under the hull
			if Terrain.seg(p, Vector2(Terrain.RAMP_X, 3.0), Vector2(Terrain.RAMP_X, 13.0)).x < 2.5:
				continue  # keep the ramp foot clean
			# Cluster stones: more in rough ground, fewer on sand.
			if rng.randf() > 0.5 + 0.5 * (0.5 + 0.5 * sin(p.x * 0.13) * cos(p.y * 0.11)):
				continue
			var sc := rng.randf_range(0.07, 0.3)
			if rng.randf() < 0.12:
				sc *= 2.0
			var y := Terrain.height(p.x, p.y) - sc * 0.3
			var b := Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3(sc * rng.randf_range(0.8, 1.4), sc * rng.randf_range(0.5, 0.9), sc))
			xforms.append(Transform3D(b, Vector3(p.x, y, p.y)))
		_scatter_tiles(RockFactory.mesh(v), mat, xforms, 40.0)


## One MultiMesh per square tile of the ground, so stones out of view are not drawn
## (a single MultiMesh is drawn whole whenever any of it is on screen).
func _scatter_tiles(mesh: Mesh, mat: Material, xforms: Array[Transform3D], tile: float) -> void:
	var buckets := {}
	for xf in xforms:
		var key := Vector2i(floori(xf.origin.x / tile), floori(xf.origin.z / tile))
		if not buckets.has(key):
			buckets[key] = []
		(buckets[key] as Array).append(xf)
	for key in buckets:
		var list: Array = buckets[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


## Boulders and stones on the ground outside the playable square (seen during the
## valley reveal and from the edges). Drawn only, no collision.
func _build_outer_rocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9090
	var mat := Mats.vertex_color(0.95)
	var per := Settings.detail(700)
	for v in 4:
		var xforms: Array[Transform3D] = []
		while xforms.size() < per:
			var p := Vector2(rng.randf_range(-255, 255), rng.randf_range(-255, 255))
			if absf(p.x) < 106.0 and absf(p.y) < 106.0:
				continue
			if p.distance_to(Terrain.PLATEAU) < 64.0:
				continue
			var sc := rng.randf_range(0.25, 0.8) if rng.randf() < 0.85 else rng.randf_range(1.5, 4.0)
			var y := Terrain.height(p.x, p.y) - sc * 0.3
			var b := Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3(sc * rng.randf_range(0.8, 1.3), sc * rng.randf_range(0.5, 0.9), sc))
			xforms.append(Transform3D(b, Vector3(p.x, y, p.y)))
		_scatter_tiles(RockFactory.mesh(v + 4), mat, xforms, 80.0)


## Crash debris around the hull: bent plates, struts and scorched bits, no collision.
func _build_debris() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 515
	var hull := Mats.solid(ShipModel.HULL.darkened(0.15), 0.75, 0.2)
	var scorched := Mats.solid(Color(0.22, 0.19, 0.17), 0.9)
	var copper := Mats.solid(ShipModel.COPPER, 0.4, 0.5)
	var placed := 0
	var tries := 0
	while placed < 26 and tries < 400:
		tries += 1
		var a := rng.randf_range(0, TAU)
		var r := rng.randf_range(9.0, 24.0)
		var p := Vector2(cos(a) * r * 1.5, sin(a) * r)
		if Terrain.seg(p, Vector2(Terrain.RAMP_X, 3.0), Vector2(Terrain.RAMP_X, 14.0)).x < 3.0:
			continue
		if Works.in_ship(p, 1.0):
			continue
		var y := Terrain.height(p.x, p.y)
		var kind := rng.randi() % 4
		var rot := Vector3(rng.randf_range(-25, 25), rng.randf_range(0, 360), rng.randf_range(-25, 25))
		var pos := Vector3(p.x, y + 0.05, p.y)
		match kind:
			0:
				Build.box(self, Vector3(rng.randf_range(0.8, 2.2), 0.06, rng.randf_range(0.5, 1.4)), hull, pos, rot)
			1:
				Build.box(self, Vector3(rng.randf_range(0.6, 1.4), 0.08, rng.randf_range(0.4, 0.9)), scorched, pos, rot)
			2:
				Build.cyl(self, 0.06, 0.06, rng.randf_range(0.8, 2.0), copper, pos + Vector3(0, 0.05, 0), Vector3(88, rot.y, 0), 6)
			3:
				Build.box(self, Vector3(0.4, 0.25, 0.3), scorched, pos + Vector3(0, 0.08, 0), rot)
		placed += 1
	# Scorch shadow on the sand under and behind the engines.
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.12, 0.09, 0.08, 0.45)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_texture = Mats.soft_dot()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var q := PlaneMesh.new()
	q.size = Vector2(12, 15)
	Build.mesh_instance(self, q, sm, Vector3(-26.0, 0.04, -3.3))


func _build_landmarks() -> void:
	# Three Fingers: wind-cut spires on the north-west rim.
	var heights := [13.0, 10.0, 8.0]
	for i in Terrain.SPIRES.size():
		var p: Vector2 = Terrain.SPIRES[i]
		var y := Terrain.height(p.x, p.y)
		RockFactory.place(self, Vector3(p.x, y - 1.0, p.y), Vector3(2.4, heights[i], 2.2), i * 40.0, i + 3, true, Color(0.95, 0.9, 0.9))
	Interactable.make(self, "", "Three Fingers", Vector3(-40, Terrain.height(-40, -76), -76), 3.0,
		"Three wind-cut rock spires on the rim. A good landmark: visible from most of the valley.", false).scan_range = 45.0
	var basin_y := Terrain.height(Terrain.BASIN.x, Terrain.BASIN.y)
	var wet := Works.lake() > 40.0
	Interactable.make(self, "", "First lake" if wet else "Dry basin", Vector3(Terrain.BASIN.x, basin_y, Terrain.BASIN.y), 3.0,
		"The lowest point of the valley, now holding our first lake: water piped up from the river under the ravine." if wet else
		"The lowest point of the valley. Fine silt with mud cracks: water collected here once, long ago. Bone dry now.", false).scan_range = 32.0
	var sk := (Terrain.SKID_A + Terrain.SKID_B) * 0.5
	Interactable.make(self, "", "Skid trench", Vector3(sk.x, Terrain.height(sk.x, sk.y), sk.y), 3.0,
		"The trench the ship cut while sliding in from the north-west. Fresh. I am glad I was asleep for this.", false)


func _build_clues() -> void:
	# Drag marks: two parallel grooves (the mast's base struts) leading to the rock step.
	var groove := Mats.solid(Color(0.33, 0.24, 0.2), 1.0)
	var path: Array = Terrain.DRAG_PATH
	for i in path.size() - 1:
		var a: Vector2 = path[i]
		var b: Vector2 = path[i + 1]
		var d := (b - a).normalized()
		var side := Vector2(-d.y, d.x) * 0.45
		for s in [-1.0, 1.0]:
			var steps := int(a.distance_to(b) / 1.2)
			for k in steps:
				var t0 := float(k) / steps
				var t1 := float(k + 1) / steps
				var p0: Vector2 = a.lerp(b, t0) + side * s
				var p1: Vector2 = a.lerp(b, t1) + side * s
				var v0 := Vector3(p0.x, Terrain.height(p0.x, p0.y) + 0.02, p0.y)
				var v1 := Vector3(p1.x, Terrain.height(p1.x, p1.y) + 0.02, p1.y)
				var mi := Build.segment(self, v0, v1, 0.13, groove)
				mi.scale = Vector3(1, 1, 0.35)
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mid: Vector2 = path[2]
	Interactable.make(self, "", "Drag marks", Vector3(mid.x, Terrain.height(mid.x, mid.y), mid.y), 2.0,
		"Fresh grooves, two struts wide — the antenna mast's base feet. Something heavy was dragged north-east from the ship.", false).scan_range = 22.0

	var copper := Mats.solid(Color(0.72, 0.42, 0.22), 0.35, 0.6)
	var ivory := Mats.solid(Color(0.88, 0.86, 0.8), 0.45)
	var dark := Mats.solid(Color(0.15, 0.15, 0.15), 0.7)
	# Sheared bracket.
	var bp := _ground(Terrain.CLUE_BRACKET)
	var bracket := Node3D.new()
	bracket.position = bp
	bracket.rotation_degrees = Vector3(0, 35, 0)
	add_child(bracket)
	Build.box(bracket, Vector3(0.7, 0.08, 0.25), copper, Vector3(0, 0.06, 0), Vector3(0, 0, 18))
	Build.box(bracket, Vector3(0.08, 0.45, 0.25), copper, Vector3(0.33, 0.2, 0), Vector3(0, 0, -25))
	for x in [-0.2, 0.05]:
		Build.cyl(bracket, 0.03, 0.03, 0.12, dark, Vector3(x, 0.13, 0))
	Interactable.make(self, "clue_bracket", "Sheared bracket", bp, 1.8,
		"Antenna mounting bracket. The bolts sheared under load. It came off the ship's mast mount.")
	# Cable spool, with cable running to the rock step and up its face.
	var sp := _ground(Terrain.CLUE_SPOOL)
	Build.cyl(self, 0.35, 0.35, 0.3, copper, sp + Vector3(0, 0.35, 0), Vector3(80, 20, 0), 16)
	Build.cyl(self, 0.45, 0.45, 0.04, dark, sp + Vector3(0.1, 0.35, 0.02), Vector3(80, 20, 0), 16)
	var base := Terrain.climb_base()
	var top := Terrain.antenna_pos()
	var cable_pts := [sp + Vector3(0, 0.15, 0)]
	for i in range(1, 6):
		var t := float(i) / 6.0
		var q := Vector2(sp.x, sp.z).lerp(Vector2(base.x + 0.8, base.z - 0.3), t)
		cable_pts.append(Vector3(q.x, Terrain.height(q.x, q.y) + 0.06, q.y))
	cable_pts.append(Vector3(base.x + 1.5, base.y + 0.3, base.z - 0.8))
	cable_pts.append(Vector3(base.x + 2.2, top.y - 1.5, base.z - 1.6))
	cable_pts.append(Vector3(top.x - 2.0, top.y + 0.05, top.z + 2.5))
	cable_pts.append(top + Vector3(0, 0.25, 0))
	for i in cable_pts.size() - 1:
		Build.segment(self, cable_pts[i], cable_pts[i + 1], 0.045, dark).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Interactable.make(self, "clue_spool", "Cable spool", sp, 1.8,
		"The antenna's cable spool, half unwound. The cable runs north-east, then climbs the rock step.")
	# Feed-horn cover at the foot of the rock step.
	var cp := _ground(Terrain.CLUE_COVER)
	Build.sphere(self, 0.35, ivory, cp + Vector3(0, 0.08, 0), Vector3(1, 0.5, 1), 14)
	Interactable.make(self, "clue_cover", "White shell", cp, 1.8,
		"A white shell: the dish feed-horn cover. It fell from above. The antenna is likely on the ledge.")


func _ground(p: Vector2) -> Vector3:
	return Vector3(p.x, Terrain.height(p.x, p.y), p.y)


func _build_mesa() -> void:
	# Antenna.
	antenna = AntennaRig.new()
	antenna.name = "Antenna"
	var ap := Terrain.antenna_pos()
	antenna.position = ap
	antenna.rotation_degrees = Vector3(0, 20, 0)
	add_child(antenna)
	Interactable.make(self, "antenna", "Antenna", ap + Vector3(0.0, 0, 1.6), 2.4,
		"The ship's high-gain antenna. Mast intact, dish undamaged. Beacon: " + ("on." if GameState.has_flag(Mission.ALIGNED) else "silent."))
	# Climb grip: a vertical crack with pale knobs and scuffs, readable from a distance.
	var base := Terrain.climb_base()
	var top := Terrain.climb_top()
	var to_mesa := (Vector3(Terrain.MESA.x, 0, Terrain.MESA.y) - base)
	to_mesa.y = 0
	to_mesa = to_mesa.normalized()
	var face := base + to_mesa * 1.35
	var knob := Mats.solid(Color(0.86, 0.78, 0.66), 0.8)
	var steps := 6
	for i in steps:
		var y := lerpf(base.y + 0.5, top.y - 0.2, float(i) / (steps - 1))
		var side := to_mesa.cross(Vector3.UP) * (0.35 if i % 2 == 0 else -0.35)
		Build.box(self, Vector3(0.45, 0.16, 0.3), knob, Vector3(face.x, y, face.z) + side, Vector3(0, rad_to_deg(atan2(to_mesa.x, to_mesa.z)), 0))
	Build.box(self, Vector3(0.12, top.y - base.y, 0.1), Mats.solid(Color(0.22, 0.16, 0.13), 1.0),
		Vector3(face.x, (base.y + top.y) * 0.5, face.z), Vector3(0, rad_to_deg(atan2(to_mesa.x, to_mesa.z)), 0))
	Interactable.make(self, "climb_up", "Rock step handholds", base, 1.8,
		"A crack with solid knobs of pale rock. Good grip points for my arms: the only climbable spot on this face.")
	Interactable.make(self, "climb_down", "Top of the handholds", top, 1.6, "", true)
	Interactable.make(self, "", "Scree slope", _ground(Terrain.ramp_a().lerp(Terrain.ramp_b(), 0.55)), 3.0,
		"A long scree slope off the east side of the ledge. Gentle enough to drive.", false).scan_range = 26.0
	# A few rocks on the ledge for silhouette.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 7:
		var ang := rng.randf_range(0, TAU)
		var p := Terrain.MESA + Vector2(cos(ang), sin(ang)) * rng.randf_range(4.0, 7.5)
		if Terrain.seg(p, Terrain.ramp_a(), Terrain.ramp_b()).x < 3.5 or p.distance_to(Vector2(top.x, top.z)) < 2.5:
			continue
		var s := rng.randf_range(0.5, 1.2)
		RockFactory.place(self, _ground(p) - Vector3(0, s * 0.2, 0), Vector3(s, s * 0.7, s), rng.randf_range(0, 360), i, true)


func _build_ravine() -> void:
	if _ravine != null:
		_ravine.queue_free()
	_ravine = Node3D.new()
	_ravine.name = "Ravine"
	add_child(_ravine)
	var a := Terrain.RAVINE_A
	var d := (Terrain.RAVINE_B - a).normalized()
	var side := Vector2(-d.y, d.x)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var center := a + d * 4.0
	var cleared := GameState.has_flag("ch2_rockfall_cleared")
	for i in 16:
		var off := rng.randf_range(-7.5, 7.5)
		var along := rng.randf_range(-2.0, 2.5)
		var s := rng.randf_range(1.0, 2.6)
		var rot := rng.randf_range(0, 360)
		if cleared:
			# Pushed aside by the heavy unit: two piles on the ravine walls.
			off = signf(off if absf(off) > 0.1 else 1.0) * rng.randf_range(8.5, 11.0)
			s *= 0.8
		var p := center + side * off + d * along
		RockFactory.place(_ravine, _ground(p) - Vector3(0, s * 0.3, 0), Vector3(s, s * 0.8, s), rot, i % 8, true, Color(1.05, 1.0, 0.95))
	if not cleared:
		var wall_pos := center + d * 0.5
		var wall := Build.static_box(_ravine, Vector3(18, 12, 2.0), Vector3(wall_pos.x, Terrain.height(wall_pos.x, wall_pos.y) + 4.0, wall_pos.y),
			Vector3(0, -rad_to_deg(atan2(d.y, d.x)) + 90.0, 0))
		wall.name = "RavineBlock"
	var front := a - d * 1.5
	if GameState.has_flag("ch2_rockfall_marked") and not cleared:
		Build.cyl(_ravine, 0.05, 0.05, 1.6, Mats.solid(Color(0.6, 0.6, 0.6), 0.4, 0.5), _ground(front + side * 2.0) + Vector3(0, 0.8, 0))
		Build.box(_ravine, Vector3(0.5, 0.3, 0.03), Mats.solid(Color(1.0, 0.5, 0.12), 0.6), _ground(front + side * 2.0) + Vector3(0.27, 1.42, 0))
		Build.label3d(_ravine, "CLEAR", _ground(front + side * 2.0) + Vector3(0, 2.0, 0), 34, Color(1.0, 0.85, 0.55), 0.006, true)
	# Once cleared, the intake's own parts (switch, strainer) take over this spot.
	if not cleared:
		Interactable.make(_ravine, "rockfall", "Ravine rockfall", _ground(front), 3.0,
			"Dry ravine, blocked by loose rockfall. Shaded deeper in. Unsafe for me; heavy equipment could clear it.")


func _build_bounds() -> void:
	var b := Terrain.BOUND
	for s in [-1.0, 1.0]:
		Build.static_box(self, Vector3(2, 80, b * 2.2), Vector3(s * (b + 1.0), 20, 0))
		Build.static_box(self, Vector3(b * 2.2, 80, 2), Vector3(0, 20, s * (b + 1.0)))


# ------------------------------------------------------------------- update

func _process(delta: float) -> void:
	_grace = maxf(_grace - delta, 0.0)
	if camera != null:
		_dust.global_position = camera.focus + Vector3(0, 3, 0)
		if _storm != null:
			_storm.global_position = camera.focus + Vector3(-10, 2.5, -4)
	_nav_t += delta
	_water_hazard(delta)
	_update_hatch(delta)
	_update_garage(delta)
	var nav: OmniLight3D = ship["nav"]
	nav.light_energy = 1.2 if (Settings.reduced_flashes or fmod(_nav_t, 2.0) < 0.3) else 0.1


var _storm: CPUParticles3D
var _hatch_open := 1.0  # E-1 usually arrives through it, so it starts open


var _garage_open := 0.0


## The garage shutter rolls up while the heavy unit or R-2 drives through it, amber lamps
## flashing while it moves.
func _update_garage(delta: float) -> void:
	var g: Node3D = ship.get("garage")
	if g == null:
		return
	var want := 0.0
	if (props != null and props.garage_busy()) or (props3 != null and props3.garage_busy()):
		want = 1.0
	var moving := not is_equal_approx(_garage_open, want)
	_garage_open = move_toward(_garage_open, want, delta * 0.8)
	var e := _garage_open * _garage_open * (3.0 - 2.0 * _garage_open)
	var shutter: Node3D = g.get_meta("shutter")
	var sh_h: float = g.get_meta("shutter_h")
	shutter.position.y = float(g.get_meta("shutter_y")) + e * sh_h * 0.47
	shutter.scale.y = maxf(1.0 - e * 0.94, 0.06)
	var lamp: StandardMaterial3D = g.get_meta("lamp")
	var busy := moving or want > 0.0
	lamp.emission_energy_multiplier = (2.5 if fmod(_nav_t * 2.0, 1.0) < 0.5 else 0.3) if busy else 0.0


## The ship's hatch slides up when E-1 is near the ramp and closes behind it when it
## drives away, so the way in always reads clearly.
func _update_hatch(delta: float) -> void:
	var hatch: Node3D = ship.get("hatch")
	if hatch == null:
		return
	var want := 0.0
	if player != null:
		var p := player.global_position
		var foot := Terrain.RAMP_FOOT
		if Vector2(p.x - foot.x, p.z - foot.z).length() < 11.0 or _grace > 0.0:
			want = 1.0
	_hatch_open = move_toward(_hatch_open, want, delta * 1.6)
	var e := _hatch_open * _hatch_open * (3.0 - 2.0 * _hatch_open)
	hatch.position.y = 2.35 + e * 2.2
	hatch.position.z = 4.3 + e * 0.1
	(ship["door_glow"] as MeshInstance3D).material_override.set("emission_energy_multiplier", 0.2 + 1.8 * e)
	var lamp := (ship["root"] as Node3D).get_node_or_null("DoorLight") as OmniLight3D
	if lamp != null:
		lamp.light_energy = 1.4 * e


## Called once per real second by Main.
func tick_second() -> void:
	update_time()
	if player == null:
		return
	var p := player.global_position
	GameState.add_trail_point(p)
	var ant := Terrain.antenna_pos()
	var d := Vector2(p.x - ant.x, p.z - ant.z).length()
	if d < 24.0:
		Mission.notice("seen")
	if d < 7.0 and p.y > ant.y - 1.0:
		Mission.notice("reached")


func scan_fx(origin: Vector3) -> void:
	var mat := Mats.beam(Color(0.45, 0.95, 1.0), 0.4)
	var ring := Build.torus(self, 0.95, 1.0, mat, origin + Vector3(0, 0.3, 0), Vector3.ZERO, Vector3(1, 0.1, 1))
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(30, 0.1, 30), 1.4).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float) -> void: mat.albedo_color.a = v, 0.4, 0.0, 1.4)
	tw.chain().tween_callback(ring.queue_free)


func _on_flag(flag: String) -> void:
	if flag in ["ch2_rockfall_marked", "ch2_rockfall_cleared"]:
		_build_ravine()
		if flag == "ch2_rockfall_cleared" and camera != null:
			camera.shake = 0.4
	if flag == Mission.STABILIZED:
		antenna.apply_state(true)
		Audio.play("servo", 0.0, 0.8)


func _on_effect(e: String) -> void:
	if e == "drill_drop" and camera != null:
		camera.shake = 0.9
		Audio.play("clunk", 0.0, 0.6)
	if e == "radio_burst":
		antenna.burst()
		if camera != null:
			camera.shake = 0.6


# ------------------------------------------------------------- water hazard

const WADE_DEPTH := 0.12   # water over the treads: slow, splashing, a warning
const SHORT_DEPTH := 0.55  # water at the drive bus: short circuit
const DAMP_MINUTES := 45.0


## A crate in tow is dead weight: E-1 has no rover to load it on, so it drags it along
## the ground. Slow, slower uphill, in tugs rather than a smooth pull, and it costs charge.
func _tow_drag(delta: float) -> float:
	if Works.towing() == "":
		_tow_t = 0.0
		return 1.0
	_tow_t += delta
	var p := player.global_position
	var fw := -player.global_basis.z
	var up := Terrain.height(p.x + fw.x * 1.5, p.z + fw.z * 1.5) - Terrain.height(p.x, p.z)
	var slope := clampf(up / 1.5, 0.0, 0.5)
	var k := 0.5 * lerpf(1.0, 0.35, slope / 0.5)
	if not Settings.reduced_motion:
		k *= 0.8 + 0.2 * sin(_tow_t * 5.0)  # heave, slack, heave
	if player.moving_speed > 0.2:
		GameState.drain((0.12 + slope * 0.5) * delta)
	return k


## E-1 is not sealed. Shallow water slows it; deep water shorts the drive motors.
func _water_hazard(delta: float) -> void:
	if player == null or not is_instance_valid(player) or not GameState.active:
		return
	if _splash == null:
		_splash = _make_splash()
	var p := player.global_position
	var depth := Works.water_depth(Vector2(p.x, p.z))
	if depth > 0.0:
		# Measured from where E-1 stands, not from the ground under it: up on the bridge deck
		# the spillway runs below, not over the treads.
		depth = minf(depth, maxf(Terrain.height(p.x, p.z) + depth - p.y, 0.0))
	if player.is_climbing() or Chapter5.on_bridge(Vector2(p.x, p.z)):
		depth = 0.0
	_short_cool = maxf(_short_cool - delta, 0.0)
	var damp := GameState.clock() < float(GameState.data.get("wet_until", -1.0))
	if _was_damp and not damp:
		Mission.toast.emit("E-1 drive motors dry again. Full speed back.", "good")
	_was_damp = damp
	var f := 1.0
	if depth > WADE_DEPTH:
		f = lerpf(0.7, 0.35, clampf((depth - WADE_DEPTH) / (SHORT_DEPTH - WADE_DEPTH), 0.0, 1.0))
		GameState.drain(0.2 * delta)
	if damp:
		f *= 0.65
	f *= _tow_drag(delta)
	player.speed_factor = f
	var wading := depth > WADE_DEPTH
	_splash.emitting = wading and player.moving_speed > 0.2
	_splash.global_position = Vector3(p.x, Terrain.height(p.x, p.z) + depth if wading else p.y, p.z)
	if wading and not _wading:
		Mission.toast.emit("Water over the treads. E-1 is not sealed: deep water will short the drive motors.", "warn")
		Audio.play("beep")
	_wading = wading
	if depth > SHORT_DEPTH and _short_cool <= 0.0:
		_short_circuit(p)


func _short_circuit(p: Vector3) -> void:
	_short_cool = 5.0
	GameState.drain(8.0)
	GameState.data["wet_until"] = GameState.clock() + DAMP_MINUTES
	Audio.play("alarm")
	_sparks(p + Vector3(0, 0.9, 0))
	var b := WorldLayout.basin_site()
	var out := Vector2(p.x - b.x, p.z - b.y)
	out = out.normalized() if out.length() > 0.1 else Vector2(1, 0)
	player.knock(Vector3(out.x, 0, out.y) * 3.2, 1.4)
	Mission.say("VESTA", "Short circuit on E-1's drive bus: the water reached the motors. Charge lost, and the motors run slow until they dry out (about %d min). Keep out of deep water." % int(DAMP_MINUTES))


func _make_splash() -> CPUParticles3D:
	var sp := CPUParticles3D.new()
	sp.amount = 24 if not Settings.reduced_motion else 8
	sp.lifetime = 0.7
	sp.local_coords = false
	sp.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sp.emission_sphere_radius = 0.5
	sp.direction = Vector3(0, 1, 0)
	sp.spread = 40.0
	sp.gravity = Vector3(0, -7, 0)
	sp.initial_velocity_min = 1.0
	sp.initial_velocity_max = 2.2
	var q := QuadMesh.new()
	q.size = Vector2(0.09, 0.09)
	q.material = Mats.particle(Color(0.75, 0.88, 1.0, 0.85))
	sp.mesh = q
	sp.color = Color(0.75, 0.88, 1.0, 0.85)
	sp.emitting = false
	add_child(sp)
	return sp


func _sparks(pos: Vector3) -> void:
	var sp := CPUParticles3D.new()
	sp.amount = 40 if not Settings.reduced_motion else 12
	sp.lifetime = 0.8
	sp.one_shot = true
	sp.explosiveness = 0.9
	sp.direction = Vector3(0, 1, 0)
	sp.spread = 70.0
	sp.gravity = Vector3(0, -9, 0)
	sp.initial_velocity_min = 2.0
	sp.initial_velocity_max = 4.5
	var q := QuadMesh.new()
	q.size = Vector2(0.07, 0.07)
	q.material = Mats.particle(Color(1.0, 0.85, 0.4))
	sp.mesh = q
	sp.color = Color(1.0, 0.85, 0.4)
	add_child(sp)
	sp.global_position = pos
	sp.emitting = true
	get_tree().create_timer(1.5).timeout.connect(sp.queue_free)
