extends Node
## Dust storms over Ship Valley (from late Chapter 3 on). The terminal forecasts each storm
## a few hours ahead. Before it arrives E-1 sends the heavy unit into the garage, covers the
## planted beds and closes the lake pump. The storm itself lasts about an hour and a half.
## Afterwards there is work: sand drifted onto the pipeline, survey flags knocked down, and
## whatever was left out pays a moderate price (the heavy unit loses charge and needs its
## filters cleaned, uncovered beds lose some cover, an open pump silts its strainer full).
## Everything is fixable. Deterministic: the schedule and the damage come from saved state.

signal changed

const LEAD := 240.0  # minutes between the forecast and the storm
const LENGTH := 90.0  # minutes of storm
const RAMP := 12.0  # minutes the wind takes to build up and die down
const GAP_MIN := 1800.0  # minutes from one storm's end to the next forecast
const GAP_MAX := 3000.0
const STORM_DRAIN := 2.5  # E-1's charge drain outside while it blows
const COVER_LOSS := 0.35  # share of cover an uncovered bed loses
const ROBOT_LOSS := 40.0  # % charge the heavy unit loses if caught outside
const SAND_SEGMENTS := 2
const BROKEN_FLAGS := 2
## Sand on a pipe segment chokes it: each drift costs this share of the pipe's capacity.
const SAND_CHOKE := 0.3


func s() -> Dictionary:
	if not GameState.data.has("weather") or typeof(GameState.data["weather"]) != TYPE_DICTIONARY:
		GameState.data["weather"] = {}
	var d: Dictionary = GameState.data["weather"]
	var defaults := {"phase": "clear", "next": -1.0, "start": -1.0, "end": -1.0, "count": 0,
		"covered": [], "sand": [], "broken": [], "report": "", "rng": 0}
	for k in defaults:
		if not d.has(k):
			d[k] = defaults[k]
	return d


func phase() -> String:
	return str(s()["phase"])


## A storm has been forecast and has not arrived yet.
func pending() -> bool:
	return phase() == "forecast"


func in_storm() -> bool:
	return phase() == "storm"


func storms_seen() -> int:
	return int(s()["count"])


func start_time() -> float:
	return float(s()["start"])


func end_time() -> float:
	return float(s()["end"])


## 0 calm – 1 full storm (builds up and dies down over a few minutes).
func intensity() -> float:
	if not in_storm():
		return 0.0
	var c := GameState.clock()
	return clampf(minf((c - start_time()) / RAMP, (end_time() - c) / RAMP), 0.0, 1.0)


## Schedules a forecast `minutes` from now (no-op while a storm is already on the way).
func schedule(minutes: float) -> void:
	var d := s()
	if phase() != "clear":
		return
	d["next"] = GameState.clock() + minutes
	changed.emit()


# ------------------------------------------------------------------ stepping

func step(minutes: float) -> void:
	if not GameState.active or GameState.data.is_empty():
		return
	_step_rover(minutes)
	var d := s()
	var c := GameState.clock()
	match phase():
		"clear":
			if float(d["next"]) >= 0.0 and c >= float(d["next"]):
				_forecast()
		"forecast":
			if c >= float(d["start"]):
				d["phase"] = "storm"
				Mission.say("VESTA", "Dust front over the valley. Wind %d metres a second and rising. Visibility falling." % (18 + int(d["count"]) * 3))
				Mission.toast.emit("DUST STORM — until %s. Charge drains fast outside." % GameState.clock_text(float(d["end"])), "warn")
				changed.emit()
		"storm":
			if c >= float(d["end"]):
				_aftermath()


func _forecast() -> void:
	var d := s()
	d["phase"] = "forecast"
	d["start"] = GameState.clock() + LEAD
	d["end"] = float(d["start"]) + LENGTH
	d["next"] = -1.0
	Mission.say("VESTA", "Weather: a dust storm is coming in from the west. Arrival about %s, lasting an hour and a half." % GameState.clock_text(float(d["start"])))
	if storms_seen() == 0:
		Mission.say("VESTA", "Before it hits: send the heavy unit into the garage, cover the planted beds, and close the lake pump.")
		Mission.say("E-1", "Garage, covers, pump. Got it. Then I hide too.", "explorer")
	Works.fault.emit("Storm warning: dust storm at %s (in %d h). Prepare: heavy unit into the garage, cover the beds, close the pump." % [
		GameState.clock_text(float(d["start"])), int(round(LEAD / 60.0))])
	_send_rover_in()
	Mission.autosave_requested.emit("storm_forecast")
	changed.emit()


# --------------------------------------------------------------- R-2 and storms

const ROVER_SPEED := 15.0  # metres per game minute when it drives itself


## R-2's own storm drill: "" (normal), "going" (driving to the garage door), "in" (parked in
## the garage), "out" (driving back to its bay after the storm).
func rover_storm() -> String:
	return str(Habitat.rover().get("storm", ""))


func rover_sheltering() -> bool:
	return rover_storm() != ""


func _send_rover_in() -> void:
	var r := Habitat.rover()
	if str(r["state"]) != "active" or rover_storm() in ["going", "in"]:
		return
	r["storm"] = "going"
	r["storm_follow"] = bool(r["follow"])
	r["follow"] = false
	r["goto"] = []
	Mission.say("VESTA", "R-2 heard the forecast too. It is driving itself into the garage.")
	Habitat.changed.emit()


func _send_rover_out() -> void:
	var r := Habitat.rover()
	if not rover_storm() in ["going", "in"]:
		return
	r["storm"] = "out"
	r["x"] = WorldLayout.GARAGE_FRONT.x
	r["z"] = WorldLayout.GARAGE_FRONT.y
	Habitat.changed.emit()


func _step_rover(minutes: float) -> void:
	var st := rover_storm()
	if st != "going" and st != "out":
		return
	var r := Habitat.rover()
	var to := WorldLayout.GARAGE_FRONT if st == "going" else Habitat.ROVER_PARK
	var p := Habitat.rover_pos()
	var left := ROVER_SPEED * minutes
	var guard := 0
	while left > 0.0 and guard < 20:
		guard += 1
		var via := Works.next_waypoint(p, to, "rover")
		var d := via - p
		if d.length() <= left:
			left -= d.length()
			p = via
			if via == to:
				break
		else:
			p += d.normalized() * left
			r["yaw"] = atan2(-d.x, -d.y)
			left = 0.0
	r["x"] = p.x
	r["z"] = p.y
	if p.distance_to(to) < 0.05:
		if st == "going":
			r["storm"] = "in"
			changed.emit()
		else:
			r["storm"] = ""
			# Back to what it was doing: following E-1 again, or parked in its bay.
			if bool(r.get("storm_follow", false)):
				r["follow"] = true
				r["goto"] = []
			else:
				r["goto"] = [Habitat.ROVER_PARK.x, Habitat.ROVER_PARK.y, PI]
			r.erase("storm_follow")
		Habitat.changed.emit()


func _rand() -> float:
	var d := s()
	var r := RandomNumberGenerator.new()
	r.seed = 52361 + int(d["rng"]) * 7919
	d["rng"] = int(d["rng"]) + 1
	return r.randf()


func _aftermath() -> void:
	var d := s()
	d["phase"] = "clear"
	d["count"] = int(d["count"]) + 1
	d["next"] = float(d["end"]) + lerpf(GAP_MIN, GAP_MAX, _rand())
	var lines := []
	# The heavy unit: safe in the garage, or caught out in the open.
	var r := Works.robot()
	if bool(r["awake"]):
		if sheltered():
			lines.append("Heavy unit: safe in the garage.")
		else:
			r["energy"] = maxf(float(r["energy"]) - ROBOT_LOSS, 0.0)
			r["dusty"] = true
			lines.append("Heavy unit: caught outside. Lost %d%% charge; its air filters are packed with dust and it will not work until they are cleaned." % int(ROBOT_LOSS))
		r["shelter"] = false
	if rover_storm() in ["going", "in"]:
		lines.append("R-2: safe in the garage; it drives back to its bay.")
		_send_rover_out()
	# Beds: covered ones are fine; open ones are sandblasted.
	var lost := 0.0
	var hurt := []
	for p in beds():
		if p in (d["covered"] as Array):
			continue
		for k in Habitat.plants_in(p):
			var pl: Dictionary = Habitat.plants_in(p)[k]
			var c0 := float(pl["cov"])
			pl["cov"] = c0 * (1.0 - COVER_LOSS)
			lost += c0 * COVER_LOSS
		hurt.append(Habitat.patch_name(p))
	var covered_n := (d["covered"] as Array).size()
	if not hurt.is_empty():
		lines.append("Beds left open: %s — sandblasted, about a third of their cover lost." % ", ".join(hurt))
	if covered_n > 0:
		lines.append("Covered beds: %d, unharmed. Take the covers off so they get light again." % covered_n)
	Habitat.h()["losses"] = float(Habitat.h()["losses"]) + lost
	# The pump: closed and safe, or left running and silted up.
	var wt: Dictionary = Works.w()["water"]
	if Works.pipeline_complete():
		if bool(wt.get("hold", false)):
			lines.append("Pump: closed through the storm, no harm. Reopen it at its switch.")
		else:
			wt["silt"] = 1.0
			wt["clogged_once"] = true
			wt["on"] = false
			wt["fault"] = "clog"
			lines.append("Pump: left open. The intake sucked in sand: strainer blocked, pump stopped. Clear it at the intake.")
	# Sand on the pipeline and flags knocked down, always.
	var segs := int(Works.w()["route"]["segments"])
	var sand: Array = d["sand"]
	if Works.pipeline_complete() and segs > 0:
		for _i in SAND_SEGMENTS:
			var k := int(_rand() * segs) % segs
			if not k in sand:
				sand.append(k)
		lines.append("Pipeline: sand drifted over %d segment%s; flow is choked until it is dug off." % [sand.size(), "" if sand.size() == 1 else "s"])
	var broken: Array = d["broken"]
	var order: Array = Habitat.visible_patches()
	for _i in BROKEN_FLAGS:
		var p := str(order[int(_rand() * order.size()) % order.size()])
		if not p in broken:
			broken.append(p)
	lines.append("Survey flags down: %s. They read nothing until they are set up again." % ", ".join(broken.map(func(p: Variant) -> String: return Habitat.patch_name(str(p)))))
	Chapter4.on_storm_over(lines)
	d["report"] = "\n".join(lines)
	GameState.add_journal("storm_%d" % int(d["count"]), "reading", "Storm report %d" % int(d["count"]), str(d["report"]))
	Mission.say("VESTA", "The storm has passed. Damage report in the journal.")
	if int(d["count"]) == 1:
		Mission.say("E-1", "Everything is orange. Including me. Time to dig.", "explorer")
	Mission.toast.emit("Storm over. Repairs: see the objective and the journal [J].", "info")
	Habitat.changed.emit()
	Works.changed.emit()
	Mission.autosave_requested.emit("storm_over")
	changed.emit()


# ------------------------------------------------------------------- prep

## Shore patches that have plants in them (the beds to cover).
func beds() -> Array:
	var out := []
	for p in Habitat.PATCH_ORDER:
		if not Habitat.plants_in(p).is_empty() and not Chapter4.has_windbreak(p):
			out.append(p)
	return out


func is_covered(p: String) -> bool:
	return p in (s()["covered"] as Array)


func uncovered_beds() -> Array:
	return beds().filter(func(p: Variant) -> bool: return not is_covered(str(p)))


func cover(p: String) -> void:
	if not is_covered(p):
		(s()["covered"] as Array).append(p)
		Habitat.changed.emit()
		changed.emit()


func uncover(p: String) -> void:
	(s()["covered"] as Array).erase(p)
	Habitat.changed.emit()
	changed.emit()


func covers_out() -> Array:
	return (s()["covered"] as Array).duplicate()


func sheltered() -> bool:
	var r := Works.robot()
	return bool(r.get("shelter", false)) and Works.robot_pos().distance_to(WorldLayout.HEAVY_HOME) < 0.6


func shelter_ordered() -> bool:
	return bool(Works.robot().get("shelter", false))


func shelter_robot() -> void:
	Works.robot()["shelter"] = true
	Works.changed.emit()
	changed.emit()


func robot_dusty() -> bool:
	return bool(Works.robot().get("dusty", false))


func clean_robot() -> bool:
	if not robot_dusty():
		return false
	Works.robot()["dusty"] = false
	Works.changed.emit()
	changed.emit()
	return true


func pump_held() -> bool:
	return bool(Works.w()["water"].get("hold", false))


func hold_pump() -> void:
	var wt: Dictionary = Works.w()["water"]
	wt["hold"] = true
	wt["on"] = false
	Works.changed.emit()
	changed.emit()


func release_pump() -> void:
	Works.w()["water"]["hold"] = false
	Works.changed.emit()
	changed.emit()


## [done, total, lines] of the storm preparation checklist.
func prep() -> Array:
	var lines := []
	var done := 0
	var total := 0
	if bool(Works.robot()["awake"]):
		total += 1
		if shelter_ordered():
			done += 1
		else:
			lines.append("send the heavy unit into the garage ([E] at it)")
	var open := uncovered_beds()
	if not beds().is_empty():
		total += 1
		if open.is_empty():
			done += 1
		else:
			lines.append("cover %d bed%s ([E] at the survey flags)" % [open.size(), "" if open.size() == 1 else "s"])
	if Works.pipeline_complete():
		total += 1
		if pump_held():
			done += 1
		else:
			lines.append("close the lake pump (its switch at the intake)")
	return [done, total, lines]


# ---------------------------------------------------------------- repairs

func sand() -> Array:
	return s()["sand"]


func clear_sand(seg: int) -> bool:
	if not seg in sand():
		return false
	sand().erase(seg)
	Works.changed.emit()
	changed.emit()
	return true


## Share of the pipe's capacity left with the current sand drifts.
func pipe_factor() -> float:
	return clampf(1.0 - SAND_CHOKE * sand().size(), 0.3, 1.0)


func broken() -> Array:
	return s()["broken"]


func flag_broken(p: String) -> bool:
	return p in broken()


func fix_flag(p: String) -> bool:
	if not flag_broken(p):
		return false
	broken().erase(p)
	Habitat.changed.emit()
	changed.emit()
	return true


## Outstanding storm repairs, as readable lines (empty when all is well).
func repairs() -> Array:
	var out := []
	if robot_dusty():
		out.append("clean the heavy unit's filters ([E] at it)")
	if not sand().is_empty():
		out.append("dig sand off %d pipe segment%s" % [sand().size(), "" if sand().size() == 1 else "s"])
	if not broken().is_empty():
		out.append("set up %d survey flag%s" % [broken().size(), "" if broken().size() == 1 else "s"])
	if phase() == "clear" and not covers_out().is_empty():
		out.append("take the covers off %d bed%s" % [covers_out().size(), "" if covers_out().size() == 1 else "s"])
	if phase() == "clear" and pump_held():
		out.append("reopen the lake pump")
	if Works.pump_fault() == "clog" and storms_seen() > 0:
		out.append("clear the intake strainer")
	out.append_array(Chapter4.storm_repairs())
	return out


## Where the nearest open repair is (for the objective marker), or Vector2.INF.
func repair_target(from: Vector2) -> Vector2:
	var cands: Array[Vector2] = []
	if robot_dusty():
		cands.append(Works.robot_pos())
	var pts := Works.route_points(Works.w()["route"]["draft"])
	for k in sand():
		var i := int(k)
		if i + 1 < pts.size():
			cands.append(pts[i].lerp(pts[i + 1], 0.5))
	for p in broken():
		cands.append(Habitat.patch_pos(str(p)))
	if phase() == "clear":
		for p in covers_out():
			cands.append(Habitat.patch_pos(str(p)))
	if (phase() == "clear" and pump_held()) or Works.pump_fault() == "clog":
		cands.append(WorldLayout.intake())
	if Chapter4.drift_sanded():
		cands.append(Chapter4.MOUTH)
	var best := Vector2.INF
	for q in cands:
		if best == Vector2.INF or from.distance_to(q) < from.distance_to(best):
			best = q
	return best


## The forecast line for the terminal and the rest dialog.
func forecast_text() -> String:
	match phase():
		"forecast":
			var mins := float(s()["start"]) - GameState.clock()
			return "DUST STORM at %s (in %d h %02d min), lasting about %d min. Shelter the heavy unit, cover the beds, close the pump." % [
				GameState.clock_text(float(s()["start"])), int(mins / 60.0), int(fmod(mins, 60.0)), int(LENGTH)]
		"storm":
			return "DUST STORM NOW — until %s. Stay inside." % GameState.clock_text(float(s()["end"]))
	var nx := float(s()["next"])
	if nx >= 0.0 and nx - GameState.clock() < 720.0:
		return "Dust rising over the western rim. Wind picking up — a storm is likely within the day."
	return "Dust settling. No storm expected today."
