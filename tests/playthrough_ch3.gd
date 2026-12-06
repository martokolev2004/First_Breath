extends "res://tests/playthrough_ch2.gd"
## Rendered route through Chapter 3 "Something Green", starting from the end of Chapter 2.
## Run (needs a display; Xvfb works):
##   godot --path . res://tests/playthrough_ch3.tscn -- --shots=/some/dir


func flag_pos(p: String) -> Vector3:
	var q := Habitat.patch_pos(p) + Vector2(0.0, -float(Habitat.PATCHES[p]["r"]) * 0.2)
	return Chapter3.ground(q)


func use_patch(p: String) -> bool:
	return await use("patch_" + p, flag_pos(p), Vector3(-1, 0, 1), 1.3)


## Rests at the terminal until morning; returns once the summary is closed.
func rest_morning(what: String) -> void:
	var why: String = main.start_rest_morning()
	check(why == "", "rest until morning starts (%s)" % what)
	var t := 0.0
	while main.mode == main.Mode.WAIT and t < 90.0:
		await secs(0.25)
		t += 0.25
	await secs(0.3)
	await shot("c3_rest_" + what)
	check(main.mode == main.Mode.MENU and find_button(main.ui, "Continue") != null, "rest summary shown (%s)" % what)
	main.close_pause()
	await secs(0.3)


func wide(center: Vector2, zoom: float, yaw := 0.8) -> void:
	await tp(g(center), yaw)
	main.camera.zoom = zoom
	await secs(0.8)


func _route() -> void:
	await frames(10)
	print("-- start of Chapter 3 (from the end of Chapter 2)")
	GameState.new_campaign("standard")
	Mission.dev_jump(20)
	GameState.data["clock"] = 9.0 * 60.0
	main.ui.show_title(false)
	main.ui.clear_menus()
	await main.enter_world("interior", "start", null, 0.0, true)
	await secs(0.6)
	check(Mission.objective()["title"] == "Report to Earth", "objective: report to Earth")
	await use("terminal", Vector3(2.0, 0.05, -3.9), Vector3(0, 0, 1), 1.0)
	check(main.mode == main.Mode.DIALOGUE, "Earth channel opens")
	await secs(1.2)
	await tap("interact")
	await secs(1.0)
	await shot("c3_01_botanist")
	await tap("skip")
	await secs(0.4)
	check(flag(Chapter3.BRIEF), "botany briefing done")

	print("-- Part 7: first roots")
	await leave_ship()
	await wide(WorldLayout.basin_site() + Vector2(-6, 16), 34.0)
	await shot("c3_02_survey_flags")
	check(await use_patch("inlet"), "Inlet Flats flag highlighted")
	check(await use_patch("lee"), "Spoil Lee flag highlighted")
	check(flag(Chapter3.SAMPLES), "two ground samples taken")
	await enter_ship()
	await tp(Vector3(9.5, 0.05, -1.5), -PI / 2)
	await use("lab", ShipLayout.LAB, Vector3(0, 0, 1), 1.0)
	check(flag(Chapter3.COMPARED) and main.mode == main.Mode.MENU, "comparison shown")
	await shot("c3_03_comparison")
	main.close_pause()
	await secs(0.3)
	await use("lab", ShipLayout.LAB, Vector3(0, 0, 1), 1.0)
	check(flag(Chapter3.STARTER_SOWN), "starter seeds sown in the lab propagator")
	check(await rest_until(func() -> bool: return not Chapter3.germinating(), 60.0), "seedlings germinated while resting")
	main.camera.zoom = 6.0
	await secs(1.2)
	await shot("c3_03b_seedlings_lab")
	await use("lab", ShipLayout.LAB, Vector3(0, 0, 1), 1.0)
	check(flag(Chapter3.STARTERS_TAKEN), "seedling trays collected")
	await leave_ship()
	check(await use_patch("inlet"), "plant Dewfan at Inlet Flats")
	check(await use_patch("south"), "plant Shelterbrush at South Bank")
	check(flag(Chapter3.PLANTED), "both starters planted")
	check(await use("lake_shore", g(Chapter3.lake_shore(), 0.0), Vector3(-1, 0, -1), 1.2), "water point highlighted")
	check(int(Habitat.h()["canister"]) == 2, "canister filled")
	await use_patch("inlet")
	main.camera.zoom = 9.0
	await secs(0.5)
	await shot("c3_04_watering")
	await use_patch("south")
	check(flag(Chapter3.WATERED), "both seedlings watered")
	await secs(1.5)
	await shot("c3_05_seedlings")

	print("-- Part 8: leave it running")
	await enter_ship()
	await use("terminal", Vector3(2.0, 0.05, -3.9), Vector3(0, 0, 1), 1.0)
	await tap("skip")
	await secs(0.4)
	check(flag(Chapter3.IRR_TALK), "irrigation briefing done")
	await leave_ship()
	check(await use("manifold", g(Habitat.MANIFOLD, 0.0), Vector3(-1, 0, -1), 1.4), "manifold site highlighted")
	check(await rest_until(func() -> bool: return flag(Chapter3.MANIFOLD), 60.0), "rest until the manifold is installed")
	await use_patch("inlet")
	await use_patch("south")
	check(flag(Chapter3.BRANCHES), "drip branches connected")
	await wide(Habitat.MANIFOLD + Vector2(2, 6), 20.0)
	await shot("c3_06_manifold")
	await enter_ship()
	await tp(Vector3(10.25, 0.05, -0.6), PI)
	await drive(Vector3(0, 0, 1), 0.9)
	check(main.player.global_position.z > 0.9, "walked through the open grow-room door (z %.1f)" % main.player.global_position.z)
	await use("grow_tray", ShipLayout.GROW_TRAY, Vector3(-1, 0, 0), 1.0)
	check(flag(Chapter3.SOWN), "Veilbloom sown; rover scheduled")
	await secs(0.5)
	await shot("c3_07_grow_room")
	await tp(Vector3(2.0, 0.05, -2.9), 0.0)
	main.open_overlay("terminal")
	main.ui.open_terminal("irrigation")
	await secs(0.4)
	await shot("c3_08_irrigation_page")
	main.close_overlay()
	await rest_morning("night1")
	check(flag(Chapter3.ROVER_LANDED), "rover pod landed in its window")
	check(flag(Chapter3.VEIL_READY), "Veilbloom ready in the grow room")
	await tp(Vector3(12.0, 0.05, 0.3), PI)
	await secs(0.3)
	await shot("c3_09_veil_ready")
	await use("grow_tray", ShipLayout.GROW_TRAY, Vector3(-1, 0, 0), 1.0)
	check(flag(Chapter3.POTTED), "Veilbloom potted")

	print("-- Part 9: special delivery")
	await leave_ship()
	await wide(Habitat.LANDING + Vector2(-5, 7), 14.0, 0.5)
	await shot("c3_10_pod")
	check(await use("rover", Chapter3.ground(Habitat.LANDING) + Vector3(0, 0, 1.6), Vector3(0, 0, 1), 1.4), "landing pod highlighted")
	check(flag(Chapter3.ROVER_ACTIVE), "rover unpacked")
	await tp(g(Habitat.LOADER + Vector2(2.5, 1.5)), 0.5)
	await secs(4.0)
	var props: Ch3Props = main.world.props3
	var rp := Habitat.rover_pos()
	check(rp.distance_to(Habitat.LOADER) < 7.0, "rover followed to the loader (%.1f m)" % rp.distance_to(Habitat.LOADER))
	await shot("c3_11_rover_follows")
	await use("loader", g(Habitat.LOADER, 0.0), Vector3(1, 0, 1), 1.3)
	check(flag(Chapter3.LOADED), "Veilbloom on the rover")
	main.camera.zoom = 9.0
	await secs(3.2)
	await shot("c3_11b_arm_loading")
	var waited := 0.0
	while not props._job.is_empty() and waited < 12.0:
		await secs(0.25)
		waited += 0.25
	check(props._job.is_empty() and props._rover_cargo.visible, "rover arm put the pot on its bed")
	await tp(flag_pos("south") + Vector3(-1.0, 0.25, 1.0), 0.8)
	await secs(5.0)
	check(Habitat.rover_near(Habitat.patch_pos("south"), 8.0), "rover followed to South Bank")
	check(await use_patch("south"), "South Bank flag highlighted")
	check(flag(Chapter3.RARE) and Chapter3.veil_site() == "south", "Veilbloom planted at South Bank")
	main.camera.zoom = 11.0
	await secs(1.0)
	await shot("c3_12_veil_planted")
	check(props != null, "chapter 3 props present")

	print("-- irrigation failure, growth and spread")
	await rest_morning("failure")
	check(str(Habitat.h()["fault"]) == "airlock" and flag(Chapter3.FAILED), "rest stopped at the irrigation failure")
	check(await use("manifold", g(Habitat.MANIFOLD, 0.0), Vector3(-1, 0, -1), 1.4), "manifold highlighted")
	check(flag(Chapter3.RESTORED) and Habitat.manifold_ok(), "manifold restored")
	var nights := 0
	while not flag(Chapter3.SPREAD) and nights < 8:
		await rest_morning("night%d" % (nights + 2))
		nights += 1
	check(flag(Chapter3.SPREAD), "first spread after %d nights" % nights)
	var sp := Chapter3.spread_patch()
	await wide(WorldLayout.basin_site() + Vector2(-4, 18), 30.0)
	await shot("c3_13_shore_after")
	main.open_overlay("map")
	main.ui.map_view.layer = "greenery"
	main.ui.map_view.queue_redraw()
	await secs(0.3)
	await shot("c3_14_map_greenery")
	main.ui.map_view.layer = "compare"
	main.ui.map_view.queue_redraw()
	await secs(0.3)
	await shot("c3_15_map_compare")
	main.close_overlay()
	await tp(flag_pos(sp) + Vector3(2, 0.25, 2), 0.8)
	main.camera.zoom = 10.0
	await secs(0.5)
	main.do_scan()
	await secs(0.8)
	await shot("c3_16_survey_spread")
	check(flag(Chapter3.SURVEYED), "new growth surveyed")
	await enter_ship()
	await use("terminal", Vector3(2.0, 0.05, -3.9), Vector3(0, 0, 1), 1.0)
	await tap("skip")
	await secs(2.6)
	await shot("c3_17_chapter3_card")
	check(flag(Chapter3.CH3), "Chapter 3 complete")
	check(bool(SaveSystem.read_slot("checkpoint_ch3")["ok"]), "Chapter 3 checkpoint saved")
