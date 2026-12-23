extends SceneTree

const Board = preload("res://board.gd")
const Battle = preload("res://battle.gd")
const Data = preload("res://catalog.gd")

var failures := 0


func check(condition: bool, label: String) -> void:
	if not condition:
		push_error(label)
		failures += 1


func empty_board() -> RefCounted:
	var rng := RandomNumberGenerator.new()
	rng.seed = 51
	var board := Board.new(rng)
	for row: Array in board.grid:
		row.fill(null)
	return board


func _initialize() -> void:
	var board := empty_board()
	for x in 3:
		board.grid[9][x] = board._block(0)
	board.grid[8][1] = board._block(0)
	board.grid[10][1] = board._block(0)
	for x in 3:
		if x != 1:
			board.grid[10][x] = board._block(x + 1)
		board.grid[11][x] = board._block(4)
	var matches: Array = board.find_matches()
	check(matches.size() == 1 and matches[0].cells.size() == 5 and matches[0].runs.size() == 2, "Cross: one five-cell group, two intact runs")
	board.minimum = 4
	check(board.find_matches().is_empty(), "Befuddled rejects length three runs")
	board.minimum = 3
	check(board.claim_matches() and board.find_matches().is_empty(), "Claimed blocks and pending row are excluded")
	board.cursor = Vector2i(0, 9)
	check(not board.swap(), "A claimed match cannot be swapped out")
	board.grid[10][5] = board._block(2)
	board.grid[10][6] = board._block(3)
	board.cursor = Vector2i(5, 10)
	check(board.swap(), "Unrelated swaps remain legal during a flash")

	board = empty_board()
	for x in 8:
		board.grid[11][x] = board._block((x + 1) % 4)
	for x in [0, 1, 2, 5, 6, 7]:
		board.grid[10][x] = board._block(1 if x < 3 else 2)
	var piece_cells := []
	for x in 8:
		var point := Vector2i(x, 9)
		piece_cells.append(point)
		board.grid[9][x] = {"id": 100, "piece": 100}
	board.garbage[100] = {"kind": "tough", "cells": piece_cells, "hits": 2}
	matches = board.find_matches()
	check(matches.size() == 2, "Two disjoint matches remain separate groups")
	var batches := []
	board.cleared.connect(func(groups: Array, counts: Array, _depth: int) -> void: batches.append([groups.size(), counts]))
	for i in 65:
		board.advance(Battle.STEP, 0)
	check(batches == [[2, [0, 3, 3, 0, 0, 0]]] and board.garbage[100].hits == 1, "Two disjoint groups grant one batch and hit shared garbage once")
	check(board.garbage[100].cells.all(func(p: Vector2i) -> bool: return p.y == 10), "Connected garbage moves down as a unit")

	board = empty_board()
	for x in 4:
		board.grid[11][x] = board._block((x + 1) % 4)
	for x in 3:
		board.grid[10][x] = board._block(0)
	board.grid[9][0] = board._block(1)
	board.grid[9][1] = board._block(1)
	board.grid[9][3] = board._block(1)
	board.grid[10][3] = board._block(2)
	var awards := []
	board.cleared.connect(func(_groups: Array, counts: Array, depth: int) -> void: awards.append([counts.duplicate(), depth]))
	board.cursor = Vector2i(2, 9)
	check(board.swap(), "Can swap into an empty cell")
	for i in 180:
		board.advance(Battle.STEP, 0)
	check(awards == [[[3, 0, 0, 0, 0, 0], 1], [[0, 3, 0, 0, 0, 0], 2]], "Swap during settle followed by gravity yields exactly two awards")

	var battle := Battle.new(["loki"], [Battle.character(0, 2)], 2, 21)
	battle.armor = 99
	battle._status("Leaf Shield", 25)
	battle.enemies[0].attack = Data.ENEMIES.loki[6][1]
	battle._attack(battle.enemies[0])
	check(battle.party[0].hp == 25, "Shadow Bolt does 5 armor-ignoring damage")

	battle = Battle.new(["phoenix"], [Battle.character(0, 2)], 2, 1)
	battle.strike(battle.enemies[0], 100)
	battle._check_victory()
	check(battle.result.is_empty() and battle.enemies[0].hp == 30, "Phoenix revives before victory")
	battle.strike(battle.enemies[0], 100)
	battle._check_victory()
	check(battle.result == "victory", "Phoenix revives only once")

	battle = Battle.new(["dragon"], [Battle.character(0, 2)], 2, 2)
	battle.strike(battle.enemies[0], 100)
	battle._check_victory()
	check(battle.result.is_empty() and battle.living()[0].id == "bone_dragon", "Dragon phase spawns before victory")

	battle = Battle.new(["slime"], [Battle.character(0, 2)], 2, 2)
	battle.strike(battle.living()[0], 20)
	check(battle.living().size() == 2 and battle.living()[0].id == "slime_jr", "Slime creates two Junior descendants before victory")
	for junior: Dictionary in battle.living():
		battle.strike(junior, 10)
	check(battle.living().size() == 4 and battle.living()[0].id == "baby_slime", "Each surviving Junior can split once")

	battle = Battle.new(["golem"], [Battle.character(0, 2)], 2, 21)
	battle.enemies[0].attack = Data.ENEMIES.golem[6][0]
	battle._attack(battle.enemies[0])
	for i in 100:
		battle.advance(false, false)
	check(battle.board.garbage.values().any(func(piece: Dictionary) -> bool: return piece.kind == "tough" and piece.hits == 2), "Boulder resolves into two-hit garbage")

	check(Data.ENEMIES.size() == 35, "All 35 source enemy definitions are available")
	for id: String in Data.ENEMIES:
		for attack: Array in Data.ENEMIES[id][6]:
			battle = Battle.new([id], [Battle.character(0, 0), Battle.character(1, 0)], 2, 8)
			var enemy: Dictionary = battle.enemies[0]
			enemy.attack = attack
			battle._attack(enemy)
			check(enemy.charge == 0.0, "%s / %s resets charge" % [id, attack[0]])
			for i in 120:
				battle.advance(false, false)

	var first := Battle.new(["wolf"], [Battle.character(0, 2)], 2, 36)
	var second := Battle.new(["wolf"], [Battle.character(0, 2)], 2, 36)
	for i in 900:
		first.advance(i < 100, false)
		second.advance(i < 100, false)
	check(first.board.grid == second.board.grid and first.enemies == second.enemies, "Identical seeds and input replay identically")
	print("Gameplay regressions: %d failures" % failures)
	quit(0 if failures == 0 else 1)
