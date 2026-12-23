extends RefCounted

signal cleared(groups: Array, counts: Array, chain: int)
signal garbage_removed(kind: String)
signal hazardous_swap(kind: String)
signal row_raised
signal chain_ended(chain: int)

const COLS := 8
const ROWS := 12
const PLAYABLE := ROWS - 1
const DIRECTIONS := [Vector2i.RIGHT, Vector2i.DOWN]

var grid: Array = []
var rng: RandomNumberGenerator
var cursor := Vector2i(3, 9)
var rise := 0.0
var minimum := 3
var chain := 0
var waves: Array = []
var garbage: Dictionary = {}
var next_id := 0
var falling := 0.0
var overflow := false
var queued: Array = []
var pending_hazards: Array[Callable] = []
# Enemy whose attack is resolving; garbage queued meanwhile shows its symbol.
var attacker := ""
var wave_hit_garbage := false


func _init(random: RandomNumberGenerator) -> void:
	rng = random
	for y in ROWS:
		grid.append(_fresh_row(y) if y >= ROWS - 5 else _empty_row())


func _empty_row() -> Array:
	var row := []
	row.resize(COLS)
	return row


func _block(color: int) -> Dictionary:
	next_id += 1
	return {"id": next_id, "color": color}


func cell(p: Vector2i) -> Variant:
	if p.x < 0 or p.x >= COLS or p.y < 0 or p.y >= ROWS:
		return null
	return grid[p.y][p.x]


func _fresh_row(y: int) -> Array:
	var row := []
	for x in COLS:
		var colors := [0, 1, 2, 3, 4, 5]
		if x >= 2 and row[x - 1].color == row[x - 2].color:
			colors.erase(row[x - 1].color)
		var above: Variant = cell(Vector2i(x, y - 1))
		var upper: Variant = cell(Vector2i(x, y - 2))
		if above != null and upper != null and above.has("color") and upper.get("color", -1) == above.color:
			colors.erase(above.color)
		row.append(_block(colors[rng.randi_range(0, colors.size() - 1)]))
	return row


func _match_color(p: Vector2i) -> int:
	var block: Variant = cell(p)
	if p.y >= PLAYABLE or block == null or block.has("piece") or block.has("claimed") or block.get("motion", 0.0) > 0.0:
		return -1
	for y in range(p.y + 1, ROWS):
		var below: Variant = grid[y][p.x]
		if below == null or below.has("claimed") or below.get("motion", 0.0) > 0.0:
			return -1
		if below.has("piece"):
			break
	return 6 if block.get("mark") == "sand" else block.color


func find_matches() -> Array:
	var groups := []
	for y in PLAYABLE:
		for x in COLS:
			var start := Vector2i(x, y)
			var color := _match_color(start)
			if color < 0:
				continue
			for direction: Vector2i in DIRECTIONS:
				if _match_color(start - direction) == color:
					continue
				var run := [start]
				var p := start + direction
				while _match_color(p) == color:
					run.append(p)
					p += direction
				if run.size() < minimum:
					continue
				# Keep intact runs; merge intersections transitively for clear awards.
				var group := {"runs": [run], "cells": {}}
				for point: Vector2i in run:
					group.cells[point] = true
				for index in range(groups.size() - 1, -1, -1):
					var other: Dictionary = groups[index]
					if other.cells.keys().any(func(point: Vector2i) -> bool: return group.cells.has(point)):
						group.cells.merge(other.cells)
						group.runs.append_array(other.runs)
						groups.remove_at(index)
				groups.append(group)
	return groups


func claim_matches(depth: int = 1) -> bool:
	var groups := find_matches()
	if groups.is_empty():
		return false
	var cells := {}
	var counts := [0, 0, 0, 0, 0, 0]
	var adjacent := {}
	for group: Dictionary in groups:
		cells.merge(group.cells)
	for p: Vector2i in cells:
		var block: Dictionary = cell(p)
		if block.get("mark") != "sand":
			counts[block.color] += 1
		block.claimed = true
		for offset: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var other: Variant = cell(p + offset)
			if other != null and other.has("piece"):
				adjacent[other.piece] = true
	var order := cells.keys()
	order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	waves.append({"groups": groups, "counts": counts, "adjacent": adjacent, "order": order, "index": 0, "time": 0.4, "depth": depth})
	chain = maxi(chain, depth)
	return true


func swap() -> bool:
	var left: Variant = cell(cursor)
	var right: Variant = cell(cursor + Vector2i.RIGHT)
	if left == null and right == null:
		return false
	for block: Variant in [left, right]:
		if block != null and (block.has("piece") or block.has("claimed") or block.get("motion", 0.0) > 0.0 or block.get("mark") == "goop"):
			return false
	var sides := [left, right]
	for i in 2:
		var block: Variant = sides[i]
		if block != null:
			if block.get("mark") == "curse":
				hazardous_swap.emit("curse")
			block.slide = 1 if i == 0 else -1
			block.motion = 0.09
	grid[cursor.y][cursor.x] = right
	grid[cursor.y][cursor.x + 1] = left
	return true


func move(delta: Vector2i) -> void:
	cursor = (cursor + delta).clamp(Vector2i.ZERO, Vector2i(COLS - 2, PLAYABLE - 1))


func _can_hint(x: int, y: int) -> bool:
	var left: Variant = grid[y][x]
	var right: Variant = grid[y][x + 1]
	if left == right:
		return false
	for block: Variant in [left, right]:
		if block != null and (block.has("piece") or block.has("claimed") or block.has("motion") or block.get("mark") in ["goop", "curse", "ignite"]):
			return false
	return left == null or right == null or left.color != right.color or left.get("mark") != right.get("mark")


func _exchange(x: int, y: int) -> void:
	var left: Variant = grid[y][x]
	grid[y][x] = grid[y][x + 1]
	grid[y][x + 1] = left


func _run_size(p: Vector2i, color: int) -> int:
	if color < 0:
		return 0
	var longest := 1
	for axis: Vector2i in DIRECTIONS:
		var count := 1
		for direction: Vector2i in [axis, -axis]:
			var other := p + direction
			while _match_color(other) == color:
				count += 1
				other += direction
		longest = maxi(longest, count)
	return longest


func match_hint(preferred := [], allow_setup := false) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_score := 0
	for y in range(PLAYABLE - 1, -1, -1):
		for x in COLS - 1:
			if not _can_hint(x, y):
				continue
			_exchange(x, y)
			var value := 0
			for point: Vector2i in [Vector2i(x, y), Vector2i(x + 1, y), Vector2i(x, y - 1), Vector2i(x + 1, y - 1)]:
				var color := _match_color(point)
				var length := _run_size(point, color)
				if length >= minimum:
					value += length * (4 if color in preferred else 1)
			_exchange(x, y)
			if value > best_score:
				best = Vector2i(x, y)
				best_score = value
	if best.x >= 0 or not allow_setup:
		return best
	for y in range(PLAYABLE - 1, -1, -1):
		for x in COLS - 1:
			if not _can_hint(x, y) or cell(Vector2i(x, y + 1)) == null or cell(Vector2i(x + 1, y + 1)) == null:
				continue
			_exchange(x, y)
			var after := match_hint(preferred)
			_exchange(x, y)
			if after.x >= 0 and after != Vector2i(x, y):
				return Vector2i(x, y)
	return best


func add_garbage(width: int, height: int, kind := "normal", source := "") -> void:
	queued.append({"width": width, "height": height, "kind": kind, "source": source if not source.is_empty() else attacker, "x": rng.randi_range(0, COLS - width)})


func _place_garbage() -> void:
	overflow = false
	while not queued.is_empty():
		var entry: Dictionary = queued[0]
		for y in entry.height:
			for x in range(entry.x, entry.x + entry.width):
				if grid[y][x] != null:
					overflow = true
					return
		next_id += 1
		var piece := {"kind": entry.kind, "source": entry.get("source", ""), "cells": [], "hits": 3 if entry.kind == "egg" else (2 if entry.kind == "tough" else 1)}
		if entry.kind == "egg":
			piece.fuse = 15.0
		for y in entry.height:
			for x in range(entry.x, entry.x + entry.width):
				var p := Vector2i(x, y)
				piece.cells.append(p)
				grid[y][x] = {"id": next_id, "piece": next_id}
		garbage[next_id] = piece
		queued.pop_front()
		if _gravity():
			falling = 0.1
			return


func _convert(id: int, reveal: bool) -> void:
	var piece: Dictionary = garbage[id]
	for p: Vector2i in piece.cells:
		var block := _block(rng.randi_range(0, 5)) if reveal else {}
		if reveal:
			block.motion = 0.15
			if piece.kind == "sand":
				block.mark = "sand"
		grid[p.y][p.x] = block if reveal else null
	garbage.erase(id)
	garbage_removed.emit(piece.kind)


func _gravity() -> bool:
	var moved := false
	var processed := {}
	for y in range(PLAYABLE - 1, -1, -1):
		for x in COLS:
			var block: Variant = grid[y][x]
			if block == null or block.has("claimed") or block.get("motion", 0.0) > 0.0:
				continue
			if block.has("piece"):
				var id: int = block.piece
				if processed.has(id):
					continue
				processed[id] = true
				var piece: Dictionary = garbage[id]
				var supported := false
				for p: Vector2i in piece.cells:
					var below: Variant = cell(p + Vector2i.DOWN)
					if p.y == PLAYABLE - 1 or (below != null and below.get("piece", -1) != id):
						supported = true
						break
				if not supported:
					for p: Vector2i in piece.cells:
						grid[p.y][p.x] = null
					for i in piece.cells.size():
						var p: Vector2i = piece.cells[i] + Vector2i.DOWN
						piece.cells[i] = p
						grid[p.y][p.x] = {"id": id, "piece": id, "drop": true, "motion": 0.1}
					moved = true
				elif piece.kind == "chest" and piece.cells.any(func(p: Vector2i) -> bool: return p.y == PLAYABLE - 1):
					_convert(id, false)
					moved = true
			elif y + 1 < ROWS and grid[y + 1][x] == null:
				grid[y + 1][x] = block
				grid[y][x] = null
				block.drop = true
				block.motion = 0.1
				moved = true
	return moved


func mark_cells(mark: String, count: int, colors := []) -> void:
	var candidates := []
	for y in PLAYABLE:
		for block: Variant in grid[y]:
			if block != null and block.has("color") and not block.has("claimed") and not block.has("mark") and (colors.is_empty() or block.color in colors):
				candidates.append(block)
	for i in mini(count, candidates.size()):
		var index := rng.randi_range(0, candidates.size() - 1)
		candidates[index].mark = mark
		if mark == "bomb":
			candidates[index].fuse = 8.0
		candidates.remove_at(index)


func mark_color(mark: String, colors: Array) -> void:
	for y in PLAYABLE:
		for block: Variant in grid[y]:
			if block != null and block.get("color", -1) in colors and not block.has("claimed"):
				block.mark = mark
				block.erase("fuse")


func destroy_top_color(color: int) -> bool:
	for y in PLAYABLE:
		if not grid[y].any(func(block: Variant) -> bool: return block != null):
			continue
		var removed := false
		for x in COLS:
			var block: Variant = grid[y][x]
			if block != null and block.get("color", -1) == color and not block.has("claimed"):
				grid[y][x] = null
				removed = true
		return removed
	return false


func replace_bottom_with_bone(source := "") -> void:
	var row := PLAYABLE - 1
	for y in range(PLAYABLE - 1, -1, -1):
		if grid[y].any(func(block: Variant) -> bool: return block != null):
			row = y
			break
	for x in COLS:
		var block: Variant = grid[row][x]
		if block == null or block.has("color"):
			next_id += 1
			grid[row][x] = {"id": next_id, "piece": next_id}
			garbage[next_id] = {"kind": "bone", "source": source, "cells": [Vector2i(x, row)], "hits": 1}


func mark_count(mark: String) -> int:
	var total := 0
	for y in PLAYABLE:
		for block: Variant in grid[y]:
			if block != null and block.get("mark") == mark and not block.has("claimed"):
				total += 1
	return total


func erase_row(combo := true) -> Array:
	var erased := []
	for x in COLS:
		var block: Variant = grid[cursor.y][x]
		if block != null and block.has("color") and not block.has("claimed"):
			erased.append(block.color)
			grid[cursor.y][x] = null
	if combo:
		chain = maxi(chain, 1)
	return erased


func setup_bonus(pieces: Array) -> void:
	grid.clear()
	for y in ROWS:
		grid.append(_empty_row())
	for y in range(ROWS - 7, ROWS):
		grid[y] = _fresh_row(y)
	for entry: Array in pieces:
		add_garbage(entry[0].x, entry[0].y, "normal", entry[1])


func filled_rows() -> int:
	var total := 0
	for y in PLAYABLE:
		if grid[y].any(func(block: Variant) -> bool: return block != null and not block.has("claimed")):
			total += 1
	return total


func top_occupied(rows := 1) -> bool:
	for y in rows:
		if grid[y].any(func(block: Variant) -> bool: return block != null):
			return true
	return false


func busy() -> bool:
	return not waves.is_empty() or falling > 0.0


func advance(dt: float, speed: float) -> void:
	falling = maxf(0.0, falling - dt)
	for y in PLAYABLE:
		for x in COLS:
			var block: Variant = grid[y][x]
			if block == null:
				continue
			if block.has("motion"):
				block.motion -= dt
				if block.motion <= 0.00001:
					block.erase("motion")
					block.erase("drop")
					block.erase("slide")
			if block.has("fuse") and not block.has("claimed"):
				block.fuse -= dt
				if block.fuse <= 0:
					grid[y][x] = null
					hazardous_swap.emit("bomb")
	for id: int in garbage.keys():
		var piece: Dictionary = garbage[id]
		if piece.has("fuse"):
			piece.fuse -= dt
			if piece.fuse <= 0:
				_convert(id, false)
				hazardous_swap.emit("egg")
	for wave: Dictionary in waves.duplicate():
		wave.time -= dt
		while wave.time <= 0.00001 and wave.index < wave.order.size():
			var p: Vector2i = wave.order[wave.index]
			grid[p.y][p.x] = null
			wave.index += 1
			wave.time += 0.08
		if wave.index >= wave.order.size() and wave.time <= 0.00001:
			waves.erase(wave)
			wave_hit_garbage = not wave.adjacent.is_empty()
			for id: int in wave.adjacent:
				if garbage.has(id) and garbage[id].kind not in ["chest", "trick"]:
					garbage[id].hits -= 1
					if garbage[id].hits <= 0:
						_convert(id, true)
			cleared.emit(wave.groups, wave.counts, wave.depth)
	if falling > 0.0:
		return
	var depth := 1 if chain == 0 else chain + 1
	if claim_matches(depth if waves.is_empty() else 1):
		return
	if _gravity():
		falling = 0.1
		return
	if not waves.is_empty() or grid.any(func(row: Array) -> bool: return row.any(func(block: Variant) -> bool: return block != null and block.get("motion", 0.0) > 0.0)):
		return
	if chain > 0:
		var finished := chain
		chain = 0
		chain_ended.emit(finished)
	if not pending_hazards.is_empty():
		pending_hazards.pop_front().call()
		return
	_place_garbage()
	if falling > 0.0 or top_occupied() or overflow:
		return
	rise += dt * speed
	if rise >= 1.0:
		rise -= 1.0
		grid.pop_front()
		grid.append(_fresh_row(ROWS - 1))
		for piece: Dictionary in garbage.values():
			for i in piece.cells.size():
				piece.cells[i] += Vector2i.UP
		move(Vector2i.UP)
		row_raised.emit()
