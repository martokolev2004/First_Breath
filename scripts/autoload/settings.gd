extends Node
## Local player settings and input bindings. Stored in user://settings.cfg,
## completely independent from campaign saves.

signal changed

const PATH := "user://settings.cfg"

const KEYS := {
	"move_forward": [KEY_W, KEY_UP],
	"move_back": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"interact": [KEY_E],
	"scan": [KEY_Q],
	"rover_call": [KEY_R],
	"map": [KEY_M],
	"journal": [KEY_J],
	"construction": [KEY_B],
	"pause": [KEY_ESCAPE],
	"zoom_in": [KEY_EQUAL, KEY_KP_ADD],
	"zoom_out": [KEY_MINUS, KEY_KP_SUBTRACT],
	"advance": [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER],
	"skip": [KEY_TAB],
	"cutscene_skip": [KEY_SPACE, KEY_ESCAPE, KEY_ENTER],
	"dev_menu": [KEY_F1],
}

var master_volume := 0.9
var music_volume := 0.6
var sfx_volume := 0.9
var reduced_motion := false
var reduced_flashes := false
var fullscreen := false
var text_instant := false
var objective_markers := true
## Graphics quality: 0 Low, 1 Medium, 2 High. Low: no shadows, fewer stones. Medium: short
## shadows. High: long shadows, edge smoothing, the most ground detail.
var graphics := 1
## Drop one quality step by itself when the game keeps running slowly.
var auto_graphics := true

const GRAPHICS_NAMES := ["Low", "Medium", "High"]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	load_settings()
	apply()


func _setup_input() -> void:
	for action in KEYS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.25)
		for k in KEYS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
	_add_mouse("zoom_in", MOUSE_BUTTON_WHEEL_UP)
	_add_mouse("zoom_out", MOUSE_BUTTON_WHEEL_DOWN)


func _add_mouse(action: String, button: MouseButton) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	master_volume = clampf(float(cfg.get_value("audio", "master", master_volume)), 0.0, 1.0)
	music_volume = clampf(float(cfg.get_value("audio", "music", music_volume)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("audio", "sfx", sfx_volume)), 0.0, 1.0)
	reduced_motion = bool(cfg.get_value("access", "reduced_motion", reduced_motion))
	reduced_flashes = bool(cfg.get_value("access", "reduced_flashes", reduced_flashes))
	text_instant = bool(cfg.get_value("access", "text_instant", text_instant))
	objective_markers = bool(cfg.get_value("access", "objective_markers", objective_markers))
	fullscreen = bool(cfg.get_value("display", "fullscreen", fullscreen))
	graphics = clampi(int(cfg.get_value("display", "graphics", graphics)), 0, 2)
	auto_graphics = bool(cfg.get_value("display", "auto_graphics", auto_graphics))


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("access", "reduced_motion", reduced_motion)
	cfg.set_value("access", "reduced_flashes", reduced_flashes)
	cfg.set_value("access", "text_instant", text_instant)
	cfg.set_value("access", "objective_markers", objective_markers)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.set_value("display", "graphics", graphics)
	cfg.set_value("display", "auto_graphics", auto_graphics)
	cfg.save(PATH)


func apply() -> void:
	_set_bus("Master", master_volume)
	_set_bus("Music", music_volume)
	_set_bus("SFX", sfx_volume)
	if DisplayServer.get_name() != "headless":
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want:
			DisplayServer.window_set_mode(want)
		get_tree().root.msaa_3d = Viewport.MSAA_2X if graphics >= 2 else Viewport.MSAA_DISABLED
	changed.emit()


## How many of a scattered decoration to place at the current quality (High = full).
func detail(full: int) -> int:
	return int(full * ([0.3, 0.65, 1.0][graphics]))


## Shadows on the lights of a scene, by quality: Low none, Medium short, High as built.
## The light's own settings are remembered so raising the quality restores them.
func apply_shadows(root: Node) -> void:
	if root == null:
		return
	for n in root.find_children("*", "Light3D", true, false):
		var l := n as Light3D
		if not l.has_meta("shadow0"):
			l.set_meta("shadow0", l.shadow_enabled)
			if l is DirectionalLight3D:
				l.set_meta("dist0", (l as DirectionalLight3D).directional_shadow_max_distance)
		l.shadow_enabled = bool(l.get_meta("shadow0")) and graphics > 0
		if l is DirectionalLight3D:
			var d := float(l.get_meta("dist0"))
			var dl := l as DirectionalLight3D
			dl.directional_shadow_max_distance = d if graphics >= 2 else minf(d, 70.0)
			dl.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if graphics >= 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS


func set_and_save(key: String, value: Variant) -> void:
	set(key, value)
	save_settings()
	apply()


func _set_bus(bus_name: String, v: float) -> void:
	var i := AudioServer.get_bus_index(bus_name)
	if i < 0:
		return
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))
	AudioServer.set_bus_mute(i, v <= 0.001)
