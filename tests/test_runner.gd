extends Node
## Headless logic tests for Chapter 1. Uses the isolated "test" save profile.
## Run: godot --headless --path . res://tests/test_runner.tscn
## Exit code 0 = all passed.

var _fails := 0
var _passes := 0


func _ready() -> void:
	SaveSystem.set_profile("test")
	SaveSystem.delete_all_in_profile()
	await get_tree().process_frame
	_run_all()
	print("\n==== RESULT: %d passed, %d failed ====" % [_passes, _fails])
	SaveSystem.delete_all_in_profile()
	get_tree().quit(1 if _fails > 0 else 0)


func check(cond: bool, what: String) -> void:
	if cond:
		_passes += 1
		print("  PASS  ", what)
	else:
		_fails += 1
		print("  FAIL  ", what)


func _run_all() -> void:
	print("-- new campaign")
	GameState.new_campaign("standard")
	check(GameState.battery() == 64.0, "starts at 64% charge")
	check(Mission.objective()["title"] == "Restore auxiliary power", "first objective is auxiliary power")
	check(Mission.availability("terminal") != "", "terminal unavailable without power (reason: %s)" % Mission.availability("terminal"))
	check(Mission.availability("ramp_control").contains("power"), "ramp gives a readable power reason")

	print("-- aux power happens once")
	var j0 := GameState.journal_count()
	var r := Mission.act("aux_power")
	check(bool(r["ok"]) and GameState.has_flag(Mission.AUX), "aux power switches on")
	var j1 := GameState.journal_count()
	Mission.act("aux_power")
	check(GameState.journal_count() == j1 and j1 == j0 + 1, "second pull adds no duplicate journal entry")
	check(Mission.availability("ramp_control").contains("interlocked"), "ramp interlocked until computer wakes")
	Mission.act("terminal")
	check(GameState.has_flag(Mission.COMPUTER), "terminal wakes the computer")
	check(Mission.availability("ramp_control") == "", "ramp now available")
	var r2 := Mission.act("terminal")
	check(str(r2.get("ui", "")) == "terminal", "terminal opens the status screen once awake")
	Mission.act("ramp_control")
	check(GameState.has_flag(Mission.RAMP), "ramp opens")

	print("-- clues narrow the bearing")
	var origin := Vector3(0, 0, 10)
	Mission.notice("exited")
	var b0 := Mission.objective_bearing(origin, "exterior")
	check(not bool(b0["exact"]) and float(b0["spread"]) >= 40.0, "bearing starts approximate (±%d°)" % int(b0["spread"]))
	Mission.act("clue_bracket")
	Mission.act("clue_spool")
	var b2 := Mission.objective_bearing(origin, "exterior")
	check(float(b2["spread"]) < float(b0["spread"]), "two clues narrow the spread to ±%d°" % int(b2["spread"]))
	var true_b := Mission.bearing_deg(origin, Terrain.antenna_pos())
	check(absf(wrapf(float(b2["bearing"]) - true_b, -180, 180)) <= float(b2["spread"]), "estimate wedge contains the true bearing")
	var jc := GameState.journal_count()
	Mission.act("clue_bracket")
	check(GameState.journal_count() == jc, "re-inspecting a clue adds nothing")

	print("-- terrain and climb")
	var base := Terrain.climb_base()
	var top := Terrain.climb_top()
	check(top.y - base.y > 4.0, "rock step is %.1f m high (needs the climb)" % (top.y - base.y))
	var max_slope := 0.0
	for i in 21:
		var t := 0.02 + 0.96 * float(i) / 20.0
		var p := Terrain.ramp_a().lerp(Terrain.ramp_b(), t)
		max_slope = maxf(max_slope, rad_to_deg(acos(Terrain.slope_at(p.x, p.y))))
	check(max_slope < 38.0, "scree return route is drivable (max slope %.1f°)" % max_slope)
	var face := Terrain.MESA + Terrain.to_ship_dir() * (Terrain.MESA_R + 0.6)
	check(rad_to_deg(acos(Terrain.slope_at(face.x, face.y))) > 45.0, "rock face is too steep to drive")
	check(absf(Terrain.height(0, 0)) < 0.05, "ship pad is level")

	print("-- antenna")
	check(Mission.act("antenna_lock", {"az": 52, "el": 34})["ok"] == false, "cannot lock before bracing")
	Mission.notice("reached")
	Mission.act("antenna")
	check(GameState.has_flag(Mission.STABILIZED) and float(GameState.data["antenna"]["tilt"]) == 0.0, "mast braced upright")
	var weak := Mission.act("antenna_lock", {"az": 205, "el": 4})
	check(not bool(weak["ok"]) and str(weak["reason"]).contains("Signal strength"), "weak lock refused with reason")
	check(Mission.signal_strength(Mission.RELAY_AZ, Mission.RELAY_EL) > 99.0, "relay direction gives full signal")
	var jl := GameState.journal_count()
	check(bool(Mission.act("antenna_lock", {"az": 55, "el": 31})["ok"]), "near-correct aim locks")
	var jl2 := GameState.journal_count()
	Mission.act("antenna_lock", {"az": 55, "el": 31})
	check(GameState.journal_count() == jl2 and jl2 > jl, "lock effects happen once")
	check(Mission.objective()["title"] == "Answer the transmission", "objective: answer the transmission")

	print("-- save / load round trip")
	GameState.data["player"] = {"scene": "exterior", "spawn": "", "pos": [10.0, 0.5, -3.0], "yaw": 1.2}
	var rng_before := GameState.rng.randf()
	var s := SaveSystem.save("slot_1", "test save")
	check(bool(s["ok"]), "manual save succeeds")
	var expect_next := GameState.rng.randf()
	var flags_before: Dictionary = GameState.data["flags"].duplicate()
	var clock_before := GameState.clock()
	GameState.advance_clock(500)
	GameState.data["flags"]["bogus"] = true
	GameState.drain(30)
	var l := SaveSystem.load_slot("slot_1")
	check(bool(l["ok"]), "load succeeds")
	check(GameState.data["flags"] == flags_before, "flags restored exactly")
	check(absf(GameState.clock() - clock_before) < 0.001, "clock restored")
	check(absf(GameState.battery() - (64.0 - 0.0)) < 40.0 and GameState.battery() > 50.0, "battery restored (%.1f)" % GameState.battery())
	check(absf(GameState.rng.randf() - expect_next) < 0.000001, "random state continues identically after reload")
	check(not FileAccess.file_exists(SaveSystem.slot_path("slot_1") + ".tmp"), "no temp file left behind")
	SaveSystem.save("slot_1", "again")
	check(FileAccess.file_exists(SaveSystem.slot_path("slot_1") + ".bak"), "previous file kept as backup on overwrite")
	var _unused := rng_before

	print("-- contact dialogue completes once (played or skipped)")
	var jd := GameState.journal_count()
	Mission.complete_dialogue("contact")
	var jd2 := GameState.journal_count()
	Mission.complete_dialogue("contact")
	check(GameState.has_flag(Mission.CONTACT) and GameState.has_flag(Mission.BAY), "contact sets bay open")
	check(GameState.journal_count() == jd2 and jd2 == jd + 2, "transcript and expedition note added once")
	var t2 := Mission.act("terminal")
	check(str(t2.get("ui", "")) == "terminal", "terminal no longer replays the transmission")
	var got_chapter := [false]
	Mission.chapter_completed.connect(func(_c: int) -> void: got_chapter[0] = true, CONNECT_ONE_SHOT)
	Mission.act("cargo_bay")
	check(GameState.has_flag(Mission.CH1) and got_chapter[0], "inspecting the heavy robot completes Chapter 1")

	print("-- invalid and missing saves")
	var bad := FileAccess.open(SaveSystem.slot_path("slot_2"), FileAccess.WRITE)
	bad.store_string("{ this is not json")
	bad.close()
	var newer := FileAccess.open(SaveSystem.slot_path("slot_3"), FileAccess.WRITE)
	newer.store_string(JSON.stringify({"format": "first_breath_save", "version": 99, "data": {}}))
	newer.close()
	var infos := SaveSystem.list_slots()
	var by := {}
	for i in infos:
		by[i["slot"]] = i
	check(not bool(by["slot_2"]["ok"]) and str(by["slot_2"]["error"]).contains("damaged"), "damaged slot reports: %s" % by["slot_2"]["error"])
	check(not bool(by["slot_3"]["ok"]) and str(by["slot_3"]["error"]).contains("newer"), "newer-format slot reports: %s" % by["slot_3"]["error"])
	check(bool(by["slot_1"]["ok"]), "other slots stay usable")
	check(SaveSystem.most_recent_valid() == "slot_1", "Continue picks the most recent VALID save")
	check(not bool(SaveSystem.load_slot("slot_2")["ok"]), "loading a damaged slot fails safely")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveSystem.slot_path("slot_1")))
	check(bool(SaveSystem.read_slot("slot_1")["ok"]), "missing main file is recovered from its backup")

	print("-- settings are independent of campaigns")
	var snap := GameState.snapshot()
	check(not snap.has("master_volume") and not snap.has("reduced_motion"), "campaign data holds no settings")
	var before := Settings.music_volume
	GameState.new_campaign("hard")
	check(Settings.music_volume == before, "new campaign leaves settings alone")
	check(GameState.drain_multiplier() > 1.0, "hard preset drains faster")

	print("-- reserve mode gives a way home")
	GameState.new_campaign("standard")
	GameState.drain(200)
	check(GameState.in_reserve(), "empty battery enters reserve mode")
	check(Mission.availability("climb_up") != "", "climbing refused in reserve mode")
	GameState.charge(20)
	check(not GameState.in_reserve(), "recharging leaves reserve mode")
