extends Node
## Wild growth outside the survey flags (from Chapter 5 on).
##
## - Free planting: with a tray sapling in hand and no flag in front of E-1, [E] plants it
##   right where E-1 stands, if the ground there can carry it.
## - Spreading: spreading species seed small "plots" round their patch and round other
##   plots, leaning toward the next green ground, so separate patches grow together.
## - Mirrorleaf: a floating water plant that roots in the shallows of either lake.
##
## A plot: {"x", "z", "k", "cov", "state", "dry", "origin"}. Stored in GameState.data["wild"].

signal changed

const SPACING := 1.5        # no two plots closer than this
## Palms stand apart: their crowns are wide.
const PALM_SPACING := 3.2
const MAX_PLOTS := 260
const REACH := 13.0         # farther than this beyond a patch's edge: nothing to drink
const PLOT_R := 1.3         # ground a full plot covers (for the green measure)
const SHALLOW := Vector2(0.06, 1.3)  # water depth range for Mirrorleaf
const SEED_AT := 0.35       # cover a plot needs before it seeds
const RIM_AT := 0.45        # cover a patch needs before it seeds past its edge


func d() -> Dictionary:
	if not GameState.data.has("wild") or not (GameState.data["wild"] is Dictionary):
		GameState.data["wild"] = {}
	var w: Dictionary = GameState.data["wild"]
	if not w.has("plots"):
		w["plots"] = []
	return w


func plots() -> Array:
	return d()["plots"]


func unlocked() -> bool:
	return GameState.active and GameState.has_flag(Chapter5.BRIEF)


## Sand plants (the Stiltpalm) live on bare dry ground far from any water.
static func sand(k: String) -> bool:
	return bool(Habitat.SPECIES.get(k, {}).get("sand", false))


## env for species k: sand plants take what little moisture there is and any wind.
func env_for(q: Vector2, k: String, cache := {}) -> Dictionary:
	var ev := env(q, cache)
	if sand(k):
		ev = ev.duplicate()
		ev["m"] = maxf(float(ev["m"]), 0.12)
		ev["e"] = minf(float(ev["e"]), 0.85)
		ev["far"] = false
	return ev


static func aquatic(k: String) -> bool:
	return bool(Habitat.SPECIES.get(k, {}).get("aquatic", false))


func plot_pos(pl: Dictionary) -> Vector2:
	return Vector2(float(pl["x"]), float(pl["z"]))


# ------------------------------------------------------------- environment

## The patch whose ground reaches q (nearest by edge distance), and how far beyond its edge.
func _nearest(q: Vector2) -> Array:
	var best := ""
	var bd := INF
	for p in Habitat.PATCH_ORDER:
		if not Habitat.patch_open(p):
			continue
		var e := maxf(q.distance_to(Habitat.patch_pos(p)) - float(Habitat.PATCHES[p]["r"]), 0.0)
		if e < bd:
			bd = e
			best = p
	return [best, bd]


func _plots_near(q: Vector2, r: float) -> int:
	var n := 0
	for pl: Dictionary in plots():
		if plot_pos(pl).distance_to(q) < r:
			n += 1
	return n


## Moisture and wind at a free spot: the nearest patch's ground, drier and windier the
## farther out; green plots round it hold a little water for each other.
func env(q: Vector2, cache := {}) -> Dictionary:
	var ne := _nearest(q)
	var p := str(ne[0])
	var edge := float(ne[1])
	if p == "" or edge > REACH:
		return {"m": 0.0, "e": 1.0, "p": p, "edge": edge, "far": true}
	var pm: float
	var pe: float
	if cache.has(p):
		pm = float(cache[p][0])
		pe = float(cache[p][1])
	else:
		pm = Habitat.moisture(p)
		pe = Habitat.exposure(p)
		cache[p] = [pm, pe]
	var m := pm - 0.022 * edge + minf(0.04 * _plots_near(q, 3.2), 0.12)
	var e := pe + 0.01 * edge
	return {"m": clampf(m, 0.0, 1.0), "e": clampf(e, 0.0, 1.0), "p": p, "edge": edge, "far": false}


## Why species k cannot go in at q ("" = it can, perhaps poorly).
func problem(q: Vector2, k: String) -> String:
	var nm := Habitat.species_name(k)
	var depth := Works.water_depth(q)
	if aquatic(k):
		if depth < SHALLOW.x:
			return "%s is a water plant: wade into the shallows of a lake to plant it." % nm
		if depth > SHALLOW.y:
			return "Too deep here: %s roots in the shallows, under about a metre of water." % nm
	else:
		if depth > 0.05:
			return "That is lake water. Only Mirrorleaf grows in the lake."
		if k in Chapter5.TREES:
			return "Trees go in a planting pit at a grove flag."
	for p in Habitat.PATCH_ORDER:
		if not aquatic(k) and Habitat.patch_open(p) and q.distance_to(Habitat.patch_pos(p)) < float(Habitat.PATCHES[p]["r"]) * 0.85:
			return "This is %s ground: plant it at the flag." % Habitat.patch_name(p)
	if Works.in_ship(q, 1.0) or Chapter4.in_foundry(q):
		return "No ground to plant in here."
	for c: Dictionary in Works.blockers():
		if q.distance_to(c["pos"]) < float(c["r"]) + 0.3:
			return "Solid rock here."
	for pl: Dictionary in plots():
		if plot_pos(pl).distance_to(q) < SPACING:
			return "Something is already growing right here."
		if sand(k) and str(pl["k"]) == k and plot_pos(pl).distance_to(q) < PALM_SPACING:
			return "Too close to another %s: give it room for its roots." % nm
	if plots().size() >= MAX_PLOTS:
		return "The valley is full of wild growth already."
	if not aquatic(k):
		var ev := env_for(q, k)
		if bool(ev["far"]):
			return "Too far from any water: plant nearer a lake or a green patch."
		if k in Chapter5.UNDERSTOREY:
			var p := str(ev["p"])
			if Habitat.shade(p) < Chapter5.SHADE_AT or float(ev["edge"]) > 2.5:
				return "%s needs shade: plant it beside a grove with a grown tree." % nm
	return ""


func suitability(q: Vector2, k: String) -> String:
	var sp: Dictionary = Habitat.SPECIES[k]
	if aquatic(k):
		return "good"
	var ev := env_for(q, k)
	var m := float(ev["m"])
	var e := float(ev["e"])
	if m < float(sp["need"]):
		return "poor — too dry (moisture %.2f, needs %.2f)" % [m, float(sp["need"])]
	if e > float(sp["wind"]):
		return "poor — too exposed (wind %.2f, tolerates %.2f)" % [e, float(sp["wind"])]
	return "good" if minf(m - float(sp["need"]), float(sp["wind"]) - e) > 0.08 else "fair"


# --------------------------------------------------------------- planting

## What [E] says on open ground: {} when free planting does not apply here.
func prompt_at(q: Vector2) -> Dictionary:
	if not unlocked() or not Chapter3.carrying_tray():
		return {}
	var k := str(Chapter3.tray()["k"])
	var why := problem(q, k)
	if why == "":
		why = Chapter3.pot_problem(q, k)
	if why != "":
		return {"ok": false, "text": why}
	return {"ok": true, "text": "Plant %s here (%s)" % [Habitat.species_name(k), suitability(q, k)]}


func plant_here(q: Vector2) -> Dictionary:
	if not unlocked() or not Chapter3.carrying_tray():
		return {"ok": false, "reason": "Nothing to use here."}
	var k := str(Chapter3.tray()["k"])
	var why := problem(q, k)
	if why == "":
		why = Chapter3.pot_problem(q, k)
	if why != "":
		return {"ok": false, "reason": why}
	var word := suitability(q, k)
	if Chapter3.potted(k) and Chapter3.tree_pot() == "rover":
		Chapter3.fx.emit("unload", Chapter3.ground(q))
	Chapter3.pot_planted(k)
	_add(q, k, "nursery", 0.08)
	var t := Chapter3.tray()
	if not k in Chapter3.planted_out():
		Chapter3.planted_out().append(k)
	t["k"] = ""
	t["taken"] = false
	t["ready"] = -1.0
	Chapter3.hb()["batch"] = int(Chapter3.hb()["batch"]) + 1
	Chapter5.on_planted("", k)
	GameState.drain(0.6)
	Chapter3.fx.emit("plant", Chapter3.ground(q))
	if aquatic(k) and not GameState.has_flag("wild_first_water"):
		GameState.set_flag("wild_first_water")
		Mission.toast.emit("Mirrorleaf floats out over the shallows. It spreads along the shore on its own.", "info")
	elif not GameState.has_flag("wild_first_free"):
		GameState.set_flag("wild_first_free")
		Mission.toast.emit("Planted on open ground. Wild plots spread and join up with the green patches over time.", "info")
	Mission.autosave_requested.emit("plant_wild")
	var warn := "" if not word.begins_with("poor") else " Warning: %s." % word.substr(7)
	return {"ok": true, "anim": "tool", "info": "%s planted (suitability %s).%s" % [Habitat.species_name(k), word.split(" ")[0], warn]}


func _add(q: Vector2, k: String, origin: String, cov: float) -> void:
	plots().append({"x": snappedf(q.x, 0.01), "z": snappedf(q.y, 0.01), "k": k, "cov": cov,
		"state": "thriving", "dry": 0.0, "origin": origin})
	Works.invalidate_paths()
	changed.emit()


# ------------------------------------------------------------------ growth

## One 5-minute habitat tick (called from Habitat._tick).
func tick(dt: float) -> void:
	if not unlocked():
		return
	var cache := {}
	var win := Habitat.window()
	var closed := Habitat.is_night() or Weather.in_storm()
	var before := plots().size()
	for pl: Dictionary in plots():
		_grow(pl, dt, win, closed, cache)
	var keep := []
	for pl: Dictionary in plots():
		if float(pl["cov"]) > 0.004:
			keep.append(pl)
	d()["plots"] = keep
	if not closed:
		_seed_from_plots(cache)
		_seed_from_patches(cache)
	if plots().size() != before:
		changed.emit()


func _grow(pl: Dictionary, dt: float, win: float, closed: bool, cache: Dictionary) -> void:
	var k := str(pl["k"])
	var sp: Dictionary = Habitat.SPECIES[k]
	var q := plot_pos(pl)
	var deficit: bool
	if aquatic(k):
		deficit = Works.water_depth(q) < 0.03  # the lake fell away from it
	else:
		var ev := env_for(q, k, cache)
		deficit = float(ev["m"]) < float(sp["need"]) or float(ev["e"]) > float(sp["wind"])
	var c := float(pl["cov"])
	if deficit:
		pl["state"] = "stressed"
		pl["dry"] = float(pl["dry"]) + dt
		if float(pl["dry"]) > win:
			pl["state"] = "dry"
			pl["cov"] = maxf(c - c * minf(0.0015 * dt, 0.5), 0.0)
		return
	pl["dry"] = maxf(float(pl["dry"]) - dt * 2.0, 0.0)
	pl["state"] = "thriving"
	if closed:
		return
	var cap := float(sp["cap"])
	pl["cov"] = minf(c + float(sp["rate"]) * c * (1.0 - c / cap) * dt, cap)


## Green ground this spot would lean toward: the nearest green patch or plot beyond reach.
func _toward(q: Vector2, k: String) -> Vector2:
	var best := Vector2.ZERO
	var bd := INF
	for p in Habitat.PATCH_ORDER:
		if not Habitat.patch_open(p) or Habitat.total_cov(p) < 0.15:
			continue
		var c := Habitat.patch_pos(p)
		var dd := q.distance_to(c) - float(Habitat.PATCHES[p]["r"])
		if dd > 3.0 and dd < bd:
			bd = dd
			best = c
	for pl: Dictionary in plots():
		if str(pl["k"]) != k and aquatic(str(pl["k"])) != aquatic(k):
			continue
		var c2 := plot_pos(pl)
		var d2 := q.distance_to(c2)
		if d2 > 4.0 and d2 < bd:
			bd = d2
			best = c2
	if bd == INF or bd > 30.0:
		return Vector2.ZERO
	return (best - q).normalized()


func _try_seed(from: Vector2, dir: Vector2, dist: float, k: String, cache: Dictionary) -> void:
	if plots().size() >= MAX_PLOTS:
		return
	var a := (Habitat._rand() - 0.5) * 1.4
	var q := from + dir.rotated(a) * dist
	if problem(q, k) != "":
		return
	if not aquatic(k):
		var sp: Dictionary = Habitat.SPECIES[k]
		var ev := env_for(q, k, cache)
		if float(ev["m"]) < float(sp["need"]) or float(ev["e"]) > float(sp["wind"]):
			return
	_add(q, k, "spread", 0.04)


func _seed_from_plots(cache: Dictionary) -> void:
	for pl: Dictionary in plots().duplicate():
		var k := str(pl["k"])
		var sp: Dictionary = Habitat.SPECIES[k]
		var seeds := bool(sp.get("seeds", false))
		if not (bool(sp["spreads"]) or seeds) or float(pl["cov"]) < SEED_AT or str(pl["state"]) != "thriving":
			continue
		var chance := 0.0015 * float(pl["cov"]) * (2.5 if bool(sp.get("native", false)) or aquatic(k) else 1.0) * (0.5 if seeds else 1.0)
		if Habitat._rand() >= chance:
			continue
		var q := plot_pos(pl)
		var dir := _toward(q, k) if Habitat._rand() < 0.6 else Vector2.ZERO
		if dir == Vector2.ZERO:
			dir = Vector2.RIGHT.rotated(Habitat._rand() * TAU)
		var reach := (PALM_SPACING + 0.5 + Habitat._rand() * 2.5) if sand(k) else 1.8 + Habitat._rand() * 1.6
		_try_seed(q, dir, reach, k, cache)


## A well-grown patch pushes past its edge, most often toward a green neighbour: in time
## the gap between two patches fills in and they join.
func _seed_from_patches(cache: Dictionary) -> void:
	for p in Habitat.PATCH_ORDER:
		if not Habitat.patch_open(p):
			continue
		for k in Habitat.plants_in(p).keys():
			var sp: Dictionary = Habitat.SPECIES[k]
			var seeds := bool(sp.get("seeds", false))
			if not (bool(sp["spreads"]) or seeds) or bool(sp.get("shade", false)):
				continue
			var c := Habitat.cov(p, k)
			if c < RIM_AT or str(Habitat.plants_in(p)[k]["state"]) != "thriving":
				continue
			var chance := 0.003 * c * (2.5 if bool(sp.get("native", false)) else 1.0) * (0.4 if seeds else 1.0)
			if Habitat._rand() >= chance:
				continue
			var centre := Habitat.patch_pos(p)
			var dir := Vector2.ZERO
			var greens := []
			for q in Habitat.neighbors(p):
				if Habitat.patch_open(q) and Habitat.total_cov(q) > 0.15:
					greens.append(q)
			if not greens.is_empty() and Habitat._rand() < 0.75:
				var tq := str(greens[int(Habitat._rand() * greens.size()) % greens.size()])
				dir = (Habitat.patch_pos(tq) - centre).normalized()
			else:
				dir = Vector2.RIGHT.rotated(Habitat._rand() * TAU)
			# Start from the outermost plot already on that line, so the bridge keeps growing.
			var from := centre + dir * float(Habitat.PATCHES[p]["r"])
			for pl: Dictionary in plots():
				var pp := plot_pos(pl)
				var along := (pp - centre).dot(dir)
				if along > (from - centre).dot(dir) and absf((pp - centre).cross(dir)) < 2.0:
					from = pp
			_try_seed(from, dir, (PALM_SPACING + Habitat._rand() * 2.0) if sand(k) else 1.4 + Habitat._rand() * 1.2, k, cache)


# ---------------------------------------------------------------- measures

func green_area() -> float:
	var a := 0.0
	for pl: Dictionary in plots():
		a += float(pl["cov"]) * PI * PLOT_R * PLOT_R
	return a


func count(k := "") -> int:
	if k == "":
		return plots().size()
	var n := 0
	for pl: Dictionary in plots():
		if str(pl["k"]) == k:
			n += 1
	return n
