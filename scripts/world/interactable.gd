class_name Interactable
extends Node3D
## Marks something the explorer can act on and/or scan.
## The rules (can it be used, what happens) live in the Mission service; this node
## only provides position, range, a highlight ring and a scanner flash.

@export var action_id := ""
@export var display_name := ""
@export var radius := 2.0
@export var interactive := true
@export var scan_text := ""
@export var scan_range := 30.0
## Added to the focus score: a positive value lets nearby fixed controls win
## (used for moving machines that may pass beside a switch).
@export var focus_bias := 0.0

var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _beam: MeshInstance3D
var _beam_mat: StandardMaterial3D
var _focused := false
var _flash := 0.0
var _t := 0.0


static func make(parent: Node, id: String, label: String, pos: Vector3, r := 2.0, scan := "", can_use := true) -> Interactable:
	var it := Interactable.new()
	it.name = "I_" + (id if id != "" else label.replace(" ", "_"))
	it.action_id = id
	it.display_name = label
	it.radius = r
	it.scan_text = scan
	it.interactive = can_use
	it.position = pos
	parent.add_child(it)
	return it


func _ready() -> void:
	if interactive:
		add_to_group("interactables")
	if scan_text != "":
		add_to_group("scannables")
	_ring_mat = Mats.emissive(Color(1.0, 0.72, 0.3), 2.0)
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring = Build.torus(self, 0.62, 0.72, _ring_mat, Vector3(0, 0.06, 0), Vector3.ZERO, Vector3(1, 0.2, 1))
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.visible = false
	_beam_mat = Mats.beam(Color(0.4, 0.95, 1.0), 0.0)
	_beam = Build.cyl(self, 0.35, 0.6, 6.0, _beam_mat, Vector3(0, 3.0, 0))
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.visible = false


## True while E-1 takes an archive picture: rings stay out of it.
static var photo := false


func set_focused(on: bool) -> void:
	_focused = on
	_ring.visible = on and not photo


func flash_scan() -> void:
	_flash = 5.0
	_beam.visible = true


func _process(delta: float) -> void:
	_t += delta
	if _focused:
		var pulse := 0.0 if Settings.reduced_flashes else 0.25 * sin(_t * 5.0)
		_ring.scale = Vector3.ONE * (1.0 + pulse * 0.3) * Vector3(1, 0.2, 1)
		_ring_mat.albedo_color.a = 0.75 + pulse
	if _flash > 0.0:
		_flash -= delta
		_beam_mat.albedo_color.a = clampf(_flash / 5.0, 0.0, 1.0) * 0.35
		if _flash <= 0.0:
			_beam.visible = false
