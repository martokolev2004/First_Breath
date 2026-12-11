extends Node
## Chapter 3 habitat around the lake: named shore patches joined by edges, the plants in
## them, drip irrigation from the lake, the greenhouse specimen and the delivered rover.
## The simulation runs in fixed 5-minute steps with its own saved random state, so the
## same save and the same choices always give the same shoreline.

signal changed

const STEP := 5.0  # game minutes per habitat step

## Shore patches. moist: ground water from the lake when it is full (0–1); wind: exposure
## (0 sheltered – 1 open); light: midday glare (0–1). r: radius of the patch in metres.
const PATCHES := {
	"north": {"name": "North Shore", "pos": Vector2(28.5, 7.0), "moist": 0.5, "wind": 0.8, "light": 0.75, "r": 4.5},
	"inlet": {"name": "Inlet Flats", "pos": Vector2(14.0, 12.0), "moist": 0.62, "wind": 0.6, "light": 0.7, "r": 4.5},
	"west": {"name": "West Shelf", "pos": Vector2(11.0, 30.0), "moist": 0.42, "wind": 0.45, "light": 0.7, "r": 4.5},
	"south": {"name": "South Bank", "pos": Vector2(24.0, 42.0), "moist": 0.58, "wind": 0.35, "light": 0.8, "r": 4.5},
	"lee": {"name": "Spoil Lee", "pos": Vector2(37.0, 41.0), "moist": 0.4, "wind": 0.22, "light": 0.6, "r": 4.5},
	"east": {"name": "East Flat", "pos": Vector2(44.0, 21.0), "moist": 0.3, "wind": 0.7, "light": 0.95, "r": 4.5},
	"dunes": {"name": "Far Dunes", "pos": Vector2(52.0, 36.0), "moist": 0.1, "wind": 0.75, "light": 0.95, "r": 4.5, "far": true},
	"fan": {"name": "Gravel Fan", "pos": Vector2(60.0, 24.0), "moist": 0.06, "wind": 0.8, "light": 0.95, "r": 4.5, "far": true},
	"rim": {"name": "Crater Rim", "pos": Vector2(58.0, 48.0), "moist": 0.1, "wind": 0.5, "light": 0.9, "r": 4.5, "far": true},
	# Chapter 5: three grove sites for trees (bigger), and the second lake's shore. The
	# lake2 ones take their ground water from the second lake.
	"grove_west": {"name": "West Grove", "pos": Vector2(2.0, 34.0), "moist": 0.5, "wind": 0.55, "light": 0.75, "r": 6.0, "ch": 5, "grove": true},
	"grove_low": {"name": "Low Grove", "pos": Vector2(17.0, 54.0), "moist": 0.6, "wind": 0.4, "light": 0.75, "r": 6.0, "ch": 5, "grove": true, "lake2": true},
	"grove_bend": {"name": "Bend Grove", "pos": Vector2(42.0, 54.0), "moist": 0.55, "wind": 0.5, "light": 0.8, "r": 6.0, "ch": 5, "grove": true, "lake2": true},
	"low_shore": {"name": "Low Shore", "pos": Vector2(19.0, 71.0), "moist": 0.65, "wind": 0.6, "light": 0.85, "r": 4.5, "ch": 5, "lake2": true},
}
## Chapter 3's survey ground (its greenery goal counts only these).
const CH3_PATCHES := ["north", "inlet", "west", "south", "lee", "east", "dunes", "fan", "rim"]
const PATCH_ORDER := ["north", "inlet", "west", "south", "lee", "east", "dunes", "fan", "rim", "grove_west", "grove_low", "grove_bend", "low_shore"]
const EDGES := [["north", "east"], ["east", "lee"], ["lee", "south"], ["south", "west"], ["west", "inlet"],
	["inlet", "north"], ["east", "dunes"], ["lee", "dunes"], ["east", "fan"], ["fan", "dunes"], ["dunes", "rim"], ["rim", "lee"],
	["west", "grove_west"], ["grove_west", "grove_low"], ["south", "grove_low"], ["grove_low", "low_shore"], ["grove_low", "grove_bend"],
	["lee", "grove_bend"], ["rim", "grove_bend"], ["grove_bend", "low_shore"]]

## need: moisture the plant needs; wind: exposure it tolerates; rate: growth per minute;
## cap: the most of a patch it covers; demand: drip water per unit of cover.
const SPECIES := {
	"dewfan": {"name": "Dewfan", "need": 0.33, "wind": 0.85, "rate": 0.0026, "cap": 0.9, "demand": 1.0, "spreads": true},
	"brush": {"name": "Shelterbrush", "need": 0.45, "wind": 0.6, "rate": 0.0019, "cap": 0.85, "demand": 1.3, "spreads": true},
	"veil": {"name": "Veilbloom", "need": 0.5, "wind": 0.4, "rate": 0.0012, "cap": 0.18, "demand": 0.8, "spreads": false},
	# Sent by the Meridian later: one for dry, salty, open ground, one ground cover for damp ground.
	"saltcress": {"name": "Saltcress", "need": 0.22, "wind": 0.9, "rate": 0.0022, "cap": 0.7, "demand": 0.7, "spreads": true},
	"glowmoss": {"name": "Glowmoss", "need": 0.38, "wind": 0.55, "rate": 0.003, "cap": 0.95, "demand": 1.1, "spreads": true},
	# Chapter 5. Trees go in planting pits at the groves; understorey only lives in their shade;
	# glassgrass is native and spreads on its own.
	"parasol": {"name": "Parasol", "need": 0.4, "wind": 0.6, "rate": 0.0018, "cap": 0.75, "demand": 1.4, "spreads": false, "tree": true},
	"spire": {"name": "Spire", "need": 0.38, "wind": 0.85, "rate": 0.002, "cap": 0.6, "demand": 1.2, "spreads": false, "tree": true},
	"glassgrass": {"name": "Glassgrass", "need": 0.3, "wind": 0.8, "rate": 0.0034, "cap": 0.8, "demand": 0.5, "spreads": true, "native": true},
	"shadefern": {"name": "Shadefern", "need": 0.4, "wind": 0.6, "rate": 0.0028, "cap": 0.6, "demand": 0.9, "spreads": true, "shade": true},
	"mirrorleaf": {"name": "Mirrorleaf", "need": 0.0, "wind": 0.8, "rate": 0.003, "cap": 0.75, "demand": 0.0, "spreads": true, "aquatic": true},
	# A desert palm: no pit, almost no water, takes any wind; grows for weeks, very tall.
	"stiltpalm": {"name": "Stiltpalm", "need": 0.05, "wind": 0.97, "rate": 0.0005, "cap": 0.85, "demand": 0.15, "spreads": false, "tree": true, "sand": true, "seeds": true},
	"hushcap": {"name": "Hushcap", "need": 0.34, "wind": 0.62, "rate": 0.0022, "cap": 0.45, "demand": 0.5, "spreads": true, "shade": true},
}

## The far beds are out of the lake manifold's reach: a relay line out east feeds them, and
## it carries only so much of the manifold's water, shared between them by priority.
const RELAY := Vector2(46.0, 31.0)
const RELAY_CAP := 1.6  # L/min the relay line carries
## Chapter 3's goal: this share of all the survey patches green, verified by a survey.
const GOAL := 40.0

const MANIFOLD := Vector2(17.5, 15.5)
const LANDING := Vector2(19.0, 9.5)
const LOADER := Vector2(6.6, 10.2)  # cargo pad beside the ramp foot
## Where the rover parks, on the other side of the ramp, while E-1 is inside the ship.
const ROVER_PARK := Vector2(-0.7, 9.8)
const CAPACITY := 5.0  # L/min the drip manifold delivers
const GREENHOUSE_DRAW := 0.5  # L/min to the ship tank
const BRANCH_MAX := 34.0  # metres of drip tape from the manifold
const VEIL_GROW_MINUTES := 480.0
const GRACE := 480.0  # starter specimens: minutes before neglect costs anything
const SPREAD_AT := 0.25
## Difficulty: minutes a dry or stressed plant holds before it loses cover, and how fast.
const WINDOW := {"relaxed": 360.0, "standard": 240.0, "hard": 120.0}
const LOSS := {"relaxed": 0.5, "standard": 1.0, "hard": 1.6}

var _rng := RandomNumberGenerator.new()
var _rng_ready := false


func h() -> Dictionary:
	if not GameState.data.has("habitat") or typeof(GameState.data["habitat"]) != TYPE_DICTIONARY:
		GameState.data["habitat"] = {}
	var d: Dictionary = GameState.data["habitat"]
	var defaults := _defaults()
	for k in defaults:
		if not d.has(k) or (typeof(d[k]) != typeof(defaults[k]) and not (_num(d[k]) and _num(defaults[k]))):
			d[k] = defaults[k]
	return d


static func _num(v: Variant) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT


func _defaults() -> Dictionary:
	var plants := {}
	for p in PATCH_ORDER:
		plants[p] = {}
	return {
		"plants": plants,  # patch -> species -> {cov, dry, state, grace, watered, origin}
		"samples": [],
		"canister": 0,
		"hand": {},  # patch -> [bonus, clock]
		"manifold": false,
		"fault": "",
		"failed_once": false,
		"fail_at": -1.0,
		"branches": {},  # patch -> {"on": bool, "prio": 1..3}
		"veil": {"stage": "none", "grow": 0.0, "patch": ""},
		"rover": {"state": "none", "eta": -1.0, "x": LANDING.x, "z": LANDING.y, "follow": false, "cargo": ""},
		"survey": {},
		"acc": 0.0,
		"rng": "",
		"spread": [],  # patches reached by spread, in order
		"losses": 0.0,
		"warned_capacity": false,
		"relay": false,
		"tray": {"k": "", "ready": -1.0, "taken": false},
		"unlocked": [],
		"planted_out": [],
		"batch": 0,
		"final": [],
		"parts": {},  # ship part id -> "rover" | "delivered" | "salvaged" (missing: still in the field)
	}


func reset_rng() -> void:
	_rng_ready = false


func _rand() -> float:
	var d := h()
	if not _rng_ready:
		_rng.seed = 9157
		if str(d["rng"]) != "":
			_rng.state = str(d["rng"]).to_int()
		_rng_ready = true
	var v := _rng.randf()
	d["rng"] = str(_rng.state)
	return v


func _ready() -> void:
	GameState.campaign_started.connect(reset_rng)


# ---------------------------------------------------------------- patches

static func patch_name(p: String) -> String:
	return str(PATCHES[p]["name"]) if PATCHES.has(p) else p


static func patch_pos(p: String) -> Vector2:
	return PATCHES[p]["pos"]


## Where a patch's survey flag stands: a little north of its centre, or for a grove off to
## the side, clear of the tree crown.
static func flag_xz(p: String) -> Vector2:
	var pr := float(PATCHES[p]["r"])
	if bool(PATCHES[p].get("grove", false)):
		return patch_pos(p) + Vector2(pr * 0.6, pr * 0.5)
	return patch_pos(p) + Vector2(0.0, -pr * 0.2)


static func species_name(k: String) -> String:
	return str(SPECIES[k]["name"]) if SPECIES.has(k) else k


func neighbors(p: String) -> Array:
	var out := []
	for e in EDGES:
		if e[0] == p:
			out.append(e[1])
		elif e[1] == p:
			out.append(e[0])
	return out


func plants_in(p: String) -> Dictionary:
	var pl: Dictionary = h()["plants"]
	if not pl.has(p):
		pl[p] = {}  # a patch added after this save was made
	return pl[p]


static func is_far(p: String) -> bool:
	return bool(PATCHES[p].get("far", false))


static func is_ch5(p: String) -> bool:
	return int(PATCHES[p].get("ch", 3)) == 5


## Chapter 5 ground is out of play (no flags, nothing spreads there) until the tree brief.
func patch_open(p: String) -> bool:
	return not is_ch5(p) or GameState.has_flag("ch5_brief")


## Patches with a survey flag in the field: the far beds appear once the Meridian plans the relay.
func visible_patches() -> Array:
	var out := []
	for p in PATCH_ORDER:
		if not patch_open(p):
			continue
		if not is_far(p) or p == "dunes" or GameState.has_flag("ch3_far_plan"):
			out.append(p)
	return out


func relay_ok() -> bool:
	return bool(h()["relay"]) and manifold_ok()


## Share of Chapter 3's survey patches' ground that is green (0–100).
func greenery_percent(list: Array = CH3_PATCHES) -> float:
	var total := 0.0
	for p in list:
		var r := float(PATCHES[p]["r"])
		total += PI * r * r
	return greenery_area(list) / maxf(total, 1.0) * 100.0


## Chapter 5's measure: the whole valley's survey ground, groves and second lake included.
func valley_percent() -> float:
	var total := 0.0
	for p in PATCH_ORDER:
		var r := float(PATCHES[p]["r"])
		total += PI * r * r
	# Wild plots between and round the patches count too.
	return minf((greenery_area(PATCH_ORDER) + Wild.green_area()) / maxf(total, 1.0) * 100.0, 100.0)


## Shade a tree casts on its patch: its cover (0 when there is no tree).
func shade(p: String) -> float:
	var s := 0.0
	for k in plants_in(p):
		if bool(SPECIES[k].get("tree", false)):
			s = maxf(s, float(plants_in(p)[k]["cov"]))
	return s


func plant(p: String, k: String) -> Dictionary:
	return plants_in(p).get(k, {})


func cov(p: String, k: String) -> float:
	var pl := plant(p, k)
	return float(pl.get("cov", 0.0)) if not pl.is_empty() else 0.0


func total_cov(p: String) -> float:
	var t := 0.0
	for k in plants_in(p):
		t += float(plants_in(p)[k]["cov"])
	return minf(t, 1.0)


## Nearest patch to a point and the distance to its centre.
func nearest_patch(q: Vector2) -> Array:
	var best := ""
	var bd := INF
	for p in PATCH_ORDER:
		var d := q.distance_to(patch_pos(p))
		if d < bd:
			bd = d
			best = p
	return [best, bd]


# ------------------------------------------------------------ environment

func lake_factor() -> float:
	return clampf(Works.lake() / Works.LAKE_TARGET, 0.0, 1.0)


func hand_bonus(p: String) -> float:
	var hb: Dictionary = h()["hand"]
	if not hb.has(p):
		return 0.0
	var a: Array = hb[p]
	var age := GameState.clock() - float(a[1])
	return maxf(float(a[0]) * (1.0 - age / 360.0), 0.0)


func moisture(p: String) -> float:
	var pd: Dictionary = PATCHES[p]
	# The lake keeps the shore damp (the second lake its own shore); drip water does the rest.
	var lf := Chapter5.lake2_factor() if bool(pd.get("lake2", false)) else lake_factor()
	var m := float(pd["moist"]) * 0.75 * lf
	m -= 0.1 * maxf(float(pd["light"]) - 0.6, 0.0)
	m += 0.4 * supply_ratio(p)
	m += hand_bonus(p)
	m += 0.12 * cov(p, "dewfan")  # dewfan holds dew and shades the ground
	m += 0.15 * cov(p, "parasol")  # a Parasol crown keeps the ground under it cool and damp
	return clampf(m, 0.0, 1.0)


func exposure(p: String) -> float:
	var e := float(PATCHES[p]["wind"]) - 0.45 * cov(p, "brush") - 0.5 * cov(p, "spire")
	var nb := 0.0
	for q in neighbors(p):
		nb = maxf(nb, cov(q, "brush") + 0.6 * cov(q, "spire"))
	e -= 0.12 * nb
	if Chapter4.has_windbreak(p):
		e *= 0.5
	return clampf(e, 0.0, 1.0)


func light(p: String) -> float:
	return float(PATCHES[p]["light"])


## "" when species k can live at patch p as things stand, else why not.
func unsuitable(p: String, k: String) -> String:
	var sp: Dictionary = SPECIES[k]
	var m := moisture_for(p, k)
	var e := exposure_for(p, k)
	if m < float(sp["need"]):
		return "too dry (moisture %.2f, needs %.2f)" % [m, float(sp["need"])]
	if e > float(sp["wind"]):
		return "too exposed (wind %.2f, tolerates %.2f)" % [e, float(sp["wind"])]
	if bool(sp.get("shade", false)) and shade(p) < Chapter5.SHADE_AT:
		return "no shade (needs a grown tree)"
	return ""


func suitability_word(p: String, k: String) -> String:
	var why := unsuitable(p, k)
	if why == "":
		var sp: Dictionary = SPECIES[k]
		var margin := minf(moisture_for(p, k) - float(sp["need"]), float(sp["wind"]) - exposure_for(p, k))
		return "good" if margin > 0.08 else "fair"
	return "poor — " + why


# ------------------------------------------------------------- irrigation

func branches() -> Dictionary:
	return h()["branches"]


func has_branch(p: String) -> bool:
	return branches().has(p)


func branch_length(p: String) -> float:
	if is_far(p):
		return RELAY.distance_to(patch_pos(p)) * 1.15
	return MANIFOLD.distance_to(patch_pos(p)) * 1.15


func demand(p: String) -> float:
	var d := 0.4
	for k in plants_in(p):
		d += float(plants_in(p)[k]["cov"]) * float(SPECIES[k]["demand"]) * 6.0
	return d


func manifold_ok() -> bool:
	var d := h()
	return bool(d["manifold"]) and str(d["fault"]) == "" and Works.lake() > 40.0


func greenhouse_fed() -> bool:
	return manifold_ok()


## Water per open branch this step: {patch: [supplied, demand]}. When the branches ask for
## more than the manifold delivers, the water is shared by priority and demand.
func allocation() -> Dictionary:
	var out := {}
	var cap := CAPACITY - GREENHOUSE_DRAW if manifold_ok() else 0.0
	var want := {}
	for p in branches():
		var b: Dictionary = branches()[p]
		if bool(b["on"]):
			want[p] = demand(p)
		out[p] = [0.0, demand(p)]
	var left := cap
	var open := want.keys()
	for _i in 4:
		if open.is_empty() or left <= 0.0001:
			break
		var wsum := 0.0
		for p in open:
			wsum += float(branches()[p]["prio"]) * float(want[p])
		var still := []
		var used := 0.0
		for p in open:
			var share := left * float(branches()[p]["prio"]) * float(want[p]) / wsum
			var need := float(want[p]) - float(out[p][0])
			var give := minf(share, need)
			out[p][0] = float(out[p][0]) + give
			used += give
			if give < need - 0.0001:
				still.append(p)
		left -= used
		open = still
	# The far beds drink through the relay: no relay, no water; and never more than it carries.
	var far_sum := 0.0
	for p in out:
		if is_far(p):
			if not relay_ok():
				out[p][0] = 0.0
			far_sum += float(out[p][0])
	if far_sum > RELAY_CAP:
		for p in out:
			if is_far(p):
				out[p][0] = float(out[p][0]) * RELAY_CAP / far_sum
	return out


## Water the far beds get through the relay now, and what they ask for.
func relay_flow() -> Array:
	var got := 0.0
	var want := 0.0
	var a := allocation()
	for p in a:
		if is_far(p) and bool(branches()[p]["on"]):
			got += float(a[p][0])
			want += float(a[p][1])
	return [got, want]


func supply_ratio(p: String) -> float:
	if not has_branch(p):
		return 0.0
	var a: Array = allocation().get(p, [0.0, 1.0])
	return clampf(float(a[0]) / maxf(float(a[1]), 0.001), 0.0, 1.0)


func total_demand() -> float:
	var t := GREENHOUSE_DRAW if bool(h()["manifold"]) else 0.0
	for p in branches():
		if bool(branches()[p]["on"]):
			t += demand(p)
	return t


func over_capacity() -> bool:
	return manifold_ok() and total_demand() > CAPACITY + 0.001


func branch_problem(p: String) -> String:
	if not bool(h()["manifold"]):
		return "No drip manifold at the lake yet."
	if has_branch(p):
		return "Already on a drip branch."
	if is_far(p) and not bool(h()["relay"]):
		return "Too far from the lake manifold (%.0f m of tape, the reel holds %.0f m). A far bed needs the relay line out east." % [MANIFOLD.distance_to(patch_pos(p)) * 1.15, BRANCH_MAX]
	if branch_length(p) > BRANCH_MAX:
		return "Too far from the manifold: %.0f m of drip tape, the reel holds %.0f m." % [branch_length(p), BRANCH_MAX]
	return ""


func connect_branch(p: String) -> String:
	var why := branch_problem(p)
	if why != "":
		return why
	branches()[p] = {"on": true, "prio": 2}
	changed.emit()
	return ""


func set_branch(p: String, on: bool, prio: int) -> void:
	if not has_branch(p):
		return
	branches()[p]["on"] = on
	branches()[p]["prio"] = clampi(prio, 1, 3)
	changed.emit()


func restore_manifold() -> bool:
	var d := h()
	if str(d["fault"]) == "":
		return false
	d["fault"] = ""
	changed.emit()
	return true


# ----------------------------------------------------------------- plants

func add_plant(p: String, k: String, origin: String, c := 0.06) -> void:
	plants_in(p)[k] = {"cov": c, "dry": 0.0, "state": "seedling" if origin == "planted" else "thriving",
		"grace": GameState.clock() + GRACE, "watered": origin != "planted", "origin": origin,
		"since": GameState.clock()}
	Works.invalidate_paths()
	changed.emit()


func water(p: String) -> void:
	h()["hand"][p] = [0.35, GameState.clock()]
	for k in plants_in(p):
		plants_in(p)[k]["watered"] = true
	changed.emit()


func window() -> float:
	return float(WINDOW.get(str(GameState.data.get("difficulty", "standard")), 240.0))


func loss_mult() -> float:
	return float(LOSS.get(str(GameState.data.get("difficulty", "standard")), 1.0))


func state_word(st: String) -> String:
	return {"seedling": "seedling (needs water)", "thriving": "thriving", "stressed": "stressed",
		"dry": "dry", "recovering": "recovering"}.get(st, st)


# ------------------------------------------------------------------- step

func step(minutes: float) -> void:
	if not GameState.active or not GameState.has_flag("ch3_brief"):
		return
	var d := h()
	d["acc"] = float(d["acc"]) + minutes
	var any := false
	while float(d["acc"]) >= STEP:
		d["acc"] = float(d["acc"]) - STEP
		_tick(STEP)
		any = true
	# The delivery lands on the clock, not on the 5-minute grid (rest stops exactly at 06:30).
	if check_rover_landing():
		GameState.set_flag("ch3_rover_landed")
		any = true
	if any:
		changed.emit()


func _tick(dt: float) -> void:
	var d := h()
	# Scheduled irrigation fault (once, after the rare specimen is planted out).
	if float(d["fail_at"]) >= 0.0 and not bool(d["failed_once"]) and GameState.clock() >= float(d["fail_at"]) and bool(d["manifold"]):
		d["failed_once"] = true
		d["fault"] = "airlock"
		GameState.set_flag("ch3_irrigation_failed")
		Works.fault.emit("Irrigation stopped: air in the drip manifold, pressure lost on every branch. Bleed and restart it at the lake.")
	if check_rover_landing():
		GameState.set_flag("ch3_rover_landed")
	# Greenhouse specimen.
	var veil: Dictionary = d["veil"]
	if str(veil["stage"]) == "growing" and greenhouse_fed():
		veil["grow"] = minf(float(veil["grow"]) + dt / VEIL_GROW_MINUTES, 1.0)
		if float(veil["grow"]) >= 1.0:
			veil["stage"] = "ready"
			GameState.set_flag("ch3_veil_ready")
	# Plants.
	var w := window()
	for p in PATCH_ORDER:
		var pl := plants_in(p)
		for k in pl.keys():
			_grow(p, k, pl[k], dt, w)
		for k in pl.keys():
			if float(pl[k]["cov"]) <= 0.004:
				pl.erase(k)
	# Spread: common plants seed into neighbouring patches, but only take where they can live.
	for p in PATCH_ORDER:
		for k in plants_in(p).keys():
			if not bool(SPECIES[k]["spreads"]):
				continue
			var c := cov(p, k)
			if c < SPREAD_AT or str(plants_in(p)[k]["state"]) != "thriving":
				continue
			for q in neighbors(p):
				if plants_in(q).has(k) or not patch_open(q):
					continue
				var roll := _rand()
				# Native glassgrass runs much faster than anything from the seed bank.
				var chance := 0.05 * c * (2.5 if bool(SPECIES[k].get("native", false)) else 1.0)
				if roll < chance and unsuitable(q, k) == "":
					add_plant(q, k, "spread", 0.03)
					(d["spread"] as Array).append([q, k, GameState.clock()])
	Wild.tick(dt)
	Chapter5.after_growth()
	if over_capacity() and not bool(d["warned_capacity"]):
		d["warned_capacity"] = true
		Mission.toast.emit("Irrigation: the branches ask for %.1f L/min, the manifold gives %.1f. Water is shared by priority (terminal, Irrigation page)." % [total_demand(), CAPACITY], "warn")


## What species k gets from patch p: sand plants (Stiltpalm) draw on night air and deep
## sand, so they never see less than a little moisture, and shrug off the wind.
func moisture_for(p: String, k: String) -> float:
	return maxf(moisture(p), 0.12) if bool(SPECIES[k].get("sand", false)) else moisture(p)


func exposure_for(p: String, k: String) -> float:
	return minf(exposure(p), 0.85) if bool(SPECIES[k].get("sand", false)) else exposure(p)


func _grow(p: String, k: String, pl: Dictionary, dt: float, win: float) -> void:
	var sp: Dictionary = SPECIES[k]
	var m := moisture_for(p, k)
	var e := exposure_for(p, k)
	var need := float(sp["need"])
	var c := float(pl["cov"])
	var cap := float(sp["cap"])
	var rate := float(sp["rate"])
	if not bool(pl["watered"]):
		pl["state"] = "seedling"
		return
	var deficit := m < need or e > float(sp["wind"])
	if deficit:
		var severe := m < need * 0.6
		pl["state"] = "dry" if severe else "stressed"
		if GameState.clock() > float(pl["grace"]):
			pl["dry"] = float(pl["dry"]) + dt * (1.5 if severe else 1.0) * (0.5 if is_night() else 1.0)
		if float(pl["dry"]) > win:
			# Past the recovery window the plant dies back: a share of its cover per minute.
			var loss := c * minf(0.0015 * loss_mult() * dt, 0.5)
			pl["cov"] = maxf(c - loss, 0.0)
			h()["losses"] = float(h()["losses"]) + loss
		return
	if float(pl["dry"]) > 0.0:
		pl["state"] = "recovering"
		pl["dry"] = maxf(float(pl["dry"]) - dt * 2.0, 0.0)
		rate *= 0.5
	else:
		pl["state"] = "thriving"
	if is_night() or Weather.in_storm() or Weather.is_covered(p):
		return  # closed for the night, or in the dark under a storm cover: no growth
	pl["cov"] = minf(c + rate * c * (1.0 - c / cap) * dt * 1.0, cap)


# ---------------------------------------------------------- measurements

func greenery_area(list: Array = PATCH_ORDER) -> float:
	var a := 0.0
	for p in list:
		var r := float(PATCHES[p]["r"])
		a += total_cov(p) * PI * r * r
	return a


func living_patches() -> int:
	var n := 0
	for p in PATCH_ORDER:
		if total_cov(p) > 0.01:
			n += 1
	return n


func snapshot() -> Dictionary:
	var c := {}
	for p in PATCH_ORDER:
		c[p] = {}
		for k in plants_in(p):
			c[p][k] = cov(p, k)
	return {"clock": GameState.clock(), "lake": Works.lake(), "area": greenery_area(), "patches": living_patches(), "cov": c}


func take_survey() -> void:
	h()["survey"] = snapshot()


## Plain lines comparing a snapshot with now (used by the rest summary and the map).
func compare_lines(before: Dictionary) -> Array:
	var out := []
	if before.is_empty():
		return out
	var now := snapshot()
	out.append("Greenery: %.0f m² → %.0f m² (%s%.0f m²)." % [float(before["area"]), float(now["area"]),
		"+" if float(now["area"]) >= float(before["area"]) else "", float(now["area"]) - float(before["area"])])
	out.append("Patches with plants: %d → %d of %d." % [int(before["patches"]), int(now["patches"]), visible_patches().size()])
	for p in PATCH_ORDER:
		var bc: Dictionary = (before["cov"] as Dictionary).get(p, {})
		var nc: Dictionary = now["cov"][p]
		var parts := []
		for k in SPECIES:
			var b := float(bc.get(k, 0.0))
			var n := float(nc.get(k, 0.0))
			if b > 0.001 or n > 0.001:
				var st := str(plant(p, k).get("state", "lost")) if n > 0.001 else "lost"
				parts.append("%s %d%% → %d%% (%s)" % [species_name(k), int(round(b * 100.0)), int(round(n * 100.0)), state_word(st)])
		if not parts.is_empty():
			out.append("%s: %s." % [patch_name(p), "; ".join(parts)])
	return out


## Scanner reading for one patch: what the explorer sees, in numbers.
func reading(p: String) -> String:
	var parts := ["%s — moisture %.2f, wind %.2f, light %.2f%s." % [patch_name(p), moisture(p), exposure(p), light(p),
		(", drip %d%% of demand" % int(round(supply_ratio(p) * 100.0))) if has_branch(p) else ""]]
	for k in plants_in(p):
		var pl: Dictionary = plants_in(p)[k]
		var extra := ""
		if k == "dewfan":
			extra = " Leaves folded against the glare." if is_folded() else " Leaves open to catch the dew."
		elif k == "brush":
			extra = " Layered stems break the wind."
		elif k == "veil":
			extra = " A faint glow in the bell."
		elif k == "saltcress":
			extra = " Fleshy grey-red leaves crusted with salt."
		elif k == "glowmoss":
			extra = " A soft green carpet with pale specks that glow at dusk."
		parts.append("%s: %s, cover %d%%.%s" % [species_name(k), state_word(str(pl["state"])), int(round(float(pl["cov"]) * 100.0)), extra])
	if plants_in(p).is_empty():
		parts.append("No plants.")
	elif Weather.is_covered(p):
		parts.append("Under a storm cover: safe from sand, but no light, so no growth.")
	elif is_night():
		parts.append("Night: the plants are closed and not growing; the cold slows their drying.")
	return " ".join(parts)


## Night: the sun is down (18:00–06:00). Plants close and stop growing, the cold slows
## how fast they dry out, and outside work that needs light waits for morning.
func is_night() -> bool:
	return Works.sun() <= 0.0


## Minutes until the next sunrise (06:00), 0 in daylight.
func until_sunrise() -> float:
	if not is_night():
		return 0.0
	var hr := GameState.hour_of_day()
	return ((6.0 - hr) if hr < 6.0 else (30.0 - hr)) * 60.0


## Dewfan folds its leaves in the harsh light of late morning and early afternoon.
func is_folded() -> bool:
	var hr := GameState.hour_of_day()
	return hr > 10.5 and hr < 16.5


# ------------------------------------------------------------------ rover

func rover() -> Dictionary:
	return h()["rover"]


func rover_pos() -> Vector2:
	return Vector2(float(rover()["x"]), float(rover()["z"]))


func set_rover_pos(q: Vector2, yaw := 0.0) -> void:
	rover()["x"] = q.x
	rover()["z"] = q.y
	rover()["yaw"] = yaw


func rover_near(q: Vector2, dist: float) -> bool:
	return str(rover()["state"]) == "active" and str(rover().get("storm", "")) == "" and rover_pos().distance_to(q) <= dist


func check_rover_landing() -> bool:
	var r := rover()
	if str(r["state"]) == "scheduled" and GameState.clock() >= float(r["eta"]):
		r["state"] = "landed"
		changed.emit()
		return true
	return false


## The next 06:30 after now.
static func next_morning(now: float) -> float:
	var day := floorf(now / 1440.0)
	var t := day * 1440.0 + 390.0
	if t <= now + 1.0:
		t += 1440.0
	return t
