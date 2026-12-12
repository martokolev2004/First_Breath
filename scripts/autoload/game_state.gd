extends Node
## Campaign state: the single source of truth for everything a save file holds.
## Nothing visual lives here; scenes read this data and react to its signals.

signal flag_changed(flag: String)
signal journal_added(entry: Dictionary)
signal campaign_started

const SAVE_VERSION := 3
const CHAPTER_NAMES := ["The Last Signal", "The Dry Bore", "Something Green", "Deep Iron", "Canopy"]
const START_CLOCK := 7.0 * 60.0 + 20.0  # Sol 1, 07:20 in game minutes
const TIME_SCALE := 1.0 / 6.0  # game minutes per real second (10 game seconds per second)
const LOW_CHARGE := 25.0
const CRITICAL_CHARGE := 10.0

const DIFFICULTY := {
	"relaxed": {"label": "Relaxed", "drain": 0.6,
		"desc": "Wider charge and storage margins. Gentler equipment damage and recovery."},
	"standard": {"label": "Standard", "drain": 1.0,
		"desc": "Normal supply constraints, weather consequences and recovery windows."},
	"hard": {"label": "Hard", "drain": 1.4,
		"desc": "Tighter reserves. More risk to exposed equipment and harsher neglect."},
}

var data: Dictionary = {}
var rng := RandomNumberGenerator.new()
var active := false
## Set by the current world: how fast the cold drains charge (1.0 normal, more in the cavity).
var env_drain := 1.0


func default_data(difficulty: String) -> Dictionary:
	if not DIFFICULTY.has(difficulty):
		difficulty = "standard"
	return {
		"version": SAVE_VERSION,
		"chapter": 1,
		"difficulty": difficulty,
		"clock": START_CLOCK,
		"rng_seed": "4471",
		# Names this playthrough's picture folder (the seed above is the same for every game).
		"campaign_id": "%x%x" % [Time.get_unix_time_from_system() as int, randi() % 0xffff],
		"rng_state": "",
		"flags": {},
		"player": {"scene": "interior", "spawn": "start", "pos": [], "yaw": 0.0},
		"battery": 64.0,
		"reserve_mode": false,
		"journal": [],
		"trail": [],
		"seen": "",
		"antenna": {"tilt": 38.0, "azimuth": 205.0, "elevation": 4.0},
		"inventory": {},
		"camera_zoom": 0.0,
		"works": {},
		"habitat": {},
		"weather": {},
		"mine": {},
		"canopy": {},
		"wild": {},
		"playtime": 0.0,
	}


func new_campaign(difficulty: String) -> void:
	data = default_data(difficulty)
	rng.seed = String(data["rng_seed"]).to_int()
	data["rng_state"] = str(rng.state)
	active = true
	campaign_started.emit()


func close_campaign() -> void:
	active = false
	data = {}


## Returns "" when the dictionary is a usable campaign, otherwise a readable reason.
func validate(d: Variant) -> String:
	if typeof(d) != TYPE_DICTIONARY:
		return "Campaign data is missing."
	var dd: Dictionary = d
	var need := {"flags": TYPE_DICTIONARY, "player": TYPE_DICTIONARY, "journal": TYPE_ARRAY}
	for k in need:
		if not dd.has(k) or typeof(dd[k]) != need[k]:
			return "Campaign data is incomplete (%s)." % k
	for k in ["battery", "clock"]:
		if not dd.has(k) or not _is_number(dd[k]):
			return "Campaign data is incomplete (%s)." % k
	if int(dd.get("version", 0)) > SAVE_VERSION:
		return "Saved by a newer version of the game."
	var player: Dictionary = dd["player"]
	if not player.has("scene") or not (str(player["scene"]) in ["interior", "exterior", "cave"]):
		return "Saved location is unknown."
	return ""


func load_from(d: Dictionary) -> String:
	var err := validate(d)
	if err != "":
		return err
	var merged := default_data(str(d.get("difficulty", "standard")))
	for k in merged.keys():
		if d.has(k) and _compatible(merged[k], d[k]):
			merged[k] = d[k]
	data = merged.duplicate(true)
	rng.seed = String(data["rng_seed"]).to_int()
	var st := String(data.get("rng_state", ""))
	if st != "":
		rng.state = st.to_int()
	active = true
	campaign_started.emit()
	return ""


## A deep copy suitable for writing to disk (includes the current RNG state).
func snapshot() -> Dictionary:
	data["rng_state"] = str(rng.state)
	return data.duplicate(true)


func _is_number(v: Variant) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT


func _compatible(a: Variant, b: Variant) -> bool:
	if _is_number(a) and _is_number(b):
		return true
	return typeof(a) == typeof(b)


# ------------------------------------------------------------------ flags

func has_flag(flag: String) -> bool:
	if not active:
		return false
	return bool((data["flags"] as Dictionary).get(flag, false))


## Sets a flag. Returns true only the first time, so callers apply effects once.
func set_flag(flag: String) -> bool:
	if has_flag(flag):
		return false
	data["flags"][flag] = true
	flag_changed.emit(flag)
	return true


func get_value(key: String, default: Variant = null) -> Variant:
	return data.get(key, default)


# ------------------------------------------------------------------ clock

func clock() -> float:
	return float(data.get("clock", START_CLOCK))


func advance_clock(minutes: float) -> void:
	data["clock"] = clock() + minutes


func clock_text(minutes: float = -1.0) -> String:
	if minutes < 0.0:
		minutes = clock()
	var sol := int(minutes / 1440.0) + 1
	var m := int(fmod(minutes, 1440.0))
	return "Sol %d, %02d:%02d" % [sol, m / 60, m % 60]


func hour_of_day() -> float:
	return fmod(clock(), 1440.0) / 60.0


# ---------------------------------------------------------------- battery

func battery() -> float:
	return float(data.get("battery", 0.0))


func drain_multiplier() -> float:
	var d: Dictionary = DIFFICULTY.get(str(data.get("difficulty", "standard")), DIFFICULTY["standard"])
	return float(d["drain"])


func drain(amount: float) -> void:
	if amount <= 0.0:
		return
	var b := maxf(battery() - amount * drain_multiplier(), 0.0)
	data["battery"] = b
	if b <= 0.0 and not bool(data.get("reserve_mode", false)):
		data["reserve_mode"] = true


func charge(amount: float) -> void:
	var b := minf(battery() + amount, 100.0)
	data["battery"] = b
	if b >= 15.0 and bool(data.get("reserve_mode", false)):
		data["reserve_mode"] = false


func in_reserve() -> bool:
	return bool(data.get("reserve_mode", false))


# ---------------------------------------------------------------- journal

## Adds a journal entry once per id. Returns false when it already exists.
func add_journal(id: String, kind: String, title: String, text: String) -> bool:
	for e in data["journal"]:
		if str(e.get("id", "")) == id:
			return false
	var entry := {"id": id, "kind": kind, "title": title, "text": text, "clock": clock(), "when": clock_text()}
	(data["journal"] as Array).append(entry)
	journal_added.emit(entry)
	return true


func journal_count() -> int:
	return (data.get("journal", []) as Array).size()


# ------------------------------------------------------------------ trail

## Explored ground for the map: a SEEN_N × SEEN_N grid over the valley, 1 = seen.
## Saved as base64 in data["seen"]; older saves rebuild it from the trail.
const SEEN_N := 64
const SEEN_RADIUS := 24.0
var _seen_cache := PackedByteArray()
var _seen_src := "?"  # never a valid base64 string


func seen_grid() -> PackedByteArray:
	var s := str(data.get("seen", ""))
	if s == _seen_src and _seen_cache.size() == SEEN_N * SEEN_N:
		return _seen_cache
	_seen_cache = Marshalls.base64_to_raw(s) if s != "" else PackedByteArray()
	_seen_src = s
	if _seen_cache.size() != SEEN_N * SEEN_N:
		_seen_cache = PackedByteArray()
		_seen_cache.resize(SEEN_N * SEEN_N)
		_stamp(Terrain.SHIP.x, Terrain.SHIP.y, 26.0)
		for t: Array in data.get("trail", []):
			_stamp(float(t[0]), float(t[1]), SEEN_RADIUS)
		_store_seen()
	return _seen_cache


func reveal(x: float, z: float, radius := SEEN_RADIUS) -> void:
	seen_grid()
	if _stamp(x, z, radius):
		_store_seen()


func is_seen(x: float, z: float) -> bool:
	var g := seen_grid()
	var c := _cell(x, z)
	return g[c.y * SEEN_N + c.x] > 0


func _cell(x: float, z: float) -> Vector2i:
	var cs := 2.0 * Terrain.HALF / SEEN_N
	return Vector2i(clampi(int((x + Terrain.HALF) / cs), 0, SEEN_N - 1), clampi(int((z + Terrain.HALF) / cs), 0, SEEN_N - 1))


func _stamp(x: float, z: float, radius: float) -> bool:
	var cs := 2.0 * Terrain.HALF / SEEN_N
	var c := _cell(x, z)
	var rc := int(ceil(radius / cs))
	var changed := false
	for j in range(maxi(c.y - rc, 0), mini(c.y + rc, SEEN_N - 1) + 1):
		for i in range(maxi(c.x - rc, 0), mini(c.x + rc, SEEN_N - 1) + 1):
			var cx := -Terrain.HALF + (i + 0.5) * cs
			var cz := -Terrain.HALF + (j + 0.5) * cs
			if Vector2(cx - x, cz - z).length() <= radius and _seen_cache[j * SEEN_N + i] == 0:
				_seen_cache[j * SEEN_N + i] = 1
				changed = true
	return changed


func _store_seen() -> void:
	data["seen"] = Marshalls.raw_to_base64(_seen_cache)
	_seen_src = data["seen"]


func add_trail_point(p: Vector3) -> void:
	reveal(p.x, p.z)
	var trail: Array = data["trail"]
	if trail.size() > 0:
		var last: Array = trail[trail.size() - 1]
		if Vector2(float(last[0]), float(last[1])).distance_to(Vector2(p.x, p.z)) < 5.0:
			return
	trail.append([snappedf(p.x, 0.1), snappedf(p.z, 0.1)])
	if trail.size() > 800:
		trail.remove_at(0)
