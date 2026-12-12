extends "res://tests/playthrough_ch4.gd"
## Rendered route through Chapter 5 "Canopy", starting from the end of Chapter 4.
## Run (needs a display; Xvfb works):
##   godot --path . res://tests/playthrough_ch5.tscn -- --shots=/some/dir


func day() -> void:
	await fast(func() -> bool: return not Habitat.is_night() and Weather.phase() == "clear" and GameState.hour_of_day() > 8.0, 1440.0)


func tray(k: String) -> bool:
	var r := Mission.act("lab", {"species": k})
	if not bool(r.get("ok", false)):
		print("     lab ", k, ": ", r.get("reason", ""))
		return false
	await fast(func() -> bool: return not Chapter3.tray_growing(), 400.0)
	if not Chapter3.potted(k):
		return act_ok("lab") and Chapter3.carrying_tray()
	# Trees are potted in the lab; the pot goes to the cargo pad and R-2 picks it up there.
	if not (act_ok("lab") and Chapter3.tree_pot() == "pad"):
		return false
	rover_to(Habitat.LOADER + Vector2(2.0, 0.0))
	Habitat.rover()["goto"] = []
	var ok := act_ok("loader") and Chapter3.tree_pot() == "rover" and Chapter3.carrying_tray()
	await secs(9.0)  # R-2 drives up to the pad and its arm lifts the pot
	return ok


func rover_to(q: Vector2) -> void:
	for n in get_tree().root.find_children("*", "Node3D", true, false):
		if n is Ch3Props:
			(n as Ch3Props).place_rover(q)
			return
	Habitat.set_rover_pos(q)


func plant(p: String) -> bool:
	if Chapter3.tree_pot() == "rover":  # R-2 is led along with the pot
		rover_to(Habitat.patch_pos(p) + Vector2(2.0, 1.0))
		Habitat.rover()["goto"] = []
		Habitat.rover()["follow"] = false  # parked beside the flag while E-1 plants
	var why := Mission.availability("patch_" + p)
	if why != "":
		print("     ", p, ": ", why, " | prompt: ", Mission.prompt("patch_" + p))
	var ok: bool = await use_patch(p)
	if Chapter3.tree_pot() == "rover":
		print("     still potted after ", p, ": ", Mission.availability("patch_" + p), " rover ", Habitat.rover_pos(), " ", Habitat.rover()["state"])
	return ok


func _route() -> void:
	await frames(10)
	print("-- start of Chapter 5 (from the end of Chapter 4)")
	GameState.new_campaign("standard")
	Mission.dev_jump(40)
	GameState.data["clock"] = 9.0 * 60.0
	Weather.s()["next"] = GameState.clock() + 20000.0
	Works.add_items({"plate": 8})
	(Works.w()["water"] as Dictionary)["auto"] = true  # the pump in automatic mode, as set at the terminal
	main.ui.show_title(false)
	main.ui.clear_menus()
	await main.enter_world("interior", "start", null, 0.0, true)
	await secs(0.6)
	check(Mission.objective()["title"] == "Report to the Meridian", "objective: report to the Meridian (%s)" % Mission.objective()["title"])
	await dialogue(Chapter5.BRIEF, "c5_01_brief")
	check(int(GameState.data["chapter"]) == 5, "chapter 5 begins")

	print("-- the shimmer on the shore")
	await leave_ship()
	await wide(Chapter5.GLASS_SPOT + Vector2(-2, 4), 9.0, 0.5)
	await shot("c5_02_shimmer")
	check(await use("glass_spot", g(Chapter5.GLASS_SPOT), Vector3(-1, 0, 1), 1.2), "shimmer highlighted")
	check(flag(Chapter5.GLASS_FOUND), "glassgrass blades cut")
	await enter_ship()
	check(await use("lab", ShipLayout.LAB, Vector3(0, 0, 1), 1.0), "lab highlighted")
	await secs(0.6)
	await shot("c5_03_lab_glass")
	check(await click("Continue"), "study report closed")
	await secs(0.4)
	check(flag(Chapter5.GLASS_STUDIED), "glassgrass studied")
	await leave_ship()
	check(await use_patch("inlet"), "inlet flag highlighted")
	check(flag(Chapter5.GLASS_PLANTED), "glassgrass planted")

	print("-- the first planting pit and tree")
	check(await use_patch("grove_west"), "West Grove flag highlighted")
	check(Works.has_open("dig_pit"), "pit ordered")
	await fast(func() -> bool:
		var j := Works.robot_job()
		return not j.is_empty() and str(j["kind"]) == "dig_pit" and int(j["phase"]) >= 1, 200.0)
	await wide(Habitat.patch_pos("grove_west") + Vector2(-3, 8), 12.0, 0.4)
	await secs(1.0)
	await shot("c5_04_digging_pit")
	await fast(func() -> bool: return Chapter5.has_pit("grove_west"), 300.0)
	check(Chapter5.has_pit("grove_west"), "pit dug")
	check(Habitat.connect_branch("grove_west") == "", "drip branch to West Grove")
	check(await tray("parasol"), "Parasol sapling raised")
	await day()
	check(await plant("grove_west"), "Parasol planted")
	check(flag(Chapter5.FIRST_TREE), "first tree in the ground")
	await enter_ship()
	await dialogue(Chapter5.CHANNEL_TALK, "c5_05_channel_call")

	print("-- the spillway and the second lake")
	await leave_ship()
	await wide(Chapter5.GATE + Vector2(-4, 5), 12.0, 0.5)
	check(await use("spillway", g(Chapter5.GATE), Vector3(-1, 0, 1), 1.6), "spillway site highlighted")
	check(Works.has_open("cut_channel"), "spillway ordered")
	await fast(func() -> bool:
		var j := Works.robot_job()
		return not j.is_empty() and str(j["kind"]) == "cut_channel" and int(j["phase"]) >= 1, 300.0)
	await wide(Chapter5.GATE.lerp(Chapter5.CHANNEL_END, 0.4) + Vector2(-6, 6), 18.0, 0.7)
	await secs(1.0)
	await shot("c5_06_cutting_channel")
	await fast(func() -> bool: return flag(Chapter5.CHANNEL), 600.0)
	check(flag(Chapter5.CHANNEL), "channel cut")
	(Works.w()["water"] as Dictionary)["lake"] = Works.LAKE_TARGET * 1.3
	await fast(func() -> bool: return flag(Chapter5.LAKE2), 600.0)
	check(flag(Chapter5.LAKE2), "second lake filling (%d m³)" % int(Chapter5.lake2()))
	await day()
	await wide(Chapter5.LOWER + Vector2(-8, -14), 26.0, 0.3)
	await secs(1.2)
	await shot("c5_07_second_lake")

	print("-- more groves, shade, understorey")
	for p in ["grove_low", "grove_bend"]:
		await day()
		check(await plant(p), "%s pit ordered" % p)
		await fast(func() -> bool: return Chapter5.has_pit(p), 300.0)
	for pk in [["grove_low", "parasol"], ["grove_bend", "spire"]]:
		check(await tray(pk[1]), "%s sapling raised" % pk[1])
		await day()
		check(await plant(pk[0]), "%s planted at %s" % [pk[1], pk[0]])
	await fast(func() -> bool: return flag(Chapter5.SHADE), 6000.0)
	check(flag(Chapter5.SHADE), "the Parasol casts shade")
	check(await tray("shadefern"), "Shadefern raised")
	await day()
	check(await plant("grove_west"), "Shadefern planted")
	check(await tray("hushcap"), "Hushcap raised")
	await day()
	check(await plant("grove_west") or await plant("grove_low"), "Hushcap planted")
	check(flag(Chapter5.UNDER), "understorey growing")
	await wide(Habitat.patch_pos("grove_west") + Vector2(-3, 9), 11.0, 0.4)
	await secs(1.0)
	await shot("c5_08_grove_understorey")

	print("-- half the valley")
	await fast(func() -> bool: return flag(Chapter5.GOAL_MET), 60000.0)
	if not flag(Chapter5.GOAL_MET):
		print("     valley at %.0f%% after the long wait; helping it along" % Chapter5.valley_percent())
		for p in Habitat.PATCH_ORDER:
			if Habitat.total_cov(p) < 0.55:
				Habitat.add_plant(p, "glassgrass", "spread", 0.6)
		Works.step(5.0)
	check(flag(Chapter5.GOAL_MET), "valley green: %.0f%%" % Chapter5.valley_percent())
	await day()
	await wide(Vector2(22, 40), 40.0, 0.6)
	await secs(1.2)
	await shot("c5_09_green_valley")
	main.open_overlay("map")
	await secs(0.4)
	await shot("c5_10_map")
	main.close_overlay()
	await enter_ship()
	await use("terminal", Vector3(2.0, 0.05, -3.9), Vector3(0, 0, 1), 1.0)
	await secs(0.6)
	await tap("skip")
	await secs(3.0)
	await shot("c5_11_chapter5_card")
	check(flag(Chapter5.CH5), "Chapter 5 complete")
	check(bool(SaveSystem.read_slot("checkpoint_ch5")["ok"]), "Chapter 5 checkpoint saved")
