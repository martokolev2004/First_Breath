extends Node
## Mission service for Chapter 2 "The Dry Bore". Mission delegates to this once
## Chapter 1 is complete. Like Chapter 1, every step depends on real state: flags,
## jobs in the Works queue and water actually reaching the basin.

const SITE_TALK := "ch2_site_brief"
const AWAKE := "ch2_heavy_awake"
const BORES := 3
const BORE_DONE := "ch2_bore_dry"
const CORE := "ch2_core_sample"
const HOLLOW := "ch2_hollow_found"
const DRILL_LOST := "ch2_drill_lost"
const CAVE_IN := "ch2_cave_entered"
const CRYSTAL := "cave_crystal_shard"
const STREAM := "cave_ice_stream"
const HEAD := "ch2_drill_head_found"
const ICE := "ch2_ice_sample"
const REFIT := "ch2_drill_refit"
const CORE_STORED := "ch2_core_stored"
const ICE_STORED := "ch2_ice_stored"
const WATER_TALK := "ch2_water_brief"
const BASIN_MARK := "ch2_basin_marked"
const ROCK_MARK := "ch2_rockfall_marked"
const BASIN_DUG := "ch2_basin_dug"
const ROCK_CLEAR := "ch2_rockfall_cleared"
const INSTALLED := "ch2_pipeline_installed"
const PUMP_STARTED := "ch2_pump_started"
const LAKE_FULL := "ch2_lake_filled"
const INSPECTED := "ch2_lake_inspected"
const CH2 := "chapter2_complete"

var SITE_LINES := [
	{"speaker": "VESTA", "kind": "computer", "text": "Meridian channel open. Mission desk three."},
	{"speaker": "ODUYA", "kind": "earth", "text": "E-1, Tomas. We re-ran the orbital pass. The strongest return under your valley sits west of the ship, south of the ravine mouth. I'm marking a prospect zone around it."},
	{"speaker": "ODUYA", "kind": "earth", "text": "Inside that zone, you pick three bore sites. Your sensor reads the surface moisture as you drive: use it. Keep the sites at least six metres apart, so the three cores tell us something."},
	{"speaker": "VOSS", "kind": "earth", "text": "And your colleague in the bay finally gets to work. Wake codes for KT-0417-B are on their way. Wake it at the bay; it drives itself out."},
	{"speaker": "VOSS", "kind": "earth", "text": "One more thing. The crash threw our cargo crates all over the valley. While the big one works, tow home what you can. Some of it we'll need."},
	{"speaker": "E-1", "kind": "explorer", "text": "[happy whirr] Three holes, my choice. One very large friend to dig them. Understood."},
]

var WATER_LINES := [
	{"speaker": "VESTA", "kind": "computer", "text": "Meridian channel open. Uploading the water and core analyses."},
	{"speaker": "ODUYA", "kind": "earth", "text": "That water sample is the best thing I've seen all month. Liquid water, under that sun. It seeps down out of reach of the heat and runs as a river below the valley, if the cavity runs where I think. Organics... inconclusive. I'll want a proper look later."},
	{"speaker": "VOSS", "kind": "earth", "text": "So we bring the water to the basin. Mark the basin for excavation, and the rockfall at the ravine mouth for clearing. The intake goes where that rockfall is now."},
	{"speaker": "VOSS", "kind": "earth", "text": "Then plan the pipe in the construction view, [B]. The ship fabricator prints the pipe and the pump. The pump needs its impeller — that was packed in crate C-4."},
	{"speaker": "ODUYA", "kind": "earth", "text": "When the basin holds water, call us. If it holds, we send you a rover."},
	{"speaker": "E-1", "kind": "explorer", "text": "A lake. I have never made a lake. I will make a good one."},
]

var VERIFY_LINES := [
	{"speaker": "VESTA", "kind": "computer", "text": "Meridian channel open. Transmitting lake telemetry: volume, source level, losses."},
	{"speaker": "ODUYA", "kind": "earth", "text": "...I am looking at four hundred cubic metres of standing water on another world. Source steady. Losses small. Verified."},
	{"speaker": "VOSS", "kind": "earth", "text": "Rover delivery is booked on the next launch window. It lands at the ship. You two did that."},
	{"speaker": "E-1", "kind": "explorer", "text": "[very happy chirps] We did that. The big one did most of the digging. I did the pointing."},
	{"speaker": "VESTA", "kind": "computer", "text": "Log updated. Rover delivery: scheduled."},
]


func _ready() -> void:
	Works.fault.connect(_on_fault)
	Works.changed.connect(_check_lake)


func f(flag: String) -> bool:
	return GameState.has_flag(flag)


func _raise(flag: String) -> bool:
	return GameState.set_flag(flag)


func say(speaker: String, text: String, kind := "computer") -> void:
	Mission.say(speaker, text, kind)


## Where the explorer would plant the next bore site (set every frame by the valley props).
var spot := Vector2.INF


func bores() -> Array:
	return Works.w()["bores"]


func bores_planted() -> int:
	return bores().size()


func bore_xy(i: int) -> Vector2:
	var b: Dictionary = bores()[i]
	return Vector2(float(b["x"]), float(b["z"]))


func bore_done(i: int) -> bool:
	return bool((bores()[i] as Dictionary).get("done", false))


func bores_done() -> int:
	var n := 0
	for i in bores_planted():
		if bore_done(i):
			n += 1
	return n


func cores_taken() -> int:
	var n := 0
	for b in bores():
		if bool((b as Dictionary).get("core", false)):
			n += 1
	return n


## The bore with the strongest echo (the one closest to the hollow), or -1.
func strongest_bore() -> int:
	var best := -1
	var e := -1
	for i in bores_planted():
		var v := int((bores()[i] as Dictionary)["echo"])
		if v > e:
			e = v
			best = i
	return best


## Why a bore site cannot go at p ("" when it can).
func site_problem(p: Vector2) -> String:
	if p == Vector2.INF or not WorldLayout.in_prospect(p):
		return "Outside the Meridian's prospect zone. Drive into the staked ring."
	for i in bores_planted():
		var d := p.distance_to(bore_xy(i))
		if d < WorldLayout.BORE_SPACING:
			return "Too close to bore site %d (%.0f m). Keep %d m apart." % [i + 1, d, int(WorldLayout.BORE_SPACING)]
	var slope := rad_to_deg(acos(clampf(Terrain.slope_at(p.x, p.y), -1.0, 1.0)))
	if slope > WorldLayout.BORE_SLOPE_MAX:
		return "Ground too steep for the drill rig here (%d°)." % int(slope)
	var stand := p + Vector2(0, HeavyRobot.DRILL_REACH)
	if rad_to_deg(acos(clampf(Terrain.slope_at(stand.x, stand.y), -1.0, 1.0))) > WorldLayout.BORE_SLOPE_MAX:
		return "No level ground for the heavy unit beside this spot."
	return ""


func carrying_head() -> bool:
	return f(HEAD) and not f(REFIT)


func player_scene() -> String:
	return str((GameState.data.get("player", {}) as Dictionary).get("scene", ""))


static func ground(p: Vector2, lift := 0.0) -> Vector3:
	return Vector3(p.x, Terrain.height(p.x, p.y) + lift, p.y)


func bore_pos() -> Vector2:
	var i := strongest_bore()
	return bore_xy(i) if i >= 0 else WorldLayout.PROSPECT_CENTER


func robot_world_pos() -> Vector3:
	return ground(Works.robot_pos())


# --------------------------------------------------------------- objectives

func objective() -> Dictionary:
	if f(CH2):
		return Chapter3.objective()
	if not f(SITE_TALK):
		return {"title": "Report to the Meridian", "scene": "interior", "target": ShipLayout.TERMINAL, "marker": true,
			"hint": "The Meridian has the results of a new orbital pass. Use the main terminal."}
	if not f(AWAKE):
		return {"title": "Wake the heavy unit", "scene": "interior", "target": ShipLayout.BAY_DOOR, "marker": true,
			"hint": "The wake codes arrived. The heavy unit waits in the cargo bay."}
	if bores_planted() < BORES:
		return {"title": "Choose bore sites (%d of %d)" % [bores_planted(), BORES], "scene": "exterior",
			"target": ground(WorldLayout.PROSPECT_CENTER), "marker": not WorldLayout.in_prospect(spot),
			"hint": "The Meridian's prospect zone is the staked ring west of the ship. Inside it, drive around watching the moisture index and press [E] where you want a bore. Keep sites %d m apart. Crates can be towed home at any time." % int(WorldLayout.BORE_SPACING)}
	if not f(BORE_DONE):
		var j := Works.robot_job()
		var st := Works.job_status(j) if not j.is_empty() and str(j["kind"]) == "drill_test" else "on the way"
		return {"title": "Test bores in progress (%d of %d done)" % [bores_done(), BORES], "scene": "exterior", "target": robot_world_pos(), "marker": true,
			"hint": "%s: %s. Meanwhile, tow cargo crates home (%d of 6). At the ship terminal you can rest until the jobs end." % [
				Mission.HEAVY_SERIAL, st, Works.crates_home()]}
	if not f(CORE):
		var nxt := 0
		for i in bores_planted():
			if not bool((bores()[i] as Dictionary).get("core", false)):
				nxt = i
				break
		return {"title": "Collect the cores (%d of %d)" % [cores_taken(), BORES], "scene": "exterior", "target": ground(bore_xy(nxt)), "marker": true,
			"hint": "All three bores came up dry. The Meridian wants the cores anyway: each is in the tray beside its hole."}
	if not f(HOLLOW):
		var sb := strongest_bore()
		return {"title": "Scan at bore %d" % (sb + 1), "scene": "exterior", "target": ground(bore_xy(sb)), "marker": true,
			"hint": "Bore %d echoed %s (%d). Too strong for dry rock. Stand by it and press [Q]." % [sb + 1,
				WorldLayout.echo_word(int(bores()[sb]["echo"])), int(bores()[sb]["echo"])]}
	if not f(DRILL_LOST):
		var pj := Works.find_job("probe")
		return {"title": "Probing for a new position", "scene": "exterior", "target": robot_world_pos(), "marker": true,
			"hint": "%s is looking for a better spot above the hollow. %s" % [Mission.HEAVY_SERIAL, Works.job_status(pj) if not pj.is_empty() else ""]}
	if not f(HEAD):
		if player_scene() == "cave":
			return {"title": "Find the drill head", "scene": "cave", "target": CaveWorld.DRILL_HEAD,
				"hint": "Follow the drill's intermittent signal, the lamp glints and the scrape marks. Cold here: charge drains faster."}
		return {"title": "Recover the drill head from the cavity", "scene": "exterior", "target": ground(WorldLayout.cave_gap()), "marker": true,
			"hint": "A cold draught comes from a gap beside the ravine rockfall. The cavity opens there."}
	if not f(ICE):
		if player_scene() == "cave":
			return {"title": "Collect water from the seep", "scene": "cave", "target": CaveWorld.ICE, "marker": true,
				"hint": "Water drips from the overhang at the back of the cavern. Hold a vial under it with [E]."}
		return {"title": "Collect water in the cavity", "scene": "exterior", "target": ground(WorldLayout.cave_gap()), "marker": true,
			"hint": "Water was dripping from the overhang at the back of the cavern."}
	if not f(REFIT):
		if player_scene() == "cave":
			return {"title": "Climb back to the surface", "scene": "cave", "target": CaveWorld.EXIT, "marker": true,
				"hint": "The ledges only go down. The ramp along the north wall climbs back up to a short lip by the entrance."}
		return {"title": "Return the drill head to the heavy unit", "scene": "exterior", "target": robot_world_pos(), "marker": true,
			"hint": "Bring the drill head to %s so it can refit." % Mission.HEAVY_SERIAL}
	if not (f(CORE_STORED) and f(ICE_STORED)):
		return {"title": "Store the samples in the lab", "scene": "interior", "target": ShipLayout.LAB, "marker": true,
			"hint": "The cores and the water vial go into the lab bench analysers."}
	if not f(WATER_TALK):
		return {"title": "Report to the Meridian", "scene": "interior", "target": ShipLayout.TERMINAL, "marker": true,
			"hint": "Send the water analysis to the Meridian from the main terminal."}
	return _water_objective()


func _water_objective() -> Dictionary:
	if not f(BASIN_MARK):
		return {"title": "Mark the basin for excavation", "scene": "exterior", "target": ground(WorldLayout.basin_site() + Vector2(-8, -3)), "marker": true,
			"hint": "Plant a marker at the dry basin with [E]: it queues the excavation."}
	if not f(ROCK_MARK):
		return {"title": "Mark the rockfall for clearing", "scene": "exterior", "target": ground(Terrain.RAVINE_A - WorldLayout.ravine_dir() * 1.5), "marker": true,
			"hint": "Plant a marker at the ravine rockfall with [E]: it prepares the intake site."}
	var rt: Dictionary = Works.w()["route"]
	var pump_ordered := Works.has_open("fab_pump") or Works.was_done("fab_pump")
	var parallel := "Jobs: " + "; ".join(_short_status())
	if not bool(rt["confirmed"]):
		return {"title": "Plan the pipe route [B]", "scene": "", "key": "Press [B] to open the construction view and lay out the pipe route",
			"hint": "Press [B] for the construction view. Place anchors from the intake to the basin, check the cost, then confirm. " + parallel}
	if not pump_ordered:
		return {"title": "Order the pump unit", "scene": "interior", "target": ShipLayout.TERMINAL, "marker": true,
			"hint": "Main terminal, Fabrication page. Needs 3 alloy, 2 control boards and the pump impeller (crate C-4). " + parallel}
	if not f(INSTALLED):
		var missing := _missing_inputs()
		var hint := parallel
		if missing != "":
			hint = "Missing: %s. Tow crates home and reclaim them at the work area. %s" % [missing, parallel]
		return {"title": "Prepare the site and install the pipeline", "scene": "", "hint": hint}
	var wt: Dictionary = Works.w()["water"]
	if str(wt["fault"]) == "clog":
		return {"title": "Pump stopped: clear the intake strainer", "scene": "exterior", "target": ground(WorldLayout.intake()), "marker": true,
			"hint": "Silt blocked the strainer at the intake. Clear it with [E], then restart the pump."}
	if str(wt["fault"]) == "power":
		return {"title": "Pump stopped: reset after the power trip", "scene": "exterior", "target": ground(_pump_switch_pos()), "marker": true,
			"hint": "The fabricator and the pump overloaded the auxiliary supply. Once the fabricator is idle, reset the pump switch."}
	if not f(PUMP_STARTED) or (not bool(wt["on"]) and not f(LAKE_FULL)):
		return {"title": "Start the pump", "scene": "exterior", "target": ground(_pump_switch_pos()), "marker": true,
			"hint": "The pump switch is at the intake by the ravine mouth."}
	if not f(LAKE_FULL):
		return {"title": "Fill the lake (%d of %d m³)" % [int(Works.lake()), int(Works.LAKE_TARGET)], "scene": "exterior",
			"target": ground(WorldLayout.basin_site()), "marker": true,
			"hint": "Water is flowing. Watch it rise, or rest at the ship terminal until the lake reaches the target."}
	if not f(INSPECTED):
		return {"title": "Inspect the lake readings", "scene": "exterior", "target": ground(_gauge_pos()), "marker": true,
			"hint": "Read source, stored water and demand at the gauge on the basin edge."}
	if not f(CH2):
		return {"title": "Report the lake to the Meridian", "scene": "interior", "target": ShipLayout.TERMINAL, "marker": true,
			"hint": "The Meridian verifies the lake from the main terminal."}
	return Chapter3.objective()


func _short_status() -> Array:
	var out := []
	for j in Works.open_jobs():
		out.append("%s — %s" % [Works.job_label(j), Works.job_status(j)])
	if out.is_empty():
		out.append("none running")
	return out


func _missing_inputs() -> String:
	var parts := []
	for j in Works.open_jobs():
		if not bool(j["reserved"]):
			var m := Works.missing_text(j["reserve"])
			if m != "" and str(j["kind"]) != "install_pipe":
				parts.append(m)
	return ", ".join(parts)


func _pump_switch_pos() -> Vector2:
	return WorldLayout.intake() + WorldLayout.ravine_side() * 3.0 - WorldLayout.ravine_dir() * 1.5


func _gauge_pos() -> Vector2:
	var basin := WorldLayout.basin_site()
	var end := basin
	var draft: Array = Works.w()["route"]["draft"]
	if not draft.is_empty():
		var last: Array = draft[draft.size() - 1]
		end = Vector2(float(last[0]), float(last[1]))
	var away := (end - basin)
	if away.length() < 1.0:
		away = Vector2(-1, -1)
	return basin + away.normalized() * 13.6 + away.normalized().orthogonal() * 2.5


# ------------------------------------------------------------------ prompts

const IDS := ["terminal", "cargo_bay", "lab", "workbench", "rockfall", "bore_spot", "bore_1", "bore_2", "bore_3",
	"cave_gap", "cave_exit", "cave_down_1", "cave_down_2", "cave_down_3", "cave_lip_up",
	"drill_head", "ice_sample", "deep_crystals", "ice_stream", "heavy_robot", "basin_marker", "pump_switch", "strainer", "lake_gauge",
	"crate_C1", "crate_C2", "crate_C3", "crate_C4", "crate_C5", "crate_C6"]


func handles(id: String) -> bool:
	return id in IDS


func prompt(id: String) -> String:
	if id.begins_with("crate_"):
		var c := id.substr(6)
		return "Tow %s" % WorldLayout.CRATES[c]["label"]
	if id == "bore_spot":
		return "Mark bore site %d here (moisture %d)" % [bores_planted() + 1, WorldLayout.moisture_index(spot) if spot != Vector2.INF else 0]
	if id.begins_with("bore_"):
		var i := int(id.substr(5)) - 1
		if i >= bores_planted():
			return "Bore site"
		if bore_done(i) and not bool(bores()[i].get("core", false)):
			return "Take core %d" % (i + 1)
		return "Bore %d" % (i + 1)
	match id:
		"terminal":
			if _pending_dialogue() != "":
				return "Open the Meridian channel"
			return "Use the main terminal"
		"cargo_bay":
			return "Wake the heavy unit" if f(SITE_TALK) and not f(AWAKE) else "Cargo bay"
		"lab":
			return "Store samples in the analysers" if _has_unstored_sample() else "Laboratory"
		"workbench":
			if _delivered_unreclaimed() > 0:
				return "Reclaim parts from %d recovered crate%s" % [_delivered_unreclaimed(), "" if _delivered_unreclaimed() == 1 else "s"]
			if f(WATER_TALK) and int(Works.w()["salvage_left"]) > 0:
				return "Salvage spare fittings (%d left)" % int(Works.w()["salvage_left"])
			return "Work area"
		"rockfall":
			if f(WATER_TALK) and not f(ROCK_MARK):
				return "Plant a clearing marker"
			return "Ravine rockfall"
		"cave_gap":
			return "Squeeze into the cavity"
		"cave_exit":
			return "Climb out to the valley"
		"cave_down_1", "cave_down_2", "cave_down_3":
			return "Grip and descend the ledge"
		"cave_lip_up":
			return "Climb the lip"
		"drill_head":
			return "Pick up the drill head"
		"deep_crystals":
			return "Crystal cluster" if GameState.has_flag(CRYSTAL) else "Take a crystal shard"
		"ice_stream":
			return "Underground river" if GameState.has_flag(STREAM) else "Sample the river"
		"ice_sample":
			return "Collect the drips" if not f(ICE) else "Dripping seep"
		"heavy_robot":
			return "Refit the drill head" if carrying_head() else "Heavy unit %s" % Mission.HEAVY_SERIAL
		"basin_marker":
			return "Plant an excavation marker" if not f(BASIN_MARK) else "Basin marker"
		"pump_switch":
			if Works.pump_fault() == "power":
				return "Reset the pump switch"
			return "Stop the pump" if Works.pump_on() else "Start the pump"
		"strainer":
			if Works.pump_fault() == "clog":
				return "Clear the intake strainer"
			return "Clean the intake strainer (%d%% silted)" % int(Works.silt() * 100.0) if Works.silt() >= 0.05 else "Intake strainer"
		"lake_gauge":
			return "Read the lake gauge"
	return "Interact"


func availability(id: String) -> String:
	if id.begins_with("crate_"):
		var c := id.substr(6)
		if Works.towing() != "":
			return "Already towing %s. Deliver it to the ship's ramp first." % WorldLayout.CRATES[Works.towing()]["label"]
		if Works.crate_state(c) != "field":
			return "Already recovered."
		if carrying_head():
			return "My manipulator is holding the drill head."
		return ""
	if id == "bore_spot":
		if not f(AWAKE):
			return "Wake the heavy unit first: it does the drilling."
		if bores_planted() >= BORES:
			return "All three bore sites are marked."
		return site_problem(spot)
	if id.begins_with("bore_"):
		if int(id.substr(5)) - 1 >= bores_planted():
			return "No bore here."
		return ""
	match id:
		"cave_gap":
			if not f(DRILL_LOST):
				return "Too narrow and nothing to go in for. Just a cold draught."
			if Works.towing() != "":
				return "I cannot squeeze through with a crate in tow. Deliver it first."
			if GameState.in_reserve():
				return "Charge too low for the cold cavity. Recharge at the ship cradle first."
		"cave_down_1", "cave_down_2", "cave_down_3", "cave_lip_up":
			if GameState.in_reserve():
				return "Charge too low to climb safely."
		"basin_marker":
			if not f(WATER_TALK):
				return "Nothing ordered here yet."
		"pump_switch":
			if not Works.pipeline_complete():
				return "No pump installed yet."
		"lake_gauge":
			if not f(INSTALLED):
				return "The gauge is not installed yet."
	return ""


func act(id: String, args: Dictionary = {}) -> Dictionary:
	var why := availability(id)
	if why != "":
		return {"ok": false, "reason": why}
	if id.begins_with("crate_"):
		return _tow(id.substr(6))
	if id == "bore_spot":
		return _plant_bore(spot)
	if id.begins_with("bore_"):
		return _bore(int(id.substr(5)) - 1)
	match id:
		"terminal":
			var d := _pending_dialogue()
			if d != "":
				Mission.dialogue_requested.emit(d, _lines(d))
				return {"ok": true, "ui": "dialogue"}
			return {"ok": true, "ui": "terminal"}
		"cargo_bay":
			return _wake()
		"lab":
			return _lab()
		"workbench":
			return _workbench()
		"rockfall":
			return _rockfall()
		"cave_gap":
			return {"ok": true, "goto": ["cave", "entry"], "anim": "curious"}
		"cave_exit":
			return {"ok": true, "goto": ["exterior", "cave_gap"]}
		"cave_down_1", "cave_down_2", "cave_down_3", "cave_lip_up":
			GameState.drain(1.5 * GameState.env_drain)
			return {"ok": true, "anim": "climb", "climb_id": id}
		"drill_head":
			if _raise(HEAD):
				GameState.add_journal("note_drill_head", "note", "Under the hole",
					"The drill head fell nine metres and landed in a cavern full of cold air and glitter. It is heavier than me. My manipulator says it can manage. My manipulator is an optimist.")
				say("E-1", "Got it. The beacon is in my arms now. It is still beeping. So am I.", "explorer")
				Mission.autosave_requested.emit("drill_head")
			return {"ok": true, "anim": "tool", "info": "Drill head recovered: tungsten crown, three teeth chipped, beacon still pinging. Carried in the manipulator."}
		"deep_crystals":
			if _raise(CRYSTAL):
				GameState.add_journal("note_crystals", "note", "Crystals",
					"Below the cavern there is a second hall, colder, and in it crystals that glow by themselves. Something in the rock keeps them faintly lit. I broke off a shard the size of a finger. Behind the big cluster runs a dark seam that makes my compass twitch.")
				say("VESTA", "Shard logged: calcite-like lattice, trace luminescent inclusions. Note: strong magnetic reading from the seam behind the cluster. Flagged for later.")
				Mission.autosave_requested.emit("crystals")
				return {"ok": true, "anim": "sample", "sample": "crystal", "info": "Crystal shard taken. Faint teal glow. The dark seam behind the cluster reads strongly magnetic."}
			return {"ok": true, "info": "The crystals glow teal. The dark seam behind them still makes the compass twitch."}
		"ice_stream":
			if _raise(STREAM):
				GameState.add_journal("note_ice_stream", "note", "A stream under the valley",
					"There is a river down here. A real one, running. It falls out of a crack in the back wall and slides away into a hole at the far end. Up top the sun boils every puddle dry in an afternoon; down here the water just keeps going. The drips in the cavern above are this, on its way down.")
				say("VESTA", "Flow measured: slow but continuous. The seep above drains into this, and this feeds the cavity the pump draws from.")
				Mission.autosave_requested.emit("ice_stream")
				return {"ok": true, "anim": "sample", "sample": "river", "info": "River water sampled: clean, cold, almost no salt. It drains toward the cavity the pump draws from."}
			return {"ok": true, "info": "Clear, cold running water, falling from the back wall and draining toward a sink at the far end."}
		"ice_sample":
			if _raise(ICE):
				GameState.add_journal("note_ice", "note", "Drops",
					"Under an overhang at the back, out of the sun, water drips from the rock. One drop, then a long wait, then another. I held a vial under the tip and counted forty-one drops before it was full. The analyser says: water, salts, dust, and 'organics: inconclusive'. I do not know what that means yet. I would like to.")
				say("VESTA", "Water sample logged. Composition: liquid water, chloride salts, fine dust. Organic signature: inconclusive. It must come from somewhere below. Store it in the lab.")
				Mission.autosave_requested.emit("ice")
				return {"ok": true, "anim": "sample", "sample": "drip", "info": "First local water sample: a vial of seep water. Salts, fine dust. Organics: inconclusive."}
			return {"ok": true, "info": "A drop every few seconds into the stone pool. Too slow to fill a basin. The water must be going somewhere further down."}
		"heavy_robot":
			return _heavy()
		"basin_marker":
			return _basin_marker()
		"pump_switch":
			return _pump_switch()
		"strainer":
			if Works.clear_clog():
				say("E-1", "Silt. A lot of silt. Strainer clear. The pump can start again.", "explorer")
				Mission.autosave_requested.emit("strainer")
				return {"ok": true, "anim": "tool", "info": "Strainer cleared. Restart the pump at its switch" + (" (automatic mode restarts it by itself)." if bool(Works.w()["water"].get("auto", false)) else ".")}
			if Works.clean_strainer():
				return {"ok": true, "anim": "tool", "info": "Strainer cleaned before it blocked. The mesh is clear again."}
			return {"ok": true, "info": "Intake strainer: clean. Water passes the mesh freely. Every cubic metre pumped leaves a little silt on it."}
		"lake_gauge":
			return _gauge()
	return {"ok": false, "reason": "Nothing to do here."}


# ---------------------------------------------------------------- dialogue

func _pending_dialogue() -> String:
	if not f(SITE_TALK):
		return "ch2_site"
	if f(CORE_STORED) and f(ICE_STORED) and not f(WATER_TALK):
		return "ch2_water"
	if f(INSPECTED) and not f(CH2):
		return "ch2_verify"
	return ""


func _lines(id: String) -> Array:
	match id:
		"ch2_site":
			return SITE_LINES
		"ch2_water":
			return WATER_LINES
		"ch2_verify":
			return VERIFY_LINES
	return []


func handles_dialogue(id: String) -> bool:
	return id in ["ch2_site", "ch2_water", "ch2_verify"]


func complete_dialogue(id: String) -> void:
	var lines := _lines(id)
	var transcript := ""
	for l in lines:
		transcript += "%s: %s\n" % [Mission.NAMES.get(l["speaker"], l["speaker"]), l["text"]]
	match id:
		"ch2_site":
			if not _raise(SITE_TALK):
				return
			GameState.data["chapter"] = 2
			GameState.add_journal("radio_ch2_site", "radio", "Meridian: the test site", transcript.strip_edges())
			Mission.toast.emit("Wake codes received. Wake the heavy unit in the cargo bay.", "info")
		"ch2_water":
			if not _raise(WATER_TALK):
				return
			GameState.add_journal("radio_ch2_water", "radio", "Meridian: bring water home", transcript.strip_edges())
			Mission.toast.emit("Construction view unlocked: press [B]. Mark the basin and the rockfall in the field.", "info")
		"ch2_verify":
			if not _raise(CH2):
				return
			GameState.add_journal("radio_ch2_verify", "radio", "Meridian: lake verified", transcript.strip_edges())
			GameState.add_journal("expedition_note_2", "note", "Expedition note 2 — The first lake",
				"Water: yes. Four hundred cubic metres in the basin, from the river under the ravine.\nGround: the basin holds it.\nLife: none observed. The seep water said 'inconclusive'. I keep thinking about that word.\nCompanions: one heavy unit, awake, very good at digging. I still have not named it.\nNext: a rover is coming.")
			Mission.chapter_completed.emit(2)
	Mission.autosave_requested.emit(id)


# ------------------------------------------------------------------ actions

func _wake() -> Dictionary:
	if not f(SITE_TALK):
		return {"ok": true, "info": "Heavy industrial unit, serial %s. Dormant. It needs the Meridian's wake codes." % Mission.HEAVY_SERIAL}
	if not _raise(AWAKE):
		return {"ok": true, "info": "The bay is empty. %s parks outside, west of the ship." % Mission.HEAVY_SERIAL}
	Works.wake_robot()
	say("VESTA", "Wake codes accepted. Heavy unit %s: fuel cells unsealed, self-test nominal. It will park west of the ship and take work orders." % Mission.HEAVY_SERIAL)
	say("E-1", "It woke up. It is looking at me. I think it is looking at me. Hello.", "explorer")
	GameState.add_journal("note_heavy_awake", "note", "Awake, both of us",
		"The big one woke up the way a building would, if a building could. Lights, then a hum, then a very deep clunk. It rolled out through the bay doors and parked outside. It waits for orders. I give the orders now. That is new.")
	return {"ok": true, "anim": "happy", "info": "Heavy unit %s awake. It drives out through the bay doors and parks west of the ship." % Mission.HEAVY_SERIAL}


func _plant_bore(p: Vector2) -> Dictionary:
	var why := site_problem(p)
	if why != "":
		return {"ok": false, "reason": why}
	var idx := bores_planted()
	var moist := WorldLayout.moisture_index(p)
	var echo := WorldLayout.echo_index(p)
	var j := Works.queue("drill_test", p + Vector2(0.0, HeavyRobot.DRILL_REACH), {}, {"face": 0.0, "bore": idx})
	bores().append({"x": p.x, "z": p.y, "job": int(j["id"]), "done": false, "core": false, "moist": moist, "echo": echo})
	Works.changed.emit()
	GameState.drain(0.5)
	say("VESTA", "Work order queued: test bore at site %d. %s will drill it in turn." % [idx + 1, Mission.HEAVY_SERIAL])
	if bores_planted() == BORES:
		say("ODUYA", "Three sites. Good spread. Now we wait for the drill.", "earth")
	Mission.autosave_requested.emit("bore_%d" % (idx + 1))
	return {"ok": true, "anim": "tool", "info": "Bore site %d staked. Surface moisture index %d." % [idx + 1, moist]}


func _bore(i: int) -> Dictionary:
	var b: Dictionary = bores()[i]
	if not bore_done(i):
		var j := Works.job_by_id(int(b["job"]))
		return {"ok": true, "info": "Bore site %d (moisture %d): %s." % [i + 1, int(b["moist"]), Works.job_status(j) if not j.is_empty() else "waiting"]}
	var text := core_text(i)
	if not bool(b.get("core", false)):
		b["core"] = true
		Works.changed.emit()
		GameState.add_journal("note_core_%d" % (i + 1), "reading", "Core %d: dry" % (i + 1), text)
		if cores_taken() == BORES and _raise(CORE):
			say("E-1", "Three cores, all dry. Stowed. They are heavier than they look. Like most dry things.", "explorer")
		Mission.autosave_requested.emit("core_%d" % (i + 1))
		return {"ok": true, "anim": "tool", "info": "Core %d collected. %s" % [i + 1, text]}
	return {"ok": true, "info": "Bore %d, dry. %s Cold air seeps from the hole." % [i + 1, "Echo %s (%d)." % [WorldLayout.echo_word(int(b["echo"])), int(b["echo"])]]}


func core_text(i: int) -> String:
	var b: Dictionary = bores()[i]
	var e := int(b["echo"])
	return "9.2 m: silt, grit, fractured basalt. Dry. Moisture index %d. Acoustic echo %s (%d) at 6–9 m%s." % [
		int(b["moist"]), WorldLayout.echo_word(e), e, ", far too strong for solid rock" if e >= 70 else ""]


func _heavy() -> Dictionary:
	if carrying_head():
		_raise(REFIT)
		Works.robot()["drill"] = true
		Works.changed.emit()
		say("VESTA", "Drill head refitted on %s. Drill: operational." % Mission.HEAVY_SERIAL)
		Mission.autosave_requested.emit("refit")
		return {"ok": true, "anim": "tool", "info": "Drill head clamped back onto the arm. %s runs a test spin. It sounds pleased, for a drill." % Mission.HEAVY_SERIAL}
	var r := Works.robot()
	var j := Works.robot_job()
	var st := ("%s: %s" % [Works.job_label(j), Works.job_status(j)]) if not j.is_empty() else str(r["state"]).capitalize()
	return {"ok": true, "info": "Heavy unit %s. %s. Energy %d%%. Drill %s." % [Mission.HEAVY_SERIAL, st, int(r["energy"]),
		"fitted" if bool(r["drill"]) else "MISSING its head"]}


func _has_unstored_sample() -> bool:
	return (f(CORE) and not f(CORE_STORED)) or (f(ICE) and not f(ICE_STORED))


func _lab() -> Dictionary:
	if not _has_unstored_sample():
		var n := int(f(CORE_STORED)) + int(f(ICE_STORED))
		return {"ok": true, "info": "Laboratory. Samples stored: %d. %s" % [n,
			"Seep water: chloride salts, dust. Organics: inconclusive — flagged for later study." if f(ICE_STORED) else "Analysers waiting."]}
	var got := []
	if f(CORE) and _raise(CORE_STORED):
		got.append("three dry cores")
	if f(ICE) and _raise(ICE_STORED):
		got.append("water vial")
	if f(CORE_STORED) and f(ICE_STORED):
		say("VESTA", "Samples stored and analysed. The Meridian channel is ready when you are.")
	Mission.autosave_requested.emit("samples")
	return {"ok": true, "anim": "tool", "info": "Stored: %s. Analysers running." % ", ".join(got)}


func _delivered_unreclaimed() -> int:
	var n := 0
	for k in WorldLayout.CRATES:
		if Works.crate_state(k) == "delivered":
			n += 1
	return n


func _workbench() -> Dictionary:
	if _delivered_unreclaimed() > 0:
		var got := Works.reclaim()
		GameState.advance_clock(5.0)
		var parts := []
		for k in got:
			parts.append("%s ×%d" % [Works.item_name(k), int(got[k])])
		Mission.autosave_requested.emit("reclaim")
		return {"ok": true, "anim": "tool", "info": "Reclaimed into ship storage: %s." % ", ".join(parts)}
	if f(WATER_TALK) and int(Works.w()["salvage_left"]) > 0:
		Works.salvage()
		GameState.advance_clock(10.0)
		Mission.autosave_requested.emit("salvage")
		return {"ok": true, "anim": "tool", "info": "Stripped spare fittings from the ship: structural alloy ×2, pipe polymer ×2. %d salvage runs left." % int(Works.w()["salvage_left"])}
	var lines := []
	for k in ["alloy", "polymer", "circuit", "pump_impeller", "pipe_segment", "pump_unit"]:
		lines.append("%s %d (%d free)" % [Works.item_name(k), Works.inv(k), Works.available(k)])
	return {"ok": true, "info": "Work area. Storage: " + "; ".join(lines) + "."}


func _tow(c: String) -> Dictionary:
	Works.start_tow(c)
	say("E-1", "Hitched. Nothing to load it on, so I drag it. It is heavier than me and it knows it.", "explorer")
	Mission.autosave_requested.emit("tow")
	return {"ok": true, "anim": "tool", "info": "%s in tow. Dragging it is slow, slower uphill, and drains charge. Pick flat ground and drive it up the ship's ramp to unload it." % WorldLayout.CRATES[c]["label"]}


func on_delivered(c: String) -> void:
	Mission.toast.emit("%s unloaded in the cargo bay (%d of 6 home). Reclaim its parts at the work area." % [WorldLayout.CRATES[c]["label"], Works.crates_home()], "good")
	if c == "C4":
		say("VESTA", "Crate C-4 contains the pump impeller. Essential part recovered.")
	Mission.autosave_requested.emit("delivered")


func _rockfall() -> Dictionary:
	if not f(WATER_TALK):
		if f(DRILL_LOST):
			return {"ok": true, "info": "Loose rockfall blocks the ravine. A cold draught leaks from a gap at its side: the cavity is behind it.", "anim": "curious"}
		return {"ok": true, "info": "Loose rockfall blocks the dry ravine. Too unstable to drive over. Something much heavier than me could clear it.", "anim": "curious"}
	if _raise(ROCK_MARK):
		Works.queue("clear_rockfall", WorldLayout.rockfall_center() - WorldLayout.ravine_dir() * 5.0)
		say("VESTA", "Work order queued: clear the ravine rockfall and prepare the intake site.")
		Mission.autosave_requested.emit("rock_mark")
		return {"ok": true, "anim": "tool", "info": "Clearing marker planted. The heavy unit will break up the rockfall and level the intake site."}
	var j := Works.find_job("clear_rockfall", true)
	return {"ok": true, "info": "Rockfall clearing: %s." % Works.job_status(j)}


func _basin_marker() -> Dictionary:
	if _raise(BASIN_MARK):
		Works.queue("excavate_basin", WorldLayout.basin_site() + Vector2(-6, -2))
		say("VESTA", "Work order queued: excavate and line the basin.")
		Mission.autosave_requested.emit("basin_mark")
		return {"ok": true, "anim": "tool", "info": "Excavation marker planted. The heavy unit will deepen and line the basin."}
	var j := Works.find_job("excavate_basin", true)
	return {"ok": true, "info": "Basin excavation: %s." % Works.job_status(j)}


func _pump_switch() -> Dictionary:
	if Works.pump_on():
		Works.set_pump(false)
		return {"ok": true, "anim": "tool", "info": "Pump stopped."}
	var why := Works.set_pump(true)
	if why != "":
		return {"ok": false, "reason": why}
	if _raise(PUMP_STARTED):
		say("VESTA", "Pump running. Flow established. Water is moving toward the basin.")
		say("E-1", "Listen. That gurgle is the best noise I have ever heard.", "explorer")
		GameState.add_journal("note_pump", "note", "Gurgle",
			"I pressed the switch. The pump coughed, then hummed, then the pipe started making a gurgling noise all the way to the basin. I followed the noise. At the end of it there was water.")
	Mission.autosave_requested.emit("pump")
	return {"ok": true, "anim": "happy", "info": "Pump running."}


func _gauge() -> Dictionary:
	var ws := Works.water_status()
	var text := "\n".join(ws["lines"])
	if f(LAKE_FULL) and _raise(INSPECTED):
		GameState.add_journal("reading_lake", "reading", "Lake readings", text)
		say("E-1", "Source steady, lake holding, a little loss to the sky. The Meridian will want to see this.", "explorer")
		Mission.autosave_requested.emit("inspected")
	return {"ok": true, "info": text}


# --------------------------------------------------------------- job hooks

func job_block_reason(_j: Dictionary) -> String:
	return ""


func on_job_started(j: Dictionary) -> void:
	match str(j["kind"]):
		"drill_test":
			say("VESTA", "%s at bore site %d. Outriggers down, raising the mast." % [Mission.HEAVY_SERIAL, int(j.get("bore", 0)) + 1])
		"excavate_basin":
			say("VESTA", "Excavation started at the basin.")
		"clear_rockfall":
			say("VESTA", "Rock breaking started at the ravine mouth.")
		"clear_boulders":
			say("VESTA", "%s in the dune saddle: breaking the boulders that choke it." % Mission.HEAVY_SERIAL)
		"install_pipe":
			say("VESTA", "Pipeline installation started at the intake.")


func on_job_done(j: Dictionary) -> void:
	match str(j["kind"]):
		"drill_test":
			var i := int(j.get("bore", 0))
			if i < bores_planted() and not bore_done(i):
				bores()[i]["done"] = true
				var b: Dictionary = bores()[i]
				say("VESTA", "Bore %d complete. Depth 9.2 metres. Dry. Echo %s (%d). The core is in the tray at the hole." % [
					i + 1, WorldLayout.echo_word(int(b["echo"])), int(b["echo"])])
			if bores_done() == BORES and _raise(BORE_DONE):
				var sb := strongest_bore()
				say("ODUYA", "Three holes, three dry cores. ...But bore %d. That echo is far too strong for solid rock. Collect the cores, then scan there." % (sb + 1), "earth")
				GameState.add_journal("note_dry", "note", "The dry bores",
					"Three holes. The big one drilled each one for a long time and made a lot of dust. Nine metres down: nothing, nothing, nothing. Dry. Tomas went quiet on the radio. Then he said 'scan it'. So I will scan it.")
				Mission.autosave_requested.emit("bore")
		"probe":
			if _raise(DRILL_LOST):
				Works.robot()["drill"] = false
				Mission.effect.emit("drill_drop")
				say("VESTA", "Fault: drill head sheared at four metres. It fell into a void below the site. The beacon in the head is still transmitting, intermittently.")
				say("VESTA", "Cold air at the ravine mouth: the cavity seems to open beside the rockfall.")
				say("E-1", "A hole under the hole, and our drill fell into it. I am small. I fit in holes.", "explorer")
				GameState.add_journal("note_drop", "note", "Clunk",
					"The big one moved over the hollow to try again. The ground went 'clunk' and the drill head went 'down'. It is still beeping somewhere underneath us. I am going to get it.")
				Mission.autosave_requested.emit("drill_lost")
		"excavate_basin":
			if _raise(BASIN_DUG):
				say("VESTA", "Basin excavated and lined. Holding capacity: %d cubic metres." % int(Works.LAKE_CAPACITY))
		"clear_rockfall":
			if _raise(ROCK_CLEAR):
				say("VESTA", "Rockfall cleared. Intake site levelled at the ravine mouth.")
		"clear_boulders":
			say("VESTA", "Dune saddle cleared. The pipe can pass through it now.")
		"fab_pipe":
			Mission.toast.emit("Fabricator: %d pipe segments printed." % int(j.get("segments", 0)), "good")
		"fab_pump":
			Mission.toast.emit("Fabricator: pump unit assembled.", "good")
		"install_pipe":
			if _raise(INSTALLED):
				say("VESTA", "Pipeline connected from the intake to the basin. Pump installed. The pump switch is at the intake.")
	Mission.autosave_requested.emit("job_" + str(j["kind"]))


func _on_fault(text: String) -> void:
	Mission.toast.emit(text, "warn")
	Audio.play("alarm", -8.0)


func _check_lake() -> void:
	if not GameState.active or f(LAKE_FULL):
		return
	if Works.lake() >= Works.LAKE_TARGET:
		if _raise(LAKE_FULL):
			say("VESTA", "Lake volume %d cubic metres. Target reached." % int(Works.lake()))
			say("E-1", "It is a lake. It is wet and it is ours. Hello, lake.", "explorer")
			Mission.autosave_requested.emit("lake")


## Q-scan hook: scanning near the dry bore reveals the hollow and starts the probe job.
func on_scan(origin: Vector3, scene: String) -> String:
	if scene != "exterior" or not f(BORE_DONE) or f(HOLLOW):
		return ""
	var b := bore_pos()
	if Vector2(origin.x, origin.z).distance_to(b) > 12.0:
		for i in bores_planted():
			if Vector2(origin.x, origin.z).distance_to(bore_xy(i)) < 8.0:
				return "Bore %d: echo %s. The strongest return is at bore %d." % [i + 1, WorldLayout.echo_word(int(bores()[i]["echo"])), strongest_bore() + 1]
		return ""
	_raise(HOLLOW)
	GameState.add_journal("reading_hollow", "reading", "A hollow",
		"Ground-penetrating scan at the bore: a void 6 to 11 metres down, running north-west toward the ravine. Cold air in it. The bore missed it by a hand's width.")
	say("VESTA", "Scan result: a hollow under the bore site, 6 to 11 metres down. %s will probe for a position above it." % Mission.HEAVY_SERIAL)
	# Probe straight above the hollow, on its line; at least 3 m from the dry bore.
	var hole := WorldLayout.hollow_point(b)
	if hole.distance_to(b) < 3.0:
		hole = b + (WorldLayout.cave_gap() - b).normalized() * 3.0
	Works.w()["bore"] = [hole.x, hole.y]
	Works.queue("probe", hole + Vector2(0, HeavyRobot.DRILL_REACH), {}, {"fixed": true, "face": 0.0})
	Mission.autosave_requested.emit("hollow")
	return "Hollow detected below the bore: 6–11 m down, running toward the ravine."


## Charge needed to drive back to the ship cradle from a point in the cavity
## (rough, with a safety margin), shown in the HUD while it is cold.
func return_estimate(p: Vector3) -> float:
	var cave_m := 0.0
	var climbs := 0.0
	if p.y < -0.5:
		cave_m = Vector2(p.x, p.z).distance_to(Vector2(CaveWorld.RAMP_LOW.x, CaveWorld.RAMP_LOW.z)) * (1.0 if p.y < CaveWorld.FLOOR_Y + 0.5 else 1.6)
		cave_m += CaveWorld.RAMP_LOW.distance_to(CaveWorld.RAMP_HIGH) + 6.0 + 8.0
		climbs = 1.0
	else:
		cave_m = p.distance_to(CaveWorld.EXIT)
	var outside := WorldLayout.cave_gap().distance_to(Vector2(Terrain.RAMP_FOOT.x, Terrain.RAMP_FOOT.z))
	var per_m_cave := 0.1 * CaveWorld.COLD_DRAIN / Explorer.SPEED_INDOOR
	var per_m_out := 0.1 / Explorer.SPEED
	var est := cave_m * per_m_cave + climbs * 1.5 * CaveWorld.COLD_DRAIN + outside * per_m_out
	return est * GameState.drain_multiplier() * 1.3 + 2.0


func scan_env(scene: String) -> String:
	if scene == "cave":
		return "Cavity: sheltered, -21 °C, still air. Cold drains charge %.1f× faster. Drill beacon: intermittent." % GameState.env_drain
	return ""


## Development shortcut: the end state of Chapter 2 (lake full, the Meridian verified).
func dev_complete() -> void:
	for fl in [SITE_TALK, AWAKE, BORE_DONE, CORE, HOLLOW, DRILL_LOST, CAVE_IN, HEAD, ICE, REFIT, CORE_STORED, ICE_STORED,
			WATER_TALK, BASIN_MARK, ROCK_MARK, BASIN_DUG, ROCK_CLEAR, INSTALLED, PUMP_STARTED, LAKE_FULL, INSPECTED, CH2]:
		GameState.set_flag(fl)
	GameState.data["chapter"] = 2
	var wd := Works.w()
	wd["robot"]["awake"] = true
	wd["robot"]["state"] = "idle"
	wd["basin_progress"] = 1.0
	wd["rockfall_progress"] = 1.0
	wd["water"]["pump"] = true
	wd["water"]["on"] = true
	wd["water"]["fault"] = ""
	wd["water"]["lake"] = LAKE_FULL_DEV
	wd["water"]["clogged_once"] = true
	# A real route on the ground, so the pipe is drawn (and solid) after a dev jump.
	var b := WorldLayout.basin_site()
	var draft := [[-34.0, 16.5], [-14.0, 18.5], [4.0, 20.5], [b.x - 8.0, b.y - 1.0]]
	wd["route"]["draft"] = draft
	wd["route"]["confirmed"] = true
	wd["route"]["segments"] = draft.size()
	wd["route"]["laid"] = draft.size()
	wd["route"]["length"] = float(Works.check_route(draft)["length"])
	Works.add_items({"polymer": 4, "alloy": 6, "circuit": 2})
	Works.changed.emit()


const LAKE_FULL_DEV := 430.0


# ---------------------------------------------------------------------- map

func map_markers() -> Array:
	var m := []
	if not f(SITE_TALK):
		return m
	if f(AWAKE) and bores_planted() < BORES:
		var c := WorldLayout.PROSPECT_CENTER
		m.append({"pos": Vector3(c.x, 0, c.y), "label": "Prospect zone", "kind": "zone", "exact": true, "radius": WorldLayout.PROSPECT_RADIUS})
	for i in bores_planted():
		var bp := bore_xy(i)
		m.append({"pos": Vector3(bp.x, 0, bp.y), "label": "Bore %d%s" % [i + 1, " · dry" if bore_done(i) else ""], "kind": "clue", "exact": true})
	if f(AWAKE):
		var rp := Works.robot_pos()
		m.append({"pos": Vector3(rp.x, 0, rp.y), "label": Mission.HEAVY_SERIAL, "kind": "robot", "exact": true})
	for k in WorldLayout.CRATES:
		var st := Works.crate_state(k)
		if st == "field":
			var cp: Vector2 = WorldLayout.CRATES[k]["pos"]
			var off := Vector2(sin(cp.x * 0.7) * 5.0, cos(cp.y * 0.7) * 5.0)
			m.append({"pos": Vector3(cp.x + off.x, 0, cp.y + off.y), "label": "Crate %s" % k.insert(1, "-"),
				"kind": "area", "exact": false, "radius": 9.0})
	if f(DRILL_LOST):
		var g := WorldLayout.cave_gap()
		m.append({"pos": Vector3(g.x, 0, g.y), "label": "Cavity gap", "kind": "target", "exact": true})
	if f(WATER_TALK):
		var i := WorldLayout.intake()
		m.append({"pos": Vector3(i.x, 0, i.y), "label": "Intake site", "kind": "target", "exact": true})
	return m
