extends "res://tests/playthrough.gd"
## Rendered route through Chapter 2 "The Dry Bore", starting from the end of Chapter 1.
## Run (needs a display; Xvfb works):
##   godot --path . res://tests/playthrough_ch2.tscn -- --shots=/some/dir


func g(p: Vector2, lift := 0.25) -> Vector3:
	return Chapter2.ground(p, lift)


## Teleports next to a target and faces it, then checks the highlight.
func approach(target: Vector3, from_dir: Vector3, dist := 1.2) -> void:
	var p := target + from_dir.normalized() * dist
	if main.world_name == "exterior":
		p.y = Terrain.height(p.x, p.z) + 0.25
	else:
		p.y = target.y + 0.1
	var d := target - p
	await tp(p, atan2(-d.x, -d.z))


func use(id: String, target: Vector3, from_dir := Vector3(0, 0, 1), dist := 1.2) -> bool:
	await approach(target, from_dir, dist)
	# A machine parked beside the target can push E-1 out of reach: try the other sides.
	for alt in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		if focus_id() != id or main.player.focus_in_range:
			break
		if alt != from_dir.normalized():
			await approach(target, alt, dist)
	var got := focus_id()
	if got != id:
		print("     focus was '%s', wanted '%s'" % [got, id])
		return false
	await tap("interact")
	await secs(0.4)
	return true


func rest_until(cond: Callable, limit := 60.0) -> bool:
	var t := 0.0
	while not cond.call() and t < limit:
		if main.mode == main.Mode.PLAY and Works.busy():
			main.start_wait()
		await secs(0.25)
		t += 0.25
	if main.mode == main.Mode.WAIT:
		main.stop_wait("test")
	return cond.call()


func enter_ship() -> void:
	await tp(Vector3(3.0, 0.4, 9.5), 0.0)
	# A dragged crate is slow on the ramp: keep pulling until the ship takes E-1 in.
	await drive(Vector3(0, 0, -1), 1.6)
	var t := 0.0
	while Works.towing() != "" and t < 9.0:
		await drive(Vector3(0, 0, -1), 0.4)
		t += 0.4
	await secs(1.2)
	# A machine crossing the ramp foot can stop E-1: wait for it and try again.
	for i in 4:
		if main.world_name != "exterior" or Works.towing() != "":
			break
		await secs(2.0)
		await tp(Vector3(3.0, 0.4, 9.5), 0.0)
		await drive(Vector3(0, 0, -1), 1.6)
		await secs(1.2)


func leave_ship() -> void:
	await tp(Vector3(3.5, 0.05, 4.0), PI)
	await drive(Vector3(0, 0, 1), 2.2)
	await secs(1.4)


func _route() -> void:
	await frames(10)
	print("-- start of Chapter 2 (from the end of Chapter 1)")
	GameState.new_campaign("standard")
	Mission.dev_jump(13)
	main.ui.show_title(false)
	main.ui.clear_menus()
	await main.enter_world("interior", "start", null, 0.0, true)
	await secs(0.6)
	check(Mission.objective()["title"] == "Report to the Meridian", "objective: report to the Meridian")
	await use("terminal", Vector3(2.0, 0.05, -3.9), Vector3(0, 0, 1), 1.0)
	check(main.mode == main.Mode.DIALOGUE, "Meridian channel opens")
	await shot("c2_01_site_brief")
	await tap("skip")
	await secs(0.4)
	check(flag(Chapter2.SITE_TALK), "site briefing done")
	await use("cargo_bay", ShipLayout.BAY_DOOR, Vector3(1, 0, 0), 1.0)
	check(flag(Chapter2.AWAKE), "heavy unit woken")
	await secs(3.0)
	await shot("c2_02_heavy_leaves")

	print("-- Part 4: mark the test site")
	await leave_ship()
	check(main.world_name == "exterior", "outside again")
	var props: Ch2Props = main.world.props
	check(props != null and props.robot.visible, "heavy unit parked outside")
	await tp(g(WorldLayout.HEAVY_HOME + Vector2(6, 5)), 0.6)
	main.camera.zoom = 16.0
	await secs(0.8)
	await shot("c2_03_heavy_outside")
	# The prospect zone: pick three sites inside it, kept apart.
	var zc := WorldLayout.PROSPECT_CENTER
	var sites := [zc + Vector2(-4.0, -3.5), zc + Vector2(5.0, 2.0), zc + Vector2(-2.0, 6.0)]
	await tp(g(zc + Vector2(12.0, 0.0)), 0.0)
	await secs(0.3)
	check(focus_id() != "bore_spot", "no bore site offered outside the zone")
	for k in sites.size():
		var sp: Vector2 = sites[k]
		await tp(g(sp + Vector2(0.0, 1.2)), 0.0)
		await secs(0.3)
		check(focus_id() == "bore_spot", "bore site %d offered here (focus %s)" % [k + 1, focus_id()])
		await tap("interact")
		await secs(0.4)
		if k == 0:
			await shot("c2_04a_site_marked")
	check(Chapter2.bores_planted() == 3 and Works.has_open("drill_test"), "three bore sites marked, bores queued")
	var t := 0.0
	while (Works.robot_job().is_empty() or str(Works.robot_job()["state"]) != "working") and t < 40.0:
		await secs(0.5)
		t += 0.5
	await tp(g(sites[0] + Vector2(7, 7)), 0.8)
	main.camera.zoom = 18.0
	await secs(6.0)
	await shot("c2_04_drilling")
	check(str(Works.robot()["phase"]) != "", "heavy unit working on site (%s)" % Works.robot()["phase"])
	check(await rest_until(func() -> bool: return flag(Chapter2.BORE_DONE), 90.0), "rest until all three bores end: dry")
	for k in 3:
		var bxy := Chapter2.bore_xy(k)
		check(await use("bore_%d" % (k + 1), g(bxy + Vector2(1.2, -1.0), 0.0), Vector3(1, 0, 0), 1.3), "core tray %d highlighted" % (k + 1))
	check(flag(Chapter2.CORE), "three cores collected")
	await tp(g(Chapter2.bore_xy(Chapter2.strongest_bore()) + Vector2(3, 3)), 0.8)
	await secs(0.3)
	main.do_scan()
	await secs(0.5)
	check(flag(Chapter2.HOLLOW), "scan at the bore reveals the hollow")
	await shot("c2_05_hollow_scan")
	check(await rest_until(func() -> bool: return flag(Chapter2.DRILL_LOST)), "probe ends with the drill head lost")

	print("-- Part 5: down into the ravine")
	var gap := WorldLayout.cave_gap()
	await tp(g(gap - WorldLayout.ravine_dir() * 5.0), 0.0)
	main.camera.zoom = 14.0
	await secs(0.6)
	await shot("c2_06_cavity_gap")
	check(await use("cave_gap", g(gap - WorldLayout.ravine_dir() * 0.6, 0.0), Vector3(-WorldLayout.ravine_dir().x, 0, -WorldLayout.ravine_dir().y), 1.3), "cavity gap highlighted")
	await secs(1.6)
	check(main.world_name == "cave" and GameState.env_drain > 1.0, "inside the cavity; cold drain active")
	await secs(0.6)
	await shot("c2_07_cave_entry")
	var b0 := GameState.battery()
	await drive(Vector3(1, 0, 0), 1.0)
	await use("cave_down_1", Vector3(3.3, 0.0, 0.0), Vector3(-1, 0, 0), 0.8)
	await secs(2.5)
	check(main.player.global_position.y < -1.5, "grip descent to the first ledge")
	await use("cave_down_2", Vector3(9.3, CaveWorld.LEDGE_A_Y, 0.0), Vector3(-1, 0, 0), 0.8)
	await secs(2.5)
	await use("cave_down_3", Vector3(15.3, CaveWorld.LEDGE_B_Y, 0.0), Vector3(-1, 0, 0), 0.8)
	await secs(2.5)
	check(main.player.global_position.y < CaveWorld.FLOOR_Y + 0.6, "down on the cavern floor")
	check(GameState.battery() < b0, "climbing and cold cost charge (%.1f → %.1f)" % [b0, GameState.battery()])
	await drive(Vector3(1, 0, 0.3), 1.5)
	await secs(0.5)
	await shot("c2_08_cave_floor_beacon")
	check(await use("drill_head", CaveWorld.DRILL_HEAD, Vector3(-1, 0, 0), 1.0), "drill head highlighted")
	check(flag(Chapter2.HEAD), "drill head recovered")
	check(await use("ice_sample", CaveWorld.ICE, Vector3(0, 0, 1), 1.2), "ice highlighted")
	check(flag(Chapter2.ICE), "ice sample taken")
	await shot("c2_09_ice")
	print("-- cavity save / reload")
	main._capture_player()
	SaveSystem.save("slot_2", "cavity")
	main.load_game("slot_2")
	await secs(1.8)
	check(main.world_name == "cave" and main.player.global_position.y < CaveWorld.FLOOR_Y + 1.0, "reload restores the cavity and the floor position")
	print("-- the physical way back up")
	await tp(CaveWorld.RAMP_LOW + Vector3(1.5, 0.15, 0), PI / 2.0)
	await drive(Vector3(-1, 0, 0), 9.0)
	await secs(0.3)
	var pp: Vector3 = main.player.global_position
	check(pp.y > CaveWorld.LANDING_Y - 0.4 and pp.x < -1.5, "drove up the ramp to the landing (%s)" % pp)
	await shot("c2_10_ramp_top")
	check(await use("cave_lip_up", Vector3(-4.0, CaveWorld.LANDING_Y, 6.9), Vector3(0, 0, 1), 0.8), "lip highlighted")
	await secs(2.0)
	check(main.player.global_position.y > -0.3, "climbed the lip to the entrance shelf")
	# Drive to the exit for real (a guard once cut the shelf corner off from it).
	await drive(Vector3(-0.08, 0, -1), 2.2)
	await secs(0.3)
	var ex: Vector3 = main.player.global_position
	check(Vector2(ex.x - CaveWorld.EXIT.x, ex.z - CaveWorld.EXIT.z).length() < 2.6, "drove from the lip to the exit (%s)" % ex)
	check(focus_id() == "cave_exit", "exit highlighted (focus %s)" % focus_id())
	await tap("interact")
	await secs(0.4)
	await secs(1.6)
	check(main.world_name == "exterior", "back in the valley")
	var rp := props_robot()
	check(await use("heavy_robot", rp, Vector3(1, 0, 1), 2.6), "heavy unit highlighted")
	check(flag(Chapter2.REFIT), "drill head refitted")
	await enter_ship()
	check(main.world_name == "interior", "back in the ship")
	await use("lab", ShipLayout.LAB, Vector3(0, 0, 1), 1.0)
	check(flag(Chapter2.CORE_STORED) and flag(Chapter2.ICE_STORED), "samples stored")
	await use("terminal", Vector3(2.0, 0.05, -3.9), Vector3(0, 0, 1), 1.0)
	await tap("skip")
	await secs(0.4)
	check(flag(Chapter2.WATER_TALK), "water briefing done")

	print("-- Part 6: bring water home")
	await leave_ship()
	for c in ["C1", "C2", "C3", "C4", "C5", "C6"]:
		var cp: Vector2 = WorldLayout.CRATES[c]["pos"]
		check(await use("crate_" + c, g(cp, 0.0), Vector3(0, 0, 1), 1.5), "crate %s highlighted" % c)
		if c == "C4":
			await drive(Vector3(0, 0, 1), 1.5)
			await shot("c2_11_towing")
		await enter_ship()
		check(Works.crate_state(c) == "delivered", "crate %s delivered by towing it into the ship" % c)
		if c != "C6":
			await leave_ship()
	await use("workbench", ShipLayout.WORKBENCH + Vector3(0, 0, -0.7), Vector3(0, 0, -1), 1.0)
	check(Works.inv("pump_impeller") == 1, "parts reclaimed at the work area")
	await use("terminal", Vector3(2.0, 0.05, -3.9), Vector3(0, 0, 1), 1.0)
	main.ui.open_terminal("fab")
	await secs(0.3)
	check(await click("Queue: fabricate the pump unit"), "pump ordered from the fabrication page")
	check(Works.has_open("fab_pump"), "pump job in the queue")
	await shot("c2_12_terminal_fab")
	main.ui.open_terminal("queue")
	await secs(0.3)
	await shot("c2_13_terminal_queue")
	await tap("pause")
	await secs(0.3)
	await leave_ship()
	check(await use("basin_marker", g(WorldLayout.basin_site() + Vector2(-8, -3), 0.0), Vector3(-1, 0, -1)), "basin marker spot highlighted")
	var front := Terrain.RAVINE_A - WorldLayout.ravine_dir() * 1.5
	check(await use("rockfall", g(front, 0.0), Vector3(-WorldLayout.ravine_dir().x, 0, -WorldLayout.ravine_dir().y), 1.5), "rockfall highlighted")
	check(Works.has_open("excavate_basin") and Works.has_open("clear_rockfall"), "site jobs queued by markers")
	await tap("construction")
	await secs(0.4)
	check(main.mode == main.Mode.OVERLAY and main.ui.route_view.visible, "construction view opens with [B]")
	var rv: RouteView = main.ui.route_view
	rv.add_anchor(Vector2(-20.0, 1.0))
	await secs(0.2)
	await shot("c2_14_route_invalid")
	check(not bool(Works.check_route(Works.w()["route"]["draft"])["valid"]), "a bad anchor shows as invalid")
	rv._undo()
	var route: Array = load("res://tests/test_runner.gd").find_route()
	for a in route:
		rv.add_anchor(Vector2(float(a[0]), float(a[1])))
	await secs(0.3)
	await shot("c2_15_route_valid")
	check(await click("Confirm route and queue the work"), "confirm clicked")
	check(bool(Works.w()["route"]["confirmed"]) and Works.has_open("fab_pipe"), "route confirmed: pipe fabrication and install queued")
	await tap("construction")
	await secs(0.3)
	await tp(g(WorldLayout.intake() + Vector2(10, 12)), 0.7)
	main.camera.zoom = 22.0
	check(await rest_until(func() -> bool: return flag(Chapter2.INSTALLED), 90.0), "rest until the pipeline is installed")
	await secs(0.5)
	await shot("c2_16_pipeline")
	var sw := Chapter2._pump_switch_pos()
	check(await use("pump_switch", g(sw, 0.0), Vector3(1, 0, 1)), "pump switch highlighted")
	check(Works.pump_on(), "pump running")
	await rest_until(func() -> bool: return Works.pump_fault() != "", 30.0)
	check(Works.pump_fault() == "clog" and main.mode == main.Mode.PLAY, "rest stopped at the strainer fault")
	await shot("c2_17_clog")
	check(await use("strainer", g(WorldLayout.intake() + WorldLayout.ravine_dir() * 1.6, 0.0), -Vector3(WorldLayout.ravine_dir().x, 0, WorldLayout.ravine_dir().y), 1.2), "strainer highlighted")
	check(Works.pump_fault() == "", "strainer cleared")
	await use("pump_switch", g(sw, 0.0), Vector3(1, 0, 1))
	check(Works.pump_on(), "pump restarted")
	check(await rest_until(func() -> bool: return flag(Chapter2.LAKE_FULL), 60.0), "rest until the lake is full")
	await tp(g(WorldLayout.basin_site() + Vector2(-14, 10)), 0.9)
	main.camera.zoom = 24.0
	await secs(1.0)
	await shot("c2_18_lake")
	check(await use("lake_gauge", g(Chapter2._gauge_pos(), 0.0), Vector3(1, 0, 1)), "lake gauge highlighted")
	check(flag(Chapter2.INSPECTED), "lake readings inspected")
	await enter_ship()
	await use("terminal", Vector3(2.0, 0.05, -3.9), Vector3(0, 0, 1), 1.0)
	await tap("skip")
	await secs(2.6)
	await shot("c2_19_chapter2_card")
	check(flag(Chapter2.CH2), "Chapter 2 complete")
	check(bool(SaveSystem.read_slot("checkpoint_ch2")["ok"]), "Chapter 2 checkpoint saved")


func props_robot() -> Vector3:
	return Chapter2.ground(Works.robot_pos(), 0.0)
