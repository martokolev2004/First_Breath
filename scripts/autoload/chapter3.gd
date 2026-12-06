extends Node
## Mission service for Chapter 3 "Something Green". Mission delegates to this once
## Chapter 2 is complete. Like the earlier chapters every step depends on real state:
## samples taken, plants that are actually alive in the Habitat simulation, the drip
## manifold job, the greenhouse specimen and the delivered rover.

signal fx(kind: String, pos: Vector3)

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

const SAMPLES_NEEDED := 2
const STARTERS := ["dewfan", "brush"]
## Starter seeds germinate in the lab before they go outside.
const STARTER_SOWN := "ch3_starters_sown"
const STARTERS_TAKEN := "ch3_starters_taken"
const GERM_MINUTES := 45.0

var BRIEF_LINES := [
	{"speaker": "VESTA", "kind": "computer", "text": "Earth channel open. A new participant on the line: botany desk."},
	{"speaker": "SATO", "kind": "earth", "text": "E-1, Mei Sato, botany. Tomas says you made a lake. My turn now: we want something growing on its shore."},
	{"speaker": "SATO", "kind": "earth", "text": "Your seed bank holds thirty Earth foundation lines: tough, slow plants, bred for places like yours. I don't know which of them your ground will accept. Nobody does yet."},
	{"speaker": "SATO", "kind": "earth", "text": "So first, the ground. I've had VESTA stake seven survey flags around the lake. Take ground samples at two of them, different ones, and run them against the foundation profiles in the lab."},
	{"speaker": "ODUYA", "kind": "earth", "text": "Each flag reads its own moisture, wind and glare. They are not the same. The shore that looks best is not always the shore that is best."},
	{"speaker": "VOSS", "kind": "earth", "text": "And the grow room stays sealed until there's water piped to the ship. That comes later, with irrigation."},
	{"speaker": "E-1", "kind": "explorer", "text": "[soft whirr] Dirt first, then plants. I am very good at dirt."},
]

var IRRIGATION_LINES := [
	{"speaker": "VESTA", "kind": "computer", "text": "Earth channel open. Transmitting shore telemetry: two seedlings, both watered."},
	{"speaker": "SATO", "kind": "earth", "text": "They're up! Now the hard part. They can't depend on you and a canister forever. Let's leave it running."},
	{"speaker": "VOSS", "kind": "earth", "text": "Mark a site at the lake shore for a drip manifold; your heavy unit fits it. It needs two pipe polymer and a control board. Then connect a drip branch at each patch you want watered."},
	{"speaker": "VOSS", "kind": "earth", "text": "The manifold also runs a feed line to the ship's tank. Water in the tank means the grow room opens."},
	{"speaker": "ODUYA", "kind": "earth", "text": "Mind the numbers: the manifold gives five litres a minute. Small plants drink little. Big plants drink a lot. When the branches ask for more than that, they share it, by the priorities you set."},
	{"speaker": "SATO", "kind": "earth", "text": "And in the grow room: one Veilbloom seed. It is rare, fussy and beautiful. Raise it inside, then give it a home outside. Choose that home well; it will not move again."},
	{"speaker": "E-1", "kind": "explorer", "text": "A fussy one. I will be very gentle."},
]

var VERIFY_LINES := [
	{"speaker": "VESTA", "kind": "computer", "text": "Earth channel open. Uploading the shore survey and the first-survey comparison."},
	{"speaker": "SATO", "kind": "earth", "text": "...it spread. You planted two, and the shore did the rest, where the ground allowed it. That is exactly what we hoped for and never quite expect."},
	{"speaker": "ODUYA", "kind": "earth", "text": "Moisture holds better under the Dewfan. The Shelterbrush takes the edge off the wind. The lake has a margin now."},
	{"speaker": "VOSS", "kind": "earth", "text": "And the rover works. Good. You'll want it, because the next part of the plan goes further out."},
	{"speaker": "E-1", "kind": "explorer", "text": "[happy chirps] Green. Small, but green. I keep driving past it to look."},
	{"speaker": "VESTA", "kind": "computer", "text": "Log updated. Shore habitat: established."},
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
	if fault() == "airlock":
		return {"title": "Irrigation stopped: restore the manifold", "scene": "exterior", "target": ground(Habitat.MANIFOLD), "marker": true,
			"hint": "Air in the drip manifold: no branch gets water. Bleed and restart it at the lake with [E]. Dry plants hold for about %d min (%s difficulty), then start losing cover." % [
				int(Habitat.window()), str(GameState.data.get("difficulty", "standard"))]}
	if not f(BRIEF):
		return {"title": "Report to Earth", "scene": "interior", "target": ShipLayout.TERMINAL, "marker": true,
			"hint": "Earth has a botanist on the line. Use the main terminal."}
	if samples_taken() < SAMPLES_NEEDED:
		var best := ""
		var bd := INF
		for p in Habitat.PATCH_ORDER:
			if not sampled(p) and player_xz().distance_to(Habitat.patch_pos(p)) < bd:
				bd = player_xz().distance_to(Habitat.patch_pos(p))
				best = p
		return {"title": "Take ground samples at the shore (%d of %d)" % [samples_taken(), SAMPLES_NEEDED], "scene": "exterior",
			"target": ground(Habitat.patch_pos(best)), "marker": samples_taken() == 0,
			"hint": "Seven green survey flags stand around the lake. Each reads moisture, wind and glare. Sample two different ones with [E]."}
	if not f(COMPARED):
		return {"title": "Compare the samples in the lab", "scene": "interior", "target": ShipLayout.LAB, "marker": true,
			"hint": "The laboratory runs the ground samples against Earth's foundation profiles."}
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
		return {"title": "Report to Earth", "scene": "interior", "target": ShipLayout.TERMINAL, "marker": true,
			"hint": "Both seedlings are in the ground and watered. Tell Earth from the main terminal."}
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
			"hint": "Earth's rover lands beside the ship in the next window. The main terminal can rest you until morning; the plants and the Veilbloom keep growing."}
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
	if not f(CH3):
		return {"title": "Report the survey to Earth", "scene": "interior", "target": ShipLayout.TERMINAL, "marker": true,
			"hint": "Send the first-survey comparison from the main terminal."}
	return {"title": "Chapter 3 complete", "scene": "", "hint": "The shore is green. Chapter 4 is not built yet; tend the shore and explore Ship Valley freely."}


func _species_at(p: String) -> String:
	for k in Habitat.plants_in(p):
		return str(k)
	return ""


# ------------------------------------------------------------------ prompts

func handles(id: String) -> bool:
	if not f(BRIEF) and id != "terminal":
		return false
	if id.begins_with("patch_"):
		return Habitat.PATCHES.has(id.substr(6))
	return id in ["terminal", "lab", "grow_room", "seed_bank", "grow_tray", "lake_shore", "manifold", "rover", "loader", "rover_bay"]


## What [E] does at a survey flag right now.
func patch_action(p: String) -> String:
	if samples_taken() < SAMPLES_NEEDED and not sampled(p):
		return "sample"
	if f(STARTERS_TAKEN) and next_starter() != "":
		return "plant"
	if p in unwatered_sites():
		return "water"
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
		return "Survey flag: %s" % nm
	match id:
		"terminal":
			return "Open the Earth channel" if _pending_dialogue() != "" else "Use the main terminal"
		"lab":
			if samples_taken() >= SAMPLES_NEEDED and not f(COMPARED):
				return "Compare the ground samples"
			if f(COMPARED) and not f(STARTER_SOWN):
				return "Sow the starter seeds"
			if germinating():
				return "Germination trays (%d%%)" % int(germ_progress() * 100.0)
			if f(STARTER_SOWN) and not f(STARTERS_TAKEN):
				return "Collect the seedling trays"
			return "Laboratory"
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
		"rover":
			if rover_state() == "landed":
				return "Unpack the rover"
			return "Rover: stay here" if bool(Habitat.rover()["follow"]) else "Rover: follow me"
		"loader":
			if f(POTTED) and not f(LOADED):
				return "Load the Veilbloom onto the rover"
			return "Cargo pad"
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
			"plant":
				if Habitat.is_night():
					return _dark_text()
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
				return "Bring the rover to the cargo pad first. It follows you; call it with [E] if it is waiting."
	return ""


func _dark_text() -> String:
	return "Too dark and too cold to plant: the ground is near freezing and the roots would not take. Plant by daylight (sunrise in %d min; the terminal can rest until morning)." % int(ceil(Habitat.until_sunrise()))


func act(id: String, _args: Dictionary = {}) -> Dictionary:
	var why := availability(id)
	if why != "":
		return {"ok": false, "reason": why}
	if id.begins_with("patch_"):
		return _patch(id.substr(6))
	match id:
		"terminal":
			var d := _pending_dialogue()
			if d != "":
				Mission.dialogue_requested.emit(d, _lines(d))
				return {"ok": true, "ui": "dialogue"}
			return {"ok": true, "ui": "terminal"}
		"lab":
			return _lab()
		"grow_room":
			if f(GREENHOUSE):
				return {"ok": true, "info": "Grow room: water tank feeding the racks, grow lamps on. %s" % _veil_text()}
			return {"ok": true, "info": "Grow room: sealed until water reaches the ship tank. The drip manifold at the lake will run a feed line here.", "anim": "curious"}
		"seed_bank":
			return {"ok": true, "info": "Seed bank: thirty Earth foundation lines in cold storage. Viable here so far: Dewfan, Shelterbrush. One rare line, Veilbloom: six seeds. The others wait for better ground."}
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
			return _rover()
		"loader":
			return _loader()
		"rover_bay":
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


func _lab() -> Dictionary:
	if samples_taken() >= SAMPLES_NEEDED and not f(COMPARED):
		_raise(COMPARED)
		var lines := []
		for p in hb()["samples"]:
			lines.append("• " + ground_profile(str(p)))
		var body := "LOCAL GROUND\n%s\n\nEARTH FOUNDATION LINES (30 profiles)\n• Dewfan (Cerafolia roris) — tolerates salts to 3.4%%, drinks dew, folds against glare. VIABLE.\n• Shelterbrush (Stratofrutex lenis) — salts to 2.8%%, needs damp ground, grows in wind-breaking layers. VIABLE where moist.\n• Veilbloom (Campanula velata) — rare. Needs shelter and steady water. VIABLE only with care.\n• Glass reed, ochre moss, cold clover and 24 more — NOT VIABLE (salts, cold or dry).\n\nSeed for both starters is in the bank. Germinate them here in the lab before they go outside." % "\n".join(lines)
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
	if samples_taken() > 0 and not f(COMPARED):
		return {"ok": true, "info": "One ground sample in the analyser. The comparison needs two, from different patches."}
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
		GameState.add_journal("note_rover", "note", "Special delivery",
			"A pod fell out of the morning sky on a big striped parachute and landed beside the ship. Inside: a rover with six fat wheels and a flat back for carrying things. It follows me. I keep turning round to check. It is still there.")
		Mission.autosave_requested.emit("rover")
		return {"ok": true, "anim": "happy", "info": "Rover unpacked. It follows you; press [E] beside it to make it wait."}
	r["follow"] = not bool(r["follow"])
	r["goto"] = []
	Habitat.changed.emit()
	var cargo := " Carrying: Veilbloom pot." if str(r["cargo"]) == "veil" else " Cargo bed empty."
	return {"ok": true, "info": ("Rover following." if bool(r["follow"]) else "Rover waiting here.") + cargo}


func _loader() -> Dictionary:
	if f(POTTED) and not f(LOADED):
		Habitat.rover()["cargo"] = "veil"
		veil()["stage"] = "loaded"
		_raise(LOADED)
		fx.emit("load", ground(Habitat.LOADER))
		say("VESTA", "Veilbloom loaded on the rover. Choose its site: sheltered, damp ground.")
		Mission.autosave_requested.emit("loaded")
		return {"ok": true, "anim": "tool", "info": "The rover's arm lifts the pot onto its bed."}
	return {"ok": true, "info": "Cargo pad beside the ramp. The ship's conveyor rolls cargo down to it; the rover's arm picks it up."}


# ---------------------------------------------------------------- dialogue

func _pending_dialogue() -> String:
	if not f(BRIEF):
		return "ch3_brief"
	if f(WATERED) and not f(IRR_TALK):
		return "ch3_irrigation"
	if f(SURVEYED) and not f(CH3):
		return "ch3_verify"
	return ""


func _lines(id: String) -> Array:
	match id:
		"ch3_brief":
			return BRIEF_LINES
		"ch3_irrigation":
			return IRRIGATION_LINES
		"ch3_verify":
			return VERIFY_LINES
	return []


func handles_dialogue(id: String) -> bool:
	return id in ["ch3_brief", "ch3_irrigation", "ch3_verify"]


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
			GameState.add_journal("radio_ch3_brief", "radio", "Earth: something green", transcript.strip_edges())
			Mission.toast.emit("Survey flags staked around the lake. Take two ground samples.", "info")
		"ch3_irrigation":
			if not _raise(IRR_TALK):
				return
			GameState.add_journal("radio_ch3_irrigation", "radio", "Earth: leave it running", transcript.strip_edges())
			Mission.toast.emit("Mark the drip manifold site at the lake shore.", "info")
		"ch3_verify":
			if not _raise(CH3):
				return
			GameState.add_journal("radio_ch3_verify", "radio", "Earth: shore habitat verified", transcript.strip_edges())
			GameState.add_journal("expedition_note_3", "note", "Expedition note 3 — Something green",
				"Water: the lake, and drip lines along its shore.\nGround: salty, but it holds water where the plants shade it.\nLife: Dewfan and Shelterbrush, planted by me, and now some that nobody planted. One Veilbloom, which stays where it is.\nCompanions: the big one, and now a rover. Still no names. I am working on it.\nNext: further out.")
			Mission.chapter_completed.emit(3)
	Mission.autosave_requested.emit(id)


# ---------------------------------------------------------------- job hooks

func on_job_started(j: Dictionary) -> void:
	if str(j["kind"]) == "install_manifold":
		say("VESTA", "%s at the lake shore: trenching for the manifold." % Mission.HEAVY_SERIAL)


func on_job_done(j: Dictionary) -> void:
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
	if not f(BRANCHES) and f(MANIFOLD):
		var all := starter_sites().size() == 2
		for k in starter_sites():
			if not Habitat.has_branch(str(starter_sites()[k])):
				all = false
		if all and _raise(BRANCHES):
			say("VESTA", "Drip branches connected. The seedlings no longer depend on the canister.")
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
	var near: Array = Habitat.nearest_patch(Vector2(origin.x, origin.z))
	if float(near[1]) > 9.0:
		return ""
	var p := str(near[0])
	if f(SPREAD) and not f(SURVEYED) and p == spread_patch():
		_survey(p)
	return Habitat.reading(p)


func _survey(p: String) -> void:
	if not _raise(SURVEYED):
		return
	GameState.add_journal("reading_spread", "reading", "First spread: %s" % Habitat.patch_name(p),
		Habitat.reading(p) + "\n\nFirst survey comparison:\n" + "\n".join(Habitat.compare_lines(hb()["survey"])))
	say("E-1", "Logged. The terminal can send it to Earth.", "explorer")
	Mission.autosave_requested.emit("surveyed")


## Reading the flag of the spread patch with [E] also counts as surveying it.
func after_patch_read(p: String) -> void:
	if f(SPREAD) and not f(SURVEYED) and p == spread_patch():
		_survey(p)


func scan_env() -> String:
	if not f(BRIEF):
		return ""
	return "Shore greenery %.0f m² in %d patches." % [Habitat.greenery_area(), Habitat.living_patches()]


# ---------------------------------------------------------------------- map

func map_markers() -> Array:
	var m := []
	if not f(BRIEF):
		return m
	for p in Habitat.PATCH_ORDER:
		var q := Habitat.patch_pos(p)
		m.append({"pos": Vector3(q.x, 0, q.y), "label": Habitat.patch_name(p), "kind": "patch", "exact": true, "patch": p})
	if f(IRR_TALK):
		m.append({"pos": Vector3(Habitat.MANIFOLD.x, 0, Habitat.MANIFOLD.y), "label": "Drip manifold" + ("" if f(MANIFOLD) else " (site)"), "kind": "target", "exact": true})
	if rover_state() in ["landed", "active"]:
		var rp := Habitat.rover_pos()
		m.append({"pos": Vector3(rp.x, 0, rp.y), "label": "Rover R-2", "kind": "rover", "exact": true})
	return m
