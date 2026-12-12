extends Node
## Mission service for Chapter 3 "Something Green". Mission delegates to this once
## Chapter 2 is complete. Like the earlier chapters every step depends on real state:
## samples taken, plants that are actually alive in the Habitat simulation, the drip
## manifold job, the greenhouse specimen and the delivered rover.

signal fx(kind: String, pos: Vector3)

const LOW_LAKE := 0.6  # below this share of the target lake, refilling becomes the objective
const BRIEF := "ch3_brief"
const SAMPLES := "ch3_samples_taken"
const COMPARED := "ch3_samples_compared"
const PLANTED := "ch3_planted"
const WATERED := "ch3_watered"
const IRR_TALK := "ch3_irrigation_brief"
const MANIFOLD_MARK := "ch3_manifold_marked"
const MANIFOLD := "ch3_manifold_built"
const BRANCHES := "ch3_branches_connected"
const GREENHOUSE := "ch3_greenhouse_open"
const SOWN := "ch3_veil_sown"
const ROVER_LANDED := "ch3_rover_landed"
const ROVER_ACTIVE := "ch3_rover_active"
const VEIL_READY := "ch3_veil_ready"
const POTTED := "ch3_veil_potted"
const LOADED := "ch3_veil_loaded"
const RARE := "ch3_veil_planted"
const FAILED := "ch3_irrigation_failed"
const RESTORED := "ch3_irrigation_restored"
const SPREAD := "ch3_first_spread"
const SURVEYED := "ch3_spread_surveyed"
const CH3 := "chapter3_complete"
const VERIFIED := "ch3_verified"
const FAR_TALK := "ch3_far_plan"
const RELAY_MARK := "ch3_relay_marked"
const RELAY := "ch3_relay_built"
const FAR_BRANCHES := "ch3_far_branches"
const GOAL_MET := "ch3_goal_met"
const FINAL := "ch3_final_survey"
## Far beds that need a drip branch through the relay before the goal counts.
const FAR_NEEDED := 2
const PARTS_TALK := "ch3_parts_tracker"
const PARTS_DONE := "ch3_parts_salvaged"

## Side task: pieces of the ship thrown clear in the landing. R-2 fetches them (too heavy for
## E-1), unloads them at the cargo pad, and the workshop strips them for materials.
const PARTS := {
	"plate": {"name": "Scorched hull plate", "pos": Vector2(-40.0, -44.0), "yield": {"alloy": 2},
		"note": "A hull plate, black on one side from the entry burn. Under the soot the alloy is fine. Two good sheets came off it."},
	"strut": {"name": "Landing strut", "pos": Vector2(8.0, -52.0), "yield": {"alloy": 2},
		"note": "The strut that snapped when we came down. I looked at the break for a while. Then I cut it into stock."},
	"radiator": {"name": "Radiator fins", "pos": Vector2(28.0, -34.0), "yield": {"alloy": 1, "polymer": 1},
		"note": "A bank of thin radiator fins, half buried. The coolant lines inside are good polymer."},
	"nav": {"name": "Navigation pod", "pos": Vector2(58.0, -10.0), "yield": {"circuit": 1, "polymer": 1},
		"note": "The navigation pod. Its star tracker is cracked, but one control board still answers the bench tester."},
	"core": {"name": "Avionics core casing", "pos": Vector2(-14.0, 50.0), "yield": {"circuit": 2},
		"note": "The avionics core casing. Two control boards survived. VESTA asked me to keep the core frame itself: she says a control core for the big broken machine in the garage would fit inside it."},
}
const PART_ORDER := ["plate", "strut", "radiator", "nav", "core"]

const SAMPLES_NEEDED := 2
const STARTERS := ["dewfan", "brush"]
## Starter seeds germinate in the lab before they go outside.
const STARTER_SOWN := "ch3_starters_sown"
const STARTERS_TAKEN := "ch3_starters_taken"
const GERM_MINUTES := 45.0
## Trees are raised as saplings in a pot of their own, slower than tray plants. The pot rides
## the conveyor to the cargo pad, R-2 carries it out and E-1 plants it with R-2 beside it.
const POT_TREES := ["parasol", "spire", "stiltpalm"]
const SAPLING_MINUTES := {"parasol": 240.0, "spire": 240.0, "stiltpalm": 300.0}

var BRIEF_LINES := [
	{"speaker": "VESTA", "kind": "computer", "text": "Meridian channel open. A new participant on the line: botany desk."},
	{"speaker": "SATO", "kind": "earth", "text": "E-1, Mei Sato, botany. Tomas says you made a lake. My turn now: we want something growing on its shore."},
	{"speaker": "SATO", "kind": "earth", "text": "Your seed bank holds thirty foundation lines: tough, slow plants, bred for places like yours. I don't know which of them your ground will accept. Nobody does yet."},
	{"speaker": "SATO", "kind": "earth", "text": "So first, the ground. I've had VESTA stake seven survey flags around the lake. Take ground samples at two of them, different ones, and run them against the foundation profiles in the lab."},
	{"speaker": "ODUYA", "kind": "earth", "text": "Each flag reads its own moisture, wind and glare. They are not the same. The shore that looks best is not always the shore that is best."},
	{"speaker": "VOSS", "kind": "earth", "text": "And the grow room stays sealed until there's water piped to the ship. That comes later, with irrigation."},
	{"speaker": "E-1", "kind": "explorer", "text": "[soft whirr] Dirt first, then plants. I am very good at dirt."},
]

var IRRIGATION_LINES := [
	{"speaker": "VESTA", "kind": "computer", "text": "Meridian channel open. Transmitting shore telemetry: two seedlings, both watered."},
	{"speaker": "SATO", "kind": "earth", "text": "They're up! Now the hard part. They can't depend on you and a canister forever. Let's leave it running."},
	{"speaker": "VOSS", "kind": "earth", "text": "Mark a site at the lake shore for a drip manifold; your heavy unit fits it. It needs two pipe polymer and a control board. Then connect a drip branch at each patch you want watered."},
	{"speaker": "VOSS", "kind": "earth", "text": "The manifold also runs a feed line to the ship's tank. Water in the tank means the grow room opens."},
	{"speaker": "ODUYA", "kind": "earth", "text": "Mind the numbers: the manifold gives five litres a minute. Small plants drink little. Big plants drink a lot. When the branches ask for more than that, they share it, by the priorities you set."},
	{"speaker": "SATO", "kind": "earth", "text": "And in the grow room: one Veilbloom seed. It is rare, fussy and beautiful. Raise it inside, then give it a home outside. Choose that home well; it will not move again."},
	{"speaker": "E-1", "kind": "explorer", "text": "A fussy one. I will be very gentle."},
]

var VERIFY_LINES := [
	{"speaker": "VESTA", "kind": "computer", "text": "Meridian channel open. Uploading the shore survey and the first-survey comparison."},
	{"speaker": "SATO", "kind": "earth", "text": "...it spread. You planted two, and the shore did the rest, where the ground allowed it. That is exactly what we hoped for and never quite expect."},
	{"speaker": "ODUYA", "kind": "earth", "text": "Moisture holds better under the Dewfan. The Shelterbrush takes the edge off the wind. The lake has a margin now."},
	{"speaker": "VOSS", "kind": "earth", "text": "And the rover works. Good. You'll want it, because the next part of the plan goes further out."},
	{"speaker": "E-1", "kind": "explorer", "text": "[happy chirps] Green. Small, but green. I keep driving past it to look."},
	{"speaker": "VESTA", "kind": "computer", "text": "Log updated. Shore habitat: established."},
	{"speaker": "SATO", "kind": "earth", "text": "One more thing in this upload: a new seed line for you. Saltcress. It eats salt for breakfast and shrugs at the wind. Raise a tray in the lab and give it the driest ground you have."},
	{"speaker": "VOSS", "kind": "earth", "text": "And a weather note. Our forecasters see dust building over the western plateau. If it comes your way you get a few hours' warning. Take it seriously."},
]

var FAR_LINES := [
	{"speaker": "VESTA", "kind": "computer", "text": "Meridian channel open. Saltcress planted; readings uploaded."},
	{"speaker": "ODUYA", "kind": "earth", "text": "Good. Now look east. Past East Flat the ground is gravel and dune, too dry for anything without help. We've staked two more beds out there: the Gravel Fan and the Crater Rim."},
	{"speaker": "VOSS", "kind": "earth", "text": "The manifold's reel won't reach. Mark a relay site east of the lake; the heavy unit lays a line and fits a small relay pump. It carries one and a half litres a minute, no more. You'll have to share it between the far beds."},
	{"speaker": "SATO", "kind": "earth", "text": "And for the damp corners: Glowmoss. A ground cover, it drinks more than the others, and it glows a little at dusk. You'll like it."},
	{"speaker": "VOSS", "kind": "earth", "text": "The target for this phase: forty percent of all the survey ground green. Then a full survey, every bed, by daylight, so we can check it from here."},
	{"speaker": "E-1", "kind": "explorer", "text": "Forty percent. Of everything. I will need a bigger canister."},
]

var FINAL_LINES := [
	{"speaker": "VESTA", "kind": "computer", "text": "Meridian channel open. Uploading the full survey: every bed, by daylight."},
	{"speaker": "ODUYA", "kind": "earth", "text": "...we checked it three times. The valley floor around the lake is green past the target. Near beds and far beds both."},
	{"speaker": "SATO", "kind": "earth", "text": "Five species living on a planet that had none. Some planted, most not. I'm printing the map and putting it on the wall."},
	{"speaker": "VOSS", "kind": "earth", "text": "Next phase is in planning. That broken mining unit in your garage: we have the manuals out. Rest up."},
	{"speaker": "E-1", "kind": "explorer", "text": "[long happy chirp] I drove round the whole lake twice. It is all mine. I mean, ours."},
	{"speaker": "VESTA", "kind": "computer", "text": "Log updated. Valley habitat: verified. Chapter complete."},
]


func _ready() -> void:
	Works.changed.connect(_check)
	Habitat.changed.connect(_check)
	GameState.flag_changed.connect(_on_flag)


func f(flag: String) -> bool:
	return GameState.has_flag(flag)


func _raise(flag: String) -> bool:
	return GameState.set_flag(flag)


func say(speaker: String, text: String, kind := "computer") -> void:
	Mission.say(speaker, text, kind)


static func ground(p: Vector2, lift := 0.0) -> Vector3:
	return Chapter2.ground(p, lift)


func hb() -> Dictionary:
	return Habitat.h()


## Patches where E-1 planted a starter by hand: species -> patch.
func starter_sites() -> Dictionary:
	var out := {}
	for p in Habitat.PATCH_ORDER:
		for k in Habitat.plants_in(p):
			if str(Habitat.plants_in(p)[k]["origin"]) == "planted":
				out[k] = p
	return out


func germ_progress() -> float:
	if not f(STARTER_SOWN):
		return 0.0
	var ready_at := float(hb().get("starter_ready_at", 0.0))
	return clampf(1.0 - (ready_at - GameState.clock()) / GERM_MINUTES, 0.0, 1.0)


func germinating() -> bool:
	return GameState.active and f(STARTER_SOWN) and germ_progress() < 1.0


func next_starter() -> String:
	var s := starter_sites()
	for k in STARTERS:
		if not s.has(k):
			return k
	return ""


func unwatered_sites() -> Array:
	var out := []
	for k in STARTERS:
		var p := str(starter_sites().get(k, ""))
		if p != "" and not bool(Habitat.plant(p, k).get("watered", true)):
			out.append(p)
	return out


func veil() -> Dictionary:
	return hb()["veil"]


func veil_site() -> String:
	return str(veil().get("patch", ""))


## Water point at the lake edge, toward the manifold: where the water is a hand deep,
## so E-1 can dip the canister without driving in.
func lake_shore() -> Vector2:
	var b := WorldLayout.basin_site()
	var d := (Habitat.MANIFOLD - b).normalized()
	if Works.lake_level() == -INF:
		return b + d * 12.5
	var r := 6.0
	while r < 15.0 and Works.water_depth(b + d * r) > 0.08:
		r += 0.25
	return b + d * r


func player_xz() -> Vector2:
	var pl: Dictionary = GameState.data.get("player", {})
	var pos: Array = pl.get("pos", [])
	if pos.size() >= 3 and str(pl.get("scene", "")) == "exterior":
		return Vector2(float(pos[0]), float(pos[2]))
	return Vector2(Terrain.RAMP_FOOT.x, Terrain.RAMP_FOOT.z)


func sampled(p: String) -> bool:
	return p in (hb()["samples"] as Array)


func samples_taken() -> int:
	return (hb()["samples"] as Array).size()


func spread_patch() -> String:
	var sp: Array = hb()["spread"]
	return str(sp[0][0]) if not sp.is_empty() else ""


func rover_state() -> String:
	return str(Habitat.rover()["state"])


func fault() -> String:
	return str(hb()["fault"])


# --------------------------------------------------------------- objectives

func objective() -> Dictionary:
	var wo := _weather_objective()
	if not wo.is_empty():
		return wo
	if fault() == "airlock":
		return {"title": "Irrigation stopped: restore the manifold", "scene": "exterior", "target": ground(Habitat.MANIFOLD), "marker": true,
			"hint": "Air in the drip manifold: no branch gets water. Bleed and restart it at the lake with [E]. Dry plants hold for about %d min (%s difficulty), then start losing cover." % [
				int(Habitat.window()), str(GameState.data.get("difficulty", "standard"))]}
	if f(CH3):
		return Chapter4.objective()
	if not f(BRIEF):
		return {"title": "Report to the Meridian", "scene": "interior", "target": ShipLayout.TERMINAL, "marker": true,
			"hint": "The Meridian has a botanist on the line. Use the main terminal."}
	if samples_taken() < SAMPLES_NEEDED:
		var best := ""
		var bd := INF
		for p in Habitat.visible_patches():
			if not sampled(p) and player_xz().distance_to(Habitat.patch_pos(p)) < bd:
				bd = player_xz().distance_to(Habitat.patch_pos(p))
				best = p
		return {"title": "Take ground samples at the shore (%d of %d)" % [samples_taken(), SAMPLES_NEEDED], "scene": "exterior",
			"target": ground(Habitat.patch_pos(best)), "marker": samples_taken() == 0,
			"hint": "Seven green survey flags stand around the lake. Each reads moisture, wind and glare. Sample two different ones with [E]."}
	if not f(COMPARED):
		return {"title": "Compare the samples in the lab", "scene": "interior", "target": ShipLayout.LAB, "marker": true,
			"hint": "The laboratory runs the ground samples against the Meridian's foundation profiles."}
	if not f(STARTER_SOWN):
		return {"title": "Sow the starter seeds in the lab", "scene": "interior", "target": ShipLayout.LAB, "marker": true,
			"hint": "Dewfan and Shelterbrush start in the lab's germination trays, under the lamp, before they face the shore."}
	if germ_progress() < 1.0:
		return {"title": "Germinate the starters (%d%%)" % int(germ_progress() * 100.0), "scene": "interior", "target": ShipLayout.LAB, "marker": false,
			"hint": "The seedlings need about %d more minutes under the lab lamp. [Esc] → Rest until jobs finish skips ahead." % int(ceil((1.0 - germ_progress()) * GERM_MINUTES))}
	if not f(STARTERS_TAKEN):
		return {"title": "Collect the seedling trays", "scene": "interior", "target": ShipLayout.LAB, "marker": true,
			"hint": "Two trays of young seedlings are ready on the lab bench. Take them out to the shore."}
	var nxt := next_starter()
	if nxt != "":
		return {"title": "Plant the %s (%d of 2)" % [Habitat.species_name(nxt), starter_sites().size()], "scene": "exterior",
			"target": ground(WorldLayout.basin_site()), "marker": false,
			"hint": "%s needs moisture %.2f and tolerates wind up to %.2f. Each survey flag shows how its ground suits the plant. Choose a flag and press [E]." % [
				Habitat.species_name(nxt), float(Habitat.SPECIES[nxt]["need"]), float(Habitat.SPECIES[nxt]["wind"])]}
	var dry := unwatered_sites()
	if not dry.is_empty():
		if int(hb()["canister"]) <= 0:
			return {"title": "Fill the water canister at the lake", "scene": "exterior", "target": ground(lake_shore()), "marker": true,
				"hint": "The seedlings need a first watering by hand. Dip the canister at the lake edge."}
		return {"title": "Water the seedlings (%d of 2)" % (2 - dry.size()), "scene": "exterior", "target": ground(Habitat.patch_pos(str(dry[0]))), "marker": true,
			"hint": "Water the %s at %s with [E]." % [Habitat.species_name(_species_at(str(dry[0]))), Habitat.patch_name(str(dry[0]))]}
	if not f(IRR_TALK):
		return {"title": "Report to the Meridian", "scene": "interior", "target": ShipLayout.TERMINAL, "marker": true,
			"hint": "Both seedlings are in the ground and watered. Tell the Meridian from the main terminal."}
	if not f(MANIFOLD_MARK):
		return {"title": "Mark the drip manifold site", "scene": "exterior", "target": ground(Habitat.MANIFOLD), "marker": true,
			"hint": "Plant a marker at the lake shore with [E]. The heavy unit fits the manifold (2 pipe polymer, 1 control board)."}
	if not f(MANIFOLD):
		var j := Works.find_job("install_manifold")
		var st := Works.job_status(j) if not j.is_empty() else "queued"
		var miss := Works.missing_text(Works.MANIFOLD_COST)
		return {"title": "Drip manifold: %s" % st.to_lower(), "scene": "exterior", "target": Chapter2.robot_world_pos(), "marker": true,
			"hint": ("Missing: %s. Salvage spare fittings at the work area, or reclaim crates. " % miss if miss != "" and not bool(j.get("reserved", false)) else "") +
				"Meanwhile the seedlings live on hand water and the lake's damp ground."}
	var unconnected := []
	for k in STARTERS:
		var p := str(starter_sites().get(k, ""))
		if p != "" and not Habitat.has_branch(p):
			unconnected.append(p)
	if not unconnected.is_empty():
		var n := STARTERS.size() - unconnected.size()
		return {"title": "Connect drip branches (%d of 2)" % n, "scene": "exterior", "target": ground(Habitat.patch_pos(str(unconnected[0]))), "marker": true,
			"hint": "Press [E] at the survey flag of %s to run drip tape from the manifold." % Habitat.patch_name(str(unconnected[0]))}
	if not f(SOWN):
		return {"title": "Sow the Veilbloom in the grow room", "scene": "interior", "target": ShipLayout.GROW_TRAY, "marker": true,
			"hint": "Water reaches the ship tank now: the grow room is open. The nursery tray is on the first rack."}
	if rover_state() == "scheduled":
		return {"title": "Wait for the rover (lands %s)" % GameState.clock_text(float(Habitat.rover()["eta"])), "scene": "interior",
			"target": ShipLayout.TERMINAL, "marker": false,
			"hint": "The Meridian's rover lands beside the ship in the next window. The main terminal can rest you until morning; the plants and the Veilbloom keep growing."}
	if rover_state() == "landed":
		return {"title": "Unpack the rover", "scene": "exterior", "target": ground(Habitat.LANDING), "marker": true,
			"hint": "The landing pod came down north-east of the ramp. Open it with [E]."}
	var vs := str(veil()["stage"])
	if vs == "growing":
		return {"title": "Raise the Veilbloom (%d%%)" % int(float(veil()["grow"]) * 100.0), "scene": "interior", "target": ShipLayout.GROW_TRAY, "marker": false,
			"hint": "It needs about %d more hours under the grow lamps, and water in the ship tank. Rest at the terminal, or check the shore meanwhile." % int(ceil((1.0 - float(veil()["grow"])) * Habitat.VEIL_GROW_MINUTES / 60.0))}
	if not f(POTTED):
		return {"title": "Pot the Veilbloom for transplant", "scene": "interior", "target": ShipLayout.GROW_TRAY, "marker": true,
			"hint": "It is ready. Pot it at the nursery tray; VESTA sends the pot to the cargo pad by the ramp."}
	if not f(LOADED):
		return {"title": "Load the Veilbloom onto the rover", "scene": "exterior", "target": ground(Habitat.LOADER), "marker": true,
			"hint": "The pot and a sack of conditioned soil are too heavy for me. Bring the rover (it follows you) to the cargo pad by the ramp and press [E]."}
	if not f(RARE):
		return {"title": "Choose a permanent site for the Veilbloom", "scene": "exterior", "target": ground(WorldLayout.basin_site()), "marker": false,
			"hint": "Veilbloom needs moisture %.2f and wind no higher than %.2f: sheltered, damp ground. Drip water and Shelterbrush cover both help. Bring the rover to a survey flag and press [E]." % [
				float(Habitat.SPECIES["veil"]["need"]), float(Habitat.SPECIES["veil"]["wind"])]}
	if not f(SPREAD):
		return {"title": "Let it grow: wait for the first spread", "scene": "", "marker": false,
			"hint": "Common plants seed into neighbouring patches once they are established, but only where the ground suits them. Rest at the terminal; the map's greenery layer [M] shows the shore."}
	if not f(SURVEYED):
		var sp := spread_patch()
		return {"title": "Survey the new growth at %s" % Habitat.patch_name(sp), "scene": "exterior", "target": ground(Habitat.patch_pos(sp)), "marker": true,
			"hint": "Nobody planted this one. Scan it with [Q] or read its survey flag with [E]."}
	if not f(VERIFIED):
		return {"title": "Report the survey to the Meridian", "scene": "interior", "target": ShipLayout.TERMINAL, "marker": true,
			"hint": "Send the first-survey comparison from the main terminal."}
	if not "saltcress" in planted_out():
		return _tray_objective("saltcress")
	if not f(FAR_TALK):
		return {"title": "Report to the Meridian", "scene": "interior", "target": ShipLayout.TERMINAL, "marker": true,
			"hint": "The Saltcress is in the ground. The Meridian wants to talk about the far beds."}
	if not f(RELAY_MARK):
		return {"title": "Mark the relay site east of the lake", "scene": "exterior", "target": ground(Habitat.RELAY), "marker": true,
			"hint": "The far beds are beyond the manifold's reel. Plant the relay marker with [E]; the heavy unit lays the line (2 pipe polymer, 1 alloy)."}
	if not f(RELAY):
		var j := Works.find_job("install_relay")
		var st := Works.job_status(j) if not j.is_empty() else "queued"
		var miss := Works.missing_text(Works.RELAY_COST)
		return {"title": "Relay line: %s" % st.to_lower(), "scene": "exterior", "target": Chapter2.robot_world_pos(), "marker": true,
			"hint": ("Missing: %s. Salvage spare fittings at the work area, or reclaim crates. " % miss if miss != "" and not bool(j.get("reserved", false)) else "") +
				"The relay carries %.1f L/min out to the far beds, shared between them." % Habitat.RELAY_CAP}
	if not "glowmoss" in planted_out():
		return _tray_objective("glowmoss")
	var fb := far_branches()
	if fb.size() < FAR_NEEDED:
		var tgt := ""
		for p in Habitat.PATCH_ORDER:
			if Habitat.is_far(p) and not Habitat.has_branch(p):
				tgt = p
				break
		return {"title": "Run drip branches to the far beds (%d of %d)" % [fb.size(), FAR_NEEDED], "scene": "exterior",
			"target": ground(Habitat.patch_pos(tgt)), "marker": true,
			"hint": "Press [E] at a far bed's survey flag (Far Dunes, Gravel Fan, Crater Rim) to run tape from the relay. The relay gives %.1f L/min in all: set priorities at the terminal's Irrigation page." % Habitat.RELAY_CAP}
	if not f(GOAL_MET):
		var tr := tray()
		var hint := "Grow the green: rest at the terminal and let the plants spread. "
		if str(tr["k"]) == "":
			hint += "The lab can raise another nursery tray (%s) for bare ground. " % Habitat.species_name(next_tray_species())
		elif bool(tr["taken"]):
			hint += "You carry %s seedlings: plant them at a bare flag. " % Habitat.species_name(str(tr["k"]))
		hint += "Keep the water shared well: a dry bed loses cover."
		return {"title": "Green the valley: %.0f%% of %.0f%%" % [Habitat.greenery_percent(), Habitat.GOAL], "scene": "", "marker": false, "hint": hint}
	var left := final_left()
	if not left.is_empty():
		var best := str(left[0])
		for p in left:
			if player_xz().distance_to(Habitat.patch_pos(str(p))) < player_xz().distance_to(Habitat.patch_pos(best)):
				best = str(p)
		return {"title": "Final survey: scan every green bed (%d of %d)" % [final_done().size(), final_done().size() + left.size()], "scene": "exterior",
			"target": ground(Habitat.patch_pos(best)), "marker": true,
			"hint": "The Meridian wants readings from every bed with plants, by daylight. Scan with [Q] near a survey flag, or read it with [E]." + (" It is dark now; sunrise in %d min." % int(ceil(Habitat.until_sunrise())) if Habitat.is_night() else "")}
	if not f(CH3):
		return {"title": "Send the final survey to the Meridian", "scene": "interior", "target": ShipLayout.TERMINAL, "marker": true,
			"hint": "Every green bed is logged. Send the survey from the main terminal."}
	var out_parts := PART_ORDER.size() - parts_in("salvaged")
	return {"title": "Chapter 3 complete", "scene": "", "hint": "The valley is green. Chapter 4 is not built yet; tend the beds and explore Ship Valley freely." +
		(" Side task: %d ship part%s still to bring in with R-2 and salvage (journal [J])." % [out_parts, "" if out_parts == 1 else "s"] if f(PARTS_TALK) and out_parts > 0 else "")}


## Storm preparation, the storm itself and the repairs afterwards come before anything else.
## When the lake has run low and the pump is not filling it, what to do about it.
func low_lake_objective() -> Dictionary:
	if not GameState.has_flag(Chapter2.LAKE_FULL) or not Works.pipeline_complete() or Weather.pending() or Weather.in_storm():
		return {}
	var wt: Dictionary = Works.w()["water"]
	if Works.lake() >= Works.LAKE_TARGET * LOW_LAKE or bool(wt.get("hold", false)):
		return {}
	var level := "Lake low: %d of %d m³" % [int(Works.lake()), int(Works.LAKE_TARGET)]
	var switch := Chapter2.ground(Chapter2._pump_switch_pos())
	match Works.pump_fault():
		"clog":
			return {"title": level + ": clear the intake strainer", "scene": "exterior", "target": Chapter2.ground(WorldLayout.intake()), "marker": true,
				"hint": "Silt blocked the strainer, so the pump stopped. [E] at the strainer by the ravine mouth, then the pump restarts."}
		"power":
			return {"title": level + ": reset the pump", "scene": "exterior", "target": switch, "marker": true,
				"hint": "The pump tripped on a power overload. [E] at the pump switch by the ravine mouth once the fabricator is idle."}
	if Works.pump_on():
		return {}
	if bool(wt.get("auto", false)) and int(Works.w()["fab"]["job"]) != 0:
		return {"title": level + ": the pump waits for the fabricator", "scene": "", "marker": false,
			"hint": "The automatic pump restarts by itself as soon as the fabricator is idle. The sun takes water from the lake every day."}
	return {"title": level + ": start the pump", "scene": "exterior", "target": switch, "marker": true,
		"hint": "The pump is off and the sun keeps taking water. [E] at the pump switch by the ravine mouth."}


func _weather_objective() -> Dictionary:
	if Weather.pending():
		var pr := Weather.prep()
		var tgt := Vector2.INF
		if bool(Works.robot()["awake"]) and not Weather.shelter_ordered():
			tgt = Works.robot_pos()
		elif not Weather.uncovered_beds().is_empty():
			tgt = Habitat.patch_pos(str(Weather.uncovered_beds()[0]))
		elif Works.pipeline_complete() and not Weather.pump_held():
			tgt = Chapter2._pump_switch_pos()
		var left: Array = pr[2]
		return {"title": "Storm at %s — prepare (%d of %d)" % [GameState.clock_text(Weather.start_time()), int(pr[0]), int(pr[1])],
			"scene": "exterior" if tgt != Vector2.INF else "interior",
			"target": ground(tgt) if tgt != Vector2.INF else ShipLayout.TERMINAL, "marker": tgt != Vector2.INF,
			"hint": ("Still to do: %s. " % "; ".join(left) if not left.is_empty() else "All set. ") + "Then shelter in the ship; the terminal can rest you through it."}
	if Weather.in_storm():
		return {"title": "Wait out the dust storm (until %s)" % GameState.clock_text(Weather.end_time()), "scene": "interior",
			"target": ShipLayout.TERMINAL, "marker": false,
			"hint": "Outside, charge drains %.1f× and you can barely see. Rest at the terminal until it passes." % Weather.STORM_DRAIN}
	var rep := Weather.repairs()
	if not rep.is_empty():
		var tgt2 := Weather.repair_target(player_xz())
		return {"title": "Storm damage: %d repair%s left" % [rep.size(), "" if rep.size() == 1 else "s"], "scene": "exterior",
			"target": ground(tgt2) if tgt2 != Vector2.INF else ground(Habitat.MANIFOLD), "marker": tgt2 != Vector2.INF,
			"hint": "To do: %s. The storm report is in the journal [J]." % "; ".join(rep)}
	return {}


# ------------------------------------------------------------ nursery trays

func tray() -> Dictionary:
	return hb()["tray"]


func planted_out() -> Array:
	return hb()["planted_out"]


func unlocked() -> Array:
	return hb()["unlocked"]


## Species the nursery tray can raise: the two foundation spreaders and every unlocked line.
func tray_choices() -> Array:
	var out := ["dewfan", "brush"]
	for k in unlocked():
		if not k in out and k != "veil":
			out.append(k)
	# The water plant is in the bank from Chapter 5 on (planted anywhere in the shallows).
	if GameState.has_flag("ch5_brief") and not "mirrorleaf" in out:
		out.append("mirrorleaf")
	# So is the Stiltpalm, a desert palm that needs no pit: bare sand, the Far Dunes most of all.
	if GameState.has_flag("ch5_brief") and not "stiltpalm" in out:
		out.append("stiltpalm")
	return out


## What the next nursery tray grows: a newly unlocked species first, then the spreading
## ones in turn.
func next_tray_species() -> String:
	for k in unlocked():
		if not k in planted_out():
			return str(k)
	var pool := ["dewfan", "brush"] + unlocked()
	return str(pool[int(hb()["batch"]) % pool.size()])


func tray_progress() -> float:
	var t := tray()
	if str(t["k"]) == "" or float(t["ready"]) < 0.0:
		return 0.0
	return clampf(1.0 - (float(t["ready"]) - GameState.clock()) / grow_minutes(str(t["k"])), 0.0, 1.0)


## How long the lab takes to raise species k: a tray of plugs, or a potted tree sapling.
static func grow_minutes(k: String) -> float:
	return float(SAPLING_MINUTES.get(k, GERM_MINUTES))


static func potted(k: String) -> bool:
	return k in POT_TREES


## Where the current sapling pot is: "" (none, or still under the lamp), "pad" (on the cargo
## pad, waiting for R-2) or "rover" (on R-2's bed).
func tree_pot() -> String:
	return str(tray().get("pot", ""))


## Why a potted sapling cannot go in at q right now ("" when it can): R-2 must stand by.
func pot_problem(q: Vector2, k: String) -> String:
	if potted(k) and tree_pot() == "rover" and not Habitat.rover_near(q, 8.0):
		return "The %s sapling pot is on R-2's bed. Bring R-2 here first (it follows you; [R] calls it)." % Habitat.species_name(k)
	return ""


## The rover set the pot down and the tree is in: clear the pot and R-2's bed.
func pot_planted(k: String) -> void:
	if potted(k) and tree_pot() == "rover":
		Habitat.rover()["cargo"] = ""
	tray()["pot"] = ""


## Objective steps for a ready sapling pot ({} when none applies).
func pot_objective(prefix := "") -> Dictionary:
	var t := tray()
	var k := str(t["k"])
	if k == "" or not potted(k) or tray_growing() or bool(t["taken"]):
		return {}
	var nm := Habitat.species_name(k)
	if tree_pot() == "":
		return {"title": prefix + "Pot the %s sapling" % nm, "scene": "interior", "target": ShipLayout.LAB, "marker": true,
			"hint": "It is ready under the lab lamp. [E] pots it; the pot rides the conveyor to the cargo pad by the ramp."}
	return {"title": prefix + "Load the %s onto R-2" % nm, "scene": "exterior", "target": ground(Habitat.LOADER), "marker": true,
		"hint": "The pot is too heavy for E-1. Bring R-2 (it follows you) to the cargo pad by the ramp and press [E]."}


func tray_growing() -> bool:
	return str(tray()["k"]) != "" and tray_progress() < 1.0


func carrying_tray() -> bool:
	return str(tray()["k"]) != "" and bool(tray()["taken"])


func _tray_objective(k: String) -> Dictionary:
	var t := tray()
	var nm := Habitat.species_name(k)
	if str(t["k"]) == "" or (str(t["k"]) != k and not bool(t["taken"])):
		return {"title": "Sow the %s in the lab" % nm, "scene": "interior", "target": ShipLayout.LAB, "marker": true,
			"hint": "The Meridian's new seed is in the bank. It starts in a nursery tray under the lab lamp. %s" % _species_note(k)}
	if tray_growing():
		return {"title": "Raise the %s seedlings (%d%%)" % [Habitat.species_name(str(t["k"])), int(tray_progress() * 100.0)], "scene": "interior",
			"target": ShipLayout.LAB, "marker": false,
			"hint": "%s under the lamp. [Esc] → Rest until jobs finish skips ahead." % time_left_text()}
	var po := pot_objective()
	if not po.is_empty():
		return po
	if not bool(t["taken"]):
		return {"title": "Collect the %s seedlings" % Habitat.species_name(str(t["k"])), "scene": "interior", "target": ShipLayout.LAB, "marker": true,
			"hint": "The nursery tray is ready on the lab bench."}
	var kk := str(t["k"])
	return {"title": "Plant the %s" % Habitat.species_name(kk), "scene": "exterior", "target": ground(WorldLayout.basin_site()), "marker": false,
		"hint": "%s Choose a bare survey flag and press [E] by daylight." % _species_note(kk)}


## "About 40 more minutes" / "About 3 more hours" for the sapling or tray under the lamp.
func time_left_text() -> String:
	var m := (1.0 - tray_progress()) * grow_minutes(str(tray()["k"]))
	if m > 90.0:
		return "About %d more hours" % int(ceil(m / 60.0))
	return "About %d more minutes" % int(ceil(m))


func _species_note(k: String) -> String:
	var sp: Dictionary = Habitat.SPECIES[k]
	return "%s needs moisture %.2f and tolerates wind up to %.2f." % [str(sp["name"]), float(sp["need"]), float(sp["wind"])]


## Far beds with a drip branch through the relay.
func far_branches() -> Array:
	var out := []
	for p in Habitat.PATCH_ORDER:
		if Habitat.is_far(p) and Habitat.has_branch(p):
			out.append(p)
	return out


## Beds the final survey must read: every patch with plants, by daylight.
func final_done() -> Array:
	return hb()["final"]


func final_left() -> Array:
	var out := []
	for p in Habitat.PATCH_ORDER:
		if Habitat.total_cov(p) > 0.01 and not p in final_done():
			out.append(p)
	return out


func _final_read(p: String) -> bool:
	if not f(GOAL_MET) or f(CH3) or Habitat.is_night() or p in final_done() or Habitat.total_cov(p) <= 0.01 or Weather.flag_broken(p):
		return false
	final_done().append(p)
	if final_left().is_empty() and _raise(FINAL):
		var lines := []
		for q in final_done():
			lines.append(Habitat.reading(str(q)))
		GameState.add_journal("reading_final_survey", "reading", "Final shore survey",
			"Greenery: %.0f%% of the survey ground (%.0f m²).\n\n%s" % [Habitat.greenery_percent(), Habitat.greenery_area(), "\n".join(lines)])
		say("E-1", "Every green bed logged. The terminal can send it home.", "explorer")
	Mission.autosave_requested.emit("final_read")
	return true


func _species_at(p: String) -> String:
	for k in Habitat.plants_in(p):
		return str(k)
	return ""


# ------------------------------------------------------------------ prompts

## What the Meridian packed in the rover's landing pod, and what the empty pod is worth cut up.
const POD_SUPPLIES := {"alloy": 2, "polymer": 2, "circuit": 1}
const POD_SALVAGE := {"alloy": 2, "polymer": 1}


func handles(id: String) -> bool:
	if not f(BRIEF) and id != "terminal":
		return false
	if id == "heavy_robot":
		return Weather.robot_dusty() or (Weather.pending() and bool(Works.robot()["awake"]) and not Weather.shelter_ordered())
	if id == "pump_switch":
		return (Weather.pending() or Weather.in_storm()) and not Weather.pump_held() or (Weather.phase() == "clear" and Weather.pump_held())
	if id.begins_with("sand_"):
		return true
	if id.begins_with("patch_"):
		return Habitat.PATCHES.has(id.substr(6))
	if id == "relay":
		return f(FAR_TALK)
	if id.begins_with("part_"):
		return f(PARTS_TALK) and PARTS.has(id.substr(5))
	if id == "workbench":
		return parts_in("delivered") > 0
	if id == "loader" and parts_in("rover") > 0:
		return true
	if id == "pod":
		return rover_state() == "active" and pod_state() != "gone"
	return id in ["terminal", "lab", "grow_room", "seed_bank", "grow_tray", "lake_shore", "manifold", "rover", "loader", "rover_bay"]


## What [E] does at a survey flag right now.
func patch_action(p: String) -> String:
	if Weather.flag_broken(p):
		return "fix"
	if Weather.pending() and not Habitat.plants_in(p).is_empty() and not Weather.is_covered(p):
		return "cover"
	if Weather.phase() == "clear" and Weather.is_covered(p):
		return "uncover"
	if not f(SAMPLES) and samples_taken() < SAMPLES_NEEDED and not sampled(p):
		return "sample"
	# A tray sapling in hand means the starter round is long over: plant what is carried.
	if f(STARTERS_TAKEN) and not f(PLANTED) and next_starter() != "" and not carrying_tray():
		return "plant"
	if p in unwatered_sites():
		return "water"
	if carrying_tray() and not Habitat.plants_in(p).has(str(tray()["k"])):
		return "plant_tray"
	if f(LOADED) and not f(RARE):
		if Habitat.unsuitable(p, "veil") != "" and Habitat.branch_problem(p) == "":
			return "branch"
		return "veil"
	if f(MANIFOLD) and Habitat.branch_problem(p) == "":
		return "branch"
	return "read"


func prompt(id: String) -> String:
	if id.begins_with("patch_"):
		var p := id.substr(6)
		var nm := Habitat.patch_name(p)
		match patch_action(p):
			"sample":
				return "Take a ground sample at %s" % nm
			"plant":
				var k := next_starter()
				return "Plant %s here (%s)" % [Habitat.species_name(k), Habitat.suitability_word(p, k)]
			"water":
				return "Water the seedling" if int(hb()["canister"]) > 0 else "Seedling (canister empty)"
			"branch":
				return "Connect a drip branch (%.0f m)" % Habitat.branch_length(p)
			"veil":
				return "Plant the Veilbloom here (%s)" % Habitat.suitability_word(p, "veil")
			"plant_tray":
				var kt := str(tray()["k"])
				return "Plant %s here (%s)" % [Habitat.species_name(kt), Habitat.suitability_word(p, kt)]
			"fix":
				return "Set the storm-broken survey flag back up"
			"cover":
				return "Cover the bed for the storm"
			"uncover":
				return "Take the storm cover off"
		return "Survey flag: %s" % nm
	if id.begins_with("sand_"):
		return "Dig the sand off the pipe"
	match id:
		"heavy_robot":
			return "Clean the storm dust out of the heavy unit" if Weather.robot_dusty() else "Send the heavy unit into the garage"
		"pump_switch":
			return "Reopen the pump after the storm" if Weather.pump_held() else "Close the pump for the storm"
		"terminal":
			return "Open the Meridian channel" if _pending_dialogue() != "" else "Use the main terminal"
		"lab":
			if samples_taken() >= SAMPLES_NEEDED and not f(COMPARED):
				return "Compare the ground samples"
			if f(COMPARED) and not f(STARTER_SOWN):
				return "Sow the starter seeds"
			if germinating():
				return "Germination trays (%d%%)" % int(germ_progress() * 100.0)
			if f(STARTER_SOWN) and not f(STARTERS_TAKEN):
				return "Collect the seedling trays"
			if f(VERIFIED):
				var t := tray()
				if str(t["k"]) == "":
					return "Choose a plant for the nursery tray"
				if tray_growing():
					return "Nursery tray: %s (%d%%)" % [Habitat.species_name(str(t["k"])), int(tray_progress() * 100.0)]
				if potted(str(t["k"])) and not bool(t["taken"]):
					return "Pot the %s sapling for R-2" % Habitat.species_name(str(t["k"])) if tree_pot() == "" else "Nursery: the %s pot is on the cargo pad" % Habitat.species_name(str(t["k"]))
				if not bool(t["taken"]):
					return "Collect the %s seedlings" % Habitat.species_name(str(t["k"]))
			return "Plant catalogue" if f(COMPARED) else "Laboratory"
		"grow_room":
			return "Grow room" if f(GREENHOUSE) else "Grow room (locked)"
		"seed_bank":
			return "Seed bank"
		"grow_tray":
			if f(GREENHOUSE) and not f(SOWN):
				return "Sow a Veilbloom seed"
			if str(veil()["stage"]) == "ready":
				return "Pot the Veilbloom for transplant"
			return "Nursery tray"
		"lake_shore":
			return "Fill the water canister (%d of 2)" % int(hb()["canister"])
		"manifold":
			if not f(MANIFOLD_MARK):
				return "Mark the drip manifold site"
			if fault() == "airlock":
				return "Bleed the air and restart the manifold"
			return "Drip manifold"
		"pod":
			match pod_state():
				"full":
					return "Lift the supply crates onto R-2"
				"loaded":
					return "Landing pod (crates on R-2)"
				"empty":
					return "Order the empty pod cut up for metal" if not Works.has_open("salvage_pod") else "Landing pod: %s" % Works.job_status(Works.find_job("salvage_pod"))
			return "Landing pod"
		"rover":
			if rover_state() == "landed":
				return "Unpack the rover"
			return "Rover: stay here" if bool(Habitat.rover()["follow"]) else "Rover: follow me"
		"loader":
			if f(POTTED) and not f(LOADED):
				return "Load the Veilbloom onto the rover"
			if parts_in("rover") > 0:
				return "Unload %d ship part%s for the workshop" % [parts_in("rover"), "" if parts_in("rover") == 1 else "s"]
			if pod_state() == "loaded":
				return "Unload the supply crates"
			if tree_pot() == "pad":
				return "Load the %s sapling onto R-2" % Habitat.species_name(str(tray()["k"]))
			return "Cargo pad"
		"workbench":
			return "Salvage the %s (%d waiting)" % [str(PARTS[_next_delivered()]["name"]).to_lower(), parts_in("delivered")]
		"relay":
			if not f(RELAY_MARK):
				return "Mark the relay site"
			return "Relay line"
		"rover_bay":
			if rover_parked():
				return "Call R-2 out: follow me"
			return "Park R-2 here (it waits in its bay)"
	return "Interact"


func availability(id: String) -> String:
	if id.begins_with("patch_"):
		var p := id.substr(6)
		match patch_action(p):
			"water":
				if int(hb()["canister"]) <= 0:
					return "The canister is empty. Fill it at the lake edge."
			"veil":
				if Habitat.is_night():
					return _dark_text()
				if not Habitat.rover_near(Habitat.patch_pos(p), 8.0):
					return "The Veilbloom is on the rover. Bring the rover here first (it follows you)."
			"plant", "plant_tray":
				if Habitat.is_night():
					return _dark_text()
				if patch_action(p) == "plant_tray":
					var pw := pot_problem(Habitat.patch_pos(p), str(tray()["k"]))
					if pw != "":
						return pw
		return ""
	match id:
		"grow_tray", "seed_bank":
			if not f(GREENHOUSE):
				return "The grow room is sealed. It opens once water reaches the ship tank."
		"lake_shore":
			if not f(COMPARED):
				return "Nothing to carry water for yet."
			if int(hb()["canister"]) >= 2:
				return "The canister is full."
		"manifold":
			if not f(IRR_TALK):
				return "Nothing planned here yet."
		"loader":
			if f(POTTED) and not f(LOADED) and not Habitat.rover_near(Habitat.LOADER, 7.0):
				return "Bring the rover to the cargo pad first. It follows you; [R] calls it if it is waiting."
			if parts_in("rover") > 0 and not Habitat.rover_near(Habitat.LOADER, 7.0):
				return "Bring R-2 to the cargo pad first: the parts are on its bed."
			if pod_state() == "loaded" and not Habitat.rover_near(Habitat.LOADER, 7.0):
				return "Bring R-2 to the cargo pad first: the crates are on its bed."
			if tree_pot() == "pad" and not Habitat.rover_near(Habitat.LOADER, 9.0):
				return "Bring R-2 to the cargo pad first: its arm lifts the sapling pot onto its bed."
		"pod":
			if pod_state() == "full" and not Habitat.rover_near(Habitat.LANDING, 7.0):
				return "Bring R-2 beside the pod: its arm lifts the crates out."
	if id.begins_with("part_"):
		var k := id.substr(5)
		if part_state(k) != "field":
			return "Already collected."
		if str(Habitat.rover()["cargo"]) == "veil":
			return "R-2's bed holds the Veilbloom pot. Plant it out first."
		if str(Habitat.rover()["cargo"]) == "tree":
			return "R-2's bed holds a sapling pot. Plant it out first."
		if not Habitat.rover_near(PARTS[k]["pos"], 7.0):
			return "Too heavy for me. Bring R-2 here (it follows you) and its arm will lift it."
	return ""


func _dark_text() -> String:
	return "Too dark and too cold to plant: the ground is near freezing and the roots would not take. Plant by daylight (sunrise in %d min; the terminal can rest until morning)." % int(ceil(Habitat.until_sunrise()))


func act(id: String, args: Dictionary = {}) -> Dictionary:
	var why := availability(id)
	if why != "":
		return {"ok": false, "reason": why}
	if id.begins_with("patch_"):
		return _patch(id.substr(6))
	if id.begins_with("part_"):
		return _load_part(id.substr(5))
	if id.begins_with("sand_"):
		if Weather.clear_sand(int(id.substr(5))):
			GameState.drain(0.8)
			fx.emit("sample", ground(player_xz()))
			Mission.autosave_requested.emit("sand")
			return {"ok": true, "anim": "tool", "info": "Sand dug off the pipe. %s" % ("The pipeline runs free again." if Weather.sand().is_empty() else "%d more drift%s to clear." % [Weather.sand().size(), "" if Weather.sand().size() == 1 else "s"])}
		return {"ok": true, "info": "The pipe is clear here."}
	match id:
		"heavy_robot":
			if Weather.robot_dusty():
				Weather.clean_robot()
				GameState.drain(1.0)
				say("E-1", "Filters out, shake, shake, filters in. You are welcome, big one.", "explorer")
				return {"ok": true, "anim": "tool", "info": "Air filters cleaned. The heavy unit can work again."}
			Weather.shelter_robot()
			say("VESTA", "%s returning to the garage for the storm. Open jobs will wait." % Mission.HEAVY_SERIAL)
			return {"ok": true, "info": "The heavy unit is driving into the garage. Its jobs resume after the storm."}
		"pump_switch":
			if Weather.pump_held():
				Weather.release_pump()
				if Works.pump_fault() == "":
					Works.set_pump(true)
				return {"ok": true, "info": "Pump reopened. Automatic top-up is back on." if Works.pump_fault() == "" else "Pump released, but the strainer is blocked: clear it first."}
			Weather.hold_pump()
			return {"ok": true, "info": "Pump closed for the storm. It will not restart by itself until you reopen it here."}
		"terminal":
			var d := _pending_dialogue()
			if d != "":
				Mission.dialogue_requested.emit(d, _lines(d))
				return {"ok": true, "ui": "dialogue"}
			return {"ok": true, "ui": "terminal"}
		"lab":
			return _lab(args)
		"grow_room":
			if f(GREENHOUSE):
				return {"ok": true, "info": "Grow room: water tank feeding the racks, grow lamps on. %s" % _veil_text()}
			return {"ok": true, "info": "Grow room: sealed until water reaches the ship tank. The drip manifold at the lake will run a feed line here.", "anim": "curious"}
		"seed_bank":
			return {"ok": true, "info": "Seed bank: thirty foundation lines in cold storage. Viable here so far: Dewfan, Shelterbrush. One rare line, Veilbloom: six seeds. The others wait for better ground."}
		"grow_tray":
			return _grow_tray()
		"lake_shore":
			hb()["canister"] = 2
			fx.emit("fill", ground(lake_shore()))
			Habitat.changed.emit()
			return {"ok": true, "anim": "tool", "info": "Canister filled from the lake: enough for two waterings."}
		"manifold":
			return _manifold()
		"rover":
			if Weather.rover_sheltering():
				return {"ok": false, "reason": "R-2 is busy with its storm drill: into the garage, or back to its bay."}
			return _rover()
		"loader":
			return _loader()
		"pod":
			return _pod()
		"workbench":
			return _salvage_part()
		"relay":
			return _relay()
		"rover_bay":
			if Weather.rover_sheltering():
				return {"ok": false, "reason": "R-2 is sheltering for the storm. It comes back to this bay by itself."}
			var r := Habitat.rover()
			if rover_parked():
				r["follow"] = true
				r["goto"] = []
				Habitat.changed.emit()
				return {"ok": true, "info": "R-2 rolls out of its bay and follows you."}
			r["follow"] = false
			r["goto"] = [Habitat.ROVER_PARK.x, Habitat.ROVER_PARK.y, PI]
			Habitat.changed.emit()
			Mission.autosave_requested.emit("rover_bay")
			return {"ok": true, "info": "R-2 parks in its bay and waits there. Call it from this post, or press [E] beside it."}
	return {"ok": false, "reason": "Nothing to do here."}


## R-2 is waiting in (or driving into) its bay beside the ramp.
func rover_parked() -> bool:
	var r := Habitat.rover()
	return not bool(r["follow"]) and (not (r.get("goto", []) as Array).is_empty() or Habitat.rover_near(Habitat.ROVER_PARK, 1.5))


func _veil_text() -> String:
	match str(veil()["stage"]):
		"growing":
			return "Veilbloom in the nursery tray: %d%% grown%s." % [int(float(veil()["grow"]) * 100.0), "" if Habitat.greenhouse_fed() else " — NO WATER, growth paused"]
		"ready":
			return "Veilbloom ready to transplant."
		"potted", "loaded":
			return "The Veilbloom is potted for transplant."
		"planted":
			return "The Veilbloom lives at %s now." % Habitat.patch_name(veil_site())
	return "Nursery tray empty."


# ------------------------------------------------------------------ actions

func _patch(p: String) -> Dictionary:
	var nm := Habitat.patch_name(p)
	var pos := ground(Habitat.patch_pos(p))
	match patch_action(p):
		"sample":
			(hb()["samples"] as Array).append(p)
			GameState.drain(0.4)
			fx.emit("sample", pos)
			GameState.add_journal("reading_ground_%s" % p, "reading", "Ground sample: %s" % nm, ground_profile(p))
			if samples_taken() >= SAMPLES_NEEDED and _raise(SAMPLES):
				say("E-1", "Two jars of shore. They smell like the lake. I am not sure dirt is supposed to smell like anything.", "explorer")
			Habitat.changed.emit()
			Mission.autosave_requested.emit("sample")
			return {"ok": true, "anim": "tool", "info": "Ground sample taken. %s" % ground_profile(p)}
		"plant":
			var k := next_starter()
			var word := Habitat.suitability_word(p, k)
			if not Habitat.plants_in(p).is_empty():
				return {"ok": false, "reason": "Something already grows here. Give each starter its own patch."}
			Habitat.add_plant(p, k, "planted")
			GameState.drain(0.6)
			fx.emit("plant", pos)
			if starter_sites().size() == 2 and _raise(PLANTED):
				say("VESTA", "Both starters in the ground. They need a first watering by hand; fill the canister at the lake edge.")
			Mission.autosave_requested.emit("plant")
			var warn := "" if not word.begins_with("poor") else " Warning: the ground here is %s. Starter plants hold for a while, but it will not thrive without help." % word.substr(7)
			return {"ok": true, "anim": "tool", "info": "%s planted at %s (suitability %s).%s" % [Habitat.species_name(k), nm, word.split(" ")[0], warn]}
		"water":
			hb()["canister"] = int(hb()["canister"]) - 1
			Habitat.water(p)
			fx.emit("water", pos)
			if unwatered_sites().is_empty() and _raise(WATERED):
				say("E-1", "Look. The leaves unfold when the water reaches them. Slowly, like they are reading something.", "explorer")
				GameState.add_journal("note_first_green", "note", "Something green",
					"Two plants on the shore of our lake. One is a fan of grey-green leaves, one is a knot of tiny layered stems. I poured water at their feet and the fan opened, a little, while I watched. I watched for a long time.")
			Mission.autosave_requested.emit("water")
			return {"ok": true, "anim": "tool", "info": "Watered. %s" % Habitat.reading(p)}
		"branch":
			var err := Habitat.connect_branch(p)
			if err != "":
				return {"ok": false, "reason": err}
			fx.emit("branch", pos)
			GameState.drain(0.5)
			Mission.autosave_requested.emit("branch")
			return {"ok": true, "anim": "tool", "info": "Drip branch to %s connected (%.0f m). Demand %.1f L/min." % [nm, Habitat.branch_length(p), Habitat.demand(p)]}
		"fix":
			Weather.fix_flag(p)
			GameState.drain(0.4)
			fx.emit("plant", pos)
			return {"ok": true, "anim": "tool", "info": "Flag back up, sensors re-seated. %s" % Habitat.reading(p)}
		"cover":
			Weather.cover(p)
			GameState.drain(0.3)
			fx.emit("plant", pos)
			var left := Weather.uncovered_beds().size()
			return {"ok": true, "anim": "tool", "info": "Storm cover pegged down over %s. %s" % [nm, "All beds covered." if left == 0 else "%d bed%s still open." % [left, "" if left == 1 else "s"]]}
		"uncover":
			Weather.uncover(p)
			fx.emit("plant", pos)
			return {"ok": true, "anim": "tool", "info": "Cover off. Light again for %s." % nm}
		"veil":
			var bad := Habitat.unsuitable(p, "veil")
			if bad != "":
				return {"ok": false, "reason": "Not here: %s. The Veilbloom needs sheltered, damp ground for good." % bad}
			Habitat.add_plant(p, "veil", "transplant", 0.08)
			veil()["stage"] = "planted"
			veil()["patch"] = p
			Habitat.rover()["cargo"] = ""
			hb()["fail_at"] = GameState.clock() + 45.0
			_raise(RARE)
			fx.emit("unload", pos)
			say("SATO", "There. That's its home now. Keep the water coming and it will stay.", "earth")
			GameState.add_journal("note_veilbloom", "note", "Veilbloom",
				"The rover carried it, I dug, and now the Veilbloom stands at %s. It has a pale bell that glows a little in the evening. Mei says it will not spread. It will just stay. I like that about it." % nm)
			Mission.autosave_requested.emit("veil")
			return {"ok": true, "anim": "happy", "info": "Veilbloom planted at %s. %s" % [nm, Habitat.reading(p)]}
		"plant_tray":
			var k2 := str(tray()["k"])
			var why2 := Chapter5.plant_problem(p, k2)
			if why2 == "":
				why2 = pot_problem(Habitat.patch_pos(p), k2)
			if why2 != "":
				return {"ok": false, "reason": why2}
			if potted(k2) and tree_pot() == "rover":
				fx.emit("unload", pos)
			pot_planted(k2)
			var word2 := Habitat.suitability_word(p, k2)
			# Nursery plugs come in conditioned, wet soil: no first watering needed.
			Habitat.add_plant(p, k2, "nursery")
			if not k2 in planted_out():
				planted_out().append(k2)
			tray()["k"] = ""
			tray()["taken"] = false
			tray()["ready"] = -1.0
			tray()["pot"] = ""
			hb()["batch"] = int(hb()["batch"]) + 1
			Chapter5.on_planted(p, k2)
			GameState.drain(0.6)
			fx.emit("plant", pos)
			Habitat.changed.emit()
			Mission.autosave_requested.emit("plant_tray")
			var warn2 := "" if not word2.begins_with("poor") else " Warning: %s. It holds for a while; give it drip water or shelter." % word2.substr(7)
			return {"ok": true, "anim": "tool", "info": "%s planted at %s (suitability %s).%s" % [Habitat.species_name(k2), nm, word2.split(" ")[0], warn2]}
	after_patch_read(p)
	return {"ok": true, "info": Habitat.reading(p)}


## Fictional ground profile for a patch: what the sample analysis reports.
func ground_profile(p: String) -> String:
	var pd: Dictionary = Habitat.PATCHES[p]
	var m := float(pd["moist"])
	var salts := 1.2 + (1.0 - m) * 2.2
	var ph := 7.6 + float(pd["light"]) * 0.7
	var fines := int(round(18.0 + m * 30.0))
	return "%s: pH %.1f, chloride salts %.1f%%, fines %d%%, water holding %s." % [Habitat.patch_name(p), ph, salts, fines,
		"good" if m > 0.55 else ("fair" if m > 0.35 else "poor")]


func _lab(args: Dictionary = {}) -> Dictionary:
	if samples_taken() >= SAMPLES_NEEDED and not f(COMPARED):
		_raise(COMPARED)
		var lines := []
		for p in hb()["samples"]:
			lines.append("• " + ground_profile(str(p)))
		var body := "LOCAL GROUND\n%s\n\nFOUNDATION LINES (30 profiles)\n• Dewfan (Cerafolia roris) — tolerates salts to 3.4%%, drinks dew, folds against glare. VIABLE.\n• Shelterbrush (Stratofrutex lenis) — salts to 2.8%%, needs damp ground, grows in wind-breaking layers. VIABLE where moist.\n• Veilbloom (Campanula velata) — rare. Needs shelter and steady water. VIABLE only with care.\n• Glass reed, ochre moss, cold clover and 24 more — NOT VIABLE (salts, cold or dry).\n\nSeed for both starters is in the bank. Germinate them here in the lab before they go outside." % "\n".join(lines)
		GameState.add_journal("reading_foundation", "reading", "Foundation comparison", body)
		say("SATO", "Two candidates. Dewfan first, it's the tough one. Then Shelterbrush. Pick their patches with care.", "earth")
		Mission.autosave_requested.emit("compare")
		return {"ok": true, "anim": "tool", "message": ["GROUND vs FOUNDATION PROFILES", body]}
	if f(COMPARED) and not f(STARTER_SOWN):
		_raise(STARTER_SOWN)
		hb()["starter_ready_at"] = GameState.clock() + GERM_MINUTES
		Habitat.changed.emit()
		say("VESTA", "Dewfan and Shelterbrush seeds in the germination trays. Lamp on, mist on. About %d minutes." % int(GERM_MINUTES))
		Mission.autosave_requested.emit("sow_starters")
		return {"ok": true, "anim": "tool", "info": "Starter seeds sown in two germination trays under the lab lamp."}
	if germinating():
		return {"ok": true, "info": "Germination trays: %d%%. Tiny hooks of green are pushing up through the soil." % int(germ_progress() * 100.0)}
	if f(STARTER_SOWN) and not f(STARTERS_TAKEN):
		_raise(STARTERS_TAKEN)
		Habitat.changed.emit()
		say("E-1", "Two trays of very small plants. I will drive gently.", "explorer")
		Mission.autosave_requested.emit("take_starters")
		return {"ok": true, "anim": "happy", "info": "Seedling trays stowed in E-1's carrier: Dewfan and Shelterbrush, ready to plant at the shore."}
	if f(VERIFIED):
		var t := tray()
		if str(t["k"]) == "":
			# The player picks the species in the lab's catalogue; tests may ask for the
			# suggested one directly.
			var k := str(args.get("species", ""))
			if k == "" and bool(args.get("auto", false)):
				k = next_tray_species()
			if k == "":
				return {"ok": true, "ui": "pick_tray"}
			if not k in tray_choices():
				return {"ok": false, "reason": "%s does not grow in the nursery tray." % Habitat.species_name(k)}
			t["k"] = k
			t["ready"] = GameState.clock() + grow_minutes(k)
			t["taken"] = false
			t["pot"] = ""
			Habitat.changed.emit()
			if potted(k):
				say("VESTA", "%s seed in a sapling pot under the lab lamp. Trees take longer: about %d hours." % [Habitat.species_name(k), int(round(grow_minutes(k) / 60.0))])
				Mission.autosave_requested.emit("sow_tray")
				return {"ok": true, "anim": "tool", "info": "Sapling pot sown: %s. About %d hours under the lamp. %s" % [Habitat.species_name(k), int(round(grow_minutes(k) / 60.0)), _species_note(k)]}
			say("VESTA", "%s seed in a nursery tray. Lamp on, mist on. About %d minutes." % [Habitat.species_name(k), int(GERM_MINUTES)])
			Mission.autosave_requested.emit("sow_tray")
			return {"ok": true, "anim": "tool", "info": "Nursery tray sown: %s. %s" % [Habitat.species_name(k), _species_note(k)]}
		if tray_growing():
			return {"ok": true, "info": "Nursery tray: %s, %d%%." % [Habitat.species_name(str(t["k"])), int(tray_progress() * 100.0)]}
		if potted(str(t["k"])) and not bool(t["taken"]):
			if tree_pot() == "":
				t["pot"] = "pad"
				Habitat.changed.emit()
				say("VESTA", "%s sapling potted. Pot on the conveyor to the cargo pad by the ramp." % Habitat.species_name(str(t["k"])))
				Mission.autosave_requested.emit("pot_tree")
				return {"ok": true, "anim": "tool", "info": "%s sapling potted. The pot rides the conveyor down to the cargo pad; R-2 carries it from there." % Habitat.species_name(str(t["k"]))}
			return {"ok": true, "info": "The %s pot waits on the cargo pad by the ramp. Bring R-2 there." % Habitat.species_name(str(t["k"]))}
		if not bool(t["taken"]):
			t["taken"] = true
			Habitat.changed.emit()
			Mission.autosave_requested.emit("take_tray")
			return {"ok": true, "anim": "happy", "info": "%s seedlings stowed in E-1's carrier. Plant them at a survey flag." % Habitat.species_name(str(t["k"]))}
		return {"ok": true, "info": "You are carrying %s seedlings. Plant them at a survey flag." % Habitat.species_name(str(t["k"]))}
	if samples_taken() > 0 and not f(COMPARED):
		return {"ok": true, "info": "One ground sample in the analyser. The comparison needs two, from different patches."}
	if f(COMPARED):
		return {"ok": true, "ui": "catalogue"}  # nothing to do at the bench: browse the plants
	return {"ok": true, "info": "Laboratory. Ground samples: %d. %s" % [samples_taken(),
		"Foundation comparison done: Dewfan and Shelterbrush viable, Veilbloom with care." if f(COMPARED) else "Analysers waiting."]}


func _grow_tray() -> Dictionary:
	if f(GREENHOUSE) and not f(SOWN):
		veil()["stage"] = "growing"
		veil()["grow"] = 0.0
		_raise(SOWN)
		var eta := Habitat.next_morning(GameState.clock())
		Habitat.rover()["state"] = "scheduled"
		Habitat.rover()["eta"] = eta
		say("VESTA", "Veilbloom seed sown in the nursery tray. Grow lamps to full.")
		say("VOSS", "And news from here: your rover is on the next launch window. It lands beside the ship at %s. The terminal can rest you until morning." % GameState.clock_text(eta), "earth")
		Habitat.changed.emit()
		Mission.autosave_requested.emit("sown")
		return {"ok": true, "anim": "tool", "info": "One Veilbloom seed sown. It needs about %d hours under the lamps." % int(Habitat.VEIL_GROW_MINUTES / 60.0)}
	if str(veil()["stage"]) == "ready":
		veil()["stage"] = "potted"
		_raise(POTTED)
		say("VESTA", "Veilbloom potted with conditioned soil. Pot sent to the cargo pad by the ramp.")
		Habitat.changed.emit()
		Mission.autosave_requested.emit("potted")
		return {"ok": true, "anim": "tool", "info": "Potted for transplant. The pot rides the ship's conveyor to the cargo pad beside the ramp."}
	return {"ok": true, "info": _veil_text()}


func _manifold() -> Dictionary:
	if not f(MANIFOLD_MARK):
		_raise(MANIFOLD_MARK)
		Works.queue("install_manifold", Habitat.MANIFOLD + Vector2(-3.0, -2.0), Works.MANIFOLD_COST)
		say("VESTA", "Work order queued: install the drip manifold and the feed line to the ship.")
		Mission.autosave_requested.emit("manifold_mark")
		return {"ok": true, "anim": "tool", "info": "Manifold marker planted. %s will trench, fit the manifold and lay the feed line." % Mission.HEAVY_SERIAL}
	if not f(MANIFOLD):
		var j := Works.find_job("install_manifold", true)
		return {"ok": true, "info": "Drip manifold: %s." % (Works.job_status(j) if not j.is_empty() else "queued")}
	if Habitat.restore_manifold():
		_raise(RESTORED)
		fx.emit("bleed", ground(Habitat.MANIFOLD))
		say("E-1", "Hiss... gurgle. The air is out. The drip lines are ticking again.", "explorer")
		Mission.autosave_requested.emit("restored")
		return {"ok": true, "anim": "tool", "info": "Air bled from the manifold. Pressure back on every branch."}
	return {"ok": true, "info": "\n".join(irrigation_lines())}


func irrigation_lines() -> Array:
	var out := []
	var al := Habitat.allocation()
	var state := "running" if Habitat.manifold_ok() else ("STOPPED — air in the manifold" if fault() == "airlock" else "off")
	out.append("Drip manifold: %s. Capacity %.1f L/min, asked %.1f L/min%s." % [state, Habitat.CAPACITY, Habitat.total_demand(),
		" — OVER CAPACITY, shared by priority" if Habitat.over_capacity() else ""])
	out.append("Ship feed line: %.1f L/min%s." % [Habitat.GREENHOUSE_DRAW, "" if Habitat.greenhouse_fed() else " (no flow)"])
	if Works.lake() < Works.LAKE_TARGET * 0.6:
		out.append("WARNING: the lake is low (%.0f m³)%s. The shore dries out without it." % [Works.lake(), "" if Works.pump_on() else ": the lake pump is off"])
	for p in Habitat.PATCH_ORDER:
		if Habitat.has_branch(p):
			var b: Dictionary = Habitat.branches()[p]
			var a: Array = al.get(p, [0.0, 0.0])
			out.append("%s: %s, priority %s, %.1f of %.1f L/min." % [Habitat.patch_name(p), "open" if bool(b["on"]) else "CLOSED",
				["", "low", "normal", "high"][int(b["prio"])], float(a[0]), float(a[1])])
	return out


func _rover() -> Dictionary:
	var r := Habitat.rover()
	if rover_state() == "landed":
		r["state"] = "active"
		r["follow"] = true
		_raise(ROVER_ACTIVE)
		fx.emit("unpack", ground(Habitat.LANDING))
		say("VESTA", "Rover R-2 unpacked. Follow mode on: it keeps a few metres behind you. Its arm loads cargo at the pad by the ramp and sets it down where you plant.")
		say("E-1", "Hello, rover. You are smaller than the big one and bigger than me. You can be the middle one.", "explorer")
		say("VESTA", "The pod still holds supply crates. R-2's arm can lift them out ([E] at the pod) when you have a moment.")
		GameState.add_journal("note_rover", "note", "Special delivery",
			"A pod fell out of the morning sky on a big striped parachute and landed beside the ship. Inside: a rover with six fat wheels and a flat back for carrying things. It follows me. I keep turning round to check. It is still there.")
		Mission.autosave_requested.emit("rover")
		return {"ok": true, "anim": "happy", "info": "Rover unpacked. It follows you; press [E] beside it to make it wait."}
	r["follow"] = not bool(r["follow"])
	r["goto"] = []
	Habitat.changed.emit()
	var cargo := " Carrying: Veilbloom pot." if str(r["cargo"]) == "veil" else (" Carrying: %s sapling pot." % Habitat.species_name(str(tray()["k"])) if str(r["cargo"]) == "tree" else " Cargo bed empty.")
	return {"ok": true, "info": ("Rover following." if bool(r["follow"]) else "Rover waiting here.") + cargo}


## The landing pod after R-2 is out: "full" (three supply crates inside), "loaded" (on R-2),
## "empty", "gone" (cut up by the heavy unit for metal).
func pod_state() -> String:
	return str(Habitat.rover().get("pod", "full"))


func _pod() -> Dictionary:
	var r := Habitat.rover()
	match pod_state():
		"full":
			if not Habitat.rover_near(Habitat.LANDING, 7.0):
				return {"ok": false, "reason": "Bring R-2 beside the pod: its arm lifts the crates out."}
			if str(r["cargo"]) != "" or parts_in("rover") > 0 or Chapter4.rover_ore() > 0:
				return {"ok": false, "reason": "R-2's bed is full. Unload it at the cargo pad first."}
			r["pod"] = "loaded"
			_rover_come_along()
			fx.emit("crate_load", ground(Habitat.LANDING))
			Habitat.changed.emit()
			say("VESTA", "Three supply crates were packed under the rover. R-2 has them on its bed: take them to the cargo pad.")
			Mission.autosave_requested.emit("pod_load")
			return {"ok": true, "anim": "tool", "info": "R-2's arm reaches into the pod and lifts out three supply crates."}
		"loaded":
			return {"ok": true, "info": "The crates are on R-2. Lead it to the cargo pad by the ramp and unload there."}
		"empty":
			if Works.has_open("salvage_pod"):
				return {"ok": true, "info": "Landing pod: %s." % Works.job_status(Works.find_job("salvage_pod"))}
			if not bool(Works.robot()["awake"]):
				return {"ok": false, "reason": "The heavy unit is needed to cut the pod up."}
			Works.queue("salvage_pod", Habitat.LANDING + Vector2(-3.4, 0.0), {})
			say("VESTA", "Work order queued: %s cuts up the empty pod and stacks the panels for the workshop." % Mission.HEAVY_SERIAL)
			return {"ok": true, "anim": "tool", "info": "Pod marked for salvage."}
	return {"ok": false, "reason": "Nothing to do here."}


func _relay() -> Dictionary:
	if not f(RELAY_MARK):
		_raise(RELAY_MARK)
		Works.queue("install_relay", Habitat.RELAY + Vector2(-2.5, -2.0), Works.RELAY_COST)
		say("VESTA", "Work order queued: lay the relay line from the manifold out to the far beds.")
		Habitat.changed.emit()
		Mission.autosave_requested.emit("relay_mark")
		return {"ok": true, "anim": "tool", "info": "Relay marker planted. %s will trench the line and fit the relay pump." % Mission.HEAVY_SERIAL}
	if not f(RELAY):
		var j := Works.find_job("install_relay", true)
		return {"ok": true, "info": "Relay line: %s." % (Works.job_status(j) if not j.is_empty() else "queued")}
	var fl := Habitat.relay_flow()
	return {"ok": true, "info": "Relay line: %s. Carries up to %.1f L/min; the far beds get %.1f of the %.1f they ask." % [
		"running" if Habitat.relay_ok() else "no flow (the manifold is down)", Habitat.RELAY_CAP, float(fl[0]), float(fl[1])]}


func _loader() -> Dictionary:
	if parts_in("rover") > 0 and not (f(POTTED) and not f(LOADED)):
		var n := 0
		for k in PART_ORDER:
			if part_state(k) == "rover":
				parts()[k] = "delivered"
				n += 1
		fx.emit("part_unload", ground(Habitat.LOADER))
		Habitat.changed.emit()
		say("VESTA", "Parts on the conveyor to the workshop. Salvage them at the work area.")
		Mission.autosave_requested.emit("parts_unload")
		return {"ok": true, "anim": "tool", "info": "R-2 unloads %d ship part%s; the conveyor takes them up to the workshop." % [n, "" if n == 1 else "s"]}
	if pod_state() == "loaded" and not (f(POTTED) and not f(LOADED)):
		Habitat.rover()["pod"] = "empty"
		Works.add_items(POD_SUPPLIES)
		fx.emit("crate_unload", ground(Habitat.LOADER))
		Habitat.changed.emit()
		say("VESTA", "Supply crates in the hold: structural alloy ×2, pipe polymer ×2, control boards ×1. The empty pod can be cut up for metal.")
		GameState.add_journal("note_pod", "note", "Crates from the Meridian",
			"The pod was not empty after all. Three crates under the rover, strapped down: metal, plastic, boards. R-2 lifted them out one at a time and did not drop any. I clapped. It cannot hear clapping.")
		Mission.autosave_requested.emit("pod_unload")
		return {"ok": true, "anim": "tool", "info": "R-2's arm sets the crates on the conveyor; the stock goes to the hold."}
	if f(POTTED) and not f(LOADED):
		Habitat.rover()["cargo"] = "veil"
		veil()["stage"] = "loaded"
		_raise(LOADED)
		fx.emit("load", ground(Habitat.LOADER))
		say("VESTA", "Veilbloom loaded on the rover. Choose its site: sheltered, damp ground.")
		Mission.autosave_requested.emit("loaded")
		return {"ok": true, "anim": "tool", "info": "The rover's arm lifts the pot onto its bed."}
	if tree_pot() == "pad":
		if str(Habitat.rover()["cargo"]) != "":
			return {"ok": false, "reason": "R-2's bed is full. Plant or unload what it carries first."}
		var t := tray()
		t["pot"] = "rover"
		t["taken"] = true
		Habitat.rover()["cargo"] = "tree"
		fx.emit("load", ground(Habitat.LOADER))
		Habitat.changed.emit()
		say("E-1", "R-2 has the %s. I lead, it follows. Slowly." % Habitat.species_name(str(t["k"])), "explorer")
		Mission.autosave_requested.emit("load_tree")
		return {"ok": true, "anim": "tool", "info": "R-2's arm lifts the %s pot onto its bed. Lead it to the planting spot; plant with R-2 beside you." % Habitat.species_name(str(t["k"]))}
	return {"ok": true, "info": "Cargo pad beside the ramp. The ship's conveyor rolls cargo down to it; the rover's arm picks it up."}


# ---------------------------------------------------------------- dialogue

func _pending_dialogue() -> String:
	if not f(BRIEF):
		return "ch3_brief"
	if f(WATERED) and not f(IRR_TALK):
		return "ch3_irrigation"
	if f(SURVEYED) and not f(VERIFIED):
		return "ch3_verify"
	if "saltcress" in planted_out() and not f(FAR_TALK):
		return "ch3_far"
	if f(FINAL) and not f(CH3):
		return "ch3_final"
	return ""


func _lines(id: String) -> Array:
	match id:
		"ch3_brief":
			return BRIEF_LINES
		"ch3_irrigation":
			return IRRIGATION_LINES
		"ch3_verify":
			return VERIFY_LINES
		"ch3_far":
			return FAR_LINES
		"ch3_final":
			return FINAL_LINES
	return []


func handles_dialogue(id: String) -> bool:
	return id in ["ch3_brief", "ch3_irrigation", "ch3_verify", "ch3_far", "ch3_final"]


func complete_dialogue(id: String) -> void:
	var transcript := ""
	for l in _lines(id):
		transcript += "%s: %s\n" % [Mission.NAMES.get(l["speaker"], l["speaker"]), l["text"]]
	match id:
		"ch3_brief":
			if not _raise(BRIEF):
				return
			GameState.data["chapter"] = 3
			Habitat.take_survey()
			Works.w()["water"]["auto"] = true
			say("VESTA", "Lake pump set to automatic top-up: it restarts itself when the lake runs low.")
			GameState.add_journal("radio_ch3_brief", "radio", "Meridian: something green", transcript.strip_edges())
			Mission.toast.emit("Survey flags staked around the lake. Take two ground samples.", "info")
		"ch3_irrigation":
			if not _raise(IRR_TALK):
				return
			GameState.add_journal("radio_ch3_irrigation", "radio", "Meridian: leave it running", transcript.strip_edges())
			Mission.toast.emit("Mark the drip manifold site at the lake shore.", "info")
		"ch3_verify":
			if not _raise(VERIFIED):
				return
			unlocked().append("saltcress")
			GameState.add_journal("radio_ch3_verify", "radio", "Meridian: shore habitat verified", transcript.strip_edges())
			Weather.schedule(90.0)
			Mission.toast.emit("New seed line: Saltcress. Sow it in a nursery tray in the lab.", "info")
		"ch3_far":
			if not _raise(FAR_TALK):
				return
			unlocked().append("glowmoss")
			GameState.add_journal("radio_ch3_far", "radio", "Meridian: further out", transcript.strip_edges())
			Habitat.changed.emit()
			Mission.toast.emit("Two new survey flags out east. Mark the relay site; new seed line: Glowmoss.", "info")
		"ch3_final":
			if not _raise(CH3):
				return
			GameState.add_journal("radio_ch3_final", "radio", "Meridian: the valley is green", transcript.strip_edges())
			GameState.add_journal("expedition_note_3", "note", "Expedition note 3 — Something green",
				"Water: the lake, drip lines along its shore and a relay line out to the far beds.\nGround: salty, but it holds water where the plants shade it.\nLife: Dewfan, Shelterbrush, Saltcress and Glowmoss, planted by me, and plenty that nobody planted. One Veilbloom, which stays where it is.\nCompanions: the big one, and now a rover. Still no names. I am working on it.\nNext: under the ground. The big broken machine in the garage keeps looking at me.")
			Mission.chapter_completed.emit(3)
	Mission.autosave_requested.emit(id)


# ---------------------------------------------------------------- job hooks

func on_job_started(j: Dictionary) -> void:
	if str(j["kind"]) == "install_relay":
		say("VESTA", "%s heading east: trenching the relay line." % Mission.HEAVY_SERIAL)
	if str(j["kind"]) == "install_manifold":
		say("VESTA", "%s at the lake shore: trenching for the manifold." % Mission.HEAVY_SERIAL)


func on_job_done(j: Dictionary) -> void:
	if str(j["kind"]) == "salvage_pod":
		Habitat.rover()["pod"] = "gone"
		Works.add_items(POD_SALVAGE)
		say("VESTA", "Pod cut up: structural alloy ×2 and pipe polymer ×1 into stock. The parachute is folded away.")
		Habitat.changed.emit()
		return
	if str(j["kind"]) == "install_relay":
		hb()["relay"] = true
		if _raise(RELAY):
			say("VESTA", "Relay line online: %.1f litres a minute out to the far beds. Run drip tape from it at their survey flags." % Habitat.RELAY_CAP)
			say("E-1", "A long straw for the far beds. I hope they are thirsty.", "explorer")
		Habitat.changed.emit()
		return
	if str(j["kind"]) != "install_manifold":
		return
	hb()["manifold"] = true
	if _raise(MANIFOLD):
		_raise(GREENHOUSE)
		say("VESTA", "Drip manifold online, five litres a minute. Feed line connected: the ship tank is filling. Grow room unsealed.")
		say("E-1", "Water inside the ship. On purpose this time.", "explorer")
	Habitat.changed.emit()


# ------------------------------------------------------------ state checks

func _check() -> void:
	if not GameState.active or not f(BRIEF):
		return
	if f(RARE) and not f(PARTS_TALK) and _raise(PARTS_TALK):
		say("VESTA", "R-2's bed is free. Side task, when you have time: five pieces of the ship were thrown clear in the landing. They are too heavy for you, not for R-2. Salvaged, they are good material.")
		GameState.add_journal("note_ship_parts", "note", "Pieces of us",
			"VESTA's debris log says five pieces of the ship landed out in the valley: a hull plate, a landing strut, radiator fins, the navigation pod and the avionics core casing. South, south-west, east and north of the ship. R-2 can carry them home to the cargo pad; the workshop can strip them.\nThe map marks each one once I have seen it. [Q] near one reads it.")
	if not f(BRANCHES) and f(MANIFOLD):
		var all := starter_sites().size() == 2
		for k in starter_sites():
			if not Habitat.has_branch(str(starter_sites()[k])):
				all = false
		if all and _raise(BRANCHES):
			say("VESTA", "Drip branches connected. The seedlings no longer depend on the canister.")
	if f(RELAY) and not f(FAR_BRANCHES) and far_branches().size() >= FAR_NEEDED and _raise(FAR_BRANCHES):
		say("VESTA", "Drip branches on %d far beds. The relay shares its water between them by priority." % far_branches().size())
	if f(FAR_BRANCHES) and "glowmoss" in planted_out() and not f(GOAL_MET) and Habitat.greenery_percent() >= Habitat.GOAL:
		if _raise(GOAL_MET):
			say("VESTA", "Greenery at %.0f%% of the survey ground. The Meridian's target is met. They want a final survey: every green bed, by daylight." % Habitat.greenery_percent())
			say("E-1", "Forty percent. That sounds small. It does not look small.", "explorer")
			Mission.autosave_requested.emit("goal")
	if not f(SPREAD) and not (hb()["spread"] as Array).is_empty():
		if _raise(SPREAD):
			var sp := spread_patch()
			var k := str((hb()["spread"] as Array)[0][1])
			say("VESTA", "Survey flag %s reports new growth: %s. Not planted by E-1." % [Habitat.patch_name(sp), Habitat.species_name(k)])
			say("E-1", "Nobody planted that. It planted itself!", "explorer")
			Mission.autosave_requested.emit("spread")


func _on_flag(flag: String) -> void:
	if flag == ROVER_LANDED:
		say("VESTA", "Landing pod down north-east of the ramp. Rover R-2 inside, intact.")
		Mission.effect.emit("pod_landed")
		Mission.autosave_requested.emit("rover_landed")


## Q-scan hook: readings of the nearest survey flag; surveying the first spread.
func on_scan(origin: Vector3, scene: String) -> String:
	if scene != "exterior" or not f(BRIEF):
		return ""
	if f(PARTS_TALK):
		for k in PART_ORDER:
			if part_state(k) == "field" and Vector2(origin.x, origin.z).distance_to(PARTS[k]["pos"]) < 8.0:
				return "%s from the ship, about %d kg. R-2 can lift it." % [PARTS[k]["name"], 140 + 30 * PART_ORDER.find(k)]
	var near: Array = Habitat.nearest_patch(Vector2(origin.x, origin.z))
	if float(near[1]) > 9.0:
		return ""
	var p := str(near[0])
	if f(SPREAD) and not f(SURVEYED) and p == spread_patch():
		_survey(p)
	if _final_read(p):
		return Habitat.reading(p) + " Logged for the final survey (%d left)." % final_left().size()
	return Habitat.reading(p)


func _survey(p: String) -> void:
	if not _raise(SURVEYED):
		return
	GameState.add_journal("reading_spread", "reading", "First spread: %s" % Habitat.patch_name(p),
		Habitat.reading(p) + "\n\nFirst survey comparison:\n" + "\n".join(Habitat.compare_lines(hb()["survey"])))
	say("E-1", "Logged. The terminal can send it to the Meridian.", "explorer")
	Mission.autosave_requested.emit("surveyed")


## Reading the flag of the spread patch with [E] also counts as surveying it.
func after_patch_read(p: String) -> void:
	if f(SPREAD) and not f(SURVEYED) and p == spread_patch():
		_survey(p)
	_final_read(p)


func scan_env() -> String:
	if not f(BRIEF):
		return ""
	return "Greenery %.0f m² in %d beds: %.0f%% of the survey ground (goal %.0f%%)." % [Habitat.greenery_area(), Habitat.living_patches(), Habitat.greenery_percent(), Habitat.GOAL]


# ---------------------------------------------------------------------- map

func map_markers() -> Array:
	var m := []
	if not f(BRIEF):
		return m
	for p in Habitat.visible_patches():
		var q := Habitat.patch_pos(p)
		m.append({"pos": Vector3(q.x, 0, q.y), "label": Habitat.patch_name(p), "kind": "patch", "exact": true, "patch": p})
	if f(FAR_TALK):
		m.append({"pos": Vector3(Habitat.RELAY.x, 0, Habitat.RELAY.y), "label": "Relay line" + ("" if f(RELAY) else " (site)"), "kind": "target", "exact": true})
	if f(PARTS_TALK):
		for k in PART_ORDER:
			if part_state(k) == "field":
				var pq: Vector2 = PARTS[k]["pos"]
				m.append({"pos": Vector3(pq.x, 0, pq.y), "label": str(PARTS[k]["name"]), "kind": "clue", "exact": true})
	if f(IRR_TALK):
		m.append({"pos": Vector3(Habitat.MANIFOLD.x, 0, Habitat.MANIFOLD.y), "label": "Drip manifold" + ("" if f(MANIFOLD) else " (site)"), "kind": "target", "exact": true})
	if rover_state() in ["landed", "active"]:
		var rp := Habitat.rover_pos()
		m.append({"pos": Vector3(rp.x, 0, rp.y), "label": "Rover R-2", "kind": "rover", "exact": true})
	return m


# ------------------------------------------------------- side task: ship parts

func parts() -> Dictionary:
	return hb()["parts"]


func part_state(k: String) -> String:
	return str(parts().get(k, "field"))


func parts_in(state: String) -> int:
	var n := 0
	for k in PART_ORDER:
		if part_state(k) == state:
			n += 1
	return n


func _next_delivered() -> String:
	for k in PART_ORDER:
		if part_state(k) == "delivered":
			return k
	return PART_ORDER[0]


## [R] anywhere outside: R-2 follows E-1, or waits where it is. Inside the ship it only
## reports where it is.
func call_rover(outside: bool) -> String:
	var r := Habitat.rover()
	if str(r.get("state", "")) != "active":
		return ""
	if Weather.rover_sheltering():
		return "R-2 is on its storm drill (garage). It comes back by itself after the storm."
	if not outside:
		return "R-2 is outside%s. [R] outside calls it." % (" in its bay" if rover_parked() else "")
	r["goto"] = []
	r["follow"] = not bool(r["follow"])
	Habitat.changed.emit()
	if bool(r["follow"]):
		return "R-2: following you."
	return "R-2: waiting here. [R] calls it again."


## After its arm has loaded something, R-2 comes along: the load is going home.
func _rover_come_along() -> void:
	var r := Habitat.rover()
	r["follow"] = true
	r["goto"] = []


func _load_part(k: String) -> Dictionary:
	_rover_come_along()
	parts()[k] = "rover"
	fx.emit("part_load", ground(PARTS[k]["pos"]))
	Habitat.changed.emit()
	if parts_in("rover") + parts_in("delivered") + parts_in("salvaged") == 1:
		say("E-1", "Up it goes. Good rover. Now home, to the cargo pad.", "explorer")
	Mission.autosave_requested.emit("part_load")
	return {"ok": true, "anim": "tool", "info": "R-2's arm lifts the %s onto its bed. Unload it at the cargo pad by the ramp." % str(PARTS[k]["name"]).to_lower()}


func _salvage_part() -> Dictionary:
	var k := _next_delivered()
	parts()[k] = "salvaged"
	var got: Dictionary = PARTS[k]["yield"]
	Works.add_items(got)
	GameState.advance_clock(10.0)
	var names := []
	for it in got:
		names.append("%s ×%d" % [Works.item_name(it), int(got[it])])
	GameState.add_journal("note_part_%s" % k, "note", str(PARTS[k]["name"]), str(PARTS[k]["note"]))
	if parts_in("salvaged") == PART_ORDER.size() and _raise(PARTS_DONE):
		say("VESTA", "All five pieces salvaged. I have set the avionics core frame aside in the garage, beside the MX-3.")
		say("E-1", "Every piece of us that fell off is home again. In a different shape.", "explorer")
	Habitat.changed.emit()
	Mission.autosave_requested.emit("salvage_part")
	return {"ok": true, "anim": "tool", "info": "Salvaged the %s: %s into ship storage." % [str(PARTS[k]["name"]).to_lower(), ", ".join(names)]}


# -------------------------------------------------------------------- dev

## Development shortcut: Chapter 3 done, with a green shore, far beds on the relay, an
## active rover in its bay and every ship part salvaged. Only reachable with --dev and tests.
func dev_complete() -> void:
	for fl in [BRIEF, SAMPLES, COMPARED, STARTER_SOWN, STARTERS_TAKEN, PLANTED, WATERED, IRR_TALK, MANIFOLD_MARK, MANIFOLD,
			BRANCHES, GREENHOUSE, SOWN, ROVER_LANDED, ROVER_ACTIVE, VEIL_READY, POTTED, LOADED, RARE, FAILED, RESTORED, SPREAD,
			SURVEYED, VERIFIED, FAR_TALK, RELAY_MARK, RELAY, FAR_BRANCHES, GOAL_MET, FINAL, PARTS_TALK, PARTS_DONE, CH3]:
		GameState.set_flag(fl)
	GameState.data["chapter"] = 3
	var d := hb()
	d["manifold"] = true
	d["relay"] = true
	d["fault"] = ""
	var r: Dictionary = d["rover"]
	r["state"] = "active"
	r["follow"] = false
	r["cargo"] = ""
	r["x"] = Habitat.ROVER_PARK.x
	r["z"] = Habitat.ROVER_PARK.y
	r["yaw"] = PI
	d["veil"] = {"stage": "planted", "grow": 1.0, "patch": "lee"}
	d["unlocked"] = ["saltcress", "glowmoss"]
	d["planted_out"] = ["saltcress", "glowmoss"]
	var beds := {"inlet": ["dewfan", 0.5], "north": ["dewfan", 0.4], "west": ["brush", 0.4], "south": ["dewfan", 0.45],
		"lee": ["veil", 0.15], "east": ["saltcress", 0.4], "fan": ["saltcress", 0.35], "rim": ["glowmoss", 0.4], "dunes": ["saltcress", 0.3]}
	for p in beds:
		Habitat.add_plant(p, str(beds[p][0]), "nursery", float(beds[p][1]))
		Habitat.connect_branch(p)
	for k in PART_ORDER:
		parts()[k] = "salvaged"
	for k in PART_ORDER:
		Works.add_items(PARTS[k]["yield"])
	Habitat.changed.emit()
	Works.changed.emit()

