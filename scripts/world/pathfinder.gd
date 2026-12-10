class_name Pathfinder
extends RefCounted
## Grid path planner for the big machines (heavy unit, MX-3) on the valley floor.
## Solid: the ship, boulders, the lake, planted beds and anything else `Works.path_blockers()` lists.
## When the straight run is clear it is used as is; otherwise A* on a 1 m grid, then the path is
## shortened by cutting corners where the line between two points stays clear.

const CELL := 1.0
const HALF := 100  # cells from the origin to the edge
const CLEARANCE := 1.2  # added to every circle: half the machine's width

var _grid := AStarGrid2D.new()
var _sig := ""
var _circles: Array = []
var _rects: Array = []
## Last plan, reused while the goal and the world stay the same.
var _goal := Vector2(INF, INF)
var _path: PackedVector2Array = PackedVector2Array()


func _init() -> void:
	_grid.region = Rect2i(-HALF, -HALF, HALF * 2 + 1, HALF * 2 + 1)
	_grid.cell_size = Vector2(CELL, CELL)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()


## circles: [{pos, r}], rects: [Rect2]. Rebuilds the grid only when they change.
func set_world(circles: Array, rects: Array) -> void:
	var parts := PackedStringArray()
	for c: Dictionary in circles:
		var cp: Vector2 = c["pos"]
		parts.append("%d,%d,%d" % [roundi(cp.x * 2.0), roundi(cp.y * 2.0), roundi(float(c["r"]) * 2.0)])
	for rc: Rect2 in rects:
		parts.append(str(rc))
	var sig := ";".join(parts)
	if sig == _sig:
		return
	_sig = sig
	_circles = circles.duplicate()
	_rects = rects.duplicate()
	_grid.fill_solid_region(_grid.region, false)
	for c: Dictionary in circles:
		var cp: Vector2 = c["pos"]
		var r := float(c["r"]) + CLEARANCE
		var lo := _cell(cp - Vector2(r, r))
		var hi := _cell(cp + Vector2(r, r))
		for x in range(lo.x, hi.x + 1):
			for y in range(lo.y, hi.y + 1):
				if _grid.is_in_boundsv(Vector2i(x, y)) and _center(Vector2i(x, y)).distance_to(cp) <= r:
					_grid.set_point_solid(Vector2i(x, y), true)
	for rc: Rect2 in rects:
		var g := rc.grow(CLEARANCE * 0.5)
		var lo := _cell(g.position)
		var hi := _cell(g.end)
		for x in range(lo.x, hi.x + 1):
			for y in range(lo.y, hi.y + 1):
				if _grid.is_in_boundsv(Vector2i(x, y)):
					_grid.set_point_solid(Vector2i(x, y), true)
	_goal = Vector2(INF, INF)


## True when the straight run a→b crosses nothing solid (ends that start inside a shape are let out).
func clear_line(a: Vector2, b: Vector2) -> bool:
	for c: Dictionary in _circles:
		var cp: Vector2 = c["pos"]
		var r := float(c["r"]) + CLEARANCE * 0.8
		if a.distance_to(cp) < r or b.distance_to(cp) < r:
			continue
		if _seg_dist(cp, a, b) < r:
			return false
	for rc: Rect2 in _rects:
		if rc.has_point(a) or rc.has_point(b):
			continue
		if _seg_hits_rect(a, b, rc):
			return false
	return true


## Where to head next on the way from p to `to`.
func next(p: Vector2, to: Vector2) -> Vector2:
	if clear_line(p, to):
		return to
	if _goal.distance_to(to) > 0.3 or _path.is_empty() or not _on_path(p):
		_plan(p, to)
	# Drop waypoints already reached, then look as far ahead as the line stays clear.
	while _path.size() > 1 and p.distance_to(_path[0]) < 0.6:
		_path.remove_at(0)
	if _path.is_empty():
		return to
	var best := _path[0]
	for i in range(1, _path.size()):
		if clear_line(p, _path[i]):
			best = _path[i]
		else:
			break
	return best


func _on_path(p: Vector2) -> bool:
	return p.distance_to(_path[0]) < 6.0 and clear_line(p, _path[0])


func _plan(p: Vector2, to: Vector2) -> void:
	_goal = to
	var a := _free_near(_cell(p))
	var b := _free_near(_cell(to))
	_path = PackedVector2Array()
	if a == Vector2i(9999, 9999) or b == Vector2i(9999, 9999):
		_path.append(to)
		return
	var cells := _grid.get_id_path(a, b, true)
	if cells.is_empty():
		_path.append(to)
		return
	for c in cells:
		_path.append(_center(c))
	_path.append(to)
	# Corner cutting: keep only the points where the line would otherwise hit something.
	var out := PackedVector2Array()
	var anchor := p
	var i := 0
	while i < _path.size():
		var j := _path.size() - 1
		while j > i and not clear_line(anchor, _path[j]):
			j -= 1
		out.append(_path[j])
		anchor = _path[j]
		i = j + 1
	_path = out


func _free_near(c: Vector2i) -> Vector2i:
	c = c.clamp(Vector2i(-HALF, -HALF), Vector2i(HALF, HALF))
	if not _grid.is_point_solid(c):
		return c
	for r in range(1, 30):
		var best := Vector2i(9999, 9999)
		var bd := INF
		for x in range(-r, r + 1):
			for y in range(-r, r + 1):
				if absi(x) != r and absi(y) != r:
					continue
				var q := c + Vector2i(x, y)
				if _grid.is_in_boundsv(q) and not _grid.is_point_solid(q):
					var d := Vector2(x, y).length()
					if d < bd:
						bd = d
						best = q
		if bd < INF:
			return best
	return Vector2i(9999, 9999)


func _cell(p: Vector2) -> Vector2i:
	return Vector2i(roundi(p.x / CELL), roundi(p.y / CELL))


func _center(c: Vector2i) -> Vector2:
	return Vector2(c.x * CELL, c.y * CELL)


static func _seg_dist(c: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 0.0001:
		return c.distance_to(a)
	var t := clampf((c - a).dot(ab) / l2, 0.0, 1.0)
	return c.distance_to(a + ab * t)


static func _seg_hits_rect(a: Vector2, b: Vector2, rc: Rect2) -> bool:
	var steps := int(ceil(a.distance_to(b) / 0.5)) + 1
	for i in steps + 1:
		if rc.has_point(a.lerp(b, float(i) / float(steps))):
			return true
	return false
