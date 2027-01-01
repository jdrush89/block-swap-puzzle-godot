extends Control

const Data = preload("res://catalog.gd")
const Board = preload("res://board.gd")
const Battle = preload("res://battle.gd")
const Route = preload("res://route.gd")
const Art = preload("res://art.gd")
const Symbols = preload("res://symbols.gd")
const AbilityFx = preload("res://ability_fx.gd")
const EnemyFx = preload("res://enemy_fx.gd")
const GearIcons = preload("res://gear_icons.gd")
const PotionIcons = preload("res://potion_icons.gd")
const BossEmblems = preload("res://boss_emblems.gd")
const ShopArt = preload("res://shop_art.gd")
const BonfireArt = preload("res://bonfire_art.gd")
const VIEW := Vector2(1280, 850)
const BOARD_POS := Vector2(584, 157)
const TILE := 45.0
const FIELD := Rect2(574, 146, 380, 520)
# Battle backdrop per region (Forest, Desert, Cave, Volcano).
const FOREST_BACKGROUND := "res://assets/backgrounds/forest.png"
const BATTLE_BACKGROUNDS := [FOREST_BACKGROUND, "res://assets/backgrounds/desert.png", "res://assets/backgrounds/cave.png", "res://assets/backgrounds/volcano.png"]
# Dark wash over each backdrop so the HUD reads: the bright desert needs much more than the night scenes.
const BACKGROUND_WASH := [0.28, 0.5, 0.22, 0.34]
# Map ground texture per region (Forest, Desert, Cave, Volcano), tiled under that region's columns.
const MAP_BACKGROUNDS := ["res://assets/map/forest.png", "res://assets/map/desert.png", "res://assets/map/cave.png", "res://assets/map/volcano.png"]
# Dark wash per map texture so nodes, paths and labels stand out; bright sand and lava need the most.
const MAP_WASH := [0.25, 0.52, 0.3, 0.5]
# Neighbouring regions cross-fade over one column, centred on their boundary.
const MAP_BAND := 1002.0
const MAP_BAND_X := 17.0
const MAP_BLEND := 167.0
# Thick wooden frame around the board so it stands out from the busy art.
const BOARD_FRAME := 14.0
# Dark panels behind each HUD group keep text legible over the backdrop.
# The battle HUD: hero panel on the left, board, enemy panel on the right and the bottom bar under them,
# all within BATTLE_CONTENT at the narrowest. A battle camera zooms it to fit the window with a little
# padding; on wider windows the side panels spread out by SPREAD each so the whole width is used.
const BATTLE_CONTENT := Rect2(212, 104, 1054, 734)
const BATTLE_PAD := 12.0
static var SPREAD := 0.0
# Area of the virtual view the window shows (popups stay inside it).
static var VISIBLE := Rect2(Vector2.ZERO, VIEW)
const SERVICES := {"Fight": "sword", "Elite": "bolt", "Boss": "skull", "Ally": "+", "Shop": "$", "Blacksmith": "anvil", "Bonfire": "fire", "Shrine": "spark", "Event": "?"}

var art: Art
var scene := "title"
var title_step := "attract"
var title_focus := 0
var paused := false
var pause_tab := "spells"
var pause_scroll := 0.0
var pause_view: Control
var pause_buttons := []
const PAUSE_STEP := 60.0
const SQUISH_RAMP := 3.0
const GARBAGE_COLORS := {"poison": Color("#507d39"), "tough": Color("#676580"), "confusion": Color("#8c5159"), "sand": Color("#b9965a"), "fire": Color("#a44f35"), "slime": Color("#609948"), "egg": Color("#a0809f"), "chest": Color("#cc914a"), "trick": Color("#6f40a6"), "bone": Color("#8a8295"), "sun": Color("#b58a1c")}
# Garbage landing shake (visual only): the board jolts down, then bounces and settles.
const SHAKE_TIME := 0.4 # seconds until the board is still again
const SHAKE_BASE := 2.5 # pixels for the smallest piece
const SHAKE_PER_CELL := 0.3 # extra pixels per garbage cell, so bigger pieces hit harder
const SHAKE_MAX := 10.0 # cap, also when several pieces land together
const SHAKE_FREQ := 40.0 # bounce speed in radians per second (about 2.5 bounces)
const PAUSE_GAP := 10.0
const PAUSE_BAR := 52.0
const ATTACK_NAME_Y := 704.0
# End-of-fight sequence (visual only; the fight is already decided when it starts).
const END_SETTLE_MIN := 0.35 # always let the final hit register
const END_SETTLE_MAX := 1.6 # stop waiting for long effects after this
const END_FLASH := 0.8 # the beaten side flashes, then shows its defeated portrait
const END_DROP := 0.45 # the wall falls over the board
const END_HOLD := 0.4 # the continue prompt fades in; the wall then waits for Enter or a click
var pause_hero := 0
var difficulty := Data.DEFAULT_DIFFICULTY
var route: Route
var saved: Route
var battle: Battle
var node: Dictionary
var battle_region := 0
var backdrops := {}
var lane := 0
var practice := false
var selected_enemy := 0
var practice_warrior := false
var practice_page := 0
var duration := 0.0
var shake_time := SHAKE_TIME
var effects: Array = []
var move_effects: Array = []
# Stone breaking off revealed garbage cells: {cell, kind, t}.
var shards: Array = []
# Weapon meter strikes in flight: {weapon, from, to, damage, color, t}.
var weapon_hits: Array = []
const WEAPON_HIT_TIME := 0.55
const SHARD_TIME := 0.45
var shake_power := 0.0
var accumulator := 0.0
var ending := {}
var last_alive: Array = []
var toolbar := []
var render_scale := 1.0
var render_origin := Vector2.ZERO
var map_offset := 0.0
var label_route: RefCounted
var label_layout := {}
var map_target := 0.0
# Reachable map node chosen with Up/Down (index into route.available()), or -1 for none.
var map_focus := -1
# Shop keyboard focus: a stock index, then stock.size() + belt slot; -1 for none.
var shop_focus := -1
# Eased 0..1 hover amount per map node, keyed by Vector2i(column, index).
var map_hover := {}
const HOVER_GROW := 0.2
const HOVER_SPEED := 6.0
var mouse_point := Vector2(-100, -100)
var fast_touch := false
var switch_touch := false
var drag_start := Vector2.ZERO
var dragging := false
var drag_distance := 0.0
var error_message := ""
var reward_text := ""
var reward_potion := "" # potion shown as an icon beside reward_text
var steps := []
# Post-fight experience bars: per hero {hero, level, xp, gained}, animated by xp_time.
var xp_gain: Array = []
var xp_time := 0.0
var result_info := {} # enemy/xp/gold/score shown on the result screen; survives Save & Quit
const XP_FILL_MIN := 0.7 # seconds for a small gain
const XP_PER_BAR := 0.75 # extra seconds per full bar filled, so level-ups read clearly
const XP_LEVEL_FLASH := 0.8 # how long LEVEL UP shows after the bar wraps
var service := {}
var hint := Vector2i(-1, -1)
var hint_time := 0.0
var retry_party := []
var retry_potions := []
var library_return := "title"
var reduce_motion := false
# Ability targeting: 0 asks for a target with 1-N badges, 1 always hits the first enemy, 2 the lowest HP.
const TARGET_MODES := ["Choose target", "First enemy", "Lowest HP"]
var target_mode := 0
var targeting := -1
var settings_path := "user://settings.cfg"


func _ready() -> void:
	art = Art.new(self)
	pause_view = Control.new()
	pause_view.clip_contents = true
	pause_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pause_view.visible = false
	pause_view.draw.connect(_draw_pause_content)
	add_child(pause_view)
	detail_view = Control.new()
	detail_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail_view.draw.connect(_draw_details)
	add_child(detail_view)
	load_settings()
	saved = Route.restore()
	if saved == null and FileAccess.file_exists(Route.save_path):
		error_message = "The saved route could not be opened."
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(dt: float) -> void:
	duration += dt
	hint_time = maxf(0.0, hint_time - dt)
	map_offset = lerpf(map_offset, map_target, minf(dt * 9.0, 1.0))
	if scene == "victory" and not paused:
		xp_time += dt
		_advance_doll(dt)
	if scene == "map" and not paused:
		_age_map_hover(dt)
	if targeting >= 0 and not can_target(targeting):
		targeting = -1
	if battle != null:
		battle.weapon_lowest = target_mode == 2
	if scene == "battle" and not paused:
		shake_time = minf(SHAKE_TIME, shake_time + dt)
		_age_effects(dt)
		if not ending.is_empty():
			_advance_ending(dt)
		else:
			accumulator += minf(dt, 0.25)
			while accumulator >= Battle.STEP and battle.result.is_empty():
				accumulator -= Battle.STEP
				last_alive = battle.living()
				battle.advance(fast_touch or Input.is_physical_key_pressed(KEY_SHIFT), switch_touch or Input.is_physical_key_pressed(KEY_Q))
			if battle.result == "bonus":
				_finish_battle()
			elif not battle.result.is_empty():
				_begin_ending()
	queue_redraw()


func _save() -> void:
	route.pending = {}
	if scene == "victory" and not practice:
		route.pending = result_info.merged({"steps": steps.duplicate(true), "xp_gain": xp_gain.duplicate(true), "text": reward_text, "potion": reward_potion})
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
	title_step = "menu"
	title_focus = 0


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
	if route.pending.is_empty():
		_open_map()
	else:
		_resume_victory()


# Reopen a victory screen saved by Save & Quit; its fight is already won and the route advanced.
func _resume_victory() -> void:
	var pending := route.pending
	scene = "victory"
	paused = false
	result_info = {"enemy": pending.enemy, "enemies": pending.get("enemies", [[pending.enemy, 1]]), "xp": pending.xp, "gold": pending.gold, "score": pending.score}
	steps = pending.steps.duplicate(true)
	xp_gain = pending.xp_gain.duplicate(true)
	xp_time = xp_duration()
	reward_text = pending.text
	reward_potion = pending.potion
	card_focus = -1
	dolls_up = false
	_next_step()


func _open_map() -> void:
	scene = "complete" if route.column >= Route.COLUMNS else "map"
	paused = false
	map_target = clampf((route.column - 1) * 167.0 - 92.0, 0, (Route.COLUMNS - 6) * 167.0)
	map_offset = map_target
	map_focus = -1
	map_hover.clear()
	_save()


func _select_node(index: int) -> void:
	if index not in route.available():
		return
	lane = index
	node = route.columns[route.column][index]
	if node.kind == "Fight" and route.flags.get("plant", false) and plant_ambush(route, index):
		# The fed Carnivorous Plant has grown, and it remembers the party.
		route.flags.erase("plant")
		node.pack = ["carnivorous_plant"]
		node.enemy = "carnivorous_plant"
		node.plant = true
	if node.kind in ["Fight", "Elite", "Boss"]:
		_start_battle(node.enemy)
	else:
		_open_service()


static func plant_ambush(map: RefCounted, index: int) -> bool:
	var roll := RandomNumberGenerator.new()
	roll.seed = hash([map.seed_value, map.column, index, "plant"])
	return roll.randf() < Data.PLANT_AMBUSH


func _start_battle(id: String, preview_seed := -1) -> void:
	var pack := Data.encounter(id)
	if not practice:
		pack = node.pack.duplicate()
		# Event effects can bring an extra foe (the taunted Bomb) into the next fight.
		for effect: Dictionary in route.events:
			if effect.type == "extra_enemy" and pack.size() < Data.MAX_ENEMIES:
				pack.append(effect.id)
	var scale := 1.0
	if not practice and (node.kind == "Elite" or node.get("elite", false)):
		scale = [0.5, 0.75, 1.0, 1.0][floori(route.column / 6.0)]
	if not practice and node.get("plant", false):
		scale = Data.PLANT_SCALE
	var seed_number: int = hash([route.seed_value, route.column, lane, route.attempts]) if preview_seed < 0 else preview_seed
	retry_party = route.party.duplicate(true)
	retry_potions = route.potions.duplicate()
	var options := {"potions": route.potions, "shrine": route.shrine_bonus(), "events": route.events}
	if not practice:
		var marks := {}
		if route.flags.get("cursed_blocks", false):
			marks.curse = Data.CURSED_BLOCKS
		if route.flags.get("pack_tactics", false):
			marks.wolf = Data.WOLF_BLOCKS
		if not marks.is_empty():
			options.marks = marks
		options.pet = route.companion
	battle = Battle.new(pack, route.party, difficulty, seed_number, scale, options)
	battle_region = enemy_region(id) if practice or not node.has("region") else int(node.region)
	if not practice and node.get("plant", false):
		battle._tell("The plant has grown, and it remembers you!")
	if practice:
		battle.active = 1 if practice_warrior else 0
	_enter_battle()


func _enter_battle() -> void:
	battle.board.garbage_landed.connect(_on_garbage_landed)
	battle.enemy_moved.connect(_on_enemy_moved)
	battle.board.garbage_revealed.connect(_on_garbage_revealed)
	battle.ability_used.connect(_on_ability_used)
	battle.weapon_struck.connect(_on_weapon_struck)
	weapon_hits.clear()
	effects.clear()
	move_effects.clear()
	shards.clear()
	ending = {}
	last_alive = battle.living()
	shake_time = SHAKE_TIME
	shake_power = 0.0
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


func _begin_ending() -> void:
	fast_touch = false
	switch_touch = false
	hint_time = 0.0
	var won := battle.result == "victory"
	ending = {"result": battle.result, "t": 0.0, "settle": -1.0, "landed": false,
		"enemies": last_alive.duplicate() if won else battle.living()}
	ending.shown = shown_enemies(ending.enemies)


# Enemies drawn in the enemy column, in slot order: the living, plus the encounter's original
# enemies after they fall (greyed out in their slot so nothing shifts). Fallen summons and splits
# leave, as they come and go. `standing` lists who counts as alive (the fight's last living during
# the ending).
func shown_enemies(standing := []) -> Array:
	if not ending.is_empty() and ending.has("shown"):
		return ending.shown
	var alive: Array = standing if not standing.is_empty() or not ending.is_empty() else battle.living()
	var shown := []
	for k in battle.enemies.size():
		var enemy: Dictionary = battle.enemies[k]
		if _index_of(alive, enemy) >= 0 or (k < battle.pack_size and battle.pack_size > 1):
			shown.append(enemy)
	return shown


static func _index_of(list: Array, enemy: Dictionary) -> int:
	for i in list.size():
		if is_same(list[i], enemy):
			return i
	return -1


# Where the `focus`-th of `count` living enemies is drawn. Battle signals count living enemies;
# fallen ones keep their slots, so map through whichever living list the signal counted.
func living_rect(focus: int, count: int) -> Rect2:
	var shown := shown_enemies()
	for alive: Array in [battle.living(), last_alive]:
		if alive.size() == count and focus >= 0 and focus < count:
			var slot := _index_of(shown, alive[focus])
			if slot >= 0:
				return enemy_rect(slot, shown.size())
	return enemy_rect(focus, count)


# Phase of the end-of-fight sequence and progress through it: settle, flash, drop, hold, done.
func ending_phase() -> Array:
	if ending.is_empty():
		return ["", 0.0]
	var t: float = ending.t
	var settle: float = ending.settle
	if settle < 0.0:
		return ["settle", t / END_SETTLE_MAX]
	for phase: Array in [["flash", END_FLASH], ["drop", END_DROP]]:
		if t < settle + phase[1]:
			return [phase[0], (t - settle) / phase[1]]
		settle += phase[1]
	# The wall stays up until the player continues.
	return ["hold", minf(1.0, (t - settle) / END_HOLD)]


func _advance_ending(dt: float) -> void:
	ending.t += dt
	if ending.settle < 0.0:
		var quiet := effects.is_empty() and move_effects.is_empty()
		if (ending.t >= END_SETTLE_MIN and quiet) or ending.t >= END_SETTLE_MAX:
			ending.settle = ending.t
	var phase: String = ending_phase()[0]
	if phase == "hold" and not ending.landed:
		ending.landed = true
		_on_garbage_landed(-1, 24)


# The beaten side keeps a hurt look while the last hit lands, flashes, then shows its defeated art.
func beaten_pose(phase: Array) -> String:
	if phase[0] == "settle" or (phase[0] == "flash" and phase[1] < 0.55 and not reduce_motion):
		return "damaged"
	return "defeat"


# Defeated look for portraits without defeated art: dimmed, with knocked-out eyes.
# A fallen enemy keeps its slot: its defeated portrait greyed out, an empty HP bar and "Defeated" in
# place of its move. No intent, cast bar, badges or click target.
func _draw_fallen(enemy: Dictionary, rect: Rect2, multiple: bool) -> void:
	var definition: Array = Data.ENEMIES[enemy.id]
	var s := rect.size.x
	var y := rect.position.y - 18
	art.text(definition[0], Vector2(rect.position.x + s * 0.5, y + 4), 10 if multiple else 14, Color(Art.MUTED, 0.6), true, true)
	art.portrait(rect, definition[5], definition[0], Color(Art.BORDER, 0.5), "defeat", true)
	if not art.has_pose(definition[5], "defeat"):
		_knocked_out(rect, true)
	_bar(Rect2(rect.position.x, y + s + 26, s, 9), 0.0, Color("#ff3057"))
	art.text("0 / %d HP" % enemy.max_hp, Vector2(rect.position.x + s * 0.5, y + s + 51), 11, Color(Art.MUTED, 0.7), true, false, true)
	art.text("Defeated", Vector2(rect.position.x + s * 0.5, y + s + 72), 10 if multiple else 12, Color(Art.MUTED, 0.8), true, true)


func _knocked_out(rect: Rect2, grey := false) -> void:
	art.box(rect.grow(-3), Color(0.05, 0.03, 0.1, 0.55), 11)
	var size := rect.size.x * 0.09
	for side in [-1.0, 1.0]:
		var eye := rect.get_center() + Vector2(side * rect.size.x * 0.17, -rect.size.y * 0.08)
		var mark := Color("#9a9aa6") if grey else Color("#ff5a6e")
		draw_line(eye - Vector2(size, size), eye + Vector2(size, size), mark, 3.0, true)
		draw_line(eye + Vector2(-size, size), eye + Vector2(size, -size), mark, 3.0, true)


func _beaten_flash(rect: Rect2, phase: Array, beaten: bool) -> void:
	if not beaten or phase[0] != "flash" or reduce_motion:
		return
	var blink: float = 1.0 if fmod(phase[1] * 6.0, 1.0) < 0.5 else 0.25
	var strength: float = snappedf(blink * (1.0 - phase[1] * 0.6), 0.05)
	art.box(rect.grow(-2), Color(1, 1, 1, 0.75 * strength), 11)


# Victory/Defeat wall bricks: SNES-style pixel art drawn at quarter resolution (95x130 for the
# 380x520 field) and upscaled 4x with nearest filtering. Each palette runs mortar, shadow, base,
# mid and highlight; Victory is cool slate, Defeat a dark blood-red stone.
const WALL_PIXEL := 4
const WALL_BRICK := Vector2i(24, 10)
const WALL_PALETTES := {
	true: [Color("#1a1830"), Color("#2c2c4a"), Color("#40406a"), Color("#55588a"), Color("#7a80b4"), Color("#b08a2c"), Color("#ffd55f")],
	false: [Color("#1a0c12"), Color("#381a24"), Color("#552834"), Color("#6e3644"), Color("#965064"), Color("#8a2232"), Color("#ff5a6e")],
}


static func _wall_hash(a: int, b: int, c := 0) -> int:
	var h := (a * 73856093) ^ (b * 19349663) ^ (c * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	return absi(h ^ (h >> 16))


# The wall image in palette indices: 0 mortar, 1 shadow, 2 base, 3 mid, 4 highlight, and the bottom
# trim in 5 (dark accent) and 6 (accent).
static func wall_pixels(won: bool) -> Array:
	var size := Vector2i(int(FIELD.size.x) / WALL_PIXEL, int(FIELD.size.y) / WALL_PIXEL)
	var rows := []
	for y in size.y:
		var row := PackedByteArray()
		row.resize(size.x)
		var brick_row := y / WALL_BRICK.y
		var ly := y % WALL_BRICK.y
		var shift := WALL_BRICK.x / 2 if brick_row % 2 == 1 else 0
		for x in size.x:
			var bx := x + shift
			var brick_col := bx / WALL_BRICK.x
			var lx := bx % WALL_BRICK.x
			var seed := _wall_hash(brick_row, brick_col, 1 if won else 2)
			var value := 0
			if lx != 0 and ly != 0:
				# Bricks vary between three base tones; edges catch light top-left, shade bottom-right.
				var tone: int = [2, 2, 3, 1][seed % 4]
				value = tone
				if ly == 1 or lx == 1:
					value = mini(tone + 1, 4) if tone > 1 else 3
					if ly == 1 and lx == 1:
						value = 4
				elif ly == WALL_BRICK.y - 1 or lx == WALL_BRICK.x - 1:
					value = maxi(tone - 1, 1)
				else:
					# Speckle: some bricks shade toward their bottom-right with an ordered checker dither,
					# and every brick gets sparse pits and glints.
					var noise := _wall_hash(x, y, seed) % 100
					if seed % 3 == 0 and (x + y) % 2 == 0 and lx + ly * 2 > WALL_BRICK.x - 2:
						value = maxi(tone - 1, 1)
					elif noise < 7:
						value = maxi(tone - 1, 1)
					elif noise > 95:
						value = mini(tone + 1, 4)
				# About one brick in six carries a jagged crack.
				if seed % 6 == 0 and lx > 2 and lx < WALL_BRICK.x - 2 and ly > 1 and ly < WALL_BRICK.y - 1:
					var start := 4 + seed % 10
					var crack := start + (ly * 2 + (ly % 2)) - 6
					if lx == crack:
						value = 0
					elif lx == crack + 1:
						value = mini(value + 1, 4)
			row[x] = value
		rows.append(row)
	# A two-pixel accent trim along the wall's bottom edge.
	for x in size.x:
		rows[size.y - 2][x] = 6 if x % 6 != 0 else 5
		rows[size.y - 1][x] = 5
	return rows


static func wall_image(won: bool) -> Image:
	var rows := wall_pixels(won)
	var palette: Array = WALL_PALETTES[won]
	var image := Image.create(rows[0].size(), rows.size(), false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in rows[y].size():
			image.set_pixel(x, y, palette[rows[y][x]])
	return image


func _wall_texture(won: bool) -> CanvasTexture:
	var key := "wall-%s" % won
	if not backdrops.has(key):
		var texture := CanvasTexture.new()
		texture.diffuse_texture = ImageTexture.create_from_image(wall_image(won))
		texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		backdrops[key] = texture
	return backdrops[key]


# Rect of the wall at this point of the sequence: above the board until it drops, then covering it.
func end_wall_rect(phase: Array) -> Rect2:
	var drop := 0.0
	match phase[0]:
		"drop":
			drop = 1.0 if reduce_motion else phase[1] * phase[1]
		"hold", "done":
			drop = 1.0
	return Rect2(FIELD.position - Vector2(0, FIELD.size.y * (1.0 - drop)), FIELD.size)


func _draw_end_wall(phase: Array) -> void:
	if phase[0] not in ["drop", "hold", "done"]:
		return
	var won: bool = ending.result == "victory"
	var wall := end_wall_rect(phase)
	var fade: float = snappedf(phase[1], 0.05) if reduce_motion and phase[0] == "drop" else 1.0
	var accent := Color("#ffd55f") if won else Color("#ff5a6e")
	var visible := wall.intersection(FIELD)
	if not visible.has_area():
		return
	var source := Rect2((visible.position - wall.position) / WALL_PIXEL, visible.size / WALL_PIXEL)
	draw_texture_rect_region(_wall_texture(won), visible, source, Color(1, 1, 1, fade))
	var plaque := Rect2(wall.get_center() - Vector2(150, 46), Vector2(300, 92))
	if FIELD.encloses(plaque):
		art.box(plaque, Color(Art.PANEL, 0.96 * fade), 14, Color(accent, fade), 3)
		art.text("VICTORY" if won else "DEFEAT", plaque.get_center() + Vector2(0, 16), 44, Color(accent, fade), true, true)
		if phase[0] == "hold":
			var prompt := (1.0 if reduce_motion else snappedf(phase[1], 0.05)) * fade
			var plate := wall_prompt_rect(plaque)
			# A dark SNES-style plate (hard shadow, double border) keeps the prompt readable over the bricks.
			art.box(Rect2(plate.position + Vector2(4, 4), plate.size), Color(0, 0, 0, 0.55 * prompt), 4)
			art.box(plate, Color(WALL_PROMPT_FILL, 0.97 * prompt), 4, Color(accent, prompt), 2)
			art.box(plate.grow(-4), Color.TRANSPARENT, 2, Color(1, 1, 1, 0.14 * prompt), 1)
			art.text(WALL_PROMPT, plate.get_center() + Vector2(0, 6), WALL_PROMPT_SIZE, Color(WALL_PROMPT_INK, prompt), true, true)


const WALL_PROMPT := "Press Enter or click to continue"
const WALL_PROMPT_SIZE := 15
const WALL_PROMPT_FILL := Color("#120d1c")
const WALL_PROMPT_INK := Color("#fff6d8")


# The plate behind the continue prompt, centred just below the VICTORY / DEFEAT plaque.
func wall_prompt_rect(plaque: Rect2) -> Rect2:
	var width := art.width_of(WALL_PROMPT, WALL_PROMPT_SIZE, true) + 36.0
	return Rect2(plaque.get_center().x - width * 0.5, plaque.end.y + 12, width, 34)


# Once the wall is down, Enter, Space or a click goes straight to the result screen.
func _skip_ending() -> void:
	if ending_phase()[0] == "hold":
		_finish_battle()


func _finish_battle() -> void:
	ending = {}
	fast_touch = false
	switch_touch = false
	if battle.result == "bonus":
		scene = "bonus"
		return
	if battle.result == "defeat":
		scene = "defeat"
		if not practice and difficulty >= Data.RETRY_DIFFICULTY:
			var error := Route.erase_save()
			if error != OK:
				error_message = "Could not clear the defeated run (%s)." % error_string(error)
			saved = Route.restore()
		return
	scene = "victory"
	result_info = {"enemy": battle.enemies.back().id, "enemies": victory_lineup(battle.enemies.map(func(e: Dictionary) -> String: return e.id), battle.pack_size), "xp": battle.xp, "gold": battle.gold, "score": battle.score}
	reward_text = ""
	reward_potion = ""
	steps.clear()
	doll_fly = {}
	dolls_up = false
	xp_gain.clear()
	xp_time = 0.0
	if practice:
		return
	route.gold += battle.gold
	var pack_ids := []
	for enemy: Dictionary in battle.enemies:
		pack_ids.append(enemy.id)
	var growth: Array = route.finish_fight(pack_ids)
	var before := []
	for hero: Dictionary in route.party:
		before.append([hero.level, hero.xp])
	var levels := route.award(battle.xp)
	for i in route.party.size():
		var gained: int = route.party[i].xp - before[i][1]
		for level in range(before[i][0], route.party[i].level):
			gained += Route.xp_needed(level)
		xp_gain.append({"hero": i, "level": before[i][0], "xp": before[i][1], "gained": gained})
	for level: Dictionary in levels:
		steps.append({"kind": "level", "hero": level.hero, "level": level.level})
		if level.level % 3 == 0:
			steps.append({"kind": "learn", "hero": level.hero})
	var bonus_loot := 1 if node.get("event_reward", "") == "loot" else 0
	if node.get("event_reward", "") == "raccoon":
		route.companion = "raccoon"
		growth.append("The raccoon joins your party! Hold Q to switch to him.")
	var drops := []
	if node.get("event_reward", "").begins_with("witch:"):
		for witch: String in node.event_reward.trim_prefix("witch:").split(","):
			var drop := route.beat_witch(witch)
			if drop == "potion-belt":
				growth.append("The Koala Witch flees, dropping a Potion Belt: you can carry %d potions." % Data.BELT_POTIONS)
			else:
				drops.append(drop)
				growth.append("The %s Witch flees to her sisters, dropping the %s." % [witch.capitalize(), Data.EQUIPMENT[drop].name])
	node.erase("event_reward")
	for i in 1 + battle.chests + bonus_loot:
		var picks := route.roll_equipment(roundi(battle.difficulty_total))
		if not picks.is_empty():
			steps.append({"kind": "loot", "items": picks})
	for drop: String in drops:
		steps.append({"kind": "loot", "items": [drop]})
	var brewed := route.party.any(func(hero: Dictionary) -> bool: return Battle.gear_value(hero, "cauldron") > 0.0)
	for i in 2 if node.kind == "Boss" else 1:
		var potion := route.roll_potion(roundi(battle.difficulty_total), brewed)
		if potion != "":
			steps.append({"kind": "potion", "id": potion})
	reward_text = "Experience and gold awarded." + ("" if growth.is_empty() else "  " + "  ".join(growth))
	_next_step()
	# The fight is won: advance now and save the pending rewards, so quitting can't lose or replay them.
	route.finish(lane)
	_save()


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
			reward_potion = step.id
			steps.pop_front()
			continue
		return


func _step_done(text := "") -> void:
	card_focus = -1
	if not text.is_empty():
		reward_text = text
		reward_potion = ""
	if not steps.is_empty() and steps[0].kind in ["loot", "assign"]:
		dolls_up = true
	steps.pop_front()
	_next_step()
	if scene == "victory" and not practice:
		_save()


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
	if not doll_fly.is_empty():
		return
	var heroes := _eligible(id)
	if heroes.size() > 1:
		var items: Array = steps[0].get("items", [id])
		steps[0] = {"kind": "assign", "id": id, "card": loot_card_rect(maxi(0, items.find(id)), items.size())}
		return
	if heroes.is_empty():
		_step_done()
		return
	_equip_reward(heroes[0], id)


func _assign(hero_index: int) -> void:
	if not doll_fly.is_empty():
		return
	var id: String = steps[0].id
	_equip_reward(hero_index, id)


const POTION_KEYS := ["Z", "X", "C", "B", "N", "M"]


# Gear ability buttons fill leftwards from beside the potions: E nearest, then R and F.
static func gear_button_rect(k: int) -> Rect2:
	return Rect2(612 - k * 168, 785, 160, 38)


# Six slots (the Potion Belt) shrink to fit before the Pause button.
static func potion_button_rect(i: int, count := 3) -> Rect2:
	if count > 3:
		return Rect2(781 + i * 58, 785, 54, 38)
	return Rect2(781 + i * 76, 785, 70, 38)


# The potion icon sits right of the hotkey letter, inside the button.
static func potion_icon_rect(button: Rect2) -> Rect2:
	var size := minf(button.size.y - 6.0, button.size.x - 26.0)
	return Rect2(button.end.x - size - 5.0, button.position.y + (button.size.y - size) * 0.5, size, size)


func _swap_potion(slot: int) -> void:
	var id: String = steps[0].id
	if slot >= 0:
		route.potions[slot] = id
		_step_done("Swapped in a %s." % Data.POTIONS[id][0])
		reward_potion = id
	else:
		_step_done("Left the potion behind.")


func _eligible(id: String) -> Array:
	var heroes := []
	for i in route.party.size():
		if Battle.can_equip(i, id):
			heroes.append(i)
	return heroes


# A reward equipped from the victory screen flies from its card into the hero's slot on the paper doll.
func _equip_reward(hero_index: int, id: String) -> void:
	var from := Rect2()
	if steps[0].kind == "loot":
		var items: Array = steps[0].items
		from = loot_card_rect(items.find(id), items.size())
	else:
		var card: Variant = steps[0].get("card")
		from = card if card is Rect2 else loot_card_rect(0, 1)
	var said := _give(hero_index, id)
	var slot := worn_slot(route.party[hero_index], id)
	if slot != "" and not reduce_motion:
		doll_fly = {"id": id, "hero": hero_index, "slot": slot, "from": Rect2(from.get_center() - Vector2(26, 60), Vector2(52, 52)), "t": 0.0}
	_step_done(said)


# Where a hero wears an item: a gear slot or "trinket0"/"trinket1", the last match ("" if not worn).
static func worn_slot(hero: Dictionary, id: String) -> String:
	var found := ""
	for slot: String in Battle.SLOTS:
		if hero.gear.get(slot) != null and hero.gear[slot].id == id:
			found = slot
	for k in hero.trinkets.size():
		if hero.trinkets[k].id == id:
			found = "trinket%d" % k
	return found


static func loot_card_rect(i: int, count: int) -> Rect2:
	return Rect2(640 - count * 115 + i * 230, 553, 220, 210)


# Paper doll: each hero in a T-pose outline with their gear slots around the body.
const DOLL_FLY := 0.6
const DOLL_SLOT := 42.0
const DOLL_SLOTS := ["helmet", "weapon1", "ring1", "weapon2", "ring2", "chest", "trinket0", "trinket1", "boots"]
const DOLL_LABELS := {"helmet": "Head", "weapon1": "Main", "ring1": "Ring", "weapon2": "Off", "ring2": "Ring", "chest": "Chest", "trinket0": "Trinket", "trinket1": "Trinket", "boots": "Feet"}
var doll_fly := {} # the reward flying into its slot: {id, hero, slot, from, t}
var dolls_up := false # equipment was chosen on this victory screen, so the dolls stay until it is left


# The filled doll slot under a point: [rect, id], or [] (a slot still awaiting its flying item counts as empty).
func doll_slot_at(point: Vector2) -> Array:
	if not dolls_shown():
		return []
	for hero_index in route.party.size():
		for slot: String in DOLL_SLOTS:
			var rect := doll_slot_rect(hero_index, slot)
			var id := doll_item(route.party[hero_index], slot)
			var landing: bool = not doll_fly.is_empty() and doll_fly.hero == hero_index and doll_fly.slot == slot
			if id != "" and not landing and rect.has_point(point):
				return [rect, id]
	return []


static func doll_panel(hero_index: int) -> Rect2:
	return Rect2(12 if hero_index == 0 else VIEW.x - 274, 156, 262, 404)


static func doll_slot_rect(hero_index: int, slot: String) -> Rect2:
	var p := doll_panel(hero_index).position
	var offsets := {"helmet": Vector2(110, 26), "weapon1": Vector2(6, 116), "ring1": Vector2(6, 164),
		"weapon2": Vector2(214, 116), "ring2": Vector2(214, 164), "chest": Vector2(40, 222),
		"trinket0": Vector2(180, 222), "trinket1": Vector2(180, 270), "boots": Vector2(110, 352)}
	return Rect2(p + offsets[slot], Vector2.ONE * DOLL_SLOT)


static func doll_item(hero: Dictionary, slot: String) -> String:
	if slot.begins_with("trinket"):
		var k := int(slot.trim_prefix("trinket"))
		return hero.trinkets[k].id if k < hero.trinkets.size() else ""
	var piece: Variant = hero.gear.get(slot)
	return piece.id if piece != null else ""


# The dolls appear once the player picks equipment and stay for the rest of the victory screen.
func dolls_shown() -> bool:
	if scene != "victory" or practice or not xp_done():
		return false
	return dolls_up or not doll_fly.is_empty() or (not steps.is_empty() and steps[0].kind in ["loot", "assign"])


func _advance_doll(dt: float) -> void:
	if doll_fly.is_empty():
		return
	doll_fly.t += dt
	if doll_fly.t >= DOLL_FLY:
		doll_fly = {}


func _draw_dolls() -> void:
	var doll_hover := doll_slot_at(mouse_point)
	for hero_index in route.party.size():
		var hero: Dictionary = route.party[hero_index]
		var panel := doll_panel(hero_index)
		var tint := Color("#8b7cf8") if hero_index == 0 else Color("#f59e3b")
		art.box(Rect2(panel.position + Vector2(5, 5), panel.size), Color(0, 0, 0, 0.45), 6)
		art.box(panel, Color(0.05, 0.04, 0.1, 0.9), 6, Color(tint, 0.75), 2)
		art.box(panel.grow(-5), Color.TRANSPARENT, 4, Color(1, 1, 1, 0.08), 1)
		art.text(_hero_name(hero_index), panel.position + Vector2(12, 22), 14, tint, false, true)
		_draw_outline(hero_index, panel.position, Color(tint.lightened(0.45), 0.85))
		for slot: String in DOLL_SLOTS:
			var rect := doll_slot_rect(hero_index, slot)
			var id := doll_item(hero, slot)
			var landing: bool = not doll_fly.is_empty() and doll_fly.hero == hero_index and doll_fly.slot == slot
			var hovered := id != "" and rect.has_point(mouse_point) and not landing
			var border: Color = Color("#ffd55f") if hovered else (Data.RARITY_COLORS[Data.EQUIPMENT[id].rarity] if id != "" and not landing else Color(tint, 0.45))
			art.box(rect, Color("#0c0a16"), 4, border, 2)
			if id == "" or landing:
				art.text(DOLL_LABELS[slot], rect.get_center() + Vector2(0, 4), 9, Art.MUTED.darkened(0.2), true)
			else:
				GearIcons.draw(art.canvas, id, rect.grow(-4))
	if not doll_fly.is_empty():
		var target := doll_slot_rect(doll_fly.hero, doll_fly.slot)
		var t: float = clampf(doll_fly.t / DOLL_FLY, 0.0, 1.0)
		var ease := 1.0 - pow(1.0 - t, 3.0)
		var from: Rect2 = doll_fly.from
		var pos := from.position.lerp(target.position, ease) + Vector2(0, -70.0 * sin(PI * t))
		var size := from.size.lerp(target.size, ease)
		art.box(Rect2(pos, size).grow(3), Color(1, 0.84, 0.37, 0.25 + 0.35 * (1.0 - t)), 6)
		GearIcons.draw(art.canvas, doll_fly.id, Rect2(pos, size))
	if not doll_hover.is_empty() and not stat_details:
		_draw_doll_tip(doll_hover[0], doll_hover[1])


func _draw_doll_tip(rect: Rect2, id: String) -> void:
	var definition: Dictionary = Data.EQUIPMENT[id]
	var lines := art.wrap(definition.text, COMPARE_W - 28, 12)
	var popup := compare_popup_rect(rect, Vector2(COMPARE_W, 64 + lines.size() * 16 + 20))
	art.box(popup.grow(3), Color(0, 0, 0, 0.35), 8)
	art.box(popup, Color("#17142a"), 6, Data.RARITY_COLORS[definition.rarity], 2)
	GearIcons.draw(art.canvas, id, Rect2(popup.position + Vector2(12, 10), Vector2(32, 32)))
	art.text(definition.name, popup.position + Vector2(52, 26), 14, Data.RARITY_COLORS[definition.rarity], false, true)
	art.text("%s %s" % [definition.rarity.capitalize(), Data.SLOT_NAMES[definition.slot]], popup.position + Vector2(52, 42), 11, Art.MUTED)
	for k in lines.size():
		art.text(lines[k], popup.position + Vector2(14, 66 + k * 16), 12, Art.INK)
	art.text("V: stat details", Vector2(popup.end.x - 14 - art.width_of("V: stat details", 10), popup.end.y - 8), 10, Art.MUTED)


static func _oval(c: Vector2, rx: float, ry: float, from := 0.0, to := TAU, points := 28) -> PackedVector2Array:
	var list := PackedVector2Array()
	for i in points + 1:
		var a := from + (to - from) * i / points
		list.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return list


# T-pose outlines in panel space (panel is 262 x 404): a frog for the Wizard, a giraffe for the Warrior.
func _draw_outline(hero_index: int, o: Vector2, ink: Color) -> void:
	var w := 2.0
	var lines: Array = []
	if hero_index == 0:
		lines.append(_oval(o + Vector2(131, 112), 38, 25))
		lines.append(_oval(o + Vector2(110, 88), 11, 11))
		lines.append(_oval(o + Vector2(152, 88), 11, 11))
		lines.append(_oval(o + Vector2(131, 116), 18, 6, 0.15, PI - 0.15, 10))
		lines.append(_oval(o + Vector2(131, 196), 38, 56))
		lines.append(_oval(o + Vector2(131, 206), 22, 34))
		for side: float in [-1.0, 1.0]:
			var sx := 131.0 + side * 34.0
			lines.append(PackedVector2Array([o + Vector2(sx, 150), o + Vector2(131 + side * 60, 150), o + Vector2(131 + side * 60, 162), o + Vector2(sx, 166)]))
			for f in 3:
				lines.append(_oval(o + Vector2(131 + side * (66 + f * 2), 149 + f * 6), 5, 3.5))
			lines.append(PackedVector2Array([o + Vector2(131 + side * 16, 248), o + Vector2(131 + side * 32, 290), o + Vector2(131 + side * 22, 322), o + Vector2(131 + side * 30, 336)]))
			lines.append(PackedVector2Array([o + Vector2(131 + side * 28, 242), o + Vector2(131 + side * 44, 290), o + Vector2(131 + side * 34, 322), o + Vector2(131 + side * 44, 336)]))
			lines.append(PackedVector2Array([o + Vector2(131 + side * 24, 336), o + Vector2(131 + side * 34, 346), o + Vector2(131 + side * 46, 338), o + Vector2(131 + side * 58, 346), o + Vector2(131 + side * 62, 334), o + Vector2(131 + side * 24, 336)]))
	else:
		lines.append(_oval(o + Vector2(131, 92), 15, 19))
		lines.append(_oval(o + Vector2(131, 104), 10, 8))
		for side: float in [-1.0, 1.0]:
			lines.append(PackedVector2Array([o + Vector2(131 + side * 6, 75), o + Vector2(131 + side * 9, 60)]))
			lines.append(_oval(o + Vector2(131 + side * 9, 58), 3.5, 3.5))
			lines.append(PackedVector2Array([o + Vector2(131 + side * 14, 82), o + Vector2(131 + side * 25, 78), o + Vector2(131 + side * 15, 88)]))
			lines.append(PackedVector2Array([o + Vector2(131 + side * 8, 110), o + Vector2(131 + side * 9, 146)]))
			var sx := 131.0 + side * 30.0
			lines.append(PackedVector2Array([o + Vector2(sx, 150), o + Vector2(131 + side * 62, 150), o + Vector2(131 + side * 62, 160), o + Vector2(sx, 164)]))
			lines.append(_oval(o + Vector2(131 + side * 68, 155), 6, 6))
			lines.append(PackedVector2Array([o + Vector2(131 + side * 8, 250), o + Vector2(131 + side * 10, 330)]))
			lines.append(PackedVector2Array([o + Vector2(131 + side * 24, 246), o + Vector2(131 + side * 26, 330)]))
			lines.append(PackedVector2Array([o + Vector2(131 + side * 6, 330), o + Vector2(131 + side * 30, 330), o + Vector2(131 + side * 30, 340), o + Vector2(131 + side * 6, 340), o + Vector2(131 + side * 6, 330)]))
		lines.append(_oval(o + Vector2(131, 198), 32, 54))
		for spot: Vector2 in [Vector2(118, 180), Vector2(144, 196), Vector2(124, 222), Vector2(146, 168), Vector2(131, 126)]:
			lines.append(_oval(o + spot, 6, 5, 0.0, TAU, 8))
	for line: PackedVector2Array in lines:
		draw_polyline(line, ink, w, true)


# Equips an item; a trinket over the limit waits in the inventory while the player picks a swap.
func _give(hero_index: int, id: String) -> String:
	var bounced := route.give(hero_index, id)
	if bounced.is_empty():
		return "%s equipped %s." % [_hero_name(hero_index), Data.EQUIPMENT[id].name]
	trinket_queue.append({"hero": hero_index, "owner": hero_index, "piece": bounced})
	return "The %s already wears %d trinkets." % [_hero_name(hero_index), Data.MAX_TRINKETS]


# Pending trinket choices, oldest first: {hero, owner (whose inventory holds it), piece}.
var trinket_queue: Array = []
var trinket_focus := -1
const TRINKET_PANEL := Rect2(300, 150, 680, 500)


func trinket_modal() -> bool:
	return not trinket_queue.is_empty()


# The choice's buttons: [rect, label, action]. One Swap per worn trinket, then Keep in inventory.
func trinket_buttons() -> Array:
	if trinket_queue.is_empty():
		return []
	var entry: Dictionary = trinket_queue[0]
	var hero: Dictionary = route.party[entry.hero]
	var list := []
	for k in hero.trinkets.size():
		list.append([Rect2(TRINKET_PANEL.end.x - 150, trinket_row(k).position.y + 18, 120, 38), "Swap", _trinket_swap.bind(k)])
	list.append([Rect2(TRINKET_PANEL.get_center().x - 150, TRINKET_PANEL.end.y - 62, 300, 42), "Keep it in the inventory", _trinket_keep])
	return list


func trinket_row(k: int) -> Rect2:
	return Rect2(TRINKET_PANEL.position.x + 24, TRINKET_PANEL.position.y + 236 + k * 90, TRINKET_PANEL.size.x - 48, 74)


func _trinket_swap(slot: int) -> void:
	var entry: Dictionary = trinket_queue.pop_front()
	var old: String = Data.EQUIPMENT[route.party[entry.hero].trinkets[slot].id].name
	if route.swap_trinket(entry.hero, entry.owner, entry.piece, slot):
		_trinket_note("The %s swapped %s for %s." % [_hero_name(entry.hero), old, Data.EQUIPMENT[entry.piece.id].name])
	trinket_focus = -1
	_save()


func _trinket_keep() -> void:
	var entry: Dictionary = trinket_queue.pop_front()
	_trinket_note("%s is in the inventory." % Data.EQUIPMENT[entry.piece.id].name)
	trinket_focus = -1
	_save()


func _trinket_note(text: String) -> void:
	if scene == "service":
		service.text = text


func _trinket_key(key: int) -> void:
	var buttons := trinket_buttons()
	var index := -1
	if key >= KEY_1 and key <= KEY_9:
		index = key - KEY_1
	elif key in [KEY_UP, KEY_W, KEY_DOWN, KEY_S, KEY_TAB]:
		var step := -1 if key in [KEY_UP, KEY_W] else 1
		trinket_focus = posmod(trinket_focus + step, buttons.size()) if trinket_focus >= 0 else (0 if step > 0 else buttons.size() - 1)
	elif key in [KEY_ENTER, KEY_SPACE] and trinket_focus >= 0:
		index = trinket_focus
	elif key == KEY_ESCAPE:
		index = buttons.size() - 1
	if index >= 0 and index < buttons.size():
		buttons[index][2].call()


func _draw_trinket_choice() -> void:
	var entry: Dictionary = trinket_queue[0]
	var hero: Dictionary = route.party[entry.hero]
	card_focus = -1
	art.box(_screen_rect(), Color(0.02, 0.01, 0.05, 0.72), 0)
	var panel := TRINKET_PANEL
	art.box(Rect2(panel.position + Vector2(6, 6), panel.size), Color(0, 0, 0, 0.5), 6)
	art.box(panel, Color("#140f22"), 6, Color("#ffd55f"), 3)
	art.box(panel.grow(-6), Color.TRANSPARENT, 4, Color(1, 1, 1, 0.12), 1)
	art.text("Trinket limit", Vector2(panel.get_center().x, panel.position.y + 42), 26, Color("#ffd55f"), true, true)
	art.text("The %s can wear %d trinkets. Swap one out, or keep the new one in the inventory." % [_hero_name(entry.hero), Data.MAX_TRINKETS], Vector2(panel.get_center().x, panel.position.y + 70), 14, Art.INK, true)
	var fresh := Rect2(panel.position.x + 24, panel.position.y + 92, panel.size.x - 48, 100)
	_trinket_card(fresh, entry.piece.id, "New", Color("#4ade80"))
	compare_cards.append([fresh, entry.piece.id])
	art.text("Worn", Vector2(panel.position.x + 30, panel.position.y + 224), 13, Art.MUTED, false, true)
	for k in hero.trinkets.size():
		_trinket_card(trinket_row(k), hero.trinkets[k].id, "", Color("#ffc65b"))
	var buttons := trinket_buttons()
	for k in buttons.size():
		_button(buttons[k][0], buttons[k][1], buttons[k][2], k == buttons.size() - 1 and trinket_focus < 0, true, k == trinket_focus)
	art.text("1-%d choose   ·   hover the new trinket to compare, V for stat details" % buttons.size(), Vector2(panel.get_center().x, panel.end.y - 8), 11, Art.MUTED, true)


func _trinket_card(rect: Rect2, id: String, tag: String, tint: Color) -> void:
	var definition: Dictionary = Data.EQUIPMENT[id]
	art.box(rect, Color("#1d1730"), 6, Color(tint, 0.6), 2)
	GearIcons.draw(art.canvas, id, Rect2(rect.position + Vector2(12, 12), Vector2(46, 46)))
	art.text(definition.name, rect.position + Vector2(72, 28), 16, Data.RARITY_COLORS[definition.rarity], false, true)
	art.text(tag, Vector2(rect.end.x - 16 - art.width_of(tag, 12, true), rect.position.y + 24), 12, tint, false, true)
	var lines := art.wrap(definition.text, rect.size.x - (250 if tag != "New" else 100), 12)
	for i in mini(lines.size(), 3):
		art.text(lines[i], rect.position + Vector2(72, 48 + i * 16), 12, Art.INK.darkened(0.08))


func _hero_name(index: int) -> String:
	return "Wizard" if index == 0 else "Warrior"


func _ability_title(id: String) -> String:
	return Data.SPELLS[id][0] if Data.SPELLS.has(id) else Data.SKILLS[id][0]


func _ability_text(hero_index: int, id: String) -> String:
	var ritual := " Lv 3 (Ritual): +50% damage and effect time, 25% shorter cooldown." if route.party[hero_index].get("ritual", []).has(id) else ""
	if hero_index == 0:
		var levels := []
		for color in 6:
			levels.append(Battle.element_level(route.party[0], color))
		return Data.spell_text(id, levels) + ritual
	return Data.SKILLS[id][3] + ritual


func _retry() -> void:
	route.party = retry_party.duplicate(true)
	route.potions = retry_potions.duplicate()
	if difficulty <= Data.FULL_HP_RETRY:
		for hero: Dictionary in route.party:
			hero.hp = hero.max_hp
	route.attempts += 1
	_start_battle(battle.enemies[0].id)


func _advance_route() -> void:
	if practice:
		scene = "library"
	else:
		if scene != "victory":
			route.finish(lane)
		_open_map()


func _open_service() -> void:
	card_focus = -1
	service = {"done": false, "text": ""}
	match node.kind:
		"Shop":
			service.stock = route.shop_stock()
			shop_focus = -1
		"Shrine":
			service.type = route.roll_shrine()
		"Event":
			service.event = route.event_for(node.region, lane)
			service.done = service.event.get("shop", false)
			service.bought = []
			service.give = []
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
		_give(heroes[0] if hero_index < 0 else hero_index, id)
	service.erase("assign")
	service.stock.remove_at(index)
	service.text = "Purchased %s." % (Data.POTIONS[id][0] if Data.POTIONS.has(id) else Data.EQUIPMENT[id].name)


# Blacksmith: every forgeable piece a hero has, equipped (gear and trinkets) or in the inventory,
# as [source, id] where source is what Route.forge takes.
static func forge_sources(hero: Dictionary) -> Array:
	var sources := []
	for slot: String in Battle.SLOTS:
		if hero.gear[slot] != null:
			sources.append([slot, hero.gear[slot].id])
	for i in hero.trinkets.size():
		sources.append(["trinket%d" % i, hero.trinkets[i].id])
	for i in hero.inventory.size():
		sources.append([i, hero.inventory[i].id])
	return sources.filter(func(entry: Array) -> bool: return Data.FORGE_COSTS.has(Data.EQUIPMENT[entry[1]].rarity))


const FORGE_ROWS := 8
const FORGE_TOP := 276.0
const FORGE_PITCH := 42.0


# Each hero gets a column of their own, so one hero's gear can't push another's off the list.
static func forge_column(hero_index: int, heroes: int) -> Rect2:
	var x := 447.0 if heroes == 1 else 250.0 + hero_index * 395.0
	return Rect2(x, FORGE_TOP, 385, 26 + FORGE_ROWS * FORGE_PITCH)


func forge_pages(hero_index: int) -> int:
	return maxi(1, ceili(forge_sources(route.party[hero_index]).size() / float(FORGE_ROWS)))


func _forge_page(hero_index: int, step: int) -> void:
	var pages: Dictionary = service.get("pages", {})
	pages[hero_index] = posmod(pages.get(hero_index, 0) + step, forge_pages(hero_index))
	service.pages = pages


# The forge buttons on screen: [rect, hero, source, id] for each hero's current page.
func forge_rows() -> Array:
	var rows := []
	for hero_index in route.party.size():
		var column := forge_column(hero_index, route.party.size())
		var sources := forge_sources(route.party[hero_index])
		var page: int = mini(service.get("pages", {}).get(hero_index, 0), forge_pages(hero_index) - 1)
		for k in range(page * FORGE_ROWS, mini(sources.size(), (page + 1) * FORGE_ROWS)):
			var rect := Rect2(column.position.x, column.position.y + 26 + (k - page * FORGE_ROWS) * FORGE_PITCH, column.size.x, FORGE_PITCH - 6)
			rows.append([rect, hero_index, sources[k][0], sources[k][1]])
	return rows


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
		service.text = _give(hero_index, service.result)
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
	var option: Dictionary = service.event.choices[choice]
	if not event_choice_open(choice):
		return
	match option.get("cost", ""):
		"potion":
			if route.potions.size() > 1:
				service.pick = {"kind": "potion", "choice": choice}
				return
			_resolve_event(choice, 0)
		"weapon":
			var weapons := route.weapon_choices()
			if weapons.size() > 1:
				service.pick = {"kind": "weapon", "choice": choice}
				return
			_resolve_event(choice, [weapons[0][0], weapons[0][1]])
		"hp":
			var donors := hp_donors()
			if donors.size() > 1:
				service.pick = {"kind": "hp", "choice": choice}
				return
			_resolve_event(choice, donors[0])
		"ally":
			var allies := route.sacrifices()
			if allies.size() > 1:
				service.pick = {"kind": "ally", "choice": choice}
				return
			_resolve_event(choice, allies[0])
		_:
			_resolve_event(choice, null)


func _resolve_event(choice: int, paid: Variant) -> void:
	var event: Dictionary = service.event
	service.erase("pick")
	var out := route.resolve_event(event, choice, paid, lane)
	if out.is_empty():
		return
	if event.get("shop", false):
		service.bought.append(choice)
		service.text = out.text
	else:
		service.outcome = out
		service.text = ""
		service.done = not out.has("fight") and not out.get("backtrack", false)
	for id: String in out.items:
		if id != "":
			service.give.append(id)
	if out.get("obelisk", false):
		service.done = false
		service.obelisk = {"hero": -1, "forgot": "", "log": []}
		_obelisk_next()
	_give_next()


# The Obelisk walks each hero through forgetting one ability, then upgrading a different one.
func _obelisk_next() -> void:
	var ob: Dictionary = service.obelisk
	ob.forgot = ""
	ob.hero += 1
	while ob.hero < route.party.size() and route.obelisk_forgets(ob.hero).is_empty() and route.obelisk_upgrades(ob.hero, "").is_empty():
		ob.log.append("The %s has nothing the obelisk wants." % _hero_name(ob.hero))
		ob.hero += 1
	if ob.hero >= route.party.size():
		service.outcome.text += " " + " ".join(ob.log)
		service.erase("obelisk")
		service.done = true
		return
	ob.forgetting = not route.obelisk_forgets(ob.hero).is_empty()


func _obelisk_forget(id: String) -> void:
	service.obelisk.forgot = id
	service.obelisk.forgetting = false


func _obelisk_back() -> void:
	service.obelisk.forgot = ""
	service.obelisk.forgetting = true


func _obelisk_upgrade(id: String) -> void:
	var ob: Dictionary = service.obelisk
	var who := _hero_name(ob.hero)
	var parts := []
	if ob.forgot != "":
		parts.append("forgot %s" % ability_name(ob.forgot))
	if id != "":
		parts.append("upgraded %s" % ability_name(id))
	route.obelisk(ob.hero, ob.forgot, id)
	ob.log.append("The %s %s." % [who, " and ".join(parts)])
	_obelisk_next()


static func ability_name(id: String) -> String:
	return Data.SPELLS[id][0] if Data.SPELLS.has(id) else (Data.SKILLS[id][0] if Data.SKILLS.has(id) else id)


# Event items go straight to the one hero who can use them, or ask who takes them.
func _give_next() -> void:
	while not service.give.is_empty():
		var id: String = service.give[0]
		var heroes := _eligible(id)
		if heroes.size() > 1:
			return
		service.give.pop_front()
		if heroes.size() == 1:
			_give(heroes[0], id)


func _event_assign(hero_index: int) -> void:
	if service.get("give", []).is_empty():
		return
	_give(hero_index, service.give.pop_front())
	_give_next()


func _event_fight() -> void:
	var out: Dictionary = service.outcome
	node.pack = out.fight.duplicate()
	node.enemy = out.fight[0]
	node.elite = Data.ELITES.any(func(list: Array) -> bool: return list.has(out.fight[0]))
	node.event_reward = out.get("reward", "")
	_start_battle(out.fight[0])


# Whether a choice can be taken now, and if not, why.
func event_choice_block(choice: int) -> String:
	var event: Dictionary = service.event
	var option: Dictionary = event.choices[choice]
	if event.get("shop", false):
		if service.bought.has(choice):
			return "Sold"
		if route.gold < option.get("price", 0):
			return "Not enough gold"
		if option.has("potion") and route.potions.size() >= route.max_potions():
			return "Potion belt full"
		return ""
	if event.has("witch") and route.witches_hostile() and option.id != "fight":
		return "She won't bargain with you now"
	match option.get("cost", ""):
		"potion":
			return "" if route.can_pay("potion") else "No potions"
		"weapon":
			return "" if route.can_pay("weapon") else "No weapon"
		"gold":
			return "" if route.can_pay("gold") else "Not enough gold"
		"hp":
			return "" if route.can_pay("hp") else "Too hurt"
		"ally":
			return "" if route.can_pay("ally") else "No ally to give"
	return ""


# Heroes who can give half their HP to the Rabbit Witch.
func hp_donors() -> Array:
	return range(route.party.size()).filter(func(i: int) -> bool: return route.party[i].hp >= 2)


# The event's opening line; a wronged witch's sisters greet the party differently.
func event_text() -> String:
	var event: Dictionary = service.event
	if event.has("witch") and route.witches_hostile():
		return "The %s glares at you. She knows what you did to her sister." % event.name.trim_prefix("The ")
	return event.text


func event_choice_open(choice: int) -> bool:
	return event_choice_block(choice) == "" and not service.has("outcome") and service.get("give", []).is_empty()


# Leaving a service waits for its business: an unsettled event, a forged item, a cursed shrine.
func service_blocked() -> bool:
	return (node.kind == "Event" and not event_settled()) or service.has("result") or service.has("assign") or (node.kind == "Shrine" and route.shrine_cursed())


# The event can be left: its outcome is settled, nothing is waiting to be handed out or fought.
func event_settled() -> bool:
	return service.get("done", false) and service.get("give", []).is_empty() and not service.has("pick") and not service.has("obelisk")


# The buttons on the event panel, top to bottom: [rect, label, action, strong, enabled, note].
const EVENT_PANEL := Rect2(220, 236, 840, 400)


func event_buttons() -> Array:
	var event: Dictionary = service.event
	var top := event_body_top()
	var list := []
	if service.has("pick"):
		var pick: Dictionary = service.pick
		var entries := []
		if pick.kind == "potion":
			for slot in route.potions.size():
				entries.append(["      " + Data.POTIONS[route.potions[slot]][0], _resolve_event.bind(pick.choice, slot)])
		elif pick.kind == "ally":
			for victim: String in route.sacrifices():
				entries.append(["The Warrior" if victim == "warrior" else "The raccoon", _resolve_event.bind(pick.choice, victim)])
		elif pick.kind == "hp":
			for i: int in hp_donors():
				var hero: Dictionary = route.party[i]
				entries.append(["%s:  %d HP  →  %d HP" % [_hero_name(i), hero.hp, hero.hp - floori(hero.hp / 2.0)], _resolve_event.bind(pick.choice, i)])
		else:
			for weapon: Array in route.weapon_choices():
				entries.append(["      %s's %s" % [_hero_name(weapon[0]), Data.EQUIPMENT[weapon[2]].name], _resolve_event.bind(pick.choice, [weapon[0], weapon[1]])])
		entries.append(["Back", func() -> void: service.erase("pick")])
		for k in entries.size():
			list.append([Rect2(440, top + 30 + k * 50, 400, 42), entries[k][0], entries[k][1], k == 0, true, ""])
		return list
	if service.has("obelisk"):
		var ob: Dictionary = service.obelisk
		var entries := []
		if ob.forgetting:
			for id: String in route.obelisk_forgets(ob.hero):
				entries.append([ability_name(id), _obelisk_forget.bind(id), id])
		else:
			var ups: Array = route.obelisk_upgrades(ob.hero, ob.forgot)
			for id: String in ups:
				entries.append(["%s  →  %s" % [ability_name(id), ability_name(Battle._upgrade_of(id))], _obelisk_upgrade.bind(id), id])
			if ups.is_empty():
				entries.append(["Nothing left to upgrade: confirm", _obelisk_upgrade.bind(""), ""])
			if not route.obelisk_forgets(ob.hero).is_empty():
				entries.append(["Back", _obelisk_back, ""])
		for k in entries.size():
			var rect := Rect2(330 + (k % 2) * 320, top + 30 + (k / 2) * 46, 300, 40)
			list.append([rect, ("        " if entries[k][2] != "" else "") + entries[k][0], entries[k][1], k == 0, true, "", entries[k][2]])
		return list
	if not service.get("give", []).is_empty():
		for k in route.party.size():
			list.append([Rect2(440, top + 30 + k * 50, 400, 42), "Give it to the %s" % _hero_name(k), _event_assign.bind(k), k == 0, true, ""])
		return list
	if service.has("outcome"):
		var out: Dictionary = service.outcome
		var y := top + 26.0 * event_outcome_lines().size() + (34.0 if out.has("save") else 8.0) + 16.0
		if out.has("fight"):
			list.append([Rect2(490, y, 300, 44), "Fight!", _event_fight, true, true, ""])
		elif out.get("backtrack", false):
			list.append([Rect2(490, y, 300, 44), "Go back to the fork", _open_map, true, true, ""])
		return list
	for i in event.choices.size():
		var option: Dictionary = event.choices[i]
		var block := event_choice_block(i)
		var label: String = option.label
		if event.get("shop", false):
			label = "%s  /  %d G" % [option.label, option.price]
		list.append([Rect2(330, top + i * 74, 620, 42), label, _event_choice.bind(i), i == 0 and block == "", block == "", option.text if block == "" else (block if event.has("witch") else "%s  (%s)" % [option.text, block])])
	return list


func event_body_top() -> float:
	return EVENT_PANEL.position.y + 84.0 + 22.0 * art.wrap(event_text(), EVENT_PANEL.size.x - 80, 17).size()


func event_outcome_lines() -> Array:
	return art.wrap(service.outcome.text, EVENT_PANEL.size.x - 80, 17)


func _draw_event() -> void:
	var event: Dictionary = service.event
	var panel := EVENT_PANEL
	var teal := Color("#51d6dd")
	art.box(panel, Color(0.03, 0.025, 0.07, 0.88), 16, Color(teal, 0.55), 1)
	art.text(event.name, Vector2(640, panel.position.y + 44), 28, teal, true, true)
	var lines := art.wrap(event_text(), panel.size.x - 80, 17)
	for k in lines.size():
		art.text(lines[k], Vector2(640, panel.position.y + 78 + k * 22), 17, Art.INK, true)
	var top := event_body_top()
	if service.has("pick"):
		var ask: String = {"potion": "Which potion will you give?", "weapon": "Which weapon will you give?", "hp": "Who gives half their HP?", "ally": "Who steps into the circle?"}[service.pick.kind]
		art.text(ask, Vector2(640, top + 12), 17, Color("#ffc65b"), true, true)
	elif service.has("obelisk"):
		var ob: Dictionary = service.obelisk
		var ask := "The %s: choose an ability to forget" % _hero_name(ob.hero) if ob.forgetting else "The %s: choose an ability to upgrade%s" % [_hero_name(ob.hero), " (forgetting %s)" % ability_name(ob.forgot) if ob.forgot != "" else ""]
		art.text(ask, Vector2(640, top + 12), 17, Color("#ffc65b"), true, true)
	elif not service.give.is_empty():
		var id: String = service.give[0]
		art.text("Who takes the %s?" % Data.EQUIPMENT[id].name, Vector2(640, top + 12), 17, Color("#ffc65b"), true, true)
	elif service.has("outcome"):
		var out: Dictionary = service.outcome
		var outcome := event_outcome_lines()
		for k in outcome.size():
			art.text(outcome[k], Vector2(640, top + 8 + k * 26), 17, Color("#ffc65b"), true, true)
		if out.has("save"):
			var save: Dictionary = out.save
			var line := "d20 rolled %d  +  %d (half %s %d)  =  %d   vs   %d:  %s" % [save.roll, save.bonus, Data.STAT_NAMES[save.stat], save.score, save.total, save.dc, "Success!" if save.pass else "Failure"]
			art.text(line, Vector2(640, top + 8 + outcome.size() * 26 + 8), 15, Color("#4ade80") if save.pass else Color("#fc6681"), true, true)
	var buttons := event_buttons()
	for k in buttons.size():
		var entry: Array = buttons[k]
		var rect: Rect2 = entry[0]
		_button(rect, entry[1], entry[2], entry[3], entry[4], k == event_focus)
		if entry.size() > 6 and entry[6] != "":
			AbilityFx.ready_icon(self, entry[6], rect.position + Vector2(24, rect.size.y * 0.5), 14, duration + k * 0.37, true, reduce_motion)
		if service.has("pick") and k < buttons.size() - 1 and service.pick.kind not in ["hp", "ally"]:
			var icon := Rect2(rect.position + Vector2(8, 5), Vector2(32, 32))
			if service.pick.kind == "potion":
				PotionIcons.draw(art.canvas, route.potions[k], icon)
			else:
				GearIcons.draw(art.canvas, route.weapon_choices()[k][2], icon)
		if entry[5] != "":
			art.text(entry[5], Vector2(640, rect.end.y + 17), 13, Art.MUTED if entry[4] else Color("#fc6681", 0.8), true)
	if not buttons.is_empty() and not service.has("outcome") or service.has("pick") or service.has("obelisk") or not service.give.is_empty():
		art.text("1-%d choose" % buttons.size(), Vector2(640, panel.end.y - 12), 11, Art.MUTED, true)


var event_focus := -1


# Number keys pick an event button; Enter takes the focused (or only) one.
func _event_key(key: int) -> bool:
	var buttons := event_buttons()
	var index := -1
	if key >= KEY_1 and key <= KEY_9:
		index = key - KEY_1
	elif key in [KEY_UP, KEY_W, KEY_DOWN, KEY_S] and not buttons.is_empty():
		var step := -1 if key in [KEY_UP, KEY_W] else 1
		event_focus = posmod(event_focus + step, buttons.size()) if event_focus >= 0 else (0 if step > 0 else buttons.size() - 1)
		return true
	elif key in [KEY_ENTER, KEY_SPACE]:
		if event_focus >= 0 and event_focus < buttons.size():
			index = event_focus
		elif buttons.size() == 1:
			index = 0
		elif event_settled():
			_advance_route()
			return true
	if index < 0 or index >= buttons.size() or not buttons[index][4]:
		return false
	event_focus = -1
	buttons[index][2].call()
	return true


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


# Up/Down moves keyboard focus between the reachable nodes (top to bottom) and pans them into view.
func _map_focus_step(step: int) -> void:
	var options := route.available()
	if options.is_empty():
		return
	map_focus = (0 if step > 0 else options.size() - 1) if map_focus < 0 else posmod(map_focus + step, options.size())
	var x := node_point(route, route.column, options[map_focus]).x - map_target
	if x < 90.0 or x > 1190.0:
		map_target = clampf((route.column - 1) * 167.0 - 92.0, 0, (Route.COLUMNS - 6) * 167.0)


# The reachable node under the mouse, else the keyboard-focused one; Vector2i(-1, -1) for none.
# Unreachable nodes never count, so they never react.
func map_hovered() -> Vector2i:
	if route == null or route.column >= Route.COLUMNS:
		return Vector2i(-1, -1)
	var options := route.available()
	for index: int in options:
		if node_hit_rect(route.columns[route.column][index], _node_point(route.column, index)).has_point(mouse_point):
			return Vector2i(route.column, index)
	if map_focus >= 0 and map_focus < options.size():
		return Vector2i(route.column, options[map_focus])
	return Vector2i(-1, -1)


func _age_map_hover(dt: float) -> void:
	var target := map_hovered()
	if target.x >= 0 and not map_hover.has(target):
		map_hover[target] = 0.0
	for key: Vector2i in map_hover.keys():
		map_hover[key] = move_toward(map_hover[key], 1.0 if key == target else 0.0, dt * HOVER_SPEED)
		if map_hover[key] <= 0.0 and key != target:
			map_hover.erase(key)


# Hovered nodes grow ~20% (eased) and, unless Reduce motion is on, bob gently while hovered.
static func hover_scale(amount: float) -> float:
	return 1.0 + HOVER_GROW * smoothstep(0.0, 1.0, amount)


static func hover_lift(amount: float, time: float, still: bool) -> float:
	if still:
		return 0.0
	return -smoothstep(0.0, 1.0, amount) * (2.5 + 2.5 * sin(time * TAU * 1.2))


func _key(event: InputEventKey) -> void:
	var key := event.physical_keycode if event.physical_keycode != 0 else event.keycode
	if trinket_modal() and not paused and not event.echo and key != KEY_V:
		_trinket_key(key)
		return
	if key == KEY_ESCAPE and not event.echo:
		if targeting >= 0 and not paused:
			targeting = -1
		elif paused:
			paused = false
		elif scene in ["battle", "map"] or (not practice and scene in ["victory", "service"]):
			_open_pause()
		elif scene == "library":
			scene = library_return
		elif scene == "title":
			_title_back()
		else:
			_title()
		return
	if key == KEY_V and not event.echo and scene != "title":
		stat_details = not stat_details
		return
	if paused:
		_pause_key(key)
		return
	if scene == "service" and node.get("kind", "") == "Bonfire" and not event.echo:
		_bonfire_key(key)
		return
	if scene == "service" and node.get("kind", "") == "Shop" and not event.echo:
		_shop_key(key)
		return
	if scene == "service" and node.get("kind", "") == "Event" and not event.echo and not paused and _event_key(key):
		return
	if scene in ["service", "victory"] and not event.echo and _card_key(key):
		return
	match scene:
		"title":
			if not event.echo or title_step != "attract":
				_title_key(key)
		"map":
			if key in [KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D]:
				_map_pan(125.0 if key in [KEY_RIGHT, KEY_D] else -125.0)
			elif key in [KEY_UP, KEY_W, KEY_DOWN, KEY_S]:
				_map_focus_step(-1 if key in [KEY_UP, KEY_W] else 1)
			elif key in [KEY_ENTER, KEY_SPACE] and not event.echo and not route.available().is_empty():
				var options := route.available()
				_select_node(options[map_focus] if map_focus >= 0 and map_focus < options.size() else options[0])
		"library":
			if key == KEY_UP:
				selected_enemy = posmod(selected_enemy - 1, Data.ENEMIES.size())
			elif key == KEY_DOWN:
				selected_enemy = posmod(selected_enemy + 1, Data.ENEMIES.size())
			elif key == KEY_ENTER and not event.echo:
				_begin_practice()
		"battle":
			if not ending.is_empty():
				if key in [KEY_ENTER, KEY_SPACE] and not event.echo:
					_skip_ending()
				return
			var movement: Vector2i = {KEY_LEFT: Vector2i.LEFT, KEY_A: Vector2i.LEFT, KEY_RIGHT: Vector2i.RIGHT, KEY_D: Vector2i.RIGHT, KEY_UP: Vector2i.UP, KEY_W: Vector2i.UP, KEY_DOWN: Vector2i.DOWN, KEY_S: Vector2i.DOWN}.get(key, Vector2i.ZERO)
			if movement != Vector2i.ZERO:
				battle.move_cursor(movement)
			elif not event.echo:
				match key:
					KEY_SPACE, KEY_ENTER:
						battle.swap()
					KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8:
						if targeting >= 0 and key - KEY_1 < battle.living().size():
							choose_target(key - KEY_1)
						else:
							use_ability(key - KEY_1)
					KEY_Z, KEY_X, KEY_C, KEY_B, KEY_N, KEY_M:
						var slot: int = {KEY_Z: 0, KEY_X: 1, KEY_C: 2, KEY_B: 3, KEY_N: 4, KEY_M: 5}[key]
						if slot < route.max_potions():
							_potion(slot)
					KEY_E, KEY_R, KEY_F:
						battle.use_gear({KEY_E: 0, KEY_R: 1, KEY_F: 2}[key])
					KEY_TAB:
						battle.pick_target(battle.target + 1)
					KEY_H:
						_show_hint()
		"victory":
			if key in [KEY_ENTER, KEY_SPACE] and not event.echo:
				if not xp_done():
					xp_time = xp_duration()
				elif steps.is_empty():
					doll_fly = {}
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
		elif event.pressed and paused and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_pause_key(KEY_UP if event.button_index == MOUSE_BUTTON_WHEEL_UP else KEY_DOWN)
		elif event.pressed and not paused:
			if scene == "map" and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				_map_pan(-210 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 210)
			if scene == "library" and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				selected_enemy = clampi(selected_enemy + (-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1), 0, Data.ENEMIES.size() - 1)


func _click(p: Vector2) -> void:
	if paused:
		for entry: Array in pause_buttons:
			if entry[0].has_point(p):
				entry[1].call()
				return
	if not paused and scene == "battle" and not ending.is_empty():
		_skip_ending()
		return
	if not paused and scene == "victory" and not xp_done():
		xp_time = xp_duration()
		return
	for i in range(toolbar.size() - 1, -1, -1):
		if toolbar[i][0].has_point(p):
			toolbar[i][1].call()
			return
	if not paused and scene == "battle" and FIELD.has_point(p) and not battle.stunned():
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


func _center_button(y: float, label: String, action: Callable, strong := false, enabled := true, cx := 640.0) -> void:
	_button(Rect2(cx - 112, y, 224, 43), label, action, strong, enabled)


# Region an enemy belongs to, for practice fights that have no map node. Event-only foes use their event's region.
static func enemy_region(id: String) -> int:
	for region in Data.REGIONS.size():
		if id in Data.POOLS[region] or id in Data.ELITES[region] or id == Data.BOSSES[region] or id == Data.STARTERS[region]:
			return region
	for event: Dictionary in Data.EVENTS:
		for choice: Dictionary in event.choices:
			if choice.get("fight", "") == id:
				return event.region
	return 0


static func background_wash(region: int) -> float:
	return BACKGROUND_WASH[clampi(region, 0, BACKGROUND_WASH.size() - 1)]


static func battle_background(region: int) -> String:
	return BATTLE_BACKGROUNDS[clampi(region, 0, BATTLE_BACKGROUNDS.size() - 1)]


# The backdrop keeps hard pixels (nearest filtering) whatever the window size.
func _backdrop(path: String) -> CanvasTexture:
	if not backdrops.has(path):
		var texture := CanvasTexture.new()
		texture.diffuse_texture = load(path)
		texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		backdrops[path] = texture
	return backdrops[path]


# Battle backdrop scaled to cover the whole window, darkened slightly so the HUD reads over it.
func _battle_background() -> void:
	var screen := _screen_rect()
	var texture := _backdrop(battle_background(battle_region))
	var image := Vector2(texture.get_size())
	var scale := maxf(screen.size.x / image.x, screen.size.y / image.y)
	var shown := image * scale
	draw_texture_rect(texture, Rect2(screen.get_center() - shown * 0.5, shown), false)
	draw_rect(screen, Color(0.02, 0.01, 0.05, background_wash(battle_region)))


# Dark translucent panels sit behind each HUD group, sized to its contents so the backdrop shows
# around them: active effects, abilities and hero, enemies, bottom controls, and the attack-name
# plaque under the board while it shows text.
func _hud_panel(rect: Rect2) -> void:
	art.box(rect, Color(0.04, 0.035, 0.08, 0.8), 14, Color(0.62, 0.55, 0.9, 0.3), 1)


# Bottom bar: as wide as the hero panel, board and enemy panel together.
static func bottom_panel_rect() -> Rect2:
	return Rect2(BATTLE_CONTENT.position.x - SPREAD, 730, BATTLE_CONTENT.size.x + SPREAD * 2.0, 104)


static func hero_panel_rect(abilities: int, party: int) -> Rect2:
	return Rect2(212 - SPREAD, 140, 344, hud_column_bottom(abilities, party) - 140)


# Active effects are listed under the ability boxes, in the hero panel's ability column.
# EFFECT_COUNT is how many lines the current frame lists (0 when nothing is active).
static var EFFECT_COUNT := 0
const EFFECTS_BOTTOM := 712.0
const EFFECT_LINE := 21.0


static func effects_top(abilities: int) -> float:
	return (ability_rect(abilities - 1, abilities).end.y if abilities > 0 else 172.0) + 48.0


# How many effect lines fit under the abilities (when some don't, the last shown becomes "+N more").
static func effects_shown(abilities: int) -> int:
	return mini(EFFECT_COUNT, maxi(1, floori((EFFECTS_BOTTOM - effects_top(abilities)) / EFFECT_LINE) + 1))


# Bottom of the abilities and hero column: past the last ability box, the effects and the ally portrait.
static func hud_column_bottom(abilities: int, party: int) -> float:
	var bottom := maxf(RESOURCE_Y + 6 * RESOURCE_STEP, ability_rect(maxi(0, abilities - 1), abilities).end.y)
	if EFFECT_COUNT > 0:
		bottom = maxf(bottom, effects_top(abilities) + (effects_shown(abilities) - 1) * EFFECT_LINE + 6.0)
	if party == 2:
		bottom = maxf(bottom, 652.0)
	return bottom + 12.0


static func enemy_panel_rect(count: int, bonus: bool) -> Rect2:
	var bottom := 487.0 if bonus else 140.0
	for i in count:
		bottom = maxf(bottom, intent_rect(i, count).end.y)
	return Rect2(970 + SPREAD, 140, 296, maxf(bottom + 10.0, 300.0) - 140)


# Zoom and origin that fit BATTLE_CONTENT (plus padding) into a window, and how far each side panel spreads.
static func battle_camera(window: Vector2) -> Dictionary:
	var padded := BATTLE_CONTENT.grow(BATTLE_PAD)
	var zoom := minf(window.x / padded.size.x, window.y / padded.size.y)
	var spread := maxf(0.0, window.x / zoom - padded.size.x) * 0.5
	return {"scale": zoom, "origin": window * 0.5 - BATTLE_CONTENT.get_center() * zoom, "spread": spread}


# Raise stack and Pause get on-screen buttons only on touch screens; keyboards have Shift and Esc.
var touch_override: Variant = null


func touch_view() -> bool:
	if touch_override != null:
		return touch_override
	return DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


# Wooden bevelled frame: dark outline, lit top-left, shaded bottom-right, brass corner rivets.
func _board_frame() -> void:
	var outer := FIELD.grow(BOARD_FRAME)
	var t := BOARD_FRAME
	draw_rect(outer.grow(2.0), Color("#120a06"))
	draw_rect(outer, Color("#6e4524"))
	var light := Color("#a06d3c")
	var shade := Color("#43280f")
	draw_colored_polygon(PackedVector2Array([outer.position, Vector2(outer.end.x, outer.position.y), Vector2(outer.end.x - t, outer.position.y + t), outer.position + Vector2(t, t), Vector2(outer.position.x + t, outer.end.y - t), Vector2(outer.position.x, outer.end.y)]), light)
	draw_colored_polygon(PackedVector2Array([outer.end, Vector2(outer.position.x, outer.end.y), Vector2(outer.position.x + t, outer.end.y - t), outer.end - Vector2(t, t), Vector2(outer.end.x - t, outer.position.y + t), Vector2(outer.end.x, outer.position.y)]), shade)
	draw_rect(outer.grow(-3.0), Color("#7d5029"), false, t - 6.0)
	# Wood grain along each side.
	for k in 3:
		var y := outer.position.y + 3.0 + k * 3.0
		draw_line(Vector2(outer.position.x + t, y), Vector2(outer.end.x - t, y), Color("#5a3519", 0.55), 1.0)
		var x := outer.position.x + 3.0 + k * 3.0
		draw_line(Vector2(x, outer.position.y + t), Vector2(x, outer.end.y - t), Color("#5a3519", 0.55), 1.0)
	draw_rect(FIELD.grow(2.0), Color("#120a06"), false, 2.0)
	for corner in [outer.position, Vector2(outer.end.x, outer.position.y), outer.end, Vector2(outer.position.x, outer.end.y)]:
		var c: Vector2 = corner + (outer.get_center() - corner).sign() * t * 0.5
		draw_circle(c, 3.5, Color("#2a1a0c"), true, -1, true)
		draw_circle(c, 2.6, Color("#e0b35a"), true, -1, true)
		draw_circle(c - Vector2(0.8, 0.8), 1.0, Color("#fff0c0"), true, -1, true)


func _background() -> void:
	if scene == "title":
		_title_background()
		return
	if scene == "battle" and battle != null:
		_battle_background()
		return
	if scene == "defeat" and not paused:
		_defeat_background()
		return
	if scene == "service" and not paused and service_backdrop(node.get("kind", "")) != "":
		_shrine_background()
		return
	if scene == "service" and not paused and node.get("kind", "") == "Shop":
		_shop_background()
		return
	if scene == "service" and not paused and node.get("kind", "") == "Bonfire":
		_bonfire_background()
		return
	var screen := _screen_rect()
	draw_polygon(PackedVector2Array([screen.position, Vector2(screen.end.x, screen.position.y), screen.end, Vector2(screen.position.x, screen.end.y)]),
		PackedColorArray([Color("#141426"), Color("#080810"), Color("#1a1323"), Color("#07070e")]))
	var first := -850 + 37 * floori((screen.position.x - screen.end.y + 850) / 37.0)
	for k in range(first, int(screen.end.x - screen.position.y) + 1, 37):
		var low := maxf(screen.position.x, k + screen.position.y)
		var high := minf(screen.end.x, k + screen.end.y)
		if high > low:
			art.line(Vector2(low, low - k), Vector2(high, high - k), Color(0.44, 0.38, 0.70, 0.057), 1.0)


func _draw() -> void:
	if art == null:
		return
	if scene == "battle" and battle != null:
		var camera := battle_camera(size)
		render_scale = camera.scale
		render_origin = camera.origin
		SPREAD = camera.spread
	else:
		render_scale = minf(size.x / VIEW.x, size.y / VIEW.y)
		render_origin = (size - VIEW * render_scale) * 0.5
		SPREAD = 0.0
	VISIBLE = _screen_rect()
	draw_set_transform(render_origin, 0, Vector2.ONE * render_scale)
	toolbar.clear()
	compare_cards.clear()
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
	if trinket_modal() and not paused:
		toolbar.clear()
		compare_cards.clear()
		_draw_trinket_choice()
	if not paused and not (stat_details and compare_target() >= 0):
		_draw_compare()
	detail_view.size = size
	detail_view.queue_redraw()
	pause_view.visible = paused
	if paused:
		toolbar.clear()
		_draw_pause()
	if not error_message.is_empty():
		var banner := Rect2(VISIBLE.get_center().x - 328, VISIBLE.position.y + 14, 656, 38)
		art.box(banner, Color("#3d172b"), 8)
		art.text(error_message, banner.position + Vector2(328, 25), 15, Art.INK, true)


# Start screen: the heroes' art fills the window. The title sits on a plate over the smoky sky and
# the menu in a panel on the left, over the cave, so both heroes' faces stay clear.
const TITLE_BACKGROUND := "res://assets/backgrounds/title.png"
const DEFEAT_BACKGROUND := "res://assets/backgrounds/defeat.png"
# The fallen frog in the defeat art, in view coordinates; the defeat plate and buttons keep above it.
const DEFEAT_FROG := Rect2(200, 385, 1000, 300)
const DEFEAT_PLATE := Rect2(340, 22, 600, 300)
const TITLE_PLATE := Rect2(360, 34, 560, 108)
const TITLE_MENU := Rect2(26, 172, 344, 470)
const TITLE_PROMPT := Rect2(470, 172, 340, 52)
const TITLE_ITEM_H := 43.0
# Where the heroes' faces sit in the 1280x850 view (frog wizard with his crystal eye, giraffe knight).
const HERO_FACES := [Rect2(458, 520, 150, 130), Rect2(738, 376, 150, 124)]


# Cover-scaled art rect for a screen, centred like the battle backdrops.
static func cover_rect(screen: Rect2, image: Vector2) -> Rect2:
	var shown := image * maxf(screen.size.x / image.x, screen.size.y / image.y)
	return Rect2(screen.get_center() - shown * 0.5, shown)


func _title_background() -> void:
	var screen := _screen_rect()
	var texture := _backdrop(TITLE_BACKGROUND)
	draw_texture_rect(texture, cover_rect(screen, Vector2(texture.get_size())), false)
	# Vignette: darker edges, strongest on the left behind the menu and along the top behind the title.
	var dark := Color(0.02, 0.01, 0.05)
	var edge := PackedColorArray([Color(dark, 0.72), Color(dark, 0.0), Color(dark, 0.0), Color(dark, 0.72)])
	var left := screen.position.x
	draw_polygon(PackedVector2Array([Vector2(left, screen.position.y), Vector2(440, screen.position.y), Vector2(440, screen.end.y), Vector2(left, screen.end.y)]), edge)
	draw_polygon(PackedVector2Array([Vector2(left, screen.position.y), Vector2(screen.end.x, screen.position.y), Vector2(screen.end.x, 190), Vector2(left, 190)]),
		PackedColorArray([Color(dark, 0.6), Color(dark, 0.6), Color(dark, 0.0), Color(dark, 0.0)]))
	draw_polygon(PackedVector2Array([Vector2(left, 760), Vector2(screen.end.x, 760), Vector2(screen.end.x, screen.end.y), Vector2(left, screen.end.y)]),
		PackedColorArray([Color(dark, 0.0), Color(dark, 0.0), Color(dark, 0.55), Color(dark, 0.55)]))


func _defeat_background() -> void:
	var screen := _screen_rect()
	var texture := _backdrop(DEFEAT_BACKGROUND)
	draw_texture_rect(texture, cover_rect(screen, Vector2(texture.get_size())), false)
	var dark := Color(0.02, 0.01, 0.05)
	draw_polygon(PackedVector2Array([screen.position, Vector2(screen.end.x, screen.position.y), Vector2(screen.end.x, 360), Vector2(screen.position.x, 360)]),
		PackedColorArray([Color(dark, 0.55), Color(dark, 0.55), Color(dark, 0.0), Color(dark, 0.0)]))


# The defeat screen's buttons, side by side along the bottom of the plate: [rect, label, action, strong].
func defeat_buttons() -> Array:
	var entries := []
	if practice or difficulty < Data.RETRY_DIFFICULTY:
		entries.append(["Retry encounter", _retry, true])
	if not practice and route != null and not route.defeated.is_empty():
		entries.append(["Bonus Round", _start_bonus, false])
	entries.append(["Back to encyclopedia" if practice else "Return to title", _advance_route if practice else _title, entries.is_empty()])
	var width := 180.0
	var gap := 14.0
	var left := DEFEAT_PLATE.get_center().x - (entries.size() * width + (entries.size() - 1) * gap) * 0.5
	var buttons := []
	for k in entries.size():
		buttons.append([Rect2(left + k * (width + gap), DEFEAT_PLATE.end.y - 62, width, 43)] + entries[k])
	return buttons


func _draw_defeat(definition: Array) -> void:
	var accent := Color("#fc6681")
	var plate := DEFEAT_PLATE
	art.box(plate, Color(0.04, 0.02, 0.07, 0.84), 14, Color(accent, 0.75), 2)
	art.box(plate.grow(-6), Color(0, 0, 0, 0), 10, Color(accent, 0.25), 1)
	_outlined("Defeat", Vector2(plate.get_center().x, plate.position.y + 70), 56, accent, true)
	var portrait := Rect2(plate.get_center().x - 48, plate.position.y + 92, 96, 96)
	art.portrait(portrait, definition[5], definition[0], accent, "victory")
	art.text("Slain by %s" % definition[0], Vector2(plate.get_center().x, portrait.end.y + 26), 18, Art.INK, true, true)
	for button: Array in defeat_buttons():
		_button(button[0], button[1], button[2], button[3])


# Text with a dark outline so it reads over the busy art.
func _outlined(value: String, p: Vector2, height: int, color: Color, heavy := false, width := 2.0) -> void:
	for k in 8:
		art.text(value, p + Vector2.from_angle(k * TAU / 8.0) * width, height, Color(0.02, 0.01, 0.05, 0.85), true, heavy)
	art.text(value, p, height, color, true, heavy)


const DIFFICULTY_TEXT := [
	"Mightiest heroes, slow foes, no squish damage",
	"Much stronger heroes, slow opponents",
	"Stronger heroes, slower opponents",
	"The standard run; a defeat ends it",
	"Less health, faster foes; a defeat ends it",
]


func _draw_title() -> void:
	art.box(TITLE_PLATE, Color(0.03, 0.02, 0.07, 0.72), 18, Color(0.62, 0.55, 0.9, 0.35), 1)
	var center := Vector2(640, 116)
	for ring in range(6, 0, -1):
		for i in 12:
			var offset := Vector2.from_angle(i * TAU / 12.0) * ring * 2.8
			art.text("Block Attack", center + offset, 74, Color(0.48, 0.31, 1.0, 0.02), true, true)
	_outlined("Block Attack", center, 74, Art.ACCENT, true, 3.0)
	if title_step == "attract":
		art.box(TITLE_PROMPT, Color(0.03, 0.02, 0.07, 0.72), 14, Color(0.62, 0.55, 0.9, 0.35), 1)
		# Blinks; Reduce motion keeps it steady.
		if reduce_motion or fmod(duration, 1.2) < 0.85:
			_outlined("Press any key to start", TITLE_PROMPT.get_center() + Vector2(0, 8), 22, Art.INK, true)
		toolbar.append([_screen_rect(), _title_advance])
		return
	var items := title_items()
	var menu := title_menu_rect(title_step, items.size())
	art.box(menu, Color(0.03, 0.025, 0.07, 0.86), 16, Color(0.62, 0.55, 0.9, 0.4), 1)
	var heading: String = {"menu": "MAIN MENU", "difficulty": "CHOOSE DIFFICULTY", "confirm": "REPLACE SAVED RUN?"}[title_step]
	art.text(heading, Vector2(menu.get_center().x, menu.position.y + 32), 13, Art.MUTED, true, true)
	if title_step == "confirm":
		var lines := art.wrap("A new %s run replaces your saved %s run." % [Data.DIFFICULTIES[difficulty], Data.DIFFICULTIES[saved.difficulty]], menu.size.x - 48, 15)
		for k in lines.size():
			art.text(lines[k], Vector2(menu.get_center().x, menu.position.y + 64 + k * 21), 15, Art.INK, true)
	for k in items.size():
		var rect := title_item_rect(title_step, k)
		_button(rect, items[k][0], _title_choose.bind(k), items[k][1], true, k == title_focus)
		if title_step == "difficulty" and k < DIFFICULTY_TEXT.size():
			art.text(DIFFICULTY_TEXT[k], Vector2(rect.get_center().x, rect.end.y + 15), 12, Art.INK.darkened(0.08) if k == title_focus else Art.MUTED, true)
	var hint := "Arrows choose, Enter selects" + ("" if title_step == "menu" else ", Esc goes back")
	art.text(hint, Vector2(menu.get_center().x, menu.end.y - 16), 12, Art.MUTED, true)


# Title flow: attract ("Press any key to start") -> main menu -> difficulty picker, plus a confirm
# step when a new run would replace a save. Items are [label, strong].
func title_items() -> Array:
	var list := []
	match title_step:
		"menu":
			if saved != null:
				list.append(["Continue (%s)" % Data.DIFFICULTIES[saved.difficulty], true])
			list.append(["New Game", saved == null])
			list.append(["Encyclopedia & Practice", false])
		"difficulty":
			for name: String in Data.DIFFICULTIES:
				list.append([name, false])
			list.append(["Back", false])
		"confirm":
			list = [["Replace and start", true], ["Back", false]]
	return list


func _title_advance() -> void:
	title_step = "menu"
	title_focus = 0


func _title_back() -> void:
	match title_step:
		"menu":
			title_step = "attract"
		"difficulty":
			title_step = "menu"
			title_focus = 1 if saved != null else 0
		"confirm":
			title_step = "difficulty"
			title_focus = difficulty


func _title_choose(k: int) -> void:
	var items := title_items()
	if k < 0 or k >= items.size():
		return
	var label: String = items[k][0]
	if label == "Back":
		_title_back()
	elif label.begins_with("Continue"):
		_continue_run()
	elif label == "New Game":
		title_step = "difficulty"
		title_focus = difficulty
	elif label == "Encyclopedia & Practice":
		library_return = "title"
		scene = "library"
	elif title_step == "difficulty":
		difficulty = k
		if saved != null:
			title_step = "confirm"
			title_focus = 0
		else:
			_new_run()
	elif title_step == "confirm":
		_new_run()


func _title_key(key: int) -> void:
	if title_step == "attract":
		_title_advance()
		return
	var count := title_items().size()
	if key in [KEY_UP, KEY_W, KEY_LEFT, KEY_A]:
		title_focus = posmod(title_focus - 1, count)
	elif key in [KEY_DOWN, KEY_S, KEY_RIGHT, KEY_D]:
		title_focus = posmod(title_focus + 1, count)
	elif key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		_title_choose(title_focus)


# Difficulty rows leave room for each tier's description under its button.
static func title_item_step(step: String) -> float:
	return 62.0 if step == "difficulty" else 53.0


static func title_item_rect(step: String, k: int) -> Rect2:
	var top := TITLE_MENU.position.y + (118.0 if step == "confirm" else 52.0)
	return Rect2(TITLE_MENU.position.x + 28, top + k * title_item_step(step), TITLE_MENU.size.x - 56, 38.0 if step == "difficulty" else TITLE_ITEM_H)


# The panel ends just below its last item (and description) and the key hint.
static func title_menu_rect(step: String, count: int) -> Rect2:
	var bottom := title_item_rect(step, maxi(count, 1) - 1).end.y + (26.0 if step == "difficulty" else 8.0) + 34.0
	return Rect2(TITLE_MENU.position, Vector2(TITLE_MENU.size.x, bottom - TITLE_MENU.position.y))


# Battle nodes name only their kind so the map never reveals the encounter.
static func _node_label(n: Dictionary) -> String:
	return {"Fight": "Battle", "Elite": "Elite", "Boss": "Boss"}.get(n.kind, n.kind)


func _node_point(c: int, index: int) -> Vector2:
	return node_point(route, c, index) - Vector2(map_offset, 0)


# Unpanned map position; panning only shifts every node and label by the same amount.
static func node_point(map: RefCounted, c: int, index: int) -> Vector2:
	var nodes: Array = map.columns[c]
	var n: Dictionary = nodes[index]
	return Vector2(100 + c * 167.0, 170 + (index + 0.5) * 540.0 / nodes.size() + n.offset)


static func node_radius(n: Dictionary) -> float:
	if n.kind == "Boss":
		return BossEmblems.SIZE.x * BossEmblems.PIXEL * 0.5 - 6.0
	return 29.0 * {"Elite": 1.15}.get(n.kind, 1.0)


# Places every node's label (unpanned) below its node when there is room, otherwise above, right
# or left: the first spot clear of every node circle and every label placed before it.
static func map_labels(map: RefCounted, measure: RefCounted) -> Dictionary:
	var labels := {}
	var circles := []
	for c in map.columns.size():
		for index in map.columns[c].size():
			circles.append([node_point(map, c, index), node_radius(map.columns[c][index]) + 3.0])
	var placed := []
	for c in map.columns.size():
		for index in map.columns[c].size():
			var n: Dictionary = map.columns[c][index]
			var p := node_point(map, c, index)
			var r := node_radius(n)
			var size := Vector2(measure.width_of(_node_label(n), 14, true) + 14.0, 20.0)
			var options := [Rect2(p + Vector2(-size.x * 0.5, r + 4), size), Rect2(p + Vector2(-size.x * 0.5, -r - 4 - size.y), size),
				Rect2(p + Vector2(r + 6, -size.y * 0.5), size), Rect2(p + Vector2(-r - 6 - size.x, -size.y * 0.5), size)]
			var chosen: Rect2 = options[0]
			for option: Rect2 in options:
				var clear := true
				for circle: Array in circles:
					if circle[0] != p and _rect_hits_circle(option, circle[0], circle[1]):
						clear = false
						break
				for other: Rect2 in placed:
					if clear and option.intersects(other):
						clear = false
				if clear:
					chosen = option
					break
			placed.append(chosen)
			labels[Vector2i(c, index)] = chosen
	return labels


static func _rect_hits_circle(rect: Rect2, center: Vector2, radius: float) -> bool:
	var nearest := center.clamp(rect.position, rect.end)
	return nearest.distance_to(center) < radius


# The visible window in view coordinates, including any letterbox margins.
# Virtual 1280x850 layout to window pixels; every battle element draws through this.
func _screen_transform() -> Transform2D:
	return Transform2D(0, Vector2.ONE * render_scale, 0, render_origin)


func board_transform(shake: float) -> Transform2D:
	return _screen_transform().translated_local(Vector2(0, roundf(shake)))


func _screen_rect() -> Rect2:
	return Rect2(-render_origin / render_scale, size / render_scale)


# Region bands span six node columns; the outer bands reach the window edges.
# How much of each map band (0-3, in route order) shows at an unpanned x: 1 inside a band, a linear
# cross-fade within MAP_BLEND / 2 of each boundary.
static func map_band_weights(x: float) -> Dictionary:
	var weights := {}
	for i in 4:
		var start := MAP_BAND_X + i * MAP_BAND
		var w := 1.0
		if i > 0:
			w = minf(w, clampf((x - start) / MAP_BLEND + 0.5, 0.0, 1.0))
		if i < 3:
			w = minf(w, clampf((start + MAP_BAND - x) / MAP_BLEND + 0.5, 0.0, 1.0))
		if w > 0.0:
			weights[i] = w
	return weights


static func map_background(region: int) -> String:
	return MAP_BACKGROUNDS[clampi(region, 0, MAP_BACKGROUNDS.size() - 1)]


func _map_texture(path: String) -> CanvasTexture:
	if not backdrops.has("map:" + path):
		var texture := CanvasTexture.new()
		texture.diffuse_texture = load(path)
		texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		texture.texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
		backdrops["map:" + path] = texture
	return backdrops["map:" + path]


# Each region's ground texture, tiled so it scrolls with the map and scaled so one tile spans the
# view's height. A band is drawn opaque, fading in over the previous band across their boundary,
# with its own dark wash on top so it fades in step with the texture.
func _draw_map_ground(screen: Rect2) -> void:
	for i in 4:
		var start := MAP_BAND_X + i * MAP_BAND - map_offset
		var left := screen.position.x if i == 0 else start - MAP_BLEND * 0.5
		var fade_end := left if i == 0 else start + MAP_BLEND * 0.5
		var right := screen.end.x if i == 3 else start + MAP_BAND + MAP_BLEND * 0.5
		left = maxf(left, screen.position.x - MAP_BLEND)
		right = minf(right, screen.end.x + MAP_BLEND)
		if right <= left:
			continue
		var region: int = route.order[i]
		var texture := _map_texture(map_background(region))
		var tile := Vector2(texture.get_size()) * (VIEW.y / texture.get_height())
		var wash := Color(0.02, 0.01, 0.05, MAP_WASH[region])
		var top := screen.position.y
		var bottom := screen.end.y
		var stops := [[left, 0.0 if i > 0 else 1.0]]
		if fade_end > left:
			stops.append([fade_end, 1.0])
		stops.append([maxf(right, fade_end), 1.0])
		for k in stops.size() - 1:
			var x0: float = stops[k][0]
			var x1: float = stops[k + 1][0]
			if x1 <= x0:
				continue
			var a0: float = stops[k][1]
			var a1: float = stops[k + 1][1]
			var points := PackedVector2Array([Vector2(x0, top), Vector2(x1, top), Vector2(x1, bottom), Vector2(x0, bottom)])
			var uv := PackedVector2Array()
			for point in points:
				uv.append(Vector2((point.x + map_offset) / tile.x, point.y / tile.y))
			draw_polygon(points, PackedColorArray([Color(1, 1, 1, a0), Color(1, 1, 1, a1), Color(1, 1, 1, a1), Color(1, 1, 1, a0)]), uv, texture)
			draw_polygon(points, PackedColorArray([Color(wash, wash.a * a0), Color(wash, wash.a * a1), Color(wash, wash.a * a1), Color(wash, wash.a * a0)]))


func _map_bands(screen: Rect2) -> Array:
	var bands := []
	for i in 4:
		var x := 17 + i * 1002 - map_offset
		var left := maxf(screen.position.x, x) if i > 0 else screen.position.x
		var right := minf(screen.end.x, x + 1002) if i < 3 else screen.end.x
		if right > left:
			bands.append([Rect2(left, screen.position.y, right - left, screen.size.y), route.order[i]])
	return bands


# The boss node is drawn as its boss's emblem (see boss_emblems.gd), centred on the node point.
static func boss_emblem_rect(p: Vector2) -> Rect2:
	var size := Vector2(BossEmblems.SIZE * BossEmblems.PIXEL)
	return Rect2(p - size * 0.5, size)


# Where a click or hover selects a map node: the whole emblem face for the boss.
static func node_hit_rect(n: Dictionary, p: Vector2) -> Rect2:
	if n.kind == "Boss":
		return boss_emblem_rect(p).grow(-14)
	return Rect2(p - Vector2(35, 35), Vector2(70, 70))


func _boss_emblem(boss: String, region: int) -> CanvasTexture:
	var key := "boss-emblem-%s-%d" % [boss, region]
	if not backdrops.has(key):
		var texture := CanvasTexture.new()
		texture.diffuse_texture = ImageTexture.create_from_image(BossEmblems.image(boss, Art.REGION_LIGHT[region]))
		texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		backdrops[key] = texture
	return backdrops[key]


# A reachable boss glows in its region colour behind the emblem; otherwise a faint wash keeps the
# ink readable on bright ground.
func _draw_boss_node(n: Dictionary, p: Vector2, open: bool, visited: bool, grow := 1.0) -> void:
	var tint: Color = Art.REGION_LIGHT[n.region]
	var rect := boss_emblem_rect(p)
	rect = Rect2(p - rect.size * grow * 0.5, rect.size * grow)
	var pulse := 1.0 if reduce_motion or not open else 0.75 + 0.25 * sin(duration * TAU * 0.8)
	for ring in 6:
		var alpha := (0.07 if open else 0.035) * pulse
		draw_circle(p, rect.size.x * (0.3 + ring * 0.05), Color(tint if open or visited else Color(0.9, 0.85, 0.8), alpha), true, -1, true)
	if open or visited:
		draw_arc(p, rect.size.x * 0.52, 0, TAU, 64, Color(tint, 0.75 * pulse), 3.0, true)
	draw_texture_rect(_boss_emblem(n.enemy, n.region), rect, false, Color(1, 1, 1, 1.0 if open or visited else 0.9))


# Pushes a node's (unpanned) label straight away from the node by `push`, so a grown node never
# covers it.
func _hover_label(rect: Rect2, home: Vector2, push: float) -> Rect2:
	if push <= 0.0:
		return rect
	var away := rect.get_center() - (home + Vector2(map_offset, 0))
	var axis := Vector2(signf(away.x), 0) if absf(away.x) > absf(away.y) else Vector2(0, signf(away.y))
	return Rect2(rect.position + axis * push, rect.size)


# Each region's SNES title plate is part of the map's background: it sits at a fixed spot centred
# over its biome's six columns, above every node and label (nodes start below y 148), and scrolls
# exactly with the ground under the paths and nodes.
const BIOME_PLATE := Vector2(250, 52)
const BIOME_PLATE_Y := 22.0


static func biome_plate_rect(i: int, offset := 0.0) -> Rect2:
	var cx := MAP_BAND_X + (i + 0.5) * MAP_BAND - offset
	return Rect2(Vector2(cx - BIOME_PLATE.x * 0.5, BIOME_PLATE_Y), BIOME_PLATE)


static func biome_title(region: int) -> String:
	return Data.REGIONS[region].to_upper()


# A 16-bit style title plate: hard drop shadow, dark frame, banner tails, a region-tinted gradient
# with a light bevel, corner studs and chunky shadowed lettering.
func _draw_biome_plate(rect: Rect2, region: int) -> void:
	var f := func(color: Color) -> Color: return color
	var light: Color = Art.REGION_LIGHT[region]
	var dark: Color = Art.REGIONS[region]
	var ink := Color("#0a0610")
	var mid := rect.position.y + rect.size.y * 0.5
	for side: float in [-1.0, 1.0]:
		var edge: float = rect.position.x - 4 if side < 0 else rect.end.x + 4
		var tip: float = edge + side * 34.0
		var tail := PackedVector2Array([Vector2(edge, mid - 14), Vector2(tip, mid - 14), Vector2(tip - side * 10, mid), Vector2(tip, mid + 14), Vector2(edge, mid + 14)])
		var shadow := PackedVector2Array()
		for point in tail:
			shadow.append(point + Vector2(4, 4))
		draw_colored_polygon(shadow, f.call(Color(0, 0, 0, 0.45)))
		draw_colored_polygon(tail, f.call(ink))
		var inner := PackedVector2Array([Vector2(edge, mid - 10), Vector2(tip - side * 4, mid - 10), Vector2(tip - side * 11, mid), Vector2(tip - side * 4, mid + 10), Vector2(edge, mid + 10)])
		draw_colored_polygon(inner, f.call(dark.lerp(light, 0.25)))
		draw_line(Vector2(edge, mid - 9), Vector2(tip - side * 5, mid - 9), f.call(light.darkened(0.2)), 2.0)
	draw_rect(Rect2(rect.position + Vector2(5, 5), rect.size + Vector2(8, 8)).grow(-4), f.call(Color(0, 0, 0, 0.5)))
	draw_rect(rect.grow(4), f.call(ink))
	var top: Color = f.call(dark.lerp(light, 0.38))
	var bottom: Color = f.call(dark.darkened(0.35))
	draw_polygon(PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]),
		PackedColorArray([top, top, bottom, bottom]))
	draw_rect(rect, f.call(light), false, 3.0)
	draw_rect(rect.grow(-5), f.call(Color(light.lightened(0.45), 0.7)), false, 1.0)
	draw_line(rect.position + Vector2(6, 7), Vector2(rect.end.x - 6, rect.position.y + 7), f.call(Color(1, 1, 1, 0.22)), 2.0)
	for corner: Vector2 in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
		var stud := Rect2(corner - Vector2(5, 5), Vector2(10, 10))
		draw_rect(stud, f.call(ink))
		draw_rect(stud.grow(-2), f.call(Color("#ffd55f")))
		draw_rect(Rect2(stud.position + Vector2(2, 2), Vector2(3, 3)), f.call(Color("#fff4c0")))
	var title := biome_title(region)
	var base := Vector2(rect.get_center().x, rect.end.y - 15)
	for nudge: Vector2 in [Vector2(3, 3), Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2)]:
		art.text(title, base + nudge, 26, f.call(ink), true, true)
	art.text(title, base, 26, f.call(Color("#fff3cf")), true, true)


const COMPASS_BUTTON := Rect2(964, 785, 168, 38)


# The Compass lets the next move ignore paths; raising it opens every node in the next column.
func _toggle_compass() -> void:
	if route.has_compass():
		if route.flags.get("compass", false):
			route.flags.erase("compass")
		else:
			route.flags.compass = true
		map_focus = -1


func _draw_map() -> void:
	var screen := _screen_rect()
	_draw_map_ground(screen)
	for i in 4:
		var plate := biome_plate_rect(i, map_offset)
		if plate.grow_individual(44, 0, 44, 8).intersects(screen):
			_draw_biome_plate(plate, route.order[i])
	var available := route.available()
	if label_route != route:
		label_route = route
		label_layout = map_labels(route, art)
	var shown := []
	for c in Route.COLUMNS - 1:
		for index in route.columns[c].size():
			var a := _node_point(c, index)
			if a.x < screen.position.x - 170 or a.x > screen.end.x + 170:
				continue
			for j: int in route.columns[c][index].links:
				var b := _node_point(c + 1, j)
				# Paths run into the boss emblem's edge rather than across its face.
				if c + 1 == Route.COLUMNS - 1:
					b.x -= boss_emblem_rect(b).size.x * 0.36
				var points := PackedVector2Array()
				for k in 21:
					points.append(a.bezier_interpolate(a + Vector2(82, 0), b - Vector2(82, 0), b, k / 20.0))
				draw_polyline(points, Color(0.03, 0.02, 0.06, 0.85), 6.0, true)
				draw_polyline(points, Color("#8a7186") if c >= route.column else Color("#e6c4d6"), 2.4, true)
	for c in Route.COLUMNS:
		for index in route.columns[c].size():
			var p := _node_point(c, index)
			if p.x < screen.position.x - 95 or p.x > screen.end.x + 95:
				continue
			var n: Dictionary = route.columns[c][index]
			var open: bool = c == route.column and index in available
			var visited: bool = c == route.column - 1 and index == route.lane
			var tint: Color = Art.REGION_LIGHT[n.region]
			if n.kind not in ["Fight", "Elite", "Boss"]:
				tint = Color("#a994ff") if n.kind != "Event" else Color("#51d6dd")
			var scale: float = {"Elite": 1.15, "Boss": 1.35}.get(n.kind, 1.0)
			var hit := node_hit_rect(n, p)
			var home := p
			var amount: float = map_hover.get(Vector2i(c, index), 0.0) if open else 0.0
			var grow := hover_scale(amount)
			p.y += hover_lift(amount, duration, reduce_motion)
			scale *= grow
			if n.kind == "Boss":
				_draw_boss_node(n, p, open, visited, grow)
				if open or hit.has_point(mouse_point):
					shown.append([_hover_label(label_layout[Vector2i(c, index)], home, node_radius(n) * (grow - 1.0)), _node_label(n)])
				if open:
					toolbar.append([hit, _select_node.bind(index)])
				continue
			if open:
				for i in 5:
					draw_circle(p, (32 + i * 2.0) * scale, Color(tint, 0.035), true, -1, true)
			if amount > 0.0:
				draw_arc(p, 35 * scale, 0, TAU, 48, Color(tint, 0.85 * smoothstep(0.0, 1.0, amount)), 2.5, true)
			draw_circle(p, 32 * scale, Color(0.02, 0.015, 0.04, 0.9), true, -1, true)
			draw_circle(p, 29 * scale, tint if open or visited else Color("#7a6676"), true, -1, true)
			draw_circle(p, 26 * scale, tint.darkened(0.65 if open else 0.77), true, -1, true)
			art.glyph(SERVICES[n.kind] if n.kind != "Boss" else "!", p, 16 * scale, Art.INK if open else Art.MUTED)
			if open or hit.has_point(mouse_point):
				shown.append([_hover_label(label_layout[Vector2i(c, index)], home, 32.0 * scale / grow * (grow - 1.0) + 4.0 * minf(amount, 1.0)), _node_label(n)])
			if open:
				toolbar.append([hit, _select_node.bind(index)])
	# Labels last, so no node or link is ever drawn over them.
	for label: Array in shown:
		var rect: Rect2 = label[0]
		rect.position.x -= map_offset
		art.box(rect, Color(Art.PANEL, 0.92), 9, Color(0.62, 0.55, 0.9, 0.4), 1)
		art.text(label[1], Vector2(rect.get_center().x, rect.end.y - 5), 14, Art.INK, true, true)
	art.box(Rect2(24, 21, 95, 31), Art.PANEL, 15, Art.BORDER)
	art.text("%d G" % route.gold, Vector2(71, 42), 15, Color("#ffc65b"), true, true)
	var badge_y := 58.0
	for badge: Array in run_badges():
		art.box(Rect2(24, badge_y, art.width_of(badge[0], 13) + 24, 26), Art.PANEL, 13, Art.BORDER)
		art.text(badge[0], Vector2(36, badge_y + 18), 13, Color(badge[1]))
		badge_y += 32.0
	if route.has_compass() and route.column < Route.COLUMNS - 1:
		var raised: bool = route.flags.get("compass", false)
		_button(COMPASS_BUTTON, "Put Compass away" if raised else "Use Compass", _toggle_compass, raised)
		if raised:
			art.text("Compass: any node in the next column", Vector2(COMPASS_BUTTON.get_center().x, COMPASS_BUTTON.position.y - 10), 13, Color("#ffd55f"), true, true)
	var route_text := "ROUTE  %02d / %02d       Drag or ← → to explore   ↑ ↓ to choose" % [route.column + 1, Route.COLUMNS]
	art.box(Rect2(14, 795, art.width_of(route_text, 15) + 24, 33), Color(Art.PANEL, 0.88), 9)
	art.text(route_text, Vector2(26, 818), 15, Art.INK)
	_button(Rect2(1142, 785, 105, 38), "Pause", _open_pause)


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
	var class_name_text := "RACCOON" if battle.pet_out else ("WIZARD" if battle.active == 0 else "WARRIOR")
	var changing := battle.switch_progress > 0.0
	var ability_count := battle.ability_count()
	var bench := battle.party.size() == 2 or not battle.pet.is_empty()
	var effect_lines := []
	for name: String in battle.effects:
		if not battle.has_effect(name):
			continue
		var timed: String = "%s %ds" % [name, ceili(battle.effects[name] - battle.time)]
		effect_lines.append(["Repeat: next ability x2" if name == "Repeat" else timed, 12, Art.ACCENT])
	for line: String in battle.gear_notes():
		effect_lines.append([line, 12, Art.ACCENT])
	if battle.mana_bonus > 0:
		effect_lines.append(["Mana +%d x%d" % [battle.mana_bonus, battle.mana_bonus_matches], 12, Art.ACCENT])
	if battle.damage_mult < 1.0:
		effect_lines.append(["Damage -%d%%" % roundi((1.0 - battle.damage_mult) * 100), 12, Color("#fc6681")])
	if battle.speed_penalty > 0:
		effect_lines.append(["Speed -%d" % battle.speed_penalty, 12, Color("#fc6681")])
	if battle.min_match() == 4:
		effect_lines.append(["Matches need 4+", 12, Color("#fc6681")])
	if battle.mana_starved():
		effect_lines.append(["3-matches: no mana", 12, Color("#fc6681")])
	if battle.hexed():
		effect_lines.append(["Hex: %s -1 HP/block %ds" % [names[battle.hex_color], ceili(battle.hex_until - battle.time)], 12, Color("#d08cff")])
	if battle.bind > 0:
		effect_lines.append(["Bound: %d" % battle.bind, 13, Art.ACCENT])
	if battle.webs > 0:
		effect_lines.append(["Webbed: %d" % battle.webs, 13, Art.ACCENT])
	EFFECT_COUNT = effect_lines.size()
	_hud_panel(hero_panel_rect(ability_count, 2 if bench else 1))
	_hud_panel(enemy_panel_rect(shown_enemies().size(), battle.bonus))
	_hud_panel(bottom_panel_rect())
	if battle.message_time > 0.0 or (battle.chain_time > 0 and battle.last_chain > 1):
		_hud_panel(attack_name_rect().grow_individual(0, 4, 0, 6))
	art.text("ABILITY" if battle.pet_out else ("SPELLS" if battle.active == 0 else "SKILLS"), Vector2(ability_rect(0, 1).get_center().x, 164), 13, Art.MUTED, true, true)
	art.text(class_name_text, Vector2(496 - SPREAD, 164), 13, Art.MUTED, true, true)
	# Active effects: listed under the abilities; hidden when nothing is active.
	if EFFECT_COUNT > 0:
		var ex := ability_rect(0, 1).position.x + 4.0
		var top := effects_top(ability_count)
		art.text("ACTIVE EFFECTS", Vector2(ex, top - 24.0), 12, Art.MUTED, false, true)
		var fit := effects_shown(ability_count)
		for k in fit:
			var line: Array = effect_lines[k]
			if k == fit - 1 and fit < EFFECT_COUNT:
				line = ["+%d more (Esc: Stats)" % (EFFECT_COUNT - k), 12, Art.MUTED]
			art.text(line[0], Vector2(ex, top + k * EFFECT_LINE), line[1], line[2])
	for slot in ability_count:
		var id: String = battle.ability(slot)
		var rect := ability_rect(slot, ability_count)
		var ready := battle.can_cast(slot)
		var tint := AbilityFx.tint(id)
		var charged := battle.full_meters(id)
		if not charged.is_empty():
			_full_meter_glow(rect, charged, duration + slot * 0.21, false)
		art.box(rect, Art.PANEL if not ready else Art.PANEL.lerp(tint, 0.08), 9, tint.darkened(0.25) if ready else Art.BORDER, 2 if ready else 1)
		if not charged.is_empty():
			_full_meter_glow(rect, charged, duration + slot * 0.21, true)
		var well := ability_well(rect)
		art.box(well, Color("#0d0d1a"), 8, Color(tint, 0.35) if ready else Color("#24243a"))
		AbilityFx.ready_icon(self, id, well.get_center(), well.size.x * 0.5, duration + slot * 0.37, ready, reduce_motion)
		art.box(Rect2(well.position - Vector2(3, 3), Vector2(17, 17)), Art.PANEL, 5, Art.ACCENT.darkened(0.3) if ready else Art.BORDER)
		art.text(str(slot + 1), well.position + Vector2(5.5, 10), 11, Art.ACCENT if ready else Art.MUTED, true, true, true)
		var title := battle.ability_name(id)
		var left := well.end.x + 10.0
		art.text(title.trim_suffix(" lv 2").trim_suffix(" lv 3") + (" ++" if title.ends_with(" lv 3") else (" +" if id.ends_with("-2") else "")), Vector2(left, rect.position.y + 21), 14, Art.INK if ready else Art.MUTED, false, true)
		var costs: Dictionary = battle.spell_cost(id) if battle.active == 0 and not battle.pet_out else {}
		var x := left
		for c: int in costs:
			art.glyph(glyphs[c], Vector2(x + 5, rect.end.y - 15), 6.5, Art.COLORS[c])
			art.text(str(costs[c]), Vector2(x + 14, rect.end.y - 10), 12, Art.INK if battle.resources[0][c] >= costs[c] else Color("#fc6681"))
			x += 22 if costs.size() > 4 else 28
		var remaining := battle.cooldown_left(slot)
		var state := "Active" if remaining < 0.0 else ("%ds" % ceili(remaining) if remaining > 0.0 else ("Ready" if costs.is_empty() else ""))
		if slot == targeting:
			state = "Pick target"
			art.box(rect.grow(3), Color(0, 0, 0, 0), 11, Color("#ffd166", 0.75 + (0.0 if reduce_motion else 0.25 * sin(duration * 8.0))), 2)
		if not state.is_empty():
			art.text(state, Vector2(rect.end.x - 10 - art.width_of(state, 12), rect.end.y - 10 if costs.size() <= 4 else rect.position.y + 39), 12, Color(tint, 0.95) if state == "Ready" else (Color("#ffd166") if slot == targeting else Art.MUTED))
		toolbar.append([rect, use_ability.bind(slot)])
	var portrait_area := Rect2(449 - SPREAD, 178, 98, 98)
	var lost: bool = ending.get("result", "") == "defeat"
	var fighter: Dictionary = battle.pet if battle.pet_out else hero
	art.portrait(portrait_area, fighter_art(-1), class_name_text, Art.ACCENT if not changing else Color("#f9bb5e"), beaten_pose(ending_phase()) if lost else "normal")
	_beaten_flash(portrait_area, ending_phase(), lost)
	art.glyph("heart", Vector2(455 - SPREAD, 288), 7, Color("#ff435e"))
	_bar(Rect2(468 - SPREAD, 282, 79, 10), float(fighter.hp) / fighter.max_hp, Color("#32c46c"))
	art.text("%d / %d" % [fighter.hp, fighter.max_hp], Vector2(506 - SPREAD, 308), 12, Art.MUTED, true, false, true)
	_draw_weapon_meters(hero)
	art.text("MANA" if battle.active == 0 else "METERS", Vector2(498 - SPREAD, RESOURCE_Y - 11), 13, Art.MUTED, true, true)
	for i in 6:
		var y := RESOURCE_Y + i * RESOURCE_STEP
		var value: int = battle.resources[battle.active][i]
		var cap := resource_max(i)
		var full := value >= cap
		art.box(resource_row_rect(i), Art.PANEL, 7, Art.COLORS[i].darkened(0.2) if full else Art.BORDER)
		art.box(Rect2(451 - SPREAD, y + 4, 23, 23), Art.COLORS[i].darkened(0.17), 5)
		art.glyph(glyphs[i], Vector2(462 - SPREAD, y + 15.5), 8)
		art.text(names[i], Vector2(479 - SPREAD, y + 14), 10, Art.MUTED)
		var amount := "%d/%d" % [value, cap]
		art.text(amount, Vector2(546 - SPREAD - art.width_of(amount, 11, true), y + 14), 11, Art.INK if value > 0 else Art.MUTED, false, true, true)
		var meter := resource_meter_rect(i)
		art.box(meter, Color("#0d0c18"), 3)
		var fill := clampf(float(value) / maxf(1.0, cap), 0.0, 1.0)
		if fill > 0.0:
			art.box(Rect2(meter.position, Vector2(maxf(6.0, meter.size.x * fill), meter.size.y)), Art.COLORS[i].lightened(0.15 if full else 0.0), 3)
	if bench:
		var next := battle.next_fighter()
		if next < 0:
			next = Battle.PET if not battle.pet.is_empty() else 1 - battle.active
		var ally: Dictionary = battle.pet if next == Battle.PET else battle.party[next]
		art.portrait(Rect2(451 - SPREAD, 586, 38, 38), fighter_art(next), "Ally", Art.MUTED, "normal", ally.hp <= 0)
		var label := "Hold Q"
		if changing:
			label = "%.1fs" % maxf(0, maxf(1.0, 5.0 - 0.2 * battle.stat(4)) - battle.switch_progress)
		elif battle.switch_cooldown > 0:
			label = "%ds" % ceili(battle.switch_cooldown)
		_button(Rect2(493 - SPREAD, 588, 61, 31), label, func() -> void: switch_touch = true, changing)
		art.text("%d / %d HP" % [ally.hp, ally.max_hp], Vector2(451 - SPREAD, 644), 11, Art.MUTED)
	_draw_field(glyphs)
	var phase: Array = ending_phase()
	var alive: Array = battle.living() if ending.is_empty() else ending.enemies
	var shown := shown_enemies()
	for slot in shown.size():
		var enemy: Dictionary = shown[slot]
		var definition: Array = Data.ENEMIES[enemy.id]
		var multiple := shown.size() > 2
		var rect := enemy_rect(slot, shown.size())
		var x := rect.position.x
		var y := rect.position.y - 18
		var s := rect.size.x
		var i := _index_of(alive, enemy)
		if i < 0:
			_draw_fallen(enemy, rect, multiple)
			continue
		var selected := battle.target == i
		art.text(definition[0], Vector2(x + s * 0.5, y + 4), 10 if multiple else 14, Art.INK if selected else Art.MUTED, true, true)
		var pose := _pose(enemy.hp, enemy.hurt > battle.time)
		if ending.get("result", "") == "victory":
			pose = beaten_pose(phase)
		art.portrait(rect, definition[5], definition[0], Color("#eb5366") if selected else Art.BORDER, pose)
		if pose == "defeat" and not art.has_pose(definition[5], "defeat"):
			_knocked_out(rect)
		_beaten_flash(rect, phase, ending.get("result", "") == "victory")
		if ending.is_empty():
			_draw_enemy_badges(rect, enemy, multiple)
		if enemy.armor > 0 and enemy.armor_until > battle.time:
			_armor_badge(rect.end - Vector2(14, 14), minf(1.0, (enemy.armor_until - battle.time) / 20.0), enemy.armor, multiple)
		_bar(Rect2(x, y + s + 26, s, 9), float(enemy.hp) / enemy.max_hp, Color("#ff3057"))
		art.text("%d / %d HP" % [enemy.hp, enemy.max_hp], Vector2(x + s * 0.5, y + s + 51), 11, Art.INK, true, false, true)
		var charge: float = enemy.charge / enemy.attack[1]
		_bar(Rect2(x, y + s + 59, s, 8), charge, Color("#ffbd4f"))
		art.text(enemy.attack[0], Vector2(x + s * 0.5, y + s + 83), 10 if multiple else 12, Art.MUTED, true)
		if ending.is_empty() and enemy.hp > 0:
			_draw_intent(battle.enemy_intent(enemy), intent_rect(slot, shown.size()), multiple)
		if targeting >= 0 and ending.is_empty():
			_target_badge(target_badge_rect(slot, shown.size()), i + 1)
		toolbar.append([rect.grow(6), click_enemy.bind(i)])
	_draw_lasting(alive)
	for fx: Dictionary in move_effects:
		EnemyFx.draw_move(self, fx, reduce_motion)
	for fx: Dictionary in effects:
		AbilityFx.draw_effect(self, fx, reduce_motion)
	_draw_weapon_hits()
	_draw_end_wall(phase)
	if battle.message_time > 0.0:
		art.text(battle.message, Vector2(765, ATTACK_NAME_Y), 17, Art.ACCENT, true, true)
	elif battle.chain_time > 0 and battle.last_chain > 1:
		art.text("CHAIN  x%d" % battle.last_chain, Vector2(765, 704), 20, Color("#ffd55f"), true, true)
	if not paused and bar_buttons().is_empty():
		art.text("MOVE  Arrows/WASD    SWAP  Space    RAISE  Shift    ABILITIES  1-8    POTIONS  %s    GEAR  E R F" % " ".join(POTION_KEYS.slice(0, route.max_potions())), Vector2(FIELD.get_center().x, 752), 13, Art.MUTED, true)
	if battle.bonus:
		var bx := SPREAD
		art.box(Rect2(975 + bx, 157, 285, 330), Art.PANEL, 14, Color("#ffc44d"), 2)
		art.text("BONUS ROUND", Vector2(1117 + bx, 197), 26, Color("#ffd55f"), true, true)
		art.text("%.1fs" % battle.bonus_time, Vector2(1117 + bx, 240), 30, Art.INK, true, true, true)
		_bar(Rect2(1000 + bx, 256, 235, 10), battle.bonus_time / battle.bonus_total, Color("#ffbd4f"))
		art.text("Clear the trophies of every foe you defeated.", Vector2(1117 + bx, 290), 12, Art.MUTED, true)
		for i in 6:
			var y := 312 + i * 27
			art.glyph(Data.ELEMENT_GLYPHS[i], Vector2(1010 + bx, y + 9), 8, Art.COLORS[i])
			art.text(Data.WIZARD_COLORS[i], Vector2(1026 + bx, y + 14), 13, Art.INK)
			art.text("+%d" % battle.bonus_mana[i], Vector2(1232 + bx, y + 14), 14, Art.INK, false, true, true)
	var extras := bar_buttons()
	if extras.has("Raise stack"):
		_button(raise_button_rect(), "Raise stack", func() -> void: fast_touch = true, fast_touch)
	var belt := route.max_potions()
	for i in belt:
		var rect := potion_button_rect(i, belt)
		var held := i < battle.potions.size()
		var usable := held and not battle.bonus
		_button(rect, "" if held else "%s  -" % POTION_KEYS[i], _potion.bind(i), false, usable)
		if held:
			art.text(POTION_KEYS[i], Vector2(rect.position.x + (15 if belt <= 3 else 11), rect.get_center().y + 5), 15 if belt <= 3 else 13, Art.INK if usable else Art.MUTED, true, true)
			PotionIcons.draw(art.canvas, battle.potions[i], potion_icon_rect(rect), not usable)
			if rect.has_point(mouse_point):
				var potion: Array = Data.POTIONS[battle.potions[i]]
				art.text("%s: %s" % [potion[0], potion[2]], Vector2(1013, 770), 12, Art.MUTED, true)
	var actives := battle.gear_actives()
	for k in actives.size():
		var wait := battle.gear_wait(k)
		var gear_label: String = Battle.GEAR_KEYS[k] + "  " + Data.EQUIPMENT[actives[k].id].active.name + ("" if wait == 0.0 else ("  used" if wait < 0 else "  %ds" % ceili(wait)))
		_button(gear_button_rect(k), gear_label, battle.use_gear.bind(k), false, wait == 0.0)
	if extras.has("Pause"):
		_button(pause_button_rect(), "Pause", _open_pause)


# On-screen buttons in the battle bar besides potions and gear (no Hint: H still shows one).
func bar_buttons() -> Array:
	return ["Raise stack", "Pause"] if touch_view() else []


# Touch-only buttons take the upper row of the bar, where keyboards get the key hints instead.
static func raise_button_rect() -> Rect2:
	return Rect2(bottom_panel_rect().position.x + 11, 738, 120, 38)


static func pause_button_rect() -> Rect2:
	return Rect2(bottom_panel_rect().end.x - 116, 738, 105, 38)


# Run-wide extras shown under the gold on the map: [text, colour].
func run_badges() -> Array:
	var badges := []
	if route.tongues > 0:
		badges.append(["%d Monster Tongue%s" % [route.tongues, "" if route.tongues == 1 else "s"], "#f0a0c0"])
	if route.companion == "raccoon":
		badges.append(["Raccoon companion: %d HP, Bite (hold Q)" % Data.COMPANION_HP, "#c8c0d8"])
	if route.flags.get("pack_tactics", false):
		badges.append(["Pack Tactics: wolf blocks hit all foes for %d" % Data.PACK_DAMAGE, "#b3a8dd"])
	return badges


# Portrait art for a fighter: a hero index, Battle.PET, or -1 for whoever is on the field now.
func fighter_art(who: int) -> String:
	if who < 0:
		who = Battle.PET if battle.pet_out else battle.active
	if who == Battle.PET:
		return "symbol:raccoon"
	return "frog-wizard" if who == 0 else "warrior"


# Max for the active hero's mana colour (Wizard) or meter (Warrior).
func resource_max(color: int) -> int:
	return battle.max_mana() if battle.active == 0 else battle.meter_max(color)


const RESOURCE_Y := 366.0
const RESOURCE_STEP := 34.0


static func resource_row_rect(color: int) -> Rect2:
	return Rect2(445 - SPREAD, RESOURCE_Y + color * RESOURCE_STEP, 106, 30)


static func resource_meter_rect(color: int) -> Rect2:
	return Rect2(479 - SPREAD, RESOURCE_Y + color * RESOURCE_STEP + 19, 67, 6)


# Weapon meters sit in one row under the hero's HP: one full-width cell, or two halves when dual-wielding.
static func weapon_meter_rects(count: int) -> Array:
	if count <= 1:
		return [Rect2(445 - SPREAD, 314, 106, 22)] if count == 1 else []
	return [Rect2(445 - SPREAD, 314, 52, 22), Rect2(499 - SPREAD, 314, 52, 22)]


func _draw_weapon_meters(hero: Dictionary) -> void:
	var list := Battle.weapons(hero)
	var rects := weapon_meter_rects(list.size())
	for k in list.size():
		var entry: Dictionary = list[k]
		var definition: Dictionary = Data.EQUIPMENT[entry.id]
		var info: Array = definition.strike
		var rect: Rect2 = rects[k]
		var tint: Color = Data.RARITY_COLORS[definition.rarity]
		var flash := 0.0
		for hit: Dictionary in weapon_hits:
			if hit.weapon == k:
				flash = maxf(flash, 1.0 - hit.t / WEAPON_HIT_TIME)
		art.box(rect, Art.PANEL.lerp(tint, 0.25 * flash), 6, tint.darkened(0.2).lerp(Color.WHITE, 0.5 * flash), 1)
		var bar := Rect2(rect.position.x + 22, rect.end.y - 6, rect.size.x - 26, 3)
		art.box(bar, Color("#0d0c18"), 1)
		var fill := clampf(float(entry.get("meter", 0)) / info[0], 0.0, 1.0)
		if fill > 0.0:
			art.box(Rect2(bar.position, Vector2(maxf(2.0, bar.size.x * fill), bar.size.y)), tint.lightened(0.2), 1)
		GearIcons.draw(art.canvas, entry.id, Rect2(rect.position + Vector2(3, 3), Vector2(16, 16)))
		var count := "%d/%d" % [entry.get("meter", 0), info[0]]
		var size := 10 if list.size() == 1 else 9
		art.text(count, Vector2(rect.end.x - 4 - art.width_of(count, size, true), rect.position.y + 12), size, Art.INK, false, true, true)
		if list.size() == 1:
			art.text("%d dmg" % info[1], Vector2(rect.position.x + 23, rect.position.y + 12), 9, tint)


func _on_weapon_struck(weapon: int, focus: int, count: int, damage: int) -> void:
	var rects := weapon_meter_rects(Battle.weapons(battle.party[battle.active]).size())
	var from: Vector2 = rects[weapon].get_center() if weapon < rects.size() else hero_center()
	var entry: Dictionary = Battle.weapons(battle.party[battle.active])[weapon]
	weapon_hits.append({"weapon": weapon, "from": from, "to": living_rect(focus, count).get_center(), "damage": damage, "color": Data.RARITY_COLORS[Data.EQUIPMENT[entry.id].rarity], "t": 0.0})


# A weapon strike: a spinning blade flies to the enemy, then a cross slash and the damage number.
# Reduce motion shows only the impact ring and number.
func _draw_weapon_hits() -> void:
	for hit: Dictionary in weapon_hits:
		var p: float = hit.t / WEAPON_HIT_TIME
		var color: Color = hit.color.lightened(0.3)
		var to: Vector2 = hit.to
		var fly := 0.0 if reduce_motion else 0.4
		if p < fly:
			var q := p / fly
			var head: Vector2 = hit.from.lerp(to, q * q) + Vector2(0, -60.0 * sin(q * PI))
			var spin := q * TAU * 2.0
			for k in 4:
				var lag := maxf(0.0, q - k * 0.025)
				var back: Vector2 = hit.from.lerp(to, lag * lag) + Vector2(0, -60.0 * sin(lag * PI))
				draw_circle(back, 5.0 - k, Color(color, 0.5 - k * 0.1), true, -1, true)
			var arm := Vector2(cos(spin), sin(spin)) * 9.0
			draw_line(head - arm, head + arm, Color.WHITE, 3.0, true)
			draw_line(head - arm.orthogonal(), head + arm.orthogonal(), color, 3.0, true)
			continue
		var r := clampf((p - fly) / (1.0 - fly), 0.0, 1.0)
		var fade := 1.0 - r
		draw_arc(to, 18.0 + 26.0 * r, 0.0, TAU, 28, Color(color, 0.8 * fade), 3.0, true)
		if not reduce_motion:
			var reach := 26.0 * minf(1.0, r * 3.0)
			draw_line(to + Vector2(-reach, -reach), to + Vector2(reach, reach), Color(Color.WHITE, fade), 4.0, true)
			draw_line(to + Vector2(reach, -reach), to + Vector2(-reach, reach), Color(color, fade), 4.0, true)
		var number := to + Vector2(0, 8.0 - (0.0 if reduce_motion else 16.0 * r))
		art.text("-%d" % hit.damage, number + Vector2(1.5, 1.5), 22, Color(0, 0, 0, 0.8 * fade), true, true)
		art.text("-%d" % hit.damage, number, 22, Color(Color("#ffdf6b"), fade), true, true)


# Centre of the hero portrait, where spells start and enemy moves land.
static func hero_center() -> Vector2:
	return Vector2(498 - SPREAD, 227)


# Ability boxes fill the hero panel's left column, above the Active Effects list; they tighten when
# there are many, or when the effects would otherwise lose more than a few lines.
static func ability_rect(slot: int, count: int) -> Rect2:
	var step := 76.0
	if count > 6 or (EFFECT_COUNT > 0 and 180.0 + count * step + 40.0 + mini(EFFECT_COUNT, 4) * EFFECT_LINE > EFFECTS_BOTTOM):
		step = 60.0 if EFFECT_COUNT > 0 and count > 7 else 62.0
	return Rect2(222 - SPREAD, 180 + slot * step, 214, step - 8)


# Colour of a Warrior skill's full-meter glow: cycles through its full meters' colours.
static func full_glow_color(meters: Array, t: float, still: bool) -> Color:
	if still or meters.size() == 1:
		return Art.COLORS[meters[0]]
	return Art.COLORS[meters[int(floorf(t / 0.8)) % meters.size()]]


static func full_glow_strength(t: float, still: bool) -> float:
	return 0.8 if still else 0.55 + 0.45 * sin(t * TAU * 1.6)


# A strong pulsing halo in the meter's colour behind the box, then a bright border and two sparks
# racing around it. Reduce motion keeps a steady halo and border with no sparks.
func _full_meter_glow(rect: Rect2, meters: Array, t: float, front: bool) -> void:
	var color := full_glow_color(meters, t, reduce_motion)
	var strength := full_glow_strength(t, reduce_motion)
	if not front:
		for ring in 4:
			art.box(rect.grow(2.0 + ring * 3.0), Color(color, strength * (0.42 - ring * 0.09)), 11 + ring * 3)
		return
	art.box(rect, Color(color, 0.1 * strength), 9, Color(color.lightened(0.25), 0.6 + 0.4 * strength), 2)
	if reduce_motion:
		return
	var perimeter := 2.0 * (rect.size.x + rect.size.y)
	for k in 2:
		var d := fposmod(t * 260.0 + k * perimeter * 0.5, perimeter)
		var p := rect.position
		if d < rect.size.x:
			p += Vector2(d, 0)
		elif d < rect.size.x + rect.size.y:
			p += Vector2(rect.size.x, d - rect.size.x)
		elif d < 2.0 * rect.size.x + rect.size.y:
			p += Vector2(rect.size.x - (d - rect.size.x - rect.size.y), rect.size.y)
		else:
			p += Vector2(0, rect.size.y - (d - 2.0 * rect.size.x - rect.size.y))
		draw_circle(p, 6.0, Color(color, 0.35), true, -1, true)
		draw_circle(p, 3.0, color.lightened(0.6), true, -1, true)


static func ability_well(rect: Rect2) -> Rect2:
	return Rect2(rect.position + Vector2(7, 7), Vector2.ONE * (rect.size.y - 14))


# Each enemy slot always reserves INTENT_H under its move name for the intent preview,
# so portraits never move when the preview changes.
const INTENT_H := 46.0


# Targeting number badge in the gap left of each portrait, clear of the board, portraits, bars and intents.
static func target_badge_rect(i: int, count: int) -> Rect2:
	var rect := enemy_rect(i, count)
	var d := 20.0 if count > 2 else 26.0
	return Rect2(rect.position.x - d - 3.0, rect.position.y + 4.0, d, d)


func _target_badge(rect: Rect2, number: int) -> void:
	var pulse := 0.0 if reduce_motion else 0.5 + 0.5 * sin(duration * 7.0)
	var c := rect.get_center()
	var r := rect.size.x * 0.5
	draw_circle(c, r + 1.0 + pulse * 1.5, Color("#ffd166", 0.35 + 0.25 * pulse), true, -1, true)
	draw_circle(c, r - 1.0, Color("#ffd166"), true, -1, true)
	art.text(str(number), c + Vector2(0, r * 0.42), 13 if r > 11.0 else 11, Color("#1a1220"), true, true)


# Abilities that hit one enemy ask for a target when several are alive, unless the Targeting option
# picks one. Pressing the same ability again cancels; nothing is spent until the cast happens.
func use_ability(slot: int) -> void:
	if targeting == slot:
		targeting = -1
		return
	targeting = -1
	if not battle.can_cast(slot):
		return
	var alive := battle.living()
	if Battle.needs_target(battle.ability(slot)) and alive.size() > 1:
		match target_mode:
			0:
				targeting = slot
				return
			1:
				battle.pick_target(0)
			2:
				battle.pick_target(Battle.lowest_hp(alive))
	battle.cast(slot)


func choose_target(index: int) -> void:
	if targeting < 0 or index < 0 or index >= battle.living().size():
		return
	var slot := targeting
	targeting = -1
	battle.pick_target(index)
	battle.cast(slot)


func click_enemy(index: int) -> void:
	if targeting >= 0:
		choose_target(index)
	else:
		battle.pick_target(index)


func can_target(slot: int) -> bool:
	return scene == "battle" and battle != null and ending.is_empty() and battle.can_cast(slot) and battle.living().size() > 1


func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(settings_path) != OK:
		return
	reduce_motion = bool(config.get_value("settings", "reduce_motion", reduce_motion))
	target_mode = clampi(int(config.get_value("settings", "targeting", target_mode)), 0, TARGET_MODES.size() - 1)


func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("settings", "reduce_motion", reduce_motion)
	config.set_value("settings", "targeting", target_mode)
	config.save(settings_path)


static func enemy_rect(i: int, count: int) -> Rect2:
	var multiple := count > 2
	var x := (981 + (i % 3) * 94 if multiple else 988) + SPREAD
	var y := 159 + floori(i / 3.0) * (168 + INTENT_H) if multiple else 159 + (209 + INTENT_H) * i
	var s := 68 if multiple else 105
	return Rect2(x, y + 18, s, s)


# Everything drawn for one enemy slot except the intent: name, portrait, bars and move name.
static func enemy_slot_rect(i: int, count: int) -> Rect2:
	var rect := enemy_rect(i, count)
	return Rect2(rect.position.x, rect.position.y - 26, rect.size.x, rect.size.y + 95)


static func intent_rect(i: int, count: int) -> Rect2:
	var rect := enemy_rect(i, count)
	var width := 88.0 if count > 2 else 160.0
	return Rect2(rect.get_center().x - width * 0.5, rect.end.y + 70, width, INTENT_H)


const INTENT_EFFECTS := {
	"Poison": ["water", "#6fd04f"], "Burn": ["fire", "#ff7a3a"], "Confuse": ["wind", "#ff8fa8"],
	"Bind": ["counter", "#d6a25c"], "Curse": ["moon", "#b98cff"], "Bomb": ["fire", "#ff4a4a"],
	"Goop": ["water", "#8fdc5a"], "Ignite": ["fire", "#ff5a2a"], "Web": ["wind", "#d8d8e8"],
	"Swap": ["counter", "#a6b8ff"], "Venom": ["water", "#c06bff"], "Sand": ["sun", "#e0bb78"],
	"Slam": ["stun", "#ff9e57"], "Thorns": ["spark", "#9fdc6a"], "Stun": ["stun", "#ffe14d"], "Seal": ["shield", "#c4a0ff"], "Summon": ["sword", "#ffb257"], "Armor": ["shield", "#9fb6d8"],
	"Heal": ["heart", "#ff6b81"], "Barrier": ["shield", "#7fd6ff"], "Strength": ["sword", "#ff9e57"],
	"Haste": ["bolt", "#ffd15f"], "Charge": ["sun", "#ffd15f"], "Disease": ["moon", "#a8e05a"],
	"Hex": ["moon", "#d08cff"], "Feast": ["counter", "#b0b0c0"], "Dice": ["spark", "#ffd15f"],
}


# Charging move preview: damage chip, mini garbage pieces, then a symbol and word per effect.
func _draw_intent(info: Dictionary, area: Rect2, multiple: bool) -> void:
	var chips: Array = []
	if info.damage > 0:
		var label: String = ("≤%d" if info.up_to else "%d") % info.damage
		if info.get("times", 1) > 1:
			label += "×%d" % info.times
		chips.append(["damage", 24.0 + art.width_of(label, 11, true), label])
	for piece: Dictionary in info.garbage:
		var count := "×%d" % piece.count if not piece.has("count_max") else "×%d-%d" % [piece.count, piece.count_max]
		var tall := "%d" % piece.height if not piece.has("height_max") else "%d-%d" % [piece.height, piece.height_max]
		var note := ""
		if piece.height > 1 or piece.has("height_max"):
			note = "×" + tall
		if piece.count > 1 or piece.has("count_max"):
			note = count
		var mini: float = minf(4.0 + piece.width * 3.0, 28.0) if multiple else 6.0 + piece.width * 4.0
		chips.append(["garbage", mini + (art.width_of(note, 9, true) + 3.0 if not note.is_empty() else 0.0), note, piece, mini])
	var total := 0.0
	for chip: Array in chips:
		total += chip[1] + 4.0
	var x := area.get_center().x - (total - 4.0) * 0.5
	var y := area.position.y
	for chip: Array in chips:
		if chip[0] == "damage":
			var tint := Color("#a77bff") if info.magic else Color("#ff4d63")
			var chip_rect := Rect2(x, y, chip[1], 16)
			art.box(chip_rect, tint.darkened(0.55), 5, tint, 1)
			art.glyph("bolt" if info.magic else "sword", Vector2(x + 9, y + 8), 5.5, tint.lightened(0.3))
			art.text(chip[2], Vector2(x + 17, y + 12.5), 11, Art.INK, false, true)
		else:
			var piece: Dictionary = chip[3]
			var color: Color = GARBAGE_COLORS.get(piece.kind, Color("#5c5b77"))
			var h := 8.0 if piece.height == 1 else 13.0
			var block := Rect2(x, y + 8 - h * 0.5, chip[4], h)
			art.box(block, color.darkened(0.29), 3, color.lightened(0.25), 1)
			var cell: float = block.size.x / piece.width
			if cell >= 3.0:
				for c in range(1, piece.width):
					art.line(Vector2(block.position.x + c * cell, block.position.y + 2), Vector2(block.position.x + c * cell, block.end.y - 2), color.lightened(0.25), 1)
			if not chip[2].is_empty():
				art.text(chip[2], Vector2(block.end.x + 2, y + 12), 9, Art.INK, false, true)
		x += chip[1] + 4.0
	var effects: Array = info.effects
	var line_y := y + 20.0 + (0.0 if not chips.is_empty() else -2.0)
	var per_line := 1 if multiple else 2
	for start in range(0, effects.size(), per_line):
		var row: Array = effects.slice(start, start + per_line)
		var widths: Array = []
		var row_w := 0.0
		for name: String in row:
			var w := 14.0 + art.width_of(name, 10, true)
			widths.append(w)
			row_w += w + 8.0
		var ex := area.get_center().x - (row_w - 8.0) * 0.5
		for k in row.size():
			var look: Array = INTENT_EFFECTS.get(row[k], ["spark", "#ffffff"])
			art.glyph(look[0], Vector2(ex + 5, line_y + 6), 5.5, Color(look[1]))
			art.text(row[k], Vector2(ex + 13, line_y + 10), 10, Color(look[1]).lerp(Art.INK, 0.4), false, true)
			ex += widths[k] + 8.0
		line_y += 13.0


func _on_ability_used(id: String, focus: int, count: int) -> void:
	var points := []
	for i in count:
		if AbilityFx.base(id) in AbilityFx.ALL_TARGETS or i == focus:
			points.append(living_rect(i, count).get_center())
	if AbilityFx.base(id) == "rainbow-blast":
		points.clear()
		for i in count:
			points.append(living_rect(i, count).get_center())
	var row_y := BOARD_POS.y + (battle.board.cursor.y - battle.board.rise) * TILE
	effects.append(AbilityFx.make(id, hero_center(), points, row_y, FIELD))


func _on_garbage_revealed(cell: Vector2i, kind: String) -> void:
	shards.append({"cell": cell, "kind": kind, "t": 0.0})


func _on_enemy_moved(focus: int, count: int, enemy_id: String, move: String) -> void:
	var enemy: Dictionary = battle.living()[focus]
	var column_x := BOARD_POS.x + (clampi(enemy.get("marker", 0), 0, Board.COLS - 1) + 0.5) * TILE
	move_effects.append(EnemyFx.make(enemy_id, move, living_rect(focus, count).get_center(), hero_center(), FIELD, column_x))


func _age_effects(dt: float) -> void:
	for fx: Dictionary in effects + move_effects:
		fx.t += dt
	effects = effects.filter(func(fx: Dictionary) -> bool: return fx.t < fx.life)
	for shard: Dictionary in shards:
		shard.t += dt
	shards = shards.filter(func(shard: Dictionary) -> bool: return shard.t < SHARD_TIME)
	for hit: Dictionary in weapon_hits:
		hit.t += dt
	weapon_hits = weapon_hits.filter(func(hit: Dictionary) -> bool: return hit.t < WEAPON_HIT_TIME)
	move_effects = move_effects.filter(func(fx: Dictionary) -> bool: return fx.t < fx.life)


# Lasting looks that hold for as long as each status or state is active in the battle right now.
func lasting_looks() -> Array:
	var looks := []
	for name: String in battle.effects:
		if battle.has_effect(name):
			looks.append([EnemyFx.LASTING.get(name, ""), battle.effects[name] - battle.time])
	if battle.bind > 0:
		looks.append(["bound", 9.0])
	if battle.webs > 0:
		looks.append(["webbed", 9.0])
	return looks


static func enemy_looks(enemy: Dictionary, time: float) -> Array:
	var looks := []
	if enemy.armor > 0 and enemy.armor_until > time:
		looks.append("armor")
	if not enemy.barrier.is_empty():
		looks.append("barrier")
	if enemy.bonus > 0:
		looks.append("sun")
	if enemy.burn > time:
		looks.append("aflame")
	if enemy.stun > time:
		looks.append("stunned")
	if enemy.get("rage", 0.0) > time:
		looks.append("enraged")
	return looks


# Small counters drawn in the portrait's top-left corner for enemy passives: [glyph, text, colour].
static func enemy_badges(enemy: Dictionary) -> Array:
	var badges := []
	if enemy.get("thorns", 0) > 0:
		badges.append(["spark", str(enemy.thorns), "#9fdc6a"])
	match enemy.id:
		"bomb":
			var left := ceili(enemy.fuse)
			badges.append(["fire", "%d:%02d" % [floori(left / 60.0), left % 60], "#ff7a3a"])
		"owl_man":
			badges.append(["stun", "%d/%d" % [enemy.hits % Data.OWL_STUN_HITS, Data.OWL_STUN_HITS], "#ffe14d"])
		"carnivorous_plant":
			badges.append(["wind", "%ds" % ceili(enemy.flies), "#c9e86a"])
	if enemy.get("disease", 0) > 0:
		badges.append(["moon", "%d" % enemy.disease, "#a8e05a"])
	return badges


func _draw_enemy_badges(rect: Rect2, enemy: Dictionary, small: bool) -> void:
	var y := rect.position.y + 3.0
	var h := 14.0 if small else 17.0
	for badge: Array in enemy_badges(enemy):
		var size := 9 if small else 11
		var w := h + 2.0 + art.width_of(badge[1], size, true)
		var chip := Rect2(rect.position.x + 3.0, y, w, h)
		var tint := Color(badge[2])
		art.box(chip, Color("#0d0c18", 0.85), 5, tint.darkened(0.2), 1)
		art.glyph(badge[0], Vector2(chip.position.x + h * 0.5, chip.get_center().y), h * 0.3, tint)
		art.text(badge[1], Vector2(chip.position.x + h, chip.end.y - h * 0.28), size, Art.INK, false, true, true)
		y += h + 2.0


func _draw_lasting(alive: Array) -> void:
	var t := 0.0 if reduce_motion else duration
	var centers := []
	var shown := shown_enemies()
	var rects := []
	for enemy: Dictionary in alive:
		var slot := _index_of(shown, enemy)
		rects.append(enemy_rect(slot, shown.size()) if slot >= 0 else Rect2())
		centers.append(rects[-1].get_center())
	for entry: Array in lasting_looks():
		EnemyFx.draw_lasting(self, entry[0], t, hero_center(), FIELD, centers, entry[1], reduce_motion)
	for i in alive.size():
		var colors := []
		for element: int in alive[i].barrier:
			colors.append(Art.COLORS[element])
		for look: String in enemy_looks(alive[i], battle.time):
			EnemyFx.draw_enemy_state(self, look, rects[i], t + i, colors, reduce_motion)


func _on_garbage_landed(_id: int, cells: int) -> void:
	# Several pieces landing together restart the shake at the strongest power instead of adding up.
	var remaining := shake_power * pow(maxf(0.0, 1.0 - shake_time / SHAKE_TIME), 2.0)
	shake_power = maxf(remaining, minf(SHAKE_MAX, SHAKE_BASE + SHAKE_PER_CELL * cells))
	shake_time = 0.0


# Vertical board offset: down on impact, then a damped bounce that settles by SHAKE_TIME.
static func shake_offset(time: float, power: float) -> float:
	if time >= SHAKE_TIME or power <= 0.0:
		return 0.0
	var fade := 1.0 - time / SHAKE_TIME
	return power * fade * fade * cos(time * SHAKE_FREQ)


func _draw_field(glyphs: Array) -> void:
	var shake := 0.0 if reduce_motion else shake_offset(shake_time, shake_power)
	# The shake offsets the board on top of the window's letterbox transform, then restores it.
	_board_frame()
	draw_set_transform_matrix(board_transform(shake))
	_draw_board(glyphs)
	if ending.is_empty() and battle.chomp_rows() > 0:
		_draw_chomp_zone(chomp_zone_rect(battle.board.rise, battle.chomp_rows()), battle.board.top_occupied(battle.chomp_rows()))
	if ending.is_empty() and battle.swipe_rows() > 0:
		_draw_swipe_line(swipe_line_y(battle.board.rise, battle.swipe_rows()), battle.board.top_occupied(battle.swipe_rows()))
	draw_set_transform(render_origin, 0, Vector2.ONE * render_scale)
	_draw_incoming()


# The board rows a charging Chomp will bite, following the stack as it rises and clipped to the board.
static func chomp_zone_rect(rise: float, rows: int) -> Rect2:
	var top := BOARD_POS.y - rise * TILE
	var y0 := maxf(top, FIELD.position.y + 4.0)
	return Rect2(BOARD_POS.x - 4.0, y0, Board.COLS * TILE + 8.0, top + rows * TILE - y0)


# Swipe's threshold: the bottom edge of the rows that must hold a block, following the rising stack.
static func swipe_line_y(rise: float, rows: int) -> float:
	return BOARD_POS.y - rise * TILE + rows * TILE - 2.0


# A line across the board: pulsing red while nothing is above it (Swipe would hit), steady green
# once any block is. Reduce motion keeps the red steady.
func _draw_swipe_line(y: float, safe: bool) -> void:
	if y < FIELD.position.y + 4.0 or y > FIELD.end.y - 4.0:
		return
	var color := Color("#3ee07a") if safe else Color("#ff3348")
	var pulse := 1.0 if safe or reduce_motion else 0.6 + 0.4 * sin(duration * TAU * 1.4)
	var left := FIELD.position.x + 4.0
	var right := FIELD.end.x - 4.0
	draw_rect(Rect2(left, y - 6.0, right - left, 12.0), Color(color, 0.14 * pulse))
	draw_line(Vector2(left, y), Vector2(right, y), Color(0.02, 0.01, 0.05, 0.8), 6.0)
	draw_line(Vector2(left, y), Vector2(right, y), Color(color, 0.95 * pulse), 3.0)
	for x in [left + 2.0, right - 2.0]:
		draw_circle(Vector2(x, y), 4.0, Color(color, pulse), true, -1, true)


# Pulsing red outline; it glows harder while something is already in the zone (Chomp would hit).
# Reduce motion keeps it steady.
func _draw_chomp_zone(rect: Rect2, armed: bool) -> void:
	var pulse := 0.5 if reduce_motion else 0.5 + 0.5 * sin(duration * TAU * 1.4)
	var red := Color("#ff3348")
	draw_rect(rect, Color(red, (0.1 if armed else 0.05) + 0.05 * pulse))
	for ring in 3:
		var alpha := (0.9 if armed else 0.65) * (0.55 + 0.45 * pulse) * (1.0 - ring * 0.32)
		art.box(rect.grow(ring * 2.0), Color(0, 0, 0, 0), 8 + ring * 2, Color(red, alpha), 3 if ring == 0 else 2)


# Tetris Attack style warning: each queued garbage piece shows as a mini block above the board,
# sized by its width and stacked by its height, carrying the sender's symbol.
func _draw_incoming() -> void:
	var queued: Array = battle.board.queued
	var x := FIELD.position.x + 4
	for entry: Dictionary in queued:
		var rect := incoming_rect(entry, x)
		if rect.end.x > FIELD.end.x:
			break
		var warn: float = entry.get("warn", 0.0)
		var color: Color = GARBAGE_COLORS.get(entry.kind, Color("#5c5b77"))
		var fill := color.darkened(0.29)
		if warn < 0.4 and not reduce_motion:
			fill = fill.lerp(Color.WHITE, 0.25 + 0.25 * sin(duration * 30.0))
		var rows: int = mini(entry.height, 3)
		for r in rows:
			var offset := Vector2(r * 3.0, -r * 3.0)
			art.box(Rect2(rect.position + offset, rect.size), fill if r == rows - 1 else fill.darkened(0.2), 4, color.lightened(0.25), 1)
		var top := Rect2(rect.position + Vector2((rows - 1) * 3.0, -(rows - 1) * 3.0), rect.size)
		var source: String = entry.get("source", "")
		if Symbols.has(source):
			Symbols.draw(art.canvas, source, top.get_center() - Vector2(0 if entry.height == 1 else 7, 0), 7.0, Art.INK.lerp(fill, 0.12), fill)
		if entry.height > 1:
			art.text("×%d" % entry.height, Vector2(top.end.x - 10, top.get_center().y + 4), 10, Art.INK, true, true)
		x = rect.end.x + (rows - 1) * 3.0 + 6.0


static func incoming_rect(entry: Dictionary, x: float) -> Rect2:
	return Rect2(x, FIELD.position.y - BOARD_FRAME - 24, 18.0 + entry.width * 5.0 + (10.0 if entry.height > 1 else 0.0), 20)


func _draw_board(glyphs: Array) -> void:
	art.box(FIELD, Color("#151527"), 6, Color("#33334e"), 2)
	var board := battle.board
	var sink := 0.0 if reduce_motion else board.sink
	var origin := BOARD_POS - Vector2(0, (board.rise + sink) * TILE)
	# While a stomp's slide plays, the rows it pushed below the board are still drawn sinking out of view.
	var rows: Array = board.grid + board.buried.slice(0, ceili(sink))
	# Top-row squash while pressed against the ceiling (React scales the top row to 0.85).
	var squish := 0.0
	if battle.squished():
		squish = 0.85 if reduce_motion else 0.84 + 0.05 * sin(duration * 16.0)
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
	var glow := ignite_glow(reduce_motion, duration)
	for id: int in board.garbage:
		var piece: Dictionary = board.garbage[id]
		var ignited := battle.piece_ignited(piece)
		# The span includes rows a stomp pushed into the incoming row or below the board.
		var span: Rect2i = board.piece_span(id)
		if not span.has_area():
			continue
		var p: Vector2i = span.position
		var end: Vector2i = span.end - Vector2i.ONE
		var drop: float = piece.get("fall", 0.0) if not reduce_motion else 0.0
		var hidden: int = piece.get("overflow", 0)
		var rect := _landing(Rect2(origin + Vector2(p) * TILE + Vector2(0, (drop - hidden) * TILE), Vector2(end - p + Vector2i(1, 1 + hidden)) * TILE - Vector2(4, 4)), piece.get("land", 0.0))
		var full := rect
		if hidden > 0 and piece.has("fall"):
			# Still dropping in from above: only the part inside the board is visible.
			rect = rect.intersection(FIELD.grow(-3))
		elif hidden > 0:
			# Rows that do not fit stick out above the board and off the top of the screen.
			var screen_top := _screen_rect().position.y
			rect = rect.intersection(Rect2(FIELD.position.x + 3, screen_top, FIELD.size.x - 6, FIELD.end.y - 3 - screen_top))
		else:
			if p.y == 0 and board._settled(board.grid[p.y][p.x]):
				rect = _squash_top(rect, squish)
			rect = rect.intersection(FIELD.grow(-3))
		if rect.has_area():
			var color := garbage_tint(piece.kind, ignited)
			var fill := color.darkened(0.29)
			if ignited:
				# Burning garbage: a hot red halo that breathes (steady with reduce motion).
				for ring in 3:
					art.box(rect.grow(3.0 + ring * 3.0), Color(1.0, 0.18, 0.12, glow * (0.34 - ring * 0.09)), 9 + ring * 3)
			if piece.has("converting"):
				var flash: float = 0.6 if reduce_motion else 0.35 + 0.35 * sin(duration * 30.0)
				fill = fill.lerp(Color.WHITE, flash if piece.converting.index == 0 else 0.12)
			# Clearing garbage drops its outline, then splits into stone tiles that crack away one by one.
			if piece.has("converting") and piece.converting.index > 0:
				_draw_stone_tiles(piece, origin, color)
				continue
			elif piece.has("converting"):
				art.box(rect, fill, 7)
				# Flashing: seams show the individual blocks it will split into.
				for seam: Array in garbage_seams(full, end - p + Vector2i(1, 1 + hidden), rect):
					draw_line(seam[0], seam[1], Color("#14111f", 0.6), 2.0, true)
			else:
				art.box(rect, fill, 7, color.lightened(0.25), 2)
			var mark_rect := rect
			if p.y == 0 and squish > 0.0 and hidden == 0 and board._settled(board.grid[p.y][p.x]):
				# Pressed top row: a squashed band (with a crease on taller pieces), like the blocks beside it.
				var band := Rect2(rect.position, Vector2(rect.size.x, (TILE - 4.0) * squish)).grow(-3.0)
				art.box(band, fill.lightened(0.16), 5)
				if end.y > p.y:
					art.line(Vector2(rect.position.x + 5, band.end.y + 2), Vector2(rect.end.x - 5, band.end.y + 2), color.lightened(0.25), 2)
					mark_rect = Rect2(rect.position.x, band.end.y + 3, rect.size.x, rect.end.y - band.end.y - 3)
			if ignited and not piece.has("converting"):
				var core := rect.grow(-4.0)
				if core.has_area():
					art.box(core, Color(1.0, 0.32, 0.22, glow * 0.28), 6)
			if mark_rect.size.y > 21 and (not piece.has("converting") or piece.converting.index == 0):
				_garbage_mark(piece, mark_rect, color.darkened(0.29))
	# Garbage pushed into the incoming row (or sinking below it) is dimmed like the incoming blocks.
	for id: int in board.garbage:
		var span: Rect2i = board.piece_span(id)
		var top := maxi(span.position.y, Board.PLAYABLE)
		if span.has_area() and span.end.y > top:
			var dim := Rect2(origin + Vector2(span.position.x, top) * TILE, Vector2(span.size.x, span.end.y - top) * TILE - Vector2(4, 4)).intersection(FIELD.grow(-3))
			if dim.has_area():
				art.box(dim, Color(0.03, 0.03, 0.08, 0.68), 7)
	for y in rows.size():
		for x in Board.COLS:
			var block: Variant = rows[y][x]
			if block == null or block.has("piece") or block.has("popped"):
				continue
			var shift := Vector2.ZERO
			if not reduce_motion:
				shift.y = TILE * block.get("fall", 0.0)
				if block.has("motion") and block.has("slide"):
					shift.x = -TILE * block.slide * block.motion / 0.09
			var p := origin + Vector2(x, y) * TILE + shift
			var raw := _landing(Rect2(p, Vector2.ONE * (TILE - 4)), block.get("land", 0.0))
			if y == 0 and board._settled(block):
				raw = _squash_top(raw, squish)
			var rect := raw.intersection(FIELD.grow(-3))
			if not rect.has_area():
				continue
			var color: Color = Art.COLORS[block.color]
			if block.get("mark") == "sand":
				color = Color("#c39962")
			elif block.get("mark") == "wolf":
				color = Color("#78708a")
			if block.has("claimed"):
				color = color.lerp(Color.WHITE, 0.55 if reduce_motion else snappedf(0.5 + 0.28 * sin(duration * 27.0), 0.05))
			elif block.has("pending"):
				color = color.lerp(Color.WHITE, 0.25)
			if y >= Board.PLAYABLE:
				color = color.darkened(0.68)
			art.box(rect, color.darkened(0.24), 7, color.lightened(0.13))
			if rect.size.y >= 11:
				art.box(rect.grow(-2.0).grow_individual(0, 0, 0, -2), color, 6)
			if block.color in elemental and y < Board.PLAYABLE:
				art.box(rect, Color.TRANSPARENT, 7, Color("#ffd096"), 2)
			if block.has("reject"):
				# A 3-run the Silence won't clear: a red flash that fades (steady with reduce motion).
				var fade: float = block.reject / Board.REJECT_FLASH
				var pulse := 1.0 if reduce_motion else 0.75 + 0.25 * absf(sin(block.reject * 16.0))
				art.box(rect, Color(1.0, 0.08, 0.12, 0.85 * minf(1.0, fade * 1.6) * pulse), 7, Color(1.0, 0.45, 0.45, minf(1.0, fade * 2.0)), 3)
			if rect.size.y > 29:
				var mark: String = block.get("mark", "")
				var ink := Color("#f9f8ff") if y < Board.PLAYABLE else Color("#62626e")
				if mark == "wolf":
					Symbols.draw(art.canvas, "wolf", raw.get_center(), 12.0, ink, color)
				else:
					art.glyph(glyphs[block.color] if mark != "sand" else "~", raw.get_center(), 14, ink)
				if not mark.is_empty() and mark not in ["sand", "wolf"]:
					var mark_color := Color("#b73321") if mark == "ignite" else (Color("#8a7458") if mark == "skull" else Color("#1c1424"))
					art.box(Rect2(rect.end.x - 13, rect.position.y + 1, 12, 13), mark_color, 3)
					art.text(str(ceili(block.fuse)) if mark == "bomb" else mark.substr(0, 1).to_upper(), Vector2(rect.end.x - 7, rect.position.y + 11), 9, Art.INK, true, true)
	for shard: Dictionary in shards:
		_draw_shards(shard, origin)
	var cursor_rect := Rect2(origin + Vector2(board.cursor) * TILE - Vector2(3, 3), Vector2(TILE * 2 + 2, TILE + 2)).intersection(FIELD.grow(-3))
	art.box(cursor_rect.grow(3).intersection(FIELD.grow(-1)), Color.TRANSPARENT, 11, Color(0.57, 0.37, 1, 0.29), 3)
	art.box(cursor_rect, Color(0.38, 0.24, 0.85, 0.08), 8, Color("#a67bff"), 3)
	if hint_time > 0 and hint.x >= 0:
		art.box(Rect2(origin + Vector2(hint) * TILE, Vector2(2 * TILE - 4, TILE - 4)), Color.TRANSPARENT, 7, Color("#ffd15f"), 3)
	if squish > 0.0:
		var progress := minf(1.0, battle.squish_time / SQUISH_RAMP)
		var pulse := 0.6 if reduce_motion else 0.35 + 0.65 * absf(sin(duration * TAU))
		art.box(FIELD, Color(1.0, 0.27, 0.35, (0.06 + 0.16 * progress) * pulse), 14)
		var strip := Rect2(FIELD.position.x + 3, FIELD.position.y + 3, FIELD.size.x - 6, 10)
		draw_polygon(PackedVector2Array([strip.position, Vector2(strip.end.x, strip.position.y), strip.end, Vector2(strip.position.x, strip.end.y)]),
			PackedColorArray([Color(1, 0.28, 0.4, 0.5 + 0.5 * pulse), Color(1, 0.28, 0.4, 0.5 + 0.5 * pulse), Color(1, 0.28, 0.4, 0), Color(1, 0.28, 0.4, 0)]))
	if battle.squished():
		art.box(FIELD, Color.TRANSPARENT, 14, Color("#ff4867"), 2)
		art.text("CEILING PRESSURE", Vector2(FIELD.get_center().x, FIELD.position.y + 23), 12, Color("#ff8395"), true, true)


const IGNITED_GARBAGE := Color("#d23a2a")


static func garbage_tint(kind: String, ignited: bool) -> Color:
	return IGNITED_GARBAGE if ignited else GARBAGE_COLORS.get(kind, Color("#5c5b77"))


# Strength of the ignited garbage glow: pulses over ~1s, steady with reduce motion.
static func ignite_glow(still: bool, t: float) -> float:
	return 0.75 if still else 0.6 + 0.4 * sin(t * TAU)


# Stone tile over one garbage cell, with the board's normal block gap as the seam.
static func stone_rect(origin: Vector2, cell: Vector2i) -> Rect2:
	return Rect2(origin + Vector2(cell) * TILE, Vector2.ONE * (TILE - 4))


func _stone(rect: Rect2, color: Color, alpha := 1.0) -> void:
	var stone := color.darkened(0.29)
	art.box(rect, Color(stone, alpha), 6, Color(color.lightened(0.18), alpha), 2)
	draw_line(rect.position + Vector2(5, 5), Vector2(rect.end.x - 5, rect.position.y + 5), Color(1, 1, 1, 0.12 * alpha), 2.0)
	draw_line(Vector2(rect.position.x + 5, rect.end.y - 5), rect.end - Vector2(5, 5), Color(0, 0, 0, 0.25 * alpha), 2.0)


# Lines through the gaps between a garbage piece's cells (the piece spans `cells` and is drawn as
# `full`, TILE apart with a 4px gap), clipped to the visible part `clip`.
static func garbage_seams(full: Rect2, cells: Vector2i, clip: Rect2) -> Array:
	var seams := []
	for i in range(1, cells.x):
		var x := full.position.x + i * TILE - 2.0
		if x > clip.position.x and x < clip.end.x:
			seams.append([Vector2(x, clip.position.y + 2.0), Vector2(x, clip.end.y - 2.0)])
	for j in range(1, cells.y):
		var y := full.position.y + j * TILE - 2.0
		if y > clip.position.y and y < clip.end.y:
			seams.append([Vector2(clip.position.x + 2.0, y), Vector2(clip.end.x - 2.0, y)])
	return seams


# Unrevealed cells as separate stone tiles; the next in line cracks as its turn approaches.
func _draw_stone_tiles(piece: Dictionary, origin: Vector2, color: Color) -> void:
	var order := Board.reveal_order(piece.cells)
	var state: Dictionary = piece.converting
	for k in range(state.index, order.size()):
		var rect := stone_rect(origin, order[k]).intersection(FIELD.grow(-3))
		if not rect.has_area():
			continue
		_stone(rect, color)
		if k == state.index and not reduce_motion:
			_cracks(rect, clampf(1.0 - state.time / Board.GARBAGE_REVEAL, 0.0, 1.0), k)


func _cracks(rect: Rect2, progress: float, seed_value: int) -> void:
	var c := rect.get_center()
	for i in 4:
		var angle := TAU * i / 4.0 + 0.6 + AbilityFx.rand(seed_value * 7.0 + i) * 0.9
		var mid := c + Vector2.from_angle(angle) * rect.size.x * 0.22 + Vector2.from_angle(angle + 1.4) * 4.0
		var tip := c + Vector2.from_angle(angle + 0.2) * rect.size.x * 0.5
		var reach := clampf(progress * 1.6 - i * 0.12, 0.0, 1.0)
		if reach <= 0.0:
			continue
		var points := PackedVector2Array([c, c.lerp(mid, minf(1.0, reach * 2.0))])
		if reach > 0.5:
			points.append(mid.lerp(tip, reach * 2.0 - 1.0))
		draw_polyline(points, Color("#14111f"), 2.0, true)


# The stone of a revealed cell breaking into falling shards (or fading out with reduce motion).
func _draw_shards(shard: Dictionary, origin: Vector2) -> void:
	var rect := stone_rect(origin, shard.cell)
	var color: Color = GARBAGE_COLORS.get(shard.kind, Color("#5c5b77"))
	var q: float = clampf(shard.t / SHARD_TIME, 0.0, 1.0)
	if reduce_motion:
		var faded := rect.intersection(FIELD.grow(-3))
		if faded.has_area():
			_stone(faded, color, snappedf(1.0 - q, 0.05))
		return
	var c := rect.get_center()
	var half := rect.size * 0.5
	var stone := color.darkened(0.29)
	for i in 4:
		# Each quarter of the tile flies apart, tumbles and drops.
		var corner := Vector2(-1 if i % 2 == 0 else 1, -1 if i < 2 else 1)
		var drift := corner * Vector2(18.0, 6.0) * q + Vector2(0, 70.0 * q * q - 10.0 * q)
		var piece_center := c + corner * half * 0.5 + drift
		var spin := corner.x * q * 2.4
		var size := half * (1.0 - 0.35 * q)
		var points := PackedVector2Array()
		for corner_point: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.45), Vector2(0.45, 0.5), Vector2(-0.5, 0.4)]:
			points.append(piece_center + (corner_point * size).rotated(spin))
		var visible := true
		for point in points:
			visible = visible and FIELD.grow(-3).has_point(point)
		if visible:
			draw_colored_polygon(points, Color(stone.lightened(0.06 * i), 1.0 - q * q))
	for i in 6:
		var angle := -PI * (0.15 + 0.7 * AbilityFx.rand(shard.cell.x * 13.0 + shard.cell.y * 5.0 + i))
		var dust := c + Vector2.from_angle(angle) * 30.0 * q + Vector2(0, 40.0 * q * q)
		if FIELD.grow(-3).has_point(dust):
			draw_circle(dust, 2.5 * (1.0 - q), Color(color.lightened(0.3), 1.0 - q), true, -1, true)


# Temporary enemy armor (Armadillo's Curl): shield with a ring that drains as it wears off.
func _armor_badge(center: Vector2, left: float, amount: int, small: bool) -> void:
	var radius := 11.0 if small else 15.0
	draw_circle(center, radius + 2.0, Color("#10182a"))
	draw_arc(center, radius, 0.0, TAU, 32, Color("#253247"), 3.0, true)
	draw_arc(center, radius, -PI / 2.0, -PI / 2.0 + TAU * left, 32, Color("#4ea4ff"), 3.0, true)
	var w := radius * 0.62
	draw_colored_polygon(PackedVector2Array([center + Vector2(-w, -w * 1.1), center + Vector2(w, -w * 1.1), center + Vector2(w, 0.1 * w), center + Vector2(0, w * 1.2), center + Vector2(-w, 0.1 * w)]), Color("#6fb6ff"))
	art.text(str(amount), center + Vector2(0, w * 0.45), 9 if small else 11, Color("#0d1f3a"), true, true)


# Top-out squish: the top row is pressed down by the ceiling. Garbage squashes only its top row,
# so its bottom edge stays put and the piece never tears from the blocks beside it.
static func _squash_top(rect: Rect2, squish: float) -> Rect2:
	if squish <= 0.0:
		return rect
	return rect.grow_individual(0, -(TILE - 4.0) * (1.0 - squish), 0, 0)


# Landing squash: the block briefly flattens against what it landed on.
func _landing(rect: Rect2, land: float) -> Rect2:
	if land <= 0.0 or reduce_motion:
		return rect
	var squash := 0.14 * sin(PI * (1.0 - land / Board.LAND_TIME))
	return Rect2(rect.position.x - rect.size.x * squash * 0.25, rect.end.y - rect.size.y * (1.0 - squash), rect.size.x * (1.0 + squash * 0.5), rect.size.y * (1.0 - squash))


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


const ITEM_ICON := 54.0 # icon size on reward, shop and forge cards


# Reward and shop cards that get the equipped-gear comparison popup this frame: [rect, id].
var compare_cards: Array = []
var card_focus := -1 # keyboard-selected compare card, -1 for none
const COMPARE_W := 300.0
const COMPARE_MAX_ITEMS := 3


# For each hero who could equip the item and already has something in that slot: what they have.
static func compare_entries(party: Array, id: String) -> Array:
	var entries: Array = []
	for i in party.size():
		if Battle.can_equip(i, id):
			var items := Battle.slot_items(party[i], id)
			if not items.is_empty():
				entries.append({"hero": i, "items": items})
	return entries


static func _wrap(text: String, chars: int) -> PackedStringArray:
	var lines := PackedStringArray()
	var line := ""
	for word in text.split(" "):
		if not line.is_empty() and (line + " " + word).length() > chars:
			lines.append(line)
			line = word
		else:
			line = word if line.is_empty() else line + " " + word
	if not line.is_empty():
		lines.append(line)
	return lines


static func compare_height(entries: Array) -> float:
	var height := 40.0
	for entry: Dictionary in entries:
		height += 22.0
		var items: Array = entry.items
		for k in mini(items.size(), COMPARE_MAX_ITEMS):
			height += 40.0 + 14.0 * _wrap(Data.EQUIPMENT[items[k]].text, 40).size()
		if items.size() > COMPARE_MAX_ITEMS:
			height += 16.0
		height += 6.0
	return height


# Beside the card (right, else left, else above/below), always inside the screen and never over the card.
static func compare_popup_rect(card: Rect2, popup_size: Vector2) -> Rect2:
	var margin := 8.0
	var lo := VISIBLE.position + Vector2.ONE * margin
	var hi := VISIBLE.end - Vector2.ONE * margin
	var y := clampf(card.position.y, lo.y, hi.y - popup_size.y)
	if card.end.x + 10.0 + popup_size.x <= hi.x:
		return Rect2(card.end.x + 10.0, y, popup_size.x, popup_size.y)
	if card.position.x - 10.0 - popup_size.x >= lo.x:
		return Rect2(card.position.x - 10.0 - popup_size.x, y, popup_size.x, popup_size.y)
	var x := clampf(card.get_center().x - popup_size.x * 0.5, lo.x, hi.x - popup_size.x)
	if card.position.y - 10.0 - popup_size.y >= lo.y:
		return Rect2(x, card.position.y - 10.0 - popup_size.y, popup_size.x, popup_size.y)
	return Rect2(x, minf(card.end.y + 10.0, hi.y - popup_size.y), popup_size.x, popup_size.y)


# The card the popup compares: the hovered card, otherwise the keyboard-focused one.
func compare_target() -> int:
	for i in compare_cards.size():
		if compare_cards[i][0].has_point(mouse_point):
			return i
	return card_focus if card_focus >= 0 and card_focus < compare_cards.size() else -1


func _draw_compare() -> void:
	var index := compare_target()
	if index < 0:
		return
	var card: Rect2 = compare_cards[index][0]
	var id: String = compare_cards[index][1]
	var entries := compare_entries(route.party, id)
	if entries.is_empty():
		return
	var popup := compare_popup_rect(card, Vector2(COMPARE_W, compare_height(entries)))
	var definition: Dictionary = Data.EQUIPMENT[id]
	art.box(popup.grow(3), Color(0, 0, 0, 0.35), 13)
	art.box(popup, Color("#17142a"), 10, Data.RARITY_COLORS[definition.rarity], 2)
	art.text("Currently equipped  /  %s" % Data.SLOT_NAMES[definition.slot], popup.position + Vector2(14, 25), 13, Art.INK, false, true)
	art.line(popup.position + Vector2(12, 34), Vector2(popup.end.x - 12, popup.position.y + 34), UI_LINE, 1)
	var y := popup.position.y + 40.0
	for entry: Dictionary in entries:
		var hero_index: int = entry.hero
		art.portrait(Rect2(popup.position.x + 12, y + 3, 16, 16), "frog-wizard" if hero_index == 0 else "warrior", _hero_name(hero_index), Color.TRANSPARENT)
		art.text(_hero_name(hero_index), Vector2(popup.position.x + 34, y + 16), 13, UI_PRIMARY.lightened(0.3) if hero_index == 0 else UI_ORANGE, false, true)
		y += 22.0
		var items: Array = entry.items
		for k in mini(items.size(), COMPARE_MAX_ITEMS):
			var item: Dictionary = Data.EQUIPMENT[items[k]]
			var tint: Color = Data.RARITY_COLORS[item.rarity]
			GearIcons.draw(art.canvas, items[k], Rect2(popup.position.x + 14, y + 2, 32, 32))
			art.text(item.name, Vector2(popup.position.x + 54, y + 15), 12, tint, false, true)
			art.text("%s %s" % [item.rarity.capitalize(), Data.SLOT_NAMES[item.slot]], Vector2(popup.position.x + 54, y + 30), 10, Art.MUTED)
			var line_y := y + 44.0
			for line in _wrap(item.text, 40):
				art.text(line, Vector2(popup.position.x + 54, line_y), 10, Art.INK)
				line_y += 14.0
			y = line_y - 4.0
		if items.size() > COMPARE_MAX_ITEMS:
			art.text("+%d more" % (items.size() - COMPARE_MAX_ITEMS), Vector2(popup.position.x + 54, y + 12), 10, Art.MUTED)
			y += 16.0
		y += 6.0


# Stat details (V while hovering gear): what each stat an item grants does, from the real formulas.
var stat_details := false
var detail_view: Control
var pause_gear: Array = [] # [rect, id] of gear cards drawn in the pause menu this frame
const DETAIL_W := 320.0
const DETAIL_CHARS := 48
const DETAIL_TITLE_CHARS := 40 # bold titles wrap sooner than the detail text


# [title, explanation] per stat the item grants; empty when it grants none of these.
static func stat_detail_lines(id: String) -> Array:
	var lines: Array = []
	var stats: Dictionary = Data.EQUIPMENT[id].stats
	var element_names := {"fire_power": "Fire", "water_power": "Water", "sun_power": "Sun"}
	for key: String in stats:
		var v: float = stats[key]
		var n := int(v)
		match key:
			"vitality":
				lines.append(["Vitality: +5 max HP per point", "+%d Vitality → +%d max HP" % [n, n * 5]])
			"strength":
				lines.append(["Strength: +1 staff damage per 5 points", "+%d Strength toward the Wizard's staff bonus (counts total Strength)" % n])
			"dexterity":
				lines.append(["Dexterity: +1% dodge chance per 3 points", "+%d Dexterity → +%s%% chance to dodge physical attacks" % [n, String.num(n / 3.0, 1)]])
			"mana":
				lines.append(["Mana: +2 Wizard max mana per point", "+%d Mana → +%d max mana. Every 15 total Mana also adds +1 mana (Warrior: +1 meter) per clear" % [n, n * 2]])
			"speed":
				lines.append(["Speed: -1% cooldowns per point", "+%d Speed → -%d%% ability cooldowns (each point counts half above 50 Speed, less above 100)" % [n, roundi(Data.speed_reduction(n))]])
			"luck":
				lines.append(["Luck: +1% better-loot chance per point", "+%d Luck → +%d%% uncommon+, +%s%% rare+, +%s%% heroic loot (the party uses the Wizard's Luck)" % [n, n, String.num(n / 2.0, 1), String.num(n / 4.0, 2)]])
			"defense":
				lines.append(["Defense: -1 physical damage per point", "+%d Defense → physical hits deal %d less damage" % [n, n]])
			"thorns":
				if id == "spiked-helmet":
					lines.append(["Thorns: 1 damage back per point when hit", "+%d Thorns, doubled by this helmet → %d damage back per hit taken. Also doubles Thorns from other gear" % [n, n * 2]])
				else:
					lines.append(["Thorns: 1 damage back per point when hit", "+%d Thorns → %d damage back per hit taken" % [n, n]])
			"fire_power", "water_power", "sun_power":
				lines.append(["%s Power: +1 spell level per point" % element_names[key], "+%d → %s spells hit harder or last longer" % [n, element_names[key]]])
			"crit_damage":
				lines.append(["Critical damage multiplier", "Critical hits deal %s× damage instead of 2×" % String.num(2.0 * v, 2)])
			"stun_chance":
				lines.append(["Stun chance multiplier", "Stun meter chance ×%s" % String.num(v, 2)])
			"stun_damage":
				lines.append(["Stunned-enemy damage multiplier", "Hits on stunned enemies deal ×%s damage" % String.num(v, 2)])
			"squish_reduction":
				lines.append(["Squish damage reduction", "Squish damage ticks %d%% less often" % roundi(v)])
			"exp_bonus":
				lines.append(["Experience bonus", "+%d%% experience from fights" % n])
			"fight_gold":
				lines.append(["Gold bonus", "+%d gold from each fight" % n])
			"death_surge":
				lines.append(["Book of the Dead", "+%d%% to all of the wearer's stats for each enemy that dies this fight" % n])
			"disease":
				lines.append(["Disease: -1 HP per stack every %ds" % int(Data.DISEASE_SECONDS), "The wearer starts each fight with %d Disease. Cleanse cures it" % n])
			"skull_blocks":
				lines.append(["Skull blocks", "%d%% of new blocks carry a skull. Matching one doubles the wearer's damage for %ds" % [n, int(Data.SKULL_FURY)]])
			"gold_find":
				lines.append(["Gold find", "+%d%% gold from each fight" % n])
			"burn_slow":
				lines.append(["Firewalking", "Burning hurts you only every %d seconds instead of every 3" % (n * 3)])
			"heal_after_fight":
				lines.append(["Recovery", "Heal %d HP after each fight" % n])
			"cauldron":
				lines.append(["Cauldron", "A potion is guaranteed after every fight won, while the belt has room"])
			"garbage_strike":
				lines.append(["Trash Charm", "Each garbage block the wearer clears hits a random enemy for %d" % n])
			"rabbit_mask":
				lines.append(["Rabbit Mask", "Adds half the wearer's Dexterity to their Strength"])
	return lines


# Item name row, a line per stat (title + wrapped explanation), then the hide hint.
static func stat_detail_height(id: String) -> float:
	var lines := stat_detail_lines(id)
	var height := 48.0 + 22.0
	if lines.is_empty():
		var text: String = Data.EQUIPMENT[id].get("text", "")
		return height + 18.0 + 14.0 * (_wrap(text, DETAIL_CHARS).size() if text != "" else 1)
	for line: Array in lines:
		height += 20.0 * _wrap(line[0], DETAIL_TITLE_CHARS).size() + 14.0 * _wrap(line[1], DETAIL_CHARS).size() + 6.0
	return height


# The gear the details describe: hovered pause-menu gear, else the hovered or focused reward/shop card.
func detail_target() -> Array:
	if paused:
		var inner: Rect2 = _pause_layout().inner
		for entry: Array in pause_gear:
			var shown: Rect2 = entry[0].intersection(inner)
			if shown.has_point(mouse_point):
				return [shown, entry[1]]
		return []
	var doll := doll_slot_at(mouse_point)
	if not doll.is_empty():
		return doll
	var index := compare_target()
	return compare_cards[index] if index >= 0 else []


func _draw_details() -> void:
	if not stat_details:
		return
	var target := detail_target()
	if target.is_empty():
		return
	detail_view.draw_set_transform(render_origin - detail_view.position, 0, Vector2.ONE * render_scale)
	art.canvas = detail_view
	var id: String = target[1]
	var definition: Dictionary = Data.EQUIPMENT[id]
	var popup := compare_popup_rect(target[0], Vector2(DETAIL_W, stat_detail_height(id)))
	art.box(popup.grow(3), Color(0, 0, 0, 0.35), 13)
	art.box(popup, Color("#17142a"), 10, Data.RARITY_COLORS[definition.rarity], 2)
	GearIcons.draw(detail_view, id, Rect2(popup.position + Vector2(12, 8), Vector2(28, 28)))
	art.text(definition.name, popup.position + Vector2(48, 22), 13, Data.RARITY_COLORS[definition.rarity], false, true)
	art.text("Stat details", popup.position + Vector2(48, 37), 10, Art.MUTED)
	art.line(popup.position + Vector2(12, 44), Vector2(popup.end.x - 12, popup.position.y + 44), UI_LINE, 1)
	var y := popup.position.y + 48.0
	var lines := stat_detail_lines(id)
	if lines.is_empty():
		art.text("No stat bonuses", Vector2(popup.position.x + 14, y + 15), 12, Art.INK, false, true)
		y += 18.0
		var text: String = definition.get("text", "")
		for line in _wrap(text, DETAIL_CHARS):
			art.text(line, Vector2(popup.position.x + 14, y + 13), 11, Art.MUTED)
			y += 14.0
	for line: Array in lines:
		for title in _wrap(line[0], DETAIL_TITLE_CHARS):
			art.text(title, Vector2(popup.position.x + 14, y + 15), 12, Art.INK, false, true)
			y += 20.0
		for part in _wrap(line[1], DETAIL_CHARS):
			art.text(part, Vector2(popup.position.x + 14, y + 11), 11, Color("#c8d3ff"))
			y += 14.0
		y += 6.0
	art.text("V: hide details", Vector2(popup.end.x - 14 - art.width_of("V: hide details", 10), popup.end.y - 10), 10, Art.MUTED)
	art.canvas = self


func _card_key(key: int) -> bool:
	if compare_cards.is_empty():
		return false
	if key in [KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D]:
		var step := -1 if key in [KEY_LEFT, KEY_A] else 1
		card_focus = posmod(card_focus + step, compare_cards.size()) if card_focus >= 0 else (0 if step > 0 else compare_cards.size() - 1)
		return true
	if key in [KEY_ENTER, KEY_SPACE] and card_focus >= 0 and card_focus < compare_cards.size():
		_click(compare_cards[card_focus][0].get_center())
		return true
	return false


func _item_card(rect: Rect2, id: String, action: Callable, footer := "", enabled := true) -> void:
	var definition: Dictionary = Data.EQUIPMENT[id]
	var tint: Color = Data.RARITY_COLORS[definition.rarity]
	var hover: bool = enabled and (rect.has_point(mouse_point) or (card_focus >= 0 and card_focus < compare_cards.size() and compare_cards[card_focus][0] == rect))
	art.box(rect, Art.PANEL.lightened(0.08) if hover else Art.PANEL, 10, tint if enabled else Art.BORDER, 2 if hover else 1)
	GearIcons.draw(art.canvas, id, Rect2(rect.position + Vector2(rect.size.x * 0.5 - ITEM_ICON * 0.5, 10), Vector2.ONE * ITEM_ICON), not enabled)
	var top := ITEM_ICON + 10.0
	art.text(definition.name, rect.position + Vector2(rect.size.x * 0.5, top + 22), 15 if definition.name.length() * 8.5 < rect.size.x else 12, tint, true, true)
	var only: String = "" if definition.only == "" else " / " + definition.only.capitalize()
	art.text("%s %s%s" % [definition.rarity.capitalize(), Data.SLOT_NAMES[definition.slot], only], rect.position + Vector2(rect.size.x * 0.5, top + 40), 11, Art.MUTED, true)
	var words: PackedStringArray = definition.text.split(" ")
	var line := ""
	var y := top + 64.0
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


# Shrine art: the frog wizard stands bottom-left and the crystal glows upper-right of centre, so the
# shrine's text sits on a plate between them.
const SHRINE_BACKGROUND := "res://assets/backgrounds/shrine.png"
const SHRINE_CX := 540.0
const SHRINE_PLATE := Rect2(SHRINE_CX - 215, 92, 430, 344)
const SHRINE_FROG := Rect2(150, 440, 260, 330)
const SHRINE_CRYSTAL := Rect2(790, 165, 110, 135)


# Service screens with their own art (only the Shrine so far); "" keeps the plain backdrop.
static func service_backdrop(kind: String) -> String:
	return SHRINE_BACKGROUND if kind == "Shrine" else ""


func _shrine_background() -> void:
	var screen := _screen_rect()
	var texture := _backdrop(SHRINE_BACKGROUND)
	draw_texture_rect(texture, cover_rect(screen, Vector2(texture.get_size())), false)
	var dark := Color(0.02, 0.01, 0.05)
	draw_polygon(PackedVector2Array([screen.position, Vector2(screen.end.x, screen.position.y), Vector2(screen.end.x, 90), Vector2(screen.position.x, 90)]),
		PackedColorArray([Color(dark, 0.55), Color(dark, 0.55), Color(dark, 0.0), Color(dark, 0.0)]))
	draw_polygon(PackedVector2Array([Vector2(screen.position.x, 780), Vector2(screen.end.x, 780), screen.end, Vector2(screen.position.x, screen.end.y)]),
		PackedColorArray([Color(dark, 0.0), Color(dark, 0.0), Color(dark, 0.5), Color(dark, 0.5)]))


# The shop is an SNES-style store: stock sits on two shelves of three, each with a hanging price
# tag, and a dialog box on the counter describes the hovered or focused item.
const SHOP_DIALOG := Rect2(250, 626, 780, 118)
const SHOP_LEAVE_Y := 772.0
const SHOP_ICON := 72.0
const PARCHMENT := Color("#e9d8a6")
const TAG_INK := Color("#2a1a10")


static func shop_slot_rect(i: int) -> Rect2:
	var top: float = ShopArt.SHELF_TOPS[floori(i / 3.0)]
	return Rect2(ShopArt.SLOT_X[i % 3] - 120.0, top - 100.0, 240.0, 172.0)


static func shop_tag_rect(i: int) -> Rect2:
	var slot := shop_slot_rect(i)
	return Rect2(slot.get_center().x - 86.0, slot.position.y + 124.0, 172.0, 46.0)


func _shop_texture() -> CanvasTexture:
	if not backdrops.has("shop-art"):
		var texture := CanvasTexture.new()
		texture.diffuse_texture = ImageTexture.create_from_image(ShopArt.image())
		texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		backdrops["shop-art"] = texture
	return backdrops["shop-art"]


func _shop_background() -> void:
	var screen := _screen_rect()
	draw_rect(screen, ShopArt.WOOD[1])
	draw_texture_rect(_shop_texture(), Rect2(ShopArt.ORIGIN, Vector2(ShopArt.W, ShopArt.H) * ShopArt.PIXEL), false)


# Price, affordability and why an item can't be bought ("" when it can).
func _shop_offer(id: String) -> Array:
	if Data.POTIONS.has(id):
		if route.gold < Data.POTION_PRICE:
			return [Data.POTION_PRICE, "Not enough gold"]
		return [Data.POTION_PRICE, "Belt full: discard a potion first" if route.potions.size() >= route.max_potions() else ""]
	var price: int = Data.EQUIPMENT[id].price
	if route.gold < price:
		return [price, "Not enough gold"]
	return [price, "No one in the party can use this" if _eligible(id).is_empty() else ""]


# The potion belt hangs on the wall left of the shelves: the run's potions plus party HP.
const BELT_PANEL := Rect2(14, 404, 204, 222)


static func belt_slot_rect(k: int, count := 3) -> Rect2:
	if count > 3:
		return Rect2(BELT_PANEL.position.x + 13 + k * 30, BELT_PANEL.position.y + 48, 28, 28)
	return Rect2(BELT_PANEL.position.x + 14 + k * 62, BELT_PANEL.position.y + 36, 54, 54)


static func belt_button_rect(drink: bool) -> Rect2:
	return Rect2(BELT_PANEL.position.x + (10.0 if drink else 106.0), BELT_PANEL.position.y + 100, 88, 32)


# A "who?" dialog (equip or drink) is open over the shop.
func shop_modal() -> bool:
	return service.has("assign") or service.has("drink")


# The stock index under the mouse, else the keyboard-focused one; -1 for none.
func shop_inspected() -> int:
	if shop_modal():
		return -1
	for i in service.stock.size():
		if shop_slot_rect(i).has_point(mouse_point):
			return i
	for k in route.potions.size():
		if belt_slot_rect(k, route.max_potions()).has_point(mouse_point):
			return -1
	return shop_focus if shop_focus >= 0 and shop_focus < service.stock.size() else -1


# The belt slot under the mouse, else the keyboard-focused or clicked one; -1 for none.
func belt_inspected() -> int:
	if shop_modal():
		return -1
	for k in route.potions.size():
		if belt_slot_rect(k, route.max_potions()).has_point(mouse_point):
			return k
	return belt_active()


# The belt slot whose Drink/Discard buttons show: keyboard focus wins over the last click.
func belt_active() -> int:
	var focused: int = shop_focus - service.stock.size()
	if shop_focus >= service.stock.size() and focused < route.potions.size():
		return focused
	var picked: int = service.get("belt", -1)
	return picked if picked < route.potions.size() else -1


# Why a belt potion can't be drunk here ("" when it can).
func drink_problem(slot: int) -> String:
	if not Data.POTIONS[route.potions[slot]][3].has("heal"):
		return "Only health potions can be drunk outside battle"
	for i in route.party.size():
		if route.can_drink(i):
			return ""
	return "The party is already at full HP"


func _drink(slot: int, hero_index := -1) -> void:
	if slot < 0 or slot >= route.potions.size() or drink_problem(slot) != "":
		return
	var drinkers := []
	for i in route.party.size():
		if route.can_drink(i):
			drinkers.append(i)
	if hero_index < 0 and drinkers.size() > 1:
		service.drink = slot
		return
	var hero: int = drinkers[0] if hero_index < 0 else hero_index
	var id: String = route.potions[slot]
	var healed := route.drink_potion(slot, hero)
	if healed < 0:
		return
	service.erase("drink")
	service.erase("belt")
	service.text = "%s drank a %s: +%d HP." % [_hero_name(hero), Data.POTIONS[id][0], healed]
	_clamp_shop_focus()


func _discard(slot: int) -> void:
	if slot < 0 or slot >= route.potions.size():
		return
	var id: String = route.potions[slot]
	route.discard_potion(slot)
	service.erase("belt")
	service.text = "Discarded a %s." % Data.POTIONS[id][0]
	_clamp_shop_focus()


func _clamp_shop_focus() -> void:
	if shop_focus >= service.stock.size() + route.potions.size():
		shop_focus = service.stock.size() + route.potions.size() - 1
	_sync_card_focus()


# Keeps the comparison popup's card focus on the focused shelf gear (potions have no comparison).
func _sync_card_focus() -> void:
	card_focus = -1
	if shop_focus >= 0 and shop_focus < service.stock.size() and not Data.POTIONS.has(service.stock[shop_focus]):
		card_focus = 0
		for i in shop_focus:
			if not Data.POTIONS.has(service.stock[i]):
				card_focus += 1


# Shop keys: ← → move along the shelves then the belt, Enter buys or drinks, X discards, and in a
# "who?" dialog 1 / 2 pick the hero and C cancels.
func _shop_key(key: int) -> bool:
	if shop_modal():
		var pick: int = {KEY_1: 0, KEY_KP_1: 0, KEY_2: 1, KEY_KP_2: 1}.get(key, -1)
		if pick >= 0 and pick < route.party.size():
			if service.has("assign"):
				_buy(service.assign, pick)
			else:
				_drink(service.drink, pick)
		elif key in [KEY_C, KEY_BACKSPACE]:
			service.erase("assign")
			service.erase("drink")
		return true
	var total: int = service.stock.size() + route.potions.size()
	if key in [KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D] and total > 0:
		var step := -1 if key in [KEY_LEFT, KEY_A] else 1
		shop_focus = posmod(shop_focus + step, total) if shop_focus >= 0 else (0 if step > 0 else total - 1)
		service.erase("belt")
		_sync_card_focus()
		return true
	if key in [KEY_ENTER, KEY_SPACE] and shop_focus >= 0:
		if shop_focus < service.stock.size():
			_buy(shop_focus)
			_clamp_shop_focus()
		else:
			_drink(shop_focus - service.stock.size())
		return true
	if key in [KEY_X, KEY_DELETE] and belt_active() >= 0:
		_discard(belt_active())
		return true
	return false


# Gear on the shelves joins the comparison popup, V details and arrow-key focus like reward cards.
func _shop_cards() -> void:
	if shop_modal():
		return
	for i in service.stock.size():
		if not Data.POTIONS.has(service.stock[i]):
			compare_cards.append([shop_slot_rect(i), service.stock[i]])


func _draw_shop() -> void:
	art.text("Shop", Vector2(640, 70), 38, Color("#ffd55f"), true, true)
	var header := "%d Gold" % route.gold
	var header_w := art.width_of(header, 16, true)
	art.box(Rect2(640 - header_w * 0.5 - 22, 102, header_w + 44, 34), Color(0.05, 0.03, 0.02, 0.85), 6, ShopArt.WOOD[5], 2)
	art.text(header, Vector2(640, 125), 16, Color("#ffd55f"), true, true)
	var modal := shop_modal()
	_shop_cards()
	var inspected := shop_inspected()
	for i in service.stock.size():
		var id: String = service.stock[i]
		var offer := _shop_offer(id)
		_shop_item(i, id, offer[0], offer[1] == "", i == inspected)
		if offer[1] == "" and not modal:
			toolbar.append([shop_slot_rect(i), _buy.bind(i)])
	_draw_belt(modal)
	_shop_dialog(inspected, belt_inspected())
	if modal:
		draw_rect(_screen_rect(), Color(0, 0, 0, 0.45))
		_snes_box(Rect2(410, 262, 460, 276))
		if service.has("assign"):
			var id: String = service.stock[service.assign]
			art.text("Who should equip %s?" % Data.EQUIPMENT[id].name, Vector2(640, 306), 18, Art.INK, true, true)
			_center_button(340, "1  Wizard", _buy.bind(service.assign, 0), true)
			_center_button(396, "2  Warrior", _buy.bind(service.assign, 1), true)
		else:
			var potion: String = route.potions[service.drink]
			art.text("Who drinks the %s?" % Data.POTIONS[potion][0], Vector2(640, 306), 18, Art.INK, true, true)
			for i in route.party.size():
				var hero: Dictionary = route.party[i]
				_center_button(340 + i * 56, "%d  %s   %d / %d HP" % [i + 1, _hero_name(i), hero.hp, hero.max_hp], _drink.bind(service.drink, i), true, route.can_drink(i))
		_center_button(452, "Cancel", func() -> void: service.erase("assign"); service.erase("drink"))
		art.text("1 / 2 choose     C cancel", Vector2(640, 522), 13, Color("#c8d0f0"), true)


func _draw_belt(modal: bool) -> void:
	var panel := BELT_PANEL
	art.box(panel.grow(3), ShopArt.WOOD[0], 6)
	art.box(panel, Color(0.10, 0.06, 0.03, 0.92), 5, ShopArt.WOOD[5], 2)
	var belt := route.max_potions()
	var full := route.potions.size() >= belt
	art.text("Potion Belt", Vector2(panel.position.x + 12, panel.position.y + 24), 15, Color("#ffd55f"), false, true)
	var count := "%d / %d" % [route.potions.size(), belt]
	art.text(count, Vector2(panel.end.x - 12 - art.width_of(count, 14, true), panel.position.y + 24), 14, Color("#ff7a6a") if full else Art.INK, false, true)
	var hovered := belt_inspected()
	var active := belt_active()
	for k in belt:
		var slot := belt_slot_rect(k, belt)
		var lit := k < route.potions.size() and (k == hovered or k == active)
		art.box(slot, Color(0.02, 0.015, 0.01, 0.9), 6, Color("#ffd55f") if lit else ShopArt.WOOD[3], 2 if lit else 1)
		if k < route.potions.size():
			PotionIcons.draw(art.canvas, route.potions[k], slot.grow(-5))
			if not modal:
				toolbar.append([slot, func() -> void: service.belt = k; shop_focus = -1; _sync_card_focus()])
	if route.potions.is_empty():
		art.text("Empty", Vector2(panel.get_center().x, panel.position.y + 116), 13, Art.MUTED, true)
	elif active >= 0:
		_button(belt_button_rect(true), "Drink", _drink.bind(active), true, not modal and drink_problem(active) == "")
		_button(belt_button_rect(false), "Discard", _discard.bind(active), false, not modal)
	else:
		art.text("Click a potion", Vector2(panel.get_center().x, panel.position.y + 121), 13, Art.MUTED, true)
	for i in route.party.size():
		var hero: Dictionary = route.party[i]
		var y := panel.position.y + 156 + i * 30
		art.text(_hero_name(i), Vector2(panel.position.x + 12, y), 13, Art.INK, false, true)
		var hp := "%d / %d" % [hero.hp, hero.max_hp]
		art.text(hp, Vector2(panel.end.x - 12 - art.width_of(hp, 12, true), y), 12, Art.INK, false, true)
		_bar(Rect2(panel.position.x + 12, y + 5, panel.size.x - 24, 8), float(hero.hp) / maxf(1.0, hero.max_hp), Color("#5ad06a"))


func _shop_item(i: int, id: String, price: int, ok: bool, focused: bool) -> void:
	var slot := shop_slot_rect(i)
	var cx := slot.get_center().x
	var top := slot.position.y + 100.0
	var potion := Data.POTIONS.has(id)
	var rarity: String = Data.POTIONS[id][1] if potion else Data.EQUIPMENT[id].rarity
	var tint: Color = Data.RARITY_COLORS[rarity]
	var lift := 0.0
	if focused:
		lift = -6.0 if reduce_motion else -6.0 - 3.0 * absf(sin(duration * 4.0))
		for ring in 4:
			draw_circle(Vector2(cx, top - 40), 30.0 + ring * 7.0, Color(tint, 0.07), true, -1, true)
	draw_rect(Rect2(cx - 26, top - 3, 52, 3), Color(0, 0, 0, 0.35))
	var icon := Rect2(cx - SHOP_ICON * 0.5, top - SHOP_ICON - 2 + lift, SHOP_ICON, SHOP_ICON)
	if potion:
		PotionIcons.draw(art.canvas, id, icon, not ok)
	else:
		GearIcons.draw(art.canvas, id, icon, not ok)
	if focused:
		# A bouncing SNES-style pointer above the item.
		var tip := Vector2(cx, icon.position.y - 4)
		draw_primitive(PackedVector2Array([tip + Vector2(0, 3), tip + Vector2(-14, -14), tip + Vector2(14, -14)]), PackedColorArray([ShopArt.WOOD[0]]), PackedVector2Array())
		draw_primitive(PackedVector2Array([tip, tip + Vector2(-10, -12), tip + Vector2(10, -12)]), PackedColorArray([Color("#ffd55f")]), PackedVector2Array())
	# The tag hangs from the shelf's front edge on two strings.
	var tag := shop_tag_rect(i)
	for sx: float in [tag.position.x + 26, tag.end.x - 26]:
		draw_line(Vector2(sx, top + 14), Vector2(sx, tag.position.y + 2), Color("#d8c89a"), 2.0)
	art.box(tag.grow(1), ShopArt.WOOD[0], 4)
	art.box(tag, PARCHMENT.lightened(0.12) if focused else PARCHMENT, 3, tint if focused else Color("#8a6a3a"), 2)
	draw_rect(Rect2(tag.position + Vector2(8, 8), Vector2(8, 8)), tint)
	draw_rect(Rect2(tag.position + Vector2(8, 8), Vector2(8, 8)), ShopArt.WOOD[0], false, 1.0)
	var title: String = Data.POTIONS[id][0] if potion else Data.EQUIPMENT[id].name
	art.text(title, Vector2(tag.get_center().x + 6, tag.position.y + 19), 13 if title.length() <= 18 else 11, TAG_INK, true, true)
	art.text("%d G" % price, Vector2(tag.get_center().x + 6, tag.position.y + 39), 15, Color("#6b3d00") if ok else Color("#a02020"), true, true)


# An SNES-style dialog window: deep blue gradient with a light double border.
func _snes_box(rect: Rect2) -> void:
	draw_rect(rect.grow(4), ShopArt.WOOD[0])
	draw_polygon(PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]),
		PackedColorArray([Color("#2c3f9e"), Color("#2c3f9e"), Color("#0f1848"), Color("#0f1848")]))
	draw_rect(rect, Color("#f0f0f8"), false, 3.0)
	draw_rect(rect.grow(-5), Color("#8a9ad8"), false, 1.0)


func _shop_dialog(i: int, belt := -1) -> void:
	var rect := SHOP_DIALOG
	_snes_box(rect)
	var left := rect.position.x + 24
	if i < 0 and belt >= 0:
		var id: String = route.potions[belt]
		var potion: Array = Data.POTIONS[id]
		art.text(potion[0], Vector2(left, rect.position.y + 30), 18, Data.RARITY_COLORS[potion[1]], false, true)
		art.text("On your belt", Vector2(left + art.width_of(potion[0], 18, true) + 14, rect.position.y + 30), 13, Color("#c8d0f0"))
		art.text(potion[2], Vector2(left, rect.position.y + 56), 14, Art.INK)
		var problem := drink_problem(belt)
		if problem != "":
			art.text(problem, Vector2(rect.end.x - 24 - art.width_of(problem, 13), rect.position.y + 30), 13, Color("#ff7a6a"))
		art.text(("Enter drink     " if problem == "" else "") + "X discard", Vector2(left, rect.position.y + 84), 14, Color("#c8d0f0"))
	elif i < 0:
		var greeting: String = service.text if not service.text.is_empty() else "Welcome, traveler! Have a look at my wares."
		art.text(greeting, Vector2(left, rect.position.y + 38), 18, Color("#ffd55f") if not service.text.is_empty() else Art.INK, false, true)
		art.text("Click an item to buy it.   ← → browse   Enter buy", Vector2(left, rect.position.y + 68), 14, Color("#c8d0f0"))
	else:
		var id: String = service.stock[i]
		var potion := Data.POTIONS.has(id)
		var offer := _shop_offer(id)
		var rarity: String = Data.POTIONS[id][1] if potion else Data.EQUIPMENT[id].rarity
		var title: String = Data.POTIONS[id][0] if potion else Data.EQUIPMENT[id].name
		art.text(title, Vector2(left, rect.position.y + 30), 18, Data.RARITY_COLORS[rarity], false, true)
		var kind := "%s Potion" % rarity.capitalize()
		if not potion:
			var definition: Dictionary = Data.EQUIPMENT[id]
			kind = "%s %s%s" % [rarity.capitalize(), Data.SLOT_NAMES[definition.slot], "" if definition.only == "" else " / " + definition.only.capitalize()]
		art.text(kind, Vector2(left + art.width_of(title, 18, true) + 14, rect.position.y + 30), 13, Color("#c8d0f0"))
		var price := "%d G" % offer[0]
		art.text(price, Vector2(rect.end.x - 24 - art.width_of(price, 18, true), rect.position.y + 30), 18, Color("#ffd55f"), false, true)
		if offer[1] != "":
			art.text(offer[1], Vector2(rect.end.x - 24 - art.width_of(offer[1], 13), rect.position.y + 52), 13, Color("#ff7a6a"))
		var text: String = Data.POTIONS[id][2] if potion else Data.EQUIPMENT[id].text
		var lines := art.wrap(text, rect.size.x - 250, 14)
		for k in mini(lines.size(), 3):
			art.text(lines[k], Vector2(left, rect.position.y + 56 + k * 19), 14, Art.INK)
	if not compare_cards.is_empty():
		art.text("Hover + V: stat details", Vector2(rect.end.x - 24 - art.width_of("Hover + V: stat details", 12), rect.end.y - 12), 12, Color("#a8b0d8"))


# Bonfire: choose Rest or Train; Train picks a hero (skipped with one), then an ability, then confirms.
# Rest also confirms. Every step after the first has Back; Leave is always at the bottom.
const BONFIRE_CHOICES := [Rect2(350, 168, 280, 330), Rect2(650, 168, 280, 330)]
const BONFIRE_MOVE := Vector2(180, 128)
const BONFIRE_DESC := Rect2(290, 456, 700, 72)
const BONFIRE_PANEL := Rect2(290, 168, 700, 340)
const BONFIRE_CONFIRM := Rect2(418, 540, 210, 42)
const BONFIRE_BACK := Rect2(652, 540, 210, 42)
const BONFIRE_BACK_ONLY := Rect2(535, 540, 210, 42)
const BONFIRE_LEAVE_Y := 772.0


static func bonfire_move_rect(k: int, count: int) -> Rect2:
	var per_row := mini(count, 4)
	var row := floori(k / 4.0)
	var in_row := mini(per_row, count - row * 4)
	var width := in_row * BONFIRE_MOVE.x + (in_row - 1) * 14.0
	return Rect2(Vector2(640 - width * 0.5 + (k % 4) * (BONFIRE_MOVE.x + 14.0), 168 + row * 142.0), BONFIRE_MOVE)


func _bonfire_texture() -> CanvasTexture:
	if not backdrops.has("bonfire-art"):
		var texture := CanvasTexture.new()
		texture.diffuse_texture = ImageTexture.create_from_image(BonfireArt.image())
		texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		backdrops["bonfire-art"] = texture
	return backdrops["bonfire-art"]


func _bonfire_background() -> void:
	var screen := _screen_rect()
	draw_rect(screen, BonfireArt.SKY[0])
	draw_texture_rect(_bonfire_texture(), Rect2(BonfireArt.ORIGIN, Vector2(BonfireArt.W, BonfireArt.H) * BonfireArt.PIXEL), false)
	var px := float(BonfireArt.PIXEL)
	for cell: Array in BonfireArt.flame(0.0 if reduce_motion else duration):
		draw_rect(Rect2(BonfireArt.FIRE_BASE + Vector2(cell[0] * px - px * 0.5, cell[1] * px), Vector2(px, px)), BonfireArt.FLAME[cell[2]])


func bonfire_step() -> String:
	return service.get("step", "choose")


func _bonfire_go(step: String, extra := {}) -> void:
	service.step = step
	service.focus = -1
	for key: String in extra:
		service[key] = extra[key]


func _bonfire_train() -> void:
	if route.party.size() == 1:
		_bonfire_go("move", {"hero": 0})
	else:
		_bonfire_go("hero")


func _bonfire_back() -> void:
	match bonfire_step():
		"rest", "hero":
			_bonfire_go("choose")
		"move":
			if route.party.size() == 1:
				_bonfire_go("choose")
			else:
				_bonfire_go("hero")
		"confirm":
			_bonfire_go("move")


func _bonfire_upgrade() -> void:
	_upgrade(service.hero, service.ability)


func _can_train() -> bool:
	for i in route.party.size():
		if not route.upgrade_options(i).is_empty():
			return true
	return false


# What the current step offers, in focus order: [rect, action, enabled].
func bonfire_options() -> Array:
	match bonfire_step():
		"choose":
			return [[BONFIRE_CHOICES[0], _bonfire_go.bind("rest"), true], [BONFIRE_CHOICES[1], _bonfire_train, _can_train()]]
		"rest":
			return [[BONFIRE_CONFIRM, _rest, true], [BONFIRE_BACK, _bonfire_back, true]]
		"hero":
			var list := []
			for i in route.party.size():
				list.append([BONFIRE_CHOICES[i], _bonfire_go.bind("move", {"hero": i}), not route.upgrade_options(i).is_empty()])
			list.append([BONFIRE_BACK_ONLY, _bonfire_back, true])
			return list
		"move":
			var moves := route.upgrade_options(service.hero)
			var list := []
			for k in moves.size():
				list.append([bonfire_move_rect(k, moves.size()), _bonfire_go.bind("confirm", {"ability": moves[k]}), true])
			list.append([BONFIRE_BACK_ONLY, _bonfire_back, true])
			return list
		"confirm":
			return [[BONFIRE_CONFIRM, _bonfire_upgrade, true], [BONFIRE_BACK, _bonfire_back, true]]
	return []


# The option under the mouse, else the keyboard-focused one; -1 for none.
func bonfire_lit() -> int:
	var options := bonfire_options()
	for k in options.size():
		if options[k][0].has_point(mouse_point) and options[k][2]:
			return k
	var focus: int = service.get("focus", -1)
	return focus if focus < options.size() else -1


func _bonfire_key(key: int) -> void:
	var options := bonfire_options()
	var enabled := []
	for k in options.size():
		if options[k][2]:
			enabled.append(k)
	if key in [KEY_LEFT, KEY_A, KEY_UP, KEY_W, KEY_RIGHT, KEY_D, KEY_DOWN, KEY_S] and not enabled.is_empty():
		var step := -1 if key in [KEY_LEFT, KEY_A, KEY_UP, KEY_W] else 1
		var at := enabled.find(service.get("focus", -1))
		service.focus = enabled[posmod(at + step, enabled.size()) if at >= 0 else (0 if step > 0 else enabled.size() - 1)]
	elif key in [KEY_ENTER, KEY_SPACE]:
		var focus: int = service.get("focus", -1)
		if focus >= 0 and focus < options.size() and options[focus][2]:
			options[focus][1].call()
	elif key in [KEY_BACKSPACE, KEY_C] and bonfire_step() != "choose":
		_bonfire_back()


func _draw_bonfire() -> void:
	art.box(Rect2(500, 34, 280, 64), Color(0.03, 0.02, 0.06, 0.8), 10, Color("#c46a22"), 2)
	art.text("Bonfire", Vector2(640, 80), 38, Color("#ffb04a"), true, true)
	var options := bonfire_options()
	var lit := bonfire_lit()
	var heading: String = {"choose": "Rest by the fire, or train to improve an ability.", "rest": "Rest and recover?", "hero": "Who trains tonight?",
		"move": "Which %s does the %s train?" % ["spell" if service.get("hero", 0) == 0 else "skill", _hero_name(service.get("hero", 0))], "confirm": "Train this ability?"}[bonfire_step()]
	var heading_w := art.width_of(heading, 17, true) + 40
	art.box(Rect2(640 - heading_w * 0.5, 112, heading_w, 36), Color(0.03, 0.02, 0.06, 0.82), 8)
	art.text(heading, Vector2(640, 137), 17, Art.INK, true, true)
	match bonfire_step():
		"choose":
			_bonfire_card(BONFIRE_CHOICES[0], lit == 0, true)
			art.glyph("fire", BONFIRE_CHOICES[0].position + Vector2(140, 74), 34, Color("#ff9a3a"))
			art.text("Rest", BONFIRE_CHOICES[0].position + Vector2(140, 142), 26, Color("#ffd55f"), true, true)
			art.text("Heal 30% of max HP", BONFIRE_CHOICES[0].position + Vector2(140, 172), 15, Art.INK, true)
			_bonfire_party_hp(BONFIRE_CHOICES[0].position + Vector2(24, 214), true)
			var can := _can_train()
			_bonfire_card(BONFIRE_CHOICES[1], lit == 1, can)
			art.glyph("spark", BONFIRE_CHOICES[1].position + Vector2(140, 74), 34, Color("#8ab0ff") if can else Art.MUTED)
			art.text("Train", BONFIRE_CHOICES[1].position + Vector2(140, 142), 26, Color("#ffd55f") if can else Art.MUTED, true, true)
			art.text("Upgrade one ability", BONFIRE_CHOICES[1].position + Vector2(140, 172), 15, Art.INK, true)
			var count := 0
			for i in route.party.size():
				count += route.upgrade_options(i).size()
			art.text("%d can improve" % count if can else "Nothing left to improve", BONFIRE_CHOICES[1].position + Vector2(140, 226), 14, Color("#c8d0f0") if can else Art.MUTED, true)
		"rest":
			_bonfire_card(BONFIRE_PANEL, false, true)
			art.glyph("fire", BONFIRE_PANEL.position + Vector2(350, 70), 30, Color("#ff9a3a"))
			art.text("Each hero recovers 30% of their max HP.", BONFIRE_PANEL.position + Vector2(350, 140), 17, Art.INK, true)
			_bonfire_party_hp(BONFIRE_PANEL.position + Vector2(190, 186), true, 320.0)
		"hero":
			for i in route.party.size():
				var rect: Rect2 = BONFIRE_CHOICES[i]
				var count := route.upgrade_options(i).size()
				_bonfire_card(rect, lit == i, count > 0)
				art.portrait(Rect2(rect.position + Vector2(76, 30), Vector2(128, 128)), "frog-wizard" if i == 0 else "warrior", _hero_name(i), Color("#ffd55f") if lit == i else Art.BORDER)
				art.text(_hero_name(i), rect.position + Vector2(140, 196), 24, Color("#ffd55f") if count > 0 else Art.MUTED, true, true)
				art.text("Level %d" % route.party[i].level, rect.position + Vector2(140, 222), 14, Color("#c8d0f0"), true)
				art.text("%d %s can improve" % [count, "spells" if i == 0 else "skills"] if count > 0 else "Nothing left to improve", rect.position + Vector2(140, 262), 14, Art.INK if count > 0 else Art.MUTED, true)
		"move":
			var hero: int = service.hero
			var moves := route.upgrade_options(hero)
			for k in moves.size():
				var rect := bonfire_move_rect(k, moves.size())
				_bonfire_card(rect, lit == k, true)
				AbilityFx.ready_icon(self, moves[k], rect.position + Vector2(rect.size.x * 0.5, 44), 26, duration + k * 0.37, true, reduce_motion)
				art.text(_ability_title(moves[k]), rect.position + Vector2(rect.size.x * 0.5, 94), 15, Color("#ffd55f") if lit == k else Art.INK, true, true)
				art.text("→ %s" % _ability_title(_next_ability(hero, moves[k])), rect.position + Vector2(rect.size.x * 0.5, 114), 12, Color("#c8d0f0"), true)
			_snes_box(BONFIRE_DESC)
			if lit >= 0 and lit < moves.size():
				var next := _next_ability(hero, moves[lit])
				art.text("%s:" % _ability_title(next), BONFIRE_DESC.position + Vector2(18, 26), 14, Color("#ffd55f"), false, true)
				var lines := art.wrap(_ability_text(hero, next), BONFIRE_DESC.size.x - 36, 13)
				for k in mini(lines.size(), 2):
					art.text(lines[k], BONFIRE_DESC.position + Vector2(18, 46 + k * 17), 13, Art.INK)
			else:
				art.text("Point at an ability to see what training it does.", BONFIRE_DESC.position + Vector2(18, 42), 14, Color("#c8d0f0"))
		"confirm":
			var hero: int = service.hero
			var id: String = service.ability
			var next := _next_ability(hero, id)
			_bonfire_card(BONFIRE_PANEL, false, true)
			for k in 2:
				var shown: String = id if k == 0 else next
				var top := BONFIRE_PANEL.position + Vector2(0, 22 + k * 156)
				AbilityFx.ready_icon(self, shown, top + Vector2(70, 52), 32, duration + k * 0.5, true, reduce_motion)
				art.text(("Now:  " if k == 0 else "Trained:  ") + _ability_title(shown), top + Vector2(126, 32), 18, Color("#ffd55f") if k == 1 else Art.INK, false, true)
				var lines := art.wrap(_ability_text(hero, shown), BONFIRE_PANEL.size.x - 160, 13)
				for j in mini(lines.size(), 5):
					art.text(lines[j], top + Vector2(126, 56 + j * 18), 13, Art.INK if k == 1 else Color("#c8d0f0"))
			art.line(BONFIRE_PANEL.position + Vector2(24, 170), BONFIRE_PANEL.position + Vector2(BONFIRE_PANEL.size.x - 24, 170), Color("#8a9ad8"), 1)
	for k in options.size():
		var option: Array = options[k]
		var rect: Rect2 = option[0]
		if rect in [BONFIRE_CONFIRM, BONFIRE_BACK, BONFIRE_BACK_ONLY]:
			var label := "Back" if rect != BONFIRE_CONFIRM else ("Rest" if bonfire_step() == "rest" else "Train")
			_button(rect, label, option[1], rect == BONFIRE_CONFIRM, true, lit == k)
		elif option[2]:
			toolbar.append([rect, option[1]])
	var hint := "← → choose     Enter select" + ("" if bonfire_step() == "choose" else "     Backspace back")
	var hint_w := art.width_of(hint, 13) + 32
	art.box(Rect2(640 - hint_w * 0.5, 592, hint_w, 26), Color(0.03, 0.02, 0.06, 0.85), 8)
	art.text(hint, Vector2(640, 610), 13, Color("#d8d0e8"), true)


func _next_ability(hero_index: int, id: String) -> String:
	return Data.SPELLS[id][2] if hero_index == 0 else Data.SKILLS[id][2]


func _bonfire_card(rect: Rect2, lit: bool, enabled: bool) -> void:
	_snes_box(rect)
	if lit:
		draw_rect(rect.grow(3), Color("#ffd55f"), false, 3.0)
	if not enabled:
		draw_rect(rect, Color(0, 0, 0, 0.45))


# Party HP, and what resting would bring it to.
func _bonfire_party_hp(origin: Vector2, preview: bool, width := 232.0) -> void:
	for i in route.party.size():
		var hero: Dictionary = route.party[i]
		var after: int = mini(hero.max_hp, hero.hp + floori(hero.max_hp * 0.3))
		var y := origin.y + i * 44
		art.text(_hero_name(i), Vector2(origin.x, y), 14, Art.INK, false, true)
		var label := "%d → %d / %d HP" % [hero.hp, after, hero.max_hp] if preview and after > hero.hp else "%d / %d HP" % [hero.hp, hero.max_hp]
		art.text(label, Vector2(origin.x + width - art.width_of(label, 13, true), y), 13, Color("#8af08a") if after > hero.hp else Art.INK, false, true)
		_bar(Rect2(origin.x, y + 8, width, 10), float(after) / maxf(1.0, hero.max_hp), Color("#3a8a4a"))
		if hero.hp > 0:
			draw_rect(Rect2(origin.x + 1, y + 9, (width - 2) * float(hero.hp) / maxf(1.0, hero.max_hp), 8), Color("#5ad06a"))


func _draw_service() -> void:
	if node.kind == "Bonfire":
		_draw_bonfire()
		_center_button(BONFIRE_LEAVE_Y, "Leave", _advance_route)
		return
	if node.kind == "Shop":
		_draw_shop()
		_center_button(SHOP_LEAVE_Y, "Continue route", _advance_route, false, not shop_modal())
		return
	var cx := 640.0
	if node.kind == "Shrine":
		cx = SHRINE_CX
		art.box(SHRINE_PLATE, Color(0.03, 0.025, 0.07, 0.8), 16, Color(0.62, 0.55, 0.9, 0.4), 1)
	art.text(node.kind, Vector2(cx, 150), 46, Art.ACCENT, true, true)
	var header := "%d Gold%s   /   Potions: %s" % [route.gold, "   /   %d Monster Tongue%s" % [route.tongues, "" if route.tongues == 1 else "s"] if route.tongues > 0 else "", "" if not route.potions.is_empty() else "none"]
	var header_w := art.width_of(header, 16) + route.potions.size() * 30.0
	art.text(header, Vector2(cx - header_w * 0.5, 190), 16, Art.MUTED)
	for k in route.potions.size():
		PotionIcons.draw(art.canvas, route.potions[k], Rect2(cx - header_w * 0.5 + art.width_of(header, 16) + 4 + k * 30, 170, 26, 26))
	if not service.text.is_empty():
		art.text(service.text, Vector2(cx, 222), 16, Color("#ffc65b"), true)
	match node.kind:
		"Ally":
			art.portrait(Rect2(574, 260, 132, 132), "warrior", "Warrior", Art.ACCENT)
			art.text("A Warrior offers to join the party. He starts at level 1.", Vector2(640, 430), 18, Art.INK, true)
			_center_button(470, "Recruit Warrior", _recruit, true, route.party.size() < 2)
		"Blacksmith":
			if service.has("result"):
				var result: String = service.result
				_item_card(Rect2(530, 245, 220, 225), result, Callable())
				_center_button(490, "Equip on %s" % _hero_name(service.hero), _take_forged.bind(true), true, Battle.can_equip(service.hero, result))
				_center_button(546, "Keep in inventory", _take_forged.bind(false))
			elif service.done:
				art.text("The forge cools. One forging per visit.", Vector2(640, 320), 18, Art.MUTED, true)
			else:
				art.text("Sacrifice an item and gold to forge a random item of the next rarity.", Vector2(640, 254), 16, Art.INK, true)
				var rows := forge_rows()
				for hero_index in route.party.size():
					var column := forge_column(hero_index, route.party.size())
					var pages := forge_pages(hero_index)
					art.text("%s's gear" % _hero_name(hero_index), Vector2(column.position.x + 4, column.position.y + 16), 15, Art.ACCENT, false, true)
					if pages > 1:
						var page: int = service.get("pages", {}).get(hero_index, 0)
						var label := "%d / %d" % [page + 1, pages]
						art.text(label, Vector2(column.end.x - 52, column.position.y + 16), 13, Art.MUTED, true)
						_button(Rect2(column.end.x - 98, column.position.y - 2, 28, 24), "<", _forge_page.bind(hero_index, -1))
						_button(Rect2(column.end.x - 28, column.position.y - 2, 28, 24), ">", _forge_page.bind(hero_index, 1))
					elif forge_sources(route.party[hero_index]).is_empty():
						art.text("Nothing to forge.", Vector2(column.get_center().x, column.position.y + 60), 14, Art.MUTED, true)
				for entry: Array in rows:
					var rect: Rect2 = entry[0]
					var id: String = entry[3]
					var cost: int = Data.FORGE_COSTS[Data.EQUIPMENT[id].rarity]
					var price := "1 Tongue" if route.tongues > 0 else "%d G" % cost
					_button(rect, "      %s  /  %s" % [Data.EQUIPMENT[id].name, price], _forge.bind(entry[1], entry[2]), false, route.gold >= cost or route.tongues > 0)
					GearIcons.draw(art.canvas, id, Rect2(rect.position + Vector2(5, 4), Vector2.ONE * (rect.size.y - 8)), route.gold < cost)
					if entry[2] is String:
						art.text("worn", Vector2(rect.end.x - 12 - art.width_of("worn", 11), rect.position.y + 23), 11, Art.MUTED)
		"Shrine":
			var cursed := route.shrine_cursed()
			art.text(route.shrine_name(service.type), Vector2(cx, 300), 28, Color("#fc6681") if cursed else Color("#ffd55f"), true, true)
			art.text(route.shrine_text(service.type), Vector2(cx, 340), 18, Art.INK, true)
			if cursed:
				art.text("Your prayer binds you: the curse must be accepted.", Vector2(cx, 366), 14, Art.MUTED, true)
			_center_button(390 if cursed else 380, "Accept the curse" if cursed else "Receive the blessing", _blessing, true, true, cx)
		"Event":
			_draw_event()
	var blocked := service_blocked()
	_center_button(650, "Leave" if node.kind in ["Bonfire", "Shrine", "Ally"] else "Continue route", _advance_route, false, not blocked, cx)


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
				_learn_card(learn_card_rect(i, step.options.size()), step.hero, step.options[i], i)
		"loot":
			art.text("Choose equipment", Vector2(640, 540), 17, Art.INK, true, true)
			for i in step.items.size():
				var id: String = step.items[i]
				var card := loot_card_rect(i, step.items.size())
				compare_cards.append([card, id])
				_item_card(card, id, _choose_loot.bind(id), "", not _eligible(id).is_empty())
			_button(SKIP_LOOT, "Skip", _skip_loot)
			art.text("Hover + V: stat details", Vector2(SKIP_LOOT.get_center().x, SKIP_LOOT.end.y + 22), 12, Art.MUTED, true)
		"assign":
			art.text("Who should equip %s?" % Data.EQUIPMENT[step.id].name, Vector2(640, 560), 18, Art.INK, true, true)
			_button(Rect2(416, 585, 210, 43), "Wizard", _assign.bind(0), true)
			_button(Rect2(654, 585, 210, 43), "Warrior", _assign.bind(1), true)
		"potion":
			var prompt := "Found a %s, but your belt is full. Replace one?" % Data.POTIONS[step.id][0]
			PotionIcons.draw(art.canvas, step.id, Rect2(640 - art.width_of(prompt, 17, true) * 0.5 - 36, 539, 30, 30))
			art.text(prompt, Vector2(640, 560), 17, Art.INK, true, true)
			for i in route.potions.size():
				var drop := Rect2(268 + i * 190, 585, 180, 43)
				_button(drop, "", _swap_potion.bind(i))
				PotionIcons.draw(art.canvas, route.potions[i], Rect2(drop.position + Vector2(6, 6), Vector2(31, 31)))
				var names := art.wrap("Drop " + Data.POTIONS[route.potions[i]][0], drop.size.x - 52, 12, true)
				for k in names.size():
					art.text(names[k], Vector2(drop.position.x + 44, drop.get_center().y + 5 - (names.size() - 1) * 7.5 + k * 15), 12, Art.INK, false, true)
			_button(Rect2(838, 585, 170, 43), "Leave it", _swap_potion.bind(-1))


const SKIP_LOOT := Rect2(1075, 640, 120, 40)


func _skip_loot() -> void:
	if doll_fly.is_empty():
		_step_done("Skipped equipment.")


static func learn_card_rect(i: int, count: int) -> Rect2:
	return Rect2(640 - count * 186 + i * 372 + 5, 576, 362, 156)


# A level-up choice: the ability's animated ready icon (as in the battle ability boxes), name, cost and text.
func _learn_card(rect: Rect2, hero_index: int, id: String, i: int) -> void:
	_button(rect, "", _choose_learn.bind(id))
	var tint := AbilityFx.tint(id)
	var well := Rect2(rect.position + Vector2(14, 14), Vector2(64, 64))
	art.box(well, Color("#0d0d1a"), 10, Color(tint, 0.45))
	AbilityFx.ready_icon(self, id, well.get_center(), well.size.x * 0.5, duration + i * 0.37, true, reduce_motion)
	var title := _ability_title(id)
	art.text(title, rect.position + Vector2(92, 38), 16 if art.width_of(title, 16, true) < rect.size.x - 104 else 13, Art.INK, false, true)
	var cx := rect.position.x + 92
	if hero_index == 0:
		var costs: Dictionary = Data.SPELLS[id][1]
		for color: int in costs:
			cx += _chip(Vector2(cx, rect.position.y + 52), color, str(costs[color]), Data.ELEMENT_GLYPHS)
	else:
		var label := "%ds cooldown" % roundi(Data.SKILLS[id][1])
		art.box(Rect2(cx, rect.position.y + 52, art.width_of(label, 11, true) + 14, 22), UI_SECOND, 6)
		art.text(label, Vector2(cx + 7, rect.position.y + 67), 11, Art.MUTED, false, true)
	art.line(rect.position + Vector2(14, 92), Vector2(rect.end.x - 14, rect.position.y + 92), UI_LINE, 1)
	var lines := art.wrap(_ability_text(hero_index, id), rect.size.x - 28, 12)
	for k in lines.size():
		art.text(lines[k], rect.position + Vector2(14, 114 + k * 18), 12, Art.INK.darkened(0.1))


# Seconds the bars take to fill: longer when they wrap through level-ups.
func xp_duration() -> float:
	var longest := 0.0
	for entry: Dictionary in xp_gain:
		longest = maxf(longest, xp_state(entry, 1.0).bars)
	return XP_FILL_MIN + XP_PER_BAR * longest if not xp_gain.is_empty() else 0.0


func xp_done() -> bool:
	return xp_time >= xp_duration()


# Bar state after `share` (0..1) of the gained XP has been added: level, xp into it, fill and
# bars = how many bar-lengths have filled so far (wrapping once per level-up).
static func xp_state(entry: Dictionary, share: float) -> Dictionary:
	var level: int = entry.level
	var xp := float(entry.xp)
	var remaining: float = entry.gained * clampf(share, 0.0, 1.0)
	var bars := 0.0
	while xp + remaining >= Route.xp_needed(level):
		var need := float(Route.xp_needed(level))
		bars += (need - xp) / need
		remaining -= need - xp
		xp = 0.0
		level += 1
	var need := float(Route.xp_needed(level))
	bars += remaining / need
	xp += remaining
	return {"level": level, "xp": xp, "need": need, "fill": xp / need, "bars": bars, "ups": level - entry.level}


# Eased share of the gain shown at time t: bars fill at a steady pace, slowing at the end.
func xp_share(t: float) -> float:
	var q := clampf(t / maxf(0.001, xp_duration()), 0.0, 1.0)
	if reduce_motion:
		return 1.0
	return 1.0 - pow(1.0 - q, 2.0)


func _draw_xp_bars() -> void:
	if xp_gain.is_empty():
		return
	var count := xp_gain.size()
	var width := 300.0
	var gap := 40.0
	var left := 640.0 - (count * width + (count - 1) * gap) * 0.5
	var share := xp_share(xp_time)
	for i in count:
		var entry: Dictionary = xp_gain[i]
		var state := xp_state(entry, share)
		var x := left + i * (width + gap)
		var bar := Rect2(x, 496, width, 16)
		art.text("%s  Lv %d" % [_hero_name(entry.hero), state.level], Vector2(x, 489), 14, Art.INK, false, true)
		art.text("+%d XP" % entry.gained, Vector2(bar.end.x - art.width_of("+%d XP" % entry.gained, 12), 489), 12, Color("#ffc65b"))
		art.box(bar, Color("#151325"), 8, Art.BORDER)
		if state.fill > 0.0:
			art.box(Rect2(bar.position, Vector2(maxf(14.0, bar.size.x * state.fill), bar.size.y)).grow(-2), Color("#8b7cf8"), 6)
		art.text("%d / %d" % [floori(state.xp), state.need], Vector2(bar.get_center().x, bar.end.y + 15), 11, Art.MUTED, true, false, true)
		if state.ups > 0:
			# Time since the bar last wrapped: the share where the latest level-up happened.
			var since := xp_time - _xp_wrap_time(entry, state.ups)
			if since < XP_LEVEL_FLASH or xp_done():
				var glow := 1.0 if reduce_motion or xp_done() else clampf(1.0 - since / XP_LEVEL_FLASH, 0.35, 1.0)
				art.text("LEVEL UP!" if state.ups == 1 else "LEVEL UP x%d!" % state.ups, Vector2(bar.get_center().x, 478), 15, Color(Color("#ffd55f"), snappedf(glow, 0.05)), true, true)


# When (in xp_time) the bar wrapped for the nth level-up, found by stepping the eased timeline.
func _xp_wrap_time(entry: Dictionary, ups: int) -> float:
	var steps_count := 120
	var total := xp_duration()
	for k in steps_count + 1:
		var t := total * k / steps_count
		if xp_state(entry, xp_share(t)).ups >= ups:
			return t
	return total


const VICTORY_MAX := 6
const VICTORY_GAP := 18.0


# Everyone beaten in a fight, for the victory screen: the encounter's enemies in order, then each
# kind of summoned or split-off foe once with its count. [id, count] pairs, at most VICTORY_MAX.
static func victory_lineup(ids: Array, pack_size: int) -> Array:
	var lineup: Array = []
	for i in mini(pack_size, ids.size()):
		lineup.append([ids[i], 1])
	var extra := {}
	var order: Array = []
	for i in range(pack_size, ids.size()):
		if not extra.has(ids[i]):
			order.append(ids[i])
		extra[ids[i]] = extra.get(ids[i], 0) + 1
	for id: String in order:
		lineup.append([id, extra[id]])
	return lineup.slice(0, VICTORY_MAX)


# Portraits in one centred row in the 205-333 band; five or six shrink so names still fit.
static func victory_portrait_rects(count: int) -> Array:
	var side := 128.0 if count <= 4 else 104.0
	var total := count * side + (count - 1) * VICTORY_GAP
	var rects: Array = []
	for i in count:
		rects.append(Rect2(640.0 - total * 0.5 + i * (side + VICTORY_GAP), 205.0 + (128.0 - side) * 0.5, side, side))
	return rects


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
	var definition: Array = Data.ENEMIES[result_info.enemy if won and result_info.has("enemy") else battle.enemies.back().id]
	if not won:
		_draw_defeat(definition)
		return
	var accent := Art.ACCENT if won else Color("#fc6681")
	art.text("Victory!" if won else "Defeat", Vector2(640, 175), 64, accent, true, true)
	var lineup: Array = result_info.get("enemies", []) if won else []
	if lineup.size() <= 1:
		art.portrait(Rect2(576, 205, 128, 128), definition[5], definition[0], accent, "defeat" if won else "victory")
		art.text(definition[0], Vector2(640, 360), 22, Art.INK, true, true)
	else:
		var rects := victory_portrait_rects(lineup.size())
		for i in lineup.size():
			var entry: Array = lineup[i]
			var shown: Array = Data.ENEMIES[entry[0]]
			var rect: Rect2 = rects[i]
			art.portrait(rect, shown[5], shown[0], accent, "defeat")
			if entry[1] > 1:
				var badge := Rect2(rect.end - Vector2(34, 22), Vector2(30, 18))
				art.box(badge, Color(0.04, 0.03, 0.09, 0.9), 6, accent, 1)
				art.text("×%d" % entry[1], badge.get_center() + Vector2(0, 5), 12, Art.INK, true, true)
			var lines := art.wrap(shown[0], rect.size.x + VICTORY_GAP - 6, 14)
			for k in mini(lines.size(), 2):
				art.text(lines[k], Vector2(rect.get_center().x, 352 + k * 16), 14, Art.INK, true, true)
	if won:
		art.text("+%d XP      +%d Gold      %d Score" % [result_info.xp, result_info.gold, result_info.score], Vector2(640, 410), 24, Art.INK, true, true)
		var reward := "Practice complete." if practice else reward_text
		var icon_w := 30.0 if reward_potion != "" and not practice else 0.0
		var reward_x := 640.0 + icon_w * 0.5
		if icon_w > 0.0:
			PotionIcons.draw(art.canvas, reward_potion, Rect2(reward_x - art.width_of(reward, 16) * 0.5 - icon_w - 2, 428, 28, 28))
		art.text(reward, Vector2(reward_x, 450), 16, Color("#ffc65b"), true)
		_draw_xp_bars()
		if not xp_done():
			art.text("Click or press Enter to skip", Vector2(640, 560), 12, Art.MUTED, true)
		elif not steps.is_empty() and doll_fly.is_empty():
			_draw_step()
		if dolls_shown():
			_draw_dolls()
		if xp_done() and steps.is_empty() and doll_fly.is_empty():
			_center_button(562, "Back to encyclopedia" if practice else "Continue", _advance_route, true)


const UI_CARD := Color("#1b1829")
const UI_PANEL := Color("#110f1d")
const UI_SECOND := Color("#26223a")
const UI_PRIMARY := Color("#8b7cf8")
const UI_ORANGE := Color("#ea580c")
const UI_BLUE := Color("#2563eb")
const UI_PINK := Color("#df79d6")
const UI_RED := Color("#ef3b3b")
const UI_LINE := Color("#36304f")
const UI_GOLD := Color("#eab308")
const PAUSE_LABELS := {"spells": "Spells", "inventory": "Inventory", "stats": "Stats", "enemy": "Enemy", "controls": "Controls"}
const BINDINGS := [["Move cursor", ["↑ ↓ ← →", "WASD"]], ["Swap blocks", ["Space", "Enter"]], ["Raise stack", ["Shift"]], ["Cast spell / skill", ["1 – 8"]], ["Use potion", ["Z", "X", "C"]], ["Equipment abilities", ["E", "R", "F"]], ["Pick target", ["1 – 4", "Click"]], ["Cycle target", ["Tab"]], ["Switch character", ["Q (hold)"]], ["Show hint", ["H"]], ["Pause", ["Esc"]]]


func _open_pause() -> void:
	targeting = -1
	fast_touch = false
	switch_touch = false
	paused = true
	pause_tab = "spells"
	pause_scroll = 0.0
	pause_hero = battle.active if scene == "battle" else 0


func _pause_tabs() -> Array:
	return ["spells", "inventory", "stats", "enemy", "controls"] if scene == "battle" else ["spells", "inventory", "stats", "controls"]


func _viewed() -> int:
	return battle.active if scene == "battle" else clampi(pause_hero, 0, route.party.size() - 1)


func _cycle_tab(step: int) -> void:
	var tabs := _pause_tabs()
	pause_tab = tabs[posmod(tabs.find(pause_tab) + step, tabs.size())]
	pause_scroll = 0.0


# Battles keep the save made on the map (the fight restarts); other run screens save as they stand.
# A finished event or forge counts as visited, so quitting can't replay it.
func _save_and_quit() -> void:
	if not practice and scene != "battle":
		if scene == "service" and service.get("done", false):
			route.finish(lane)
			scene = "map"
		_save()
	_title()


func _pause_key(key: int) -> void:
	match key:
		KEY_LEFT, KEY_A:
			_cycle_tab(-1)
		KEY_RIGHT, KEY_D:
			_cycle_tab(1)
		KEY_UP, KEY_W:
			_scroll_pause(-PAUSE_STEP)
		KEY_DOWN, KEY_S:
			_scroll_pause(PAUSE_STEP)
		KEY_Q:
			if scene != "battle" and route.party.size() > 1:
				pause_hero = 1 - pause_hero
				pause_scroll = 0.0


func _ui_button(rect: Rect2, label: String, action: Callable, fill: Color, enabled := true, outline := false) -> void:
	var hover := enabled and rect.has_point(mouse_point)
	var color := fill if enabled else UI_SECOND.darkened(0.3)
	if hover:
		color = color.lightened(0.12)
	if outline:
		art.box(rect, UI_PANEL.lightened(0.04) if not hover else UI_SECOND, 7, color, 1)
	else:
		art.box(rect, color, 7)
	art.text(label, rect.get_center() + Vector2(0, 5), 13, Art.INK if enabled else Art.MUTED.darkened(0.3), true, true)
	if enabled and action.is_valid():
		toolbar.append([rect, action])


func _chip(p: Vector2, color_index: int, value: String, glyphs: Array) -> float:
	var width := 26.0 + art.width_of(value, 12, true)
	art.box(Rect2(p, Vector2(width, 22)), Art.COLORS[color_index].darkened(0.62), 6, Art.COLORS[color_index].darkened(0.3))
	art.glyph(glyphs[color_index], p + Vector2(11, 11), 6.5, Art.COLORS[color_index].lightened(0.2))
	art.text(value, p + Vector2(20, 16), 12, Art.INK, false, true)
	return width + 6


func _pill(p: Vector2, label: String, color: Color) -> float:
	var width := art.width_of(label, 10, true) + 12
	art.box(Rect2(p, Vector2(width, 17)), Color(color, 0.22), 4, Color(color, 0.5))
	art.text(label, p + Vector2(6, 12.5), 10, color.lightened(0.3), false, true)
	return width


func _heading(title: String, subtitle := "", tint := Art.INK) -> Array:
	return [44 if subtitle.is_empty() else 50, func(r: Rect2) -> void:
		art.text(title, Vector2(r.get_center().x, r.position.y + 24), 17, tint, true, true)
		if not subtitle.is_empty():
			art.text(subtitle, Vector2(r.get_center().x, r.position.y + 42), 11, Art.MUTED, true)]


func _note(text: String, color := Art.MUTED) -> Array:
	return [26, func(r: Rect2) -> void: art.text(text, Vector2(r.get_center().x, r.position.y + 17), 12, color, true)]


func _ability_blocks(hero_index: int, width: float) -> Array:
	var blocks := []
	var hero: Dictionary = route.party[hero_index]
	blocks.append(_note("%d %s known" % [hero.abilities.size(), "spells" if hero_index == 0 else "skills"]))
	var glyphs := Data.ELEMENT_GLYPHS if hero_index == 0 else Data.WARRIOR_GLYPHS
	for slot in hero.abilities.size():
		var id: String = hero.abilities[slot]
		var lines := art.wrap(_ability_text(hero_index, id), width - 140, 12)
		blocks.append([84 + lines.size() * 18, func(r: Rect2) -> void:
			var live := scene == "battle" and battle.active == hero_index
			var ready := live and battle.can_cast(slot)
			var accent := UI_PRIMARY if hero_index == 0 else UI_ORANGE
			art.box(r, UI_CARD if ready or not live else UI_CARD.darkened(0.25), 12, Color(accent, 0.75) if ready else UI_LINE, 2)
			art.box(Rect2(r.position + Vector2(14, 14), Vector2(28, 28)), UI_SECOND, 6)
			art.text(str(slot + 1), r.position + Vector2(28, 33), 14, accent, true, true, true)
			var icon := r.position + Vector2(73, 28)
			art.box(Rect2(icon - Vector2(19, 19), Vector2(38, 38)), UI_SECOND.lightened(0.04), 10)
			var costs: Dictionary = Data.SPELLS[id][1] if hero_index == 0 else {}
			if hero_index == 0:
				art.glyph(Data.ELEMENT_GLYPHS[costs.keys()[0]], icon, 11, Art.INK)
			else:
				art.glyph("sword", icon, 11, Art.INK)
			var title := _ability_title(id).trim_suffix(" lv 2")
			art.text(title, r.position + Vector2(104, 30), 16, Art.INK, false, true)
			var x := r.position.x + 112 + art.width_of(title, 16, true)
			_pill(Vector2(x, r.position.y + 16), "Lv 3" if hero.get("ritual", []).has(id) else ("Lv 2" if id.ends_with("-2") else "Equipped"), accent)
			var cx := r.position.x + 104
			if hero_index == 0:
				var shown: Dictionary = battle.spell_cost(id) if live else costs
				for color: int in shown:
					cx += _chip(Vector2(cx, r.position.y + 40), color, str(shown[color]), glyphs)
			else:
				var label := "%ds cooldown" % roundi(Data.SKILLS[id][1])
				art.box(Rect2(cx, r.position.y + 40, art.width_of(label, 11, true) + 14, 22), UI_SECOND, 6)
				art.text(label, Vector2(cx + 7, r.position.y + 55), 11, Art.MUTED, false, true)
			art.line(r.position + Vector2(14, 72), Vector2(r.end.x - 14, r.position.y + 72), UI_LINE, 1)
			art.text("i", r.position + Vector2(22, 92), 10, Art.MUTED, true, true)
			for i in lines.size():
				art.text(lines[i], r.position + Vector2(34, 92 + i * 18), 12, Art.INK.darkened(0.1))
			var state := "In Combat"
			if live:
				var wait := battle.cooldown_left(slot)
				state = "Active" if wait < 0.0 else ("%ds" % ceili(wait) if wait > 0.0 else ("Ready" if ready else "Need mana"))
			var sw := art.width_of(state, 11, true) + 18
			art.box(Rect2(r.end.x - sw - 12, r.position.y + 80, sw, 24), UI_SECOND, 6)
			art.text(state, Vector2(r.end.x - sw * 0.5 - 12, r.position.y + 96), 11, Art.MUTED if state != "Ready" else Color("#4ade80"), true, true)])
	return blocks


func _move_gear(owner: int, index: int, hero_index: int) -> void:
	var piece: Dictionary = route.party[owner].inventory[index]
	if Data.EQUIPMENT[piece.id].slot == "trinket" and route.party[hero_index].trinkets.size() >= Data.MAX_TRINKETS:
		# Close the menu and offer the swap.
		paused = false
		trinket_queue.append({"hero": hero_index, "owner": owner, "piece": piece})
		return
	route.party[owner].inventory.remove_at(index)
	Battle.equip(route.party[hero_index], piece)
	_save()


func _gear_card(piece: Dictionary, width: float, label: String, action: Callable, enabled: bool, tint: Color) -> Array:
	var definition: Dictionary = Data.EQUIPMENT[piece.id]
	var lines := art.wrap(definition.text, width - 52, 12)
	return [66 + lines.size() * 17, func(r: Rect2) -> void:
		pause_gear.append([r, piece.id])
		art.box(r, UI_CARD, 12, Color(tint, 0.5), 2)
		var rarity: Color = Data.RARITY_COLORS[definition.rarity]
		GearIcons.draw(art.canvas, piece.id, Rect2(r.position + Vector2(10, 10), Vector2(34, 34)))
		art.text(definition.name, r.position + Vector2(52, 26), 15, Art.INK, false, true)
		var only: String = "" if definition.only == "" else "  ·  %s only" % definition.only.capitalize()
		art.text("%s %s%s" % [definition.rarity.capitalize(), Data.SLOT_NAMES[definition.slot], only], r.position + Vector2(52, 42), 11, rarity.darkened(0.1))
		_ui_button(Rect2(r.end.x - 92, r.position.y + 14, 80, 28), label, action, UI_SECOND, enabled, true)
		art.box(Rect2(r.position + Vector2(12, 52), Vector2(r.size.x - 24, lines.size() * 17 + 6)), Color(tint, 0.1), 6)
		for i in lines.size():
			art.text(lines[i], r.position + Vector2(20, 66 + i * 17), 12, Art.INK.darkened(0.08))]


func _inventory_blocks(hero_index: int, width: float) -> Array:
	var blocks := []
	var hero: Dictionary = route.party[hero_index]
	var fighting := scene == "battle"
	var tint := UI_GOLD if hero_index == 0 else UI_ORANGE
	blocks.append(_heading("%s Equipment" % _hero_name(hero_index)))
	var worn := []
	for slot: String in Battle.SLOTS:
		if hero.gear[slot] != null:
			worn.append([slot, hero.gear[slot]])
	for i in hero.trinkets.size():
		worn.append([i, hero.trinkets[i]])
	if worn.is_empty():
		blocks.append(_note("No equipment equipped"))
	for entry: Array in worn:
		var slot: Variant = entry[0]
		blocks.append(_gear_card(entry[1], width, "Unequip", func() -> void: Battle.unequip(hero, slot); _save(), not fighting, tint))
	blocks.append(_heading("Potions"))
	var belt: Array = battle.potions if fighting else route.potions
	if belt.is_empty():
		blocks.append(_note("No potions in inventory", Art.INK))
		blocks.append(_note("Defeat enemies to collect loot!"))
	for i in belt.size():
		var potion: Array = Data.POTIONS[belt[i]]
		blocks.append([58, func(r: Rect2) -> void:
			art.box(r, UI_CARD, 12, Color(UI_PINK, 0.5), 2)
			PotionIcons.draw(art.canvas, belt[i], Rect2(r.position + Vector2(10, 10), Vector2(38, 38)))
			art.text(potion[0], r.position + Vector2(58, 24), 15, Data.RARITY_COLORS[potion[1]], false, true)
			art.text(potion[2], r.position + Vector2(58, 44), 12, Art.MUTED)
			art.box(Rect2(r.end.x - 46, r.position.y + 15, 32, 28), UI_SECOND, 6, UI_LINE)
			art.text(["Z", "X", "C"][i], Vector2(r.end.x - 30, r.position.y + 34), 13, Art.INK, true, true, true)])
	var loose := []
	for owner in route.party.size():
		for i in route.party[owner].inventory.size():
			loose.append([owner, i])
	if not loose.is_empty():
		blocks.append(_heading("Unequipped Gear", "Click to equip"))
		if fighting:
			blocks.append(_note("Equipment changes are disabled during fights.", Color("#fbbf24")))
	for entry: Array in loose:
		var piece: Dictionary = route.party[entry[0]].inventory[entry[1]]
		var only: String = Data.EQUIPMENT[piece.id].only
		var label := "Equip" if only == "" else "Equip (%s)" % only.substr(0, 3).capitalize()
		var owner: int = entry[0]
		var index: int = entry[1]
		blocks.append(_gear_card(piece, width, label, _move_gear.bind(owner, index, hero_index), not fighting and Battle.can_equip(hero_index, piece.id), UI_LINE.lightened(0.3)))
	return blocks


func _stat_text(hero_index: int, stat: int, value: int) -> String:
	match stat:
		0:
			return "%d HP (+5 per point)" % (value * 5)
		1:
			return "Staff deals %d bonus dmg (1 per 5 pts)" % floori(value / 5.0) if hero_index == 0 else "Raised by level-ups and gear"
		2:
			return "%.1f%% dodge chance (1%% per 3 pts)" % (value / 3.0)
		3:
			return "Max %d, +%d per clear" % [20 + (value - 10) * 2, floori(value / 15.0)] if hero_index == 0 else "+%d meter per clear" % floori(value / 15.0)
		4:
			return "-%d%% cooldowns (diminishing above 50)" % roundi(Data.speed_reduction(value))
	return "%d%% uncommon, %d%% rare" % [value, floori(value / 2.0)]


func _stat_blocks(hero_index: int) -> Array:
	var blocks := []
	var hero: Dictionary = route.party[hero_index]
	var tint := UI_PRIMARY if hero_index == 0 else Color("#fb923c")
	blocks.append(_heading("%s Stats" % _hero_name(hero_index), "Level %d" % hero.level))
	var shrine := route.shrine_bonus()
	var colors := [Color("#ef4444"), Color("#f97316"), Color("#22c55e"), Color("#a78bfa"), Color("#facc15"), Color("#4ade80")]
	for stat in 6:
		var base: int = hero.stats[stat]
		var total := Battle.total_stat(hero, stat, shrine)
		blocks.append([56, func(r: Rect2) -> void:
			art.box(r, UI_CARD, 12, Color(UI_LINE, 0.8), 2)
			art.glyph(["heart", "sword", "bolt", "spark", "bolt", "leaf"][stat], r.position + Vector2(26, 28), 10, colors[stat])
			art.text(Data.STAT_NAMES[stat], r.position + Vector2(48, 24), 15, Art.INK, false, true)
			art.text(_stat_text(hero_index, stat, total), r.position + Vector2(48, 42), 11, Art.MUTED)
			var bonus := total - base
			var right: float = r.end.x - 16 - (art.width_of("+%d" % bonus, 16, true) + 6 if bonus > 0 else 0)
			art.text(str(base), Vector2(right - art.width_of(str(base), 24, true), r.position.y + 37), 24, tint, false, true, true)
			if bonus > 0:
				art.text("+%d" % bonus, Vector2(r.end.x - 16 - art.width_of("+%d" % bonus, 16, true), r.position.y + 35), 16, Color("#4ade80"), false, true, true)])
	blocks.append(_heading("Elemental Mastery" if hero_index == 0 else "Block Mastery", "Your wizard's strength in each element" if hero_index == 0 else "Your warrior's proficiency with each block type"))
	var names := Data.WIZARD_COLORS if hero_index == 0 else Data.WARRIOR_COLORS
	var glyphs := Data.ELEMENT_GLYPHS if hero_index == 0 else Data.WARRIOR_GLYPHS
	for color in 6:
		var value: int = Battle.element_level(hero, color) if hero_index == 0 else hero.max_meters[color]
		blocks.append([48, func(r: Rect2) -> void:
			art.box(r, UI_CARD, 12, Color(UI_LINE, 0.8), 2)
			art.box(Rect2(r.position + Vector2(12, 9), Vector2(30, 30)), Art.COLORS[color], 7)
			art.glyph(glyphs[color], r.position + Vector2(27, 24), 9)
			art.text(names[color], r.position + Vector2(54, 29), 15, Art.INK, false, true)
			art.text(str(value), Vector2(r.end.x - 16 - art.width_of(str(value), 24, true), r.position.y + 33), 24, tint if hero_index == 0 else Art.COLORS[color], false, true, true)])
	for entry: Dictionary in route.shrines:
		var curse: bool = entry.get("mult", 1.0) < 0.0
		blocks.append(_note("%s%s  ·  %d fights left" % ["Cursed " if curse else "", entry.get("name", Data.SHRINES[entry.type][0]), entry.fights], Color("#fc6681") if curse else Color("#fbbf24")))
	for entry: Dictionary in route.events:
		blocks.append(_note("Event: %s  ·  %d fight left" % [Data.event_effect_text(entry), entry.fights], Color("#fc6681")))
	return blocks


func _enemy_blocks(width: float) -> Array:
	var blocks := [_heading("Enemy", "Information about your foes", Color("#f87171"))]
	for enemy: Dictionary in battle.living():
		var definition: Array = Data.ENEMIES[enemy.id]
		var notes: Array = Data.MOVE_INFO.get(enemy.id, [])
		var move_lines := []
		var move_height := 0.0
		for i in definition[6].size():
			var lines := art.wrap(notes[i] if i < notes.size() else "", width - 48, 11)
			move_lines.append(lines)
			move_height += 30.0 + lines.size() * 15.0
		blocks.append([86 + move_height, func(r: Rect2) -> void:
			art.box(r, UI_CARD, 12, Color(UI_RED, 0.45), 2)
			art.portrait(Rect2(r.position + Vector2(12, 12), Vector2(52, 52)), definition[5], definition[0], Color(UI_RED, 0.6))
			art.text(definition[0], r.position + Vector2(76, 30), 16, Art.INK, false, true)
			_bar(Rect2(r.position + Vector2(76, 40), Vector2(width - 180, 9)), float(enemy.hp) / enemy.max_hp, Color("#ff3057"))
			art.text("%d / %d" % [enemy.hp, enemy.max_hp], Vector2(r.end.x - 52, r.position.y + 49), 12, Art.INK, true, false, true)
			art.text("Next: %s" % enemy.attack[0], r.position + Vector2(76, 64), 11, Color("#ffbd4f"))
			var y := r.position.y + 86
			for i in definition[6].size():
				var move: Array = definition[6][i]
				var area := Rect2(r.position.x + 12, y, r.size.x - 24, 24 + move_lines[i].size() * 15.0)
				art.box(area, UI_SECOND.darkened(0.15), 8)
				art.text(move[0], Vector2(area.position.x + 10, y + 17), 13, Color("#ffbd4f") if move[0] == enemy.attack[0] else Art.INK, false, true)
				art.text("%ds charge" % move[1], Vector2(area.end.x - 10 - art.width_of("%ds charge" % move[1], 11), y + 17), 11, Art.MUTED)
				for j in move_lines[i].size():
					art.text(move_lines[i][j], Vector2(area.position.x + 10, y + 33 + j * 15), 11, Art.MUTED)
				y += area.size.y + 6])
	return blocks


func _control_blocks() -> Array:
	var blocks := [_heading("Controls", "Keyboard bindings", Color("#60a5fa"))]
	for binding: Array in BINDINGS:
		blocks.append([46, func(r: Rect2) -> void:
			art.box(Rect2(r.position, r.size - Vector2(0, 4)), UI_SECOND.darkened(0.15), 9)
			art.text(binding[0], r.position + Vector2(14, 26), 13, Art.INK, false, true)
			var x := r.end.x - 10
			for i in range(binding[1].size() - 1, -1, -1):
				var label: String = binding[1][i]
				var w := maxf(44.0, art.width_of(label, 12, true) + 18)
				x -= w
				art.box(Rect2(x, r.position.y + 7, w, 28), UI_SECOND, 6, UI_LINE, 2)
				art.text(label, Vector2(x + w * 0.5, r.position.y + 26), 12, Art.INK, true, true, true)
				x -= 6])
	blocks.append([48, func(r: Rect2) -> void:
		art.box(Rect2(r.position, r.size - Vector2(0, 4)), UI_SECOND.darkened(0.15), 9)
		art.text("Reduce motion", r.position + Vector2(14, 26), 13, Art.INK, false, true)
		_ui_button(Rect2(r.end.x - 74, r.position.y + 7, 64, 28), "On" if reduce_motion else "Off", func() -> void:
			reduce_motion = not reduce_motion
			save_settings(), UI_BLUE if reduce_motion else UI_SECOND)])
	blocks.append([84, func(r: Rect2) -> void:
		art.box(Rect2(r.position, r.size - Vector2(0, 4)), UI_SECOND.darkened(0.15), 9)
		art.text("Targeting", r.position + Vector2(14, 26), 13, Art.INK, false, true)
		var w := (r.size.x - 28 - 12) / TARGET_MODES.size()
		for m in TARGET_MODES.size():
			var chosen := target_mode == m
			_ui_button(Rect2(r.position.x + 14 + m * (w + 6), r.position.y + 40, w, 30), TARGET_MODES[m], func() -> void:
				target_mode = m
				save_settings(), UI_BLUE if chosen else UI_SECOND)])
	return blocks


func _pause_panel() -> Rect2:
	return pause_panel_rect(scene == "battle")


# In battle the pause menu and its buttons sit inside the board frame, leaving the incoming-garbage
# icons above the board and the enemy attack name below it uncovered.
static func pause_panel_rect(in_battle: bool) -> Rect2:
	if in_battle:
		return Rect2(FIELD.position, FIELD.size - Vector2(0, PAUSE_BAR + 8))
	return Rect2(433, 112, 414, 590)


static func pause_bar_rect(in_battle: bool) -> Rect2:
	var panel := pause_panel_rect(in_battle)
	if in_battle:
		return Rect2(FIELD.position.x, FIELD.end.y - PAUSE_BAR, FIELD.size.x, PAUSE_BAR)
	return Rect2(panel.position.x, panel.end.y + 10, panel.size.x, PAUSE_BAR)


# Where the enemy attack callout is written under the board.
static func attack_name_rect() -> Rect2:
	return Rect2(FIELD.position.x - 40, ATTACK_NAME_Y - 16, FIELD.size.x + 80, 22)


# Builds the current tab's cards and the scroll range that keeps the last card flush with the bottom.
func _pause_layout() -> Dictionary:
	var panel := _pause_panel()
	var inner := Rect2(panel.position.x + 22, panel.position.y + 166, panel.size.x - 44, panel.size.y - 178)
	var blocks: Array = []
	match pause_tab:
		"spells":
			blocks = _ability_blocks(_viewed(), inner.size.x)
		"inventory":
			blocks = _inventory_blocks(_viewed(), inner.size.x)
		"stats":
			blocks = _stat_blocks(_viewed())
		"enemy":
			blocks = _enemy_blocks(inner.size.x)
		"controls":
			blocks = _control_blocks()
	var height := 0.0
	for block: Array in blocks:
		height += block[0] + PAUSE_GAP
	height = maxf(0.0, height - PAUSE_GAP)
	return {"inner": inner, "blocks": blocks, "height": height, "max_scroll": maxf(0.0, height - inner.size.y)}


func _scroll_pause(delta: float) -> void:
	pause_scroll = clampf(pause_scroll + delta, 0.0, _pause_layout().max_scroll)


# Garbage shows the sender's symbol; special kinds keep a short label when there is room.
func _garbage_mark(piece: Dictionary, rect: Rect2, fill: Color) -> void:
	var source: String = piece.get("source", "")
	var label: String = "" if piece.kind in ["normal", "chest", "bone"] else piece.kind.to_upper()
	if piece.has("fuse"):
		label = ("%s  %d" % [label, ceili(piece.fuse)]).strip_edges()
	if not Symbols.has(source):
		art.text(label if not label.is_empty() else "GARBAGE", rect.get_center() + Vector2(0, 4), 11, Art.INK, true, true)
		return
	var size := minf(minf(rect.size.x, rect.size.y) * 0.36, 20.0)
	var label_w := art.width_of(label, 10, true) if not label.is_empty() else 0.0
	if label_w > 0.0 and rect.size.x < size * 2.0 + label_w + 22.0:
		label_w = 0.0
	var width := size * 2.0 + (label_w + 8.0 if label_w > 0.0 else 0.0)
	var mark := Vector2(rect.get_center().x - width * 0.5 + size, rect.get_center().y)
	Symbols.draw(art.canvas, source, mark, size, Art.INK.lerp(fill, 0.12), fill)
	if label_w > 0.0:
		art.text(label, Vector2(mark.x + size + 8.0, mark.y + 4.0), 10, Art.INK, false, true)


func _draw_pause_content() -> void:
	pause_buttons.clear()
	pause_gear.clear()
	if not paused:
		return
	var layout := _pause_layout()
	var inner: Rect2 = layout.inner
	pause_scroll = clampf(pause_scroll, 0.0, layout.max_scroll)
	pause_view.draw_set_transform(-inner.position * render_scale, 0, Vector2.ONE * render_scale)
	art.canvas = pause_view
	var first := toolbar.size()
	var y := inner.position.y - pause_scroll
	for block: Array in layout.blocks:
		var rect := Rect2(inner.position.x, y, inner.size.x, block[0])
		if rect.end.y > inner.position.y and rect.position.y < inner.end.y:
			block[1].call(rect)
		y += block[0] + PAUSE_GAP
	art.canvas = self
	for entry: Array in toolbar.slice(first):
		var visible_rect: Rect2 = entry[0].intersection(inner)
		if visible_rect.has_area():
			pause_buttons.append([visible_rect, entry[1]])
	toolbar.resize(first)


func _draw_pause() -> void:
	var in_battle := scene == "battle"
	var panel := _pause_panel()
	var bar := pause_bar_rect(in_battle)
	if not in_battle:
		draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0.02, 0.02, 0.05, 0.72))
	else:
		art.box(FIELD, UI_PANEL, 14)
	art.box(panel, UI_PANEL, 14)
	var hero_index := _viewed()
	var hero: Dictionary = route.party[hero_index]
	var center := panel.get_center().x
	var title := _hero_name(hero_index)
	var hint := "  (Press Q to switch)" if not in_battle and route.party.size() > 1 else ""
	var title_w := art.width_of(title, 16, true) + art.width_of(hint, 11)
	var tx := center - (title_w + 26) * 0.5
	art.portrait(Rect2(tx, panel.position.y + 20, 20, 20), "frog-wizard" if hero_index == 0 else "warrior", title, Color.TRANSPARENT)
	art.text(title, Vector2(tx + 26, panel.position.y + 36), 16, Art.INK, false, true)
	if not hint.is_empty():
		art.text(hint, Vector2(tx + 26 + art.width_of(title, 16, true), panel.position.y + 36), 11, Art.MUTED)
	var hp := "%d / %d" % [hero.hp, hero.max_hp]
	var gold := str(route.gold)
	var row_y := panel.position.y + 68
	var hp_w := art.width_of(hp, 14, true) + 22
	var gold_w := art.width_of(gold, 14, true) + 22
	var start := center - (hp_w + gold_w + 25) * 0.5
	art.glyph("heart", Vector2(start + 7, row_y - 5), 7, Color("#ef4444"))
	art.text(hp, Vector2(start + 20, row_y), 14, Art.INK, false, true)
	art.line(Vector2(start + hp_w + 12, row_y - 13), Vector2(start + hp_w + 12, row_y + 3), UI_LINE, 1)
	var coin := Vector2(start + hp_w + 32, row_y - 5)
	draw_circle(coin, 7, UI_GOLD, true, -1, true)
	draw_circle(coin, 4, UI_GOLD.darkened(0.25), true, -1, true)
	art.text(gold, Vector2(coin.x + 13, row_y), 14, Art.INK, false, true)
	var tabs := _pause_tabs()
	var index := tabs.find(pause_tab)
	if index < 0:
		pause_tab = "spells"
		index = 0
	var visible := [tabs[posmod(index - 1, tabs.size())], pause_tab, tabs[posmod(index + 1, tabs.size())]]
	var icons := {"spells": "bolt" if hero_index == 0 else "sword", "inventory": "shield", "stats": "spark", "enemy": "stun", "controls": "counter"}
	for i in 3:
		var tab: String = visible[i]
		var rect := Rect2(center - 172 + i * 116, panel.position.y + 90, 112, 40)
		var active := tab == pause_tab
		var fill := UI_SECOND.darkened(0.25)
		if active:
			fill = {"enemy": Color("#dc2626"), "inventory": UI_PINK, "controls": UI_BLUE}.get(tab, UI_PRIMARY if hero_index == 0 else UI_ORANGE)
		elif rect.has_point(mouse_point):
			fill = UI_SECOND
		art.box(rect, fill, 8)
		var label: String = "Skills" if tab == "spells" and hero_index == 1 else PAUSE_LABELS[tab]
		var lw := art.width_of(label, 14, true) + 22
		var ink := Art.INK if active else Art.MUTED
		art.glyph(icons[tab], Vector2(rect.get_center().x - lw * 0.5 + 7, rect.get_center().y), 7, ink)
		art.text(label, Vector2(rect.get_center().x - lw * 0.5 + 22, rect.get_center().y + 5), 14, ink, false, true)
		toolbar.append([rect, func() -> void: pause_tab = tab; pause_scroll = 0.0])
	art.text("‹    Use ← → to switch tabs    ›", Vector2(center, panel.position.y + 152), 11, Art.MUTED, true)
	var layout := _pause_layout()
	var inner: Rect2 = layout.inner
	pause_scroll = clampf(pause_scroll, 0.0, layout.max_scroll)
	pause_view.position = render_origin + inner.position * render_scale
	pause_view.size = inner.size * render_scale
	pause_view.visible = true
	pause_view.queue_redraw()
	if pause_scroll > 0.0:
		art.text("▲", Vector2(panel.end.x - 11, inner.position.y + 10), 11, Art.MUTED, true)
	if pause_scroll < layout.max_scroll:
		art.text("▼  ↑↓ to scroll", Vector2(center, panel.end.y - 2), 11, Art.MUTED, true)
	art.box(bar, UI_PANEL, 12, UI_LINE)
	var w := (bar.size.x - 36) / 2.0
	_ui_button(Rect2(bar.position.x + 12, bar.position.y + 11, w, 30), "▶  Resume", func() -> void: paused = false, UI_PRIMARY)
	_ui_button(Rect2(bar.position.x + 24 + w, bar.position.y + 11, w, 30), "End Practice" if practice else "Save & Quit", _save_and_quit, UI_RED)
