extends RefCounted

const Board = preload("res://board.gd")
const Data = preload("res://catalog.gd")
const STEP := 1.0 / 60.0
const RISE_SPEED := 0.3 / 0.05 / 52.0

var rng := RandomNumberGenerator.new()
var board: Board
var enemies: Array = []
var party: Array
var active := 0
var difficulty: int
var target := 0
var result := ""
var message := ""
var message_time := 0.0
var time := 0.0
var cooldowns := [{}, {}]
var resources := [[0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0]]
var decay := [7.0, 7.0, 7.0, 7.0, 7.0, 7.0]
var effects := {}
var armor := 0
var switch_progress := 0.0
var switch_cooldown := 0.0
var pressure := 0.0
var status_tick := 3.0
var bind := 0
var bind_damage := 1
var webs := 0
var score := 0
var last_chain := 0
var chain_time := 0.0
var gold := 0
var xp := 0
var chests := 0
var raised := 0
var next_chest := 12


static func character(index: int, mode: int) -> Dictionary:
	var stats := [6, 1, 3, 10, 4, 5] if index == 0 else [8, 5, 2, 5, 3, 4]
	for i in stats.size():
		stats[i] = maxi(1, roundi(stats[i] * Data.PLAYER_SCALE[mode]))
	return {"hp": stats[0] * 5, "max_hp": stats[0] * 5, "stats": stats, "xp": 0, "level": 1, "elements": [3, 3, 3, 3, 3, 3], "abilities": [0, 1] if index == 0 else [0, 1, 2], "upgrades": [], "defense": 0, "power": 0, "gear": {}}


func _init(pack: Array, combat_party: Array, mode: int, seed_value: int, elite_scale := 1.0) -> void:
	rng.seed = seed_value
	party = combat_party
	difficulty = mode
	board = Board.new(rng)
	board.cleared.connect(_on_clear)
	board.hazardous_swap.connect(_on_hazard)
	board.garbage_removed.connect(_on_garbage_removed)
	board.row_raised.connect(_on_row)
	for id: String in pack:
		_spawn(id, maxi(1, floori(Data.ENEMIES[id][1] * elite_scale)))
		xp += Data.ENEMIES[id][3]
		gold += Data.ENEMIES[id][4]


func _spawn(id: String, hp := -1) -> void:
	var definition: Array = Data.ENEMIES[id]
	var health: int = hp if hp > 0 else definition[1]
	var enemy := {"id": id, "hp": health, "max_hp": health, "charge": 0.0, "strength": 0, "armor": 0, "armor_until": 0.0, "stun": 0.0, "hurt": 0.0, "revived": false, "summoned": 0, "matches": 0, "barrier": [], "bonus": 0, "burn": 0.0}
	_choose_attack(enemy)
	enemies.append(enemy)


func _choose_attack(enemy: Dictionary, different := false) -> void:
	var attacks: Array = Data.ENEMIES[enemy.id][6]
	if different and attacks.size() > 1:
		attacks = attacks.filter(func(move: Array) -> bool: return move != enemy.attack)
	enemy.attack = attacks[rng.randi_range(0, attacks.size() - 1)]
	enemy.charge = 0.0
	enemy.marker = rng.randi_range(0, 6) if enemy.attack[2] == "feather" else rng.randi_range(0, 5)
	enemy.dodged = false


func living() -> Array:
	return enemies.filter(func(enemy: Dictionary) -> bool: return enemy.hp > 0)


func pick_target(index: int) -> void:
	var alive := living()
	if not alive.is_empty():
		target = posmod(index, alive.size())


func _tell(text: String) -> void:
	message = text
	message_time = 2.4


func _status(name: String, duration: float) -> void:
	effects[name] = time + duration


func has_effect(name: String) -> bool:
	return effects.get(name, 0.0) > time


func _debuff(name: String, duration: float) -> void:
	if not has_effect("Cleanse"):
		_status(name, duration)


func _on_hazard(kind: String) -> void:
	match kind:
		"egg":
			_spawn("spiderling")
			_tell("An egg hatched!")
		"bomb":
			_player_damage(5, true)
			_tell("A bomb exploded!")
		"curse":
			_player_damage(1, true)


func _on_garbage_removed(kind: String) -> void:
	if kind == "chest":
		chests += 1
		_tell("Treasure found")


func _on_row() -> void:
	raised += 1
	if raised >= next_chest:
		board.add_garbage(2, 2, "chest")
		next_chest += 12


func _on_clear(groups: Array, counts: Array, depth: int) -> void:
	var total := 0
	for group: Dictionary in groups:
		total += group.cells.size()
	score += total * 10
	last_chain = depth
	chain_time = 1.4
	for i in 6:
		if counts[i] < 3:
			continue
		var gain: int = counts[i] * depth if depth > 1 else (1 if total == 3 else counts[i])
		var cap: int = maxi(2, 20 + (party[0].stats[3] - 10) * 2) if active == 0 else (7 if has_effect("Energize") else 6)
		resources[active][i] = mini(cap, resources[active][i] + gain + floori(party[active].stats[3] / 15.0))
		if active == 1:
			decay[i] = 7.0
	if counts[1] >= 3:
		effects.erase("Burning")
		effects.erase("Searing burn")
		if active == 0 and party[0].upgrades.has(2) and has_effect("Cleanse"):
			_heal(counts[1])
	if counts[4] >= 3 and has_effect("Leaf Shield"):
		effects["Leaf Shield"] += party[0].elements[4]
	bind = maxi(0, bind - groups.size())
	webs = maxi(0, webs - groups.size())
	for enemy: Dictionary in living():
		if enemy.id == "shaman":
			enemy.matches += groups.size()
			while enemy.matches >= 3:
				enemy.matches -= 3
				board.add_garbage(8, 1)
		if enemy.id == "bull" and counts[0] >= 3 and enemy.attack[2] == "bull_charge" and enemy.charge >= enemy.attack[1] - 2:
			enemy.dodged = true
		if not enemy.barrier.is_empty():
			for i in 6:
				if counts[i] >= 3:
					enemy.barrier.erase(i)
		if counts[0] >= 3 and enemy.burn > time:
			enemy.burn += 3.0
	if has_effect("Fire Storm"):
		var amount: int = counts[0] + (counts[4] if party[0].upgrades.has(4) else 0)
		for enemy: Dictionary in living():
			strike(enemy, amount, 0)
	if counts[3] >= 3 and has_effect("Lightning Ball"):
		var alive := living()
		if not alive.is_empty():
			if party[0].upgrades.has(3):
				for enemy: Dictionary in alive:
					strike(enemy, 3, 3)
			else:
				strike(alive[rng.randi_range(0, alive.size() - 1)], 2, 3)
			var hits: int = effects.get("Lightning hits", 0) + 1
			effects["Lightning hits"] = hits
			if hits >= (3 if party[0].upgrades.has(3) else 2):
				effects.erase("Lightning Ball")


func _heal(amount: int) -> void:
	var hero: Dictionary = party[active]
	hero.hp = mini(hero.max_hp, hero.hp + amount)


func _player_damage(amount: int, magic := false, attacker := {}) -> void:
	if amount <= 0 or not result.is_empty():
		return
	var hero: Dictionary = party[active]
	if not magic:
		if not attacker.is_empty() and rng.randf() * 100.0 < hero.stats[2] / 3.0:
			_tell("Dodged!")
			return
		var protection: int = hero.defense + (armor if active == 0 and has_effect("Leaf Shield") else 0)
		if active == 1:
			protection += resources[1][1]
			resources[1][1] = maxi(0, resources[1][1] - amount)
		amount = maxi(0, amount - protection)
	if switch_progress > 0:
		amount = ceili(amount * 1.5)
	hero.hp = maxi(0, hero.hp - amount)
	if hero.hp <= 0:
		result = "defeat"
		return
	if not magic and not attacker.is_empty():
		if active == 1 and resources[1][4] > 0:
			strike(attacker, resources[1][4] + (resources[1][2] if has_effect("Riposte") else 0))
			resources[1][4] = 0
		elif active == 0 and (has_effect("Brambles") or (has_effect("Leaf Shield") and hero.upgrades.has(1))):
			strike(attacker, 2, 2)


func strike(enemy: Dictionary, amount: int, element := -1) -> void:
	if enemy.hp <= 0 or amount <= 0:
		return
	if element == 0 and enemy.id in ["fire_lizard", "dragon"]:
		amount = floori(amount * 0.5)
	if element in enemy.barrier:
		return
	if enemy.armor_until > time:
		amount = maxi(0, amount - enemy.armor)
	if amount == 0:
		return
	var before: int = enemy.hp
	enemy.hp = maxi(0, enemy.hp - amount)
	enemy.hurt = time + 0.35
	match enemy.id:
		"hyena":
			enemy.charge = 0.0
		"magma_snake":
			_debuff("Burning", 18.0)
		"slime", "slime_jr":
			var threshold := 20 if enemy.id == "slime" else 10
			if before > threshold and enemy.hp > 0 and enemy.hp <= threshold:
				var child := "slime_jr" if enemy.id == "slime" else "baby_slime"
				_spawn(child, enemy.hp)
				_spawn(child, enemy.hp)
				enemy.hp = 0
				_tell("The slime split!")
		"spider_wolf":
			while enemy.hp > 0 and enemy.max_hp - enemy.hp >= 40 * (enemy.summoned + 1) and enemy.summoned < 2:
				enemy.summoned += 1
				_spawn("wolf")
		"phoenix":
			if enemy.hp == 0 and not enemy.revived:
				enemy.revived = true
				enemy.hp = ceili(enemy.max_hp / 2.0)
				enemy.strength += 4
				_choose_attack(enemy)
				_tell("Phoenix rises from the ashes!")
		"dragon":
			if enemy.hp == 0:
				_spawn("bone_dragon")
				gold += Data.ENEMIES.bone_dragon[4]
				xp += Data.ENEMIES.bone_dragon[3]
				_tell("The Bone Dragon rises!")
		"vulture":
			if enemy.hp == 0:
				for other: Dictionary in living():
					if other.id == "vulture":
						other.strength += 1
						other.hp = mini(other.max_hp, other.hp + 3)
	pick_target(target)


func _garbage(kind := "normal", rows := 0) -> void:
	board.add_garbage(8 if rows > 0 else 4, maxi(1, rows), kind)


func _attack(enemy: Dictionary) -> void:
	var attack: Array = enemy.attack
	var damage: int = attack[3] if attack.size() > 3 else 0
	var parameter: int = attack[4] if attack.size() > 4 else 0
	var magic := false
	var hits := damage > 0
	_tell("%s  /  %s" % [Data.ENEMIES[enemy.id][0], attack[0]])
	match attack[2]:
		"damage":
			pass
		"magic":
			magic = true
		"magic_garbage":
			magic = true
			_garbage("normal", parameter)
		"garbage":
			_garbage("normal", parameter)
		"leech":
			enemy.hp = mini(enemy.max_hp, enemy.hp + 1)
		"poison_drop":
			board.add_garbage(3, 1, "poison")
		"curl":
			_garbage()
			enemy.armor = 3
			enemy.armor_until = time + 20
		"boulder":
			_garbage("tough", 2)
		"stomp":
			_garbage("normal", 1)
		"giant_stomp":
			hits = not board.top_occupied()
			if hits:
				board.rise = 0.0
				_status("Crushed", 2.0)
			else:
				strike(enemy, 5)
		"curse":
			board.mark_cells("curse", 3)
		"bomb":
			board.mark_cells("bomb", 1)
		"confusion":
			board.add_garbage(3, 1, "confusion")
		"goop":
			board.mark_cells("goop", 2)
		"ooze":
			board.add_garbage(3, 1, "slime")
		"summon":
			if living().filter(func(other: Dictionary) -> bool: return other.id == "goblin_jr").size() < 4:
				_spawn("goblin_jr")
		"ignite":
			board.mark_color("ignite", [0])
		"garbage_burn":
			if not board.garbage.is_empty():
				_debuff("Garbage burn", 60.0)
		"fire_breathe":
			for i in rng.randi_range(1, 3):
				_garbage("fire", 1)
		"blight":
			board.mark_color("ignite", [0, 5])
		"graveyard":
			board.pending_hazards.append(board.replace_bottom_with_bone)
		"egg":
			board.add_garbage(2, 2, "egg")
		"web":
			board.mark_cells("web", 3)
			if party.size() == 2 and party[1 - active].hp > 0:
				_switch()
			else:
				webs = 3
		"venom":
			_debuff("Venom", 60.0)
		"block_sun":
			var largest := 0
			var chosen := 0
			for color in 6:
				var count := _count_color(color)
				if count > largest:
					largest = count
					chosen = color
			if largest > 0:
				board.mark_color("sand", [chosen])
		"pinch":
			hits = board.cursor.x < 3 or board.cursor.x >= Board.COLS - 3
		"barrier":
			enemy.barrier = [enemy.marker, (enemy.marker + 2) % 6]
		"elemental_blast":
			damage = _count_color(enemy.marker)
			hits = damage > 0
			magic = true
		"tail":
			_garbage("normal", rng.randi_range(3, 4))
		"chomp":
			hits = board.top_occupied(3)
		"trick":
			_garbage("trick", 1)
		"grow":
			enemy.strength += 1
		"chase":
			_garbage("normal", 1)
			_status("Haste", 12.0)
		"swipe":
			hits = not board.top_occupied(3)
		"sand_spit":
			_garbage("sand", maxi(1, parameter))
		"bind":
			hits = false
			if not has_effect("Cleanse"):
				bind = maxi(1, parameter)
				bind_damage = damage
			if enemy.id == "magma_snake":
				_garbage("normal", 1)
		"feather":
			hits = absi(board.cursor.x - enemy.marker) <= 1
		"sun_charge":
			enemy.bonus = 5
		"bull_charge":
			hits = not enemy.dodged
			if hits:
				_debuff("Searing burn", 3600.0)
		"flutter":
			board.add_garbage(1, 3)
		"pixie":
			_status("Haste", 15.0)
		"burn":
			_debuff("Burning", 3600.0 if enemy.id == "fire_ant" else 18.0)
		"pincer":
			hits = not board.destroy_top_color(2)
		_:
			push_error("Missing enemy attack: %s" % attack[2])
	if hits:
		_player_damage(damage + enemy.strength + enemy.bonus, magic, enemy)
		enemy.bonus = 0
	if enemy.hp > 0:
		_choose_attack(enemy, attack[2] in ["garbage_burn", "bull_charge", "block_sun", "pinch", "sun_charge"])


func _count_color(color: int) -> int:
	var count := 0
	for y in Board.PLAYABLE:
		for block: Variant in board.grid[y]:
			if block != null and block.get("color", -1) == color and block.get("mark") != "sand" and not block.has("claimed"):
				count += 1
	return count


func _switch() -> void:
	active = 1 - active
	switch_cooldown = maxf(2.0, 15.0 * (1.0 - party[active].stats[4] / 100.0))
	switch_progress = 0.0
	_tell("Wizard ready" if active == 0 else "Warrior ready")


func can_cast(slot: int) -> bool:
	var hero: Dictionary = party[active]
	if slot < 0 or slot >= hero.abilities.size() or webs > 0 or not result.is_empty():
		return false
	var id: int = hero.abilities[slot]
	if cooldowns[active].get(id, 0.0) > time:
		return false
	var options := Data.WIZARD if active == 0 else Data.WARRIOR
	for color: int in options[id][2]:
		if resources[active][color] < options[id][2][color] + (1 if has_effect("Venom") else 0):
			return false
	return not living().is_empty()


func cast(slot: int) -> bool:
	if not can_cast(slot):
		return false
	var hero: Dictionary = party[active]
	var id: int = hero.abilities[slot]
	var options := Data.WIZARD if active == 0 else Data.WARRIOR
	var move: Array = options[id]
	var alive := living()
	var enemy: Dictionary = alive[target]
	var upgraded: bool = hero.upgrades.has(id)
	var water: int = resources[0][1]
	for color: int in move[2]:
		resources[active][color] -= move[2][color] + (1 if has_effect("Venom") else 0)
	cooldowns[active][id] = time + move[1] * (1.0 - minf(hero.stats[4] + (resources[1][3] if active == 1 else 0), 75) / 100.0)
	for other: Dictionary in alive:
		if other.id == "blob":
			other.strength += 1
	if active == 0:
		match id:
			0:
				strike(enemy, (5 if upgraded else hero.elements[0]) + hero.power, 0)
				if upgraded and rng.randf() < 0.5:
					enemy.burn = time + 15.0
			1:
				armor = hero.elements[2]
				_status("Leaf Shield", 7.0 * hero.elements[4])
			2:
				for effect: String in ["Burning", "Searing burn", "Garbage burn", "Venom"]:
					effects.erase(effect)
				bind = 0
				_status("Cleanse", 22.0 + hero.elements[1])
			3:
				for other: Dictionary in alive:
					strike(other, hero.elements[3] + hero.power, 3)
				_status("Lightning Ball", 10.0)
				effects["Lightning hits"] = 0
			4:
				_status("Fire Storm", 8.0 + hero.elements[0])
			5:
				if upgraded:
					for block: Variant in board.grid[board.cursor.y]:
						if block != null and block.has("color") and not block.has("claimed"):
							resources[0][block.color] += 2
				board.erase_row()
			6:
				_status("Slow", 30.0)
			7:
				for color in 6:
					alive = living()
					if not alive.is_empty():
						strike(alive[rng.randi_range(0, alive.size() - 1)], 1 + floori(hero.elements[color] / 2.0) + (1 if upgraded else 0), color)
			8:
				_status("Brambles", 25.0)
			9:
				for other: Dictionary in alive:
					strike(other, hero.elements[1] + hero.power, 1)
				for y in Board.PLAYABLE:
					for block: Variant in board.grid[y]:
						if block != null and block.has("color") and not block.has("claimed") and rng.randf() < 0.15:
							block.color = 1
			10:
				resources[0][1] = 0
				strike(enemy, hero.elements[1] + water + hero.power, 1)
			11:
				for i in maxi(1, floori(_count_color(5) / (3.0 if upgraded else 5.0))):
					alive = living()
					if not alive.is_empty():
						strike(alive[rng.randi_range(0, alive.size() - 1)], 1 + hero.power, 5)
	else:
		var meters: Array = resources[1]
		if id < 4:
			var damage: int = [2, 1, 1, 2][id] + hero.power + (1 if upgraded else 0)
			damage += meters[2] * (2 if id == 0 else 1)
			if id == 3:
				damage += meters[1] + hero.defense
			else:
				meters[2] = 0
			var targets := alive if id == 2 else [enemy]
			for other: Dictionary in targets:
				var crit: bool = rng.randf() < meters[0] * (0.15 if id == 2 else 0.05)
				strike(other, damage * (2 if crit else 1))
				if rng.randf() < meters[5] * (0.18 if id == 1 else 0.06):
					other.stun = time + 3.0
			meters[0] = 0
			meters[5] = 0
			if id == 2:
				_player_damage(2, true)
		else:
			_status(move[0], 20.0 if id == 6 else 60.0)
	_tell(move[0])
	_check_victory()
	return true


func swap() -> bool:
	if not result.is_empty():
		return false
	var spines := false
	for enemy: Dictionary in living():
		if enemy.id == "crab":
			for x in [board.cursor.x, board.cursor.x + 1]:
				if board.cell(Vector2i(x, board.cursor.y)) == null:
					continue
				var covered := false
				for y in board.cursor.y:
					if board.grid[y][x] != null:
						covered = true
						break
				spines = spines or not covered
	if not board.swap():
		return false
	if spines:
		_player_damage(2, true)
	return true


func _check_victory() -> void:
	if result.is_empty() and living().is_empty():
		result = "victory"


func advance(fast: bool, switching: bool) -> void:
	if not result.is_empty():
		return
	time += STEP
	message_time = maxf(0.0, message_time - STEP)
	chain_time = maxf(0.0, chain_time - STEP)
	switch_cooldown = maxf(0.0, switch_cooldown - STEP)
	if switching and party.size() == 2 and party[1 - active].hp > 0 and switch_cooldown <= 0.0:
		switch_progress += STEP
		if switch_progress >= maxf(1.0, 5.0 - 0.2 * party[active].stats[4]):
			_switch()
	else:
		switch_progress = 0.0
	if not has_effect("Energize"):
		for i in 6:
			decay[i] -= STEP
			if decay[i] <= 0.0:
				resources[1][i] = maxi(0, resources[1][i] - 1)
				decay[i] += 7.0
	var speed: float = Data.SPEED_SCALE[difficulty] * (0.5 if has_effect("Slow") else 1.0)
	var rise_speed := RISE_SPEED * speed * (9.6 if fast else 1.0) * (1.6 if has_effect("Haste") else 1.0)
	if has_effect("Crushed"):
		rise_speed = 0.0
	if has_effect("Barricade"):
		board.rise = maxf(0.0, board.rise - STEP * RISE_SPEED)
		rise_speed = 0.0
	board.minimum = 4 if not has_effect("Cleanse") and board.garbage.values().any(func(piece: Dictionary) -> bool: return piece.kind == "confusion") else 3
	board.advance(STEP, rise_speed)
	_check_victory()
	if not result.is_empty():
		return
	if (board.top_occupied() or board.overflow) and not board.busy() and not has_effect("Barricade"):
		pressure += STEP
		if pressure >= 0.5:
			pressure -= 0.5
			_player_damage(1, true)
	else:
		pressure = 0.0
	status_tick -= STEP
	if status_tick <= 0.0:
		status_tick += 3.0
		if not has_effect("Cleanse"):
			var poison := board.garbage.values().any(func(piece: Dictionary) -> bool: return piece.kind == "poison")
			var burning := has_effect("Burning") or has_effect("Searing burn") or (has_effect("Garbage burn") and not board.garbage.is_empty())
			var fire := board.garbage.values().any(func(piece: Dictionary) -> bool: return piece.kind in ["fire", "confusion"])
			_player_damage((1 if poison else 0) + (1 if burning or fire else 0) + (bind_damage if bind > 0 else 0) + board.mark_count("ignite"), true)
		for enemy: Dictionary in living():
			if enemy.burn > time:
				strike(enemy, 1, -1)
	for enemy: Dictionary in living():
		if not result.is_empty():
			break
		if enemy.hp > 0 and enemy.stun <= time:
			enemy.charge += STEP * speed
			if enemy.charge + 0.00001 >= enemy.attack[1]:
				_attack(enemy)
	_check_victory()
