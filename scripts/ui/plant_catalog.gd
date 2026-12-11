class_name PlantCatalog
extends Control
## The lab's plant catalogue (holo projector in the science hall): one page per species
## The Meridian has sent so far, with a turning 3D model that can be shown by day or by night,
## a short description and its traits. Runs while the game is paused.

signal closed
signal picked(k: String)  # pick mode: the species chosen for the nursery tray

## Opened from the laboratory to choose what the nursery tray grows (set before adding).
var pick_mode := false
var _pick_btn: Button
var _pick_note: Label

var _list: VBoxContainer
var _name: Label
var _latin: Label
var _what: Label
var _traits: VBoxContainer
var _where: Label
var _night_btn: Button
var _vp: SubViewport
var _stage: Node3D
var _plant: Node3D
var _sun: DirectionalLight3D
var _env: Environment
var _lamp: OmniLight3D
var _k := ""
var _night := false


## Species with a profile: the three foundation lines once the ground is compared, and the
## later ones as the Meridian unlocks them.
static func known() -> Array:
	var out := []
	if not GameState.active or not GameState.data.has("habitat"):
		return out
	if GameState.has_flag(Chapter3.COMPARED):
		out.append_array(["dewfan", "brush", "veil"])
	for k in Chapter3.unlocked():
		if not k in out and Habitat.SPECIES.has(k):
			out.append(k)
	# Everything the nursery tray can grow is known too (Mirrorleaf, Stiltpalm from chapter 5).
	if GameState.has_flag(Chapter3.VERIFIED):
		for k in Chapter3.tray_choices():
			if not k in out and Habitat.SPECIES.has(k):
				out.append(k)
	return out


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.6)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.panel_style(0.97, UITheme.COPPER))
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	v.add_child(UITheme.title("Laboratory: choose a plant to grow" if pick_mode else "Plant catalogue"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	v.add_child(row)
	# Species list.
	_list = VBoxContainer.new()
	_list.custom_minimum_size = Vector2(190, 0)
	_list.add_theme_constant_override("separation", 6)
	row.add_child(_list)
	# The turning model.
	var vc := SubViewportContainer.new()
	vc.custom_minimum_size = Vector2(420, 420)
	vc.stretch = true
	row.add_child(vc)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.size = Vector2i(420, 420)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vc.add_child(_vp)
	_build_stage()
	# Description.
	var info := VBoxContainer.new()
	info.custom_minimum_size = Vector2(330, 0)
	info.add_theme_constant_override("separation", 8)
	row.add_child(info)
	_name = UITheme.label("", 26, UITheme.AMBER)
	info.add_child(_name)
	_latin = UITheme.label("", 15, UITheme.DIM)
	info.add_child(_latin)
	_what = UITheme.wrap_label("", 17, UITheme.IVORY, 330)
	info.add_child(_what)
	_traits = VBoxContainer.new()
	_traits.add_theme_constant_override("separation", 4)
	info.add_child(_traits)
	_where = UITheme.wrap_label("", 15, UITheme.GOOD, 330)
	info.add_child(_where)
	if pick_mode:
		_pick_btn = UITheme.button("Grow this in the nursery tray", func() -> void: picked.emit(_k))
		info.add_child(_pick_btn)
		_pick_note = UITheme.wrap_label("", 14, UITheme.DIM, 330)
		info.add_child(_pick_note)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	v.add_child(buttons)
	_night_btn = UITheme.button("Show at night", func() -> void:
		_night = not _night
		_show(_k))
	buttons.add_child(_night_btn)
	buttons.add_child(UITheme.button("Close", func() -> void: closed.emit()))
	var ks := known()
	var best := Chapter3.next_tray_species() if pick_mode else ""
	for k in ks:
		var kk: String = k
		var label := Habitat.species_name(kk) + ("  ★" if kk == best else "")
		_list.add_child(UITheme.button(label, func() -> void: _show(kk)))
	for k in Habitat.SPECIES:
		if not k in ks:
			_list.add_child(UITheme.label("?  not sent yet", 15, UITheme.DIM))
	if not ks.is_empty():
		_show(best if best in ks else str(ks[0]))


func _build_stage() -> void:
	_stage = Node3D.new()
	_vp.add_child(_stage)
	var we := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = _env
	_stage.add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-40, 30, 0)
	_sun.shadow_enabled = true
	_stage.add_child(_sun)
	_lamp = Build.omni(_stage, Vector3(0.0, 1.6, 1.2), Color(0.6, 0.75, 1.0), 0.0, 5.0)
	# A little disc of local ground on a lab pedestal.
	Build.cyl(_stage, 0.75, 0.8, 0.12, Mats.solid(Color(0.6, 0.47, 0.35), 1.0), Vector3(0, -0.06, 0), Vector3.ZERO, 32)
	Build.cyl(_stage, 0.82, 0.82, 0.3, Mats.solid(Color(0.16, 0.17, 0.18), 0.5, 0.3), Vector3(0, -0.27, 0), Vector3.ZERO, 32)
	Build.torus(_stage, 0.8, 0.86, Mats.solid(ShipModel.COPPER, 0.35, 0.6), Vector3(0, -0.12, 0))
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0.75, 1.9)
	cam.fov = 40.0
	_stage.add_child(cam)
	cam.look_at(Vector3(0, 0.3, 0), Vector3.UP)
	cam.current = true


func _show(k: String) -> void:
	if k == "":
		return
	_k = k
	var info: Dictionary = PlantModels.INFO.get(k, {})
	_name.text = Habitat.species_name(k)
	_latin.text = str(info.get("latin", ""))
	_what.text = str(info.get("what", ""))
	for c in _traits.get_children():
		c.queue_free()
	for t in info.get("traits", []):
		_traits.add_child(UITheme.wrap_label("• " + str(t), 15, UITheme.IVORY, 330))
	var beds := []
	if GameState.data.has("habitat"):
		for p in Habitat.PATCH_ORDER:
			if Habitat.plants_in(p).has(k):
				beds.append(Habitat.patch_name(p))
	_where.text = ("Growing at: " + ", ".join(beds)) if not beds.is_empty() else "Not planted outside yet."
	_night_btn.text = "Show by day" if _night else "Show at night"
	if pick_mode:
		var ok := k in Chapter3.tray_choices()
		_pick_btn.disabled = not ok
		_pick_note.text = ("★ suggested next: it is the one the valley needs most." if k == Chapter3.next_tray_species() else "Takes about %d minutes under the lamp." % int(Chapter3.GERM_MINUTES)) if ok \
			else "Raised on its own in the grow room, not in the nursery tray."
	# Light: warm sun on rust ground by day, cold blue dark at night.
	_env.background_color = Color(0.05, 0.06, 0.11) if _night else Color(0.86, 0.66, 0.5)
	_env.ambient_light_color = Color(0.35, 0.4, 0.6) if _night else Color(0.8, 0.68, 0.6)
	_env.ambient_light_energy = 0.25 if _night else 0.6
	_sun.light_energy = 0.08 if _night else 1.2
	_sun.light_color = Color(0.6, 0.7, 1.0) if _night else Color(1.0, 0.9, 0.78)
	_lamp.light_energy = 0.0
	if _plant != null:
		_plant.queue_free()
	_plant = Node3D.new()
	_stage.add_child(_plant)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 + k.hash() % 1000
	# Spreading species show a small clump, the rest a single plant.
	var tree: bool = k in PlantModels.TREES
	var spots := [Vector3.ZERO] if k == "veil" or tree else [Vector3.ZERO, Vector3(0.38, 0, 0.18), Vector3(-0.32, 0, 0.26)]
	for i in spots.size():
		var n := Node3D.new()
		n.position = spots[i]
		n.rotation.y = rng.randf() * TAU
		# A whole tree is shown as a small model of itself on the stand.
		n.scale = Vector3.ONE * (1.0 if i == 0 else 0.7) * ({"parasol": 0.17, "stiltpalm": 0.048}.get(k, 0.13) if tree else 1.0)
		_plant.add_child(n)
		PlantModels.build(k, n, "thriving", _night, rng)


func _process(delta: float) -> void:
	if _plant != null:
		_plant.rotation.y += delta * 0.5

