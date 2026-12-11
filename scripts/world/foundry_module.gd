class_name FoundryModule
extends Node3D
## Chapter 4's foundry, outside on the plain north-east of the ship: the staked site, the
## pad the heavy unit levels, the Meridian's module coming down under a parachute, the bolting and
## the power cable laid to the ship, and then the working foundry: an induction furnace
## with a stack, a gantry crane over the casting table, moulds, a quench tank, racks that
## show what has been made, and a hopper on the east wall that R-2 tips ore into.
## The module sits on a base tilted to the ground's gentle slope. From outside it is a closed
## building; when E-1 walks in, the roof and the upper south and east walls are hidden.

const DROP_TIME := 7.0
const DROP_HEIGHT := 70.0
const CABLE := [Vector2(51.7, 11.0), Vector2(34.0, 6.0), Vector2(20.5, 5.4), Vector2(8.6, 8.0)]

var player: Explorer
var _base: Node3D
var _groups: Dictionary = {}
var _cut: Node3D  # roof and upper walls, hidden while E-1 is inside
var _melt: StandardMaterial3D
var _mould_glow: StandardMaterial3D
var _screen: StandardMaterial3D
var _heat_light: OmniLight3D
var _room_light: OmniLight3D
var _sparks: CPUParticles3D
var _smoke: CPUParticles3D
var _hoist: Node3D
var _work_sparks: CPUParticles3D
var _drop: Node3D
var _chute: Node3D
var _drop_t := -1.0
var _t := 0.0
var _steel: StandardMaterial3D
var _dark: StandardMaterial3D
var _hazard: StandardMaterial3D
var _ferro: StandardMaterial3D
var _ferro_edge: StandardMaterial3D
var _panel: StandardMaterial3D
var _white: StandardMaterial3D


func _ready() -> void:
	name = "FoundryModule"
	_steel = Mats.solid(Color(0.55, 0.56, 0.58), 0.4, 0.6)
	_dark = Mats.solid(Color(0.14, 0.14, 0.15), 0.7, 0.3)
	_hazard = Mats.solid(Color(0.9, 0.7, 0.15), 0.7)
	_ferro = Mats.solid(Color(0.16, 0.19, 0.17), 0.35, 0.8)
	_ferro_edge = Mats.solid(Color(0.3, 0.55, 0.42), 0.25, 0.8)
	_panel = Mats.solid(Color(0.78, 0.78, 0.76), 0.55, 0.3)
	_white = Mats.solid(Color(0.95, 0.95, 0.93), 0.8)
	_melt = Mats.emissive(Color(1.0, 0.45, 0.12), 0.0)
	_mould_glow = Mats.emissive(Color(1.0, 0.5, 0.15), 0.0)
	_screen = Mats.emissive(Color(0.3, 1.0, 0.5), 0.0)
	_base = Node3D.new()
	_base.name = "Base"
	_base.transform = base_transform()
	add_child(_base)
	_work_sparks = Build.dust_particles(40, Vector3(0.3, 0.1, 0.3), Color(1.0, 0.75, 0.35, 0.95), 1.8, 0.04)
	_work_sparks.emitting = false
	add_child(_work_sparks)
	Chapter4.fx.connect(_on_fx)
	_sync(true)


func setup(p: Explorer) -> void:
	player = p


## The module's frame: at the site, its up axis along the ground's slope there.
static func base_transform() -> Transform3D:
	var s := Chapter4.FOUNDRY_SITE
	var sx := (Terrain.height(s.x + 4.0, s.y) - Terrain.height(s.x - 4.0, s.y)) / 8.0
	var sz := (Terrain.height(s.x, s.y + 3.0) - Terrain.height(s.x, s.y - 3.0)) / 6.0
	var up := Vector3(-sx, 1.0, -sz).normalized()
	var b := Basis(Quaternion(Vector3.UP, up))
	return Transform3D(b, Vector3(s.x, Terrain.height(s.x, s.y) + 0.03, s.y))


func _process(delta: float) -> void:
	_t += delta
	if not GameState.active:
		return
	_sync(false)
	_update_drop(delta)
	_update_work()
	if _cut != null and is_instance_valid(_cut):
		var inside := player != null and Chapter4.in_foundry(Vector2(player.global_position.x, player.global_position.z))
		_cut.visible = not inside
	if _hoist == null or not is_instance_valid(_hoist):
		return
	var active := Chapter4.smelting() and Chapter4.furnace_rate() > 0.0
	var e := (2.4 + 0.5 * sin(_t * 7.0)) if active else 0.0
	_melt.emission_energy_multiplier = lerpf(_melt.emission_energy_multiplier, e, clampf(delta * 3.0, 0.0, 1.0))
	_heat_light.light_energy = _melt.emission_energy_multiplier * 0.7
	var pour := active and str(Chapter4.furnace()["mode"]) == "cast"
	_mould_glow.emission_energy_multiplier = (1.8 + 0.4 * sin(_t * 5.0)) if pour else 0.0
	_sparks.emitting = active and not Settings.reduced_motion
	_smoke.emitting = active
	_room_light.light_energy = 1.2 if Habitat.is_night() or (player != null and _cut != null and not _cut.visible) else 0.5
	# The crane carries the ladle from the furnace's lip to the casting table while it pours.
	var hx := Chapter4.L_CASTING.x if pour else Chapter4.L_FURNACE.x + 1.4
	_hoist.position.x = lerpf(_hoist.position.x, hx, clampf(delta * 0.8, 0.0, 1.0))


func _group(gname: String, sig: String, force: bool, world := false) -> Node3D:
	var g: Dictionary = _groups.get(gname, {})
	if not force and not g.is_empty() and str(g["sig"]) == sig:
		return null
	if not g.is_empty():
		(g["node"] as Node3D).queue_free()
	var n := Node3D.new()
	n.name = gname
	(self if world else _base).add_child(n)
	_groups[gname] = {"node": n, "sig": sig}
	return n


func _fl(flag: String) -> String:
	return "1" if GameState.has_flag(flag) else "0"


## Local point on the module's floor.
static func lp(q: Vector2, y := 0.0) -> Vector3:
	return Vector3(q.x, y, q.y)


func _job_sig(kind: String) -> String:
	var j := Works.find_job(kind)
	if j.is_empty() or str(j["state"]) != "working":
		return ""
	return "%s%.1f" % [str(Works.robot().get("phase", "")), Works.job_progress(j)]


func _sync(force: bool) -> void:
	if not GameState.has_flag(Chapter4.FURNACE_TALK):
		return
	var stage := 0
	if GameState.has_flag(Chapter4.FOUNDRY):
		stage = 3
	elif GameState.has_flag(Chapter4.FOUNDRY_DROP):
		stage = 2
	elif GameState.has_flag(Chapter4.FOUNDRY_PAD):
		stage = 1
	var n := _group("site", "%d%s" % [stage, _job_sig("foundry_pad")], force)
	if n != null:
		_build_site(n, stage)
	n = _group("module", "%d" % stage, force)
	if n != null:
		_cut = null
		_hoist = null
		if stage == 2:
			_build_shell(n, true)
		elif stage == 3:
			_build_open(n)
		Build.merge_static(n, self)
	n = _group("cable", "%d%s" % [stage, _job_sig("foundry_hookup")], force, true)
	if n != null and stage >= 2:
		_build_cable(n, stage)
	if stage == 3:
		var stock := "%d|%d|%d|%d|%s|%d" % [Works.inv("ferrolite"), Works.inv("beam"), Works.inv("plate"), Works.inv("cutter_drum"),
			str(Chapter4.m()["mould"]), Works.inv("ore")]
		n = _group("stock", stock, force)
		if n != null:
			_build_stock(n)


# ------------------------------------------------------------- site and pad

func _build_site(n: Node3D, stage: int) -> void:
	var h := Chapter4.FOUNDRY_HALF + Vector2(0.4, 0.4)
	var paint := Mats.solid(Color(0.95, 0.55, 0.15), 0.7)
	var pad_mat := Mats.solid(Color(0.5, 0.48, 0.45), 0.9)
	var j := Works.find_job("foundry_pad")
	var prog := Works.job_progress(j) if not j.is_empty() and str(j["state"]) == "working" else (1.0 if stage >= 1 else 0.0)
	if stage == 0:
		# Survey stakes and tape at the corners, a sign, and (as the heavy unit works) the
		# levelled strip growing west to east across the site.
		var corners := [Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)]
		for i in 4:
			var c: Vector2 = corners[i]
			var d: Vector2 = corners[(i + 1) % 4]
			Build.cyl(n, 0.04, 0.05, 1.0, paint, lp(c, 0.5), Vector3.ZERO, 6)
			Build.segment(n, lp(c, 0.9), lp(d, 0.9), 0.012, paint)
		Build.box(n, Vector3(1.4, 0.7, 0.06), _white, lp(Vector2(-h.x + 1.0, h.y + 0.3), 1.2))
		Build.label3d(n, "FOUNDRY\nSITE", lp(Vector2(-h.x + 1.0, h.y + 0.34), 1.2), 22, Color(0.15, 0.15, 0.15), 0.006)
		if prog > 0.0:
			var w := h.x * 2.0 * clampf(prog / 0.62, 0.0, 1.0)
			Build.box(n, Vector3(w, 0.5, h.y * 2.0), pad_mat, Vector3(-h.x + w * 0.5, -0.24, 0))
			# Spoil berm pushed ahead of the blade.
			Build.box(n, Vector3(0.7, 0.35, h.y * 2.0), Mats.solid(Color(0.6, 0.45, 0.33), 0.95), Vector3(-h.x + w + 0.3, 0.1, 0), Vector3(0, 0, 18))
			if prog > 0.62:
				_anchor_plates(n, clampf((prog - 0.62) / 0.38, 0.0, 1.0))
		Interactable.make(n, "foundry_site", "Foundry site", lp(Vector2(0, h.y + 0.6)), 2.6,
			"Flat, firm ground on the way to the mine: where the Meridian's foundry module is to land.")
		return
	# The pad: concrete-grey slab, anchor plates, painted edge and a landing cross.
	Build.box(n, Vector3(h.x * 2.0, 0.5, h.y * 2.0), pad_mat, Vector3(0, -0.24, 0))
	Build.static_box(n, Vector3(h.x * 2.0, 0.5, h.y * 2.0), Vector3(0, -0.24, 0))
	if stage < 3:
		# Painted edge for the drop; once the module stands on the pad its walls cover it.
		for s2: float in [-1.0, 1.0]:
			Build.box(n, Vector3(h.x * 2.0, 0.012, 0.16), _hazard, Vector3(0, 0.012, (h.y - 0.08) * s2))
			Build.box(n, Vector3(0.16, 0.012, h.y * 2.0), _hazard, Vector3((h.x - 0.08) * s2, 0.012, 0))
	_anchor_plates(n, 1.0)
	if stage == 1:
		Build.box(n, Vector3(5.0, 0.014, 0.5), paint, Vector3(0, 0.014, 0), Vector3(0, 35, 0))
		Build.box(n, Vector3(5.0, 0.014, 0.5), paint, Vector3(0, 0.014, 0), Vector3(0, -35, 0))
		# Beacon for the drop.
		var bp := lp(Vector2(-h.x + 0.4, -h.y + 0.4))
		Build.cyl(n, 0.05, 0.05, 1.6, _dark, bp + Vector3(0, 0.8, 0), Vector3.ZERO, 6)
		Build.sphere(n, 0.12, Mats.emissive(Color(1.0, 0.3, 0.2), 3.0), bp + Vector3(0, 1.65, 0))
		Build.omni(n, bp + Vector3(0, 1.8, 0), Color(1.0, 0.35, 0.25), 1.2, 6.0)
		Interactable.make(n, "foundry_site", "Foundry pad", lp(Vector2(0, h.y + 0.6)), 2.6,
			"The levelled pad, anchored and marked for the drop.")


func _anchor_plates(n: Node3D, frac: float) -> void:
	var pts := []
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			pts.append(Vector2(sx * (Chapter4.FOUNDRY_HALF.x - 0.5), sz * (Chapter4.FOUNDRY_HALF.y - 0.5)))
	pts.append(Vector2(0, -Chapter4.FOUNDRY_HALF.y + 0.5))
	pts.append(Vector2(0, Chapter4.FOUNDRY_HALF.y - 0.5))
	for i in int(ceil(pts.size() * frac)):
		var q: Vector2 = pts[i]
		Build.box(n, Vector3(0.6, 0.04, 0.6), _steel, lp(q, 0.02))
		for k in 4:
			var a := TAU * k / 4.0 + PI / 4.0
			Build.cyl(n, 0.04, 0.04, 0.08, _dark, lp(q + Vector2(cos(a), sin(a)) * 0.2, 0.06), Vector3.ZERO, 6)


# ------------------------------------------------------------------- shell

## The module as it comes from the Meridian: a closed, ribbed box with the shipping markings.
func _build_shell(n: Node3D, interact: bool) -> void:
	var h := Chapter4.FOUNDRY_HALF
	Build.box(n, Vector3(h.x * 2.0, 4.0, h.y * 2.0), _panel, Vector3(0, 2.0, 0))
	for k in 9:
		var x := -h.x + 0.6 + k * (h.x * 2.0 - 1.2) / 8.0
		for s2: float in [-1.0, 1.0]:
			Build.box(n, Vector3(0.14, 4.0, 0.1), _steel, Vector3(x, 2.0, (h.y + 0.04) * s2))
	for s2: float in [-1.0, 1.0]:
		Build.box(n, Vector3(0.1, 4.0, h.y * 2.0), _steel, Vector3((h.x + 0.04) * s2, 2.0, 0))
		Build.box(n, Vector3(h.x * 2.0 + 0.2, 0.2, 0.2), _hazard, Vector3(0, 0.1, (h.y + 0.05) * s2))
	Build.box(n, Vector3(h.x * 2.0 + 0.2, 0.25, h.y * 2.0 + 0.2), _steel, Vector3(0, 4.1, 0))
	# Lifting eyes on the roof, where the parachute risers were.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			Build.torus(n, 0.12, 0.2, _dark, Vector3(sx * (h.x - 0.6), 4.35, sz * (h.y - 0.6)))
	var lab := Build.label3d(n, "FOUNDRY  ·  MERIDIAN SUPPLY  F-1", Vector3(0, 2.6, h.y + 0.1), 64, Color(0.15, 0.15, 0.16), 0.012)
	lab.no_depth_test = false
	var lab2 := Build.label3d(n, "F-1", Vector3(h.x + 0.1, 2.6, 0), 96, Color(0.15, 0.15, 0.16), 0.014)
	lab2.rotation_degrees = Vector3(0, 90, 0)
	Build.box(n, Vector3(2.2, 3.0, 0.06), Mats.solid(Color(0.5, 0.5, 0.52), 0.5, 0.4), lp(Chapter4.FOUNDRY_DOOR + Vector2(0, 0.08), 1.5))
	if interact:
		Build.static_box(n, Vector3(h.x * 2.0, 4.2, h.y * 2.0), Vector3(0, 2.1, 0))
		# The parachute, collapsed on the ground beside it.
		var chute := Node3D.new()
		chute.position = Vector3(-h.x - 4.0, 0.0, -1.0)
		n.add_child(chute)
		var cloth := Mats.solid(Color(0.95, 0.45, 0.15), 0.9)
		Build.sphere(chute, 2.6, cloth, Vector3(0, 0.0, 0), Vector3(1.4, 0.16, 1.0), 14)
		Build.sphere(chute, 1.6, _white, Vector3(1.6, 0.1, 0.8), Vector3(1.2, 0.18, 1.0), 12)
		for k in 4:
			Build.segment(chute, Vector3(2.4, 0.15, -1.2 + k * 0.8), Vector3(h.x * 0.0 + 4.0 - h.x * 0.2, 0.3, -0.6 + k * 0.4), 0.01, _white)
		Interactable.make(n, "foundry_module", "Foundry module", lp(Chapter4.FOUNDRY_DOOR + Vector2(0, 1.0)), 2.6,
			"The Meridian's foundry module, down in one piece. It needs bolting to the pad and power from the ship.")


# ------------------------------------------------------------------ drop

func _on_fx(kind: String, _pos: Vector3) -> void:
	match kind:
		"foundry_drop":
			_start_drop()
		"smelt", "cast":
			Audio.play("beep", -8.0, 0.7)
		"furnace_done":
			Audio.play("clunk", -8.0, 1.0)
			_burst(_base.to_global(lp(Chapter4.L_FURNACE, 2.4)), Color(0.8, 0.9, 1.0, 0.7))


func _start_drop() -> void:
	if player == null or player.global_position.distance_to(_base.global_position) > 120.0:
		return
	if _drop != null and is_instance_valid(_drop):
		_drop.queue_free()
	_drop = Node3D.new()
	_drop.name = "Drop"
	add_child(_drop)
	var body := Node3D.new()
	_drop.add_child(body)
	_build_shell(body, false)
	# Canopy and risers.
	_chute = Node3D.new()
	_chute.position = Vector3(0, 4.4, 0)
	_drop.add_child(_chute)
	var cloth := Mats.solid(Color(0.95, 0.45, 0.15), 0.9)
	var stripe := Mats.solid(Color(0.97, 0.97, 0.95), 0.9)
	Build.sphere(_chute, 9.0, cloth, Vector3(0, 13.0, 0), Vector3(1.0, 0.42, 1.0), 20)
	Build.cyl(_chute, 9.05, 9.05, 0.6, stripe, Vector3(0, 13.2, 0), Vector3.ZERO, 20)
	for k in 8:
		var a := TAU * k / 8.0
		Build.segment(_chute, Vector3(cos(a) * 8.6, 12.8, sin(a) * 8.6), Vector3(signf(cos(a)) * 4.4, 0.0, signf(sin(a)) * 3.0), 0.03, stripe)
	_drop_t = 0.0
	_update_drop(0.0)
	Audio.play("servo", -2.0, 0.5)


func _update_drop(delta: float) -> void:
	var g: Dictionary = _groups.get("module", {})
	var shell: Node3D = g.get("node") if not g.is_empty() else null
	if _drop_t < 0.0:
		return
	_drop_t += delta
	var k := clampf(_drop_t / DROP_TIME, 0.0, 1.0)
	var y := DROP_HEIGHT * pow(1.0 - k, 1.6)
	_drop.transform = _base.transform.translated_local(Vector3(sin(_t * 0.8) * 0.4 * (1.0 - k), y, 0))
	_drop.rotation.z += sin(_t * 1.3) * 0.03 * (1.0 - k)
	if shell != null and is_instance_valid(shell):
		shell.visible = false
	if k >= 1.0:
		_drop_t = -1.0
		_drop.queue_free()
		_drop = null
		if shell != null and is_instance_valid(shell):
			shell.visible = true
		_burst(_base.global_position + Vector3(0, 0.5, 0), Color(0.6, 0.5, 0.4, 0.9), 80, Vector3(6, 0.5, 4))
		Audio.play("clunk", 0.0, 0.5)


# ------------------------------------------------------------------ hookup

func _build_cable(n: Node3D, stage: int) -> void:
	var j := Works.find_job("foundry_hookup")
	var frac := 1.0
	if stage == 2:
		frac = 0.0
		if not j.is_empty() and str(j["state"]) == "working" and str(Works.robot().get("phase", "")).begins_with("Laying"):
			frac = clampf((Works.job_progress(j) - 0.33) / 0.67, 0.0, 1.0)
	if frac <= 0.0:
		return
	var pts := []
	for i in range(CABLE.size() - 1):
		var a: Vector2 = CABLE[i]
		var b: Vector2 = CABLE[i + 1]
		var steps := maxi(int(a.distance_to(b) / 2.0), 1)
		for s in steps:
			pts.append(a.lerp(b, float(s) / steps))
	pts.append(CABLE[CABLE.size() - 1])
	var cmat := Mats.solid(Color(0.12, 0.12, 0.13), 0.6)
	var last := int((pts.size() - 1) * frac)
	for i in last:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		Build.segment(n, Vector3(a.x, Terrain.height(a.x, a.y) + 0.06, a.y), Vector3(b.x, Terrain.height(b.x, b.y) + 0.06, b.y), 0.05, cmat)
	# Marker posts along it, and a junction box at the ship's end.
	for i in range(0, last, 6):
		var q: Vector2 = pts[i]
		Build.cyl(n, 0.03, 0.03, 0.7, _hazard, Vector3(q.x, Terrain.height(q.x, q.y) + 0.35, q.y), Vector3.ZERO, 6)
	if frac >= 1.0:
		var e: Vector2 = CABLE[CABLE.size() - 1]
		Build.box(n, Vector3(0.6, 0.8, 0.4), _dark, Vector3(e.x, Terrain.height(e.x, e.y) + 0.4, e.y))
		Build.box(n, Vector3(0.1, 0.1, 0.02), Mats.emissive(Color(0.3, 1.0, 0.5), 2.0), Vector3(e.x, Terrain.height(e.x, e.y) + 0.65, e.y + 0.21))


func _update_work() -> void:
	var j := Works.robot_job()
	var on := false
	if not j.is_empty() and str(j["state"]) == "working" and str(j["kind"]) in ["foundry_hookup", "foundry_pad"]:
		var ph := str(Works.robot().get("phase", ""))
		if ph.begins_with("Bolting") or ph.begins_with("Setting"):
			on = true
			# Hop round the anchor plates, a second or so at each.
			var h := Chapter4.FOUNDRY_HALF - Vector2(0.5, 0.5)
			var corners := [Vector2(-h.x, h.y), Vector2(h.x, h.y), Vector2(h.x, -h.y), Vector2(-h.x, -h.y)]
			var c: Vector2 = corners[int(_t / 1.5) % 4]
			_work_sparks.global_position = _base.to_global(lp(c, 0.15))
	_work_sparks.emitting = on and not Settings.reduced_motion


# ------------------------------------------------------------------- open

func _build_open(n: Node3D) -> void:
	var h := Chapter4.FOUNDRY_HALF
	var floor_mat := Mats.solid(Color(0.27, 0.25, 0.24), 0.85)
	var inner := Mats.solid(Color(0.6, 0.58, 0.55), 0.7, 0.2)
	var copper := Mats.solid(Color(0.72, 0.42, 0.22), 0.35, 0.6)
	var brick := Mats.solid(Color(0.55, 0.3, 0.2), 0.9)
	var d0 := Chapter4.FOUNDRY_DOOR.x - 1.1
	var d1 := Chapter4.FOUNDRY_DOOR.x + 1.1
	# Floor: heat-proof plates with a grating walkway from the door.
	Build.box(n, Vector3(h.x * 2.0, 0.06, h.y * 2.0), floor_mat, Vector3(0, 0.03, 0))
	for k in 10:
		Build.box(n, Vector3(1.4, 0.012, 0.05), _dark, Vector3(Chapter4.FOUNDRY_DOOR.x, 0.066, h.y - 0.3 - k * 0.5))
	# North and west walls: full height (the camera looks past them).
	Build.box(n, Vector3(h.x * 2.0, 4.0, 0.3), _panel, Vector3(0, 2.0, -h.y))
	Build.box(n, Vector3(0.3, 4.0, h.y * 2.0), _panel, Vector3(-h.x, 2.0, 0))
	Build.box(n, Vector3(h.x * 2.0 - 0.4, 3.6, 0.04), inner, Vector3(0, 2.0, -h.y + 0.17))
	Build.box(n, Vector3(0.04, 3.6, h.y * 2.0 - 0.4), inner, Vector3(-h.x + 0.17, 2.0, 0))
	# South (with the door) and east walls: a low part always, the rest hidden from inside.
	_cut = Node3D.new()
	_cut.name = "Cut"
	n.add_child(_cut)
	for seg: Vector2 in [Vector2(-h.x, d0), Vector2(d1, h.x)]:
		var w := seg.y - seg.x
		var cx := (seg.x + seg.y) * 0.5
		Build.box(n, Vector3(w, 0.8, 0.3), _panel, Vector3(cx, 0.4, h.y))
		Build.box(n, Vector3(w, 0.08, 0.34), _hazard, Vector3(cx, 0.82, h.y))
		Build.box(_cut, Vector3(w, 3.2, 0.3), _panel, Vector3(cx, 2.4, h.y))
		Build.static_box(n, Vector3(w, 5.0, 0.4), Vector3(cx, 2.5, h.y))
	Build.box(_cut, Vector3(d1 - d0, 1.0, 0.3), _panel, Vector3(Chapter4.FOUNDRY_DOOR.x, 3.5, h.y))
	Build.box(n, Vector3(0.3, 0.8, h.y * 2.0), _panel, Vector3(h.x, 0.4, 0))
	Build.box(n, Vector3(0.34, 0.08, h.y * 2.0), _hazard, Vector3(h.x, 0.82, 0))
	Build.box(_cut, Vector3(0.3, 3.2, h.y * 2.0), _panel, Vector3(h.x, 2.4, 0))
	for k in 9:
		var x := -h.x + 0.6 + k * (h.x * 2.0 - 1.2) / 8.0
		if x > d0 - 0.1 and x < d1 + 0.1:
			continue
		Build.box(_cut, Vector3(0.14, 3.2, 0.1), _steel, Vector3(x, 2.4, h.y + 0.17))
	Build.box(_cut, Vector3(h.x * 2.0 + 0.2, 0.25, h.y * 2.0 + 0.2), _steel, Vector3(0, 4.1, 0))
	var front := Build.label3d(_cut, "FOUNDRY", Vector3(-h.x * 0.45, 2.7, h.y + 0.17), 72, Color(0.95, 0.55, 0.2), 0.01)
	front.outline_size = 2
	var east := Build.label3d(_cut, "F-1", Vector3(h.x + 0.17, 2.7, 0.0), 72, Color(0.15, 0.15, 0.16), 0.012)
	east.outline_size = 0
	east.rotation_degrees = Vector3(0, 90, 0)
	Build.static_box(n, Vector3(h.x * 2.0, 5.0, 0.4), Vector3(0, 2.5, -h.y))
	Build.static_box(n, Vector3(0.4, 5.0, h.y * 2.0), Vector3(-h.x, 2.5, 0))
	Build.static_box(n, Vector3(0.4, 5.0, h.y * 2.0), Vector3(h.x, 2.5, 0))
	# Door frame and the roll-up door, open.
	for x in [d0, d1]:
		Build.box(n, Vector3(0.16, 3.2, 0.34), _dark, Vector3(x, 1.6, h.y))
	Build.cyl(_cut, 0.2, 0.2, d1 - d0 - 0.2, _steel, Vector3(Chapter4.FOUNDRY_DOOR.x, 3.0, h.y - 0.1), Vector3(0, 0, 90), 12)
	Build.box(n, Vector3(d1 - d0 - 0.2, 0.02, 0.3), _hazard, Vector3(Chapter4.FOUNDRY_DOOR.x, 0.07, h.y - 0.05))

	# Induction furnace on a brick plinth: coils, crucible glow, lid, pouring lip toward the
	# casting table; hood and a stack up through the roof.
	var fp := lp(Chapter4.L_FURNACE)
	Build.box(n, Vector3(2.2, 0.5, 2.2), brick, fp + Vector3(0, 0.25, 0))
	Build.box(n, Vector3(2.3, 0.06, 2.3), _hazard, fp + Vector3(0, 0.52, 0))
	Build.cyl(n, 0.8, 0.9, 1.5, Mats.solid(Color(0.35, 0.36, 0.38), 0.5, 0.5), fp + Vector3(0, 1.3, 0), Vector3.ZERO, 22)
	for k in 7:
		Build.torus(n, 0.83, 0.95, copper, fp + Vector3(0, 0.7 + k * 0.18, 0))
	Build.cyl(n, 0.85, 0.85, 0.1, _dark, fp + Vector3(0, 2.08, 0), Vector3.ZERO, 22)
	Build.cyl(n, 0.58, 0.58, 0.05, _melt, fp + Vector3(0, 2.12, 0), Vector3.ZERO, 20)
	Build.box(n, Vector3(0.5, 0.12, 0.28), _dark, fp + Vector3(0.95, 2.05, 0), Vector3(0, 0, -12))
	Build.cyl(n, 0.66, 0.66, 0.08, _dark, fp + Vector3(-0.5, 2.4, -0.4), Vector3(28, 0, 20), 20)
	var hood := Mats.solid(Color(0.5, 0.5, 0.52), 0.5, 0.5)
	Build.cyl(n, 0.75, 0.3, 0.5, hood, fp + Vector3(0, 3.3, 0), Vector3.ZERO, 18)
	Build.cyl(n, 0.28, 0.28, 3.6, hood, fp + Vector3(0, 5.3, 0), Vector3.ZERO, 12)
	Build.cyl(n, 0.36, 0.36, 0.2, _dark, fp + Vector3(0, 7.1, 0), Vector3.ZERO, 12)
	Build.static_box(n, Vector3(2.2, 2.2, 2.2), fp + Vector3(0, 1.1, 0))
	_smoke = Build.dust_particles(30, Vector3(0.15, 0.1, 0.15), Color(0.55, 0.52, 0.5, 0.45), 1.2, 0.3)
	_smoke.position = fp + Vector3(0, 7.3, 0)
	_smoke.direction = Vector3(0.3, 1, 0)
	_smoke.emitting = false
	n.add_child(_smoke)
	# Control console against the north wall, fed by a power trunk.
	var con := lp(Vector2(3.4, -h.y + 0.6))
	Build.segment(n, lp(Vector2(-h.x + 0.3, -h.y + 0.3), 0.3), fp + Vector3(-0.9, 0.3, -0.9), 0.08, _dark)
	Build.segment(n, fp + Vector3(0.9, 0.3, -0.9), con + Vector3(-0.6, 0.3, 0), 0.08, _dark)
	Build.box(n, Vector3(1.3, 1.0, 0.5), _dark, con + Vector3(0, 0.5, 0))
	Build.box(n, Vector3(1.3, 0.06, 0.55), _steel, con + Vector3(0, 1.02, 0.05), Vector3(-20, 0, 0))
	_screen.emission_energy_multiplier = 1.4
	Build.box(n, Vector3(0.7, 0.35, 0.03), _screen, con + Vector3(-0.15, 1.3, -0.12), Vector3(-15, 0, 0))
	for k in 4:
		Build.box(n, Vector3(0.08, 0.04, 0.08), Mats.emissive(Color(1.0, 0.4, 0.2) if k == 0 else Color(0.3, 0.8, 1.0), 1.0),
			con + Vector3(0.35 + (k % 2) * 0.14, 1.08, 0.05 + int(k / 2.0) * 0.12))
	Build.label3d(n, "FURNACE CONTROL", con + Vector3(0, 1.75, -0.1), 18, Color(0.7, 1.0, 0.8), 0.005, true)
	Build.static_box(n, Vector3(1.3, 1.1, 0.6), con + Vector3(0, 0.55, 0))
	# Gantry crane over the furnace and the casting table, with the ladle on its hook.
	var cp := lp(Chapter4.L_CASTING)
	var cz := (fp.z + cp.z) * 0.5
	for x in [fp.x - 1.3, cp.x + 1.2]:
		for s2: float in [-1.0, 1.0]:
			Build.box(n, Vector3(0.18, 3.6, 0.18), _hazard, Vector3(x, 1.8, cz + 1.4 * s2))
		Build.box(n, Vector3(0.2, 0.2, 3.0), _hazard, Vector3(x, 3.6, cz))
	Build.box(n, Vector3(cp.x - fp.x + 2.5, 0.24, 0.24), _hazard, Vector3((fp.x + cp.x) * 0.5 - 0.05, 3.5, cz))
	_hoist = Node3D.new()
	_hoist.position = Vector3(fp.x + 1.4, 3.3, cz)
	n.add_child(_hoist)
	Build.box(_hoist, Vector3(0.4, 0.3, 0.4), _dark, Vector3.ZERO)
	Build.segment(_hoist, Vector3(0, -0.1, 0), Vector3(0, -1.0, 0), 0.02, _dark)
	Build.cyl(_hoist, 0.28, 0.22, 0.4, Mats.solid(Color(0.3, 0.3, 0.32), 0.5, 0.5), Vector3(0, -1.25, 0), Vector3.ZERO, 14)
	Build.torus(_hoist, 0.27, 0.32, _dark, Vector3(0, -1.06, 0))
	# Casting table (the mould on it is in the stock group).
	Build.box(n, Vector3(1.8, 0.12, 1.3), _steel, cp + Vector3(0, 0.84, 0))
	Build.box(n, Vector3(1.6, 0.04, 1.1), Mats.solid(Color(0.4, 0.38, 0.36), 0.6), cp + Vector3(0, 0.91, 0))
	for x in [-0.8, 0.8]:
		for z in [-0.55, 0.55]:
			Build.box(n, Vector3(0.1, 0.8, 0.1), _dark, cp + Vector3(x, 0.4, z))
	Build.static_box(n, Vector3(1.8, 1.0, 1.3), cp + Vector3(0, 0.5, 0))
	# Mould rack against the west wall.
	var mr := lp(Chapter4.L_MOULDS)
	for tier in 3:
		Build.box(n, Vector3(0.8, 0.05, 1.8), _steel, mr + Vector3(0, 0.35 + tier * 0.6, 0))
	for z in [-0.88, 0.88]:
		for x in [-0.36, 0.36]:
			Build.box(n, Vector3(0.05, 1.7, 0.05), _steel, mr + Vector3(x, 0.85, z))
	for z in [-0.4, 0.4]:
		Build.box(n, Vector3(0.6, 0.14, 0.18), _dark, mr + Vector3(0, 0.45, z))
	Build.cyl(n, 0.32, 0.32, 0.3, _dark, mr + Vector3(0, 1.12, 0), Vector3.ZERO, 16)
	Build.box(n, Vector3(0.6, 0.08, 1.2), _dark, mr + Vector3(0, 1.62, 0))
	Build.label3d(n, "MOULDS", mr + Vector3(0.45, 2.0, 0), 20, Color(1.0, 0.85, 0.5), 0.005, true)
	Build.static_box(n, Vector3(0.9, 1.8, 1.9), mr + Vector3(0, 0.9, 0))
	# Quench tank, east side.
	var qt := lp(Vector2(3.8, -0.9))
	Build.cyl(n, 0.55, 0.55, 0.8, Mats.solid(Color(0.3, 0.35, 0.38), 0.5, 0.5), qt + Vector3(0, 0.4, 0), Vector3.ZERO, 18)
	Build.cyl(n, 0.5, 0.5, 0.02, Mats.glass(Color(0.4, 0.6, 0.7), 0.6), qt + Vector3(0, 0.78, 0), Vector3.ZERO, 18)
	Build.static_box(n, Vector3(1.1, 0.9, 1.1), qt + Vector3(0, 0.45, 0))
	Build.label3d(n, "QUENCH", qt + Vector3(0, 1.1, 0), 18, Color(0.7, 0.9, 1.0), 0.005, true)
	# Store along the south side: ingot pallet, beam rack; plate stand and drum cradle east.
	Build.box(n, Vector3(1.4, 0.12, 1.0), Mats.solid(Color(0.5, 0.4, 0.28), 0.85), lp(_INGOTS, 0.06))
	for x in [-0.8, 0.8]:
		Build.box(n, Vector3(0.08, 0.9, 0.08), _steel, lp(_BEAMS, 0.45) + Vector3(x, 0, 0))
	Build.box(n, Vector3(1.9, 0.06, 0.5), _steel, lp(_BEAMS, 0.3))
	Build.box(n, Vector3(1.0, 0.08, 0.8), _steel, lp(_PLATES, 0.04))
	for z in [-0.66, 0.66]:
		Build.box(n, Vector3(0.2, 0.5, 0.12), _dark, lp(_DRUM, 0.25) + Vector3(0, 0, z))
	for q: Vector2 in [_INGOTS, _PLATES]:
		Build.static_box(n, Vector3(1.2, 0.6, 0.9), lp(q, 0.3))
	Build.static_box(n, Vector3(2.0, 1.0, 0.6), lp(_BEAMS, 0.5))
	Build.static_box(n, Vector3(0.8, 1.2, 1.6), lp(_DRUM, 0.6))
	# Ore hopper outside the east wall: a funnel on legs with a chute through the wall.
	var hp := lp(Chapter4.L_HOPPER)
	for sx: float in [-0.6, 0.6]:
		for sz: float in [-0.6, 0.6]:
			Build.box(n, Vector3(0.12, 1.4, 0.12), _dark, hp + Vector3(sx, 0.7, sz))
	Build.cyl(n, 0.95, 0.35, 0.9, _hazard, hp + Vector3(0, 1.85, 0), Vector3.ZERO, 4)
	Build.segment(n, hp + Vector3(0, 1.4, 0), hp + Vector3(-1.4, 1.0, 0), 0.22, _steel)
	Build.label3d(n, "ORE", hp + Vector3(0, 2.6, 0.0), 26, Color(1.0, 0.75, 0.5), 0.006, true)
	Build.static_box(n, Vector3(1.4, 2.3, 1.4), hp + Vector3(0, 1.15, 0))
	Interactable.make(n, "foundry_hopper", "Foundry hopper", hp + Vector3(0, 0, 1.4), 1.8,
		"Ore hopper on the foundry's east wall. R-2 tips ore in here straight from the chute.")
	# Lights.
	_room_light = Build.omni(n, Vector3(0, 3.6, 0), Color(1.0, 0.92, 0.8), 0.5, 10.0)
	_heat_light = Build.omni(n, fp + Vector3(0.6, 2.8, 0.8), Color(1.0, 0.5, 0.2), 0.0, 7.0)
	_sparks = Build.dust_particles(60, Vector3(0.5, 0.1, 0.5), Color(1.0, 0.7, 0.3, 0.9), 1.4, 0.035)
	_sparks.position = fp + Vector3(0, 2.2, 0)
	_sparks.direction = Vector3(0, 1, 0)
	_sparks.emitting = false
	n.add_child(_sparks)
	Interactable.make(n, "furnace", "Induction furnace", fp + Vector3(0, 0, 1.5), 1.3,
		"Induction furnace fed from the ship's reactor. Two ore in, one ingot out.")
	Interactable.make(n, "casting", "Casting table", cp + Vector3(0, 0, 1.1), 1.1,
		"Casting table under the crane. The mould on it decides what comes out.")
	Interactable.make(n, "moulds", "Mould rack", mr + Vector3(0.95, 0, 0.0), 1.0,
		"Moulds for beams, a cutter drum and plates.")


const _INGOTS := Vector2(-2.9, 2.7)
const _BEAMS := Vector2(-0.6, 2.8)
const _PLATES := Vector2(3.8, 2.6)
const _DRUM := Vector2(3.8, 0.9)


func _build_stock(n: Node3D) -> void:
	var cp := lp(Chapter4.L_CASTING, 0.93)
	match str(Chapter4.m()["mould"]):
		"beams":
			for z in [-0.15, 0.15]:
				Build.box(n, Vector3(0.9, 0.12, 0.14), _dark, cp + Vector3(0, 0.06, z))
				Build.box(n, Vector3(0.84, 0.02, 0.08), _mould_glow, cp + Vector3(0, 0.12, z))
		"drum":
			Build.cyl(n, 0.32, 0.32, 0.2, _dark, cp + Vector3(0, 0.1, 0), Vector3.ZERO, 16)
			Build.cyl(n, 0.26, 0.26, 0.02, _mould_glow, cp + Vector3(0, 0.21, 0), Vector3.ZERO, 16)
		"plates":
			Build.box(n, Vector3(0.8, 0.08, 0.6), _dark, cp + Vector3(0, 0.04, 0))
			Build.box(n, Vector3(0.72, 0.02, 0.52), _mould_glow, cp + Vector3(0, 0.09, 0))
	for i in mini(Works.inv("ferrolite"), 12):
		var ip := lp(_INGOTS) + Vector3(-0.45 + (i % 4) * 0.3, 0.17 + int(i / 4.0) * 0.1, -0.2 + (int(i / 4.0) % 2) * 0.2)
		Build.box(n, Vector3(0.26, 0.09, 0.14), _ferro, ip)
		Build.box(n, Vector3(0.26, 0.01, 0.14), _ferro_edge, ip + Vector3(0, 0.05, 0))
	for i in mini(Works.inv("beam"), 6):
		Build.box(n, Vector3(1.8, 0.12, 0.12), _ferro, lp(_BEAMS) + Vector3(0, 0.39 + int(i / 3.0) * 0.13, -0.16 + (i % 3) * 0.16))
	for i in mini(Works.inv("plate"), 8):
		Build.box(n, Vector3(0.9, 0.03, 0.7), _ferro, lp(_PLATES) + Vector3(0, 0.1 + i * 0.035, 0))
	if Works.inv("cutter_drum") > 0:
		var d := Node3D.new()
		d.position = lp(_DRUM, 0.75)
		n.add_child(d)
		Build.cyl(d, 0.45, 0.45, 1.3, _ferro, Vector3.ZERO, Vector3(90, 0, 0), 14)
		for k in 8:
			var a := TAU * k / 8.0
			Build.box(d, Vector3(0.1, 0.16, 0.08), _ferro_edge, Vector3(cos(a) * 0.5, sin(a) * 0.5, 0), Vector3(0, 0, rad_to_deg(a)))
	# Ore heaped in the hopper.
	var hp := lp(Chapter4.L_HOPPER)
	for i in mini(Works.inv("ore"), 16):
		var a := TAU * i / 7.0
		var r := 0.25 + 0.3 * float(i % 3) / 2.0
		Build.sphere(n, 0.13, _ferro, hp + Vector3(cos(a) * r, 2.15 + int(i / 7.0) * 0.1, sin(a) * r), Vector3(1.2, 0.8, 1.0), 6)


# --------------------------------------------------------------- effects

func _burst(pos: Vector3, c: Color, count := 30, box := Vector3(0.3, 0.2, 0.3)) -> void:
	if Settings.reduced_motion:
		return
	var p := Build.dust_particles(count, box, c, 2.0, 0.08)
	p.position = pos
	p.one_shot = true
	p.emitting = true
	add_child(p)
	var tw := p.create_tween()
	tw.tween_interval(2.5)
	tw.tween_callback(p.queue_free)
