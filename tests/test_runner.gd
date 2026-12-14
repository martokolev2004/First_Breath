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


func _scripts_in(dir: String, out: Array) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		_scripts_in(dir.path_join(d), out)


func _run_all() -> void:
	print("-- every script compiles")
	var all := []
	_scripts_in("res://scripts", all)
	var bad_scripts := []
	for p in all:
		var sc: Script = load(p)
		if sc == null or not sc.can_instantiate():
			bad_scripts.append(p)
	check(bad_scripts.is_empty() and all.size() > 30, "%d scripts compile%s" % [all.size(), "" if bad_scripts.is_empty() else ": FAILED " + ", ".join(bad_scripts)])
	print("-- new campaign")
	GameState.new_campaign("standard")
	check(GameState.battery() == 64.0, "starts at 64% charge")
	check(Mission.objective()["title"] == "Restore auxiliary power", "first objective is auxiliary power")
	check(Mission.availability("terminal") != "", "terminal unavailable without power (reason: %s)" % Mission.availability("terminal"))
	check(Mission.availability("ramp_control").contains("power"), "ramp gives a readable power reason")

	print("-- map: explored ground")
	check(GameState.is_seen(Terrain.SHIP.x, Terrain.SHIP.y) and not GameState.is_seen(-90.0, -90.0), "map starts with only the ship's surroundings explored")
	GameState.add_trail_point(Vector3(-60.0, 0.0, -60.0))
	check(GameState.is_seen(-60.0, -60.0) and GameState.is_seen(-45.0, -60.0) and not GameState.is_seen(-90.0, -90.0), "driving somewhere reveals the ground around it")
	var saved_seen := str(GameState.data["seen"])
	GameState.data["seen"] = ""
	check(GameState.is_seen(-60.0, -60.0), "an old save without the explored map rebuilds it from the tracks")
	check(str(GameState.data["seen"]) == saved_seen, "rebuilt map matches the saved one")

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
	var r2 := Mission.act("terminal")
	check(str(r2.get("ui", "")) == "terminal", "terminal opens the status screen once awake")

	print("-- the charging cradle")
	check(Mission.availability("ramp_control").contains("charge"), "ramp held until E-1 is charged: %s" % Mission.availability("ramp_control"))
	check(Mission.objective()["title"] == "Fetch a spare power lead", "objective: fetch a spare lead (%s)" % Mission.objective()["title"])
	check(not Mission.cradle_ok() and Mission.availability("cradle").contains("spare"), "the cradle needs a spare lead first")
	check(Mission.prompt("workbench") == "Take a spare power lead" and bool(Mission.act("workbench")["ok"]), "spare lead from the workshop")
	check(GameState.has_flag(Mission.SPARE_LEAD) and Mission.objective()["title"] == "Repair the charging cradle", "objective: repair the cradle")
	check(bool(Mission.act("cradle")["ok"]) and Mission.cradle_ok(), "cradle repaired")
	check(str(Mission.objective()["title"]).begins_with("Charge up"), "objective: charge up (%s)" % Mission.objective()["title"])
	Mission.check_charge()
	check(not GameState.has_flag(Mission.CHARGED) and Mission.availability("ramp_control") != "", "64% is not enough for the ramp")
	GameState.charge(Mission.CHARGE_NEEDED - GameState.battery() + 0.5)
	Mission.check_charge()
	check(GameState.has_flag(Mission.CHARGED) and Mission.availability("ramp_control") == "", "charged: ramp now available")
	Mission.act("ramp_control")
	check(GameState.has_flag(Mission.RAMP), "ramp opens")

	print("-- hull survey")
	Mission.notice("exited")
	check(str(Mission.objective()["title"]).begins_with("Survey the hull damage (0 of 4)"), "objective: survey the hull (%s)" % Mission.objective()["title"])
	var jh := GameState.journal_count()
	for h in Mission.HULL_POINTS:
		Mission.act(str(h))
	Mission.act("hull_leg")
	check(GameState.has_flag(Mission.SURVEYED) and GameState.journal_count() == jh + 4, "four damage points, one journal note each")
	check(str(Mission.objective()["title"]).contains("antenna"), "then the antenna hunt (%s)" % Mission.objective()["title"])

	print("-- clues narrow the bearing")
	var origin := Vector3(0, 0, 10)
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
var maintain_strainer := true
## Over long runs E-1 also prepares for storms and repairs after them, as a player would.
var tend_storms := true


func run_until(cond: Callable, limit_minutes := 400.0) -> bool:
	var t := 0.0
	while t < limit_minutes:
		if cond.call():
			return true
		Works.step(0.5)
		GameState.advance_clock(0.5)
		t += 0.5
		# Over the long Chapter 3 runs E-1 keeps the intake strainer clean, as a player would.
		if maintain_strainer and GameState.has_flag(Chapter3.BRIEF) and Works.pump_fault() == "clog":
			Works.clear_clog()
		if tend_storms:
			tend_weather()
	return cond.call()


func tend_weather() -> void:
	if Weather.pending():
		if bool(Works.robot()["awake"]) and not Weather.shelter_ordered():
			Weather.shelter_robot()
		for p in Weather.uncovered_beds():
			Weather.cover(str(p))
		if Works.pipeline_complete() and not Weather.pump_held():
			Weather.hold_pump()
	elif Weather.phase() == "clear":
		Weather.clean_robot()
		for k in Weather.sand().duplicate():
			Weather.clear_sand(int(k))
		for p in Weather.broken().duplicate():
			Weather.fix_flag(str(p))
		if Chapter4.drift_sanded():
			Chapter4.m()["sand"] = false
		for p in Weather.covers_out().duplicate():
			Weather.uncover(str(p))
		if Weather.pump_held():
			Weather.release_pump()


## Greedy route search used only by the tests: proves a valid route exists. It heads for
## the Long Dune's saddle first (the crest is too high to pump over), then the basin.
static func find_route() -> Array:
	var anchors := []
	var p := WorldLayout.intake()
	var sd := WorldLayout.saddle()
	var goals := [sd + Vector2(-7.0, 0.0), sd + Vector2(7.0, 0.0), WorldLayout.basin_site()]
	var gi := 0
	for step in 12:
		var goal: Vector2 = goals[gi]
		if gi < goals.size() - 1 and p.distance_to(goal) < 4.0:
			gi += 1
			goal = goals[gi]
		if p.distance_to(goal) < 20.0:
			var c := Works.check_route(anchors + [[goal.x, goal.y]])
			var sg: Dictionary = (c["segments"] as Array).back()
			var an: Dictionary = (c["anchors"] as Array).back()
			if str(sg["reason"]) == "" and str(an["reason"]) == "":
				anchors.append([goal.x, goal.y])
				p = goal
				if gi == goals.size() - 1:
					return anchors
				gi += 1
				continue
		var best: Variant = null
		for dist in [20.0, 16.0, 12.0, 8.0]:
			for off in [0.0, 15.0, -15.0, 30.0, -30.0, 45.0, -45.0, 60.0, -60.0]:
				var dir := (goal - p).normalized().rotated(deg_to_rad(off))
				var q: Vector2 = p + dir * minf(dist, p.distance_to(goal))
				var c2 := Works.check_route(anchors + [[q.x, q.y]])
				var sg2: Dictionary = (c2["segments"] as Array).back()
				var an2: Dictionary = (c2["anchors"] as Array).back()
				if str(sg2["reason"]) == "" and str(an2["reason"]) == "":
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
	check(Mission.objective()["title"] == "Report to the Meridian", "Chapter 2 opens with a report to the Meridian")
	# The heavy unit goes round the ship, never through it.
	var from := WorldLayout.HEAVY_HOME
	var far := Vector2(14.0, -22.0)
	var via := Works.next_waypoint(from, far)
	check(via != far and not Works.in_keep_out(via), "path across the ship turns at a corner (%s)" % via)
	check(not Works.seg_hits_keep_out(from, via), "first leg is clear of the ship")
	check(Works.next_waypoint(from, Vector2(-37, 37)) == Vector2(-37, 37), "clear paths stay straight")
	var term := Mission.act("terminal")
	check(str(term.get("ui", "")) == "dialogue", "terminal opens the Meridian channel")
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
	Mission.act("lab", {"auto": true})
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
	print("-- chapter 2: the Long Dune")
	var over := Works.check_route([[-40.0, 16.0], [-20.0, 16.0]])
	var over_why := str(over["segments"][1]["reason"])
	check(over_why.contains("lifts"), "a pipe over the dune crest is refused: %s" % over_why)
	check((rc["clearing"] as Array).has("saddle"), "the route through the saddle needs the boulders cleared")
	var thru := Works.check_route([[-36.0, 6.0], [WorldLayout.saddle().x + 7.0, 6.0]])
	check(str(thru["segments"][1]["reason"]) == "" and (thru["segments"][1]["clear"] as Array).has("saddle"), "boulders in the saddle are clearable, not a dead end")
	Works.set_draft(route)

	print("-- chapter 2: save during a queued job charges once")
	var alloy0 := Works.inv("alloy")
	var poly0 := Works.inv("polymer")
	check(bool(Works.confirm_route()["ok"]), "route confirmed: fabrication and installation queued")
	check(Works.has_open("clear_boulders"), "confirming the route queues the saddle clearing")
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
	check(Works.cleared("saddle") and Works.anchor_ok_on_saddle(), "the heavy unit cleared the saddle before the pipe went through")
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
	print("-- chapter 2: lake care")
	check(Works.silt() > 0.05, "pumping silts the strainer up again (%d%%)" % int(Works.silt() * 100.0))
	var clock0 := GameState.clock()
	GameState.data["clock"] = floorf(clock0 / 1440.0) * 1440.0 + 12.0 * 60.0
	var evap_noon := Works.evaporation()
	GameState.data["clock"] = floorf(clock0 / 1440.0) * 1440.0 + 1440.0 + 60.0
	var evap_night := Works.evaporation()
	GameState.data["clock"] = clock0
	check(evap_noon > evap_night * 4.0, "the sun drives evaporation (noon %.2f, night %.2f m³/min)" % [evap_noon, evap_night])
	Works.w()["water"]["silt"] = 0.98
	Works.set_pump(true)
	run_until(func() -> bool: return Works.pump_fault() == "clog", 20.0)
	check(Works.pump_fault() == "clog", "a full strainer stops the pump again")
	Mission.act("strainer")
	check(Works.pump_fault() == "" and Works.silt() == 0.0, "cleaning resets the strainer")
	Works.set_pump(false)
	Mission.act("lake_gauge")
	check(GameState.has_flag(Chapter2.INSPECTED), "lake readings inspected")
	var done := [false]
	Mission.chapter_completed.connect(func(c: int) -> void: done[0] = c == 2, CONNECT_ONE_SHOT)
	check(str(Mission.act("terminal").get("ui", "")) == "dialogue", "Meridian verification transmission")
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
	_chapter3()


func _chapter3() -> void:
	print("-- chapter 3: start")
	GameState.new_campaign("standard")
	Mission.dev_jump(20)
	check(GameState.has_flag(Chapter2.CH2), "dev jump completes Chapter 2")
	check(Mission.objective()["title"] == "Report to the Meridian", "Chapter 3 opens with a report to the Meridian (%s)" % Mission.objective()["title"])
	check(str(Mission.act("terminal").get("ui", "")) == "dialogue", "terminal opens the botany channel")
	Mission.complete_dialogue("ch3_brief")
	check(GameState.has_flag(Chapter3.BRIEF) and int(GameState.data["chapter"]) == 3, "briefing done, chapter 3 recorded")
	check(not (Habitat.h()["survey"] as Dictionary).is_empty(), "first survey recorded at the start")
	for p in Habitat.PATCH_ORDER:
		var q := Habitat.patch_pos(p)
		var sl := rad_to_deg(acos(Terrain.slope_at(q.x, q.y)))
		var blocked := false
		for o in Works.obstacles():
			if q.distance_to(o["pos"]) < float(o["r"]) + 2.0:
				blocked = true
		check(sl < 12.0 and not blocked, "patch %s is open, drivable ground (slope %.0f°)" % [p, sl])
	check(Habitat.unsuitable("dunes", "dewfan") != "" and Habitat.unsuitable("dunes", "brush") != "", "the far dunes suit neither plant")

	print("-- chapter 3: day and night")
	var cn0 := GameState.clock()
	var dn0 := floorf(cn0 / 1440.0) * 1440.0
	GameState.data["clock"] = dn0 + 23.0 * 60.0
	check(Habitat.is_night() and is_equal_approx(Habitat.until_sunrise(), 420.0), "23:00 is night, sunrise in 7 h")
	Habitat.water("inlet")
	var pl := {"cov": 0.2, "dry": 0.0, "state": "thriving", "grace": 0.0, "watered": true, "origin": "test", "since": 0.0}
	Habitat._grow("inlet", "dewfan", pl, 30.0, 240.0)
	check(is_equal_approx(float(pl["cov"]), 0.2), "plants are closed at night: no growth")
	GameState.data["clock"] = dn0 + 1440.0 + 8.0 * 60.0
	Habitat.water("inlet")
	Habitat._grow("inlet", "dewfan", pl, 30.0, 240.0)
	check(float(pl["cov"]) > 0.2, "by day they grow again (cover %.3f)" % float(pl["cov"]))
	(Habitat.h()["hand"] as Dictionary).clear()
	GameState.data["clock"] = cn0

	print("-- chapter 3: samples and comparison")
	check(Mission.prompt("patch_inlet").begins_with("Take a ground sample"), "flags offer ground samples")
	Mission.act("patch_inlet")
	Mission.act("patch_inlet")
	check(Chapter3.samples_taken() == 1, "the same patch is not sampled twice")
	Mission.act("patch_lee")
	check(GameState.has_flag(Chapter3.SAMPLES), "two different samples taken")
	var cmp := Mission.act("lab", {"auto": true})
	check(cmp.has("message") and str(cmp["message"][1]).contains("Dewfan") and GameState.has_flag(Chapter3.COMPARED), "lab comparison unlocks Dewfan and Shelterbrush")

	print("-- chapter 3: starters germinate in the lab first")
	check(Mission.prompt("patch_inlet").begins_with("Survey flag"), "no planting before the seedlings are raised: %s" % Mission.prompt("patch_inlet"))
	check(Mission.prompt("lab") == "Sow the starter seeds", "lab offers to sow the starters")
	Mission.act("lab", {"auto": true})
	check(GameState.has_flag(Chapter3.STARTER_SOWN) and Chapter3.germinating() and Works.busy(), "seeds germinating (rest until jobs finish waits for them)")
	GameState.advance_clock(Chapter3.GERM_MINUTES + 1.0)
	check(not Chapter3.germinating() and Mission.prompt("lab") == "Collect the seedling trays", "seedlings ready after %d minutes" % int(Chapter3.GERM_MINUTES))
	Mission.act("lab", {"auto": true})
	check(GameState.has_flag(Chapter3.STARTERS_TAKEN), "E-1 carries the seedling trays out")

	print("-- chapter 3: planting and hand watering")
	var cday := GameState.clock()
	GameState.data["clock"] = floorf(cday / 1440.0) * 1440.0 + 21.0 * 60.0
	var dark := Mission.act("patch_inlet")
	check(not bool(dark["ok"]) and str(dark["reason"]).contains("daylight"), "no planting in the dark: %s" % dark.get("reason", ""))
	GameState.data["clock"] = cday
	check(Mission.prompt("patch_inlet").contains("Plant Dewfan") and Mission.prompt("patch_inlet").contains("good"), "prompt shows suitability: %s" % Mission.prompt("patch_inlet"))
	check(Mission.prompt("patch_east").contains("poor"), "a poor site says why: %s" % Mission.prompt("patch_east"))
	Mission.act("patch_inlet")
	var dup := Mission.act("patch_inlet")
	check(not bool(dup["ok"]), "two starters cannot share a patch")
	Mission.act("patch_south")
	check(GameState.has_flag(Chapter3.PLANTED) and Habitat.cov("south", "brush") > 0.0, "Dewfan at Inlet Flats, Shelterbrush at South Bank")
	var c0 := Habitat.cov("inlet", "dewfan")
	run_until(func() -> bool: return false, 30.0)
	check(Habitat.cov("inlet", "dewfan") == c0 and str(Habitat.plant("inlet", "dewfan")["state"]) == "seedling", "unwatered seedlings wait")
	check(Mission.availability("patch_inlet").contains("canister"), "watering needs a filled canister")
	Mission.act("lake_shore")
	check(int(Habitat.h()["canister"]) == 2, "canister filled at the lake")
	Mission.act("patch_inlet")
	Mission.act("patch_south")
	check(GameState.has_flag(Chapter3.WATERED) and int(Habitat.h()["canister"]) == 0, "both seedlings watered by hand")
	run_until(func() -> bool: return false, 120.0)
	check(Habitat.cov("inlet", "dewfan") > c0 * 1.2 and str(Habitat.plant("inlet", "dewfan")["state"]) == "thriving", "watered Dewfan grows (%.3f → %.3f)" % [c0, Habitat.cov("inlet", "dewfan")])

	print("-- chapter 3: irrigation network")
	Mission.complete_dialogue("ch3_irrigation")
	Mission.act("manifold")
	check(Works.has_open("install_manifold"), "manifold marker queues the heavy unit")
	run_until(func() -> bool: return GameState.has_flag(Chapter3.MANIFOLD), 120.0)
	check(GameState.has_flag(Chapter3.MANIFOLD) and GameState.has_flag(Chapter3.GREENHOUSE), "manifold installed; grow room unsealed")
	Chapter3.hb()["manifold"] = true
	check(Habitat.branch_problem("dunes").contains("Too far"), "drip tape does not reach the far dunes")
	Mission.act("patch_inlet")
	Mission.act("patch_south")
	check(GameState.has_flag(Chapter3.BRANCHES), "both starters on drip branches")
	check(Habitat.supply_ratio("inlet") > 0.99 and not Habitat.over_capacity(), "small plants: every branch fully supplied")
	var saved_i := Habitat.cov("inlet", "dewfan")
	var saved_s := Habitat.cov("south", "brush")
	Habitat.plant("inlet", "dewfan")["cov"] = 0.6
	Habitat.plant("south", "brush")["cov"] = 0.6
	check(Habitat.over_capacity(), "grown plants ask more than the manifold gives (%.1f of %.1f L/min)" % [Habitat.total_demand(), Habitat.CAPACITY])
	Habitat.set_branch("inlet", true, 3)
	Habitat.set_branch("south", true, 1)
	var al := Habitat.allocation()
	var given := float(al["inlet"][0]) + float(al["south"][0])
	check(absf(given - (Habitat.CAPACITY - Habitat.GREENHOUSE_DRAW)) < 0.01, "capacity is shared, never exceeded (%.2f L/min)" % given)
	check(Habitat.supply_ratio("inlet") > Habitat.supply_ratio("south"), "high priority branch gets the larger share")
	Habitat.set_branch("south", false, 1)
	check(Habitat.supply_ratio("south") == 0.0 and Habitat.supply_ratio("inlet") > 0.99, "closing a valve frees the water")
	Habitat.set_branch("south", true, 2)
	Habitat.set_branch("inlet", true, 2)
	Habitat.plant("inlet", "dewfan")["cov"] = saved_i
	Habitat.plant("south", "brush")["cov"] = saved_s

	print("-- chapter 3: greenhouse and rover")
	Mission.act("grow_tray")
	check(GameState.has_flag(Chapter3.SOWN) and str(Habitat.rover()["state"]) == "scheduled", "Veilbloom sown; rover delivery scheduled")
	var eta := float(Habitat.rover()["eta"])
	check(fmod(eta, 1440.0) == 390.0 and eta > GameState.clock(), "rover lands at the next 06:30 (%s)" % GameState.clock_text(eta))
	run_until(func() -> bool: return GameState.has_flag(Chapter3.ROVER_LANDED), 1500.0)
	check(GameState.has_flag(Chapter3.ROVER_LANDED) and GameState.clock() >= eta, "rover pod lands in its window")
	Mission.act("rover")
	check(GameState.has_flag(Chapter3.ROVER_ACTIVE) and bool(Habitat.rover()["follow"]), "rover unpacked, following")
	check(Mission.prompt("rover_bay").begins_with("Park R-2"), "the bay post offers to park R-2")
	Mission.act("rover_bay")
	check(not bool(Habitat.rover()["follow"]) and Chapter3.rover_parked(), "R-2 drives into its bay and waits")
	check(Mission.prompt("rover_bay").begins_with("Call R-2"), "the post then calls it out again")
	Mission.act("rover_bay")
	check(bool(Habitat.rover()["follow"]) and (Habitat.rover()["goto"] as Array).is_empty(), "called out: R-2 follows again")
	run_until(func() -> bool: return GameState.has_flag(Chapter3.VEIL_READY), 600.0)
	check(GameState.has_flag(Chapter3.VEIL_READY), "Veilbloom raised in the grow room")
	Mission.act("grow_tray")
	check(GameState.has_flag(Chapter3.POTTED), "Veilbloom potted")
	Habitat.set_rover_pos(Vector2(60, 60))
	check(Mission.availability("loader").contains("rover"), "loading needs the rover at the cargo pad")
	Habitat.set_rover_pos(Habitat.LOADER + Vector2(2, 1))
	Mission.act("loader")
	check(GameState.has_flag(Chapter3.LOADED) and str(Habitat.rover()["cargo"]) == "veil", "Veilbloom loaded on the rover")
	Habitat.set_rover_pos(Habitat.patch_pos("dunes"))
	var refused := Mission.act("patch_dunes")
	check(not bool(refused["ok"]) and str(refused["reason"]).contains("Not here"), "an unsuitable site is refused: %s" % str(refused))
	Habitat.set_rover_pos(Habitat.patch_pos("west"))
	check(Mission.availability("patch_south").contains("rover"), "planting out needs the rover alongside: %s" % Mission.availability("patch_south"))
	Habitat.set_rover_pos(Habitat.patch_pos("south") + Vector2(2, 2))
	var vr := Mission.act("patch_south")
	check(bool(vr["ok"]) and GameState.has_flag(Chapter3.RARE) and Chapter3.veil_site() == "south", "Veilbloom planted at South Bank")

	print("-- chapter 3: irrigation failure and recovery by difficulty")
	check(bool(SaveSystem.save("slot_2", "before failure")["ok"]), "saved before the irrigation failure")
	var failed := run_until(func() -> bool: return GameState.has_flag(Chapter3.FAILED), 90.0)
	check(failed and str(Habitat.h()["fault"]) == "airlock" and Habitat.supply_ratio("inlet") == 0.0, "the manifold loses pressure: no branch gets water")
	check(str(Mission.objective()["title"]).begins_with("Irrigation stopped"), "objective: restore the manifold")
	run_until(func() -> bool: return false, 120.0)
	check(float(Habitat.h()["losses"]) == 0.0, "standard: plants hold inside the recovery window")
	Mission.act("manifold")
	check(GameState.has_flag(Chapter3.RESTORED) and Habitat.manifold_ok(), "manifold restored")
	run_until(func() -> bool: return str(Habitat.plant("south", "veil").get("state", "")) == "thriving", 240.0)
	check(str(Habitat.plant("south", "veil")["state"]) == "thriving", "the Veilbloom recovers")
	var losses := {}
	for diff in ["hard", "relaxed"]:
		check(bool(SaveSystem.load_slot("slot_2")["ok"]), "%s: reloaded the save from before the failure" % diff)
		GameState.data["difficulty"] = diff
		run_until(func() -> bool: return GameState.has_flag(Chapter3.FAILED), 90.0)
		run_until(func() -> bool: return false, 300.0)
		losses[diff] = float(Habitat.h()["losses"])
		Mission.act("manifold")
		run_until(func() -> bool: return false, 240.0)
		check(Habitat.manifold_ok() and Habitat.cov("south", "veil") > 0.0, "%s: restored, the Veilbloom survives" % diff)
	check(float(losses["hard"]) > 0.0 and float(losses["relaxed"]) == 0.0, "five dry hours cost cover on hard (%.3f), nothing on relaxed" % float(losses["hard"]))

	print("-- chapter 3: spread, determinism and the survey")
	var first := []
	for run in 2:
		SaveSystem.load_slot("slot_2")
		run_until(func() -> bool: return GameState.has_flag(Chapter3.FAILED), 90.0)
		Mission.act("manifold")
		run_until(func() -> bool: return GameState.has_flag(Chapter3.SPREAD), 4000.0)
		first.append(str((Habitat.h()["spread"] as Array)[0]) if GameState.has_flag(Chapter3.SPREAD) else "none")
	check(GameState.has_flag(Chapter3.SPREAD), "common plants spread on their own (%s)" % first[0])
	check(first[0] == first[1], "same save, same choices, same spread (deterministic)")
	var sp := Chapter3.spread_patch()
	var sk := str((Habitat.h()["spread"] as Array)[0][1])
	check(sp in Habitat.neighbors("inlet") or sp in Habitat.neighbors("south"), "spread reached a neighbouring patch (%s)" % sp)
	check(Habitat.unsuitable(sp, sk) == "", "spread took only where %s can live" % Habitat.species_name(sk))
	run_until(func() -> bool: return false, 1500.0)
	check(Habitat.plants_in("dunes").is_empty(), "nothing grows on the unsuitable far dunes")
	var veils := 0
	for p in Habitat.PATCH_ORDER:
		if Habitat.plants_in(p).has("veil"):
			veils += 1
	check(veils == 1 and Habitat.plants_in("south").has("veil"), "the rare Veilbloom stays where it was planted")
	var sv: Dictionary = Habitat.h()["survey"]
	check(Habitat.greenery_area() > float(sv["area"]) + 40.0 and Habitat.living_patches() >= 3, "the shore measurably changed: %.0f m² in %d patches" % [Habitat.greenery_area(), Habitat.living_patches()])
	Mission.scan(Chapter3.ground(Habitat.patch_pos(sp)), "exterior", [])
	check(GameState.has_flag(Chapter3.SURVEYED), "scanning the new growth surveys it")
	var done := [false]
	Mission.chapter_completed.connect(func(c: int) -> void: done[0] = c == 3, CONNECT_ONE_SHOT)
	check(str(Mission.act("terminal").get("ui", "")) == "dialogue", "Meridian survey transmission")
	Mission.complete_dialogue("ch3_verify")
	check(GameState.has_flag(Chapter3.VERIFIED) and not GameState.has_flag(Chapter3.CH3), "survey verified; the chapter goes on")
	check("saltcress" in Chapter3.unlocked() and Weather.phase() == "clear" and float(Weather.s()["next"]) > GameState.clock(), "Saltcress unlocked; a storm is on the way")

	print("-- chapter 3: dust storm")
	tend_storms = false
	run_until(func() -> bool: return Weather.pending(), 200.0)
	check(Weather.pending() and Weather.start_time() - GameState.clock() > 200.0, "storm forecast hours ahead (%s)" % GameState.clock_text(Weather.start_time()))
	check(str(Mission.objective()["title"]).begins_with("Storm at"), "objective: prepare for the storm: %s" % Mission.objective()["title"])
	check(Mission.prompt("heavy_robot").contains("garage"), "the heavy unit can be sent into the garage")
	Mission.act("heavy_robot")
	var bedlist := Weather.beds()
	check(bedlist.size() >= 3, "planted beds to cover: %s" % str(bedlist))
	var left_open := str(bedlist[bedlist.size() - 1])
	for p in bedlist:
		if str(p) != left_open:
			check(Mission.prompt("patch_" + str(p)).begins_with("Cover"), "cover offered at %s" % str(p))
			Mission.act("patch_" + str(p))
	Mission.act("pump_switch")
	check(Weather.pump_held() and not Works.pump_on(), "pump closed for the storm")
	var pr := Weather.prep()
	check(int(pr[0]) == int(pr[1]) - 1, "preparation: %d of %d (one bed left open on purpose)" % [int(pr[0]), int(pr[1])])
	var open_cov := Habitat.total_cov(left_open)
	var safe_bed := str(bedlist[0])
	var safe_cov := Habitat.total_cov(safe_bed)
	run_until(func() -> bool: return Weather.in_storm(), 300.0)
	check(Weather.in_storm() and Weather.sheltered(), "storm arrives; the heavy unit waits it out in the garage")
	run_until(func() -> bool: return Weather.phase() == "clear", 200.0)
	check(Weather.storms_seen() == 1, "storm passed")
	check(Habitat.total_cov(left_open) < open_cov * 0.8, "the uncovered bed lost cover (%.2f → %.2f)" % [open_cov, Habitat.total_cov(left_open)])
	check(Habitat.total_cov(safe_bed) >= safe_cov * 0.98, "the covered bed came through (%.2f → %.2f)" % [safe_cov, Habitat.total_cov(safe_bed)])
	check(not Weather.robot_dusty(), "sheltered heavy unit: no dust in its filters")
	check(Weather.sand().size() == Weather.SAND_SEGMENTS and Weather.pipe_factor() < 1.0, "sand drifts on the pipe cut its flow (%.2f)" % Weather.pipe_factor())
	check(Weather.broken().size() >= 1, "storm broke survey flags: %s" % str(Weather.broken()))
	check(str(Mission.objective()["title"]).begins_with("Storm damage"), "objective: repairs: %s" % Mission.objective()["title"])
	for k in Weather.sand().duplicate():
		Mission.act("sand_%d" % int(k))
	for p in Weather.broken().duplicate():
		check(Mission.prompt("patch_" + str(p)).contains("broken"), "fix offered at %s" % str(p))
		Mission.act("patch_" + str(p))
	for p in Weather.covers_out().duplicate():
		Mission.act("patch_" + str(p))
	Mission.act("pump_switch")
	check(Weather.repairs().is_empty() and Weather.pipe_factor() == 1.0 and not Weather.pump_held(), "all repaired: %s" % str(Weather.repairs()))
	check(float(Weather.s()["next"]) > GameState.clock() + 1000.0, "the next storm is a day or more away")
	tend_storms = true

	print("-- chapter 3: new species and the far beds")
	check(str(Mission.objective()["title"]).contains("Saltcress"), "objective: sow the Saltcress: %s" % Mission.objective()["title"])
	check(Mission.prompt("lab").begins_with("Choose") and Chapter3.next_tray_species() == "saltcress" and str(Mission.act("lab").get("ui", "")) == "pick_tray", "lab offers to choose a tray, Saltcress suggested")
	Mission.act("lab", {"auto": true})
	check(Chapter3.tray_growing(), "nursery tray growing")
	run_until(func() -> bool: return not Chapter3.tray_growing(), 120.0)
	Mission.act("lab", {"auto": true})
	check(Chapter3.carrying_tray(), "Saltcress seedlings collected")
	run_until(func() -> bool: return not Habitat.is_night(), 1440.0)
	var bare := ""
	for p in Habitat.visible_patches():
		if Habitat.plants_in(p).is_empty():
			bare = p
			break
	check(bare != "" and Mission.prompt("patch_" + bare).contains("Saltcress"), "a bare flag offers to plant Saltcress (%s)" % bare)
	Mission.act("patch_" + bare)
	check(Habitat.plants_in(bare).has("saltcress") and "saltcress" in Chapter3.planted_out(), "Saltcress planted at %s" % bare)
	check(Mission.objective()["title"] == "Report to the Meridian", "objective: report to the Meridian again")
	check(not "fan" in Habitat.visible_patches(), "far flags not staked yet")
	Mission.complete_dialogue("ch3_far")
	check(GameState.has_flag(Chapter3.FAR_TALK) and "fan" in Habitat.visible_patches() and "glowmoss" in Chapter3.unlocked(), "far beds staked; Glowmoss unlocked")
	Mission.act("patch_fan")
	check(Habitat.branch_problem("fan").contains("relay"), "a far bed needs the relay: %s" % Habitat.branch_problem("fan"))
	Works.add_items(Works.RELAY_COST)
	Mission.act("relay")
	check(GameState.has_flag(Chapter3.RELAY_MARK) and not Works.find_job("install_relay").is_empty(), "relay job queued")
	run_until(func() -> bool: return GameState.has_flag(Chapter3.RELAY), 400.0)
	check(GameState.has_flag(Chapter3.RELAY) and Habitat.relay_ok(), "relay line laid by the heavy unit")
	for p in ["fan", "rim"]:
		var br := Mission.act("patch_" + p)
		check(Habitat.has_branch(p), "drip branch to %s from the relay: %s" % [p, str(br.get("info", br.get("reason", "")))])
	check(GameState.has_flag(Chapter3.FAR_BRANCHES), "far beds on drip")
	Mission.act("lab", {"auto": true})
	check(str(Chapter3.tray()["k"]) == "glowmoss", "next tray: Glowmoss")
	run_until(func() -> bool: return not Chapter3.tray_growing(), 120.0)
	Mission.act("lab", {"auto": true})
	run_until(func() -> bool: return not Habitat.is_night(), 1440.0)
	Mission.act("patch_rim")
	check(Habitat.plants_in("rim").has("glowmoss"), "Glowmoss planted at the Crater Rim")
	# A tray of Saltcress for the Gravel Fan.
	Mission.act("lab", {"auto": true})
	var tk := str(Chapter3.tray()["k"])
	run_until(func() -> bool: return not Chapter3.tray_growing(), 120.0)
	Mission.act("lab", {"auto": true})
	run_until(func() -> bool: return not Habitat.is_night(), 1440.0)
	Mission.act("patch_fan")
	check(Habitat.plants_in("fan").has(tk), "%s planted at the Gravel Fan" % Habitat.species_name(tk))
	run_until(func() -> bool: return false, 60.0)
	var fl := Habitat.relay_flow()
	check(float(fl[0]) <= Habitat.RELAY_CAP + 0.001 and float(fl[0]) > 0.0, "the relay shares its %.1f L/min: %.2f of %.2f asked" % [Habitat.RELAY_CAP, float(fl[0]), float(fl[1])])

	print("-- chapter 3: greenery goal and the final survey")
	check(str(Mission.objective()["title"]).begins_with("Green the valley"), "objective: the greenery goal: %s" % Mission.objective()["title"])
	var trays := 0
	var t_goal := 0.0
	while not GameState.has_flag(Chapter3.GOAL_MET) and t_goal < 12000.0:
		# A player keeps the nursery busy: sow, collect, plant on bare ground by day.
		var t := Chapter3.tray()
		if str(t["k"]) == "":
			Mission.act("lab", {"auto": true})
		elif not Chapter3.tray_growing() and not bool(t["taken"]):
			Mission.act("lab", {"auto": true})
		elif Chapter3.carrying_tray() and not Habitat.is_night():
			for p in Habitat.visible_patches():
				if Habitat.plants_in(p).is_empty() or (Habitat.total_cov(p) < 0.3 and not Habitat.plants_in(p).has(str(t["k"]))):
					if bool(Mission.act("patch_" + p).get("ok", false)) and not Chapter3.carrying_tray():
						trays += 1
						break
		run_until(func() -> bool: return GameState.has_flag(Chapter3.GOAL_MET), 60.0)
		t_goal += 60.0
	check(GameState.has_flag(Chapter3.GOAL_MET), "greenery goal met: %.0f%% after %.0f h, %d more trays, %d storms" % [Habitat.greenery_percent(), t_goal / 60.0, trays, Weather.storms_seen()])
	check(not GameState.has_flag(Chapter3.CH3), "not complete before the final survey")
	run_until(func() -> bool: return Habitat.is_night(), 1440.0)
	var lp := str(Chapter3.final_left()[0])
	Mission.scan(Chapter3.ground(Habitat.patch_pos(lp)), "exterior", [])
	check(not lp in Chapter3.final_done(), "no survey readings in the dark")
	run_until(func() -> bool: return not Habitat.is_night(), 1440.0)
	for p in Chapter3.final_left().duplicate():
		Mission.scan(Chapter3.ground(Habitat.patch_pos(str(p))), "exterior", [])
	check(Chapter3.final_left().is_empty() and GameState.has_flag(Chapter3.FINAL), "final survey: %d green beds logged" % Chapter3.final_done().size())
	check(str(Mission.act("terminal").get("ui", "")) == "dialogue", "Meridian final transmission")
	Mission.complete_dialogue("ch3_final")
	check(GameState.has_flag(Chapter3.CH3) and done[0], "Chapter 3 completes")

	print("-- side task: ship parts")
	check(GameState.has_flag(Chapter3.PARTS_TALK), "the debris log lists the ship parts")
	tend_weather()
	var oh: Dictionary = Mission.objective()
	check(str(oh["title"]) != "Chapter 3 complete" or str(oh["hint"]).contains("5 ship parts"), "the open-play hint mentions the side task: %s" % str(oh))
	# R-2 may be on its storm drill (into the garage and back): this test takes it out of it.
	Habitat.rover()["storm"] = ""
	var pq: Vector2 = Chapter3.PARTS["plate"]["pos"]
	Habitat.rover()["cargo"] = ""
	Habitat.set_rover_pos(Vector2(80, 80))
	check(Mission.availability("part_plate").contains("R-2"), "too heavy for E-1 alone: %s" % Mission.availability("part_plate"))
	var alloy0 := Works.inv("alloy")
	var circ0 := Works.inv("circuit")
	for k in Chapter3.PART_ORDER:
		Habitat.set_rover_pos(Chapter3.PARTS[k]["pos"] + Vector2(2, 1))
		check(bool(Mission.act("part_" + k)["ok"]) and Chapter3.part_state(k) == "rover", "R-2 lifts the %s" % Chapter3.PARTS[k]["name"])
		if k == "strut":
			Habitat.set_rover_pos(Vector2(60, 60))
			check(Mission.availability("loader").contains("R-2"), "unloading needs R-2 at the pad")
			Habitat.set_rover_pos(Habitat.LOADER + Vector2(2, 1))
			check(Mission.prompt("loader").begins_with("Unload 2"), "pad offers to unload 2 parts")
			Mission.act("loader")
			check(Chapter3.parts_in("delivered") == 2, "two parts delivered to the workshop")
			check(Mission.prompt("workbench").begins_with("Salvage the scorched hull plate"), "workbench offers to salvage: %s" % Mission.prompt("workbench"))
			Mission.act("workbench")
			Mission.act("workbench")
	check(Chapter3.parts_in("rover") == 3, "three more parts on R-2")
	Habitat.set_rover_pos(Habitat.LOADER + Vector2(2, 1))
	Mission.act("loader")
	while Chapter3.parts_in("delivered") > 0:
		Mission.act("workbench")
	check(Chapter3.parts_in("salvaged") == 5 and GameState.has_flag(Chapter3.PARTS_DONE), "all five ship parts salvaged")
	check(Works.inv("alloy") >= alloy0 + 5 and Works.inv("circuit") >= circ0 + 3, "materials added (alloy +%d, boards +%d)" % [Works.inv("alloy") - alloy0, Works.inv("circuit") - circ0])
	check(not Mission.prompt("workbench").begins_with("Salvage the"), "workbench back to its normal use")
	var jids := (GameState.data["journal"] as Array).map(func(e: Variant) -> String: return str((e as Dictionary).get("id", "")))
	check("note_part_core" in jids and "note_part_plate" in jids, "journal notes for the salvaged parts")

	_chapter4()

	print("-- heavy unit keeps out of the lake; E-1 and water")
	var bsn := WorldLayout.basin_site()
	check(Works.lake() > 300.0 and Works.lake_keep_radius() > 5.0, "the full lake has a keep-out radius (%.1f m)" % Works.lake_keep_radius())
	Works.w()["robot"]["x"] = bsn.x - 20.0
	Works.w()["robot"]["z"] = bsn.y
	var deepest := 0.0
	var arrived := false
	for i in 400:
		arrived = Works._move_robot(bsn + Vector2(20.0, 0.5), 0.05)
		deepest = maxf(deepest, Works.water_depth(Works.robot_pos()))
		if arrived:
			break
	check(arrived and deepest < 0.4, "heavy unit drives round the lake, not through it (deepest %.2f m)" % deepest)
	check(Works.water_depth(bsn) > 1.0 and Works.water_depth(bsn + Vector2(30, 0)) == 0.0, "water depth: deep in the middle, none on dry ground")
	check(Works.water_depth(Chapter3.lake_shore()) < 0.12, "the water point is at the edge, not in deep water")

	_drills()

	print("-- version 2 saves load with Chapter 3 defaults")
	var old := GameState.default_data("standard")
	old["version"] = 2
	old.erase("habitat")
	check(GameState.load_from(old) == "" and Habitat.plants_in("inlet").is_empty() and str(Habitat.rover()["state"]) == "none", "version 2 save loads; habitat starts empty")


func _ok(id: String) -> bool:
	var r := Mission.act(id)
	if not bool(r.get("ok", false)):
		print("        (", id, ": ", r.get("reason", ""), ")")
	return bool(r.get("ok", false))


## Waits out any storm (and its prep) so the next step is not refused for the weather.
func _calm() -> void:
	run_until(func() -> bool: return Weather.phase() == "clear", 600.0)
	tend_weather()


func _chapter4() -> void:
	print("-- chapter 4: The Meridian wants the MX-3 running")
	_calm()
	run_until(func() -> bool: return Weather.repairs().is_empty(), 60.0)
	check(str(Mission.objective()["title"]) == "Report to the Meridian", "after Chapter 3 the objective is the Meridian's next call (%s)" % Mission.objective()["title"])
	check(str(Mission.act("terminal").get("ui", "")) == "dialogue", "terminal opens the chapter 4 brief")
	Mission.complete_dialogue("ch4_brief")
	check(GameState.has_flag(Chapter4.BRIEF) and int(GameState.data["chapter"]) == 4, "chapter 4 begins")
	check(Chapter4.repairs_left() == 6, "six repair steps on the MX-3")
	var keep := (Works.w()["inv"] as Dictionary).duplicate()
	(Works.w()["inv"] as Dictionary)["alloy"] = 0
	var r := Mission.act("miner")
	check(not bool(r["ok"]) and str(r["reason"]).contains("cargo racks"), "short of alloy: the MX-3 says so and points at the racks")
	check(Mission.prompt("workbench").begins_with("Strip a damaged cargo rack"), "the work area offers to strip a cargo rack")
	_ok("workbench")
	check(Works.inv("alloy") == 2, "stripping a rack gives alloy")
	for k in keep:
		(Works.w()["inv"] as Dictionary)[k] = int(keep[k])
	Works.add_items({"alloy": 6, "polymer": 3, "circuit": 3})
	check(Mission.prompt("miner").begins_with("Print a new control core"), "first step: print a control core")
	check(_ok("miner") and Works.has_open("fab_mx_core"), "control core queued at the fabricator")
	check(Mission.prompt("miner").begins_with("Call the heavy unit"), "while it prints, the next step is offered: %s" % Mission.prompt("miner"))
	check(run_until(func() -> bool: return Works.inv("mx_core") > 0, 60.0), "control core printed")
	check(Mission.prompt("miner") == "Fit the new control core", "MX-3 offers to fit the core")
	_ok("miner")
	check(GameState.has_flag(Chapter4.CORE), "core fitted")
	check(_ok("miner") and Works.has_open("mx_track"), "heavy unit called to lift the MX-3")
	var lifted := [false]
	run_until(func() -> bool:
		if Works.in_garage():
			lifted[0] = true
		return GameState.has_flag(Chapter4.TRACK), 200.0)
	check(GameState.has_flag(Chapter4.TRACK) and lifted[0], "the heavy unit came into the garage and the track is back on")
	check(str(Mission.objective()["title"]).contains("drive motor"), "objective: fetch the spare motor (%s)" % Mission.objective()["title"])
	check(Mission.prompt("motor_crate").begins_with("Take the spare drive motor"), "crate C-7 holds the motor")
	_ok("motor_crate")
	check(Mission.prompt("miner") == "Swap in the spare drive motor", "MX-3 offers the motor swap")
	_ok("miner")
	check(GameState.has_flag(Chapter4.MOTOR) and Mission.prompt("motor_crate") == "Crate C-7 (empty)", "motor fitted, crate empty")
	check(_ok("miner") and Works.has_open("fab_temp_drum"), "temporary drum queued")
	run_until(func() -> bool: return Works.inv("temp_drum") > 0, 60.0)
	_ok("miner")
	check(GameState.has_flag(Chapter4.DRUM_TEMP), "temporary drum fitted")
	_ok("miner")
	check(GameState.has_flag(Chapter4.RAM), "boom ram line replaced")
	check(Mission.prompt("miner") == "Run a test cycle", "test cycle offered")
	_ok("miner")
	check(GameState.has_flag(Chapter4.MX_READY) and Chapter4.repairs_left() == 0, "MX-3 repaired and tested")

	print("-- chapter 4: seismic survey")
	Mission.act("terminal")
	Mission.complete_dialogue("ch4_survey")
	check(GameState.has_flag(Chapter4.SURVEY_TALK), "The Meridian marks the survey ring")
	Chapter4.spot = Vector2(0, 0)
	check(Mission.availability("stake_spot").contains("Outside"), "stakes only inside the ring")
	Chapter4.spot = Vector2(70, -3)
	check(_ok("stake_spot") and Chapter4.stakes().size() == 1, "first stake placed")
	Chapter4.spot = Vector2(71, -1)
	check(Mission.availability("stake_spot").contains("Too close"), "stakes keep their spacing")
	Chapter4.spot = Vector2(56, -6)
	_ok("stake_spot")
	check(_ok("stake_2") and Chapter4.stakes().size() == 1, "a stake can be pulled up again")
	Chapter4.spot = Vector2(66, -9)
	_ok("stake_spot")
	Chapter4.spot = Vector2(62, -2)
	_ok("stake_spot")
	check(GameState.has_flag(Chapter4.STAKED) and Chapter4.quality() > 0.7, "three stakes: survey done, quality %d%%" % int(Chapter4.quality() * 100.0))
	var jids := (GameState.data["journal"] as Array).map(func(e: Variant) -> String: return str((e as Dictionary).get("id", "")))
	check("reading_seismic" in jids, "cross-section in the journal")
	Mission.act("terminal")
	Mission.complete_dialogue("ch4_approve")
	check(GameState.has_flag(Chapter4.APPROVED), "The Meridian approves the mine site")
	Mission.scan(Chapter4.ground(Chapter4.PEBBLES), "exterior", [])
	check(GameState.has_flag(Chapter4.ORE_FOUND), "scanning the pebbles confirms the ore")

	print("-- chapter 4: the mine")
	_ok("miner")
	check(Chapter4.mx_loc() == "driving", "the MX-3 drives out of the garage")
	var hit_ship := [false]
	run_until(func() -> bool:
		if Works.in_ship(Chapter4.mx_pos(), -0.5):
			hit_ship[0] = true
		return Chapter4.mx_loc() == "mine", 120.0)
	check(Chapter4.mx_loc() == "mine" and not hit_ship[0] and GameState.has_flag(Chapter4.MX_OUT), "it reaches the outcrop without driving through the ship")
	r = Mission.act("drift")
	check(not bool(r["ok"]) and str(r["reason"]).contains("head-frame"), "no cut without the head-frame")
	check(_ok("chute") and Works.has_open("build_headframe"), "head-frame ordered")
	check(run_until(func() -> bool: return GameState.has_flag(Chapter4.HEADFRAME), 300.0), "the heavy unit builds the head-frame")
	_calm()
	check(_ok("drift") and Chapter4.mx_task() == "cut", "first cut starts")
	run_until(func() -> bool: return Chapter4.stage() >= 1, 300.0)
	check(Chapter4.stage() == 1 and Chapter4.chute() >= 6, "stage 1 cut: %d ore in the chute" % Chapter4.chute())
	check(not bool(Mission.act("drift")["ok"]), "stage 2 needs supports first: %s" % Mission.availability("drift"))
	check(Chapter4.objective()["title"] == "Report the first ore to the Meridian", "objective: report the first cut, no haul to the ship")
	Habitat.rover()["cargo"] = ""
	Habitat.set_rover_pos(Chapter4.CHUTE + Vector2(2, 1))
	check(Mission.prompt("chute").contains("waiting for the foundry") and _ok("chute") and Chapter4.rover_ore() == 0, "the ore waits in the chute until the foundry is up")

	print("-- chapter 4: the foundry module")
	check(not Chapter4.handles("furnace"), "no furnace before the Meridian's plan")
	Mission.act("terminal")
	Mission.complete_dialogue("ch4_furnace")
	check(GameState.has_flag(Chapter4.FURNACE_TALK) and not Chapter4.furnace_open() and not Chapter4.handles("furnace"), "The Meridian's plan: no furnace until the module is set up")
	check(Chapter4.handles("foundry_site") and Mission.prompt("foundry_site") == "Order the foundry pad", "the foundry site offers a pad")
	check(Chapter4.objective()["title"] == "Order a pad for the foundry module", "objective: order the pad")
	_calm()
	check(_ok("foundry_site") and Works.has_open("foundry_pad"), "pad ordered")
	check(run_until(func() -> bool: return GameState.has_flag(Chapter4.FOUNDRY_PAD), 300.0), "the heavy unit levels the pad")
	check(Chapter4.drop_eta() > 0.0 and Chapter4.busy() and Chapter4.objective()["title"].begins_with("Foundry module landing"), "the module is on its way down")
	var bl := Works.path_blockers().filter(func(b: Dictionary) -> bool: return str(b.get("name", "")) == "the foundry")
	check(bl.is_empty(), "no foundry blocker before it lands")
	check(run_until(func() -> bool: return GameState.has_flag(Chapter4.FOUNDRY_DROP), 40.0), "the module lands")
	bl = Works.path_blockers().filter(func(b: Dictionary) -> bool: return str(b.get("name", "")) == "the foundry")
	check(bl.size() == 1 and not Chapter4.handles("foundry_site") and Chapter4.handles("foundry_module"), "landed: a blocker, and the module offers set-up")
	_calm()
	check(_ok("foundry_module") and Works.has_open("foundry_hookup"), "set-up ordered")
	check(run_until(func() -> bool: return GameState.has_flag(Chapter4.FOUNDRY), 300.0), "the heavy unit bolts it down and powers it")
	check(Chapter4.furnace_open() and Chapter4.handles("furnace") and Chapter4.handles("foundry_hopper"), "the foundry is open")
	check(Chapter4.objective()["title"].begins_with("Haul"), "objective: haul the ore from the chute to the foundry")
	Habitat.set_rover_pos(Vector2(0, 40))
	check(Mission.act("chute").get("reason", "").contains("R-2"), "the chute needs R-2 beside it")
	Habitat.set_rover_pos(Chapter4.CHUTE + Vector2(2, 1))
	_ok("chute")
	check(Chapter4.rover_ore() == 6, "R-2 takes six ore")
	check(Chapter4.objective()["title"].contains("foundry hopper"), "objective: tip it into the foundry hopper")
	Habitat.set_rover_pos(Chapter4.foundry(Chapter4.L_HOPPER) + Vector2(1.5, 1.5))
	check(_ok("foundry_hopper") and Works.inv("ore") == 6 and GameState.has_flag(Chapter4.FIRST_ORE), "first ore straight into the foundry hopper")
	check(Chapter4.objective()["scene"] == "exterior" and Chapter4.objective()["title"] == "Smelt ore at the foundry", "objective: smelt at the foundry outside")
	_calm()
	check(_ok("furnace") and Chapter4.smelting() and Works.inv("ore") == 0, "six ore into the furnace")
	check(is_equal_approx(Chapter4.furnace_rate(), Chapter4.NIGHT_RATE if Habitat.is_night() else 1.0), "furnace runs faster at night")
	run_until(func() -> bool: return not Chapter4.smelting(), 400.0)
	check(Works.inv("ferrolite") == 3 and GameState.has_flag(Chapter4.FIRST_INGOT), "three ferrolite ingots")
	check(Chapter4.moulds_available() == ["beams"], "only the beam mould at first")
	_calm()
	_ok("casting")
	run_until(func() -> bool: return not Chapter4.smelting(), 200.0)
	check(Works.inv("beam") == 2 and Works.inv("ferrolite") == 2, "cast two support beams")
	_calm()
	check(_ok("drift") and GameState.has_flag(Chapter4.SUPPORTS), "supports set in the drift")
	check(_ok("drift"), "stage 2 cut starts")
	run_until(func() -> bool: return Chapter4.stage() >= 2, 300.0)
	check(Chapter4.stage() == 2, "stage 2 cut (chute %d)" % Chapter4.chute())
	check("drum" in Chapter4.moulds_available(), "the drum mould unlocks")
	while str(Chapter4.m()["mould"]) != "drum":
		_ok("moulds")
	Habitat.set_rover_pos(Chapter4.CHUTE + Vector2(2, 1))
	_ok("chute")
	var ore0 := Works.inv("ore")
	var carried := Chapter4.rover_ore()
	check(not bool(Mission.act("foundry_hopper").get("ok", true)) or Chapter4.rover_ore() == carried, "the hopper needs R-2 beside it")
	Habitat.set_rover_pos(Chapter4.foundry(Chapter4.L_HOPPER) + Vector2(1.5, 1.5))
	check(Mission.prompt("foundry_hopper").begins_with("Tip %d ore" % carried), "the foundry hopper offers to take the ore")
	check(_ok("foundry_hopper") and Chapter4.rover_ore() == 0 and Works.inv("ore") == ore0 + carried, "R-2 tips ore straight into the foundry hopper")
	_calm()
	_ok("furnace")
	run_until(func() -> bool: return not Chapter4.smelting(), 400.0)
	check(Works.inv("ferrolite") >= 3, "enough ingots for the drum (%d)" % Works.inv("ferrolite"))
	_calm()
	_ok("casting")
	run_until(func() -> bool: return not Chapter4.smelting(), 200.0)
	check(Works.inv("cutter_drum") == 1, "ferrolite cutter drum cast")
	check(_ok("mx3") and GameState.has_flag(Chapter4.DRUM_CAST) and Chapter4.cut_minutes() < 30.0, "cast drum fitted: faster cuts")

	print("-- chapter 4: windbreaks for the far beds")
	while str(Chapter4.m()["mould"]) != "plates":
		_ok("moulds")
	while Works.inv("plate") < 4:
		if Works.inv("ferrolite") < 1:
			if Works.inv("ore") < 2:
				if Chapter4.chute() < 2:
					_calm()
					_ok("drift")
					run_until(func() -> bool: return Chapter4.mx_task() == "", 200.0)
				Habitat.set_rover_pos(Chapter4.CHUTE + Vector2(2, 1))
				_ok("chute")
				Habitat.set_rover_pos(Habitat.LOADER + Vector2(2, 1))
				_ok("loader")
			_calm()
			_ok("furnace")
			run_until(func() -> bool: return not Chapter4.smelting(), 400.0)
		_calm()
		_ok("casting")
		run_until(func() -> bool: return not Chapter4.smelting(), 200.0)
	check(Works.inv("plate") >= 4, "four ferrolite plates cast")
	run_until(func() -> bool: return Weather.phase() == "clear" and not Habitat.is_night(), 1440.0)
	tend_weather()
	var e0 := Habitat.exposure("fan")
	check(Mission.prompt("patch_fan").begins_with("Raise a ferrolite windbreak"), "far bed offers a windbreak")
	_ok("patch_fan")
	_ok("patch_rim")
	check(GameState.has_flag(Chapter4.WINDBREAKS), "both far beds sheltered")
	check(Habitat.exposure("fan") < e0 or e0 == 0.0, "the windbreak cuts the wind (%.2f -> %.2f)" % [e0, Habitat.exposure("fan")])
	check(not "fan" in Weather.beds() and not "rim" in Weather.beds(), "sheltered beds need no storm covers")
	var lines := []
	Chapter4.on_storm_over(lines)
	check(Chapter4.drift_sanded() and "dig out the drift mouth at the mine" in Weather.repairs(), "a storm banks sand against the drift mouth")
	check(Chapter4.can_cut().contains("Sand"), "no cutting until it is dug out")
	_ok("drift")
	check(not Chapter4.drift_sanded(), "sand dug out")

	print("-- chapter 4: save, reload, finish")
	var snap := GameState.snapshot()
	check(GameState.load_from(snap) == "" and Chapter4.mx_loc() == "mine" and Chapter4.windbreaks().size() == 2, "mine state survives a save and reload")
	var done := [false]
	Mission.chapter_completed.connect(func(c: int) -> void: done[0] = c == 4, CONNECT_ONE_SHOT)
	check(str(Mission.act("terminal").get("ui", "")) == "dialogue", "The Meridian's final call for chapter 4")
	Mission.complete_dialogue("ch4_final")
	check(GameState.has_flag(Chapter4.CH4) and done[0], "Chapter 4 completes")
	check(str(Mission.objective()["title"]) == "Report to the Meridian", "after chapter 4 the Meridian calls again (%s)" % Mission.objective()["title"])
	_chapter5()


func _day() -> void:
	_calm()
	run_until(func() -> bool: return Weather.phase() == "clear" and not Habitat.is_night(), 1440.0)
	tend_weather()


func _raise_tray(k: String) -> bool:
	var r := Mission.act("lab", {"species": k})
	if not bool(r.get("ok", false)):
		print("        (lab ", k, ": ", r.get("reason", ""), ")")
		return false
	run_until(func() -> bool: return not Chapter3.tray_growing(), 400.0)
	if not Chapter3.potted(k):
		return _ok("lab") and Chapter3.carrying_tray()
	# Trees: potted in the lab, sent to the cargo pad, loaded onto R-2 there.
	if not (_ok("lab") and Chapter3.tree_pot() == "pad" and not Chapter3.carrying_tray()):
		return false
	Habitat.set_rover_pos(Habitat.LOADER + Vector2(2.0, 0.0))
	return _ok("loader") and Chapter3.tree_pot() == "rover" and Chapter3.carrying_tray() and str(Habitat.rover()["cargo"]) == "tree"


## The running spillway shoves E-1 downstream; a ferrolite bridge carries both E-1 and the
## heavy unit over it, and the heavy unit plans its route over the bridge.
func _bridge() -> void:
	print("-- chapter 5: the spillway current and the bridge")
	var mid: Vector2 = Chapter5.along(Chapter5.channel_points(), 0.7)[0]
	var cur := Chapter5.current_at(mid)
	var down: Vector2 = Chapter5.along(Chapter5.channel_points(), 0.7)[1]
	check(bool(cur[1]) and (cur[0] as Vector2).dot(down) > 0.5, "driving into the spillway: the current pushes downstream (%s)" % cur[0])
	check(not bool(Chapter5.current_at(mid + Vector2(4.0, 0.0))[1]), "no current on the bank")
	var bc: Vector2 = Chapter5.bridge_at()[0]
	var across := Vector2(-down.y, down.x)
	var west := bc + across * 9.0
	var east := bc - across * 9.0
	Works.invalidate_paths()
	var walled := false
	for b: Dictionary in Works.path_blockers():
		if str(b.get("name", "")) == "the spillway" and (b["pos"] as Vector2).distance_to(bc) < 1.5:
			walled = true
	check(walled, "without a bridge the spillway is a wall for the machines")
	check(Chapter5.handles("bridge_site") and Mission.prompt("bridge_site").contains("bridge"), "bridge site offered: %s" % Mission.prompt("bridge_site"))
	var plates0 := Works.inv("plate")
	(Works.w()["inv"] as Dictionary)["plate"] = 0
	var r := Mission.act("bridge_site")
	check(not bool(r["ok"]) and str(r["reason"]).contains("plate"), "a bridge needs plates: %s" % r.get("reason", ""))
	(Works.w()["inv"] as Dictionary)["plate"] = Chapter5.BRIDGE_COST["plate"]
	_day()
	check(_ok("bridge_site") and Works.has_open("build_bridge"), "bridge ordered")
	check(run_until(func() -> bool: return GameState.has_flag(Chapter5.BRIDGE), 300.0), "the heavy unit builds the bridge")
	check(Works.inv("plate") == 0, "the bridge used its plates")
	check(not bool(Chapter5.current_at(bc)[1]), "no current on the bridge")
	check(Chapter5.deck_lift(bc) > 0.3 and Chapter5.deck_lift(bc + across * 3.0) < Chapter5.deck_lift(bc), "the deck stands over the channel, ramps lead down (%.2f m)" % Chapter5.deck_lift(bc))
	Works.invalidate_paths()
	var pf := Pathfinder.new()
	pf.set_world(Works.path_blockers(), Works.SHIP_KEEP_OUT)
	var p := west
	var via_bridge := false
	for i in 40:
		var nx := pf.next(p, east)
		p = p.move_toward(nx, 1.0)
		if p.distance_to(bc) < 2.0:
			via_bridge = true
		if p.distance_to(east) < 0.5:
			break
	check(via_bridge and p.distance_to(east) < 0.5, "the heavy unit's route across the spillway goes over the bridge")
	(Works.w()["inv"] as Dictionary)["plate"] = plates0


func _chapter5() -> void:
	print("-- chapter 5: trees, native grass, a second lake")
	check(Habitat.plants_in("grove_west").is_empty() and not "grove_west" in Habitat.visible_patches(), "grove ground stays closed before chapter 5")
	var ch3_pct := Habitat.greenery_percent()
	check(str(Mission.act("terminal").get("ui", "")) == "dialogue", "terminal opens the chapter 5 brief")
	Mission.complete_dialogue("ch5_brief")
	check(GameState.has_flag(Chapter5.BRIEF) and int(GameState.data["chapter"]) == 5 and GameState.CHAPTER_NAMES[4] == "Canopy", "chapter 5 begins")
	check("parasol" in Chapter3.tray_choices() and "spire" in Chapter3.tray_choices(), "tree saplings can be raised in the lab tray")
	check("grove_west" in Habitat.visible_patches() and "low_shore" in Habitat.visible_patches(), "grove flags appear")
	check(Chapter5.valley_percent() < ch3_pct, "the valley measure counts the new ground too (%.0f%% < %.0f%%)" % [Chapter5.valley_percent(), ch3_pct])
	check(str(Mission.objective()["title"]).contains("shimmer"), "first: look at the shimmer on the shore (%s)" % Mission.objective()["title"])
	check(Works.water_depth(Chapter5.GLASS_SPOT) < 0.2, "the shimmer is reachable at the waterline (depth %.2f)" % Works.water_depth(Chapter5.GLASS_SPOT))
	_ok("glass_spot")
	check(GameState.has_flag(Chapter5.GLASS_FOUND) and Mission.prompt("lab") == "Study the glassgrass blades", "blades cut, the lab offers to study them")
	var r := Mission.act("lab")
	check(r.has("message") and GameState.has_flag(Chapter5.GLASS_STUDIED) and Chapter5.glass_carried(), "glassgrass is native; cuttings ready")
	_day()
	check(Mission.prompt("patch_inlet").begins_with("Plant the glassgrass"), "any flag offers to plant the cuttings")
	_ok("patch_inlet")
	check(GameState.has_flag(Chapter5.GLASS_PLANTED) and Habitat.plants_in("inlet").has("glassgrass"), "glassgrass planted")

	print("-- chapter 5: pits and the first tree")
	var plates := Works.inv("plate")
	(Works.w()["inv"] as Dictionary)["plate"] = 0
	check(str(Mission.objective()["hint"]).contains("plate"), "no plates: the objective says the pit needs one from the foundry (%s)" % Mission.objective()["title"])
	Works.add_items({"plate": 9 + plates})
	check(str(Mission.objective()["title"]).contains("planting pit"), "next: a planting pit (%s)" % Mission.objective()["title"])
	check(Mission.prompt("patch_grove_west").begins_with("Order a planting pit"), "grove flag offers a pit")
	check(_ok("patch_grove_west") and Works.has_open("dig_pit"), "pit ordered")
	check(run_until(func() -> bool: return Chapter5.has_pit("grove_west"), 200.0), "the heavy unit digs the pit")
	var tc0 := GameState.clock()
	check(_raise_tray("parasol"), "a Parasol sapling raised in the lab, potted and loaded onto R-2")
	check(GameState.clock() - tc0 >= Chapter3.SAPLING_MINUTES["parasol"] - 1.0, "a tree sapling takes hours, not minutes (%.0f min)" % (GameState.clock() - tc0))
	check(Mission.prompt("patch_grove_low").begins_with("Order a planting pit"), "no pit at Low Grove: [E] orders one instead of planting")
	r = Mission.act("patch_inlet")
	check(not bool(r["ok"]) and str(r["reason"]).contains("pit"), "trees refuse ground without a pit: %s" % r.get("reason", ""))
	_day()
	Habitat.set_rover_pos(Habitat.patch_pos("grove_west") + Vector2(20.0, 0.0))
	r = Mission.act("patch_grove_west")
	check(not bool(r["ok"]) and str(r["reason"]).contains("R-2"), "a potted tree waits for R-2 to bring it: %s" % r.get("reason", ""))
	Habitat.set_rover_pos(Habitat.patch_pos("grove_west") + Vector2(2.0, 1.0))
	check(_ok("patch_grove_west") and Habitat.plants_in("grove_west").has("parasol") and GameState.has_flag(Chapter5.FIRST_TREE), "Parasol planted in the West Grove pit")
	check(str(Habitat.rover()["cargo"]) == "" and Chapter3.tree_pot() == "", "R-2's bed is empty again after planting")
	check(Habitat.unsuitable("grove_west", "parasol") != "", "West Grove is too dry for a Parasol without drip water (%s)" % Habitat.unsuitable("grove_west", "parasol"))
	check(Habitat.connect_branch("grove_west") == "", "drip branch to the West Grove")
	check(Habitat.unsuitable("grove_west", "parasol") == "", "with drip water the Parasol is fine (%s; supply %.2f, demand %.1f of %.1f)" % [
		Habitat.unsuitable("grove_west", "parasol"), Habitat.supply_ratio("grove_west"), Habitat.total_demand(), Habitat.CAPACITY])

	print("-- chapter 5: the spillway and the second lake")
	check(str(Mission.act("terminal").get("ui", "")) == "dialogue", "the Meridian calls about water")
	Mission.complete_dialogue("ch5_channel")
	check(Mission.prompt("spillway").begins_with("Order the spillway"), "spillway site offered")
	check(_ok("spillway") and Works.has_open("cut_channel"), "spillway ordered")
	check(run_until(func() -> bool: return GameState.has_flag(Chapter5.CHANNEL), 300.0), "the heavy unit cuts the channel")
	var m0 := Habitat.moisture("grove_low")
	(Works.w()["water"] as Dictionary)["lake"] = Works.LAKE_TARGET * 1.25
	check(run_until(func() -> bool: return GameState.has_flag(Chapter5.LAKE2), 300.0), "the second lake fills from the first (%d m³)" % int(Chapter5.lake2()))
	check(Works.lake() >= Works.LAKE_TARGET * 0.85, "the first lake keeps its water (%d m³)" % int(Works.lake()))
	check(Works.water_depth(Chapter5.LOWER) > 0.3, "the lower hollow holds water")
	check(Habitat.moisture("grove_low") > m0, "the second lake dampens its shore (%.2f -> %.2f)" % [m0, Habitat.moisture("grove_low")])
	_bridge()
	var jv := GameState.journal_count()
	Mission.say("VESTA", "Cast and quenched: test.")
	check(GameState.journal_count() == jv, "VESTA's status lines stay out of the journal")
	Mission.say("SATO", "A test line from the crew.", "earth")
	check(GameState.journal_count() == jv + 1, "the crew's radio words are kept in the journal")

	print("-- chapter 5: shade and understorey")
	var tray_k := ""
	for p in ["grove_low", "grove_bend"]:
		_day()
		_ok("patch_" + p)
		run_until(func() -> bool: return Chapter5.has_pit(p), 200.0)
	check(Chapter5.has_pit("grove_low") and Chapter5.has_pit("grove_bend"), "pits in all three groves")
	(Habitat.plant("grove_west", "parasol") as Dictionary)["cov"] = Chapter5.SHADE_AT + 0.02
	Works.step(5.0)
	check(GameState.has_flag(Chapter5.SHADE) and "shadefern" in Chapter3.tray_choices(), "a grown tree gives shade; understorey seeds unlocked")
	check(_raise_tray("shadefern"), "Shadefern raised")
	_day()
	r = Mission.act("patch_inlet")
	check(not bool(r["ok"]) and str(r["reason"]).contains("shade"), "understorey refuses open ground: %s" % r.get("reason", ""))
	check(_ok("patch_grove_west") and GameState.has_flag(Chapter5.UNDER), "Shadefern planted under the Parasol")
	tray_k = "spire"
	check(_raise_tray(tray_k), "a Spire sapling raised")
	_day()
	var e0 := Habitat.exposure("grove_bend")
	Habitat.set_rover_pos(Habitat.patch_pos("grove_bend") + Vector2(2.0, 1.0))
	_ok("patch_grove_bend")
	(Habitat.plant("grove_bend", "spire") as Dictionary)["cov"] = 0.4
	check(Habitat.exposure("grove_bend") < e0, "a Spire breaks the wind (%.2f -> %.2f)" % [e0, Habitat.exposure("grove_bend")])

	print("-- chapter 5: half the valley")
	_calm()
	check(str(Mission.objective()["title"]).begins_with("Green the valley"), "goal: green the valley (%s %s)" % [Mission.objective()["title"], Weather.repairs()])
	check(not GameState.has_flag(Chapter5.GOAL_MET), "not yet at %.0f%% (%.0f%%)" % [Chapter5.GOAL, Chapter5.valley_percent()])
	for p in Habitat.PATCH_ORDER:
		if Habitat.total_cov(p) < 0.55:
			Habitat.add_plant(p, "glassgrass", "spread", 0.6)
	Works.step(5.0)
	check(GameState.has_flag(Chapter5.GOAL_MET), "valley at %.0f%%: goal met" % Chapter5.valley_percent())
	var snap := GameState.snapshot()
	check(GameState.load_from(snap) == "" and Chapter5.pits().size() == 3 and Chapter5.lake2() > 50.0, "groves and the second lake survive a save and reload (%d pits, %d m³)" % [Chapter5.pits().size(), int(Chapter5.lake2())])
	var done := [false]
	Mission.chapter_completed.connect(func(c: int) -> void: done[0] = c == 5, CONNECT_ONE_SHOT)
	check(str(Mission.act("terminal").get("ui", "")) == "dialogue", "the Meridian's final call for chapter 5")
	Mission.complete_dialogue("ch5_final")
	check(GameState.has_flag(Chapter5.CH5) and done[0], "Chapter 5 completes")
	check(str(Mission.objective()["title"]) == "Chapter 5 complete", "open play after chapter 5")
	_wild()


func _free_spot(k: String, around: Vector2, r0: float, r1: float) -> Vector2:
	for i in 400:
		var a := TAU * float(i % 40) / 40.0
		var rr := lerpf(r0, r1, float(i / 40) / 10.0)
		var q := around + Vector2(cos(a), sin(a)) * rr
		if Wild.problem(q, k) == "" and not Wild.suitability(q, k).begins_with("poor"):
			return q
	return Vector2.INF


func _wild() -> void:
	print("-- wild growth: free planting, a water plant, patches joining up")
	_day()
	check(Wild.prompt_at(Vector2(40, 10)).is_empty(), "no free-planting prompt without a sapling in hand")
	check("mirrorleaf" in Chapter3.tray_choices(), "Mirrorleaf in the seed bank")
	check(_raise_tray("mirrorleaf"), "Mirrorleaf raised in the tray")
	var r := Mission.act("patch_inlet")
	check(not bool(r["ok"]) and str(r["reason"]).contains("water plant"), "a flag refuses the water plant: %s" % r.get("reason", ""))
	var dry := _free_spot("mirrorleaf", WorldLayout.basin_site(), 20.0, 26.0)
	check(dry == Vector2.INF or Wild.problem(WorldLayout.basin_site() + Vector2(30, 0), "mirrorleaf").contains("water plant"), "Mirrorleaf refuses dry ground")
	var shallow := Vector2.INF
	for i in 200:
		var q := WorldLayout.basin_site() + Vector2(cos(i * 0.37), sin(i * 0.37)) * (4.0 + float(i) * 0.06)
		var dep := Works.water_depth(q)
		if dep > 0.15 and dep < 0.9 and Wild.problem(q, "mirrorleaf") == "":
			shallow = q
			break
	check(shallow != Vector2.INF, "a shallow spot in the lake (%s)" % shallow)
	var n0 := Wild.count()
	r = Wild.plant_here(shallow)
	check(bool(r["ok"]) and Wild.count("mirrorleaf") == 1 and not Chapter3.carrying_tray(), "Mirrorleaf planted in the shallows: %s" % r.get("info", r.get("reason", "")))
	check(_raise_tray("dewfan"), "a Dewfan raised for open ground")
	check(not bool(Wild.plant_here(shallow + Vector2(0.3, 0.3))["ok"]), "land plants refuse lake water")
	var spot := _free_spot("dewfan", Habitat.patch_pos("inlet"), float(Habitat.PATCHES["inlet"]["r"]) + 1.0, float(Habitat.PATCHES["inlet"]["r"]) + 6.0)
	check(spot != Vector2.INF, "open ground beside a patch that can carry a Dewfan")
	check(str(Wild.prompt_at(spot).get("text", "")).begins_with("Plant Dewfan here"), "[E] prompt on open ground: %s" % Wild.prompt_at(spot).get("text", ""))
	r = Wild.plant_here(spot)
	check(bool(r["ok"]) and Wild.count("dewfan") >= 1, "Dewfan planted on open ground: %s" % r.get("info", r.get("reason", "")))
	check(not bool(Wild.plant_here(Vector2(150, 150))["ok"]), "nothing to plant without a sapling")
	check(Wild.problem(Vector2(160, -160), "dewfan").contains("far") or Wild.problem(Vector2(160, -160), "dewfan") != "", "far from water: refused (%s)" % Wild.problem(Vector2(160, -160), "dewfan"))
	# The Stiltpalm: no pit, bare sand, far from water, grows very tall.
	check("stiltpalm" in Chapter3.tray_choices() and "stiltpalm" in PlantModels.TREES, "Stiltpalm in the seed bank")
	var cat_missing := []
	for k in Chapter3.tray_choices():
		if not k in PlantCatalog.known():
			cat_missing.append(k)
	check(cat_missing.is_empty(), "every tray species can be picked in the lab catalogue (missing: %s)" % ", ".join(cat_missing))
	check(_raise_tray("stiltpalm"), "a Stiltpalm raised in the tray")
	_day()
	Habitat.set_rover_pos(Habitat.patch_pos("dunes") + Vector2(2.0, 1.0))
	r = Mission.act("patch_dunes")
	check(bool(r["ok"]) and Habitat.plants_in("dunes").has("stiltpalm") and GameState.has_flag(Chapter5.FIRST_PALM), "Stiltpalm planted at the Far Dunes flag, no pit: %s" % r.get("info", r.get("reason", "")))
	check(_raise_tray("stiltpalm"), "a second Stiltpalm raised")
	var sand_spot := _free_spot("stiltpalm", Vector2(74, 40), 0.0, 8.0)
	check(sand_spot != Vector2.INF and Wild.env(sand_spot)["far"], "bare sand far from any water takes a palm (%s)" % sand_spot)
	check(Wild.problem(sand_spot + Vector2(1.0, 1.0), "dewfan") != "", "the same sand refuses a Dewfan (%s)" % Wild.problem(sand_spot + Vector2(1.0, 1.0), "dewfan"))
	Habitat.set_rover_pos(sand_spot + Vector2(30.0, 0.0))
	check(Wild.prompt_at(sand_spot).get("text", "").contains("R-2"), "open sand waits for R-2 with the palm pot")
	Habitat.set_rover_pos(sand_spot + Vector2(2.0, 1.5))
	r = Wild.plant_here(sand_spot)
	check(bool(r["ok"]) and Wild.count("stiltpalm") == 1, "Stiltpalm planted in open sand: %s" % r.get("info", r.get("reason", "")))
	check(Wild.problem(sand_spot + Vector2(2.0, 0.0), "stiltpalm").contains("close"), "palms keep their distance")
	var palm_pl: Dictionary = {}
	for pl: Dictionary in Wild.plots():
		if str(pl["k"]) == "stiltpalm":
			palm_pl = pl
	var palm_c0 := float(palm_pl["cov"])
	var dune_c0 := Habitat.cov("dunes", "stiltpalm")
	var a0 := Wild.green_area()
	var v0 := Chapter5.valley_percent()
	for day in 10:
		run_until(func() -> bool: return false, 1440.0)
		tend_weather()
	check(Wild.count() > n0 + 4, "wild plots spread on their own (%d -> %d)" % [n0, Wild.count()])
	for day in 10:  # a chance roll per step: give the water plant a few more days if needed
		if Wild.count("mirrorleaf") > 1:
			break
		run_until(func() -> bool: return false, 1440.0)
		tend_weather()
	check(Wild.count("mirrorleaf") > 1, "Mirrorleaf spreads along the shore (%d)" % Wild.count("mirrorleaf"))
	check(float(palm_pl["cov"]) > palm_c0 * 3.0 and str(palm_pl["state"]) != "dry", "the palm in bare sand grows without water (%.2f -> %.2f)" % [palm_c0, float(palm_pl["cov"])])
	check(Habitat.cov("dunes", "stiltpalm") > dune_c0, "the Far Dunes palm grows (%.2f -> %.2f)" % [dune_c0, Habitat.cov("dunes", "stiltpalm")])
	check(Ch3Props.palm_scale(float(palm_pl["cov"])) * PlantModels.PALM_H > Ch3Props.palm_scale(palm_c0) * PlantModels.PALM_H + 2.0, "and gets taller (%.1f m -> %.1f m)" % [Ch3Props.palm_scale(palm_c0) * PlantModels.PALM_H, Ch3Props.palm_scale(float(palm_pl["cov"])) * PlantModels.PALM_H])
	check(Ch3Props.palm_scale(0.85) * PlantModels.PALM_H > 12.0, "a full-grown palm stands over 12 m")
	check(Wild.green_area() > a0, "wild green ground grows (%.0f -> %.0f m²)" % [a0, Wild.green_area()])
	var bridge := 0
	for pl: Dictionary in Wild.plots():
		var q := Wild.plot_pos(pl)
		var near := 0
		for p in Habitat.PATCH_ORDER:
			if q.distance_to(Habitat.patch_pos(p)) < float(Habitat.PATCHES[p]["r"]) + 6.0:
				near += 1
		if near >= 2:
			bridge += 1
	check(bridge > 0, "plots fill the gap between neighbouring patches (%d)" % bridge)
	check(Chapter5.valley_percent() >= v0 - 5.0, "wild ground counts toward the valley (%.0f%%)" % Chapter5.valley_percent())
	for pl: Dictionary in Wild.plots():
		check(Works.water_depth(Wild.plot_pos(pl)) <= 0.05 or Wild.aquatic(str(pl["k"])), "no land plot under water")
		break
	var snap := GameState.snapshot()
	var cnt := Wild.count()
	check(GameState.load_from(snap) == "" and Wild.count() == cnt, "wild plots survive a save and reload (%d)" % cnt)


func _drills() -> void:
	print("-- automatic pump: yields to the fabricator instead of tripping")
	var wt: Dictionary = Works.w()["water"]
	var saved := wt.duplicate(true)
	var fab0 := int(Works.w()["fab"]["job"])
	wt["auto"] = true
	wt["hold"] = false
	wt["fault"] = ""
	wt["on"] = true
	wt["lake"] = 100.0
	Works.w()["fab"]["job"] = 999999
	Works._step_water(1.0)
	check(Works.pump_fault() == "" and not Works.pump_on(), "auto pump pauses for the fabricator, no trip")
	Works.w()["fab"]["job"] = 0
	Works._step_water(1.0)
	check(Works.pump_on(), "auto pump restarts once the fabricator is idle")
	wt["on"] = false
	wt["fault"] = "power"
	Works._step_water(1.0)
	check(Works.pump_fault() == "" and Works.pump_on(), "a stuck power trip clears itself in automatic mode")
	print("-- a low lake becomes the objective, with what to do")
	wt["auto"] = false
	wt["on"] = false
	wt["fault"] = ""
	wt["hold"] = false
	wt["lake"] = 150.0
	var lo := Chapter3.low_lake_objective()
	var calm := not Weather.pending() and not Weather.in_storm()
	check(not calm or (str(lo.get("title", "")).begins_with("Lake low") and str(lo["title"]).contains("start the pump")), "low lake, pump off: start the pump (%s)" % lo.get("title", ""))
	check(not calm or Mission.objective().get("title", "") == lo.get("title", "-"), "it comes before the chapter's own objective")
	wt["fault"] = "clog"
	check(not calm or str(Chapter3.low_lake_objective().get("title", "")).contains("strainer"), "low lake, clogged: clear the strainer")
	wt["fault"] = "power"
	check(not calm or str(Chapter3.low_lake_objective().get("title", "")).contains("reset"), "low lake, tripped: reset the pump")
	wt["fault"] = ""
	wt["on"] = true
	check(Chapter3.low_lake_objective().is_empty(), "pump running: no extra objective")
	wt["on"] = false
	wt["lake"] = 400.0
	check(Chapter3.low_lake_objective().is_empty(), "lake fine: no extra objective")
	for k in saved:
		wt[k] = saved[k]
	Works.w()["fab"]["job"] = fab0
	print("-- the heavy unit drives round planted beds, rocks and the lake")
	var blk := Works.path_blockers()
	var crossed := 0
	for to: Vector2 in [Vector2(60, 24), Vector2(58, 48), Chapter4.MX_MINE, Habitat.RELAY, Vector2(30, -40)]:
		var p := WorldLayout.HEAVY_HOME
		var n := 0
		while p.distance_to(to) > 0.1 and n < 300:
			var via := Works.next_waypoint(p, to, "probe")
			var d := via - p
			p = p + d.normalized() * minf(d.length(), 2.0) if d.length() > 0.001 else via
			for c: Dictionary in blk:
				var cp: Vector2 = c["pos"]
				if p.distance_to(cp) < float(c["r"]) - 0.05 and to.distance_to(cp) > float(c["r"]) + 1.5:
					crossed += 1
					if crossed < 4:
						print("        crossed ", c.get("name", ""), " at ", p, " on the way to ", to)
			n += 1
		check(p.distance_to(to) <= 0.1, "path reaches %s (%d steps)" % [to, n])
	check(crossed == 0, "no step inside a bed, rock or the lake (%d)" % crossed)

	print("-- the rover's landing pod: crates, then scrap")
	check(Chapter3.pod_state() == "full", "the pod still holds the supply crates")
	Habitat.rover()["follow"] = false
	Habitat.rover()["goto"] = []
	Habitat.set_rover_pos(WorldLayout.HEAVY_HOME + Vector2(-30, 0))
	check(Mission.availability("pod") != "", "the pod wants R-2 beside it")
	Habitat.set_rover_pos(Habitat.LANDING + Vector2(-2.0, 2.0))
	check(_ok("pod") and Chapter3.pod_state() == "loaded", "R-2's arm lifts the crates out")
	Habitat.set_rover_pos(Habitat.LOADER + Vector2(1.5, 1.5))
	var alloy := Works.inv("alloy")
	check(_ok("loader") and Chapter3.pod_state() == "empty", "crates unloaded at the cargo pad")
	check(Works.inv("alloy") == alloy + 2, "supplies in stock (alloy %d → %d)" % [alloy, Works.inv("alloy")])
	check(_ok("pod") and Works.has_open("salvage_pod"), "the empty pod is ordered cut up")
	run_until(func() -> bool: return Chapter3.pod_state() == "gone", 300.0)
	check(Chapter3.pod_state() == "gone" and Works.inv("alloy") == alloy + 4, "pod cut up for metal")

	print("-- storms: R-2 drives itself into the garage and back")
	_calm()
	Habitat.rover()["follow"] = true
	Habitat.set_rover_pos(Vector2(40, 10))
	Weather.s()["next"] = GameState.clock()
	run_until(func() -> bool: return Weather.pending(), 5.0)
	check(Weather.rover_storm() == "going" and not bool(Habitat.rover()["follow"]), "on the forecast R-2 heads for the garage")
	run_until(func() -> bool: return Weather.rover_storm() == "in", 60.0)
	check(Weather.rover_storm() == "in", "R-2 is in the garage before the storm")
	check(not Habitat.rover_near(Habitat.rover_pos(), 1.0), "a sheltering R-2 is not out in the field")
	check(not bool(Mission.act("rover_bay").get("ok", false)), "the bay post waits while it shelters")
	tend_storms = true
	run_until(func() -> bool: return Weather.rover_storm() == "", 900.0)

	check(Weather.rover_storm() == "" and bool(Habitat.rover()["follow"]), "after the storm R-2 follows E-1 again, as before it")
	# Parked before the storm: it goes back to its bay.
	Habitat.rover()["follow"] = false
	Habitat.rover()["goto"] = []
	Weather.s()["next"] = GameState.clock()
	run_until(func() -> bool: return Weather.rover_storm() == "in", 60.0)
	run_until(func() -> bool: return Weather.rover_storm() == "" and Weather.phase() == "clear", 900.0)
	run_until(func() -> bool: return Habitat.rover_near(Habitat.ROVER_PARK, 0.5), 30.0)
	check(Weather.rover_storm() == "" and Habitat.rover_near(Habitat.ROVER_PARK, 0.5), "a parked R-2 is back in its bay after the storm")
	check(Chapter3.rover_parked(), "and waits there to be called out")
	check(Chapter3.call_rover(true).begins_with("R-2: following") and bool(Habitat.rover()["follow"]), "[R] calls a parked R-2 out to follow")
	check(Chapter3.call_rover(true).begins_with("R-2: waiting") and not bool(Habitat.rover()["follow"]), "[R] again makes it wait")
	check(not Chapter3.call_rover(false).is_empty() and not bool(Habitat.rover()["follow"]), "inside the ship [R] only reports")
