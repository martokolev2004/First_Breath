class_name Snapshots
extends RefCounted
## E-1's camera archive: one picture per discovery note, taken from the game view without the
## interface and kept next to the saves (user://snaps/<campaign>/<entry id>.jpg).

const W := 640
const H := 360


static func dir() -> String:
	return "user://snaps/%s" % str(GameState.data.get("campaign_id", "legacy"))


static func path(id: String) -> String:
	return "%s/%s.jpg" % [dir(), id.validate_filename()]


static func has(id: String) -> bool:
	return FileAccess.file_exists(path(id))


static func save(id: String, img: Image, lens := false) -> void:
	DirAccess.make_dir_recursive_absolute(dir())
	var im := img.duplicate() as Image
	if im.is_compressed():
		im.decompress()
	im.convert(Image.FORMAT_RGB8)
	im.resize(W, H, Image.INTERPOLATE_BILINEAR)
	if lens:
		_lens_frame(im)
	im.save_jpg(path(id), 0.88)


## E-1's viewfinder: corner brackets, a red record dot and a thin centre cross.
static func _lens_frame(im: Image) -> void:
	var c := Color(1.0, 0.93, 0.78)
	var m := 18
	var l := 42
	var t := 3
	for corner: Vector2i in [Vector2i(m, m), Vector2i(W - m, m), Vector2i(m, H - m), Vector2i(W - m, H - m)]:
		var sx := 1 if corner.x < W / 2 else -1
		var sy := 1 if corner.y < H / 2 else -1
		var hx: int = corner.x if sx > 0 else corner.x - l
		var vy: int = corner.y if sy > 0 else corner.y - l
		im.fill_rect(Rect2i(hx, corner.y if sy > 0 else corner.y - t, l, t), c)
		im.fill_rect(Rect2i(corner.x if sx > 0 else corner.x - t, vy, t, l), c)
	im.fill_rect(Rect2i(W / 2 - 9, H / 2, 18, 1), Color(c, 0.7))
	im.fill_rect(Rect2i(W / 2, H / 2 - 9, 1, 18), Color(c, 0.7))
	for y in range(-5, 6):
		for x in range(-5, 6):
			if x * x + y * y <= 25:
				im.set_pixel(m + 16 + x, m + 16 + y, Color(0.95, 0.2, 0.15))


static func load_texture(id: String) -> Texture2D:
	if not has(id):
		return null
	var im := Image.load_from_file(path(id))
	return ImageTexture.create_from_image(im) if im != null else null
