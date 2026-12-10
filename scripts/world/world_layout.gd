class_name WorldLayout
extends RefCounted
## Fixed places added in Chapter 2 and deterministic world dressing shared by the
## visuals and the gameplay rules (so route validation sees the same rocks you see).

## The Meridian's prospect zone for the test bores: the player picks three sites inside it.
const PROSPECT_CENTER := Vector2(-37.0, 37.0)
const PROSPECT_RADIUS := 10.0
const BORE_SPACING := 6.0
const BORE_SLOPE_MAX := 12.0
## The hollow (ice cavity) runs under the valley from the ravine gap to this point,
## which lies inside the zone. Sites closer to it read wetter and echo stronger.
const HOLLOW_END := Vector2(-41.0, 33.5)

# Loose boulders choking the Long Dune's saddle: the pipe can only pass once the heavy
# unit has broken and hauled them away.
const SADDLE_BOULDERS := [Vector2(-30.4, 2.9), Vector2(-29.5, 4.9), Vector2(-30.6, 7.0), Vector2(-29.6, 9.0)]
const SADDLE_BOULDER_R := 1.8


static func saddle() -> Vector2:
	return Vector2(Terrain.RIDGE_X + sin(Terrain.SADDLE_Z * 0.11) * 2.0, Terrain.SADDLE_Z)


static func saddle_boulders() -> Array:
	var out := []
	for p in SADDLE_BOULDERS:
		var q: Vector2 = p
		out.append({"pos": q + Vector2(sin(Terrain.SADDLE_Z * 0.11) * 2.0, 0.0), "r": SADDLE_BOULDER_R, "name": "the loose boulders in the dune saddle", "clear": "saddle"})
	return out


# Where the heavy unit parks when it has nothing to do (and recharges).
const HEAVY_HOME := Vector2(-18.0, 8.0)
## Garage door in the hangar's south wall (ShipModel.GARAGE_DOOR): the spot in front of it
## and a point inside the garage. The heavy unit and R-2 drive in here before storms.
const GARAGE_FRONT := Vector2(-11.35, 9.0)
const GARAGE_IN := Vector2(-11.35, -1.0)

# Ravine mouth: the rockfall, the narrow gap the explorer can squeeze through,
# and the intake/pump site once the rockfall is cleared.
static func ravine_dir() -> Vector2:
	return (Terrain.RAVINE_B - Terrain.RAVINE_A).normalized()


static func ravine_side() -> Vector2:
	var d := ravine_dir()
	return Vector2(-d.y, d.x)


static func rockfall_center() -> Vector2:
	return Terrain.RAVINE_A + ravine_dir() * 4.0


static func intake() -> Vector2:
	return Terrain.RAVINE_A - ravine_dir() * 3.0


static func cave_gap() -> Vector2:
	return rockfall_center() - ravine_dir() * 2.2 + ravine_side() * 6.2


## The cave mouth faces out toward the valley (and the iso camera).
static func cave_face() -> Vector2:
	return Vector2(1.0, 0.75).normalized()


static func source_site() -> Vector2:
	return Terrain.RAVINE_A - ravine_dir() * 1.0


static func basin_site() -> Vector2:
	return Terrain.BASIN


## Where the pipe must end: anywhere within this radius of the basin centre.
const BASIN_END_RADIUS := 9.0

# Cargo crates thrown clear in the crash. C4 holds the pump impeller (essential).
const CRATES := {
	"C1": {"pos": Vector2(14.0, 36.0), "contents": {"alloy": 6}, "label": "Crate C-1 (structural alloy)"},
	"C2": {"pos": Vector2(-26.0, -16.0), "contents": {"polymer": 7}, "label": "Crate C-2 (pipe polymer)"},
	"C3": {"pos": Vector2(42.0, 6.0), "contents": {"alloy": 5, "circuit": 1}, "label": "Crate C-3 (alloy, electronics)"},
	"C4": {"pos": Vector2(-26.0, -62.0), "contents": {"pump_impeller": 1, "circuit": 1}, "label": "Crate C-4 (pump parts)"},
	"C5": {"pos": Vector2(12.0, -30.0), "contents": {"polymer": 6}, "label": "Crate C-5 (pipe polymer)"},
	"C6": {"pos": Vector2(-62.0, 42.0), "contents": {"alloy": 5, "circuit": 1}, "label": "Crate C-6 (alloy, electronics)"},
}

const ITEM_NAMES := {
	"alloy": "Structural alloy",
	"polymer": "Pipe polymer",
	"circuit": "Control boards",
	"pump_impeller": "Pump impeller (essential)",
	"pipe_segment": "Pipe segments",
	"pump_unit": "Pump unit",
	"mx_core": "MX-3 control core",
	"temp_drum": "Temporary cutter drum",
	"ore": "Ferrolite ore",
	"ferrolite": "Ferrolite ingots",
	"beam": "Ferrolite support beams",
	"plate": "Ferrolite plates",
	"cutter_drum": "Ferrolite cutter drum",
}

static var _rocks: Array = []


## Scattered valley rocks: [{pos: Vector3, scl: Vector3, yaw, variant, collide}].
## Built once from a fixed seed; the exterior draws them, route checks avoid them.
static func rocks() -> Array:
	if not _rocks.is_empty():
		return _rocks
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var tries := 0
	while _rocks.size() < 240 and tries < 3000:
		tries += 1
		var p := Vector2(rng.randf_range(-98, 98), rng.randf_range(-98, 98))
		if not clear_of_features(p):
			continue
		var r := p.distance_to(Vector2(0, -5))
		var big := rng.randf() < (0.15 + 0.5 * smoothstep(60.0, 95.0, r))
		var s := rng.randf_range(1.4, 3.2) if big else rng.randf_range(0.3, 0.9)
		var scl := Vector3(s * rng.randf_range(0.8, 1.3), s * rng.randf_range(0.6, 1.0), s * rng.randf_range(0.8, 1.3))
		var y := Terrain.height(p.x, p.y) - scl.y * 0.25
		var yaw := rng.randf_range(0, 360)
		var variant := rng.randi() % 8
		# Drawn before this check so the seeded sequence (and every other rock) is unchanged.
		if p.distance_to(PROSPECT_CENTER) < PROSPECT_RADIUS + 3.0:
			continue
		if not _clear_of_shore(p):
			continue
		if p.distance_to(Terrain.LOWER) < Terrain.LOWER_R + 3.0 or Terrain.seg(p, Vector2(30.0, 37.0), Vector2(30.5, 52.0)).x < 3.0:
			continue  # the lower hollow and the spillway (Chapter 5)
		if p.distance_to(saddle()) < 9.0:
			continue
		_rocks.append({"pos": Vector3(p.x, y, p.y), "scl": scl, "yaw": yaw,
			"variant": variant, "collide": s > 0.6})
	return _rocks


## Chapter 3 shore places (survey patches, manifold, landing pod, loader) stay free of rocks.
static func _clear_of_shore(p: Vector2) -> bool:
	for k in Habitat.PATCHES:
		if p.distance_to(Habitat.PATCHES[k]["pos"]) < 6.0:
			return false
	for q in [Habitat.MANIFOLD, Habitat.LANDING, Habitat.LOADER]:
		if p.distance_to(q) < 5.0:
			return false
	return true


## True where loose rocks may be scattered (keeps mission places and routes clear).
static func clear_of_features(p: Vector2) -> bool:
	if Vector2(p.x / 1.6, p.y).length() < 17.0:
		return false
	if p.distance_to(Terrain.BASIN) < 13.0:
		return false
	if p.distance_to(Terrain.MESA) < 14.0:
		return false
	if Terrain.seg(p, Terrain.ramp_a(), Terrain.ramp_b()).x < 6.0:
		return false
	for q in Terrain.DRAG_PATH:
		if p.distance_to(q) < 5.0:
			return false
	if Terrain.seg(p, Terrain.RAVINE_A, Terrain.RAVINE_B).x < 9.0:
		return false
	if p.distance_to(Vector2(Terrain.climb_base().x, Terrain.climb_base().z)) < 6.0:
		return false
	# Legacy survey spots: kept so the seeded rock layout stays the same.
	for q in [Vector2(-30.0, 31.0), Vector2(-39.0, 38.0), Vector2(-27.0, 42.0)]:
		if p.distance_to(q) < 6.0:
			return false
	for k in CRATES:
		if p.distance_to(CRATES[k]["pos"]) < 3.0:
			return false
	if p.distance_to(HEAVY_HOME) < 6.0:
		return false
	if p.distance_to(intake()) < 7.0:
		return false
	return true


## Solid obstacles a pipe cannot pass through: [{pos: Vector2, r: float, name}].
static func obstacles() -> Array:
	var out := []
	for rk in rocks():
		if bool(rk["collide"]):
			var s: Vector3 = rk["scl"]
			var pp: Vector3 = rk["pos"]
			out.append({"pos": Vector2(pp.x, pp.z), "r": maxf(s.x, s.z) * 0.9 + 0.4, "name": "a boulder"})
	for p in Terrain.SPIRES:
		out.append({"pos": p, "r": 3.0, "name": "the Three Fingers"})
	out.append({"pos": Terrain.MESA, "r": Terrain.MESA_R + 2.0, "name": "the antenna rock step"})
	out.append({"pos": cave_gap() - cave_face() * 2.8, "r": 3.2, "name": "the rock outcrop over the cavity"})
	return out


# --------------------------------------------------------------- prospect zone

static func in_prospect(p: Vector2) -> bool:
	return p.distance_to(PROSPECT_CENTER) <= PROSPECT_RADIUS


## Distance from a point to the hollow's centre line (m).
static func hollow_distance(p: Vector2) -> float:
	return Terrain.seg(p, cave_gap(), HOLLOW_END).x


## The point on the hollow's line closest to p (where a probe would go).
static func hollow_point(p: Vector2) -> Vector2:
	var a := cave_gap()
	var ab := HOLLOW_END - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return a + ab * t


## Surface moisture index (20–80) the explorer's sensor reads at a point.
## Deterministic: rises toward the hollow, with small local variation.
static func moisture_index(p: Vector2) -> int:
	var d := hollow_distance(p)
	var local := sin(p.x * 1.37 + p.y * 0.41) * cos(p.y * 1.13 - p.x * 0.29)
	return clampi(int(round(30.0 + 42.0 * (1.0 - smoothstep(0.0, 16.0, d)) + local * 5.0)), 20, 80)


## Acoustic echo from a bore (0–100): strong only close to the hollow.
static func echo_index(p: Vector2) -> int:
	var d := hollow_distance(p)
	return clampi(int(round(12.0 + 85.0 * (1.0 - smoothstep(1.5, 12.0, d)))), 5, 100)


static func echo_word(e: int) -> String:
	if e >= 70:
		return "strong"
	if e >= 40:
		return "moderate"
	return "weak"
