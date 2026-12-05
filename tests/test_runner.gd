extends Node
## Headless logic tests for Chapters 1 and 2. Uses the isolated "test" save profile.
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
	_chapter2()


## Runs the Works simulation in game minutes until cond() holds (or the limit passes).
func run_until(cond: Callable, limit_minutes := 400.0) -> bool:
	var t := 0.0
	while t < limit_minutes:
		if cond.call():
			return true
		Works.step(0.5)
		GameState.advance_clock(0.5)
		t += 0.5
	return cond.call()


## Greedy route search used only by the tests: proves a valid route exists.
static func find_route() -> Array:
	var anchors := []
	var p := WorldLayout.intake()
	var goal := WorldLayout.basin_site()
	for step in 12:
		if p.distance_to(goal) < 20.0:
			var c := Works.check_route(anchors + [[goal.x, goal.y]])
			if bool(c["valid"]):
				return anchors + [[goal.x, goal.y]]
		var best: Variant = null
		for dist in [20.0, 16.0, 12.0, 8.0]:
			for off in [0.0, 15.0, -15.0, 30.0, -30.0, 45.0, -45.0, 60.0, -60.0]:
				var dir := (goal - p).normalized().rotated(deg_to_rad(off))
				var q: Vector2 = p + dir * minf(dist, p.distance_to(goal))
				var c2 := Works.check_route(anchors + [[q.x, q.y]])
				var sg: Dictionary = (c2["segments"] as Array).back()
				var an: Dictionary = (c2["anchors"] as Array).back()
				if str(sg["reason"]) == "" and str(an["reason"]) == "":
					best = q
					break
			if best != null:
				break
		if best == null:
			return anchors
		var bq: Vector2 = best
		anchors.append([bq.x, bq.y])
		p = bq
	return anchors


func _chapter2() -> void:
	print("-- chapter 2: start")
	GameState.new_campaign("standard")
	Mission.dev_jump(13)
	check(GameState.has_flag(Mission.CH1), "dev jump completes Chapter 1")
	check(Mission.objective()["title"] == "Report to Earth", "Chapter 2 opens with a report to Earth")
	# The heavy unit goes round the ship, never through it.
	var from := WorldLayout.HEAVY_HOME
	var far := Vector2(14.0, -22.0)
	var via := Works.next_waypoint(from, far)
	check(via != far and not Works.SHIP_KEEP_OUT.has_point(via), "path across the ship turns at a corner (%s)" % via)
	check(not Works._seg_hits_rect(from, via, Works.SHIP_KEEP_OUT), "first leg is clear of the ship")
	check(Works.next_waypoint(from, Vector2(-37, 37)) == Vector2(-37, 37), "clear paths stay straight")
	var term := Mission.act("terminal")
	check(str(term.get("ui", "")) == "dialogue", "terminal opens the Earth channel")
	Mission.complete_dialogue("ch2_site")
	check(GameState.has_flag(Chapter2.SITE_TALK) and int(GameState.data["chapter"]) == 2, "site briefing done, chapter 2 recorded")
	Mission.act("cargo_bay")
	check(bool(Works.robot()["awake"]), "heavy unit wakes")

	print("-- chapter 2: prospect zone and three dry bores")
	var zc := WorldLayout.PROSPECT_CENTER
	Chapter2.spot = zc + Vector2(30, 0)
	check(Mission.availability("bore_spot").contains("prospect zone"), "a bore site outside the zone is refused")
	var sites := [zc + Vector2(-4.0, -3.5), zc + Vector2(5.0, 2.0), zc + Vector2(-2.0, 6.0)]
	Chapter2.spot = sites[0]
	check(Mission.availability("bore_spot") == "", "a site inside the zone is accepted (%s)" % Mission.availability("bore_spot"))
	var m0 := WorldLayout.moisture_index(sites[0])
	check(Mission.prompt("bore_spot").contains("moisture %d" % m0), "prompt shows the live moisture index")
	Mission.act("bore_spot")
	Chapter2.spot = sites[0] + Vector2(3.0, 0.0)
	check(Mission.availability("bore_spot").contains("Too close"), "sites must be kept apart")
	for k in [1, 2]:
		Chapter2.spot = sites[k]
		Mission.act("bore_spot")
	check(Chapter2.bores_planted() == 3, "three bore sites marked")
	Chapter2.spot = zc + Vector2(0, -7)
	check(Mission.availability("bore_spot").contains("All three"), "no fourth site")
	var drills := 0
	for j in Works.jobs():
		if str(j["kind"]) == "drill_test":
			drills += 1
	check(drills == 3, "three test bores queued, one per site")
	var jc := GameState.journal_count()
	Mission.act("bore_1")
	check(GameState.journal_count() == jc, "looking at an undrilled site adds nothing")
	var seen := {}
	var ok := run_until(func() -> bool:
		var j := Works.robot_job()
		if not j.is_empty():
			seen[str(j["state"])] = true
		return GameState.has_flag(Chapter2.BORE_DONE), 200.0)
	check(ok, "all three bores complete from real job time")
	check(seen.has("traveling") and seen.has("working") and seen.has("cooling"), "job passed through travel, work and cooling (%s)" % str(seen.keys()))
	check(Mission.objective()["title"].begins_with("Collect the cores"), "objective: collect the cores")
	for k in 3:
		Mission.act("bore_%d" % (k + 1))
	check(GameState.has_flag(Chapter2.CORE) and Chapter2.cores_taken() == 3, "three cores kept")
	var sb := Chapter2.strongest_bore()
	var e_best := int(Chapter2.bores()[sb]["echo"])
	var e_ok := true
	for k in 3:
		if int(Chapter2.bores()[k]["echo"]) > e_best:
			e_ok = false
	check(e_ok and Mission.objective()["title"] == "Scan at bore %d" % (sb + 1), "objective points at the strongest echo")
	Mission.scan(Chapter2.ground(Chapter2.bore_pos()) + Vector3(3, 0, 0), "exterior", [])
	check(GameState.has_flag(Chapter2.HOLLOW) and not Works.find_job("probe").is_empty(), "scan reveals the hollow and queues the probe")
	check(Works.cancel(int(Works.find_job("probe")["id"])) != "", "the mission probe cannot be cancelled")
	run_until(func() -> bool: return GameState.has_flag(Chapter2.DRILL_LOST), 60.0)
	check(GameState.has_flag(Chapter2.DRILL_LOST) and not bool(Works.robot()["drill"]), "drill head drops into the cavity")
	check(Mission.availability("cave_gap") == "", "the cavity gap opens")

	print("-- chapter 2: cavity")
	Works.start_tow("C2")
	check(Mission.availability("cave_gap").contains("crate"), "cannot enter the cavity with a crate in tow")
	Works.deliver_tow()
	GameState.data["player"]["scene"] = "cave"
	check(Mission.objective()["title"] == "Find the drill head" and not bool(Mission.objective().get("marker", false)), "in the cavity the drill head has no marker (follow the signal)")
	Mission.act("drill_head")
	Mission.act("ice_sample")
	check(GameState.has_flag(Chapter2.HEAD) and GameState.has_flag(Chapter2.ICE), "drill head and ice sample recovered")
	check(Mission.objective()["title"] == "Climb back to the surface", "objective: climb back out")
	GameState.data["player"]["scene"] = "exterior"
	Mission.act("heavy_robot")
	check(GameState.has_flag(Chapter2.REFIT) and bool(Works.robot()["drill"]), "drill head refitted")
	Mission.act("lab")
	check(GameState.has_flag(Chapter2.CORE_STORED) and GameState.has_flag(Chapter2.ICE_STORED), "both samples stored in the lab")
	Mission.complete_dialogue("ch2_water")
	check(GameState.has_flag(Chapter2.WATER_TALK), "water briefing done")
	var est := Chapter2.return_estimate(CaveWorld.DRILL_HEAD)
	check(est > 2.0 and est < 30.0, "cavity return estimate is readable (%.1f%%)" % est)

	print("-- chapter 2: missing part waits with a reason, then recovers")
	var pr := Works.queue_pump()
	var pj: Dictionary = pr["job"]
	Works.step(0.5)
	check(str(pj["state"]) == "waiting" and str(pj["wait"]).contains("impeller"), "pump job waits: %s" % pj["wait"])
	check(not bool(pj["reserved"]) and Works.reserved("alloy") == 0, "nothing reserved while parts are missing")
	for c in ["C1", "C3", "C4", "C5", "C6"]:
		Works.start_tow(c)
		Works.deliver_tow()
	check(Works.crates_home() == 6, "all six crates home")
	Mission.act("workbench")
	check(Works.inv("pump_impeller") == 1 and Works.inv("alloy") == 16 and Works.inv("polymer") == 13, "crates reclaimed into storage")
	Works.step(0.25)
	check(bool(pj["reserved"]) and Works.reserved("alloy") == 3, "pump inputs reserved once parts exist")
	run_until(func() -> bool: return Works.was_done("fab_pump"), 30.0)
	check(Works.inv("pump_unit") == 1 and Works.inv("pump_impeller") == 0 and Works.inv("alloy") == 13, "pump fabricated; inputs used once")

	print("-- chapter 2: route rules")
	var through_ship := Works.check_route([[-30.0, 10.0], [-10.0, 0.0], [10.0, 0.0], [26.0, 24.0]])
	check(not bool(through_ship["valid"]) and " ".join(through_ship["problems"]).contains("ship"), "route through the ship is refused: %s" % through_ship["problems"][0])
	var too_long := Works.check_route([[26.0, 24.0]])
	check(" ".join(too_long["problems"]).contains("too long"), "over-long segment is refused")
	var short_end := Works.check_route([[-35.0, 18.0]])
	check(" ".join(short_end["problems"]).contains("basin"), "route must end in the basin")
	var boulder_hit := false
	for o in Works.obstacles():
		var op: Vector2 = o["pos"]
		if op.distance_to(WorldLayout.intake()) < 22.0 and op.distance_to(WorldLayout.intake()) > 4.0:
			var bc := Works.check_route([[op.x, op.y]])
			boulder_hit = " ".join(bc["problems"]).contains("boulder") or " ".join(bc["problems"]).contains("on a")
			break
	check(boulder_hit, "anchor on a boulder is refused")
	var route := find_route()
	var rc := Works.check_route(route)
	check(bool(rc["valid"]), "a valid route exists (%d anchors, %.0f m)" % [route.size(), float(rc["length"])])
	Works.set_draft(route)

	print("-- chapter 2: save during a queued job charges once")
	var alloy0 := Works.inv("alloy")
	var poly0 := Works.inv("polymer")
	check(bool(Works.confirm_route()["ok"]), "route confirmed: fabrication and installation queued")
	check(Works.reserved("polymer") == int(rc["cost"]["polymer"]), "pipe inputs reserved on confirm")
	Works.step(1.0)
	GameState.data["player"] = {"scene": "exterior", "spawn": "", "pos": [0.0, 0.5, 12.0], "yaw": 0.0}
	check(bool(SaveSystem.save("slot_1", "mid job")["ok"]), "saved mid-job")
	run_until(func() -> bool: return Works.was_done("fab_pipe"), 40.0)
	check(bool(SaveSystem.load_slot("slot_1")["ok"]), "reloaded mid-job save")
	check(not Works.was_done("fab_pipe") and Works.has_open("fab_pipe"), "job restored as still running")
	check(Works.inv("polymer") == poly0, "nothing charged yet after reload")
	run_until(func() -> bool: return Works.was_done("fab_pipe"), 40.0)
	check(Works.inv("polymer") == poly0 - int(rc["cost"]["polymer"]) and Works.inv("alloy") == alloy0 - int(rc["cost"]["alloy"]), "inputs charged exactly once at completion")
	check(Works.inv("pipe_segment") == route.size(), "pipe segments produced")
	Works.step(1.0)
	var inst := Works.find_job("install_pipe")
	check(str(inst["state"]) == "waiting" and str(inst["wait"]).contains("basin"), "installation waits for the site: %s" % inst["wait"])

	print("-- chapter 2: site preparation and install")
	Mission.act("basin_marker")
	Mission.act("rockfall")
	check(Works.has_open("excavate_basin") and Works.has_open("clear_rockfall"), "markers queue excavation and clearing")
	check(Mission.availability("pump_switch") != "", "pump switch unavailable before install")
	run_until(func() -> bool: return GameState.has_flag(Chapter2.INSTALLED), 300.0)
	check(GameState.has_flag(Chapter2.BASIN_DUG) and GameState.has_flag(Chapter2.ROCK_CLEAR), "basin dug and rockfall cleared")
	check(GameState.has_flag(Chapter2.INSTALLED) and Works.pipeline_complete(), "pipeline installed and connected")
	check(Works.inv("pump_unit") == 0 and Works.inv("pipe_segment") == 0, "installation used the pump and the pipe once")

	print("-- chapter 2: interrupted pump")
	check(bool(Mission.act("pump_switch")["ok"]) and Works.pump_on(), "pump starts")
	run_until(func() -> bool: return Works.pump_fault() != "", 30.0)
	check(Works.pump_fault() == "clog" and not Works.pump_on(), "strainer clog stops the pump with a cause")
	check(str(Works.water_status()["state"]) == "clog", "water status reports the clog")
	var refuse := Mission.act("pump_switch")
	check(not bool(refuse["ok"]) and str(refuse["reason"]).contains("strainer"), "restart refused until the strainer is cleared")
	Mission.act("strainer")
	check(bool(Mission.act("pump_switch")["ok"]) and Works.pump_on(), "pump restarts after clearing")
	Works.w()["salvage_left"] = 3
	Works.add_items({"polymer": 3, "alloy": 3, "circuit": 2, "pump_impeller": 1})
	Works.queue("fab_pump", Vector2.ZERO, Works.PUMP_COST)
	Works.step(0.5)
	check(Works.pump_fault() == "power" and not Works.pump_on(), "fabricator plus pump overloads power and trips the pump")
	check(str(Works.water_status()["state"]) == "power", "water status reports interrupted power")
	var refuse2 := Works.set_pump(true)
	check(refuse2.contains("power"), "reset refused while overloaded: %s" % refuse2)
	run_until(func() -> bool: return int(Works.w()["fab"]["job"]) == 0, 30.0)
	check(Works.set_pump(true) == "" and Works.pump_on(), "pump resets once the fabricator is idle")

	print("-- chapter 2: lake and verification")
	run_until(func() -> bool: return GameState.has_flag(Chapter2.LAKE_FULL), 60.0)
	check(Works.lake() >= Works.LAKE_TARGET, "lake reaches %d m³" % int(Works.lake()))
	Mission.act("lake_gauge")
	check(GameState.has_flag(Chapter2.INSPECTED), "lake readings inspected")
	var done := [false]
	Mission.chapter_completed.connect(func(c: int) -> void: done[0] = c == 2, CONNECT_ONE_SHOT)
	check(str(Mission.act("terminal").get("ui", "")) == "dialogue", "Earth verification transmission")
	Mission.complete_dialogue("ch2_verify")
	check(GameState.has_flag(Chapter2.CH2) and done[0], "Chapter 2 completes")

	print("-- chapter 2: cargo and samples stay recoverable")
	for k in WorldLayout.CRATES:
		var cp: Vector2 = WorldLayout.CRATES[k]["pos"]
		var sl := rad_to_deg(acos(Terrain.slope_at(cp.x, cp.y)))
		var blocked := false
		for o in Works.obstacles():
			if cp.distance_to(o["pos"]) < float(o["r"]) + 1.0:
				blocked = true
		check(sl < 20.0 and not blocked and absf(cp.x) < Terrain.BOUND - 4 and absf(cp.y) < Terrain.BOUND - 4, "crate %s is reachable (slope %.0f°)" % [k, sl])

	print("-- older saves load with Chapter 2 defaults")
	var old := GameState.default_data("standard")
	old["version"] = 1
	old.erase("works")
	old["flags"] = {"intro_done": true}
	check(GameState.load_from(old) == "" and Works.inv("alloy") == 0 and not bool(Works.robot()["awake"]), "version 1 save loads; works start empty")
