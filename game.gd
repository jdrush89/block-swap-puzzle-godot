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
var reward_choices := []
var hint := Vector2i(-1, -1)
var hint_time := 0.0
var retry_party := []
var retry_potions := 0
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
		scene = "service"


func _start_battle(id: String, preview_seed := -1) -> void:
	var pack := Data.encounter(id)
	if not practice:
		pack = node.pack
	var scale := 1.0
	if not practice and node.kind == "Elite":
		scale = [0.5, 0.75, 1.0, 1.0][floori(route.column / 6.0)]
	var seed_number: int = hash([route.seed_value, route.column, lane, route.attempts]) if preview_seed < 0 else preview_seed
	retry_party = route.party.duplicate(true)
	retry_potions = route.potions
	battle = Battle.new(pack, route.party, difficulty, seed_number, scale)
	if practice:
		battle.active = 1 if practice_warrior else 0
	accumulator = 0.0
	fast_touch = false
	switch_touch = false
	hint_time = 0.0
	paused = false
	scene = "battle"


func _begin_practice() -> void:
	practice = true
	route = Route.new(randi(), difficulty)
	route.party.append(Battle.character(1, difficulty))
	route.party[0].abilities = [[0, 1, 2, 3], [4, 5, 6, 7], [8, 9, 10, 11]][practice_page % 3]
	route.party[1].abilities = [[0, 1, 2, 6], [3, 4, 5, 6]][practice_page % 2]
	_start_battle(Data.ENEMIES.keys()[selected_enemy])


func _finish_battle() -> void:
	fast_touch = false
	switch_touch = false
	if battle.result == "defeat":
		scene = "defeat"
		if not practice and difficulty >= 2:
			var error := Route.erase_save()
			if error != OK:
				error_message = "Could not clear the defeated run (%s)." % error_string(error)
			saved = Route.restore()
		return
	scene = "victory"
	reward_text = "No level rewards this encounter."
	reward_choices.clear()
	if not practice:
		route.gold += battle.gold + battle.chests * 15
		if battle.chests > 0:
			route.potions = mini(5, route.potions + battle.chests)
		var levels := route.award(battle.xp)
		if not levels.is_empty():
			reward_text = "Level up! HP, stats and a block level increased."
		elif battle.chests > 0:
			reward_text = "Treasure recovered: bonus gold and potions."
		else:
			reward_text = "Experience awarded to the party."
		if route.column == 0 or battle.chests > 0 or node.kind in ["Elite", "Boss"]:
			reward_choices = (["oak", "cloak"] if route.party.size() == 1 else ["iron", "shield"]) if route.column == 0 else ["sun", "jade"]


func _retry() -> void:
	route.party = retry_party.duplicate(true)
	route.potions = retry_potions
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


func _equip_reward(choice: int) -> void:
	if choice >= 0 and choice < reward_choices.size():
		var id: String = reward_choices[choice]
		var item: Array = Data.GEAR[id]
		var hero: Dictionary = route.party.back()
		if hero.gear.has(item[1]):
			var old: Array = Data.GEAR[hero.gear[item[1]]]
			hero.defense -= old[2]
			hero.power -= old[3]
		hero.gear[item[1]] = id
		hero.defense += item[2]
		hero.power += item[3]
		reward_text = "%s equipped on %s." % [item[0], "Wizard" if route.party.size() == 1 else "Warrior"]
	reward_choices.clear()


func _buy(kind: String) -> void:
	var price: int = {"Potion": 15, "Iron Charm": 30, "Forging": 25}.get(kind, 0)
	if route.gold < price:
		return
	if kind == "Potion":
		if route.potions >= 5:
			return
		route.potions += 1
	else:
		route.party[0].defense += 1
		if kind == "Forging":
			route.party[0].power += 1
	route.gold -= price


func _rest(upgrade: bool) -> void:
	for index in route.party.size():
		var hero: Dictionary = route.party[index]
		if upgrade:
			var id: int = hero.abilities[0]
			if not hero.upgrades.has(id):
				hero.upgrades.append(id)
			else:
				hero.power += 1
		else:
			hero.hp = mini(hero.max_hp, hero.hp + ceili(hero.max_hp * 0.4))
	_advance_route()


func _blessing() -> void:
	for hero: Dictionary in route.party:
		hero.hp = mini(hero.max_hp, hero.hp + 5)
		hero.elements[3] += 1
	_advance_route()


func _recruit() -> void:
	if route.party.size() == 1:
		route.party.append(Battle.character(1, difficulty))
	_advance_route()


func _learn(index: int, id: int) -> void:
	var hero: Dictionary = route.party[index]
	if hero.abilities.has(id):
		return
	if hero.abilities.size() == 4:
		hero.abilities.pop_back()
	hero.abilities.append(id)
	_advance_route()


func _potion() -> void:
	if route.potions > 0 and battle.party[battle.active].hp < battle.party[battle.active].max_hp:
		battle._heal(10)
		route.potions -= 1
		battle._tell("Restored health")


func _show_hint() -> void:
	if not battle.board.busy():
		var preferred := []
		if battle.active == 0:
			var active_spell: int = battle.party[0].abilities[0]
			var costs: Dictionary = Data.WIZARD[active_spell][2]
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
					KEY_1, KEY_2, KEY_3, KEY_4:
						battle.cast(key - KEY_1)
					KEY_5:
						_potion()
					KEY_TAB:
						battle.pick_target(battle.target + 1)
					KEY_H:
						_show_hint()
		"victory":
			if key in [KEY_1, KEY_2] and not event.echo and not reward_choices.is_empty():
				_equip_reward(key - KEY_1)
			elif key in [KEY_ENTER, KEY_SPACE] and not event.echo and reward_choices.is_empty():
				_advance_route()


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
		"victory", "defeat", "complete":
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
	var abilities := Data.WIZARD if battle.active == 0 else Data.WARRIOR
	var changing := battle.switch_progress > 0.0
	art.text("ACTIVE EFFECTS", Vector2(206, 164), 12, Art.MUTED, false, true)
	art.text("SPELLS" if battle.active == 0 else "SKILLS", Vector2(368, 164), 13, Art.MUTED, true, true)
	art.text(class_name_text, Vector2(496, 164), 13, Art.MUTED, true, true)
	var status_y := 189
	for name: String in battle.effects:
		if name == "Lightning hits" or not battle.has_effect(name):
			continue
		art.text(name, Vector2(206, status_y), 13, Art.ACCENT)
		status_y += 21
	if battle.bind > 0:
		art.text("Bound: %d" % battle.bind, Vector2(206, status_y), 13, Art.ACCENT)
		status_y += 21
	if battle.webs > 0:
		art.text("Webbed: %d" % battle.webs, Vector2(206, status_y), 13, Art.ACCENT)
	for slot in hero.abilities.size():
		var id: int = hero.abilities[slot]
		var action: Array = abilities[id]
		var rect := Rect2(300, 180 + slot * 62, 136, 54)
		var ready := battle.can_cast(slot)
		art.box(rect, Art.PANEL, 8, Art.ACCENT.darkened(0.4) if ready else Art.BORDER)
		art.text(str(slot + 1), rect.position + Vector2(11, 20), 14, Art.ACCENT, false, true, true)
		art.text(action[0] + (" +" if hero.upgrades.has(id) else ""), rect.position + Vector2(30, 20), 13, Art.INK, false, true)
		var costs: Dictionary = action[2]
		var x := 11.0
		for c: int in costs:
			art.glyph(glyphs[c], rect.position + Vector2(x + 4, 37), 6, Art.COLORS[c])
			art.text(str(costs[c]), rect.position + Vector2(x + 13, 42), 12, Art.INK)
			x += 26
		var remaining: float = battle.cooldowns[battle.active].get(id, 0.0) - battle.time
		if remaining > 0.0 or costs.is_empty():
			art.text("%ds" % ceili(remaining) if remaining > 0 else "Ready", rect.position + Vector2(79, 43), 11, Art.MUTED)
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
			label = "%.1fs" % maxf(0, 5.0 - 0.2 * hero.stats[4] - battle.switch_progress)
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
	art.text("MOVE   Arrows / WASD      SWAP   Space      RAISE   Shift      HINT   H", Vector2(640, 795), 14, Art.MUTED, true)
	_button(Rect2(25, 787, 106, 34), "Raise stack", func() -> void: fast_touch = true, fast_touch)
	_button(Rect2(143, 787, 89, 34), "Hint", _show_hint)
	_button(Rect2(1011, 785, 118, 38), "Potion (5)  %d" % route.potions, _potion, false, route.potions > 0)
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
	if board.top_occupied() or board.overflow:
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


func _draw_service() -> void:
	art.text(node.kind, Vector2(640, 226), 49, Art.ACCENT, true, true)
	art.text("%d Gold   /   %d Potions" % [route.gold, route.potions], Vector2(640, 276), 18, Art.MUTED, true)
	match node.kind:
		"Ally":
			art.portrait(Rect2(574, 300, 132, 132), "warrior", "Warrior", Art.ACCENT)
			art.text("A Warrior offers to join the party.", Vector2(640, 469), 18, Art.INK, true)
			_center_button(497, "Recruit Warrior", _recruit, true)
		"Shop":
			_center_button(347, "Buy potion  /  15 G", _buy.bind("Potion"), false, route.gold >= 15 and route.potions < 5)
			_center_button(403, "Iron Charm  /  30 G", _buy.bind("Iron Charm"), false, route.gold >= 30)
			art.text("Iron Charm adds 1 Wizard defense.", Vector2(640, 480), 16, Art.MUTED, true)
		"Blacksmith":
			_center_button(367, "Forge equipment  /  25 G", _buy.bind("Forging"), true, route.gold >= 25)
			art.text("Gain 1 Wizard defense and ability power.", Vector2(640, 445), 16, Art.MUTED, true)
		"Bonfire":
			_center_button(347, "Rest and heal party", _rest.bind(false), true)
			_center_button(403, "Upgrade starter ability", _rest.bind(true))
		"Shrine":
			_center_button(367, "Accept the blessing", _blessing, true)
			art.text("Restore 5 HP and increase Sun power.", Vector2(640, 447), 16, Art.MUTED, true)
		"Event":
			art.text("An inscription offers knowledge in exchange for an offering.", Vector2(640, 328), 16, Art.INK, true)
			var w_id := 2 + posmod(route.seed_value + route.column, Data.WIZARD.size() - 2)
			_center_button(363, "Learn " + Data.WIZARD[w_id][0], _learn.bind(0, w_id), true, not route.party[0].abilities.has(w_id))
			if route.party.size() > 1:
				var id := 3 + posmod(route.seed_value + route.column, Data.WARRIOR.size() - 3)
				_center_button(421, "Learn " + Data.WARRIOR[id][0], _learn.bind(1, id), false, not route.party[1].abilities.has(id))
			art.text("If your loadout is full, this replaces slot 4.", Vector2(640, 503), 14, Art.MUTED, true)
	_center_button(579, "Continue route", _advance_route)


func _draw_result() -> void:
	if scene == "complete":
		art.text("Route Complete", Vector2(640, 359), 59, Art.ACCENT, true, true)
		art.text("You defeated the final boss and crossed all four biomes.", Vector2(640, 414), 20, Art.INK, true)
		_center_button(488, "Return to title", _title, true)
		return
	var won := scene == "victory"
	var definition: Array = Data.ENEMIES[battle.enemies.back().id]
	var accent := Art.ACCENT if won else Color("#fc6681")
	art.text("Victory!" if won else "Defeat", Vector2(640, 205), 64, accent, true, true)
	art.portrait(Rect2(566, 238, 148, 148), definition[5], definition[0], accent, "defeat" if won else "victory")
	art.text(definition[0], Vector2(640, 420), 22, Art.INK, true, true)
	if won:
		art.text("+%d XP      +%d Gold      %d Score" % [battle.xp, battle.gold, battle.score], Vector2(640, 471), 24, Art.INK, true, true)
		art.text("Practice complete." if practice else reward_text, Vector2(640, 517), 16, Art.MUTED, true)
		if not reward_choices.is_empty():
			for i in reward_choices.size():
				var item: Array = Data.GEAR[reward_choices[i]]
				_button(Rect2(415 + i * 233, 553, 225, 45), "%d  %s  /  +1 %s" % [i + 1, item[0], "Defense" if item[2] else "Power"], _equip_reward.bind(i), true)
			_center_button(611, "Skip equipment", _equip_reward.bind(-1))
		else:
			_center_button(562, "Back to encyclopedia" if practice else "Continue", _advance_route, true)
	else:
		if practice or difficulty < 2:
			_center_button(492, "Retry encounter", _retry, true)
		_center_button(548, "Back to encyclopedia" if practice else "Return to title", _advance_route if practice else _title)


func _draw_pause() -> void:
	draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0.02, 0.02, 0.05, 0.76))
	art.box(Rect2(360, 137, 560, 585), Color("#161627"), 18, Art.BORDER, 2)
	art.text("Paused", Vector2(640, 216), 46, Art.ACCENT, true, true)
	for i in 3:
		var tab: String = ["Controls", "Abilities", "Party"][i]
		_button(Rect2(427 + i * 144, 249, 138, 38), tab, func() -> void: pause_tab = tab, false, true, tab == pause_tab)
	var lines := []
	match pause_tab:
		"Controls":
			lines = ["Arrows / WASD   Move the cursor", "Space / Enter   Swap across the cursor", "Shift   Raise the stack faster", "1–4   Cast abilities      5   Use potion", "Tab   Pick enemy      Q (hold)   Switch hero", "H   Show one match      Escape   Pause"]
		"Abilities":
			var active := battle.active if scene == "battle" else 0
			var list := Data.WIZARD if active == 0 else Data.WARRIOR
			for index: int in route.party[active].abilities:
				lines.append(list[index][0] + "  /  " + list[index][3])
		"Party":
			lines.append("%d Gold  /  %d Potions" % [route.gold, route.potions])
			for index in route.party.size():
				var hero: Dictionary = route.party[index]
				lines.append("%s   Level %d   %d/%d HP   %d XP" % ["Wizard" if index == 0 else "Warrior", hero.level, hero.hp, hero.max_hp, hero.xp])
				var items := PackedStringArray()
				for id: String in hero.gear.values():
					items.append(Data.GEAR[id][0])
				if not items.is_empty():
					lines.append("Equipped: " + ", ".join(items))
	for i in lines.size():
		art.text(lines[i], Vector2(426, 329 + i * 29), 16, Art.INK)
	_center_button(523, "Resume", func() -> void: paused = false, true)
	_center_button(574, "Reduce motion: " + ("On" if reduce_motion else "Off"), func() -> void: reduce_motion = not reduce_motion)
	_center_button(625, "End practice" if practice else "Save checkpoint & quit", _title)
	art.text("Route checkpoints resume before the current encounter.", Vector2(640, 695), 13, Art.MUTED, true)
