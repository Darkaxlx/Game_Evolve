@tool
class_name SpatialHash
extends RefCounted



var cell_size: float
var _cells: Dictionary = {}
var _pos: Dictionary = {}
var _cell_of: Dictionary = {}


func _init(size: float = 2.0) -> void :
	cell_size = maxf(size, 0.01)


func insert(handle: int, p: Vector2) -> void :
	if _pos.has(handle):
		move(handle, p)
		return
	var key: = _key(p)
	var cell: Array = _cells.get(key, [])
	if cell.is_empty():
		_cells[key] = cell
	cell.append(handle)
	_pos[handle] = p
	_cell_of[handle] = key


func remove(handle: int) -> void :
	if not _pos.has(handle):
		return
	var key: Vector2i = _cell_of[handle]
	var cell: Array = _cells.get(key, [])
	cell.erase(handle)
	if cell.is_empty():
		_cells.erase(key)
	_pos.erase(handle)
	_cell_of.erase(handle)


func move(handle: int, p: Vector2) -> void :
	if not _pos.has(handle):
		insert(handle, p)
		return
	var key: = _key(p)
	if _cell_of[handle] == key:
		_pos[handle] = p
		return
	remove(handle)
	insert(handle, p)


func has(handle: int) -> bool:
	return _pos.has(handle)


func position_of(handle: int) -> Vector2:
	return _pos.get(handle, Vector2.ZERO)


func size() -> int:
	return _pos.size()


func clear() -> void :
	_cells.clear()
	_pos.clear()
	_cell_of.clear()



func query_radius(center: Vector2, radius: float) -> Array[int]:
	var out: Array[int] = []
	var r2: = radius * radius
	var lo: = _key(center - Vector2(radius, radius))
	var hi: = _key(center + Vector2(radius, radius))
	for cx in range(lo.x, hi.x + 1):
		for cy in range(lo.y, hi.y + 1):
			var key: = Vector2i(cx, cy)
			if not _cells.has(key):
				continue
			var cell: Array = _cells[key]
			for h in cell:
				var p: Vector2 = _pos[h]
				if p.distance_squared_to(center) <= r2:
					out.append(h)
	return out


func _key(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / cell_size), floori(p.y / cell_size))
