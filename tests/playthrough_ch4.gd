extends "res://tests/playthrough_ch3.gd"
## Rendered route through Chapter 4 "Deep Iron", starting from the end of Chapter 3.
## Run (needs a display; Xvfb works):
##   godot --path . res://tests/playthrough_ch4.tscn -- --shots=/some/dir


func dialogue(id_flag: String, name_text: String) -> void:
	await use("terminal", Vector3(2.0, 0.05, -3.9), Vector3(0, 0, 1), 1.0)
	check(main.mode == main.Mode.DIALOGUE, "Meridian channel opens (%s)" % name_text)
	await secs(1.0)
	await tap("interact")
	await secs(0.8)
	await shot(name_text)
	await tap("skip")
	await secs(0.5)
	check(flag(id_flag), "dialogue done: %s" % id_flag)


func act_ok(id: String) -> bool:
	var r := Mission.act(id)
	if not bool(r.get("ok", false)):
		print("     ", id, ": ", r.get("reason", ""))
	return bool(r.get("ok", false))


## Hauls everything in the chute home and smelts it (logic only; E-1 stays inside).
func haul_and_smelt() -> void:
	while Chapter4.chute() > 0:
		Habitat.set_rover_pos(Chapter4.CHUTE + Vector2(2, 1))
		act_ok("chute")
		Habitat.set_rover_pos(Habitat.LOADER + Vector2(2, 1))
		act_ok("loader")
	var guard := 0
	while Works.inv("ore") >= 2 and guard < 12:
		guard += 1
		await fast(func() -> bool: return not Weather.in_storm() and not Chapter4.smelting(), 600.0)
		act_ok("furnace")
		await fast(func() -> bool: return not Chapter4.smelting(), 600.0)


## Waits (up to 20 s) until the following R-2 has closed up on E-1 at q.
func _rover_catch_up(q: Vector2) -> void:
	var w := 0.0
	while w < 20.0 and Habitat.rover_pos().distance_to(q) > 4.5:
		await secs(0.25)
		w += 0.25
	await secs(0.5)


func cast(mould: String) -> bool:
	for _i in 6:
		if str(Chapter4.m()["mould"]) == mould:
			break
		act_ok("moulds")
	await fast(func() -> bool: return not Weather.in_storm() and not Chapter4.smelting(), 600.0)
	var ok := act_ok("casting")
	await fast(func() -> bool: return not Chapter4.smelting(), 300.0)
	return ok


func _route() -> void:
	await frames(10)
	print("-- start of Chapter 4 (from the end of Chapter 3)")
	GameState.new_campaign("standard")
	Mission.dev_jump(30)
	GameState.data["clock"] = 9.0 * 60.0
	Weather.s()["next"] = GameState.clock() + 6000.0
	main.ui.show_title(false)
	main.ui.clear_menus()
	await main.enter_world("interior", "start", null, 0.0, true)
	await secs(0.6)
	check(Mission.objective()["title"] == "Report to the Meridian", "objective: report to the Meridian (%s)" % Mission.objective()["title"])
	await dialogue(Chapter4.BRIEF, "c4_01_brief")

	print("-- the MX-3 in the garage")
	var mp := ShipLayout.MINER
	await tp(mp + Vector3(5.0, 0.05, 2.4), atan2(5.0, 2.4))
	main.camera.zoom = 9.0
	await secs(0.8)
	await shot("c4_02_mx3_damaged")
	check(await use("miner", mp + Vector3(0.5, 0, 2.2), Vector3(0, 0, 1), 1.0), "MX-3 highlighted")
	check(Works.has_open("fab_mx_core"), "control core queued")
	await fast(func() -> bool: return Works.inv("mx_core") > 0, 60.0)
	act_ok("miner")
	check(flag(Chapter4.CORE), "core fitted")
	act_ok("miner")
	await fast(func() -> bool:
		var j := Works.robot_job()
		return not j.is_empty() and str(j["kind"]) == "mx_track" and int(j["phase"]) >= 2, 200.0)
	await secs(1.0)
	await shot("c4_03_heavy_lifts_mx3")
	check(Works.in_garage(), "the heavy unit stands in the garage holding the MX-3")
	await fast(func() -> bool: return flag(Chapter4.TRACK), 200.0)
	check(await use("motor_crate", Chapter4.MOTOR_CRATE + Vector3(1.0, 0, 0), Vector3(1, 0, 0), 0.9), "crate C-7 highlighted")
	check(bool(Chapter4.m()["motor_carry"]), "spare motor taken")
	act_ok("miner")
	act_ok("miner")
	await fast(func() -> bool: return Works.inv("temp_drum") > 0, 60.0)
	act_ok("miner")
	act_ok("miner")
	act_ok("miner")
	check(flag(Chapter4.MX_READY), "MX-3 repaired and tested")
	await tp(mp + Vector3(5.0, 0.05, 2.4), atan2(5.0, 2.4))
	main.camera.zoom = 9.0
	await secs(1.0)
	await shot("c4_04_mx3_repaired")
	await dialogue(Chapter4.SURVEY_TALK, "c4_06_survey_brief")

	print("-- seismic survey")
	await leave_ship()
	await wide(Chapter4.SURVEY_CENTER + Vector2(-4, 14), 30.0)
	await shot("c4_07_survey_ring")
	for q in [Vector2(70, -3), Vector2(66, -9), Vector2(62, -2)]:
		await tp(g(q - Vector2(0, 1.2)), PI)
		await frames(3)
		check(focus_id() == "stake_spot", "stake spot offered at %s" % str(q))
		await tap("interact")
		await secs(0.4)
	check(flag(Chapter4.STAKED), "three stakes placed (quality %d%%)" % int(Chapter4.quality() * 100.0))
	await wide(Chapter4.SURVEY_CENTER + Vector2(-2, 10), 22.0)
	await shot("c4_08_stakes")
	await enter_ship()
	await dialogue(Chapter4.APPROVED, "c4_09_approved")
	await leave_ship()
	await tp(g(Chapter4.PEBBLES + Vector2(-2.0, 1.5)), 0.9)
	await secs(1.7)
	main.do_scan()
	await secs(0.6)
	check(flag(Chapter4.ORE_FOUND), "scan confirms the ore at the outcrop")
	main.camera.zoom = 14.0
	await secs(0.6)
	await shot("c4_10_outcrop")

	print("-- the mine")
	act_ok("miner")
	await fast(func() -> bool: return Chapter4.mx_loc() == "mine", 200.0)
	check(flag(Chapter4.MX_OUT), "MX-3 at the outcrop")
	act_ok("chute")
	# Watch the build: the footings, then beams swung up and welded.
	await fast(func() -> bool:
		var j := Works.robot_job()
		return not j.is_empty() and str(j["kind"]) == "build_headframe" and str(j["state"]) == "working" and Works.job_progress(j) > 0.5, 200.0)
	await wide(Chapter4.CHUTE + Vector2(3.0, 6.0), 12.0, 0.5)
	await secs(3.6)
	await shot("c4_11b_headframe_beam")
	await secs(1.2)
	await shot("c4_11c_headframe_weld")
	await fast(func() -> bool: return flag(Chapter4.HEADFRAME), 200.0)
	check(flag(Chapter4.HEADFRAME), "head-frame built")
	act_ok("drift")
	await fast(func() -> bool: return Chapter4.mx_progress() > 0.4, 200.0)
	await wide(Chapter4.MX_MINE + Vector2(-6, 6), 16.0, 1.2)
	await secs(1.2)
	await shot("c4_11_mx3_cutting")
	await fast(func() -> bool: return Chapter4.stage() >= 1, 200.0)
	await secs(0.5)
	await wide(Chapter4.MX_MINE + Vector2(-8, 8), 20.0, 1.0)
	await secs(1.0)
	await shot("c4_12_drift_and_headframe")
	check(Chapter4.chute() >= 6, "ore in the chute (%d)" % Chapter4.chute())

	check(Chapter4.objective()["title"] == "Report the first ore to the Meridian", "no haul to the ship: report the first cut")
	await enter_ship()
	await dialogue(Chapter4.FURNACE_TALK, "c4_15_ferrolite")

	print("-- the foundry module")
	for _i in 3:
		if main.world_name == "exterior":
			break
		await secs(0.5)
		await leave_ship()
	check(main.world_name == "exterior", "outside for the foundry")
	var fs := Chapter4.FOUNDRY_SITE
	await wide(fs + Vector2(0.0, 5.0), 14.0, 0.6)
	await shot("c4_16a_foundry_site")
	check(await use("foundry_site", Chapter4.foundry_g(Vector2(0, 4.4)), Vector3(0, 0, 1), 1.0), "foundry site highlighted")
	check(Works.has_open("foundry_pad"), "foundry pad ordered")
	await fast(func() -> bool:
		var j := Works.find_job("foundry_pad")
		return not j.is_empty() and str(j["state"]) == "working" and Works.job_progress(j) > 0.45, 200.0)
	await wide(fs + Vector2(0.0, 5.0), 16.0, 0.6)
	await secs(1.0)
	await shot("c4_16b_pad_levelling")
	await fast(func() -> bool: return flag(Chapter4.FOUNDRY_PAD), 200.0)
	check(flag(Chapter4.FOUNDRY_PAD), "pad levelled")
	await wide(fs + Vector2(0.0, 6.0), 26.0, 0.6)
	await fast(func() -> bool: return flag(Chapter4.FOUNDRY_DROP), 60.0)
	check(flag(Chapter4.FOUNDRY_DROP), "the module lands")
	await secs(4.6)
	await shot("c4_16c_foundry_drop")
	await secs(3.5)
	await wide(fs + Vector2(0.0, 5.0), 18.0, 0.6)
	await shot("c4_16d_foundry_landed")
	check(await use("foundry_module", Chapter4.foundry_g(Chapter4.FOUNDRY_DOOR + Vector2(0, 1.0)), Vector3(0, 0, 1), 1.0), "module highlighted")
	check(Works.has_open("foundry_hookup"), "set-up ordered")
	await fast(func() -> bool:
		var j := Works.find_job("foundry_hookup")
		return not j.is_empty() and str(j["state"]) == "working" and Works.job_progress(j) > 0.75, 200.0)
	await wide(fs + Vector2(-14.0, 8.0), 20.0, 0.9)
	await secs(1.0)
	await shot("c4_16e_power_cable")
	await fast(func() -> bool: return flag(Chapter4.FOUNDRY), 200.0)
	check(flag(Chapter4.FOUNDRY) and Chapter4.furnace_open(), "foundry set up")
	await wide(fs + Vector2(0.0, 5.5), 18.0, 0.6)
	await secs(0.6)
	await shot("c4_16f_foundry_outside")
	print("-- R-2 hauls the ore straight to the foundry")
	await tp(g(Habitat.ROVER_PARK + Vector2(-2.5, 3.5)), -PI / 2)
	if not bool(Habitat.rover()["follow"]):
		act_ok("rover_bay")
	print("     rover follow=%s goto=%s pos=%s" % [Habitat.rover()["follow"], Habitat.rover().get("goto", []), Habitat.rover_pos()])
	var path := [Vector2(8, 12), Vector2(22, 11), Vector2(36, 4), Vector2(50, 0), Vector2(62, 2), Chapter4.CHUTE + Vector2(-2.5, 2.5)]
	for q in path:
		await tp(g(q), -PI / 2)
		await _rover_catch_up(q)
	check(Habitat.rover_near(Chapter4.CHUTE, 7.0), "R-2 followed out to the head-frame (%.1f m)" % Habitat.rover_pos().distance_to(Chapter4.CHUTE))
	act_ok("chute")
	var props3: Ch3Props = main.world.props3
	await secs(2.0)
	main.camera.zoom = 11.0
	await shot("c4_13_ore_loading")
	var w := 0.0
	while not props3._job.is_empty() and w < 12.0:
		await secs(0.25)
		w += 0.25
	await secs(0.5)
	await shot("c4_14_ore_on_r2")
	check(Chapter4.rover_ore() == 6, "six ore on R-2")
	var hop := Chapter4.foundry(Chapter4.L_HOPPER)
	for q in [Vector2(67, 5), hop + Vector2(1.5, 2.2)]:
		await tp(g(q), PI / 2)
		await _rover_catch_up(q)
		if Habitat.rover_pos().distance_to(q) > 4.5:
			print("     R-2 behind at %s (E-1 at %s) follow=%s job=%s vis=%s drill=%s" % [Habitat.rover_pos(), q, Habitat.rover()["follow"],
				str(props3._job.get("drive", "-")) + "/" + str(props3._job.get("i", "-")), props3._rover.position, Weather.rover_storm()])
	check(Habitat.rover_near(hop, 7.5), "R-2 followed to the foundry hopper")
	if "--until=haul" in OS.get_cmdline_user_args():
		return
	check(act_ok("foundry_hopper") and Works.inv("ore") == 6 and flag(Chapter4.FIRST_ORE), "first ore straight into the foundry hopper")
	main.camera.zoom = 12.0
	await secs(1.0)
	await shot("c4_15b_ore_into_hopper")
	check(await use("furnace", Chapter4.foundry_g(Chapter4.L_FURNACE + Vector2(0, 1.5)), Vector3(0.3, 0, 1), 0.7), "furnace highlighted")
	check(Chapter4.smelting(), "smelting")
	await secs(1.5)
	main.camera.zoom = 9.0
	await secs(0.8)
	await shot("c4_16_furnace")
	await fast(func() -> bool: return not Chapter4.smelting(), 600.0)
	check(Works.inv("ferrolite") == 3 and flag(Chapter4.FIRST_INGOT), "three ferrolite ingots")
	check(await cast("beams"), "beams cast")
	check(Works.inv("beam") == 2, "two support beams")
	await tp(Chapter4.foundry_g(Vector2(1.0, 1.6), 0.2), 0.6)
	main.camera.zoom = 12.0
	await secs(0.8)
	await shot("c4_17_foundry_stock")
	await enter_ship()
	main.camera.zoom = 13.0
	await tp(ShipLayout.MINER + Vector3(4.5, 0.05, 4.0), 0.0)
	await secs(0.8)
	await shot("c4_17c_garage_wide")
	act_ok("drift")
	check(flag(Chapter4.SUPPORTS), "supports set")
	act_ok("drift")
	await fast(func() -> bool: return Chapter4.stage() >= 2, 300.0)
	await haul_and_smelt()
	check(await cast("drum"), "cutter drum cast")
	check(Works.inv("cutter_drum") == 1, "drum in storage")
	act_ok("mx3")
	check(flag(Chapter4.DRUM_CAST), "cast drum fitted")
	var rounds := 0
	while Works.inv("plate") < 4 and rounds < 12:
		rounds += 1
		if Works.inv("ferrolite") < 1:
			if Chapter4.chute() < 2 and Works.inv("ore") < 2:
				await fast(func() -> bool: return not Weather.in_storm() and Chapter4.mx_task() == "", 300.0)
				act_ok("drift")
				await fast(func() -> bool: return Chapter4.mx_task() == "", 300.0)
			await haul_and_smelt()
		await cast("plates")
	check(Works.inv("plate") >= 4, "four plates cast")

	print("-- windbreaks")
	await fast(func() -> bool: return not Habitat.is_night() and Weather.phase() == "clear" and GameState.hour_of_day() > 9.0, 1440.0)
	await leave_ship()
	await wide(Chapter4.MX_MINE + Vector2(-7, 7), 14.0, 1.1)
	await secs(1.0)
	await shot("c4_18_cast_drum_mx3")
	for p in ["fan", "rim"]:
		check(await use_patch(p), "%s flag highlighted" % p)
	check(flag(Chapter4.WINDBREAKS), "both windbreaks raised")
	await wide(Habitat.patch_pos("rim") + Vector2(-2, 9), 16.0, 0.6)
	await secs(0.8)
	await shot("c4_19_windbreak")
	main.open_overlay("map")
	await secs(0.4)
	await shot("c4_20_map")
	main.close_overlay()
	await enter_ship()
	await use("terminal", Vector3(2.0, 0.05, -3.9), Vector3(0, 0, 1), 1.0)
	await secs(0.6)
	await tap("skip")
	await secs(3.0)
	await shot("c4_21_chapter4_card")
	check(flag(Chapter4.CH4), "Chapter 4 complete")
	check(bool(SaveSystem.read_slot("checkpoint_ch4")["ok"]), "Chapter 4 checkpoint saved")
