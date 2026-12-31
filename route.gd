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
var seen_events: Array = [] # events met this run; the pool doesn't repeat them
var path: Array = [] # the lane taken at each finished column
var blocked: Dictionary = {} # {column, lane}: the node a backtrack ruled out
var flags: Dictionary = {} # run-long event state (the fed plant, a raised compass, each node's event)
var tongues := 0 # Monster Tongues: the Blacksmith takes one in place of gold
var companion := "" # the animal friend who fights beside the party ("raccoon"), if any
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
	var options: Array = range(columns[column].size()) if column == 0 or flags.get("compass", false) else columns[column - 1][lane].links.duplicate()
	if blocked.get("column", -1) == column:
		options.erase(blocked.lane)
	return options


func finish(index: int) -> void:
	if flags.get("compass", false):
		flags.erase("compass")
		_spend_compass()
	path.resize(mini(path.size(), column))
	while path.size() < column:
		path.append(-1)
	path.append(index)
	if blocked.get("column", -1) == column:
		blocked = {}
	lane = index
	column += 1
	attempts = 0


# Lanes open at column c on the way the party came (with a backtrack's ruled-out node removed).
func _options_at(c: int) -> Array:
	var from := -1
	if c > 0:
		from = lane if c == column else (path[c - 1] if c - 1 < path.size() else -1)
		if from < 0:
			return []
	var options: Array = range(columns[0].size()) if c == 0 else columns[c - 1][from].links.duplicate()
	if blocked.get("column", -1) == c:
		options.erase(blocked.lane)
	return options


# The most recent column (the current one included) where the path forked, or -1.
func last_branch() -> int:
	for c in range(mini(column, COLUMNS - 1), -1, -1):
		var options := _options_at(c)
		if options.is_empty():
			return -1 # the way here isn't known (a run saved before paths were kept)
		if options.size() > 1:
			return c
	return -1


func can_pay(cost: String) -> bool:
	match cost:
		"potion":
			return not potions.is_empty()
		"weapon":
			return not weapon_choices().is_empty()
		"gold":
			return gold >= Data.WITCH_GOLD
		"hp":
			return party.any(func(hero: Dictionary) -> bool: return hero.hp >= 2)
		"ally":
			return not sacrifices().is_empty()
	return true


# Allies the sisters' ritual can take: the Warrior and the raccoon companion.
func sacrifices() -> Array:
	var list := []
	if party.size() == 2 and party[1].hp > 0:
		list.append("warrior")
	if companion != "":
		list.append("raccoon")
	return list


# The ritual raises every ability one level: lv 1 to lv 2, and lv 2 to lv 3 (kept in hero.ritual).
func ritual_upgrade(hero_index: int) -> void:
	var hero: Dictionary = party[hero_index]
	var raised: Array = hero.get("ritual", []).duplicate()
	for id: String in hero.abilities.duplicate():
		if not upgrade(hero_index, id) and not raised.has(id):
			raised.append(id)
	hero.ritual = raised


# Potion belt size: 3, or 6 once the Koala Witch's Potion Belt is won.
func max_potions() -> int:
	return Data.BELT_POTIONS if flags.get("potion_belt", false) else Data.MAX_POTIONS


# A witch sister's standing with the party: "" (not met), "robbed", "helped" or "beaten".
func witch_state(witch: String) -> String:
	return flags.get("witch_" + witch, "")


# Once any sister is beaten, the others meet the party with a fight.
func witches_hostile() -> bool:
	return Data.WITCHES.any(func(witch: String) -> bool: return witch_state(witch) == "beaten")


func witches_helped() -> bool:
	return Data.WITCHES.all(func(witch: String) -> bool: return witch_state(witch) == "helped")


# Winning a witch fight: she flees to her sisters. Returns her drop (an item id, or "potion-belt").
func beat_witch(witch: String) -> String:
	flags["witch_" + witch] = "beaten"
	var drop: String = Data.WITCH_DROPS[witch]
	if drop == "potion-belt":
		flags.potion_belt = true
	return drop


func _witch_event(event: Dictionary, option: Dictionary, paid: Variant, out: Dictionary) -> Dictionary:
	var witch: String = event.witch
	var name: String = event.name.trim_prefix("The ")
	var foe := witch + "_witch"
	if witches_hostile() or option.id == "fight":
		out.fight = [foe]
		out.reward = "witch:" + witch
		out.text = "The %s knows what you did to her sister. She attacks!" % name if witches_hostile() else "You forbid the ritual. The %s raises her wand!" % name
		return out
	if option.id == "steal":
		out.items.append(option.item)
		flags["witch_" + witch] = "robbed"
		if rng.randf() < Data.WITCH_CATCH:
			out.fight = [foe]
			out.reward = "witch:" + witch
			out.text = "You grab the %s, but the %s catches you in the act!" % [Data.EQUIPMENT[option.item].name, name]
		else:
			out.text = "You decline, and slip away with the %s while her back is turned." % Data.EQUIPMENT[option.item].name
		return out
	var blessing := {"koala": ["mana", "Koala Witch's brew"], "raccoon": ["hero", "Raccoon Witch's favour"], "rabbit": ["luck", "Rabbit Witch's charm"]}[witch] as Array
	match witch:
		"koala":
			var drink := take_potion(paid if paid is int else 0)
			out.text = "She sips the %s and brews you a boost: +20 Mana for the next %d fights." % [Data.POTIONS[drink][0], Data.WITCH_BLESSING]
		"raccoon":
			gold -= Data.WITCH_GOLD
			out.text = "She counts the coins twice and returns the favour: +5 to every stat for the next %d fights." % Data.WITCH_BLESSING
		"rabbit":
			var hero: Dictionary = party[paid if paid is int else 0]
			var given := floori(hero.hp / 2.0)
			hero.hp -= given
			out.text = "The %s gives up %d HP. The rabbit twitches her nose: +20 Luck for the next %d fights." % ["Wizard" if party.find(hero) == 0 else "Warrior", given, Data.WITCH_BLESSING]
	shrines.append({"type": blessing[0], "fights": Data.WITCH_BLESSING, "mult": 1.0, "name": blessing[1]})
	flags["witch_" + witch] = "helped"
	return out


# The Carnivorous Plant sends the party back to its last fork: that column's choice is reopened with
# the node they took (or the plant's own node, when the fork is right here) ruled out.
func backtrack(event_lane: int) -> bool:
	var c := last_branch()
	if c < 0:
		return false
	var taken: int = event_lane if c == column else path[c]
	blocked = {"column": c, "lane": taken}
	if c < column:
		column = c
		lane = path[c - 1] if c > 0 else -1
		path.resize(c)
	return true


func biome_number() -> int:
	return mini(4, floori(column / float(WIDTH)) + 1)


func has_compass() -> bool:
	return party.any(func(hero: Dictionary) -> bool: return hero.trinkets.any(func(entry: Dictionary) -> bool: return entry.id == "compass"))


func _spend_compass() -> void:
	for hero: Dictionary in party:
		for i in hero.trinkets.size():
			if hero.trinkets[i].id == "compass":
				hero.trinkets.remove_at(i)
				Battle.refresh(hero)
				return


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


# The Obelisk: a hero forgets one ability (only if they know two or more) and upgrades a different one.
func obelisk_forgets(hero_index: int) -> Array:
	var known: Array = party[hero_index].abilities
	return known.duplicate() if known.size() >= 2 else []


func obelisk_upgrades(hero_index: int, forgotten: String) -> Array:
	return upgrade_options(hero_index).filter(func(id: String) -> bool: return id != forgotten)


func obelisk(hero_index: int, forgotten: String, upgraded: String) -> void:
	if forgotten != "":
		party[hero_index].abilities.erase(forgotten)
	if upgraded != "":
		upgrade(hero_index, upgraded)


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
			bonus[i] += roundi(Data.SHRINES[entry.type][3][i] * entry.get("mult", 1.0))
	return bonus


# Praying to the statue turns shrines into curses; refusing makes them 20% stronger.
func shrine_mult() -> float:
	match flags.get("statue", ""):
		"pray":
			return -1.0
		"refuse":
			return Data.SHRINE_FAVOR
	return 1.0


func shrine_cursed() -> bool:
	return shrine_mult() < 0.0


func shrine_name(type: String) -> String:
	var name: String = Data.SHRINES[type][0]
	return name.replace("Shrine", "Cursed Shrine") if shrine_cursed() else name


func shrine_text(type: String) -> String:
	var values: Array = Data.SHRINES[type][3]
	var mult := shrine_mult()
	if type == "hero":
		return "%+d to all stats for the next 3 fights" % roundi(values[0] * mult)
	for i in 6:
		if values[i] != 0:
			return "%+d %s for the next 3 fights" % [roundi(values[i] * mult), Data.STAT_NAMES[i]]
	return Data.SHRINES[type][1]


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


# `brewed`: the Witch's Cauldron guarantees the potion.
func roll_potion(enemy_difficulty: int, brewed := false) -> String:
	if not brewed and rng.randf() >= potion_chance:
		potion_chance = minf(1.0, potion_chance + 0.1)
		return ""
	potion_chance = maxf(0.1, potion_chance - 0.1)
	var rarity := roll_rarity(enemy_difficulty)
	var pool := []
	for id: String in Data.POTIONS:
		if Data.POTIONS[id][1] == rarity and not Data.EVENT_POTIONS.has(id):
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
	if potions.size() >= max_potions():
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


# Equips an item on a hero. A trinket that doesn't fit (two already worn) lands in the inventory and
# is returned, so the player can swap it in or leave it there.
func give(hero_index: int, id: String) -> Dictionary:
	for piece: Dictionary in Battle.equip(party[hero_index], id):
		if piece.id == id and Data.EQUIPMENT[id].slot == "trinket":
			return piece
	return {}


# Wears `piece` (from `owner`'s inventory) in place of the hero's trinket in `slot`; that one is unequipped.
func swap_trinket(hero_index: int, owner: int, piece: Dictionary, slot: int) -> bool:
	var hero: Dictionary = party[hero_index]
	var index: int = party[owner].inventory.find(piece)
	if index < 0 or slot < 0 or slot >= hero.trinkets.size():
		return false
	party[owner].inventory.remove_at(index)
	hero.inventory.append(hero.trinkets[slot])
	hero.trinkets[slot] = piece
	Battle.refresh(hero)
	return true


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
	if not Data.FORGE_COSTS.has(rarity) or (gold < Data.FORGE_COSTS[rarity] and tongues <= 0):
		return ""
	var next: String = Data.RARITIES[Data.RARITIES.find(rarity) + 1]
	var pool := _equipment_pool(next, [])
	if pool.is_empty():
		return ""
	if tongues > 0:
		tongues -= 1
	else:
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
	shrines.append({"type": type, "fights": 3, "mult": shrine_mult()})


static func event_by_id(id: String) -> Dictionary:
	for event: Dictionary in Data.EVENTS:
		if event.id == id:
			return event
	return {}


# Events that can happen here: the region's own and region-free ones (-1), not met yet this run.
func event_pool(region: int, event_lane := -1) -> Array:
	return Data.EVENTS.filter(func(event: Dictionary) -> bool:
		return event.region in [region, -1] and not seen_events.has(event.id) and event_possible(event, event_lane))


func event_possible(event: Dictionary, _event_lane := -1) -> bool:
	if event.has("witch"):
		return witch_state(event.witch) == ""
	match event.get("needs", ""):
		"sisters":
			return witches_helped() and not flags.has("sisters")
		"branch":
			var c := last_branch()
			return c >= 0 and column - c <= 2
	return true


# The event at this node. It is picked once (randomly from the pool, seeded by the node) and
# remembered, so leaving and resuming the run meets the same event.
func event_for(region: int, event_lane := -1) -> Dictionary:
	var key := "event@%d:%d" % [column, event_lane]
	if flags.has(key) and not event_by_id(flags[key]).is_empty():
		return event_by_id(flags[key])
	var pool := event_pool(region, event_lane)
	# Once all three witches are helped, the next event is their confrontation.
	var sisters := event_by_id("witch-sisters")
	if pool.has(sisters):
		pool = [sisters]
	if pool.is_empty():
		pool = Data.EVENTS.filter(func(event: Dictionary) -> bool: return event.region in [region, -1] and event_possible(event, event_lane))
	if pool.is_empty():
		pool = [event_by_id("water-mirage")]
	var pick := RandomNumberGenerator.new()
	pick.seed = hash([seed_value, column, event_lane, "event"])
	var event: Dictionary = pool[pick.randi_range(0, pool.size() - 1)]
	flags[key] = event.id
	if not seen_events.has(event.id):
		seen_events.append(event.id)
	return event


func choose_event(event: Dictionary, choice: int) -> void:
	var option: Dictionary = event.choices[choice]
	gold += option.get("gold", 0)
	if option.has("element"):
		party[0].elements[option.element[0]] += option.element[1]
	for effect: Dictionary in option.get("effects", []):
		events.append(effect.duplicate())


func d20() -> int:
	return rng.randi_range(1, 20)


# Saving throw: d20 plus half the party's best score in a stat, against a difficulty.
func saving_throw(stat_index: int, dc: int) -> Dictionary:
	var best := 0
	for hero: Dictionary in party:
		if hero.hp > 0:
			best = maxi(best, Battle.total_stat(hero, stat_index, shrine_bonus()))
	var roll := d20()
	var bonus := floori(best / 2.0)
	return {"roll": roll, "bonus": bonus, "total": roll + bonus, "dc": dc, "pass": roll + bonus >= dc, "stat": stat_index, "score": best}


# Everything a hero has in a weapon slot: [hero, slot, id].
func weapon_choices() -> Array:
	var list := []
	for i in party.size():
		for slot: String in ["weapon1", "weapon2"]:
			if party[i].gear.get(slot) != null:
				list.append([i, slot, party[i].gear[slot].id])
	return list


func take_weapon(hero_index: int, slot: String) -> String:
	var piece: Variant = party[hero_index].gear.get(slot)
	if piece == null:
		return ""
	party[hero_index].gear[slot] = null
	Battle.refresh(party[hero_index])
	return piece.id


func take_potion(slot: int) -> String:
	if slot < 0 or slot >= potions.size():
		return ""
	return potions.pop_at(slot)


# A random equipment drop from an event, rolled like a fight reward against a middling difficulty.
func event_item() -> String:
	var id := _pick_equipment(roll_rarity(10 + 5 * biome_number()), [])
	if id != "" and not offered.has(id):
		offered.append(id)
	return id


# Resolves an event choice. `paid` is the potion slot or [hero, weapon slot] spent on it. Returns
# what happened: text, an optional saving throw, items to hand out, a fight (pack and reward), a
# backtrack, or a purchase.
func resolve_event(event: Dictionary, choice: int, paid: Variant = null, event_lane := -1) -> Dictionary:
	var option: Dictionary = event.choices[choice]
	var out := {"text": option.text, "items": []}
	if event.get("shop", false):
		var price: int = option.get("price", 0)
		if gold < price or (option.has("potion") and potions.size() >= max_potions()):
			return {}
		gold -= price
		if option.has("potion"):
			potions.append(option.potion)
		if option.has("item"):
			out.items.append(option.item)
		tongues += option.get("tongues", 0)
		out.text = "Bought %s." % option.label
		return out
	if event.has("witch"):
		return _witch_event(event, option, paid, out)
	if event.id == "witch-sisters":
		flags.sisters = option.id
		match option.id:
			"sacrifice":
				var victim: String = paid if paid is String else sacrifices()[0]
				if victim == "warrior":
					party.remove_at(1)
				else:
					companion = ""
				for i in party.size():
					ritual_upgrade(i)
				out.ritual = true
				out.text = "The %s steps into the circle and is gone. The sisters' chant fills your heroes: every ability rises a level." % ("Warrior" if victim == "warrior" else "raccoon")
			"fight":
				out.fight = ["koala_witch", "raccoon_witch", "rabbit_witch"]
				out.reward = "witch:koala,raccoon,rabbit"
				out.text = "You refuse. The three sisters raise their wands as one!"
			"leave":
				out.text = "You walk away. The sisters watch you go, and the ritual fire gutters out."
		return out
	choose_event(event, choice)
	match "%s/%s" % [event.id, option.get("id", "")]:
		"carnivorous-plant/feed":
			var drink := take_potion(paid if paid is int else 0)
			var id := event_item()
			flags.plant = true
			out.items.append(id)
			out.text = "The plant gulps down the %s, swells, and burps out %s. It lets you pass, but it will remember you." % [Data.POTIONS[drink][0], Data.EQUIPMENT[id].name]
		"carnivorous-plant/cut":
			var eaten := take_weapon(paid[0], paid[1])
			backtrack(event_lane)
			out.backtrack = true
			out.text = "The plant snaps the %s out of your hands and swallows it whole. You'll have to go back to the last fork." % Data.EQUIPMENT[eaten].name
		"sandworms/jump", "sandworms/still":
			var save := saving_throw(option.save[0], option.save[1])
			out.save = save
			if save.pass:
				out.items.append(option.pass_item)
				out.text = "%s! You find a %s." % ["You leap clear of the burst" if option.id == "jump" else "The worms pass beneath you", Data.EQUIPMENT[option.pass_item].name]
			else:
				var pack := []
				for i in biome_number():
					pack.append("sand_worm")
				out.fight = pack
				out.text = "The sand erupts: %d Sand Worm%s attack!" % [pack.size(), "s" if pack.size() > 1 else ""]
		"sandworms/thrust":
			out.fight = ["giant_worm"]
			out.reward = "loot"
			out.text = "Your weapon strikes something huge. A Giant Sand Worm bursts from the dune!"
		"desert-soldiers/weapon":
			var hero: Dictionary = party[paid[0]]
			var piece: Dictionary = hero.gear[paid[1]]
			if rng.randf() < 0.5:
				piece.sharp = piece.get("sharp", 0) + Data.SHARPEN
				out.text = "The soldiers hone the %s to a wicked edge and hand it back: +%d weapon meter damage." % [Data.EQUIPMENT[piece.id].name, Data.SHARPEN]
			else:
				take_weapon(paid[0], paid[1])
				out.items.append("boots-of-firewalking")
				out.text = "The soldiers keep the %s. In return they give you Boots of Firewalking." % Data.EQUIPMENT[piece.id].name
		"desert-soldiers/potion":
			var drink := take_potion(paid if paid is int else 0)
			var gift := "compass" if rng.randf() < 0.5 else "divining-rod"
			out.items.append(gift)
			out.text = "The soldiers share the %s around and give you a %s." % [Data.POTIONS[drink][0], Data.EQUIPMENT[gift].name]
		"obelisk/touch":
			out.obelisk = true
			out.text = "The runes flare. Each hero must give up one ability to strengthen another."
		"statue/pray":
			flags.statue = "pray"
			out.items.append("book-of-the-dead")
			out.text = "A cold voice answers. You receive the Book of the Dead, but the shrines will curse you now."
		"statue/refuse":
			flags.statue = "refuse"
			out.text = "You walk on. The other gods take notice: shrines are 20% stronger for the rest of the run."
		"dragon-skull/take":
			out.items.append("great-skull-helm")
			out.text = "You pry the skull loose. It fits like a helmet: the Great Skull Helm."
		"dragon-skull/destroy":
			flags.cursed_blocks = true
			for i in party.size():
				for color in 6:
					choose_level_color(i, color)
			out.text = "The skull shatters and its life force flows into you: +1 to every element. Something dark slips out too: cursed blocks will appear."
		"raccoon-wolves/help":
			out.fight = ["wolf", "wolf", "wolf"]
			out.reward = "raccoon"
			out.text = "You leap between the raccoon and the pack. Three wolves turn on you!"
		"raccoon-wolves/ignore":
			flags.pack_tactics = true
			out.text = "You leave nature to its course. The wolves trail after you, hungry for the spoils of your fights, and the raccoon... will be back."
	return out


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
		"seen_events": seen_events, "path": path, "blocked": blocked, "flags": flags, "tongues": tongues, "companion": companion,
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
	# Older saves could wear any number of trinkets: the extras move to the inventory.
	for hero: Dictionary in route.party:
		while hero.trinkets.size() > Data.MAX_TRINKETS:
			hero.inventory.append(hero.trinkets.pop_back())
		Battle.refresh(hero)
	route.potions = saved.potions
	route.potion_chance = saved.potion_chance
	route.shrines = saved.shrines
	route.events = saved.events
	route.defeated = saved.defeated
	route.offered = saved.get("offered", []).filter(func(id: Variant) -> bool: return Data.EQUIPMENT.has(id)) if saved.get("offered") is Array else []
	route.pending = saved.get("pending", {}) if _valid_pending(saved.get("pending"), route.party.size()) else {}
	# Event state (added later): missing or malformed fields fall back to a fresh run's.
	if saved.get("seen_events") is Array:
		route.seen_events = saved.seen_events.filter(func(id: Variant) -> bool: return id is String)
	if saved.get("path") is Array and saved.path.all(func(value: Variant) -> bool: return value is int):
		route.path = saved.path.slice(0, route.column)
	var held: Variant = saved.get("blocked")
	if held is Dictionary and held.get("column") is int and held.get("lane") is int and held.column in range(COLUMNS) and held.lane in range(route.columns[held.column].size()):
		route.blocked = held
	if saved.get("flags") is Dictionary:
		route.flags = saved.flags
	if saved.get("tongues") is int:
		route.tongues = maxi(0, saved.tongues)
	if saved.get("companion") is String and saved.companion in ["", "raccoon"]:
		route.companion = saved.companion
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
