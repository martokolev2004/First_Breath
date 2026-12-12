extends Node
## Chapter 2 machinery: ship storage with reservations, the work queue for the heavy
## unit and the ship fabricator, pipeline route rules, power load and water.
## Everything lives in GameState.data["works"], so a reload restores jobs mid-way.
## A job reserves its inputs once (when they are all available) and they are taken
## out of storage once, on completion. Cancelling releases the reservation.

signal changed
signal fault(text: String)
signal job_finished(job: Dictionary)

const ROBOT_SPEED := 12.0  # metres per game minute
const ROBOT_LOW := 25.0
const ROBOT_CHARGE_RATE := 9.0  # % per game minute at the parking spot
const POWER_CAP := 12.0  # kW from the auxiliary supply
const LOAD_BASE := 2.0
const LOAD_FAB := 6.0
const LOAD_PUMP := 5.0
const LOAD_CHARGE := 4.0

const LAKE_CAPACITY := 600.0
const LAKE_TARGET := 420.0
const PUMP_RATE := 14.0  # m³ per game minute: the lake fills slowly
const SOURCE_START := 2400.0
const SOURCE_RECHARGE := 8.0  # melt into the cavity, m³ per game minute
const EVAPORATION := 0.12  # m³/min averaged over a day (~170 m³/day); the sun drives it (see evaporation())
const CLOG_AT := 150.0
## The intake strainer silts up with every cubic metre pumped; full at this much water.
const FILTER_LOAD := 900.0
## The pump lifts water at most this far above the intake.
const LIFT_MAX := 2.6

const SEG_MAX := 24.0
const SEG_MIN := 2.0
const GRADE_MAX := 25.0
const ANCHOR_SLOPE_MAX := 20.0
const MAX_ANCHORS := 12

const PUMP_COST := {"alloy": 3, "circuit": 2, "pump_impeller": 1}
const SALVAGE := {"alloy": 2, "polymer": 2}

## Job kinds. unit: robot (heavy unit) or fab (ship fabricator). Phase lengths in game minutes.
const KINDS := {
	"drill_test": {"label": "Test bore", "unit": "robot", "drain": 1.5,
		"phases": [["Stabilizing", 1.0], ["Drilling", 6.0], ["Handling sample", 1.5], ["Cooling the drill", 2.0]]},
	"probe": {"label": "Probe for a new bore position", "unit": "robot", "drain": 1.0,
		"phases": [["Repositioning", 1.0], ["Probing", 3.0]]},
	"excavate_basin": {"label": "Excavate the basin", "unit": "robot", "drain": 1.5,
		"phases": [["Excavating", 16.0], ["Grading the lining", 4.0]]},
	"clear_rockfall": {"label": "Clear the ravine rockfall", "unit": "robot", "drain": 1.5,
		"phases": [["Breaking rock", 11.0], ["Hauling debris", 4.0]]},
	"install_pipe": {"label": "Install pipeline and pump", "unit": "robot", "drain": 1.2, "phases": []},
	"fab_pipe": {"label": "Fabricate pipe segments", "unit": "fab", "phases": []},
	"fab_pump": {"label": "Fabricate pump unit", "unit": "fab", "phases": [["Fabricating", 8.0]]},
	"clear_boulders": {"label": "Clear the boulders in the dune saddle", "unit": "robot", "drain": 1.5,
		"phases": [["Breaking boulders", 8.0], ["Hauling rubble", 4.0]]},
	"install_manifold": {"label": "Install the drip manifold", "unit": "robot", "drain": 1.0,
		"phases": [["Trenching at the shore", 4.0], ["Fitting the manifold", 5.0], ["Laying the feed line to the ship", 4.0]]},
	"install_relay": {"label": "Lay the relay line to the far beds", "unit": "robot", "drain": 1.2,
		"phases": [["Trenching east from the manifold", 6.0], ["Fitting the relay pump", 4.0]]},
	"salvage_pod": {"label": "Cut up the empty landing pod", "unit": "robot", "drain": 1.0,
		"phases": [["Cutting the shell", 5.0], ["Stacking the panels", 3.0]]},
	"fab_mx_core": {"label": "Fabricate the MX-3 control core", "unit": "fab", "phases": [["Printing the core", 10.0]]},
	"fab_temp_drum": {"label": "Fabricate a temporary cutter drum", "unit": "fab", "phases": [["Printing the drum", 12.0]]},
	"mx_track": {"label": "Lift the MX-3 for the track refit", "unit": "robot", "drain": 0.8,
		"phases": [["Driving into the garage", 2.0], ["Lifting the MX-3", 3.0], ["Holding it for the track refit", 8.0], ["Setting it down", 2.0]]},
	"build_headframe": {"label": "Build the head-frame and ore chute", "unit": "robot", "drain": 1.2,
		"phases": [["Setting the footings", 5.0], ["Raising the frame", 6.0], ["Fitting the chute", 4.0]]},
	"foundry_pad": {"label": "Level a pad for the foundry module", "unit": "robot", "drain": 1.0,
		"phases": [["Levelling the ground", 5.0], ["Setting the anchor plates", 3.0]]},
	"foundry_hookup": {"label": "Set up the foundry module", "unit": "robot", "drain": 1.0,
		"phases": [["Bolting it to the pad", 3.0], ["Laying the power cable to the ship", 6.0]]},
	"dig_pit": {"label": "Dig a planting pit", "unit": "robot", "drain": 1.0,
		"phases": [["Digging the pit", 4.0], ["Setting the root guard", 2.0], ["Backfilling with lake silt", 2.0]]},
	"cut_channel": {"label": "Cut the spillway channel", "unit": "robot", "drain": 1.5,
		"phases": [["Cutting the channel", 10.0], ["Lining it with plates", 6.0], ["Setting the gate", 3.0]]},
	"build_bridge": {"label": "Bridge the spillway", "unit": "robot", "drain": 1.2,
		"phases": [["Setting the abutments", 4.0], ["Laying the deck plates", 4.0], ["Fitting the rails", 2.0]]},
}

const MANIFOLD_COST := {"polymer": 2, "circuit": 1}
const RELAY_COST := {"polymer": 2, "alloy": 1}

var _obstacles: Array = []


func w() -> Dictionary:
	var d: Dictionary = GameState.data.get("works", {})
	if not GameState.data.has("works") or typeof(GameState.data["works"]) != TYPE_DICTIONARY:
		d = {}
		GameState.data["works"] = d
	var defaults := _defaults()
	for k in defaults:
		if not d.has(k):
			d[k] = defaults[k]
		elif typeof(d[k]) != typeof(defaults[k]) and not (_num(d[k]) and _num(defaults[k])):
			d[k] = defaults[k]
	return d


static func _num(v: Variant) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT


func _defaults() -> Dictionary:
	var crates := {}
	for k in WorldLayout.CRATES:
		crates[k] = "field"
	return {
		"inv": {"alloy": 0, "polymer": 0, "circuit": 0, "pump_impeller": 0, "pipe_segment": 0, "pump_unit": 0},
		"salvage_left": 3,
		"jobs": [],
		"next_id": 1,
		"robot": {"awake": false, "x": WorldLayout.HEAVY_HOME.x, "z": WorldLayout.HEAVY_HOME.y, "yaw": 0.0,
			"energy": 100.0, "drill": true, "state": "dormant", "job": 0, "phase": ""},
		"fab": {"job": 0},
		"route": {"draft": [], "confirmed": false, "laid": 0, "segments": 0},
		"water": {"pump": false, "on": false, "fault": "", "lake": 0.0, "source": SOURCE_START,
			"clogged_once": false, "flow": 0.0, "silt": 0.0},
		"cleared": [],
		"crates": crates,
		"towing": "",
		"bore": [],
		"bores": [],
		"basin_progress": 0.0,
		"rockfall_progress": 0.0,
	}


# ------------------------------------------------------------- inventory

func inv(item: String) -> int:
	return int((w()["inv"] as Dictionary).get(item, 0))


func reserved(item: String) -> int:
	var n := 0
	for j in w()["jobs"]:
		if _open(j) and bool(j.get("reserved", false)):
			n += int((j["reserve"] as Dictionary).get(item, 0))
	return n


func available(item: String) -> int:
	return inv(item) - reserved(item)


func add_items(items: Dictionary) -> void:
	var i: Dictionary = w()["inv"]
	for k in items:
		i[k] = int(i.get(k, 0)) + int(items[k])
	changed.emit()


func _take_items(items: Dictionary) -> void:
	var i: Dictionary = w()["inv"]
	for k in items:
		i[k] = maxi(int(i.get(k, 0)) - int(items[k]), 0)


func missing_text(items: Dictionary) -> String:
	var parts := []
	for k in items:
		var short := int(items[k]) - available(k)
		if short > 0:
			parts.append("%s ×%d" % [WorldLayout.ITEM_NAMES.get(k, k), short])
	return ", ".join(parts)


static func item_name(k: String) -> String:
	return str(WorldLayout.ITEM_NAMES.get(k, k))


# ----------------------------------------------------------------- crates

func crate_state(id: String) -> String:
	return str((w()["crates"] as Dictionary).get(id, "field"))


func crates_home() -> int:
	var n := 0
	for k in w()["crates"]:
		if crate_state(k) in ["delivered", "reclaimed"]:
			n += 1
	return n


func start_tow(id: String) -> void:
	w()["crates"][id] = "towing"
	w()["towing"] = id
	changed.emit()


func towing() -> String:
	return str(w()["towing"])


## Called when the explorer drives into the ship. Returns the delivered crate id or "".
func deliver_tow() -> String:
	var id := towing()
	if id == "":
		return ""
	w()["crates"][id] = "delivered"
	w()["towing"] = ""
	changed.emit()
	return id


## Moves the contents of every delivered crate into storage. Returns what was added.
func reclaim() -> Dictionary:
	var got := {}
	for k in w()["crates"]:
		if crate_state(k) == "delivered":
			var c: Dictionary = WorldLayout.CRATES[k]["contents"]
			for item in c:
				got[item] = int(got.get(item, 0)) + int(c[item])
			w()["crates"][k] = "reclaimed"
	if not got.is_empty():
		add_items(got)
	return got


func salvage() -> Dictionary:
	var left := int(w()["salvage_left"])
	if left <= 0:
		return {}
	w()["salvage_left"] = left - 1
	add_items(SALVAGE)
	return SALVAGE


# ------------------------------------------------------------------- jobs

func _open(j: Dictionary) -> bool:
	return not (str(j["state"]) in ["done", "cancelled"])


func jobs() -> Array:
	return w()["jobs"]


func open_jobs() -> Array:
	var out := []
	for j in jobs():
		if _open(j):
			out.append(j)
	return out


func find_job(kind: String, include_closed := false) -> Dictionary:
	for j in jobs():
		if str(j["kind"]) == kind and (include_closed or _open(j)):
			return j
	return {}


func job_by_id(id: int) -> Dictionary:
	for j in jobs():
		if int(j["id"]) == id:
			return j
	return {}


func has_open(kind: String) -> bool:
	return not find_job(kind).is_empty()


func was_done(kind: String) -> bool:
	for j in jobs():
		if str(j["kind"]) == kind and str(j["state"]) == "done":
			return true
	return false


## Queues a job. Inputs in `reserve` are reserved now if all are available,
## otherwise as soon as they are (never twice). Returns the new job.
func queue(kind: String, target := Vector2.ZERO, reserve := {}, extra := {}) -> Dictionary:
	var d := w()
	var j := {
		"id": int(d["next_id"]), "kind": kind, "state": "queued", "phase": 0, "t": 0.0,
		"target": [target.x, target.y], "reserve": reserve.duplicate(), "reserved": false,
		"wait": "", "queued_at": GameState.clock(),
	}
	for k in extra:
		j[k] = extra[k]
	d["next_id"] = int(d["next_id"]) + 1
	(d["jobs"] as Array).append(j)
	_try_reserve(j)
	changed.emit()
	return j


func _try_reserve(j: Dictionary) -> bool:
	if bool(j["reserved"]):
		return true
	var res: Dictionary = j["reserve"]
	if res.is_empty():
		j["reserved"] = true
		return true
	if missing_text(res) != "":
		return false
	j["reserved"] = true
	return true


func cancel(id: int) -> String:
	var j := job_by_id(id)
	if j.is_empty() or not _open(j):
		return "That job has already ended."
	if bool(j.get("fixed", false)):
		return "This job was started by the mission and cannot be cancelled."
	j["state"] = "cancelled"
	j["reserved"] = false
	var r: Dictionary = w()["robot"]
	if int(r["job"]) == id:
		r["job"] = 0
		r["phase"] = ""
	if int(w()["fab"]["job"]) == id:
		w()["fab"]["job"] = 0
	if str(j["kind"]) in ["fab_pipe", "install_pipe"]:
		# The route is one order: cancelling either half reopens it for editing.
		for o in jobs():
			if _open(o) and str(o["kind"]) in ["fab_pipe", "install_pipe"]:
				o["state"] = "cancelled"
				o["reserved"] = false
		w()["route"]["confirmed"] = false
	changed.emit()
	return ""


func phases(j: Dictionary) -> Array:
	var kind := str(j["kind"])
	if kind == "install_pipe":
		# Pump first at the intake, then the unit drives the route laying pipe behind it.
		var segs := int(j.get("segments", 1))
		var pts := route_points(w()["route"]["draft"])
		var out := [["Installing the pump", 3.0]]
		for i in segs:
			var seg_len := pts[i].distance_to(pts[i + 1]) if i + 1 < pts.size() else 10.0
			out.append(["Laying segment %d of %d" % [i + 1, segs], clampf(seg_len / 5.0, 2.0, 8.0)])
		return out
	if kind == "fab_pipe":
		return [["Fabricating %d segments" % int(j.get("segments", 1)), 4.0 + int(j.get("segments", 1))]]
	return KINDS[kind]["phases"]


func job_total(j: Dictionary) -> float:
	var t := 0.0
	for p in phases(j):
		t += float(p[1])
	return t


func job_progress(j: Dictionary) -> float:
	if str(j["state"]) == "done":
		return 1.0
	var ph := phases(j)
	var done := 0.0
	for i in mini(int(j["phase"]), ph.size()):
		done += float(ph[i][1])
	return clampf((done + float(j["t"])) / maxf(job_total(j), 0.01), 0.0, 1.0)


func job_label(j: Dictionary) -> String:
	return str(KINDS[str(j["kind"])]["label"])


## Readable state for one job, e.g. "Working — Drilling (45%)".
func job_status(j: Dictionary) -> String:
	var st := str(j["state"])
	match st:
		"queued":
			return "Queued"
		"waiting":
			return "Waiting — %s" % str(j["wait"])
		"traveling":
			return "Travelling to the site"
		"working", "cooling":
			var ph := phases(j)
			var name_text := str(ph[mini(int(j["phase"]), ph.size() - 1)][0])
			return "%s — %s (%d%%)" % ["Cooling" if st == "cooling" else "Working", name_text, int(job_progress(j) * 100.0)]
		"recharging":
			return "Recharging the heavy unit (%d%%)" % int(w()["robot"]["energy"])
		"done":
			return "Completed"
		"cancelled":
			return "Cancelled"
	return st


## Extra requirements beyond stored inputs. "" when the job may start.
func _blocked(j: Dictionary) -> String:
	var ch := get_node_or_null("/root/Chapter2")
	var kind := str(j["kind"])
	var unit := str(KINDS[kind]["unit"])
	if unit == "robot" and not bool(w()["robot"]["awake"]):
		return "the heavy unit is dormant"
	if unit == "robot" and bool(w()["robot"].get("dusty", false)):
		return "its air filters are packed with storm dust: clean them ([E] at the heavy unit)"
	if unit == "robot" and Weather.in_storm():
		return "waiting out the dust storm"
	if kind in ["clear_rockfall", "clear_boulders"] and not bool(w()["robot"]["drill"]):
		return "the drill has no head (lost in the cavity)"
	if kind == "install_pipe":
		if not bool(w()["route"]["confirmed"]):
			return "no confirmed route"
		if not was_done("excavate_basin"):
			return "the basin is not excavated yet"
		if not was_done("clear_rockfall"):
			return "the intake site is still under the rockfall"
		if has_open("clear_boulders"):
			return "the dune saddle is still choked with boulders"
	if not bool(j["reserved"]) and not _try_reserve(j):
		return "missing " + missing_text(j["reserve"])
	if ch != null:
		return ch.job_block_reason(j)
	return ""


# --------------------------------------------------------------- stepping

## Advances every machine by `minutes` of game time (small fixed substeps).
func step(minutes: float) -> void:
	if not GameState.active or minutes <= 0.0:
		return
	var left := minutes
	var any := false
	while left > 0.0:
		var dt := minf(left, 0.25)
		left -= dt
		if _step_robot(dt):
			any = true
		if _step_fab(dt):
			any = true
		if _step_water(dt):
			any = true
	if any:
		changed.emit()
	var hab := get_node_or_null("/root/Habitat")
	if hab != null:
		hab.step(minutes)
	var wx := get_node_or_null("/root/Weather")
	if wx != null:
		wx.step(minutes)
	var ch4 := get_node_or_null("/root/Chapter4")
	if ch4 != null:
		ch4.step(minutes)
	var ch5 := get_node_or_null("/root/Chapter5")
	if ch5 != null:
		ch5.step(minutes)


## While laying pipe the heavy unit drives along the segment it is laying.
func _follow_pipe(j: Dictionary, seg: int, t: float) -> void:
	var pts := route_points(w()["route"]["draft"])
	if seg + 1 >= pts.size():
		return
	var a := pts[seg]
	var b := pts[seg + 1]
	var p := a.lerp(b, t)
	var r: Dictionary = w()["robot"]
	r["x"] = p.x
	r["z"] = p.y
	var nv := (b - a).normalized()
	if nv.length() > 0.0:
		r["yaw"] = atan2(-nv.x, -nv.y)


## How far the pipe currently being laid has got: {"seg": index, "t": 0..1}, or {} when none.
func laying_progress() -> Dictionary:
	var j := robot_job()
	if j.is_empty() or str(j["kind"]) != "install_pipe" or str(j["state"]) != "working":
		return {}
	var pi := int(j["phase"])
	if pi < 1 or pi > int(j.get("segments", 1)):
		return {}
	var ph := phases(j)
	return {"seg": pi - 1, "t": clampf(float(j["t"]) / maxf(float(ph[pi][1]), 0.01), 0.0, 1.0)}


func _robot_target(j: Dictionary) -> Vector2:
	var t: Array = j["target"]
	return Vector2(float(t[0]), float(t[1]))


func robot_pos() -> Vector2:
	var r: Dictionary = w()["robot"]
	return Vector2(float(r["x"]), float(r["z"]))


## The landed ship plus the heavy unit's half width, one box per block (hangar, fuselage
## with the nose, grow room): the unit never drives through them, it goes round a corner.
const SHIP_KEEP_OUT := [Rect2(-23.0, -13.0, 16.5, 19.4), Rect2(-8.5, -7.9, 31.5, 14.3), Rect2(6.8, 0.0, 12.3, 8.9)]


## True when p is inside one of the ship's blocks, grown by `margin` (negative shrinks).
func in_ship(p: Vector2, margin := 0.0) -> bool:
	for rc: Rect2 in ship_rects(margin):
		if rc.has_point(p):
			return true
	return false


## The ship's footprints on the ground (no clearance), grown by `margin`.
static func ship_rects(margin := 0.0) -> Array:
	var out := []
	for rc: Rect2 in [ShipModel.HANGAR, Rect2(ShipModel.FUSELAGE.position, Vector2(ShipModel.NOSE_END - ShipModel.FUSELAGE.position.x, ShipModel.FUSELAGE.size.y)), ShipModel.GREENHOUSE]:
		out.append(rc.grow(margin))
	return out


func in_keep_out(p: Vector2) -> bool:
	for rc: Rect2 in SHIP_KEEP_OUT:
		if rc.has_point(p):
			return true
	return false


func seg_hits_keep_out(a: Vector2, b: Vector2) -> bool:
	for rc: Rect2 in SHIP_KEEP_OUT:
		if _seg_hits_rect(a, b, rc):
			return true
	return false


func _seg_hits_rect(a: Vector2, b: Vector2, rc: Rect2) -> bool:
	# Liang–Barsky clip of segment a-b against the rectangle.
	var t0 := 0.0
	var t1 := 1.0
	var d := b - a
	var ps := [-d.x, d.x, -d.y, d.y]
	var qs := [a.x - rc.position.x, rc.end.x - a.x, a.y - rc.position.y, rc.end.y - a.y]
	for i in 4:
		var pp: float = ps[i]
		var qq: float = qs[i]
		if absf(pp) < 0.00001:
			if qq < 0.0:
				return false
			continue
		var t := qq / pp
		if pp < 0.0:
			t0 = maxf(t0, t)
		else:
			t1 = minf(t1, t)
		if t0 > t1:
			return false
	return t1 - t0 > 0.0001


var _pfs: Dictionary = {}  # who -> Pathfinder (each keeps its own plan)
var _blk: Array = []
var _blk_at := -INF


## Re-read what the machines drive round at the next waypoint (a bed was planted or cleared).
var _blk_ver := 0
var _pf_ver := {}


func invalidate_paths() -> void:
	_blk_at = -INF


## Everything the big machines (heavy unit, MX-3) drive round, as circles {pos, r}:
## boulders, the lake, beds with plants in them, and the mine's structures.
func path_blockers() -> Array:
	var out := _circles().duplicate()
	if GameState.data.has("habitat"):
		for p in Habitat.PATCH_ORDER:
			if Habitat.plants_in(p).is_empty():
				continue
			var pr := float(Habitat.PATCHES[p]["r"])
			var tot := Habitat.total_cov(p)
			out.append({"pos": Habitat.patch_pos(p), "r": snappedf(pr * (0.55 + 0.7 * sqrt(tot)), 0.5), "name": Habitat.patch_name(p)})
	out.append_array(Chapter4.path_blockers())
	out.append_array(Chapter5.path_blockers())
	return out


## Next point to drive at on the way from p to `to`: `to` itself when the straight line is
## clear, otherwise the next corner of a path round the ship, rocks, lake and planted beds.
## Inside the ship's box (the garage) the unit drives straight.
func next_waypoint(p: Vector2, to: Vector2, who := "robot") -> Vector2:
	if in_keep_out(p):
		return to
	if not _pfs.has(who):
		_pfs[who] = Pathfinder.new()
	var pf: Pathfinder = _pfs[who]
	# The blocker list changes slowly (plants spread, boulders cleared): refresh it every
	# few game minutes, or at once after a load.
	var c := GameState.clock()
	if absf(c - _blk_at) > 5.0:
		_blk = path_blockers()
		_blk_at = c
		_blk_ver += 1
	# Only hand the pathfinder the list when it changed: comparing it costs a frame's worth.
	if int(_pf_ver.get(who, -1)) != _blk_ver:
		_pf_ver[who] = _blk_ver
		pf.set_world(_blk, SHIP_KEEP_OUT)
	return pf.next(p, to)


func _move_robot(to: Vector2, dt: float) -> bool:
	var r: Dictionary = w()["robot"]
	var p := robot_pos()
	var goal := to
	var via := next_waypoint(p, to)
	if via != to:
		# Head for the corner; arriving there is not arriving at the goal.
		var dv := via - p
		var sv := ROBOT_SPEED * dt
		var nv := dv.normalized()
		if dv.length() <= sv:
			r["x"] = via.x
			r["z"] = via.y
		else:
			r["x"] = p.x + nv.x * sv
			r["z"] = p.y + nv.y * sv
		r["yaw"] = atan2(-nv.x, -nv.y)
		return false
	var d := goal - p
	var step_len := ROBOT_SPEED * dt
	if d.length() <= step_len:
		r["x"] = to.x
		r["z"] = to.y
		return true
	var n := d.normalized()
	r["x"] = p.x + n.x * step_len
	r["z"] = p.y + n.y * step_len
	r["yaw"] = atan2(-n.x, -n.y)
	return false


func _step_robot(dt: float) -> bool:
	var r: Dictionary = w()["robot"]
	if not bool(r["awake"]):
		return false
	var job := job_by_id(int(r["job"]))
	if job.is_empty() or not _open(job):
		r["job"] = 0
		job = {}
		# Pick the first job in the queue that is not blocked; others show why they wait.
		for j in jobs():
			if not _open(j) or str(KINDS[str(j["kind"])]["unit"]) != "robot":
				continue
			var why := _blocked(j)
			if why != "":
				if str(j["state"]) != "waiting" or str(j["wait"]) != why:
					j["state"] = "waiting"
					j["wait"] = why
					changed.emit()
				continue
			if job.is_empty():
				job = j
				r["job"] = int(j["id"])
				j["state"] = "queued"
				j["wait"] = ""
			elif str(j["state"]) == "waiting":
				j["state"] = "queued"
				j["wait"] = ""
	var home := WorldLayout.HEAVY_HOME
	if bool(r.get("shelter", false)):
		# Ordered into the garage for a storm: any job pauses where it is and waits.
		if not job.is_empty():
			if str(job["state"]) != "waiting":
				job["state"] = "waiting"
				job["wait"] = "the heavy unit is sheltering in the garage"
			r["job"] = 0
		if _move_robot(home, dt):
			r["state"] = "sheltered"
			r["energy"] = minf(float(r["energy"]) + ROBOT_CHARGE_RATE * dt, 100.0)
		else:
			r["state"] = "sheltering"
		r["phase"] = ""
		return true
	if job.is_empty():
		# Idle: drive home and top up.
		var at_home := _move_robot(home, dt)
		if at_home:
			var e := float(r["energy"])
			if e < 100.0:
				r["energy"] = minf(e + ROBOT_CHARGE_RATE * dt, 100.0)
				r["state"] = "charging"
			else:
				r["state"] = "idle"
		else:
			r["state"] = "returning"
		r["phase"] = ""
		return true
	# Low energy before (or between) work: recharge first.
	var energy := float(r["energy"])
	if str(r["state"]) == "recharging" or (energy < ROBOT_LOW and str(job["state"]) in ["queued", "traveling"]):
		r["state"] = "recharging"
		job["state"] = "recharging"
		if _move_robot(home, dt):
			r["energy"] = minf(energy + ROBOT_CHARGE_RATE * dt, 100.0)
			if float(r["energy"]) >= 95.0:
				r["state"] = "busy"
				job["state"] = "traveling"
		return true
	r["state"] = "busy"
	if str(job["state"]) in ["queued", "traveling"]:
		job["state"] = "traveling"
		r["energy"] = maxf(energy - 0.4 * dt, 0.0)
		if _move_robot(_robot_target(job), dt):
			job["state"] = "working"
			_on_job_started(job)
		return true
	# Working through the phases.
	var ph := phases(job)
	var pi := int(job["phase"])
	var pname := str(ph[pi][0])
	job["state"] = "cooling" if pname.begins_with("Cooling") else "working"
	r["phase"] = pname
	r["energy"] = maxf(energy - float(KINDS[str(job["kind"])].get("drain", 1.0)) * dt, 0.0)
	job["t"] = float(job["t"]) + dt
	if str(job["kind"]) == "install_pipe" and pi >= 1:
		_follow_pipe(job, pi - 1, clampf(float(job["t"]) / maxf(float(ph[pi][1]), 0.01), 0.0, 1.0))
	_on_job_tick(job)
	if float(job["t"]) >= float(ph[pi][1]):
		job["t"] = 0.0
		job["phase"] = pi + 1
		if int(job["phase"]) >= ph.size():
			_complete(job)
			r["job"] = 0
			r["phase"] = ""
		else:
			_on_job_tick(job)
	return true


func _step_fab(dt: float) -> bool:
	var fab: Dictionary = w()["fab"]
	var job := job_by_id(int(fab["job"]))
	if job.is_empty() or not _open(job):
		fab["job"] = 0
		job = {}
		for j in jobs():
			if not _open(j) or str(KINDS[str(j["kind"])]["unit"]) != "fab":
				continue
			var why := _blocked(j)
			if why != "":
				if str(j["state"]) != "waiting" or str(j["wait"]) != why:
					j["state"] = "waiting"
					j["wait"] = why
					changed.emit()
				continue
			if job.is_empty():
				job = j
				fab["job"] = int(j["id"])
			j["state"] = "queued"
			j["wait"] = ""
	if job.is_empty():
		return false
	job["state"] = "working"
	job["t"] = float(job["t"]) + dt
	var ph := phases(job)
	if float(job["t"]) >= float(ph[int(job["phase"])][1]):
		job["t"] = 0.0
		job["phase"] = int(job["phase"]) + 1
		if int(job["phase"]) >= ph.size():
			_complete(job)
			fab["job"] = 0
	return true


func _on_job_started(j: Dictionary) -> void:
	# Drilling jobs turn the unit so its mast stands over the hole.
	if j.has("face"):
		w()["robot"]["yaw"] = float(j["face"])
	var ch := get_node_or_null("/root/Chapter2")
	if ch != null:
		ch.on_job_started(j)
	var ch3 := get_node_or_null("/root/Chapter3")
	if ch3 != null:
		ch3.on_job_started(j)
	var ch4 := get_node_or_null("/root/Chapter4")
	if ch4 != null:
		ch4.on_job_started(j)
	var ch5 := get_node_or_null("/root/Chapter5")
	if ch5 != null:
		ch5.on_job_started(j)


func _on_job_tick(j: Dictionary) -> void:
	match str(j["kind"]):
		"install_pipe":
			if int(j["phase"]) >= 1 and not bool(w()["water"]["pump"]):
				w()["water"]["pump"] = true  # the pump went in first, at the intake
				changed.emit()
			var laid := clampi(int(j["phase"]) - 1, 0, int(j.get("segments", 1)))
			if laid != int(w()["route"]["laid"]):
				w()["route"]["laid"] = laid
				changed.emit()
		"excavate_basin":
			w()["basin_progress"] = job_progress(j)
		"clear_rockfall":
			w()["rockfall_progress"] = job_progress(j)


func _complete(j: Dictionary) -> void:
	if bool(j["reserved"]):
		_take_items(j["reserve"])
	j["state"] = "done"
	j["done_at"] = GameState.clock()
	match str(j["kind"]):
		"fab_pipe":
			add_items({"pipe_segment": int(j.get("segments", 1))})
		"fab_pump":
			add_items({"pump_unit": 1})
		"fab_mx_core":
			add_items({"mx_core": 1})
		"fab_temp_drum":
			add_items({"temp_drum": 1})
		"install_pipe":
			w()["route"]["laid"] = int(j.get("segments", 1))
			w()["water"]["pump"] = true
		"excavate_basin":
			w()["basin_progress"] = 1.0
		"clear_rockfall":
			w()["rockfall_progress"] = 1.0
		"clear_boulders":
			var cl: Array = w()["cleared"]
			if not str(j.get("field", "saddle")) in cl:
				cl.append(str(j.get("field", "saddle")))
	_blk_at = -INF  # the world may have changed: re-read what to drive round
	job_finished.emit(j)
	var ch := get_node_or_null("/root/Chapter2")
	if ch != null:
		ch.on_job_done(j)
	var ch3 := get_node_or_null("/root/Chapter3")
	if ch3 != null:
		ch3.on_job_done(j)
	var ch4 := get_node_or_null("/root/Chapter4")
	if ch4 != null:
		ch4.on_job_done(j)
	var ch5 := get_node_or_null("/root/Chapter5")
	if ch5 != null:
		ch5.on_job_done(j)
	changed.emit()


## True while something is actually progressing (used by "rest until jobs end").
func busy() -> bool:
	for j in open_jobs():
		if str(j["state"]) in ["queued", "traveling", "working", "cooling", "recharging"]:
			return true
	var wt: Dictionary = w()["water"]
	if bool(wt["on"]) and float(wt["lake"]) < LAKE_TARGET:
		return true
	if Weather.pending() or Weather.in_storm():
		return true
	if Chapter4.busy() or Chapter5.busy():
		return true
	return Chapter3.germinating()


## The heavy unit is standing in its garage stall: sheltering from a storm, or lifting the MX-3.
func in_garage() -> bool:
	if Weather.sheltered():
		return true
	var j := robot_job()
	return not j.is_empty() and str(j["kind"]) == "mx_track" and str(j["state"]) in ["working", "cooling"]


# ------------------------------------------------------------------ power

func power_load() -> Dictionary:
	var parts := [["Ship systems", LOAD_BASE]]
	if int(w()["fab"]["job"]) != 0:
		parts.append(["Fabricator", LOAD_FAB])
	if bool(w()["water"]["on"]):
		parts.append(["Pump", LOAD_PUMP])
	var r: Dictionary = w()["robot"]
	if str(r["state"]) in ["charging", "recharging"] and robot_pos().distance_to(WorldLayout.HEAVY_HOME) < 0.5:
		parts.append(["Heavy unit charging", LOAD_CHARGE])
	var total := 0.0
	for p in parts:
		total += float(p[1])
	return {"total": total, "cap": POWER_CAP, "parts": parts}


# ------------------------------------------------------------------ water

func pipe_capacity() -> float:
	var rlen := float(w()["route"].get("length", 0.0))
	return clampf(40.0 - rlen * 0.08, 18.0, 40.0) * Weather.pipe_factor()


func pipeline_complete() -> bool:
	var rt: Dictionary = w()["route"]
	return bool(rt["confirmed"]) and int(rt["segments"]) > 0 and int(rt["laid"]) >= int(rt["segments"]) and bool(w()["water"]["pump"])


func _step_water(dt: float) -> bool:
	var wt: Dictionary = w()["water"]
	var lake := float(wt["lake"])
	var changed_any := false
	var src := float(wt["source"])
	wt["source"] = minf(src + SOURCE_RECHARGE * dt, SOURCE_START)
	wt["flow"] = 0.0
	# Automatic mode (from Chapter 3) manages its own breaker: a power trip clears itself once
	# the load allows the pump again (older saves could be left stuck on a trip).
	if bool(wt.get("auto", false)) and str(wt["fault"]) == "power" and float(power_load()["total"]) + LOAD_PUMP <= POWER_CAP:
		wt["fault"] = ""
		Mission.toast.emit("Pump breaker reset automatically: the load is back under the limit.", "info")
	# Automatic top-up (from Chapter 3): the pump restarts itself when the lake runs low.
	if bool(wt.get("auto", false)) and not bool(wt["on"]) and not bool(wt.get("hold", false)) and str(wt["fault"]) == "" and pipeline_complete() \
			and lake < LAKE_TARGET * 0.9 and float(power_load()["total"]) + LOAD_PUMP <= POWER_CAP:
		wt["on"] = true
	elif bool(wt.get("auto", false)) and bool(wt["on"]) and lake >= LAKE_TARGET * 1.3 and not Chapter5.wants_water():
		wt["on"] = false  # automatic mode rests the pump once the lake is well above target
	if bool(wt["on"]):
		var pw := power_load()
		if float(pw["total"]) > POWER_CAP and bool(wt.get("auto", false)):
			# Automatic mode yields to the fabricator instead of tripping, and resumes after.
			wt["on"] = false
			wt["flow"] = 0.0
			changed.emit()
			return true
		if float(pw["total"]) > POWER_CAP:
			wt["on"] = false
			wt["fault"] = "power"
			fault.emit("Pump tripped: power overload (%.0f kW of %.0f kW). The fabricator and the pump cannot run together. Reset the pump switch once the fabricator is idle." % [float(pw["total"]), POWER_CAP])
			changed.emit()
			return true
		var src_now := float(wt["source"])
		var flow := minf(PUMP_RATE, pipe_capacity())
		if src_now < flow * dt:
			flow = SOURCE_RECHARGE
		wt["flow"] = flow
		wt["source"] = maxf(src_now - flow * dt, 0.0)
		lake = minf(lake + flow * dt, LAKE_CAPACITY)
		if bool(wt["clogged_once"]):
			var before := float(wt["silt"])
			wt["silt"] = minf(before + flow * dt / FILTER_LOAD, 1.0)
			if before < 0.8 and float(wt["silt"]) >= 0.8:
				Mission.toast.emit("Intake strainer 80% silted. Clean it at the intake before it blocks the pump.", "warn")
		changed_any = true
		if bool(wt["clogged_once"]) and float(wt["silt"]) >= 1.0:
			wt["on"] = false
			wt["fault"] = "clog"
			wt["flow"] = 0.0
			fault.emit("Pump stopped: the intake strainer is full of silt again. Clean it at the intake by the ravine.")
		if lake >= CLOG_AT and not bool(wt["clogged_once"]):
			wt["clogged_once"] = true
			wt["on"] = false
			wt["fault"] = "clog"
			wt["flow"] = 0.0
			fault.emit("Pump stopped: the intake strainer is clogged with silt. Clear it at the intake by the ravine.")
	if lake > 0.0:
		lake = maxf(lake - evaporation() * dt, 0.0)
	wt["lake"] = lake
	return changed_any


## Sunlight 0 (night) to 1 (noon) from the shared clock.
static func sun() -> float:
	var h := GameState.hour_of_day()
	return maxf(sin((h - 6.0) / 12.0 * PI), 0.0)


## Evaporation from the lake now (m³ per game minute): strong under the midday sun,
## almost nothing at night. Averages about EVAPORATION over a day.
func evaporation() -> float:
	return EVAPORATION * (0.25 + 2.0 * sun())


## How full the intake strainer is (0 clean – 1 blocked).
func silt() -> float:
	return float(w()["water"]["silt"])


## Height of the lake surface, or -INF when the basin is dry.
func lake_level() -> float:
	if lake() <= 0.5:
		return -INF
	var b := WorldLayout.basin_site()
	return Terrain.height(b.x, b.y) + 0.08 + 1.8 * clampf(lake() / LAKE_CAPACITY, 0.0, 1.0)


## Water depth over the ground at p (metres), 0 on dry ground.
func water_depth(p: Vector2) -> float:
	var d2 := Chapter5.water_depth2(p)
	var lv := lake_level()
	# The first lake is the basin's bowl: low ground beyond its shore (the spillway runnel)
	# is not under it.
	if lv == -INF:
		return d2
	var bd := p.distance_to(WorldLayout.basin_site())
	if bd > 22.0:
		return d2
	if bd > lake1_radius() + 0.8 and float(Chapter5.flume_nearest(p)[1]) < 4.0:
		return d2
	return maxf(maxf(lv - Terrain.height(p.x, p.y), 0.0), d2)


var _l1r_lv := INF
var _l1r := 0.0


## How far the first lake reaches from the basin's centre (the basin floor rises 2.4 m over
## 17 m, smoothstep; the lake's disc is sized the same way).
func lake1_radius() -> float:
	var lv := lake_level()
	if lv == -INF:
		return 0.0
	if absf(lv - _l1r_lv) < 0.01:
		return _l1r
	var b := WorldLayout.basin_site()
	var target := clampf((lv - Terrain.height(b.x, b.y)) / 2.4, 0.0, 1.0)
	var lo := 0.0
	var hi := 17.0
	for i in 20:
		var mid := (lo + hi) * 0.5
		if smoothstep(0.0, 17.0, mid) < target:
			lo = mid
		else:
			hi = mid
	_l1r_lv = lv
	_l1r = lo
	return lo


## Distinct, readable water/supply state (never colour alone).
func water_status() -> Dictionary:
	var wt: Dictionary = w()["water"]
	var rt: Dictionary = w()["route"]
	var lines := []
	var state := "none"
	if not bool(rt["confirmed"]):
		state = "no_route"
		lines.append("Pipeline: not planned.")
	elif not pipeline_complete():
		state = "disconnected"
		lines.append("Pipeline: DISCONNECTED — %d of %d segments laid%s." % [int(rt["laid"]), int(rt["segments"]),
			"" if bool(wt["pump"]) else ", pump not installed"])
	else:
		lines.append("Pipeline: connected, %d segments, %.0f m, capacity %.0f m³/min." % [int(rt["segments"]), float(rt.get("length", 0.0)), pipe_capacity()])
		match str(wt["fault"]):
			"clog":
				state = "clog"
				lines.append("Pump: STOPPED — intake strainer clogged (no flow).")
			"power":
				state = "power"
				lines.append("Pump: STOPPED — interrupted power (overload tripped the breaker).")
			_:
				if bool(wt["on"]):
					state = "running"
					var f := float(wt["flow"])
					if f < PUMP_RATE - 0.5:
						state = "low"
						if float(wt["source"]) < 1.0:
							lines.append("Pump: running, LOW PRODUCTION — source storage empty, limited to melt (%.0f m³/min)." % f)
						else:
							lines.append("Pump: running, LOW PRODUCTION — pipe capacity limits flow to %.0f m³/min." % f)
					else:
						lines.append("Pump: running, %.0f m³/min." % f)
				else:
					state = "off"
					lines.append("Pump: off.")
	lines.append("Source (sub-surface ice cavity): %.0f m³ stored, melt %.0f m³/min." % [float(wt["source"]), SOURCE_RECHARGE])
	lines.append("Lake: %.0f m³ of %.0f m³ (target %.0f). Evaporation now %.1f m³/min (%s)." % [float(wt["lake"]), LAKE_CAPACITY, LAKE_TARGET, evaporation(),
		"strong midday sun" if sun() > 0.75 else ("night, almost none" if sun() <= 0.0 else "low sun")])
	if bool(wt["clogged_once"]):
		lines.append("Intake strainer: %d%% silted%s." % [int(silt() * 100.0), " — clean it soon" if silt() > 0.7 else ""])
	var pw := power_load()
	lines.append("Power: %.0f of %.0f kW%s." % [float(pw["total"]), POWER_CAP, " — OVERLOAD" if float(pw["total"]) > POWER_CAP else ""])
	return {"state": state, "lines": lines}


# ------------------------------------------------------------------ route

## Keep-out circles for the heavy unit: boulders, landmarks and, once it holds water,
## the lake (it may work in the shallows at the edge, never drive through deep water).
func _circles() -> Array:
	var out := blockers()
	if lake_level() != -INF:
		out.append({"pos": WorldLayout.basin_site(), "r": lake_keep_radius(), "name": "the lake"})
	return out


var _keep_cache := Vector2(-1.0, 0.0)  # (lake volume, radius)


## Radius out to which the lake is deeper than the heavy unit's treads (0.35 m).
func lake_keep_radius() -> float:
	var vol := snappedf(lake(), 5.0)
	if _keep_cache.x == vol:
		return _keep_cache.y
	var b := WorldLayout.basin_site()
	var r := 0.0
	while r < 17.0 and water_depth(b + Vector2(r, 0.0)) > 0.35:
		r += 0.5
	_keep_cache = Vector2(vol, r)
	return r


## Steer round the first keep-out circle that the straight run p→via would cross.
func _avoid(p: Vector2, via: Vector2) -> Vector2:
	var d := via - p
	var length := d.length()
	if length < 0.05:
		return via
	var n := d / length
	var best_t := INF
	var hit := {}
	for c in _circles():
		var cp: Vector2 = c["pos"]
		var cr := float(c["r"]) + 1.4
		if cr <= 1.5 or p.distance_to(cp) < cr or via.distance_to(cp) < cr:
			continue
		var t := clampf((cp - p).dot(n), 0.0, length)
		if (p + n * t).distance_to(cp) < cr and t < best_t:
			best_t = t
			hit = c
	if hit.is_empty():
		return via
	var hp: Vector2 = hit["pos"]
	var hr := float(hit["r"]) + 2.4
	var side := Vector2(-n.y, n.x)
	var sgn := 1.0 if (p + n * best_t - hp).dot(side) >= 0.0 else -1.0
	# Aim at the rim point a quarter turn ahead of where we stand, on the near side.
	var out := (p - hp).normalized()
	var w := hp + (out + side * sgn * 1.2).normalized() * hr
	return w


func obstacles() -> Array:
	if _obstacles.is_empty():
		_obstacles = WorldLayout.obstacles()
	return _obstacles


## Everything solid right now: fixed obstacles plus boulder fields not yet cleared.
func blockers() -> Array:
	var out := obstacles().duplicate()
	for o in WorldLayout.saddle_boulders():
		if not str(o["clear"]) in (w()["cleared"] as Array):
			out.append(o)
	return out


func cleared(field: String) -> bool:
	return field in (w()["cleared"] as Array)


## True when nothing solid is left in the dune saddle (tests and the route view).
func anchor_ok_on_saddle() -> bool:
	return _anchor_problem(WorldLayout.saddle()) == ""


## The laid main pipe as [a, b] pairs on the ground (what R-2 climbs over).
func pipe_segments() -> Array:
	var out := []
	var rt: Dictionary = w()["route"]
	if not bool(rt.get("confirmed", false)):
		return out
	var pts := route_points(rt["draft"])
	var laid := int(rt["laid"])
	for i in range(1, mini(laid + 1, pts.size())):
		out.append([pts[i - 1], pts[i]])
	return out


func route_points(anchors: Array) -> Array[Vector2]:
	var pts: Array[Vector2] = [WorldLayout.intake()]
	for a in anchors:
		pts.append(Vector2(float(a[0]), float(a[1])))
	return pts


func _in_ship(p: Vector2) -> bool:
	return absf(p.x) < 14.0 and absf(p.y) < 5.5


func _anchor_problem(p: Vector2) -> String:
	if absf(p.x) > Terrain.BOUND - 4.0 or absf(p.y) > Terrain.BOUND - 4.0:
		return "outside the valley"
	if _in_ship(p):
		return "on the ship's footprint"
	for o in blockers():
		if p.distance_to(o["pos"]) < float(o["r"]):
			return "on %s" % o["name"]
	var slope := rad_to_deg(acos(clampf(Terrain.slope_at(p.x, p.y), -1.0, 1.0)))
	if slope > ANCHOR_SLOPE_MAX:
		return "ground too steep for an anchor (%d°, max %d°)" % [int(slope), int(ANCHOR_SLOPE_MAX)]
	return ""


func _segment_problem(a: Vector2, b: Vector2) -> Dictionary:
	var length := a.distance_to(b)
	var worst := 0.0
	var n := maxi(int(length / 1.5), 1)
	var prev_h := Terrain.height(a.x, a.y)
	for i in range(1, n + 1):
		var p := a.lerp(b, float(i) / n)
		var h := Terrain.height(p.x, p.y)
		worst = maxf(worst, rad_to_deg(atan2(absf(h - prev_h), length / n)))
		prev_h = h
	var top := -INF
	for i in n + 1:
		var q := a.lerp(b, float(i) / n)
		top = maxf(top, Terrain.height(q.x, q.y))
	var ih := Terrain.height(WorldLayout.intake().x, WorldLayout.intake().y)
	var out := {"len": length, "grade": worst, "reason": "", "lift": top - ih, "clear": []}
	if length > SEG_MAX:
		out["reason"] = "too long (%.0f m, max %.0f m between anchors)" % [length, SEG_MAX]
	elif length < SEG_MIN:
		out["reason"] = "anchors too close together"
	elif top - ih > LIFT_MAX:
		out["reason"] = "climbs %.1f m above the intake: the pump lifts water %.1f m at most" % [top - ih, LIFT_MAX]
	elif worst > GRADE_MAX:
		out["reason"] = "too steep (%.0f°, max %.0f°)" % [worst, GRADE_MAX]
	else:
		for o in blockers():
			if Terrain.seg(o["pos"], a, b).x < float(o["r"]) * 0.85:
				if o.has("clear"):
					if not str(o["clear"]) in out["clear"]:
						(out["clear"] as Array).append(str(o["clear"]))
					continue
				out["reason"] = "blocked by %s" % o["name"]
				break
		if out["reason"] == "":
			for i in n + 1:
				if _in_ship(a.lerp(b, float(i) / n)):
					out["reason"] = "crosses the ship"
					break
	return out


## Full check of a route draft. anchors = [[x, z], ...] placed after the fixed intake.
func check_route(anchors: Array) -> Dictionary:
	var pts := route_points(anchors)
	var segs := []
	var anchor_info := []
	var problems := []
	var length := 0.0
	var clearing := []
	for i in range(1, pts.size()):
		var ap := _anchor_problem(pts[i])
		anchor_info.append({"pos": pts[i], "reason": ap})
		if ap != "":
			problems.append("Anchor %d: %s." % [i, ap])
		var s := _segment_problem(pts[i - 1], pts[i])
		s["a"] = pts[i - 1]
		s["b"] = pts[i]
		segs.append(s)
		length += float(s["len"])
		for f in s["clear"]:
			if not f in clearing:
				clearing.append(f)
		if str(s["reason"]) != "":
			problems.append("Segment %d: %s." % [i, s["reason"]])
	var reaches := pts.size() > 1 and pts[pts.size() - 1].distance_to(WorldLayout.basin_site()) <= WorldLayout.BASIN_END_RADIUS
	if anchors.size() > MAX_ANCHORS:
		problems.append("Too many anchors (%d, max %d)." % [anchors.size(), MAX_ANCHORS])
	if anchors.is_empty():
		problems.append("Place anchors from the intake toward the basin.")
	elif not reaches:
		problems.append("The route must end inside the basin ring (within %d m of its centre)." % int(WorldLayout.BASIN_END_RADIUS))
	var cost := {"polymer": int(ceil(length / 10.0)), "alloy": anchors.size()}
	return {"valid": problems.is_empty(), "problems": problems, "segments": segs, "anchors": anchor_info,
		"length": length, "cost": cost, "capacity": clampf(40.0 - length * 0.08, 18.0, 40.0), "reaches": reaches,
		"clearing": clearing}


func set_draft(anchors: Array) -> void:
	if bool(w()["route"]["confirmed"]):
		return
	w()["route"]["draft"] = anchors.duplicate(true)
	changed.emit()


## Confirms the drafted route: queues the pipe fabrication and the installation.
func confirm_route() -> Dictionary:
	var rt: Dictionary = w()["route"]
	if bool(rt["confirmed"]):
		return {"ok": false, "reason": "A route is already confirmed. Cancel its jobs in the work queue to change it."}
	var c := check_route(rt["draft"])
	if not bool(c["valid"]):
		return {"ok": false, "reason": "The route is not valid yet: " + " ".join(c["problems"])}
	var segs: int = (rt["draft"] as Array).size()
	rt["confirmed"] = true
	rt["segments"] = segs
	rt["length"] = float(c["length"])
	rt["laid"] = 0
	for f in c["clearing"]:
		if not cleared(str(f)) and not has_open("clear_boulders"):
			queue("clear_boulders", WorldLayout.saddle() + Vector2(-4.5, 0.0), {}, {"field": str(f)})
	queue("fab_pipe", Vector2.ZERO, c["cost"], {"segments": segs})
	queue("install_pipe", WorldLayout.intake(), {"pipe_segment": segs, "pump_unit": 1}, {"segments": segs})
	changed.emit()
	return {"ok": true}


func queue_pump() -> Dictionary:
	if has_open("fab_pump") or was_done("fab_pump"):
		return {"ok": false, "reason": "The pump unit is already ordered."}
	var j := queue("fab_pump", Vector2.ZERO, PUMP_COST)
	return {"ok": true, "job": j}


# ------------------------------------------------------------------- pump

func pump_on() -> bool:
	return bool(w()["water"]["on"])


func pump_fault() -> String:
	return str(w()["water"]["fault"])


func lake() -> float:
	return float(w()["water"]["lake"])


func set_pump(on: bool) -> String:
	var wt: Dictionary = w()["water"]
	if on:
		if not pipeline_complete():
			return "The pipe is disconnected: %d of %d segments laid." % [int(w()["route"]["laid"]), int(w()["route"]["segments"])]
		if str(wt["fault"]) == "clog":
			return "The intake strainer is clogged. Clear it first."
		var pw := power_load()
		if float(pw["total"]) + LOAD_PUMP > POWER_CAP:
			return "Not enough power: %.0f kW in use, the pump needs %.0f kW of %.0f kW. Wait for the fabricator to finish." % [float(pw["total"]), LOAD_PUMP, POWER_CAP]
		wt["fault"] = ""
	wt["on"] = on
	changed.emit()
	return ""


func clear_clog() -> bool:
	var wt: Dictionary = w()["water"]
	if str(wt["fault"]) != "clog":
		return false
	wt["fault"] = ""
	wt["silt"] = 0.0
	changed.emit()
	return true


## Preventive cleaning while the pump is not blocked yet.
func clean_strainer() -> bool:
	var wt: Dictionary = w()["water"]
	if str(wt["fault"]) == "clog":
		return clear_clog()
	if float(wt["silt"]) < 0.05:
		return false
	wt["silt"] = 0.0
	changed.emit()
	return true


# --------------------------------------------------------------- robot api

func wake_robot() -> void:
	var r: Dictionary = w()["robot"]
	r["awake"] = true
	r["state"] = "idle"
	r["x"] = WorldLayout.HEAVY_HOME.x
	r["z"] = WorldLayout.HEAVY_HOME.y
	changed.emit()


func robot() -> Dictionary:
	return w()["robot"]


func robot_job() -> Dictionary:
	return job_by_id(int(w()["robot"]["job"]))


## One-line summaries for the HUD.
func status_lines() -> Array:
	var out := []
	var r: Dictionary = w()["robot"]
	if bool(r["awake"]):
		var j := robot_job()
		var txt := ""
		if not j.is_empty():
			txt = "%s: %s" % [job_label(j), job_status(j)]
		else:
			match str(r["state"]):
				"charging":
					txt = "charging (%d%%)" % int(r["energy"])
				"returning":
					txt = "returning to its parking spot"
				_:
					txt = "idle"
		out.append("%s · %s · energy %d%%" % [Mission.HEAVY_SERIAL, txt, int(r["energy"])])
	var fj := job_by_id(int(w()["fab"]["job"]))
	if not fj.is_empty():
		out.append("Fabricator · %s (%d%%)" % [job_label(fj), int(job_progress(fj) * 100.0)])
	for j in open_jobs():
		if str(j["state"]) == "waiting":
			out.append("WAITING · %s — %s" % [job_label(j), j["wait"]])
	var wt: Dictionary = w()["water"]
	if bool(wt["pump"]):
		var ws := water_status()
		var head := "Pump · "
		match str(ws["state"]):
			"running":
				head += "running %.0f m³/min" % float(wt["flow"])
			"low":
				head += "LOW PRODUCTION %.0f m³/min" % float(wt["flow"])
			"clog":
				head += "STOPPED — strainer clogged"
			"power":
				head += "STOPPED — power interrupted"
			_:
				head += "off"
		out.append(head + " · lake %.0f / %.0f m³" % [float(wt["lake"]), LAKE_TARGET])
	return out
