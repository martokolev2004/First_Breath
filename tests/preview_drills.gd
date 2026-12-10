extends "res://tests/playthrough_ch4.gd"
## Screenshot preview of the round-five polish: the detailed MX-3, the rover's pod with its
## crates, the storm covers being thrown, the heavy unit and R-2 driving into the garage,
## R-2 climbing over the pipe. Uses its own "preview" save profile.


func _ready() -> void:
	SaveSystem.set_profile("preview")
	SaveSystem.delete_all_in_profile()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots_dir = a.substr(8)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _drills()
	print("\n==== PLAYTHROUGH: %d passed, %d failed ====" % [_passes, _fails])
	SaveSystem.delete_all_in_profile()
	get_tree().quit(1 if _fails > 0 else 0)


func _drills() -> void:
	await frames(10)
	GameState.new_campaign("standard")
	Mission.dev_jump(30)
	GameState.data["clock"] = 9.0 * 60.0
	Weather.s()["next"] = GameState.clock() + 6000.0
	main.ui.show_title(false)
	main.ui.clear_menus()
	await main.enter_world("interior", "start", null, 0.0, true)
	await secs(0.6)
	Mission.complete_dialogue("ch4_brief")
	print("-- the MX-3 in the garage")
	var mp := ShipLayout.MINER
	await tp(mp + Vector3(4.5, 0.05, 3.0), atan2(4.5, 3.0))
	main.camera.zoom = 7.0
	await secs(0.8)
	await shot("d01_mx3_garage")
	await tp(mp + Vector3(-1.0, 0.05, 3.2), 0.0)
	main.camera.zoom = 6.0
	await secs(0.6)
	await shot("d02_mx3_garage_front")

	print("-- the pod and its crates")
	await leave_ship()
	await tp(g(Habitat.LANDING + Vector2(-2.5, 4.0)), 0.6)
	main.camera.zoom = 8.0
	await secs(1.0)
	await shot("d03_pod_crates")
	Habitat.rover()["follow"] = false
	Habitat.rover()["goto"] = []
	_put_rover(Habitat.LANDING + Vector2(-2.6, 2.6), -0.9)
	await secs(0.8)
	check(act_ok("pod"), "R-2 lifts the crates out")
	await secs(2.2)
	await shot("d04_arm_in_pod")
	await secs(3.5)
	await shot("d05_crates_on_r2")
	_put_rover(Habitat.LOADER + Vector2(1.5, 1.5), 0.0)
	await secs(0.5)
	check(act_ok("loader"), "crates unloaded")
	check(act_ok("pod"), "pod ordered cut up")
	await fast(func() -> bool: return Works.robot_job().get("kind", "") == "salvage_pod" and str(Works.robot_job()["state"]) == "working", 200.0)
	await wide(Habitat.LANDING + Vector2(-4, 5), 12.0, 0.6)
	await secs(1.0)
	await shot("d06_pod_salvage")
	await fast(func() -> bool: return Chapter3.pod_state() == "gone", 200.0)
	check(Chapter3.pod_state() == "gone", "pod gone")

	print("-- a storm: covers, the garage")
	Weather.s()["next"] = GameState.clock()
	await fast(func() -> bool: return Weather.pending(), 5.0, false)
	check(Weather.rover_storm() == "going", "R-2 heads for the garage")
	await wide(WorldLayout.GARAGE_FRONT + Vector2(4.0, 6.0), 14.0, 0.5)
	await secs(0.5)
	# The covers: thrown by hand at the bed next to the ship.
	var bed := "north"
	for p in Habitat.PATCH_ORDER:
		if not Habitat.plants_in(p).is_empty():
			bed = p
			break
	await tp(flag_pos(bed) + Vector3(-3.0, 0.2, 3.0), 0.8)
	main.camera.zoom = 12.0
	await secs(0.8)
	Weather.cover(bed)
	await secs(0.45)
	await shot("d07_cover_thrown")
	await secs(0.5)
	await shot("d08_cover_opening")
	await secs(1.5)
	await shot("d09_cover_done")
	# R-2 home and the heavy unit in.
	await wide(WorldLayout.GARAGE_FRONT + Vector2(3.0, 5.0), 13.0, 0.4)
	await fast(func() -> bool: return Habitat.rover_pos().distance_to(WorldLayout.GARAGE_FRONT) < 12.0, 60.0, false)
	await secs(1.0)
	await shot("d10_r2_driving_home")
	await fast(func() -> bool: return Weather.rover_storm() == "in", 60.0, false)
	await secs(1.2)
	await shot("d11_r2_through_door")
	Weather.shelter_robot()
	await fast(func() -> bool: return Weather.sheltered(), 200.0, false)
	await secs(2.0)
	await shot("d12_heavy_at_door")
	await secs(2.2)
	await shot("d13_heavy_in")
	await secs(4.0)
	await shot("d14_door_closed")
	await enter_ship()
	await tp(ShipLayout.ROVER_GARAGE + Vector3(3.0, 0.05, 2.5), 0.9)
	main.camera.zoom = 8.0
	await secs(0.8)
	await shot("d15_r2_in_garage")
	await fast(func() -> bool: return Weather.phase() == "clear" and Weather.rover_storm() == "", 600.0)
	check(Weather.rover_storm() == "", "R-2 back after the storm")

	print("-- R-2 over the pipe")
	await leave_ship()
	var seg: Array = Works.pipe_segments()[1]
	var a: Vector2 = seg[0]
	var b: Vector2 = seg[1]
	var mid := a.lerp(b, 0.5)
	var nrm := (b - a).normalized().orthogonal()
	Habitat.rover()["goto"] = []
	Habitat.rover()["follow"] = true
	_put_rover(mid - nrm * 6.0, 0.0)
	await tp(g(mid - nrm * 3.0), atan2(-nrm.x, -nrm.y))
	main.camera.zoom = 9.0
	await secs(1.5)
	await tp(g(mid + nrm * 4.0), atan2(-nrm.x, -nrm.y))
	var best := 0.0
	var w := 0.0
	var props3: Ch3Props = main.world.props3
	while w < 4.0:
		await frames(1)
		w += get_process_delta_time()
		var bump := props3._pipe_bump(Habitat.rover_pos()).x
		if bump > 0.2 and bump > best:
			best = bump
			await shot("d16_r2_over_pipe")
	check(best > 0.2, "R-2 lifted over the pipe (%.2f m)" % best)

	print("-- the MX-3 at the drift")
	Chapter4.dev_complete()
	await wide(Chapter4.MX_MINE + Vector2(-5, 5), 10.0, 0.9)
	await secs(1.5)
	await shot("d17_mx3_outside")

	print("-- R-2 loads ore at the chute and follows home")
	Chapter4.m()["chute"] = 6
	Chapter4.m()["rover_ore"] = 0
	Habitat.rover()["cargo"] = ""
	Habitat.rover()["goto"] = []
	Habitat.rover()["follow"] = true
	_put_rover(Chapter4.CHUTE + Vector2(-3.5, 2.5), 0.0)
	await tp(g(Chapter4.CHUTE + Vector2(-1.5, 2.8)), PI / 2)
	await secs(0.5)
	check(act_ok("chute") and Chapter4.rover_ore() == 6, "R-2 loaded at the chute")
	var props3b: Ch3Props = main.world.props3
	var t2 := 0.0
	while not props3b._job.is_empty() and t2 < 15.0:
		await secs(0.5)
		t2 += 0.5
	if not props3b._job.is_empty():
		print("     job stuck: drive=%s i=%d pos=%s rot=%.2f" % [props3b._job["drive"], int(props3b._job["i"]), Habitat.rover_pos(), props3b._rover.rotation.y])
	check(props3b._job.is_empty(), "the arm job ends (%.1f s)" % t2)
	var q2 := Vector2(50, 2)
	await tp(g(q2), PI / 2)
	await _rover_catch_up(q2)
	check(Habitat.rover_pos().distance_to(q2) < 6.0, "R-2 follows away from the chute (at %s)" % Habitat.rover_pos())


func _put_rover(q: Vector2, yaw: float) -> void:
	Habitat.set_rover_pos(q, yaw)
	var p3: Ch3Props = main.world.props3
	p3._rover.position = Chapter3.ground(q)
	p3._rover.rotation.y = yaw
