extends SceneTree

const Board = preload("res://board.gd")
const Battle = preload("res://battle.gd")
const Data = preload("res://catalog.gd")
const Route = preload("res://route.gd")
const Symbols = preload("res://symbols.gd")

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
	for i in 20:
		board.advance(Battle.STEP, 0)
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

	_physics()
	_map_routes()

	var battle := Battle.new(["loki"], [Battle.character(0, 3)], 3, 21)
	battle.armor = 99
	battle._status("Leaf Shield", 25)
	battle.enemies[0].attack = Data.ENEMIES.loki[6][1]
	battle._attack(battle.enemies[0])
	check(battle.party[0].hp == 25, "Shadow Bolt does 5 armor-ignoring damage")

	battle = Battle.new(["phoenix"], [Battle.character(0, 3)], 3, 1)
	battle.strike(battle.enemies[0], 100)
	battle._check_victory()
	check(battle.result.is_empty() and battle.enemies[0].hp == 30, "Phoenix revives before victory")
	battle.strike(battle.enemies[0], 100)
	battle._check_victory()
	check(battle.result == "victory", "Phoenix revives only once")

	battle = Battle.new(["dragon"], [Battle.character(0, 3)], 3, 2)
	battle.strike(battle.enemies[0], 100)
	battle._check_victory()
	check(battle.result.is_empty() and battle.living()[0].id == "bone_dragon", "Dragon phase spawns before victory")

	battle = Battle.new(["slime"], [Battle.character(0, 3)], 3, 2)
	battle.strike(battle.living()[0], 20)
	check(battle.living().size() == 2 and battle.living()[0].id == "slime_jr", "Slime creates two Junior descendants before victory")
	for junior: Dictionary in battle.living():
		battle.strike(junior, 10)
	check(battle.living().size() == 4 and battle.living()[0].id == "baby_slime", "Each surviving Junior can split once")

	battle = Battle.new(["golem"], [Battle.character(0, 3)], 3, 21)
	battle.enemies[0].attack = Data.ENEMIES.golem[6][0]
	battle._attack(battle.enemies[0])
	for i in 100:
		battle.advance(false, false)
	check(battle.board.garbage.values().any(func(piece: Dictionary) -> bool: return piece.kind == "tough" and piece.hits == 2 and piece.source == "golem"), "Boulder resolves into two-hit garbage marked with the Golem")

	check(Data.ENEMIES.keys().all(func(id: String) -> bool: return Symbols.has(id)), "Every enemy has a garbage symbol")
	battle = Battle.new(["shaman"], [Battle.character(0, 3)], 3, 4)
	battle.board.attacker = ""
	battle.living()[0].matches = 2
	_wave(battle, [3, 0, 0, 0, 0, 0])
	battle._on_chain_end(1)
	check(battle.board.queued.size() == 1 and battle.board.queued[0].source == "shaman", "Shaman chain garbage carries the Shaman symbol")
	var bones := empty_board()
	bones.replace_bottom_with_bone("bone_dragon")
	check(not bones.garbage.is_empty() and bones.garbage.values().all(func(piece: Dictionary) -> bool: return piece.source == "bone_dragon"), "Graveyard bones carry their sender")

	check(Data.ENEMIES.size() == 49, "All 35 source enemies, the 9 new chart enemies, the Fly, the Zombie Raccoon and the 3 witches are defined")
	var described := 0
	for id: String in Data.ENEMIES:
		var notes: Array = Data.MOVE_INFO.get(id, [])
		if notes.size() == Data.ENEMIES[id][6].size() and notes.all(func(note: String) -> bool: return note.length() > 12):
			described += 1
	check(described == 49 and Data.MOVE_INFO.size() == 49, "Every move of all 49 enemies has a pause-menu description")
	for id: String in Data.ENEMIES:
		for attack: Array in Data.ENEMIES[id][6]:
			battle = Battle.new([id], [Battle.character(0, 1), Battle.character(1, 1)], 3, 8)
			var enemy: Dictionary = battle.enemies[0]
			enemy.attack = attack
			battle._attack(enemy)
			check(enemy.charge == 0.0, "%s / %s resets charge" % [id, attack[0]])
			for i in 120:
				battle.advance(false, false)

	var first := Battle.new(["wolf"], [Battle.character(0, 3)], 3, 36)
	var second := Battle.new(["wolf"], [Battle.character(0, 3)], 3, 36)
	for i in 900:
		first.advance(i < 100, false)
		second.advance(i < 100, false)
	check(first.board.grid == second.board.grid and first.enemies == second.enemies, "Identical seeds and input replay identically")
	_systems()
	print("Gameplay regressions: %d failures" % failures)
	quit(0 if failures == 0 else 1)


func _steps(board: RefCounted, count: int) -> void:
	for i in count:
		board.advance(Battle.STEP, 0)


func _floor(board: RefCounted) -> void:
	for x in Board.COLS:
		board.grid[Board.PLAYABLE][x] = board._block(x % 6)


func _incoming_garbage() -> void:
	var board := empty_board()
	_floor(board)
	board.add_garbage(4, 2, "normal", "wolf")
	var warn_steps := roundi(Board.GARBAGE_WARN / Battle.STEP)
	_steps(board, warn_steps - 1)
	check(board.garbage.is_empty() and board.queued.size() == 1 and board.queued[0].warn > 0.0, "Incoming garbage waits above the board as a warning first")
	_steps(board, 1)
	var piece: Dictionary = board.garbage.values()[0] if not board.garbage.is_empty() else {}
	check(not piece.is_empty() and piece.cells.all(func(p: Vector2i) -> bool: return p.y == 0) and piece.overflow == 1 and piece.has("fall") and not piece.has("hang"), "After the warning, garbage enters the top row from above already falling")
	var rows := []
	for i in 6:
		_steps(board, 1)
		rows.append(piece.cells.back().y)
	check(rows.slice(0, 4) == [1, 2, 3, 4] and not piece.has("hang"), "Dropped garbage falls a row per frame without pausing at the top")
	_steps(board, 30)
	check(piece.cells.back().y == Board.PLAYABLE - 1 and piece.overflow == 0 and piece.cells.size() == 8, "Its hidden row follows it in and it lands as a whole piece")
	var Game = load("res://game.gd")
	check(Game.incoming_rect({"width": 8, "height": 1}, 0).size.x > Game.incoming_rect({"width": 3, "height": 1}, 0).size.x and Game.incoming_rect({"width": 3, "height": 1}, 0).end.y <= Game.FIELD.position.y, "Warning icons sit above the board and are sized by width")


func _map_routes() -> void:
	var Game = load("res://game.gd")
	var Art = load("res://art.gd")
	var measure = Art.new(null)
	var seeds := 1000
	var reachable := 0
	var linked := 0
	var uncrossed := 0
	var locked := 0
	var single := 0
	var nodes := 0
	var tidy := 0
	for seed in seeds:
		var route := Route.new(seed, 2)
		var again := Route.new(seed, 2)
		var same := true
		var reached := {}
		for i in route.columns[0].size():
			reached[Vector2i(0, i)] = true
		var all_linked := true
		var no_cross := true
		for c in Route.COLUMNS - 1:
			var here: Array = route.columns[c]
			for i in here.size():
				same = same and here[i].links == again.columns[c][i].links
				all_linked = all_linked and not here[i].links.is_empty()
				nodes += 1
				if here[i].links.size() == 1:
					single += 1
				for j: int in here[i].links:
					if reached.has(Vector2i(c, i)):
						reached[Vector2i(c + 1, j)] = true
					for k in here.size():
						for l: int in here[k].links:
							if (k < i and l > j) or (k > i and l < j):
								no_cross = false
		var total := 0
		for column: Array in route.columns:
			total += column.size()
		if reached.size() == total:
			reachable += 1
		if all_linked and same:
			linked += 1
		if no_cross:
			uncrossed += 1
		# Locked in: from some node the only way forward stays a single link for 3 columns.
		var found := false
		for c in Route.COLUMNS - 4:
			for i in route.columns[c].size():
				var lane: int = i
				var run := 0
				for step in 3:
					var links: Array = route.columns[c + step][lane].links
					if links.size() != 1:
						break
					lane = links[0]
					run += 1
				found = found or run == 3
		# The guaranteed stretch: the top node keeps a single link through all three locked columns.
		var forced: bool = route.locked_from >= 1 and route.locked_from <= Route.COLUMNS - 4
		for step in 3:
			forced = forced and route.columns[route.locked_from + step][0].links == [0]
		if found and forced:
			locked += 1
		var labels: Dictionary = Game.map_labels(route, measure)
		var clean := labels.size() == total
		var rects := labels.values()
		for a in rects.size():
			for b in range(a + 1, rects.size()):
				if rects[a].intersects(rects[b]):
					clean = false
		for key: Vector2i in labels:
			for c in route.columns.size():
				for i in route.columns[c].size():
					if Vector2i(c, i) != key and Game._rect_hits_circle(labels[key], Game.node_point(route, c, i), Game.node_radius(route.columns[c][i])):
						clean = false
		if clean:
			tidy += 1
	check(reachable == seeds, "Every map node is reachable from the start (%d/%d seeds)" % [reachable, seeds])
	check(linked == seeds, "Every non-final node has a link and links are deterministic per seed")
	check(uncrossed == seeds, "Map links never cross (%d/%d seeds)" % [uncrossed, seeds])
	check(locked == seeds, "Every map has a stretch where the path is locked for 3 columns (%d/%d seeds)" % [locked, seeds])
	check(single > nodes * 0.5, "Most nodes link only to their nearest next node (%d of %d)" % [single, nodes])
	check(tidy == seeds, "Map labels never overlap a node or another label (%d/%d seeds)" % [tidy, seeds])


func _resource_meters() -> void:
	var Game = load("res://game.gd")
	var clear := true
	for color in 6:
		var meter: Rect2 = Game.resource_meter_rect(color)
		var box: Rect2 = Game.resource_row_rect(color)
		clear = clear and box.encloses(meter) and not meter.intersects(Game.FIELD)
		for slot in 8:
			clear = clear and not box.intersects(Game.ability_rect(slot, 8))
	check(clear, "Mana and meter bars sit inside their HUD boxes, clear of the board and ability boxes")
	var game = Game.new()
	game.battle = Battle.new(["wolf"], [Battle.character(0, 3), Battle.character(1, 3)], 3, 3)
	var wizard_max: int = game.resource_max(0)
	game.battle.active = 1
	check(wizard_max == game.battle.max_mana() and game.resource_max(2) == game.battle.meter_max(2), "Meters fill toward the Wizard's mana cap and each Warrior meter's max")
	game.free()


func _difficulty_tiers() -> void:
	check(Data.DIFFICULTIES == ["Very Easy", "Easy", "Medium", "Hard", "Wizard"], "Five tiers from Very Easy to Wizard")
	var wizard_hp := []
	var warrior_hp := []
	var strength := []
	for mode in 5:
		wizard_hp.append(Battle.character(0, mode).max_hp)
		warrior_hp.append(Battle.character(1, mode).max_hp)
		strength.append(Battle.character(1, mode).stats[1])
	check(wizard_hp == [150, 90, 60, 30, 25] and warrior_hp == [200, 120, 80, 40, 30], "HP per tier: Very Easy is x4 stats plus 25%% more HP; the rest keep their old values: %s %s" % [wizard_hp, warrior_hp])
	check(strength == [20, 15, 10, 5, 4], "Other stats scale x4 / x3 / x2 / x1 / x0.75")
	check(Data.SPEED_SCALE == [0.5, 0.5, 0.667, 1.0, 1.25], "Enemy and rise speed: Very Easy matches Easy, the others keep their old speeds")
	check(Data.DEFAULT_DIFFICULTY == 3 and Data.RETRY_DIFFICULTY == 3 and Data.FULL_HP_RETRY == 1, "Hard is the default; Very Easy to Medium retry, Very Easy and Easy at full HP")
	# Mana from one match, before the Mana-stat bonus: the same on every tier.
	var paid := []
	for mode in 5:
		var row := []
		for size in [3, 4, 5, 6]:
			var battle := Battle.new(["golem"], [Battle.character(0, mode)], mode, 3)
			battle.chain_counts = [size, 0, 0, 0, 0, 0]
			battle.chain_blocks = size
			battle.chain_waves = 1
			battle.chain_depth = 1
			var stat_bonus := floori(battle.stat(3) / 15.0)
			battle._on_chain_end(1)
			row.append(battle.resources[0][0] - stat_bonus)
		paid.append(row)
	check(paid == [[1, 4, 5, 6], [1, 4, 5, 6], [1, 4, 5, 6], [1, 4, 5, 6], [1, 4, 5, 6]], "Base mana per 3/4/5/6-block match is the same on every tier: %s" % [paid])
	# Squish: Very Easy keeps the squish but takes no damage from it.
	var hp_lost := []
	for mode in [0, 1]:
		var battle := Battle.new(["golem"], [Battle.character(0, mode)], mode, 3)
		battle.enemies[0].charge = -9999.0
		for y in Board.PLAYABLE:
			for x in Board.COLS:
				battle.board.grid[y][x] = battle.board._block((x + y * 2 + (y % 2) * 3) % 6)
		battle.board.garbage.clear()
		var before: int = battle.party[0].hp
		for i in 61:
			battle.advance(false, false)
		check(battle.squished(), "Tier %d still squishes at the ceiling" % mode)
		hp_lost.append(before - battle.party[0].hp)
	check(hp_lost[0] == 0 and hp_lost[1] > 0, "Very Easy takes no squish damage; Easy does: %s" % [hp_lost])
	# Version 3 saves had four tiers; restoring shifts them up so each run keeps its settings.
	Route.save_path = "user://regression-tiers.save"
	var route := Route.new(5, 2)
	check(route.store() == OK, "Store a save to migrate")
	var file := FileAccess.open(Route.save_path, FileAccess.READ)
	var saved: Dictionary = file.get_var(false)
	file.close()
	check(saved.version == Route.SAVE_VERSION and saved.difficulty == 2, "New saves write the current version with the five-tier index")
	var migrated := []
	for old in 4:
		saved.version = 3
		saved.difficulty = old
		file = FileAccess.open(Route.save_path, FileAccess.WRITE)
		file.store_var(saved)
		file.close()
		var restored: RefCounted = Route.restore()
		migrated.append(restored.difficulty if restored != null else -1)
	check(migrated == [1, 2, 3, 4], "Old Very Easy/Easy/Medium/Hard saves load as Easy/Medium/Hard/Wizard: %s" % [migrated])
	Route.erase_save()


# Esc on a run's between-battle screens opens the pause menu instead of quitting; Save & Quit saves,
# including an unfinished victory screen, which Continue reopens with its rewards still pending.
func _battle_backdrop() -> void:
	var Game = load("res://game.gd")
	# Each biome's battles use their own bundled backdrop; the bright desert gets the heaviest wash.
	var regions := range(Data.REGIONS.size())
	var paths := regions.map(func(r: int) -> String: return Game.battle_background(r))
	check(paths == ["res://assets/backgrounds/forest.png", "res://assets/backgrounds/desert.png", "res://assets/backgrounds/cave.png", "res://assets/backgrounds/volcano.png"], "Forest, Desert, Cave and Volcano battles each use their own background: %s" % [paths])
	check(paths.all(func(path: String) -> bool: return ResourceLoader.exists(path) and load(path) is Texture2D), "Every battle background is a bundled texture")
	check(regions.all(func(r: int) -> bool: return Game.background_wash(r) > 0.0 and Game.background_wash(r) <= Game.background_wash(1)), "The desert backdrop gets the strongest darkening wash")
	# Route fights take their node's region; practice fights take the enemy's.
	var game = Game.new()
	made_games.append(game)
	game.route = Route.new(11, 3)
	game.difficulty = 3
	var seen := {}
	for column: Array in game.route.columns:
		for n: Dictionary in column:
			if seen.has(n.region) or not n.kind in ["Fight", "Elite", "Boss"]:
				continue
			game.node = n
			game.lane = n.lane
			game._start_battle(n.enemy)
			seen[n.region] = game.battle_region == n.region and Game.battle_background(game.battle_region) == paths[n.region]
	check(seen.size() == Data.REGIONS.size() and seen.values().all(func(ok: bool) -> bool: return ok), "Fights in all four biomes draw their biome's background: %s" % [seen])
	check(Game.enemy_region("wolf") == 0 and Game.enemy_region("crystal_bat") == 2 and Game.enemy_region("dragon") == 3 and Game.enemy_region("carnivorous_plant") == 0, "Practice fights find their enemy's biome, including event-only elites")
	# The thick board frame clears the HUD panels and the garbage warnings, which stay above it.
	var frame: Rect2 = Game.FIELD.grow(Game.BOARD_FRAME + 2.0)
	var hits := []
	for abilities in range(1, 9):
		for party in [1, 2]:
			for effects in [0, 3, 12]:
				Game.EFFECT_COUNT = effects
				var column: Rect2 = Game.hero_panel_rect(abilities, party)
				var last: Rect2 = Game.ability_rect(abilities - 1, abilities)
				if column.intersects(frame) or column.intersects(Game.bottom_panel_rect()):
					hits.append(["column", abilities, party, effects])
				# The effects header and lines sit under the last ability box, inside the panel.
				if effects > 0 and (Game.effects_top(abilities) - 36.0 < last.end.y or Game.effects_shown(abilities) < mini(effects, 1)
						or Game.effects_top(abilities) + (Game.effects_shown(abilities) - 1) * Game.EFFECT_LINE > column.end.y):
					hits.append(["effects", abilities, party, effects])
	Game.EFFECT_COUNT = 0
	for count in range(1, 7):
		var panel: Rect2 = Game.enemy_panel_rect(count, false)
		if panel.intersects(frame) or panel.intersects(Game.bottom_panel_rect()):
			hits.append(["enemies", count])
		for i in count:
			var intent: Rect2 = Game.intent_rect(i, count)
			if not panel.encloses(Game.enemy_rect(i, count)) or not panel.has_point(intent.get_center()) or panel.end.y < intent.end.y:
				hits.append(["outside", count, i])
	if Game.bottom_panel_rect().intersects(frame):
		hits.append("bottom")
	if Game.incoming_rect({"width": 6, "height": 3}, Game.FIELD.position.x).end.y > frame.position.y:
		hits.append("warnings")
	check(hits.is_empty(), "Board frame, HUD panels and garbage warnings don't overlap: %s" % [hits])


func _map_ground() -> void:
	var Game = load("res://game.gd")
	# Each region's map stretch uses its own bundled ground texture.
	var paths := range(Data.REGIONS.size()).map(func(r: int) -> String: return Game.map_background(r))
	check(paths == ["res://assets/map/forest.png", "res://assets/map/desert.png", "res://assets/map/cave.png", "res://assets/map/volcano.png"], "Forest, Desert, Cave and Volcano map stretches each use their own texture: %s" % [paths])
	check(paths.all(func(path: String) -> bool: return ResourceLoader.exists(path) and load(path) is Texture2D), "Every map texture is bundled")
	# Bands line up with the route's region columns and cross-fade over one column at each boundary.
	var route := Route.new(5, 3)
	var bad := []
	for c in Route.COLUMNS - 1:
		var x: float = Game.node_point(route, c, 0).x
		var band := floori(c / float(Route.WIDTH))
		var weights: Dictionary = Game.map_band_weights(x)
		if weights.get(band, 0.0) < 0.5 or route.order[band] != route.columns[c][0].region:
			bad.append(c)
	check(bad.is_empty(), "Each column sits on its region's band: %s" % [bad])
	var blend := []
	for i in range(1, 4):
		var boundary: float = Game.MAP_BAND_X + i * Game.MAP_BAND
		var mid: Dictionary = Game.map_band_weights(boundary)
		var before: Dictionary = Game.map_band_weights(boundary - Game.MAP_BLEND * 0.25)
		var outside: Dictionary = Game.map_band_weights(boundary - Game.MAP_BLEND * 0.6)
		if not (is_equal_approx(mid.get(i - 1, 0.0), 0.5) and is_equal_approx(mid.get(i, 0.0), 0.5)):
			blend.append([i, "mid"])
		if not (is_equal_approx(before.get(i - 1, 0.0), 0.75) and is_equal_approx(before.get(i, 0.0), 0.25)):
			blend.append([i, "ramp"])
		if outside.keys() != [i - 1] or Game.map_band_weights(Game.MAP_BAND_X + (i - 0.5) * Game.MAP_BAND).keys() != [i - 1]:
			blend.append([i, "solid"])
	check(blend.is_empty() and Game.MAP_BLEND == Game.MAP_BAND / Route.WIDTH, "Regions cross-fade over one column centred on each boundary and stay solid elsewhere: %s" % [blend])
	check(Game.MAP_WASH[1] >= 0.5 and Game.MAP_WASH[3] >= 0.5, "Bright sand and lava get a strong darkening wash")


func _title_screen() -> void:
	var Game = load("res://game.gd")
	var Art = load("res://art.gd")
	check(ResourceLoader.exists(Game.TITLE_BACKGROUND) and load(Game.TITLE_BACKGROUND) is Texture2D, "The start screen art is a bundled texture")
	var image := Vector2(load(Game.TITLE_BACKGROUND).get_size())
	var view := Rect2(Vector2.ZERO, Game.VIEW)
	check(Game.cover_rect(view, image).encloses(view) and Game.cover_rect(Rect2(-200, 0, 1680, 850), image).encloses(Rect2(-200, 0, 1680, 850)), "The start screen art covers the whole window at any aspect ratio")
	# The title plate, every step's panel and every control leave both heroes' faces uncovered.
	var covered := []
	for step_count: Array in [["menu", 2], ["menu", 3], ["difficulty", 6], ["confirm", 2]]:
		var menu: Rect2 = Game.title_menu_rect(step_count[0], step_count[1])
		var parts := [Game.TITLE_PLATE, Game.TITLE_PROMPT, menu]
		for k in step_count[1]:
			var rect: Rect2 = Game.title_item_rect(step_count[0], k)
			parts.append(rect)
			if not menu.encloses(rect):
				covered.append(["outside", step_count, k])
		for face: Rect2 in Game.HERO_FACES:
			for part: Rect2 in parts:
				if part.intersects(face):
					covered.append([part, face])
		if not view.encloses(menu) or menu.intersects(Game.TITLE_PLATE):
			covered.append(["menu", step_count])
	check(covered.is_empty(), "Start screen menus stay off the heroes' faces and inside the screen: %s" % [covered])
	var canvas := Control.new()
	var art = Art.new(canvas)
	var long := []
	for text: String in Game.DIFFICULTY_TEXT:
		if art.width_of(text, 12) > Game.TITLE_MENU.size.x - 24:
			long.append(text)
	check(long.is_empty() and Game.DIFFICULTY_TEXT.size() == Data.DIFFICULTIES.size(), "Each difficulty description fits on one line under its button: %s" % [long])
	canvas.free()
	# Flow: attract -> menu -> difficulty picker -> run, with Esc stepping back one level.
	Route.save_path = "user://regression-title.save"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Route.save_path))
	var game = load("res://game.gd").new()
	made_games.append(game)
	game.saved = null
	game.difficulty = 0
	check(game.scene == "title" and game.title_step == "attract", "The game boots to the attract screen")
	_press(game, KEY_Q)
	check(game.title_step == "menu", "Any key opens the main menu")
	var labels := func() -> Array: return game.title_items().map(func(item: Array) -> String: return item[0])
	check(labels.call() == ["New Game", "Encyclopedia & Practice"], "Without a save the menu offers New Game and Encyclopedia & Practice: %s" % [labels.call()])
	_press(game, KEY_ESCAPE)
	check(game.title_step == "attract", "Esc on the menu returns to the attract screen")
	_press(game, KEY_ENTER)
	_press(game, KEY_ENTER)
	check(game.title_step == "difficulty" and labels.call() == Data.DIFFICULTIES + ["Back"], "New Game opens the five tiers plus Back: %s" % [labels.call()])
	_press(game, KEY_ESCAPE)
	check(game.title_step == "menu" and game.scene == "title", "Esc on the picker returns to the menu")
	_press(game, KEY_ENTER)
	game.title_focus = 5
	_press(game, KEY_ENTER)
	check(game.title_step == "menu", "Back on the picker returns to the menu")
	_press(game, KEY_DOWN)
	_press(game, KEY_ENTER)
	check(game.scene == "library" and game.library_return == "title", "Encyclopedia & Practice opens the library")
	_press(game, KEY_ESCAPE)
	check(game.scene == "title" and game.title_step == "menu", "Leaving the library returns to the title menu")
	game.title_focus = 0
	_press(game, KEY_ENTER)
	check(game.title_focus == 0, "The picker focuses the current tier")
	_press(game, KEY_DOWN)
	_press(game, KEY_DOWN)
	_press(game, KEY_ENTER)
	check(game.scene == "map" and game.route.difficulty == 2 and game.difficulty == 2, "Picking a tier with no save starts the run on that tier")
	# With a save: Continue names its difficulty, and a new run asks before replacing it.
	game.saved = Route.restore()
	game._title()
	check(game.saved != null and labels.call() == ["Continue (Medium)", "New Game", "Encyclopedia & Practice"], "Continue names the saved run's difficulty: %s" % [labels.call()])
	var old_seed: int = game.saved.seed_value
	_press(game, KEY_DOWN)
	_press(game, KEY_ENTER)
	check(game.title_focus == 2, "The picker focuses the last chosen tier")
	_press(game, KEY_DOWN)
	_press(game, KEY_ENTER)
	check(game.title_step == "confirm" and game.scene == "title", "A new run over a save asks for confirmation first")
	_press(game, KEY_ESCAPE)
	check(game.title_step == "difficulty" and game.title_focus == 3, "Esc on the confirm returns to the picker")
	_press(game, KEY_ENTER)
	game.title_focus = 1
	_press(game, KEY_ENTER)
	check(game.title_step == "difficulty" and Route.restore().seed_value == old_seed, "Back on the confirm keeps the save")
	_press(game, KEY_ENTER)
	_press(game, KEY_ENTER)
	check(game.scene == "map" and game.route.difficulty == 3, "Confirming replaces the save with a new Hard run")
	game.saved = Route.restore()
	game._title()
	game.route = null
	_press(game, KEY_ENTER)
	check(game.scene == "map" and game.route != null and game.route.difficulty == 3, "Continue resumes the saved run")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Route.save_path))


func _end_wall_pixels() -> void:
	var Game = load("res://game.gd")
	var size: Vector2 = Vector2(Game.FIELD.size) / Game.WALL_PIXEL
	check(size == size.floor(), "The wall's pixel grid divides the field exactly: %s" % [size])
	var walls := {}
	for won in [true, false]:
		var rows: Array = Game.wall_pixels(won)
		var counts := {}
		var cracked := 0
		for y in rows.size():
			for x in rows[y].size():
				counts[rows[y][x]] = counts.get(rows[y][x], 0) + 1
		var image: Image = Game.wall_image(won)
		var colors := {}
		for y in image.get_height():
			for x in image.get_width():
				colors[image.get_pixel(x, y)] = true
		check(Vector2(image.get_size()) == size and rows == Game.wall_pixels(won), "The wall image is deterministic and quarter-resolution")
		check(colors.size() <= 7 and counts.size() == 7, "The wall uses a limited 7-colour palette with every shade: %d colours" % colors.size())
		# Mortar inside bricks marks the cracks; dither and bevel shades make up a real share.
		for y in rows.size():
			for x in rows[y].size():
				if rows[y][x] == 0 and y % Game.WALL_BRICK.y > 1 and y % Game.WALL_BRICK.y < Game.WALL_BRICK.y - 1:
					var lx: int = (x + (Game.WALL_BRICK.x / 2 if (y / Game.WALL_BRICK.y) % 2 == 1 else 0)) % Game.WALL_BRICK.x
					if lx > 2:
						cracked += 1
		check(cracked > 10 and counts[1] > 300 and counts[4] > 300, "Bricks have cracks, shadows and highlights: %d crack px" % cracked)
		walls[won] = Game.WALL_PALETTES[won]
	check(walls[true] != walls[false] and walls[true][6] == Color("#ffd55f") and walls[false][6] == Color("#ff5a6e"), "Victory and Defeat walls keep distinct palettes and accents")
	# The continue prompt sits on its own dark plate, inside the board, clear of the plaque.
	var game = Game.new()
	made_games.append(game)
	game.art = load("res://art.gd").new(game)
	var wall: Rect2 = Game.FIELD
	var plaque := Rect2(wall.get_center() - Vector2(150, 46), Vector2(300, 92))
	var plate: Rect2 = game.wall_prompt_rect(plaque)
	var text_w: float = game.art.width_of(Game.WALL_PROMPT, Game.WALL_PROMPT_SIZE, true)
	check(Game.FIELD.grow(-6).encloses(plate) and plate.position.y >= plaque.end.y + 8 and plate.size.x >= text_w + 24 and absf(plate.get_center().x - plaque.get_center().x) < 0.5,
		"The continue prompt has its own plate inside the board, below the plaque: %s" % [plate])
	var lum := func(c: Color) -> float: return 0.2126 * c.srgb_to_linear().r + 0.7152 * c.srgb_to_linear().g + 0.0722 * c.srgb_to_linear().b
	var ratio: float = (lum.call(Game.WALL_PROMPT_INK) + 0.05) / (lum.call(Game.WALL_PROMPT_FILL) + 0.05)
	check(ratio >= 12.0 and Game.WALL_PROMPT_SIZE >= 15, "The prompt's text reads clearly against its plate (contrast %.1f:1)" % ratio)


func _stat_details() -> void:
	var Game = load("res://game.gd")
	# Every stat key on any item is explained, or is a passive marker whose item text covers it.
	var markers := ["combo_shield", "early_slow", "element_growth", "garbage_hang", "growth", "lucky_seven", "mana_burn", "power_suit", "rainbow", "sacrifice_elements", "sacrifice_strength"]
	var missing := []
	var tall := []
	for id: String in Data.EQUIPMENT:
		var explained: int = Game.stat_detail_lines(id).size()
		var keys: Array = Data.EQUIPMENT[id].stats.keys().filter(func(key: String) -> bool: return key not in markers)
		if explained != keys.size():
			missing.append(id)
		if Game.stat_detail_height(id) > Game.VIEW.y - 16:
			tall.append(id)
	check(missing.is_empty() and tall.is_empty(), "Every item stat has a details line that fits on screen: %s %s" % [missing, tall])
	var wide := []
	for id: String in Data.EQUIPMENT:
		for line: Array in Game.stat_detail_lines(id):
			if Game._wrap(line[0], Game.DETAIL_TITLE_CHARS).size() > 1:
				wide.append(line[0])
	check(wide.is_empty(), "Stat detail titles stay on one line: %s" % [wide])
	# The numbers come from the real formulas: +3 Vitality is the max HP the gear actually adds.
	var route := Route.new(4, 3)
	var hero: Dictionary = route.party[0]
	var before: int = Battle.max_hp_of(hero)
	Battle.equip(hero, "breastplate-of-vitality")
	var gained: int = Battle.max_hp_of(hero) - before
	var vitality: Array = Game.stat_detail_lines("breastplate-of-vitality")
	check(vitality == [["Vitality: +5 max HP per point", "+3 Vitality → +%d max HP" % gained]] and gained == 15, "Vitality details match the max HP formula: %s" % [vitality])
	check(Game.stat_detail_lines("alpha-crown").size() == 6 and Game.stat_detail_lines("rusty-sword").is_empty(), "Alpha Crown explains all six stats; a weapon with no stats has none")
	check("6 damage back" in Game.stat_detail_lines("spiked-helmet")[0][1] or "2 damage back" in Game.stat_detail_lines("spiked-helmet")[0][1], "Spiked Helmet's thorns show doubled")
	# V toggles the popup off the title screen, and it replaces the comparison for the hovered card.
	var game = load("res://game.gd").new()
	made_games.append(game)
	game.scene = "title"
	_press(game, KEY_V)
	check(not game.stat_details and game.title_step == "menu", "V on the title still just opens the menu")
	game.scene = "victory"
	game.route = route
	game.compare_cards = [[Rect2(100, 100, 200, 200), "rabbits-foot"]]
	game.mouse_point = Vector2(150, 150)
	_press(game, KEY_V)
	check(game.stat_details and game.detail_target() == game.compare_cards[0], "V toggles stat details for the hovered reward card")
	game.mouse_point = Vector2(900, 900)
	game.card_focus = 0
	check(game.detail_target() == game.compare_cards[0], "Keyboard card focus also picks the details target")
	_press(game, KEY_V)
	check(not game.stat_details, "V again hides the details")


func _victory_lineup() -> void:
	var Game = load("res://game.gd")
	check(Game.victory_lineup(["golem"], 1) == [["golem", 1]], "A lone enemy keeps the single portrait")
	check(Game.victory_lineup(["fishcrow", "fishcrow", "fishcrow"], 3) == [["fishcrow", 1], ["fishcrow", 1], ["fishcrow", 1]], "Each enemy of a group gets its own portrait")
	var summons: Array = Game.victory_lineup(["carnivorous_plant", "fly", "fly", "fly", "fly"], 1)
	check(summons == [["carnivorous_plant", 1], ["fly", 4]], "Summons show once per kind with a count: %s" % [summons])
	check(Game.victory_lineup(["a", "b", "c", "d", "e", "f", "g"], 7).size() == Game.VICTORY_MAX, "At most six portraits")
	var bad := []
	for count in range(2, Game.VICTORY_MAX + 1):
		var rects: Array = Game.victory_portrait_rects(count)
		for i in count:
			var rect: Rect2 = rects[i]
			if rect.position.x < 40 or rect.end.x > Game.VIEW.x - 40 or rect.position.y < 200 or rect.end.y > 335:
				bad.append([count, i, rect])
			if i > 0 and rects[i - 1].grow(4).intersects(rect):
				bad.append([count, i, "overlap"])
	check(bad.is_empty(), "Victory portraits sit in one row between the title and the XP text: %s" % [bad])
	# A won three-enemy fight records all three, and Save & Quit keeps them.
	Route.save_path = "user://regression-lineup.save"
	var game = load("res://game.gd").new()
	made_games.append(game)
	game.route = Route.new(9, 3)
	game.difficulty = 3
	game.lane = 0
	game.node = game.route.columns[0][0]
	game.battle = Battle.new(["velociraptor", "velociraptor", "velociraptor"], game.route.party, 3, 4)
	game.battle._spawn("goblin_jr")
	game.battle.result = "victory"
	game.scene = "battle"
	game._finish_battle()
	check(game.result_info.enemies == [["velociraptor", 1], ["velociraptor", 1], ["velociraptor", 1], ["goblin_jr", 1]], "Victory lists the whole fight: %s" % [game.result_info.enemies])
	if not game.steps.is_empty():
		var saved: Route = Route.restore()
		var resumed = load("res://game.gd").new()
		made_games.append(resumed)
		resumed.route = saved
		resumed._resume_victory()
		check(resumed.result_info.enemies == game.result_info.enemies, "The lineup survives Save & Quit")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Route.save_path))


func _shrine_backdrop() -> void:
	var Game = load("res://game.gd")
	check(Game.service_backdrop("Shrine") == Game.SHRINE_BACKGROUND and load(Game.SHRINE_BACKGROUND) is Texture2D and Game.service_backdrop("Shop") == "", "Shrines use the bundled shrine art; other services keep the plain backdrop")
	var view := Rect2(Vector2.ZERO, Game.VIEW)
	check(Game.cover_rect(view, Vector2(load(Game.SHRINE_BACKGROUND).get_size())).encloses(view), "The shrine art covers the window")
	var blessing := Rect2(Game.SHRINE_CX - 112, 380, 224, 43)
	var leave := Rect2(Game.SHRINE_CX - 112, 650, 224, 43)
	var clear: bool = Game.SHRINE_PLATE.encloses(blessing) and not Game.SHRINE_PLATE.intersects(Game.SHRINE_FROG) and not Game.SHRINE_PLATE.intersects(Game.SHRINE_CRYSTAL) and not leave.intersects(Game.SHRINE_FROG)
	check(clear, "The shrine's text plate and buttons leave the frog and the crystal visible")


func _boss_emblems() -> void:
	var Game = load("res://game.gd")
	var Emblems = load("res://boss_emblems.gd")
	var bad := []
	for region in 4:
		var boss: String = Data.BOSSES[region]
		var rows: Array = Emblems.pixels(boss)
		var counts := {}
		for row: PackedByteArray in rows:
			for value in row:
				counts[value] = counts.get(value, 0) + 1
		# A solid inked emblem with an outline, pen lines and a glowing eye, distinct from the others.
		if counts.get(1, 0) + counts.get(5, 0) < 450 or counts.get(2, 0) < 80 or counts.get(5, 0) < 20 or counts.get(4, 0) < 2:
			bad.append([boss, counts])
		for other in range(region):
			if Emblems.pixels(Data.BOSSES[other]) == rows:
				bad.append([boss, "same as", Data.BOSSES[other]])
	check(bad.is_empty(), "Each boss has its own inked emblem: %s" % [bad])
	check(Emblems.pixels("shaman").any(func(row: PackedByteArray) -> bool: return 3 in row), "The Blind Shaman's emblem wears a blindfold")
	# The emblem is the boss node: centred on it, clickable over it, and clear of the previous column.
	var placed := []
	for seed_value in 40:
		var route := Route.new(seed_value, 3)
		var boss_node: Dictionary = route.columns[Route.COLUMNS - 1][0]
		if boss_node.kind != "Boss" or boss_node.enemy != Data.BOSSES[route.order[3]]:
			placed.append([seed_value, "wrong boss"])
		var p: Vector2 = Game.node_point(route, Route.COLUMNS - 1, 0)
		var rect: Rect2 = Game.boss_emblem_rect(p)
		var view := Rect2(Vector2((Route.COLUMNS - 6) * 167.0, 0), Game.VIEW)
		if not view.encloses(rect) or not rect.get_center().is_equal_approx(p):
			placed.append([seed_value, rect])
		for index in route.columns[Route.COLUMNS - 2].size():
			if Game._rect_hits_circle(rect.grow(-14), Game.node_point(route, Route.COLUMNS - 2, index), 32.0):
				placed.append([seed_value, "touches column 24 node", index])
	check(placed.is_empty(), "The boss emblem sits on the boss node, on screen at the end of the map and clear of the previous column: %s" % [placed])
	var route := Route.new(3, 3)
	var boss: Dictionary = route.columns[Route.COLUMNS - 1][0]
	var p: Vector2 = Game.node_point(route, Route.COLUMNS - 1, 0)
	var hit: Rect2 = Game.node_hit_rect(boss, p)
	check(hit.has_point(p) and hit.has_point(p + Vector2(50, 30)) and hit.has_point(p - Vector2(50, 50)) and Game.boss_emblem_rect(p).encloses(hit), "The boss emblem is clickable across its face")
	check(Game.node_hit_rect(route.columns[0][0], Game.node_point(route, 0, 0)).size == Vector2(70, 70), "Other nodes keep their click area")


func _map_hover() -> void:
	var Game = load("res://game.gd")
	var game = Game.new()
	made_games.append(game)
	game.route = Route.new(5, 3)
	game.scene = "map"
	game.map_offset = 0.0
	var route: Route = game.route
	check(route.columns[0].size() >= 2, "The test route offers a choice of first nodes")
	var first: Vector2 = game._node_point(0, 0)
	game.mouse_point = first
	check(game.map_hovered() == Vector2i(0, 0), "A reachable node under the mouse counts as hovered")
	game._age_map_hover(0.05)
	var partway: float = game.map_hover.get(Vector2i(0, 0), 0.0)
	check(partway > 0.0 and partway < 1.0 and Game.hover_scale(partway) > 1.0 and Game.hover_scale(partway) < 1.2, "Hover grows the node smoothly, not at once: %s" % partway)
	for i in 10:
		game._age_map_hover(0.05)
	check(is_equal_approx(Game.hover_scale(game.map_hover[Vector2i(0, 0)]), 1.2), "A hovered node settles about 20%% bigger")
	var lifts := []
	for t in 12:
		lifts.append(Game.hover_lift(1.0, t * 0.07, false))
	check(lifts.max() - lifts.min() > 2.0 and lifts.max() <= 0.0 and lifts.min() >= -5.0, "A hovered node bobs gently: %s" % [lifts])
	check(range(12).all(func(t: int) -> bool: return Game.hover_lift(1.0, t * 0.07, true) == 0.0), "Reduce motion keeps the grow but drops the bob")
	check(Game.hover_lift(0.0, 0.3, false) == 0.0, "Nodes that aren't hovered don't move")
	# Labels move out of the grown node's way.
	var label: Rect2 = game.label_layout.get(Vector2i(0, 0), Rect2(first + Vector2(-30, 33), Vector2(60, 20)))
	var pushed: Rect2 = game._hover_label(label, first, 6.4)
	check(pushed.get_center().distance_to(first) > label.get_center().distance_to(first) + 6.0, "A hovered node's label moves away from it")
	game.mouse_point = Vector2(-50, -50)
	for i in 10:
		game._age_map_hover(0.05)
	check(game.map_hover.is_empty(), "Hover eases back and clears when the mouse leaves: %s" % [game.map_hover])
	# Unreachable nodes never react.
	game.mouse_point = game._node_point(1, 0)
	game._age_map_hover(0.2)
	check(game.map_hovered() == Vector2i(-1, -1) and game.map_hover.is_empty(), "Unreachable nodes don't react to hover")
	# Keyboard focus hovers too: Up/Down step through the reachable nodes, Enter takes the focused one.
	game.mouse_point = Vector2(-50, -50)
	_press(game, KEY_DOWN)
	check(game.map_focus == 0 and game.map_hovered() == Vector2i(0, route.available()[0]), "Down focuses the top reachable node")
	_press(game, KEY_DOWN)
	check(game.map_hovered() == Vector2i(0, route.available()[1]), "Down again moves focus to the next node")
	_press(game, KEY_UP)
	check(game.map_hovered() == Vector2i(0, route.available()[0]), "Up moves focus back")
	_press(game, KEY_UP)
	check(game.map_focus == route.available().size() - 1, "Focus wraps around")
	game._age_map_hover(1.0)
	check(game.map_hover.get(Vector2i(0, route.available()[-1]), 0.0) == 1.0, "The keyboard-focused node grows like a hovered one")
	# The boss emblem reacts the same way when it is reachable.
	route.column = Route.COLUMNS - 1
	route.lane = 0
	game.map_focus = -1
	game.map_hover.clear()
	game.map_offset = (Route.COLUMNS - 6) * 167.0
	game.mouse_point = game._node_point(Route.COLUMNS - 1, 0) + Vector2(30, 20)
	game._age_map_hover(1.0)
	check(game.map_hover.get(Vector2i(Route.COLUMNS - 1, 0), 0.0) == 1.0, "Hovering the reachable boss emblem grows it")


func _snes_shop() -> void:
	var Game = load("res://game.gd")
	var ShopArt = load("res://shop_art.gd")
	var picture: Image = ShopArt.image()
	var colors := {}
	for y in range(0, picture.get_height(), 2):
		for x in range(0, picture.get_width(), 2):
			colors[picture.get_pixel(x, y)] = true
	check(picture.get_size() == Vector2i(ShopArt.W, ShopArt.H) and colors.size() <= 48, "The shop is low-res pixel art with a small palette: %s colours" % colors.size())
	var drawn := Rect2(ShopArt.ORIGIN, Vector2(ShopArt.W, ShopArt.H) * ShopArt.PIXEL)
	check(drawn.encloses(Rect2(Vector2.ZERO, Game.VIEW)) and is_equal_approx(drawn.position.x / ShopArt.PIXEL, roundf(drawn.position.x / ShopArt.PIXEL)), "The store art covers the view at a whole-pixel scale")
	var layout := []
	var leave := Rect2(640 - 112, Game.SHOP_LEAVE_Y, 224, 43)
	for i in 6:
		var slot: Rect2 = Game.shop_slot_rect(i)
		var tag: Rect2 = Game.shop_tag_rect(i)
		var shelf: float = ShopArt.SHELF_TOPS[floori(i / 3.0)]
		if not slot.encloses(tag) or tag.position.y <= shelf or slot.position.y + 100.0 != shelf or slot.intersects(Game.SHOP_DIALOG) or not Rect2(Vector2.ZERO, Game.VIEW).encloses(slot):
			layout.append([i, slot, tag])
		for j in i:
			if slot.intersects(Game.shop_slot_rect(j)):
				layout.append([i, "overlaps", j])
	check(layout.is_empty() and not Game.SHOP_DIALOG.intersects(leave) and Game.SHOP_DIALOG.position.y > ShopArt.COUNTER_TOP, "Items sit on two shelves of three with tags below, clear of the counter dialog and Leave: %s" % [layout])
	var game = Game.new()
	made_games.append(game)
	game.route = Route.new(11, 3)
	game.route.recruit()
	game.route.gold = 60
	game.node = {"kind": "Shop", "region": 0, "pack": []}
	game._open_service()
	var stock: Array = game.service.stock
	var potion: int = stock.size() - 1
	check(Data.POTIONS.has(stock[potion]), "The shop's last shelf spot holds the potion")
	game._shop_cards()
	check(game.compare_cards.size() == potion and game.compare_cards[0][0] == Game.shop_slot_rect(0), "Shelf gear gets the comparison popup and V details like reward cards")
	game.mouse_point = Game.shop_slot_rect(1).get_center()
	check(game.shop_inspected() == 1 and game.compare_target() == 1, "Hovering a shelf item inspects it and opens its comparison")
	game.mouse_point = Game.shop_tag_rect(potion).get_center()
	check(game.shop_inspected() == potion, "Hovering a price tag inspects that item, potions included")
	game.mouse_point = Vector2(-50, -50)
	check(game.shop_inspected() == -1, "Nothing is inspected without hover or focus")
	_press(game, KEY_RIGHT)
	_press(game, KEY_RIGHT)
	check(game.shop_inspected() == 1 and game.compare_target() == 1, "Arrow keys move focus along the shelves")
	check(game._shop_offer(stock[potion]) == [Data.POTION_PRICE, ""], "An affordable potion can be bought")
	game.route.gold = 0
	check(game._shop_offer(stock[0])[1] == "Not enough gold", "Unaffordable items say why")
	game.route.gold = 500
	for i in Data.MAX_POTIONS:
		game.route.add_potion(stock[potion])
	check(game._shop_offer(stock[potion])[1] == "Belt full: discard a potion first", "A full potion belt blocks potion purchases")
	game.compare_cards.clear()
	game.service.assign = 0
	game._shop_cards()
	check(game.compare_cards.is_empty() and game.shop_inspected() == -1, "Choosing who equips an item pauses the shelves")


func _shop_potions() -> void:
	var Game = load("res://game.gd")
	var game = Game.new()
	made_games.append(game)
	game.route = Route.new(11, 3)
	game.route.recruit()
	game.route.gold = 500
	game.node = {"kind": "Shop", "region": 0, "pack": []}
	game._open_service()
	var route: Route = game.route
	var stock: Array = game.service.stock
	var potion_spot: int = stock.size() - 1
	var shelf_potion: String = stock[potion_spot]
	for id: String in ["time_potion", "health_potion", "armor_potion"]:
		route.add_potion(id)
	check(game._shop_offer(shelf_potion)[1] != "", "A full belt blocks buying a potion")
	game._buy(potion_spot)
	check(route.potions.size() == 3 and game.service.stock.size() == stock.size(), "Buying with a full belt does nothing")
	# Mouse: click a belt potion, then Discard.
	var layout_ok := true
	for k in Data.MAX_POTIONS:
		var slot: Rect2 = Game.belt_slot_rect(k)
		layout_ok = layout_ok and Game.BELT_PANEL.encloses(slot) and not slot.intersects(Game.belt_button_rect(true))
		for i in stock.size():
			layout_ok = layout_ok and not Game.BELT_PANEL.intersects(Game.shop_slot_rect(i))
	check(layout_ok and Game.BELT_PANEL.encloses(Game.belt_button_rect(true)) and Game.BELT_PANEL.encloses(Game.belt_button_rect(false)) and not Game.BELT_PANEL.intersects(Game.SHOP_DIALOG), "The belt panel holds its slots and buttons, clear of the shelves and counter dialog")
	game.mouse_point = Game.belt_slot_rect(0).get_center()
	check(game.belt_inspected() == 0 and game.shop_inspected() == -1, "Hovering a belt potion inspects it rather than the shelf")
	game.service.belt = 0
	check(game.belt_active() == 0 and game.drink_problem(0) == "Only health potions can be drunk outside battle", "Only health potions can be drunk in the shop")
	game._discard(0)
	check(route.potions == ["health_potion", "armor_potion"] and game.belt_active() == -1, "Discarding frees a belt slot: %s" % [route.potions])
	check(game._shop_offer(shelf_potion)[1] == "", "With room on the belt, the shelf potion can be bought")
	game._buy(potion_spot)
	check(route.potions.size() == 3 and route.potions[2] == shelf_potion, "The bought potion goes on the belt")
	# Drinking: full HP can't drink; one hurt hero drinks at once; two hurt heroes get asked.
	for hero: Dictionary in route.party:
		hero.hp = hero.max_hp
	check(game.drink_problem(0) == "The party is already at full HP", "A healthy party can't drink")
	game._drink(0)
	check(route.potions.size() == 3, "Drinking at full HP does nothing")
	route.party[1].hp = route.party[1].max_hp - 25
	var before: int = route.party[1].hp
	game._drink(0)
	check(route.party[1].hp == before + 10 and route.potions.size() == 2 and not game.service.has("drink"), "The only hurt hero drinks a Health Potion straight away: %d -> %d" % [before, route.party[1].hp])
	check("+10 HP" in game.service.text, "The shopkeeper reports the healing: %s" % game.service.text)
	route.add_potion("greater_health_potion")
	route.party[0].hp = 5
	route.party[1].hp = route.party[1].max_hp - 3
	game._drink(2)
	check(game.service.get("drink", -1) == 2 and game.shop_modal() and game.shop_inspected() == -1, "With two hurt heroes the shop asks who drinks")
	_press(game, KEY_C)
	check(not game.shop_modal() and route.potions.size() == 3, "C cancels the who-drinks dialog")
	game._drink(2)
	_press(game, KEY_1)
	check(route.party[0].hp == 25 and route.potions.size() == 2 and not game.shop_modal(), "Pressing 1 has the Wizard drink: hp %d" % route.party[0].hp)
	var dead := Route.new(4, 3)
	dead.add_potion("health_potion")
	dead.party[0].hp = 0
	check(dead.drink_potion(0, 0) == -1 and dead.potions.size() == 1, "A downed hero can't drink between fights")
	# Keyboard: arrows run along the shelves then onto the belt; Enter drinks, X discards.
	route.party[0].hp = 5
	game.shop_focus = -1
	game.service.erase("belt")
	game.mouse_point = Vector2(-50, -50)
	var shelves: int = game.service.stock.size()
	for i in shelves + 1:
		_press(game, KEY_RIGHT)
	check(game.shop_focus == shelves and game.belt_active() == 0 and game.card_focus == -1, "Arrow keys move past the shelves onto the belt")
	var first: String = route.potions[0]
	_press(game, KEY_X)
	check(route.potions.size() == 1 and first not in route.potions, "X discards the focused belt potion")
	check(game.shop_focus == shelves, "Focus stays on the belt after discarding")
	var hp: int = route.party[0].hp
	if Data.POTIONS[route.potions[0]][3].has("heal"):
		_press(game, KEY_ENTER)
		check(route.party[0].hp > hp and route.potions.is_empty(), "Enter drinks the focused health potion")
	_press(game, KEY_LEFT)
	check(game.shop_focus >= 0 and game.shop_focus < shelves, "Left moves focus back to the shelves")


func _service_adjacency() -> void:
	var repeats := []
	var replaced := 0
	for seed_value in 400:
		var route := Route.new(seed_value, 3)
		var found: Array = route.repeated_services()
		if not found.is_empty():
			repeats.append([seed_value, found])
		for c in Route.COLUMNS:
			for n: Dictionary in route.columns[c]:
				if n.kind in Route.SERVICES and not n.pack.is_empty():
					replaced += 1
	check(repeats.is_empty(), "No Shop, Blacksmith or Shrine links straight into another of its kind (400 maps): %s" % [repeats.slice(0, 3)])
	check(replaced == 0, "Service nodes carry no fight pack")
	# The pass only changes service kinds: paths and fights are what they were.
	var route := Route.new(77, 3)
	var again := Route.new(77, 3)
	var same := true
	for c in Route.COLUMNS:
		for i in route.columns[c].size():
			var a: Dictionary = route.columns[c][i]
			var b: Dictionary = again.columns[c][i]
			same = same and a.kind == b.kind and a.links == b.links
	check(same, "Map generation stays deterministic for a seed")
	var Game = load("res://game.gd")
	check(Game.SERVICES.Blacksmith == "anvil", "The Blacksmith node shows an anvil")

func _blacksmith_all_heroes() -> void:
	var Game = load("res://game.gd")
	var game = Game.new()
	made_games.append(game)
	game.route = Route.new(11, 3)
	game.route.recruit()
	game.route.gold = 500
	game.node = {"kind": "Blacksmith", "region": 0, "pack": []}
	game._open_service()
	var wizard: Dictionary = game.route.party[0]
	var warrior: Dictionary = game.route.party[1]
	# A well-stocked Wizard used to fill the list's 12 rows before the Warrior's gear appeared.
	var commons := []
	for id: String in Data.EQUIPMENT:
		if Data.EQUIPMENT[id].rarity == "common":
			commons.append(id)
	for k in 14:
		wizard.inventory.append(Battle.item(commons[k % commons.size()]))
	Battle.equip(warrior, "sturdy-helmet")
	var warrior_sources: Array = Game.forge_sources(warrior)
	check(warrior_sources.any(func(entry: Array) -> bool: return entry[0] == "helmet" and entry[1] == "sturdy-helmet"), "The Warrior's equipped gear can be sacrificed: %s" % [warrior_sources])
	var rows: Array = game.forge_rows()
	var warrior_rows := rows.filter(func(entry: Array) -> bool: return entry[1] == 1)
	check(not warrior_rows.is_empty() and warrior_rows.size() == mini(warrior_sources.size(), Game.FORGE_ROWS), "The Warrior's gear is listed even when the Wizard has lots: %d rows" % warrior_rows.size())
	check(game.forge_pages(0) >= 2, "The Wizard's long list pages instead of crowding out the Warrior")
	var shown := {}
	for page in game.forge_pages(0):
		for entry: Array in game.forge_rows():
			if entry[1] == 0:
				shown[str(entry[2])] = true
		game._forge_page(0, 1)
	check(shown.size() == Game.forge_sources(wizard).size(), "Paging reaches every Wizard item: %d of %d" % [shown.size(), Game.forge_sources(wizard).size()])
	var continue_button := Rect2(640 - 112, 650, 224, 43)
	var clear := true
	for entry: Array in rows:
		clear = clear and not entry[0].intersects(continue_button) and Rect2(Vector2.ZERO, Game.VIEW).encloses(entry[0])
	check(clear and not Game.forge_column(0, 2).intersects(Game.forge_column(1, 2)), "Forge rows sit in separate hero columns above Continue route")
	# Sacrificing the Warrior's helmet takes it off him and updates his HP.
	var before_max: int = warrior.max_hp
	warrior.hp = warrior.max_hp
	game._forge(1, "helmet")
	check(game.service.has("result") and warrior.gear.helmet == null and game.service.hero == 1, "Forging takes the helmet off the Warrior")
	check(warrior.max_hp == Battle.max_hp_of(warrior) and warrior.hp <= warrior.max_hp and warrior.max_hp <= before_max, "The Warrior's HP updates after losing the helmet: %d -> %d" % [before_max, warrior.max_hp])

func _fallen_enemies() -> void:
	var Game = load("res://game.gd")
	var game = _targeting_game(["golem", "golem", "golem"])
	var battle: Battle = game.battle
	var first: Array = battle.enemies.duplicate()
	battle.enemies[1].hp = 0
	var shown: Array = game.shown_enemies()
	check(shown.size() == 3 and range(3).all(func(k: int) -> bool: return is_same(shown[k], first[k])), "A fallen enemy keeps its slot in a multi-enemy fight")
	check(game.living_rect(0, 2) == Game.enemy_rect(0, 3) and game.living_rect(1, 2) == Game.enemy_rect(2, 3), "Effects on the living land on their unshifted slots")
	game.battle.resources[0] = [9, 9, 9, 9, 9, 9]
	_press(game, KEY_1)
	var before := _hps(game)
	_press(game, KEY_2)
	var after := _hps(game)
	check(after[2] < before[2] and after[1] == 0 and after[0] == before[0], "Target numbers skip the fallen: 2 picks the third golem")
	game.choose_target(2)
	check(_hps(game) == after, "A fallen enemy can't be targeted")
	# Summons and splits leave when they fall; the encounter's own enemies stay.
	battle._spawn("fly")
	check(game.shown_enemies().size() == 4, "A living summon takes the next slot")
	battle.enemies[3].hp = 0
	check(game.shown_enemies().size() == 3, "A fallen summon leaves the enemy column")
	var solo = _targeting_game(["golem"])
	solo.battle._spawn("fly")
	solo.battle.enemies[1].hp = 0
	check(solo.shown_enemies().size() == 1, "A lone enemy's fallen summon leaves")
	# The end-of-fight sequence keeps every slot, with only the last standing drawn as beaten.
	battle.enemies[2].hp = 0
	battle.enemies[0].hp = 0
	game.last_alive = [battle.enemies[0]]
	battle.result = "victory"
	game._begin_ending()
	check(game.ending.shown.size() == 3 and game.ending.enemies.size() == 1 and is_same(game.ending.enemies[0], first[0]), "Victory keeps all three slots and beats the last standing")


func _bonfire_flow() -> void:
	var Game = load("res://game.gd")
	var BonfireArt = load("res://bonfire_art.gd")
	var picture: Image = BonfireArt.image()
	var drawn := Rect2(BonfireArt.ORIGIN, Vector2(BonfireArt.W, BonfireArt.H) * BonfireArt.PIXEL)
	check(drawn.encloses(Rect2(Vector2.ZERO, Game.VIEW)) and picture.get_size() == Vector2i(BonfireArt.W, BonfireArt.H), "The camp art covers the view at a whole-pixel scale")
	check(BonfireArt.flame(0.0) == BonfireArt.flame(0.0) and BonfireArt.flame(0.0) != BonfireArt.flame(0.4), "The fire flickers over time and holds still for Reduce motion")
	var leave := Rect2(640 - 112, Game.BONFIRE_LEAVE_Y, 224, 43)
	var clear: bool = not Game.BONFIRE_DESC.intersects(leave) and not Game.BONFIRE_PANEL.intersects(leave) and not Game.BONFIRE_BACK.intersects(leave)
	for k in 8:
		clear = clear and not Game.bonfire_move_rect(k, 8).intersects(Game.BONFIRE_DESC) and not Game.bonfire_move_rect(k, 8).intersects(leave)
	check(clear, "Bonfire boxes, the description and Back stay clear of Leave")
	var game = Game.new()
	made_games.append(game)
	game.route = Route.new(11, 3)
	game.route.recruit()
	game.node = {"kind": "Bonfire", "region": 0, "pack": []}
	game._open_service()
	var route: Route = game.route
	route.party[0].hp = 10
	check(game.bonfire_step() == "choose" and game.bonfire_options().size() == 2, "The bonfire opens on Rest or Train")
	# Keyboard: Right then Enter picks Train; Backspace steps back at every level.
	game.mouse_point = Vector2(-50, -50)
	_press(game, KEY_RIGHT)
	_press(game, KEY_RIGHT)
	_press(game, KEY_ENTER)
	check(game.bonfire_step() == "hero", "Train with two heroes asks who trains")
	_press(game, KEY_BACKSPACE)
	check(game.bonfire_step() == "choose", "Back from the hero choice returns to Rest or Train")
	game._bonfire_train()
	_press(game, KEY_RIGHT)
	_press(game, KEY_ENTER)
	check(game.bonfire_step() == "move" and game.service.hero == 0, "Picking the Wizard lists his spells")
	var moves: Array = route.upgrade_options(0)
	var first: String = moves[0]
	game.mouse_point = Game.bonfire_move_rect(0, moves.size()).get_center()
	check(game.bonfire_lit() == 0, "Hovering an ability box highlights it")
	game.bonfire_options()[0][1].call()
	check(game.bonfire_step() == "confirm" and game.service.ability == first and route.party[0].abilities.has(first), "Choosing an ability asks to confirm before training")
	_press(game, KEY_C)
	check(game.bonfire_step() == "move", "Back from the confirmation returns to the abilities")
	_press(game, KEY_BACKSPACE)
	check(game.bonfire_step() == "hero", "Back from the abilities returns to the heroes")
	game._bonfire_go("confirm", {"hero": 0, "ability": first})
	game.mouse_point = Vector2(-50, -50)
	game.service.focus = 0
	var next: String = Data.SPELLS[first][2]
	_press(game, KEY_ENTER)
	check(route.party[0].abilities.has(next) and not route.party[0].abilities.has(first), "Confirming trains the ability: %s -> %s" % [first, next])
	# Rest is confirmed too, and heals 30%.
	var resting = Game.new()
	made_games.append(resting)
	resting.route = Route.new(12, 3)
	resting.node = {"kind": "Bonfire", "region": 0, "pack": []}
	resting._open_service()
	resting.route.party[0].hp = 10
	var max_hp: int = resting.route.party[0].max_hp
	resting.bonfire_options()[0][1].call()
	check(resting.bonfire_step() == "rest" and resting.route.party[0].hp == 10, "Rest asks to confirm before healing")
	resting.bonfire_options()[1][1].call()
	check(resting.bonfire_step() == "choose", "Back from Rest returns to the choice")
	resting._bonfire_go("rest")
	resting.bonfire_options()[0][1].call()
	check(resting.route.party[0].hp == mini(max_hp, 10 + floori(max_hp * 0.3)), "Confirming Rest heals 30%% of max HP")
	# One hero skips the hero choice, and Back skips it too.
	var solo = Game.new()
	made_games.append(solo)
	solo.route = Route.new(13, 3)
	solo.node = {"kind": "Bonfire", "region": 0, "pack": []}
	solo._open_service()
	solo._bonfire_train()
	check(solo.bonfire_step() == "move" and solo.service.hero == 0, "A lone Wizard goes straight to his spells")
	solo._bonfire_back()
	check(solo.bonfire_step() == "choose", "Back from a lone hero's abilities returns to Rest or Train")


func _biome_titles() -> void:
	var Game = load("res://game.gd")
	var measure = load("res://art.gd").new(null)
	check(range(4).map(func(r: int) -> String: return Game.biome_title(r)) == ["FOREST", "DESERT", "CAVE", "VOLCANO"], "Each biome's plate names it")
	var max_offset := (Route.COLUMNS - 6) * 167.0
	var overlaps := []
	var strays := []
	var hidden := []
	for seed_value in range(1, 41):
		var route := Route.new(seed_value, 3)
		var labels: Dictionary = Game.map_labels(route, measure)
		var blockers := []
		for c in Route.COLUMNS:
			for index in route.columns[c].size():
				var n: Dictionary = route.columns[c][index]
				var hit: Rect2 = Game.node_hit_rect(n, Game.node_point(route, c, index))
				# Room for a hovered node's 20% grow and bob, and its pushed label.
				blockers.append(Rect2(hit.get_center() - hit.size * 0.65, hit.size * 1.3))
				blockers.append(labels[Vector2i(c, index)].grow(14))
		for i in 4:
			var plate: Rect2 = Game.biome_plate_rect(i)
			var band := Rect2(Game.MAP_BAND_X + i * Game.MAP_BAND, 0, Game.MAP_BAND, Game.VIEW.y)
			if not band.encloses(plate.grow_individual(38, 0, 38, 0)):
				strays.append([seed_value, i])
			var first: Vector2 = Game.node_point(route, i * 6, 0)
			var last: Vector2 = Game.node_point(route, i * 6 + 5, 0)
			if absf(plate.get_center().x - (first.x + last.x) * 0.5) > 0.5:
				hidden.append([seed_value, i])
			var drawn := plate.grow(6).grow_individual(40, 0, 40, 6)
			for blocker: Rect2 in blockers:
				if drawn.intersects(blocker):
					overlaps.append([seed_value, i])
					break
	check(strays.is_empty(), "Biome plates (and banner tails) stay over their own region: %s" % [strays.slice(0, 4)])
	check(hidden.is_empty(), "Each plate is centred on its biome's six columns: %s" % [hidden.slice(0, 4)])
	check(overlaps.is_empty(), "Biome plates never cover a node, a hovered node or a label: %s" % [overlaps.slice(0, 4)])
	# Plates are part of the map: panning moves every plate by exactly the pan, at any offset.
	var moved := []
	for i in 4:
		for offset: float in [0.0, 120.0, 900.0, max_offset]:
			var rect: Rect2 = Game.biome_plate_rect(i, offset)
			if not rect.position.is_equal_approx(Game.biome_plate_rect(i).position - Vector2(offset, 0)):
				moved.append([i, offset])
	check(moved.is_empty(), "Plates scroll exactly with the map, never pinned or clamped to the screen: %s" % [moved])
	# Drawn as background: before any path or node, right after the ground.
	var source: String = Game.source_code
	var draw_map := source.substr(source.find("func _draw_map() -> void:"))
	draw_map = draw_map.substr(0, draw_map.find("\nfunc ", 10))
	var plate_at := draw_map.find("_draw_biome_plate(")
	check(plate_at > draw_map.find("_draw_map_ground(") and plate_at < draw_map.find("draw_polyline(") and plate_at < draw_map.find("draw_circle(") and not source.contains("biome_plate_alpha"), "Plates are drawn with the ground, under paths and nodes, with no fade")


func _defeat_screen() -> void:
	var Game = load("res://game.gd")
	check(ResourceLoader.exists(Game.DEFEAT_BACKGROUND) and load(Game.DEFEAT_BACKGROUND) is Texture2D, "The defeat art is a bundled texture")
	var image := Vector2(load(Game.DEFEAT_BACKGROUND).get_size())
	var view := Rect2(Vector2.ZERO, Game.VIEW)
	check(Game.cover_rect(view, image).encloses(view) and Game.cover_rect(Rect2(-200, 0, 1680, 850), image).encloses(Rect2(-200, 0, 1680, 850)), "The defeat art covers the whole window at any aspect ratio")
	var problems := []
	var labels := []
	for setup: Array in [[false, 0, false], [false, 4, true], [false, 4, false], [true, 4, false]]:
		var game = Game.new()
		made_games.append(game)
		game.route = Route.new(5, 3)
		game.practice = setup[0]
		game.difficulty = setup[1]
		if setup[2]:
			game.route.defeated.append("wolf")
		game.scene = "defeat"
		var buttons: Array = game.defeat_buttons()
		labels.append(buttons.map(func(entry: Array) -> String: return entry[1]))
		if Game.DEFEAT_PLATE.intersects(Game.DEFEAT_FROG):
			problems.append("plate")
		for k in buttons.size():
			var rect: Rect2 = buttons[k][0]
			if not Game.DEFEAT_PLATE.grow(-8).encloses(rect) or rect.intersects(Game.DEFEAT_FROG):
				problems.append([setup, k, rect])
			if k > 0 and rect.intersects(buttons[k - 1][0]):
				problems.append(["overlap", setup, k])
	check(problems.is_empty(), "Defeat plate and buttons stay inside the plate and off the fallen frog: %s" % [problems])
	check(labels[0] == ["Retry encounter", "Return to title"] and labels[1] == ["Bonus Round", "Return to title"] and labels[2] == ["Return to title"] and labels[3] == ["Retry encounter", "Back to encyclopedia"], "Defeat offers the same choices as before: %s" % [labels])
	var game = Game.new()
	made_games.append(game)
	game.route = Route.new(5, 3)
	game.difficulty = 4
	game.scene = "defeat"
	var only: Array = game.defeat_buttons()[0]
	game._click(only[0].get_center())
	check(game.scene == "defeat" or game.scene == "title", "Clicking a defeat button is wired up")


# A run standing on an event node: column `c`, having walked `lanes` (one lane per earlier column).
func _event_route(seed_value: int, c: int, lanes: Array) -> Route:
	var route := Route.new(seed_value, 3)
	route.recruit()
	for k in c:
		route.finish(lanes[k] if k < lanes.size() else route.available()[0])
	return route


func _event_game(route: Route, id: String, lane := 0):
	var game = load("res://game.gd").new()
	made_games.append(game)
	game.art = load("res://art.gd").new(game)
	game.route = route
	game.lane = lane
	game.node = {"kind": "Event", "region": Route.event_by_id(id).region, "pack": [], "lane": lane}
	route.flags["event@%d:%d" % [route.column, lane]] = id
	game._open_service()
	return game


func _event_pool() -> void:
	var Game = load("res://game.gd")
	check(Data.EVENTS.size() == 14 and not Data.EVENTS.any(func(event: Dictionary) -> bool: return event.id == "sweet-scent"), "The list's events are in, and the Carnivorous Plant replaced Sweet Scent")
	var regions := {}
	for event: Dictionary in Data.EVENTS:
		regions[event.id] = event.region
	check(regions == {"water-mirage": 1, "carnivorous-plant": 0, "strange-merchant": 2, "sandworms": 1, "desert-soldiers": 1, "volcano-bomb": 3, "obelisk": 2, "statue": -1, "dragon-skull": 3, "koala-witch": -1, "raccoon-witch": -1, "rabbit-witch": -1, "witch-sisters": -1, "raccoon-wolves": 0}, "Each event sits in its biome: %s" % [regions])
	# Water Mirage already matched the list: 200 gold and 25% weaker next fight, or +3 Water and -4 speed next fight.
	var mirage: Dictionary = Route.event_by_id("water-mirage")
	check(mirage.choices[0].gold == 200 and mirage.choices[0].effects[0] == {"type": "damage_reduction", "value": 0.75, "fights": 1}
		and mirage.choices[1].element == [1, 3] and mirage.choices[1].effects[0] == {"type": "speed_reduction", "value": 4, "fights": 1}, "Water Mirage matches the event list")
	# Picks come from the region's pool at random and never repeat within a run.
	var picks := {}
	var repeats := []
	for seed_value in range(1, 60):
		var route := Route.new(seed_value, 3)
		route.column = 8
		route.lane = 0
		var seen := []
		for lane in 3:
			var event: Dictionary = route.event_for(1, lane)
			picks[event.id] = true
			if event.id in seen and route.event_pool(1, lane).size() > 0:
				repeats.append([seed_value, event.id])
			seen.append(event.id)
			check(event.region in [1, -1], "A desert event is a desert one")
	check(picks.has("sandworms") and picks.has("desert-soldiers") and picks.has("water-mirage"), "Every desert event comes up across runs: %s" % [picks.keys()])
	check(repeats.is_empty(), "No event repeats within a run while others are left: %s" % [repeats.slice(0, 3)])
	var route := Route.new(4, 3)
	route.column = 9
	route.lane = 0
	var first: Dictionary = route.event_for(1, 2)
	check(route.event_for(1, 2).id == first.id and route.seen_events.has(first.id), "A node keeps its event once met (so resuming meets the same one)")
	# The plant needs a fork within two columns.
	var straight := _event_route(3, 6, [])
	var fork := straight.last_branch()
	check(Route.event_by_id("carnivorous-plant").needs == "branch" and straight.event_possible(Route.event_by_id("carnivorous-plant")) == (fork >= 0 and straight.column - fork <= 2), "The plant appears only when the last fork is at most 2 columns back")
	# Saves keep the event state.
	var kept := _event_route(5, 5, [])
	kept.tongues = 2
	kept.flags.plant = true
	kept.blocked = {"column": 5, "lane": 0}
	Route.save_path = "user://regression-events.save"
	check(kept.store() == OK, "Event state saves")
	var back = Route.restore()
	check(back != null and back.tongues == 2 and back.flags.plant and back.path == kept.path and back.blocked == kept.blocked and back.seen_events == kept.seen_events, "Event state survives a reload")
	Route.erase_save()
	Route.save_path = Route.SAVE


func _event_plant() -> void:
	# Find a run whose current column is right after a fork.
	var route: Route = null
	for seed_value in range(1, 80):
		var candidate := _event_route(seed_value, 7, [])
		var c := candidate.last_branch()
		if c >= 0 and c < candidate.column and candidate.column - c <= 2:
			route = candidate
			break
	check(route != null, "A run with a recent fork exists")
	if route == null:
		return
	route.potions = ["health_potion", "time_potion"]
	var game = _event_game(route, "carnivorous-plant", route.available()[0])
	check(game.event_buttons().size() == 2 and game.event_buttons().all(func(b: Array) -> bool: return b[4]), "Both plant choices are open with a potion and a weapon")
	_press(game, KEY_1)
	check(game.service.has("pick") and game.service.pick.kind == "potion" and game.event_buttons().size() == 3, "Feeding asks which potion (with Back)")
	_press(game, KEY_2)
	check(route.potions == ["health_potion"] and route.flags.get("plant", false) and game.service.has("outcome"), "The chosen potion is fed and the plant remembers")
	var gift: String = game.service.outcome.items[0]
	check(Data.EQUIPMENT.has(gift) and (Battle.has_gear(route.party[0], gift) or Battle.has_gear(route.party[1], gift) or not game.service.give.is_empty() or route.party.any(func(h: Dictionary) -> bool: return h.inventory.any(func(e: Dictionary) -> bool: return e.id == gift))), "It burps out a piece of equipment for the party")
	while not game.service.give.is_empty():
		_press(game, KEY_1)
	check(game.event_settled(), "Then the route continues")
	# The grown plant ambushes a later Fight, deterministically, at 1.5x HP.
	var ambush = load("res://game.gd").new()
	made_games.append(ambush)
	ambush.route = route
	var hit := -1
	for c in range(route.column, Route.COLUMNS - 1):
		route.column = c
		for index in route.columns[c].size():
			if route.columns[c][index].kind == "Fight" and ambush.plant_ambush(route, index):
				hit = index
				break
		if hit >= 0:
			break
	check(hit >= 0, "Some later fight is the plant's ambush")
	route.lane = 0
	route.flags.compass = true
	ambush._select_node(hit)
	check(ambush.battle != null and ambush.battle.enemies[0].id == "carnivorous_plant" and ambush.battle.enemies[0].max_hp == floori(Data.ENEMIES.carnivorous_plant[1] * Data.PLANT_SCALE) and not route.flags.has("plant"), "The fed plant comes back bigger, once")
	# Cutting it: it eats the weapon and sends the party back to the fork.
	var cut: Route = null
	var at := -1
	for seed_value in range(1, 80):
		var candidate := _event_route(seed_value, 8, [])
		var c := candidate.last_branch()
		if c >= 0 and c < candidate.column and candidate.column - c <= 2:
			cut = candidate
			at = c
			break
	if cut == null:
		check(false, "A run to cut the plant in")
		return
	var walked: Array = cut.path.duplicate()
	var cutter = _event_game(cut, "carnivorous-plant", cut.available()[0])
	_press(cutter, KEY_2)
	if cutter.service.has("pick"):
		_press(cutter, KEY_1)
	check(cut.party[0].gear.weapon1 == null and cutter.service.outcome.get("backtrack", false) and not cutter.event_settled(), "The plant eats the Wizard's staff, and you must go back")
	check(cut.column == at and not cut.available().has(walked[at]) and cut.available().size() >= 1 and cut.path == walked.slice(0, at), "Back at the fork, the path taken before is closed")
	var other: int = cut.available()[0]
	cut.finish(other)
	check(cut.blocked.is_empty() and cut.path[at] == other, "Taking the other path clears the block")


func _event_merchant() -> void:
	var route := _event_route(6, 13, [])
	route.gold = 200
	var game = _event_game(route, "strange-merchant")
	check(game.event_settled() and game.event_buttons().size() == 3, "The merchant can be left at any time")
	_press(game, KEY_1)
	_press(game, KEY_2)
	if not game.service.give.is_empty():
		_press(game, KEY_1)
	_press(game, KEY_3)
	var head := route.party.any(func(hero: Dictionary) -> bool: return hero.trinkets.any(func(entry: Dictionary) -> bool: return entry.id == "strange-shrunken-head"))
	check(route.gold == 60 and route.potions.has("shrink_potion") and head and route.tongues == 3, "Shrink Potion 30 G, Shrunken Head 60 G, 3 Monster Tongues 50 G")
	check(game.event_choice_block(0) == "Sold", "Each ware sells once")
	var bearer: Dictionary = route.party[0] if route.party[0].trinkets.any(func(e: Dictionary) -> bool: return e.id == "strange-shrunken-head") else route.party[1]
	check(Battle.gear_value(bearer, "luck") <= -5 and Battle.gear_value(bearer, "mana") >= 10, "The head gives -5 Luck and +10 Mana")
	# Shrink Potion: half Strength, double Dexterity, for 5 minutes.
	var battle := _item_battle([], ["golem"], 2)
	battle.party[0].stats[1] = 7
	battle.party[0].stats[2] = 5
	var strength: int = battle.stat(1)
	var dexterity: int = battle.stat(2)
	battle.potions = ["shrink_potion"]
	check(battle.use_potion(0) and battle.stat(1) == floori(strength / 2.0) and battle.stat(2) == dexterity * 2 and is_equal_approx(battle.effects.Shrunk - battle.time, 300.0), "Shrink halves Strength and doubles Dexterity for 5 minutes")
	check(battle.stat(2, 1) == battle.party[1].stats[2] + int(Battle.gear_value(battle.party[1], "dexterity")), "Only the drinker shrinks")
	var found := {}
	for i in 300:
		var rolled := route.roll_potion(30)
		if rolled != "":
			found[rolled] = true
	check(not found.has("shrink_potion"), "Shrink Potions don't drop after fights")
	# Tongues: the Blacksmith takes one instead of gold.
	route.gold = 0
	Battle.equip(route.party[0], "sturdy-helmet")
	check(route.forge(0, "helmet") != "" and route.tongues == 2 and route.gold == 0, "Forging spends a tongue instead of gold")


func _event_sandworms() -> void:
	var passes := 0
	var fails := 0
	for seed_value in range(1, 40):
		var route := _event_route(seed_value, 8, [])
		route.potions.clear()
		var out := route.resolve_event(Route.event_by_id("sandworms"), 0)
		var save: Dictionary = out.save
		var dexterity := 0
		for hero: Dictionary in route.party:
			dexterity = maxi(dexterity, Battle.total_stat(hero, 2))
		check(save.bonus == floori(dexterity / 2.0) and save.total == save.roll + save.bonus and save.pass == (save.total >= 15) and save.roll >= 1 and save.roll <= 20, "Jump: d20 + Dexterity/2 vs 15")
		if save.pass:
			passes += 1
			check(out.items == ["sandworm-scale"] and not out.has("fight"), "Success: a Sandworm Scale")
		else:
			fails += 1
			check(out.fight == ["sand_worm", "sand_worm"], "Failure in the second biome: fight 2 Sand Worms")
	check(passes > 0 and fails > 0, "Jumps both pass and fail (%d / %d)" % [passes, fails])
	var still := _event_route(2, 19, []).resolve_event(Route.event_by_id("sandworms"), 1)
	check(still.save.stat == 1 and (still.items == ["sandworm-reins"] if still.save.pass else still.fight.size() == 4), "Stay still: d20 + Strength/2; failing in the fourth biome means 4 worms")
	check(Data.EQUIPMENT["sandworm-scale"].stats == {"mana": 5} and Data.EQUIPMENT["sandworm-reins"].stats == {"speed": 4}, "Scale +5 Mana, Reins +4 Speed")
	# Thrust: a Giant Sand Worm, and winning gives an extra equipment pick.
	var route := _event_route(9, 8, [])
	var game = _event_game(route, "sandworms")
	_press(game, KEY_3)
	check(game.service.outcome.fight == ["giant_worm"] and not game.event_settled() and game.event_buttons()[0][1] == "Fight!", "Thrusting starts a Giant Sand Worm fight")
	_press(game, KEY_ENTER)
	check(game.scene == "battle" and game.battle.enemies[0].id == "giant_worm", "Fight! starts it")
	for enemy: Dictionary in game.battle.enemies:
		enemy.hp = 0
	game.battle.result = "victory"
	game._finish_battle()
	var loot: int = game.steps.filter(func(step: Dictionary) -> bool: return step.kind == "loot").size()
	check(loot == 2 + game.battle.chests or loot == 1 + game.battle.chests + 1, "The win offers an extra equipment pick (%d loot steps)" % loot)


func _event_soldiers() -> void:
	var sharpened := 0
	var kept := 0
	for seed_value in range(1, 30):
		var route := _event_route(seed_value, 8, [])
		var staff: Dictionary = route.party[0].gear.weapon1
		var out := route.resolve_event(Route.event_by_id("desert-soldiers"), 0, [0, "weapon1"])
		if route.party[0].gear.weapon1 != null:
			sharpened += 1
			check(staff.sharp == Data.SHARPEN and out.items.is_empty(), "Sharpened: the staff comes back with +2")
		else:
			kept += 1
			check(out.items == ["boots-of-firewalking"], "Kept: Boots of Firewalking instead")
		route.potions = ["health_potion"]
		var gift := route.resolve_event(Route.event_by_id("desert-soldiers"), 1, 0)
		check(route.potions.is_empty() and gift.items.size() == 1 and gift.items[0] in ["compass", "divining-rod"], "A potion buys a Compass or a Divining Rod")
	check(sharpened > 0 and kept > 0, "The soldiers both sharpen and keep weapons (%d / %d)" % [sharpened, kept])
	# Sharpened weapons strike harder.
	var battle := _item_battle([], ["golem"])
	battle.party[0].gear.weapon1.sharp = Data.SHARPEN
	var hp: int = battle.enemies[0].hp
	battle._weapon_meters(battle.party[0], Data.EQUIPMENT["gnarled-staff"].strike[0])
	check(hp - battle.enemies[0].hp >= Data.EQUIPMENT["gnarled-staff"].strike[1] + Data.SHARPEN, "A sharpened staff's meter hits for +2")
	# Boots of Firewalking: burning hurts once per 9s instead of every 3s.
	for boots: bool in [false, true]:
		var burned := _item_battle(["boots-of-firewalking"] if boots else [], ["golem"])
		for enemy: Dictionary in burned.enemies:
			enemy.charge = -9999.0
		burned._status("Burning", 60.0)
		var before: int = burned.party[0].hp
		for i in roundi(18.5 / Battle.STEP):
			burned.advance(false, false)
		var lost: int = before - burned.party[0].hp
		check(lost == (2 if boots else 6), "%s, 18s of burning costs %d HP" % ["With Firewalking" if boots else "Without", lost])
	# Divining Rod: +10% gold.
	var plain := _item_battle([], ["golem"])
	var rod := _item_battle(["divining-rod"], ["golem"])
	check(rod.gold == roundi(plain.gold * 1.1), "The Divining Rod adds 10%% gold (%d vs %d)" % [rod.gold, plain.gold])
	# Compass: one move ignores the paths, then it is spent.
	var route := _event_route(3, 6, [])
	Battle.equip(route.party[0], "compass")
	var linked: Array = route.available()
	route.flags.compass = true
	check(route.available().size() == route.columns[route.column].size(), "A raised Compass opens every node in the next column")
	var far := -1
	for index in route.columns[route.column].size():
		if not linked.has(index):
			far = index
	route.finish(far if far >= 0 else 0)
	check(not route.has_compass() and not route.flags.has("compass") and route.lane == (far if far >= 0 else 0), "Travelling with it spends the Compass")


func _event_bomb() -> void:
	var Game = load("res://game.gd")
	var route := _event_route(4, 19, [])
	route.resolve_event(Route.event_by_id("volcano-bomb"), 0)
	var game = Game.new()
	made_games.append(game)
	game.route = route
	game.node = {"kind": "Fight", "region": 3, "pack": ["flameo"], "enemy": "flameo"}
	game._start_battle("flameo")
	check(game.battle.enemies.map(func(e: Dictionary) -> String: return e.id) == ["flameo", "bomb"], "The taunted Bomb joins the next fight")
	route.finish_fight(["flameo", "bomb"])
	check(route.events.is_empty(), "Only the next fight")
	route.resolve_event(Route.event_by_id("volcano-bomb"), 1)
	game._start_battle("flameo")
	check(game.battle.has_effect("Burning") and is_equal_approx(game.battle.effects.Burning, 9.0) and game.battle.enemies.size() == 1, "Letting it blow: the next fight starts Burning for 3 ticks")
	check(Data.event_effect_text(route.events[0]) == "start Burning" and Data.event_effect_text({"type": "extra_enemy", "id": "bomb"}) == "Bomb joins the fight", "The effects read clearly in the pause menu")


func _event_layout() -> void:
	# Every event's panel: buttons and notes inside the panel, above Continue route, one key each.
	var problems := []
	for event: Dictionary in Data.EVENTS:
		var route := _event_route(7, 13, [])
		route.potions = ["health_potion", "time_potion"]
		route.gold = 999
		var game = _event_game(route, event.id)
		var buttons: Array = game.event_buttons()
		var continue_rect := Rect2(640 - 112, 650, 224, 43)
		for b: Array in buttons:
			var rect: Rect2 = b[0]
			if not game.EVENT_PANEL.encloses(rect.grow_individual(0, 0, 0, 20)) or rect.intersects(continue_rect):
				problems.append([event.id, b[1]])
			for line: String in game.art.wrap(b[5], 900, 13):
				if game.art.width_of(line, 13) > game.EVENT_PANEL.size.x - 20:
					problems.append([event.id, "note too wide", b[1]])
		if buttons.size() != event.choices.size():
			problems.append([event.id, "buttons"])
	check(problems.is_empty(), "Event choices fit their panel above Continue: %s" % [problems])


func _event_obelisk() -> void:
	var route := _event_route(8, 13, [])
	route.party[0].abilities = ["fireball", "leaf-shield-2", "cleanse", "slow", "fire-storm", "void-out", "lightning-ball", "rainbow-blast"]
	var game = _event_game(route, "obelisk")
	_press(game, KEY_1)
	check(game.service.has("obelisk") and game.service.obelisk.hero == 0 and game.service.obelisk.forgetting and not game.event_settled(), "Touching the obelisk starts with the Wizard forgetting an ability")
	check(game.event_buttons().size() == 8, "All 8 known spells can be forgotten")
	var continue_rect := Rect2(640 - 112, 650, 224, 43)
	var outside: Array = game.event_buttons().filter(func(b: Array) -> bool: return not game.EVENT_PANEL.encloses(b[0]) or b[0].intersects(continue_rect))
	check(outside.is_empty(), "Eight ability boxes fit the panel above Continue")
	_press(game, KEY_1)
	var ups: Array = game.event_buttons()
	check(not game.service.obelisk.forgetting and ups.size() == 7 and ups[ups.size() - 1][1] == "Back"
		and not ups.any(func(b: Array) -> bool: return b[6] == "fireball" or b[6] == "leaf-shield-2"), "Upgrades skip the forgotten Fireball and maxed Leaf Shield, with Back last")
	_press(game, KEY_7)
	check(game.service.obelisk.forgetting and game.service.obelisk.forgot == "" and route.party[0].abilities.has("fireball"), "Back undoes the pending forget")
	_press(game, KEY_2)
	_press(game, KEY_1)
	check(not route.party[0].abilities.has("leaf-shield-2") and route.party[0].abilities.has("fireball-2") and route.party[0].abilities.size() == 7, "The Wizard forgets Leaf Shield and Fireball becomes level 2")
	check(game.service.obelisk.hero == 1 and game.service.obelisk.forgetting, "Then the Warrior's turn")
	_press(game, KEY_3)
	_press(game, KEY_1)
	check(route.party[1].abilities == ["slash-2", "concussion"] and game.event_settled(), "The Warrior forgets Wild Strike and upgrades Slash; the event is settled")
	check(game.service.outcome.text.contains("forgot Leaf Shield") and game.service.outcome.text.contains("upgraded Slash"), "The outcome lists what changed: %s" % game.service.outcome.text)
	# A lone ability can't be forgotten: the hero only upgrades it.
	var lone := _event_route(8, 13, [])
	lone.party[0].abilities = ["fireball"]
	lone.party[1].abilities = ["slash-2"]
	var solo = _event_game(lone, "obelisk")
	_press(solo, KEY_1)
	check(not solo.service.obelisk.forgetting and solo.event_buttons().size() == 1, "With one ability, the Wizard skips straight to upgrading it")
	_press(solo, KEY_1)
	check(lone.party[0].abilities == ["fireball-2"] and solo.event_settled() and solo.service.outcome.text.contains("nothing the obelisk wants"), "A Warrior with one maxed ability is passed over")


func _event_statue() -> void:
	var prayed := _event_route(9, 6, [])
	var game = _event_game(prayed, "statue")
	_press(game, KEY_1)
	if not game.service.give.is_empty():
		_press(game, KEY_1)
	var book := prayed.party.any(func(hero: Dictionary) -> bool: return hero.trinkets.any(func(e: Dictionary) -> bool: return e.id == "book-of-the-dead"))
	check(book and prayed.flags.statue == "pray" and prayed.shrine_cursed() and game.event_settled(), "Praying gives the Book of the Dead and curses the shrines")
	check(prayed.shrine_name("luck") == "Cursed Shrine of Luck" and prayed.shrine_text("luck") == "-20 Luck for the next 3 fights" and prayed.shrine_text("hero") == "-5 to all stats for the next 3 fights", "Cursed shrines read as penalties")
	prayed.bless("strength")
	check(prayed.shrine_bonus() == [0, -15, 0, 0, 0, 0], "A cursed Shrine of Strength takes 15 Strength")
	# The cursed shrine can't be walked away from.
	var shrine = _event_game(prayed, "statue")
	shrine.node = {"kind": "Shrine", "region": 0, "pack": [], "lane": 0}
	shrine._open_service()
	shrine.service.type = "luck"
	shrine.scene = "service"
	check(shrine.service_blocked(), "A cursed shrine can't be left without accepting it")
	shrine._blessing()
	check(prayed.shrines.size() == 2 and prayed.shrines[1].mult == -1.0, "Accepting it adds the curse")
	var refused := _event_route(9, 6, [])
	refused.resolve_event(Route.event_by_id("statue"), 1)
	check(refused.shrine_text("luck") == "+24 Luck for the next 3 fights" and refused.shrine_text("speed") == "+36 Speed for the next 3 fights", "Refusing makes shrines 20% stronger")
	refused.bless("hero")
	check(refused.shrine_bonus() == [6, 6, 6, 6, 6, 6], "Shrine of the Hero gives +6 after refusing")
	Route.save_path = "user://regression-statue.save"
	check(refused.store() == OK and Route.restore().shrine_bonus() == [6, 6, 6, 6, 6, 6], "Shrine strength survives a reload")
	# Book of the Dead: +20% stats per enemy death this fight.
	var battle := _item_battle(["book-of-the-dead"], ["wolf", "wolf", "golem"])
	battle.party[0].stats[1] = 10
	var base: int = battle.stat(1, 0)
	battle.strike(battle.enemies[0], 999)
	check(battle.kills == 1 and battle.stat(1, 0) == roundi(base * 1.2), "One death: +20%% Strength (%d -> %d)" % [base, battle.stat(1, 0)])
	battle.strike(battle.enemies[1], 999)
	check(battle.stat(1, 0) == roundi(base * 1.4) and battle.gear_notes().has("Book of the Dead: stats +40%"), "Two deaths: +40%")
	var plain := _item_battle([], ["wolf", "golem"])
	var plain_base: int = plain.stat(1, 0)
	plain.strike(plain.enemies[0], 999)
	check(plain.stat(1, 0) == plain_base, "Without the book, deaths change nothing")


func _event_skull() -> void:
	var took := _event_route(10, 19, [])
	var game = _event_game(took, "dragon-skull")
	_press(game, KEY_1)
	if not game.service.give.is_empty():
		_press(game, KEY_1)
	var wearer := -1
	for i in took.party.size():
		if took.party[i].gear.helmet != null and took.party[i].gear.helmet.id == "great-skull-helm":
			wearer = i
	check(wearer >= 0 and Data.EQUIPMENT["great-skull-helm"].rarity == "heroic", "Taking the skull gives the heroic Great Skull Helm")
	# The helm: 1 Disease, skull blocks that grant Skull Fury.
	var battle := _item_battle(["great-skull-helm"], ["golem"])
	for enemy: Dictionary in battle.enemies:
		enemy.charge = -9999.0
	check(battle.disease == 1 and is_equal_approx(battle.board.spawn_marks.get("skull", 0.0), 0.04), "The wearer starts with 1 Disease and skull blocks can spawn")
	var hp: int = battle.party[0].hp
	for i in roundi(20.5 / Battle.STEP):
		battle.advance(false, false)
	check(hp - battle.party[0].hp == 2, "Disease costs 1 HP every 10s (%d in 20s)" % (hp - battle.party[0].hp))
	battle.disease = 0
	var marked := 0
	for i in 40:
		for block: Dictionary in battle.board._fresh_row(battle.board.ROWS - 1):
			if block.get("mark") == "skull":
				marked += 1
	check(marked > 0 and marked < 40, "About 4%% of new blocks carry a skull (%d of 240)" % marked)
	battle.board.cleared_marks = {"skull": 1}
	battle._on_clear([], [0, 0, 0, 0, 0, 0], 1)
	var golem: Dictionary = battle.enemies[0]
	var before: int = golem.hp
	battle.strike(golem, 3)
	check(battle.has_effect("Skull Fury") and before - golem.hp == 6 and is_equal_approx(battle.effects["Skull Fury"] - battle.time, Data.SKULL_FURY), "A skull match: double damage for 60s")
	# A skull block counts as matched through the board.
	var board := Board.new(RandomNumberGenerator.new())
	for y in Board.ROWS:
		for x in Board.COLS:
			board.grid[y][x] = null
	for x in 3:
		board.grid[Board.PLAYABLE - 1][x] = board._block(2)
	board.grid[Board.PLAYABLE - 1][1].mark = "skull"
	for x in range(3, Board.COLS):
		board.grid[Board.PLAYABLE - 1][x] = board._block(x % 2)
	for x in Board.COLS:
		board.grid[Board.ROWS - 1][x] = board._block(3 + x % 2)
	board.claim_matches()
	var seen := {}
	board.cleared.connect(func(_g: Array, _c: Array, _d: int) -> void: seen.merge(board.cleared_marks))
	for i in 200:
		board.advance(Battle.STEP, 0.0)
	check(seen.get("skull", 0) == 1, "The board reports the skull in the cleared wave: %s" % [seen])
	# Destroy: +1 to every element, and 1% cursed blocks in fights.
	var smashed := _event_route(10, 19, [])
	var wizard: Array = smashed.party[0].elements.duplicate()
	var meters: Array = smashed.party[1].max_meters.duplicate()
	smashed.resolve_event(Route.event_by_id("dragon-skull"), 1)
	check(smashed.party[0].elements == wizard.map(func(v: int) -> int: return v + 1) and smashed.party[1].max_meters == meters.map(func(v: int) -> int: return v + 1) and smashed.flags.cursed_blocks, "Destroying it: +1 every element for both heroes, and cursed blocks")
	var Game = load("res://game.gd")
	var fight = Game.new()
	made_games.append(fight)
	fight.route = smashed
	fight.node = {"kind": "Fight", "region": 3, "pack": ["flameo"], "enemy": "flameo"}
	fight._start_battle("flameo")
	check(is_equal_approx(fight.battle.board.spawn_marks.get("curse", 0.0), Data.CURSED_BLOCKS), "Fights after that spawn cursed blocks at 1%")
	var cursed := 0
	for i in 400:
		for block: Dictionary in fight.battle.board._fresh_row(Board.ROWS - 1):
			if block.get("mark") == "curse":
				cursed += 1
	check(cursed > 4 and cursed < 60, "Roughly 1%% of new blocks are cursed (%d of 2400)" % cursed)
	var stats: Array = Game.stat_detail_lines("great-skull-helm")
	check(stats.size() == 4 and Game.stat_detail_lines("book-of-the-dead").size() == 1, "The new gear explains every stat")


func _trinket_limit() -> void:
	# The rule: a third trinket goes to the inventory instead of being worn.
	var hero := Battle.character(0, 3)
	Battle.equip(hero, "rabbits-foot")
	Battle.equip(hero, "sandworm-scale")
	var out := Battle.equip(hero, "sandworm-reins")
	check(Data.MAX_TRINKETS == 2 and hero.trinkets.size() == 2 and out.size() == 1 and hero.inventory.any(func(e: Dictionary) -> bool: return e.id == "sandworm-reins"), "A hero wears at most 2 trinkets; a third goes to the inventory")
	# Through the game: loot, the shop and events all offer the swap.
	var route := Route.new(12, 3)
	route.recruit()
	var game = load("res://game.gd").new()
	made_games.append(game)
	game.art = load("res://art.gd").new(game)
	game.route = route
	game.lane = 0
	game.scene = "map"
	var wizard: Dictionary = route.party[0]
	game._give(0, "rabbits-foot")
	game._give(0, "sandworm-scale")
	check(wizard.trinkets.size() == 2 and not game.trinket_modal(), "The first two trinkets are simply worn")
	var said: String = game._give(0, "sandworm-reins")
	check(game.trinket_modal() and wizard.trinkets.size() == 2 and said.contains("already wears 2"), "A third asks what to do")
	var buttons: Array = game.trinket_buttons()
	check(buttons.size() == 3 and buttons[0][1] == "Swap" and buttons[2][1] == "Keep it in the inventory", "Swap either worn trinket, or keep the new one")
	var panel: Rect2 = game.TRINKET_PANEL
	check(buttons.all(func(b: Array) -> bool: return panel.encloses(b[0])) and not buttons[0][0].intersects(buttons[1][0]) and not buttons[1][0].intersects(buttons[2][0]), "The choice fits its panel")
	var speed_before: int = int(Battle.gear_value(wizard, "speed"))
	_press(game, KEY_2)
	check(not game.trinket_modal() and wizard.trinkets.map(func(e: Dictionary) -> String: return e.id) == ["rabbits-foot", "sandworm-reins"]
		and wizard.inventory.any(func(e: Dictionary) -> bool: return e.id == "sandworm-scale") and not wizard.inventory.any(func(e: Dictionary) -> bool: return e.id == "sandworm-reins"), "Key 2 swaps out the second trinket")
	check(int(Battle.gear_value(wizard, "speed")) == speed_before + 4 and int(Battle.gear_value(wizard, "mana")) < 5 + wizard.stats[3], "The swap changes the hero's stats")
	game._give(0, "divining-rod")
	_press(game, KEY_ESCAPE)
	check(not game.trinket_modal() and wizard.trinkets.size() == 2 and wizard.inventory.any(func(e: Dictionary) -> bool: return e.id == "divining-rod"), "Esc (Keep it) leaves the new one in the inventory")
	# Two at once queue up, one choice at a time.
	game._give(0, "compass")
	game._give(1, "rabbits-foot")
	game._give(1, "sandworm-scale")
	game._give(1, "strange-shrunken-head")
	check(game.trinket_queue.size() == 2 and game.trinket_queue[1].hero == 1, "Choices queue: the Wizard's first, then the Warrior's")
	_press(game, KEY_3)
	_press(game, KEY_1)
	check(not game.trinket_modal() and route.party[1].trinkets[0].id == "strange-shrunken-head", "The Warrior swaps his first trinket")
	# Equipping from the inventory when full also asks.
	var index := -1
	for i in wizard.inventory.size():
		if wizard.inventory[i].id == "divining-rod":
			index = i
	game.paused = true
	game._move_gear(0, index, 0)
	check(game.trinket_modal() and not game.paused and wizard.trinkets.size() == 2, "Equip from the inventory with 2 worn: the menu closes and the swap is offered")
	game.trinket_buttons()[0][2].call()
	check(wizard.trinkets[0].id == "divining-rod" and wizard.inventory.any(func(e: Dictionary) -> bool: return e.id == "rabbits-foot"), "...and the swap goes through")
	# The other heroes' inventory works too: the Warrior's spare to the Wizard.
	var spare: int = route.party[1].inventory.size()
	route.party[1].inventory.append(Battle.item("sandworm-scale"))
	game._move_gear(1, spare, 0)
	game.trinket_buttons()[1][2].call()
	check(route.party[1].inventory.size() == spare and wizard.trinkets[1].id == "sandworm-scale", "A trinket from the Warrior's bag swaps onto the Wizard")
	# Old saves with more than 2 trinkets load with the extras unequipped.
	var old := Route.new(13, 3)
	old.recruit()
	for id: String in ["rabbits-foot", "sandworm-scale", "sandworm-reins", "divining-rod"]:
		old.party[0].trinkets.append(Battle.item(id))
	Route.save_path = "user://regression-trinkets.save"
	check(old.store() == OK, "A save with 4 trinkets is written")
	var back = Route.restore()
	check(back != null and back.party[0].trinkets.size() == 2 and back.party[0].inventory.filter(func(e: Dictionary) -> bool: return Data.EQUIPMENT[e.id].slot == "trinket").size() == 2
		and back.party[0].hp <= back.party[0].max_hp, "It loads with 2 worn and the other 2 in the inventory")


func _paper_doll() -> void:
	var Game = load("res://game.gd")
	# Layout: slots sit inside each doll panel, don't overlap, and the panels stay clear of the rest of the screen.
	var problems := []
	for hero_index in 2:
		var panel: Rect2 = Game.doll_panel(hero_index)
		var rects := []
		for slot: String in Game.DOLL_SLOTS:
			var rect: Rect2 = Game.doll_slot_rect(hero_index, slot)
			if not panel.grow(-4).encloses(rect):
				problems.append([hero_index, slot, "outside"])
			for other: Rect2 in rects:
				if other.intersects(rect):
					problems.append([hero_index, slot, "overlap"])
			rects.append(rect)
		for count in range(1, 4):
			for i in count:
				if panel.intersects(Game.loot_card_rect(i, count)):
					problems.append([hero_index, "loot card", count])
		for rect: Rect2 in Game.victory_portrait_rects(6):
			if panel.intersects(rect):
				problems.append([hero_index, "portrait"])
		for i in 2:
			if panel.intersects(Rect2(640.0 - 340.0 + i * 340.0, 470, 300, 46)):
				problems.append([hero_index, "xp bar"])
		if panel.intersects(Game.SKIP_LOOT) or not Rect2(Vector2.ZERO, Game.VIEW).encloses(panel):
			problems.append([hero_index, "skip / view"])
	check(problems.is_empty() and Game.DOLL_SLOTS.size() == 9 and Game.DOLL_SLOTS.filter(func(s: String) -> bool: return s.begins_with("trinket")).size() == Data.MAX_TRINKETS,
		"Each doll has head, chest, both hands' rings and weapons, feet and 2 trinket slots, laid out clear of the reward screen: %s" % [problems])
	# Through the game: the dolls show the worn gear and only while equipment is being chosen.
	var route := Route.new(14, 3)
	route.recruit()
	Battle.equip(route.party[0], "rabbits-foot")
	var game = Game.new()
	made_games.append(game)
	game.art = load("res://art.gd").new(game)
	game.route = route
	game.lane = 0
	game.scene = "victory"
	game.xp_gain = []
	game.steps = [{"kind": "loot", "items": ["sturdy-helmet", "sandworm-scale", "frog-boots"]}]
	check(game.dolls_shown() and Game.doll_item(route.party[0], "weapon1") == "gnarled-staff" and Game.doll_item(route.party[0], "trinket0") == "rabbits-foot"
		and Game.doll_item(route.party[1], "weapon1") == "rusty-sword" and Game.doll_item(route.party[0], "trinket1") == "", "The dolls show what each hero wears, slot by slot")
	# Hovering a slot picks its item for the stat popup (and the V details).
	game.mouse_point = Game.doll_slot_rect(0, "weapon1").get_center()
	var hover: Array = game.doll_slot_at(game.mouse_point)
	check(hover.size() == 2 and hover[1] == "gnarled-staff" and game.detail_target()[1] == "gnarled-staff", "Hovering the Wizard's weapon slot shows the Gnarled Staff (and V details)")
	check(game.doll_slot_at(Game.doll_slot_rect(0, "trinket1").get_center()).is_empty(), "An empty slot has nothing to show")
	# Equipping flies the item from its card into the slot it ends up in.
	game.reduce_motion = false
	game._choose_loot("sturdy-helmet")
	if not game.steps.is_empty() and game.steps[0].kind == "assign":
		game._assign(1)
	var fly: Dictionary = game.doll_fly
	check(fly.get("id", "") == "sturdy-helmet" and fly.slot == "helmet" and fly.hero == 1 and game.steps.is_empty() and game.dolls_shown(), "The helmet flies to the Warrior's head slot, and the dolls stay up while it flies")
	check(fly.from.get_center().distance_to(Game.loot_card_rect(0, 3).get_center()) < 80.0, "It starts from its reward card")
	game._advance_doll(Game.DOLL_FLY * 0.5)
	check(not game.doll_fly.is_empty(), "Still flying halfway")
	game._advance_doll(Game.DOLL_FLY)
	check(game.doll_fly.is_empty() and game.dolls_shown() and Game.doll_item(route.party[1], "helmet") == "sturdy-helmet"
		and game.doll_slot_at(Game.doll_slot_rect(1, "helmet").get_center()) == [Game.doll_slot_rect(1, "helmet"), "sturdy-helmet"], "It lands in the slot and the dolls stay up showing it")
	# Reduced motion skips the flight.
	game.steps = [{"kind": "loot", "items": ["sandworm-scale"]}]
	game.reduce_motion = true
	game._choose_loot("sandworm-scale")
	if not game.steps.is_empty() and game.steps[0].kind == "assign":
		game._assign(0)
	check(game.doll_fly.is_empty() and Game.doll_item(route.party[0], "trinket1") == "sandworm-scale", "With reduced motion it is simply equipped")
	check(Game.worn_slot(route.party[0], "sandworm-scale") == "trinket1" and Game.worn_slot(route.party[0], "frog-boots") == "", "worn_slot finds where an item went")
	# The dolls stay through every later step: another pick, a skip, a potion swap and the Continue button.
	route.potions = []
	for i in route.max_potions():
		route.potions.append("mana_potion")
	game.steps = [{"kind": "loot", "items": ["frog-boots"]}, {"kind": "potion", "id": "health_potion"}]
	game._skip_loot()
	check(game.dolls_shown() and game.steps[0].kind == "potion", "Skipping equipment keeps the dolls up for the potion swap")
	game._swap_potion(-1)
	check(game.dolls_shown() and game.steps.is_empty(), "They stay once all rewards are settled, beside Continue")
	# A fresh victory without equipment doesn't raise them.
	game.route.pending = {"enemy": "wolf", "xp": 0, "gold": 0, "score": 0, "steps": [], "xp_gain": [], "text": "", "potion": ""}
	game._resume_victory()
	check(not game.dolls_shown(), "A victory with no equipment shows no dolls")


func _event_raccoon() -> void:
	# Help him: fight 3 wolves; winning brings the raccoon along for the rest of the run.
	var route := _event_route(3, 2, [])
	var game = _event_game(route, "raccoon-wolves")
	_press(game, KEY_1)
	check(game.service.outcome.fight == ["wolf", "wolf", "wolf"] and game.event_buttons()[0][1] == "Fight!", "Helping the raccoon means fighting 3 wolves")
	_press(game, KEY_ENTER)
	check(game.scene == "battle" and game.battle.enemies.size() == 3 and game.battle.pet.is_empty(), "Fight! starts it, without the raccoon on your side yet")
	for enemy: Dictionary in game.battle.enemies:
		enemy.hp = 0
	game.battle.result = "victory"
	game._finish_battle()
	check(route.companion == "raccoon" and game.reward_text.contains("raccoon joins"), "Winning: the raccoon joins the party")
	var old_path := Route.save_path
	Route.save_path = "user://regression-raccoon.save"
	route.store()
	var restored: RefCounted = Route.restore()
	check(restored != null and restored.companion == "raccoon", "The companion survives save and load")
	Route.erase_save()
	Route.save_path = old_path
	var Game = load("res://game.gd")
	var next = Game.new()
	made_games.append(next)
	next.route = route
	next.node = {"kind": "Fight", "region": 0, "pack": ["troll"], "enemy": "troll"}
	next._start_battle("troll")
	check(next.battle.pet == {"id": "raccoon", "hp": Data.COMPANION_HP, "max_hp": Data.COMPANION_HP}, "Later fights bring the raccoon at full 5 HP")
	check(next.run_badges().any(func(badge: Array) -> bool: return badge[0].begins_with("Raccoon companion")), "The map lists the companion")
	# Switching: Wizard -> Warrior -> raccoon -> Wizard.
	var battle := Battle.new(["troll"], [Battle.character(0, 3), Battle.character(1, 3)], 3, 5, 1.0, {"pet": "raccoon"})
	battle.enemies[0].charge = -9999.0
	var order := []
	for i in 4:
		order.append(Battle.PET if battle.pet_out else battle.active)
		battle._switch()
	check(order == [0, 1, Battle.PET, 0], "Hold Q cycles Wizard, Warrior, raccoon: %s" % [order])
	battle._switch()
	check(battle.pet_out and battle.ability(0) == Battle.BITE and battle.ability(1) == "" and battle.ability_count() == 1 and battle.ability_name(Battle.BITE) == "Bite", "On the field the raccoon has one ability: Bite")
	var troll: Dictionary = battle.enemies[0]
	var hp: int = troll.hp
	check(battle.can_cast(0) and battle.cast(0), "Bite is ready at the start")
	check(hp - troll.hp == Data.BITE_DAMAGE and troll.disease == Data.BITE_DISEASE and is_equal_approx(battle.cooldown_left(0), Data.BITE_COOLDOWN) and not battle.can_cast(0), "Bite: 2 damage, 2 Disease on the foe, 120s cooldown")
	check(Game.enemy_badges(troll).has(["moon", "2", "#a8e05a"]), "The diseased foe shows a Disease badge")
	hp = troll.hp
	for i in roundi(10.05 / Battle.STEP):
		battle.advance(false, false)
	check(hp - troll.hp == 2, "Disease eats 1 HP per stack every 10s (%d)" % (hp - troll.hp))
	var warrior: int = battle.party[1].hp
	battle._player_damage(3)
	check(battle.pet.hp == 2 and battle.party[1].hp == warrior, "Hits land on the raccoon while he's out")
	battle._player_damage(4)
	check(battle.pet.hp == 0 and not battle.pet_out and battle.active == 1 and battle.next_fighter() == 0, "When he drops he runs back, and Q skips him")
	var solo := Battle.new(["troll"], [Battle.character(0, 3)], 3, 5, 1.0, {"pet": "raccoon"})
	check(solo.next_fighter() == Battle.PET, "A lone Wizard can still switch to the raccoon")
	solo._switch()
	check(solo.pet_out and solo.next_fighter() == 0, "...and back")
	# Do nothing: Pack Tactics and a Zombie Raccoon in the next fight.
	var left := _event_route(3, 2, [])
	var out := left.resolve_event(Route.event_by_id("raccoon-wolves"), 1)
	check(left.flags.get("pack_tactics", false) and not out.has("fight") and left.companion == "", "Doing nothing gives Pack Tactics, no companion")
	var fight = Game.new()
	made_games.append(fight)
	fight.route = left
	fight.node = {"kind": "Fight", "region": 0, "pack": ["wolf"], "enemy": "wolf"}
	fight._start_battle("wolf")
	check(fight.battle.enemies.map(func(e: Dictionary) -> String: return e.id) == ["wolf", "zombie_raccoon"] and is_equal_approx(fight.battle.board.spawn_marks.get("wolf", 0.0), Data.WOLF_BLOCKS), "The next fight adds a Zombie Raccoon, and wolf blocks can spawn")
	left.finish_fight(["wolf", "zombie_raccoon"])
	fight._start_battle("wolf")
	check(fight.battle.enemies.size() == 1 and fight.battle.board.spawn_marks.has("wolf"), "The zombie comes once; the wolves stay all run")
	# Wolf blocks only match each other, whatever their colour, and give no mana.
	var board := Board.new(RandomNumberGenerator.new())
	for y in Board.ROWS:
		for x in Board.COLS:
			board.grid[y][x] = null
	for x in Board.COLS:
		board.grid[Board.ROWS - 1][x] = board._block(3 + x % 2)
	for x in 3:
		board.grid[Board.PLAYABLE - 1][x] = board._block(x)
		board.grid[Board.PLAYABLE - 1][x].mark = "wolf"
	board.grid[Board.PLAYABLE - 1][3] = board._block(2)
	board.grid[Board.PLAYABLE - 1][4] = board._block(2)
	var waves := []
	board.cleared.connect(func(groups: Array, counts: Array, _d: int) -> void: waves.append([groups.map(func(g: Dictionary) -> int: return g.color), counts.duplicate()]))
	for i in 200:
		board.advance(Battle.STEP, 0.0)
	check(waves.size() == 1 and waves[0][0] == [Board.WOLF_COLOR] and waves[0][1] == [0, 0, 0, 0, 0, 0], "Three wolf blocks of mixed colours clear as one wolf match, no mana: %s" % [waves])
	check(board.grid[Board.PLAYABLE - 1][3] != null and board.grid[Board.PLAYABLE - 1][3].color == 2, "The green next to the wolves stays put (a wolf doesn't count as green)")
	var pack := Battle.new(["troll", "wolf"], [Battle.character(0, 3)], 3, 5)
	var hps: Array = pack.enemies.map(func(e: Dictionary) -> int: return e.hp)
	pack._on_clear([{"cells": {Vector2i(0, 0): true, Vector2i(1, 0): true, Vector2i(2, 0): true}, "color": Board.WOLF_COLOR}], [0, 0, 0, 0, 0, 0], 1)
	check(pack.enemies.map(func(e: Dictionary) -> int: return e.hp) == hps.map(func(h: int) -> int: return h - Data.PACK_DAMAGE), "A wolf match hits every foe for 5")
	# The Zombie Raccoon: Bite gives Disease, and it gets back up after 120s while others stand.
	var zombie_fight := Battle.new(["zombie_raccoon", "troll"], [Battle.character(0, 3)], 3, 5)
	var zombie: Dictionary = zombie_fight.enemies[0]
	check(zombie.max_hp == 5 and Data.ENEMIES.zombie_raccoon[6][0][0] == "Bite", "The Zombie Raccoon has 5 HP and Bite")
	zombie.attack = Data.ENEMIES.zombie_raccoon[6][0]
	zombie_fight._attack(zombie)
	check(zombie_fight.disease == 2 and Battle.intent("zombie_raccoon", zombie.attack).effects.has("Disease"), "Its Bite gives 2 Disease, and the intent says so")
	zombie_fight.disease = 0
	zombie_fight.strike(zombie, 9)
	for enemy: Dictionary in zombie_fight.enemies:
		enemy.charge = -9999.0
	for i in roundi(119.0 / Battle.STEP):
		zombie_fight._enemy_timers(1.0)
	check(zombie.hp == 0, "Still down after 119s")
	for i in roundi(1.5 / Battle.STEP):
		zombie_fight._enemy_timers(1.0)
	check(zombie.hp == 5 and zombie_fight.result.is_empty(), "Back up with full HP at 120s")
	zombie_fight.strike(zombie, 9)
	zombie_fight.strike(zombie_fight.enemies[1], 999)
	zombie_fight.advance(false, false)
	check(zombie_fight.result == "victory", "With everyone else down, a fallen zombie doesn't stop the win")


func _event_witches() -> void:
	var witch := func(id: String) -> Dictionary: return Route.event_by_id(id + "-witch")
	# Stealing: the item either way, and a 50% chance she catches you.
	var caught := 0
	var clean := 0
	for seed_value in range(1, 30):
		var route := _event_route(seed_value, 5, [])
		var out := route.resolve_event(witch.call("koala"), 0)
		check(out.items == ["koala-wand"] and route.witch_state("koala") == "robbed", "Stealing takes Koala's Wand")
		if out.has("fight"):
			caught += 1
			check(out.fight == ["koala_witch"] and out.reward == "witch:koala", "Caught: fight the Koala Witch")
		else:
			clean += 1
	check(caught > 5 and clean > 5, "About half the thefts are caught (%d / %d)" % [caught, clean])
	# Giving: each sister's price and blessing.
	var helper := _event_route(4, 5, [])
	helper.potions = ["health_potion"]
	helper.gold = 80
	var luck := Battle.total_stat(helper.party[0], 5, helper.shrine_bonus())
	var out := helper.resolve_event(witch.call("koala"), 1, 0)
	check(helper.potions.is_empty() and helper.shrine_bonus()[3] == 20 and not out.has("fight"), "The Koala Witch takes a potion: +20 Mana")
	helper.resolve_event(witch.call("raccoon"), 1)
	check(helper.gold == 30 and helper.shrine_bonus() == [5, 5, 5, 25, 5, 5], "The Raccoon Witch takes 50 gold: +5 every stat")
	var hp: int = helper.party[1].hp
	helper.resolve_event(witch.call("rabbit"), 1, 1)
	check(helper.party[1].hp == hp - floori(hp / 2.0) and helper.shrine_bonus()[5] == 25 and Battle.total_stat(helper.party[0], 5, helper.shrine_bonus()) == luck + 25, "The Rabbit Witch takes half a hero's HP: +20 Luck")
	check(helper.witches_helped() and helper.shrines.all(func(entry: Dictionary) -> bool: return entry.fights == 3 and entry.name.contains("Witch")), "All three helped; each blessing lasts 3 fights")
	# Fighting the Koala Witch: she drops the Potion Belt, and her sisters turn hostile.
	var route := _event_route(6, 5, [])
	var game = _event_game(route, "koala-witch")
	_press(game, KEY_3)
	check(game.service.outcome.fight == ["koala_witch"] and game.event_buttons()[0][1] == "Fight!", "Forbidding the ritual starts a fight")
	_press(game, KEY_ENTER)
	check(game.scene == "battle" and game.battle.enemies[0].max_hp == 50, "The Koala Witch has 50 HP")
	for enemy: Dictionary in game.battle.enemies:
		enemy.hp = 0
	game.battle.result = "victory"
	game._finish_battle()
	check(route.witch_state("koala") == "beaten" and route.max_potions() == 6 and game.reward_text.contains("Potion Belt"), "Beating her: the Potion Belt holds 6 potions")
	for i in 6:
		route.potions.clear()
	for i in 7:
		route.add_potion("health_potion")
	check(route.potions.size() == 6, "The belt really holds 6")
	var Game = load("res://game.gd")
	check(Game.potion_button_rect(5, 6).end.x < 1142 and Game.potion_button_rect(0, 6).position.x == 781 and Game.belt_slot_rect(5, 6).end.x < Game.BELT_PANEL.end.x, "Six potion slots fit the battle bar and the shop belt")
	var hostile = _event_game(route, "raccoon-witch")
	check(hostile.event_choice_block(0) != "" and hostile.event_choice_block(1) != "" and hostile.event_choice_block(2) == "" and hostile.event_text().contains("her sister"), "Her sisters won't bargain now: only the fight is open")
	for b: Array in hostile.event_buttons():
		check(hostile.art.width_of(b[5], 13) < hostile.EVENT_PANEL.size.x - 20, "Hostile notes fit the panel: %s" % b[5])
	check(route.resolve_event(witch.call("rabbit"), 0).fight == ["rabbit_witch"], "A hostile sister fights whatever you pick")
	_press(hostile, KEY_3)
	_press(hostile, KEY_ENTER)
	for enemy: Dictionary in hostile.battle.enemies:
		enemy.hp = 0
	hostile.battle.result = "victory"
	hostile._finish_battle()
	check(hostile.steps.any(func(step: Dictionary) -> bool: return step.kind == "loot" and step.items == ["trash-charm"]) and route.witch_state("raccoon") == "beaten", "The Raccoon Witch drops the Trash Charm")
	# The Koala Witch's Hex.
	var battle := _item_battle([], ["koala_witch"])
	var koala: Dictionary = battle.enemies[0]
	koala.attack = Data.ENEMIES.koala_witch[6][0]
	hp = battle.party[0].hp
	battle._attack(koala)
	check(battle.hexed() and hp - battle.party[0].hp == 5 and is_equal_approx(battle.hex_until - battle.time, Data.HEX_SECONDS), "Hex: 5 damage and a hexed colour for 30s")
	hp = battle.party[0].hp
	var counts := [0, 0, 0, 0, 0, 0]
	counts[battle.hex_color] = 4
	battle._on_clear([], counts, 1)
	check(hp - battle.party[0].hp == 4, "Clearing 4 hexed blocks costs 4 HP")
	battle.hex_until = battle.time - 1.0
	hp = battle.party[0].hp
	battle._on_clear([], counts, 1)
	check(hp == battle.party[0].hp, "...until the Hex wears off")
	# The Raccoon Witch eats garbage: 5 per piece, then drops 2.
	battle = _item_battle(["trash-charm"], ["raccoon_witch"])
	var raccoon: Dictionary = battle.enemies[0]
	raccoon.charge = -9999.0
	battle.board.add_garbage(3, 1)
	battle.board.add_garbage(2, 1)
	for i in 300:
		battle.board.advance(Battle.STEP, 0.0)
	var pieces: int = battle.board.garbage.size()
	hp = battle.party[0].hp
	var witch_hp: int = raccoon.hp
	raccoon.attack = Data.ENEMIES.raccoon_witch[6][0]
	battle._attack(raccoon)
	check(pieces == 2 and hp - battle.party[0].hp == 10 and raccoon.hp == witch_hp, "Eat Garbage: 5 per garbage block eaten (%d pieces), and the Trash Charm doesn't fire for her" % pieces)
	check(battle.board.garbage.size() + battle.board.queued.size() == 2, "...then she drops 2 garbage blocks")
	battle._on_garbage_removed("normal")
	check(raccoon.hp == witch_hp - 5, "Trash Charm: each garbage block you clear hits a foe for 5")
	# The Rabbit Witch's dice.
	battle = _item_battle([], ["rabbit_witch"])
	var high := true
	var low := false
	for i in 200:
		high = high and battle.witch_die(100) >= 4
		low = low or battle.witch_die(0) < 4
	check(high and low, "Her Luck pushes the amount die to 4+")
	var rabbit: Dictionary = battle.enemies[0]
	var kinds := {}
	for i in 60:
		rabbit.attack = Data.ENEMIES.rabbit_witch[6][0]
		var before := [battle.party[0].hp, battle.board.queued.size() + battle.board.garbage.size(), rabbit.luck]
		battle._attack(rabbit)
		if battle.party[0].hp < before[0]:
			kinds.attack = true
		if battle.board.queued.size() + battle.board.garbage.size() > before[1]:
			kinds.garbage = true
		if rabbit.luck > before[2]:
			kinds.luck = true
		battle.board.queued.clear()
		battle.party[0].hp = battle.party[0].max_hp
	check(kinds.size() == 3, "The action die picks Attack, Garbage or Luck: %s" % [kinds])
	# The Rabbit Mask and the Witch's Cauldron.
	var masked := Battle.character(1, 3)
	masked.stats[2] = 11
	var strength := Battle.total_stat(masked, 1)
	Battle.equip(masked, "rabbit-mask")
	check(Battle.total_stat(masked, 1) == strength + 5, "Rabbit Mask: +half Dexterity to Strength")
	var brewing := _event_route(2, 5, [])
	var brewed := 0
	for i in 20:
		if brewing.roll_potion(1, true) != "":
			brewed += 1
	check(brewed == 20, "The Cauldron brews a potion after every fight")
	for id: String in ["koala-wand", "witch-cauldron", "rabbit-knife", "trash-charm", "rabbit-mask"]:
		check(Data.EQUIPMENT[id].price == 0 and not route._equipment_pool(Data.EQUIPMENT[id].rarity, []).has(id), "%s only comes from the witches" % id)
	check(Game.stat_detail_lines("trash-charm").size() == 1 and Game.stat_detail_lines("rabbit-mask").size() == 1 and Game.stat_detail_lines("witch-cauldron").size() == 1, "The new trinkets have V stat details")


func _sisters_route(seed_value: int) -> Route:
	var route := _event_route(seed_value, 9, [])
	for witch: String in Data.WITCHES:
		route.flags["witch_" + witch] = "helped"
	return route


func _event_sisters() -> void:
	var sisters := Route.event_by_id("witch-sisters")
	var early := _event_route(3, 9, [])
	early.flags.witch_koala = "helped"
	early.flags.witch_raccoon = "helped"
	check(not early.event_possible(sisters), "The sisters wait until all three witches are helped")
	check(not early.event_possible(Route.event_by_id("koala-witch")) and early.event_possible(Route.event_by_id("rabbit-witch")), "A witch you've met doesn't come back")
	var route := _sisters_route(3)
	check(route.event_for(2).id == "witch-sisters", "With all three helped, the next event is their confrontation")
	# Sacrificing the Warrior: he's gone, and the Wizard's abilities rise a level.
	route.party[0].abilities = ["fireball", "leaf-shield-2"]
	var game = _event_game(route, "witch-sisters")
	check(game.event_choice_block(0) == "", "Sacrifice is open with an ally along")
	_press(game, KEY_1)
	check(route.party.size() == 1 and route.party[0].abilities == ["fireball-2", "leaf-shield-2"] and route.party[0].ritual == ["leaf-shield-2"], "The Warrior dies; Fireball → lv 2 and Leaf Shield lv 2 → lv 3")
	check(not route.event_possible(sisters), "It happens once")
	# With the raccoon too, you choose who; giving the raccoon upgrades both heroes.
	var both := _sisters_route(4)
	both.companion = "raccoon"
	both.party[1].abilities = ["slash-2"]
	var pick = _event_game(both, "witch-sisters")
	_press(pick, KEY_1)
	check(pick.service.has("pick") and pick.event_buttons().size() == 3 and pick.event_buttons()[1][1] == "The raccoon", "Choose the Warrior or the raccoon")
	_press(pick, KEY_2)
	check(both.companion == "" and both.party.size() == 2 and both.party[1].ritual == ["slash-2"], "Giving the raccoon raises both heroes")
	var lonely := _sisters_route(5)
	lonely.party.remove_at(1)
	check(_event_game(lonely, "witch-sisters").event_choice_block(0) != "", "No ally, no sacrifice")
	# Fight all three: every drop.
	var fight := _sisters_route(6)
	var brawl = _event_game(fight, "witch-sisters")
	_press(brawl, KEY_2)
	_press(brawl, KEY_ENTER)
	check(brawl.scene == "battle" and brawl.battle.enemies.map(func(e: Dictionary) -> String: return e.id) == ["koala_witch", "raccoon_witch", "rabbit_witch"], "Fighting means all three at once")
	for enemy: Dictionary in brawl.battle.enemies:
		enemy.hp = 0
	brawl.battle.result = "victory"
	brawl._finish_battle()
	var drops := []
	for step: Dictionary in brawl.steps:
		if step.kind == "loot" and step.items.size() == 1:
			drops.append(step.items[0])
	check(fight.max_potions() == 6 and drops.has("trash-charm") and drops.has("rabbit-mask"), "Winning gives all their rewards: %s" % [drops])
	var leave := _sisters_route(7)
	var hp: int = leave.party[1].hp
	var out := leave.resolve_event(sisters, 2)
	check(not out.has("fight") and leave.party.size() == 2 and leave.party[1].hp == hp and leave.flags.sisters == "leave", "Walking away does nothing")
	# Lv 3 in battle: +50% damage, 25% shorter cooldown.
	var party := [Battle.character(0, 3), Battle.character(1, 3)]
	party[1].abilities = ["slash-2"]
	var plain := Battle.new(["troll"], party.duplicate(true), 3, 9)
	party[1].ritual = ["slash-2"]
	var raised := Battle.new(["troll"], party, 3, 9)
	var hits := []
	var waits := []
	for battle: Battle in [plain, raised]:
		battle.active = 1
		battle.resources[1][2] = 3
		var troll: Dictionary = battle.enemies[0]
		var before: int = troll.hp
		battle.cast(0)
		hits.append(before - troll.hp)
		waits.append(battle.cooldown_left(0))
	check(hits[1] == ceili(hits[0] * 1.5) and is_equal_approx(waits[1], waits[0] * 0.75) and raised.ability_name("slash-2") == "Slash lv 3" and not raised.empowered, "Lv 3 Slash: %s damage, %s cooldown" % [hits, waits])
	var wizard := Battle.character(0, 3)
	wizard.abilities = ["slow-2"]
	wizard.ritual = ["slow-2"]
	var slow := Battle.new(["troll"], [wizard], 3, 9)
	slow.resources[0][5] = 10
	slow.cast(0)
	check(is_equal_approx(slow.effects.Slow - slow.time, 45.0), "Lv 3 Slow lasts 45s instead of 30s")


func _esc_pause() -> void:
	Route.save_path = "user://regression-esc.save"
	var game = load("res://game.gd").new()
	made_games.append(game)
	game.route = Route.new(7, 3)
	game.difficulty = 3
	game.lane = 0
	game.node = game.route.columns[0][0]
	game.battle = Battle.new(["golem"], game.route.party, 3, 4)
	game.battle.result = "victory"
	game.battle.xp = 400
	game.battle.gold = 13
	game.battle.chests = 1
	game.scene = "battle"
	game._finish_battle()
	var pending: int = game.steps.size()
	check(game.scene == "victory" and pending > 0, "Victory has reward steps to resolve: %d" % pending)
	check(game.route.column == 1, "Winning advances the route at once: column %d" % game.route.column)
	var saved: Route = Route.restore()
	check(saved != null and saved.pending.get("steps", []).size() == pending, "The victory screen is saved as soon as the fight is won")
	_press(game, KEY_ESCAPE)
	check(game.paused and game.scene == "victory", "Esc on the victory screen opens the pause menu")
	check("inventory" in game._pause_tabs() and "stats" in game._pause_tabs(), "Pause on the victory screen shows gear and stats")
	_press(game, KEY_ENTER)
	check(game.steps.size() == pending, "Keys while paused don't resolve rewards")
	_press(game, KEY_ESCAPE)
	check(not game.paused and game.scene == "victory" and game.steps.size() == pending, "Resume returns to the untouched victory screen")
	_press(game, KEY_ESCAPE)
	game._save_and_quit()
	check(game.scene == "title", "Save & Quit leaves to the title")
	var resumed = load("res://game.gd").new()
	made_games.append(resumed)
	resumed._continue_run()
	check(resumed.scene == "victory" and resumed.steps.size() == pending and resumed.result_info.get("enemy") == "golem" and resumed.result_info.get("gold") == 13,
		"Continue reopens the saved victory screen with its rewards pending")
	check(resumed.route.column == 1 and resumed.xp_done(), "The resumed victory keeps the advanced route and finished XP bars")
	while not resumed.steps.is_empty():
		resumed._step_done()
	resumed._advance_route()
	check(resumed.scene == "map" and resumed.route.column == 1, "Continue after a resumed victory doesn't skip a column: %d" % resumed.route.column)
	saved = Route.restore()
	check(saved != null and saved.pending.is_empty(), "The pending victory is cleared once resolved")
	_press(resumed, KEY_ESCAPE)
	check(resumed.paused and resumed.scene == "map", "Esc on the map opens the pause menu")
	_press(resumed, KEY_ESCAPE)
	resumed.node = {"kind": "Event", "region": 0}
	resumed.scene = "service"
	resumed.service = {"done": false, "text": ""}
	_press(resumed, KEY_ESCAPE)
	check(resumed.paused and resumed.scene == "service", "Esc on a service screen opens the pause menu, not the map")
	_press(resumed, KEY_ESCAPE)
	check(not resumed.paused and resumed.scene == "service", "Resume returns to the service screen")
	resumed.service.done = true
	resumed.route.gold = 77
	resumed._save_and_quit()
	saved = Route.restore()
	check(saved != null and saved.column == 2 and saved.gold == 77, "Save & Quit after a resolved event saves it as visited")
	game.practice = true
	game.scene = "victory"
	_press(game, KEY_ESCAPE)
	check(game.scene == "title" and not game.paused, "Practice results still leave with Esc")
	Route.erase_save()
	made_games.erase(game)
	made_games.erase(resumed)
	game.free()
	resumed.free()
	Route.save_path = Route.SAVE


# Items already offered as rewards come back at a tenth of the weight, never twice in one set,
# and the memory survives a save.
func _reward_repeats() -> void:
	var route := Route.new(21, 3)
	var commons := route._equipment_pool("common", [])
	var half := commons.slice(0, commons.size() / 2)
	route.offered = half.duplicate()
	var hits := 0
	var trials := 4000
	for i in trials:
		if half.has(route._pick_equipment("common", [])):
			hits += 1
	var n := float(half.size())
	var expected := Route.REPEAT_WEIGHT * n / (Route.REPEAT_WEIGHT * n + commons.size() - n)
	var rate := float(hits) / trials
	check(absf(rate - expected) < 0.03, "Offered items roll at ~10%% weight: %.3f vs %.3f" % [rate, expected])
	route.offered = commons.duplicate()
	check(commons.has(route._pick_equipment("common", [])), "A fully offered pool can still repeat")
	var shop_hits := 0
	route.offered = half.duplicate()
	for i in 500:
		for id: String in route.shop_stock():
			if half.has(id):
				shop_hits += 1
	check(route.offered.size() == half.size(), "Shop stock doesn't mark items as offered")
	check(shop_hits < 500 * 3 * 0.5 * 0.4, "Shops also down-weight offered items: %d" % shop_hits)
	route.offered = []
	var duplicates := 0
	var unmarked := 0
	for i in 300:
		var picks := route.roll_equipment(10)
		var unique := {}
		for id: String in picks:
			unique[id] = true
			if not route.offered.has(id):
				unmarked += 1
		if unique.size() != picks.size():
			duplicates += 1
	check(duplicates == 0 and unmarked == 0, "Reward sets never repeat an item and every pick is remembered (%d, %d)" % [duplicates, unmarked])
	var first := Route.new(22, 3).roll_equipment(0)
	var weighted := Route.new(23, 3)
	var plain := Route.new(24, 3)
	var again := [0, 0]
	for i in 400:
		weighted.offered = first.duplicate()
		plain.offered = []
		for id: String in weighted.roll_equipment(0):
			again[0] += 1 if first.has(id) else 0
		for id: String in plain.roll_equipment(0):
			again[1] += 1 if first.has(id) else 0
	check(again[0] * 3 < again[1], "A just-offered set rarely shows up again: %d vs %d repeats unweighted" % again)
	Route.save_path = "user://regression-offered.save"
	route.offered = [commons[0], "nope"]
	check(route.store() == OK, "Store a route with offered items")
	var loaded: Route = Route.restore()
	check(loaded != null and loaded.offered == [commons[0]], "Offered items persist and unknown ids are dropped: %s" % [loaded.offered if loaded else null])
	Route.erase_save()
	Route.save_path = Route.SAVE


# Level-up choices show each ability's animated ready icon, so every learnable ability needs one,
# and the cards must fit the screen without overlapping.
func _learn_icons() -> void:
	var Game = load("res://game.gd")
	var AbilityFx = load("res://ability_fx.gd")
	var source := FileAccess.get_file_as_string("res://ability_fx.gd")
	for id: String in Data.LEARNABLE_SPELLS + Data.LEARNABLE_SKILLS:
		check(AbilityFx.has_icon(id) and source.contains('\t\t"%s":' % id), "%s has its own ready icon" % id)
	for count in [1, 2, 3]:
		for i in count:
			var rect: Rect2 = Game.learn_card_rect(i, count)
			check(Rect2(Vector2.ZERO, Game.VIEW).encloses(rect), "Learn card %d/%d fits the screen" % [i + 1, count])
			if i > 0:
				check(not rect.intersects(Game.learn_card_rect(i - 1, count)), "Learn cards %d/%d don't overlap" % [i + 1, count])
	var game = Game.new()
	game.route = Route.new(3, 3)
	game.route.party.append(Battle.character(1, 3))
	var measure = load("res://art.gd").new(null)
	for hero in 2:
		for id: String in Data.LEARNABLE_SPELLS if hero == 0 else Data.LEARNABLE_SKILLS:
			var lines: PackedStringArray = measure.wrap(game._ability_text(hero, id), Game.learn_card_rect(0, 3).size.x - 28, 12)
			check(114 + lines.size() * 18 - 6 <= Game.learn_card_rect(0, 3).size.y, "%s's text fits its learn card (%d lines)" % [id, lines.size()])
			if hero == 0:
				var chips := 92.0 + 14.0
				for color: int in Data.SPELLS[id][1]:
					chips += 32.0 + measure.width_of(str(Data.SPELLS[id][1][color]), 12, true)
				check(chips <= Game.learn_card_rect(0, 3).size.x, "%s's cost chips fit its learn card (%d px)" % [id, chips])
	game.free()


# A battle against one enemy with a hero who never dodges, so every hit lands.
func _sure_battle(id: String, seed_value := 5) -> RefCounted:
	var hero := Battle.character(0, 3)
	hero.stats[2] = 0
	hero.max_hp = 400
	hero.hp = 400
	var battle := Battle.new([id], [hero], 3, seed_value)
	battle.party[0].max_hp = 400
	battle.party[0].hp = 400
	return battle


func _move(id: String, behavior: String) -> Array:
	for attack: Array in Data.ENEMIES[id][6]:
		if attack[2] == behavior:
			return attack
	return []


func _item_battle(items: Array, pack := ["golem"], heroes := 1) -> RefCounted:
	var party := []
	for i in heroes:
		party.append(Battle.character(i, 3))
	for id: String in items:
		Battle.equip(party[1 if Data.EQUIPMENT[id].only == "warrior" else 0], id)
	var battle := Battle.new(pack, party, 3, 7)
	for hero: Dictionary in battle.party:
		hero.stats[2] = 0
		hero.max_hp = 400
		hero.hp = 400
	return battle


func _chart_items() -> void:
	# Prices sit inside each rarity's band.
	var bands := {"common": Vector2i(40, 55), "uncommon": Vector2i(50, 85), "rare": Vector2i(90, 200), "heroic": Vector2i(250, 350)}
	var new_items := ["ring-of-repeat", "ring-of-enhancement", "pin-of-succession", "wings-of-righteousness", "sawtooth-helm", "lucky-7-necklace",
		"sacrificial-robes", "sacrificial-breastplate", "boots-of-endless-growth", "slippers-of-growth", "ring-of-wealth", "shrunken-head",
		"battered-shield", "makeshift-shield", "ornate-buckler", "tower-shield", "power-suit", "staff-of-the-moon"]
	var priced := new_items.all(func(id: String) -> bool:
		var band: Vector2i = bands[Data.EQUIPMENT[id].rarity]
		return Data.EQUIPMENT[id].price >= band.x and Data.EQUIPMENT[id].price <= band.y)
	check(priced and Data.EQUIPMENT["boots-of-growth"].name != Data.EQUIPMENT["boots-of-endless-growth"].name, "All 18 chart items are priced within their rarity band, with distinct names")
	var route := Route.new(3, 3)
	route.recruit()
	var offered := {}
	for i in 400:
		for rarity: String in Data.RARITIES:
			for id: String in route._equipment_pool(rarity, []):
				offered[id] = true
	check(new_items.all(func(id: String) -> bool: return offered.has(id)), "Every new item is in the reward and shop pools")

	# Ring of Repeat: the next spell happens twice, once per fight; mana is spent once.
	var battle := _item_battle(["ring-of-repeat"])
	battle.resources[0] = [20, 20, 20, 20, 20, 20]
	check(battle.gear_actives().size() == 1 and battle.use_gear(0) and battle.has_effect("Repeat"), "Ring of Repeat arms a repeat")
	var hp: int = battle.enemies[0].hp
	check(battle.cast(0) and battle.enemies[0].hp == hp - 2 * battle.level(0) and battle.resources[0][0] == 17, "The next Fireball hits twice for the cost of one")
	check(not battle.has_effect("Repeat") and battle.gear_wait(0) < 0.0 and not battle.use_gear(0), "Repeat is spent and works once per fight")
	battle = _item_battle([], ["golem"], 2)
	Battle.equip(battle.party[1], "ring-of-repeat")
	battle.active = 1
	battle.resources[1] = [0, 0, 3, 0, 0, 0]
	battle.use_gear(0)
	hp = battle.enemies[0].hp
	battle.cast(0)
	check(battle.enemies[0].hp == hp - 2 * (2 + 3 * 2) and battle.resources[1][2] == 0, "A repeated Slash uses the same Power twice, then spends it once")

	# Ring of Enhancement copies the other ring; alone it does nothing.
	battle = _item_battle(["ring-of-enhancement"])
	check(battle.gold == Data.ENEMIES["golem"][4] and Battle.equipped(battle.party[0]).size() == 2, "Ring of Enhancement does nothing without another ring")
	battle = _item_battle(["ring-of-wealth", "ring-of-enhancement"])
	check(battle.gold == Data.ENEMIES["golem"][4] + 40, "Ring of Enhancement doubles Ring of Wealth: +40 gold")
	battle = _item_battle(["ring-of-repeat", "ring-of-enhancement"])
	battle.resources[0] = [20, 20, 20, 20, 20, 20]
	check(battle.use_gear(0) and battle.cast(0) and battle.use_gear(0) and not battle.use_gear(0), "Copying Ring of Repeat gives a second repeat per fight")
	battle = _item_battle(["mana-ring-of-3s", "ring-of-enhancement"])
	_wave(battle, [3, 0, 0, 0, 0, 0])
	battle._on_chain_end(1)
	check(battle.resources[0][0] == 1 + 2, "Copying the Mana Ring of 3s adds its bonus twice")

	# Ring of Wealth.
	battle = _item_battle(["ring-of-wealth"])
	check(battle.gold == Data.ENEMIES["golem"][4] + 20, "Ring of Wealth: +20 gold from the fight")

	# Pin of Succession: a chain or a 4+ match makes you invincible for 3 seconds.
	battle = _item_battle(["pin-of-succession"])
	_wave(battle, [3, 0, 0, 0, 0, 0])
	check(not battle.has_effect("Invincible"), "A plain 3-match isn't a combo")
	_wave(battle, [4, 0, 0, 0, 0, 0])
	hp = battle.party[0].hp
	battle._player_damage(10, false, battle.enemies[0])
	battle._player_damage(10, true)
	check(battle.has_effect("Invincible") and battle.party[0].hp == hp, "A 4-match makes you invincible to attacks and magic")
	for i in roundi(3.1 / Battle.STEP):
		battle.time += Battle.STEP
	battle._player_damage(10, false, battle.enemies[0])
	check(battle.party[0].hp < hp, "Invincibility ends after 3 seconds")
	battle = _item_battle(["pin-of-succession"])
	_wave(battle, [3, 0, 0, 0, 0, 0], 2)
	check(battle.has_effect("Invincible"), "A chain is a combo too")

	# Wings of Righteousness: revealed garbage hangs a second longer.
	battle = _item_battle(["wings-of-righteousness"])
	battle.advance(false, false)
	check(is_equal_approx(battle.board.reveal_hang, Board.GARBAGE_HANG + 1.0), "Wings of Righteousness: revealed garbage hangs an extra second")
	var board := empty_board()
	_floor(board)
	board.reveal_hang = Board.GARBAGE_HANG + 1.0
	board.garbage[50] = {"kind": "normal", "cells": [Vector2i(0, 5)], "x": 0, "width": 1, "overflow": 0, "hits": 1}
	board.grid[5][0] = {"id": 50, "piece": 50}
	board._convert(50, true)
	var reveal_steps := roundi((Board.GARBAGE_FLASH + Board.GARBAGE_REVEAL) / Battle.STEP) + 2
	_steps(board, reveal_steps)
	var block: Variant = board.grid[5][0]
	check(block != null and block.has("hang") and block.hang > Board.GARBAGE_HANG, "The revealed block is still hanging past the usual hang time")
	_steps(board, roundi((Board.GARBAGE_HANG + 1.0) / Battle.STEP) + 40)
	check(board.grid[5][0] == null and board.grid[Board.PLAYABLE - 1][0] != null, "Then it falls")

	# Sawtooth Helm: clears the lowest garbage piece, once per fight, and isn't spent with no garbage.
	battle = _item_battle(["sawtooth-helm"])
	for row: Array in battle.board.grid:
		row.fill(null)
	check(not battle.use_gear(0) and battle.gear_wait(0) == 0.0, "No garbage: the saw isn't spent")
	for k in 2:
		var y := 4 + k * 5
		battle.board.garbage[60 + k] = {"kind": "normal", "cells": [Vector2i(0, y), Vector2i(1, y)], "x": 0, "width": 2, "overflow": 0, "hits": 1}
		battle.board.grid[y][0] = {"id": 60 + k, "piece": 60 + k}
		battle.board.grid[y][1] = {"id": 60 + k, "piece": 60 + k}
	check(battle.use_gear(0) and battle.board.garbage[61].has("converting") and not battle.board.garbage[60].has("converting"), "The Sawtooth Helm clears the lowest garbage")
	check(battle.gear_wait(0) < 0.0, "Once per fight")

	# Lucky 7 Necklace: every 7th match is +1 Luck for the fight.
	battle = _item_battle(["lucky-7-necklace"])
	var luck: int = battle.stat(5)
	for i in 6:
		_wave(battle, [3, 0, 0, 0, 0, 0])
	check(battle.stat(5) == luck, "Six matches: no luck yet")
	_wave(battle, [3, 0, 0, 0, 0, 0])
	check(battle.stat(5) == luck + 1, "The 7th match raises Luck by 1")
	for i in 7:
		_wave(battle, [3, 0, 0, 0, 0, 0])
	check(battle.stat(5) == luck + 2 and Battle.total_stat(battle.party[0], 5) == luck - 0, "The 14th raises it again, only for this fight")

	# Sacrificial gear.
	battle = _item_battle(["sacrificial-robes"])
	var fire: int = battle.level(0)
	battle._player_damage(9, true)
	check(battle.level(0) == fire + 1 and battle.level(5) == Battle.element_level(battle.party[0], 5) + 1, "Sacrificial Robes: 9 damage taken is +1 to every element")
	battle._player_damage(1, true)
	check(battle.level(0) == fire + 2 and Battle.element_level(battle.party[0], 0) == fire, "10 damage is +2, for this fight only")
	battle = _item_battle(["sacrificial-breastplate"])
	var strength: int = battle.stat(1)
	battle._player_damage(15, true)
	check(battle.stat(1) == strength + 3, "Sacrificial Breastplate: 15 damage taken is +3 Strength")

	# Growth boots.
	route = Route.new(4, 3)
	Battle.equip(route.party[0], "boots-of-endless-growth")
	var before: Array = route.party[0].stats.duplicate()
	var notes: Array = route.finish_fight(["golem"])
	var gained := 0
	for i in 6:
		gained += route.party[0].stats[i] - before[i]
	check(gained == 1 and notes.size() == 1, "Boots of Endless Growth: +1 to a random stat after a fight (%s)" % [notes])
	Battle.equip(route.party[0], "slippers-of-growth")
	var elements: Array = route.party[0].elements.duplicate()
	notes = route.finish_fight(["golem"])
	gained = 0
	for i in 6:
		gained += route.party[0].elements[i] - elements[i]
	check(gained == 1 and notes.size() == 1, "Slippers of Growth: +1 to a random element after a fight")
	check(Battle.can_equip(0, "slippers-of-growth") and not Battle.can_equip(1, "slippers-of-growth") and not Battle.can_equip(1, "sacrificial-robes"), "Slippers and Robes are Wizard-only")

	# Shrunken Head: enemy attacks charge 20% slower for the first minute.
	battle = _item_battle(["shrunken-head"])
	var plain := _item_battle([])
	for i in 60:
		battle.advance(false, false)
		plain.advance(false, false)
	check(is_equal_approx(battle.enemies[0].charge, plain.enemies[0].charge * 0.8), "Shrunken Head: 20% slower charge early on")
	battle.time = Battle.EARLY_SLOW_TIME
	plain.time = Battle.EARLY_SLOW_TIME
	var a: float = battle.enemies[0].charge
	var b: float = plain.enemies[0].charge
	battle.advance(false, false)
	plain.advance(false, false)
	check(is_equal_approx(battle.enemies[0].charge - a, plain.enemies[0].charge - b), "After a minute the charge is normal")

	# Shields.
	for pair: Array in [["battered-shield", 1], ["ornate-buckler", 2], ["tower-shield", 3]]:
		battle = _item_battle([pair[0]])
		hp = battle.party[0].hp
		battle._player_damage(10, false, battle.enemies[0])
		check(battle.party[0].hp == hp - (10 - pair[1]) and not Data.EQUIPMENT[pair[0]].has("strike") and Data.EQUIPMENT[pair[0]].slot == "1h_weapon", "%s gives %d defense, no weapon meter" % [Data.EQUIPMENT[pair[0]].name, pair[1]])
	battle = _item_battle(["makeshift-shield"], ["fishcrow"])
	battle.enemies[0].attack = _move("fishcrow", "flurry")
	hp = battle.party[0].hp
	battle._attack(battle.enemies[0])
	check(battle.party[0].hp == hp, "Makeshift Shield blocks a whole attack, all 5 pecks")
	battle.enemies[0].attack = _move("fishcrow", "flurry")
	battle._attack(battle.enemies[0])
	check(battle.party[0].hp == hp - 5, "Only once per fight")

	# Power Suit: one known ability is its level 2 version for the fight.
	battle = _item_battle(["power-suit"])
	var upgraded := []
	for slot in battle.party[0].abilities.size():
		if battle.ability(slot) != battle.party[0].abilities[slot]:
			upgraded.append(battle.ability(slot))
	check(upgraded.size() == 1 and upgraded[0].ends_with("-2") and not battle.party[0].abilities.has(upgraded[0]), "Power Suit upgrades one known ability for the fight only")
	var seen := {}
	for seed_value in 30:
		var party := [Battle.character(0, 3)]
		Battle.equip(party[0], "power-suit")
		var suited := Battle.new(["golem"], party, 3, seed_value)
		for slot in 2:
			if suited.ability(slot).ends_with("-2"):
				seen[slot] = true
	check(seen.size() == 2, "The upgraded ability is picked at random")

	# Staff of the Moon.
	battle = _item_battle(["staff-of-the-moon"])
	check(Battle.weapons(battle.party[0]).size() == 1 and Data.EQUIPMENT["staff-of-the-moon"].strike == [10, 2], "Staff of the Moon has a heroic weapon meter: 2 damage every 10 blocks")
	battle.party[0].stats[1] = 0
	hp = battle.enemies[0].hp
	_wave(battle, [0, 0, 0, 0, 0, 5])
	check(battle.enemies[0].hp == hp - 2 - 10, "A 5-block Moon match: 2 combo damage + 10 Moon damage")
	hp = battle.enemies[0].hp
	_wave(battle, [5, 0, 0, 0, 0, 0])
	check(battle.enemies[0].hp == hp - 2 - 2, "A 5-block Fire match: 2 combo damage (and the 10-block meter fills for 2)")


func _crystal_bats() -> void:
	var battle := Battle.new(Data.encounter("crystal_bat"), [Battle.character(0, 3)], 3, 4)
	battle.party[0].stats[2] = 0
	check(battle.enemies.size() == 3 and battle.enemies.all(func(e: Dictionary) -> bool: return e.max_hp == 9) and is_equal_approx(battle.difficulty_total, 11.0), "Crystal Bats come as three 9-HP bats, a difficulty-11 group")
	var board: RefCounted = battle.board
	var bat: Dictionary = battle.enemies[0]
	battle.strike(bat, 2)
	check(board.queued.size() == 1 and board.queued[0].width == 1 and board.queued[0].height == 1 and board.queued[0].source == "crystal_bat", "Hitting a Crystal Bat drops a 1x1 crystal garbage block")
	for enemy: Dictionary in battle.enemies:
		battle.strike(enemy, 1)
	check(board.queued.size() == 4, "One block per hit: hitting all three drops three more")
	bat.burn = battle.time + 10.0
	battle.strike(bat, 1, -1, false)
	check(board.queued.size() == 4, "Burn damage isn't a hit and drops nothing")
	board.queued.clear()
	bat.attack = _move("crystal_bat", "crystal_cave")
	battle._attack(bat)
	check(board.queued.size() == 3 and board.queued.all(func(e: Dictionary) -> bool: return e.width == 1 and e.height == 1), "Cave In drops three 1x1 garbage blocks")
	var info := Battle.intent("crystal_bat", _move("crystal_bat", "crystal_cave"))
	check(info.garbage.size() == 1 and info.garbage[0].count == 3 and info.garbage[0].width == 1, "Cave In's preview shows three 1x1 blocks")
	bat.hp = 4
	var hp: int = battle.party[0].hp
	bat.attack = _move("crystal_bat", "leech")
	battle._attack(bat)
	check(battle.party[0].hp == hp - 2 and bat.hp == 6 and Battle.intent("crystal_bat", bat.attack).effects == ["Heal"], "Crystal Leech deals 2 and heals the bat 2 HP")
	check(Data.POOLS[2].has("crystal_bat") and Data.PACKS.crystal_bat == 3, "Crystal Bats are a Cave group of three")
	var cave_trios := 0
	var outside := 0
	for seed in 400:
		var route := Route.new(seed, 3)
		for c in route.columns.size():
			for node: Dictionary in route.columns[c]:
				if node.kind == "Fight" and node.pack == Data.encounter("crystal_bat"):
					cave_trios += 1
					if floori(c / float(Route.WIDTH)) != 2 or node.region != 2:
						outside += 1
	check(cave_trios > 0 and outside == 0, "The trio shows up in Cave fights in the third stage (difficulty 11-15) only: %d fights" % cave_trios)


func _chart_groups() -> void:
	# A chart "×N" number is the whole group's difficulty: Fishcrow ×3 = 9, so each Fishcrow is 3.
	var expected := {"bat": 2.5, "sprite": 1.0, "vulture": 5.0 / 3.0, "velociraptor": 3.0, "fire_ant": 5.0 / 3.0, "cactadillo": 3.5, "sun_sprite": 1.0, "fishcrow": 3.0, "crystal_bat": 11.0 / 3.0}
	var per_enemy := true
	for id: String in expected:
		per_enemy = per_enemy and is_equal_approx(Data.difficulty(id), expected[id]) and is_equal_approx(Data.difficulty(id) * Data.encounter(id).size(), Data.ENEMIES[id][2])
	check(per_enemy and Data.PACKS.size() == expected.size(), "Each group enemy's difficulty is its chart group's total split between its members")
	var trio := Battle.new(Data.encounter("fishcrow"), [Battle.character(0, 3)], 3, 1)
	check(is_equal_approx(trio.difficulty_total, 9.0), "A Fishcrow trio is a difficulty-9 fight: %.2f" % trio.difficulty_total)
	# On the map the groups are ordinary fights in their own region's band, most often in their listed size.
	var listed := {}
	var with := {}
	var misplaced := 0
	for seed in 400:
		var route := Route.new(seed, 3)
		for c in route.columns.size():
			for node: Dictionary in route.columns[c]:
				if node.kind != "Fight":
					continue
				var band: Vector2i = Route.BANDS[floori(c / float(Route.WIDTH))]
				var threat := 0.0
				for id: String in node.pack:
					threat += Data.difficulty(id)
				for id: String in Data.PACKS:
					if not id in node.pack:
						continue
					with[id] = with.get(id, 0) + 1
					if node.pack == Data.encounter(id):
						listed[id] = listed.get(id, 0) + 1
					if not id in Data.POOLS[node.region] or threat < band.x - 0.01 or threat > band.y + 0.01:
						misplaced += 1
	var mostly := true
	for id: String in Data.PACKS:
		mostly = mostly and listed.get(id, 0) > 0 and listed.get(id, 0) * 2 > with.get(id, 0)
	check(mostly, "Every chart group shows up in normal map fights, mostly in its listed size: %s of %s" % [listed, with])
	check(misplaced == 0, "Group enemies only fight in their own region, within the column's difficulty band")
	var forest := Route.new(1, 3)
	var packs := {}
	for i in 400:
		forest.encounters_used.clear()
		var pack: Array = forest._encounter(7, 0, "Fight")
		packs[pack] = packs.get(pack, 0) + 1
	check(packs.get(Data.encounter("fishcrow"), 0) > 0 and packs.has(Data.encounter("velociraptor")), "Forest fights at columns 6-11 roll the Fishcrow and Velociraptor trios")
	var strays := 0
	for pack: Array in packs:
		if "fishcrow" in pack and pack != Data.encounter("fishcrow"):
			strays += packs[pack]
	check(strays > 0 and strays < packs[Data.encounter("fishcrow")], "Other Fishcrow counts occasionally show up, far less often than the trio: %d vs %d" % [strays, packs[Data.encounter("fishcrow")]])


# A 3x2 garbage piece resting on the floor: a stomp sinks its top row into the incoming row and its
# bottom row below the board; it stays garbage and rises back as garbage (or clears into plain blocks).
func _stomp_garbage(reveal: bool) -> void:
	var board := empty_board()
	_floor(board)
	var bottom := Board.PLAYABLE - 1
	for y in [bottom - 2, bottom - 1, bottom]:
		for x in range(3, Board.COLS):
			board.grid[y][x] = board._block((x + y) % 6)
	board.garbage[901] = {"kind": "normal", "cells": [], "x": 0, "width": 3, "overflow": 0, "hits": 1}
	for y in [bottom - 1, bottom]:
		for x in 3:
			board.grid[y][x] = {"id": 901, "piece": 901}
			board.garbage[901].cells.append(Vector2i(x, y))
	for x in 3:
		board.grid[bottom - 2][x] = board._block((x + 1) % 6)
	var floor_row: Array = board.grid[Board.PLAYABLE]
	var pushed: int = board.push_down()
	var piece: Dictionary = board.garbage[901]
	if not reveal:
		check(pushed == 2, "Garbage on the floor doesn't stop the push: the whole stack drops 2 rows")
		check(piece.cells == [Vector2i(0, Board.PLAYABLE), Vector2i(1, Board.PLAYABLE), Vector2i(2, Board.PLAYABLE)] and piece.get("sunk", 0) == 1, "The piece's top row sinks into the incoming row and its bottom row below the board")
		check(board.buried.size() == 2 and board.buried[0].slice(0, 3).all(func(e: Variant) -> bool: return e != null and e.get("piece", -1) == 901) and board.buried[1] == floor_row, "The buried row keeps its garbage cells, above the old incoming row")
		check(board.piece_span(901) == Rect2i(0, Board.PLAYABLE, 3, 2), "The piece still spans both rows for drawing")
		for i in 20:
			board.advance(Battle.STEP, 0.0)
		check(board.garbage.has(901) and board.garbage[901].cells.size() == 3 and not board.busy() and board.grid[bottom][0] != null and board.grid[bottom][0].has("color"), "Sunk garbage stays put and the blocks above it rest on it")
		board.rise = 0.9999
		board.advance(Battle.STEP, 1.0)
		check(piece.cells == [Vector2i(0, bottom), Vector2i(1, bottom), Vector2i(2, bottom), Vector2i(0, Board.PLAYABLE), Vector2i(1, Board.PLAYABLE), Vector2i(2, Board.PLAYABLE)] and not piece.has("sunk"), "Rising brings the buried garbage row back as part of the piece")
		check(board.grid[Board.PLAYABLE].slice(0, 3).all(func(e: Variant) -> bool: return e != null and e.get("piece", -1) == 901) and board.buried == [floor_row], "The returned garbage row is back on the board")
		return
	board._convert(901, true)
	for i in 200:
		board.advance(Battle.STEP, 0.0)
	var leftovers := false
	for row: Array in board.grid + board.buried:
		leftovers = leftovers or row.any(func(e: Variant) -> bool: return e != null and e.has("piece"))
	check(not board.garbage.has(901) and not leftovers, "Clearing a sunk piece leaves no garbage behind, even below the board")
	var plain := true
	for x in 3:
		var hidden: Variant = board.grid[Board.PLAYABLE][x]
		var deep: Variant = board.buried[0][x]
		plain = plain and hidden != null and hidden.has("color") and not hidden.has("chain") and not hidden.has("hang") and not hidden.has("pending")
		plain = plain and deep != null and deep.has("color")
	check(plain, "Its incoming-row and buried cells become ordinary blocks")


func _chart_enemies() -> void:
	# Giant: with an empty top row the stomp deals 10 and pushes the whole stack, garbage included, down 2 rows.
	var battle := _sure_battle("giant")
	var giant: Dictionary = battle.enemies[0]
	var board: RefCounted = battle.board
	for row: Array in board.grid:
		row.fill(null)
	for y in range(5, Board.ROWS):
		for x in Board.COLS:
			if not (y <= 9 and x == 6):
				board.grid[y][x] = board._block((x + y) % 6)
	board.grid[4][0] = {"id": 900, "piece": 900}
	board.grid[4][1] = {"id": 900, "piece": 900}
	board.garbage[900] = {"kind": "normal", "source": "giant", "cells": [Vector2i(0, 4), Vector2i(1, 4)], "x": 0, "width": 2, "overflow": 0, "hits": 1}
	board.cursor = Vector2i(3, 8)
	var before: Array = []
	for row: Array in board.grid:
		before.append(row.duplicate())
	giant.attack = _move("giant", "giant_stomp")
	var hp: int = battle.party[0].hp
	battle._attack(giant)
	check(battle.party[0].hp == hp - 10 and giant.hp == giant.max_hp and board.pending_hazards.size() == 1, "With the top row empty the stomp deals 10 and queues the push")
	board.advance(Battle.STEP, 0.0)
	var shifted := true
	for y in range(0, Board.ROWS - 1):
		for x in Board.COLS:
			var expect: Variant = before[y - 2][x] if y >= 2 else null
			shifted = shifted and board.grid[y][x] == expect
	check(shifted, "Every block moves down exactly 2 rows")
	check(board.garbage[900].cells == [Vector2i(0, 6), Vector2i(1, 6)] and board.grid[6][0].get("piece") == 900 and board.grid[4][0] == null, "Garbage sinks with the stack")
	check(board.buried.size() == 2 and board.buried[0] == before[Board.PLAYABLE - 1] and board.buried[1] == before[Board.ROWS - 1], "The two bottom rows sink below the board, nearest first")
	var incoming: Array = board.grid[Board.ROWS - 1]
	check(incoming[6] != null and incoming[6].has("color") and incoming.slice(0, 6) == before[9].slice(0, 6), "The row sinking into the incoming slot keeps its blocks and has its gap filled")
	check(board.cursor == Vector2i(3, 10) and is_equal_approx(board.sink, 2.0), "The cursor follows the stack and the slide-down starts 2 rows up")
	board.rise = 0.9999
	board.advance(Battle.STEP, 1.0)
	check(board.grid[Board.ROWS - 1] == before[Board.PLAYABLE - 1] and board.buried.size() == 1, "The next row to rise is the nearest buried row, not a fresh one")
	board.grid[0][5] = board._block(1)
	hp = battle.party[0].hp
	giant.attack = _move("giant", "giant_stomp")
	battle._attack(giant)
	check(battle.party[0].hp == hp and giant.hp == giant.max_hp - 5 and board.pending_hazards.is_empty(), "A block in the top row braces the stack: the Giant takes 5 instead and nothing moves")
	_stomp_garbage(false)
	_stomp_garbage(true)
	check(Data.ELITES[2].has("giant"), "The Giant is in the Cave elite pool")
	var giant_seen := false
	for seed_value in 60:
		var route := Route.new(seed_value, 3)
		for column: Array in route.columns:
			for node: Dictionary in column:
				giant_seen = giant_seen or (node.kind == "Elite" and node.enemy == "giant")
	check(giant_seen, "Giant elites actually spawn on generated maps")

	# Cactadillo: 1 thorn to start; hits prick you per thorn; Thorn Volley needs 2+ thorns.
	battle = _sure_battle("cactadillo")
	var cacti: Dictionary = battle.enemies[0]
	check(cacti.thorns == 1 and cacti.attack[2] == "thorn_up", "The Cactadillo starts with 1 thorn and can't volley yet")
	hp = battle.party[0].hp
	battle.strike(cacti, 2)
	check(battle.party[0].hp == hp - 1 and cacti.hp == cacti.max_hp - 2, "Hitting it pricks you for 1 per thorn")
	hp = battle.party[0].hp
	cacti.burn = battle.time + 10.0
	battle.strike(cacti, 1, -1, false)
	check(battle.party[0].hp == hp, "Burn ticks don't trigger thorns")
	battle.board.queued.clear()
	cacti.attack = _move("cactadillo", "thorn_up")
	battle._attack(cacti)
	check(cacti.thorns == 2 and battle.board.queued.size() == 1 and battle.board.queued[0].width == 4, "Needle Up adds a thorn and drops a 4-wide garbage block")
	var volleys := 0
	for i in 40:
		battle._choose_attack(cacti)
		volleys += 1 if cacti.attack[2] == "thorn_volley" else 0
	check(volleys > 0, "With 2 thorns it can choose Thorn Volley")
	cacti.attack = _move("cactadillo", "thorn_volley")
	check(battle.enemy_intent(cacti).damage == 2, "The volley preview shows 1 damage per thorn")
	hp = battle.party[0].hp
	battle._attack(cacti)
	check(battle.party[0].hp == hp - 2 and cacti.thorns == 0, "Thorn Volley deals 1 per thorn and spends them all")
	for i in 40:
		battle._choose_attack(cacti)
		check(cacti.attack[2] != "thorn_volley", "Without 2 thorns the volley isn't chosen")
	check(Data.encounter("cactadillo").size() == 2 and Data.encounter("sun_sprite").size() == 2 and Data.encounter("fishcrow").size() == 3, "Cactadillos and Sun Sprites come in pairs, Fishcrows in threes")

	# Sun Sprite: two small garbage blocks that clear into Sun blocks; pixie dust speeds the rise by 50%.
	battle = _sure_battle("sun_sprite")
	var sprite: Dictionary = battle.enemies[0]
	battle.board.queued.clear()
	sprite.attack = _move("sun_sprite", "sun_flutter")
	battle._attack(sprite)
	check(battle.board.queued.map(func(entry: Dictionary) -> String: return "%dx%d %s" % [entry.width, entry.height, entry.kind]) == ["2x1 sun", "2x1 sun"], "Flutter drops two 2-wide sun garbage blocks")
	var sunny := empty_board()
	_floor(sunny)
	sunny.add_garbage(2, 1, "sun")
	sunny.queued[0].warn = 0.0
	for i in 200:
		sunny.advance(Battle.STEP, 0.0)
	var id: int = sunny.garbage.keys()[0]
	sunny._convert(id, true)
	var revealed: Array = sunny.garbage[id].cells.duplicate()
	for i in 200:
		sunny.advance(Battle.STEP, 0.0)
	check(revealed.size() == 2 and revealed.all(func(p: Vector2i) -> bool: return sunny.grid[p.y][p.x] != null and sunny.grid[p.y][p.x].get("color", -1) == 3), "Sun garbage clears into Sun blocks")
	var plain := _sure_battle("wolf", 3)
	var dusted := _sure_battle("wolf", 3)
	dusted.enemies[0].attack = _move("sun_sprite", "sun_pixie")
	dusted._attack(dusted.enemies[0])
	for i in 30:
		plain.advance(false, false)
		dusted.advance(false, false)
	check(dusted.has_effect("Pixie dust") and absf(dusted.board.rise / plain.board.rise - Data.PIXIE_RISE) < 0.01, "Pixie dust makes the stack rise 50%% faster: %.4f vs %.4f" % [dusted.board.rise, plain.board.rise])
	dusted.time += Data.PIXIE_TIME
	check(not dusted.has_effect("Pixie dust"), "Pixie dust wears off after 10s")

	# Fishcrow: five 1-damage pecks; Sharpen Beak adds 1 to each peck.
	battle = _sure_battle("fishcrow")
	var crow: Dictionary = battle.enemies[0]
	crow.attack = _move("fishcrow", "flurry")
	var info: Dictionary = battle.enemy_intent(crow)
	check(info.damage == 1 and info.times == 5, "The Peck Flurry preview shows 1 x5")
	hp = battle.party[0].hp
	battle._attack(crow)
	check(battle.party[0].hp == hp - 5, "Peck Flurry hits 5 times for 1")
	crow.attack = _move("fishcrow", "grow")
	battle._attack(crow)
	crow.attack = _move("fishcrow", "flurry")
	hp = battle.party[0].hp
	battle._attack(crow)
	check(crow.strength == 1 and battle.party[0].hp == hp - 10, "After Sharpen Beak each peck deals 2")

	# Troll: every hit enrages it for 10s (double damage); Bonk drops 2 rows and stuns you for 3s.
	battle = _sure_battle("troll")
	var troll: Dictionary = battle.enemies[0]
	troll.attack = _move("troll", "damage")
	hp = battle.party[0].hp
	battle._attack(troll)
	check(battle.party[0].hp == hp - 5, "Club deals 5 while calm")
	battle.strike(troll, 1)
	check(battle.enraged(troll) and battle.enemy_intent(troll).damage == 10, "A hit enrages the Troll and its preview doubles")
	hp = battle.party[0].hp
	battle._attack(troll)
	check(battle.party[0].hp == hp - 10, "An enraged Club deals 10")
	troll.rage = battle.time - 1.0
	battle.board.queued.clear()
	troll.attack = _move("troll", "bonk")
	battle._attack(troll)
	check(battle.board.queued.size() == 1 and battle.board.queued[0].width == Board.COLS and battle.board.queued[0].height == 2, "Bonk drops a 2-row garbage block")
	var cursor: Vector2i = battle.board.cursor
	battle.move_cursor(Vector2i.LEFT)
	check(battle.stunned() and battle.board.cursor == cursor and not battle.swap(), "While stunned you can't move the cursor or swap")
	battle.time += Data.PLAYER_STUN
	battle.move_cursor(Vector2i.LEFT)
	check(not battle.stunned() and battle.board.cursor == cursor + Vector2i.LEFT, "The stun wears off after 3s")

	# Owl Man: every third hit stuns it and restarts its attack meter.
	battle = _sure_battle("owl_man")
	var owl: Dictionary = battle.enemies[0]
	owl.charge = 5.0
	battle.strike(owl, 1)
	battle.strike(owl, 1)
	check(owl.stun <= battle.time and owl.charge == 5.0, "Two hits don't stun the Owl Man")
	battle.strike(owl, 1)
	check(owl.stun > battle.time and owl.charge == 0.0, "The third hit stuns it and restarts its attack")
	owl.attack = _move("owl_man", "flurry")
	hp = battle.party[0].hp
	battle._attack(owl)
	check(battle.party[0].hp == hp - 6, "Talon Flurry hits 3 times for 2")
	battle.board.queued.clear()
	owl.attack = _move("owl_man", "pellets")
	battle._attack(owl)
	check(battle.board.queued.size() == 3 and battle.board.queued.all(func(entry: Dictionary) -> bool: return entry.width == 3 and entry.height == 1), "Pellet Drop drops three 3x1 garbage blocks")

	# Bomb: self-destructs after 4 minutes for 20 damage, ending itself.
	battle = _sure_battle("bomb")
	var bomb: Dictionary = battle.enemies[0]
	check(bomb.fuse == Data.BOMB_FUSE, "The Bomb's fuse starts at 4 minutes")
	bomb.fuse = 0.05
	bomb.charge = 0.0
	hp = battle.party[0].hp
	for i in 10:
		battle.advance(false, false)
	check(bomb.hp == 0 and battle.party[0].hp == hp - Data.BOMB_BLAST and battle.result == "victory", "The Bomb blows itself up for 20 damage")
	battle = _sure_battle("bomb")
	battle.enemies[0].attack = _move("bomb", "burn")
	battle._attack(battle.enemies[0])
	check(battle.has_effect("Burning"), "Fuse Spark sets you burning")

	# Goblin Wizard: while it lives 3-matches clear but pay no mana; Silence blocks 3-matches for 10s.
	battle = _sure_battle("goblin_wizard")
	var wizard: Dictionary = battle.enemies[0]
	battle.advance(false, false)
	check(battle.min_match() == 3 and battle.board.minimum == 3 and battle.mana_starved(), "With the Goblin Wizard alive 3-matches still clear")
	var three := {"cells": {Vector2i(0, 9): true, Vector2i(1, 9): true, Vector2i(2, 9): true}, "color": 0}
	var mana_before: int = battle.resources[0][0]
	battle._on_clear([three], [3, 0, 0, 0, 0, 0], 1)
	battle._on_chain_end(1)
	check(battle.resources[0][0] == mana_before, "A 3-match gives no mana while the Goblin Wizard lives")
	var four := {"cells": {Vector2i(0, 9): true, Vector2i(1, 9): true, Vector2i(2, 9): true, Vector2i(3, 9): true}, "color": 0}
	battle._on_clear([four], [4, 0, 0, 0, 0, 0], 1)
	battle._on_chain_end(1)
	check(battle.resources[0][0] > mana_before, "A 4-match still pays mana")
	wizard.attack = _move("goblin_wizard", "seal")
	battle._attack(wizard)
	battle.advance(false, false)
	check(battle.board.minimum == 4 and battle.board.flash_short, "Silence blocks 3-matches and turns on the red flash")
	var sealed := empty_board()
	_floor(sealed)
	for x in 3:
		sealed.grid[Board.PLAYABLE - 1][x] = sealed._block(1)
	sealed.minimum = 4
	sealed.flash_short = true
	sealed.advance(Battle.STEP, 0.0)
	var row: Array = sealed.grid[Board.PLAYABLE - 1]
	check(sealed.waves.is_empty() and row[0].has("reject") and row[2].has("reject") and row[3] == null, "A blocked 3-run doesn't clear and flashes red")
	row[0].reject = 0.05
	sealed.find_matches()
	check(row[0].reject == 0.05, "A run that stays put flashes only once")
	for i in 60:
		sealed.advance(Battle.STEP, 0.0)
	check(not row[0].has("reject") and not row[2].has("reject"), "The flash fades")
	sealed.grid[Board.PLAYABLE - 1][3] = sealed._block(1)
	sealed.advance(Battle.STEP, 0.0)
	check(not sealed.waves.is_empty(), "4 in a row still clears under Silence")
	var quiet := empty_board()
	_floor(quiet)
	for x in 3:
		quiet.grid[Board.PLAYABLE - 1][x] = quiet._block(2)
	quiet.minimum = 4
	quiet.advance(Battle.STEP, 0.0)
	check(not quiet.grid[Board.PLAYABLE - 1][0].has("reject"), "Without Silence, a short run under the 4+ rule doesn't flash")
	battle.time += Data.SEAL_TIME
	battle.advance(false, false)
	check(battle.board.minimum == 3 and not battle.board.flash_short and Data.SEAL_TIME == 10.0, "Silence ends after 10s")
	battle._status("Sealed", 5.0)
	battle._status("Cleanse", 5.0)
	check(battle.min_match() == 3, "Cleanse lifts Silence")
	battle.effects.erase("Cleanse")
	battle.board.queued.clear()
	wizard.attack = _move("goblin_wizard", "hex_bolt")
	hp = battle.party[0].hp
	battle._attack(wizard)
	check(battle.party[0].hp == hp - 2 and battle.board.queued.size() == 2 and battle.board.queued.all(func(entry: Dictionary) -> bool: return entry.width == Board.COLS and entry.height == 1), "Hex Bolt deals 2 magic damage and drops 2 one-row blocks")
	battle.strike(wizard, 999)
	check(not battle.mana_starved(), "Once the Goblin Wizard falls, 3-matches pay mana again")

	# Carnivorous Plant: 3 flies every 60s; Consume eats them for Strength; flies leave when it dies.
	battle = _sure_battle("carnivorous_plant")
	var plant: Dictionary = battle.enemies[0]
	for i in 40:
		battle._choose_attack(plant)
		check(plant.attack[2] != "consume", "Without flies the plant never picks Consume")
	plant.flies = 0.01
	plant.charge = 0.0
	battle.advance(false, false)
	check(battle.flies_alive() == 3 and plant.flies > Data.FLY_SPAWN - 1.0, "3 flies arrive every 60s")
	plant.attack = _move("carnivorous_plant", "consume")
	check(battle.enemy_intent(plant).get("strength_gain", 0) == 3, "Consume's preview counts the flies")
	battle._attack(plant)
	check(battle.flies_alive() == 0 and plant.strength == 3, "Consume eats every fly for 1 Strength each")
	battle.board.queued.clear()
	plant.attack = _move("carnivorous_plant", "vine_lash")
	hp = battle.party[0].hp
	battle._attack(plant)
	check(battle.party[0].hp == hp - 10 and battle.board.queued.size() == 2, "Vine Lash drops 2 rows and lashes twice for 2 + Strength")
	for i in 3:
		plant.flies = 0.01
		battle.advance(false, false)
	check(battle.living().size() == Data.MAX_ENEMIES, "Flies stop arriving when 6 enemies are out: %d" % battle.living().size())
	battle.strike(plant, 999)
	check(battle.living().is_empty() and battle.flies_alive() == 0, "The flies scatter when the plant dies")
	var plant_event: Dictionary = Route.event_by_id("carnivorous-plant")
	check(Route.event_by_id("sweet-scent").is_empty() and plant_event.region == 0, "The Forest's Carnivorous Plant event replaces Sweet Scent")
	var pooled := {}
	for seed_value in 80:
		var route := Route.new(seed_value, 3)
		for column: Array in route.columns:
			for node: Dictionary in column:
				for enemy_id: String in node.pack:
					pooled[enemy_id] = true
	var missing := ["cactadillo", "sun_sprite", "fishcrow", "troll", "owl_man", "bomb", "goblin_wizard"].filter(func(enemy_id: String) -> bool: return not pooled.has(enemy_id))
	check(missing.is_empty(), "Every new regular enemy shows up on generated maps (missing %s)" % [missing])
	var Game = load("res://game.gd")
	check(Game.enemy_badges(plant).size() == 1 and Game.enemy_badges(Battle.new(["cactadillo"], [Battle.character(0, 3)], 3, 1).enemies[0])[0][1] == "1", "Passive counters show as portrait badges")


func _armor_minimum() -> void:
	var moves: Array = Data.ENEMIES.armadillo[6]
	var battle := Battle.new(["armadillo"], [Battle.character(0, 3)], 3, 9)
	var dillo: Dictionary = battle.enemies[0]
	dillo.attack = moves[0]
	battle._attack(dillo)
	check(battle.armored(dillo) and dillo.armor == 3, "Curl gives the Armadillo 3 armor")
	var hp: int = dillo.hp
	battle.strike(dillo, 1)
	battle.strike(dillo, 3)
	check(dillo.hp == hp - 2, "1- and 3-damage hits on 3 armor still deal 1 each")
	hp = dillo.hp
	battle.strike(dillo, 5)
	check(dillo.hp == hp - 2, "Bigger hits are reduced by the armor as before (5 - 3 = 2)")
	hp = dillo.hp
	battle.strike(dillo, 0)
	check(dillo.hp == hp, "A hit that deals no damage stays at 0")
	# Every damage source goes through strike: weapon meters, spells and garbage-match passives.
	var hero := Battle.character(1, 3)
	var weapon_battle := Battle.new(["armadillo"], [Battle.character(0, 3), hero], 3, 9)
	weapon_battle.active = 1
	var target: Dictionary = weapon_battle.enemies[0]
	target.armor = 3
	target.armor_until = weapon_battle.time + 20.0
	hp = target.hp
	_wave(weapon_battle, [12, 0, 0, 0, 0, 0])
	check(target.hp == hp - 2, "12 blocks fire the Rusty Sword's passive and its meter; each 1-damage hit chips the armor for 1")
	# While armored the Armadillo never picks Curl, so its intent never shows Curl either.
	var curls := 0
	for i in 200:
		dillo.attack = moves[1]
		battle.party[0].hp = battle.party[0].max_hp
		battle._attack(dillo)
		if dillo.attack[2] == "curl":
			curls += 1
	check(curls == 0 and battle.armored(dillo), "While armored the Armadillo only picks Rollout")
	check(battle.enemy_intent(dillo).get("name", dillo.attack[0]) != "Curl", "Its intent preview shows Rollout, not Curl")
	dillo.armor_until = battle.time - 1.0
	var picked := {}
	for i in 200:
		dillo.attack = moves[1]
		battle.party[0].hp = battle.party[0].max_hp
		battle._attack(dillo)
		picked[dillo.attack[2]] = true
		dillo.armor_until = battle.time - 1.0
	check(picked.has("curl"), "Once its armor runs out the Armadillo can Curl again")
	# The player's own armor rules are unchanged: armor can still block a hit completely.
	var guard := Battle.new(["golem"], [Battle.character(0, 3)], 3, 9)
	guard.armor = 5
	guard.effects["Leaf Shield"] = guard.time + 30.0
	hp = guard.party[0].hp
	guard._player_damage(3)
	check(guard.party[0].hp == hp, "Player armor still fully blocks small hits")


func _chomp_zone() -> void:
	var Game = load("res://game.gd")
	var moves: Array = Data.ENEMIES.trex[6]
	var battle := Battle.new(["trex"], [Battle.character(0, 3)], 3, 4)
	var trex: Dictionary = battle.enemies[0]
	trex.attack = moves[0]
	check(battle.chomp_rows() == 0, "No Chomp zone while the T-Rex winds up Tail Sweep")
	trex.attack = moves[1]
	check(battle.chomp_rows() == 3, "Charging Chomp marks the top 3 rows")
	# The zone is exactly what Chomp checks: any block in rows 0-2 means it bites.
	battle.board.grid[2][4] = battle.board._block(1)
	check(battle.board.top_occupied(battle.chomp_rows()), "A block in the third row is inside the zone and armed")
	battle.board.grid[2][4] = null
	var consistent := true
	for i in 30:
		battle._attack(trex)
		consistent = consistent and battle.chomp_rows() == (3 if trex.attack[2] == "chomp" else 0)
		if trex.attack[2] != "chomp":
			break
		trex.attack = moves[1]
	check(consistent and trex.attack[2] != "chomp" and battle.chomp_rows() == 0, "Once Chomp fires the zone goes away unless the next move is Chomp again")
	trex.attack = moves[1]
	trex.hp = 0
	check(battle.chomp_rows() == 0, "A defeated T-Rex shows no zone")
	trex.hp = 10
	battle.result = "victory"
	check(battle.chomp_rows() == 0, "No zone once the fight is decided")
	var still: Rect2 = Game.chomp_zone_rect(0.0, 3)
	check(still.position.y == Game.BOARD_POS.y and is_equal_approx(still.size.y, 3 * Game.TILE), "With no rise the zone covers exactly the top 3 rows")
	var risen: Rect2 = Game.chomp_zone_rect(0.6, 3)
	check(Game.FIELD.grow(4.0).encloses(risen) and is_equal_approx(risen.end.y, Game.BOARD_POS.y + 2.4 * Game.TILE), "As the stack rises the zone follows rows 0-2 and stays inside the board")
	check(risen.end.y < Game.pause_bar_rect(true).position.y and risen.position.y >= Game.FIELD.position.y, "The zone stays clear of the pause buttons and the incoming-garbage icons above the board")


func _swipe_line() -> void:
	var Game = load("res://game.gd")
	var moves: Array = Data.ENEMIES.utahraptor[6]
	var battle := Battle.new(["utahraptor"], [Battle.character(0, 3)], 3, 4)
	var raptor: Dictionary = battle.enemies[0]
	raptor.attack = moves[0]
	check(battle.swipe_rows() == 0, "No Swipe line while the Utahraptor winds up Chase")
	raptor.attack = moves[1]
	check(battle.swipe_rows() == 3, "Charging Swipe marks the top 3 rows")
	# The line's colour follows Swipe's own rule: it hits only when rows 0-2 are empty.
	for y in battle.board.grid.size():
		for x in Board.COLS:
			if y < 3:
				battle.board.grid[y][x] = null
	var hp: int = battle.party[0].hp
	battle._attack(raptor)
	check(not battle.board.top_occupied(battle.SWIPE_ROWS) and battle.party[0].hp < hp, "Red line: nothing above it, and Swipe hits")
	raptor.attack = moves[1]
	battle.board.grid[2][5] = battle.board._block(1)
	hp = battle.party[0].hp
	battle._attack(raptor)
	check(battle.board.top_occupied(battle.SWIPE_ROWS) and battle.party[0].hp == hp, "Green line: a block in row 3 is above it, and Swipe misses")
	raptor.attack = moves[1]
	raptor.hp = 0
	check(battle.swipe_rows() == 0, "A defeated Utahraptor shows no line")
	raptor.hp = 10
	battle.result = "victory"
	check(battle.swipe_rows() == 0, "No line once the fight is decided")
	check(is_equal_approx(Game.swipe_line_y(0.0, 3), Game.BOARD_POS.y + 3 * Game.TILE - 2.0) and is_equal_approx(Game.swipe_line_y(0.6, 3), Game.BOARD_POS.y + 2.4 * Game.TILE - 2.0), "The line sits under row 3 and rises with the stack")


func _weapon_meters() -> void:
	var Game = load("res://game.gd")
	var weapons := []
	var bad := []
	var rank := {"common": 0, "uncommon": 1, "rare": 2, "heroic": 3}
	for id: String in Data.EQUIPMENT:
		var definition: Dictionary = Data.EQUIPMENT[id]
		if not definition.slot.ends_with("_weapon"):
			continue
		# Shields use a hand slot but aren't weapons: no meter.
		if id.ends_with("shield") or id.ends_with("buckler"):
			check(not definition.has("strike"), "%s has no weapon meter" % definition.name)
			continue
		weapons.append(id)
		var info: Array = definition.get("strike", [])
		if info.size() != 2 or info[0] <= 0 or info[1] <= 0 or not definition.text.ends_with(Data.strike_text(info)):
			bad.append(id)
	check(weapons.size() == 13 and bad.is_empty(), "Every weapon has a block threshold and damage shown in its description: %s" % [bad])
	check(Data.EQUIPMENT["gnarled-staff"].strike == [12, 1], "The starting staff deals 1 damage every 12 blocks")
	var unfair := []
	for a: String in weapons:
		for b: String in weapons:
			var ra: int = rank[Data.EQUIPMENT[a].rarity]
			var rb: int = rank[Data.EQUIPMENT[b].rarity]
			var ia: Array = Data.EQUIPMENT[a].strike
			var ib: Array = Data.EQUIPMENT[b].strike
			var oa: String = Data.EQUIPMENT[a].only
			var ob: String = Data.EQUIPMENT[b].only
			var same_hero := oa == "" or ob == "" or oa == ob
			if same_hero and ra > rb and (ia[0] > ib[0] or ia[1] < ib[1]):
				unfair.append([a, b])
	check(unfair.is_empty(), "Higher rarity weapons need no more blocks and deal no less damage than the same hero's lower ones: %s" % [unfair])
	# Staffs never out-strike a sword, axe or hammer per block: compared with the best tier of those at or below the staff's.
	var strong_staffs := []
	for staff: String in weapons:
		if not staff.contains("staff"):
			continue
		var tier := -1
		for other: String in weapons:
			if not other.contains("staff") and not other.contains("wand") and rank[Data.EQUIPMENT[other].rarity] <= rank[Data.EQUIPMENT[staff].rarity]:
				tier = maxi(tier, rank[Data.EQUIPMENT[other].rarity])
		for other: String in weapons:
			if other.contains("staff") or other.contains("wand") or rank[Data.EQUIPMENT[other].rarity] != tier:
				continue
			var s: Array = Data.EQUIPMENT[staff].strike
			var o: Array = Data.EQUIPMENT[other].strike
			if s[1] * o[0] >= o[1] * s[0]:
				strong_staffs.append([staff, other])
	check(strong_staffs.is_empty(), "Every staff strikes for less per block than the swords, axes and hammers of its tier (or the best tier below): %s" % [strong_staffs])
	for id: String in ["rusty-sword", "fire-sword", "gnarled-fire-staff"]:
		check(Data.EQUIPMENT[id].strike == [10, 1] and Data.EQUIPMENT[id].text.ends_with("1 damage every 10 blocks cleared."), "%s strikes for 1 every 10 blocks" % Data.EQUIPMENT[id].name)
	for staff: String in ["staff-of-dreams-and-nightmares", "staff-of-the-moon"]:
		check(Data.EQUIPMENT[staff].strike == [10, 2] and Data.EQUIPMENT[staff].text.ends_with("2 damage every 10 blocks cleared."), "%s strikes for 2 every 10 blocks" % Data.EQUIPMENT[staff].name)
	# Clearing blocks fills the meter, strikes the selected target and carries the remainder over.
	# (The Dire Axe has no other passive, so enemy HP changes come from the meter alone.)
	var axe_hero := Battle.character(1, 3)
	Battle.equip(axe_hero, "dire-axe")
	var battle := Battle.new(["golem", "golem"], [Battle.character(0, 3), axe_hero], 3, 6)
	battle.active = 1
	var axe: Dictionary = axe_hero.gear.weapon1
	var hits := []
	var record := func(weapon: int, focus: int, count: int, damage: int) -> void: hits.append([weapon, focus, count, damage])
	battle.weapon_struck.connect(record)
	_wave(battle, [7, 0, 0, 0, 0, 0])
	check(axe.meter == 7 and hits.is_empty(), "7 cleared blocks fill the Dire Axe meter to 7/10 without striking")
	battle.target = 1
	var before: int = battle.enemies[1].hp
	_wave(battle, [0, 0, 8, 0, 0, 0])
	check(hits == [[0, 1, 2, 2]] and axe.meter == 5 and battle.enemies[1].hp == before - 2 and battle.enemies[0].hp == battle.enemies[0].max_hp, "At 10 blocks the axe hits the selected enemy for 2 and keeps the 5 extra")
	_wave(battle, [20, 0, 0, 0, 0, 0], 2)
	check(hits.size() == 3 and axe.meter == 5, "A big chain wave can fill the meter twice")
	battle.weapon_lowest = true
	battle.enemies[0].hp = 5
	hits.clear()
	_wave(battle, [5, 0, 0, 0, 0, 0])
	check(hits.size() == 1 and hits[0][1] == 0 and battle.enemies[0].hp == 3, "With Lowest HP targeting the weapon hits the weakest enemy")
	var staff_hero := Battle.character(0, 3)
	var staff_battle := Battle.new(["golem"], [staff_hero], 3, 6)
	_wave(staff_battle, [7, 0, 0, 0, 0, 0])
	check(staff_hero.gear.weapon1.meter == 7, "The starting staff fills toward 12 as well")
	battle.weapon_struck.disconnect(record)
	# Only the active hero's weapons fill; dual-wielded one-handers each have their own meter.
	var warrior := Battle.character(1, 3)
	Battle.equip(warrior, "fire-sword")
	check(Battle.weapons(warrior).size() == 2, "The Warrior can dual-wield the Rusty Sword and Fire Sword")
	battle = Battle.new(["golem"], [Battle.character(0, 3), warrior], 3, 6)
	battle.active = 1
	_wave(battle, [5, 0, 0, 0, 0, 0])
	check(warrior.gear.weapon1.meter == 5 and warrior.gear.weapon2.meter == 5 and battle.party[0].gear.weapon1.get("meter", 0) == 0, "Each wielded weapon fills from the active hero's clears only")
	# Garbage reveals clear no blocks, so they don't fill meters; the bonus round doesn't either.
	battle.bonus = true
	_wave(battle, [9, 0, 0, 0, 0, 0])
	check(warrior.gear.weapon1.meter == 5, "Bonus round clears don't fill weapon meters")
	# The HUD row fits under the HP readout without touching the board, ability boxes or mana rows.
	var overlaps := []
	for count in [1, 2]:
		for rect: Rect2 in Game.weapon_meter_rects(count):
			if rect.position.y < 312 or rect.intersects(Game.FIELD) or rect.intersects(Game.resource_row_rect(0)) or Rect2(445, RESOURCE_HEADING_TOP, 106, 14).intersects(rect):
				overlaps.append([count, rect])
			for slot in 8:
				if rect.intersects(Game.ability_rect(slot, 8)):
					overlaps.append([count, slot])
	check(overlaps.is_empty() and not Game.weapon_meter_rects(2)[0].intersects(Game.weapon_meter_rects(2)[1]), "Weapon meters fit below the portrait without overlapping the HUD: %s" % [overlaps])
	check(Game.resource_row_rect(5).end.y < 586, "The shifted mana rows still end above the ally portrait")


const RESOURCE_HEADING_TOP := 343.0


func _xp_curve() -> void:
	var needs := []
	for level in range(1, 7):
		needs.append(Route.xp_needed(level))
	check(needs == [20, 24, 29, 35, 41, 50], "XP to level up starts at 20 and rises 20%% per level (rounded): %s" % [needs])
	var off := []
	for level in range(1, 40):
		if Route.xp_needed(level) != roundi(20.0 * pow(1.2, level - 1)) or Route.xp_needed(level + 1) <= Route.xp_needed(level):
			off.append(level)
	check(off.is_empty(), "Every level needs round(20 x 1.2^(n-1)) and more than the last: %s" % [off])
	# Awards level heroes on the new curve, carrying the remainder over.
	var route := Route.new(5, 3)
	var ups: Array = route.award(50)
	check(route.party[0].level == 3 and route.party[0].xp == 6 and ups.size() == 2, "50 XP from level 1 reaches level 3 with 6 XP over (20 + 24)")
	# The victory XP bars fill against the same curve.
	var Game = load("res://game.gd")
	var state: Dictionary = Game.xp_state({"level": 1, "xp": 10, "gained": 20}, 1.0)
	check(state.level == 2 and state.xp == 10.0 and state.need == 24.0 and state.ups == 1, "XP bars wrap at 20 and then show progress toward 24: %s" % [state])
	# Version 4 saves keep each hero's level and their progress toward the next one.
	Route.save_path = "user://regression-xp.save"
	route = Route.new(5, 3)
	route.party.append(Battle.character(1, 3))
	route.party[0].level = 1
	route.party[0].xp = 50
	route.party[1].level = 4
	route.party[1].xp = 0
	check(route.store() == OK, "Store a save to migrate XP")
	var file := FileAccess.open(Route.save_path, FileAccess.READ)
	var saved: Dictionary = file.get_var(false)
	file.close()
	saved.version = 4
	file = FileAccess.open(Route.save_path, FileAccess.WRITE)
	file.store_var(saved)
	file.close()
	var restored: RefCounted = Route.restore()
	check(restored != null and restored.party[0].level == 1 and restored.party[0].xp == 10 and restored.party[1].level == 4 and restored.party[1].xp == 0, "Version 4 saves keep levels and scale XP to the same progress (50/100 -> 10/20)")
	check(Route.migrate_xp(2, 119) == 23 and Route.migrate_xp(1, 500) == 19, "Migrated XP always stays below the next level")
	Route.erase_save()


func _text_glyphs() -> void:
	var Art = load("res://art.gd")
	var font := ThemeDB.fallback_font
	var missing := {}
	for path in ["res://game.gd", "res://catalog.gd", "res://battle.gd", "res://route.gd", "res://ability_fx.gd", "res://enemy_fx.gd", "res://gear_icons.gd", "res://symbols.gd", "res://board.gd"]:
		for line in FileAccess.get_file_as_string(path).split("\n"):
			if line.strip_edges().begins_with("#"):
				continue
			for c in line:
				if c.unicode_at(0) > 127 and not font.has_char(c.unicode_at(0)) and not Art.DRAWN.has(c):
					missing[c] = path.get_file()
	check(missing.is_empty(), "Every special character in game text is in the bundled font or drawn as a shape: %s" % [missing])
	check(not font.has_char("←".unicode_at(0)) and Art.DRAWN.has("←") and Art.DRAWN.has("↑") and Art.DRAWN.has("▼"), "Arrows the font lacks are drawn instead of showing character codes")
	var art = Art.new(Control.new())
	var plain: float = art.width_of("Use  to switch tabs", 11)
	var arrows: float = art.width_of("Use ← → to switch tabs", 11)
	check(arrows > plain + 11.0 and arrows < plain + 30.0, "Drawn arrows take up space in measured text, so centred hints stay centred")
	art.canvas.free()


func _gear_compare() -> void:
	var Game = load("res://game.gd")
	var wizard := Battle.character(0, 3)
	var warrior := Battle.character(1, 3)
	Battle.equip(wizard, "sturdy-helmet")
	Battle.equip(warrior, "ring-of-purity")
	var party := [wizard, warrior]
	var helmet: Array = Game.compare_entries(party, "alpha-crown")
	check(helmet.size() == 1 and helmet[0].hero == 0 and helmet[0].items == ["sturdy-helmet"], "Helmet reward lists only the hero who has a helmet")
	check(Game.compare_entries(party, "rainbow-boots").is_empty(), "No popup when no eligible hero has anything in the slot")
	var axe: Array = Game.compare_entries(party, "dire-axe")
	check(axe.size() == 1 and axe[0].hero == 1 and axe[0].items == ["rusty-sword"], "Warrior-only weapon lists only the Warrior and his current weapon")
	var wand: Array = Game.compare_entries(party, "wand-of-fire")
	check(wand.size() == 1 and wand[0].hero == 0 and wand[0].items == ["gnarled-staff"], "Wizard-only wand lists only the Wizard's staff")
	check(Game.compare_entries([wizard], "dire-axe").is_empty(), "No eligible hero gives an empty comparison")
	Battle.equip(warrior, "mana-ring-of-3s")
	var rings: Array = Game.compare_entries(party, "ring-of-purity")
	check(rings.size() == 1 and rings[0].hero == 1 and rings[0].items == ["ring-of-purity", "mana-ring-of-3s"], "Rings compare both ring slots")
	var clear := true
	var cards: Array = []
	for i in 3:
		cards.append(Rect2(640 - 3 * 115 + i * 230, 553, 220, 210))
	for i in 5:
		cards.append(Rect2(95 + i * 185, 250, 175, 250))
	cards.append(Rect2(5, 5, 100, 100))
	cards.append(Rect2(1175, 740, 100, 100))
	for card: Rect2 in cards:
		for height: float in [62.0, Game.compare_height(helmet), 420.0]:
			var popup: Rect2 = Game.compare_popup_rect(card, Vector2(Game.COMPARE_W, height))
			clear = clear and Rect2(Vector2.ZERO, Game.VIEW).encloses(popup) and not popup.intersects(card)
	check(clear, "The comparison popup stays on screen and never covers the card it compares")
	var game = Game.new()
	game.compare_cards = [[cards[0], "alpha-crown"], [cards[1], "dire-axe"], [cards[2], "mana-ring-of-3s"]]
	game.mouse_point = Vector2(-100, -100)
	check(game.compare_target() == -1, "No popup without hover or keyboard focus")
	game.mouse_point = cards[1].get_center()
	check(game.compare_target() == 1, "Hovering a reward card targets it for the popup")
	game.mouse_point = Vector2(-100, -100)
	game._card_key(KEY_RIGHT)
	game._card_key(KEY_RIGHT)
	check(game.compare_target() == 1, "Arrow keys focus reward cards and show the popup")
	game._card_key(KEY_LEFT)
	game._card_key(KEY_LEFT)
	check(game.compare_target() == 2, "Card focus wraps around")
	game.free()


func _enemy_intent() -> void:
	var Game = load("res://game.gd")
	var empty := []
	var mismatched := []
	for id: String in Data.ENEMIES:
		for attack: Array in Data.ENEMIES[id][6]:
			var info: Dictionary = Battle.intent(id, attack)
			if info.damage <= 0 and info.garbage.is_empty() and info.effects.is_empty() and attack[2] != "elemental_blast":
				empty.append("%s %s" % [id, attack[0]])
			for effect: String in info.effects:
				if not Game.INTENT_EFFECTS.has(effect):
					mismatched.append("%s effect %s" % [id, effect])
			# Run the real handler and compare the garbage it queues with the preview.
			var battle := Battle.new([id], [Battle.character(0, 3)], 3, 7)
			battle.board.queued.clear()
			var enemy: Dictionary = battle.enemies[0]
			enemy.attack = attack
			battle._attack(enemy)
			var queued: Array = battle.board.queued.map(func(entry: Dictionary) -> String: return "%dx%d %s" % [entry.width, entry.height, entry.kind])
			var expected: Array = []
			var varies := false
			for piece: Dictionary in info.garbage:
				varies = varies or piece.has("count_max") or piece.has("height_max") or piece.kind == "bone"
				for n in piece.count:
					expected.append("%dx%d %s" % [piece.width, piece.height, piece.kind])
			if not varies and queued != expected:
				mismatched.append("%s %s: %s vs %s" % [id, attack[0], queued, expected])
			if varies and queued.is_empty() and attack[2] != "graveyard":
				mismatched.append("%s %s queued nothing" % [id, attack[0]])
	check(empty.is_empty(), "Every enemy move has an intent preview: %s" % [empty])
	check(mismatched.is_empty(), "Intent garbage matches what each move really drops: %s" % [mismatched])
	var bite: Dictionary = Battle.intent("wolf", Data.ENEMIES.wolf[6][0])
	var bolt: Dictionary = Battle.intent("loki", Data.ENEMIES.loki[6][1])
	var night: Dictionary = Battle.intent("shadow", Data.ENEMIES.shadow[6][1])
	var smash: Dictionary = Battle.intent("goblin_boss", Data.ENEMIES.goblin_boss[6][0], 1, 2)
	check(bite.damage == 2 and not bite.magic and not bite.up_to, "Wolf Bite previews 2 damage")
	check(bolt.damage == 5 and bolt.magic, "Loki's Shadow Bolt previews 5 armor-piercing magic damage")
	check(night.damage == 2 and night.magic and night.garbage.size() == 1 and night.garbage[0].width == 8, "Nightfall previews 2 magic damage and a full garbage row")
	check(smash.damage == 7 and smash.garbage[0].height == 2, "Strength and stored bonus add to previewed damage")
	check(Battle.intent("hyena", Data.ENEMIES.hyena[6][1]).damage == 8 and Battle.intent("trex", Data.ENEMIES.trex[6][1]).up_to, "Board-dependent hits show as up to their damage")
	check(Battle.intent("bat", Data.ENEMIES.bat[6][1]).effects == ["Poison"] and Battle.intent("magma_snake", Data.ENEMIES.magma_snake[6][1]).effects == ["Bind"], "Status moves list their effect words")
	var blast := Battle.new(["shaman"], [Battle.character(0, 3)], 3, 3)
	blast.enemies[0].attack = Data.ENEMIES.shaman[6][1]
	check(blast.enemy_intent(blast.enemies[0]).damage == blast._count_color(blast.enemies[0].marker), "Elemental Blast previews its live block count")
	var clear := true
	var stable := true
	for count in range(1, 7):
		var areas: Array = []
		for i in count:
			var intent: Rect2 = Game.intent_rect(i, count)
			stable = stable and Game.enemy_rect(i, count) == Game.enemy_rect(i, count) and intent.size.y == Game.INTENT_H
			clear = clear and not intent.intersects(Game.FIELD) and intent.end.x <= 1280 and intent.end.y <= 700
			areas.append(intent)
			areas.append(Game.enemy_slot_rect(i, count))
		for a in areas.size():
			for b in range(a + 1, areas.size()):
				clear = clear and not areas[a].intersects(areas[b])
	check(clear, "Intent previews stay clear of portraits, bars, names, each other and the board for 1-6 enemies")
	check(stable, "Intent space is reserved, so portraits do not move when a preview changes")


func _pause_fit() -> void:
	var Game = load("res://game.gd")
	var panel: Rect2 = Game.pause_panel_rect(true)
	var bar: Rect2 = Game.pause_bar_rect(true)
	var icons := Rect2()
	var x: float = Game.FIELD.position.x + 4
	for entry: Dictionary in [{"width": 6, "height": 3}, {"width": 3, "height": 1}, {"width": 4, "height": 2}]:
		var rect: Rect2 = Game.incoming_rect(entry, x)
		# Taller pieces stack up to 3 offset layers up and to the right.
		rect = rect.merge(Rect2(rect.position + Vector2(6, -6), rect.size))
		icons = rect if not icons.has_area() else icons.merge(rect)
		x = rect.end.x + 6.0
	var name_rect: Rect2 = Game.attack_name_rect()
	check(Game.FIELD.encloses(panel) and Game.FIELD.encloses(bar) and not panel.intersects(bar), "In battle the pause menu and its buttons fit inside the board frame")
	check(not panel.intersects(icons) and not bar.intersects(icons), "Paused, the incoming-garbage icons above the board stay visible")
	check(not panel.intersects(name_rect) and not bar.intersects(name_rect), "Paused, the enemy attack name under the board stays visible")


func _ignite_glow() -> void:
	var Game = load("res://game.gd")
	var battle := Battle.new(["flameo"], [Battle.character(0, 3)], 3, 5)
	battle.enemies[0].attack = ["Ignite", 9, "garbage_burn"]
	battle._attack(battle.enemies[0])
	check(battle.board.garbage.is_empty() and not battle.garbage_ignited(), "Ignite with no garbage on the board neither burns nor glows")
	battle.board.add_garbage(4, 1, "normal", "flameo")
	for i in 300:
		battle.board.advance(Battle.STEP, 0.0)
	battle.enemies[0].attack = ["Ignite", 9, "garbage_burn"]
	battle._attack(battle.enemies[0])
	check(battle.garbage_ignited() and Game.garbage_tint("normal", true) == Game.IGNITED_GARBAGE, "Ignite turns garbage red while it burns")
	battle.effects["Cleanse"] = battle.time + 5.0
	check(not battle.garbage_ignited(), "Cleanse stops the burn and the glow together")
	battle.effects.erase("Cleanse")
	for y in Board.ROWS:
		for x in Board.COLS:
			var cell: Variant = battle.board.grid[y][x]
			if cell != null and cell.has("piece"):
				battle.board.grid[y][x] = null
	battle.board.garbage.clear()
	check(not battle.garbage_ignited() and Game.garbage_tint("normal", false) != Game.IGNITED_GARBAGE, "Clearing all garbage returns it to normal colours")
	battle.board.add_garbage(2, 1, "normal", "flameo")
	for i in 300:
		battle.board.advance(Battle.STEP, 0.0)
	battle.enemies[0].attack = ["Ignite", 9, "garbage_burn"]
	battle._attack(battle.enemies[0])
	check(battle.garbage_ignited(), "Ignite lights the garbage on the board")
	battle.effects["Garbage burn"] = battle.time - 0.01
	check(not battle.garbage_ignited(), "The glow ends when Ignite wears off")
	# Drop, ignite, drop: only the first piece burns.
	var flameo := Battle.new(["flameo"], [Battle.character(0, 3)], 3, 6)
	flameo.enemies[0].charge = -9999.0
	flameo.board.garbage.clear()
	flameo.board.queued.clear()
	flameo.enemies[0].attack = ["Kindle", 9, "garbage", 0, 1]
	flameo._attack(flameo.enemies[0])
	for i in 300:
		flameo.board.advance(Battle.STEP, 0.0)
	var first: int = flameo.board.garbage.keys()[0]
	flameo.enemies[0].attack = ["Ignite", 9, "garbage_burn"]
	flameo._attack(flameo.enemies[0])
	flameo.enemies[0].attack = ["Kindle", 9, "garbage", 0, 1]
	flameo._attack(flameo.enemies[0])
	for i in 300:
		flameo.board.advance(Battle.STEP, 0.0)
	var second: int = flameo.board.garbage.keys().filter(func(id: int) -> bool: return id != first)[0]
	check(flameo.piece_ignited(flameo.board.garbage[first]) and not flameo.piece_ignited(flameo.board.garbage[second]), "Drop, ignite, drop: the second piece starts unignited")
	# Burn damage: 1 per tick while an ignited piece remains, none once only unignited garbage is left.
	var hp: int = flameo.party[0].hp
	flameo.status_tick = Battle.STEP
	flameo.advance(false, false)
	check(flameo.party[0].hp == hp - 1, "Ignited garbage burns for 1 per tick, however many pieces are lit")
	flameo.board._convert(first, true)
	for i in 600:
		if not flameo.board.garbage.has(first):
			break
		flameo.board.advance(Battle.STEP, 0.0)
	hp = flameo.party[0].hp
	flameo.status_tick = Battle.STEP
	flameo.advance(false, false)
	check(not flameo.board.garbage.has(first) and flameo.board.garbage.has(second) and not flameo.garbage_ignited() and flameo.party[0].hp == hp, "Once the ignited piece clears, later unignited garbage neither burns nor glows")
	# Re-igniting refreshes the duration and lights the pieces now on the board.
	flameo.effects["Garbage burn"] = flameo.time + 5.0
	flameo.enemies[0].attack = ["Ignite", 9, "garbage_burn"]
	flameo._attack(flameo.enemies[0])
	check(flameo.piece_ignited(flameo.board.garbage[second]) and flameo.effects["Garbage burn"] > flameo.time + 59.0, "Igniting again lights new pieces and refreshes the duration")
	check(Game.ignite_glow(true, 0.1) == Game.ignite_glow(true, 0.6) and Game.ignite_glow(false, 0.25) != Game.ignite_glow(false, 0.75), "Reduce motion keeps a steady red glow; otherwise it pulses")


var made_games: Array = []


# Column 0 holds 3 / 0 0 0 / 3 (bottom to top) and (1, 9) holds a 3: clearing the 0s leaves the top 3
# hovering over a gap that the player can fill by swapping the side 3 in.
func _gap_board(board: RefCounted) -> void:
	for row: Array in board.grid:
		row.fill(null)
	for x in Board.COLS:
		board.grid[Board.PLAYABLE][x] = board._block(x % 5 + 1)
	board.grid[10][0] = board._block(3)
	for y in [7, 8, 9]:
		board.grid[y][0] = board._block(0)
	board.grid[6][0] = board._block(3)
	board.grid[10][1] = board._block(4)
	board.grid[9][1] = board._block(3)


# Clears the 0s, swaps the side 3 into the gap `delay` steps after the clear ends (-1: never), and
# returns [clear depths, finished chains].
func _gap_chain(board: RefCounted, delay: int, swap_top := false) -> Array:
	var depths := []
	var ends := []
	board.cleared.connect(func(_groups: Array, _counts: Array, depth: int) -> void: depths.append(depth))
	board.chain_ended.connect(func(finished: int) -> void: ends.append(finished))
	board.claim_matches()
	var since := -1
	for i in 240:
		board.advance(Battle.STEP, 0)
		if since < 0 and board.waves.is_empty() and depths.size() == 1:
			since = 0
		elif since >= 0:
			since += 1
		if delay >= 0 and since == delay:
			board.cursor = Vector2i(0, 9)
			check(board.swap(), "The side block can be swapped into the gap (delay %d)" % delay)
			if swap_top:
				check(board.grid[9][0].get("chain", false) == false, "A swapped-in block is not chainable itself")
	return [depths, ends]


func _chainable_swap() -> void:
	# The user's case: clear, swap into the gap, the hovering block lands on it and matches = chain 2,
	# whether the swap happens at once or late enough that the swapped block is still sliding on landing.
	var late := []
	for delay in range(0, 14):
		var board := empty_board()
		_gap_board(board)
		var result := _gap_chain(board, delay, delay == 0)
		if result != [[1, 2], [2]]:
			late.append([delay, result])
	check(late.is_empty(), "Clear, swap into the gap, then the falling block matches: chain 2 at every swap timing: %s" % [late])
	# Without the clear first, the same final match is an ordinary match, not a chain.
	var board := empty_board()
	_gap_board(board)
	board.grid[7][0] = null
	board.grid[8][0] = null
	board.grid[9][0] = null
	board.grid[6][0] = null
	board.grid[8][0] = board._block(3)
	var depths := []
	var ends := []
	board.cleared.connect(func(_groups: Array, _counts: Array, depth: int) -> void: depths.append(depth))
	board.chain_ended.connect(func(finished: int) -> void: ends.append(finished))
	board.cursor = Vector2i(0, 9)
	check(board.swap(), "Swap the side block under a resting stack")
	_steps(board, 120)
	check(depths == [1] and ends == [1], "An ordinary match with no chainable blocks is not a chain: %s %s" % [depths, ends])
	# A chainable block that lands without matching loses the mark once its neighbours settle.
	board = empty_board()
	_gap_board(board)
	board.grid[9][1] = board._block(5)
	var result := _gap_chain(board, -1)
	check(result == [[1], [1]] and board.grid[9][0] != null and not board.grid[9][0].has("chain"), "A chainable block that lands without a match stops being chainable and the chain ends")
	# The mark doesn't linger past the grace window even if something nearby keeps moving.
	board = empty_board()
	_floor(board)
	var lone: Dictionary = board._block(2)
	lone.chain = true
	board.grid[10][3] = lone
	var mover: Dictionary = board._block(4)
	board.grid[10][4] = mover
	for i in 40:
		mover.motion = 0.09
		board.advance(Battle.STEP, 0)
	check(not lone.has("chain"), "A landed chainable block keeps its mark for at most CHAIN_GRACE")
	# Swapping a chainable block clears its mark.
	board = empty_board()
	_floor(board)
	var marked: Dictionary = board._block(2)
	marked.chain = true
	board.grid[10][3] = marked
	board.cursor = Vector2i(3, 10)
	board.swap()
	check(not marked.has("chain"), "Swapping a chainable block clears its mark")
	# In battle, the late-swap chain is one chain of two waves at depth 2, so rewards, chain garbage
	# and mana all use chain 2.
	var battle := Battle.new(["golem"], [Battle.character(0, 3)], 3, 8)
	battle.enemies[0].charge = -9999.0
	_gap_board(battle.board)
	var seen := []
	var watch := func(_groups: Array, _counts: Array, _depth: int) -> void: seen.append([battle.chain_waves, battle.chain_depth])
	battle.board.cleared.connect(watch)
	var finished := []
	battle.board.chain_ended.connect(func(chain: int) -> void: finished.append(chain))
	battle.board.claim_matches()
	var since := -1
	for i in 240:
		battle.advance(false, false)
		if since < 0 and battle.board.waves.is_empty() and seen.size() == 1:
			since = 0
		elif since >= 0:
			since += 1
		if since == 10:
			battle.board.cursor = Vector2i(0, 9)
			battle.board.swap()
	battle.board.cleared.disconnect(watch)
	check(seen == [[1, 1], [2, 2]] and finished == [2], "Battle counts the late-swap chain as two waves at chain 2: %s %s" % [seen, finished])


# A quiet board on the given difficulty, ready to rise.
func _rise_battle(mode: int) -> Battle:
	var battle := Battle.new(["golem"], [Battle.character(0, mode)], mode, 5)
	battle.enemies[0].charge = -9999.0
	battle.board.rise = 0.1
	return battle


# Steps until a row arrives (or the limit), returning how many steps it took.
func _steps_to_row(battle: Battle, fast_steps: int, limit := 4000) -> int:
	var start: int = battle.raised
	for i in limit:
		battle.advance(i < fast_steps, false)
		if battle.raised > start:
			return i + 1
	return -1


# Mana for one plain match of `count` blocks of colour 0 by a fresh hero on this tier.
func _fresh_match_mana(mode: int, count: int, extra_mana_stat := 0) -> int:
	var battle := Battle.new(["golem"], [Battle.character(0, mode)], mode, 5)
	battle.party[0].stats[3] += extra_mana_stat
	battle.resources[0] = [0, 0, 0, 0, 0, 0]
	battle.chain_waves = 1
	battle.chain_blocks = count
	battle.chain_counts = [count, 0, 0, 0, 0, 0]
	battle._on_chain_end(1)
	return battle.resources[0][0]


func _mana_stat_scaled() -> void:
	var got := []
	for mode in Data.DIFFICULTIES.size():
		got.append([_fresh_match_mana(mode, 3), _fresh_match_mana(mode, 4), _fresh_match_mana(mode, 5), _fresh_match_mana(mode, 6)])
	print("Fresh Wizard mana per 3/4/5/6 match by tier: %s" % [got])
	check(got == [[3, 6, 7, 8], [3, 6, 7, 8], [2, 5, 6, 7], [1, 4, 5, 6], [1, 4, 5, 6]], "A fresh Wizard's extra match mana comes only from the tier-scaled Mana stat: %s" % [got])
	check(_fresh_match_mana(3, 3, 5) == 2, "Raising Mana to 15 adds +1 per match")


func _potion_icons() -> void:
	var Icons = load("res://potion_icons.gd")
	var Game = load("res://game.gd")
	var looks := {}
	var wrong := []
	for id: String in Data.POTIONS:
		var effect: Dictionary = Data.POTIONS[id][3]
		var kind: String = Icons.kind(id)
		var expected := "health" if effect.has("heal") else ("mana" if effect.has("mana") else ("time" if effect.has("slow") else ("shrink" if effect.has("shrink") else "armor")))
		if kind != expected or not id.contains(kind) or not Icons.KINDS.has(kind):
			wrong.append(id)
		looks[[kind, Icons.shape(id)]] = id
	check(wrong.is_empty(), "Each potion's icon kind comes from its real effect: %s" % [wrong])
	check(looks.size() == Data.POTIONS.size(), "All %d potions have a distinct icon (kind x bottle shape)" % Data.POTIONS.size())
	var placed := true
	for i in Data.MAX_POTIONS:
		var button: Rect2 = Game.potion_button_rect(i)
		var icon: Rect2 = Game.potion_icon_rect(button)
		placed = placed and button.encloses(icon) and icon.position.x >= button.position.x + 28.0
	check(placed, "Battle potion icons sit inside their buttons, clear of the Z/X/C hotkey")
	var game = Game.new()
	game.route = Route.new(4, 3)
	game.steps = [{"kind": "potion", "id": "rare_mana_potion"}]
	game._next_step()
	check(game.reward_potion == "rare_mana_potion" and game.reward_text.contains("Rare Mana Potion"), "A found potion is shown with its icon on the victory screen")
	game.route.potions = ["health_potion", "mana_potion", "time_potion"]
	game.steps = [{"kind": "potion", "id": "heroic_armor_potion"}]
	game._next_step()
	check(game.steps.size() == 1 and game.reward_potion == "rare_mana_potion", "A full belt waits for the swap choice")
	game._swap_potion(1)
	check(game.reward_potion == "heroic_armor_potion" and game.route.potions[1] == "heroic_armor_potion", "Swapping in a potion shows the new potion's icon")
	game.steps = [{"kind": "potion", "id": "time_potion"}]
	game._swap_potion(-1)
	check(game.reward_potion == "", "Leaving a potion behind shows no potion icon")
	game.free()


func _fast_raise() -> void:
	var fast_steps := []
	var slow_steps := []
	for mode in Data.DIFFICULTIES.size():
		fast_steps.append(_steps_to_row(_rise_battle(mode), 1))
		slow_steps.append(_steps_to_row(_rise_battle(mode), 0))
	check(fast_steps.all(func(n: int) -> bool: return n > 0 and n == fast_steps[0]), "A Shift tap raises the next row equally fast on every difficulty: %s" % [fast_steps])
	check(fast_steps[0] == ceili(0.9 / (Battle.FAST_RISE * Battle.STEP)), "The fast raise runs at FAST_RISE, not scaled by difficulty")
	check(slow_steps[0] > slow_steps[3] and slow_steps.all(func(n: int) -> bool: return n > fast_steps[0] * 3), "Without Shift, easier tiers still rise slower: %s" % [slow_steps])
	# A single tap keeps going until the row is fully up, then stops.
	var battle := _rise_battle(1)
	battle.advance(true, false)
	check(battle.fast_locked, "Pressing Shift locks the fast raise")
	var rise_before: float = battle.board.rise
	battle.advance(false, false)
	check(battle.fast_locked and is_equal_approx(battle.board.rise - rise_before, Battle.FAST_RISE * Battle.STEP), "Releasing Shift mid-row keeps rising fast")
	_steps_to_row(battle, 0)
	check(not battle.fast_locked, "After a tap, the fast raise stops once the next row is fully visible")
	rise_before = battle.board.rise
	battle.advance(false, false)
	check(battle.board.rise - rise_before < Battle.FAST_RISE * Battle.STEP * 0.5, "The following row rises at normal speed")
	# Holding Shift keeps raising row after row.
	battle = _rise_battle(0)
	var rows_held := 0
	for i in fast_steps[0] * 3 + 20:
		battle.advance(true, false)
	rows_held = battle.raised
	check(rows_held >= 3 and battle.fast_locked, "Holding Shift keeps raising rows at the fast speed (%d rows)" % rows_held)
	# Slow effects don't slow the Shift raise either.
	battle = _rise_battle(3)
	battle.effects["Slow"] = battle.time + 99.0
	battle.spell_slow = 1.0
	check(_steps_to_row(battle, 1) == fast_steps[0], "Slow doesn't slow a Shift raise")
	battle = _rise_battle(0)
	battle.bonus = true
	battle.bonus_time = 99.0
	check(_steps_to_row(battle, 1) == fast_steps[0], "The bonus round uses the same fast raise")


func _targeting_game(pack: Array, active := 0):
	var game = load("res://game.gd").new()
	made_games.append(game)
	game.scene = "battle"
	game.battle = Battle.new(pack, [Battle.character(0, 3), Battle.character(1, 3)], 3, 11)
	game.battle.active = active
	game.battle.resources[0] = [9, 9, 9, 9, 9, 9]
	return game


func _hps(game) -> Array:
	return game.battle.enemies.map(func(e: Dictionary) -> int: return e.hp)


func _press(game, key: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.physical_keycode = key
	game._key(event)


func _ability_targeting() -> void:
	var Game = load("res://game.gd")
	var targeted := []
	for id: String in Data.SPELLS.keys() + Data.SKILLS.keys():
		if Battle.needs_target(id):
			targeted.append(id)
	check(targeted == ["fireball", "fireball-2", "slash", "slash-2", "concussion", "concussion-2", "shield-bash", "shield-bash-2"], "Only single-enemy abilities ask for a target: %s" % [targeted])
	var pack := ["golem", "golem", "golem"]
	# Choose target: the key enters targeting without spending, then the enemy number casts on it.
	var game = _targeting_game(pack)
	var before := _hps(game)
	_press(game, KEY_1)
	check(game.targeting == 0 and _hps(game) == before and game.battle.resources[0][0] == 9 and game.battle.cooldown_left(0) == 0.0, "Choose target: pressing Fireball with 3 enemies waits for a target and spends nothing")
	_press(game, KEY_3)
	var after := _hps(game)
	check(game.targeting == -1 and after[2] < before[2] and after[0] == before[0] and after[1] == before[1], "Pressing 3 casts Fireball on the third enemy only")
	check(game.battle.resources[0][0] == 6 and game.battle.cooldown_left(0) != 0.0, "Mana and cooldown are spent only when the cast happens")
	# Cancelling with the same ability key and with Esc.
	game = _targeting_game(["golem", "golem"])
	before = _hps(game)
	game.use_ability(0)
	game.use_ability(0)
	check(game.targeting == -1 and _hps(game) == before and game.battle.resources[0][0] == 9, "Using the same ability again cancels targeting without spending")
	_press(game, KEY_1)
	_press(game, KEY_ESCAPE)
	check(game.targeting == -1 and not game.paused and game.battle.resources[0][0] == 9 and _hps(game) == before, "Esc cancels targeting (without pausing) and spends nothing")
	_press(game, KEY_ESCAPE)
	check(game.paused, "Esc still pauses when not targeting")
	game.paused = false
	# Clicking an enemy while targeting casts on it; the board keeps running meanwhile.
	game.use_ability(0)
	var t: float = game.battle.time
	for i in 30:
		game.battle.advance(false, false)
	check(game.targeting == 0 and game.battle.time > t, "The battle keeps running while a target is being chosen")
	game.click_enemy(1)
	check(game.targeting == -1 and _hps(game)[1] < before[1] and _hps(game)[0] == before[0], "Clicking an enemy while targeting casts on it")
	# A single enemy, or an ability that doesn't hit one enemy, casts at once.
	game = _targeting_game(["golem"])
	before = _hps(game)
	game.use_ability(0)
	check(game.targeting == -1 and _hps(game)[0] < before[0], "With one enemy Fireball casts immediately")
	game = _targeting_game(pack)
	game.use_ability(1)
	check(game.targeting == -1 and game.battle.has_effect("Leaf Shield"), "Leaf Shield (self) casts immediately with several enemies")
	game = _targeting_game(pack, 1)
	game.battle.party[1].abilities = ["slash", "wild-strike"]
	game.use_ability(1)
	check(game.targeting == -1 and _hps(game).all(func(hp: int) -> bool: return hp < Data.ENEMIES.golem[1]), "Wild Strike hits all enemies without asking for a target")
	game = _targeting_game(pack, 1)
	game.battle.party[1].abilities = ["slash", "wild-strike"]
	before = _hps(game)
	_press(game, KEY_1)
	check(game.targeting == 0 and _hps(game) == before, "Warrior Slash also asks for a target")
	_press(game, KEY_2)
	check(_hps(game)[1] < before[1] and _hps(game)[0] == before[0] and _hps(game)[2] == before[2], "Pressing 2 slashes the second enemy")
	# A key past the enemy count with a different ability switches to that ability.
	game = _targeting_game(["golem", "golem"])
	game.battle.party[0].abilities = ["leaf-shield", "cleanse", "fireball"]
	game.battle.resources[0] = [9, 9, 9, 9, 9, 9]
	_press(game, KEY_3)
	check(game.targeting == 2, "Fireball in slot 3 waits for a target")
	_press(game, KEY_3)
	check(game.targeting == -1 and game.battle.resources[0][0] == 9, "Its own key (3, past the 2 enemies) cancels it")
	# First enemy and Lowest HP modes skip the badges.
	game = _targeting_game(pack)
	game.target_mode = 1
	game.battle.target = 2
	before = _hps(game)
	game.use_ability(0)
	check(game.targeting == -1 and _hps(game)[0] < before[0] and _hps(game)[2] == before[2], "First enemy mode casts on the first enemy at once")
	game = _targeting_game(pack)
	game.target_mode = 2
	game.battle.enemies[1].hp = 5
	game.battle.enemies[2].hp = 7
	before = _hps(game)
	game.use_ability(0)
	check(game.targeting == -1 and _hps(game)[1] < before[1] and _hps(game)[0] == before[0] and _hps(game)[2] == before[2], "Lowest HP mode casts on the weakest enemy")
	check(Battle.lowest_hp([{"hp": 4}, {"hp": 4}, {"hp": 9}]) == 0, "Lowest HP picks the first on ties")
	# Targeting ends if the fight is decided or only one enemy is left.
	game = _targeting_game(["golem", "golem"])
	game.use_ability(0)
	game.battle.enemies[1].hp = 0
	game._process(0.0)
	check(game.targeting == -1, "Targeting is dropped once only one enemy remains")
	# Badges sit beside portraits without covering portraits, bars, intents or the board.
	var overlaps := []
	for count in range(2, 7):
		for i in count:
			var badge: Rect2 = Game.target_badge_rect(i, count)
			if badge.intersects(Game.FIELD) or not Rect2(Vector2.ZERO, Game.VIEW).encloses(badge):
				overlaps.append([count, i, "board"])
			for j in count:
				if badge.intersects(Game.enemy_slot_rect(j, count)) or badge.intersects(Game.intent_rect(j, count)):
					overlaps.append([count, i, j])
	check(overlaps.is_empty(), "Target badges overlap nothing: %s" % [overlaps])
	# The option is saved with the other settings.
	game = Game.new()
	game.settings_path = "user://test-settings.cfg"
	game.target_mode = 2
	game.reduce_motion = true
	game.save_settings()
	var loaded = Game.new()
	loaded.settings_path = "user://test-settings.cfg"
	loaded.load_settings()
	check(loaded.target_mode == 2 and loaded.reduce_motion, "Targeting and reduce motion persist in settings")
	var fresh = Game.new()
	check(fresh.target_mode == 0, "Choose target is the default")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test-settings.cfg"))
	for node: Node in made_games + [game, loaded, fresh]:
		node.free()
	made_games.clear()


func _full_meter_glow() -> void:
	var Game = load("res://game.gd")
	var missing: Array = []
	for id: String in Data.SKILLS:
		if not Data.SKILL_METERS.has(id):
			missing.append(id)
	check(missing.is_empty(), "Every Warrior skill has a meter mapping: %s" % [missing])
	var battle := Battle.new(["golem"], [Battle.character(0, 3), Battle.character(1, 3)], 3, 4)
	battle.active = 1
	battle.resources[1] = [0, 0, 0, 0, 0, 0]
	check(battle.full_meters("slash").is_empty(), "No glow while the Power meter isn't full")
	battle.resources[1][2] = battle.meter_max(2) - 1
	check(battle.full_meters("slash").is_empty(), "One short of full still doesn't glow")
	battle.resources[1][2] = battle.meter_max(2)
	check(battle.full_meters("slash") == [2] and battle.full_meters("concussion").is_empty(), "A full Power meter makes Slash glow, but not Concussion")
	check(battle.full_meters("shield-bash") == [2] and battle.full_meters("riposte") == [2], "Multi-meter skills glow when any of their meters is full")
	battle.resources[1][5] = battle.meter_max(5)
	check(battle.full_meters("shield-bash-2") == [2, 5] and battle.full_meters("concussion") == [5], "Every full meter of a skill is reported")
	battle.resources[1][2] = 0
	check(battle.full_meters("slash").is_empty(), "The glow turns off as soon as the meter drops")
	battle.effects["Energize"] = battle.time + 30.0
	battle.energize_mult = 1.5
	check(battle.full_meters("concussion").is_empty(), "Energize raising the max un-fills the meter, so the glow stops")
	battle.active = 0
	battle.resources[1][5] = 99
	check(battle.full_meters("concussion").is_empty() and battle.full_meters("fireball").is_empty(), "No meter glow while the Wizard is active or for spells")
	check(Game.full_glow_strength(0.1, true) == Game.full_glow_strength(0.4, true) and Game.full_glow_strength(0.1, false) != Game.full_glow_strength(0.25, false), "Reduce motion keeps a steady glow; otherwise it pulses")
	check(Game.full_glow_color([2], 3.0, false) == load("res://art.gd").COLORS[2] and Game.full_glow_color([2, 5], 0.1, false) != Game.full_glow_color([2, 5], 0.9, false), "The glow uses the meter colour and cycles between several full meters")


static func _internal_match(colors: Dictionary) -> bool:
	for p: Vector2i in colors:
		for axis: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			if colors.get(p + axis, -1) == colors[p] and colors.get(p + axis * 2, -1) == colors[p]:
				return true
	return false


func _garbage_no_match() -> void:
	# Every piece size, many seeds: colours picked in reveal order never form 3 in a row inside the piece.
	var bad := 0
	var pieces := 0
	for seed_value in 200:
		var random := RandomNumberGenerator.new()
		random.seed = seed_value
		for width in range(1, Board.COLS + 1):
			for height in range(1, 5):
				var cells: Array = []
				for y in height:
					for x in width:
						cells.append(Vector2i(x, 8 + y))
				var colors := {}
				for p: Vector2i in Board.reveal_order(cells):
					colors[p] = Board.reveal_color(colors, p, random)
				pieces += 1
				if _internal_match(colors):
					bad += 1
	check(pieces == 6400 and bad == 0, "No revealed garbage piece has a ready-made match (%d pieces, %d bad)" % [pieces, bad])
	# The real board conversion uses those colours, keeps the reveal schedule and stays deterministic per seed.
	var runs: Array = []
	var real_bad := 0
	for seed_value in [3, 11]:
		var seen: Array = []
		for size: Vector2i in [Vector2i(8, 1), Vector2i(8, 3), Vector2i(3, 2), Vector2i(6, 4)]:
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_value
			var board := Board.new(rng)
			for y in Board.ROWS:
				for x in Board.COLS:
					board.grid[y][x] = null
			board.queued.clear()
			board.warn_time = 0.0
			board.add_garbage(size.x, size.y, "normal", "wolf")
			for i in 400:
				board.advance(Battle.STEP, 0.0)
			var id: int = board.garbage.keys()[0]
			var cells: Array = board.garbage[id].cells.duplicate()
			board._convert(id, true)
			var steps := 0
			while board.garbage.has(id) and steps < 2000:
				board.advance(Battle.STEP, 0.0)
				steps += 1
			var colors := {}
			for p: Vector2i in cells:
				colors[p] = board.grid[p.y][p.x].color
			if _internal_match(colors) or absi(steps - roundi((Board.GARBAGE_FLASH + cells.size() * Board.GARBAGE_REVEAL) / Battle.STEP)) > 2:
				real_bad += 1
			seen.append(colors.values())
		runs.append(seen)
	check(real_bad == 0, "Board-revealed garbage has no internal match and keeps its reveal timing")
	var again := RandomNumberGenerator.new()
	again.seed = 3
	var first := RandomNumberGenerator.new()
	first.seed = 3
	check(Board.reveal_color({}, Vector2i.ZERO, first) == Board.reveal_color({}, Vector2i.ZERO, again), "Reveal colours are deterministic per seed")


func _stone_crack() -> void:
	check(is_equal_approx(Board.GARBAGE_FLASH, 0.9) and is_equal_approx(Board.GARBAGE_REVEAL, 0.15), "Garbage flash and reveal timings are unchanged by the stone crack visuals")
	var board := empty_board()
	board.add_garbage(3, 2, "normal", "wolf")
	for i in 300:
		board.advance(Battle.STEP, 0.0)
	var id: int = board.garbage.keys()[0]
	var expected: Array = Board.reveal_order(board.garbage[id].cells)
	var game = load("res://game.gd").new()
	var revealed := []
	board.garbage_revealed.connect(func(cell: Vector2i, _kind: String) -> void: revealed.append(cell))
	board.garbage_revealed.connect(game._on_garbage_revealed)
	board._convert(id, true)
	var steps := 0
	while board.garbage.has(id) and steps < 600:
		board.advance(Battle.STEP, 0.0)
		steps += 1
	check(revealed == expected, "Each stone tile cracks once, in reveal order (bottom row right to left, then up)")
	check(game.shards.size() >= 1 and game.shards.back().cell == expected.back() and game.shards.back().kind == "normal", "Revealed cells start a shard effect for their stone")
	var reveal_steps := roundi((Board.GARBAGE_FLASH + expected.size() * Board.GARBAGE_REVEAL) / Battle.STEP)
	check(absi(steps - reveal_steps) <= 2, "The piece still finishes converting on the original schedule")
	for i in roundi(game.SHARD_TIME / Battle.STEP) + 1:
		game._age_effects(Battle.STEP)
	check(game.shards.is_empty(), "Stone shards expire after their short break-away")
	var tile: Rect2 = game.stone_rect(game.BOARD_POS, Vector2i(2, 5))
	check(tile.size.x == game.TILE - 4 and not tile.intersects(game.stone_rect(game.BOARD_POS, Vector2i(3, 5))), "Stone tiles are separate per cell with a visible seam")
	var Game = load("res://game.gd")
	var full := Rect2(Game.BOARD_POS + Vector2(Game.TILE, Game.TILE * 4), Vector2(3, 2) * Game.TILE - Vector2(4, 4))
	var seams: Array = Game.garbage_seams(full, Vector2i(3, 2), full)
	var gaps_ok := seams.size() == 3
	for k in 2:
		var x: float = seams[k][0].x
		gaps_ok = gaps_ok and is_equal_approx(x, game.stone_rect(game.BOARD_POS, Vector2i(1 + k, 4)).end.x + 2.0) and is_equal_approx(x + 2.0, game.stone_rect(game.BOARD_POS, Vector2i(2 + k, 4)).position.x)
	gaps_ok = gaps_ok and is_equal_approx(seams[2][0].y, game.stone_rect(game.BOARD_POS, Vector2i(1, 4)).end.y + 2.0)
	check(gaps_ok, "A flashing 3x2 piece shows 2 vertical and 1 horizontal seam, centred in the gaps between its blocks")
	var clipped := Rect2(full.position + Vector2(0, Game.TILE), full.size - Vector2(0, Game.TILE))
	check(Game.garbage_seams(full, Vector2i(3, 2), clipped).size() == 2 and Game.garbage_seams(full, Vector2i(1, 1), full).is_empty(), "Seams outside the visible part are skipped, and a 1x1 piece has none")
	game.free()


func _gear_icons() -> void:
	var Icons = load("res://gear_icons.gd")
	var looks := {}
	var invalid := []
	for id: String in Data.EQUIPMENT:
		var spec: Array = Icons.ICONS.get(id, [])
		if spec.size() != 3 or spec[0] not in Icons.BASES or spec[1] not in Icons.DETAILS:
			invalid.append(id)
		else:
			looks[str(spec)] = id
	check(Data.EQUIPMENT.size() == 62 and invalid.is_empty() and Icons.ICONS.size() == Data.EQUIPMENT.size(), "Every one of the 62 items has a drawn icon %s" % [invalid])
	check(looks.size() == Data.EQUIPMENT.size(), "No two items share the same icon")


func _xp_bar() -> void:
	var Game = load("res://game.gd")
	var route := Route.new(12, 3)
	route.recruit()
	route.party[0].xp = 14
	route.party[1].level = 2
	route.party[1].xp = 6
	var entries := [{"hero": 0, "level": 1, "xp": 14, "gained": 42}, {"hero": 1, "level": 2, "xp": 6, "gained": 42}]
	route.award(42)
	for entry: Dictionary in entries:
		var done: Dictionary = Game.xp_state(entry, 1.0)
		var hero: Dictionary = route.party[entry.hero]
		check(done.level == hero.level and is_equal_approx(done.xp, hero.xp), "The XP bar ends on the hero's real level and XP (hero %d)" % entry.hero)
		var previous: Dictionary = Game.xp_state(entry, 0.0)
		var wraps := 0
		var steady := true
		for k in range(1, 201):
			var state: Dictionary = Game.xp_state(entry, k / 200.0)
			steady = steady and state.bars >= previous.bars and state.level >= previous.level
			if state.level > previous.level:
				wraps += 1
				steady = steady and state.fill < previous.fill
			previous = state
		check(steady and wraps == done.ups and wraps == hero.level - entry.level, "The bar fills steadily and resets once per level-up (hero %d, %d wraps)" % [entry.hero, wraps])
	check(Game.xp_state(entries[0], 1.0).ups == 2 and is_equal_approx(Game.xp_state(entries[0], 0.0).fill, 0.7), "Two level-ups wrap the bar twice from where the hero started")


func _move_fx() -> void:
	var Fx = load("res://enemy_fx.gd")
	var Game = load("res://game.gd")
	var missing := []
	var count := 0
	for id: String in Data.ENEMIES:
		for attack: Array in Data.ENEMIES[id][6]:
			count += 1
			var spec: Array = Fx.move(id, attack[0])
			if spec.is_empty() or spec[0] not in Fx.STYLES:
				missing.append("%s/%s" % [id, attack[0]])
	check(Data.ENEMIES.size() == 49 and count == 90 and missing.is_empty(), "All 90 moves of the 49 enemies have a themed animation %s" % [missing])
	var statuses := []
	var source := FileAccess.get_file_as_string("res://battle.gd")
	var pattern := RegEx.create_from_string("_(?:status|debuff)\\(\"([^\"]+)\"")
	for found in pattern.search_all(source):
		statuses.append(found.get_string(1))
	for gear: String in Data.EQUIPMENT:
		# Instant gear abilities (the Sawtooth Helm's Saw) aren't statuses.
		if Data.EQUIPMENT[gear].has("active") and Data.EQUIPMENT[gear].active.duration > 0.0:
			statuses.append(Data.EQUIPMENT[gear].active.name)
	var unanimated := statuses.filter(func(name: String) -> bool: return Fx.LASTING.get(name, "") not in Fx.LOOKS)
	check(statuses.size() >= 15 and unanimated.is_empty(), "Every timed status has a lasting animation %s" % [unanimated])

	var battle := Battle.new(["wolf", "bat"], [Battle.character(0, 3)], 3, 5)
	var moves := []
	battle.enemy_moved.connect(func(focus: int, total: int, enemy_id: String, move: String) -> void: moves.append([focus, total, enemy_id, move]))
	var wolf: Dictionary = battle.enemies[0]
	wolf.attack = Data.ENEMIES.wolf[6][0]
	wolf.charge = wolf.attack[1] - Battle.STEP * 0.5
	battle.enemies[1].charge = -999.0
	var hp: int = battle.party[0].hp
	battle.advance(false, false)
	check(moves == [[0, 2, "wolf", "Bite"]] and battle.party[0].hp == hp - 2, "Wolf Bite reports its move for the animation and still deals its damage")
	var game = Game.new()
	game.battle = battle
	battle.effects["Leaf Shield"] = battle.time + 0.5
	check(game.lasting_looks().map(func(entry: Array) -> String: return entry[0]) == ["leaves"], "Leaf Shield's orbiting leaves show while it is active")
	battle.time += 0.6
	check(game.lasting_looks().is_empty(), "Lasting animations end when their effect ends")
	battle.bind = 2
	battle.webs = 1
	check(game.lasting_looks().map(func(entry: Array) -> String: return entry[0]) == ["bound", "webbed"], "Bind and webs show a lasting animation")
	game.free()
	var armadillo := Battle.new(["armadillo"], [Battle.character(0, 3)], 3, 5)
	var curled: Dictionary = armadillo.enemies[0]
	curled.attack = Data.ENEMIES.armadillo[6][0]
	curled.charge = curled.attack[1]
	armadillo.advance(false, false)
	check(Game.enemy_looks(curled, armadillo.time) == ["armor"] and Game.enemy_looks(curled, armadillo.time + 21.0).is_empty(), "Curl armor animates around the Armadillo until it wears off")


func _ability_fx() -> void:
	var Fx = load("res://ability_fx.gd")
	var Game = load("res://game.gd")
	var ids := Data.SPELLS.keys() + Data.SKILLS.keys()
	check(ids.all(func(id: String) -> bool: return Fx.KINDS.has(Fx.base(id)) and Fx.LIFE.has(Fx.base(id)) and Fx.TINTS.has(Fx.base(id))), "Every Wizard spell and Warrior skill has a ready animation tint and a use effect")
	var battle := Battle.new(["bat", "bat"], [Battle.character(0, 3)], 3, 9)
	var used := []
	battle.ability_used.connect(func(id: String, focus: int, count: int) -> void: used.append([id, focus, count]))
	battle.target = 1
	check(not battle.cast(0) and used.is_empty(), "No use effect when a spell can't be cast")
	battle.resources[0] = [9, 9, 9, 9, 9, 9]
	var hp: int = battle.enemies[1].hp
	check(battle.cast(0) and used == [["fireball", 1, 2]] and battle.enemies[1].hp == hp - 3, "Casting reports the ability and its target without changing the hit")
	var hero := Vector2(498, 227)
	var target := Vector2(1040, 230)
	check(Fx.travel_point(hero, target, 0.0, false) == hero and Fx.travel_point(hero, target, Fx.IMPACT, false).is_equal_approx(target) and Fx.travel_point(hero, target, 0.3, false).y < hero.y, "Fireball launches from the hero and arcs into its target")
	check(Fx.travel_point(hero, target, 0.1, true) == target, "Reduce motion skips the flight and only flashes the target")
	var previous := Rect2()
	for count in [1, 6, 8]:
		for slot in count:
			var rect: Rect2 = Game.ability_rect(slot, count)
			var clear: bool = Game.hero_panel_rect(count, 1).encloses(rect) and rect.end.x < 445.0 and not rect.intersects(Game.FIELD) and rect.end.y < 690.0
			check(clear and rect.size.x >= 200.0 and rect.size.y >= 54.0 and (slot == 0 or not rect.intersects(previous)), "Ability box %d/%d is larger and clear of the panel edge, mana, the board and its neighbours" % [slot + 1, count])
			previous = rect


func _battle_layout() -> void:
	var Game = load("res://game.gd")
	# The camera fits the hero panel, board, enemy panel and bottom bar into any window with a little
	# padding, and wide windows spread the side panels so they reach (nearly) both edges.
	var problems := []
	for window: Vector2 in [Vector2(1280, 850), Vector2(1024, 768), Vector2(1440, 900), Vector2(1920, 1080), Vector2(2560, 1080), Vector2(800, 1200)]:
		var camera: Dictionary = Game.battle_camera(window)
		Game.SPREAD = camera.spread
		var hero: Rect2 = Game.hero_panel_rect(8, 2)
		var enemies: Rect2 = Game.enemy_panel_rect(6, false)
		var bar: Rect2 = Game.bottom_panel_rect()
		var frame: Rect2 = Game.FIELD.grow(Game.BOARD_FRAME + 2.0)
		var to_screen := func(x: float) -> float: return x * camera.scale + camera.origin.x
		var pad: float = Game.BATTLE_PAD * camera.scale
		var top: float = Game.incoming_rect({"width": 6, "height": 1}, Game.FIELD.position.x).position.y * camera.scale + camera.origin.y
		var bottom: float = bar.end.y * camera.scale + camera.origin.y
		if absf(to_screen.call(hero.position.x) - pad) > 1.0 or absf(to_screen.call(enemies.end.x) - (window.x - pad)) > 1.0:
			problems.append([window, "width"])
		if top < 0.0 or bottom > window.y + 0.5:
			problems.append([window, "height"])
		if absf(bar.position.x - hero.position.x) > 0.5 or absf(bar.end.x - enemies.end.x) > 0.5:
			problems.append([window, "bar span"])
		if (hero.intersects(frame) or enemies.intersects(frame) or not bar.encloses(Game.pause_button_rect()) or not bar.encloses(Game.raise_button_rect())
				or Game.potion_button_rect(5, 6).intersects(Game.pause_button_rect()) or Game.gear_button_rect(2).intersects(Game.raise_button_rect()) or not bar.encloses(Game.gear_button_rect(2))):
			problems.append([window, "overlap"])
	Game.SPREAD = 0.0
	check(problems.is_empty(), "The battle fills each window's width and the bar spans only the panels and board: %s" % [problems])
	# Raise stack and Pause only get buttons on touch screens; Hint never does (Shift, Esc and H still work).
	var game = Game.new()
	made_games.append(game)
	game.touch_override = false
	check(game.bar_buttons().is_empty(), "A keyboard view shows no Raise stack, Hint or Pause button")
	game.touch_override = true
	check(game.bar_buttons() == ["Raise stack", "Pause"], "A touch view shows Raise stack and Pause, still no Hint")


func _landing_shake() -> void:
	var landings := []
	var board := empty_board()
	_floor(board)
	board.garbage_landed.connect(func(id: int, cells: int) -> void: landings.append(cells))
	board.add_garbage(6, 2, "normal", "wolf")
	_steps(board, 120)
	check(landings == [12], "A falling garbage piece reports one landing with its size")
	landings.clear()
	board.grid[2][7] = board._block(0)
	_steps(board, 120)
	check(board.grid[Board.PLAYABLE - 1][7] != null and landings.is_empty(), "A falling block landing does not shake the board")
	board = empty_board()
	for y in range(2, Board.PLAYABLE + 1):
		for x in Board.COLS:
			board.grid[y][x] = board._block((x + y * 2 + (y % 2) * 3) % 6)
	board.garbage_landed.connect(func(id: int, cells: int) -> void: landings.append(cells))
	board.warn_time = 0.0
	board.add_garbage(8, 4, "normal", "wolf")
	_steps(board, 4)
	check(board.overflow_rows() == 2 and landings == [32], "Garbage dropping onto a high stack lands with rows above the ceiling and shakes")
	landings.clear()
	for y in range(2, 5):
		for x in Board.COLS:
			board.grid[y][x] = null
	var entered := 0
	for i in 120:
		var before: int = board.overflow_rows()
		_steps(board, 1)
		if board.overflow_rows() < before and landings.is_empty():
			entered += 1
	check(entered == 2 and landings == [32], "Hidden overflow rows entering do not shake; only the final landing does")
	var Game = load("res://game.gd")
	var game = Game.new()
	game._on_garbage_landed(0, 4)
	var small: float = game.shake_power
	check(small > 0.0 and game.shake_time == 0.0 and Game.shake_offset(0.0, small) > 0.0, "A garbage landing starts the shake with a downward jolt")
	check(Game.shake_offset(Game.SHAKE_TIME, small) == 0.0, "The shake settles within SHAKE_TIME")
	game._on_garbage_landed(0, 24)
	check(game.shake_power > small, "Bigger garbage shakes harder")
	for i in 6:
		game._on_garbage_landed(0, 48)
	check(game.shake_power == Game.SHAKE_MAX, "Several landings together don't stack past SHAKE_MAX")
	game.render_origin = Vector2(40, 295)
	game.render_scale = 0.75
	var board_xf: Transform2D = game.board_transform(6.0)
	var hud_xf: Transform2D = game._screen_transform()
	check(board_xf * Game.FIELD.position == hud_xf * (Game.FIELD.position + Vector2(0, 6)) and hud_xf * Vector2(445, 349) == Vector2(40, 295) + Vector2(445, 349) * 0.75, "The shaking board stays in the same letterboxed layout as the mana HUD at any window size")
	game.free()


func _physics() -> void:
	_ability_fx()
	_move_fx()
	_xp_bar()
	_gear_icons()
	_resource_meters()
	_stone_crack()
	_garbage_no_match()
	_full_meter_glow()
	_ability_targeting()
	_fallen_enemies()
	_fast_raise()
	_chainable_swap()
	_xp_curve()
	_weapon_meters()
	_chomp_zone()
	_swipe_line()
	_armor_minimum()
	_chart_enemies()
	_chart_groups()
	_chart_items()
	_crystal_bats()
	_battle_backdrop()
	_map_ground()
	_title_screen()
	_boss_emblems()
	_service_adjacency()
	_blacksmith_all_heroes()
	_bonfire_flow()
	_defeat_screen()
	_event_pool()
	_event_plant()
	_event_merchant()
	_event_sandworms()
	_event_soldiers()
	_event_bomb()
	_event_layout()
	_event_obelisk()
	_event_statue()
	_event_skull()
	_event_raccoon()
	_event_witches()
	_event_sisters()
	_trinket_limit()
	_paper_doll()
	_biome_titles()
	_map_hover()
	_snes_shop()
	_shop_potions()
	_shrine_backdrop()
	_victory_lineup()
	_stat_details()
	_end_wall_pixels()
	_esc_pause()
	_reward_repeats()
	_learn_icons()
	_potion_icons()
	_mana_stat_scaled()
	_ignite_glow()
	_pause_fit()
	_enemy_intent()
	_gear_compare()
	_text_glyphs()
	_difficulty_tiers()
	_incoming_garbage()
	_battle_layout()
	_landing_shake()
	var hang_steps := roundi(Board.HANG_TIME / Battle.STEP)
	var board := empty_board()
	_floor(board)
	var block: Dictionary = board._block(0)
	board.grid[5][3] = block
	_steps(board, hang_steps)
	check(board.grid[5][3] == block and block.has("hang"), "An unsupported block hovers for the hang time")
	_steps(board, 1)
	check(board.grid[6][3] == block and block.has("fall"), "After hovering it falls one cell per frame")
	_steps(board, 4)
	check(board.grid[10][3] == block and block.has("land") and not block.has("fall"), "It lands four frames later with a bounce")
	_steps(board, roundi(Board.LAND_TIME / Battle.STEP) + 1)
	check(not block.has("land"), "The landing bounce ends")

	board = empty_board()
	_floor(board)
	for x in 3:
		board.grid[10][x] = board._block(1)
	var rider: Dictionary = board._block(2)
	var top: Dictionary = board._block(3)
	board.grid[9][1] = rider
	board.grid[8][1] = top
	_steps(board, 1)
	check(board.waves.size() == 1, "The match is claimed")
	_steps(board, roundi((Board.CLEAR_FLASH + 2 * Board.CLEAR_POP) / Battle.STEP))
	check(board.grid[9][1] == rider and board.grid[8][1] == top and not rider.has("hang"), "Blocks above a clear wait until it finishes")
	_steps(board, roundi(Board.CLEAR_POP / Battle.STEP) + 1)
	check(board.waves.is_empty() and rider.has("hang") and top.has("hang") and rider.has("chain"), "Then the stack hovers together and is chain-eligible")
	_steps(board, hang_steps + 1)
	check(board.grid[10][1] == rider and board.grid[9][1] == top, "The stack drops together")

	board = empty_board()
	_floor(board)
	var tower := []
	for y in [6, 5, 4]:
		tower.append(board._block(y % 5))
		board.grid[y][2] = tower.back()
	_steps(board, hang_steps + 1)
	var rows := func() -> Array: return tower.map(func(entry: Dictionary) -> int: return range(Board.ROWS).filter(func(y: int) -> bool: return board.grid[y][2] == entry)[0])
	check(rows.call() == [7, 6, 5] and tower.all(func(entry: Dictionary) -> bool: return entry.has("fall")), "A stack over a tall gap starts falling as one column")
	_steps(board, 2)
	check(rows.call() == [9, 8, 7] and tower.all(func(entry: Dictionary) -> bool: return entry.has("fall")), "Blocks ride the falling block below without a second hang")
	_steps(board, 1)
	check(rows.call() == [10, 9, 8] and tower.all(func(entry: Dictionary) -> bool: return entry.has("land")), "The whole column lands on the same frame")

	board = empty_board()
	_floor(board)
	for x in 3:
		board.grid[10][x] = board._block(0)
	var piece_cells := []
	for x in 4:
		piece_cells.append(Vector2i(x, 9))
		board.grid[9][x] = {"id": 200, "piece": 200}
	board.garbage[200] = {"kind": "normal", "source": "wolf", "cells": piece_cells, "hits": 1}
	_steps(board, 1)
	check(board.waves.size() == 1 and board.garbage[200].has("converting") and board.garbage[200].converting.index == 0, "Adjacent garbage starts flashing on the frame the match is claimed")
	_steps(board, roundi(Board.GARBAGE_FLASH / Battle.STEP) - 1)
	check(board.grid[9].slice(0, 4).all(func(entry: Variant) -> bool: return entry != null and entry.has("piece")), "Flashing garbage keeps its place over the clearing match")
	_steps(board, 1)
	var revealed := func() -> int: return board.grid[9].slice(0, 4).filter(func(entry: Variant) -> bool: return entry != null and entry.has("pending")).size()
	check(revealed.call() == 1 and board.grid[9][3].has("pending"), "Garbage reveals its first block after the flash, at the right end")
	_steps(board, roundi(Board.GARBAGE_REVEAL / Battle.STEP))
	check(revealed.call() == 2, "Then one block at a time")
	_steps(board, roundi(2 * Board.GARBAGE_REVEAL / Battle.STEP))
	check(revealed.call() == 4 and board.garbage.has(200), "Revealed blocks hold position until the whole piece converts")
	_steps(board, roundi(Board.GARBAGE_REVEAL / Battle.STEP) + 1)
	check(not board.garbage.has(200) and board.grid[9][0] != null and board.grid[9][0].has("hang") and board.grid[9][0].has("chain"), "Converted blocks then hover as chain-eligible blocks")
	check(board.grid[9][0].hang > Board.GARBAGE_HANG - 2 * Battle.STEP and Board.GARBAGE_HANG > Board.HANG_TIME, "Converted garbage hangs longer than a normal block")
	var two_rows := []
	for y in [7, 8]:
		for x in range(2, 5):
			two_rows.append(Vector2i(x, y))
	check(Board.reveal_order(two_rows) == [Vector2i(4, 8), Vector2i(3, 8), Vector2i(2, 8), Vector2i(4, 7), Vector2i(3, 7), Vector2i(2, 7)], "Garbage reveals right to left along the bottom row, then each row above")
	_steps(board, roundi(Board.GARBAGE_HANG / Battle.STEP) - 2)
	check(board.grid[9][0] != null and board.grid[10][0] == null, "Converted blocks still hang just before the garbage hang ends")
	_steps(board, 4)
	check(board.grid[10].slice(0, 4).all(func(entry: Variant) -> bool: return entry != null and entry.has("color")) and board.grid[9].slice(0, 4).all(func(entry: Variant) -> bool: return entry == null), "Converted blocks then fall into the gap")

	board = empty_board()
	_floor(board)
	for y in range(2, Board.PLAYABLE):
		for x in Board.COLS:
			board.grid[y][x] = board._block((x + y * 2) % 6)
	board.warn_time = 0.0
	board.add_garbage(8, 3, "normal", "wolf")
	board.queued[0].x = 0
	_steps(board, 3)
	var spilled: Dictionary = board.garbage.values()[0] if not board.garbage.is_empty() else {}
	check(board.queued.is_empty() and spilled.get("overflow", -1) == 1 and spilled.cells.size() == 16 and spilled.cells.all(func(p: Vector2i) -> bool: return p.y < 2), "Garbage that does not fit enters its bottom two rows and keeps one row above the ceiling")
	check(board.overflow_rows() == 1, "The board reports one overflowing row")
	board.add_garbage(4, 1, "normal", "bat")
	_steps(board, 1)
	check(board.blocked_rows == 1 and board.overflow_rows() == 2, "Garbage with no room at all counts as overflow without being dropped")
	for x in Board.COLS:
		board.grid[2][x] = null
	board.queued.clear()
	board.blocked_rows = 0
	_steps(board, hang_steps + 2)
	check(spilled.overflow == 0 and spilled.cells.size() == 24 and spilled.cells[0].y == 0 and spilled.cells.back().y == 2, "As the garbage falls its hidden row enters the board")

	board = empty_board()
	_floor(board)
	board.grid[10][0] = board._block(1)
	board.grid[10][1] = board._block(1)
	board.grid[9][3] = board._block(1)
	board.grid[10][3] = board._block(2)
	board.cursor = Vector2i(2, 9)
	check(board.swap(), "Swap a block out over a gap")
	_steps(board, 6)
	check(board.grid[9][2] != null and board.grid[9][2].has("hang"), "A block swapped over a gap hovers")
	var swapped: Dictionary = board.grid[9][2]
	_steps(board, hang_steps + 1)
	check(board.grid[10][2] == swapped and board.waves.size() == 1 and board.waves[0].depth == 1, "It drops into the gap and matches without a chain")


func _cells(count: int) -> Dictionary:
	var cells := {}
	for i in count:
		cells[Vector2i(i % 8, i / 8)] = true
	return cells


func _wave(battle: RefCounted, counts: Array, depth := 1) -> void:
	var total := 0
	for value: int in counts:
		total += value
	battle._on_clear([{"cells": _cells(total), "runs": []}], counts, depth)


func _systems() -> void:
	# Resources are awarded once at chain end from the accumulated counts, using the chain multiplier.
	var battle := Battle.new(["golem"], [Battle.character(0, 3)], 3, 5)
	for row: Array in battle.board.grid:
		row.fill(null)
	var board: RefCounted = battle.board
	for x in 4:
		board.grid[11][x] = board._block((x + 1) % 4)
	for x in 3:
		board.grid[10][x] = board._block(0)
	board.grid[9][0] = board._block(1)
	board.grid[9][1] = board._block(1)
	board.grid[9][3] = board._block(1)
	board.grid[10][3] = board._block(2)
	var mid_chain := []
	var mana: Array = battle.resources[0]
	board.cleared.connect(func(_groups: Array, _counts: Array, _depth: int) -> void: mid_chain.append(mana.duplicate()))
	board.cursor = Vector2i(2, 9)
	board.swap()
	for i in 180:
		battle.advance(false, false)
	check(mid_chain == [[0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0]], "No mana is granted mid-chain")
	check(battle.resources[0] == [6, 6, 0, 0, 0, 0], "A two-step chain grants count x chain for each color at chain end")
	battle.chain_waves = 0
	_wave(battle, [3, 0, 0, 0, 0, 0])
	battle._on_chain_end(1)
	check(battle.resources[0][0] == 7, "A lone match-3 grants exactly 1 mana")
	_wave(battle, [0, 0, 0, 4, 0, 0])
	battle._on_chain_end(1)
	check(battle.resources[0][3] == 4, "A single four-block match grants its block count")

	# Equipment slot rules mirror React equipItem.
	var wizard := Battle.character(0, 3)
	check(wizard.gear.weapon1.id == "gnarled-staff" and wizard.max_hp == 30, "Wizard starts with the Gnarled Staff")
	Battle.equip(wizard, "wand-of-fire")
	check(wizard.gear.weapon1.id == "wand-of-fire" and wizard.inventory[0].id == "gnarled-staff", "A one-hander replaces an equipped two-hander")
	Battle.equip(wizard, "wand-of-sun")
	Battle.equip(wizard, "wand-of-water")
	check(wizard.gear.weapon2.id == "wand-of-water" and wizard.inventory.size() == 2, "Third one-hander replaces the off hand")
	check(Battle.element_level(wizard, 0) == 5 and Battle.element_level(wizard, 1) == 5, "Wands add element power")
	Battle.equip(wizard, "gnarled-fire-staff")
	check(wizard.gear.weapon2 == null and wizard.inventory.size() == 4, "A two-hander clears both weapon slots")
	for id: String in ["ring-of-purity", "ring-of-potions", "mana-ring-of-3s"]:
		Battle.equip(wizard, id)
	check(wizard.gear.ring1.id == "ring-of-purity" and wizard.gear.ring2.id == "mana-ring-of-3s", "Rings fill both slots then replace the second")
	Battle.equip(wizard, "breastplate-of-vitality")
	check(wizard.max_hp == 45 and wizard.hp == 45, "Vitality gear raises max HP")
	Battle.unequip(wizard, "chest")
	check(wizard.max_hp == 30 and wizard.hp == 30, "Unequipping lowers max HP and clamps health")
	check(not Battle.can_equip(0, "fire-sword") and Battle.can_equip(1, "fire-sword") and not Battle.can_equip(1, "wand-of-fire"), "Character restrictions are enforced")

	# Spells use source formulas, costs, upgrades and cooldown timing.
	battle = Battle.new(["wolf"], [Battle.character(0, 3)], 3, 9)
	battle.resources[0] = [9, 9, 9, 9, 9, 9]
	check(battle.cast(0) and battle.enemies[0].hp == 7, "Fireball deals Fire level damage")
	check(absf(battle.cooldown_left(0) - 7.0 * 0.96) < 0.01, "Fireball cooldown is ceil(20 / Sun) reduced by Speed")
	check(battle.cast(1) and battle.cooldown_left(1) < 0.0 and battle.current_armor() == 3, "Leaf Shield grants Leaf armor and waits to start its cooldown")
	battle.effects["Leaf Shield"] = battle.time
	battle.advance(false, false)
	check(battle.cooldown_left(1) > 9.0, "Leaf Shield cooldown starts when the shield ends")
	var route := Route.new(4, 3)
	check(route.upgrade(0, "fireball") and route.party[0].abilities[0] == "fireball-2", "Bonfire upgrades a spell to level 2")
	battle = Battle.new(["golem"], route.party, 3, 9)
	battle.resources[0] = [9, 9, 9, 9, 9, 9]
	check(battle.cast(0) and battle.enemies[0].hp == 25 and battle.resources[0][0] == 5, "Fireball lv 2 costs 4/4 and deals 5")
	Battle.equip(route.party[0], "breastplate-of-mana-burning")
	check(battle.spell_cost("fireball") == {0: 2, 3: 2}, "Mana Burning halves spell costs")
	battle.status_tick = 0.0
	battle.advance(false, false)
	check(battle.resources[0][1] == 8, "Mana Burning drains mana over time")
	route.party[0].abilities = ["void-out-2"]
	battle = Battle.new(["golem"], route.party, 3, 9)
	battle.resources[0][5] = 9
	battle.board.cursor.y = 10
	var purple := 0
	for block: Variant in battle.board.grid[10]:
		if block.color == 5:
			purple += 1
	check(battle.cast(0) and battle.resources[0][5] == 9 - battle.spell_cost("void-out-2")[5] + purple * 2 and battle.board.grid[10].all(func(block: Variant) -> bool: return block == null), "Void Out lv 2 erases the row and refunds Moon mana")
	check(battle.board.chain == 0, "Void Out lv 2 has no combo bonus")

	# Warrior skills.
	battle = Battle.new(["golem"], [Battle.character(0, 3), Battle.character(1, 3)], 3, 9)
	battle.active = 1
	battle.resources[1] = [0, 0, 3, 0, 0, 0]
	check(battle.cast(0) and battle.enemies[0].hp == 22 and battle.resources[1][2] == 0, "Slash adds double Power and spends it")
	battle.party[1].abilities = ["shield-bash"]
	battle.resources[1] = [0, 2, 3, 0, 0, 0]
	check(battle.cast(0) and battle.enemies[0].hp == 15 and battle.resources[1][2] == 3, "Shield Bash adds Power and Shield and keeps Power")
	battle.party[1].abilities = ["riposte"]
	check(battle.cast(0) and battle.has_effect("Riposte") and battle.cooldown_left(0) < 0.0, "Riposte is a timed buff with deferred cooldown")
	battle.resources[1][4] = 2
	battle.resources[1][2] = 3
	battle.party[1].stats[2] = 0
	var before: int = battle.enemies[0].hp
	battle._player_damage(1, false, battle.enemies[0])
	check(before - battle.enemies[0].hp == 5 and battle.resources[1][4] == 0, "Counter adds Power while Riposte is active")

	# Potions, equipment passives and actives.
	battle = Battle.new(["golem"], [Battle.character(0, 3)], 3, 3, 1.0, {"potions": ["health_potion", "mana_potion", "armor_potion"]})
	Battle.equip(battle.party[0], "ring-of-potions")
	battle.party[0].hp = 5
	check(battle.use_potion(0) and battle.party[0].hp == 20 and battle.potions.size() == 2, "Health potion heals and Ring of Potions adds 5")
	check(battle.use_potion(0) and battle.mana_bonus == 5, "Mana potion boosts the next match")
	_wave(battle, [3, 0, 0, 0, 0, 0])
	battle._on_chain_end(1)
	check(battle.resources[0][0] == 6 and battle.mana_bonus == 0, "Mana potion bonus applies to one match")
	check(battle.use_potion(0) and battle.current_armor() == 5, "Armor potion grants temporary armor")
	battle = Battle.new(["wolf"], [Battle.character(0, 3)], 3, 3)
	Battle.equip(battle.party[0], "necklace-of-second-chances")
	battle._player_damage(99, true)
	check(battle.result.is_empty() and battle.party[0].hp == 3, "Necklace of Second Chances prevents one death")
	battle._player_damage(99, true)
	check(battle.result == "defeat", "Second chance works once per fight")
	battle = Battle.new(["golem"], [Battle.character(0, 3)], 3, 3)
	Battle.equip(battle.party[0], "breastplate-of-thorns")
	Battle.equip(battle.party[0], "spiked-helmet")
	battle.party[0].stats[2] = 0
	battle._player_damage(10, false, battle.enemies[0])
	check(battle.enemies[0].hp == 26, "Spiked Helmet doubles thorns")
	Battle.equip(battle.party[0], "frog-boots")
	check(battle.use_gear() and battle.has_effect("Leap") and battle.gear_wait() > 100.0, "Frog Boots Leap starts its cooldown")
	var hp: int = battle.party[0].hp
	battle._player_damage(10, false, battle.enemies[0])
	check(battle.party[0].hp == hp, "Leap dodges attacks")
	battle = Battle.new(["golem"], [Battle.character(0, 3)], 3, 3)
	_wave(battle, [0, 0, 5, 0, 0, 0])
	check(battle.enemies[0].hp == 29, "Gnarled Staff hits on a five-block combo")
	battle = Battle.new(["golem"], [Battle.character(0, 3), Battle.character(1, 3)], 3, 3)
	battle.active = 1
	_wave(battle, [4, 3, 3, 0, 0, 0])
	check(battle.enemies[0].hp == 28 and battle.party[1].gear.weapon1.progress == 0 and battle.party[1].gear.weapon1.meter == 0, "Rusty Sword's passive and its 10-block meter each strike for 1")

	# Route services, loot and save.
	route = Route.new(8, 3)
	for i in 20:
		var picks := route.roll_equipment(5)
		check(picks.size() == 3 and picks[0] != picks[1] and picks[1] != picks[2] and picks[0] != picks[2], "Equipment drops are unique")
		check(picks.all(func(id: String) -> bool: return Data.EQUIPMENT[id].only != "warrior" and Data.EQUIPMENT[id].price > 0), "Solo drops exclude warrior gear and starters")
	route.bless("strength")
	check(route.shrine_bonus()[1] == 15, "Shrine bonuses apply to stats")
	route.choose_event(Data.EVENTS[0], 0)
	check(route.gold == 200 and route.events[0].type == "damage_reduction", "Water Mirage first choice")
	battle = Battle.new(["golem"], route.party, 3, 3, 1.0, {"events": route.events, "shrine": route.shrine_bonus()})
	battle.strike(battle.enemies[0], 4)
	check(battle.enemies[0].hp == 27 and battle.stat(1) == 16, "Event damage reduction and shrine strength apply in battle")
	route.finish_fight(["golem"])
	check(route.events.is_empty() and route.shrines[0].fights == 2 and route.defeated == ["golem"], "Effects tick down after a victory")
	var levels := route.award(20)
	check(levels.size() == 1 and route.party[0].level == 2 and route.party[0].stats[3] == 12, "Level up grows stats")
	route.choose_level_color(0, 4)
	check(route.party[0].elements[4] == 4, "Level-up element choice")
	route.recruit()
	route.choose_level_color(1, 2)
	check(route.party[1].max_meters[2] == 7, "Warrior level choice raises the meter max")
	check(route.learn_options(0).size() == 3 and route.learn_options(1).size() == 3, "Learnable choices offer three abilities")
	route.potions = ["time_potion"]
	Battle.equip(route.party[0], "rabbits-foot")
	route.column = 3
	route.lane = 0
	Route.save_path = "user://regression.save"
	check(route.store() == OK, "Save v3")
	var restored: RefCounted = Route.restore()
	check(restored != null and restored.party[0].trinkets[0].id == "rabbits-foot" and restored.potions == ["time_potion"] and restored.shrines.size() == 1, "Save v3 restores gear, potions and shrines")
	Route.erase_save()

	# Bonus round.
	battle = Battle.new(["golem"], [Battle.character(0, 3)], 3, 3)
	battle.enemies[0].charge = -9999.0
	for y in Board.PLAYABLE:
		for x in Board.COLS:
			battle.board.grid[y][x] = null
	for y in range(0, Board.PLAYABLE):
		for x in Board.COLS:
			battle.board.grid[y][x] = battle.board._block((x + y * 2 + (y % 2) * 3) % 6)
	battle.board.garbage.clear()
	var squish_hp: int = battle.party[0].hp
	for i in 31:
		battle.advance(false, false)
	check(battle.squished() and battle.party[0].hp == squish_hp - 1, "A full stack squishes for 1 damage every 0.5s")
	battle.board.warn_time = 0.0
	battle.board.add_garbage(8, 2, "normal", "golem")
	battle.advance(false, false)
	battle.pressure = 0.0
	squish_hp = battle.party[0].hp
	for i in 19:
		battle.advance(false, false)
	check(battle.board.overflow_rows() == 2 and battle.party[0].hp == squish_hp - 1, "Two overflowing rows make squish damage 40% faster")
	check(battle.squish_time > 0.8, "Squish time accumulates while pressed against the ceiling")

	# Garbage already on the board that the rising stack pushes into the top row squishes too.
	battle = Battle.new(["golem"], [Battle.character(0, 3)], 3, 3)
	battle.enemies[0].charge = -9999.0
	battle.board.garbage.clear()
	for y in Board.PLAYABLE:
		for x in Board.COLS:
			battle.board.grid[y][x] = battle.board._block((x + y * 2 + (y % 2) * 3) % 6) if y >= 3 else null
	battle.board.add_garbage(8, 2, "normal", "golem")
	for i in 120:
		battle.advance(false, false)
	var risen := false
	for i in 600:
		if battle.squished():
			risen = true
			break
		battle.board.rise += 0.01
		battle.advance(false, false)
	var top_garbage := risen and range(Board.COLS).all(func(x: int) -> bool: return battle.board.grid[0][x] != null and battle.board.grid[0][x].has("piece"))
	check(top_garbage and battle.board.top_occupied() and battle.board.overflow_rows() == 0, "Rising pushes settled garbage into the top row and it counts as topped out")
	squish_hp = battle.party[0].hp
	for i in 31:
		battle.advance(false, false)
	check(battle.squished() and battle.party[0].hp == squish_hp - 1 and battle.squish_time > 0.4, "Garbage in the top row deals squish damage and drives the red pulse")
	var Game = load("res://game.gd")
	var block_rect := Rect2(0, 0, Game.TILE - 4.0, Game.TILE - 4.0)
	var garbage_rect := Rect2(0, 0, 8 * Game.TILE - 4.0, 2 * Game.TILE - 4.0)
	var squashed_block: Rect2 = Game._squash_top(block_rect, 0.84)
	var squashed_garbage: Rect2 = Game._squash_top(garbage_rect, 0.84)
	check(squashed_block.position.y > 6.0 and is_equal_approx(squashed_garbage.position.y, squashed_block.position.y) and squashed_garbage.end.y == garbage_rect.end.y, "Garbage squashes its top row by the same amount as blocks and keeps its bottom edge")
	check(Game._squash_top(garbage_rect, 0.0) == garbage_rect, "No squash when the stack is not pressed against the ceiling")

	# Garbage hanging or falling in from the top is not pressed against the ceiling (Armadillo's Curl).
	battle = Battle.new(["armadillo"], [Battle.character(0, 3)], 3, 3)
	var curl_hp: int = battle.party[0].hp
	battle.enemies[0].charge = battle.enemies[0].attack[1] - 0.02
	var spawned := false
	var spawn_squish := false
	var landed_at := -1
	for i in 90:
		battle.advance(false, false)
		if not battle.board.garbage.is_empty():
			spawned = true
			spawn_squish = spawn_squish or battle.squished()
			var curl_piece: Dictionary = battle.board.garbage.values()[0]
			if landed_at < 0 and curl_piece.cells[0].y > 0 and not curl_piece.has("fall") and not curl_piece.has("hang"):
				landed_at = i
	check(spawned and not spawn_squish and battle.squish_time == 0.0 and battle.party[0].hp == curl_hp, "Curl's garbage spawning at the top never squishes or flashes ceiling pressure")
	check(landed_at > 0 and battle.enemies[0].armor_until > battle.time, "Curl's garbage keeps dropping and lands while the Armadillo gains armor")
	battle = Battle.new(["golem"], [Battle.character(0, 3)], 3, 3)
	battle.enemies[0].charge = -9999.0
	battle.board.garbage.clear()
	for y in Board.PLAYABLE:
		for x in Board.COLS:
			battle.board.grid[y][x] = battle.board._block((x + y * 2 + (y % 2) * 3) % 6) if y >= 3 else null
	battle.board.warn_time = 0.0
	battle.board.add_garbage(8, 5, "normal", "golem")
	for i in 5:
		battle.advance(false, false)
	var overflow_piece: Dictionary = battle.board.garbage.values()[0]
	check(overflow_piece.overflow == 2 and battle.squished(), "Overflowing garbage resting on the stack squishes")
	for y in range(3, 6):
		for x in Board.COLS:
			battle.board.grid[y][x] = null
	var falling_squish := false
	var fell := false
	for i in 40:
		battle.advance(false, false)
		if overflow_piece.has("hang") or overflow_piece.has("fall"):
			fell = true
			falling_squish = falling_squish or battle.squished()
	check(fell and not falling_squish and overflow_piece.overflow == 0 and not battle.squished(), "Overflowing garbage does not squish while it falls into view")

	battle = Battle.new([], [Battle.character(0, 3)], 3, 3, 1.0, {"bonus": ["wolf", "trex"]})
	check(battle.bonus_total == 14.0 and battle.living().is_empty() and battle.board.queued.size() == 2, "Bonus round places trophies and sets 7s per foe")
	check(battle.board.queued[1].width == 8 and battle.board.queued[1].height == 3, "T-Rex trophy is 8x3 garbage")
	check(battle.board.queued.map(func(entry: Dictionary) -> String: return entry.source) == ["wolf", "trex"], "Bonus trophies show the defeated enemy's symbol")
	battle._player_damage(50, true)
	check(battle.party[0].hp == 30, "No damage during the bonus round")
	_wave(battle, [3, 0, 0, 0, 0, 0])
	battle._on_chain_end(1)
	check(battle.bonus_mana[0] == 1 and battle.resources[0][0] == 0, "Bonus mana is tallied separately")
	for i in 900:
		battle.advance(false, false)
	check(battle.result == "bonus", "Bonus round ends on its timer without a victory")
