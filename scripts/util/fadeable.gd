class_name Fadeable
extends Node3D
## A group of meshes that turns see-through when it hides the explorer from the camera.
## Collision bodies point back here through the "fade_target" meta.

var _faded := false
var _meshes: Array[MeshInstance3D] = []
var _labels: Array[Label3D] = []
var _orig: Dictionary = {}
var _fade_mats: Dictionary = {}
var _collected := false


func register_body(body: CollisionObject3D) -> void:
	body.set_meta("fade_target", self)
	body.collision_layer |= 4


func set_faded(on: bool) -> void:
	if on == _faded:
		return
	_faded = on
	if not _collected:
		_collect(self)
		_collected = true
	for l in _labels:
		if is_instance_valid(l):
			l.visible = not on
	for mi in _meshes:
		if not is_instance_valid(mi):
			continue
		if on:
			if not _orig.has(mi):
				_orig[mi] = mi.material_override
			var src: Material = _orig[mi]
			if src == null:
				continue
			if not _fade_mats.has(src):
				_fade_mats[src] = _make_fade(src)
			mi.material_override = _fade_mats[src]
		elif _orig.has(mi):
			mi.material_override = _orig[mi]


func _collect(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D and not c.has_meta("no_fade"):
			_meshes.append(c)
		elif c is Label3D:
			_labels.append(c)
		_collect(c)


func _make_fade(src: Material) -> Material:
	if src is StandardMaterial3D:
		var m: StandardMaterial3D = (src as StandardMaterial3D).duplicate()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color.a = 0.22
		m.cull_mode = BaseMaterial3D.CULL_BACK
		return m
	return src
