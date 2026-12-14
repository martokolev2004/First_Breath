class_name Ch2Props
extends Node3D
## Everything Chapter 2 adds to Ship Valley. Mirrors GameState / Works every frame:
## cheap per-frame updates (robot, water level, towed crate) plus small groups that
## are rebuilt only when their part of the state changes. A reload therefore shows
## exactly what the save holds, including half-laid pipes and half-dug basins.

var player: Explorer
var robot: HeavyRobot
var _robot_it: Interactable
var _pad_lamp: StandardMaterial3D
var _groups: Dictionary = {}  # name -> {"node": Node3D, "sig": String}
var _lake: MeshInstance3D
var _lake_mat: ShaderMaterial
var _wet: MeshInstance3D
var _wet_r := -1.0
var _outlet: CPUParticles3D
var _tow_node: Node3D
var _tow_line: MeshInstance3D
var _tow_id := ""
var _tow_dust: CPUParticles3D
var _switch_label: Label3D
var _switch_lamp: StandardMaterial3D
var _switch_lever: Node3D  # throws up when the pump runs, down when it stops
var _gauge_label: Label3D
var _carry: Node3D
var _t := 0.0
var _robot_pos := Vector3.ZERO
var _robot_init := false
## Driving through the garage door (storm shelter, MX-3 lift): 0..1 along pad → door → bay.
var _gar_was := -1
var _gar_t := 1.0
var _gar_dir := 0
var _spot_it: Interactable
var _lay: Node3D
var _lay_key := ""
var _pipe_stack: Node3D
var _weld := Mats.emissive(Color(1.0, 0.75, 0.35), 2.5)

var _orange: StandardMaterial3D
var _steel: StandardMaterial3D
var _dark: StandardMaterial3D
var _pipe: StandardMaterial3D
var _ghost: StandardMaterial3D
var _ghost_bad: StandardMaterial3D
var _crate_mat: StandardMaterial3D


const WATER_SHADER := """
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_opaque, specular_schlick_ggx;
uniform vec4 deep : source_color = vec4(0.04, 0.17, 0.24, 1.0);
uniform vec4 shallow : source_color = vec4(0.22, 0.47, 0.47, 1.0);
uniform vec4 silt : source_color = vec4(0.52, 0.47, 0.38, 1.0);
uniform vec4 sky : source_color = vec4(0.86, 0.68, 0.52, 1.0);
uniform float calm = 1.0;
varying float rr;
varying vec3 wpos;
float waves(vec2 p, float t) {
	return sin(p.x * 1.1 + t * 0.9) * 0.45 + sin(p.y * 1.5 - t * 0.7) * 0.35
		+ sin((p.x + p.y) * 2.7 + t * 1.6) * 0.18 + sin((p.x - p.y) * 4.1 - t * 2.1) * 0.08;
}
void vertex() {
	rr = length(VERTEX.xz);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float r = clamp(rr, 0.0, 1.0);
	vec2 p = wpos.xz;
	float t = TIME * calm;
	float e = 0.08;
	float hx = waves(p + vec2(e, 0.0), t) - waves(p - vec2(e, 0.0), t);
	float hz = waves(p + vec2(0.0, e), t) - waves(p - vec2(0.0, e), t);
	vec3 wn = normalize(vec3(-hx * 0.35, 1.0, -hz * 0.35));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	float depth = 1.0 - smoothstep(0.3, 1.0, r);
	vec3 col = mix(shallow.rgb, deep.rgb, depth);
	col = mix(silt.rgb, col, 1.0 - smoothstep(0.86, 1.0, r));
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	col = mix(col, sky.rgb, fres * 0.45);
	float n = 0.5 + 0.5 * sin(p.x * 6.0 + t * 1.8) * sin(p.y * 5.3 - t * 1.4);
	float band = smoothstep(0.93, 0.965, r) * (1.0 - smoothstep(0.97, 0.995, r));
	col = mix(col, vec3(0.9, 0.88, 0.82), band * (0.15 + 0.3 * n));
	ALBEDO = col;
	ROUGHNESS = 0.05;
	METALLIC = 0.0;
	SPECULAR = 0.7;
	ALPHA = mix(0.93, 0.5, smoothstep(0.75, 1.0, r)) * (1.0 - smoothstep(0.975, 1.0, r));
}
"""


func _ready() -> void:
	name = "Ch2Props"
	_orange = Mats.solid(Color(1.0, 0.5, 0.12), 0.6)
	_steel = Mats.solid(Color(0.58, 0.58, 0.6), 0.4, 0.6)
	_dark = Mats.solid(Color(0.12, 0.11, 0.11), 0.9)
	_pipe = Mats.solid(Color(0.78, 0.76, 0.7), 0.45, 0.3)
	_ghost = Mats.beam(Color(0.45, 0.95, 1.0), 0.35)
	_ghost_bad = Mats.beam(Color(1.0, 0.35, 0.25), 0.4)
	_crate_mat = Mats.solid(Color(0.86, 0.84, 0.78), 0.6, 0.1)
	# Heavy unit and its parking pad.
	var home := Chapter2.ground(WorldLayout.HEAVY_HOME)
	var pad := Node3D.new()
	pad.position = home
	add_child(pad)
	Build.box(pad, Vector3(5.0, 0.08, 6.0), Mats.solid(Color(0.3, 0.29, 0.28), 0.8), Vector3(0, 0.04, 0))
	for z in [-2.6, 2.6]:
		Build.box(pad, Vector3(5.0, 0.09, 0.25), Mats.solid(Color(0.9, 0.7, 0.15), 0.7), Vector3(0, 0.05, z))
	_pad_lamp = Mats.emissive(Color(0.3, 1.0, 0.6), 0.0)
	Build.box(pad, Vector3(0.4, 0.9, 0.4), _steel, Vector3(2.8, 0.45, 2.6))
	Build.box(pad, Vector3(0.3, 0.12, 0.3), _pad_lamp, Vector3(2.8, 0.95, 2.6))
	var to_ship := Vector3(-13.0, 0.05, 1.5) - home
	Build.segment(self, home + Vector3(2.8, 0.06, 2.6), home + to_ship + Vector3(0, 0.0, 0), 0.05, _dark).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	robot = HeavyRobot.new()
	robot.name = "HeavyRobot"
	add_child(robot)
	_robot_it = Interactable.make(robot, "heavy_robot", "Heavy unit " + Mission.HEAVY_SERIAL, Vector3(0, 0, 0), 3.4,
		"Heavy industrial unit %s. Treads, drill arm, dozer blade, stabilizers." % Mission.HEAVY_SERIAL)
	_robot_it.focus_bias = 2.5
	# Solid body: E-1 cannot drive through the heavy unit.
	Build.static_box(robot, Vector3(2.8, 2.6, 4.3), Vector3(0, 1.3, 0.1))
	# Lake.
	_lake_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = WATER_SHADER
	_lake_mat.shader = sh
	_lake_mat.set_shader_parameter("calm", 1.0 if not Settings.reduced_motion else 0.25)
	_lake = Build.mesh_instance(self, _water_disc(), _lake_mat, Chapter2.ground(WorldLayout.basin_site()))
	_lake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lake.visible = false
	_outlet = Build.dust_particles(50 if not Settings.reduced_motion else 20, Vector3(0.2, 0.1, 0.2), Color(0.6, 0.8, 0.95, 0.8), 1.5, 0.12)
	_outlet.direction = Vector3(0, 0.6, 0)
	_outlet.gravity = Vector3(0, -6, 0)
	_outlet.emitting = false
	add_child(_outlet)
	# Candidate bore site: follows the explorer inside the prospect zone.
	_spot_it = Interactable.make(self, "bore_spot", "Bore site", Vector3.ZERO, 2.0,
		"Possible bore site. The moisture index rises toward whatever lies underneath.")
	_spot_it.focus_bias = 0.8
	_spot_it.visible = false
	# Pipe being laid right now (grows behind the heavy unit) and the pipe stack it carries.
	_lay = Node3D.new()
	add_child(_lay)
	_pipe_stack = Node3D.new()
	_pipe_stack.position = Vector3(0, 2.38, -0.55)
	robot.add_child(_pipe_stack)
	for k in 5:
		var row := int(k / 3)
		var pipe := Build.cyl(_pipe_stack, 0.16, 0.16, 2.4, _pipe, Vector3(0, 0.3 * row, (k % 3 - 1) * 0.34 + (0.17 if row == 1 else 0.0)), Vector3(0, 0, 90), 10)
		pipe.name = "Pipe%d" % k
	for sx: float in [-0.95, 0.95]:
		Build.box(_pipe_stack, Vector3(0.08, 0.6, 1.15), _orange, Vector3(sx, 0.12, 0))
	_pipe_stack.visible = false
	_sync_all(true)


func setup(p: Explorer) -> void:
	player = p
	_update_carry()


# --------------------------------------------------------------- per frame

func _process(delta: float) -> void:
	_t += delta
	if not GameState.active:
		return
	_update_robot(delta)
	_update_spot()
	_update_water()
	_update_tow()
	_update_laying()
	_sync_all(false)


func _activity() -> String:
	var r := Works.robot()
	if not bool(r["awake"]):
		return "idle"
	var j := Works.robot_job()
	if j.is_empty():
		return "recharge" if str(r["state"]) == "charging" else ("travel" if str(r["state"]) == "returning" else "idle")
	var st := str(j["state"])
	if st in ["traveling", "queued"]:
		return "travel"
	if st == "recharging":
		return "recharge"
	var ph := str(r["phase"])
	match str(j["kind"]):
		"drill_test":
			if ph.begins_with("Stabil"):
				return "stabilize"
			if ph.begins_with("Drill"):
				return "drill"
			if ph.begins_with("Handling"):
				return "sample"
			return "cool"
		"probe":
			return "stabilize" if ph.begins_with("Repos") else "drill"
		"excavate_basin":
			return "dig"
		"clear_rockfall":
			return "drill" if ph.begins_with("Breaking") else "haul"
		"install_pipe":
			return "lay" if ph.begins_with("Laying") else "haul"
		"salvage_pod":
			return "drill" if ph.begins_with("Cutting") else "haul"
		"build_headframe":
			return "drill" if ph.begins_with("Setting") else "build"
		"foundry_pad":
			return "dig" if ph.begins_with("Levelling") else "build"
		"foundry_hookup":
			return "build" if ph.begins_with("Bolting") else "lay"
		"dig_pit":
			if ph.begins_with("Digging"):
				return "dig"
			return "build" if ph.begins_with("Setting") else "haul"
		"build_bridge":
			return "lay" if ph.begins_with("Laying") else "build"
		"cut_channel":
			if ph.begins_with("Cutting"):
				return "dig"
			return "lay" if ph.begins_with("Lining") else "build"
	return "idle"


## The heavy unit is on its way through the garage door (the exterior opens the shutter).
func garage_busy() -> bool:
	return _gar_t < 1.0


## A point and heading along a polyline at fraction u (0..1 of its length).
static func along(pts: Array, u: float) -> Array:
	var total := 0.0
	for i in range(1, pts.size()):
		total += (pts[i - 1] as Vector2).distance_to(pts[i])
	var d := clampf(u, 0.0, 1.0) * total
	for i in range(1, pts.size()):
		var a: Vector2 = pts[i - 1]
		var b: Vector2 = pts[i]
		var l := a.distance_to(b)
		if d <= l or i == pts.size() - 1:
			return [a.lerp(b, clampf(d / maxf(l, 0.001), 0.0, 1.0)), (b - a).normalized()]
		d -= l
	return [pts[0], Vector2.UP]


func _update_robot(delta: float) -> void:
	var r := Works.robot()
	var inside := 1 if Works.in_garage() else 0
	if bool(r["awake"]) and _gar_was != -1 and inside != _gar_was and not Settings.reduced_motion:
		_gar_t = 0.0
		_gar_dir = 1 if inside == 1 else -1
	_gar_was = inside
	if _gar_t < 1.0:
		_gar_t = minf(_gar_t + delta / 7.0, 1.0)
		var pts := [WorldLayout.HEAVY_HOME, WorldLayout.GARAGE_FRONT, WorldLayout.GARAGE_IN]
		var u := _gar_t if _gar_dir > 0 else 1.0 - _gar_t
		# Ease at both ends so it pulls away and rolls to a stop.
		u = u * u * (3.0 - 2.0 * u)
		var at: Array = along(pts, u)
		var q: Vector2 = at[0]
		var dir: Vector2 = at[1] * float(_gar_dir)
		robot.visible = true
		_robot_it.visible = false
		var yv := Chapter2.ground(q).y if not Works.in_ship(q, -0.3) else 0.12
		robot.position = Vector3(q.x, yv, q.y)
		robot.rotation.y = lerp_angle(robot.rotation.y, atan2(-dir.x, -dir.y), 1.0 - exp(-delta * 5.0))
		robot.set_activity("travel")
		robot.set_awake(true)
		_robot_pos = robot.position
		if _gar_t >= 1.0 and _gar_dir < 0:
			_robot_init = true
		return
	var awake := bool(r["awake"]) and inside == 0
	robot.visible = awake
	_robot_it.visible = awake
	if not awake:
		return
	var target := Chapter2.ground(Works.robot_pos(), Chapter5.deck_lift(Works.robot_pos()))
	if not _robot_init:
		_robot_pos = target
		_robot_init = true
	_robot_pos = _robot_pos.lerp(target, 1.0 - exp(-delta * 6.0))
	if _robot_pos.distance_to(target) > 8.0:
		_robot_pos = target
	robot.position = _robot_pos
	robot.rotation.y = lerp_angle(robot.rotation.y, float(r["yaw"]), 1.0 - exp(-delta * 4.0))
	robot.set_activity(_activity())
	var j := Works.robot_job()
	if not j.is_empty() and str(j["state"]) in ["working", "cooling"]:
		var ph := Works.phases(j)
		var pi := int(j["phase"])
		if pi < ph.size():
			robot.set_progress(float(j["t"]) / maxf(float(ph[pi][1]), 0.01))
	robot.set_drill_head(bool(r["drill"]))
	robot.set_awake(true)
	var charging := str(r["state"]) in ["charging", "recharging"] and Works.robot_pos().distance_to(WorldLayout.HEAVY_HOME) < 0.5
	_pad_lamp.emission_energy_multiplier = (1.2 + 0.6 * sin(_t * 4.0)) if charging else 0.4


func _update_laying() -> void:
	var j := Works.robot_job()
	var installing := not j.is_empty() and str(j["kind"]) == "install_pipe"
	var left := 0
	if installing:
		left = int(j.get("segments", 1)) - int(Works.w()["route"]["laid"])
	_pipe_stack.visible = installing and left > 0
	for k in 5:
		var pipe := _pipe_stack.get_node_or_null("Pipe%d" % k)
		if pipe != null:
			pipe.visible = k < mini(left + 1, 5)
	var lp := Works.laying_progress()
	var key := "" if lp.is_empty() else "%d:%d" % [int(lp["seg"]), int(float(lp["t"]) * 40.0)]
	if key == _lay_key:
		return
	_lay_key = key
	for c in _lay.get_children():
		c.queue_free()
	if lp.is_empty():
		return
	var pts := Works.route_points(Works.w()["route"]["draft"])
	var seg := int(lp["seg"])
	if seg + 1 >= pts.size():
		return
	var a := pts[seg]
	var b := a.lerp(pts[seg + 1], float(lp["t"]))
	var steps := maxi(int(a.distance_to(b) / 2.0), 1)
	for k in steps:
		var p0 := Chapter2.ground(a.lerp(b, float(k) / steps), 0.22)
		var p1 := Chapter2.ground(a.lerp(b, float(k + 1) / steps), 0.22)
		Build.segment(_lay, p0, p1, 0.16, _pipe)
		_pipe_body(_lay, p0, p1)
	# Fresh joint at the working end: a bright weld collar.
	Build.sphere(_lay, 0.22, _weld, Chapter2.ground(b, 0.22), Vector3(1, 1, 1), 8)


func _update_spot() -> void:
	if player == null or not is_instance_valid(player):
		Chapter2.spot = Vector2.INF
		_spot_it.visible = false
		return
	var fwd := -player.global_basis.z
	var p := Vector2(player.global_position.x + fwd.x * 1.2, player.global_position.z + fwd.z * 1.2)
	Chapter2.spot = p
	var show := GameState.has_flag(Chapter2.AWAKE) and Chapter2.bores_planted() < Chapter2.BORES and WorldLayout.in_prospect(p)
	_spot_it.visible = show
	if show:
		_spot_it.global_position = Chapter2.ground(p)


static func _shore_radius(level: float) -> float:
	var target := clampf(level / 2.4, 0.0, 1.0)
	var lo := 0.0
	var hi := 17.0
	for i in 20:
		var mid := (lo + hi) * 0.5
		if smoothstep(0.0, 17.0, mid) < target:
			lo = mid
		else:
			hi = mid
	return maxf(lo, 1.0)


func _update_water() -> void:
	var lake := Works.lake()
	_lake.visible = lake > 0.5
	var base := Terrain.height(WorldLayout.basin_site().x, WorldLayout.basin_site().y)
	var level := (Works.lake_level() - base) if lake > 0.5 else 0.08
	_lake.position.y = base + level
	# The basin floor rises 2.4 m over 17 m (smoothstep): the shoreline is where the
	# floor meets the water level. Slightly larger so the edge tucks into the slope.
	var r := _shore_radius(level) + 0.6
	_lake.scale = Vector3(r, 1.0, r)
	var shore := _shore_radius(level) if lake > 0.5 else 0.0
	if absf(shore - _wet_r) > 0.25:
		_wet_r = shore
		_rebuild_wet(shore)
	var wt: Dictionary = Works.w()["water"]
	_outlet.emitting = float(wt["flow"]) > 0.1
	if _switch_label != null:
		var st := str(Works.water_status()["state"])
		var txt := "PUMP OFF"
		var col := Color(1.0, 0.8, 0.3)
		match st:
			"running":
				txt = "PUMP RUNNING"
				col = Color(0.4, 1.0, 0.6)
			"low":
				txt = "PUMP RUNNING\nLOW PRODUCTION"
				col = Color(1.0, 0.85, 0.3)
			"clog":
				txt = "STOPPED\nSTRAINER CLOGGED"
				col = Color(1.0, 0.35, 0.25)
			"power":
				txt = "STOPPED\nPOWER TRIPPED"
				col = Color(1.0, 0.35, 0.25)
			"disconnected":
				txt = "PIPE DISCONNECTED"
				col = Color(1.0, 0.35, 0.25)
		_switch_label.text = txt
		var want := -50.0 if Works.pump_on() else 50.0
		_switch_lever.rotation_degrees.x = move_toward(_switch_lever.rotation_degrees.x, want, 400.0 * get_process_delta_time())
		_switch_lamp.albedo_color = col
		_switch_lamp.emission = col
		var urgent := st in ["clog", "power"]
		_switch_lamp.emission_energy_multiplier = (2.0 if (Settings.reduced_flashes or fmod(_t, 0.8) < 0.5) else 0.3) if urgent else 1.2
	if _gauge_label != null:
		_gauge_label.text = "LAKE %d m³\nTARGET %d" % [int(lake), int(Works.LAKE_TARGET)]


func _update_tow() -> void:
	var id := Works.towing()
	if id != _tow_id:
		_tow_id = id
		if _tow_node != null:
			_tow_node.queue_free()
			_tow_node = null
		if _tow_line != null:
			_tow_line.queue_free()
			_tow_line = null
		if id != "" and player != null:
			_tow_node = Node3D.new()
			add_child(_tow_node)
			_crate_model(_tow_node, id)
			_tow_node.global_position = player.global_position - (-player.global_basis.z) * 2.2
			_tow_dust = Build.dust_particles(16, Vector3(0.5, 0.05, 0.3), Color(0.72, 0.56, 0.42, 0.55), 0.5, 0.35)
			_tow_dust.position = Vector3(0, 0.05, 0)
			_tow_dust.emitting = false
			_tow_node.add_child(_tow_dust)
	if _tow_node == null or player == null:
		return
	var back := player.global_position + player.global_basis.z * 2.1
	var p := _tow_node.global_position
	var to := Vector3(back.x, 0, back.z)
	var cur := Vector3(p.x, 0, p.z)
	var d := cur.distance_to(Vector3(player.global_position.x, 0, player.global_position.z))
	if d > 2.1:
		cur = cur.lerp(to, 0.15)
	var g := Terrain.height(cur.x, cur.z)
	_tow_node.global_position = Vector3(cur.x, g, cur.z)
	var look := player.global_position - _tow_node.global_position
	look.y = 0
	if look.length() > 0.1:
		_tow_node.rotation.y = atan2(look.x, look.z)
	# The crate scrapes and rocks as it is dragged.
	var dragging := player.moving_speed > 0.2
	_tow_dust.emitting = dragging
	var rock := sin(_t * 9.0) * 0.06 if dragging and not Settings.reduced_motion else 0.0
	_tow_node.rotation.x = -0.12 + rock * 0.5 if dragging else 0.0
	_tow_node.rotation.z = rock
	if _tow_line != null:
		_tow_line.queue_free()
	_tow_line = Build.segment(self, _tow_node.global_position + Vector3(0, 0.45, 0), player.global_position + Vector3(0, 0.35, 0), 0.025, _dark)
	_tow_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _update_carry() -> void:
	if player == null:
		return
	var show := Chapter2.carrying_head()
	if show and _carry == null:
		_carry = carried_head(player)
	elif not show and _carry != null:
		_carry.queue_free()
		_carry = null


## Small drill-head model held in front of the explorer (used outside and in the cavity).
static func carried_head(p: Explorer) -> Node3D:
	var n := Node3D.new()
	n.name = "CarriedHead"
	n.position = Vector3(0, 0.75, -0.55)
	p.add_child(n)
	Build.cyl(n, 0.02, 0.2, 0.45, Mats.solid(Color(0.62, 0.62, 0.66), 0.3, 0.8), Vector3.ZERO, Vector3(90, 0, 0), 10)
	Build.sphere(n, 0.05, Mats.emissive(Color(1.0, 0.3, 0.2), 1.6), Vector3(0, 0.15, 0.1), Vector3.ONE, 6)
	return n


# ----------------------------------------------------------- state groups

func _group(gname: String, sig: String, force: bool) -> Node3D:
	var g: Dictionary = _groups.get(gname, {})
	if not force and not g.is_empty() and str(g["sig"]) == sig:
		return null
	if not g.is_empty():
		(g["node"] as Node3D).queue_free()
	var n := Node3D.new()
	n.name = gname
	add_child(n)
	_groups[gname] = {"node": n, "sig": sig}
	return n


func _fl(flag: String) -> String:
	return "1" if GameState.has_flag(flag) else "0"


func _sync_all(force: bool) -> void:
	# Prospect zone stakes.
	var sig := _fl(Chapter2.SITE_TALK) + _fl(Chapter2.HOLLOW)
	var n := _group("zone", sig, force)
	if n != null:
		_build_zone(n)
	# Bore sites, their holes, spoil and core trays (spoil grows while drilling).
	sig = str(Chapter2.bores()) + _fl(Chapter2.DRILL_LOST) + str(Works.w()["bore"])
	var j := Works.robot_job()
	if not j.is_empty() and str(j["kind"]) == "drill_test":
		sig += "p%.1f" % Works.job_progress(j)
	n = _group("bore", sig, force)
	if n != null:
		_build_bores(n)
	# Crates in the field.
	sig = _fl(Chapter2.SITE_TALK) + str(Works.w()["crates"])
	n = _group("crates", sig, force)
	if n != null:
		_build_crates(n)
	# Cavity gap.
	sig = _fl(Chapter2.DRILL_LOST)
	n = _group("gap", sig, force)
	if n != null:
		_build_gap(n)
	# Basin marker and excavation.
	sig = _fl(Chapter2.WATER_TALK) + _fl(Chapter2.BASIN_MARK) + _fl(Chapter2.BASIN_DUG) + str(Works.lake() > 40.0) + str(snappedf(float(Works.w()["basin_progress"]), 0.1))
	n = _group("basin", sig, force)
	if n != null:
		_build_basin(n)
	# Boulders choking the Long Dune's saddle (fewer as the heavy unit breaks them).
	sig = str(Works.w()["cleared"])
	var cj := Works.robot_job()
	if not cj.is_empty() and str(cj["kind"]) == "clear_boulders" and str(cj["state"]) == "working":
		sig += "p%d" % int(Works.job_progress(cj) * 4.0)
	n = _group("saddle", sig, force)
	if n != null:
		_build_saddle(n)
	# Route: draft ghost, laid pipe, pump.
	var rt: Dictionary = Works.w()["route"]
	sig = str(Weather.sand()) + str(rt["draft"]) + str(rt["confirmed"]) + str(rt["laid"]) + str(Works.w()["water"]["pump"]) + _fl(Chapter2.WATER_TALK) + _fl(Chapter2.INSTALLED) + _fl(Chapter2.ROCK_CLEAR)
	n = _group("route", sig, force)
	if n != null:
		_build_route(n)
	_update_carry()


func _stake(parent: Node3D, pos: Vector3, label: String, mat: Material) -> void:
	Build.cyl(parent, 0.05, 0.05, 1.6, _steel, pos + Vector3(0, 0.8, 0), Vector3.ZERO, 6)
	Build.box(parent, Vector3(0.5, 0.3, 0.03), mat, pos + Vector3(0.27, 1.42, 0))
	if label != "":
		Build.label3d(parent, label, pos + Vector3(0, 2.0, 0), 34, Color(1.0, 0.85, 0.55), 0.006, true)


func _build_zone(n: Node3D) -> void:
	if not GameState.has_flag(Chapter2.SITE_TALK) or GameState.has_flag(Chapter2.HOLLOW):
		return
	var c := WorldLayout.PROSPECT_CENTER
	var r := WorldLayout.PROSPECT_RADIUS
	var flag := Mats.solid(Color(1.0, 0.55, 0.15), 0.6)
	var white := Mats.solid(Color(0.92, 0.9, 0.85), 0.6)
	# Dashed ground line and stakes with pennants around the ring.
	var dash := Mats.emissive(Color(1.0, 0.7, 0.3), 0.5)
	for k in 64:
		if k % 2 == 1:
			continue
		var a0 := TAU * k / 64.0
		var a1 := TAU * (k + 1) / 64.0
		var p0 := c + Vector2(cos(a0), sin(a0)) * r
		var p1 := c + Vector2(cos(a1), sin(a1)) * r
		var d := Build.segment(n, Chapter2.ground(p0, 0.05), Chapter2.ground(p1, 0.05), 0.06, dash)
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k in 12:
		var a := TAU * k / 12.0
		var p := Chapter2.ground(c + Vector2(cos(a), sin(a)) * r)
		Build.cyl(n, 0.04, 0.04, 1.3, white, p + Vector3(0, 0.65, 0), Vector3.ZERO, 6)
		Build.box(n, Vector3(0.4, 0.22, 0.02), flag if k % 2 == 0 else white, p + Vector3(0.21, 1.18, 0))
	var sign_pos := Chapter2.ground(c + Vector2(0, r + 1.5))
	Build.label3d(n, "PROSPECT ZONE", sign_pos + Vector3(0, 2.4, 0), 40, Color(1.0, 0.8, 0.5), 0.007, true)
	Build.label3d(n, "choose 3 bore sites", sign_pos + Vector3(0, 1.95, 0), 28, Color(1.0, 0.9, 0.75), 0.007, true)


func _build_bores(n: Node3D) -> void:
	var spoil_mat := Mats.solid(Color(0.48, 0.36, 0.28), 1.0)
	var active := Works.robot_job()
	for i in Chapter2.bores_planted():
		var b: Dictionary = Chapter2.bores()[i]
		var xy := Chapter2.bore_xy(i)
		var p := Chapter2.ground(xy)
		var done := Chapter2.bore_done(i)
		var drilling := not active.is_empty() and str(active["kind"]) == "drill_test" and int(active.get("bore", -1)) == i and str(active["state"]) in ["working", "cooling"]
		var prog := 1.0 if done else (Works.job_progress(active) if drilling else 0.0)
		# Stake with a pennant beside the site (out of the mast's way).
		var stake := p + Vector3(-1.4, 0, 0.4)
		Build.cyl(n, 0.04, 0.04, 1.5, _steel, stake + Vector3(0, 0.75, 0), Vector3.ZERO, 6)
		Build.box(n, Vector3(0.45, 0.26, 0.02), _orange, stake + Vector3(0.24, 1.35, 0))
		var label := "BORE %d · %d%%" % [i + 1, int(b["moist"])]
		if done:
			label = "BORE %d · DRY · echo %d" % [i + 1, int(b["echo"])]
		Build.label3d(n, label, stake + Vector3(0, 1.9, 0), 30, Color(1.0, 0.85, 0.55), 0.006, true)
		if prog <= 0.0:
			var ring := Build.torus(n, 0.55, 0.62, Mats.beam(Color(1.0, 0.7, 0.3), 0.6), p + Vector3(0, 0.06, 0), Vector3.ZERO, Vector3(1, 0.1, 1))
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			# Cuttings spread around the hole as the bit goes deeper.
			var s := clampf(prog, 0.15, 1.0)
			Build.sphere(n, 1.0, spoil_mat, p + Vector3(0.9, -0.05, 0.3), Vector3(1.1 * s, 0.35 * s, 0.9 * s), 10)
			Build.sphere(n, 1.0, spoil_mat, p + Vector3(-0.6, -0.05, -0.5), Vector3(0.7 * s, 0.25 * s, 0.6 * s), 10)
			Build.cyl(n, 0.3, 0.38, 0.06, _dark, p + Vector3(0, 0.02, 0), Vector3.ZERO, 14)
		if done:
			# Casing collar over the hole and a core tray beside it.
			Build.cyl(n, 0.2, 0.2, 0.35, _steel, p + Vector3(0, 0.17, 0), Vector3.ZERO, 12)
			Build.cyl(n, 0.14, 0.14, 0.37, _dark, p + Vector3(0, 0.18, 0), Vector3.ZERO, 12)
			var tray := p + Vector3(1.2, 0, -1.0)
			Build.box(n, Vector3(1.3, 0.16, 0.45), _steel, tray + Vector3(0, 0.08, 0))
			if not bool(b.get("core", false)):
				for k in 3:
					Build.cyl(n, 0.07, 0.07, 0.38, Mats.solid(Color(0.58 - k * 0.05, 0.47, 0.38), 0.95), tray + Vector3(-0.42 + k * 0.42, 0.22, 0), Vector3(0, 0, 90), 8)
		Interactable.make(n, "bore_%d" % (i + 1), "Bore %d" % (i + 1), p + Vector3(1.2, 0, -1.0), 2.2,
			"Bore site %d. Surface moisture index %d.%s" % [i + 1, int(b["moist"]),
				(" Depth 9.2 m, dry. Echo %s (%d)." % [WorldLayout.echo_word(int(b["echo"])), int(b["echo"])]) if done else ""])
	# The probe hole (where the drill head was lost).
	if GameState.has_flag(Chapter2.DRILL_LOST):
		var pb: Array = Works.w()["bore"]
		if pb.size() == 2:
			var pp := Chapter2.ground(Vector2(float(pb[0]), float(pb[1])))
			Build.cyl(n, 0.55, 0.7, 0.08, _dark, pp + Vector3(0, 0.02, 0), Vector3.ZERO, 14)
			Build.sphere(n, 1.0, spoil_mat, pp + Vector3(0.9, -0.05, 0.4), Vector3(0.9, 0.3, 0.8), 10)


func _crate_model(parent: Node3D, id: String) -> void:
	crate_model(parent, id)


static func crate_model(parent: Node3D, id: String) -> void:
	var mat := Mats.solid(Color(0.86, 0.84, 0.78), 0.6, 0.1)
	Build.box(parent, Vector3(1.1, 0.8, 0.8), mat, Vector3(0, 0.4, 0), Vector3(0, 0, 0))
	for x in [-0.56, 0.56]:
		Build.box(parent, Vector3(0.05, 0.82, 0.82), Mats.solid(ShipModel.COPPER, 0.4, 0.5), Vector3(x, 0.4, 0))
	var l := Build.label3d(parent, id.insert(1, "-"), Vector3(0, 0.45, 0.41), 48, Color(0.15, 0.12, 0.1), 0.006)
	l.outline_size = 0
	if id == "C4":
		Build.box(parent, Vector3(0.3, 0.2, 0.02), Mats.emissive(Color(1.0, 0.3, 0.2), 1.0), Vector3(0.3, 0.65, 0.41))


func _build_crates(n: Node3D) -> void:
	build_field_crates(n, GameState.has_flag(Chapter2.SITE_TALK))


## The cargo crates thrown clear in the landing, where they came to rest: half dug in,
## tilted, each at the end of a skid furrow from the ship. Towable once the ship has
## said what it needs (towable), otherwise only scanned.
static func build_field_crates(n: Node3D, towable: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var furrow := Mats.solid(Color(0.5, 0.33, 0.24), 0.95)
	for k in WorldLayout.CRATES:
		var yaw := rng.randf_range(0, TAU)
		var tilt := Vector3(rng.randf_range(4.0, 12.0), 0, rng.randf_range(-9.0, 9.0))
		if Works.crate_state(k) != "field":
			continue
		var p := Chapter2.ground(WorldLayout.CRATES[k]["pos"])
		var holder := Node3D.new()
		holder.position = p - Vector3(0, 0.15, 0)
		holder.rotation = Vector3(deg_to_rad(tilt.x), yaw, deg_to_rad(tilt.z))
		n.add_child(holder)
		crate_model(holder, k)
		Build.static_box(holder, Vector3(1.1, 0.8, 0.8), Vector3(0, 0.4, 0))
		# Skid furrow back toward where it came from (the ship), and a heap of pushed-up sand.
		var from := Vector2(Terrain.RAMP_FOOT.x, Terrain.RAMP_FOOT.z) - Vector2(p.x, p.z)
		var dir := from.normalized() if from.length() > 0.1 else Vector2(1, 0)
		var fyaw := atan2(dir.x, dir.y)
		for i in 4:
			var q := Vector2(p.x, p.z) + dir * (1.2 + i * 1.1)
			var fp := Chapter2.ground(q)
			var seg := Build.box(n, Vector3(0.75 - i * 0.12, 0.05, 1.2), furrow, fp + Vector3(0, -0.01, 0), Vector3(0, rad_to_deg(fyaw), 0))
			seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var heap := Build.sphere(n, 0.5, furrow, Chapter2.ground(Vector2(p.x, p.z) - dir * 0.7) + Vector3(0, -0.12, 0), Vector3(1.6, 0.35, 0.9), 8)
		heap.rotation.y = fyaw
		var contents: Dictionary = WorldLayout.CRATES[k]["contents"]
		var parts := []
		for item in contents:
			parts.append("%s ×%d" % [Works.item_name(item), int(contents[item])])
		var it := Interactable.make(n, "crate_" + k, str(WorldLayout.CRATES[k]["label"]), p, 2.0,
			("Cargo crate thrown clear in the landing. Manifest: %s. Heavy: with no rover, I can only drag it." if towable
			else "Cargo crate thrown clear in the landing and dug into the sand. Manifest: %s. Too heavy to carry; dragging one home will be slow work.") % ", ".join(parts), towable)
		it.scan_range = 36.0


func _build_gap(n: Node3D) -> void:
	var g := WorldLayout.cave_gap()
	var f := WorldLayout.cave_face()      # out of the mouth, toward the valley
	var sd := Vector2(-f.y, f.x)          # across the mouth
	var opened := GameState.has_flag(Chapter2.DRILL_LOST)
	# Natural ground level around the outcrop (outside the hollow).
	var rim := Terrain.height(g.x + f.x * 5.0, g.y + f.y * 5.0)
	var at := func(u: float, v: float, dy := 0.0) -> Vector3:
		var q := g - f * u + sd * v
		return Vector3(q.x, Terrain.height(q.x, q.y) + dy, q.y)
	var yaw := rad_to_deg(atan2(-f.x, -f.y))
	var tint := Color(0.92, 0.86, 0.82)
	# Outcrop: two jambs, a lintel slab over the opening and a mass of rock behind,
	# so the opening reads as a mouth in a low rock shoulder.
	var jamb := 2.9 if opened else 2.0
	RockFactory.place(n, at.call(1.1, -jamb, -0.3), Vector3(1.4, 2.3, 1.6), yaw + 20, 2, true, tint)
	RockFactory.place(n, at.call(1.2, jamb, -0.3), Vector3(1.3, 2.2, 1.7), yaw - 35, 5, true, tint)
	var lip_y: float = (at.call(1.0, 0.0) as Vector3).y
	var lq := g - f * (2.3 if opened else 1.7)
	RockFactory.place(n, Vector3(lq.x, (lip_y + 2.45) if opened else (rim + 1.15), lq.y), Vector3(3.8, 0.8, 1.2 if opened else 1.6), yaw + 5, 3, true, tint)
	RockFactory.place(n, at.call(3.4, -1.2, -0.2), Vector3(2.3, 2.2, 2.1), yaw + 60, 1, true, tint)
	RockFactory.place(n, at.call(3.6, 1.5, -0.2), Vector3(2.1, 2.0, 2.2), yaw - 10, 4, true, tint)
	RockFactory.place(n, at.call(5.0, 0.0, -0.2), Vector3(2.6, 1.8, 2.4), yaw + 100, 0, true, tint)
	RockFactory.place(n, at.call(2.6, -3.3, -0.2), Vector3(1.2, 1.2, 1.3), yaw + 40, 6, true, tint)
	RockFactory.place(n, at.call(2.8, 3.4, -0.2), Vector3(1.1, 1.3, 1.2), yaw + 10, 7, true, tint)
	# Rubble spilled down the hollow.
	for i in 7:
		var rr := RandomNumberGenerator.new()
		rr.seed = 400 + i
		var sz := rr.randf_range(0.18, 0.42)
		RockFactory.place(n, at.call(rr.randf_range(-3.0, 0.2), rr.randf_range(-2.2, 2.2), -0.05), Vector3(sz, sz * 0.7, sz), rr.randf_range(0, 360), i, false, tint)
	# The throat: a dark tube going down under the outcrop, lit only near its lip.
	var mouth_w := 1.45 if opened else 0.28
	var mouth_h := 2.0 if opened else 0.9
	n.add_child(_cave_throat(at.call(0.7, 0.0), f, sd, mouth_w, mouth_h))
	if opened:
		# The opening itself: a dark arch in the rock face, tall enough for E-1 to roll
		# into, with a darkening tongue of ground leading in.
		var dark := Mats.solid(Color(0.025, 0.022, 0.025), 1.0)
		var arch_p: Vector3 = at.call(1.25, 0.0)
		arch_p.y = lip_y
		var arch := Build.cyl(n, mouth_w * 1.05, mouth_w * 1.05, 0.06, dark, arch_p, Vector3.ZERO, 20)
		arch.rotation = Vector3(PI * 0.5, atan2(f.x, f.y), 0)
		arch.rotation_order = EULER_ORDER_YXZ
		arch.scale = Vector3(1.0, 1.0, mouth_h / (mouth_w * 1.05))
		arch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in 4:
			var tp: Vector3 = at.call(1.0 - i * 0.45, 0.0, 0.02)
			var c := Color(0.12, 0.09, 0.08).lerp(Color(0.42, 0.3, 0.24), float(i) / 3.0)
			var patch := Build.cyl(n, 1.0, 1.0, 0.02, Mats.solid(c, 0.95), tp, Vector3(0, rad_to_deg(atan2(f.x, f.y)), 0), 14)
			patch.scale = Vector3(mouth_w * (1.0 - i * 0.12), 1.0, 0.45)
			patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not opened:
		# Before the collapse: only a crack between fallen blocks.
		RockFactory.place(n, at.call(0.9, -0.75, 0.0), Vector3(0.7, 0.9, 0.6), yaw, 2, true, tint)
		RockFactory.place(n, at.call(0.9, 0.75, 0.0), Vector3(0.65, 0.85, 0.6), yaw + 50, 3, true, tint)
	# Damp, dark rock where the cool, moist air spills out over the lip.
	var frost := Mats.solid(Color(0.36, 0.27, 0.22), 0.4)
	for i in (0 if opened else 9):
		var a := PI * (0.1 + 0.8 * float(i) / 8.0)
		var fp: Vector3 = at.call(0.75, cos(a) * (mouth_w + 0.1))
		fp.y += sin(a) * mouth_h * 0.9 + 0.05
		Build.sphere(n, 0.08 + 0.03 * float(i % 3), frost, fp, Vector3(1.5, 0.3, 1.0), 6).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 5:
		Build.sphere(n, 0.22, frost, at.call(0.3 - i * 0.35, (i % 2 - 0.5) * 0.7, 0.01), Vector3(1.3, 0.04, 0.9), 6).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if opened:
		var mist := Build.dust_particles(14, Vector3(0.9, 0.5, 0.3), Color(0.85, 0.95, 1.0, 0.18), 0.35, 0.3)
		mist.position = at.call(0.4, 0.0, 0.6)
		mist.direction = Vector3(f.x, -0.15, f.y)
		n.add_child(mist)
		Interactable.make(n, "cave_gap", "Cavity gap", at.call(-1.0, 0.0), 2.0,
			"A dark mouth in the rock beside the rockfall, just wide enough for me. Cool, damp air breathes out of it and the lip is wet. The drill beacon pings from somewhere below.")


## Inward-facing tapered tube from the mouth down into the dark, with a black plug at the end.
func _cave_throat(lip: Vector3, f: Vector2, sd: Vector2, w: float, hgt: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 9
	var segs := 14
	var into := Vector3(-f.x, 0, -f.y)
	var side := Vector3(sd.x, 0, sd.y)
	var rows := []
	for k in rings:
		var t := float(k) / (rings - 1)
		var c := lip + into * (t * 4.2) + Vector3(0, hgt * 0.5 - t * 2.4, 0)
		var sw := w * lerpf(1.0, 0.7, t)
		var sh := hgt * 0.5 * lerpf(1.0, 0.75, t)
		var col := Color(0.30, 0.24, 0.21).lerp(Color(0.015, 0.015, 0.02), smoothstep(0.0, 0.55, t))
		var row := []
		for si in segs + 1:
			var a := TAU * si / segs
			var jag := 1.0 + 0.12 * sin(a * 3.0 + k * 1.7)
			row.append([c + side * cos(a) * sw * jag + Vector3(0, sin(a) * sh * jag, 0), col])
		rows.append(row)
	for k in rings - 1:
		for si in segs:
			var q := [rows[k][si], rows[k + 1][si], rows[k + 1][si + 1], rows[k][si + 1]]
			for idx: int in [0, 2, 1, 0, 3, 2]:
				st.set_color(q[idx][1])
				st.add_vertex(q[idx][0])
	# Black plug at the far end.
	var endc := lip + into * 4.2 + Vector3(0, hgt * 0.5 - 2.4, 0)
	for si in segs:
		for v: Array in [[endc, Color.BLACK], rows[rings - 1][si], rows[rings - 1][si + 1]]:
			st.set_color(Color.BLACK)
			st.add_vertex(v[0])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Mats.vertex_color(1.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _build_basin(n: Node3D) -> void:
	if not GameState.has_flag(Chapter2.WATER_TALK):
		return
	var b := WorldLayout.basin_site()
	var base := Terrain.height(b.x, b.y)
	# Make the dry basin read as "the future lake": a ring of blue-pennant stakes where
	# the shore will be, and a sign over the middle you can see from across the valley.
	var blue := Mats.solid(Color(0.25, 0.6, 1.0), 0.6)
	for i in 14:
		var a := TAU * i / 14.0
		var q := b + Vector2(cos(a), sin(a)) * 13.0
		var sp := Chapter2.ground(q)
		Build.cyl(n, 0.04, 0.04, 1.2, _steel, sp + Vector3(0, 0.6, 0), Vector3.ZERO, 6)
		Build.box(n, Vector3(0.35, 0.22, 0.03), blue, sp + Vector3(0.19, 1.08, 0))
	var basin_sign := Build.label3d(n, "FIRST LAKE" if Works.lake() > 40.0 else "DRY BASIN\nfuture lake", Vector3(b.x, base + 6.5, b.y), 56, Color(0.6, 0.85, 1.0), 0.01, true)
	basin_sign.outline_size = 10
	var mp := Chapter2.ground(b + Vector2(-8, -3))
	if GameState.has_flag(Chapter2.BASIN_MARK) and not GameState.has_flag(Chapter2.BASIN_DUG):
		_stake(n, mp, "EXCAVATE", _orange)
	if not GameState.has_flag(Chapter2.BASIN_DUG):
		Interactable.make(n, "basin_marker", "Dry basin edge", mp, 2.0, "")
	var prog := float(Works.w()["basin_progress"])
	if prog <= 0.0:
		return
	# Freshly dug floor: dark disturbed soil that follows the ground, growing as the
	# heavy unit works, with spoil heaps pushed up around the rim.
	n.add_child(_ground_patch(b, 11.0 * prog, Color(0.36, 0.28, 0.23)))
	var spoil := Mats.solid(Color(0.55, 0.42, 0.33), 1.0)
	for i in 4:
		var a := 0.7 + i * 1.5
		var q := b + Vector2(cos(a), sin(a)) * 19.0
		Build.sphere(n, 2.2 * prog, spoil, Chapter2.ground(q, -0.3), Vector3(1.4, 0.45, 1.0), 12)


## Unit radial disc for the lake surface (fine enough for smooth ripples and the shore fade).
static func _water_disc() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 18
	var segs := 72
	for ri in rings:
		var r0 := float(ri) / rings
		var r1 := float(ri + 1) / rings
		for si in segs:
			var a0 := TAU * si / segs
			var a1 := TAU * (si + 1) / segs
			var v := [Vector3(cos(a0) * r0, 0, sin(a0) * r0), Vector3(cos(a0) * r1, 0, sin(a0) * r1),
				Vector3(cos(a1) * r1, 0, sin(a1) * r1), Vector3(cos(a1) * r0, 0, sin(a1) * r0)]
			for k: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal(Vector3.UP)
				st.add_vertex(v[k])
	return st.commit()


## Darker wet sand along the shoreline: hugs the ground, fades out up the bank.
func _rebuild_wet(radius: float) -> void:
	if _wet != null:
		_wet.queue_free()
		_wet = null
	if radius <= 1.5:
		return
	var c := WorldLayout.basin_site()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 72
	var inner := radius - 0.8
	var outer := radius + 1.6
	var rows := [[inner, 0.55], [radius, 0.5], [radius + 0.6, 0.3], [outer, 0.0]]
	for ri in rows.size() - 1:
		for si in segs:
			var a0 := TAU * si / segs
			var a1 := TAU * (si + 1) / segs
			var quad := []
			for pr: Array in [[ri, a0], [ri + 1, a0], [ri + 1, a1], [ri, a1]]:
				var rad: float = rows[pr[0]][0]
				var q := c + Vector2(cos(pr[1]), sin(pr[1])) * rad
				quad.append([Vector3(q.x, Terrain.height(q.x, q.y) + 0.04, q.y), float(rows[pr[0]][1])])
			for k: int in [0, 1, 2, 0, 2, 3]:
				st.set_color(Color(0.22, 0.16, 0.12, quad[k][1]))
				st.add_vertex(quad[k][0])
	st.generate_normals()
	_wet = MeshInstance3D.new()
	_wet.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.6
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_wet.material_override = m
	_wet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_wet)


## A flat-shaded disc that hugs the terrain, for dug ground.
func _ground_patch(c: Vector2, radius: float, col: Color) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := maxi(int(radius / 1.0), 2)
	var segs := 40
	var noise := FastNoiseLite.new()
	noise.seed = 17
	noise.frequency = 0.35
	var pts := []
	for ri in rings + 1:
		var row := []
		var r := radius * float(ri) / rings
		for si in segs:
			var a := TAU * si / segs
			var q := c + Vector2(cos(a), sin(a)) * r
			var edge := smoothstep(radius * 0.75, radius, r)
			var shade := col.lerp(Color(0.5, 0.4, 0.32), edge * 0.6) * (1.0 + noise.get_noise_2dv(q) * 0.18)
			row.append([Vector3(q.x, Terrain.height(q.x, q.y) + 0.06, q.y), shade])
		pts.append(row)
	for ri in rings:
		for si in segs:
			var s2 := (si + 1) % segs
			var a0: Array = pts[ri][si]
			var a1: Array = pts[ri][s2]
			var b0: Array = pts[ri + 1][si]
			var b1: Array = pts[ri + 1][s2]
			for v: Array in [a0, b0, b1, a0, b1, a1]:
				st.set_color(v[1])
				st.add_vertex(v[0])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Mats.vertex_color(0.95)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Collision for a laid pipe run: solid, but low enough that E-1 hops it (layer 32).
func _pipe_body(parent: Node3D, a: Vector3, b: Vector3) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1 | 32
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.34, 0.34, a.distance_to(b))
	cs.shape = sh
	sb.add_child(cs)
	parent.add_child(sb)
	sb.global_transform = Transform3D(Basis.looking_at(b - a, Vector3.UP), (a + b) * 0.5)


func _route_anchor(parent: Node3D, p: Vector3, mat: Material) -> void:
	Build.box(parent, Vector3(0.3, 0.5, 0.3), mat, p + Vector3(0, 0.25, 0))
	Build.box(parent, Vector3(0.5, 0.06, 0.5), mat, p + Vector3(0, 0.02, 0))


## A storm drift piled over a pipe segment, with a dig point.
func _sand_drift(n: Node3D, c: Vector2, along: Vector2, seg: int) -> void:
	var sand := Mats.solid(Color(0.86, 0.62, 0.42), 1.0)
	var yaw := rad_to_deg(atan2(along.x, along.y))
	for k in 5:
		var o := along.normalized() * (k - 2) * 0.9
		var g := Chapter2.ground(c + o, -0.15)
		var b := Build.sphere(n, 0.7, sand, g, Vector3(1.0 - absf(k - 2) * 0.18, 0.45, 1.3), 10)
		b.rotation_degrees = Vector3(0, yaw, 0)
	Interactable.make(n, "sand_%d" % seg, "Sand drift on the pipe", Chapter2.ground(c), 2.4,
		"Storm sand piled over the pipe, pressing it flat. Flow is choked here until it is dug off.")


func _build_saddle(n: Node3D) -> void:
	var stones := WorldLayout.saddle_boulders()
	var gone := 0
	if Works.cleared("saddle"):
		gone = stones.size()
	else:
		var cj := Works.robot_job()
		if not cj.is_empty() and str(cj["kind"]) == "clear_boulders" and str(cj["state"]) == "working":
			gone = int(Works.job_progress(cj) * 4.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	for i in stones.size():
		var q: Vector2 = stones[i]["pos"]
		var yaw := rng.randf_range(0, 360)
		if i >= gone:
			var s := rng.randf_range(1.5, 1.9)
			RockFactory.place(n, Chapter2.ground(q, -0.35), Vector3(s * 1.1, s * 0.9, s), yaw, i % 8, true, Color(0.55, 0.47, 0.4))
			RockFactory.place(n, Chapter2.ground(q + Vector2(0.9, 0.6), -0.1), Vector3(0.6, 0.45, 0.5), yaw + 40.0, (i + 3) % 8, false, Color(0.5, 0.43, 0.37))
		else:
			# Rubble left where a boulder was broken.
			for k in 5:
				var o := Vector2(rng.randf_range(-1.3, 1.3), rng.randf_range(-1.3, 1.3))
				var sc := rng.randf_range(0.2, 0.45)
				RockFactory.place(n, Chapter2.ground(q + o, -0.05), Vector3(sc, sc * 0.6, sc), rng.randf_range(0, 360), k % 8, false, Color(0.52, 0.45, 0.39))
	var c := WorldLayout.saddle()
	if gone < stones.size():
		Interactable.make(n, "", "Boulders in the saddle", Chapter2.ground(c + Vector2(-3.2, 0.0)), 3.0,
			"The Long Dune's only low saddle, choked with loose boulders. The pump cannot lift water over the dune's crest, so a pipe has to come through here or go around the north end. The heavy unit could break them.", false).scan_range = 24.0
	else:
		Interactable.make(n, "", "Dune saddle", Chapter2.ground(c + Vector2(-3.2, 0.0)), 3.0,
			"The saddle through the Long Dune, cleared by the heavy unit. A pipe can pass here.", false).scan_range = 18.0


func _build_route(n: Node3D) -> void:
	_switch_label = null
	_switch_lever = null
	_gauge_label = null
	if not GameState.has_flag(Chapter2.WATER_TALK):
		return
	var rt: Dictionary = Works.w()["route"]
	var draft: Array = rt["draft"]
	var pts := Works.route_points(draft)
	var confirmed := bool(rt["confirmed"])
	var laid := int(rt["laid"]) if confirmed else 0
	var check := Works.check_route(draft) if not confirmed and not draft.is_empty() else {}
	for i in range(1, pts.size()):
		var a := pts[i - 1]
		var b := pts[i]
		var solid := i <= laid
		var bad := false
		if not check.is_empty():
			bad = str(check["segments"][i - 1]["reason"]) != "" or str(check["anchors"][i - 1]["reason"]) != ""
		var mat: Material = _pipe if solid else (_ghost_bad if bad else _ghost)
		var steps := maxi(int(a.distance_to(b) / 2.0), 1)
		for k in steps:
			var p0 := Chapter2.ground(a.lerp(b, float(k) / steps), 0.22)
			var p1 := Chapter2.ground(a.lerp(b, float(k + 1) / steps), 0.22)
			var s := Build.segment(n, p0, p1, 0.16 if solid else 0.12, mat)
			s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if solid else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if solid:
				_pipe_body(n, p0, p1)
		_route_anchor(n, Chapter2.ground(b), _steel if solid else mat)
		if solid and (i - 1) in Weather.sand():
			_sand_drift(n, a.lerp(b, 0.5), b - a, i - 1)
	# Outlet at the basin end.
	if pts.size() > 1:
		var end := pts[pts.size() - 1]
		_outlet.position = Chapter2.ground(end, 0.5)
	# Intake and pump.
	var ip := Chapter2.ground(WorldLayout.intake())
	if bool(Works.w()["water"]["pump"]):
		var pump := Node3D.new()
		pump.position = ip
		n.add_child(pump)
		Build.box(pump, Vector3(1.6, 1.1, 1.2), Mats.solid(Color(0.3, 0.45, 0.55), 0.5, 0.3), Vector3(0, 0.55, 0))
		Build.static_box(pump, Vector3(1.6, 1.1, 1.2), Vector3(0, 0.55, 0))
		Build.cyl(pump, 0.35, 0.35, 0.3, _steel, Vector3(0, 1.25, 0), Vector3.ZERO, 12)
		Build.label3d(pump, "PUMP", Vector3(0, 1.5, 0.62), 36, Color(0.85, 0.95, 1.0), 0.006)
		var sp := Chapter2.ground(Chapter2._pump_switch_pos())
		Build.cyl(n, 0.1, 0.14, 1.2, _steel, sp + Vector3(0, 0.6, 0), Vector3.ZERO, 8)
		Build.box(n, Vector3(0.5, 0.4, 0.25), _dark, sp + Vector3(0, 1.3, 0))
		_switch_lamp = Mats.emissive(Color(1, 0.8, 0.3), 1.2)
		Build.sphere(n, 0.1, _switch_lamp, sp + Vector3(0, 1.58, 0), Vector3.ONE, 8)
		_switch_lever = Node3D.new()
		_switch_lever.position = sp + Vector3(0.27, 1.3, 0)
		n.add_child(_switch_lever)
		Build.cyl(_switch_lever, 0.05, 0.05, 0.06, _dark, Vector3.ZERO, Vector3(0, 0, 90), 8)
		Build.segment(_switch_lever, Vector3.ZERO, Vector3(0.0, 0.32, 0), 0.025, _steel)
		Build.sphere(_switch_lever, 0.05, _orange, Vector3(0, 0.34, 0), Vector3.ONE, 8)
		_switch_lever.rotation_degrees.x = -50.0 if Works.pump_on() else 50.0
		_switch_label = Build.label3d(n, "", sp + Vector3(0, 2.2, 0), 30, Color(1, 0.95, 0.85), 0.006, true)
		Interactable.make(n, "pump_switch", "Pump switch", sp, 1.8, "Pump control: start, stop, reset after a trip.")
		Interactable.make(n, "strainer", "Intake strainer", ip + Vector3(0, 0, 0) - Vector3(WorldLayout.ravine_dir().x, 0, WorldLayout.ravine_dir().y) * -1.6, 1.8,
			"Mesh strainer at the intake. Keeps silt out of the pump.")
		# Gauge on the basin edge.
		var gp := Chapter2.ground(Chapter2._gauge_pos())
		Build.cyl(n, 0.06, 0.06, 1.8, _steel, gp + Vector3(0, 0.9, 0), Vector3.ZERO, 6)
		for k in 5:
			Build.box(n, Vector3(0.25, 0.03, 0.05), _orange, gp + Vector3(0.12, 0.3 + k * 0.3, 0))
		_gauge_label = Build.label3d(n, "", gp + Vector3(0, 2.3, 0), 30, Color(0.7, 0.95, 1.0), 0.006, true)
		Interactable.make(n, "lake_gauge", "Lake gauge", gp, 1.8, "Level gauge: source, stored water, demand.")
	elif GameState.has_flag(Chapter2.ROCK_CLEAR):
		_stake(n, ip, "INTAKE", Mats.solid(Color(0.4, 0.8, 1.0), 0.6))
	if not confirmed or laid < int(rt["segments"]):
		# Intake end of the planned route, always marked.
		var ring := Build.torus(n, 1.3, 1.45, _ghost, ip + Vector3(0, 0.1, 0), Vector3.ZERO, Vector3(1, 0.1, 1))
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
