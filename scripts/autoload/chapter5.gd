extends Node
## Chapter 5 "Canopy": the Meridian sends trees. The heavy unit digs planting pits at three
## grove sites, E-1 raises Parasol and Spire saplings in the lab and plants them; a native
## grass found on the lake shore spreads on its own; a spillway channel lined with ferrolite
## plates fills a second, lower lake; once the trees give shade, understorey plants grow
## beneath them. Goal: a share of the whole valley's survey ground green.
## State lives in GameState.data["canopy"]; the plants themselves live in Habitat.

signal fx(kind: String, pos: Vector3)

const BRIEF := "ch5_brief"
const GLASS_FOUND := "ch5_glass_found"
const GLASS_STUDIED := "ch5_glass_studied"
const GLASS_PLANTED := "ch5_glass_planted"
const GLASS_WILD := "ch5_glass_wild"
const FIRST_PIT := "ch5_first_pit"
const FIRST_TREE := "ch5_first_tree"
const CHANNEL_TALK := "ch5_channel_brief"
const CHANNEL := "ch5_channel_built"
const LAKE2 := "ch5_second_lake"
const BRIDGE := "ch5_bridge_built"
const SWEPT := "ch5_swept"
const FIRST_PALM := "ch5_first_palm"
const SHADE := "ch5_first_shade"
const UNDER := "ch5_understorey"
const GOAL_MET := "ch5_goal_met"
const CH5 := "chapter5_complete"

const GROVES := ["grove_west", "grove_low", "grove_bend"]
const TREES := ["parasol", "spire"]
const UNDERSTOREY := ["shadefern", "hushcap"]

## Native grass on the south-west shore of the first lake.
const GLASS_SPOT := Vector2(11.5, 20.5)
## The spillway: a gate on the south shore of the first lake and a lined channel down to
## the lower hollow, where the second lake fills.
const GATE := Vector2(30.0, 37.0)
const CHANNEL_END := Vector2(30.5, 54.5)
const LOWER := Terrain.LOWER
const LAKE2_CAP := 300.0
const LAKE2_TARGET := 200.0
const FLOW := 3.0  # m³ per game minute through the open spillway
const PIT_COST := {"plate": 1}
const CHANNEL_COST := {"plate": 4}
## A ferrolite bridge over the spillway, wide enough for the heavy unit.
const BRIDGE_COST := {"plate": 3}
const BRIDGE_U := 0.62  # how far down the channel it crosses
const BRIDGE_HALF_W := 1.75  # half the deck's width (along the channel)
const BRIDGE_HALF_L := 4.3  # half its length, ramps included (across the channel)
const BRIDGE_DECK := 1.7  # half the level span over the channel
const SHADE_AT := 0.3  # tree cover at which a grove gives shade
const GOAL := 50.0  # % of the whole valley's survey ground

var BRIEF_LINES := [
	{"speaker": "VESTA", "kind": "computer", "text": "Meridian channel open. Botany and engineering desks on the line."},
	{"speaker": "SATO", "kind": "earth", "text": "E-1, the shore is green, the far beds hold, and you have walls of your own metal. Time for something taller. We're sending trees."},
	{"speaker": "SATO", "kind": "earth", "text": "Two lines. Parasol: low, with a wide flat crown that shades the ground under it. Spire: tall and narrow, a living windbreak. Both are in the seed bank now. Raise the saplings in the lab tray like the others."},
	{"speaker": "VOSS", "kind": "earth", "text": "Trees don't go in a scratch in the sand. Each one needs a planting pit with a ferrolite root guard. The heavy unit digs them, one plate each. I've marked three grove sites."},
	{"speaker": "ODUYA", "kind": "earth", "text": "And the target, from the colony board: half of the valley's survey ground green. Groves included. That's the number they want before anyone talks about landing."},
	{"speaker": "VESTA", "kind": "computer", "text": "Note: an unusual shimmer on the south-west shore of the lake, picked up on the morning pass. Not on any planting record."},
	{"speaker": "E-1", "kind": "explorer", "text": "Trees. Things taller than me, on purpose. And something on the shore nobody planted. I will look at that first."},
]

var CHANNEL_LINES := [
	{"speaker": "VESTA", "kind": "computer", "text": "Meridian channel open. Uploading the grove log: first tree in the ground."},
	{"speaker": "SATO", "kind": "earth", "text": "A tree on this planet. I've printed the photo. It's on the wall above my desk, slightly crooked, like the tree."},
	{"speaker": "VOSS", "kind": "earth", "text": "Now water. Your lake is at target and the pump keeps pushing. South of it there's a lower hollow: we'll give the extra somewhere to go."},
	{"speaker": "VOSS", "kind": "earth", "text": "Cut a spillway from the south shore down to the hollow, lined with ferrolite plates, four of them, with a gate. Whatever the first lake holds over its target runs down into a second one."},
	{"speaker": "ODUYA", "kind": "earth", "text": "Two lakes, two shores. The ground around the second one will be damp without a single drip line. The two lower grove sites need that."},
	{"speaker": "E-1", "kind": "explorer", "text": "A river. A very small, very straight river. I will name it after nobody, so nobody is upset."},
]

var FINAL_LINES := [
	{"speaker": "VESTA", "kind": "computer", "text": "Meridian channel open. Uploading the valley survey."},
	{"speaker": "SATO", "kind": "earth", "text": "Half the valley. Groves with shade, ferns under the trees, grass nobody planted running along both shores. It looks like somewhere."},
	{"speaker": "ODUYA", "kind": "earth", "text": "The colony board saw it this morning. Nobody said anything for a while. Then everybody did."},
	{"speaker": "VOSS", "kind": "earth", "text": "Next: something that moves. The lake water is full of something the lab should look at. But that's another day."},
	{"speaker": "E-1", "kind": "explorer", "text": "[soft chirps] I drove under a Parasol at noon. It was cool. Not cold. Cool. I stayed there a while."},
	{"speaker": "VESTA", "kind": "computer", "text": "Log updated. Valley greenery: target met. Chapter complete."},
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
	return GameState.active and f(Chapter4.CH4)


# ------------------------------------------------------------------- state

func c() -> Dictionary:
	if not GameState.data.has("canopy") or typeof(GameState.data["canopy"]) != TYPE_DICTIONARY:
		GameState.data["canopy"] = {}
	var d: Dictionary = GameState.data["canopy"]
	var defaults := {"pits": [], "lake2": 0.0, "flow": 0.0, "glass": ""}
	for k in defaults:
		if not d.has(k) or typeof(d[k]) != typeof(defaults[k]) and not (_num(d[k]) and _num(defaults[k])):
			d[k] = defaults[k]
	return d


static func _num(v: Variant) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT


func pits() -> Array:
	if not GameState.data.has("canopy"):
		return []
	return c()["pits"]


func has_pit(p: String) -> bool:
	return p in pits()


func lake2() -> float:
	if not GameState.data.has("canopy"):
		return 0.0
	return float(c()["lake2"])


func lake2_factor() -> float:
	return clampf(lake2() / LAKE2_TARGET, 0.0, 1.0)


func glass_carried() -> bool:
	return GameState.data.has("canopy") and str(c()["glass"]) == "carried"


## Height of the second lake's surface, or -INF while the hollow is dry.
func lake2_level() -> float:
	if lake2() <= 0.5:
		return -INF
	return Terrain.height(LOWER.x, LOWER.y) + 0.08 + Terrain.LOWER_DEPTH * 0.85 * clampf(lake2() / LAKE2_CAP, 0.0, 1.0)


func water_depth2(p: Vector2) -> float:
	var lv := lake2_level()
	if lv == -INF or Terrain.lower_dist(p) > 1.1:
		return 0.0
	return maxf(lv - Terrain.height(p.x, p.y), 0.0)


## Radius of the second lake's shoreline (the hollow's floor rises over LOWER_R).
func lake2_radius() -> float:
	var lv := lake2_level()
	if lv == -INF:
		return 0.0
	var r := 0.0
	while r < Terrain.LOWER_R and water_depth2(LOWER + Vector2(r, 0.0)) > 0.05:
		r += 0.25
	return r


func inv(k: String) -> int:
	return Works.inv(k)


func player_xz() -> Vector2:
	return Chapter3.player_xz()


## Tree cover in a grove (the largest tree there), 0 when none.
func tree_cov(p: String) -> float:
	var best := 0.0
	for k in TREES:
		best = maxf(best, Habitat.cov(p, k))
	return best


func trees_planted() -> int:
	var n := 0
	for p in Habitat.PATCH_ORDER:
		for k in TREES:
			if Habitat.plants_in(p).has(k):
				n += 1
	return n


func best_tree() -> float:
	var best := 0.0
	for p in Habitat.PATCH_ORDER:
		best = maxf(best, tree_cov(p))
	return best


func shaded_groves() -> Array:
	var out := []
	for p in Habitat.PATCH_ORDER:
		if Habitat.shade(p) >= SHADE_AT:
			out.append(p)
	return out


func valley_percent() -> float:
	return Habitat.valley_percent()


func pit_job(p: String) -> Dictionary:
	for j in Works.open_jobs():
		if str(j["kind"]) == "dig_pit" and str(j.get("patch", "")) == p:
			return j
	return {}


## Why species k cannot go in at patch p (trees need a pit, understorey needs shade), or "".
func plant_problem(p: String, k: String) -> String:
	if Wild.aquatic(k):
		return "%s is a water plant: plant it in the shallows of a lake, not at a flag." % Habitat.species_name(k)
	if k in TREES and not has_pit(p):
		if p in GROVES and f(BRIEF):
			return "Trees need a planting pit: [E] here orders one."
		return "Trees go in a planting pit at a grove flag (West Grove, Low Grove, Bend Grove)."
	if k in UNDERSTOREY and Habitat.shade(p) < SHADE_AT:
		return "%s needs shade: plant it under a grown tree in a grove." % Habitat.species_name(k)
	return ""


# -------------------------------------------------------------------- step

## The spillway line from the gate at the lake down to the lower hollow (a gentle S).
static func channel_points() -> Array[Vector2]:
	var pts: Array[Vector2] = []
	for i in 9:
		var t := float(i) / 8.0
		pts.append(GATE.lerp(CHANNEL_END, t) + Vector2(sin(t * PI * 2.0) * 0.6, 0.0))
	return pts


## The whole water course as built: from under the first lake's surface, through the gate,
## down the cut line, and on down the hollow's bank to near its floor (the lower part goes
## under the second lake as it fills).
static func flume_points() -> Array[Vector2]:
	var pts: Array[Vector2] = []
	# Intake under the first lake's surface, down the runnel to the gate.
	var a: Vector2 = Terrain.GULLY[0]
	pts.append(a); pts.append(a.lerp(GATE, 0.5))
	pts.append_array(channel_points())
	var down := (LOWER - CHANNEL_END).normalized()
	var reach := CHANNEL_END.distance_to(LOWER) - 2.5
	for i in range(1, 5):
		pts.append(CHANNEL_END + down * reach * float(i) / 4.0)
	return pts


## Closest point on the flume to q: [point, distance, direction of flow there, index].
static func flume_nearest(q: Vector2) -> Array:
	var pts := flume_points()
	var best := [pts[0], INF, Vector2.DOWN, 0]
	for i in range(1, pts.size()):
		var a := pts[i - 1]
		var b := pts[i]
		var ab := b - a
		var t := clampf((q - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var c := a + ab * t
		var dd := q.distance_to(c)
		if dd < float(best[1]):
			best = [c, dd, ab.normalized(), i]
	return best


## The bridge's centre and the channel's downstream direction there.
static func bridge_at() -> Array:
	return along(channel_points(), BRIDGE_U)


## Height of the bridge deck's walking surface at its centre.
static func bridge_deck_y() -> float:
	var at := bridge_at()
	var c: Vector2 = at[0]
	var dir: Vector2 = at[1]
	var across := Vector2(-dir.y, dir.x)
	var top := -INF
	for k in range(-4, 5):
		var q := c + across * float(k) * 0.5
		top = maxf(top, Terrain.height(q.x, q.y))
	return top + 0.62


## [along the channel, across it] of p in the bridge's frame.
static func bridge_local(p: Vector2) -> Vector2:
	var at := bridge_at()
	var dir: Vector2 = at[1]
	var d: Vector2 = p - (at[0] as Vector2)
	return Vector2(d.dot(dir), d.dot(Vector2(-dir.y, dir.x)))


## How far above the ground a machine stands at p when it is on the bridge (0 elsewhere).
func deck_lift(p: Vector2) -> float:
	if not f(BRIDGE):
		return 0.0
	var l := bridge_local(p)
	if absf(l.x) > BRIDGE_HALF_W + 0.4 or absf(l.y) > BRIDGE_HALF_L:
		return 0.0
	var g := Terrain.height(p.x, p.y)
	var deck := bridge_deck_y()
	var y := deck
	if absf(l.y) > BRIDGE_DECK:
		var at := bridge_at()
		var dir: Vector2 = at[1]
		var end: Vector2 = (at[0] as Vector2) + Vector2(-dir.y, dir.x) * signf(l.y) * BRIDGE_HALF_L
		y = lerpf(deck, Terrain.height(end.x, end.y), (absf(l.y) - BRIDGE_DECK) / (BRIDGE_HALF_L - BRIDGE_DECK))
	return maxf(y - g, 0.0)


func on_bridge(p: Vector2) -> bool:
	if not f(BRIDGE):
		return false
	var l := bridge_local(p)
	return absf(l.x) < BRIDGE_HALF_W + 0.3 and absf(l.y) < BRIDGE_HALF_L


## The spillway's pull on whatever drives into it at p: [push (m/s), true if in the water].
## Downstream and toward the nearer bank, so E-1 is washed out a little lower down.
func current_at(p: Vector2) -> Array:
	if not active() or not f(CHANNEL) or on_bridge(p):
		return [Vector2.ZERO, false]
	var nr := flume_nearest(p)
	if float(nr[1]) > 0.95 or int(nr[3]) <= 2:
		return [Vector2.ZERO, false]
	if lake2_level() != -INF and Terrain.height(p.x, p.y) < lake2_level():
		return [Vector2.ZERO, false]
	var down: Vector2 = nr[2]
	var out: Vector2 = p - (nr[0] as Vector2)
	if out.length() < 0.05:
		out = Vector2(-down.y, down.x)
	var push := down * 1.5 + out.normalized() * 1.6
	return [push, true]


## Point and heading at fraction u (0..1) of the way along a polyline.
static func along(pts: Array[Vector2], u: float) -> Array:
	var total := 0.0
	for i in range(1, pts.size()):
		total += pts[i - 1].distance_to(pts[i])
	var dd := clampf(u, 0.0, 1.0) * total
	for i in range(1, pts.size()):
		var a := pts[i - 1]
		var b := pts[i]
		var l := a.distance_to(b)
		if dd <= l or i == pts.size() - 1:
			return [a.lerp(b, clampf(dd / maxf(l, 0.001), 0.0, 1.0)), (b - a).normalized()]
		dd -= l
	return [pts[0], Vector2.DOWN]


## While cutting, the heavy unit works its way down the line, blade first; while lining it
## drives back up laying plates, and ends at the gate to set it.
func _drive_channel_job() -> void:
	var j := Works.robot_job()
	if j.is_empty() or str(j["kind"]) != "cut_channel" or str(j["state"]) != "working":
		return
	var ph := Works.phases(j)
	var pi := int(j["phase"])
	if pi >= ph.size():
		return
	var u := clampf(float(j["t"]) / maxf(float(ph[pi][1]), 0.01), 0.0, 1.0)
	var pts := channel_points()
	var r: Dictionary = Works.w()["robot"]
	var at: Array
	var dir: Vector2
	match pi:
		0:
			at = along(pts, u)
			dir = at[1]
			var q: Vector2 = at[0] - dir * 3.0
			r["x"] = q.x
			r["z"] = q.y
			r["yaw"] = atan2(dir.x, dir.y)  # blade (the unit's back) leads down the line
		1:
			at = along(pts, 1.0 - u)
			dir = at[1]
			var q2: Vector2 = at[0] - dir * 3.0
			r["x"] = q2.x
			r["z"] = q2.y
			r["yaw"] = atan2(dir.x, dir.y)
		_:
			var q3: Vector2 = pts[0] - (pts[1] - pts[0]).normalized() * 3.0
			r["x"] = q3.x
			r["z"] = q3.y
			r["yaw"] = atan2((pts[1] - pts[0]).x, (pts[1] - pts[0]).y)


func step(minutes: float) -> void:
	if active():
		_drive_channel_job()
	if not active() or not f(CHANNEL):
		return
	var d := c()
	var wt: Dictionary = Works.w()["water"]
	var l1 := float(wt["lake"])
	var flow := 0.0
	if l1 > Works.LAKE_TARGET and lake2() < LAKE2_CAP:
		flow = minf(FLOW, (l1 - Works.LAKE_TARGET) / maxf(minutes, 0.01))
		flow = minf(flow, (LAKE2_CAP - lake2()) / maxf(minutes, 0.01))
	d["flow"] = flow
	wt["lake"] = l1 - flow * minutes
	var l2 := lake2() + flow * minutes
	l2 = maxf(l2 - Works.evaporation() * 0.5 * minutes, 0.0)
	d["lake2"] = l2
	if l2 >= LAKE2_TARGET * 0.5 and _raise(LAKE2):
		say("VESTA", "Second lake: %d m³ and rising. The ground around the lower hollow is damp now." % int(l2))
		say("E-1", "Two lakes. From the ridge they look like a pair of eyes looking up.", "explorer")
		GameState.add_journal("note_second_lake", "note", "The second lake",
			"The gate is open and the extra water runs down the channel, over the plates, into the lower hollow. Now there are two lakes. The lower one is smaller and rounder. The grass from the first shore has already noticed it.")
		Mission.autosave_requested.emit("second_lake")


## The second lake still wants water: the pump's automatic mode keeps running for it.
func wants_water() -> bool:
	return active() and f(CHANNEL) and lake2() < LAKE2_TARGET


func busy() -> bool:
	if not active():
		return false
	return f(CHANNEL) and float(c()["flow"]) > 0.0 and lake2() < LAKE2_TARGET


## Called by Habitat after each growth step: flags that follow from the plants.
func after_growth() -> void:
	if not active() or not f(BRIEF):
		return
	if not f(SHADE):
		var sh := shaded_groves()
		if not sh.is_empty() and _raise(SHADE):
			var unl := Chapter3.unlocked()
			for k in UNDERSTOREY:
				if not k in unl:
					unl.append(k)
			say("SATO", "Your %s at %s is casting real shade now. Two understorey lines are in the bank: Shadefern and Hushcap. They grow only under trees." % [
				Habitat.species_name(_tree_at(str(sh[0]))), Habitat.patch_name(str(sh[0]))], "earth")
			GameState.add_journal("note_first_shade", "note", "Shade",
				"At noon the ground under the tree is darker and cooler than the ground beside it. Mei sent two plants that only grow in that darkness. A forest is layers, she says. We have the first one.")
			Mission.autosave_requested.emit("shade")
	if f(GLASS_PLANTED) and not f(GLASS_WILD):
		for p in Habitat.PATCH_ORDER:
			var pl := Habitat.plant(p, "glassgrass")
			if not pl.is_empty() and str(pl.get("origin", "")) == "spread":
				if _raise(GLASS_WILD):
					say("E-1", "The glassgrass is at %s now. I did not take it there. It went by itself." % Habitat.patch_name(p), "explorer")
				break
	if not f(UNDER):
		for p in Habitat.PATCH_ORDER:
			for k in UNDERSTOREY:
				if Habitat.plants_in(p).has(k) and _raise(UNDER):
					say("SATO", "Layers. Canopy, understorey, ground. That's how a forest starts.", "earth")
	if not f(GOAL_MET) and f(SHADE) and f(LAKE2) and valley_percent() >= GOAL and _raise(GOAL_MET):
		say("VESTA", "Valley greenery %.0f%%: the colony board's target is met. Report at the main terminal." % valley_percent())
		Mission.autosave_requested.emit("ch5_goal")


func _tree_at(p: String) -> String:
	var best := ""
	var bc := -1.0
	for k in TREES:
		if Habitat.cov(p, k) > bc and Habitat.plants_in(p).has(k):
			bc = Habitat.cov(p, k)
			best = k
	return best


# ----------------------------------------------------------------- actions

func handles(id: String) -> bool:
	if not active():
		return false
	if id == "terminal":
		return _pending_dialogue() != ""
	if not f(BRIEF):
		return false
	match id:
		"lab":
			return f(GLASS_FOUND) and not f(GLASS_STUDIED)
		"glass_spot":
			return true
		"spillway":
			return f(CHANNEL_TALK)
		"bridge_site":
			return f(CHANNEL)
	if id.begins_with("patch_"):
		var p := id.substr(6)
		if not Habitat.PATCHES.has(p) or Weather.flag_broken(p):
			return false
		if Weather.pending() or Weather.in_storm() or Weather.is_covered(p):
			return false
		if glass_carried():
			return true
		# A grove without a pit: [E] orders one (also while carrying a tree sapling for it).
		return p in GROVES and not has_pit(p) and (not Chapter3.carrying_tray() or str(Chapter3.tray()["k"]) in TREES)
	return false


func prompt(id: String) -> String:
	if id.begins_with("patch_"):
		var p := id.substr(6)
		if glass_carried():
			return "Plant the glassgrass cuttings at %s" % Habitat.patch_name(p)
		var j := pit_job(p)
		if not j.is_empty():
			return "Planting pit: %s" % Works.job_status(j)
		return "Order a planting pit at %s (plate ×%d)" % [Habitat.patch_name(p), int(PIT_COST["plate"])]
	match id:
		"terminal":
			return "Open the Meridian channel"
		"lab":
			return "Study the glassgrass blades"
		"glass_spot":
			return "Look at the shimmering grass" if not f(GLASS_FOUND) else "Glassgrass (native)"
		"spillway":
			if f(CHANNEL):
				return "Spillway gate (open, %.1f m³/min)" % float(c()["flow"])
			if Works.has_open("cut_channel"):
				return "Spillway: %s" % Works.job_status(Works.find_job("cut_channel"))
			return "Order the spillway channel (plate ×%d)" % int(CHANNEL_COST["plate"])
		"bridge_site":
			if f(BRIDGE):
				return "Spillway bridge"
			if Works.has_open("build_bridge"):
				return "Bridge: %s" % Works.job_status(Works.find_job("build_bridge"))
			return "Order a bridge over the spillway (plate ×%d)" % int(BRIDGE_COST["plate"])
	return "Interact"


func availability(id: String) -> String:
	if id.begins_with("patch_"):
		var p := id.substr(6)
		if glass_carried():
			var bad := Habitat.unsuitable(p, "glassgrass")
			if bad != "":
				return "Not here: %s. Glassgrass wants damp ground near water." % bad
			return ""
		if Habitat.is_night():
			return "Wait for daylight: the heavy unit digs by day."
	return ""


func act(id: String, _args: Dictionary = {}) -> Dictionary:
	var why := availability(id)
	if why != "":
		return {"ok": false, "reason": why}
	if id.begins_with("patch_"):
		var p := id.substr(6)
		if glass_carried():
			return _plant_glass(p)
		return _order_pit(p)
	match id:
		"terminal":
			var d := _pending_dialogue()
			Mission.dialogue_requested.emit(d, _lines(d))
			return {"ok": true, "ui": "dialogue"}
		"lab":
			return _study_glass()
		"glass_spot":
			return _glass_spot()
		"spillway":
			return _spillway()
		"bridge_site":
			return _bridge()
	return {"ok": false, "reason": "Nothing to do here."}


func _glass_spot() -> Dictionary:
	if f(GLASS_FOUND):
		return {"ok": true, "info": "Glassgrass: thin clear blades that ring faintly when the wind moves them. It was here before us."}
	_raise(GLASS_FOUND)
	GameState.drain(0.3)
	fx.emit("sample", ground(GLASS_SPOT))
	say("E-1", "Grass. Clear like glass, thin like hair. Nobody planted this. I cut three blades for the lab.", "explorer")
	Mission.autosave_requested.emit("glass_found")
	return {"ok": true, "anim": "curious", "info": "A tuft of clear, glassy blades at the waterline. Not on any planting record. Three blades cut for the lab."}


func _study_glass() -> Dictionary:
	_raise(GLASS_STUDIED)
	c()["glass"] = "carried"
	var unl := Chapter3.unlocked()
	if not "glassgrass" in unl:
		unl.append("glassgrass")
	var body := "SAMPLE: three blades from the south-west shore of the first lake.\n\n• Not in the foundation lines. Not in any Meridian seed record.\n• Cells built on silica, like glass. Sugar inside them all the same.\n• Spores in the blade sheath: dormant for a very long time, woken by lake water.\n\nVERDICT: native. The first life found on this planet. It roots in damp ground and runs on its own from patch to patch.\n\nThe blades put out roots in the sample jar overnight: cuttings ready to plant."
	GameState.add_journal("reading_glassgrass", "reading", "Glassgrass: native", body)
	say("SATO", "Native. It was waiting under the sand for water. E-1, you found the first living thing that's from there.", "earth")
	say("SATO", "Plant the cuttings somewhere damp. After that it should look after itself.", "earth")
	Habitat.changed.emit()
	Mission.autosave_requested.emit("glass_studied")
	return {"ok": true, "anim": "tool", "message": ["GLASSGRASS — NATIVE", body]}


func _plant_glass(p: String) -> Dictionary:
	Habitat.add_plant(p, "glassgrass", "nursery", 0.08)
	c()["glass"] = "planted"
	_raise(GLASS_PLANTED)
	GameState.drain(0.5)
	fx.emit("plant", ground(Habitat.patch_pos(p)))
	Habitat.changed.emit()
	Mission.autosave_requested.emit("glass_planted")
	return {"ok": true, "anim": "tool", "info": "Glassgrass planted at %s. It spreads on its own to damp ground nearby." % Habitat.patch_name(p)}


func _order_pit(p: String) -> Dictionary:
	if not pit_job(p).is_empty():
		var j := pit_job(p)
		return {"ok": true, "info": "Planting pit at %s: %s." % [Habitat.patch_name(p), Works.job_status(j)]}
	var miss := Works.missing_text(PIT_COST)
	if miss != "":
		return {"ok": false, "reason": "Short of %s. Cast plates at the foundry (plates mould)." % miss}
	# The unit parks beside the pit with its blade (at its back) facing the hole.
	var off := Vector2(-2.45, -1.5)
	Works.queue("dig_pit", Habitat.patch_pos(p) + off, PIT_COST, {"patch": p, "face": atan2(-off.x, -off.y)})
	fx.emit("stake", ground(Habitat.patch_pos(p)))
	Mission.autosave_requested.emit("order_pit")
	return {"ok": true, "anim": "tool", "info": "Planting pit ordered at %s. The heavy unit digs it and sets a ferrolite root guard." % Habitat.patch_name(p)}


func _spillway() -> Dictionary:
	if f(CHANNEL):
		return {"ok": true, "info": "Spillway gate open. The first lake gives the second what it holds over %d m³. Second lake: %d m³." % [int(Works.LAKE_TARGET), int(lake2())]}
	if Works.has_open("cut_channel"):
		return {"ok": true, "info": "Spillway: %s." % Works.job_status(Works.find_job("cut_channel"))}
	var miss := Works.missing_text(CHANNEL_COST)
	if miss != "":
		return {"ok": false, "reason": "Short of %s. Cast plates at the foundry (plates mould)." % miss}
	Works.queue("cut_channel", GATE + Vector2(-2.4, 1.0), CHANNEL_COST)
	Mission.autosave_requested.emit("order_channel")
	return {"ok": true, "anim": "tool", "info": "Spillway ordered. The heavy unit cuts the channel to the lower hollow and lines it with plate ×%d." % int(CHANNEL_COST["plate"])}


func _bridge() -> Dictionary:
	if f(BRIDGE):
		return {"ok": true, "info": "Ferrolite bridge over the spillway: E-1 and the heavy unit both cross here."}
	if Works.has_open("build_bridge"):
		return {"ok": true, "info": "Bridge: %s." % Works.job_status(Works.find_job("build_bridge"))}
	var miss := Works.missing_text(BRIDGE_COST)
	if miss != "":
		return {"ok": false, "reason": "Short of %s. Cast plates at the foundry (plates mould)." % miss}
	var at := bridge_at()
	var across := Vector2(-(at[1] as Vector2).y, (at[1] as Vector2).x)
	var stand: Vector2 = (at[0] as Vector2) + across * 5.6
	Works.queue("build_bridge", stand, BRIDGE_COST, {"face": atan2(across.x, across.y)})
	Mission.autosave_requested.emit("order_bridge")
	return {"ok": true, "anim": "tool", "info": "Bridge ordered. The heavy unit sets two abutments and lays a ferrolite deck over the channel (plate ×%d)." % int(BRIDGE_COST["plate"])}


func on_job_started(_j: Dictionary) -> void:
	pass


func on_job_done(j: Dictionary) -> void:
	match str(j["kind"]):
		"dig_pit":
			var p := str(j.get("patch", ""))
			if p != "" and not p in pits():
				pits().append(p)
			if _raise(FIRST_PIT):
				say("VESTA", "Planting pit ready at %s: root guard set, backfilled with lake silt. A tree sapling can go in." % Habitat.patch_name(p))
			else:
				say("VESTA", "Planting pit ready at %s." % Habitat.patch_name(p))
			Habitat.changed.emit()
			Mission.autosave_requested.emit("pit")
		"cut_channel":
			if _raise(CHANNEL):
				say("VESTA", "Spillway open. What the first lake holds over its target runs down to the lower hollow.")
				say("E-1", "Listen. The water is talking to the plates on the way down.", "explorer")
			Works.invalidate_paths()
			Mission.autosave_requested.emit("channel")
		"build_bridge":
			if _raise(BRIDGE):
				say("VESTA", "Bridge over the spillway done: ferrolite deck, rated for the heavy unit.")
				say("E-1", "Dry treads all the way across. I could get used to this.", "explorer")
			Works.invalidate_paths()
			Mission.autosave_requested.emit("bridge")


## Called by Chapter3 when tray seedlings go into the ground.
func on_planted(p: String, k: String) -> void:
	if k in UNDERSTOREY and _raise(UNDER):
		say("SATO", "Layers. Canopy, understorey, ground. That's how a forest starts.", "earth")
	if k == "stiltpalm" and _raise(FIRST_PALM):
		say("E-1", "A palm, straight into the sand. No pit, no drip line. It drinks the night air, Sato says, and it does not stop growing.", "explorer")
		GameState.add_journal("note_first_palm", "note", "The Stiltpalm",
			"Planted a Stiltpalm in bare sand. It stands on its own little stilts, like it does not quite trust the ground. The Meridian says the line was bred for dune worlds: it climbs for weeks and ends up taller than anything we own. Its seed lanterns glow at night.")
	if k in TREES and _raise(FIRST_TREE):
		say("E-1", "A tree. Smaller than me today. Not for long, Mei says.", "explorer")
		GameState.add_journal("note_first_tree", "note", "The first tree",
			"A %s sapling in the pit at %s. It is as tall as my sensor mast. The pit is lined with our own metal, so the roots do not wander off. I checked on it twice before I drove away." % [Habitat.species_name(k), Habitat.patch_name(p)])


# ---------------------------------------------------------------- dialogue

func _pending_dialogue() -> String:
	if not active():
		return ""
	if not f(BRIEF):
		return "ch5_brief"
	if f(FIRST_TREE) and not f(CHANNEL_TALK):
		return "ch5_channel"
	if f(GOAL_MET) and not f(CH5):
		return "ch5_final"
	return ""


func _lines(id: String) -> Array:
	match id:
		"ch5_brief":
			return BRIEF_LINES
		"ch5_channel":
			return CHANNEL_LINES
		"ch5_final":
			return FINAL_LINES
	return []


func handles_dialogue(id: String) -> bool:
	return id in ["ch5_brief", "ch5_channel", "ch5_final"]


func complete_dialogue(id: String) -> void:
	var transcript := ""
	for l in _lines(id):
		transcript += "%s: %s\n" % [Mission.NAMES.get(l["speaker"], l["speaker"]), l["text"]]
	match id:
		"ch5_brief":
			if not _raise(BRIEF):
				return
			GameState.data["chapter"] = 5
			c()
			var unl := Chapter3.unlocked()
			for k in TREES:
				if not k in unl:
					unl.append(k)
			GameState.add_journal("radio_ch5_brief", "radio", "Meridian: trees", transcript.strip_edges())
			Mission.toast.emit("Tree saplings and the water plant Mirrorleaf in the seed bank. Three grove sites marked on the map [M]. Saplings can now go on open ground too: [E] where you stand.", "info")
		"ch5_channel":
			if not _raise(CHANNEL_TALK):
				return
			GameState.add_journal("radio_ch5_channel", "radio", "Meridian: a second lake", transcript.strip_edges())
			Mission.toast.emit("Spillway site on the lake's south shore. The heavy unit cuts it (plate ×%d)." % int(CHANNEL_COST["plate"]), "info")
		"ch5_final":
			if not _raise(CH5):
				return
			GameState.add_journal("radio_ch5_final", "radio", "Meridian: half the valley", transcript.strip_edges())
			GameState.add_journal("expedition_note_5", "note", "Expedition note 5 — Canopy",
				"Trees: Parasols for shade, Spires for the wind, each in a pit with a ferrolite root guard.\nUnder them: Shadefern and Hushcap, which only live in the dark the trees make.\nOn the shores: glassgrass. It was here first. It was only waiting for water.\nTwo lakes now, joined by a channel of our own plates.\nNext: Oduya says the lake water is full of something. Something small, and alive.")
			Mission.chapter_completed.emit(5)
	Habitat.changed.emit()
	Works.changed.emit()
	Mission.autosave_requested.emit(id)


# --------------------------------------------------------------- objective

## Things to do alongside the main objective (shown under it): the bridge as soon as the
## spillway runs, a palm in the dunes. Each {title, done}.
func side_objectives() -> Array:
	var out := []
	if not active() or not f(BRIEF):
		return out
	if f(CHANNEL) and not f(BRIDGE):
		var t := "Order a bridge at the spillway stakes (plate ×%d)" % int(BRIDGE_COST["plate"])
		if Works.has_open("build_bridge"):
			t = "Bridge: %s" % Works.job_status(Works.find_job("build_bridge"))
		elif inv("plate") < int(BRIDGE_COST["plate"]):
			t = "Cast plates for a spillway bridge (%d of %d)" % [inv("plate"), int(BRIDGE_COST["plate"])]
		out.append({"title": t, "done": false})
	if "stiltpalm" in Chapter3.tray_choices() and not f(FIRST_PALM):
		var pt := "Optional: plant a Stiltpalm in the Far Dunes sand"
		if str(Chapter3.tray()["k"]) == "stiltpalm":
			if Chapter3.tray_growing():
				pt = "Optional: Stiltpalm sapling growing (%d%%)" % int(Chapter3.tray_progress() * 100.0)
			elif not Chapter3.pot_objective().is_empty():
				pt = "Optional: " + str(Chapter3.pot_objective()["title"]).replace("Pot the", "pot the").replace("Load the", "load the")
			elif Chapter3.tree_pot() == "rover":
				pt = "Optional: lead R-2 with the Stiltpalm to the sand and plant it"
		out.append({"title": pt, "done": false})
	return out


func objective() -> Dictionary:
	if not f(BRIEF):
		return {"title": "Report to the Meridian", "scene": "interior", "target": ShipLayout.TERMINAL, "marker": true,
			"hint": "The botany desk has news. Use the main terminal."}
	if not f(GLASS_FOUND):
		return {"title": "Look at the shimmer on the lake shore", "scene": "exterior", "target": ground(GLASS_SPOT), "marker": true,
			"hint": "South-west shore of the first lake, at the waterline. [E] there."}
	if not f(GLASS_STUDIED):
		return {"title": "Study the glassgrass in the lab", "scene": "interior", "target": ShipLayout.LAB, "marker": true,
			"hint": "[E] at the lab bench with the blades."}
	if glass_carried():
		return {"title": "Plant the glassgrass cuttings", "scene": "exterior", "target": ground(GLASS_SPOT), "marker": false,
			"hint": "[E] at any survey flag with damp ground. From there it spreads on its own."}
	if not f(FIRST_TREE):
		return _tree_objective("Plant the first tree")
	if not f(CHANNEL_TALK):
		return {"title": "Report the first tree to the Meridian", "scene": "interior", "target": ShipLayout.TERMINAL, "marker": true,
			"hint": "Use the main terminal."}
	if not f(CHANNEL):
		if Works.has_open("cut_channel"):
			return {"title": "Spillway: %s" % Works.job_status(Works.find_job("cut_channel")), "scene": "exterior", "target": ground(GATE), "marker": false,
				"hint": "The heavy unit is cutting the channel. Rest at the terminal or plant meanwhile."}
		if inv("plate") < int(CHANNEL_COST["plate"]):
			var o := Chapter4._cast_objective("plates", "Cast plates for the spillway (%d of %d)" % [inv("plate"), int(CHANNEL_COST["plate"])])
			if not o.is_empty():
				o["hint"] = "The spillway needs plate ×%d from the foundry. %s" % [int(CHANNEL_COST["plate"]), str(o.get("hint", ""))]
				return o
		return {"title": "Order the spillway channel", "scene": "exterior", "target": ground(GATE), "marker": true,
			"hint": "South shore of the first lake: [E] at the marked gate site (plate ×%d)." % int(CHANNEL_COST["plate"])}
	if not f(LAKE2):
		var wt: Dictionary = Works.w()["water"]
		var hint := "The pump fills the first lake; what is over its target runs down the channel. Rest at the terminal."
		if not bool(wt["on"]) and Works.lake() <= Works.LAKE_TARGET:
			hint = "The pump is idle and the first lake is at or under target: nothing spills. Switch the pump on at the lake."
		return {"title": "Second lake filling (%d of %d m³)" % [int(lake2()), int(LAKE2_TARGET * 0.5)], "scene": "exterior", "target": ground(LOWER), "marker": false,
			"hint": hint}
	if not f(SHADE):
		if trees_planted() < GROVES.size():
			return _tree_objective("Plant trees in every grove (%d of %d)" % [trees_planted(), GROVES.size()])
		return {"title": "Trees growing (%d%% of shade size)" % int(best_tree() / SHADE_AT * 100.0), "scene": "exterior",
			"target": ground(Habitat.patch_pos(_best_grove())), "marker": false,
			"hint": "Trees grow by day when they have water. Drip branches help. Rest at the terminal."}
	if not f(UNDER):
		var t := Chapter3.tray()
		if Chapter3.carrying_tray() and str(t["k"]) in UNDERSTOREY:
			return {"title": "Plant the %s under a tree" % Habitat.species_name(str(t["k"])), "scene": "exterior",
				"target": ground(Habitat.patch_pos(str(shaded_groves()[0]))), "marker": true,
				"hint": "[E] at a grove flag where a tree gives shade."}
		return {"title": "Raise an understorey plant", "scene": "interior", "target": ShipLayout.LAB, "marker": true,
			"hint": "[E] at the lab: choose Shadefern or Hushcap for the nursery tray."}
	if not f(GOAL_MET):
		return {"title": "Green the valley (%.0f%% of %.0f%%)" % [valley_percent(), GOAL], "scene": "exterior", "target": ground(LOWER), "marker": false,
			"hint": _goal_hint()}
	if not f(CH5):
		return {"title": "Report to the Meridian", "scene": "interior", "target": ShipLayout.TERMINAL, "marker": true,
			"hint": "Half the valley is green. Use the main terminal."}
	return {"title": "Chapter 5 complete", "scene": "", "hint": "The valley keeps growing. Chapter 6 is not built yet; explore freely."}


func _best_grove() -> String:
	var best := str(GROVES[0])
	for p in GROVES:
		if tree_cov(p) > tree_cov(best):
			best = p
	return best


func _goal_hint() -> String:
	var bare := []
	for p in Habitat.visible_patches():
		if Habitat.total_cov(p) < 0.3:
			bare.append(Habitat.patch_name(p))
	if bare.is_empty():
		return "Every bed is growing. More cover comes with time; rest at the terminal."
	return "Thin ground: %s. Plant there from the lab tray, or give them drip water." % ", ".join(bare.slice(0, 3))


## Pits, saplings and planting, whichever comes next.
func _tree_objective(title: String) -> Dictionary:
	var t := Chapter3.tray()
	var k := str(t["k"])
	var free := ""
	for p in GROVES:
		if has_pit(p) and tree_cov(p) <= 0.0 and not _has_tree(p):
			free = p
			break
	if Chapter3.carrying_tray() and k in TREES:
		if free != "":
			return {"title": title + ": plant the %s" % Habitat.species_name(k), "scene": "exterior", "target": ground(Habitat.patch_pos(free)), "marker": true,
				"hint": "Lead R-2 with the pot to the %s flag and press [E]: the pit is ready." % Habitat.patch_name(free)}
	if free == "":
		for p in GROVES:
			if not has_pit(p) and not _has_tree(p):
				var j := pit_job(p)
				if not j.is_empty():
					return {"title": "Planting pit: %s" % Works.job_status(j), "scene": "exterior", "target": ground(Habitat.patch_pos(p)), "marker": false,
						"hint": "The heavy unit is digging at %s. Raise a sapling in the lab meanwhile." % Habitat.patch_name(p)}
				if inv("plate") < int(PIT_COST["plate"]):
					var o := Chapter4._cast_objective("plates", title + ": cast a plate for the root guard")
					if not o.is_empty():
						o["hint"] = "Each planting pit needs a ferrolite plate from the foundry. %s" % str(o.get("hint", ""))
						return o
				return {"title": title + ": order a planting pit", "scene": "exterior", "target": ground(Habitat.patch_pos(p)), "marker": true,
					"hint": "[E] at the %s flag, by day. The heavy unit digs it (plate ×1)." % Habitat.patch_name(p)}
	if Chapter3.carrying_tray():
		return {"title": "Plant the %s" % Habitat.species_name(k), "scene": "exterior", "target": ground(WorldLayout.basin_site()), "marker": false,
			"hint": "Plant the seedlings you carry at a survey flag, then raise a tree sapling."}
	if k != "" and Chapter3.tray_growing():
		return {"title": "Raise the %s (%d%%)" % [Habitat.species_name(k), int(Chapter3.tray_progress() * 100.0)], "scene": "interior", "target": ShipLayout.LAB, "marker": false,
			"hint": "%s under the lab lamp. Rest at the terminal to skip ahead." % Chapter3.time_left_text()}
	var po := Chapter3.pot_objective()
	if not po.is_empty():
		return po
	if k != "":
		return {"title": "Collect the %s" % Habitat.species_name(k), "scene": "interior", "target": ShipLayout.LAB, "marker": true,
			"hint": "The nursery tray is ready on the lab bench."}
	return {"title": title + ": raise a sapling", "scene": "interior", "target": ShipLayout.LAB, "marker": true,
		"hint": "[E] at the lab: choose Parasol (shade) or Spire (windbreak) for the nursery tray."}


func _has_tree(p: String) -> bool:
	for k in TREES:
		if Habitat.plants_in(p).has(k):
			return true
	return false


# ------------------------------------------------------------------ scans

func on_scan(origin: Vector3, scene: String) -> String:
	if not active() or not f(BRIEF) or scene != "exterior":
		return ""
	var p := Vector2(origin.x, origin.z)
	if p.distance_to(GLASS_SPOT) < 6.0:
		return "Clear, silica-rich grass at the waterline. Not from the seed bank. Native." if f(GLASS_STUDIED) else "Glassy blades at the waterline. Living, and not on any planting record."
	if Terrain.lower_dist(p) < 1.2:
		return "Lower hollow. Second lake: %d m³ (target %d)." % [int(lake2()), int(LAKE2_TARGET)] if f(CHANNEL) else "Lower hollow, about three metres below the first lake's floor. Dry."
	if f(CHANNEL_TALK) and p.distance_to(GATE) < 6.0:
		return "Spillway: %s." % ("open, %.1f m³/min" % float(c()["flow"]) if f(CHANNEL) else "not cut yet")
	return ""


func scan_env() -> String:
	if not active() or not f(BRIEF):
		return ""
	return "Valley greenery %.0f%% (target %.0f%%)." % [valley_percent(), GOAL]


# -------------------------------------------------------------------- map

func path_blockers() -> Array:
	var out := []
	if active() and lake2() > 5.0:
		out.append({"pos": LOWER, "r": maxf(lake2_radius() - 0.5, 1.0), "name": "the second lake"})
	for pl: Dictionary in Wild.plots():
		if Wild.sand(str(pl["k"])) and float(pl["cov"]) > 0.15:
			out.append({"pos": Wild.plot_pos(pl), "r": 0.6, "name": "a Stiltpalm"})
	if active() and f(CHANNEL):
		# The spillway is a wall for the machines, except at the bridge.
		var pts := flume_points()
		var bc: Vector2 = bridge_at()[0]
		for i in range(1, pts.size()):
			var a := pts[i - 1]
			var b := pts[i]
			var steps := maxi(int(a.distance_to(b) / 1.2), 1)
			for k in steps:
				var q := a.lerp(b, float(k) / steps)
				if f(BRIDGE) and q.distance_to(bc) < 3.4:
					continue
				if Works.water_depth(q) > 0.2:
					continue
				out.append({"pos": q, "r": 0.5, "name": "the spillway"})
	return out


func map_markers() -> Array:
	var out := []
	if not active() or not f(BRIEF):
		return out
	out.append({"pos": Vector3(LOWER.x, 0, LOWER.y), "label": "Second lake" if f(LAKE2) else "Lower hollow", "kind": "landmark", "exact": true})
	if not f(GLASS_STUDIED):
		out.append({"pos": Vector3(GLASS_SPOT.x, 0, GLASS_SPOT.y), "label": "Shimmer", "kind": "clue", "exact": true})
	if f(CHANNEL_TALK):
		out.append({"pos": Vector3(GATE.x, 0, GATE.y), "label": "Spillway" + ("" if f(CHANNEL) else " (site)"), "kind": "target", "exact": true})
	if f(CHANNEL):
		var bc: Vector2 = bridge_at()[0]
		out.append({"pos": Vector3(bc.x, 0, bc.y), "label": "Bridge" if f(BRIDGE) else "Bridge site", "kind": "landmark" if f(BRIDGE) else "target", "exact": true})
	return out


# -------------------------------------------------------------------- dev

func dev_complete() -> void:
	for fl in [BRIEF, GLASS_FOUND, GLASS_STUDIED, GLASS_PLANTED, GLASS_WILD, FIRST_PIT, FIRST_TREE, CHANNEL_TALK, CHANNEL, LAKE2, SHADE, UNDER, GOAL_MET, CH5]:
		_raise(fl)
	c()["pits"] = GROVES.duplicate()
	c()["lake2"] = LAKE2_TARGET
	c()["glass"] = "planted"
	var unl := Chapter3.unlocked()
	for k in TREES + UNDERSTOREY + ["glassgrass"]:
		if not k in unl:
			unl.append(k)
	Habitat.add_plant("grove_west", "parasol", "nursery", 0.5)
	Habitat.add_plant("grove_low", "spire", "nursery", 0.45)
	Habitat.add_plant("grove_bend", "parasol", "nursery", 0.4)
	Habitat.add_plant("grove_west", "shadefern", "nursery", 0.3)
	Habitat.add_plant("low_shore", "glassgrass", "nursery", 0.5)
