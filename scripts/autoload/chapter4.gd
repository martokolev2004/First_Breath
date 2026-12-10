extends Node
## Chapter 4 "Deep Iron": repair the MX-3 mining unit in the garage, find the ferrolite vein
## with a seismic survey, open a drift at the rust outcrop, haul the ore home with R-2,
## smelt and cast it in the foundry module the Meridian drops beside the ship, and raise ferrolite windbreaks at the far beds.
## Everything lives in GameState.data["mine"], so a reload restores it mid-way.

signal fx(kind: String, pos: Vector3)

const BRIEF := "ch4_brief"
const CORE := "ch4_core_fitted"
const MOTOR := "ch4_motor_fitted"
const TRACK := "ch4_track_fitted"
const DRUM_TEMP := "ch4_temp_drum_fitted"
const RAM := "ch4_ram_fitted"
const MX_READY := "ch4_mx_ready"
const SURVEY_TALK := "ch4_survey_brief"
const STAKED := "ch4_stakes_placed"
const APPROVED := "ch4_site_approved"
const ORE_FOUND := "ch4_ore_confirmed"
const MX_OUT := "ch4_mx_at_mine"
const HEADFRAME := "ch4_headframe_built"
const FIRST_CUT := "ch4_first_cut"
const FIRST_ORE := "ch4_first_ore_home"
const FURNACE_TALK := "ch4_furnace_plan"
const FOUNDRY_PAD := "ch4_foundry_pad"
const FOUNDRY_DROP := "ch4_foundry_landed"
const FOUNDRY := "ch4_foundry_ready"
const FIRST_INGOT := "ch4_first_ingot"
const SUPPORTS := "ch4_supports_set"
const DRUM_CAST := "ch4_cast_drum_fitted"
const WINDBREAKS := "ch4_windbreaks_built"
const CH4 := "chapter4_complete"

## Valley positions (x, z).
const SURVEY_CENTER := Vector2(63.0, -6.0)
const SURVEY_R := 12.0
const STAKES := 3
const STAKE_SPACING := 7.0
const VEIN := Vector2(70.0, -3.0)  # where the vein comes closest to the surface (hidden)
const OUTCROP := Vector2(80.0, -4.5)  # rust-coloured rock on the ridge
const PEBBLES := Vector2(76.0, -9.5)
const MOUTH := Vector2(76.6, -3.6)  # the drift is cut east into the ridge from here
const MX_MINE := Vector2(72.6, -3.6)  # where the MX-3 waits between cuts
const CHUTE := Vector2(72.0, 2.6)  # head-frame and ore chute
const MX_DOOR := Vector2(-9.0, 11.5)  # outside the garage door
const MX_SPEED := 6.0  # metres per game minute
const ROVER_LOAD := 6
const HOPPER_FULL := 5  # no new cut while more ore than this waits in the chute
const WINDBREAK_BEDS := ["fan", "rim"]
const PLATES_PER_BREAK := 2

## Ship interior positions.
const MOTOR_CRATE := Vector3(-13.3, 0.0, 4.15)  # last free slot in the hold, beside the lane to the door
## The foundry, south of the cargo hold (see ShipLayout.FOUNDRY_*).
## The foundry module the Meridian drops by parachute: a flat spot north-east of the ship, on the
## way to the mine. Local offsets (x, z) from its centre; the module is 10 m by 7 m.
const FOUNDRY_SITE := Vector2(57.0, 9.0)
const FOUNDRY_HALF := Vector2(5.0, 3.5)
const FOUNDRY_DOOR := Vector2(1.7, 3.5)  # gap in the south wall
const L_FURNACE := Vector2(-2.6, -1.4)
const L_CASTING := Vector2(0.8, -1.3)
const L_MOULDS := Vector2(-4.4, 1.2)
const L_HOPPER := Vector2(6.1, -1.0)  # outside the east wall
const DROP_DELAY := 15.0  # minutes from a finished pad to the module landing

const CORE_COST := {"circuit": 2, "alloy": 1}
const DRUM_COST := {"alloy": 2}
const RAM_COST := {"polymer": 1}
const HEADFRAME_COST := {"alloy": 1}
const RACKS := {"alloy": 2, "polymer": 1, "circuit": 1}

## What each mould takes and gives (ferrolite ingots in, parts out), and how long it takes.
const MOULD := {
	"beams": {"name": "Support beams", "in": 1, "out": {"beam": 2}, "minutes": 20.0},
	"drum": {"name": "Cutter drum", "in": 3, "out": {"cutter_drum": 1}, "minutes": 40.0},
	"plates": {"name": "Plates", "in": 1, "out": {"plate": 2}, "minutes": 20.0},
}
const MOULD_ORDER := ["beams", "drum", "plates"]
const SMELT_MINUTES := 40.0  # per ingot (two ore) by day; the night tariff makes it faster
const NIGHT_RATE := 1.6

var spot := Vector2.INF  # where a seismic stake would go (set by the exterior props)

var BRIEF_LINES := [
	{"speaker": "VESTA", "kind": "computer", "text": "Meridian channel open. Engineering desk on the line."},
	{"speaker": "ODUYA", "kind": "earth", "text": "E-1. Tomas. Your cave scans had a note in them we couldn't let go of: a dense magnetic return under the lower chamber. Heavy, metallic, too deep for anything you have."},
	{"speaker": "VOSS", "kind": "earth", "text": "Except the MX-3 in your garage. It was packed for exactly this. It also landed on its side. So: repairs first."},
	{"speaker": "VOSS", "kind": "earth", "text": "It needs a new control core, a drive motor, its left track back on, a cutter drum and a boom ram. We're sending the steps. The core prints at your fabricator, on a frame from the avionics casing that fell off the ship."},
	{"speaker": "ODUYA", "kind": "earth", "text": "The real cutter drum can't be made from ship stock. Print a temporary one; it will be slow. If there is metal down there, the proper drum comes out of the ground."},
	{"speaker": "E-1", "kind": "explorer", "text": "[curious whirr] A broken robot to fix. I know how that feels. From the other side."},
]

var SURVEY_LINES := [
	{"speaker": "VESTA", "kind": "computer", "text": "Meridian channel open. MX-3 test cycle logged: drive, track, boom, drum. All green."},
	{"speaker": "ODUYA", "kind": "earth", "text": "It moves! Now let's find out where to point it. The orbital gravity map shows a tongue of dense rock running east of the lake, toward the ridge."},
	{"speaker": "ODUYA", "kind": "earth", "text": "I'm marking a survey ring. Drive three seismic stakes into it, at least seven metres apart, wherever you like. Each one listens to the ground. Stakes that sit over the dense rock hear a strong echo."},
	{"speaker": "VOSS", "kind": "earth", "text": "We'll read the echoes here and decide where the drift goes. Choose well: a good survey puts the cut on the thick part of the vein."},
	{"speaker": "E-1", "kind": "explorer", "text": "Three stakes. Listen to the ground. I will be very quiet."},
]

var FURNACE_LINES := [
	{"speaker": "VESTA", "kind": "computer", "text": "Meridian channel open. Uploading the MX-3's sensor log and drum camera: first ore from the drift."},
	{"speaker": "ODUYA", "kind": "earth", "text": "Dark, heavy, green sheen, glassy veins. It's iron-bearing, but not like ours. We're calling it ferrolite. On your planet this is what you build with."},
	{"speaker": "VOSS", "kind": "earth", "text": "You can't run a furnace inside a ship. So we built you a foundry: a sealed module with an induction furnace, a casting table and moulds. It's riding the next supply drop down."},
	{"speaker": "VOSS", "kind": "earth", "text": "It needs flat, firm ground. Have the heavy unit level a pad on the plain north-east of the ship, on the way to the mine. Once the pad is down, we drop the module onto it."},
	{"speaker": "ODUYA", "kind": "earth", "text": "Then the heavy unit bolts it down and runs a power cable from the ship. Leave the ore in the chute until then: R-2 takes it straight from the chute to the foundry's hopper. No detour through the ship."},
	{"speaker": "VOSS", "kind": "earth", "text": "Two ore make one ingot. Smelting draws a lot of power: it stops during storms, and it runs faster at night, when the grow lamps and the pump are quiet."},
	{"speaker": "ODUYA", "kind": "earth", "text": "First thing to cast: support beams. Our drift model says the second stage of the cut is in fractured rock. No cutting there until the ceiling is held up."},
	{"speaker": "E-1", "kind": "explorer", "text": "A whole building falling from the sky. For us. I will stand a respectful distance away."},
]

var FINAL_LINES := [
	{"speaker": "VESTA", "kind": "computer", "text": "Meridian channel open. Uploading the mine log, furnace log and windbreak survey."},
	{"speaker": "VOSS", "kind": "earth", "text": "A working mine, a furnace, a cutter drum made of the planet itself. And the far beds sheltered by walls you cast. That's not a camp any more. That's a settlement."},
	{"speaker": "SATO", "kind": "earth", "text": "The Gravel Fan and the Crater Rim stop flinching every time the wind gets up. I can see the difference from here."},
	{"speaker": "ODUYA", "kind": "earth", "text": "Ferrolite holds well. Next we want beams and plates for real buildings outside the ship. Plans are in the works."},
	{"speaker": "E-1", "kind": "explorer", "text": "[proud chirps] The big orange one digs, the little one carries, the hot room cooks the rocks. And I tell everyone where to go."},
	{"speaker": "VESTA", "kind": "computer", "text": "Log updated. Ferrolite production: established. Chapter complete."},
]


func f(flag: String) -> bool:
	return GameState.has_flag(flag)


func _raise(flag: String) -> bool:
	return GameState.set_flag(flag)


func say(speaker: String, text: String, kind := "computer") -> void:
	Mission.say(speaker, text, kind)


static func ground(p: Vector2, lift := 0.0) -> Vector3:
	return Chapter2.ground(p, lift)


func active() -> bool:
	return GameState.active and f(Chapter3.CH3)


# ------------------------------------------------------------------- state

func m() -> Dictionary:
	if not GameState.data.has("mine") or typeof(GameState.data["mine"]) != TYPE_DICTIONARY:
		GameState.data["mine"] = {}
	var d: Dictionary = GameState.data["mine"]
	var defaults := {
		"motor_carry": false,
		"stakes": [],
		"quality": 0.0,
		"mx": {"loc": "garage", "x": MX_DOOR.x, "z": MX_DOOR.y, "yaw": 0.0, "task": "", "t": 0.0, "dur": 0.0},
		"stage": 0,
		"supported": 1,
		"chute": 0,
		"rover_ore": 0,
		"mined": 0,
		"furnace": {"mode": "idle", "ore": 0, "t": 0.0, "dur": 0.0, "mould": ""},
		"mould": "beams",
		"windbreaks": [],
		"sand": false,
		"racks": 3,
	}
	for k in defaults:
		if not d.has(k) or typeof(d[k]) != typeof(defaults[k]) and not (_num(d[k]) and _num(defaults[k])):
			d[k] = defaults[k]
	return d


static func _num(v: Variant) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT


func mx() -> Dictionary:
	return m()["mx"]


func mx_pos() -> Vector2:
	return Vector2(float(mx()["x"]), float(mx()["z"]))


func mx_loc() -> String:
	return str(mx()["loc"])


func mx_task() -> String:
	return str(mx()["task"])


func mx_progress() -> float:
	return clampf(float(mx()["t"]) / maxf(float(mx()["dur"]), 0.01), 0.0, 1.0)


func furnace() -> Dictionary:
	return m()["furnace"]


func stage() -> int:
	return int(m()["stage"])


func chute() -> int:
	return int(m()["chute"])


func rover_ore() -> int:
	return int(m()["rover_ore"])


func quality() -> float:
	return float(m()["quality"])


func stakes() -> Array:
	return m()["stakes"]


func windbreaks() -> Array:
	return m()["windbreaks"]


func has_windbreak(p: String) -> bool:
	return GameState.data.has("mine") and p in windbreaks()


func furnace_open() -> bool:
	return f(FOUNDRY)


## A point inside (or beside) the foundry module, from its local offset.
static func foundry(local: Vector2) -> Vector2:
	return FOUNDRY_SITE + local


static func foundry_g(local: Vector2, lift := 0.0) -> Vector3:
	var q := FOUNDRY_SITE + local
	return Vector3(q.x, foundry_floor() + lift, q.y)


## Height of the levelled pad (the ground at the site's centre).
static func foundry_floor() -> float:
	return Terrain.height(FOUNDRY_SITE.x, FOUNDRY_SITE.y) + 0.04


func in_foundry(p: Vector2) -> bool:
	var d := p - FOUNDRY_SITE
	return absf(d.x) < FOUNDRY_HALF.x and absf(d.y) < FOUNDRY_HALF.y


## Minutes until the module lands (while the drop is on its way), else -1.
func drop_eta() -> float:
	if not f(FOUNDRY_PAD) or f(FOUNDRY_DROP):
		return -1.0
	return maxf(float(m().get("drop_at", 0.0)) - GameState.clock(), 0.0)


func drift_sanded() -> bool:
	return GameState.data.has("mine") and bool(m()["sand"])


func inv(k: String) -> int:
	return Works.inv(k)


func player_xz() -> Vector2:
	return Chapter3.player_xz()


# ----------------------------------------------------------- MX-3 repairs

## The repair steps in order, each {id, done, state, label, why}. state: done, ready (E at
## the MX-3 does it now), order (E at the MX-3 starts it), busy (a job is running),
## elsewhere (the next move is somewhere else), blocked (cannot start: why).
func repair_steps() -> Array:
	var out := []
	# 1. Control core.
	var st := "order"
	var why := ""
	var label := "Print a new control core (%s)" % _cost_text(CORE_COST)
	if f(CORE):
		st = "done"
	elif inv("mx_core") > 0:
		st = "ready"
		label = "Fit the new control core"
	elif Works.has_open("fab_mx_core"):
		st = "busy"
		label = "Control core: %s" % Works.job_status(Works.find_job("fab_mx_core"))
	elif Chapter3.part_state("core") != "salvaged":
		st = "blocked"
		why = "The core prints on a frame cut from the avionics core casing, the piece of the ship that fell north-west of the lake. Bring it in with R-2 and salvage it at the work area."
	out.append({"id": "core", "state": st, "label": label, "why": why})
	# 2. Drive motor from the cargo hold.
	st = "elsewhere"
	label = "Fetch the spare drive motor (crate C-7, cargo hold)"
	if f(MOTOR):
		st = "done"
	elif bool(m()["motor_carry"]):
		st = "ready"
		label = "Swap in the spare drive motor"
	out.append({"id": "motor", "state": st, "label": label, "why": ""})
	# 3. Track: the heavy unit lifts it.
	st = "order"
	label = "Call the heavy unit to lift the MX-3 (track refit)"
	why = ""
	if f(TRACK):
		st = "done"
	elif Works.has_open("mx_track"):
		st = "busy"
		label = "Track refit: %s" % Works.job_status(Works.find_job("mx_track"))
	elif not bool(Works.robot()["awake"]):
		st = "blocked"
		why = "The heavy unit is dormant."
	out.append({"id": "track", "state": st, "label": label, "why": why})
	# 4. Temporary cutter drum.
	st = "order"
	label = "Print a temporary cutter drum (%s)" % _cost_text(DRUM_COST)
	if f(DRUM_TEMP):
		st = "done"
	elif inv("temp_drum") > 0:
		st = "ready"
		label = "Fit the temporary cutter drum"
	elif Works.has_open("fab_temp_drum"):
		st = "busy"
		label = "Temporary drum: %s" % Works.job_status(Works.find_job("fab_temp_drum"))
	out.append({"id": "drum", "state": st, "label": label, "why": ""})
	# 5. Boom ram.
	out.append({"id": "ram", "state": "done" if f(RAM) else "ready", "label": "Replace the boom ram's hydraulic line (%s)" % _cost_text(RAM_COST), "why": ""})
	# 6. Test cycle once everything is on.
	var all := true
	for s in out:
		if str(s["state"]) != "done":
			all = false
	out.append({"id": "test", "state": "done" if f(MX_READY) else ("ready" if all else "blocked"), "label": "Run a test cycle", "why": "Finish the repairs first."})
	return out


func repairs_left() -> int:
	var n := 0
	for s in repair_steps():
		if str(s["state"]) != "done":
			n += 1
	return n


## The first step [E] at the MX-3 can do now, or {}.
func _next_miner_step() -> Dictionary:
	for s in repair_steps():
		if str(s["state"]) in ["ready", "order"]:
			return s
	return {}


func _cost_text(c: Dictionary) -> String:
	var parts := []
	for k in c:
		parts.append("%s ×%d" % [Works.item_name(k).to_lower(), int(c[k])])
	return ", ".join(parts)


func _missing(c: Dictionary) -> String:
	return Works.missing_text(c)


## Ship stock still needed for the repairs and the head-frame that is not in storage.
func stock_short() -> bool:
	var need := {}
	if not f(CORE) and inv("mx_core") == 0 and not Works.has_open("fab_mx_core"):
		for k in CORE_COST:
			need[k] = int(need.get(k, 0)) + int(CORE_COST[k])
	if not f(DRUM_TEMP) and inv("temp_drum") == 0 and not Works.has_open("fab_temp_drum"):
		for k in DRUM_COST:
			need[k] = int(need.get(k, 0)) + int(DRUM_COST[k])
	if not f(RAM):
		for k in RAM_COST:
			need[k] = int(need.get(k, 0)) + int(RAM_COST[k])
	if not f(HEADFRAME) and not Works.has_open("build_headframe"):
		for k in HEADFRAME_COST:
			need[k] = int(need.get(k, 0)) + int(HEADFRAME_COST[k])
	return _missing(need) != ""


func _miner() -> Dictionary:
	if mx_loc() != "garage":
		return {"ok": true, "info": "The MX-3's stall is empty: it is out at the mine."}
	if f(MX_READY):
		if not f(APPROVED):
			return {"ok": true, "info": "MX-3 repaired and tested. It waits for the Meridian to approve a mine site."}
		if not f(ORE_FOUND):
			return {"ok": true, "info": "MX-3 ready. First check the rust outcrop the Meridian found: confirm the ore at the pebbles below it."}
		mx()["loc"] = "driving"
		mx()["task"] = "drive"
		mx()["x"] = MX_DOOR.x
		mx()["z"] = MX_DOOR.y
		fx.emit("mx_leave", Vector3.ZERO)
		say("VESTA", "MX-3 rolling out through the garage door, heading for the outcrop. Speed six metres a minute.")
		say("E-1", "Go on, big orange. Go and dig.", "explorer")
		Mission.autosave_requested.emit("mx_out")
		Works.changed.emit()
		return {"ok": true, "info": "The MX-3 drives out of the garage toward the rust outcrop east of the lake."}
	var s := _next_miner_step()
	if s.is_empty():
		var lines := []
		for t in repair_steps():
			if str(t["state"]) != "done":
				lines.append(str(t["label"]) + ("" if str(t["why"]) == "" or str(t["state"]) != "blocked" else " — " + str(t["why"])))
		return {"ok": true, "info": "MX-3 repairs: %s." % "; ".join(lines)}
	match str(s["id"]):
		"core":
			if str(s["state"]) == "ready":
				Works.add_items({"mx_core": -1})
				_raise(CORE)
				GameState.advance_clock(10.0)
				fx.emit("repair", Vector3.ZERO)
				say("VESTA", "Control core seated. MX-3 diagnostics online: it reports a burnt drive motor, a thrown track, no drum, a snapped ram. It is very honest.")
				return _repaired("Control core fitted. The MX-3's status lights come on.")
			var miss := _missing(CORE_COST)
			if miss != "":
				return {"ok": false, "reason": "The fabricator needs %s for the core. %s" % [miss, _strip_hint()]}
			Works.queue("fab_mx_core", Vector2.ZERO, CORE_COST)
			return {"ok": true, "info": "Control core queued at the fabricator (about 10 min). Fit it here when it is done."}
		"motor":
			m()["motor_carry"] = false
			_raise(MOTOR)
			GameState.advance_clock(15.0)
			GameState.drain(1.0)
			fx.emit("repair", Vector3.ZERO)
			return _repaired("Burnt motor out, spare motor in. The tarp comes off the drive bay.")
		"track":
			Works.queue("mx_track", WorldLayout.HEAVY_HOME, {}, {"fixed": true})
			say("VESTA", "%s ordered into the garage to lift the MX-3." % Mission.HEAVY_SERIAL)
			return {"ok": true, "info": "The heavy unit will come in, lift the MX-3 and hold it while you refit the track."}
		"drum":
			if str(s["state"]) == "ready":
				Works.add_items({"temp_drum": -1})
				_raise(DRUM_TEMP)
				GameState.advance_clock(10.0)
				fx.emit("repair", Vector3.ZERO)
				return _repaired("Temporary cutter drum on the boom. Printed alloy: it will cut, slowly.")
			var miss2 := _missing(DRUM_COST)
			if miss2 != "":
				return {"ok": false, "reason": "The fabricator needs %s for the drum. %s" % [miss2, _strip_hint()]}
			Works.queue("fab_temp_drum", Vector2.ZERO, DRUM_COST)
			return {"ok": true, "info": "Temporary cutter drum queued at the fabricator (about 12 min). Fit it here when it is done."}
		"ram":
			var miss3 := _missing(RAM_COST)
			if miss3 != "":
				return {"ok": false, "reason": "The ram's new line needs %s. %s" % [miss3, _strip_hint()]}
			Works.add_items({"polymer": -int(RAM_COST["polymer"])})
			_raise(RAM)
			GameState.advance_clock(10.0)
			fx.emit("repair", Vector3.ZERO)
			return _repaired("New hydraulic line on the boom ram. It holds pressure.")
		"test":
			_raise(MX_READY)
			GameState.advance_clock(5.0)
			fx.emit("test_cycle", Vector3.ZERO)
			say("VESTA", "Test cycle: drive forward, reverse, boom up, drum spin. MX-3 operational.")
			say("E-1", "It rumbles! In a good way. I think.", "explorer")
			GameState.add_journal("note_mx3", "note", "The MX-3 lives",
				"New core, spare motor, track back on, a printed drum and a new line on the boom. It drove one metre forward and one metre back, and lifted its arm like it was waving. The Meridian wants to know where to point it next.")
			Mission.autosave_requested.emit("mx_ready")
			return {"ok": true, "anim": "happy", "info": "Test cycle complete: the MX-3 drives, lifts its boom and spins its drum. Report to the Meridian."}
	return {"ok": false, "reason": "Nothing to do on the MX-3 right now."}


func _repaired(text: String) -> Dictionary:
	Works.changed.emit()
	Mission.autosave_requested.emit("mx_repair")
	var left := repairs_left()
	return {"ok": true, "anim": "tool", "info": text + (" %d repair step%s left." % [left, "" if left == 1 else "s"] if left > 0 else "")}


func _strip_hint() -> String:
	if int(m()["racks"]) > 0:
		return "The damaged cargo racks at the work area can be stripped for material."
	return "Salvage ship parts with R-2 for more."


# ------------------------------------------------------------ seismic survey

func in_survey(p: Vector2) -> bool:
	return p != Vector2.INF and p.distance_to(SURVEY_CENTER) <= SURVEY_R


func stake_pos(i: int) -> Vector2:
	var s: Array = stakes()[i]
	return Vector2(float(s[0]), float(s[1]))


func echo_at(p: Vector2) -> int:
	return int(clampf(100.0 - 5.5 * p.distance_to(VEIN), 8.0, 98.0))


func stake_problem(p: Vector2) -> String:
	if not in_survey(p):
		return "Outside the survey ring. Drive into it."
	for i in stakes().size():
		var d := p.distance_to(stake_pos(i))
		if d < STAKE_SPACING:
			return "Too close to stake %d (%.0f m). Keep %d m apart." % [i + 1, d, int(STAKE_SPACING)]
	return ""


func _place_stake() -> Dictionary:
	var p := spot
	var why := stake_problem(p)
	if why != "":
		return {"ok": false, "reason": why}
	var e := echo_at(p)
	stakes().append([p.x, p.y, e])
	GameState.drain(0.6)
	fx.emit("stake", ground(p))
	var n := stakes().size()
	var word := "strong" if e >= 65 else ("fair" if e >= 40 else "weak")
	if n >= STAKES:
		_finish_survey()
	else:
		Mission.autosave_requested.emit("stake")
	Works.changed.emit()
	return {"ok": true, "anim": "tool", "info": "Stake %d driven. Thump test: %s echo (%d). %s" % [n, word, e,
		"%d more to place." % (STAKES - n) if n < STAKES else "Survey complete: the echoes go to the Meridian from the terminal."]}


func _pull_stake(i: int) -> Dictionary:
	if f(STAKED):
		return {"ok": true, "info": "Seismic stake %d: echo %d. The survey is with the Meridian." % [i + 1, int((stakes()[i] as Array)[2])]}
	stakes().remove_at(i)
	Works.changed.emit()
	return {"ok": true, "anim": "tool", "info": "Stake pulled up. Place it again somewhere else in the ring."}


func _finish_survey() -> void:
	var sum := 0.0
	var best := 0
	for s in stakes():
		sum += float(s[2])
		best = maxi(best, int(s[2]))
	m()["quality"] = clampf((sum / stakes().size() * 0.5 + best * 0.5) / 100.0, 0.2, 1.0)
	_raise(STAKED)
	GameState.add_journal("reading_seismic", "reading", "Seismic survey", cross_section())
	say("VESTA", "Three stakes in. Echo data compiled into a cross-section. Send it to the Meridian from the terminal.")
	Mission.autosave_requested.emit("staked")


## A text cross-section of the survey: one line per stake, a bar for its echo.
func cross_section() -> String:
	var lines := ["Seismic cross-section, ring east of the lake (echo 0–100):"]
	var order := range(stakes().size())
	order.sort_custom(func(a: int, b: int) -> bool: return stake_pos(a).x < stake_pos(b).x)
	for i in order:
		var e := int((stakes()[i] as Array)[2])
		lines.append("Stake %d  %s %d" % [i + 1, "█".repeat(int(e / 10.0)) + "░".repeat(10 - int(e / 10.0)), e])
	lines.append("Survey quality: %d%%. %s" % [int(quality() * 100.0), quality_word()])
	return "\n".join(lines)


func quality_word() -> String:
	if quality() >= 0.7:
		return "The stakes sat over the thick of the vein."
	if quality() >= 0.45:
		return "The vein is there; the survey caught its edge."
	return "Weak echoes: the drift will find the vein, but thin."


func _approve_lines() -> Array:
	var q := quality()
	var verdict := "Strong echoes. The vein runs thick under the ridge, and it surfaces as that rust outcrop. That's where we cut." if q >= 0.7 \
		else ("Fair echoes. You caught the edge of it; the thick part sits further under the ridge. The outcrop is still our best way in." if q >= 0.45
		else "Weak echoes, I won't pretend otherwise. But the vein is there, and it surfaces at that rust outcrop. Runs will be leaner.")
	return [
		{"speaker": "VESTA", "kind": "computer", "text": "Meridian channel open. Uploading the seismic cross-section."},
		{"speaker": "ODUYA", "kind": "earth", "text": verdict},
		{"speaker": "VOSS", "kind": "earth", "text": "Approved. Mine site: the rust outcrop on the ridge north-east of the lake. There are green-sheened pebbles at its foot. Scan them first, so we know it's ore and not just rust."},
		{"speaker": "VOSS", "kind": "earth", "text": "Then send the MX-3 out. Your heavy unit can put up a small head-frame with an ore chute; R-2 hauls the ore from there."},
		{"speaker": "E-1", "kind": "explorer", "text": "A mine. We are going to have a mine."},
	]


# ------------------------------------------------------------------- mine

func _pebbles() -> Dictionary:
	if not f(APPROVED):
		return {"ok": true, "anim": "curious", "info": "Pebbles with a faint green sheen, heavy for their size. The rock above is rust-coloured."}
	if _raise(ORE_FOUND):
		fx.emit("sample", ground(PEBBLES))
		GameState.add_journal("reading_ferrolite", "reading", "Ore at the outcrop",
			"Green-sheened pebbles below the rust outcrop. Density 5.6. Strongly magnetic. Glassy veins of something like olivine. VESTA's assay agrees with the Meridian's: iron-bearing ore, rich. Working name: ferrolite.")
		say("VESTA", "Assay: iron-bearing ore, dense and rich. It matches the deep magnetic return. The MX-3 can go.")
		Mission.autosave_requested.emit("ore_found")
		Works.changed.emit()
		return {"ok": true, "anim": "happy", "info": "Ore confirmed: dense, magnetic, iron-bearing. Send the MX-3 out from the garage."}
	return {"ok": true, "info": "Ferrolite pebbles, weathered out of the outcrop above."}


func can_cut() -> String:
	if mx_loc() != "mine":
		return "The MX-3 is not at the mine."
	if mx_task() == "cut":
		return "The MX-3 is already cutting."
	if not f(HEADFRAME):
		return "No head-frame yet: the ore would have nowhere to go. Order it at the chute site."
	if drift_sanded():
		return "Sand from the storm is banked against the drift mouth. Dig it out first."
	if Weather.in_storm():
		return "Not in a dust storm."
	if stage() + 1 > int(m()["supported"]):
		return "Fractured rock ahead: the ceiling needs ferrolite supports (support beam ×2) before the next cut."
	if chute() > HOPPER_FULL:
		return "The chute is full (%d ore). Haul it to the foundry with R-2 first." % chute()
	return ""


func cut_minutes() -> float:
	return 28.0 if f(DRUM_CAST) else 45.0


func stage_yield(n: int) -> int:
	var q := quality()
	match n:
		1:
			return 6 + int(round(2.0 * q))
		2:
			return 6 + int(round(4.0 * q))
	return 5 + int(round(5.0 * q))


func _drift() -> Dictionary:
	if drift_sanded():
		m()["sand"] = false
		GameState.drain(1.0)
		fx.emit("sample", ground(MOUTH))
		Works.changed.emit()
		Mission.autosave_requested.emit("drift_sand")
		return {"ok": true, "anim": "tool", "info": "Sand dug out of the drift mouth. The MX-3 can cut again."}
	if mx_task() == "cut":
		return {"ok": true, "info": "MX-3 cutting stage %d: %d%%." % [stage() + 1, int(mx_progress() * 100.0)]}
	if stage() + 1 > int(m()["supported"]) and mx_loc() == "mine":
		if inv("beam") < 2:
			return {"ok": false, "reason": "The next stage is fractured rock: it needs support beam ×2 (cast them at the foundry)."}
		Works.add_items({"beam": -2})
		m()["supported"] = int(m()["supported"]) + 1
		GameState.advance_clock(15.0)
		GameState.drain(1.0)
		fx.emit("supports", ground(MOUTH))
		if _raise(SUPPORTS):
			say("VESTA", "Supports set: two ferrolite beams and a cap across the drift. The ceiling is held.")
			say("E-1", "Made of the mountain, holding up the mountain.", "explorer")
		Works.changed.emit()
		Mission.autosave_requested.emit("supports")
		return {"ok": true, "anim": "tool", "info": "Ferrolite supports set in the drift. The MX-3 can cut the next stage."}
	var why := can_cut()
	if why != "":
		return {"ok": false, "reason": why}
	mx()["task"] = "cut"
	mx()["t"] = 0.0
	mx()["dur"] = cut_minutes()
	say("VESTA", "MX-3 cutting stage %d of the drift. About %d minutes%s." % [stage() + 1, int(cut_minutes()), "" if f(DRUM_CAST) else " with the printed drum"])
	Works.changed.emit()
	Mission.autosave_requested.emit("cut")
	return {"ok": true, "info": "The MX-3 lowers its boom and starts cutting into the outcrop."}


func _chute() -> Dictionary:
	if not f(HEADFRAME):
		if Works.has_open("build_headframe"):
			return {"ok": true, "info": "Head-frame: %s." % Works.job_status(Works.find_job("build_headframe"))}
		if not f(ORE_FOUND):
			return {"ok": true, "info": "Flat ground at the foot of the ridge."}
		var miss := _missing(HEADFRAME_COST)
		if miss != "":
			return {"ok": false, "reason": "The head-frame needs %s. %s" % [miss, _strip_hint()]}
		Works.queue("build_headframe", CHUTE + Vector2(0, 3.0), HEADFRAME_COST)
		say("VESTA", "%s will build the head-frame and ore chute here." % Mission.HEAVY_SERIAL)
		return {"ok": true, "info": "Head-frame ordered: the heavy unit drives out and builds it."}
	if chute() <= 0:
		return {"ok": true, "info": "Ore chute: empty. The MX-3 tips its hopper here after each cut."}
	if not f(FOUNDRY):
		return {"ok": true, "info": "Ore chute: %d ore. Nowhere to take it yet: it waits here until the foundry is set up. %s" % [chute(),
			"Report the first cut to the Meridian at the terminal." if not f(FURNACE_TALK) else ""]}
	if rover_ore() >= ROVER_LOAD:
		return {"ok": false, "reason": "R-2's bed is full. Unload it first."}
	if not Habitat.rover_near(CHUTE, 7.0):
		return {"ok": false, "reason": "Bring R-2 here ([R] calls it to follow you): the chute pours ore onto its bed."}
	if str(Habitat.rover()["cargo"]) == "veil" or Chapter3.parts_in("rover") > 0:
		return {"ok": false, "reason": "R-2's bed is in use. Unload it at the cargo pad first."}
	var n := mini(chute(), ROVER_LOAD - rover_ore())
	m()["chute"] = chute() - n
	m()["rover_ore"] = rover_ore() + n
	Habitat.rover()["cargo"] = "ore"
	Habitat.rover()["follow"] = true
	Habitat.rover()["goto"] = []
	fx.emit("ore_load", ground(CHUTE))
	Habitat.changed.emit()
	Works.changed.emit()
	Mission.autosave_requested.emit("ore_load")
	return {"ok": true, "anim": "tool", "info": "The chute gate opens: %d ore rattles onto R-2's bed. Unload it at the %s.%s" % [n,
		"foundry hopper" if f(FOUNDRY) else "cargo pad by the ramp",
		" %d more wait in the chute." % chute() if chute() > 0 else ""]}


func _unload_ore(hopper := false) -> Dictionary:
	var at := foundry(L_HOPPER) if hopper else Habitat.LOADER
	if not Habitat.rover_near(at, 7.5):
		return {"ok": false, "reason": "Bring R-2 to the %s first: the ore is on its bed. [R] calls it to follow you." % ("foundry hopper" if hopper else "cargo pad")}
	var n := rover_ore()
	m()["rover_ore"] = 0
	Habitat.rover()["cargo"] = ""
	Works.add_items({"ore": n})
	fx.emit("ore_unload", ground(at))
	if hopper:
		Habitat.changed.emit()
		Works.changed.emit()
		Mission.autosave_requested.emit("ore_unload")
		if _raise(FIRST_ORE):
			say("VESTA", "First ferrolite ore in the foundry hopper. Ready to smelt.")
		return {"ok": true, "anim": "tool", "info": "R-2 tips %d ore into the foundry hopper (%d ore in stock)." % [n, inv("ore")]}
	Habitat.changed.emit()
	_raise(FIRST_ORE)
	Works.changed.emit()
	Mission.autosave_requested.emit("ore_unload")
	return {"ok": true, "anim": "tool", "info": "R-2 tips %d ore onto the cargo pad; the conveyor takes it into the hold (%d ore in storage)." % [n, inv("ore")]}


func _mx3() -> Dictionary:
	if inv("cutter_drum") > 0 and not f(DRUM_CAST):
		if mx_task() == "cut":
			return {"ok": false, "reason": "Wait until the MX-3 finishes this cut."}
		Works.add_items({"cutter_drum": -1})
		_raise(DRUM_CAST)
		GameState.advance_clock(20.0)
		GameState.drain(1.5)
		fx.emit("drum", ground(mx_pos()))
		say("VESTA", "Ferrolite cutter drum fitted. Cut time per stage down from 45 to 28 minutes.")
		say("E-1", "It digs with its own planet now. That feels right.", "explorer")
		Works.changed.emit()
		Mission.autosave_requested.emit("drum_cast")
		return {"ok": true, "anim": "tool", "info": "The printed drum comes off, the cast ferrolite drum goes on. Faster cuts from now."}
	match mx_task():
		"cut":
			return {"ok": true, "info": "MX-3 cutting stage %d: %d%%." % [stage() + 1, int(mx_progress() * 100.0)]}
		"drive":
			return {"ok": true, "info": "MX-3 on its way to the outcrop."}
	return {"ok": true, "info": "MX-3 at the drift. %d stage%s cut, %d ore mined so far. Drum: %s." % [stage(), "" if stage() == 1 else "s",
		int(m()["mined"]), "cast ferrolite" if f(DRUM_CAST) else "printed alloy (slow)"]}


# ------------------------------------------------------------------ foundry

func _foundry_site() -> Dictionary:
	if f(FOUNDRY_PAD):
		return {"ok": true, "info": "Foundry pad: levelled and anchored." + (" The module lands in about %d minutes." % ceili(drop_eta()) if drop_eta() >= 0.0 else "")}
	if Works.has_open("foundry_pad"):
		return {"ok": true, "info": "Foundry pad: %s." % Works.job_status(Works.find_job("foundry_pad"))}
	Works.queue("foundry_pad", FOUNDRY_SITE + Vector2(0.0, 1.5), {})
	say("VESTA", "%s will level the foundry pad here. The Meridian launches the module once it is anchored." % Mission.HEAVY_SERIAL)
	return {"ok": true, "info": "Pad ordered: the heavy unit drives out and levels the ground."}


func _foundry_module() -> Dictionary:
	if f(FOUNDRY):
		return {"ok": true, "info": "Foundry module: bolted down, powered."}
	if Works.has_open("foundry_hookup"):
		return {"ok": true, "info": "Foundry module: %s." % Works.job_status(Works.find_job("foundry_hookup"))}
	Works.queue("foundry_hookup", FOUNDRY_SITE + Vector2(-7.0, 0.5), {})
	say("VESTA", "%s will bolt the module down and run the power cable from the ship." % Mission.HEAVY_SERIAL)
	return {"ok": true, "info": "Set-up ordered: the heavy unit bolts it down and lays the power cable."}


func _hopper() -> Dictionary:
	if rover_ore() > 0:
		return _unload_ore(true)
	return {"ok": true, "info": "Foundry hopper: %d ore in stock. R-2 tips ore in here straight from the chute." % inv("ore")}


# ------------------------------------------------------------- furnace

func smelting() -> bool:
	return str(furnace()["mode"]) != "idle"


func furnace_progress() -> float:
	return clampf(float(furnace()["t"]) / maxf(float(furnace()["dur"]), 0.01), 0.0, 1.0)


func furnace_rate() -> float:
	if Weather.in_storm():
		return 0.0
	return NIGHT_RATE if Habitat.is_night() else 1.0


func furnace_status() -> String:
	var fz := furnace()
	match str(fz["mode"]):
		"smelt":
			return "smelting %d ore (%d%%)%s" % [int(fz["ore"]), int(furnace_progress() * 100.0), _rate_note()]
		"cast":
			return "casting %s (%d%%)%s" % [str(MOULD[str(fz["mould"])]["name"]).to_lower(), int(furnace_progress() * 100.0), _rate_note()]
	return "idle"


func _rate_note() -> String:
	if Weather.in_storm():
		return ", paused: the storm limits reactor load"
	if Habitat.is_night():
		return ", night tariff: faster"
	return ""


func _furnace() -> Dictionary:
	if smelting():
		return {"ok": true, "info": "Furnace %s." % furnace_status()}
	if Weather.in_storm():
		return {"ok": false, "reason": "Not during a storm: the reactor load is limited while it blows."}
	var n := mini(inv("ore"), 6)
	n -= n % 2
	if n < 2:
		return {"ok": false, "reason": "The furnace takes ore two at a time; storage holds %d. Haul ore from the mine to the foundry hopper." % inv("ore")}
	Works.add_items({"ore": -n})
	var fz := furnace()
	fz["mode"] = "smelt"
	fz["ore"] = n
	fz["t"] = 0.0
	fz["dur"] = SMELT_MINUTES * n / 2.0
	fx.emit("smelt", Vector3.ZERO)
	say("VESTA", "Induction furnace on. %d ore in the crucible: %d ingot%s in about %d minutes%s." % [n, int(n / 2.0), "" if n == 2 else "s",
		int(float(fz["dur"]) / furnace_rate()) if furnace_rate() > 0.0 else int(fz["dur"]), " (night tariff)" if Habitat.is_night() else ""])
	Works.changed.emit()
	Mission.autosave_requested.emit("smelt")
	return {"ok": true, "anim": "tool", "info": "Ore into the crucible, lid down, coils on. The furnace hums up to heat."}


func _casting() -> Dictionary:
	if smelting():
		return {"ok": true, "info": "Furnace %s. Casting waits until it is free." % furnace_status()}
	if Weather.in_storm():
		return {"ok": false, "reason": "Not during a storm: the reactor load is limited while it blows."}
	var k := str(m()["mould"])
	var md: Dictionary = MOULD[k]
	if k == "drum" and (f(DRUM_CAST) or inv("cutter_drum") > 0):
		return {"ok": false, "reason": "The cutter drum is already cast. Choose another mould at the mould rack."}
	if inv("ferrolite") < int(md["in"]):
		return {"ok": false, "reason": "The %s mould takes ferrolite ingot ×%d; storage holds %d. Smelt ore first." % [str(md["name"]).to_lower(), int(md["in"]), inv("ferrolite")]}
	Works.add_items({"ferrolite": -int(md["in"])})
	var fz := furnace()
	fz["mode"] = "cast"
	fz["mould"] = k
	fz["t"] = 0.0
	fz["dur"] = float(md["minutes"])
	fx.emit("cast", Vector3.ZERO)
	Works.changed.emit()
	Mission.autosave_requested.emit("cast")
	return {"ok": true, "anim": "tool", "info": "Ingots back into the crucible; the crane tips the melt into the %s mould. About %d minutes, then the quench tank." % [str(md["name"]).to_lower(), int(md["minutes"])]}


func moulds_available() -> Array:
	var out := ["beams"]
	if f(SUPPORTS) or stage() >= 2:
		out.append("drum")
	if f(DRUM_CAST):
		out.append("plates")
	return out


func _moulds() -> Dictionary:
	var av := moulds_available()
	var i := av.find(str(m()["mould"]))
	m()["mould"] = str(av[(i + 1) % av.size()])
	Works.changed.emit()
	var md: Dictionary = MOULD[str(m()["mould"])]
	var outs := []
	for it in md["out"]:
		outs.append("%s ×%d" % [Works.item_name(it).to_lower(), int(md["out"][it])])
	return {"ok": true, "info": "Mould set: %s. Takes ferrolite ingot ×%d, makes %s.%s" % [str(md["name"]).to_lower(), int(md["in"]), ", ".join(outs),
		"" if av.size() == MOULD_ORDER.size() else " More moulds unlock as the Meridian sends their drawings."]}


# --------------------------------------------------------------- windbreaks

func windbreak_beds_left() -> Array:
	return WINDBREAK_BEDS.filter(func(p: Variant) -> bool: return not has_windbreak(str(p)))


func _windbreak(p: String) -> Dictionary:
	if inv("plate") < PLATES_PER_BREAK:
		return {"ok": false, "reason": "A windbreak takes ferrolite plate ×%d; storage holds %d. Cast plates at the foundry." % [PLATES_PER_BREAK, inv("plate")]}
	if Habitat.is_night():
		return {"ok": false, "reason": "Too dark to set posts in this ground. Wait for daylight."}
	Works.add_items({"plate": -PLATES_PER_BREAK})
	windbreaks().append(p)
	GameState.advance_clock(20.0)
	GameState.drain(1.5)
	fx.emit("windbreak", ground(Habitat.patch_pos(p)))
	Weather.uncover(p)
	Habitat.changed.emit()
	if windbreak_beds_left().is_empty() and _raise(WINDBREAKS):
		say("VESTA", "Both far beds sheltered. Wind at the Gravel Fan and the Crater Rim cut by half; storms can no longer sandblast them.")
		say("E-1", "Walls! Our first walls. Made of our own rock.", "explorer")
	Works.changed.emit()
	Mission.autosave_requested.emit("windbreak")
	return {"ok": true, "anim": "tool", "info": "Ferrolite windbreak raised on the windward side of %s: less wind, and no more storm covers needed there." % Habitat.patch_name(p)}


# ----------------------------------------------------------------- stepping

func step(minutes: float) -> void:
	if not active() or not f(BRIEF):
		return
	var any := false
	var t := mx()
	match str(t["task"]):
		"drive":
			any = true
			var left := minutes
			while left > 0.0:
				var dt := minf(left, 0.5)
				left -= dt
				if _drive_mx(MX_MINE, dt):
					t["task"] = ""
					t["loc"] = "mine"
					t["yaw"] = -PI * 0.5
					if _raise(MX_OUT):
						say("VESTA", "MX-3 at the outcrop. It needs the head-frame and chute before the first cut.")
					Mission.autosave_requested.emit("mx_arrived")
					break
		"cut":
			if not Weather.in_storm() and not drift_sanded():
				any = true
				t["t"] = float(t["t"]) + minutes
				if float(t["t"]) >= float(t["dur"]):
					_finish_cut()
	if f(FOUNDRY_PAD) and not f(FOUNDRY_DROP):
		any = true
		if GameState.clock() >= float(m().get("drop_at", 0.0)) and _raise(FOUNDRY_DROP):
			fx.emit("foundry_drop", foundry_g(Vector2.ZERO))
			say("VESTA", "Supply drop: the foundry module is down on its pad. Parachute away, shell intact.")
			say("E-1", "It landed! Straight on the pad. The Meridian aims very well.", "explorer")
			Mission.autosave_requested.emit("foundry_drop")
	var fz := furnace()
	if str(fz["mode"]) != "idle":
		var rate := furnace_rate()
		if rate > 0.0:
			any = true
			fz["t"] = float(fz["t"]) + minutes * rate
			if float(fz["t"]) >= float(fz["dur"]):
				_finish_furnace()
	if any:
		Works.changed.emit()


func _drive_mx(to: Vector2, dt: float) -> bool:
	var t := mx()
	var p := mx_pos()
	var via := Works.next_waypoint(p, to, "mx")
	var d := via - p
	var step_len := MX_SPEED * dt
	if d.length() <= step_len:
		t["x"] = via.x
		t["z"] = via.y
		return via == to
	var n := d.normalized()
	t["x"] = p.x + n.x * step_len
	t["z"] = p.y + n.y * step_len
	t["yaw"] = atan2(-n.x, -n.y)
	return false


func _finish_cut() -> void:
	var t := mx()
	t["task"] = ""
	t["t"] = 0.0
	m()["stage"] = stage() + 1
	var n := stage_yield(stage())
	m()["chute"] = chute() + n
	m()["mined"] = int(m()["mined"]) + n
	fx.emit("cut_done", ground(CHUTE))
	if _raise(FIRST_CUT):
		say("VESTA", "First stage of the drift cut: %d ore in the chute. The MX-3's sensor log is on its way to the Meridian: report at the terminal." % n)
		say("E-1", "Rocks! Heavy green rocks. Lots of them.", "explorer")
	else:
		say("VESTA", "Drift stage %d cut: %d ore in the chute." % [stage(), n])
	if stage() + 1 > int(m()["supported"]):
		say("VESTA", "MX-3 sensors: fractured rock ahead. The next stage needs supports.")
	Mission.autosave_requested.emit("cut_done")


func _finish_furnace() -> void:
	var fz := furnace()
	if str(fz["mode"]) == "smelt":
		var n := int(int(fz["ore"]) / 2.0)
		Works.add_items({"ferrolite": n})
		say("VESTA", "Smelt done: %d ferrolite ingot%s cooling on the rack." % [n, "" if n == 1 else "s"])
		if _raise(FIRST_INGOT):
			say("E-1", "It glows! Our own metal. I want to touch it. I will not touch it.", "explorer")
			GameState.add_journal("note_first_ingot", "note", "Our own metal",
				"Two lumps of ore went into the crucible and one bright bar came out. It was orange, then red, then dark grey with a green edge. Ferrolite. The first thing ever made here, from here.")
	else:
		var md: Dictionary = MOULD[str(fz["mould"])]
		Works.add_items(md["out"])
		var outs := []
		for it in md["out"]:
			outs.append("%s ×%d" % [Works.item_name(it).to_lower(), int(md["out"][it])])
		say("VESTA", "Cast and quenched: %s." % ", ".join(outs))
	fz["mode"] = "idle"
	fz["ore"] = 0
	fz["t"] = 0.0
	fz["dur"] = 0.0
	fz["mould"] = ""
	fx.emit("furnace_done", Vector3.ZERO)
	Mission.autosave_requested.emit("furnace_done")


## True while chapter 4 work is moving on its own (for "rest until jobs end").
func busy() -> bool:
	if not active() or not GameState.data.has("mine"):
		return false
	if mx_task() == "drive" or (mx_task() == "cut" and not drift_sanded()):
		return true
	if drop_eta() >= 0.0:
		return true
	return smelting()


# ------------------------------------------------------------ job hooks

func on_job_started(j: Dictionary) -> void:
	match str(j["kind"]):
		"mx_track":
			say("VESTA", "%s in the garage. Lifting the MX-3 off the thrown track." % Mission.HEAVY_SERIAL)
		"build_headframe":
			say("VESTA", "%s at the outcrop: raising the head-frame." % Mission.HEAVY_SERIAL)
		"foundry_pad":
			say("VESTA", "%s at the foundry site: levelling the pad." % Mission.HEAVY_SERIAL)
		"foundry_hookup":
			say("VESTA", "%s at the foundry module: bolting it down." % Mission.HEAVY_SERIAL)


func on_job_done(j: Dictionary) -> void:
	match str(j["kind"]):
		"mx_track":
			if _raise(TRACK):
				say("VESTA", "Track refitted and tensioned. %s set the MX-3 back down." % Mission.HEAVY_SERIAL)
				say("E-1", "Thank you, big one. You held it like it weighed nothing.", "explorer")
			Mission.autosave_requested.emit("mx_track")
		"fab_mx_core":
			say("VESTA", "Control core printed. Fit it at the MX-3.")
		"fab_temp_drum":
			say("VESTA", "Temporary cutter drum printed. Fit it at the MX-3.")
		"build_headframe":
			if _raise(HEADFRAME):
				say("VESTA", "Head-frame and ore chute up at the outcrop. The MX-3 can start the drift.")
			Mission.autosave_requested.emit("headframe")
		"foundry_pad":
			if _raise(FOUNDRY_PAD):
				m()["drop_at"] = GameState.clock() + DROP_DELAY
				say("VESTA", "Pad levelled and anchored. The Meridian confirms: the foundry module is on its way down. About %d minutes." % int(DROP_DELAY))
			Mission.autosave_requested.emit("foundry_pad")
		"foundry_hookup":
			if _raise(FOUNDRY):
				say("VESTA", "Foundry module bolted down and powered from the ship. Bring the ore from the chute: R-2 tips it into the hopper on the east wall.")
				say("E-1", "Our own foundry. Outside, where hot things belong.", "explorer")
			Mission.autosave_requested.emit("foundry")


## Storm hook: sand banks against the drift mouth once the mine is open.
func on_storm_over(lines: Array) -> void:
	if not active() or not f(MX_OUT):
		return
	m()["sand"] = true
	lines.append("Mine: sand banked against the drift mouth. The MX-3 sat it out inside, but it cannot cut until the mouth is dug out.")


func storm_repairs() -> Array:
	if drift_sanded():
		return ["dig out the drift mouth at the mine"]
	return []


# ------------------------------------------------------------ interactions

func handles(id: String) -> bool:
	if id == "motor_crate":
		return GameState.active
	if not f(Chapter3.CH3):
		return false
	if id == "terminal":
		return _pending_dialogue() != ""
	if not f(BRIEF):
		return false
	if id in ["miner", "motor_crate"]:
		return true
	if id in ["furnace", "casting", "moulds", "foundry_hopper"]:
		return furnace_open()
	if id == "foundry_site":
		return f(FURNACE_TALK) and not f(FOUNDRY_DROP)
	if id == "foundry_module":
		return f(FOUNDRY_DROP) and not f(FOUNDRY)
	if id == "stake_spot" or id.begins_with("stake_"):
		return f(SURVEY_TALK)
	if id in ["pebbles", "drift", "chute", "mx3"]:
		return true
	if id == "loader":
		return rover_ore() > 0
	if id == "workbench":
		return Chapter3.parts_in("delivered") == 0 and int(m()["racks"]) > 0 and stock_short()
	if id.begins_with("patch_"):
		var p := id.substr(6)
		return p in WINDBREAK_BEDS and f(DRUM_CAST) and not has_windbreak(p) and not Weather.pending() and not Weather.in_storm() \
			and not Weather.flag_broken(p) and not Weather.is_covered(p)
	return false


func prompt(id: String) -> String:
	if id.begins_with("patch_"):
		return "Raise a ferrolite windbreak (plate ×%d)" % PLATES_PER_BREAK
	if id.begins_with("stake_") and id != "stake_spot":
		return "Seismic stake %s" % id.substr(6) if f(STAKED) else "Pull up seismic stake %s" % id.substr(6)
	match id:
		"terminal":
			return "Open the Meridian channel"
		"miner":
			if mx_loc() != "garage":
				return "MX-3 stall (empty)"
			if f(MX_READY):
				return "Send the MX-3 to the outcrop" if f(ORE_FOUND) else "MX-3 (repaired)"
			var s := _next_miner_step()
			return str(s["label"]) if not s.is_empty() else "MX-3 repairs (%d left)" % repairs_left()
		"motor_crate":
			if not f(BRIEF):
				return "Crate C-7"
			if f(MOTOR) or bool(m()["motor_carry"]):
				return "Crate C-7 (empty)"
			return "Take the spare drive motor from crate C-7"
		"foundry_site":
			if f(FOUNDRY_PAD):
				return "Foundry pad (module in %d min)" % ceili(drop_eta())
			if Works.has_open("foundry_pad"):
				return "Foundry pad: %s" % Works.job_status(Works.find_job("foundry_pad"))
			return "Order the foundry pad"
		"foundry_module":
			if Works.has_open("foundry_hookup"):
				return "Foundry module: %s" % Works.job_status(Works.find_job("foundry_hookup"))
			return "Set up the foundry module"
		"foundry_hopper":
			return "Tip %d ore into the foundry hopper" % rover_ore() if rover_ore() > 0 else "Foundry hopper (%d ore)" % inv("ore")
		"furnace":
			return "Furnace: %s" % furnace_status() if smelting() else "Smelt ore (%d in storage)" % inv("ore")
		"casting":
			return "Cast: %s mould (%d ingot%s in storage)" % [str(MOULD[str(m()["mould"])]["name"]).to_lower(), inv("ferrolite"), "" if inv("ferrolite") == 1 else "s"]
		"moulds":
			return "Mould rack: %s (change)" % str(MOULD[str(m()["mould"])]["name"]).to_lower()
		"stake_spot":
			return "Drive seismic stake %d here" % (stakes().size() + 1)
		"pebbles":
			return "Assay the green pebbles" if f(APPROVED) and not f(ORE_FOUND) else "Green-sheened pebbles"
		"drift":
			if drift_sanded():
				return "Dig the sand out of the drift mouth"
			if mx_task() == "cut":
				return "Drift: cutting stage %d (%d%%)" % [stage() + 1, int(mx_progress() * 100.0)]
			if mx_loc() == "mine" and stage() + 1 > int(m()["supported"]):
				return "Set ferrolite supports (beam ×2)"
			if mx_loc() == "mine":
				return "Start cutting: drift stage %d" % (stage() + 1)
			return "Drift site"
		"chute":
			if not f(HEADFRAME):
				return "Order the head-frame and chute (%s)" % _cost_text(HEADFRAME_COST) if f(ORE_FOUND) and not Works.has_open("build_headframe") else "Head-frame site"
			if chute() <= 0:
				return "Ore chute (empty)"
			if not f(FOUNDRY):
				return "Ore chute (%d ore, waiting for the foundry)" % chute()
			if rover_ore() >= ROVER_LOAD:
				return "Ore chute (%d ore; R-2 is full)" % chute()
			return "Load %d ore onto R-2" % mini(chute(), ROVER_LOAD - rover_ore())
		"mx3":
			if inv("cutter_drum") > 0 and not f(DRUM_CAST):
				return "Fit the ferrolite cutter drum"
			return "MX-3"
		"loader":
			return "Unload %d ore for the hold" % rover_ore()
		"workbench":
			return "Strip a damaged cargo rack for material (%d left)" % int(m()["racks"])
	return "Interact"


func availability(id: String) -> String:
	match id:
		"stake_spot":
			if f(STAKED):
				return "The survey is done."
			return stake_problem(spot)
		"miner":
			if mx_loc() == "garage" and not f(MX_READY):
				var s := _next_miner_step()
				if s.is_empty():
					for t in repair_steps():
						if str(t["state"]) == "blocked" and str(t["why"]) != "" and str(t["id"]) != "test":
							return str(t["why"])
	return ""


func act(id: String, _args: Dictionary = {}) -> Dictionary:
	var why := availability(id)
	if why != "":
		return {"ok": false, "reason": why}
	if id.begins_with("patch_"):
		return _windbreak(id.substr(6))
	if id.begins_with("stake_") and id != "stake_spot":
		return _pull_stake(int(id.substr(6)) - 1)
	match id:
		"terminal":
			var d := _pending_dialogue()
			Mission.dialogue_requested.emit(d, _lines(d))
			return {"ok": true, "ui": "dialogue"}
		"miner":
			return _miner()
		"motor_crate":
			if not f(BRIEF):
				return {"ok": true, "info": "Crate C-7: MX-3 spares, sealed for transport. The Meridian's manifest says to leave it closed until the MX-3 is being repaired."}
			if f(MOTOR) or bool(m()["motor_carry"]):
				return {"ok": true, "info": "Crate C-7: packing foam in the shape of a motor."}
			m()["motor_carry"] = true
			Works.changed.emit()
			return {"ok": true, "anim": "tool", "info": "Spare drive motor out of crate C-7. Heavy, but I can roll it. Fit it at the MX-3."}
		"foundry_site":
			return _foundry_site()
		"foundry_module":
			return _foundry_module()
		"foundry_hopper":
			return _hopper()
		"furnace":
			return _furnace()
		"casting":
			return _casting()
		"moulds":
			return _moulds()
		"stake_spot":
			return _place_stake()
		"pebbles":
			return _pebbles()
		"drift":
			return _drift()
		"chute":
			return _chute()
		"mx3":
			return _mx3()
		"loader":
			return _unload_ore()
		"workbench":
			m()["racks"] = int(m()["racks"]) - 1
			Works.add_items(RACKS)
			GameState.advance_clock(15.0)
			Works.changed.emit()
			return {"ok": true, "anim": "tool", "info": "Cargo rack cut up: alloy ×2, polymer ×1 and a control board from its loader into storage."}
	return {"ok": false, "reason": "Nothing to do here."}


# ---------------------------------------------------------------- dialogue

func _pending_dialogue() -> String:
	if not f(Chapter3.CH3):
		return ""
	if not f(BRIEF):
		return "ch4_brief"
	if f(MX_READY) and not f(SURVEY_TALK):
		return "ch4_survey"
	if f(STAKED) and not f(APPROVED):
		return "ch4_approve"
	if f(FIRST_CUT) and not f(FURNACE_TALK):
		return "ch4_furnace"
	if f(WINDBREAKS) and not f(CH4):
		return "ch4_final"
	return ""


func _lines(id: String) -> Array:
	match id:
		"ch4_brief":
			return BRIEF_LINES
		"ch4_survey":
			return SURVEY_LINES
		"ch4_approve":
			return _approve_lines()
		"ch4_furnace":
			return FURNACE_LINES
		"ch4_final":
			return FINAL_LINES
	return []


func handles_dialogue(id: String) -> bool:
	return id in ["ch4_brief", "ch4_survey", "ch4_approve", "ch4_furnace", "ch4_final"]


func complete_dialogue(id: String) -> void:
	var transcript := ""
	for l in _lines(id):
		transcript += "%s: %s\n" % [Mission.NAMES.get(l["speaker"], l["speaker"]), l["text"]]
	match id:
		"ch4_brief":
			if not _raise(BRIEF):
				return
			GameState.data["chapter"] = 4
			m()
			GameState.add_journal("radio_ch4_brief", "radio", "Meridian: the MX-3", transcript.strip_edges())
			Mission.toast.emit("Repair the MX-3 in the garage. [E] at it shows the next step.", "info")
		"ch4_survey":
			if not _raise(SURVEY_TALK):
				return
			GameState.add_journal("radio_ch4_survey", "radio", "Meridian: listen to the ground", transcript.strip_edges())
			Mission.toast.emit("Survey ring east of the lake. Drive three seismic stakes into it.", "info")
		"ch4_approve":
			if not _raise(APPROVED):
				return
			GameState.add_journal("radio_ch4_approve", "radio", "Meridian: mine site approved", transcript.strip_edges())
			Mission.toast.emit("Mine site: the rust outcrop on the ridge. Assay the pebbles at its foot.", "info")
		"ch4_furnace":
			if not _raise(FURNACE_TALK):
				return
			GameState.add_journal("radio_ch4_furnace", "radio", "Meridian: ferrolite", transcript.strip_edges())
			Mission.toast.emit("The Meridian is sending a foundry module. Have the heavy unit level a pad for it, north-east of the ship.", "info")
		"ch4_final":
			if not _raise(CH4):
				return
			GameState.add_journal("radio_ch4_final", "radio", "Meridian: a settlement", transcript.strip_edges())
			GameState.add_journal("expedition_note_4", "note", "Expedition note 4 — Deep iron",
				"Under the ground: ferrolite, a heavy green-black ore. The MX-3 cuts it, R-2 carries it, the furnace turns it into beams, plates and a drum.\nWhat we built with it: supports for the drift, a cutter drum for the MX-3, windbreaks for the far beds.\nCompanions: the big one, the rover, and now the orange one. Three helpers. I still have not named any of them. They have not complained.\nNext: The Meridian talks about buildings. Outside the ship. Ours.")
			Mission.chapter_completed.emit(4)
	Works.changed.emit()
	Mission.autosave_requested.emit(id)


# --------------------------------------------------------------- objective

func objective() -> Dictionary:
	if not f(BRIEF):
		return {"title": "Report to the Meridian", "scene": "interior", "target": ShipLayout.TERMINAL, "marker": true,
			"hint": "Engineering has news about the cave scans. Use the main terminal."}
	if not f(MX_READY):
		return _repair_objective()
	if not f(SURVEY_TALK):
		return {"title": "Report the MX-3 to the Meridian", "scene": "interior", "target": ShipLayout.TERMINAL, "marker": true,
			"hint": "The test cycle passed. Use the main terminal."}
	if not f(STAKED):
		var inside := in_survey(player_xz())
		return {"title": "Place seismic stakes (%d of %d)" % [stakes().size(), STAKES], "scene": "exterior",
			"target": ground(SURVEY_CENTER), "marker": not inside,
			"hint": "The survey ring is east of the lake, at the foot of the ridge. Inside it, press [E] where you want a stake. Keep them %d m apart; stakes over dense rock echo stronger. [E] on a stake pulls it up again." % int(STAKE_SPACING)}
	if not f(APPROVED):
		return {"title": "Send the survey to the Meridian", "scene": "interior", "target": ShipLayout.TERMINAL, "marker": true,
			"hint": "The cross-section is in the journal [J]. The Meridian decides where the drift goes."}
	if not f(ORE_FOUND):
		return {"title": "Assay the pebbles below the rust outcrop", "scene": "exterior", "target": ground(PEBBLES), "marker": true,
			"hint": "Green-sheened pebbles at the foot of the ridge. [E] or scan [Q] near them."}
	if mx_loc() == "garage":
		return {"title": "Send the MX-3 to the outcrop", "scene": "interior", "target": ShipLayout.MINER, "marker": true,
			"hint": "[E] at the MX-3 in the garage. It drives out on its own."}
	if not f(HEADFRAME):
		if Works.has_open("build_headframe"):
			return {"title": "Head-frame: %s" % Works.job_status(Works.find_job("build_headframe")), "scene": "exterior", "target": ground(CHUTE), "marker": false,
				"hint": "The heavy unit is building the head-frame and ore chute. Rest at the terminal or explore meanwhile."}
		return {"title": "Order the head-frame and ore chute", "scene": "exterior", "target": ground(CHUTE), "marker": true,
			"hint": "Beside the outcrop, [E] at the marked site. The heavy unit builds it (%s)." % _cost_text(HEADFRAME_COST) + _stock_hint(HEADFRAME_COST)}
	if mx_loc() == "driving":
		return {"title": "The MX-3 is driving to the outcrop", "scene": "exterior", "target": ground(mx_pos()), "marker": false,
			"hint": "Six metres a minute; it goes round the ship. Rest at the terminal or meet it there."}
	if drift_sanded():
		return {"title": "Dig the sand out of the drift mouth", "scene": "exterior", "target": ground(MOUTH), "marker": true,
			"hint": "The last storm banked sand against the mine. [E] at the drift mouth."}
	if stage() == 0:
		return _cut_objective("Cut the first stage of the drift")
	if not f(FURNACE_TALK):
		return {"title": "Report the first ore to the Meridian", "scene": "interior", "target": ShipLayout.TERMINAL, "marker": true,
			"hint": "The first ore is in the chute. The Meridian has the MX-3's sensor log; use the main terminal."}
	if not f(FOUNDRY):
		return _foundry_objective()
	if not f(FIRST_INGOT):
		var o := _ingots_objective(1)
		if not o.is_empty():
			return o
	if not f(SUPPORTS):
		if inv("beam") < 2:
			var o2 := _cast_objective("beams", "Cast support beams for the drift")
			if not o2.is_empty():
				return o2
		return {"title": "Set ferrolite supports in the drift", "scene": "exterior", "target": ground(MOUTH), "marker": true,
			"hint": "Fractured rock ahead. [E] at the drift mouth with support beam ×2."}
	if stage() < 2:
		return _cut_objective("Cut the second stage of the drift")
	if not f(DRUM_CAST):
		if inv("cutter_drum") > 0:
			return {"title": "Fit the ferrolite cutter drum", "scene": "exterior", "target": ground(mx_pos()), "marker": true,
				"hint": "Take the cast drum out to the MX-3 at the mine and [E] at it. Cuts get much faster."}
		var o3 := _cast_objective("drum", "Cast a ferrolite cutter drum")
		if not o3.is_empty():
			return o3
	if not f(WINDBREAKS):
		var need := windbreak_beds_left().size() * PLATES_PER_BREAK
		if inv("plate") < need:
			var o4 := _cast_objective("plates", "Cast plates for the far-bed windbreaks (%d of %d)" % [inv("plate"), need])
			if not o4.is_empty():
				return o4
		var bed := str(windbreak_beds_left()[0])
		return {"title": "Raise windbreaks at the far beds (%d of %d)" % [WINDBREAK_BEDS.size() - windbreak_beds_left().size(), WINDBREAK_BEDS.size()],
			"scene": "exterior", "target": ground(Habitat.patch_pos(bed)), "marker": true,
			"hint": "[E] at the survey flags of the Gravel Fan and the Crater Rim, by daylight. Plate ×%d each. Sheltered beds need no storm covers." % PLATES_PER_BREAK}
	if not f(CH4):
		return {"title": "Report to the Meridian", "scene": "interior", "target": ShipLayout.TERMINAL, "marker": true,
			"hint": "Mine, foundry and windbreaks are done. Use the main terminal."}
	return {"title": "Chapter 4 complete", "scene": "", "hint": "The mine keeps running: cut more stages, smelt, cast. Chapter 5 is not built yet; explore Ship Valley freely."}


func _repair_objective() -> Dictionary:
	var steps := repair_steps()
	var done := 0
	for s in steps:
		if str(s["state"]) == "done":
			done += 1
	var title := "Repair the MX-3 (%d of %d)" % [done, steps.size()]
	for s in steps:
		var st := str(s["state"])
		if st == "done":
			continue
		if str(s["id"]) == "core" and st == "blocked":
			var ps := Chapter3.part_state("core")
			if ps == "field":
				var pp: Vector2 = Chapter3.PARTS["core"]["pos"]
				return {"title": title + ": bring in the avionics core casing", "scene": "exterior", "target": ground(pp), "marker": true,
					"hint": str(s["why"]) + " R-2's arm lifts it; unload at the cargo pad."}
			if ps == "rover":
				return {"title": title + ": unload the core casing", "scene": "exterior", "target": ground(Habitat.LOADER), "marker": true,
					"hint": "Bring R-2 to the cargo pad by the ramp and unload it."}
			return {"title": title + ": salvage the core casing", "scene": "interior", "target": ShipLayout.WORKBENCH, "marker": true,
				"hint": "[E] at the work area strips it; the frame goes aside for the MX-3's core."}
		if str(s["id"]) == "motor" and st == "elsewhere":
			return {"title": title + ": fetch the spare drive motor", "scene": "interior", "target": MOTOR_CRATE, "marker": true,
				"hint": "The Meridian's manifest puts it in crate C-7, at the east end of the cargo hold."}
		if st == "busy":
			continue
		var cost := {}
		match str(s["id"]):
			"core":
				cost = CORE_COST if st == "order" else {}
			"drum":
				cost = DRUM_COST if st == "order" else {}
			"ram":
				cost = RAM_COST
		var hint := "[E] at the MX-3 in the garage: %s." % str(s["label"]).to_lower()
		if not cost.is_empty() and _missing(cost) != "":
			if int(m()["racks"]) > 0:
				return {"title": title + ": find material", "scene": "interior", "target": ShipLayout.WORKBENCH, "marker": true,
					"hint": "Short of %s. Strip a damaged cargo rack at the work area ([E])." % _missing(cost)}
			hint += " Short of %s: salvage ship parts with R-2." % _missing(cost)
		return {"title": title, "scene": "interior", "target": ShipLayout.MINER, "marker": true, "hint": hint}
	var lines := []
	for s in steps:
		if str(s["state"]) == "busy":
			lines.append(str(s["label"]))
	return {"title": title + ": waiting", "scene": "interior", "target": ShipLayout.MINER, "marker": false,
		"hint": "In progress: %s. Rest at the terminal until jobs finish." % "; ".join(lines)}


func _stock_hint(c: Dictionary) -> String:
	var miss := _missing(c)
	if miss == "":
		return ""
	return " Short of %s: %s" % [miss, _strip_hint()]


func _cut_objective(title: String) -> Dictionary:
	if mx_task() == "cut":
		return {"title": "MX-3 cutting drift stage %d (%d%%)" % [stage() + 1, int(mx_progress() * 100.0)], "scene": "exterior", "target": ground(MOUTH), "marker": false,
			"hint": "About %d minutes per stage. It stops for storms. Rest at the terminal or haul ore meanwhile." % int(cut_minutes())}
	if chute() > HOPPER_FULL or rover_ore() > 0:
		return _haul_objective("Chute full: haul ore to the foundry")
	return {"title": title, "scene": "exterior", "target": ground(MOUTH), "marker": true,
		"hint": "[E] at the drift mouth on the ridge. The MX-3 cuts the stage and tips the ore into the chute."}


func _foundry_objective() -> Dictionary:
	var site := ground(FOUNDRY_SITE)
	if not f(FOUNDRY_PAD):
		if Works.has_open("foundry_pad"):
			return {"title": "Foundry pad: %s" % Works.job_status(Works.find_job("foundry_pad")), "scene": "exterior", "target": site, "marker": false,
				"hint": "The heavy unit is levelling the pad. The Meridian drops the module as soon as it is anchored."}
		return {"title": "Order a pad for the foundry module", "scene": "exterior", "target": site, "marker": true,
			"hint": "On the plain north-east of the ship, on the way to the mine: [E] at the marked site. The heavy unit levels it."}
	if not f(FOUNDRY_DROP):
		return {"title": "Foundry module landing in %d min" % ceili(drop_eta()), "scene": "exterior", "target": site, "marker": false,
			"hint": "The Meridian's supply drop is on its way down. Watch from a safe distance, or rest at the terminal."}
	if Works.has_open("foundry_hookup"):
		return {"title": "Foundry module: %s" % Works.job_status(Works.find_job("foundry_hookup")), "scene": "exterior", "target": site, "marker": false,
			"hint": "The heavy unit is bolting it down and running the power cable from the ship."}
	return {"title": "Set up the foundry module", "scene": "exterior", "target": site, "marker": true,
		"hint": "[E] at the landed module. The heavy unit bolts it to the pad and powers it from the ship."}


func _haul_objective(title: String) -> Dictionary:
	if rover_ore() > 0:
		if f(FOUNDRY):
			return {"title": title + ": tip it into the foundry hopper", "scene": "exterior", "target": ground(foundry(L_HOPPER)), "marker": true,
				"hint": "Bring R-2 to the hopper on the foundry's east wall and [E] there. (%d ore on its bed. R-2 follows you; [R] calls it.)" % rover_ore()}
		return {"title": title + ": unload at the cargo pad", "scene": "exterior", "target": ground(Habitat.LOADER), "marker": true,
			"hint": "Bring R-2 to the cargo pad by the ramp and [E] there. (%d ore on its bed. R-2 follows you; [R] calls it.)" % rover_ore()}
	return {"title": title, "scene": "exterior", "target": ground(CHUTE), "marker": true,
		"hint": "Lead R-2 to the ore chute at the head-frame ([E] at its bay post calls it out) and [E] at the chute. Its bed takes %d ore a trip." % ROVER_LOAD}


## Where ferrolite ingots come from: smelt what is stored, else haul, else cut more.
func _ingots_objective(n: int) -> Dictionary:
	if inv("ferrolite") >= n:
		return {}
	if smelting():
		return {"title": "Furnace: %s" % furnace_status(), "scene": "exterior", "target": foundry_g(L_FURNACE), "marker": false,
			"hint": "Rest at the terminal or work meanwhile. It runs faster at night and stops for storms."}
	if inv("ore") >= 2:
		return {"title": "Smelt ore at the foundry", "scene": "exterior", "target": foundry_g(L_FURNACE), "marker": true,
			"hint": "The foundry module stands north-east of the ship. [E] at the furnace: two ore make one ingot."}
	if rover_ore() > 0 or chute() > 0:
		return _haul_objective("Haul ore to the foundry")
	return _cut_objective("Cut another stage of the drift for more ore")


func _cast_objective(mould: String, title: String) -> Dictionary:
	var need := int(MOULD[mould]["in"])
	if smelting():
		return {"title": "Furnace: %s" % furnace_status(), "scene": "exterior", "target": foundry_g(L_FURNACE), "marker": false,
			"hint": "Rest at the terminal or work meanwhile. It runs faster at night and stops for storms."}
	if inv("ferrolite") < need:
		var o := _ingots_objective(need)
		if not o.is_empty():
			return o
	if str(m()["mould"]) != mould:
		return {"title": title + ": set the mould", "scene": "exterior", "target": foundry_g(L_MOULDS), "marker": true,
			"hint": "[E] at the mould rack in the foundry until it shows %s." % str(MOULD[mould]["name"]).to_lower()}
	return {"title": title, "scene": "exterior", "target": foundry_g(L_CASTING), "marker": true,
		"hint": "[E] at the casting table: ferrolite ingot ×%d into the %s mould." % [need, str(MOULD[mould]["name"]).to_lower()]}


# ------------------------------------------------------------------ scans

func on_scan(origin: Vector3, scene: String) -> String:
	if not f(Chapter3.CH3):
		return ""
	var p := Vector2(origin.x, origin.z)
	if scene == "cave" and not f(APPROVED):
		return "Dense magnetic return below the floor, east-trending. Heavy and metallic. Out of reach from here."
	if scene != "exterior" or not f(BRIEF):
		return ""
	if p.distance_to(PEBBLES) < 7.0 or p.distance_to(OUTCROP) < 6.0:
		if f(APPROVED) and not f(ORE_FOUND):
			_pebbles()
			return "Ore confirmed: dense, strongly magnetic, iron-bearing. Ferrolite."
		return "Rust-coloured outcrop with green-sheened pebbles at its foot. Dense and magnetic."
	if f(SURVEY_TALK) and in_survey(p):
		return "Survey ring. Ground echo here: %d. %d of %d stakes placed." % [echo_at(p), stakes().size(), STAKES]
	if f(FURNACE_TALK) and p.distance_to(FOUNDRY_SITE) < 8.0:
		if f(FOUNDRY):
			return "Foundry module. Furnace %s. Stock: ore %d, ferrolite ingots %d." % [furnace_status(), inv("ore"), inv("ferrolite")]
		if f(FOUNDRY_DROP):
			return "Foundry module, landed intact. Not yet anchored or powered."
		return "Flat, firm ground: good bearing for a heavy module."
	if f(MX_OUT) and p.distance_to(MOUTH) < 10.0:
		return "Drift: %d stage%s cut, %d ore mined. Chute: %d ore. Drum: %s." % [stage(), "" if stage() == 1 else "s", int(m()["mined"]), chute(),
			"cast ferrolite" if f(DRUM_CAST) else "printed (slow)"]
	return ""


func scan_env() -> String:
	if not f(BRIEF) or not GameState.data.has("mine"):
		return ""
	if not f(FIRST_CUT):
		return ""
	return "Stores: ore %d, ferrolite ingots %d, beams %d, plates %d." % [inv("ore"), inv("ferrolite"), inv("beam"), inv("plate")]


# -------------------------------------------------------------------- map

## Circles {pos, r} the heavy unit and the MX-3 drive round (Works.path_blockers).
func path_blockers() -> Array:
	var out := []
	if not GameState.has_flag(Chapter3.CH3):
		return out
	out.append({"pos": OUTCROP, "r": 3.4, "name": "the rust outcrop"})
	if GameState.has_flag(HEADFRAME):
		out.append({"pos": CHUTE, "r": 1.8, "name": "the head-frame"})
	if GameState.has_flag(FOUNDRY_DROP):
		out.append({"pos": FOUNDRY_SITE, "r": 5.6, "name": "the foundry"})
	return out


func map_markers() -> Array:
	var out := []
	if not f(BRIEF):
		return out
	if f(SURVEY_TALK) and not f(APPROVED):
		out.append({"pos": Vector3(SURVEY_CENTER.x, 0, SURVEY_CENTER.y), "label": "Survey ring", "kind": "area", "exact": true, "radius": SURVEY_R})
	if f(SURVEY_TALK):
		for i in stakes().size():
			var q := stake_pos(i)
			out.append({"pos": Vector3(q.x, 0, q.y), "label": "Stake %d (%d)" % [i + 1, int((stakes()[i] as Array)[2])], "kind": "clue", "exact": true})
	if f(APPROVED):
		out.append({"pos": Vector3(OUTCROP.x, 0, OUTCROP.y), "label": "Rust outcrop" + (" — mine" if f(MX_OUT) else ""), "kind": "target", "exact": true})
	if f(ORE_FOUND):
		out.append({"pos": Vector3(CHUTE.x, 0, CHUTE.y), "label": "Head-frame" if f(HEADFRAME) else "Head-frame (site)", "kind": "target", "exact": true})
	if f(FURNACE_TALK):
		out.append({"pos": Vector3(FOUNDRY_SITE.x, 0, FOUNDRY_SITE.y), "label": "Foundry" if f(FOUNDRY_DROP) else "Foundry (site)", "kind": "target", "exact": true})
	if mx_loc() != "garage":
		var mp := mx_pos()
		out.append({"pos": Vector3(mp.x, 0, mp.y), "label": "MX-3", "kind": "rover", "exact": true})
	return out


# -------------------------------------------------------------------- dev

func dev_complete() -> void:
	for fl in [BRIEF, CORE, MOTOR, TRACK, DRUM_TEMP, RAM, MX_READY, SURVEY_TALK, STAKED, APPROVED, ORE_FOUND, MX_OUT, HEADFRAME,
			FIRST_CUT, FIRST_ORE, FURNACE_TALK, FOUNDRY_PAD, FOUNDRY_DROP, FOUNDRY, FIRST_INGOT, SUPPORTS, DRUM_CAST, WINDBREAKS, CH4]:
		_raise(fl)
	m()["quality"] = 0.7
	mx()["loc"] = "mine"
	mx()["x"] = MX_MINE.x
	mx()["z"] = MX_MINE.y
	m()["stage"] = 2
	m()["supported"] = 2
	m()["windbreaks"] = WINDBREAK_BEDS.duplicate()
