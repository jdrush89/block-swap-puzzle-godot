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
	while game.battle.board.cursor.x != p.x:
		_key(KEY_RIGHT if game.battle.board.cursor.x < p.x else KEY_LEFT)
	while game.battle.board.cursor.y != p.y:
		_key(KEY_DOWN if game.battle.board.cursor.y < p.y else KEY_UP)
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
	_check(game.scene == "title", "Boots to title")
	await _shot("01-title.png")
	game.difficulty = 0
	_key(KEY_ENTER)
	_check(game.scene == "map", "New Game goes straight to the route")
	var saved := Route.restore()
	_check(saved != null and saved.column == 0 and saved.order == game.route.order, "Checkpoint restores the same seeded route")
	await _shot("02-route.png")
	_key(KEY_ENTER)
	_check(game.scene == "battle" and game.battle.active == 0, "Enter starts the first Wizard encounter")
	_tick(53)
	await _shot("03-wizard.png")

	var swaps := 0
	var paused_once := false
	for i in 190:
		if game.scene != "battle":
			break
		if game.battle.party[0].hp <= 12 and game.route.potions > 0:
			_key(KEY_5)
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
				await _shot("04-pause.png")
				_key(KEY_ESCAPE)
			_tick(107)
		else:
			_tick(104, true)
	_check(swaps > 0 and game.battle.score > 0, "Keyboard swaps resolve into real clear awards")
	_check(paused_once, "Observed a real match before checking pause")
	_check(game.scene == "victory", "First encounter can be won with actual matches and Fireball (%s at %.1fs, mana %s, enemies %s)" % [game.scene, game.battle.time, game.battle.resources[0], game.battle.living().map(func(e: Dictionary) -> int: return e.hp)])
	if game.scene == "victory":
		await _shot("05-victory.png")
		_key(KEY_1)
		_key(KEY_ENTER)
		saved = Route.restore()
		_check(game.scene == "map" and saved != null and saved.column == 1 and saved.gold > 0 and saved.party[0].gear.get("weapon") == "oak", "Victory rewards advance and persist on the route")

	game.difficulty = 2
	game.practice = true
	game.practice_warrior = true
	game.route = Route.new(7, 2)
	game.route.party.append(Battle.character(1, 2))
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
	var previous := game.battle
	game._start_battle("wolf", 93)
	_tick(60)
	_check(previous != game.battle and is_equal_approx(game.battle.time, 1.0), "Replacing a fight discards its pending state")
	Route.erase_save()
	print("Godot playthrough: %d clear-producing swaps attempted, %d failures." % [swaps, failures])
	quit(0 if failures == 0 else 1)
