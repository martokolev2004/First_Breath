extends Node
## Mission service for Chapter 2 "The Dry Bore". Mission delegates to this once
## Chapter 1 is complete. Like Chapter 1, every step depends on real state: flags,
## jobs in the Works queue and water actually reaching the basin.

const SITE_TALK := "ch2_site_brief"
const AWAKE := "ch2_heavy_awake"
const SURVEYS := ["survey_1", "survey_2", "survey_3"]
const BORE_DONE := "ch2_bore_dry"
const CORE := "ch2_core_sample"
const HOLLOW := "ch2_hollow_found"
const DRILL_LOST := "ch2_drill_lost"
const CAVE_IN := "ch2_cave_entered"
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
	{"speaker": "VESTA", "kind": "computer", "text": "Earth channel open. Mission desk three."},
	{"speaker": "ODUYA", "kind": "earth", "text": "E-1, Tomas. We re-ran the orbital pass. The strongest return under your valley sits west of the ship, south of the ravine mouth. I'm sending you the sector now."},
	{"speaker": "ODUYA", "kind": "earth", "text": "Before we commit the drill, read the surface in three places. Plant a field marker at each one. Then you pick where we bore."},
	{"speaker": "VOSS", "kind": "earth", "text": "And your colleague in the bay finally gets to work. Wake codes for KT-0417-B are on their way. Wake it at the bay; it drives itself out."},
	{"speaker": "VOSS", "kind": "earth", "text": "One more thing. The crash threw our cargo crates all over the valley. While the big one works, tow home what you can. Some of it we'll need."},
	{"speaker": "E-1", "kind": "explorer", "text": "[happy whirr] Three readings. Three markers. One very large friend. Understood."},
]

var WATER_LINES := [
	{"speaker": "VESTA", "kind": "computer", "text": "Earth channel open. Uploading the ice and core analyses."},
	{"speaker": "ODUYA", "kind": "earth", "text": "That ice sample is the best thing I've seen all month. Sheltered sub-surface ice, and a lot of it, if the cavity runs where I think. Organics... inconclusive. I'll want a proper look later."},
	{"speaker": "VOSS", "kind": "earth", "text": "So we bring the water to the basin. Mark the basin for excavation, and the rockfall at the ravine mouth for clearing. The intake goes where that rockfall is now."},
	{"speaker": "VOSS", "kind": "earth", "text": "Then plan the pipe in the construction view, [B]. The ship fabricator prints the pipe and the pump. The pump needs its impeller — that was packed in crate C-4."},
	{"speaker": "ODUYA", "kind": "earth", "text": "When the basin holds water, call us. If it holds, we send you a rover."},
	{"speaker": "E-1", "kind": "explorer", "text": "A lake. I have never made a lake. I will make a good one."},
]

var VERIFY_LINES := [
	{"speaker": "VESTA", "kind": "computer", "text": "Earth channel open. Transmitting lake telemetry: volume, source level, losses."},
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


func surveys_done() -> int:
	var n := 0
	for s in SURVEYS:
		if f(s):
			n += 1
	return n


func carrying_head() -> bool:
	return f(HEAD) and not f(REFIT)


func player_scene() -> String:
	return str((GameState.data.get("player", {}) as Dictionary).get("scene", ""))


static func ground(p: Vector2, lift := 0.0) -> Vector3:
	return Vector3(p.x, Terrain.height(p.x, p.y) + lift, p.y)


func bore_pos() -> Vector2:
	var b: Array = Works.w()["bore"]
	if b.size() == 2:
		return Vector2(float(b[0]), float(b[1]))
	return WorldLayout.SURVEY["survey_2"]


func robot_world_pos() -> Vector3:
	return ground(Works.robot_pos())


# --------------------------------------------------------------- objectives

func objective() -> Dictionary:
	if not f(SITE_TALK):
		return {"title": "Report to Earth", "scene": "interior", "target": ShipLayout.TERMINAL, "marker": true,
			"hint": "Earth has the results of a new orbital pass. Use the main terminal."}
	if not f(AWAKE):
		return {"title": "Wake the heavy unit", "scene": "interior", "target": ShipLayout.BAY_DOOR, "marker": true,
			"hint": "The wake codes arrived. The heavy unit waits in the cargo bay."}
	if surveys_done() < 3:
		var nxt := ""
		for s in SURVEYS:
			if not f(s):
				nxt = s
				break
		return {"title": "Survey the test site (%d of 3)" % surveys_done(), "scene": "exterior",
			"target": ground(WorldLayout.SURVEY[nxt]), "marker": true,
			"hint": "Earth's sector is west of the ship, south of the ravine mouth. Read each surface with [E] to plant a field marker. Cargo crates can be towed home at any time."}
	var drill := Works.find_job("drill_test")
	if not f(BORE_DONE):
		if drill.is_empty():
			return {"title": "Order a test bore", "scene": "exterior", "target": ground(WorldLayout.SURVEY["survey_2"]), "marker": true,
				"hint": "Pick a field marker and press [E] to queue the heavy unit. Earth favours the strongest reading (63)."}
		return {"title": "Test bore in progress", "scene": "exterior", "target": ground(bore_pos()), "marker": true,
			"hint": "%s: %s. Meanwhile, tow cargo crates home (%d of 6). At the ship terminal you can rest until the job ends." % [
				Mission.HEAVY_SERIAL, Works.job_status(drill), Works.crates_home()]}
	if not f(CORE):
		return {"title": "Collect the core sample", "scene": "exterior", "target": ground(bore_pos()), "marker": true,
			"hint": "The bore came up dry. Earth wants the core anyway: it is in the sample tray at the rig."}
	if not f(HOLLOW):
		return {"title": "Scan the bore site", "scene": "exterior", "target": ground(bore_pos()), "marker": true,
			"hint": "Stand near the dry bore and press [Q]. The echo under this site was too strong for dry rock."}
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
			return {"title": "Sample the sheltered ice", "scene": "cave", "target": CaveWorld.ICE, "marker": true,
				"hint": "Under the overhang at the back of the cavern. Use the manipulator with [E]."}
		return {"title": "Sample the ice in the cavity", "scene": "exterior", "target": ground(WorldLayout.cave_gap()), "marker": true,
			"hint": "There was ice under the overhang at the back of the cavern."}
	if not f(REFIT):
		if player_scene() == "cave":
			return {"title": "Climb back to the surface", "scene": "cave", "target": CaveWorld.EXIT, "marker": true,
				"hint": "The ledges only go down. The ramp along the north wall climbs back up to a short lip by the entrance."}
		return {"title": "Return the drill head to the heavy unit", "scene": "exterior", "target": robot_world_pos(), "marker": true,
			"hint": "Bring the drill head to %s so it can refit." % Mission.HEAVY_SERIAL}
	if not (f(CORE_STORED) and f(ICE_STORED)):
		return {"title": "Store the samples in the lab", "scene": "interior", "target": ShipLayout.LAB, "marker": true,
			"hint": "The core and the ice sample go into the lab bench analysers."}
	if not f(WATER_TALK):
		return {"title": "Report to Earth", "scene": "interior", "target": ShipLayout.TERMINAL, "marker": true,
			"hint": "Send the ice analysis to Earth from the main terminal."}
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
		return {"title": "Plan the supply route", "scene": "", "hint": "Press [B] for the construction view. Place anchors from the intake to the basin, check the cost, then confirm. " + parallel}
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
		return {"title": "Report the lake to Earth", "scene": "interior", "target": ShipLayout.TERMINAL, "marker": true,
			"hint": "Earth verifies the lake from the main terminal."}
	return {"title": "Chapter 2 complete", "scene": "", "hint": "A rover is on its way. Chapter 3 is not built yet; explore Ship Valley freely."}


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
	return basin + away.normalized() * 11.0 + away.normalized().orthogonal() * 2.5


# ------------------------------------------------------------------ prompts

const IDS := ["terminal", "cargo_bay", "lab", "workbench", "rockfall", "survey_1", "survey_2", "survey_3",
	"bore_rig", "cave_gap", "cave_exit", "cave_down_1", "cave_down_2", "cave_down_3", "cave_lip_up",
	"drill_head", "ice_sample", "heavy_robot", "basin_marker", "pump_switch", "strainer", "lake_gauge",
	"crate_C1", "crate_C2", "crate_C3", "crate_C4", "crate_C5", "crate_C6"]


func handles(id: String) -> bool:
	return id in IDS


func prompt(id: String) -> String:
	if id.begins_with("crate_"):
		var c := id.substr(6)
		return "Tow %s" % WorldLayout.CRATES[c]["label"]
	if id.begins_with("survey_"):
		if not f(id):
			return "Read the surface and plant a field marker"
		if Works.find_job("drill_test", true).is_empty():
			return "Queue the test bore here (reading %d)" % int(WorldLayout.SURVEY_READING[id]["score"])
		return "Field marker (reading %d)" % int(WorldLayout.SURVEY_READING[id]["score"])
	match id:
		"terminal":
			if _pending_dialogue() != "":
				return "Open the Earth channel"
			return "Use the main terminal"
		"cargo_bay":
			return "Wake the heavy unit" if f(SITE_TALK) and not f(AWAKE) else "Cargo bay"
		"lab":
			return "Store samples in the analysers" if _has_unstored_sample() else "Laboratory bench"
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
		"bore_rig":
			return "Take the core sample" if f(BORE_DONE) and not f(CORE) else "Test bore"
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
		"ice_sample":
			return "Take an ice sample" if not f(ICE) else "Sheltered ice"
		"heavy_robot":
			return "Refit the drill head" if carrying_head() else "Heavy unit %s" % Mission.HEAVY_SERIAL
		"basin_marker":
			return "Plant an excavation marker" if not f(BASIN_MARK) else "Basin marker"
		"pump_switch":
			if Works.pump_fault() == "power":
				return "Reset the pump switch"
			return "Stop the pump" if Works.pump_on() else "Start the pump"
		"strainer":
			return "Clear the intake strainer" if Works.pump_fault() == "clog" else "Intake strainer"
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
	if id.begins_with("survey_"):
		if not f(AWAKE):
			return "Earth has not assigned a test site yet."
		if f(id) and f(SURVEYS[0]) and surveys_done() < 3 and Works.find_job("drill_test", true).is_empty():
			return "Read all three surfaces before choosing a bore site (%d of 3)." % surveys_done()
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
	if id.begins_with("survey_"):
		return _survey(id)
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
		"bore_rig":
			return _bore_rig()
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
		"ice_sample":
			if _raise(ICE):
				GameState.add_journal("note_ice", "note", "Ice",
					"Behind an overhang, out of the wind and the sun, there is ice. Real ice, cloudy and old. I took a core the size of my thumb. The analyser says: water, salts, dust, and 'organics: inconclusive'. I do not know what that means yet. I would like to.")
				say("VESTA", "Ice sample logged. Composition: water ice, chloride salts, fine dust. Organic signature: inconclusive. Store it in the lab.")
				Mission.autosave_requested.emit("ice")
				return {"ok": true, "anim": "tool", "info": "First local water sample: cloudy ice, salts, fine dust. Organics: inconclusive."}
			return {"ok": true, "info": "Old, cloudy ice, sheltered by the overhang. Enough to fill a basin many times over, if it can be brought up."}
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
				return {"ok": true, "anim": "tool", "info": "Strainer cleared. Restart the pump at its switch."}
			return {"ok": true, "info": "Intake strainer: clean. Water passes the mesh freely."}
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
			GameState.add_journal("radio_ch2_site", "radio", "Earth: the test site", transcript.strip_edges())
			Mission.toast.emit("Wake codes received. Wake the heavy unit in the cargo bay.", "info")
		"ch2_water":
			if not _raise(WATER_TALK):
				return
			GameState.add_journal("radio_ch2_water", "radio", "Earth: bring water home", transcript.strip_edges())
			Mission.toast.emit("Construction view unlocked: press [B]. Mark the basin and the rockfall in the field.", "info")
		"ch2_verify":
			if not _raise(CH2):
				return
			GameState.add_journal("radio_ch2_verify", "radio", "Earth: lake verified", transcript.strip_edges())
			GameState.add_journal("expedition_note_2", "note", "Expedition note 2 — The first lake",
				"Water: yes. Four hundred cubic metres in the basin, from ice under the ravine.\nGround: the basin holds it.\nLife: none observed. The ice said 'inconclusive'. I keep thinking about that word.\nCompanions: one heavy unit, awake, very good at digging. I still have not named it.\nNext: a rover is coming.")
			Mission.chapter_completed.emit(2)
	Mission.autosave_requested.emit(id)


# ------------------------------------------------------------------ actions

func _wake() -> Dictionary:
	if not f(SITE_TALK):
		return {"ok": true, "info": "Heavy industrial unit, serial %s. Dormant. It needs Earth's wake codes." % Mission.HEAVY_SERIAL}
	if not _raise(AWAKE):
		return {"ok": true, "info": "The bay is empty. %s parks outside, west of the ship." % Mission.HEAVY_SERIAL}
	Works.wake_robot()
	say("VESTA", "Wake codes accepted. Heavy unit %s: fuel cells unsealed, self-test nominal. It will park west of the ship and take work orders." % Mission.HEAVY_SERIAL)
	say("E-1", "It woke up. It is looking at me. I think it is looking at me. Hello.", "explorer")
	GameState.add_journal("note_heavy_awake", "note", "Awake, both of us",
		"The big one woke up the way a building would, if a building could. Lights, then a hum, then a very deep clunk. It rolled out through the bay doors and parked outside. It waits for orders. I give the orders now. That is new.")
	return {"ok": true, "anim": "happy", "info": "Heavy unit %s awake. It drives out through the bay doors and parks west of the ship." % Mission.HEAVY_SERIAL}


func _survey(id: String) -> Dictionary:
	var reading: Dictionary = WorldLayout.SURVEY_READING[id]
	if _raise(id):
		GameState.drain(0.5)
		GameState.add_journal("note_" + id, "reading", "Surface reading %d" % (SURVEYS.find(id) + 1), str(reading["text"]))
		Mission.toast.emit("Field marker planted. %s" % reading["text"], "reading")
		if surveys_done() == 3:
			say("ODUYA", "Three readings in. The middle one, 63, is the strongest. Your call, E-1: pick a marker and queue the bore.", "earth")
		Mission.autosave_requested.emit(id)
		return {"ok": true, "anim": "tool", "info": str(reading["text"])}
	if Works.find_job("drill_test", true).is_empty():
		var p: Vector2 = WorldLayout.SURVEY[id]
		Works.w()["bore"] = [p.x, p.y]
		Works.queue("drill_test", p + Vector2(0.0, 3.2))
		say("VESTA", "Work order queued: test bore at field marker %d. %s is on its way." % [SURVEYS.find(id) + 1, Mission.HEAVY_SERIAL])
		Mission.autosave_requested.emit("bore_queued")
		return {"ok": true, "anim": "tool", "info": "Test bore queued here. The heavy unit travels, stabilizes, drills, handles the sample and cools the drill."}
	return {"ok": true, "info": str(reading["text"])}


func _bore_rig() -> Dictionary:
	if not f(BORE_DONE):
		var j := Works.find_job("drill_test")
		return {"ok": true, "info": "Test bore: %s." % (Works.job_status(j) if not j.is_empty() else "not started")}
	if _raise(CORE):
		GameState.add_journal("note_core", "reading", "Core sample: dry",
			"Depth 9.2 m. Silt, then grit, then fractured basalt. No ice, no brine, no damp. A very dry core. Earth says keep it. I keep it.")
		Mission.autosave_requested.emit("core")
		return {"ok": true, "anim": "tool", "info": "Core sample collected: 9.2 m of silt, grit and fractured basalt. Dry. Stowed in my sample compartment."}
	return {"ok": true, "info": "The dry bore hole. Cold air seeps up from it."}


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
		return {"ok": true, "info": "Laboratory bench. Samples stored: %d. %s" % [n,
			"Ice: water, chloride salts, dust. Organics: inconclusive — flagged for later study." if f(ICE_STORED) else "Analysers waiting."]}
	var got := []
	if f(CORE) and _raise(CORE_STORED):
		got.append("dry core")
	if f(ICE) and _raise(ICE_STORED):
		got.append("ice sample")
	if f(CORE_STORED) and f(ICE_STORED):
		say("VESTA", "Samples stored and analysed. The Earth channel is ready when you are.")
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
	say("E-1", "Hitched. I will pull, it will follow. Mostly.", "explorer")
	Mission.autosave_requested.emit("tow")
	return {"ok": true, "anim": "tool", "info": "%s in tow. Drive it up the ship's ramp to unload it in the cargo bay." % WorldLayout.CRATES[c]["label"]}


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
		say("E-1", "Source steady, lake holding, a little loss to the sky. Earth will want to see this.", "explorer")
		Mission.autosave_requested.emit("inspected")
	return {"ok": true, "info": text}


# --------------------------------------------------------------- job hooks

func job_block_reason(_j: Dictionary) -> String:
	return ""


func on_job_started(j: Dictionary) -> void:
	match str(j["kind"]):
		"drill_test":
			say("VESTA", "%s on site. Deploying stabilizers." % Mission.HEAVY_SERIAL)
		"excavate_basin":
			say("VESTA", "Excavation started at the basin.")
		"clear_rockfall":
			say("VESTA", "Rock breaking started at the ravine mouth.")
		"install_pipe":
			say("VESTA", "Pipeline installation started at the intake.")


func on_job_done(j: Dictionary) -> void:
	match str(j["kind"]):
		"drill_test":
			if _raise(BORE_DONE):
				say("VESTA", "Test bore complete. Depth 9.2 metres. Core: dry. No ice, no brine.")
				say("ODUYA", "Dry? ...Keep the sample anyway. And scan that hole — that echo was far too strong for dry rock.", "earth")
				GameState.add_journal("note_dry", "note", "The dry bore",
					"The big one drilled for a long time and made a lot of dust. Nine metres down: nothing. Dry. Tomas went quiet on the radio. Then he said 'scan it'. So I will scan it.")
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
	if Vector2(origin.x, origin.z).distance_to(b) > 14.0:
		return ""
	_raise(HOLLOW)
	GameState.add_journal("reading_hollow", "reading", "A hollow",
		"Ground-penetrating scan at the bore: a void 6 to 11 metres down, running north-west toward the ravine. Cold air in it. The bore missed it by a hand's width.")
	say("VESTA", "Scan result: a hollow under the bore site, 6 to 11 metres down. %s will probe for a position above it." % Mission.HEAVY_SERIAL)
	var dir := (WorldLayout.cave_gap() - b).normalized()
	Works.queue("probe", b + dir * 4.0 + Vector2(0, 3.2), {}, {"fixed": true})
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


# ---------------------------------------------------------------------- map

func map_markers() -> Array:
	var m := []
	if not f(SITE_TALK):
		return m
	for s in SURVEYS:
		var p: Vector2 = WorldLayout.SURVEY[s]
		m.append({"pos": Vector3(p.x, 0, p.y), "label": ("Marker %d (%d)" % [SURVEYS.find(s) + 1, int(WorldLayout.SURVEY_READING[s]["score"])]) if f(s) else "Survey point %d" % (SURVEYS.find(s) + 1),
			"kind": "clue" if f(s) else "target", "exact": true})
	if f(AWAKE):
		var rp := Works.robot_pos()
		m.append({"pos": Vector3(rp.x, 0, rp.y), "label": Mission.HEAVY_SERIAL, "kind": "robot", "exact": true})
	for k in WorldLayout.CRATES:
		var st := Works.crate_state(k)
		if st == "field":
			var cp: Vector2 = WorldLayout.CRATES[k]["pos"]
			var off := Vector2(sin(cp.x * 0.7) * 5.0, cos(cp.y * 0.7) * 5.0)
			m.append({"pos": Vector3(cp.x + off.x, 0, cp.y + off.y), "label": "Crate %s (manifest)" % k.insert(1, "-"),
				"kind": "area", "exact": false, "radius": 9.0})
	if f(DRILL_LOST):
		var g := WorldLayout.cave_gap()
		m.append({"pos": Vector3(g.x, 0, g.y), "label": "Cavity gap", "kind": "target", "exact": true})
	if f(WATER_TALK):
		var i := WorldLayout.intake()
		m.append({"pos": Vector3(i.x, 0, i.y), "label": "Intake site", "kind": "target", "exact": true})
	return m
