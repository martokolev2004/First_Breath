extends "res://tests/playthrough_ch2.gd"
## Rendered route through Chapter 3 "Something Green", starting from the end of Chapter 2.
## Run (needs a display; Xvfb works):
##   godot --path . res://tests/playthrough_ch3.tscn -- --shots=/some/dir


func flag_pos(p: String) -> Vector3:
	return Chapter3.ground(Habitat.flag_xz(p))


func use_patch(p: String) -> bool:
	# Something else (the heavy unit, R-2) can stand in front of the flag: walk round it.
	for d: Vector3 in [Vector3(-1, 0, 1), Vector3(1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, -1)]:
		if await use("patch_" + p, flag_pos(p), d, 1.3):
			return true
	return false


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


## Runs the simulation quickly (logic only) until cond() holds; keeps the strainer clean
## and tends storms the way a player would, unless told not to.
func fast(cond: Callable, limit := 2000.0, tend := true) -> bool:
	var t := 0.0
	var n := 0
	while t < limit:
		if cond.call():
			return true
		Works.step(1.0)
		GameState.advance_clock(1.0)
		t += 1.0
		if Works.pump_fault() == "clog":
			Works.clear_clog()
		if tend:
			if Weather.pending():
				if bool(Works.robot()["awake"]):
					Weather.shelter_robot()
				for p in Weather.uncovered_beds():
					Weather.cover(str(p))
				if not Weather.pump_held():
					Weather.hold_pump()
			elif Weather.phase() == "clear":
				Weather.clean_robot()
				for k in Weather.sand().duplicate():
					Weather.clear_sand(int(k))
				for p in Weather.broken().duplicate():
					Weather.fix_flag(str(p))
				for p in Weather.covers_out().duplicate():
					Weather.uncover(str(p))
				if Weather.pump_held():
					Weather.release_pump()
		n += 1
		if n % 120 == 0:
			await frames(1)
	return cond.call()


func plant_tray_at(p: String) -> bool:
	if not Chapter3.carrying_tray():
		return false
	return bool(Mission.act("patch_" + p).get("ok", false))


func raise_tray() -> String:
	Mission.act("lab", {"auto": true})
	var k := str(Chapter3.tray()["k"])
	await fast(func() -> bool: return not Chapter3.tray_growing(), 120.0)
	Mission.act("lab", {"auto": true})
	await fast(func() -> bool: return not Habitat.is_night(), 1440.0)
	return k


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
	check(Mission.objective()["title"] == "Report to the Meridian", "objective: report to the Meridian")
	await use("terminal", Vector3(2.0, 0.05, -3.9), Vector3(0, 0, 1), 1.0)
	check(main.mode == main.Mode.DIALOGUE, "Meridian channel opens")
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
	# The flag is raised by the chapter's periodic check (and the branches may still be going in).
	await fast(func() -> bool: return flag(Chapter3.BRANCHES), 60.0)
	if not flag(Chapter3.BRANCHES):
		print("     branches: sites ", Chapter3.starter_sites(), " inlet ", Habitat.has_branch("inlet"), " south ", Habitat.has_branch("south"), " | ", Mission.availability("patch_inlet"), " | ", Mission.prompt("patch_inlet"), " | ", Mission.prompt("patch_south"))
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
	while not props._job.is_empty() and waited < 30.0:
		await secs(0.25)
		waited += 0.25
	if not (props._job.is_empty() and props._rover_cargo.visible):
		print("DBG job=", props._job, " cargo=", props._rover_cargo.visible, " r=", Habitat.rover(), " rpos=", props._rover.position, " storm=", Weather.phase(), " clock=", GameState.clock())
	check(props._job.is_empty() and props._rover_cargo.visible, "rover arm put the pot on its bed")
	await tp(flag_pos("south") + Vector3(-1.0, 0.25, 1.0), 0.8)
	var wf := 0.0
	while not Habitat.rover_near(Habitat.patch_pos("south"), 8.0) and wf < 20.0:
		await secs(0.5)
		wf += 0.5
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
		# As a player would: keep the intake strainer clean between rests.
		if Works.pump_fault() == "clog" or Works.silt() > 0.6:
			Works.clear_clog() if Works.pump_fault() == "clog" else Works.clean_strainer()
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
	await secs(1.0)
	check(flag(Chapter3.VERIFIED) and not flag(Chapter3.CH3), "survey verified; the chapter goes on")

	print("-- dust storm")
	await fast(func() -> bool: return Weather.pending(), 300.0, false)
	check(Weather.pending(), "storm forecast")
	await secs(0.6)
	await shot("c3_18_storm_forecast")
	Mission.act("heavy_robot")
	for p in Weather.uncovered_beds():
		Mission.act("patch_" + str(p))
	Mission.act("pump_switch")
	var pr: Array = Weather.prep()
	check(int(pr[0]) == int(pr[1]), "storm preparation complete (%d of %d)" % [int(pr[0]), int(pr[1])])
	await leave_ship()
	await wide(WorldLayout.basin_site() + Vector2(-6, 16), 30.0)
	await shot("c3_19_beds_covered")
	await fast(func() -> bool: return Weather.in_storm() and Weather.intensity() >= 1.0, 400.0, false)
	await secs(1.5)
	await shot("c3_20_storm")
	await fast(func() -> bool: return Weather.phase() == "clear", 200.0, false)
	await secs(1.0)
	check(Weather.storms_seen() == 1 and not Weather.sand().is_empty(), "storm passed: sand on the pipe")
	var sp_pts := Works.route_points(Works.w()["route"]["draft"])
	var sk := int(Weather.sand()[0])
	var sq: Vector2 = sp_pts[sk].lerp(sp_pts[sk + 1], 0.5)
	await wide(sq + Vector2(-2, 4), 12.0)
	await shot("c3_21_sand_drift")
	check(await use("sand_%d" % sk, g(sq, 0.0), Vector3(-1, 0, 1), 1.6), "sand drift highlighted")
	await fast(func() -> bool: return Weather.repairs().is_empty(), 5.0)
	check(Weather.repairs().is_empty(), "storm damage repaired")

	print("-- new species and the far beds")
	var k1: String = await raise_tray()
	check(k1 == "saltcress" and Chapter3.carrying_tray(), "Saltcress raised in the lab")
	var bare := ""
	for p in Habitat.visible_patches():
		if Habitat.plants_in(p).is_empty():
			bare = p
			break
	await tp(flag_pos(bare) + Vector3(-1.0, 0.25, 1.0), 0.8)
	check(await use_patch(bare), "%s flag highlighted" % bare)
	check(Habitat.plants_in(bare).has("saltcress"), "Saltcress planted at %s" % bare)
	Mission.complete_dialogue("ch3_far")
	check(flag(Chapter3.FAR_TALK), "The Meridian plans the far beds")
	Works.add_items(Works.RELAY_COST)
	await tp(g(Habitat.RELAY + Vector2(-1.5, 1.5)), 0.8)
	check(await use("relay", g(Habitat.RELAY, 0.0), Vector3(-1, 0, 1), 1.4), "relay site highlighted")
	await fast(func() -> bool: return flag(Chapter3.RELAY), 500.0)
	check(flag(Chapter3.RELAY), "relay line laid")
	for p in ["fan", "rim"]:
		Mission.act("patch_" + p)
	check(flag(Chapter3.FAR_BRANCHES), "far beds on drip")
	var k2: String = await raise_tray()
	plant_tray_at("rim")
	var k3: String = await raise_tray()
	plant_tray_at("fan")
	check(k2 == "glowmoss" and Habitat.plants_in("rim").has("glowmoss") and Habitat.plants_in("fan").has(k3), "Glowmoss at the Crater Rim, %s at the Gravel Fan" % k3)
	await fast(func() -> bool: return false, 600.0)
	await fast(func() -> bool: return Habitat.is_night(), 1440.0)
	await fast(func() -> bool: return GameState.hour_of_day() >= 10.0 and not Weather.in_storm(), 1440.0)
	await wide(Habitat.RELAY + Vector2(4, 12), 30.0)
	await shot("c3_22_far_beds")

	print("-- the greenery goal and the final survey")
	var tg := 0.0
	while not flag(Chapter3.GOAL_MET) and tg < 12000.0:
		var t: Dictionary = Chapter3.tray()
		if str(t["k"]) == "" or (not Chapter3.tray_growing() and not bool(t["taken"])):
			Mission.act("lab", {"auto": true})
		elif Chapter3.carrying_tray() and not Habitat.is_night():
			for p in Habitat.visible_patches():
				if Habitat.plants_in(p).is_empty() or (Habitat.total_cov(p) < 0.3 and not Habitat.plants_in(p).has(str(t["k"]))):
					if plant_tray_at(p):
						break
		await fast(func() -> bool: return flag(Chapter3.GOAL_MET), 60.0)
		tg += 60.0
	check(flag(Chapter3.GOAL_MET), "greenery goal met (%.0f%%)" % Habitat.greenery_percent())
	await fast(func() -> bool: return not Habitat.is_night() and Weather.phase() == "clear" and Weather.repairs().is_empty(), 1440.0)
	await wide(WorldLayout.basin_site() + Vector2(4, 14), 46.0)
	await shot("c3_23_valley_green")
	main.open_overlay("map")
	main.ui.map_view.layer = "greenery"
	main.ui.map_view.queue_redraw()
	await secs(0.3)
	await shot("c3_24_map_goal")
	main.close_overlay()
	for p in Chapter3.final_left().duplicate():
		await tp(flag_pos(str(p)) + Vector3(2, 0.25, 2), 0.8)
		await secs(0.3)
		main.do_scan()
		await secs(1.7)
	check(flag(Chapter3.FINAL), "final survey done (%d beds)" % Chapter3.final_done().size())
	await enter_ship()
	await use("terminal", Vector3(2.0, 0.05, -3.9), Vector3(0, 0, 1), 1.0)
	await tap("skip")
	await secs(2.6)
	await shot("c3_25_chapter3_card")
	check(flag(Chapter3.CH3), "Chapter 3 complete")

	print("-- side task: ship parts")
	check(flag(Chapter3.PARTS_TALK), "debris log lists the ship parts")
	await fast(func() -> bool: return not Habitat.is_night() and Weather.phase() == "clear", 1440.0)
	if main.mode != main.Mode.PLAY:
		main.close_pause()
		await secs(0.3)
	await leave_ship()
	var pq: Vector2 = Chapter3.PARTS["nav"]["pos"]
	await tp(g(pq + Vector2(-2.0, 2.5)), 0.8)
	var wn := 0.0
	while not Habitat.rover_near(pq, 7.0) and wn < 30.0:
		await secs(0.5)
		wn += 0.5
	check(Habitat.rover_near(pq, 7.0), "R-2 followed out to the navigation pod (%.1f m)" % Habitat.rover_pos().distance_to(pq))
	main.camera.zoom = 11.0
	await secs(0.5)
	await shot("c3_26_ship_part")
	check(await use("part_nav", g(pq, 0.0), Vector3(-1, 0, 1), 1.6), "navigation pod highlighted")
	check(Chapter3.part_state("nav") == "rover", "R-2 lifted the navigation pod")
	props = main.world.props3
	await secs(2.8)
	await shot("c3_27_part_lift")
	var w2 := 0.0
	while not props._job.is_empty() and w2 < 30.0:
		await secs(0.25)
		w2 += 0.25
	await secs(0.5)
	await shot("c3_28_part_on_bed")
	check(props._job.is_empty() and props._rover_parts.get_child_count() == 1, "the part rides on R-2's bed")
	check(bool(SaveSystem.read_slot("checkpoint_ch3")["ok"]), "Chapter 3 checkpoint saved")
