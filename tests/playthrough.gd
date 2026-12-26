extends SceneTree

const Game = preload("res://game.gd")
const Route = preload("res://route.gd")
const Board = preload("res://board.gd")
const Battle = preload("res://battle.gd")
const Data = preload("res://catalog.gd")

var game: Game
var failures := 0
var output := ""


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	if not condition:
		push_error(label)
		failures += 1


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _wheel(button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	game._input(event)


func _click_at(point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = game.render_origin + point * game.render_scale
	event.pressed = true
	game._input(event)
	event = event.duplicate()
	event.pressed = false
	game._input(event)


func _shot(name: String) -> void:
	if output.is_empty():
		return
	game.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	_check(frame != null and frame.save_png(output.path_join(name)) == OK, "Save " + name)


func _tick(frames: int, rise := false) -> void:
	game.fast_touch = rise
	for i in frames:
		game._process(Battle.STEP)
	game.fast_touch = false


func _swap_hint(p: Vector2i) -> void:
	for i in 40:
		if game.battle.board.cursor.x == p.x:
			break
		_key(KEY_RIGHT if game.battle.board.cursor.x < p.x else KEY_LEFT)
	for i in 40:
		if game.battle.board.cursor.y == p.y:
			break
		_key(KEY_DOWN if game.battle.board.cursor.y < p.y else KEY_UP)
	_check(game.battle.board.cursor == p, "Cursor reaches the hint %s (at %s)" % [p, game.battle.board.cursor])
	_key(KEY_SPACE)


func _run() -> void:
	var seed_number := 58
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshots="):
			output = arg.trim_prefix("--screenshots=")
		elif arg.begins_with("--seed="):
			seed_number = arg.trim_prefix("--seed=").to_int()
	Route.save_path = "user://playthrough-%d.save" % OS.get_process_id()
	seed(seed_number)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	_check(game.scene == "title" and game.title_step == "attract", "Boots to the attract screen")
	await _shot("01-title.png")
	game.difficulty = 1
	_key(KEY_SPACE)
	_check(game.title_step == "menu" and game.title_items()[0][0] == "New Game", "A key opens the main menu")
	_key(KEY_ENTER)
	_check(game.title_step == "difficulty" and game.title_focus == 1, "New Game opens the difficulty picker")
	_key(KEY_ENTER)
	_check(game.scene == "map", "New Game goes straight to the route")
	var saved := Route.restore()
	_check(saved != null and saved.column == 0 and saved.order == game.route.order, "Checkpoint restores the same seeded route")
	var hidden := true
	for column: Array in game.route.columns:
		for n: Dictionary in column:
			if n.kind in ["Fight", "Elite", "Boss"]:
				hidden = hidden and game._node_label(n) in ["Battle", "Elite", "Boss"]
	_check(hidden, "Map battle nodes show only their kind")
	var wide := Rect2(-260, -40, 1800, 930)
	for pan in [0.0, (Route.COLUMNS - 6) * 167.0]:
		game.map_offset = pan
		var bands: Array = game._map_bands(wide)
		var covered: bool = bands[0][0].position.x == wide.position.x and bands.back()[0].end.x == wide.end.x
		for i in range(1, bands.size()):
			covered = covered and is_equal_approx(bands[i - 1][0].end.x, bands[i][0].position.x)
		for band: Array in bands:
			covered = covered and band[0].position.y == wide.position.y and band[0].end.y == wide.end.y
		_check(covered, "Region backgrounds fill the window at pan %d" % pan)
	game.map_offset = 0.0
	await _shot("02-route.png")
	if not output.is_empty():
		var normal := DisplayServer.window_get_size()
		DisplayServer.window_set_size(Vector2i(normal.x * 3 / 2, normal.y))
		for frame in 4:
			await process_frame
		game.map_offset = (Route.COLUMNS - 6) * 167.0
		await _shot("02b-route-wide-end.png")
		game.map_offset = 0.0
		await _shot("02c-route-wide-start.png")
		DisplayServer.window_set_size(normal)
		for frame in 4:
			await process_frame
	_key(KEY_ENTER)
	_check(game.scene == "battle" and game.battle.active == 0, "Enter starts the first Wizard encounter")
	_tick(53)
	await _shot("03-wizard.png")

	var swaps := 0
	var paused_once := false
	for i in 190:
		if game.scene == "battle" and game.ending_phase()[0] == "hold":
			_key(KEY_ENTER)
		if game.scene != "battle":
			break
		if not game.ending.is_empty():
			_tick(30)
			continue
		if game.battle.party[0].hp <= 12 and not game.battle.potions.is_empty():
			_key(KEY_Z)
		if game.battle.can_cast(0):
			_key(KEY_1)
			_tick(1)
			continue
		var targets := []
		for color in [0, 3]:
			if game.battle.resources[0][color] < 3:
				targets.append(color)
		var hint := game.battle.board.match_hint(targets, true)
		if hint.x >= 0:
			_swap_hint(hint)
			swaps += 1
			_tick(7)
			if not paused_once and game.battle.board.busy():
				paused_once = true
				_key(KEY_ESCAPE)
				var before := game.battle.time
				_tick(90)
				_check(game.paused and is_equal_approx(game.battle.time, before), "Pause freezes the battle mid-flash")
				_check(game.pause_tab == "spells", "Pause opens on the Spells tab")
				await _shot("04-pause.png")
				_key(KEY_RIGHT)
				_check(game.pause_tab == "inventory" and game.paused, "Arrow keys switch pause tabs")
				_key(KEY_RIGHT)
				var layout: Dictionary = game._pause_layout()
				_check(layout.max_scroll > 0.0, "Stats tab overflows the pause panel")
				for step in 40:
					_key(KEY_DOWN)
				_check(is_equal_approx(game.pause_scroll, layout.max_scroll) and is_equal_approx(layout.height - game.pause_scroll, layout.inner.size.y), "Scrolling stops with the last card flush at the bottom")
				for step in 40:
					_wheel(MOUSE_BUTTON_WHEEL_DOWN)
				_check(is_equal_approx(game.pause_scroll, layout.max_scroll), "Mouse wheel cannot scroll past the last card")
				await _shot("04e-pause-stats-bottom.png")
				for step in 40:
					_wheel(MOUSE_BUTTON_WHEEL_UP)
				_check(game.pause_scroll == 0.0, "Mouse wheel stops at the top")
				_key(KEY_DOWN)
				for step in 40:
					_key(KEY_UP)
				_check(game.pause_scroll == 0.0, "Keyboard scrolling stops at the top")
				await _shot("04b-pause-stats.png")
				_key(KEY_RIGHT)
				_check(game._pause_layout().max_scroll == 0.0, "Enemy tab fits without scrolling")
				for step in 5:
					_key(KEY_DOWN)
					_wheel(MOUSE_BUTTON_WHEEL_DOWN)
				_check(game.pause_scroll == 0.0, "Content that fits does not scroll")
				await _shot("04c-pause-enemy.png")
				_key(KEY_RIGHT)
				await _shot("04d-pause-controls.png")
				_key(KEY_RIGHT)
				_check(game.pause_tab == "spells", "Pause tabs wrap around")
				_key(KEY_ESCAPE)
			_tick(107)
		else:
			_tick(104, true)
	_check(swaps > 0 and game.battle.score > 0, "Keyboard swaps resolve into real clear awards")
	_check(paused_once, "Observed a real match before checking pause")
	_check(game.scene == "victory", "First encounter can be won with actual matches and Fireball (%s at %.1fs, mana %s, enemies %s)" % [game.scene, game.battle.time, game.battle.resources[0], game.battle.living().map(func(e: Dictionary) -> int: return e.hp)])
	if game.scene == "victory":
		_check(not game.steps.is_empty() and game.steps[0].kind == "loot", "Victory offers an equipment choice")
		_check(game.xp_gain.size() == game.route.party.size() and game.xp_gain.all(func(entry: Dictionary) -> bool: return entry.gained > 0) and not game.xp_done(), "Victory starts an experience bar for each hero that gained XP")
		var bar_entry: Dictionary = game.xp_gain[0]
		var final_state: Dictionary = game.xp_state(bar_entry, 1.0)
		_check(final_state.level == game.route.party[0].level and is_equal_approx(final_state.xp, game.route.party[0].xp), "The experience bar ends on the hero's new level and XP")
		game.xp_time = game.xp_duration() * 0.5
		await _shot("05a-xp-filling.png")
		var steps_before: int = game.steps.size()
		_key(KEY_ENTER)
		_check(game.xp_done() and game.scene == "victory" and game.steps.size() == steps_before, "Enter first finishes the experience bars without skipping a reward")
		await _shot("05-victory.png")
		var guard := 0
		while not game.steps.is_empty() and guard < 20:
			guard += 1
			var step: Dictionary = game.steps[0]
			match step.kind:
				"level":
					game._choose_color(0)
				"learn":
					game._choose_learn(step.options[0])
				"loot":
					game._choose_loot(step.items[0])
				"assign":
					game._assign(0)
				"potion":
					game._swap_potion(-1)
		_key(KEY_ENTER)
		saved = Route.restore()
		_check(game.scene == "map" and saved != null and saved.column == 1 and saved.gold > 0 and saved.party[0].inventory.size() + Battle.equipped(saved.party[0]).size() >= 2, "Victory rewards advance and persist on the route")
		game.paused = true
		game.pause_tab = "inventory"
		await _shot("07-gear.png")
		game.paused = false

	game.difficulty = 3
	game.practice = true
	game.practice_warrior = true
	game.route = Route.new(7, 3)
	game.route.party.append(Battle.character(1, 3))
	game._start_battle("loki", 58)
	var warrior_hint := game.battle.board.match_hint()
	_check(warrior_hint.x >= 0, "Warrior fixture has a legal match")
	if warrior_hint.x >= 0:
		_swap_hint(warrior_hint)
		_tick(105)
	_check(game.battle.resources[1].max() > 0 and game.battle.resources[0].max() == 0, "Warrior matches fill meters rather than Wizard mana")
	var hp: int = game.battle.enemies[0].hp
	_key(KEY_1)
	_check(game.battle.enemies[0].hp < hp, "Warrior keyboard skill hits selected enemy")
	_tick(24)
	await _shot("06-warrior.png")
	_tick(30)
	_check(game.effects.is_empty(), "Skill use effects finish and clear")
	var wizard_spells := ["fireball", "leaf-shield", "cleanse", "lightning-ball", "fire-storm", "void-out", "slow", "rainbow-blast"]
	game.battle.active = 0
	game.battle.party[0].abilities = wizard_spells
	game.battle.resources[0] = [40, 40, 40, 40, 40, 40]
	for enemy: Dictionary in game.battle.enemies:
		enemy.hp = 999
	for slot in wizard_spells.size():
		_key(KEY_1 + slot)
	_check(game.effects.size() == wizard_spells.size() and game.effects.map(func(fx: Dictionary) -> String: return fx.id) == wizard_spells, "Every Wizard spell plays its use effect")
	await _shot("06b-spell-effects.png")
	_tick(90)
	_check(game.effects.is_empty(), "Spell use effects finish and clear")
	game._start_battle("wolf", 77)
	var wolf: Dictionary = game.battle.enemies[0]
	wolf.attack = Data.ENEMIES.wolf[6][1]
	wolf.charge = wolf.attack[1] - Battle.STEP
	game.battle.effects["Leaf Shield"] = game.battle.time + 30.0
	_tick(20)
	_check(game.move_effects.size() == 1 and game.move_effects[0].style == "leap", "Wolf Lunge plays its leap over the board")
	await _shot("06c-wolf-lunge.png")
	_tick(70)
	_check(game.move_effects.is_empty(), "Enemy move animations finish and clear")
	game._start_battle("baby_slime", 81)
	game.battle.enemies[0].hp = 2
	game.battle.enemies[0].charge = -999.0
	game.battle.resources[0] = [9, 9, 9, 9, 9, 9]
	_key(KEY_1)
	_tick(1)
	var phases := []
	var cursor: Vector2i = game.battle.board.cursor
	var grid_before := str(game.battle.board.grid)
	_key(KEY_LEFT)
	_key(KEY_SPACE)
	_key(KEY_H)
	_check(game.scene == "battle" and game.battle.result == "victory" and game.ending_phase()[0] == "settle" and not game.effects.is_empty(), "The last kill holds on the battle while the Fireball finishes")
	_check(game.battle.board.cursor == cursor and str(game.battle.board.grid) == grid_before and game.hint_time == 0.0, "The board takes no input once the fight is decided")
	var frames := 0
	while game.scene == "battle" and frames < 600:
		var phase: String = game.ending_phase()[0]
		if phases.is_empty() or phases.back() != phase:
			phases.append(phase)
			if phase == "flash":
				_check(game.effects.is_empty() and game.beaten_pose(game.ending_phase()) == "damaged", "The enemy flashes only after the killing hit's animation")
			if phase == "hold":
				_check(game.end_wall_rect(game.ending_phase()) == game.FIELD and game.ending.enemies.size() == 1, "The Victory wall covers the board while the beaten enemy stays shown")
				await _shot("06d-victory-wall.png")
		_tick(1)
		frames += 1
	_check(phases == ["settle", "flash", "drop", "hold"] and game.scene == "battle" and frames == 600, "Victory plays settle, flash and wall drop, then the wall stays up (%s, %s after %d frames)" % [phases, game.scene, frames])
	_click_at(game.FIELD.get_center())
	_check(game.scene == "victory", "A click on the Victory wall continues to the victory screen")
	game._start_battle("wolf", 82)
	for hero: Dictionary in game.battle.party:
		hero.hp = 1 if hero == game.battle.party[game.battle.active] else 0
	var biter: Dictionary = game.battle.enemies[0]
	biter.attack = ["Bite", 10, "damage", 2]
	biter.charge = biter.attack[1] - Battle.STEP
	_tick(2)
	_check(game.scene == "battle" and game.battle.result == "defeat" and game.ending.result == "defeat", "Defeat also plays its sequence before the defeat screen (%s %s %s)" % [game.scene, game.battle.result, game.battle.party.map(func(h: Dictionary) -> int: return h.hp)])
	while game.ending_phase()[0] != "hold":
		_tick(1)
	_tick(600)
	_check(game.scene == "battle" and game.ending_phase()[0] == "hold", "The Defeat wall waits for the player")
	await _shot("06e-defeat-wall.png")
	_key(KEY_ENTER)
	_check(game.scene == "defeat", "Enter continues to the defeat screen")
	game._start_battle("golem", 61)
	var board: RefCounted = game.battle.board
	board.add_garbage(4, 1, "normal", "wolf")
	board.add_garbage(3, 1, "poison", "bat")
	board.add_garbage(8, 2, "normal", "goblin_boss")
	board.add_garbage(3, 1, "confusion", "imp")
	board.add_garbage(4, 1, "tough", "golem")
	_tick(160)
	var sources: Array = board.garbage.values().map(func(piece: Dictionary) -> String: return piece.source)
	_check(["wolf", "bat", "goblin_boss", "imp", "golem"].all(func(id: String) -> bool: return id in sources), "Landed garbage keeps each sender's symbol")
	await _shot("13-garbage-symbols.png")
	var previous := game.battle
	game._start_battle("wolf", 93)
	_tick(60)
	_check(previous != game.battle and is_equal_approx(game.battle.time, 1.0), "Replacing a fight discards its pending state")

	game.practice = false
	game.route = Route.new(11, 3)
	game.route.recruit()
	game.route.gold = 400
	game.node = {"kind": "Shop", "region": 0, "pack": []}
	game._open_service()
	_check(game.scene == "service" and game.service.stock.size() == 6, "Shop stocks three commons, an uncommon, a rare and a potion")
	await _shot("08-shop.png")
	var gold: int = game.route.gold
	game._buy(game.service.stock.size() - 1)
	_check(game.route.gold == gold - Data.POTION_PRICE and game.route.potions.size() == 1, "Shop sells potions")
	game.node = {"kind": "Blacksmith", "region": 0, "pack": []}
	game._open_service()
	game._forge(1, "weapon1")
	_check(game.service.has("result") and Data.EQUIPMENT[game.service.result].rarity == "uncommon", "Blacksmith forges the next rarity")
	await _shot("09-blacksmith.png")
	game._take_forged(true)
	game.node = {"kind": "Event", "region": 1, "pack": []}
	game._open_service()
	await _shot("10-event.png")

	game.route.defeated = ["wolf", "trex", "golem", "giant", "sprite"]
	game._start_bonus()
	_tick(150)
	var bonus_swaps := 0
	for i in 60:
		if game.scene != "battle":
			break
		var bonus_hint := game.battle.board.match_hint([], true)
		if bonus_hint.x >= 0:
			_swap_hint(bonus_hint)
			bonus_swaps += 1
			if bonus_swaps == 3:
				_tick(20)
				await _shot("11-bonus.png")
		_tick(70)
	_tick(3000)
	_check(game.scene == "bonus" and game.battle.bonus_mana.max() > 0, "Bonus round ends on its timer and tallies mana")
	await _shot("12-bonus-complete.png")
	Route.erase_save()
	print("Godot playthrough: %d clear-producing swaps attempted, %d failures." % [swaps, failures])
	quit(0 if failures == 0 else 1)
