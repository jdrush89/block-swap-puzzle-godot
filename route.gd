extends RefCounted

const Data = preload("res://catalog.gd")
const Battle = preload("res://battle.gd")
const SAVE := "user://route.save"
const WIDTH := 6
const COLUMNS := 25
const SERVICES := ["Shop", "Bonfire", "Blacksmith", "Shrine", "Event"]
const LOCK_CHANCE := 0.35
const BRANCH_CHANCE := 0.5
# Map fights: a chart group in its listed size ("Fishcrow ×3") counts as GROUP_WEIGHT ordinary packs.
# Any other pack holding a group enemy (a lone Fishcrow, a pair, or mixed with others) is only allowed
# in STRAY_CHANCE of fights, so the listed size is by far the most common way to meet the group.
const GROUP_WEIGHT := 3.0
const STRAY_CHANCE := 0.05
const BANDS := [Vector2i(2, 5), Vector2i(5, 10), Vector2i(11, 15), Vector2i(16, 20)]

static var save_path := SAVE

const SAVE_VERSION := 5 # 4: five difficulty tiers (v3 indices shift up by one); 5: XP curve starts at 20
var difficulty := Data.DEFAULT_DIFFICULTY
var seed_value := 0
var order := []
var columns := []
var column := 0
var lane := -1
var gold := 0
var party := []
var potions: Array = []
var potion_chance := 0.4
var shrines: Array = []
var events: Array = []
var defeated: Array = []
# Every equipment id offered as a battle reward this run; repeats are rolled at REPEAT_WEIGHT.
var offered: Array = []
# A won fight's unresolved victory screen (summary, reward steps, XP bars), saved so quitting keeps it.
var pending: Dictionary = {}
var attempts := 0
var rng := RandomNumberGenerator.new()
var encounters_used := {}
# First column of the guaranteed 3-column locked stretch.
var locked_from := -1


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
	var locked := 0
	for c in COLUMNS - 1:
		# Locked stretches add no branches, so a node's single path continues for a few columns.
		if locked > 0:
			locked -= 1
		elif c >= 1 and rng.randf() < LOCK_CHANCE:
			locked = rng.randi_range(2, 3)
			if locked == 3 and locked_from < 0 and c <= COLUMNS - 4:
				locked_from = c
		# Every map gets at least one 3-column stretch: force it into the last three linked columns.
		if c == COLUMNS - 4 and locked_from < 0:
			locked = 3
			locked_from = c
		_link(c, locked > 0)
	_separate_services()


# Services that shouldn't follow themselves: a Shop never leads straight into another Shop, nor a
# Blacksmith into a Blacksmith or a Shrine into a Shrine. Repeats are re-rolled to a kind none of
# the node's neighbours have. A separate generator keeps links, fights and saved runs' paths intact.
const NO_REPEAT := ["Shop", "Blacksmith", "Shrine"]


func _separate_services() -> void:
	var picker := RandomNumberGenerator.new()
	picker.seed = hash([seed_value, "services"])
	for c in COLUMNS - 1:
		for j in columns[c + 1].size():
			var child: Dictionary = columns[c + 1][j]
			if child.kind not in NO_REPEAT:
				continue
			var near := []
			for parent: Dictionary in columns[c]:
				if j in parent.links:
					near.append(parent.kind)
			if child.kind not in near:
				continue
			if c + 2 < COLUMNS:
				for k: int in child.links:
					near.append(columns[c + 2][k].kind)
			var options := SERVICES.filter(func(kind: String) -> bool: return kind not in NO_REPEAT or kind not in near)
			child.kind = options[picker.randi_range(0, options.size() - 1)]


# Linked pairs of the same no-repeat service, as [column, index, next index]; empty on a good map.
func repeated_services() -> Array:
	var found := []
	for c in COLUMNS - 1:
		for i in columns[c].size():
			var kind: String = columns[c][i].kind
			for j: int in columns[c][i].links:
				if kind in NO_REPEAT and columns[c + 1][j].kind == kind:
					found.append([c, i, j])
	return found


# Each node links to its nearest node in the next column; a node nothing reaches gets a link from
# the first node reaching the next reached node below it, so the top node always keeps a single
# link and a locked stretch is a single path along it. Outside locked stretches some nodes branch
# to a neighbouring node as well. Links never cross.
func _link(c: int, locked: bool) -> void:
	var here: Array = columns[c]
	var following: Array = columns[c + 1]
	var reached := {}
	for i in here.size():
		var target := _nearest(i, here.size(), following.size())
		here[i].links.append(target)
		if not reached.has(target):
			reached[target] = i
	for j in range(following.size() - 1, -1, -1):
		if not reached.has(j):
			var below := j + 1
			while not reached.has(below):
				below += 1
			var source: Dictionary = here[reached[below]]
			source.links.append(j)
			source.links.sort()
	if locked:
		return
	for i in here.size():
		if here[i].links.size() > 1 or rng.randf() >= BRANCH_CHANCE:
			continue
		var step := -1 if rng.randf() < 0.5 else 1
		for target: int in [here[i].links[0] + step, here[i].links[0] - step]:
			if target >= 0 and target < following.size() and not _crosses(here, i, target):
				here[i].links.append(target)
				here[i].links.sort()
				break


static func _nearest(index: int, count: int, other: int) -> int:
	if count <= 1 or other <= 1:
		return 0 if other <= 1 else clampi(index, 0, other - 1)
	return clampi(roundi(index * (other - 1.0) / (count - 1.0)), 0, other - 1)


static func _crosses(here: Array, source: int, target: int) -> bool:
	for k in here.size():
		for l: int in here[k].links:
			if (k < source and l > target) or (k > source and l < target):
				return true
	return false


func _encounter(c: int, region: int, kind: String) -> Array:
	if c == 0:
		return Data.encounter(Data.STARTERS[region] if region != 0 or rng.randf() < 0.75 else "sprite")
	if kind == "Elite":
		return [Data.ELITES[region][rng.randi_range(0, 1)]]
	if kind != "Fight":
		return []
	var band: Vector2i = BANDS[floori(c / float(WIDTH))]
	var pool := []
	for group: Array in Data.POOLS:
		pool.append_array(group)
	var candidates := []
	for i in pool.size():
		for j in range(i - 1, pool.size()):
			for k in range(j - 1, pool.size()) if j >= i else [j - 1]:
				var pack: Array = [pool[i]]
				if j >= i:
					pack.append(pool[j])
					if k >= j:
						pack.append(pool[k])
				var threat := 0.0
				var regional := false
				for id: String in pack:
					threat += Data.difficulty(id)
					regional = regional or id in Data.POOLS[region]
				if not regional or threat < band.x - 0.01 or threat > band.y + 0.01:
					continue
				# Group enemies stay in their own region rather than joining other regions' mixed packs.
				if pack.any(func(id: String) -> bool: return Data.PACKS.has(id) and not id in Data.POOLS[region]):
					continue
				# Odd-sized groups ("a lone Crystal Bat") only appear in stages where their listed group would fit.
				if stray_groups(pack).any(func(id: String) -> bool: return Data.ENEMIES[id][2] < band.x or Data.ENEMIES[id][2] > band.y):
					continue
				candidates.append(pack)
	if candidates.is_empty():
		return [Data.STARTERS[region]]
	if rng.randf() >= STRAY_CHANCE:
		var kept := candidates.filter(func(pack: Array) -> bool: return stray_groups(pack).is_empty())
		if not kept.is_empty():
			candidates = kept
	var choices := candidates.filter(func(pack: Array) -> bool: return not encounters_used.has(pack))
	if choices.is_empty():
		choices = candidates
	var weights := []
	var total := 0.0
	for pack: Array in choices:
		var weight := pack_weight(pack)
		weights.append(weight)
		total += weight
	var roll := rng.randf() * total
	for i in choices.size():
		roll -= weights[i]
		if roll < 0.0 or i == choices.size() - 1:
			encounters_used[choices[i]] = true
			return choices[i]
	return choices[0]


# Group enemies in a pack that is not their listed group ("Fishcrow" in a lone Fishcrow or a mixed pack).
static func stray_groups(pack: Array) -> Array:
	var ids := []
	for id: String in pack:
		if Data.PACKS.has(id) and pack != Data.encounter(id) and not id in ids:
			ids.append(id)
	return ids


static func pack_weight(pack: Array) -> float:
	for id: String in Data.PACKS:
		if pack == Data.encounter(id):
			return GROUP_WEIGHT
	return 1.0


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


# XP from level n to n+1: 20, rising 20% per level, rounded to the nearest point (20, 24, 29, 35, 41, 50...).
static func xp_needed(level: int) -> int:
	return roundi(20.0 * pow(1.2, level - 1))


# The curve before save version 5, used only to migrate old saves.
static func old_xp_needed(level: int) -> int:
	return floori(100.0 * pow(1.2, level - 1))


# Keeps the hero's level and the same fraction of the way to the next one.
static func migrate_xp(level: int, xp: int) -> int:
	var fraction := clampf(float(xp) / old_xp_needed(level), 0.0, 1.0)
	return mini(floori(fraction * xp_needed(level)), xp_needed(level) - 1)


func award(experience: int) -> Array:
	var levels := []
	for i in party.size():
		var hero: Dictionary = party[i]
		hero.xp += floori(experience * (1.0 + Battle.gear_value(hero, "exp_bonus") / 100.0))
		while hero.xp >= xp_needed(hero.level):
			hero.xp -= xp_needed(hero.level)
			hero.level += 1
			var growth: Array = Data.WIZARD_GROWTH if i == 0 else Data.WARRIOR_GROWTH
			for stat in growth.size():
				hero.stats[stat] += growth[stat]
			Battle.refresh(hero)
			levels.append({"hero": i, "level": hero.level})
	return levels


func choose_level_color(hero_index: int, color: int) -> void:
	var hero: Dictionary = party[hero_index]
	hero.elements[color] += 1
	if hero_index == 1:
		hero.max_meters[color] += 1


func learn_options(hero_index: int) -> Array:
	var known := []
	for id: String in party[hero_index].abilities:
		known.append(id.trim_suffix("-2"))
	var pool: Array = (Data.LEARNABLE_SPELLS if hero_index == 0 else Data.LEARNABLE_SKILLS).filter(func(id: String) -> bool: return not known.has(id))
	var options := []
	while not pool.is_empty() and options.size() < 3:
		options.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	return options


func learn(hero_index: int, id: String) -> void:
	if not party[hero_index].abilities.has(id):
		party[hero_index].abilities.append(id)


func upgrade_options(hero_index: int) -> Array:
	var list := []
	for id: String in party[hero_index].abilities:
		var next: String = (Data.SPELLS[id][2] if hero_index == 0 else Data.SKILLS[id][2])
		if next != "":
			list.append(id)
	return list


func upgrade(hero_index: int, id: String) -> bool:
	var list: Array = party[hero_index].abilities
	var index := list.find(id)
	if index < 0:
		return false
	var next: String = Data.SPELLS[id][2] if hero_index == 0 else Data.SKILLS[id][2]
	if next == "":
		return false
	list[index] = next
	return true


func shrine_bonus() -> Array:
	var bonus := [0, 0, 0, 0, 0, 0]
	for entry: Dictionary in shrines:
		for i in 6:
			bonus[i] += Data.SHRINES[entry.type][3][i]
	return bonus


func luck() -> int:
	return Battle.total_stat(party[0], 5, shrine_bonus())


# After each victory, shrine and event effects count down one fight.
func tick_effects() -> void:
	for list: Array in [shrines, events]:
		for entry: Dictionary in list:
			entry.fights -= 1
		var kept := list.filter(func(entry: Dictionary) -> bool: return entry.fights > 0)
		list.assign(kept)


func roll_rarity(enemy_difficulty: int) -> String:
	var base := float(luck() + enemy_difficulty)
	var roll := rng.randf() * 100.0
	if roll < base / 4.0:
		return "heroic"
	if roll < base / 2.0:
		return "rare"
	if roll < base:
		return "uncommon"
	return "common"


func _equipment_pool(rarity: String, exclude: Array) -> Array:
	var pool := []
	for id: String in Data.EQUIPMENT:
		var definition: Dictionary = Data.EQUIPMENT[id]
		if definition.rarity != rarity or definition.price <= 0 or exclude.has(id):
			continue
		if definition.only == "warrior" and party.size() < 2:
			continue
		pool.append(id)
	return pool


# Items already offered as rewards keep a small chance, so a thin pool can still repeat one.
const REPEAT_WEIGHT := 0.1


func item_weight(id: String) -> float:
	return REPEAT_WEIGHT if offered.has(id) else 1.0


func _weighted_pick(pool: Array) -> String:
	var total := 0.0
	for id: String in pool:
		total += item_weight(id)
	var roll := rng.randf() * total
	for id: String in pool:
		roll -= item_weight(id)
		if roll < 0.0:
			return id
	return pool.back()


func _pick_equipment(rarity: String, exclude: Array) -> String:
	var index: int = Data.RARITIES.find(rarity)
	while index >= 0:
		var pool := _equipment_pool(Data.RARITIES[index], exclude)
		if not pool.is_empty():
			return _weighted_pick(pool)
		index -= 1
	return ""


# Three distinct reward choices; each is remembered as offered for the rest of the run.
func roll_equipment(enemy_difficulty: int) -> Array:
	var picks := []
	for i in 3:
		var id := _pick_equipment(roll_rarity(enemy_difficulty), picks)
		if id != "":
			picks.append(id)
	for id: String in picks:
		if not offered.has(id):
			offered.append(id)
	return picks


func roll_potion(enemy_difficulty: int) -> String:
	if rng.randf() >= potion_chance:
		potion_chance = minf(1.0, potion_chance + 0.1)
		return ""
	potion_chance = maxf(0.1, potion_chance - 0.1)
	var rarity := roll_rarity(enemy_difficulty)
	var pool := []
	for id: String in Data.POTIONS:
		if Data.POTIONS[id][1] == rarity:
			pool.append(id)
	return pool[rng.randi_range(0, pool.size() - 1)]


func shop_stock() -> Array:
	var stock := []
	for rarity: String in ["common", "common", "common", "uncommon", "rare"]:
		var pool := _equipment_pool(rarity, stock)
		if not pool.is_empty():
			stock.append(_weighted_pick(pool))
	var commons := []
	for id: String in Data.POTIONS:
		if Data.POTIONS[id][1] == "common":
			commons.append(id)
	stock.append(commons[rng.randi_range(0, commons.size() - 1)])
	return stock


func add_potion(id: String) -> bool:
	if potions.size() >= Data.MAX_POTIONS:
		return false
	potions.append(id)
	return true


func discard_potion(slot: int) -> bool:
	if slot < 0 or slot >= potions.size():
		return false
	potions.remove_at(slot)
	return true


# Heroes who can drink a health potion outside battle: alive and hurt.
func can_drink(hero_index: int) -> bool:
	var hero: Dictionary = party[hero_index]
	return hero.hp > 0 and hero.hp < hero.max_hp


# Drinks a health potion between fights, healing like it does in battle (including gear that heals on
# potion use). Returns the HP restored, or -1 when it can't be drunk.
func drink_potion(slot: int, hero_index: int) -> int:
	if slot < 0 or slot >= potions.size() or hero_index < 0 or hero_index >= party.size() or not can_drink(hero_index):
		return -1
	var effect: Dictionary = Data.POTIONS[potions[slot]][3]
	if not effect.has("heal"):
		return -1
	var hero: Dictionary = party[hero_index]
	var amount: int = effect.heal
	for entry: Dictionary in Battle.equipped(hero):
		for passive: Dictionary in Data.EQUIPMENT[entry.id].passives:
			if passive.trigger == "potion_use":
				amount += int(passive.amount)
	var before: int = hero.hp
	hero.hp = mini(hero.max_hp, hero.hp + amount)
	potions.remove_at(slot)
	return hero.hp - before


func give(hero_index: int, id: String) -> void:
	Battle.equip(party[hero_index], id)


# Blacksmith: sacrifice an equipped slot name or an inventory index for a random next-rarity item.
func forge(hero_index: int, source: Variant) -> String:
	var hero: Dictionary = party[hero_index]
	var piece: Variant = null
	if source is int:
		piece = hero.inventory[source] if source < hero.inventory.size() else null
	elif source is String and source.begins_with("trinket"):
		var index := int(source.trim_prefix("trinket"))
		piece = hero.trinkets[index] if index < hero.trinkets.size() else null
	else:
		piece = hero.gear.get(source)
	if piece == null:
		return ""
	var rarity: String = Data.EQUIPMENT[piece.id].rarity
	if not Data.FORGE_COSTS.has(rarity) or gold < Data.FORGE_COSTS[rarity]:
		return ""
	var next: String = Data.RARITIES[Data.RARITIES.find(rarity) + 1]
	var pool := _equipment_pool(next, [])
	if pool.is_empty():
		return ""
	gold -= Data.FORGE_COSTS[rarity]
	if source is int:
		hero.inventory.remove_at(source)
	elif source is String and source.begins_with("trinket"):
		hero.trinkets.remove_at(int(source.trim_prefix("trinket")))
	else:
		hero.gear[source] = null
	Battle.refresh(hero)
	return pool[rng.randi_range(0, pool.size() - 1)]


func rest() -> void:
	for hero: Dictionary in party:
		hero.hp = mini(hero.max_hp, hero.hp + floori(hero.max_hp * 0.3))


func roll_shrine() -> String:
	var total := 0.0
	for id: String in Data.SHRINES:
		total += Data.SHRINES[id][2]
	var roll := rng.randf() * total
	for id: String in Data.SHRINES:
		roll -= Data.SHRINES[id][2]
		if roll < 0.0:
			return id
	return "luck"


func bless(type: String) -> void:
	shrines.append({"type": type, "fights": 3})


func event_for(region: int) -> Dictionary:
	for event: Dictionary in Data.EVENTS:
		if event.region == region:
			return event
	return Data.EVENTS[0]


func choose_event(event: Dictionary, choice: int) -> void:
	var option: Dictionary = event.choices[choice]
	gold += option.get("gold", 0)
	if option.has("element"):
		party[0].elements[option.element[0]] += option.element[1]
	for effect: Dictionary in option.get("effects", []):
		events.append(effect.duplicate())


func recruit() -> void:
	if party.size() < 2:
		party.append(Battle.character(1, difficulty))


# Returns notes about permanent growth from gear (Boots of Endless Growth, Slippers of Growth).
func finish_fight(pack_ids: Array) -> Array:
	defeated.append_array(pack_ids)
	tick_effects()
	var notes := []
	for i in party.size():
		var hero: Dictionary = party[i]
		for k in int(Battle.gear_value(hero, "growth")):
			var stat := rng.randi_range(0, Data.STAT_NAMES.size() - 1)
			hero.stats[stat] += 1
			notes.append("%s +1 %s." % ["Wizard" if i == 0 else "Warrior", Data.STAT_NAMES[stat]])
		for k in int(Battle.gear_value(hero, "element_growth")):
			var element := rng.randi_range(0, 5)
			hero.elements[element] += 1
			notes.append("%s +1 %s." % ["Wizard" if i == 0 else "Warrior", Data.WIZARD_COLORS[element]])
		Battle.refresh(hero)
		if hero.hp > 0:
			hero.hp = mini(hero.max_hp, hero.hp + int(Battle.gear_value(hero, "heal_after_fight")))
	return notes


func store() -> Error:
	if column >= COLUMNS:
		return erase_save()
	var file := FileAccess.open(save_path + ".tmp", FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_var({
		"version": SAVE_VERSION, "difficulty": difficulty, "seed": seed_value, "column": column, "lane": lane, "gold": gold, "party": party,
		"potions": potions, "potion_chance": potion_chance, "shrines": shrines, "events": events, "defeated": defeated, "pending": pending, "offered": offered,
	})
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
	if not saved is Dictionary or saved.get("version") not in [3, 4, SAVE_VERSION] or not saved.get("party") is Array:
		return null
	if saved.version == 3 and saved.get("difficulty") is int:
		# Version 3 had four tiers; each moved up one when Very Easy was added in front.
		saved.difficulty += 1
		saved.version = 4
	if saved.version == 4:
		for hero: Variant in saved.party:
			if hero is Dictionary and hero.get("level") is int and hero.get("xp") is int and hero.level >= 1:
				hero.xp = migrate_xp(hero.level, hero.xp)
		saved.version = SAVE_VERSION
	for field in ["difficulty", "seed", "column", "lane", "gold"]:
		if not saved.get(field) is int:
			return null
	for field in ["potions", "shrines", "events", "defeated"]:
		if not saved.get(field) is Array:
			return null
	if not saved.get("potion_chance") is float:
		return null
	for id: Variant in saved.potions:
		if not Data.POTIONS.has(id):
			return null
	for entry: Variant in saved.shrines:
		if not entry is Dictionary or not Data.SHRINES.has(entry.get("type")) or not entry.get("fights") is int:
			return null
	for entry: Variant in saved.events:
		if not entry is Dictionary or not entry.get("type") is String or not entry.get("fights") is int:
			return null
	if saved.difficulty not in range(Data.DIFFICULTIES.size()) or saved.column not in range(COLUMNS):
		return null
	var route := new(saved.seed, saved.difficulty)
	if saved.column > 0 and saved.lane not in range(route.columns[saved.column - 1].size()):
		return null
	if saved.party.size() not in [1, 2]:
		return null
	for hero: Variant in saved.party:
		if not _valid_hero(hero):
			return null
	route.column = saved.column
	route.lane = saved.lane
	route.gold = saved.gold
	route.party = saved.party
	route.potions = saved.potions
	route.potion_chance = saved.potion_chance
	route.shrines = saved.shrines
	route.events = saved.events
	route.defeated = saved.defeated
	route.offered = saved.get("offered", []).filter(func(id: Variant) -> bool: return Data.EQUIPMENT.has(id)) if saved.get("offered") is Array else []
	route.pending = saved.get("pending", {}) if _valid_pending(saved.get("pending"), route.party.size()) else {}
	return route


static func _valid_pending(pending: Variant, heroes: int) -> bool:
	if not pending is Dictionary or pending.is_empty():
		return false
	if not Data.ENEMIES.has(pending.get("enemy")) or not pending.get("steps") is Array or not pending.get("xp_gain") is Array:
		return false
	for field in ["xp", "gold", "score"]:
		if not pending.get(field) is int:
			return false
	if not pending.get("text") is String or not pending.get("potion") is String:
		return false
	for step: Variant in pending.steps:
		if not step is Dictionary or step.get("kind") not in ["level", "learn", "loot", "assign", "potion"]:
			return false
		if step.has("hero") and (not step.hero is int or step.hero not in range(heroes)):
			return false
		match step.kind:
			"level":
				if not step.get("level") is int or not step.has("hero"):
					return false
			"learn":
				if not step.has("hero"):
					return false
				for id: Variant in step.get("options", []):
					if not (Data.SPELLS.has(id) or Data.SKILLS.has(id)):
						return false
			"loot":
				if not step.get("items") is Array:
					return false
				for id: Variant in step.items:
					if not Data.EQUIPMENT.has(id):
						return false
			"assign":
				if not Data.EQUIPMENT.has(step.get("id")):
					return false
			"potion":
				if not Data.POTIONS.has(step.get("id")):
					return false
	for entry: Variant in pending.xp_gain:
		if not entry is Dictionary:
			return false
		for field in ["hero", "level", "xp", "gained"]:
			if not entry.get(field) is int:
				return false
		if entry.hero not in range(heroes):
			return false
	return true


static func _valid_item(entry: Variant) -> bool:
	return entry is Dictionary and Data.EQUIPMENT.has(entry.get("id")) and entry.get("progress") is int and entry.get("used") is bool


static func _valid_hero(hero: Variant) -> bool:
	if not hero is Dictionary or not hero.get("gear") is Dictionary:
		return false
	for field in ["stats", "abilities", "elements", "trinkets", "inventory", "max_meters"]:
		if not hero.get(field) is Array:
			return false
	if hero.stats.size() != 6 or hero.elements.size() != 6 or hero.max_meters.size() != 6:
		return false
	for field in ["hp", "max_hp", "xp", "level"]:
		if not hero.get(field) is int:
			return false
	for id: Variant in hero.abilities:
		if not (Data.SPELLS.has(id) or Data.SKILLS.has(id)):
			return false
	for slot: String in Battle.SLOTS:
		if not hero.gear.has(slot) or (hero.gear[slot] != null and not _valid_item(hero.gear[slot])):
			return false
	for list: String in ["trinkets", "inventory"]:
		for entry: Variant in hero[list]:
			if not _valid_item(entry):
				return false
	return true
