extends RefCounted

signal cleared(groups: Array, counts: Array, chain: int)
signal garbage_removed(kind: String)
signal hazardous_swap(kind: String)
signal row_raised
signal chain_ended(chain: int)
# A garbage piece hit the stack after dropping at least one row (drives the board shake).
signal garbage_landed(id: int, cells: int)
# Visual only: a converting garbage cell just turned back into a block.
signal garbage_revealed(cell: Vector2i, kind: String)

const COLS := 8
const ROWS := 12
const PLAYABLE := ROWS - 1
const WOLF_COLOR := 7 # Pack Tactics wolf blocks only match each other (sand blocks match as 6)
const DIRECTIONS := [Vector2i.RIGHT, Vector2i.DOWN]
# Panel de Pon style timing, in seconds. Unsupported blocks hover, then plummet.
const HANG_TIME := 0.2
const FALL_RATE := 60.0
const LAND_TIME := 0.16
const CLEAR_FLASH := 0.4
# A landed chainable block stays chainable this long while a block next to it is still moving, so a
# block swapped into the gap that is still sliding (or dropping) can complete the chain.
const CHAIN_GRACE := 0.35
const CLEAR_POP := 0.08
const GARBAGE_FLASH := 0.9
const GARBAGE_REVEAL := 0.15
# Revealed garbage blocks wait this long before gravity takes them.
const GARBAGE_HANG := 0.45
# Incoming garbage waits this long as a warning icon above the board, then drops straight in.
const GARBAGE_WARN := 1.2
# The Giant's stomp lowers the whole stack this many rows; the slide-down plays at SINK_SPEED rows per second.
const STOMP_ROWS := 2
const SINK_SPEED := 10.0

var grid: Array = []
var rng: RandomNumberGenerator
var cursor := Vector2i(3, 9)
var rise := 0.0
var minimum := 3
# While set, runs of exactly 3 that the 4+ rule stops from clearing flash red once as they form.
var flash_short := false
var short_runs := {} # runs of 3 seen on the last scan, so each one flashes only when it forms
const REJECT_FLASH := 0.6
var chain := 0
var waves: Array = []
var garbage: Dictionary = {}
var next_id := 0
# Rows of the queued garbage that cannot enter the board at all.
var blocked_rows := 0
var queued: Array = []
var warn_time := GARBAGE_WARN
var pending_hazards: Array[Callable] = []
# Enemy whose attack is resolving; garbage queued meanwhile shows its symbol.
var attacker := ""
var wave_hit_garbage := false
# Rows pushed below the incoming row by a stomp, nearest first; they rise back before any fresh row.
var buried: Array = []
# Visual offset (in rows) left over from a stomp: the stack is drawn this much higher and slides down.
var sink := 0.0
# How long revealed garbage blocks hang before falling (Wings of Righteousness adds a second).
var reveal_hang := GARBAGE_HANG
var spawn_marks := {} # mark -> chance that a block in a new row carries it (skull, curse)
var cleared_marks := {} # marks among the blocks of the wave that just cleared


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
		var block := _block(colors[rng.randi_range(0, colors.size() - 1)])
		for mark: String in spawn_marks:
			if not block.has("mark") and rng.randf() < spawn_marks[mark]:
				block.mark = mark
		row.append(block)
	return row


func _match_color(p: Vector2i) -> int:
	var block: Variant = cell(p)
	if p.y >= PLAYABLE or block == null or block.has("piece") or not _resting(block):
		return -1
	for y in range(p.y + 1, ROWS):
		var below: Variant = grid[y][p.x]
		if below == null or below.has("piece") or below.has("pending"):
			if below == null:
				return -1
			break
		if not _resting(below):
			return -1
	if block.get("mark") == "wolf":
		return WOLF_COLOR
	return 6 if block.get("mark") == "sand" else block.color


# A block that is in place: not clearing, sliding, hovering, falling or being revealed.
static func _resting(block: Dictionary) -> bool:
	return not (block.has("claimed") or block.has("hang") or block.has("fall") or block.has("pending") or block.get("motion", 0.0) > 0.0)


func find_matches() -> Array:
	var groups := []
	var short := {}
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
					if flash_short and run.size() == 3:
						short[[start, direction]] = run
					continue
				# Keep intact runs; merge intersections transitively for clear awards.
				var group := {"runs": [run], "cells": {}, "color": color}
				for point: Vector2i in run:
					group.cells[point] = true
				for index in range(groups.size() - 1, -1, -1):
					var other: Dictionary = groups[index]
					if other.cells.keys().any(func(point: Vector2i) -> bool: return group.cells.has(point)):
						group.cells.merge(other.cells)
						group.runs.append_array(other.runs)
						groups.remove_at(index)
				groups.append(group)
	for key: Array in short:
		if not short_runs.has(key):
			for p: Vector2i in short[key]:
				grid[p.y][p.x].reject = REJECT_FLASH
	short_runs = short
	return groups


# Matches containing a chain-flagged block (one that fell after a clear) extend the chain.
func claim_matches(depth: int = 0) -> bool:
	var groups := find_matches()
	if groups.is_empty():
		return false
	if depth <= 0:
		depth = 1
		for group: Dictionary in groups:
			for p: Vector2i in group.cells:
				if cell(p).has("chain"):
					depth = chain + 1
	var cells := {}
	var counts := [0, 0, 0, 0, 0, 0]
	var adjacent := {}
	var marks := {}
	for group: Dictionary in groups:
		cells.merge(group.cells)
	for p: Vector2i in cells:
		var block: Dictionary = cell(p)
		if block.has("mark"):
			marks[block.mark] = marks.get(block.mark, 0) + 1
		if block.get("mark") not in ["sand", "wolf"]:
			counts[block.color] += 1
		block.claimed = true
		for offset: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var other: Variant = cell(p + offset)
			if other != null and other.has("piece") and p.y + offset.y < PLAYABLE:
				adjacent[other.piece] = true
	for id: int in adjacent:
		if garbage.has(id) and garbage[id].kind not in ["chest", "trick"] and not garbage[id].has("converting"):
			garbage[id].hits -= 1
			if garbage[id].hits <= 0:
				_convert(id, true)
	var order := cells.keys()
	order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	waves.append({"groups": groups, "counts": counts, "adjacent": adjacent, "order": order, "index": 0, "time": CLEAR_FLASH, "depth": depth, "marks": marks})
	chain = maxi(chain, depth)
	return true


func swap() -> bool:
	var left: Variant = cell(cursor)
	var right: Variant = cell(cursor + Vector2i.RIGHT)
	if left == null and right == null:
		return false
	for block: Variant in [left, right]:
		if block != null and (block.has("piece") or not _resting(block) or block.get("mark") == "goop"):
			return false
	var sides := [left, right]
	for i in 2:
		var block: Variant = sides[i]
		if block != null:
			block.erase("chain")
			block.erase("grace")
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
		if block != null and (block.has("piece") or not _resting(block) or block.has("motion") or block.get("mark") in ["goop", "curse", "ignite"]):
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
	queued.append({"width": width, "height": height, "kind": kind, "source": source if not source.is_empty() else attacker, "x": rng.randi_range(0, COLS - width), "warn": warn_time})


# Garbage drops in from above the board: its bottom row enters the top row already falling and
# the rest follows from above. A piece that does not fit stops with the extra rows above the ceiling.
func _place_garbage() -> void:
	blocked_rows = 0
	if queued.is_empty() or queued[0].get("warn", 0.0) > 0.00001:
		return
	var entry: Dictionary = queued[0]
	for x in range(entry.x, entry.x + entry.width):
		if grid[0][x] != null:
			blocked_rows = entry.height
			return
	next_id += 1
	var piece := {"kind": entry.kind, "source": entry.get("source", ""), "cells": [], "x": entry.x, "width": entry.width, "overflow": entry.height - 1, "fall": 0.0, "dropped": 1, "hits": 3 if entry.kind == "egg" else (2 if entry.kind == "tough" else 1)}
	if entry.kind == "egg":
		piece.fuse = 15.0
	for x in range(entry.x, entry.x + entry.width):
		piece.cells.append(Vector2i(x, 0))
		grid[0][x] = {"id": next_id, "piece": next_id}
	garbage[next_id] = piece
	queued.pop_front()


func overflow_rows() -> int:
	var rows := blocked_rows
	for piece: Dictionary in garbage.values():
		rows += piece.get("overflow", 0)
	return rows


func _convert(id: int, reveal: bool) -> void:
	if reveal:
		garbage[id].converting = {"time": GARBAGE_FLASH, "index": 0}
		return
	var piece: Dictionary = garbage[id]
	for p: Vector2i in piece.cells:
		grid[p.y][p.x] = null
	# Nothing may leave a hole in the incoming row, or blocks above would fall into it.
	for p: Vector2i in piece.cells:
		if p.y >= PLAYABLE:
			grid[p.y][p.x] = _filler(grid[p.y], p.x, grid[p.y - 1][p.x], buried[0][p.x] if not buried.is_empty() else null)
	_unbury(id)
	garbage.erase(id)
	garbage_removed.emit(piece.kind)


# Order clearing garbage turns back into blocks: bottom row first, right to left within a row.
static func reveal_order(cells: Array) -> Array:
	var order := cells.duplicate()
	order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y > b.y or (a.y == b.y and a.x > b.x))
	return order


# Flashing garbage reveals one block at a time; the blocks stay put until every cell is revealed.
# A random colour for a revealed garbage cell that can't complete 3 in a row (either direction) with
# the piece's other revealed cells, so cleared garbage never contains a ready-made match.
static func reveal_color(colors: Dictionary, p: Vector2i, random: RandomNumberGenerator) -> int:
	var allowed: Array = []
	for color in 6:
		var ok := true
		for axis: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			var run := 1
			for step: int in [-1, 1]:
				var q: Vector2i = p + axis * step
				while colors.get(q, -1) == color:
					run += 1
					q += axis * step
			ok = ok and run < 3
		if ok:
			allowed.append(color)
	return allowed[random.randi_range(0, allowed.size() - 1)]


func _advance_conversion(id: int, dt: float) -> void:
	var piece: Dictionary = garbage[id]
	var state: Dictionary = piece.converting
	state.time -= dt
	var order := reveal_order(piece.cells)
	while state.time <= 0.00001 and state.index < order.size():
		var p: Vector2i = order[state.index]
		if not state.has("colors"):
			state.colors = {}
		# Sun Sprite garbage clears into Sun blocks only.
		var color := 3 if piece.kind == "sun" else reveal_color(state.colors, p, rng)
		state.colors[p] = color
		var block := _block(color)
		block.pending = true
		if piece.kind == "sand":
			block.mark = "sand"
		grid[p.y][p.x] = block
		garbage_revealed.emit(p, piece.kind)
		state.index += 1
		state.time += GARBAGE_REVEAL
	if state.index < piece.cells.size() or state.time > 0.00001:
		return
	_unbury(id)
	for p: Vector2i in piece.cells:
		var block: Dictionary = grid[p.y][p.x]
		block.erase("pending")
		if p.y >= PLAYABLE:
			continue
		block.chain = true
		block.hang = reveal_hang
		block.fresh = true
		_flag_above(p)
	if piece.get("overflow", 0) > 0:
		queued.push_front({"width": piece.width, "height": piece.overflow, "kind": piece.kind, "source": piece.source, "x": piece.x, "warn": 0.0})
	garbage.erase(id)
	garbage_removed.emit(piece.kind)


func _flag_above(p: Vector2i) -> void:
	for y in range(p.y - 1, -1, -1):
		var block: Variant = grid[y][p.x]
		if block == null or block.has("piece"):
			return
		if not block.has("claimed"):
			block.chain = true


func _supported(id: int) -> bool:
	if garbage[id].get("sunk", 0) > 0:
		return true
	for p: Vector2i in garbage[id].cells:
		var below: Variant = cell(p + Vector2i.DOWN)
		if p.y >= PLAYABLE - 1 or (below != null and below.get("piece", -1) != id and not _falling(below)):
			return true
	return false


# Something already dropping this frame; whatever rests on it falls with it instead of hanging.
func _falling(entry: Variant) -> bool:
	if entry == null:
		return false
	if entry.has("piece"):
		return garbage.has(entry.piece) and garbage[entry.piece].has("fall")
	return entry.has("fall")


func _riding(id: int) -> bool:
	for p: Vector2i in garbage[id].cells:
		var below: Variant = cell(p + Vector2i.DOWN)
		if below != null and below.get("piece", -1) != id and _falling(below):
			return true
	return false


# Everything resting directly on a block that starts hovering hovers with it, so stacks fall together.
func _hang_column(x: int, y: int) -> void:
	for row in range(y - 1, -1, -1):
		var block: Variant = grid[row][x]
		if block == null:
			return
		if block.has("piece"):
			var piece: Dictionary = garbage[block.piece]
			if piece.has("hang") or piece.has("fall") or piece.has("converting"):
				return
			piece.hang = HANG_TIME
			piece.fresh = true
			for p: Vector2i in piece.cells:
				if cell(p + Vector2i.UP) == null or cell(p + Vector2i.UP).get("piece", -1) != block.piece:
					_hang_column(p.x, p.y)
			return
		if not _resting(block):
			return
		block.hang = HANG_TIME
		block.fresh = true


func _gravity(dt: float) -> void:
	var processed := {}
	for y in range(PLAYABLE - 1, -1, -1):
		for x in COLS:
			var block: Variant = grid[y][x]
			if block == null or processed.has(block.id):
				continue
			processed[block.id] = true
			if block.has("piece"):
				_piece_gravity(block.piece, dt)
			elif not (block.has("claimed") or block.has("pending") or block.get("motion", 0.0) > 0.0):
				_block_gravity(block, Vector2i(x, y), dt)


func _block_gravity(block: Dictionary, p: Vector2i, dt: float) -> void:
	var open: bool = grid[p.y + 1][p.x] == null or _falling(grid[p.y + 1][p.x])
	if not block.has("hang") and not block.has("fall"):
		if not open:
			return
		if grid[p.y + 1][p.x] == null:
			block.hang = HANG_TIME
			_hang_column(p.x, p.y)
			return
		block.fall = 0.0
	elif block.has("hang"):
		if block.erase("fresh"):
			return
		block.hang -= dt
		if block.hang > 0.00001:
			return
		block.erase("hang")
		if not open:
			return
		block.fall = 0.0
	block.fall += FALL_RATE * dt
	while block.fall >= 0.99999 and grid[p.y + 1][p.x] == null:
		grid[p.y + 1][p.x] = block
		grid[p.y][p.x] = null
		p.y += 1
		block.fall -= 1.0
	block.fall = minf(block.fall, 0.99)
	if grid[p.y + 1][p.x] != null and not _falling(grid[p.y + 1][p.x]):
		block.erase("fall")
		block.land = LAND_TIME


func _piece_gravity(id: int, dt: float) -> void:
	var piece: Dictionary = garbage[id]
	if piece.has("converting"):
		return
	if piece.kind == "chest" and piece.cells.any(func(p: Vector2i) -> bool: return p.y == PLAYABLE - 1):
		_convert(id, false)
		return
	if not piece.has("hang") and not piece.has("fall"):
		if _supported(id):
			return
		if not _riding(id):
			piece.hang = HANG_TIME
			for p: Vector2i in piece.cells:
				if cell(p + Vector2i.UP) == null or cell(p + Vector2i.UP).get("piece", -1) != id:
					_hang_column(p.x, p.y)
			return
		piece.fall = 0.0
	elif piece.has("hang"):
		if piece.erase("fresh"):
			return
		piece.hang -= dt
		if piece.hang > 0.00001:
			return
		piece.erase("hang")
		if _supported(id):
			return
		piece.fall = 0.0
	piece.fall += FALL_RATE * dt
	while piece.fall >= 0.99999 and not _supported(id) and _clear_below(id):
		_shift_piece(id)
		piece.fall -= 1.0
	piece.fall = minf(piece.fall, 0.99)
	if _supported(id):
		piece.erase("fall")
		piece.land = LAND_TIME
		if piece.get("dropped", 0) > 0:
			garbage_landed.emit(id, piece.cells.size() + piece.get("overflow", 0) * piece.get("width", 1))
		piece.erase("dropped")


# Move a garbage piece down one row; rows waiting above the ceiling follow it in.
func _shift_piece(id: int) -> void:
	var piece: Dictionary = garbage[id]
	for p: Vector2i in piece.cells:
		grid[p.y][p.x] = null
	for i in piece.cells.size():
		piece.cells[i] += Vector2i.DOWN
		grid[piece.cells[i].y][piece.cells[i].x] = {"id": id, "piece": id}
	if piece.get("overflow", 0) > 0:
		var top := []
		for x in range(piece.x, piece.x + piece.width):
			top.append(Vector2i(x, 0))
			grid[0][x] = {"id": id, "piece": id}
		piece.cells = top + piece.cells
		piece.overflow -= 1
	piece.dropped = piece.get("dropped", 0) + 1


# The Giant's stomp: the whole stack, garbage included, sinks STOMP_ROWS rows. The bottom rows drop
# into the incoming row and below it (buried) and rise back up, garbage and all, before any fresh row.
# A garbage piece's rows below the board stay in `buried`; piece.sunk counts them.
# Runs when the board is calm (no clears or falls), so every block is at rest. Returns rows pushed.
func push_down(rows := STOMP_ROWS) -> int:
	var pushed := 0
	while pushed < rows:
		var incoming: Array = grid.pop_back()
		buried.push_front(incoming)
		grid.push_front(_empty_row())
		for id: int in garbage:
			var piece: Dictionary = garbage[id]
			var kept := []
			for p: Vector2i in piece.cells:
				if p.y + 1 < ROWS:
					kept.append(p + Vector2i.DOWN)
			if kept.size() < piece.cells.size():
				piece.sunk = piece.get("sunk", 0) + 1
			piece.cells = kept
			if piece.get("overflow", 0) > 0:
				var top := []
				for x in range(piece.x, piece.x + piece.width):
					top.append(Vector2i(x, 0))
					grid[0][x] = {"id": id, "piece": id}
				piece.cells = top + piece.cells
				piece.overflow -= 1
		_fill_incoming()
		pushed += 1
	if pushed > 0:
		cursor.y = mini(cursor.y + pushed, PLAYABLE - 1)
		sink += pushed
	garbage_landed.emit(-1, 24)
	return pushed


# The row that just sank into the incoming slot drops its transient state and has its gaps
# (empty columns) filled with fresh blocks, so nothing above can fall into the incoming row.
func _fill_incoming() -> void:
	var row: Array = grid[ROWS - 1]
	for x in COLS:
		var block: Variant = row[x]
		if block != null and block.has("piece"):
			continue
		if block != null:
			for key in ["land", "chain", "grace", "hang", "fall", "fresh", "motion", "slide"]:
				block.erase(key)
			continue
		var colors := [0, 1, 2, 3, 4, 5]
		for side in [x - 1, x + 1]:
			if side >= 0 and side < COLS and row[side] != null:
				colors.erase(row[side].get("color", -1))
		row[x] = _block(colors[rng.randi_range(0, colors.size() - 1)])


# A plain block for a hidden cell (incoming row or below) that can't line up with its neighbours.
func _filler(row: Array, x: int, above: Variant, below: Variant) -> Dictionary:
	var colors := [0, 1, 2, 3, 4, 5]
	for other: Variant in [row[x - 1] if x > 0 else null, row[x + 1] if x < COLS - 1 else null, above, below]:
		if other != null:
			colors.erase(other.get("color", -1))
	return _block(colors[rng.randi_range(0, colors.size() - 1)])


# A cleared garbage piece's rows still below the board turn into ordinary blocks.
func _unbury(id: int) -> void:
	for i in buried.size():
		var row: Array = buried[i]
		for x in COLS:
			if row[x] != null and row[x].get("piece", -1) == id:
				var above: Variant = buried[i - 1][x] if i > 0 else grid[ROWS - 1][x]
				var below: Variant = buried[i + 1][x] if i + 1 < buried.size() else null
				row[x] = _filler(row, x, above, below)
	garbage[id].erase("sunk")


# Grid cells and buried cells (y = ROWS + index) a garbage piece covers.
func piece_span(id: int) -> Rect2i:
	var span := Rect2i()
	var points: Array = garbage[id].cells.duplicate()
	for i in buried.size():
		for x in COLS:
			if buried[i][x] != null and buried[i][x].get("piece", -1) == id:
				points.append(Vector2i(x, ROWS + i))
	for k in points.size():
		span = Rect2i(points[k], Vector2i.ONE) if k == 0 else span.merge(Rect2i(points[k], Vector2i.ONE))
	return span


func _clear_below(id: int) -> bool:
	for p: Vector2i in garbage[id].cells:
		var below: Variant = cell(p + Vector2i.DOWN)
		if below != null and below.get("piece", -1) != id:
			return false
	return true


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
	buried.clear()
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


# Pressed against the ceiling: something settled sits in the top row. Garbage or blocks still
# hanging or dropping in from above the board do not count until they come to rest.
func pressed() -> bool:
	for entry: Variant in grid[0]:
		if entry != null and _settled(entry):
			return true
	return false


# Overflow rows that are stuck above the board (not those still falling into view).
func settled_overflow() -> int:
	var rows := blocked_rows
	for id: int in garbage:
		var piece: Dictionary = garbage[id]
		if piece.get("overflow", 0) > 0 and not piece.has("hang") and not piece.has("fall") and _supported(id):
			rows += piece.overflow
	return rows


func _settled(entry: Dictionary) -> bool:
	if entry.has("piece"):
		var piece: Dictionary = garbage.get(entry.piece, {})
		return not piece.is_empty() and not piece.has("hang") and not piece.has("fall") and _supported(entry.piece)
	return not entry.has("hang") and not entry.has("fall")


func busy() -> bool:
	return not waves.is_empty() or _moving()


# True when no block within two cells along the row or column is still sliding, hovering or falling.
func _settled_near(p: Vector2i) -> bool:
	for direction: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		for k in [1, 2]:
			var q: Vector2i = p + direction * k
			if q.x < 0 or q.x >= COLS or q.y < 0 or q.y >= PLAYABLE:
				break
			var other: Variant = grid[q.y][q.x]
			if other != null and not other.has("piece") and not _resting(other):
				return false
	return true


func _moving() -> bool:
	for piece: Dictionary in garbage.values():
		if piece.has("converting") or piece.has("hang") or piece.has("fall"):
			return true
	for y in PLAYABLE:
		for block: Variant in grid[y]:
			if block != null and not block.has("piece") and (block.has("claimed") or block.has("hang") or block.has("fall") or block.has("pending") or block.has("chain")):
				return true
	return false


func advance(dt: float, speed: float) -> void:
	sink = maxf(0.0, sink - dt * SINK_SPEED)
	for entry: Dictionary in queued:
		entry.warn = maxf(0.0, entry.get("warn", 0.0) - dt)
	for y in PLAYABLE:
		for x in COLS:
			var block: Variant = grid[y][x]
			if block == null:
				continue
			if block.has("motion"):
				block.motion -= dt
				if block.motion <= 0.00001:
					block.erase("motion")
					block.erase("slide")
			if block.has("land"):
				block.land -= dt
				if block.land <= 0.00001:
					block.erase("land")
			if block.has("reject"):
				block.reject -= dt
				if block.reject <= 0.00001:
					block.erase("reject")
			if block.has("fuse") and not block.has("claimed"):
				block.fuse -= dt
				if block.fuse <= 0:
					grid[y][x] = null
					hazardous_swap.emit("bomb")
	for id: int in garbage.keys():
		var piece: Dictionary = garbage[id]
		if piece.has("land"):
			piece.land -= dt
			if piece.land <= 0.00001:
				piece.erase("land")
		if piece.has("fuse"):
			piece.fuse -= dt
			if piece.fuse <= 0:
				_convert(id, false)
				hazardous_swap.emit("egg")
				continue
		if piece.has("converting"):
			_advance_conversion(id, dt)
	for wave: Dictionary in waves.duplicate():
		wave.time -= dt
		while wave.time <= 0.00001 and wave.index < wave.order.size():
			var p: Vector2i = wave.order[wave.index]
			grid[p.y][p.x].popped = true
			wave.index += 1
			wave.time += CLEAR_POP
		if wave.index >= wave.order.size() and wave.time <= 0.00001:
			waves.erase(wave)
			for p: Vector2i in wave.order:
				grid[p.y][p.x] = null
			for p: Vector2i in wave.order:
				_flag_above(p)
			wave_hit_garbage = not wave.adjacent.is_empty()
			cleared_marks = wave.marks
			cleared.emit(wave.groups, wave.counts, wave.depth)
	_gravity(dt)
	claim_matches()
	for y in PLAYABLE:
		for x in COLS:
			var block: Variant = grid[y][x]
			if block == null or not block.has("chain") or not _resting(block):
				continue
			block.grace = block.get("grace", CHAIN_GRACE) - dt
			if block.grace <= 0.00001 or _settled_near(Vector2i(x, y)):
				block.erase("chain")
				block.erase("grace")
	if not waves.is_empty() or _moving():
		return
	if chain > 0:
		var finished := chain
		chain = 0
		chain_ended.emit(finished)
	if grid.any(func(row: Array) -> bool: return row.any(func(block: Variant) -> bool: return block != null and block.get("motion", 0.0) > 0.0)):
		return
	if not pending_hazards.is_empty():
		pending_hazards.pop_front().call()
		return
	_place_garbage()
	if _moving() or top_occupied() or overflow_rows() > 0:
		return
	rise += dt * speed
	if rise >= 1.0:
		rise -= 1.0
		grid.pop_front()
		var row: Array = buried.pop_front() if not buried.is_empty() else _fresh_row(ROWS - 1)
		grid.append(row)
		# Garbage rows coming back up from below the board rejoin their piece.
		var returned := {}
		for x in COLS:
			if row[x] != null and row[x].has("piece") and garbage.has(row[x].piece):
				garbage[row[x].piece].cells.append(Vector2i(x, ROWS))
				returned[row[x].piece] = true
		for id: int in returned:
			garbage[id].sunk -= 1
			if garbage[id].sunk <= 0:
				garbage[id].erase("sunk")
		for piece: Dictionary in garbage.values():
			for i in piece.cells.size():
				piece.cells[i] += Vector2i.UP
		move(Vector2i.UP)
		row_raised.emit()
