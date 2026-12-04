class_name WorldLayout
extends RefCounted
## Fixed places added in Chapter 2 and deterministic world dressing shared by the
## visuals and the gameplay rules (so route validation sees the same rocks you see).

# Test site that Earth picks: three surfaces to read, above the cavity.
const SURVEY := {
	"survey_1": Vector2(-30.0, 31.0),
	"survey_2": Vector2(-39.0, 38.0),
	"survey_3": Vector2(-27.0, 42.0),
}
# What each surface reading reports (score = how promising for water).
const SURVEY_READING := {
	"survey_1": {"score": 41, "text": "Compacted silt over fractured basalt. Moisture index 41. Weak echo below 6 m."},
	"survey_2": {"score": 63, "text": "Loose fill over a cooler layer. Moisture index 63. Strong reflection at 7–9 m."},
	"survey_3": {"score": 52, "text": "Wind-packed grit. Moisture index 52. Faint layering below 5 m."},
}

# Where the heavy unit parks when it has nothing to do (and recharges).
const HEAVY_HOME := Vector2(-18.0, 8.0)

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
		_rocks.append({"pos": Vector3(p.x, y, p.y), "scl": scl, "yaw": rng.randf_range(0, 360),
			"variant": rng.randi() % 8, "collide": s > 0.6})
	return _rocks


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
	for k in SURVEY:
		if p.distance_to(SURVEY[k]) < 6.0:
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
	return out
