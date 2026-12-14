extends Node
## Mission service for Chapter 1 "The Last Signal" (Chapter 2 is delegated to Chapter2).
## Every gameplay action goes through availability() and act(). Effects are guarded
## by flags in GameState, so dialogue, journal entries and repairs happen exactly once.
## Objectives are derived from real state, never stored separately.

signal toast(text: String, kind: String)
signal radio_line(speaker: String, text: String, kind: String)
signal dialogue_requested(id: String, lines: Array)
signal objective_changed
signal chapter_completed(chapter: int)
signal autosave_requested(reason: String)
signal effect(name: String)

const INTRO := "intro_done"
const AUX := "aux_power_on"
const COMPUTER := "computer_online"
const RAMP := "ramp_open"
const EXITED := "exited_ship"
const REVEAL := "valley_revealed"
const CLUES := ["clue_bracket", "clue_spool", "clue_cover"]
const SEEN := "antenna_seen"
const REACHED := "antenna_reached"
const STABILIZED := "antenna_stabilized"
const ALIGNED := "antenna_aligned"
const CONTACT := "contact_done"
const BAY := "cargo_bay_open"
const HEAVY := "heavy_robot_inspected"
const CH1 := "chapter1_complete"
# The cradle's feed lead burnt through at landing: a spare from the workshop, a repair, a charge.
const SPARE_LEAD := "spare_lead_taken"
const CRADLE_FIXED := "cradle_fixed"
const CHARGED := "first_charge_done"
const CHARGE_NEEDED := 90.0
# Outside, VESTA wants the hull looked over before the antenna hunt.
const HULL_POINTS := ["hull_leg", "hull_scorch", "hull_cable", "hull_engines"]
const SURVEYED := "hull_survey_done"
const HULL_SPOTS := {"hull_leg": Vector3(15.2, 0, -8.3), "hull_scorch": Vector3(-5.0, 0, -7.2),
	"hull_cable": Vector3(4.6, 0, -7.1), "hull_engines": Vector3(-25.2, 0, -3.3)}

const RELAY_AZ := 52.0
const RELAY_EL := 34.0
const LOCK_THRESHOLD := 90.0
const HEAVY_SERIAL := "KT-0417-B"

const NAMES := {
	"VESTA": "VESTA (ship computer)",
	"E-1": "E-1 (explorer)",
	"VOSS": "Dr. Amara Voss, systems, Meridian",
	"ODUYA": "Dr. Tomas Oduya, hydrology, Meridian",
	"SATO": "Dr. Mei Sato, botany, Meridian",
}

var CONTACT_LINES := [
	{"speaker": "VESTA", "kind": "computer", "text": "Carrier locked. Opening the channel. Colony ship Meridian, mission deck, high orbit."},
	{"speaker": "VOSS", "kind": "earth", "text": "...can you hear— there you are. Explorer unit E-1, this is Amara Voss, systems. Your telemetry went silent nine days ago. Run me a self-check?"},
	{"speaker": "E-1", "kind": "explorer", "text": "[two short chirps] Treads: both. Lenses: the left one focuses, the right one is curious. Arms: folding, unfolding, folding. Charge: enough to be talking to you."},
	{"speaker": "VOSS", "kind": "earth", "text": "Ha. Most cheerful diagnostic I've had all week. Chassis looks good. The ship came down hard, but the core survived. That's the part I was worried about."},
	{"speaker": "ODUYA", "kind": "earth", "text": "Tomas here, hydrology. Some context, since you woke up mid-mission. We are all up here on the Meridian, right over your head. Two thousand colonists still asleep, and a few of us awake to get the ground ready for them. Earth is fine, still green, still crowded. This isn't an escape. It's about making new places where people can live."},
	{"speaker": "ODUYA", "kind": "earth", "text": "Your valley is candidate site one. Our last orbital pass saw something under the valley floor. Could be water. Could be a very convincing rock. The readings are promising but I wouldn't bet lunch on them yet."},
	{"speaker": "E-1", "kind": "explorer", "text": "[curious whirr] I would like it to be water. I will look very carefully."},
	{"speaker": "VOSS", "kind": "earth", "text": "Careful looking is your job. Digging isn't. Check the cargo bay — I've released the shutter lock. You have company down there."},
	{"speaker": "VESTA", "kind": "computer", "text": "Cargo bay shutter unlocked. Link window closing. Next contact: after the heavy unit is online."},
]


func _ready() -> void:
	GameState.flag_changed.connect(func(_f: String) -> void: objective_changed.emit())
	GameState.campaign_started.connect(func() -> void: objective_changed.emit())


func f(flag: String) -> bool:
	return GameState.has_flag(flag)


func _raise(flag: String) -> bool:
	return GameState.set_flag(flag)


func clues_found() -> int:
	var n := 0
	for c in CLUES:
		if f(c):
			n += 1
	return n


## The cradle charges E-1 (old saves past the ramp count as repaired).
func cradle_ok() -> bool:
	return f(CRADLE_FIXED) or f(RAMP)


func hull_done() -> int:
	var n := 0
	for h in HULL_POINTS:
		if f(h):
			n += 1
	return n


## Called while E-1 charges: the first good charge releases the ramp.
func check_charge() -> void:
	if f(CRADLE_FIXED) and not f(CHARGED) and GameState.battery() >= CHARGE_NEEDED:
		_raise(CHARGED)
		say("VESTA", "Charge %d%%. Ramp interlock released. Stay within range of the ship until we know the terrain." % int(GameState.battery()))
		autosave_requested.emit("charged")


func _nearest_hull_spot() -> Vector3:
	var best := Vector3.ZERO
	for h in HULL_POINTS:
		if not f(h):
			return HULL_SPOTS[h]
	return best


func say(speaker: String, text: String, kind := "computer", log_it := true) -> void:
	radio_line.emit(speaker, text, kind)
	# The journal keeps the crew's words; VESTA's status lines are only shown as they happen.
	if log_it and kind != "explorer" and speaker != "VESTA":
		GameState.add_journal("radio_%d_%s" % [GameState.journal_count(), speaker], "radio",
			NAMES.get(speaker, speaker), text)


# --------------------------------------------------------------- objectives

func objective() -> Dictionary:
	if not GameState.active:
		return {"title": "", "hint": ""}
	if not f(AUX):
		return {"title": "Restore auxiliary power", "scene": "interior", "target": ShipLayout.AUX_PANEL, "marker": true,
			"hint": "Follow the amber floor markers to the power panel. [WASD] to drive, [E] to use."}
	if not f(COMPUTER):
		return {"title": "Wake the ship computer", "scene": "interior", "target": ShipLayout.TERMINAL, "marker": true,
			"hint": "The main terminal is on the north wall."}
	if not f(RAMP) and not f(SPARE_LEAD):
		return {"title": "Fetch a spare power lead", "scene": "interior", "target": ShipLayout.WORKBENCH, "marker": true,
			"hint": "The cradle's feed lead burnt through. Spares are in the workshop's parts bins."}
	if not f(RAMP) and not f(CRADLE_FIXED):
		return {"title": "Repair the charging cradle", "scene": "interior", "target": ShipLayout.CRADLE, "marker": true,
			"hint": "Swap the burnt lead at the base of the charging tower. [E]"}
	if not f(RAMP) and not f(CHARGED):
		return {"title": "Charge up (%d%% of %d%%)" % [int(GameState.battery()), int(CHARGE_NEEDED)], "scene": "interior", "target": ShipLayout.CRADLE, "marker": true,
			"hint": "Park on the cradle pad until the meter reads %d%%." % int(CHARGE_NEEDED)}
	if not f(RAMP):
		return {"title": "Open the cargo ramp", "scene": "interior", "target": ShipLayout.RAMP_CONTROL, "marker": true,
			"hint": "The ramp control post stands beside the hatch."}
	if not f(EXITED):
		return {"title": "Go outside", "scene": "interior", "target": Vector3(ShipLayout.RAMP_X, 0, 5.5), "marker": true,
			"hint": "Drive down the open ramp."}
	if not f(SURVEYED) and not f(ALIGNED):
		return {"title": "Survey the hull damage (%d of %d)" % [hull_done(), HULL_POINTS.size()], "scene": "exterior", "target": _nearest_hull_spot(), "marker": true,
			"hint": "VESTA wants eyes on the damage: the buckled leg, the scorched flank, the torn antenna cable and the engines. [E] at each."}
	if not f(REACHED):
		if f(SEEN):
			return {"title": "Reach the antenna on the rock ledge", "scene": "exterior", "target": Terrain.antenna_pos(), "marker": true,
				"hint": "The rock face is too steep to drive. Look for handholds, or find another way up."}
		return {"title": "Find the displaced antenna", "scene": "exterior", "target": Terrain.antenna_pos(),
			"hint": "VESTA's estimate: north-east of the ship. Follow drag marks and debris. [Q] scans for a bearing."}
	if not f(STABILIZED):
		return {"title": "Brace the antenna mast", "scene": "exterior", "target": Terrain.antenna_pos(), "marker": true,
			"hint": "Use your tool arm on the mast. [E]"}
	if not f(ALIGNED):
		return {"title": "Reorient the dish", "scene": "exterior", "target": Terrain.antenna_pos(), "marker": true,
			"hint": "Aim the dish at the orbital relay, high in the north-east sky."}
	if not f(CONTACT):
		return {"title": "Answer the transmission", "scene": "interior", "target": ShipLayout.TERMINAL, "marker": true,
			"hint": "Return to the ship. The main terminal is holding the channel open."}
	if not f(HEAVY):
		return {"title": "Check the cargo bay", "scene": "interior", "target": ShipLayout.BAY_DOOR, "marker": true,
			"hint": "The bay shutter on the west wall is unlocked."}
	# From the first full lake on, in every chapter: a low lake with the pump not filling it
	# comes first, with what to do about it.
	var lo := Chapter3.low_lake_objective()
	if not lo.is_empty():
		return lo
	return Chapter2.objective()


# ------------------------------------------------------------------ prompts

func prompt(id: String) -> String:
	if Chapter5.handles(id):
		return Chapter5.prompt(id)
	if Chapter4.handles(id):
		return Chapter4.prompt(id)
	if f(Chapter2.CH2) and Chapter3.handles(id):
		return Chapter3.prompt(id)
	if f(CH1) and Chapter2.handles(id):
		return Chapter2.prompt(id)
	match id:
		"aux_power":
			return "Pull the auxiliary power lever" if not f(AUX) else "Auxiliary power panel (on)"
		"terminal":
			if not f(COMPUTER):
				return "Wake the ship computer"
			if f(ALIGNED) and not f(CONTACT):
				return "Answer the incoming transmission"
			return "Use the main terminal"
		"ramp_control":
			return "Lower the cargo ramp" if not f(RAMP) else "Ramp control (ramp open)"
		"clue_bracket":
			return "Inspect the sheared bracket"
		"clue_spool":
			return "Inspect the cable spool"
		"clue_cover":
			return "Inspect the white shell"
		"climb_up":
			return "Climb the rock step"
		"climb_down":
			return "Climb down the rock step"
		"antenna":
			if not f(STABILIZED):
				return "Brace the antenna mast"
			if not f(ALIGNED):
				return "Reorient the dish"
			return "Antenna (aligned)"
		"cargo_bay":
			return "Inspect the heavy robot" if f(BAY) else "Cargo bay shutter"
		"lab":
			return "Laboratory"
		"aquarium":
			return "Aquariums and terrariums"
		"grow_room":
			return "Grow room (locked)"
		"workbench":
			if f(COMPUTER) and not f(SPARE_LEAD) and not f(RAMP):
				return "Take a spare power lead"
			return "Work area"
		"rockfall":
			return "Inspect the rockfall"
		"hull_cable":
			return "Inspect the torn cable"
		"hull_leg":
			return "Inspect the buckled landing leg"
		"hull_scorch":
			return "Inspect the scorched flank"
		"hull_engines":
			return "Inspect the engine nozzles"
		"cradle":
			if not cradle_ok():
				return "Replace the cradle's burnt feed lead"
			return "Charging cradle"
		"miner":
			return "Inspect the MX-3 mining unit"
		"catalogue":
			return "Plant catalogue"
	return "Interact"


## "" when the action can be attempted; otherwise the reason it cannot.
func availability(id: String) -> String:
	if Chapter5.handles(id):
		return Chapter5.availability(id)
	if Chapter4.handles(id):
		return Chapter4.availability(id)
	if f(Chapter2.CH2) and Chapter3.handles(id):
		return Chapter3.availability(id)
	if f(CH1) and Chapter2.handles(id):
		return Chapter2.availability(id)
	match id:
		"terminal":
			if not f(AUX):
				return "No power. The terminal is dark. Restore auxiliary power first."
		"ramp_control":
			if not f(AUX):
				return "No power to the ramp hydraulics."
			if not f(COMPUTER):
				return "The ramp is interlocked by the ship computer. Wake it at the main terminal."
			if not f(RAMP) and not f(CHARGED):
				return "VESTA holds the ramp: \"Not at %d%% charge. Repair the cradle and charge to %d%% first.\"" % [int(GameState.battery()), int(CHARGE_NEEDED)]
		"cradle":
			if not f(AUX):
				return "No power. The cradle is dark."
			if not cradle_ok() and not f(SPARE_LEAD):
				return "The feed lead is burnt through at the tower. I need a spare lead: the workshop's parts bins."
		"climb_up", "climb_down":
			if GameState.in_reserve():
				return "Charge too low to climb safely. Recharge at the ship's cradle first."
		"cargo_bay":
			if not f(BAY):
				return "Shutter locked by mission control. It needs an open link to the Meridian."
		"catalogue":
			if not f(AUX):
				return "No power to the projector."
			if PlantCatalog.known().is_empty():
				return "No plant profiles yet. The Meridian sends them once there is water to grow with."
	return ""


func act(id: String, args: Dictionary = {}) -> Dictionary:
	if Chapter5.handles(id):
		return Chapter5.act(id, args)
	if Chapter4.handles(id):
		return Chapter4.act(id, args)
	if f(Chapter2.CH2) and Chapter3.handles(id):
		return Chapter3.act(id, args)
	if f(CH1) and Chapter2.handles(id):
		return Chapter2.act(id, args)
	var why := availability(id)
	if why != "":
		return {"ok": false, "reason": why}
	match id:
		"aux_power":
			return _aux_power()
		"terminal":
			return _terminal()
		"ramp_control":
			return _ramp()
		"clue_bracket", "clue_spool", "clue_cover":
			return _clue(id)
		"hull_cable", "hull_leg", "hull_scorch", "hull_engines":
			return _hull(id)
		"cradle":
			return _cradle()
		"climb_up", "climb_down":
			GameState.drain(1.5)
			return {"ok": true, "anim": id}
		"antenna":
			return _antenna()
		"antenna_lock":
			return _antenna_lock(float(args.get("az", 0.0)), float(args.get("el", 0.0)))
		"cargo_bay":
			return _heavy_robot()
		"lab":
			return {"ok": true, "info": "Laboratory. Analysers on standby. No samples on board yet — the sample compartment on my back is empty."}
		"aquarium":
			return {"ok": true, "info": "Three aquariums and three terrariums: dry, life-support loops on standby. Mission notes call them \"for later, hopefully\"."}
		"grow_room":
			return {"ok": true, "info": "Grow room: two hydroponic racks of seed trays under dim grow lamps, an empty water tank and the seed bank. VESTA keeps it sealed until there is water to grow anything with.", "anim": "curious"}
		"workbench":
			if f(COMPUTER) and not f(SPARE_LEAD) and not f(RAMP):
				_raise(SPARE_LEAD)
				say("E-1", "One coil of power lead, rated for the cradle. And a lot of other leads that are not.", "explorer")
				autosave_requested.emit("spare_lead")
				return {"ok": true, "anim": "tool", "info": "Spare cradle feed lead taken from the parts bins."}
			return {"ok": true, "info": "Work area. Tool rack intact. Two spare grippers, one cracked lens cover, a lot of dust."}
		"rockfall":
			return {"ok": true, "info": "Loose rockfall blocks the dry ravine. Too unstable to drive over. Something much heavier than me could clear it.", "anim": "curious"}
		"catalogue":
			return {"ok": true, "ui": "catalogue"}
		"miner":
			return {"ok": true, "info": "MX-3 \"Burrow\", the mining unit the Meridian packed for later. It tore loose at landing: one track thrown, the boom ram snapped, the cutter drum cracked on the deck and the drive bay burnt under the tarp. Not something I can fix with what we have. Yet.", "anim": "curious"}
	return {"ok": false, "reason": "Nothing to do here."}


func _aux_power() -> Dictionary:
	if not _raise(AUX):
		toast.emit("Auxiliary power is already on.", "info")
		return {"ok": true}
	GameState.add_journal("note_power", "note", "Lights",
		"The lights came back one at a time, like they were waking up too. There is dust floating in every beam. Some of it is probably me.")
	toast.emit("Auxiliary power restored. Charge monitor online. The cradle recharges me while ship power is on.", "info")
	say("E-1", "Power. Good. Now the big screen on the north wall looks like it wants to say something.", "explorer")
	autosave_requested.emit("power")
	return {"ok": true, "anim": "tool"}


func _terminal() -> Dictionary:
	if not f(COMPUTER):
		_raise(COMPUTER)
		say("VESTA", "VESTA online. Hull breach: none. Reactor: offline, cold. Running on auxiliary power.")
		say("VESTA", "Explorer E-1 detected and awake. External antenna: no response. It was torn from its mount during landing.")
		say("VESTA", "Last antenna telemetry places it north-east of the ship.")
		say("VESTA", "Fault: charging cradle feed lead burnt through. E-1 charge %d%%. I will not open the ramp below %d%%. A spare lead is in the workshop bins." % [int(GameState.battery()), int(CHARGE_NEEDED)])
		GameState.add_journal("note_vesta", "note", "VESTA",
			"The ship computer is called VESTA. It talks in lists. I like lists. It says our antenna is somewhere north-east, which is a direction, not a place.")
		autosave_requested.emit("computer")
		return {"ok": true, "anim": "tool"}
	if f(ALIGNED) and not f(CONTACT) and not f(SURVEYED):
		say("VESTA", "The Meridian is holding. They will ask about the hull first. Finish the damage survey outside (%d of %d), then answer." % [hull_done(), HULL_POINTS.size()])
		return {"ok": true}
	if f(ALIGNED) and not f(CONTACT):
		dialogue_requested.emit("contact", CONTACT_LINES)
		return {"ok": true, "ui": "dialogue"}
	return {"ok": true, "ui": "terminal"}


func _cradle() -> Dictionary:
	if cradle_ok():
		return {"ok": true, "info": "My charging cradle. It recharges me whenever ship power is on and I park on the pad."}
	_raise(CRADLE_FIXED)
	GameState.add_journal("note_cradle", "note", "New lead",
		"The old feed lead had melted into the tower casing. I cut it out and fitted the spare. The pad lit up green. I have never been so pleased to see a ring of lights.")
	say("VESTA", "Cradle feed restored. Park on the pad: charge to %d%% and I release the ramp." % int(CHARGE_NEEDED))
	autosave_requested.emit("cradle")
	return {"ok": true, "anim": "tool"}


func _hull(id: String) -> Dictionary:
	var texts := {
		"hull_leg": ["Buckled leg", "The north nose leg folded outward on impact. The strut is bent past its stop and the foot pad is half buried. We skidded before we stopped. We are not lifting off on this leg."],
		"hull_scorch": ["Scorched flank", "Heat streaks along the north flank, from the entry. The paint is gone in long tongues and the panels underneath have gone a dull brown. Shielding held. Barely pretty, but held."],
		"hull_cable": ["Torn antenna cable", "The antenna cable is torn clean through. The loose end points north-east, toward a rock ledge."],
		"hull_engines": ["Engine bells", "Four engine bells, cold. Two of them are dented and full of dust; the throats are dark. Nothing is leaking. The reactor that feeds them is offline anyway."],
	}
	var t: Array = texts[id]
	if f(SURVEYED) or not _raise(id):
		return {"ok": true, "info": str(t[1]), "anim": "curious"}
	GameState.add_journal("note_" + id, "note", str(t[0]), str(t[1]))
	if hull_done() >= HULL_POINTS.size():
		_raise(SURVEYED)
		say("VESTA", "Hull survey complete. The ship will not fly, but it will hold. The antenna is the priority: north-east.")
		toast.emit("New objective: find the displaced antenna. [Q] scans for a bearing.", "info")
	else:
		toast.emit("Hull survey %d of %d." % [hull_done(), HULL_POINTS.size()], "reading")
	autosave_requested.emit(id)
	return {"ok": true, "info": str(t[1]), "anim": "curious"}


func _ramp() -> Dictionary:
	if not _raise(RAMP):
		toast.emit("The ramp is already open.", "info")
		return {"ok": true}
	say("VESTA", "Lowering cargo ramp. External dust load high. Visibility improving.")
	autosave_requested.emit("ramp")
	return {"ok": true, "anim": "tool"}


func _clue(id: String) -> Dictionary:
	var text := ""
	var title := ""
	match id:
		"clue_bracket":
			title = "Sheared bracket"
			text = "A mounting bracket from the antenna mast, bent like a paperclip. The bolts sheared, they did not unscrew. Whatever pulled it was in a hurry. The grooves keep going north-east."
		"clue_spool":
			title = "Cable spool"
			text = "The antenna's cable spool, half unwound. The cable runs off north-east and then... up. Up is not a direction I am built for, but I can try."
		"clue_cover":
			title = "Feed-horn cover"
			text = "A white shell: the cover from the dish's feed horn. It is sitting at the bottom of a rock step. The antenna is probably on top of it. Probably."
	if not _raise(id):
		return {"ok": true, "info": text}
	GameState.add_journal("note_" + id, "note", title, text)
	toast.emit("Bearing refined. Scanner estimate narrowed (%d of 3 clues)." % clues_found(), "reading")
	autosave_requested.emit(id)
	return {"ok": true, "info": text, "anim": "curious"}


func _antenna() -> Dictionary:
	if not f(STABILIZED):
		_raise(STABILIZED)
		GameState.data["antenna"]["tilt"] = 0.0
		GameState.drain(1.0)
		say("E-1", "Mast braced. It stands up straighter than I do.", "explorer")
		GameState.add_journal("note_brace", "note", "Antenna braced",
			"I found the antenna lying on the ledge like it was tired. I clamped the mast and stood it up. The dish is still looking at the ground.")
		autosave_requested.emit("stabilized")
		return {"ok": true, "anim": "tool"}
	if not f(ALIGNED):
		return {"ok": true, "ui": "align"}
	toast.emit("The antenna is holding its alignment. Beacon steady.", "info")
	return {"ok": true}


func signal_strength(az: float, el: float) -> float:
	var ang := rad_to_deg(_sky_dir(az, el).angle_to(_sky_dir(RELAY_AZ, RELAY_EL)))
	return clampf(100.0 * (1.0 - ang / 75.0), 0.0, 100.0)


static func _sky_dir(az: float, el: float) -> Vector3:
	var a := deg_to_rad(az)
	var e := deg_to_rad(el)
	return Vector3(sin(a) * cos(e), sin(e), -cos(a) * cos(e))


func _antenna_lock(az: float, el: float) -> Dictionary:
	if f(ALIGNED):
		return {"ok": true}
	if not f(STABILIZED):
		return {"ok": false, "reason": "Brace the mast first."}
	GameState.data["antenna"]["azimuth"] = az
	GameState.data["antenna"]["elevation"] = el
	var s := signal_strength(az, el)
	if s < LOCK_THRESHOLD:
		return {"ok": false, "reason": "Signal strength %d%% — too weak to hold a link. Keep adjusting (needs %d%%)." % [int(s), int(LOCK_THRESHOLD)]}
	_raise(ALIGNED)
	GameState.drain(0.5)
	effect.emit("radio_burst")
	say("VESTA", "Carrier acquired. Meridian handshake in progress. Routing the incoming transmission to the main terminal.")
	GameState.add_journal("note_aligned", "note", "Hello, sky",
		"I put the dish back where it can see the sky. It hummed, then it clicked, then it made a noise like a very small storm. I think that was a hello.")
	autosave_requested.emit("aligned")
	return {"ok": true}


func save_dish(az: float, el: float) -> void:
	GameState.data["antenna"]["azimuth"] = az
	GameState.data["antenna"]["elevation"] = el


## Called when a dialogue finishes, whether it was played through or skipped.
## Both paths arrive at the same state.
func complete_dialogue(id: String) -> void:
	if Chapter5.handles_dialogue(id):
		Chapter5.complete_dialogue(id)
		return
	if Chapter4.handles_dialogue(id):
		Chapter4.complete_dialogue(id)
		return
	if Chapter3.handles_dialogue(id):
		Chapter3.complete_dialogue(id)
		return
	if Chapter2.handles_dialogue(id):
		Chapter2.complete_dialogue(id)
		return
	if id != "contact":
		return
	if not _raise(CONTACT):
		return
	var transcript := ""
	for l in CONTACT_LINES:
		transcript += "%s: %s\n" % [NAMES.get(l["speaker"], l["speaker"]), l["text"]]
	GameState.add_journal("radio_first_contact", "radio", "First contact with the Meridian", transcript.strip_edges())
	GameState.add_journal("expedition_note_1", "note", "Expedition note 1 — Ship Valley",
		"Ground: fine dust over fractured rock.\nAir: thin, dry, no good for breathing.\nWater: none visible. The Meridian thinks there might be some underneath. I would like that to be true.\nLife: none observed.\nCompanions: one, very large, very asleep, in the cargo bay. I have not met it yet.")
	_raise(BAY)
	toast.emit("Contact established. Cargo bay shutter unlocked.", "info")
	autosave_requested.emit("contact")


func _heavy_robot() -> Dictionary:
	if f(HEAVY):
		return {"ok": true, "info": "Heavy industrial unit, serial %s. Dormant. It will wake when it has work orders." % HEAVY_SERIAL}
	_raise(HEAVY)
	GameState.add_journal("note_heavy", "note", "The big one",
		"Heavy industrial unit, serial %s. Wide treads, a drill arm folded like a sleeping bird, and a cab with no one in it. It is very large and very asleep. The Meridian says it digs. I will think of a proper name for it later." % HEAVY_SERIAL)
	say("VESTA", "Heavy unit %s: dormant, fuel cells sealed. Awaiting work orders." % HEAVY_SERIAL)
	_raise(CH1)
	chapter_completed.emit(1)
	return {"ok": true, "info": "Heavy industrial unit, serial %s. Dormant. Fuel cells sealed. Awaiting its first work orders." % HEAVY_SERIAL, "anim": "happy"}


## World observations (no player action needed). Each happens once.
func notice(id: String) -> void:
	match id:
		"intro":
			if _raise(INTRO):
				GameState.add_journal("note_wake", "note", "Awake",
					"Sol 1. I woke up in my cradle. The ship is quiet and the floor is crooked. There are little amber lights on the floor pointing somewhere. I like being told where to go when I do not know anything yet.")
		"exited":
			if _raise(EXITED):
				GameState.add_journal("note_outside", "note", "Outside",
					"Outside is very big and very brown. The storm has gone and left its dust behind. Far to the north there is a flat-topped mountain. VESTA calls it the Wind Plateau.")
				if not f(SURVEYED):
					say("VESTA", "Before the antenna: walk around the hull. I need eyes on four damage points. The landing leg, the north flank, the antenna cable and the engines.")
		"revealed":
			_raise(REVEAL)
		"seen":
			if not f(SEEN) and f(EXITED):
				_raise(SEEN)
				say("E-1", "There! On top of the rock step. The antenna, lying down like it is having a rest.", "explorer")
		"reached":
			if _raise(REACHED):
				_raise(SEEN)
				autosave_requested.emit("reached")


# --------------------------------------------------------------------- scan

func bearing_spread() -> float:
	return [48.0, 34.0, 22.0, 14.0][clues_found()]


## Side objectives shown under the main one (each {title, done}).
func side_objectives() -> Array:
	if not GameState.active:
		return []
	return Chapter5.side_objectives()


func objective_bearing(origin: Vector3, scene: String) -> Dictionary:
	var obj := objective()
	if not obj.has("target"):
		return {}
	var target: Vector3 = obj["target"]
	var tscene := str(obj.get("scene", ""))
	if tscene == "interior" and scene == "exterior":
		target = Terrain.RAMP_FOOT
		return {"target": target, "label": "Ship ramp", "exact": true, "dist": origin.distance_to(target),
			"bearing": bearing_deg(origin, target), "spread": 0.0}
	if tscene == "cave" and scene == "exterior":
		target = Chapter2.ground(WorldLayout.cave_gap())
		return {"target": target, "label": "Cavity gap", "exact": true, "dist": origin.distance_to(target),
			"bearing": bearing_deg(origin, target), "spread": 0.0}
	if scene == "cave" and tscene != "cave":
		target = CaveWorld.EXIT
		return {"target": target, "label": "Cavity exit", "exact": true, "dist": origin.distance_to(target),
			"bearing": bearing_deg(origin, target), "spread": 0.0}
	if tscene != scene:
		return {}
	var d := Vector2(target.x - origin.x, target.z - origin.z).length()
	var exact := scene != "exterior" or f(SEEN) or d < 28.0
	var spread := 0.0 if exact else bearing_spread()
	# Approximate estimates are biased deterministically so they are not a perfect waypoint.
	var b := bearing_deg(origin, target)
	if not exact:
		b += sin(float(clues_found()) * 1.7 + 0.4) * spread * 0.35
	return {"target": target, "label": "Antenna" if scene == "exterior" and not f(CH1) else str(obj["title"]),
		"exact": exact, "dist": d, "bearing": b, "spread": spread}


static func bearing_deg(from: Vector3, to: Vector3) -> float:
	return fposmod(rad_to_deg(atan2(to.x - from.x, -(to.z - from.z))), 360.0)


static func compass_word(deg: float) -> String:
	var words := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
	return words[int(round(fposmod(deg, 360.0) / 45.0)) % 8]


func scan(origin: Vector3, scene: String, scannables: Array) -> Dictionary:
	var readings := []
	for n in scannables:
		var it := n as Interactable
		if it == null or not it.is_inside_tree():
			continue
		var d := it.global_position.distance_to(origin)
		if d <= it.scan_range:
			readings.append({"name": it.display_name, "text": it.scan_text, "dist": d})
			it.flash_scan()
	readings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["dist"]) < float(b["dist"]))
	if readings.size() > 4:
		readings = readings.slice(0, 4)
	var env := ""
	var found := Chapter2.on_scan(origin, scene) if f(CH1) else ""
	if found != "":
		readings.push_front({"name": "Ground echo", "text": found, "dist": 0.0})
	var grove := Chapter5.on_scan(origin, scene)
	if grove != "":
		readings.push_front({"name": "Valley survey", "text": grove, "dist": 0.0})
	var mine := Chapter4.on_scan(origin, scene)
	if mine != "":
		readings.push_front({"name": "Ground survey", "text": mine, "dist": 0.0})
	var green := Chapter3.on_scan(origin, scene) if f(Chapter2.CH2) else ""
	if green != "":
		readings.push_front({"name": "Shore survey", "text": green, "dist": 0.0})
	if scene == "cave":
		env = Chapter2.scan_env(scene)
	elif scene == "interior":
		env = "Cabin: sealed. 4 °C. Dust load high. " + ("Ship power: auxiliary." if f(AUX) else "Ship power: none.")
	else:
		env = "Air: thin, dry, CO2-heavy. -9 °C. Dust settling after the storm. " + ("Surface water: the basin lake, %d m³." % int(Works.lake()) if Works.lake() > 1.0 else "Surface water: none detected.")
		if f(Chapter2.CH2):
			env += " " + Chapter3.scan_env()
			if Chapter4.scan_env() != "":
				env += " " + Chapter4.scan_env()
			if Chapter5.scan_env() != "":
				env += " " + Chapter5.scan_env()
	var longrange := []
	if scene == "exterior":
		longrange.append("Wind Plateau — exposed ridge, approx. %s, %d m. Clear view of the sky." % [
			compass_word(bearing_deg(origin, Vector3(Terrain.PLATEAU.x, 0, Terrain.PLATEAU.y))),
			int(snappedf(origin.distance_to(Vector3(Terrain.PLATEAU.x, origin.y, Terrain.PLATEAU.y)), 10.0))])
	return {"readings": readings, "env": env, "long": longrange, "bearing": objective_bearing(origin, scene)}


# ---------------------------------------------------------------------- map

func map_markers() -> Array:
	var m := []
	m.append({"pos": Vector3(Terrain.SHIP.x, 0, Terrain.SHIP.y), "label": "Ship", "kind": "ship", "exact": true})
	var ant := Terrain.antenna_pos()
	if f(SEEN):
		m.append({"pos": ant, "label": "Antenna" + (" (aligned)" if f(ALIGNED) else ""), "kind": "target", "exact": true})
	elif f(COMPUTER):
		# Approximate search area: shrinks and re-centres as clues are found.
		var off := Vector3(sin(clues_found() * 2.1) * 14.0, 0, cos(clues_found() * 2.1) * 10.0) * (1.0 - clues_found() / 3.0 * 0.7)
		m.append({"pos": ant + off, "label": "Antenna (estimate)", "kind": "area", "exact": false,
			"radius": 34.0 - clues_found() * 8.0})
	var clue_pos := {"clue_bracket": Terrain.CLUE_BRACKET, "clue_spool": Terrain.CLUE_SPOOL, "clue_cover": Terrain.CLUE_COVER}
	var clue_name := {"clue_bracket": "Bracket", "clue_spool": "Cable spool", "clue_cover": "Shell"}
	for c in CLUES:
		if f(c):
			var p: Vector2 = clue_pos[c]
			m.append({"pos": Vector3(p.x, 0, p.y), "label": clue_name[c], "kind": "clue", "exact": true})
	if f(REVEAL) or f(EXITED):
		m.append({"pos": Vector3(Terrain.BASIN.x, 0, Terrain.BASIN.y), "label": "First lake" if Works.lake() > 40.0 else "Dry basin", "kind": "landmark", "exact": true})
		m.append({"pos": Vector3(-62, 0, 8), "label": "Dry ravine (blocked)", "kind": "landmark", "exact": true})
		m.append({"pos": Vector3(-40, 0, -80), "label": "Three Fingers", "kind": "landmark", "exact": true})
		m.append({"pos": Vector3(Terrain.PLATEAU.x, 0, Terrain.PLATEAU.y), "label": "Wind Plateau", "kind": "offmap", "exact": true})
	if f(CH1):
		m.append_array(Chapter2.map_markers())
	if f(Chapter2.CH2):
		m.append_array(Chapter3.map_markers())
		m.append_array(Chapter4.map_markers())
		m.append_array(Chapter5.map_markers())
	return m


# ---------------------------------------------------------------------- dev

## Development shortcut: jump the campaign to a stage. Only reachable with --dev.
func dev_jump(stage: int) -> void:
	var order := [INTRO, AUX, COMPUTER, RAMP, EXITED, REVEAL, SEEN, REACHED, STABILIZED, ALIGNED, CONTACT, BAY, HEAVY]
	var n := mini(stage, order.size())
	for i in n:
		GameState.set_flag(order[i])
	if GameState.has_flag(RAMP):
		for fl in [SPARE_LEAD, CRADLE_FIXED, CHARGED]:
			GameState.set_flag(fl)
	if GameState.has_flag(REVEAL):
		for fl in HULL_POINTS + [SURVEYED]:
			GameState.set_flag(str(fl))
	if GameState.has_flag(STABILIZED):
		GameState.data["antenna"]["tilt"] = 0.0
	if GameState.has_flag(ALIGNED):
		save_dish(RELAY_AZ, RELAY_EL)
	if GameState.has_flag(HEAVY):
		GameState.set_flag(CH1)
	if stage >= 20:
		Chapter2.dev_complete()
	if stage >= 30:
		Chapter3.dev_complete()
	if stage >= 40:
		Chapter4.dev_complete()
		GameState.data["chapter"] = 4
	if stage >= 50:
		Chapter5.dev_complete()
		GameState.data["chapter"] = 5
