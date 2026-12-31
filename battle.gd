extends RefCounted

# Visual only: an ability was used against living enemy `focus` of `count` at the time of casting.
signal ability_used(id: String, focus: int, count: int)
# A filled weapon meter struck the living enemy at `focus` (of `count`); `weapon` indexes weapons(hero).
signal weapon_struck(weapon: int, focus: int, count: int, damage: int)
signal enemy_moved(focus: int, count: int, enemy_id: String, move: String)

const Board = preload("res://board.gd")
const Data = preload("res://catalog.gd")
const STEP := 1.0 / 60.0
const RISE_SPEED := 0.3 / 0.05 / 52.0
# Shift raise: the same speed on every difficulty (React's normal speed x9.6 at Hard), ignoring
# difficulty, Slow and Haste.
const FAST_RISE := RISE_SPEED * 9.6
const EARLY_SLOW_TIME := 60.0 # Shrunken Head slows enemy attacks for the first minute
const SLOTS := ["helmet", "boots", "chest", "ring1", "ring2", "weapon1", "weapon2"]
const POWER_KEYS := ["fire_power", "water_power", "", "sun_power", "", ""]
const RAINBOW_SECONDS := 30.0
const DEBUFFS := ["Burning", "Searing burn", "Garbage burn", "Venom"]

var rng := RandomNumberGenerator.new()
var board: Board
var enemies: Array = []
var pack_size := 0 # enemies the encounter started with; later spawns are summons or splits
var party: Array
var active := 0
var difficulty: int
var target := 0
# Weapon meters hit the selected target (the first enemy unless Tab/click picked another), or the
# enemy with the lowest HP when the Controls targeting option says so. They never wait for input.
var weapon_lowest := false
var result := ""
var message := ""
var message_time := 0.0
var time := 0.0
var cooldowns := [{}, {}]
var pending_cooldowns := [{}, {}]
var resources := [[0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0]]
var decay := [7.0, 7.0, 7.0, 7.0, 7.0, 7.0]
var effects := {}
var armor := 0
var potion_armor := 0
var spell_slow := 0.0
var potion_slow := 0.0
var leaf_reflect := 0
var leaf_extend := 0.0
var cleanse_heal := false
var riposte_keep := false
var energize_mult := 1.0
var storm_colors := [0]
var lightning := {"damage": 0, "hits": 0, "max": 0, "all": false}
var mana_bonus := 0
var mana_bonus_matches := 0
var mana_bonus_all := false
var potions: Array = []
var gear_ready := {}
var gear_uses := {}
var shrine := [0, 0, 0, 0, 0, 0]
var damage_mult := 1.0
var speed_penalty := 0
var bonus := false
var bonus_time := 0.0
var bonus_total := 0.0
var bonus_mana := [0, 0, 0, 0, 0, 0]
var chain_counts := [0, 0, 0, 0, 0, 0]
var chain_starved := [0, 0, 0, 0, 0, 0] # blocks from 3-matches that a Goblin Wizard denies mana
var chain_blocks := 0
var chain_waves := 0
var chain_depth := 0
var switch_progress := 0.0
var switch_cooldown := 0.0
var pressure := 0.0
var squish_time := 0.0
var status_tick := 3.0
var bind := 0
var bind_damage := 1
var webs := 0
var score := 0
var last_chain := 0
var chain_time := 0.0
var gold := 0
var xp := 0
var difficulty_total := 0.0
var chests := 0
var raised := 0
# Pressing Shift locks the fast raise until the next row is fully up; it stays on for the next row
# only if Shift is still held when that row arrives (React's speedLocked / isSpeeding).
var fast_locked := false
var fast_held := false
var next_chest := 12
# Per-hero fight-long gear bonuses: Lucky 7 Necklace luck and match count, damage taken (Sacrificial gear).
var fight_luck := [0, 0]
var lucky_matches := [0, 0]
var taken := [0, 0]
# Power Suit: per hero, base ability id -> its level 2 version for this fight.
var suited := [{}, {}]
var shrunk := -1 # the hero who drank a Shrink Potion: half Strength, double Dexterity while it lasts
var burn_ticks := 0 # status ticks since burning last hurt (Boots of Firewalking skip two in three)
var disease := 0 # Disease stacks on the party: each costs 1 HP every DISEASE_SECONDS until Cleansed
var disease_time := 0.0
var kills := 0 # enemies that died this fight (the Book of the Dead's surge)
# The companion (the rescued raccoon): it takes the field in place of the heroes when switched to.
const PET := 2 # next_fighter() value meaning "the companion"
const BITE := "raccoon-bite"
var pet := {} # {id, hp, max_hp} when the party has a companion
var pet_out := false # the companion is on the field; `active` still names the hero who stepped back
var pet_ready := 0.0 # time Bite is ready again
var hex_color := -1 # the Koala Witch's Hex: clearing this colour costs 1 HP per block until hex_until
var hex_until := 0.0
var empowered := false # a lv 3 (Ritual) ability is resolving: stronger damage and effects
var feasting := false # the Raccoon Witch is eating garbage (it isn't the party clearing it)


static func character(index: int, mode: int) -> Dictionary:
	var stats: Array = (Data.WIZARD_STATS if index == 0 else Data.WARRIOR_STATS).duplicate()
	for i in stats.size():
		stats[i] = maxi(1, roundi(stats[i] * Data.PLAYER_SCALE[mode] * (Data.VITALITY_SCALE[mode] if i == 0 else 1.0)))
	var hero := {
		"hp": 0, "max_hp": 0, "stats": stats, "xp": 0, "level": 1, "elements": [3, 3, 3, 3, 3, 3],
		"abilities": (Data.STARTING_SPELLS if index == 0 else Data.STARTING_SKILLS).duplicate(),
		"gear": {}, "trinkets": [], "inventory": [], "max_meters": [6, 6, 6, 6, 6, 6],
	}
	for slot: String in SLOTS:
		hero.gear[slot] = null
	equip(hero, Data.STARTER_GEAR[index])
	hero.max_hp = max_hp_of(hero)
	hero.hp = hero.max_hp
	return hero


static func item(id: String) -> Dictionary:
	return {"id": id, "progress": 0, "used": false}


static func equipped(hero: Dictionary) -> Array:
	var list := []
	for slot: String in SLOTS:
		if hero.gear.get(slot) != null:
			list.append(hero.gear[slot])
	list.append_array(hero.trinkets)
	# Ring of Enhancement acts as a second copy of the other ring (its own progress and once-per-fight state).
	for pair: Array in [["ring1", "ring2"], ["ring2", "ring1"]]:
		var entry: Variant = hero.gear.get(pair[0])
		var other: Variant = hero.gear.get(pair[1])
		if entry != null and entry.id == "ring-of-enhancement" and other != null and other.id != "ring-of-enhancement":
			if not entry.has("mirror") or entry.mirror.get("id") != other.id:
				entry.mirror = item(other.id)
			list.append(entry.mirror)
	return list


static func gear_count(hero: Dictionary, id: String) -> int:
	return equipped(hero).filter(func(entry: Dictionary) -> bool: return entry.id == id).size()


# Equipped weapons that fill a weapon meter, main hand first.
static func weapons(hero: Dictionary) -> Array:
	var list := []
	for slot: String in ["weapon1", "weapon2"]:
		var entry: Variant = hero.gear.get(slot)
		if entry != null and Data.EQUIPMENT[entry.id].has("strike"):
			list.append(entry)
	return list


static func has_gear(hero: Dictionary, id: String) -> bool:
	return equipped(hero).any(func(entry: Dictionary) -> bool: return entry.id == id)


static func gear_value(hero: Dictionary, key: String) -> float:
	var total := 0.0
	for entry: Dictionary in equipped(hero):
		total += Data.EQUIPMENT[entry.id].stats.get(key, 0.0)
	return total


static func gear_mult(hero: Dictionary, key: String) -> float:
	var total := 1.0
	for entry: Dictionary in equipped(hero):
		total *= Data.EQUIPMENT[entry.id].stats.get(key, 1.0)
	return total


static func total_stat(hero: Dictionary, index: int, extra := []) -> int:
	var value: int = hero.stats[index] + int(gear_value(hero, Data.STAT_KEYS[index])) + (extra[index] if extra.size() > index else 0)
	# The Rabbit Mask adds half the wearer's Dexterity to their Strength.
	if index == 1 and gear_value(hero, "rabbit_mask") > 0.0:
		value += floori(total_stat(hero, 2, extra) / 2.0)
	return value


static func max_hp_of(hero: Dictionary, extra := []) -> int:
	return maxi(1, total_stat(hero, 0, extra) * 5)


static func element_level(hero: Dictionary, index: int) -> int:
	return hero.elements[index] + (int(gear_value(hero, POWER_KEYS[index])) if POWER_KEYS[index] != "" else 0)


# Pieces a hero has equipped where a new item of this kind would go (weapons share both hands).
static func slot_items(hero: Dictionary, id: String) -> Array:
	var slots: Array = []
	match Data.EQUIPMENT[id].slot:
		"ring":
			slots = ["ring1", "ring2"]
		"1h_weapon", "2h_weapon":
			slots = ["weapon1", "weapon2"]
		"trinket":
			return hero.trinkets.map(func(piece: Dictionary) -> String: return piece.id)
		_:
			slots = [Data.EQUIPMENT[id].slot]
	var ids: Array = []
	for slot: String in slots:
		if hero.gear.get(slot) != null:
			ids.append(hero.gear[slot].id)
	return ids


static func can_equip(hero_index: int, id: String) -> bool:
	var only: String = Data.EQUIPMENT[id].only
	return only == "" or only == ("wizard" if hero_index == 0 else "warrior")


static func refresh(hero: Dictionary) -> void:
	var before: int = hero.max_hp
	hero.max_hp = max_hp_of(hero)
	hero.hp = clampi(hero.hp + maxi(0, hero.max_hp - before), 0, hero.max_hp)


# Mirrors React equipItem slot rules; displaced items go to the hero's inventory.
static func equip(hero: Dictionary, entry: Variant) -> Array:
	var piece: Dictionary = item(entry) if entry is String else entry
	var gear: Dictionary = hero.gear
	var out := []
	match Data.EQUIPMENT[piece.id].slot:
		"helmet", "boots", "chest":
			var slot: String = Data.EQUIPMENT[piece.id].slot
			if gear[slot] != null:
				out.append(gear[slot])
			gear[slot] = piece
		"ring":
			if gear.ring1 == null:
				gear.ring1 = piece
			elif gear.ring2 == null:
				gear.ring2 = piece
			else:
				out.append(gear.ring2)
				gear.ring2 = piece
		"trinket":
			# Two trinkets at most: a third goes to the inventory (the game then offers a swap).
			if hero.trinkets.size() < Data.MAX_TRINKETS:
				hero.trinkets.append(piece)
			else:
				out.append(piece)
		"2h_weapon":
			for slot: String in ["weapon1", "weapon2"]:
				if gear[slot] != null:
					out.append(gear[slot])
			gear.weapon1 = piece
			gear.weapon2 = null
		"1h_weapon":
			var main: Variant = gear.weapon1
			if main != null and Data.EQUIPMENT[main.id].slot == "2h_weapon":
				out.append(main)
				gear.weapon1 = piece
			elif main == null:
				gear.weapon1 = piece
			elif gear.weapon2 == null:
				gear.weapon2 = piece
			else:
				out.append(gear.weapon2)
				gear.weapon2 = piece
	hero.inventory.append_array(out)
	if hero.max_hp > 0:
		refresh(hero)
	return out


static func unequip(hero: Dictionary, slot: Variant) -> void:
	var piece: Variant = hero.trinkets.pop_at(slot) if slot is int else hero.gear[slot]
	if piece == null:
		return
	if slot is String:
		hero.gear[slot] = null
	hero.inventory.append(piece)
	refresh(hero)


func _init(pack: Array, combat_party: Array, mode: int, seed_value: int, elite_scale := 1.0, options := {}) -> void:
	rng.seed = seed_value
	party = combat_party
	difficulty = mode
	board = Board.new(rng)
	board.cleared.connect(_on_clear)
	board.chain_ended.connect(_on_chain_end)
	board.hazardous_swap.connect(_on_hazard)
	board.garbage_removed.connect(_on_garbage_removed)
	board.row_raised.connect(_on_row)
	potions = options.get("potions", [])
	shrine = options.get("shrine", [0, 0, 0, 0, 0, 0])
	for effect: Dictionary in options.get("events", []):
		if effect.type == "damage_reduction":
			damage_mult *= effect.value
		elif effect.type == "speed_reduction":
			speed_penalty += effect.value
	for hero: Dictionary in party:
		hero.max_hp = max_hp_of(hero, shrine)
		hero.hp = mini(hero.hp, hero.max_hp)
		for entry: Dictionary in equipped(hero):
			entry.used = false
	for i in party.size():
		if gear_value(party[i], "power_suit") > 0.0:
			var upgradable: Array = party[i].abilities.filter(func(id: String) -> bool: return _upgrade_of(id) != "")
			if not upgradable.is_empty():
				var chosen: String = upgradable[rng.randi_range(0, upgradable.size() - 1)]
				suited[i][chosen] = _upgrade_of(chosen)
		gold += int(gear_value(party[i], "fight_gold"))
	if options.has("bonus"):
		bonus = true
		var sizes := []
		for id: String in options.bonus:
			sizes.append([Data.BONUS_GARBAGE.get(id, Vector2i(4, 1)), id])
		board.setup_bonus(sizes)
		bonus_total = maxf(Data.BONUS_SECONDS_PER_ENEMY, options.bonus.size() * Data.BONUS_SECONDS_PER_ENEMY)
		bonus_time = bonus_total
		return
	pack_size = pack.size()
	for id: String in pack:
		_spawn(id, maxi(1, floori(Data.ENEMIES[id][1] * elite_scale)))
		xp += Data.ENEMIES[id][3]
		gold += Data.ENEMIES[id][4]
		difficulty_total += Data.difficulty(id)
	var finds := 0.0
	for hero: Dictionary in party:
		finds += gear_value(hero, "gold_find")
	gold = roundi(gold * (1.0 + finds / 100.0))
	for effect: Dictionary in options.get("events", []):
		if effect.type == "start_burn":
			_debuff("Burning", float(effect.value))
	board.spawn_marks = options.get("marks", {}).duplicate()
	if options.get("pet", "") == "raccoon":
		pet = {"id": "raccoon", "hp": Data.COMPANION_HP, "max_hp": Data.COMPANION_HP}
	var skulls := 0.0
	for hero: Dictionary in party:
		disease += int(gear_value(hero, "disease"))
		skulls = maxf(skulls, gear_value(hero, "skull_blocks"))
	if skulls > 0.0:
		board.spawn_marks.skull = skulls / 100.0


func stat(index: int, hero_index := -1) -> int:
	var who := active if hero_index < 0 else hero_index
	var extra: Array = shrine.duplicate()
	if index == 4:
		extra[4] -= speed_penalty
	if index == 2 and who == active and has_effect("Quickening"):
		extra[2] += 60
	if who < 2:
		if index == 5:
			extra[5] += fight_luck[who]
		if index == 1:
			extra[1] += sacrifice(who) * int(gear_value(party[who], "sacrifice_strength"))
	var value := total_stat(party[who], index, extra)
	if who == shrunk and has_effect("Shrunk"):
		if index == 1:
			value = floori(value / 2.0)
		elif index == 2:
			value *= 2
	if kills > 0 and who < party.size() and gear_value(party[who], "death_surge") > 0.0:
		value = roundi(value * (1.0 + Data.DEATH_SURGE * kills))
	return value


# The Great Skull Helm's wearer deals double damage while Skull Fury lasts.
func skull_fury() -> bool:
	return has_effect("Skull Fury") and active < party.size() and gear_value(party[active], "skull_blocks") > 0.0


func level(color: int) -> int:
	return element_level(party[0], color) + sacrifice(0) * int(gear_value(party[0], "sacrifice_elements"))


# Sacrificial gear: one step for every 5 damage this hero has taken this fight.
func sacrifice(who: int) -> int:
	return floori(taken[who] / 5.0)


# Lines for the effects list about fight-long gear bonuses on the active hero.
func gear_notes() -> Array:
	var notes := []
	if active >= 2:
		return notes
	if fight_luck[active] > 0:
		notes.append("Lucky 7: Luck +%d" % fight_luck[active])
	var steps := sacrifice(active)
	if steps > 0 and gear_value(party[active], "sacrifice_strength") > 0.0:
		notes.append("Sacrifice: Strength +%d" % (steps * int(gear_value(party[active], "sacrifice_strength"))))
	if steps > 0 and active == 0 and gear_value(party[0], "sacrifice_elements") > 0.0:
		notes.append("Sacrifice: elements +%d" % (steps * int(gear_value(party[0], "sacrifice_elements"))))
	if disease > 0:
		notes.append("Disease %d: -%d HP every %ds" % [disease, disease, int(Data.DISEASE_SECONDS)])
	if kills > 0 and gear_value(party[active], "death_surge") > 0.0:
		notes.append("Book of the Dead: stats +%d%%" % roundi(Data.DEATH_SURGE * kills * 100.0))
	for base: String in suited[active]:
		notes.append("Power Suit: %s" % Data.SPELLS.get(suited[active][base], Data.SKILLS.get(suited[active][base], [base]))[0])
	return notes


static func _upgrade_of(id: String) -> String:
	if Data.SPELLS.has(id):
		return Data.SPELLS[id][2]
	return Data.SKILLS[id][2] if Data.SKILLS.has(id) else ""


func max_mana() -> int:
	return maxi(2, 20 + (stat(3, 0) - 10) * 2)


# Full meters a Warrior skill draws on (empty for spells or while the Wizard is active).
func full_meters(id: String) -> Array:
	if active != 1 or pet_out:
		return []
	return Data.SKILL_METERS.get(id, []).filter(func(m: int) -> bool: return resources[1][m] >= meter_max(m))


func meter_max(color: int) -> int:
	var cap: int = party[1].max_meters[color] if party.size() > 1 else 6
	return floori(cap * energize_mult) if has_effect("Energize") else cap


func current_armor() -> int:
	return (armor if has_effect("Leaf Shield") else 0) + (potion_armor if has_effect("Armor potion") else 0)


func _spawn(id: String, hp := -1) -> void:
	var definition: Array = Data.ENEMIES[id]
	var health: int = hp if hp > 0 else definition[1]
	var enemy := {"id": id, "hp": health, "max_hp": health, "charge": 0.0, "strength": 0, "armor": 0, "armor_until": 0.0, "stun": 0.0, "hurt": 0.0, "revived": false, "summoned": 0, "matches": 0, "barrier": [], "bonus": 0, "burn": 0.0,
		"thorns": Data.THORNS_START.get(id, 0), "hits": 0, "rage": 0.0, "fuse": Data.BOMB_FUSE if id == "bomb" else 0.0,
		"flies": Data.FLY_SPAWN if id == "carnivorous_plant" else 0.0, "disease": 0, "disease_time": 0.0, "revive": 0.0, "luck": 0}
	_choose_attack(enemy)
	enemies.append(enemy)


func armored(enemy: Dictionary) -> bool:
	return enemy.armor > 0 and enemy.armor_until > time


func _choose_attack(enemy: Dictionary, different := false) -> void:
	var attacks: Array = Data.ENEMIES[enemy.id][6]
	# The Armadillo doesn't curl up again while its armor is still up, so it can't stay armored forever.
	if enemy.id == "armadillo" and armored(enemy):
		attacks = attacks.filter(func(move: Array) -> bool: return move[2] != "curl")
	# Thorn Volley needs 2+ thorns and Consume needs a fly to eat; otherwise the other move is used.
	if enemy.get("thorns", 0) < 2:
		attacks = attacks.filter(func(move: Array) -> bool: return move[2] != "thorn_volley")
	if flies_alive() == 0:
		attacks = attacks.filter(func(move: Array) -> bool: return move[2] != "consume")
	if different and attacks.size() > 1:
		attacks = attacks.filter(func(move: Array) -> bool: return move != enemy.attack)
	enemy.attack = attacks[rng.randi_range(0, attacks.size() - 1)]
	enemy.charge = 0.0
	enemy.marker = rng.randi_range(0, 6) if enemy.attack[2] == "feather" else rng.randi_range(0, 5)
	enemy.dodged = false


func living() -> Array:
	return enemies.filter(func(enemy: Dictionary) -> bool: return enemy.hp > 0)


func flies_alive() -> int:
	return living().filter(func(enemy: Dictionary) -> bool: return enemy.id == "fly").size()


func enraged(enemy: Dictionary) -> bool:
	return enemy.get("rage", 0.0) > time


# Smallest run that clears: 4 while fiery confusion garbage is down or the Goblin Wizard's Silence
# holds. Cleanse lifts both.
func min_match() -> int:
	if has_effect("Cleanse"):
		return 3
	var confusion := board.garbage.values().any(func(piece: Dictionary) -> bool: return piece.kind == "confusion")
	return 4 if confusion or has_effect("Sealed") else 3


# Goblin Wizard passive: while one lives, 3-block matches still clear but pay no mana (or meter).
func mana_starved() -> bool:
	return living().any(func(enemy: Dictionary) -> bool: return enemy.id == "goblin_wizard")


# The Troll's Bonk stuns the hero: no swapping or moving the cursor until it wears off.
func stunned() -> bool:
	return has_effect("Stunned")


func move_cursor(delta: Vector2i) -> void:
	if not stunned():
		board.move(delta)


# Spells and skills that hit one chosen enemy; everything else hits all enemies, the board or the hero.
const TARGETED := ["fireball", "slash", "concussion", "shield-bash", BITE]


static func needs_target(id: String) -> bool:
	return id.trim_suffix("-2") in TARGETED


# Index among living enemies with the least HP (the first one on ties).
static func lowest_hp(alive: Array) -> int:
	var best := 0
	for i in alive.size():
		if alive[i].hp < alive[best].hp:
			best = i
	return best


func pick_target(index: int) -> void:
	var alive := living()
	if not alive.is_empty():
		target = posmod(index, alive.size())


func _tell(text: String) -> void:
	message = text
	message_time = 2.4


func _status(name: String, duration: float) -> void:
	effects[name] = time + duration * (Data.RITUAL_POWER if empowered else 1.0)


# Whether a hero's ability has been raised to lv 3 by the sisters' ritual.
func ritual(id: String, hero_index := -1) -> bool:
	var who := active if hero_index < 0 else hero_index
	return not pet_out and who < party.size() and party[who].get("ritual", []).has(id)


# Flameo's Ignite sets the garbage pieces present at that moment alight. Garbage dropped later starts
# unignited. You burn while the debuff is up and any ignited piece remains.
func piece_ignited(piece: Dictionary) -> bool:
	return piece.get("ignited", false) and has_effect("Garbage burn") and not has_effect("Cleanse")


func garbage_ignited() -> bool:
	return board.garbage.values().any(piece_ignited)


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
	elif not feasting and not bonus and active < party.size():
		var charm := int(gear_value(party[active], "garbage_strike"))
		if charm > 0:
			_hit_random(charm)


func hexed() -> bool:
	return hex_color >= 0 and hex_until > time


func _on_row() -> void:
	raised += 1
	fast_locked = fast_held
	if raised >= next_chest and not bonus:
		board.add_garbage(2, 2, "chest", "chest")
		next_chest += 12


func _on_clear(groups: Array, counts: Array, depth: int) -> void:
	var cells := 0
	var total := 0
	for group: Dictionary in groups:
		cells += group.cells.size()
	for i in 6:
		total += counts[i]
		chain_counts[i] += counts[i]
	score += cells * 10
	last_chain = depth
	chain_time = 1.4
	chain_waves += 1
	chain_blocks += total
	chain_depth = maxi(chain_depth, depth)
	if bonus:
		return
	if mana_starved():
		for group: Dictionary in groups:
			if group.cells.size() == 3 and group.get("color", 6) < 6:
				chain_starved[group.color] += 3
	if hexed() and counts[hex_color] > 0:
		_player_damage(counts[hex_color], true)
	if counts[1] > 0:
		effects.erase("Burning")
		effects.erase("Searing burn")
		if cleanse_heal and has_effect("Cleanse"):
			_heal(counts[1])
	var packs := groups.filter(func(group: Dictionary) -> bool: return group.get("color", -1) == Board.WOLF_COLOR).size()
	if packs > 0:
		for enemy: Dictionary in living():
			strike(enemy, Data.PACK_DAMAGE * packs, -1, false)
		_tell("Pack Tactics!")
	if board.cleared_marks.get("skull", 0) > 0 and party.any(func(hero: Dictionary) -> bool: return gear_value(hero, "skull_blocks") > 0.0):
		_status("Skull Fury", Data.SKULL_FURY)
		_tell("Skull Fury: double damage!")
	if counts[4] > 0 and has_effect("Leaf Shield"):
		effects["Leaf Shield"] += leaf_extend
	bind = maxi(0, bind - groups.size())
	webs = maxi(0, webs - groups.size())
	for enemy: Dictionary in living():
		if enemy.id == "bull" and counts[0] > 0 and enemy.attack[2] == "bull_charge" and enemy.charge >= enemy.attack[1] - 2:
			enemy.dodged = true
		if not enemy.barrier.is_empty():
			for i in 6:
				if counts[i] > 0:
					enemy.barrier.erase(i)
		if counts[0] > 0 and enemy.burn > time:
			enemy.burn += 3.0
	if counts[3] > 0 and has_effect("Lightning Ball") and lightning.hits < lightning.max:
		var alive := living()
		if not alive.is_empty():
			lightning.hits += 1
			if lightning.all:
				for enemy: Dictionary in alive:
					strike(enemy, lightning.damage, 3)
			else:
				strike(alive[rng.randi_range(0, alive.size() - 1)], lightning.damage, 3)
	_wave_passives(groups, counts, depth, total)


func _wave_passives(groups: Array, counts: Array, depth: int, total: int) -> void:
	var hero: Dictionary = party[active]
	_weapon_meters(hero, total)
	var combo_score: int = chain_blocks * depth if depth > 1 else total
	var staff_bonus := floori(stat(1) / 5.0) if active == 0 else 0
	var three := groups.any(func(group: Dictionary) -> bool: return group.cells.size() == 3)
	var shield := gear_value(hero, "combo_shield")
	if shield > 0.0 and (depth > 1 or groups.any(func(group: Dictionary) -> bool: return group.cells.size() >= 4)):
		_status("Invincible", shield)
	if gear_value(hero, "lucky_seven") > 0.0:
		lucky_matches[active] += groups.size()
		while lucky_matches[active] >= 7:
			lucky_matches[active] -= 7
			fight_luck[active] += int(gear_value(hero, "lucky_seven"))
			_tell("Lucky 7! Luck +1")
	for entry: Dictionary in equipped(hero):
		for passive: Dictionary in Data.EQUIPMENT[entry.id].passives:
			match passive.trigger:
				"combo_score":
					if combo_score >= passive.threshold:
						_hit_random(passive.amount + staff_bonus)
				"combo_with_fire":
					if combo_score >= passive.threshold:
						_hit_random(passive.amount + staff_bonus + (passive.bonus if counts[0] > 0 else 0))
				"element_combo":
					var color: int = passive.color
					var element_score: int = chain_counts[color] * depth if depth > 1 else counts[color]
					if counts[color] > 0 and element_score >= passive.threshold:
						_hit_random(passive.amount + staff_bonus)
				"match_3", "garbage_cleared_match":
					if (three if passive.trigger == "match_3" else board.wave_hit_garbage):
						for color in 6:
							if counts[color] > 0:
								_gain(color, passive.amount)
				"sun_moon_match":
					var amount := 0
					for color: int in [3, 5]:
						amount += passive.amount if counts[color] == 3 else (counts[color] * passive.amount if counts[color] > 3 else 0)
					if amount > 0:
						for color in 6:
							_gain(color, amount)
				"blocks_cleared", "element_blocks_cleared":
					var fire: bool = passive.trigger == "element_blocks_cleared"
					entry.progress += counts[passive.color] if fire else total
					while entry.progress >= passive.threshold:
						entry.progress -= passive.threshold
						_hit_random(passive.amount, 0 if fire else -1)


# Each cleared block from the active hero's matches (chains included) fills their weapon meters; a
# full meter strikes and keeps the leftover blocks.
func _weapon_meters(hero: Dictionary, total: int) -> void:
	var list := weapons(hero)
	for k in list.size():
		var entry: Dictionary = list[k]
		var info: Array = Data.EQUIPMENT[entry.id].strike
		var damage: int = info[1] + entry.get("sharp", 0)
		entry.meter = entry.get("meter", 0) + total
		while entry.meter >= info[0]:
			var alive := living()
			if alive.is_empty():
				break
			entry.meter -= info[0]
			var focus := weapon_target(alive)
			weapon_struck.emit(k, focus, alive.size(), damage)
			strike(alive[focus], damage)


func weapon_target(alive: Array) -> int:
	return lowest_hp(alive) if weapon_lowest else clampi(target, 0, alive.size() - 1)


func _hit_random(amount: int, element := -1) -> void:
	var alive := living()
	if not alive.is_empty():
		strike(alive[rng.randi_range(0, alive.size() - 1)], amount, element)


# Base mana for a single (non-chain) match of `count` blocks of one colour: a lone 3-match pays 1,
# anything bigger one per block. Easier tiers get more through their higher Mana stat.
static func match_mana(count: int, lone := true) -> int:
	return 1 if count <= 3 and lone else count


func _gain(color: int, amount: int) -> void:
	if amount <= 0:
		return
	if bonus:
		bonus_mana[color] += amount
	elif active == 0:
		resources[0][color] = mini(max_mana(), resources[0][color] + amount)
	else:
		resources[1][color] = mini(meter_max(color), resources[1][color] + amount)
		decay[color] = 7.0


# React awards resources once per completed chain from the accumulated color counts.
func _on_chain_end(_chain: int) -> void:
	if chain_waves == 0:
		return
	var combo := chain_waves > 1
	var gain_bonus := maxi(0, floori(stat(3) / 15.0))
	var potion_bonus := mana_bonus if active == 0 and not bonus else 0
	var gains := [0, 0, 0, 0, 0, 0]
	for i in 6:
		var count: int = chain_counts[i] - chain_starved[i]
		if count < 3:
			continue
		var base: int = count * chain_depth if combo else match_mana(count, chain_blocks == 3)
		gains[i] = base + gain_bonus + potion_bonus
	var matched: bool = gains.any(func(value: int) -> bool: return value > 0)
	if matched and mana_bonus_all and potion_bonus > 0:
		for i in 6:
			if gains[i] == 0:
				gains[i] = potion_bonus
	if matched and not bonus and has_gear(party[active], "rainbow-boots") and time < RAINBOW_SECONDS:
		var sum := 0
		for value: int in gains:
			sum += value
		gains.fill(sum)
	for i in 6:
		_gain(i, gains[i])
	if active == 0 and mana_bonus > 0 and not bonus:
		mana_bonus_matches -= 1
		if mana_bonus_matches <= 0:
			mana_bonus = 0
			mana_bonus_all = false
	if not bonus:
		if has_effect("Fire Storm"):
			var burned := 0
			for color: int in storm_colors:
				burned += chain_counts[color]
			if burned > 0:
				for enemy: Dictionary in living():
					strike(enemy, burned, 0)
		for enemy: Dictionary in living():
			if enemy.id == "shaman":
				enemy.matches += chain_waves
				while enemy.matches >= 3:
					enemy.matches -= 3
					board.add_garbage(8, 1, "normal", "shaman")
		if board.filled_rows() == 1:
			for entry: Dictionary in equipped(party[active]):
				for passive: Dictionary in Data.EQUIPMENT[entry.id].passives:
					if passive.trigger == "single_row" and not entry.used:
						entry.used = true
						_hit_random(passive.amount)
						_tell(Data.EQUIPMENT[entry.id].name)
	chain_counts = [0, 0, 0, 0, 0, 0]
	chain_starved = [0, 0, 0, 0, 0, 0]
	chain_blocks = 0
	chain_waves = 0
	chain_depth = 0
	_check_victory()


func _heal(amount: int) -> void:
	var hero: Dictionary = party[active]
	hero.hp = mini(hero.max_hp, hero.hp + amount)


func _player_damage(amount: int, magic := false, attacker := {}) -> void:
	if amount <= 0 or not result.is_empty() or bonus:
		return
	if has_effect("Invincible"):
		return
	if pet_out:
		pet.hp = maxi(0, pet.hp - amount)
		if pet.hp <= 0:
			pet_out = false
			_tell("The raccoon is hurt and runs back!")
		return
	var hero: Dictionary = party[active]
	if not magic:
		if not attacker.is_empty():
			if has_effect("Leap"):
				_tell("Leaped clear!")
				return
			if rng.randf() * 100.0 < stat(2) / 3.0:
				_tell("Dodged!")
				return
		var protection: int = int(gear_value(hero, "defense")) + current_armor()
		if active == 1:
			protection += resources[1][1]
			resources[1][1] = maxi(0, resources[1][1] - amount)
		amount = maxi(0, amount - protection)
	if switch_progress > 0:
		amount *= 2
	taken[active] += mini(amount, hero.hp)
	hero.hp = maxi(0, hero.hp - amount)
	if hero.hp <= 0:
		for entry: Dictionary in equipped(hero):
			if not entry.used and Data.EQUIPMENT[entry.id].passives.any(func(passive: Dictionary) -> bool: return passive.trigger == "would_die"):
				entry.used = true
				hero.hp = maxi(1, floori(hero.max_hp * 0.1))
				_tell("Second chance!")
				break
	if hero.hp <= 0:
		result = "defeat"
		return
	if not magic and not attacker.is_empty():
		var thorns := int(gear_value(hero, "thorns")) * (2 if has_gear(hero, "spiked-helmet") else 1)
		var counter := 0
		if active == 1 and resources[1][4] > 0:
			counter = resources[1][4] + (resources[1][2] if has_effect("Riposte") else 0)
			if not (riposte_keep and has_effect("Riposte")):
				resources[1][4] = 0
		var reflect := leaf_reflect if has_effect("Leaf Shield") else 0
		strike(attacker, counter + thorns + reflect, 2 if reflect > 0 and counter == 0 and thorns == 0 else -1)


# direct is false for damage over time (burning), which doesn't trigger on-hit reactions like thorns.
func strike(enemy: Dictionary, amount: int, element := -1, direct := true) -> void:
	if enemy.hp <= 0 or amount <= 0:
		return
	if empowered:
		amount = ceili(amount * Data.RITUAL_POWER)
	amount = floori(amount * damage_mult)
	if skull_fury():
		amount *= 2
	if element == 0 and enemy.id in ["fire_lizard", "dragon"]:
		amount = floori(amount * 0.5)
	if element in enemy.barrier:
		return
	# Armor softens every hit but never blocks it entirely: a damaging hit always deals at least 1.
	if armored(enemy):
		amount = maxi(1, amount - enemy.armor)
	if amount <= 0:
		return
	var before: int = enemy.hp
	enemy.hp = maxi(0, enemy.hp - amount)
	if before > 0 and enemy.hp == 0:
		kills += 1
	enemy.hurt = time + 0.35
	if direct and enemy.get("thorns", 0) > 0:
		_player_damage(enemy.thorns)
	match enemy.id:
		"crystal_bat":
			# Every direct hit (one per damage event, the defeating hit included) chips off a crystal.
			if direct:
				board.add_garbage(1, 1, "normal", enemy.id)
		"troll":
			if enemy.hp > 0:
				enemy.rage = time + Data.TROLL_RAGE
		"owl_man":
			enemy.hits += 1
			if enemy.hp > 0 and enemy.hits % Data.OWL_STUN_HITS == 0:
				enemy.stun = maxf(enemy.stun, time + Data.OWL_STUN)
				enemy.charge = 0.0
				_tell("The Owl Man is stunned!")
		"carnivorous_plant":
			if enemy.hp == 0:
				for fly: Dictionary in living():
					if fly.id == "fly":
						fly.hp = 0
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


# Blocks pressed against the ceiling, or garbage stuck above it.
func squished() -> bool:
	return not bonus and (board.pressed() or board.settled_overflow() > 0)


# Shape of the garbage _garbage() drops: a full-width row block, or a 4-wide piece.
static func garbage_shape(kind := "normal", rows := 0) -> Dictionary:
	return {"width": 8 if rows > 0 else 4, "height": maxi(1, rows), "kind": kind, "count": 1}


# What a charging move will do, mirroring _attack: damage (with "up to" when it depends on the
# board), garbage pieces and status effects. Used for the enemy intent preview.
static func intent(enemy_id: String, attack: Array, strength := 0, bonus := 0) -> Dictionary:
	var damage: int = attack[3] if attack.size() > 3 else 0
	var parameter: int = attack[4] if attack.size() > 4 else 0
	var hits := damage > 0
	var conditional := false
	var magic := false
	var garbage: Array = []
	var effects: Array = []
	var times := 1
	match attack[2]:
		"magic":
			magic = true
		"magic_garbage":
			magic = true
			garbage.append(garbage_shape("normal", parameter))
		"garbage":
			garbage.append(garbage_shape("normal", parameter))
		"leech":
			effects.append("Heal")
		"crystal_cave":
			garbage.append({"width": 1, "height": 1, "kind": "normal", "count": 3})
		"poison_drop":
			garbage.append({"width": 3, "height": 1, "kind": "poison", "count": 1})
			effects.append("Poison")
		"curl":
			garbage.append(garbage_shape())
			effects.append("Armor")
		"boulder":
			garbage.append(garbage_shape("tough", 2))
		"stomp":
			garbage.append(garbage_shape("normal", 1))
		"giant_stomp":
			conditional = true
			effects.append("Slam")
		"curse":
			effects.append("Curse")
		"bomb":
			effects.append("Bomb")
		"confusion":
			garbage.append({"width": 3, "height": 1, "kind": "confusion", "count": 1})
			effects.append_array(["Confuse", "Burn"])
		"goop":
			effects.append("Goop")
		"ooze":
			garbage.append({"width": 3, "height": 1, "kind": "slime", "count": 1})
		"summon":
			effects.append("Summon")
		"ignite", "blight":
			effects.append("Ignite")
		"garbage_burn":
			effects.append("Burn")
		"fire_breathe":
			var breath := garbage_shape("fire", 1)
			breath.count_max = 3
			garbage.append(breath)
			effects.append("Burn")
		"graveyard":
			garbage.append({"width": Board.COLS, "height": 1, "kind": "bone", "count": 1})
		"egg":
			garbage.append({"width": 2, "height": 2, "kind": "egg", "count": 1})
		"web":
			effects.append_array(["Web", "Swap"])
		"venom":
			effects.append("Venom")
		"block_sun":
			effects.append("Sand")
		"pinch", "chomp", "swipe", "feather", "pincer":
			conditional = true
		"barrier":
			effects.append("Barrier")
		"elemental_blast":
			hits = true
			conditional = true
			magic = true
		"tail":
			var sweep := garbage_shape("normal", 3)
			sweep.height_max = 4
			garbage.append(sweep)
		"trick":
			garbage.append(garbage_shape("trick", 1))
		"grow":
			effects.append("Strength")
		"chase":
			garbage.append(garbage_shape("normal", 1))
			effects.append("Haste")
		"sand_spit":
			garbage.append(garbage_shape("sand", maxi(1, parameter)))
		"bind":
			hits = false
			effects.append("Bind")
			if enemy_id == "magma_snake":
				garbage.append(garbage_shape("normal", 1))
		"sun_charge":
			effects.append("Charge")
		"bull_charge":
			conditional = true
			effects.append("Burn")
		"flutter":
			garbage.append({"width": 1, "height": 3, "kind": "normal", "count": 1})
		"pixie":
			effects.append("Haste")
		"burn":
			effects.append("Burn")
		"disease_bite":
			effects.append("Disease")
		"hex":
			effects.append("Hex")
		"eat_garbage":
			effects.append("Feast")
			garbage.append({"width": 1, "height": 1, "kind": "normal", "count": 2})
		"dice":
			effects.append("Dice")
		"thorn_up":
			garbage.append(garbage_shape())
			effects.append("Thorns")
		"thorn_volley":
			# One damage per thorn; enemy_intent fills in the real count (it's only used with 2+).
			hits = true
			damage = 2
		"sun_flutter":
			garbage.append({"width": 2, "height": 1, "kind": "sun", "count": 2})
		"sun_pixie":
			effects.append("Haste")
		"flurry":
			times = maxi(1, parameter)
		"bonk":
			garbage.append(garbage_shape("normal", parameter))
			effects.append("Stun")
		"pellets":
			garbage.append({"width": 3, "height": 1, "kind": "normal", "count": 3})
		"hex_bolt":
			magic = true
			garbage.append({"width": Board.COLS, "height": 1, "kind": "normal", "count": parameter})
		"seal":
			effects.append("Seal")
		"consume":
			effects.append("Strength")
		"vine_lash":
			times = maxi(1, parameter)
			garbage.append({"width": Board.COLS, "height": 1, "kind": "normal", "count": 2})
	return {"damage": damage + strength + bonus if hits else 0, "times": times, "magic": magic, "up_to": conditional and hits, "garbage": garbage, "effects": effects}


# Intent for a living enemy, with board-dependent values filled in from the current board.
# Rows a living enemy's Chomp will bite if anything is in them when it lands (none when nobody is
# winding one up). Chomp hits when board.top_occupied(3).
const CHOMP_ROWS := 3


func chomp_rows() -> int:
	if not result.is_empty():
		return 0
	for enemy: Dictionary in living():
		if enemy.attack[2] == "chomp":
			return CHOMP_ROWS
	return 0


# Rows that must hold a block to dodge a charging Swipe (none when nobody is winding one up).
# Swipe hits when not board.top_occupied(SWIPE_ROWS).
const SWIPE_ROWS := 3


func swipe_rows() -> int:
	if not result.is_empty():
		return 0
	for enemy: Dictionary in living():
		if enemy.attack[2] == "swipe":
			return SWIPE_ROWS
	return 0


func enemy_intent(enemy: Dictionary) -> Dictionary:
	var info := intent(enemy.id, enemy.attack, enemy.strength, enemy.bonus)
	if enemy.attack[2] == "elemental_blast":
		info.damage = _count_color(enemy.marker)
		info.up_to = false
	if enemy.attack[2] == "thorn_volley":
		info.damage = enemy.thorns + enemy.strength + enemy.bonus
	if enemy.attack[2] == "consume":
		info.strength_gain = flies_alive()
	if enraged(enemy):
		info.damage *= 2
	return info


func _attack(enemy: Dictionary) -> void:
	var attack: Array = enemy.attack
	var damage: int = attack[3] if attack.size() > 3 else 0
	var parameter: int = attack[4] if attack.size() > 4 else 0
	var magic := false
	var hits := damage > 0
	var times := 1
	board.attacker = enemy.id
	var alive := living()
	enemy_moved.emit(alive.find(enemy), alive.size(), enemy.id, attack[0])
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
			enemy.hp = mini(enemy.max_hp, enemy.hp + maxi(1, parameter))
		"crystal_cave":
			for i in 3:
				board.add_garbage(1, 1, "normal", enemy.id)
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
				board.pending_hazards.append(board.push_down)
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
			# Re-igniting refreshes the duration and lights any new pieces; the burn rate stays 1 per tick.
			if not board.garbage.is_empty():
				for piece: Dictionary in board.garbage.values():
					piece.ignited = true
				_debuff("Garbage burn", 60.0)
		"fire_breathe":
			for i in rng.randi_range(1, 3):
				_garbage("fire", 1)
		"blight":
			board.mark_color("ignite", [0, 5])
		"graveyard":
			board.pending_hazards.append(board.replace_bottom_with_bone.bind(enemy.id))
		"egg":
			board.add_garbage(2, 2, "egg")
		"web":
			board.mark_cells("web", 3)
			if party.size() == 2 and party[1 - active].hp > 0:
				_switch(1 - active)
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
			hits = not board.top_occupied(SWIPE_ROWS)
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
		"disease_bite":
			disease += parameter
		"hex":
			hex_color = rng.randi_range(0, 5)
			hex_until = time + Data.HEX_SECONDS
			_tell("Hex on %s blocks!" % (Data.WIZARD_COLORS if active == 0 else Data.WARRIOR_COLORS)[hex_color])
		"eat_garbage":
			var eaten := 0
			feasting = true
			for id: int in board.garbage.keys():
				if board.garbage.has(id) and board.garbage[id].kind != "chest":
					board._convert(id, false)
					eaten += 1
			feasting = false
			damage = eaten * Data.FEAST_DAMAGE
			hits = damage > 0
			for i in 2:
				board.add_garbage(1, 1, "normal", enemy.id)
			_tell("The Raccoon Witch eats %d garbage block%s!" % [eaten, "" if eaten == 1 else "s"])
		"dice":
			var action := rng.randi_range(0, 2)
			var amount := witch_die(enemy.luck)
			match action:
				0:
					damage = amount
					hits = true
				1:
					board.add_garbage(amount, 1, "normal", enemy.id)
				2:
					enemy.luck += amount
			_tell("Rolled %d: %s" % [amount, ["Attack", "Garbage", "Luck up"][action]])
		"pincer":
			hits = not board.destroy_top_color(2)
		"thorn_up":
			enemy.thorns += 1
			_garbage()
		"thorn_volley":
			damage = enemy.thorns
			hits = damage > 0
			enemy.thorns = 0
		"sun_flutter":
			for i in 2:
				board.add_garbage(2, 1, "sun")
		"sun_pixie":
			_debuff("Pixie dust", Data.PIXIE_TIME)
		"flurry":
			times = maxi(1, parameter)
		"bonk":
			_garbage("normal", parameter)
			_debuff("Stunned", Data.PLAYER_STUN)
		"pellets":
			for i in 3:
				board.add_garbage(3, 1)
		"hex_bolt":
			magic = true
			for i in parameter:
				_garbage("normal", 1)
		"seal":
			_debuff("Sealed", Data.SEAL_TIME)
		"consume":
			var eaten := 0
			for fly: Dictionary in living():
				if fly.id == "fly":
					fly.hp = 0
					eaten += 1
			enemy.strength += eaten
			if eaten > 0:
				_tell("The plant ate %d %s!" % [eaten, "fly" if eaten == 1 else "flies"])
		"vine_lash":
			times = maxi(1, parameter)
			for i in 2:
				_garbage("normal", 1)
		_:
			push_error("Missing enemy attack: %s" % attack[2])
	if hits:
		var total: int = (damage + enemy.strength + enemy.bonus) * (2 if enraged(enemy) else 1)
		if total > 0 and not has_effect("Invincible") and _makeshift_block():
			times = 0
		for i in times:
			if not result.is_empty():
				break
			_player_damage(total, magic, enemy)
		enemy.bonus = 0
	if enemy.hp > 0:
		_choose_attack(enemy, attack[2] in ["garbage_burn", "bull_charge", "block_sun", "pinch", "sun_charge"])


# The Rabbit Witch's amount die: each point of her Luck makes a 4+ 1% likelier.
func witch_die(luck: int) -> int:
	var roll := rng.randi_range(1, 6)
	if roll < 4 and rng.randf() * 100.0 < luck:
		roll = rng.randi_range(4, 6)
	return roll


# Makeshift Shield: the first enemy attack that would hurt you each fight is blocked whole.
func _makeshift_block() -> bool:
	for entry: Dictionary in equipped(party[active]):
		if entry.id == "makeshift-shield" and not entry.used:
			entry.used = true
			_tell("Makeshift Shield blocked it!")
			return true
	return false


# Passive timers: the Bomb's self-destruct fuse and the Carnivorous Plant's flies. They run in real time
# on every difficulty, slow down with Slow and Time potions, and keep running while the enemy is stunned.
func _enemy_timers(speed: float) -> void:
	for enemy: Dictionary in enemies:
		if enemy.id == "zombie_raccoon" and enemy.hp <= 0 and not living().is_empty():
			enemy.revive += STEP * speed
			if enemy.revive >= Data.ZOMBIE_REVIVE:
				enemy.revive = 0.0
				enemy.hp = enemy.max_hp
				enemy.disease = 0
				enemy.charge = 0.0
				_tell("The Zombie Raccoon claws its way back up!")
	for enemy: Dictionary in living():
		if not result.is_empty():
			return
		if enemy.id == "bomb":
			enemy.fuse -= STEP * speed
			if enemy.fuse <= 0.0:
				enemy.fuse = 0.0
				var alive := living()
				enemy_moved.emit(alive.find(enemy), alive.size(), enemy.id, "Self-Destruct")
				_tell("The Bomb self-destructed!")
				enemy.hp = 0
				_player_damage(Data.BOMB_BLAST, true)
				pick_target(target)
		elif enemy.id == "carnivorous_plant":
			enemy.flies -= STEP * speed
			if enemy.flies <= 0.0:
				enemy.flies += Data.FLY_SPAWN
				var room := Data.MAX_ENEMIES - living().size()
				for i in mini(Data.FLY_COUNT, room):
					_spawn("fly")
				if room > 0:
					_tell("Flies swarm to the plant!")


func _count_color(color: int) -> int:
	var count := 0
	for y in Board.PLAYABLE:
		for block: Variant in board.grid[y]:
			if block != null and block.get("color", -1) == color and block.get("mark") not in ["sand", "wolf"] and not block.has("claimed"):
				count += 1
	return count



func pet_alive() -> bool:
	return not pet.is_empty() and pet.hp > 0


# Who holding Q brings in: Wizard -> Warrior -> companion -> Wizard (skipping anyone who is down).
# Returns a hero index, PET, or -1 when nobody can come in.
func next_fighter() -> int:
	var other := 1 - active
	var other_up: bool = party.size() == 2 and party[other].hp > 0
	if pet_out:
		return other if other_up else active
	if other_up and (active == 0 or not pet_alive()):
		return other
	if pet_alive():
		return PET
	return -1


func _switch(next := -1) -> void:
	if next < 0:
		next = next_fighter()
	if next < 0:
		return
	pet_out = next == PET
	if not pet_out:
		active = next
	switch_cooldown = maxf(2.0, 15.0 * (1.0 - stat(4) / 100.0))
	switch_progress = 0.0
	_tell("Raccoon ready" if pet_out else ("Wizard ready" if active == 0 else "Warrior ready"))


func ability(slot: int) -> String:
	if pet_out:
		return BITE if slot == 0 else ""
	return ability_for(active, slot)


# How many ability boxes the field fighter has.
func ability_count() -> int:
	return 1 if pet_out else party[active].abilities.size()


# The ability in a hero's slot for this fight (Power Suit may upgrade one).
func ability_for(hero_index: int, slot: int) -> String:
	var list: Array = party[hero_index].abilities
	if slot < 0 or slot >= list.size():
		return ""
	return suited[hero_index].get(list[slot], list[slot]) if hero_index < 2 else list[slot]


func ability_name(id: String) -> String:
	if id == BITE:
		return "Bite"
	if ritual(id):
		return (Data.SPELLS[id][0] if Data.SPELLS.has(id) else Data.SKILLS[id][0]).replace(" lv 2", " lv 3")
	return Data.SPELLS[id][0] if Data.SPELLS.has(id) else Data.SKILLS[id][0]


func spell_cost(id: String) -> Dictionary:
	var costs: Dictionary = Data.SPELLS[id][1].duplicate()
	var burning := has_gear(party[0], "breastplate-of-mana-burning")
	for color: int in costs:
		if burning:
			costs[color] = maxi(1, ceili(costs[color] * 0.5))
		if has_effect("Venom"):
			costs[color] += 1
	return costs


func cooldown_left(slot: int) -> float:
	var id := ability(slot)
	if pet_out:
		return maxf(0.0, pet_ready - time)
	if pending_cooldowns[active].has(id):
		return -1.0
	return maxf(0.0, cooldowns[active].get(id, 0.0) - time)


func can_cast(slot: int) -> bool:
	var id := ability(slot)
	if id == "" or bonus or webs > 0 or not result.is_empty() or cooldown_left(slot) != 0.0:
		return false
	if active == 0 and not pet_out:
		var costs := spell_cost(id)
		for color: int in costs:
			if resources[0][color] < costs[color]:
				return false
	return not living().is_empty()


func _speed_cooldown(base: float) -> float:
	return Data.cooldown(base, stat(4) + (resources[1][3] if active == 1 else 0))


func cast(slot: int) -> bool:
	if not can_cast(slot):
		return false
	var id := ability(slot)
	var focus := clampi(target, 0, living().size() - 1)
	var count := living().size()
	if pet_out:
		_bite(living()[focus])
		_tell("Bite")
		ability_used.emit(id, focus, count)
		_check_victory()
		return true
	for other: Dictionary in living():
		if other.id == "blob":
			other.strength += 1
	if active == 0:
		var costs := spell_cost(id)
		for color: int in costs:
			resources[0][color] -= costs[color]
		var levels := []
		for color in 6:
			levels.append(level(color))
		var wait := _speed_cooldown(Data.spell_cooldown(id, levels)) * (Data.RITUAL_COOLDOWN if ritual(id) else 1.0)
		empowered = ritual(id)
		if id.begins_with("leaf-shield"):
			pending_cooldowns[0][id] = ["Leaf Shield", wait]
		else:
			cooldowns[0][id] = time + wait
		_cast_spell(id)
		if _repeat() and not living().is_empty():
			_cast_spell(id)
	else:
		var skill: Array = Data.SKILLS[id]
		var wait := _speed_cooldown(skill[1]) * (Data.RITUAL_COOLDOWN if ritual(id) else 1.0)
		empowered = ritual(id)
		if skill[4].has("buff"):
			pending_cooldowns[1][id] = [skill[0].trim_suffix(" lv 2"), wait]
		else:
			cooldowns[1][id] = time + wait
		var meters: Array = resources[1].duplicate()
		_use_skill(id, skill[4])
		if _repeat() and not living().is_empty():
			# The repeat uses the same meters as the first use; they're spent only once.
			var after: Array = resources[1].duplicate()
			for i in 6:
				resources[1][i] = meters[i]
			_use_skill(id, skill[4])
			for i in 6:
				resources[1][i] = after[i]
	empowered = false
	_tell(ability_name(id) + (" x2" if repeated else ""))
	ability_used.emit(id, focus, count)
	_check_victory()
	return true


# The raccoon's Bite: a little damage and Disease that keeps eating at the foe.
func _bite(enemy: Dictionary) -> void:
	pet_ready = time + Data.BITE_COOLDOWN
	enemy.disease += Data.BITE_DISEASE
	strike(enemy, Data.BITE_DAMAGE)


# Ring of Repeat: the next spell or skill after activating it happens twice.
var repeated := false
func _repeat() -> bool:
	repeated = has_effect("Repeat")
	effects.erase("Repeat")
	return repeated


func _cast_spell(id: String) -> void:
	var upgraded := id.ends_with("-2")
	var alive := living()
	var enemy: Dictionary = alive[clampi(target, 0, alive.size() - 1)]
	match id.trim_suffix("-2"):
		"fireball":
			strike(enemy, 5 if upgraded else level(0), 0)
			if upgraded and rng.randf() < 0.5 and enemy.hp > 0:
				enemy.burn = time + 15.0
		"leaf-shield":
			armor = level(2)
			leaf_reflect = 2 if upgraded else 0
			leaf_extend = 3.0 if upgraded else float(level(4))
			_status("Leaf Shield", 7.0 * level(4))
		"cleanse":
			for effect: String in DEBUFFS:
				effects.erase(effect)
			bind = 0
			cleanse_heal = upgraded
			_status("Cleanse", 25.0 + level(1) - 3)
			disease = 0
		"lightning-ball":
			var damage := 5 + level(3) - 3
			for other: Dictionary in alive:
				strike(other, damage, 3)
			lightning = {"damage": 3 if upgraded else ceili(damage / 2.0), "hits": 0, "max": 3 if upgraded else 2, "all": upgraded}
			_status("Lightning Ball", 10.0)
		"fire-storm":
			storm_colors = [0, 4] if upgraded else [0]
			_status("Fire Storm", 30.0 + (level(0) - 3) * 2)
		"void-out":
			var erased := board.erase_row(not upgraded)
			if upgraded:
				var costs: Dictionary = Data.SPELLS[id][1]
				for color: int in erased:
					if costs.has(color):
						_gain(color, 2)
		"slow":
			spell_slow = 1.0 if upgraded else 0.5
			_status("Slow", 30.0)
		"rainbow-blast":
			for color in 6:
				_hit_random((3 if upgraded else 2) + floori(level(color) / 2.0), color)


func _use_skill(id: String, flags: Dictionary) -> void:
	if flags.has("buff"):
		if flags.has("energize"):
			energize_mult = flags.energize
			_status("Energize", flags.buff)
		else:
			riposte_keep = flags.get("keep", false)
			_status("Riposte", flags.buff)
		return
	var hero: Dictionary = party[1]
	var meters: Array = resources[1]
	var alive := living()
	var targets: Array = alive if flags.get("all", false) else [alive[clampi(target, 0, alive.size() - 1)]]
	var crit_chance := minf(100.0, meters[0] * 10.0 * flags.get("crit_mult", 1))
	var stun_chance := minf(100.0, meters[5] * 10.0 * flags.get("stun_mult", 1) * gear_mult(hero, "stun_chance"))
	var defense := int(gear_value(hero, "defense"))
	var spent_armor := 0
	if flags.get("armor", false):
		spent_armor = current_armor()
		effects.erase("Leaf Shield")
		effects.erase("Armor potion")
	for enemy: Dictionary in targets:
		var crit := rng.randf() * 100.0 < crit_chance
		var damage: int = floori(flags.base * 2 * gear_mult(hero, "crit_damage")) if crit else flags.base
		damage += meters[2] * flags.get("power_mult", 0) + spent_armor
		if flags.get("add_crit", false):
			damage += meters[0]
		var chance := stun_chance
		if flags.get("bash", false):
			damage += meters[2] + meters[1] + defense
			if flags.get("bash_stun", false):
				chance = minf(100.0, chance + (meters[1] + defense) * 10.0)
		if damage > 0 and rng.randf() * 100.0 < chance:
			damage += floori(damage * (gear_mult(hero, "stun_damage") - 1.0))
			enemy.stun = maxf(enemy.stun, time) + damage * 3.0 * flags.get("stun_time", 1)
		strike(enemy, damage)
		if crit:
			_tell("Critical!")
	meters[0] = 0
	if not flags.get("keep_power", false):
		meters[2] = 0
	if not flags.get("keep_stun", false):
		meters[5] = 0
	if flags.has("self"):
		_player_damage(flags.self, true)


func use_potion(slot: int) -> bool:
	if bonus or slot < 0 or slot >= potions.size() or not result.is_empty():
		return false
	var hero: Dictionary = party[active]
	var effect: Dictionary = Data.POTIONS[potions[slot]][3]
	if effect.has("heal"):
		if hero.hp >= hero.max_hp:
			return false
		_heal(effect.heal)
	elif effect.has("mana"):
		mana_bonus = effect.mana
		mana_bonus_matches = effect.matches
		mana_bonus_all = effect.get("all", false)
	elif effect.has("slow"):
		potion_slow = effect.slow / 100.0
		_status("Time potion", effect.duration)
	elif effect.has("armor"):
		potion_armor = effect.armor
		_status("Armor potion", effect.duration)
	elif effect.has("shrink"):
		shrunk = active
		_status("Shrunk", effect.shrink)
	_tell(Data.POTIONS[potions[slot]][0])
	potions.remove_at(slot)
	for entry: Dictionary in equipped(hero):
		for passive: Dictionary in Data.EQUIPMENT[entry.id].passives:
			if passive.trigger == "potion_use":
				_heal(passive.amount)
	return true


const GEAR_KEYS := ["E", "R", "F"]


# The active hero's gear abilities (one per item kind, boots, helmet, then rings), at most one per hotkey.
func gear_actives() -> Array:
	var list := []
	var seen := {}
	for entry: Dictionary in equipped(party[active]):
		if Data.EQUIPMENT[entry.id].has("active") and not seen.has(entry.id):
			seen[entry.id] = true
			list.append(entry)
	return list.slice(0, GEAR_KEYS.size())


func gear_active() -> Dictionary:
	var list := gear_actives()
	return list[0] if not list.is_empty() else {}


# Seconds until a gear ability is ready: 0 when ready, -1 when used up (or no such ability).
func gear_wait(index := 0) -> float:
	var list := gear_actives()
	if index < 0 or index >= list.size():
		return -1.0
	var entry: Dictionary = list[index]
	var active_def: Dictionary = Data.EQUIPMENT[entry.id].active
	# Copies (two rings, or Ring of Enhancement) each add their uses.
	if gear_uses.get(entry.id, 0) >= active_def.get("uses", 1 << 30) * gear_count(party[active], entry.id):
		return -1.0
	return maxf(0.0, gear_ready.get(entry.id, 0.0) - time)


func use_gear(index := 0) -> bool:
	if bonus or not result.is_empty() or gear_wait(index) != 0.0:
		return false
	var entry: Dictionary = gear_actives()[index]
	var active_def: Dictionary = Data.EQUIPMENT[entry.id].active
	match active_def.kind:
		"saw":
			var lowest := -1
			var bottom := -1
			for id: int in board.garbage:
				var piece: Dictionary = board.garbage[id]
				if piece.has("converting") or piece.cells.is_empty():
					continue
				var y: int = board.piece_span(id).end.y
				if y > bottom:
					bottom = y
					lowest = id
			if lowest < 0:
				_tell("No garbage to saw")
				return false
			board._convert(lowest, true)
		"repeat":
			if has_effect("Repeat"):
				return false
	gear_uses[entry.id] = gear_uses.get(entry.id, 0) + 1
	gear_ready[entry.id] = time + active_def.get("cooldown", 0.0)
	if active_def.duration > 0.0:
		_status(active_def.name, active_def.duration)
	_tell(active_def.name)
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
	if stunned() or not board.swap():
		return false
	if spines:
		_player_damage(2, true)
	return true


func _check_victory() -> void:
	if result.is_empty() and not bonus and living().is_empty():
		result = "victory"


func slow_factor() -> float:
	var factor := 1.0
	if has_effect("Slow"):
		factor *= 1.0 - spell_slow
	if has_effect("Time potion"):
		factor *= 1.0 - potion_slow
	return maxf(0.0, factor)


func advance(fast: bool, switching: bool) -> void:
	if not result.is_empty():
		return
	time += STEP
	message_time = maxf(0.0, message_time - STEP)
	chain_time = maxf(0.0, chain_time - STEP)
	switch_cooldown = maxf(0.0, switch_cooldown - STEP)
	for side in 2:
		for id: String in pending_cooldowns[side].keys():
			var entry: Array = pending_cooldowns[side][id]
			if not has_effect(entry[0]):
				cooldowns[side][id] = time + entry[1]
				pending_cooldowns[side].erase(id)
	if switching and next_fighter() >= 0 and switch_cooldown <= 0.0:
		switch_progress += STEP
		if switch_progress >= maxf(1.0, 5.0 - 0.2 * stat(4)):
			_switch()
	else:
		switch_progress = 0.0
	if not has_effect("Energize"):
		for i in 6:
			decay[i] -= STEP
			if decay[i] <= 0.0:
				resources[1][i] = maxi(0, resources[1][i] - 1)
				decay[i] += 7.0
	fast_held = fast
	if fast:
		fast_locked = true
	if bonus:
		bonus_time -= STEP
		board.advance(STEP, FAST_RISE if fast_locked else RISE_SPEED * Data.SPEED_SCALE[difficulty])
		if bonus_time <= 0.0:
			bonus_time = 0.0
			result = "bonus"
		return
	var speed: float = Data.SPEED_SCALE[difficulty] * slow_factor()
	var rise_speed := FAST_RISE if fast_locked else RISE_SPEED * speed * (1.6 if has_effect("Haste") else 1.0) * (Data.PIXIE_RISE if has_effect("Pixie dust") else 1.0)
	if has_effect("Crushed"):
		rise_speed = 0.0
	board.minimum = min_match()
	board.flash_short = has_effect("Sealed") and board.minimum == 4
	board.reveal_hang = Board.GARBAGE_HANG + gear_value(party[active], "garbage_hang")
	board.advance(STEP, rise_speed)
	_check_victory()
	if not result.is_empty():
		return
	squish_time = squish_time + STEP if squished() else 0.0
	if squished() and not board.busy():
		var interval := 0.5 * 100.0 / maxf(1.0, 100.0 - gear_value(party[active], "squish_reduction"))
		interval *= maxf(0.1, 1.0 - 0.2 * board.settled_overflow())
		pressure += STEP
		if pressure >= interval:
			pressure -= interval
			if difficulty > Data.NO_SQUISH_DAMAGE:
				_player_damage(1, true)
	else:
		pressure = 0.0
	if disease > 0 and not has_effect("Cleanse"):
		disease_time += STEP
		if disease_time >= Data.DISEASE_SECONDS:
			disease_time -= Data.DISEASE_SECONDS
			_player_damage(disease, true)
	for enemy: Dictionary in living():
		if enemy.disease > 0:
			enemy.disease_time += STEP
			if enemy.disease_time >= Data.DISEASE_SECONDS:
				enemy.disease_time -= Data.DISEASE_SECONDS
				strike(enemy, enemy.disease, -1, false)
	_check_victory()
	if not result.is_empty():
		return
	status_tick -= STEP
	if status_tick <= 0.0:
		status_tick += 3.0
		if not has_effect("Cleanse"):
			var poison := board.garbage.values().any(func(piece: Dictionary) -> bool: return piece.kind == "poison")
			var burning := has_effect("Burning") or has_effect("Searing burn") or garbage_ignited()
			var fire := board.garbage.values().any(func(piece: Dictionary) -> bool: return piece.kind in ["fire", "confusion"])
			var burn := 1 if burning or fire else 0
			# Boots of Firewalking: burning hurts on every third tick, 1 damage per 9s.
			if burn > 0 and active < party.size() and gear_value(party[active], "burn_slow") > 0.0:
				burn_ticks += 1
				burn = 1 if burn_ticks % Data.BURN_SLOW_TICKS == 0 else 0
			_player_damage((1 if poison else 0) + burn + (bind_damage if bind > 0 else 0) + board.mark_count("ignite"), true)
		if party.size() > 0 and has_gear(party[0], "breastplate-of-mana-burning"):
			for i in 6:
				resources[0][i] = maxi(0, resources[0][i] - 1)
		for enemy: Dictionary in living():
			if enemy.burn > time:
				strike(enemy, 1, -1, false)
	_enemy_timers(slow_factor())
	var early := 1.0
	if time < EARLY_SLOW_TIME:
		early = maxf(0.0, 1.0 - gear_value(party[active], "early_slow") / 100.0)
	for enemy: Dictionary in living():
		if not result.is_empty():
			break
		if enemy.hp > 0 and enemy.stun <= time:
			enemy.charge += STEP * speed * early
			if enemy.charge + 0.00001 >= enemy.attack[1]:
				_attack(enemy)
				board.attacker = ""
	_check_victory()
