class_name AntennaRig
extends Node3D
## The ship's displaced antenna: a mast on a cracked base plate with a dish on
## azimuth/elevation joints. Its pose always reflects GameState["antenna"].

var mast_pivot: Node3D
var az_pivot: Node3D
var el_pivot: Node3D
var braces: Node3D
var beacon_mat: StandardMaterial3D
var beacon_light: OmniLight3D
var _beacon_on := false
var _t := 0.0
var _wave: MeshInstance3D
var _wave_mat: StandardMaterial3D


func _ready() -> void:
	var ivory := Mats.solid(Color(0.85, 0.83, 0.77), 0.5, 0.1)
	var copper := Mats.solid(Color(0.72, 0.42, 0.22), 0.35, 0.6)
	var dark := Mats.solid(Color(0.15, 0.15, 0.16), 0.8)
	Build.cyl(self, 0.9, 1.0, 0.25, dark, Vector3(0, 0.1, 0), Vector3(0, 0, 4))
	Build.box(self, Vector3(0.9, 0.05, 0.08), copper, Vector3(0.3, 0.24, 0.3), Vector3(0, 30, 0))
	mast_pivot = Node3D.new()
	mast_pivot.position = Vector3(0, 0.25, 0)
	add_child(mast_pivot)
	Build.cyl(mast_pivot, 0.12, 0.16, 3.0, ivory, Vector3(0, 1.5, 0))
	Build.cyl(mast_pivot, 0.2, 0.2, 0.2, copper, Vector3(0, 0.8, 0))
	Build.cyl(mast_pivot, 0.2, 0.2, 0.2, copper, Vector3(0, 2.2, 0))
	az_pivot = Node3D.new()
	az_pivot.position = Vector3(0, 3.05, 0)
	mast_pivot.add_child(az_pivot)
	Build.box(az_pivot, Vector3(0.4, 0.25, 0.4), copper, Vector3.ZERO)
	el_pivot = Node3D.new()
	el_pivot.position = Vector3(0, 0.2, 0)
	az_pivot.add_child(el_pivot)
	# The dish faces -Z of el_pivot.
	var dish := Build.cyl(el_pivot, 1.05, 0.25, 0.32, ivory, Vector3(0, 0, -0.35), Vector3(-90, 0, 0), 24)
	dish.name = "Dish"
	Build.cyl(el_pivot, 0.98, 0.98, 0.02, Mats.solid(Color(0.7, 0.68, 0.64), 0.4, 0.2), Vector3(0, 0, -0.52), Vector3(-90, 0, 0), 24)
	for a in [0.0, 120.0, 240.0]:
		var r := deg_to_rad(a)
		Build.segment(el_pivot, Vector3(cos(r) * 0.85, sin(r) * 0.85, -0.5), Vector3(0, 0, -1.25), 0.02, dark)
	Build.cyl(el_pivot, 0.07, 0.1, 0.25, dark, Vector3(0, 0, -1.3), Vector3(-90, 0, 0), 10)
	beacon_mat = Mats.emissive(Color(1.0, 0.35, 0.2), 0.0)
	Build.sphere(mast_pivot, 0.09, beacon_mat, Vector3(0, 3.0, 0.22), Vector3.ONE, 10)
	beacon_light = Build.omni(mast_pivot, Vector3(0, 3.1, 0.3), Color(1.0, 0.4, 0.25), 0.0, 6.0)
	braces = Node3D.new()
	add_child(braces)
	for a in [30.0, 150.0, 270.0]:
		var r := deg_to_rad(a)
		Build.segment(braces, Vector3(cos(r) * 1.5, 0.05, sin(r) * 1.5), Vector3(0, 1.6, 0), 0.05, copper)
		Build.cyl(braces, 0.12, 0.14, 0.12, dark, Vector3(cos(r) * 1.5, 0.05, sin(r) * 1.5))
	_wave_mat = Mats.beam(Color(0.5, 0.95, 1.0), 0.0)
	_wave = Build.torus(self, 0.9, 1.0, _wave_mat, Vector3(0, 3.3, 0), Vector3.ZERO, Vector3(1, 0.15, 1))
	_wave.visible = false
	apply_state(false)


## Sets the pose from GameState. animate=false is used on scene load.
func apply_state(animate: bool) -> void:
	var a: Dictionary = GameState.data.get("antenna", {"tilt": 38.0, "azimuth": 205.0, "elevation": 4.0})
	var tilt := float(a.get("tilt", 38.0))
	var stab := GameState.has_flag(Mission.STABILIZED)
	if animate:
		var tw := create_tween()
		tw.tween_property(mast_pivot, "rotation_degrees:z", tilt, 2.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		mast_pivot.rotation_degrees = Vector3(0, 0, tilt)
	braces.visible = stab
	set_dish(float(a.get("azimuth", 205.0)), float(a.get("elevation", 4.0)))
	_beacon_on = GameState.has_flag(Mission.ALIGNED)


## Azimuth is a compass bearing (0 = north/-Z, 90 = east/+X). Elevation in degrees above horizon.
func set_dish(az: float, el: float) -> void:
	az_pivot.rotation.y = -deg_to_rad(az)
	el_pivot.rotation.x = deg_to_rad(el)


func burst() -> void:
	Audio.play("radio_burst")
	_wave.visible = true
	_wave.scale = Vector3(1, 0.15, 1)
	var strong := not Settings.reduced_flashes
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_wave, "scale", Vector3(14, 0.15, 14), 1.6)
	tw.tween_method(func(v: float) -> void: _wave_mat.albedo_color.a = v, 0.6 if strong else 0.25, 0.0, 1.6)
	tw.chain().tween_callback(func() -> void: _wave.visible = false)
	_beacon_on = true


func _process(delta: float) -> void:
	_t += delta
	if _beacon_on:
		var e := 2.5
		if not Settings.reduced_flashes:
			e = 3.0 if fmod(_t, 1.6) < 0.25 else 0.4
		beacon_mat.emission_energy_multiplier = e
		beacon_light.light_energy = e * 0.5
	else:
		beacon_mat.emission_energy_multiplier = 0.0
		beacon_light.light_energy = 0.0
