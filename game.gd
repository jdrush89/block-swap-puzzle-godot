extends Control

const Data = preload("res://catalog.gd")
const Board = preload("res://board.gd")
const Battle = preload("res://battle.gd")
const Route = preload("res://route.gd")
const Art = preload("res://art.gd")
const VIEW := Vector2(1280, 850)
const BOARD_POS := Vector2(584, 157)
const TILE := 45.0
const FIELD := Rect2(574, 146, 380, 520)
const SERVICES := {"Fight": "sword", "Elite": "bolt", "Boss": "skull", "Ally": "+", "Shop": "$", "Blacksmith": "T", "Bonfire": "fire", "Shrine": "spark", "Event": "?"}

var art: Art
var scene := "title"
var paused := false
var pause_tab := "Controls"
var difficulty := 2
var route: Route
var saved: Route
var battle: Battle
var node: Dictionary
var lane := 0
var practice := false
var selected_enemy := 0
var practice_warrior := false
var practice_page := 0
var duration := 0.0
var accumulator := 0.0
var toolbar := []
var render_scale := 1.0
var render_origin := Vector2.ZERO
var map_offset := 0.0
var map_target := 0.0
var mouse_point := Vector2(-100, -100)
var fast_touch := false
var switch_touch := false
var drag_start := Vector2.ZERO
var dragging := false
var drag_distance := 0.0
var error_message := ""
var reward_text := ""
var steps := []
var service := {}
var hint := Vector2i(-1, -1)
var hint_time := 0.0
var retry_party := []
var retry_potions := []
var library_return := "title"
var reduce_motion := false


func _ready() -> void:
	art = Art.new(self)
	saved = Route.restore()
	if saved == null and FileAccess.file_exists(Route.save_path):
		error_message = "The saved route could not be opened."
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(dt: float) -> void:
	duration += dt
	hint_time = maxf(0.0, hint_time - dt)
	map_offset = lerpf(map_offset, map_target, minf(dt * 9.0, 1.0))
	if scene == "battle" and not paused:
		accumulator += minf(dt, 0.25)
		while accumulator >= Battle.STEP and battle.result.is_empty():
			accumulator -= Battle.STEP
			battle.advance(fast_touch or Input.is_physical_key_pressed(KEY_SHIFT), switch_touch or Input.is_physical_key_pressed(KEY_Q))
		if not battle.result.is_empty():
			_finish_battle()
	queue_redraw()


func _save() -> void:
	var error := route.store()
	if error != OK:
		error_message = "Could not save this route (%s)." % error_string(error)
		push_error(error_message)
	else:
		saved = Route.restore()


func _title() -> void:
	paused = false
	fast_touch = false
	switch_touch = false
	scene = "title"


func _new_run() -> void:
	route = Route.new(randi(), difficulty)
	practice = false
	_open_map()


func _continue_run() -> void:
	route = Route.restore()
	if route == null:
		error_message = "The saved route could not be opened."
		return
	difficulty = route.difficulty
	practice = false
	_open_map()


func _open_map() -> void:
	scene = "complete" if route.column >= Route.COLUMNS else "map"
	paused = false
	map_target = clampf((route.column - 1) * 167.0 - 92.0, 0, (Route.COLUMNS - 6) * 167.0)
	map_offset = map_target
	_save()


func _select_node(index: int) -> void:
	if index not in route.available():
		return
	lane = index
	node = route.columns[route.column][index]
	if node.kind in ["Fight", "Elite", "Boss"]:
		_start_battle(node.enemy)
	else:
		_open_service()


func _start_battle(id: String, preview_seed := -1) -> void:
	var pack := Data.encounter(id)
	if not practice:
		pack = node.pack
	var scale := 1.0
	if not practice and node.kind == "Elite":
		scale = [0.5, 0.75, 1.0, 1.0][floori(route.column / 6.0)]
	var seed_number: int = hash([route.seed_value, route.column, lane, route.attempts]) if preview_seed < 0 else preview_seed
	retry_party = route.party.duplicate(true)
	retry_potions = route.potions.duplicate()
	var options := {"potions": route.potions, "shrine": route.shrine_bonus(), "events": route.events}
	battle = Battle.new(pack, route.party, difficulty, seed_number, scale, options)
	if practice:
		battle.active = 1 if practice_warrior else 0
	_enter_battle()


func _enter_battle() -> void:
	accumulator = 0.0
	fast_touch = false
	switch_touch = false
	hint_time = 0.0
	paused = false
	scene = "battle"


func _start_bonus() -> void:
	for hero: Dictionary in route.party:
		hero.hp = maxi(1, hero.hp)
	var options := {"bonus": route.defeated.duplicate(), "potions": []}
	battle = Battle.new([], route.party, difficulty, hash([route.seed_value, "bonus", route.defeated.size()]), 1.0, options)
	_enter_battle()


const PRACTICE_SPELLS := [["fireball", "leaf-shield", "cleanse", "lightning-ball"], ["fire-storm", "void-out", "slow", "rainbow-blast"],
	["fireball-2", "leaf-shield-2", "cleanse-2", "lightning-ball-2", "fire-storm-2", "void-out-2", "slow-2", "rainbow-blast-2"]]
const PRACTICE_SKILLS := [["slash", "concussion", "wild-strike", "shield-bash", "riposte", "energize"],
	["slash-2", "concussion-2", "wild-strike-2", "shield-bash-2", "riposte-2", "energize-2"]]


func _begin_practice() -> void:
	practice = true
	route = Route.new(randi(), difficulty)
	route.recruit()
	route.party[0].abilities = PRACTICE_SPELLS[practice_page % 3].duplicate()
	route.party[1].abilities = PRACTICE_SKILLS[practice_page % 2].duplicate()
	_start_battle(Data.ENEMIES.keys()[selected_enemy])


func _finish_battle() -> void:
	fast_touch = false
	switch_touch = false
	if battle.result == "bonus":
		scene = "bonus"
		return
	if battle.result == "defeat":
		scene = "defeat"
		if not practice and difficulty >= 2:
			var error := Route.erase_save()
			if error != OK:
				error_message = "Could not clear the defeated run (%s)." % error_string(error)
			saved = Route.restore()
		return
	scene = "victory"
	reward_text = ""
	steps.clear()
	if practice:
		return
	route.gold += battle.gold
	var pack_ids := []
	for enemy: Dictionary in battle.enemies:
		pack_ids.append(enemy.id)
	route.finish_fight(pack_ids)
	for level: Dictionary in route.award(battle.xp):
		steps.append({"kind": "level", "hero": level.hero, "level": level.level})
		if level.level % 3 == 0:
			steps.append({"kind": "learn", "hero": level.hero})
	for i in 1 + battle.chests:
		var picks := route.roll_equipment(battle.difficulty_total)
		if not picks.is_empty():
			steps.append({"kind": "loot", "items": picks})
	for i in 2 if node.kind == "Boss" else 1:
		var potion := route.roll_potion(battle.difficulty_total)
		if potion != "":
			steps.append({"kind": "potion", "id": potion})
	reward_text = "Experience and gold awarded."
	_next_step()


# Resolve automatic steps so the victory screen always shows a real decision or Continue.
func _next_step() -> void:
	while not steps.is_empty():
		var step: Dictionary = steps[0]
		if step.kind == "learn" and not step.has("options"):
			step.options = route.learn_options(step.hero)
			if step.options.is_empty():
				steps.pop_front()
				continue
		if step.kind == "potion" and route.add_potion(step.id):
			reward_text = "Found a %s." % Data.POTIONS[step.id][0]
			steps.pop_front()
			continue
		return


func _step_done(text := "") -> void:
	if not text.is_empty():
		reward_text = text
	steps.pop_front()
	_next_step()


func _choose_color(color: int) -> void:
	var step: Dictionary = steps[0]
	route.choose_level_color(step.hero, color)
	var names := Data.WIZARD_COLORS if step.hero == 0 else Data.WARRIOR_COLORS
	_step_done("%s reached level %d: %s +1." % [_hero_name(step.hero), step.level, names[color]])


func _choose_learn(id: String) -> void:
	var step: Dictionary = steps[0]
	route.learn(step.hero, id)
	_step_done("%s learned %s." % [_hero_name(step.hero), _ability_title(id)])


func _choose_loot(id: String) -> void:
	var heroes := _eligible(id)
	if heroes.size() > 1:
		steps[0] = {"kind": "assign", "id": id}
		return
	if heroes.is_empty():
		_step_done()
		return
	route.give(heroes[0], id)
	_step_done("%s equipped %s." % [_hero_name(heroes[0]), Data.EQUIPMENT[id].name])


func _assign(hero_index: int) -> void:
	var id: String = steps[0].id
	route.give(hero_index, id)
	_step_done("%s equipped %s." % [_hero_name(hero_index), Data.EQUIPMENT[id].name])


func _swap_potion(slot: int) -> void:
	var id: String = steps[0].id
	if slot >= 0:
		route.potions[slot] = id
		_step_done("Swapped in a %s." % Data.POTIONS[id][0])
	else:
		_step_done("Left the potion behind.")


func _eligible(id: String) -> Array:
	var heroes := []
	for i in route.party.size():
		if Battle.can_equip(i, id):
			heroes.append(i)
	return heroes


func _hero_name(index: int) -> String:
	return "Wizard" if index == 0 else "Warrior"


func _ability_title(id: String) -> String:
	return Data.SPELLS[id][0] if Data.SPELLS.has(id) else Data.SKILLS[id][0]


func _ability_text(hero_index: int, id: String) -> String:
	if hero_index == 0:
		var levels := []
		for color in 6:
			levels.append(Battle.element_level(route.party[0], color))
		return Data.spell_text(id, levels)
	return Data.SKILLS[id][3]


func _retry() -> void:
	route.party = retry_party.duplicate(true)
	route.potions = retry_potions.duplicate()
	if difficulty == 0:
		for hero: Dictionary in route.party:
			hero.hp = hero.max_hp
	route.attempts += 1
	_start_battle(battle.enemies[0].id)


func _advance_route() -> void:
	if practice:
		scene = "library"
	else:
		route.finish(lane)
		_open_map()


func _open_service() -> void:
	service = {"done": false, "text": ""}
	match node.kind:
		"Shop":
			service.stock = route.shop_stock()
		"Shrine":
			service.type = route.roll_shrine()
		"Event":
			service.event = route.event_for(node.region)
	scene = "service"


func _buy(index: int, hero_index := -1) -> void:
	var id: String = service.stock[index]
	if Data.POTIONS.has(id):
		if route.gold < Data.POTION_PRICE or not route.add_potion(id):
			return
		route.gold -= Data.POTION_PRICE
	else:
		var price: int = Data.EQUIPMENT[id].price
		var heroes := _eligible(id)
		if route.gold < price or heroes.is_empty():
			return
		if hero_index < 0 and heroes.size() > 1:
			service.assign = index
			return
		route.gold -= price
		route.give(heroes[0] if hero_index < 0 else hero_index, id)
	service.erase("assign")
	service.stock.remove_at(index)
	service.text = "Purchased %s." % (Data.POTIONS[id][0] if Data.POTIONS.has(id) else Data.EQUIPMENT[id].name)


func _forge(hero_index: int, source: Variant) -> void:
	var result := route.forge(hero_index, source)
	if result != "":
		service.done = true
		service.result = result
		service.hero = hero_index
		service.text = "The blacksmith forged %s!" % Data.EQUIPMENT[result].name


func _take_forged(equip_it: bool) -> void:
	var hero_index: int = service.hero
	if equip_it and Battle.can_equip(hero_index, service.result):
		route.give(hero_index, service.result)
		service.text = "%s equipped %s." % [_hero_name(hero_index), Data.EQUIPMENT[service.result].name]
	else:
		route.party[hero_index].inventory.append(Battle.item(service.result))
		service.text = "%s stored in the inventory." % Data.EQUIPMENT[service.result].name
	service.erase("result")


func _rest() -> void:
	route.rest()
	_advance_route()


func _upgrade(hero_index: int, id: String) -> void:
	route.upgrade(hero_index, id)
	_advance_route()


func _blessing() -> void:
	route.bless(service.type)
	_advance_route()


func _event_choice(choice: int) -> void:
	route.choose_event(service.event, choice)
	service.done = true
	service.text = service.event.choices[choice].text


func _recruit() -> void:
	route.recruit()
	_advance_route()


func _potion(slot: int) -> void:
	if scene == "battle":
		battle.use_potion(slot)


func _show_hint() -> void:
	if not battle.board.busy():
		var preferred := []
		if battle.active == 0 and not battle.bonus:
			var costs: Dictionary = battle.spell_cost(battle.party[0].abilities[0])
			for color: int in costs:
				if battle.resources[0][color] < costs[color]:
					preferred.append(color)
		hint = battle.board.match_hint(preferred)
		if hint.x < 0:
			hint = battle.board.match_hint(preferred, true)
			if hint.x >= 0:
				battle._tell("Set up a match with the highlighted swap.")
		hint_time = 2.5
		if hint.x < 0:
			battle._tell("No immediate match. Raise the stack for new blocks.")


func _map_pan(delta: float) -> void:
	map_target = clampf(map_target + delta, 0.0, (Route.COLUMNS - 6) * 167.0)


func _key(event: InputEventKey) -> void:
	var key := event.physical_keycode if event.physical_keycode != 0 else event.keycode
	if key == KEY_ESCAPE and not event.echo:
		if paused:
			paused = false
		elif scene in ["battle", "map"]:
			pause_tab = "Controls"
			fast_touch = false
			switch_touch = false
			paused = true
		elif scene == "library":
			scene = library_return
		elif scene == "service":
			_open_map()
		elif scene != "title":
			_title()
		return
	if paused:
		return
	match scene:
		"title":
			if key in [KEY_SPACE, KEY_ENTER] and not event.echo:
				_new_run()
		"map":
			if key in [KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D]:
				_map_pan(125.0 if key in [KEY_RIGHT, KEY_D] else -125.0)
			elif key in [KEY_ENTER, KEY_SPACE] and not event.echo and not route.available().is_empty():
				_select_node(route.available()[0])
		"library":
			if key == KEY_UP:
				selected_enemy = posmod(selected_enemy - 1, Data.ENEMIES.size())
			elif key == KEY_DOWN:
				selected_enemy = posmod(selected_enemy + 1, Data.ENEMIES.size())
			elif key == KEY_ENTER and not event.echo:
				_begin_practice()
		"battle":
			var movement: Vector2i = {KEY_LEFT: Vector2i.LEFT, KEY_A: Vector2i.LEFT, KEY_RIGHT: Vector2i.RIGHT, KEY_D: Vector2i.RIGHT, KEY_UP: Vector2i.UP, KEY_W: Vector2i.UP, KEY_DOWN: Vector2i.DOWN, KEY_S: Vector2i.DOWN}.get(key, Vector2i.ZERO)
			if movement != Vector2i.ZERO:
				battle.board.move(movement)
			elif not event.echo:
				match key:
					KEY_SPACE, KEY_ENTER:
						battle.swap()
					KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8:
						battle.cast(key - KEY_1)
					KEY_Z, KEY_X, KEY_C:
						_potion({KEY_Z: 0, KEY_X: 1, KEY_C: 2}[key])
					KEY_E:
						battle.use_gear()
					KEY_TAB:
						battle.pick_target(battle.target + 1)
					KEY_H:
						_show_hint()
		"victory":
			if key in [KEY_ENTER, KEY_SPACE] and not event.echo and steps.is_empty():
				_advance_route()
		"bonus":
			if key in [KEY_ENTER, KEY_SPACE] and not event.echo:
				_title()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		_key(event)
	elif event is InputEventMouseMotion:
		mouse_point = (event.position - render_origin) / render_scale
		if dragging:
			drag_distance += absf(event.relative.x)
			_map_pan(-event.relative.x / render_scale)
	elif event is InputEventMouseButton:
		mouse_point = (event.position - render_origin) / render_scale
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				drag_start = mouse_point
				drag_distance = 0
				dragging = scene == "map" and not paused
				if not dragging:
					_click(mouse_point)
			else:
				if dragging and drag_distance < 8:
					_click(drag_start)
				dragging = false
				fast_touch = false
				switch_touch = false
		elif event.pressed and not paused:
			if scene == "map" and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				_map_pan(-210 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 210)
			if scene == "library" and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				selected_enemy = clampi(selected_enemy + (-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1), 0, Data.ENEMIES.size() - 1)


func _click(p: Vector2) -> void:
	for i in range(toolbar.size() - 1, -1, -1):
		if toolbar[i][0].has_point(p):
			toolbar[i][1].call()
			return
	if not paused and scene == "battle" and FIELD.has_point(p):
		var offset := p - BOARD_POS + Vector2(0, battle.board.rise * TILE)
		var cell := Vector2i(floori(offset.x / TILE), floori(offset.y / TILE))
		if cell.x in range(Board.COLS) and cell.y in range(Board.PLAYABLE):
			battle.board.cursor = Vector2i(mini(cell.x, Board.COLS - 2), cell.y)
			battle.swap()


func _button(rect: Rect2, label: String, action: Callable, strong := false, enabled := true, selected := false) -> void:
	var hover := enabled and rect.has_point(mouse_point)
	var fill := Art.PANEL if not strong else Color("#7655e8")
	if not enabled:
		fill = Color("#171624")
	elif hover:
		fill = fill.lightened(0.17)
	var border := Color("#ffc44d") if selected else (Art.ACCENT if hover or strong else Art.BORDER)
	art.box(rect, fill, 8, border, 2 if selected else 1)
	art.text(label, rect.get_center() + Vector2(0, 5), 15, Art.INK if enabled else Art.MUTED.darkened(0.27), true, true)
	if enabled:
		toolbar.append([rect, action])


func _center_button(y: float, label: String, action: Callable, strong := false, enabled := true) -> void:
	_button(Rect2(528, y, 224, 43), label, action, strong, enabled)


func _background() -> void:
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(VIEW.x, 0), VIEW, Vector2(0, VIEW.y)]),
		PackedColorArray([Color("#141426"), Color("#080810"), Color("#1a1323"), Color("#07070e")]))
	for i in range(-850, 1300, 37):
		var first := Vector2(maxi(i, 0), maxi(0, -i))
		var last := Vector2(minf(i + VIEW.y, VIEW.x), minf(VIEW.y, VIEW.x - i))
		art.line(first, last, Color(0.44, 0.38, 0.70, 0.057), 1.0)


func _draw() -> void:
	if art == null:
		return
	render_scale = minf(size.x / VIEW.x, size.y / VIEW.y)
	render_origin = (size - VIEW * render_scale) * 0.5
	draw_set_transform(render_origin, 0, Vector2.ONE * render_scale)
	toolbar.clear()
	_background()
	match scene:
		"title":
			_draw_title()
		"map":
			_draw_map()
		"battle":
			_draw_battle()
		"library":
			_draw_library()
		"service":
			_draw_service()
		"victory", "defeat", "complete", "bonus":
			_draw_result()
	if paused:
		toolbar.clear()
		_draw_pause()
	if not error_message.is_empty():
		art.box(Rect2(312, 14, 656, 38), Color("#3d172b"), 8)
		art.text(error_message, Vector2(640, 39), 15, Art.INK, true)


func _draw_title() -> void:
	var center := Vector2(640, 356)
	for ring in range(6, 0, -1):
		for i in 12:
			var offset := Vector2.from_angle(i * TAU / 12.0) * ring * 2.8
			art.text("Block Attack", center + offset, 74, Color(0.48, 0.31, 1.0, 0.012), true, true)
	art.text("Block Attack", center, 74, Art.ACCENT, true, true)
	for i in 4:
		_button(Rect2(442 + i * 102, 403, 92, 40), Data.DIFFICULTIES[i], func() -> void: difficulty = i, false, true, i == difficulty)
	var descriptions := ["Stronger heroes, slower opponents", "More health and more time", "The default experience", "Less health, faster opponents"]
	art.text(descriptions[difficulty], Vector2(640, 470), 14, Art.MUTED, true)
	_center_button(492, "New Game", _new_run, true)
	var y := 547
	if saved != null:
		_center_button(y, "Continue", _continue_run)
		y += 53
	_center_button(y, "Encyclopedia & Practice", func() -> void: library_return = "title"; scene = "library")
	art.text("Press Space or Enter to start", Vector2(640, y + 71), 14, Art.MUTED, true)


func _node_point(c: int, index: int) -> Vector2:
	var nodes: Array = route.columns[c]
	var n: Dictionary = nodes[index]
	return Vector2(100 + c * 167.0 - map_offset, 170 + (index + 0.5) * 540.0 / nodes.size() + n.offset)


func _draw_map() -> void:
	for i in 4:
		var x := 17 + i * 1002 - map_offset
		var region: int = route.order[i]
		var left := maxf(0, x)
		var right := minf(1280, x + 1002)
		if right > left:
			draw_rect(Rect2(left, 0, right - left, VIEW.y), Art.REGIONS[region].darkened(0.3))
			for y in range(90, 800, 29):
				for dot in range(int(left) + 10, int(right), 37):
					draw_circle(Vector2(dot, y), 1.1, Color(Art.REGION_LIGHT[region], 0.13), true, -1, true)
	var available := route.available()
	for c in Route.COLUMNS - 1:
		for index in route.columns[c].size():
			var a := _node_point(c, index)
			if a.x < -170 or a.x > VIEW.x + 170:
				continue
			for j: int in route.columns[c][index].links:
				var b := _node_point(c + 1, j)
				var points := PackedVector2Array()
				for k in 21:
					points.append(a.bezier_interpolate(a + Vector2(82, 0), b - Vector2(82, 0), b, k / 20.0))
				draw_polyline(points, Color("#6a5366") if c >= route.column else Color("#cda8bb"), 2.2, true)
	for c in Route.COLUMNS:
		for index in route.columns[c].size():
			var p := _node_point(c, index)
			if p.x < -35 or p.x > VIEW.x + 35:
				continue
			var n: Dictionary = route.columns[c][index]
			var open: bool = c == route.column and index in available
			var visited: bool = c == route.column - 1 and index == route.lane
			var tint: Color = Art.REGION_LIGHT[n.region]
			if n.kind not in ["Fight", "Elite", "Boss"]:
				tint = Color("#a994ff") if n.kind != "Event" else Color("#51d6dd")
			if open:
				for i in 5:
					draw_circle(p, 32 + i * 2.0, Color(tint, 0.035), true, -1, true)
			draw_circle(p, 29, tint if open or visited else Color("#63515e"), true, -1, true)
			draw_circle(p, 26, tint.darkened(0.65 if open else 0.77), true, -1, true)
			art.glyph(SERVICES[n.kind] if n.kind != "Boss" else "!", p, 16, Art.INK if open else Art.MUTED)
			if open or Rect2(p - Vector2(35, 35), Vector2(70, 70)).has_point(mouse_point):
				var label: String = Data.ENEMIES[n.enemy][0] if n.kind in ["Fight", "Elite", "Boss"] else n.kind
				if n.kind == "Fight" and n.pack.size() > 1:
					label += " +%d" % (n.pack.size() - 1)
				art.text(label, p + Vector2(0, 53), 14, Art.INK, true, true)
			if open:
				toolbar.append([Rect2(p - Vector2(35, 35), Vector2(70, 70)), _select_node.bind(index)])
	art.box(Rect2(24, 21, 95, 31), Art.PANEL, 15, Art.BORDER)
	art.text("%d G" % route.gold, Vector2(71, 42), 15, Color("#ffc65b"), true, true)
	for i in 4:
		var region: int = route.order[i]
		art.box(Rect2(843 + i * 104, 22, 96, 30), Art.REGIONS[region], 15, Art.REGION_LIGHT[region].darkened(0.4))
		art.text(Data.REGIONS[region], Vector2(891 + i * 104, 42), 14, Art.INK, true, true)
	art.text("ROUTE  %02d / %02d       Drag or use arrows to explore" % [route.column + 1, Route.COLUMNS], Vector2(26, 818), 15, Art.INK)
	_button(Rect2(1142, 785, 105, 38), "Pause", func() -> void: paused = true; pause_tab = "Controls")


func _pose(health: int, wounded: bool) -> String:
	return "defeat" if health <= 0 else ("damaged" if wounded else "normal")


func _bar(rect: Rect2, progress: float, tint: Color) -> void:
	art.box(rect, Color("#1b1b2c"), 6, Art.BORDER)
	if progress > 0:
		var fill := rect.grow(-1)
		fill.size.x *= clampf(progress, 0.0, 1.0)
		if fill.size.x > 0.5:
			art.box(fill, tint, 5)


func _draw_battle() -> void:
	var hero: Dictionary = battle.party[battle.active]
	var names := Data.WIZARD_COLORS if battle.active == 0 else Data.WARRIOR_COLORS
	var glyphs := Data.ELEMENT_GLYPHS if battle.active == 0 else Data.WARRIOR_GLYPHS
	var class_name_text := "WIZARD" if battle.active == 0 else "WARRIOR"
	var changing := battle.switch_progress > 0.0
	art.text("ACTIVE EFFECTS", Vector2(206, 164), 12, Art.MUTED, false, true)
	art.text("SPELLS" if battle.active == 0 else "SKILLS", Vector2(368, 164), 13, Art.MUTED, true, true)
	art.text(class_name_text, Vector2(496, 164), 13, Art.MUTED, true, true)
	var status_y := 189
	for name: String in battle.effects:
		if not battle.has_effect(name):
			continue
		art.text("%s %ds" % [name, ceili(battle.effects[name] - battle.time)], Vector2(206, status_y), 12, Art.ACCENT)
		status_y += 21
	if battle.mana_bonus > 0:
		art.text("Mana +%d x%d" % [battle.mana_bonus, battle.mana_bonus_matches], Vector2(206, status_y), 12, Art.ACCENT)
		status_y += 21
	if battle.damage_mult < 1.0:
		art.text("Damage -%d%%" % roundi((1.0 - battle.damage_mult) * 100), Vector2(206, status_y), 12, Color("#fc6681"))
		status_y += 21
	if battle.speed_penalty > 0:
		art.text("Speed -%d" % battle.speed_penalty, Vector2(206, status_y), 12, Color("#fc6681"))
		status_y += 21
	if battle.bind > 0:
		art.text("Bound: %d" % battle.bind, Vector2(206, status_y), 13, Art.ACCENT)
		status_y += 21
	if battle.webs > 0:
		art.text("Webbed: %d" % battle.webs, Vector2(206, status_y), 13, Art.ACCENT)
	var slot_height := 52.0 if hero.abilities.size() > 6 else 62.0
	for slot in hero.abilities.size():
		var id: String = hero.abilities[slot]
		var rect := Rect2(300, 180 + slot * slot_height, 136, slot_height - 7)
		var ready := battle.can_cast(slot)
		art.box(rect, Art.PANEL, 8, Art.ACCENT.darkened(0.4) if ready else Art.BORDER)
		art.text(str(slot + 1), rect.position + Vector2(11, 18), 14, Art.ACCENT, false, true, true)
		var title := battle.ability_name(id)
		art.text(title.trim_suffix(" lv 2") + (" +" if id.ends_with("-2") else ""), rect.position + Vector2(28, 18), 12, Art.INK, false, true)
		var costs: Dictionary = battle.spell_cost(id) if battle.active == 0 else {}
		var x := 11.0
		for c: int in costs:
			art.glyph(glyphs[c], rect.position + Vector2(x + 4, rect.size.y - 12), 6, Art.COLORS[c])
			art.text(str(costs[c]), rect.position + Vector2(x + 13, rect.size.y - 7), 11, Art.INK)
			x += 22 if costs.size() > 4 else 26
		var remaining := battle.cooldown_left(slot)
		var state := "Active" if remaining < 0.0 else ("%ds" % ceili(remaining) if remaining > 0.0 else ("Ready" if costs.is_empty() else ""))
		if not state.is_empty():
			art.text(state, rect.position + Vector2(maxf(x + 6, 88), rect.size.y - 7), 11, Art.MUTED)
		toolbar.append([rect, func() -> void: battle.cast(slot)])
	var portrait_area := Rect2(449, 178, 98, 98)
	art.portrait(portrait_area, "frog-wizard" if battle.active == 0 else "warrior", class_name_text, Art.ACCENT if not changing else Color("#f9bb5e"))
	art.glyph("heart", Vector2(455, 288), 7, Color("#ff435e"))
	_bar(Rect2(468, 282, 79, 10), float(hero.hp) / hero.max_hp, Color("#32c46c"))
	art.text("%d / %d" % [hero.hp, hero.max_hp], Vector2(506, 308), 12, Art.MUTED, true, false, true)
	art.text("MANA" if battle.active == 0 else "METERS", Vector2(498, 334), 13, Art.MUTED, true, true)
	for i in 6:
		var y := 349 + i * 37
		art.box(Rect2(445, y, 106, 31), Art.PANEL, 7, Art.BORDER)
		art.box(Rect2(451, y + 4, 23, 23), Art.COLORS[i].darkened(0.17), 5)
		art.glyph(glyphs[i], Vector2(462, y + 15.5), 8)
		art.text(names[i], Vector2(479, y + 19), 11, Art.MUTED)
		art.text(str(battle.resources[battle.active][i]), Vector2(536, y + 20), 12, Art.INK, true, true, true)
	if battle.party.size() == 2:
		var ally: Dictionary = battle.party[1 - battle.active]
		art.portrait(Rect2(451, 586, 38, 38), "warrior" if battle.active == 0 else "frog-wizard", "Ally", Art.MUTED)
		var label := "Hold Q"
		if changing:
			label = "%.1fs" % maxf(0, maxf(1.0, 5.0 - 0.2 * battle.stat(4)) - battle.switch_progress)
		elif battle.switch_cooldown > 0:
			label = "%ds" % ceili(battle.switch_cooldown)
		_button(Rect2(493, 588, 61, 31), label, func() -> void: switch_touch = true, changing)
		art.text("%d / %d HP" % [ally.hp, ally.max_hp], Vector2(451, 644), 11, Art.MUTED)
	_draw_field(glyphs)
	var alive := battle.living()
	for i in alive.size():
		var enemy: Dictionary = alive[i]
		var definition: Array = Data.ENEMIES[enemy.id]
		var multiple := alive.size() > 2
		var x := 981 + (i % 3) * 94 if multiple else 988
		var y := 159 + floori(i / 3.0) * 151 if multiple else 159 + 201 * i
		var s := 68 if multiple else 105
		var selected := battle.target == i
		art.text(definition[0], Vector2(x + s * 0.5, y + 4), 10 if multiple else 14, Art.INK if selected else Art.MUTED, true, true)
		var rect := Rect2(x, y + 18, s, s)
		art.portrait(rect, definition[5], definition[0], Color("#eb5366") if selected else Art.BORDER, _pose(enemy.hp, enemy.hurt > battle.time))
		_bar(Rect2(x, y + s + 26, s, 9), float(enemy.hp) / enemy.max_hp, Color("#ff3057"))
		art.text("%d / %d HP" % [enemy.hp, enemy.max_hp], Vector2(x + s * 0.5, y + s + 51), 11, Art.INK, true, false, true)
		var charge: float = enemy.charge / enemy.attack[1]
		_bar(Rect2(x, y + s + 59, s, 8), charge, Color("#ffbd4f"))
		art.text(enemy.attack[0], Vector2(x + s * 0.5, y + s + 83), 10 if multiple else 12, Art.MUTED, true)
		toolbar.append([rect.grow(6), battle.pick_target.bind(i)])
	if battle.message_time > 0.0:
		art.text(battle.message, Vector2(765, 704), 17, Art.ACCENT, true, true)
	elif battle.chain_time > 0 and battle.last_chain > 1:
		art.text("CHAIN  x%d" % battle.last_chain, Vector2(765, 704), 20, Color("#ffd55f"), true, true)
	art.text("MOVE  Arrows/WASD    SWAP  Space    RAISE  Shift    HINT  H    ABILITIES  1-8    POTIONS  Z X C    GEAR  E", Vector2(640, 752), 13, Art.MUTED, true)
	if battle.bonus:
		art.box(Rect2(975, 157, 285, 330), Art.PANEL, 14, Color("#ffc44d"), 2)
		art.text("BONUS ROUND", Vector2(1117, 197), 26, Color("#ffd55f"), true, true)
		art.text("%.1fs" % battle.bonus_time, Vector2(1117, 240), 30, Art.INK, true, true, true)
		_bar(Rect2(1000, 256, 235, 10), battle.bonus_time / battle.bonus_total, Color("#ffbd4f"))
		art.text("Clear the trophies of every foe you defeated.", Vector2(1117, 290), 12, Art.MUTED, true)
		for i in 6:
			var y := 312 + i * 27
			art.glyph(Data.ELEMENT_GLYPHS[i], Vector2(1010, y + 9), 8, Art.COLORS[i])
			art.text(Data.WIZARD_COLORS[i], Vector2(1026, y + 14), 13, Art.INK)
			art.text("+%d" % battle.bonus_mana[i], Vector2(1232, y + 14), 14, Art.INK, false, true, true)
	_button(Rect2(25, 787, 106, 34), "Raise stack", func() -> void: fast_touch = true, fast_touch)
	_button(Rect2(143, 787, 89, 34), "Hint", _show_hint)
	for i in Data.MAX_POTIONS:
		var rect := Rect2(781 + i * 76, 785, 70, 38)
		var label := "%s  -" % ["Z", "X", "C"][i]
		if i < battle.potions.size():
			label = "%s  %s" % [["Z", "X", "C"][i], Data.POTIONS[battle.potions[i]][0].replace(" Potion", "").replace("Greater ", "G.").replace("Heroic ", "H.").replace("Rare ", "R.")]
		_button(rect, label, _potion.bind(i), false, i < battle.potions.size() and not battle.bonus)
		if i < battle.potions.size() and rect.has_point(mouse_point):
			art.text(Data.POTIONS[battle.potions[i]][2], Vector2(1013, 770), 12, Art.MUTED, true)
	var gear := battle.gear_active()
	if not gear.is_empty():
		var wait := battle.gear_wait()
		var gear_label: String = "E  " + Data.EQUIPMENT[gear.id].active.name + ("" if wait == 0.0 else ("  used" if wait < 0 else "  %ds" % ceili(wait)))
		_button(Rect2(612, 785, 160, 38), gear_label, func() -> void: battle.use_gear(), false, wait == 0.0)
	_button(Rect2(1142, 785, 105, 38), "Pause", func() -> void: paused = true; pause_tab = "Controls")


func _draw_field(glyphs: Array) -> void:
	art.box(FIELD, Color("#151527"), 14, Color("#33334e"), 2)
	var board := battle.board
	var origin := BOARD_POS - Vector2(0, board.rise * TILE)
	var danger := {}
	var elemental := []
	for enemy: Dictionary in battle.living():
		if enemy.attack[2] == "elemental_blast":
			elemental.append(enemy.marker)
		if enemy.charge < enemy.attack[1] - 2:
			continue
		if enemy.attack[2] == "feather":
			for x in range(maxi(0, enemy.marker - 1), mini(Board.COLS, enemy.marker + 2)):
				danger[x] = true
		elif enemy.attack[2] == "pinch":
			for x in [0, 1, 2, 5, 6, 7]:
				danger[x] = true
	for x: int in danger:
		draw_rect(Rect2(BOARD_POS.x + x * TILE, FIELD.position.y + 4, TILE, FIELD.size.y - 8), Color(0.94, 0.25, 0.31, 0.16))
	for i in Board.COLS + 1:
		art.line(BOARD_POS + Vector2(i * TILE, -7), BOARD_POS + Vector2(i * TILE, 499), Color("#1c1c31"), 1)
	for y in Board.ROWS + 1:
		var row_y := origin.y + y * TILE
		if row_y > FIELD.position.y + 2 and row_y < FIELD.end.y - 2:
			art.line(Vector2(FIELD.position.x + 3, row_y), Vector2(FIELD.end.x - 3, row_y), Color("#1c1c31"), 1)
	for id: int in board.garbage:
		var piece: Dictionary = board.garbage[id]
		var p: Vector2i = piece.cells[0]
		var end: Vector2i = piece.cells.back()
		var drop := float(board.cell(p).get("motion", 0.0)) / 0.1 if board.cell(p).get("drop", false) else 0.0
		var rect := Rect2(origin + Vector2(p) * TILE - Vector2(0, drop * TILE), Vector2(end - p + Vector2i.ONE) * TILE - Vector2(4, 4))
		rect = rect.intersection(FIELD.grow(-3))
		if rect.has_area():
			var color: Color = {"poison": Color("#507d39"), "tough": Color("#676580"), "confusion": Color("#8c5159"), "sand": Color("#b9965a"), "fire": Color("#a44f35"), "slime": Color("#609948"), "egg": Color("#a0809f"), "chest": Color("#cc914a"), "trick": Color("#6f40a6"), "bone": Color("#8a8295")}.get(piece.kind, Color("#5c5b77"))
			art.box(rect, color.darkened(0.29), 7, color.lightened(0.25), 2)
			if rect.size.y > 21:
				var name: String = piece.kind.to_upper() if piece.kind != "normal" else "GARBAGE"
				art.text(name + ("  %d" % ceili(piece.fuse) if piece.has("fuse") else ""), rect.get_center() + Vector2(0, 4), 11, Art.INK, true, true)
	for y in Board.ROWS:
		for x in Board.COLS:
			var block: Variant = board.grid[y][x]
			if block == null or block.has("piece"):
				continue
			var shift := Vector2.ZERO
			if not reduce_motion and block.has("motion"):
				if block.get("drop", false):
					shift.y = -TILE * block.motion / 0.1
				elif block.has("slide"):
					shift.x = -TILE * block.slide * block.motion / 0.09
			var p := origin + Vector2(x, y) * TILE + shift
			var raw := Rect2(p, Vector2.ONE * (TILE - 4))
			var rect := raw.intersection(FIELD.grow(-3))
			if not rect.has_area():
				continue
			var color: Color = Art.COLORS[block.color]
			if block.get("mark") == "sand":
				color = Color("#c39962")
			if block.has("claimed"):
				color = color.lerp(Color.WHITE, 0.55 if reduce_motion else snappedf(0.5 + 0.28 * sin(duration * 27.0), 0.05))
			if y == Board.PLAYABLE:
				color = color.darkened(0.68)
			art.box(rect, color.darkened(0.24), 7, color.lightened(0.13))
			if rect.size.y >= 11:
				art.box(rect.grow(-2.0).grow_individual(0, 0, 0, -2), color, 6)
			if block.color in elemental and y < Board.PLAYABLE:
				art.box(rect, Color.TRANSPARENT, 7, Color("#ffd096"), 2)
			if rect.size.y > 29:
				var mark: String = block.get("mark", "")
				var ink := Color("#f9f8ff") if y < Board.PLAYABLE else Color("#62626e")
				art.glyph(glyphs[block.color] if mark != "sand" else "~", raw.get_center(), 14, ink)
				if not mark.is_empty() and mark != "sand":
					var mark_color := Color("#1c1424") if mark != "ignite" else Color("#b73321")
					art.box(Rect2(rect.end.x - 13, rect.position.y + 1, 12, 13), mark_color, 3)
					art.text(str(ceili(block.fuse)) if mark == "bomb" else mark.substr(0, 1).to_upper(), Vector2(rect.end.x - 7, rect.position.y + 11), 9, Art.INK, true, true)
	var cursor_rect := Rect2(origin + Vector2(board.cursor) * TILE - Vector2(3, 3), Vector2(TILE * 2 + 2, TILE + 2)).intersection(FIELD.grow(-3))
	art.box(cursor_rect.grow(3).intersection(FIELD.grow(-1)), Color.TRANSPARENT, 11, Color(0.57, 0.37, 1, 0.29), 3)
	art.box(cursor_rect, Color(0.38, 0.24, 0.85, 0.08), 8, Color("#a67bff"), 3)
	if hint_time > 0 and hint.x >= 0:
		art.box(Rect2(origin + Vector2(hint) * TILE, Vector2(2 * TILE - 4, TILE - 4)), Color.TRANSPARENT, 7, Color("#ffd15f"), 3)
	if (board.top_occupied() or board.overflow) and not battle.bonus:
		art.box(FIELD, Color.TRANSPARENT, 14, Color("#ff4867"), 2)
		art.text("CEILING PRESSURE", Vector2(FIELD.get_center().x, FIELD.position.y + 23), 12, Color("#ff8395"), true, true)


func _draw_library() -> void:
	var keys := Data.ENEMIES.keys()
	var id: String = keys[selected_enemy]
	var enemy: Array = Data.ENEMIES[id]
	art.text("Encyclopedia", Vector2(640, 110), 43, Art.ACCENT, true, true)
	art.text("Every opponent is playable in practice. Practice never changes your saved route.", Vector2(640, 146), 16, Art.MUTED, true)
	art.box(Rect2(140, 182, 386, 505), Art.PANEL, 15, Art.BORDER)
	art.box(Rect2(543, 182, 595, 505), Art.PANEL, 15, Art.BORDER)
	var start := clampi(selected_enemy - 5, 0, keys.size() - 11)
	for j in 11:
		var index := start + j
		var definition: Array = Data.ENEMIES[keys[index]]
		_button(Rect2(155, 194 + j * 43, 320, 38), definition[0], func() -> void: selected_enemy = index, index == selected_enemy)
	_button(Rect2(482, 194, 31, 36), "^", func() -> void: selected_enemy = maxi(0, selected_enemy - 5))
	_button(Rect2(482, 624, 31, 36), "v", func() -> void: selected_enemy = mini(keys.size() - 1, selected_enemy + 5))
	art.text("%02d / %02d" % [selected_enemy + 1, keys.size()], Vector2(336, 681), 13, Art.MUTED, true, false, true)
	art.portrait(Rect2(584, 217, 132, 132), enemy[5], enemy[0], Color("#f77579"))
	art.text(enemy[0], Vector2(743, 249), 34, Art.INK, false, true)
	art.text("%d HP   |   Threat %d" % [enemy[1], enemy[2]], Vector2(744, 284), 17, Art.MUTED)
	art.text("%d XP   |   %d Gold" % [enemy[3], enemy[4]], Vector2(744, 311), 17, Color("#dcb46b"))
	for i in enemy[6].size():
		var move: Array = enemy[6][i]
		art.text("%s  /  %ds" % [move[0], move[1]], Vector2(586, 399 + i * 38), 20, Art.INK)
	_button(Rect2(584, 539, 120, 38), "Wizard", func() -> void: practice_warrior = false, false, true, not practice_warrior)
	_button(Rect2(717, 539, 120, 38), "Warrior", func() -> void: practice_warrior = true, false, true, practice_warrior)
	var pages := 2 if practice_warrior else 3
	_button(Rect2(851, 539, 150, 38), "Loadout  %d / %d" % [practice_page % pages + 1, pages], func() -> void: practice_page = (practice_page + 1) % pages)
	_button(Rect2(584, 599, 253, 47), "Practice encounter", _begin_practice, true)
	_center_button(723, "Back", func() -> void: scene = library_return)


func _item_line(id: String) -> String:
	var definition: Dictionary = Data.EQUIPMENT[id]
	var only: String = "" if definition.only == "" else "  (%s)" % definition.only.capitalize()
	return "%s  -  %s %s%s" % [definition.name, definition.rarity.capitalize(), Data.SLOT_NAMES[definition.slot], only]


func _item_card(rect: Rect2, id: String, action: Callable, footer := "", enabled := true) -> void:
	var definition: Dictionary = Data.EQUIPMENT[id]
	var tint: Color = Data.RARITY_COLORS[definition.rarity]
	var hover := enabled and rect.has_point(mouse_point)
	art.box(rect, Art.PANEL.lightened(0.08) if hover else Art.PANEL, 10, tint if enabled else Art.BORDER, 2 if hover else 1)
	art.text(definition.name, rect.position + Vector2(rect.size.x * 0.5, 26), 15 if definition.name.length() * 8.5 < rect.size.x else 12, tint, true, true)
	var only: String = "" if definition.only == "" else " / " + definition.only.capitalize()
	art.text("%s %s%s" % [definition.rarity.capitalize(), Data.SLOT_NAMES[definition.slot], only], rect.position + Vector2(rect.size.x * 0.5, 46), 11, Art.MUTED, true)
	var words: PackedStringArray = definition.text.split(" ")
	var line := ""
	var y := 72.0
	for word in words:
		if (line + " " + word).length() > floori(rect.size.x / 6.6):
			art.text(line, rect.position + Vector2(rect.size.x * 0.5, y), 12, Art.INK, true)
			y += 17
			line = word
		else:
			line = word if line.is_empty() else line + " " + word
	art.text(line, rect.position + Vector2(rect.size.x * 0.5, y), 12, Art.INK, true)
	if not footer.is_empty():
		art.text(footer, rect.position + Vector2(rect.size.x * 0.5, rect.size.y - 12), 13, Color("#ffc65b"), true, true)
	if enabled:
		toolbar.append([rect, action])


func _draw_service() -> void:
	art.text(node.kind, Vector2(640, 150), 46, Art.ACCENT, true, true)
	var held := PackedStringArray()
	for id: String in route.potions:
		held.append(Data.POTIONS[id][0])
	art.text("%d Gold   /   Potions: %s" % [route.gold, ", ".join(held) if not held.is_empty() else "none"], Vector2(640, 190), 16, Art.MUTED, true)
	if not service.text.is_empty():
		art.text(service.text, Vector2(640, 222), 16, Color("#ffc65b"), true)
	match node.kind:
		"Ally":
			art.portrait(Rect2(574, 260, 132, 132), "warrior", "Warrior", Art.ACCENT)
			art.text("A Warrior offers to join the party. He starts at level 1 with a Rusty Sword.", Vector2(640, 430), 18, Art.INK, true)
			_center_button(470, "Recruit Warrior", _recruit, true, route.party.size() < 2)
		"Shop":
			if service.has("assign"):
				var id: String = service.stock[service.assign]
				art.text("Who should equip %s?" % Data.EQUIPMENT[id].name, Vector2(640, 300), 20, Art.INK, true)
				_center_button(340, "Wizard", _buy.bind(service.assign, 0), true)
				_center_button(396, "Warrior", _buy.bind(service.assign, 1), true)
				_center_button(452, "Cancel", func() -> void: service.erase("assign"))
			else:
				for i in service.stock.size():
					var id: String = service.stock[i]
					var rect := Rect2(95 + i * 185, 250, 175, 250)
					if Data.POTIONS.has(id):
						var potion: Array = Data.POTIONS[id]
						var ok: bool = route.gold >= Data.POTION_PRICE and route.potions.size() < Data.MAX_POTIONS
						art.box(rect, Art.PANEL, 10, Data.RARITY_COLORS[potion[1]] if ok else Art.BORDER)
						art.text(potion[0], rect.position + Vector2(87, 26), 15, Data.RARITY_COLORS[potion[1]], true, true)
						art.text(potion[2], rect.position + Vector2(87, 72), 12, Art.INK, true)
						art.text("%d G" % Data.POTION_PRICE, rect.position + Vector2(87, 238), 13, Color("#ffc65b"), true, true)
						if ok:
							toolbar.append([rect, _buy.bind(i)])
					else:
						var price: int = Data.EQUIPMENT[id].price
						_item_card(rect, id, _buy.bind(i), "%d G" % price, route.gold >= price and not _eligible(id).is_empty())
		"Blacksmith":
			if service.has("result"):
				var result: String = service.result
				_item_card(Rect2(530, 250, 220, 170), result, Callable())
				_center_button(440, "Equip on %s" % _hero_name(service.hero), _take_forged.bind(true), true, Battle.can_equip(service.hero, result))
				_center_button(496, "Keep in inventory", _take_forged.bind(false))
			elif service.done:
				art.text("The forge cools. One forging per visit.", Vector2(640, 320), 18, Art.MUTED, true)
			else:
				art.text("Sacrifice an item and gold to forge a random item of the next rarity.", Vector2(640, 254), 16, Art.INK, true)
				var row := 0
				for hero_index in route.party.size():
					var hero: Dictionary = route.party[hero_index]
					var sources := []
					for slot: String in Battle.SLOTS:
						if hero.gear[slot] != null:
							sources.append([slot, hero.gear[slot]])
					for i in hero.trinkets.size():
						sources.append(["trinket%d" % i, hero.trinkets[i]])
					for i in hero.inventory.size():
						sources.append([i, hero.inventory[i]])
					for source: Array in sources:
						var id: String = source[1].id
						var rarity: String = Data.EQUIPMENT[id].rarity
						if not Data.FORGE_COSTS.has(rarity) or row >= 12:
							continue
						var cost: int = Data.FORGE_COSTS[rarity]
						var rect := Rect2(250 + (row % 2) * 395, 280 + floori(row / 2.0) * 46, 385, 40)
						_button(rect, "%s: %s  /  %d G" % [_hero_name(hero_index), Data.EQUIPMENT[id].name, cost], _forge.bind(hero_index, source[0]), false, route.gold >= cost)
						row += 1
				if row == 0:
					art.text("Nothing to forge.", Vector2(640, 320), 18, Art.MUTED, true)
		"Bonfire":
			art.text("Rest to heal 30% of max HP, or train to upgrade one ability.", Vector2(640, 254), 16, Art.INK, true)
			_center_button(280, "Rest and heal party", _rest, true)
			var row := 0
			for hero_index in route.party.size():
				for id: String in route.upgrade_options(hero_index):
					var next: String = Data.SPELLS[id][2] if hero_index == 0 else Data.SKILLS[id][2]
					var rect := Rect2(250 + (row % 2) * 395, 345 + floori(row / 2.0) * 46, 385, 40)
					_button(rect, "Upgrade %s  ->  %s" % [_ability_title(id), _ability_title(next)], _upgrade.bind(hero_index, id))
					if rect.has_point(mouse_point):
						art.text(_ability_text(hero_index, next), Vector2(640, 700), 13, Art.MUTED, true)
					row += 1
		"Shrine":
			var shrine: Array = Data.SHRINES[service.type]
			art.text(shrine[0], Vector2(640, 300), 28, Color("#ffd55f"), true, true)
			art.text(shrine[1], Vector2(640, 340), 18, Art.INK, true)
			_center_button(380, "Receive the blessing", _blessing, true)
		"Event":
			var event: Dictionary = service.event
			art.text(event.name, Vector2(640, 280), 28, Color("#51d6dd"), true, true)
			art.text(event.text, Vector2(640, 318), 17, Art.INK, true)
			if not service.done:
				for i in event.choices.size():
					var choice: Dictionary = event.choices[i]
					_center_button(350 + i * 90, choice.label, _event_choice.bind(i), i == 0)
					art.text(choice.text, Vector2(640, 412 + i * 90), 13, Art.MUTED, true)
	var blocked: bool = (node.kind == "Event" and not service.done) or service.has("result") or service.has("assign")
	_center_button(650, "Leave" if node.kind in ["Bonfire", "Shrine", "Ally"] else "Continue route", _advance_route, false, not blocked)


func _draw_step() -> void:
	var step: Dictionary = steps[0]
	match step.kind:
		"level":
			var hero_index: int = step.hero
			art.text("%s reached level %d!  Choose a %s to strengthen." % [_hero_name(hero_index), step.level, "element" if hero_index == 0 else "meter"], Vector2(640, 555), 17, Art.INK, true, true)
			var names := Data.WIZARD_COLORS if hero_index == 0 else Data.WARRIOR_COLORS
			var glyphs := Data.ELEMENT_GLYPHS if hero_index == 0 else Data.WARRIOR_GLYPHS
			for i in 6:
				var rect := Rect2(262 + i * 128, 578, 120, 50)
				var hero: Dictionary = route.party[hero_index]
				var value := "Lv %d" % hero.elements[i] if hero_index == 0 else "Max %d" % hero.max_meters[i]
				_button(rect, "", _choose_color.bind(i))
				art.glyph(glyphs[i], rect.position + Vector2(18, 25), 9, Art.COLORS[i])
				art.text(names[i], rect.position + Vector2(34, 22), 13, Art.INK, false, true)
				art.text(value, rect.position + Vector2(34, 40), 11, Art.MUTED)
		"learn":
			art.text("%s can learn a new %s:" % [_hero_name(step.hero), "spell" if step.hero == 0 else "skill"], Vector2(640, 555), 17, Art.INK, true, true)
			for i in step.options.size():
				var id: String = step.options[i]
				var rect := Rect2(640 - step.options.size() * 125 + i * 250, 575, 240, 60)
				_button(rect, _ability_title(id), _choose_learn.bind(id), true)
				if rect.has_point(mouse_point):
					art.text(_ability_text(step.hero, id), Vector2(640, 660), 13, Art.MUTED, true)
		"loot":
			art.text("Choose equipment", Vector2(640, 540), 17, Art.INK, true, true)
			for i in step.items.size():
				var id: String = step.items[i]
				_item_card(Rect2(640 - step.items.size() * 115 + i * 230, 553, 220, 150), id, _choose_loot.bind(id), "", not _eligible(id).is_empty())
			_button(Rect2(1075, 640, 120, 40), "Skip", _step_done.bind("Skipped equipment."))
		"assign":
			art.text("Who should equip %s?" % Data.EQUIPMENT[step.id].name, Vector2(640, 560), 18, Art.INK, true, true)
			_button(Rect2(416, 585, 210, 43), "Wizard", _assign.bind(0), true)
			_button(Rect2(654, 585, 210, 43), "Warrior", _assign.bind(1), true)
		"potion":
			art.text("Found a %s, but your belt is full. Replace one?" % Data.POTIONS[step.id][0], Vector2(640, 560), 17, Art.INK, true, true)
			for i in route.potions.size():
				_button(Rect2(268 + i * 190, 585, 180, 43), "Drop " + Data.POTIONS[route.potions[i]][0], _swap_potion.bind(i))
			_button(Rect2(838, 585, 170, 43), "Leave it", _swap_potion.bind(-1))


func _draw_result() -> void:
	if scene == "complete":
		art.text("Route Complete", Vector2(640, 339), 59, Art.ACCENT, true, true)
		art.text("You defeated the final boss and crossed all four biomes.", Vector2(640, 394), 20, Art.INK, true)
		_center_button(448, "Bonus Round", _start_bonus, true, not route.defeated.is_empty())
		_center_button(504, "Return to title", _title)
		return
	if scene == "bonus":
		art.text("Bonus Round Complete!", Vector2(640, 250), 50, Color("#ffd55f"), true, true)
		var any := false
		for i in 6:
			if battle.bonus_mana[i] > 0:
				any = true
			var p := Vector2(330 + (i % 3) * 230, 330 + floori(i / 3.0) * 60)
			art.glyph(Data.ELEMENT_GLYPHS[i], p, 10, Art.COLORS[i])
			art.text("%s  +%d" % [Data.WIZARD_COLORS[i], battle.bonus_mana[i]], p + Vector2(20, 7), 20, Art.INK, false, true)
		if not any:
			art.text("No resources earned this round.", Vector2(640, 470), 18, Art.MUTED, true)
		art.text("Score  %d" % battle.score, Vector2(640, 500), 18, Art.MUTED, true)
		_center_button(545, "Continue", _title, true)
		return
	var won := scene == "victory"
	var definition: Array = Data.ENEMIES[battle.enemies.back().id]
	var accent := Art.ACCENT if won else Color("#fc6681")
	art.text("Victory!" if won else "Defeat", Vector2(640, 175), 64, accent, true, true)
	art.portrait(Rect2(576, 205, 128, 128), definition[5], definition[0], accent, "defeat" if won else "victory")
	art.text(definition[0], Vector2(640, 360), 22, Art.INK, true, true)
	if won:
		art.text("+%d XP      +%d Gold      %d Score" % [battle.xp, battle.gold, battle.score], Vector2(640, 410), 24, Art.INK, true, true)
		art.text("Practice complete." if practice else reward_text, Vector2(640, 450), 16, Color("#ffc65b"), true)
		if not practice:
			var party_line := PackedStringArray()
			for i in route.party.size():
				var hero: Dictionary = route.party[i]
				party_line.append("%s Lv %d  %d/%d HP  %d/%d XP" % [_hero_name(i), hero.level, hero.hp, hero.max_hp, hero.xp, floori(100.0 * pow(1.2, hero.level - 1))])
			art.text("     ".join(party_line), Vector2(640, 485), 14, Art.MUTED, true)
		if not steps.is_empty():
			_draw_step()
		else:
			_center_button(562, "Back to encyclopedia" if practice else "Continue", _advance_route, true)
	else:
		if practice or difficulty < 2:
			_center_button(442, "Retry encounter", _retry, true)
		if not practice and not route.defeated.is_empty():
			_center_button(498, "Bonus Round", _start_bonus)
		_center_button(554, "Back to encyclopedia" if practice else "Return to title", _advance_route if practice else _title)


func _gear_tab() -> void:
	var editable := scene != "battle"
	var y := 318
	for hero_index in route.party.size():
		var hero: Dictionary = route.party[hero_index]
		art.text("%s gear%s" % [_hero_name(hero_index), "" if editable else "  (manage gear between fights)"], Vector2(388, y), 15, Art.ACCENT, false, true)
		y += 8
		var cells := []
		for slot: String in Battle.SLOTS:
			if hero.gear[slot] != null:
				cells.append([slot, hero.gear[slot], true])
		for i in hero.trinkets.size():
			cells.append([i, hero.trinkets[i], true])
		for i in hero.inventory.size():
			cells.append([i, hero.inventory[i], false])
		for j in cells.size():
			var cell: Array = cells[j]
			var rect := Rect2(388 + (j % 3) * 170, y + floori(j / 3.0) * 34, 164, 30)
			var definition: Dictionary = Data.EQUIPMENT[cell[1].id]
			var label: String = ("" if cell[2] else "+ ") + definition.name
			var action := (func() -> void: Battle.unequip(hero, cell[0]); _save()) if cell[2] else (func() -> void: Battle.equip(hero, hero.inventory.pop_at(cell[0])); _save())
			var allowed: bool = editable and (cell[2] or Battle.can_equip(hero_index, cell[1].id))
			_button(rect, label, action, false, allowed, cell[2])
			if rect.has_point(mouse_point):
				art.text(definition.text, Vector2(640, 704), 12, Art.MUTED, true)
		y += ceili(cells.size() / 3.0) * 34 + 26


func _draw_pause() -> void:
	draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0.02, 0.02, 0.05, 0.76))
	art.box(Rect2(360, 117, 560, 625), Color("#161627"), 18, Art.BORDER, 2)
	art.text("Paused", Vector2(640, 186), 42, Art.ACCENT, true, true)
	var tabs := ["Controls", "Abilities", "Party", "Gear"]
	for i in tabs.size():
		var tab: String = tabs[i]
		_button(Rect2(388 + i * 128, 219, 122, 36), tab, func() -> void: pause_tab = tab, false, true, tab == pause_tab)
	var lines := []
	match pause_tab:
		"Controls":
			lines = ["Arrows / WASD   Move the cursor", "Space / Enter   Swap across the cursor", "Shift   Raise the stack faster", "1-8   Cast abilities      Z X C   Use potions", "E   Equipment ability   Tab   Pick enemy", "Q (hold)   Switch hero   H   Hint   Esc   Pause"]
		"Abilities":
			var active := battle.active if scene == "battle" else 0
			for id: String in route.party[active].abilities:
				lines.append(_ability_title(id))
				lines.append("     " + _ability_text(active, id))
		"Party":
			var held := PackedStringArray()
			for id: String in route.potions:
				held.append(Data.POTIONS[id][0])
			lines.append("%d Gold  /  Potions: %s" % [route.gold, ", ".join(held) if not held.is_empty() else "none"])
			var bonus := route.shrine_bonus()
			for index in route.party.size():
				var hero: Dictionary = route.party[index]
				lines.append("%s   Level %d   %d/%d HP   %d XP" % [_hero_name(index), hero.level, hero.hp, hero.max_hp, hero.xp])
				var stats := PackedStringArray()
				for i in 6:
					stats.append("%s %d" % [Data.STAT_NAMES[i].substr(0, 3), Battle.total_stat(hero, i, bonus)])
				lines.append("     " + "  ".join(stats))
				var levels := PackedStringArray()
				for i in 6:
					levels.append("%s %d" % [(Data.WIZARD_COLORS if index == 0 else Data.WARRIOR_COLORS)[i], Battle.element_level(hero, i) if index == 0 else hero.max_meters[i]])
				lines.append("     " + "  ".join(levels))
			for entry: Dictionary in route.shrines:
				lines.append("%s  (%d fights left)" % [Data.SHRINES[entry.type][0], entry.fights])
			for entry: Dictionary in route.events:
				lines.append("Event: %s %s  (%d fight left)" % [entry.type.replace("_", " "), str(entry.value), entry.fights])
		"Gear":
			_gear_tab()
	for i in lines.size():
		art.text(lines[i], Vector2(388, 290 + i * (18 if pause_tab == "Abilities" else 22)), 13 if pause_tab == "Abilities" else 14, Art.INK)
	if pause_tab == "Gear":
		_button(Rect2(388, 694, 160, 38), "Resume", func() -> void: paused = false, true)
		return
	_center_button(600, "Resume", func() -> void: paused = false, true)
	_center_button(648, "Reduce motion: " + ("On" if reduce_motion else "Off"), func() -> void: reduce_motion = not reduce_motion)
	_center_button(696, "End practice" if practice else "Save checkpoint & quit", _title)
