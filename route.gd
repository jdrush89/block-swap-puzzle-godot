extends RefCounted

const Data = preload("res://catalog.gd")
const Battle = preload("res://battle.gd")
const SAVE := "user://route.save"
const WIDTH := 6
const COLUMNS := 25
const SERVICES := ["Shop", "Bonfire", "Blacksmith", "Shrine", "Event"]
const BANDS := [Vector2i(2, 5), Vector2i(5, 10), Vector2i(11, 15), Vector2i(16, 20)]

static var save_path := SAVE

var difficulty := 2
var seed_value := 0
var order := []
var columns := []
var column := 0
var lane := -1
var gold := 0
var party := []
var potions := 1
var attempts := 0
var rng := RandomNumberGenerator.new()
var encounters_used := {}


func _init(seed_number: int, mode: int) -> void:
	seed_value = seed_number
	difficulty = mode
	rng.seed = seed_value
	party = [Battle.character(0, mode)]
	order = [0, 1, 2, 3]
	for i in range(3, 0, -1):
		var j := rng.randi_range(0, i)
		var value: int = order[i]
		order[i] = order[j]
		order[j] = value
	for c in COLUMNS:
		var nodes := []
		if c == COLUMNS - 1:
			var boss: String = Data.BOSSES[order[3]]
			nodes.append({"lane": 2, "kind": "Boss", "region": order[3], "enemy": boss, "pack": Data.encounter(boss), "links": [], "offset": 0.0})
		else:
			var region: int = order[floori(c / float(WIDTH))]
			for i in rng.randi_range(2, 4):
				var kind := "Fight"
				if c == 2:
					kind = "Ally"
				elif c % WIDTH == 4 and i % 2 == 0:
					kind = "Elite"
				elif c > 2 and rng.randf() < 0.37:
					kind = SERVICES[rng.randi_range(0, SERVICES.size() - 1)]
				var pack := _encounter(c, region, kind)
				nodes.append({
					"lane": i, "region": region, "kind": kind, "offset": rng.randf_range(-32.0, 32.0),
					"enemy": pack[0] if not pack.is_empty() else "", "pack": pack, "links": [],
				})
		columns.append(nodes)
	for c in COLUMNS - 1:
		var following: Array = columns[c + 1]
		for node: Dictionary in columns[c]:
			if following.size() == 1:
				node.links.append(0)
			else:
				var nearest := clampi(roundi(node.lane * (following.size() - 1.0) / maxi(1, columns[c].size() - 1)), 0, following.size() - 1)
				node.links.append(nearest)
				var extra := nearest + (1 if nearest < following.size() - 1 else -1)
				if rng.randf() < 0.7:
					node.links.append(extra)


func _encounter(c: int, region: int, kind: String) -> Array:
	if c == 0:
		return [Data.STARTERS[region] if region != 0 or rng.randf() < 0.75 else "sprite"]
	if kind == "Elite":
		return [Data.ELITES[region][rng.randi_range(0, 1)]]
	if kind != "Fight":
		return []
	var band: Vector2i = BANDS[floori(c / float(WIDTH))]
	var pool := []
	for group: Array in Data.POOLS:
		pool.append_array(group)
	var fresh := []
	var repeated := []
	for i in pool.size():
		for j in range(i - 1, pool.size()):
			for k in range(j - 1, pool.size()) if j >= i else [j - 1]:
				var pack: Array = [pool[i]]
				if j >= i:
					pack.append(pool[j])
					if k >= j:
						pack.append(pool[k])
				var threat := 0
				var regional := false
				for id: String in pack:
					threat += Data.ENEMIES[id][2]
					regional = regional or id in Data.POOLS[region]
				if not regional or threat < band.x or threat > band.y:
					continue
				if encounters_used.has(pack):
					repeated.append(pack)
				else:
					fresh.append(pack)
	var choices := fresh if not fresh.is_empty() else repeated
	if choices.is_empty():
		return [Data.STARTERS[region]]
	var pack: Array = choices[rng.randi_range(0, choices.size() - 1)]
	encounters_used[pack] = true
	return pack


func available() -> Array:
	if column >= COLUMNS:
		return []
	if column == 0:
		return range(columns[0].size())
	return columns[column - 1][lane].links


func finish(index: int) -> void:
	lane = index
	column += 1
	attempts = 0


func award(experience: int) -> Array:
	var upgraded := []
	for i in party.size():
		var hero: Dictionary = party[i]
		hero.xp += experience
		while hero.xp >= floori(100.0 * pow(1.2, hero.level - 1)):
			hero.xp -= floori(100.0 * pow(1.2, hero.level - 1))
			hero.level += 1
			var growth := [1, 1, 1, 2, 1, 1] if i == 0 else [2, 2, 1, 1, 1, 1]
			for stat in growth.size():
				hero.stats[stat] += growth[stat]
			hero.max_hp += growth[0] * 5
			hero.hp = mini(hero.max_hp, hero.hp + growth[0] * 5)
			var slot: int = (hero.level - 2) % 6
			hero.elements[slot] += 1
			upgraded.append(i)
	return upgraded


func store() -> Error:
	if column >= COLUMNS:
		return erase_save()
	var file := FileAccess.open(save_path + ".tmp", FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_var({"version": 2, "difficulty": difficulty, "seed": seed_value, "column": column, "lane": lane, "gold": gold, "party": party, "potions": potions})
	var error := file.get_error()
	file.close()
	if error != OK:
		return error
	return DirAccess.rename_absolute(save_path + ".tmp", save_path)


static func erase_save() -> Error:
	return DirAccess.remove_absolute(save_path) if FileAccess.file_exists(save_path) else OK


static func restore() -> RefCounted:
	var file := FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		return null
	var saved: Variant = file.get_var(false)
	if not saved is Dictionary or saved.get("version") != 2 or not saved.get("party") is Array:
		return null
	for field in ["difficulty", "seed", "column", "lane", "gold", "potions"]:
		if not saved.get(field) is int:
			return null
	if saved.difficulty not in range(4) or saved.column not in range(COLUMNS):
		return null
	var route := new(saved.seed, saved.difficulty)
	if saved.column > 0 and saved.lane not in range(route.columns[saved.column - 1].size()):
		return null
	if saved.party.size() not in [1, 2]:
		return null
	for hero: Variant in saved.party:
		if not hero is Dictionary or not hero.get("gear") is Dictionary:
			return null
		for field in ["stats", "abilities", "elements", "upgrades"]:
			if not hero.get(field) is Array:
				return null
		if hero.stats.size() != 6 or hero.elements.size() != 6:
			return null
		for field in ["hp", "max_hp", "xp", "level", "defense", "power"]:
			if not hero.get(field) is int:
				return null
	route.column = saved.column
	route.lane = saved.lane
	route.gold = saved.gold
	route.party = saved.party
	route.potions = saved.potions
	return route
