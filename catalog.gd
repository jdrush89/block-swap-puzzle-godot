extends RefCounted

const REGIONS := ["Forest", "Desert", "Cave", "Volcano"]
const POOLS := [
	["wolf", "sprite", "hyena", "velociraptor", "mantis", "fishcrow", "owl_man", "goblin_wizard"],
	["armadillo", "vulture", "sand_worm", "golem", "cactadillo", "sun_sprite"],
	["bat", "shadow", "slime", "troll", "goblin_wizard", "crystal_bat"],
	["flameo", "fire_ant", "magma_snake", "fire_lizard", "imp", "bomb"],
]
const ELITES := [["trex", "loki"], ["utahraptor", "giant_worm"], ["blob", "giant"], ["phoenix", "bull"]]
const BOSSES := ["spider_wolf", "crab", "shaman", "dragon"]
const STARTERS := ["wolf", "armadillo", "wolf", "flameo"]
const DIFFICULTIES := ["Very Easy", "Easy", "Medium", "Hard", "Wizard"]
const PLAYER_SCALE := [4.0, 3.0, 2.0, 1.0, 0.75]
# Extra Vitality multiplier on top of PLAYER_SCALE (Very Easy heroes get 25% more HP).
const VITALITY_SCALE := [1.25, 1.0, 1.0, 1.0, 1.0]
const SPEED_SCALE := [0.5, 0.5, 0.667, 1.0, 1.25]
const DEFAULT_DIFFICULTY := 3 # Hard: the standard experience
const RETRY_DIFFICULTY := 3 # tiers below this retry a lost fight instead of ending the run
const FULL_HP_RETRY := 1 # tiers up to this retry at full HP
const NO_SQUISH_DAMAGE := 0 # tiers up to this take no squish damage
const WIZARD_COLORS := ["Fire", "Water", "Leaf", "Sun", "Wind", "Moon"]
const WARRIOR_COLORS := ["Crit", "Shield", "Power", "Speed", "Counter", "Stun"]
const ELEMENT_GLYPHS := ["fire", "water", "leaf", "sun", "wind", "moon"]
const WARRIOR_GLYPHS := ["spark", "shield", "sword", "bolt", "counter", "stun"]
const STAT_NAMES := ["Vitality", "Strength", "Dexterity", "Mana", "Speed", "Luck"]
const STAT_KEYS := ["vitality", "strength", "dexterity", "mana", "speed", "luck"]
const WIZARD_STATS := [6, 1, 3, 10, 4, 5]
const WARRIOR_STATS := [8, 5, 2, 5, 3, 4]
const WIZARD_GROWTH := [1, 1, 1, 2, 1, 1]
const WARRIOR_GROWTH := [2, 2, 1, 1, 1, 1]
const RARITIES := ["common", "uncommon", "rare", "heroic"]
const RARITY_COLORS := {"common": Color("#a9a6bd"), "uncommon": Color("#4ade80"), "rare": Color("#60a5fa"), "heroic": Color("#c084fc")}
# Weapon meter text, kept in sync with each weapon's "strike": [blocks, damage] by the regression tests.
static func strike_text(info: Array) -> String:
	return "Weapon meter: %d damage every %d blocks cleared." % [info[1], info[0]]


const SLOT_NAMES := {"helmet": "Helmet", "boots": "Boots", "chest": "Chest", "ring": "Ring", "trinket": "Trinket", "1h_weapon": "One-Handed", "2h_weapon": "Two-Handed"}
const FORGE_COSTS := {"common": 10, "uncommon": 25, "rare": 50}
const MAX_POTIONS := 3
const BELT_POTIONS := 6 # the Koala Witch's Potion Belt
const POTION_PRICE := 30
const BONUS_SECONDS_PER_ENEMY := 7.0

# Equipment record mirrors React lib/equipment.ts. Passive triggers:
# combo_score, combo_with_fire, element_combo, match_3, garbage_cleared_match,
# sun_moon_match, blocks_cleared, element_blocks_cleared, single_row, potion_use, would_die.
const EQUIPMENT := {
	"gnarled-staff": {"name": "Gnarled Staff", "slot": "2h_weapon", "rarity": "common", "price": 0, "only": "wizard", "strike": [12, 1], "stats": {},
		"text": "1 damage to a random enemy on combos of 5 or more. Weapon meter: 1 damage every 12 blocks cleared.",
		"passives": [{"trigger": "combo_score", "threshold": 5, "effect": "damage", "amount": 1}]},
	"rusty-sword": {"name": "Rusty Sword", "slot": "1h_weapon", "rarity": "common", "price": 0, "only": "", "strike": [10, 1], "stats": {},
		"text": "Strikes a random enemy for 1 for every 10 blocks cleared. Weapon meter: 1 damage every 10 blocks cleared.",
		"passives": [{"trigger": "blocks_cleared", "threshold": 10, "effect": "damage", "amount": 1}]},
	"sturdy-helmet": {"name": "Sturdy Helmet", "slot": "helmet", "rarity": "common", "price": 40, "only": "", "stats": {"defense": 1}, "text": "Provides 1 defense.", "passives": []},
	"boots-of-agility": {"name": "Boots of Agility", "slot": "boots", "rarity": "common", "price": 40, "only": "", "stats": {"dexterity": 3}, "text": "Raises Dexterity by 3.", "passives": []},
	"running-boots": {"name": "Running Boots", "slot": "boots", "rarity": "common", "price": 40, "only": "", "stats": {"speed": 3}, "text": "Speed +3.", "passives": []},
	"breastplate-of-vitality": {"name": "Breastplate of Vitality", "slot": "chest", "rarity": "common", "price": 45, "only": "", "stats": {"vitality": 3}, "text": "Gives +3 Vitality.", "passives": []},
	"tabard-of-wizardry": {"name": "Tabard of Wizardry", "slot": "chest", "rarity": "common", "price": 40, "only": "", "stats": {"mana": 3}, "text": "Gives +3 Mana.", "passives": []},
	"rabbits-foot": {"name": "Rabbit's Foot", "slot": "trinket", "rarity": "common", "price": 40, "only": "", "stats": {"luck": 5}, "text": "Increases Luck by 5.", "passives": []},
	"wand-of-fire": {"name": "Wand of Fire", "slot": "1h_weapon", "rarity": "common", "price": 50, "only": "wizard", "strike": [14, 1], "stats": {"fire_power": 2},
		"text": "1 damage for Fire combos of 5 or more. +2 Fire power. Weapon meter: 1 damage every 14 blocks cleared.",
		"passives": [{"trigger": "element_combo", "threshold": 5, "color": 0, "effect": "damage", "amount": 1}]},
	"wand-of-sun": {"name": "Wand of Sun", "slot": "1h_weapon", "rarity": "common", "price": 50, "only": "wizard", "strike": [14, 1], "stats": {"sun_power": 2},
		"text": "1 damage for Sun combos of 5 or more. +2 Sun power. Weapon meter: 1 damage every 14 blocks cleared.",
		"passives": [{"trigger": "element_combo", "threshold": 5, "color": 3, "effect": "damage", "amount": 1}]},
	"wand-of-water": {"name": "Wand of Water", "slot": "1h_weapon", "rarity": "common", "price": 50, "only": "wizard", "strike": [14, 1], "stats": {"water_power": 2},
		"text": "1 damage for Water combos of 5 or more. +2 Water power. Weapon meter: 1 damage every 14 blocks cleared.",
		"passives": [{"trigger": "element_combo", "threshold": 5, "color": 1, "effect": "damage", "amount": 1}]},
	"breastplate-of-thorns": {"name": "Breastplate of Thorns", "slot": "chest", "rarity": "common", "price": 50, "only": "", "stats": {"thorns": 1}, "text": "Deals 1 damage to attackers when they hurt you.", "passives": []},
	"fire-sword": {"name": "Fire Sword", "slot": "1h_weapon", "rarity": "common", "price": 55, "only": "warrior", "strike": [10, 1], "stats": {},
		"text": "1 fire damage to a random enemy for every 5 red blocks cleared. Weapon meter: 1 damage every 10 blocks cleared.",
		"passives": [{"trigger": "element_blocks_cleared", "threshold": 5, "color": 0, "effect": "fire_damage", "amount": 1}]},
	"frog-boots": {"name": "Frog Boots", "slot": "boots", "rarity": "common", "price": 45, "only": "", "stats": {}, "passives": [],
		"text": "Active (E): Leap, dodging all attacks for 5 seconds. 120s cooldown.",
		"active": {"name": "Leap", "kind": "dodge_all", "duration": 5.0, "cooldown": 120.0}},
	"ring-of-purity": {"name": "Ring of Purity", "slot": "ring", "rarity": "common", "price": 45, "only": "", "stats": {},
		"text": "+1 base mana from matches that clear garbage.",
		"passives": [{"trigger": "garbage_cleared_match", "effect": "bonus_mana", "amount": 1}]},
	"boots-of-growth": {"name": "Boots of Growth", "slot": "boots", "rarity": "common", "price": 50, "only": "", "stats": {"exp_bonus": 10}, "text": "Gain +10% experience.", "passives": []},
	"ring-of-potions": {"name": "Ring of Potions", "slot": "ring", "rarity": "uncommon", "price": 70, "only": "", "stats": {},
		"text": "Heals 5 HP when a potion is used.",
		"passives": [{"trigger": "potion_use", "effect": "heal", "amount": 5}]},
	"gnarled-fire-staff": {"name": "Gnarled Fire Staff", "slot": "2h_weapon", "rarity": "uncommon", "price": 60, "only": "wizard", "strike": [10, 1], "stats": {},
		"text": "1 damage on combos of 5 or more; 2 extra if the combo included Fire. Weapon meter: 1 damage every 10 blocks cleared.",
		"passives": [{"trigger": "combo_with_fire", "threshold": 5, "effect": "damage", "amount": 1, "bonus": 2}]},
	"relic-of-peace": {"name": "Relic of Peace", "slot": "trinket", "rarity": "uncommon", "price": 50, "only": "", "stats": {},
		"text": "Once per fight, 10 damage to a random enemy when the board is down to a single row.",
		"passives": [{"trigger": "single_row", "effect": "damage", "amount": 10, "once": true}]},
	"unsquishable-breastplate": {"name": "Unsquishable Breastplate", "slot": "chest", "rarity": "uncommon", "price": 60, "only": "", "stats": {"squish_reduction": 50}, "text": "Halves the rate of ceiling squish damage.", "passives": []},
	"necklace-of-regeneration": {"name": "Necklace of Regeneration", "slot": "trinket", "rarity": "uncommon", "price": 70, "only": "", "stats": {"heal_after_fight": 5}, "text": "Heals 5 HP after each fight.", "passives": []},
	"spiked-helmet": {"name": "Spiked Helmet", "slot": "helmet", "rarity": "uncommon", "price": 70, "only": "", "stats": {"thorns": 1}, "text": "+1 thorns and doubles thorn damage.", "passives": []},
	"alpha-crown": {"name": "Alpha Crown", "slot": "helmet", "rarity": "uncommon", "price": 65, "only": "", "stats": {"vitality": 2, "strength": 2, "dexterity": 2, "mana": 2, "speed": 2, "luck": 2}, "text": "Raises all stats by 2.", "passives": []},
	"dire-axe": {"name": "Dire Axe", "slot": "2h_weapon", "rarity": "uncommon", "price": 85, "only": "warrior", "strike": [10, 2], "stats": {"crit_damage": 1.5}, "text": "Critical hits deal 1.5x damage. Weapon meter: 2 damage every 10 blocks cleared.", "passives": []},
	"mana-ring-of-3s": {"name": "Mana Ring of 3s", "slot": "ring", "rarity": "rare", "price": 90, "only": "", "stats": {},
		"text": "Gives an extra mana when matching 3.",
		"passives": [{"trigger": "match_3", "effect": "bonus_mana", "amount": 1}]},
	"boots-of-quickening": {"name": "Boots of Quickening", "slot": "boots", "rarity": "rare", "price": 90, "only": "", "stats": {}, "passives": [],
		"text": "Active (E): +60 Dexterity for 30 seconds. Once per fight.",
		"active": {"name": "Quickening", "kind": "stat_boost", "stat": 2, "amount": 60, "duration": 30.0, "uses": 1}},
	"rainbow-boots": {"name": "Rainbow Boots", "slot": "boots", "rarity": "rare", "price": 165, "only": "", "stats": {"rainbow": 30}, "text": "For the first 30 seconds of each fight, every match counts as all mana types.", "passives": []},
	"concussive-hammer": {"name": "Concussive Hammer", "slot": "2h_weapon", "rarity": "rare", "price": 200, "only": "warrior", "strike": [9, 3], "stats": {"stun_chance": 1.5, "stun_damage": 1.5}, "text": "1.5x stun chance. Attacks that stun do 1.5x damage. Weapon meter: 3 damage every 9 blocks cleared.", "passives": []},
	"necklace-of-second-chances": {"name": "Necklace of Second Chances", "slot": "trinket", "rarity": "rare", "price": 180, "only": "", "stats": {},
		"text": "Once per fight, prevent death and restore 10% max HP.",
		"passives": [{"trigger": "would_die", "effect": "heal", "amount": 10, "once": true}]},
	"breastplate-of-mana-burning": {"name": "Breastplate of Mana Burning", "slot": "chest", "rarity": "rare", "price": 200, "only": "wizard", "stats": {"mana_burn": 1}, "text": "Mana constantly drains. Spells require half mana.", "passives": []},
	"staff-of-dreams-and-nightmares": {"name": "Staff of Dreams and Nightmares", "slot": "2h_weapon", "rarity": "heroic", "price": 300, "only": "wizard", "strike": [10, 2], "stats": {},
		"text": "2 damage on combos of 5 or more. Sun or Moon matches grant mana of all colors. Weapon meter: 2 damage every 10 blocks cleared.",
		"passives": [{"trigger": "combo_score", "threshold": 5, "effect": "damage", "amount": 2}, {"trigger": "sun_moon_match", "effect": "all_mana", "amount": 1}]},
	# Items from the enemy/item design chart.
	"ring-of-repeat": {"name": "Ring of Repeat", "slot": "ring", "rarity": "rare", "price": 130, "only": "", "stats": {}, "passives": [],
		"text": "Active: your next spell or skill happens twice. Once per fight.",
		"active": {"name": "Repeat", "kind": "repeat", "duration": 3600.0, "uses": 1}},
	"ring-of-enhancement": {"name": "Ring of Enhancement", "slot": "ring", "rarity": "rare", "price": 140, "only": "", "stats": {}, "passives": [],
		"text": "Copies the effect of your other ring. Does nothing without another ring."},
	"pin-of-succession": {"name": "Pin of Succession", "slot": "trinket", "rarity": "uncommon", "price": 65, "only": "", "stats": {"combo_shield": 3.0}, "passives": [],
		"text": "A combo (a chain, or a match of 4 or more) makes you invincible for 3 seconds."},
	"wings-of-righteousness": {"name": "Wings of Righteousness", "slot": "trinket", "rarity": "uncommon", "price": 60, "only": "", "stats": {"garbage_hang": 1.0}, "passives": [],
		"text": "Blocks from cleared garbage hang for an extra second before falling."},
	"sawtooth-helm": {"name": "Sawtooth Helm", "slot": "helmet", "rarity": "uncommon", "price": 70, "only": "", "stats": {}, "passives": [],
		"text": "Active: clears the lowest garbage block. Once per fight.",
		"active": {"name": "Saw", "kind": "saw", "duration": 0.0, "uses": 1}},
	"lucky-7-necklace": {"name": "Lucky 7 Necklace", "slot": "trinket", "rarity": "common", "price": 45, "only": "", "stats": {"lucky_seven": 1}, "passives": [],
		"text": "Every 7th match raises Luck by 1 for the rest of the fight."},
	"sacrificial-robes": {"name": "Sacrificial Robes", "slot": "chest", "rarity": "rare", "price": 150, "only": "wizard", "stats": {"sacrifice_elements": 1}, "passives": [],
		"text": "Every 5 damage you take raises all elemental stats by 1 for the rest of the fight."},
	"sacrificial-breastplate": {"name": "Sacrificial Breastplate", "slot": "chest", "rarity": "rare", "price": 150, "only": "", "stats": {"sacrifice_strength": 1}, "passives": [],
		"text": "Every 5 damage you take raises Strength by 1 for the rest of the fight."},
	"boots-of-endless-growth": {"name": "Boots of Endless Growth", "slot": "boots", "rarity": "rare", "price": 160, "only": "", "stats": {"growth": 1}, "passives": [],
		"text": "Gain 1 in a random stat after each fight."},
	"slippers-of-growth": {"name": "Slippers of Growth", "slot": "boots", "rarity": "rare", "price": 140, "only": "wizard", "stats": {"element_growth": 1}, "passives": [],
		"text": "Gain 1 in a random elemental stat after each fight."},
	"ring-of-wealth": {"name": "Ring of Wealth", "slot": "ring", "rarity": "rare", "price": 100, "only": "", "stats": {"fight_gold": 20}, "passives": [],
		"text": "Gain +20 gold from each fight."},
	"shrunken-head": {"name": "Shrunken Head", "slot": "trinket", "rarity": "common", "price": 50, "only": "", "stats": {"early_slow": 20}, "passives": [],
		"text": "Enemy attacks charge 20% slower for the first minute of each fight."},
	"battered-shield": {"name": "Battered Shield", "slot": "1h_weapon", "rarity": "common", "price": 40, "only": "", "stats": {"defense": 1}, "passives": [],
		"text": "Provides 1 defense."},
	"makeshift-shield": {"name": "Makeshift Shield", "slot": "1h_weapon", "rarity": "common", "price": 45, "only": "", "stats": {}, "passives": [],
		"text": "Blocks the first enemy attack that would hurt you each fight."},
	"ornate-buckler": {"name": "Ornate Buckler", "slot": "1h_weapon", "rarity": "uncommon", "price": 60, "only": "", "stats": {"defense": 2}, "passives": [],
		"text": "Provides 2 defense."},
	"tower-shield": {"name": "Tower Shield", "slot": "1h_weapon", "rarity": "rare", "price": 110, "only": "", "stats": {"defense": 3}, "passives": [],
		"text": "Provides 3 defense."},
	"power-suit": {"name": "Power Suit", "slot": "chest", "rarity": "heroic", "price": 280, "only": "", "stats": {"power_suit": 1}, "passives": [],
		"text": "Each fight, one random spell or skill you know is upgraded to its level 2 version for that fight."},
	# Event items: never sold, dropped or forged (price 0 keeps them out of every pool).
	"strange-shrunken-head": {"name": "Strange Shrunken Head", "slot": "trinket", "rarity": "uncommon", "price": 0, "only": "", "stats": {"luck": -5, "mana": 10}, "passives": [],
		"text": "-5 Luck, +10 Mana."},
	"sandworm-scale": {"name": "Sandworm Scale", "slot": "trinket", "rarity": "uncommon", "price": 0, "only": "", "stats": {"mana": 5}, "passives": [],
		"text": "+5 Mana."},
	"sandworm-reins": {"name": "Sandworm Reins", "slot": "trinket", "rarity": "uncommon", "price": 0, "only": "", "stats": {"speed": 4}, "passives": [],
		"text": "+4 Speed."},
	"boots-of-firewalking": {"name": "Boots of Firewalking", "slot": "boots", "rarity": "rare", "price": 0, "only": "", "stats": {"burn_slow": 3}, "passives": [],
		"text": "Burning hurts a third as often: 1 damage every 9s instead of every 3s."},
	"compass": {"name": "Compass", "slot": "trinket", "rarity": "rare", "price": 0, "only": "", "stats": {}, "passives": [],
		"text": "On the map, use it once to travel to any node in the next column, ignoring paths. It is spent when used."},
	"divining-rod": {"name": "Divining Rod", "slot": "trinket", "rarity": "rare", "price": 0, "only": "", "stats": {"gold_find": 10}, "passives": [],
		"text": "+10% gold from fights."},
	"book-of-the-dead": {"name": "Book of the Dead", "slot": "trinket", "rarity": "heroic", "price": 0, "only": "", "stats": {"death_surge": 20}, "passives": [],
		"text": "+20% to all of the wearer's stats for each enemy that dies, for the rest of that fight."},
	"koala-wand": {"name": "Koala's Wand", "slot": "1h_weapon", "rarity": "rare", "price": 0, "only": "wizard", "strike": [10, 1], "stats": {"mana": 10},
		"text": "Stolen from the Koala Witch. +10 Mana. Weapon meter: 1 damage every 10 blocks cleared.", "passives": []},
	"witch-cauldron": {"name": "Witch's Cauldron", "slot": "trinket", "rarity": "rare", "price": 0, "only": "", "stats": {"cauldron": 1}, "passives": [],
		"text": "Stolen from the Raccoon Witch. A potion brews after every fight won (if the belt has room)."},
	"rabbit-knife": {"name": "Rabbit's Knife", "slot": "1h_weapon", "rarity": "rare", "price": 0, "only": "warrior", "strike": [9, 2], "stats": {"luck": 5},
		"text": "Stolen from the Rabbit Witch. +5 Luck. Weapon meter: 2 damage every 9 blocks cleared.", "passives": []},
	"trash-charm": {"name": "Trash Charm", "slot": "trinket", "rarity": "heroic", "price": 0, "only": "", "stats": {"garbage_strike": 5}, "passives": [],
		"text": "Dropped by the Raccoon Witch. Each garbage block you clear hits a random enemy for 5."},
	"rabbit-mask": {"name": "Rabbit Mask", "slot": "trinket", "rarity": "heroic", "price": 0, "only": "", "stats": {"rabbit_mask": 1}, "passives": [],
		"text": "Dropped by the Rabbit Witch. Adds half the wearer's Dexterity to their Strength."},
	"great-skull-helm": {"name": "Great Skull Helm", "slot": "helmet", "rarity": "heroic", "price": 0, "only": "", "stats": {"defense": 2, "strength": 3, "disease": 1, "skull_blocks": 4}, "passives": [],
		"text": "+2 Defense, +3 Strength. The wearer starts each fight with 1 Disease. Skull blocks appear; matching one doubles the wearer's damage for 60s."},
	"staff-of-the-moon": {"name": "Staff of the Moon", "slot": "2h_weapon", "rarity": "heroic", "price": 320, "only": "wizard", "strike": [10, 2], "stats": {},
		"text": "2 damage on combos of 5 or more. Moon matches of 5 or more deal 10 extra damage. Weapon meter: 2 damage every 10 blocks cleared.",
		"passives": [{"trigger": "combo_score", "threshold": 5, "effect": "damage", "amount": 2}, {"trigger": "element_combo", "threshold": 5, "color": 5, "effect": "damage", "amount": 10}]},
}
const STARTER_GEAR := ["gnarled-staff", "rusty-sword"]

# Potion record: name, rarity, description, effect.
const POTIONS := {
	"health_potion": ["Health Potion", "common", "Heals 10 HP", {"heal": 10}],
	"mana_potion": ["Mana Potion", "common", "+5 mana to the next match", {"mana": 5, "matches": 1}],
	"time_potion": ["Time Potion", "common", "Slows board and enemies 50% for 20s", {"slow": 50, "duration": 20.0}],
	"armor_potion": ["Armor Potion", "common", "5 armor for 30s", {"armor": 5, "duration": 30.0}],
	"greater_health_potion": ["Greater Health Potion", "uncommon", "Heals 20 HP", {"heal": 20}],
	"greater_mana_potion": ["Greater Mana Potion", "uncommon", "+5 mana for the next 2 matches", {"mana": 5, "matches": 2}],
	"greater_time_potion": ["Greater Time Potion", "uncommon", "Slows board and enemies 60% for 30s", {"slow": 60, "duration": 30.0}],
	"greater_armor_potion": ["Greater Armor Potion", "uncommon", "10 armor for 45s", {"armor": 10, "duration": 45.0}],
	"rare_health_potion": ["Rare Health Potion", "rare", "Heals 40 HP", {"heal": 40}],
	"rare_mana_potion": ["Rare Mana Potion", "rare", "+10 mana for the next 2 matches", {"mana": 10, "matches": 2}],
	"rare_time_potion": ["Rare Time Potion", "rare", "Slows board and enemies 75% for 45s", {"slow": 75, "duration": 45.0}],
	"rare_armor_potion": ["Rare Armor Potion", "rare", "15 armor for 90s", {"armor": 15, "duration": 90.0}],
	"heroic_health_potion": ["Heroic Health Potion", "heroic", "Heals 60 HP", {"heal": 60}],
	"heroic_mana_potion": ["Heroic Mana Potion", "heroic", "+10 to all mana for the next 2 matches", {"mana": 10, "matches": 2, "all": true}],
	"heroic_time_potion": ["Heroic Time Potion", "heroic", "Stops board and enemies for 60s", {"slow": 100, "duration": 60.0}],
	"heroic_armor_potion": ["Heroic Armor Potion", "heroic", "30 armor for 120s", {"armor": 30, "duration": 120.0}],
	"shrink_potion": ["Shrink Potion", "rare", "Halves Strength and doubles Dexterity for 5 minutes", {"shrink": 300.0}],
}
# Potions only events hand out: never found after fights or stocked in shops.
const MAX_TRINKETS := 2 # trinkets a hero can wear at once
const EVENT_POTIONS := ["shrink_potion"]
const SHARPEN := 2 # the desert soldiers' sharpening: extra weapon meter damage
const BURN_SLOW_TICKS := 3 # Boots of Firewalking: burning hurts on every third status tick
const PLANT_AMBUSH := 0.35 # chance per later Fight that the fed Carnivorous Plant ambushes you
const PLANT_SCALE := 1.5 # the grown plant's HP multiplier
const DISEASE_SECONDS := 10.0 # each Disease stack costs 1 HP this often
const SKULL_FURY := 60.0 # seconds of double damage after matching a skull block
const COMPANION_HP := 5 # the rescued raccoon's HP (it recovers fully between fights)
const BITE_DAMAGE := 2 # the raccoon's Bite: damage, then Disease stacks on the bitten foe
const BITE_DISEASE := 2
const BITE_COOLDOWN := 120.0
const WOLF_BLOCKS := 0.06 # Pack Tactics: chance a new block is a wolf block (wolves only match wolves)
const PACK_DAMAGE := 5 # each wolf-block match hits every foe for this much
# The witch sisters (Koala, Raccoon, Rabbit): what each asks for, and what beating her drops.
const WITCHES := ["koala", "raccoon", "rabbit"]
const WITCH_DROPS := {"koala": "potion-belt", "raccoon": "trash-charm", "rabbit": "rabbit-mask"}
const WITCH_GOLD := 50 # the Raccoon Witch's asking price
const WITCH_CATCH := 0.5 # chance a witch catches you stealing and fights
const WITCH_BLESSING := 3 # fights a witch's gift lasts
const HEX_SECONDS := 30.0 # the Koala Witch's Hex: each block of the hexed colour you clear costs 1 HP
const FEAST_DAMAGE := 5 # Eat Garbage: damage per garbage block eaten
# The sisters' ritual raises lv 2 abilities to lv 3: stronger and quicker to recharge.
const RITUAL_POWER := 1.5 # damage and timed effects
const RITUAL_COOLDOWN := 0.75
const ZOMBIE_REVIVE := 120.0 # seconds before a fallen Zombie Raccoon gets back up
const CURSED_BLOCKS := 0.01 # chance a new block is cursed after destroying the dragon skull
const DEATH_SURGE := 0.2 # Book of the Dead: stats gained per enemy death
const SHRINE_FAVOR := 1.2 # shrines after refusing to pray


# Map and pause note for an event effect that lasts some fights.
static func event_effect_text(entry: Dictionary) -> String:
	match entry.get("type", ""):
		"damage_reduction":
			return "%d%% less damage" % roundi((1.0 - entry.value) * 100.0)
		"speed_reduction":
			return "-%d speed" % entry.value
		"extra_enemy":
			return "%s joins the fight" % ENEMIES[entry.id][0]
		"start_burn":
			return "start Burning"
	return entry.get("type", "")

# Shrine record: name, description, weight, stat bonuses indexed like STAT_KEYS.
const SHRINES := {
	"luck": ["Shrine of Luck", "+20 Luck for the next 3 fights", 1.0, [0, 0, 0, 0, 0, 20]],
	"vitality": ["Shrine of Vitality", "+10 Vitality for the next 3 fights", 1.0, [10, 0, 0, 0, 0, 0]],
	"mana": ["Shrine of Mana", "+20 Mana for the next 3 fights", 1.0, [0, 0, 0, 20, 0, 0]],
	"dexterity": ["Shrine of Dexterity", "+20 Dexterity for the next 3 fights", 1.0, [0, 0, 20, 0, 0, 0]],
	"strength": ["Shrine of Strength", "+15 Strength for the next 3 fights", 1.0, [0, 15, 0, 0, 0, 0]],
	"speed": ["Shrine of Speed", "+30 Speed for the next 3 fights", 1.0, [0, 0, 0, 0, 30, 0]],
	"hero": ["Shrine of the Hero", "+5 to all stats for the next 3 fights", 0.3, [5, 5, 5, 5, 5, 5]],
}

const EVENTS := [
	{"id": "water-mirage", "name": "Water Mirage", "region": 1,
		"text": "You see what looks like a spring in the middle of the desert.",
		"choices": [
			{"label": "Check it out", "text": "The spring vanishes into a blue gem. Gain 200 gold, but deal 25% less damage next fight.",
				"gold": 200, "effects": [{"type": "damage_reduction", "value": 0.75, "fights": 1}]},
			{"label": "Ignore it", "text": "You harvest water from a cactus. Gain +3 Water element level, but lose 4 speed next fight.",
				"element": [1, 3], "effects": [{"type": "speed_reduction", "value": 4, "fights": 1}]},
		]},
	{"id": "carnivorous-plant", "name": "Carnivorous Plant", "region": 0, "needs": "branch",
		"text": "A large carnivorous plant blocks your path.",
		"choices": [
			{"id": "feed", "label": "Feed it a potion", "cost": "potion",
				"text": "It swells and burps out a random piece of equipment, then lets you pass. You may meet it again later, bigger."},
			{"id": "cut", "label": "Try to cut it down", "cost": "weapon",
				"text": "It eats a weapon. You must backtrack to the last fork and take a different path."},
		]},
	{"id": "strange-merchant", "name": "Strange Merchant", "region": 2, "shop": true,
		"text": "A strange merchant has set up shop in the dark of the cave.",
		"choices": [
			{"id": "shrink", "label": "Shrink Potion", "price": 30, "potion": "shrink_potion", "text": "Halves Strength and doubles Dexterity for 5 minutes."},
			{"id": "head", "label": "Strange Shrunken Head", "price": 60, "item": "strange-shrunken-head", "text": "Trinket: -5 Luck, +10 Mana."},
			{"id": "tongues", "label": "3 Monster Tongues", "price": 50, "tongues": 3, "text": "A rare resource. The Blacksmith takes one in place of gold."},
		]},
	{"id": "sandworms", "name": "Sandworms Underfoot", "region": 1,
		"text": "You feel vibrations in the sand.",
		"choices": [
			{"id": "jump", "label": "Jump", "save": [2, 15], "pass_item": "sandworm-scale", "fight": "sand_worm",
				"text": "d20 + Dexterity/2 vs 15. Pass: Sandworm Scale (+5 Mana). Fail: fight sandworms."},
			{"id": "still", "label": "Stay still", "save": [1, 15], "pass_item": "sandworm-reins", "fight": "sand_worm",
				"text": "d20 + Strength/2 vs 15. Pass: Sandworm Reins (+4 Speed). Fail: fight sandworms."},
			{"id": "thrust", "label": "Thrust your weapon into the sand", "fight": "giant_worm", "reward": "loot",
				"text": "Fight a Giant Sand Worm. Win an extra piece of equipment."},
		]},
	{"id": "desert-soldiers", "name": "Soldiers in the Desert", "region": 1,
		"text": "You come across a group of soldiers in the desert. They beckon for you to give them something.",
		"choices": [
			{"id": "weapon", "label": "Give them a weapon", "cost": "weapon",
				"text": "They either sharpen it (+2 weapon meter damage) or keep it and give you Boots of Firewalking."},
			{"id": "potion", "label": "Give them a potion", "cost": "potion",
				"text": "They give you either a Compass or a Divining Rod."},
		]},
	{"id": "volcano-bomb", "name": "Bomb at the Volcano", "region": 3,
		"text": "You see a Bomb waddling toward the mouth of the volcano.",
		"choices": [
			{"id": "taunt", "label": "Taunt it away from the volcano", "effects": [{"type": "extra_enemy", "id": "bomb", "fights": 1}],
				"text": "It chases you instead: a Bomb joins your next fight."},
			{"id": "explode", "label": "Let it explode in the volcano", "effects": [{"type": "start_burn", "value": 9, "fights": 1}],
				"text": "The eruption showers you in embers: everyone starts the next fight with Burn 3."},
		]},
	{"id": "obelisk", "name": "The Obelisk", "region": 2,
		"text": "You encounter an ominous obelisk and are drawn to it. Its runes whisper of power, for a price.",
		"choices": [
			{"id": "touch", "label": "Lay your hands on the obelisk",
				"text": "Each hero forgets 1 ability and upgrades 1 other."},
		]},
	{"id": "statue", "name": "The Statue", "region": -1,
		"text": "A weathered statue of a forgotten god stands by the path. You feel it watching you.",
		"choices": [
			{"id": "pray", "label": "Pray to the statue", "item": "book-of-the-dead",
				"text": "Receive the Book of the Dead. From now on, shrines curse you, and you must accept them."},
			{"id": "refuse", "label": "Walk on without praying",
				"text": "Shrines are 20% stronger for the rest of the run."},
		]},
	{"id": "dragon-skull", "name": "Rotting Dragon Skull", "region": 3,
		"text": "You come across a rotting dragon skull that seems to beckon you.",
		"choices": [
			{"id": "take", "label": "Take the skull", "item": "great-skull-helm",
				"text": "Get the Great Skull Helm. Skull blocks will appear while it's worn."},
			{"id": "destroy", "label": "Destroy the skull",
				"text": "Your heroes gain +1 to every element. Cursed blocks start to appear in fights (1%)."},
		]},
	{"id": "koala-witch", "name": "The Koala Witch", "region": -1, "witch": "koala",
		"text": "A cute koala witch tells you she's preparing for a ritual with her sisters. She asks if you can spare a potion to help.",
		"choices": [
			{"id": "steal", "label": "Decline, and steal her wand", "item": "koala-wand",
				"text": "Take Koala's Wand (+10 Mana, Wizard). She has a 50% chance to catch you and fight."},
			{"id": "give", "label": "Give her a potion", "cost": "potion",
				"text": "She brews you a boost: +20 Mana for the next 3 fights."},
			{"id": "fight", "label": "Forbid the ritual",
				"text": "Fight the Koala Witch (50 HP). Beat her for a Potion Belt: carry 6 potions."},
		]},
	{"id": "raccoon-witch", "name": "The Raccoon Witch", "region": -1, "witch": "raccoon",
		"text": "A cute raccoon witch tells you she's preparing for a ritual with her sisters. She asks if you can spare some gold to help.",
		"choices": [
			{"id": "steal", "label": "Decline, and steal her cauldron", "item": "witch-cauldron",
				"text": "Take the Witch's Cauldron (a potion after every fight). She has a 50% chance to catch you and fight."},
			{"id": "give", "label": "Give her 50 gold", "cost": "gold",
				"text": "She returns the favour: +5 to every stat for the next 3 fights."},
			{"id": "fight", "label": "Forbid the ritual",
				"text": "Fight the Raccoon Witch (50 HP). Beat her for the Trash Charm."},
		]},
	{"id": "rabbit-witch", "name": "The Rabbit Witch", "region": -1, "witch": "rabbit",
		"text": "A cute rabbit witch tells you she's preparing for a ritual with her sisters. She asks if you can spare half your health to help.",
		"choices": [
			{"id": "steal", "label": "Decline, and steal her knife", "item": "rabbit-knife",
				"text": "Take the Rabbit's Knife (+5 Luck, Warrior). She has a 50% chance to catch you and fight."},
			{"id": "give", "label": "Give half a hero's HP", "cost": "hp",
				"text": "One hero gives up half their remaining HP for +20 Luck for the next 3 fights."},
			{"id": "fight", "label": "Forbid the ritual",
				"text": "Fight the Rabbit Witch (50 HP). Beat her for the Rabbit Mask."},
		]},
	{"id": "witch-sisters", "name": "The Witch Sisters", "region": -1, "needs": "sisters",
		"text": "The Koala, Raccoon and Rabbit witches step out together. Their ritual is ready, and it needs one more thing: an ally of yours.",
		"choices": [
			{"id": "sacrifice", "label": "Sacrifice an ally", "cost": "ally",
				"text": "The ally dies. Every ability goes up a level; lv 2 becomes lv 3, the only way there."},
			{"id": "fight", "label": "Fight all three",
				"text": "Fight the three sisters at once. Win all of their rewards."},
			{"id": "leave", "label": "Walk away",
				"text": "Nothing happens."},
		]},
	{"id": "raccoon-wolves", "name": "Raccoon Cornered by Wolves", "region": 0,
		"text": "You encounter a raccoon cornered by a pack of wolves.",
		"choices": [
			{"id": "help", "label": "Help him",
				"text": "Fight 3 wolves. Win and the raccoon joins you (5 HP, Bite: 2 damage + 2 Disease)."},
			{"id": "ignore", "label": "Do nothing", "effects": [{"type": "extra_enemy", "id": "zombie_raccoon", "fights": 1}],
				"text": "Nature's way. Gain Pack Tactics (wolf matches hit all foes for 5). A Zombie Raccoon joins the next fight."},
		]},
]

const BONUS_GARBAGE := {
	"shadow": Vector2i(8, 1), "flameo": Vector2i(8, 1), "mantis": Vector2i(8, 1), "blob": Vector2i(8, 1), "utahraptor": Vector2i(8, 1),
	"magma_snake": Vector2i(8, 1), "velociraptor": Vector2i(8, 1), "goblin_boss": Vector2i(8, 2), "giant": Vector2i(8, 2),
	"giant_worm": Vector2i(8, 2), "bull": Vector2i(8, 3), "trex": Vector2i(8, 3),
	"troll": Vector2i(8, 2), "owl_man": Vector2i(8, 2), "carnivorous_plant": Vector2i(8, 2), "goblin_wizard": Vector2i(8, 1), "bomb": Vector2i(8, 1),
}

# Enemy record: name, HP, difficulty, XP, gold, art, attack records. For enemies that come in a
# group (PACKS, the chart's "×N" rows) the difficulty is the whole group's; see difficulty().
# Attack record: name, charge seconds, behavior, optional damage and parameter.
const ENEMIES := {
	"wolf": ["Wolf", 10, 2, 10, 20, "wolf", [["Bite", 10, "damage", 2], ["Lunge", 10, "garbage"]]],
	"bat": ["Bat", 7, 5, 20, 40, "bat", [["Leech", 18, "leech", 1], ["Poison Drop", 8, "poison_drop"]]],
	"armadillo": ["Armadillo", 10, 2, 10, 20, "armadillo", [["Curl", 10, "curl"], ["Rollout", 10, "damage", 2]]],
	"golem": ["Golem", 30, 8, 30, 60, "golem", [["Boulder", 40, "boulder"], ["Stomp", 30, "stomp", 2]]],
	"shadow": ["Shadow", 30, 9, 35, 65, "", [["Curse", 10, "curse"], ["Nightfall", 12, "magic_garbage", 2, 1]]],
	"fire_lizard": ["Fire Lizard", 25, 10, 25, 50, "fire-lizard", [["Bomb", 12, "bomb"]]],
	"imp": ["Imp Trickster", 25, 10, 30, 55, "trickster-imp", [["Fiery Confusion", 10, "confusion"], ["Trick Stab", 10, "damage", 2]]],
	"slime": ["Slime", 40, 10, 35, 60, "slime", [["Goop", 8, "goop"], ["Ooze", 12, "ooze", 3]]],
	"slime_jr": ["Slime Jr.", 40, 10, 35, 60, "slime-jr", [["Goop", 8, "goop"], ["Ooze", 12, "ooze", 2]]],
	"baby_slime": ["Baby Slime", 40, 10, 35, 60, "baby-slime", [["Goop", 8, "goop"], ["Ooze", 12, "ooze", 1]]],
	"goblin_jr": ["Little Goblin Jr", 10, 15, 5, 10, "goblin-jr", [["Quick Strike", 5, "garbage", 2]]],
	"goblin_boss": ["Goblin Boss", 50, 17, 40, 70, "goblin-boss", [["Smash", 15, "garbage", 4, 2], ["Call Reinforcements", 20, "summon"]]],
	"bone_dragon": ["Bone Dragon", 80, 30, 120, 250, "bone-dragon", [["Blight", 15, "blight"], ["Graveyard", 18, "graveyard"]]],
	"dragon": ["Dragon", 80, 30, 100, 200, "dragon", [["Ignite", 15, "ignite"], ["Fire Breathe", 20, "fire_breathe"]]],
	"spider_wolf": ["Spider Wolf", 120, 30, 140, 260, "", [["Lay Egg", 12, "egg"], ["Web", 10, "web"]]],
	"crab": ["Cactus Crab", 130, 30, 160, 280, "", [["Block the Sun", 18, "block_sun"], ["Pinch", 5, "pinch", 6]]],
	"shaman": ["The Blind Shaman", 125, 30, 150, 270, "", [["Barrier", 16, "barrier"], ["Elemental Blast", 20, "elemental_blast"]]],
	"spiderling": ["Spiderling", 5, 1, 2, 3, "", [["Venom Bite", 8, "venom", 1]]],
	"trex": ["T-Rex", 100, 25, 60, 100, "", [["Tail Sweep", 18, "tail"], ["Chomp", 12, "chomp", 8]]],
	"blob": ["Blob", 100, 22, 60, 100, "", [["Flop", 14, "garbage", 1, 1], ["Grow", 10, "grow"]]],
	"giant": ["Giant", 80, 21, 65, 115, "", [["Titan Step", 14, "giant_stomp", 10], ["Cave-In", 12, "garbage", 4, 2]]],
	"utahraptor": ["Utahraptor", 70, 23, 70, 120, "", [["Chase", 12, "chase"], ["Swipe", 15, "swipe", 8]]],
	"giant_worm": ["Giant Sand Worm", 80, 24, 75, 130, "", [["Sand Collapse", 15, "sand_spit", 0, 2], ["Crushing Bind", 13, "bind", 3, 3]]],
	"phoenix": ["Phoenix", 60, 24, 75, 130, "", [["Feather Burst", 12, "feather", 5], ["Store Sun Power", 11, "sun_charge"]]],
	"bull": ["Flaming Bull", 70, 24, 80, 140, "", [["Charge", 12, "bull_charge", 6], ["Lava Debris", 11, "garbage", 0, 3]]],
	"sprite": ["Sprite", 8, 2, 10, 20, "", [["Flutter", 10, "flutter"], ["Pixie Dust", 14, "pixie"]]],
	"flameo": ["Flameo", 10, 2, 10, 20, "flameo", [["Kindle", 9, "garbage", 0, 1], ["Ignite", 9, "garbage_burn"]]],
	"fire_ant": ["Fire Ant", 5, 5, 12, 22, "", [["Singe", 8, "burn"], ["Ash Pile", 9, "garbage"]]],
	"magma_snake": ["Magma Snake", 30, 9, 35, 65, "", [["Ember Fang", 10, "burn", 2], ["Lava Coil", 13, "bind", 1, 1]]],
	"sand_worm": ["Sand Worm", 12, 4, 12, 25, "", [["Sand Spit", 12, "sand_spit"], ["Bind", 14, "bind", 1, 1]]],
	"velociraptor": ["Velociraptor", 15, 9, 18, 35, "", [["Claw", 8, "garbage"], ["Pounce", 25, "garbage", 1, 1]]],
	"vulture": ["Vulture", 5, 5, 15, 30, "vulture", [["Swoop", 20, "garbage"], ["Peck", 16, "damage", 1]]],
	"mantis": ["Giant Mantis", 25, 10, 30, 55, "", [["Pincer", 10, "pincer", 5], ["Drop", 12, "garbage", 0, 1]]],
	"hyena": ["Hyena", 25, 7, 20, 40, "", [["Pounce", 5, "damage", 2], ["Crushing Bite", 18, "damage", 8]]],
	"loki": ["Loki", 70, 25, 60, 100, "", [["Trick Block", 15, "trick"], ["Shadow Bolt", 12, "magic", 5]]],
	"cactadillo": ["Cactadillo", 15, 7, 20, 40, "symbol:cactadillo", [["Needle Up", 10, "thorn_up"], ["Thorn Volley", 12, "thorn_volley"]]],
	"sun_sprite": ["Sun Sprite", 8, 2, 10, 20, "symbol:sun_sprite", [["Flutter", 10, "sun_flutter"], ["Pixie Dust", 14, "sun_pixie"]]],
	"fishcrow": ["Fishcrow", 10, 9, 18, 35, "symbol:fishcrow", [["Peck Flurry", 12, "flurry", 1, 5], ["Sharpen Beak", 10, "grow"]]],
	"troll": ["Troll", 50, 17, 40, 75, "symbol:troll", [["Club", 20, "damage", 5], ["Bonk", 12, "bonk", 0, 2]]],
	"owl_man": ["Owl Man", 40, 16, 40, 70, "symbol:owl_man", [["Talon Flurry", 12, "flurry", 2, 3], ["Pellet Drop", 12, "pellets"]]],
	"bomb": ["Bomb", 20, 9, 30, 55, "symbol:bomb", [["Blast", 10, "damage", 2], ["Fuse Spark", 10, "burn"]]],
	"goblin_wizard": ["Goblin Wizard", 20, 9, 30, 55, "symbol:goblin_wizard", [["Hex Bolt", 12, "hex_bolt", 2, 2], ["Silence", 16, "seal"]]],
	"carnivorous_plant": ["Carnivorous Plant", 50, 22, 65, 120, "symbol:carnivorous_plant", [["Consume", 10, "consume"], ["Vine Lash", 14, "vine_lash", 2, 2]]],
	"fly": ["Fly", 1, 1, 1, 2, "symbol:fly", [["Buzz", 12, "damage", 1]]],
	"zombie_raccoon": ["Zombie Raccoon", 5, 3, 6, 8, "symbol:zombie_raccoon", [["Bite", 12, "disease_bite", 2, 2]]],
	"koala_witch": ["Koala Witch", 50, 15, 40, 70, "symbol:koala_witch", [["Hex", 14, "hex", 5]]],
	"raccoon_witch": ["Raccoon Witch", 50, 15, 40, 70, "symbol:raccoon_witch", [["Eat Garbage", 16, "eat_garbage"]]],
	"rabbit_witch": ["Rabbit Witch", 50, 15, 40, 70, "symbol:rabbit_witch", [["Roll the Dice", 12, "dice"]]],
	"crystal_bat": ["Crystal Bat", 9, 11, 22, 40, "symbol:crystal_bat", [["Cave In", 10, "crystal_cave"], ["Crystal Leech", 14, "leech", 2, 2]]],
}

# Enemy passives (shown with their first move in the pause menu and handled in battle.gd).
const THORNS_START := {"cactadillo": 1}
const BOMB_FUSE := 240.0 # Bomb self-destructs after 4 minutes
const BOMB_BLAST := 20
const TROLL_RAGE := 10.0 # seconds of double damage after each hit
const OWL_STUN_HITS := 3 # every third hit stuns the Owl Man and restarts its attack meter
const OWL_STUN := 2.0
const FLY_SPAWN := 60.0 # the Carnivorous Plant attracts flies every 60 seconds
const FLY_COUNT := 3
const MAX_ENEMIES := 6
const PLAYER_STUN := 3.0 # Troll's Bonk: no swapping or moving the cursor
const SEAL_TIME := 10.0 # Goblin Wizard's Silence: 3-block matches don't clear
const PIXIE_TIME := 10.0
const PIXIE_RISE := 1.5

# Listed group size for the chart's "×N" rows. Map fights favour these exact groups.
const PACKS := {"bat": 2, "sprite": 2, "vulture": 3, "velociraptor": 3, "fire_ant": 3, "cactadillo": 2, "sun_sprite": 2, "fishcrow": 3, "crystal_bat": 3}
# What each enemy move does, in the same order as the moves in ENEMIES. Damage is the base value;
# Strength (Blob's Grow, Phoenix's Sun Power, Vulture's rally) adds to it.
const MOVE_INFO := {
	"wolf": ["Bites for 2 damage.", "Drops a 4-wide garbage block."],
	"bat": ["Bites for 1 damage and heals itself 1 HP.", "Drops a 3-wide poison garbage block. You take 1 damage every 3s while poison garbage is on the board."],
	"armadillo": ["Drops a 4-wide garbage block and curls up, gaining 3 armor for 20s. Armor reduces each hit it takes by 3, to a minimum of 1. It won't curl again while its armor is up.", "Rolls into you for 2 damage."],
	"golem": ["Drops 2 rows of tough garbage. Tough garbage needs two adjacent clears to break.", "Drops a full garbage row and deals 2 damage."],
	"shadow": ["Curses 3 random blocks. Swapping a cursed block costs 1 HP.", "Drops a full garbage row and deals 2 magic damage, which ignores armor."],
	"fire_lizard": ["Plants a bomb on a block. Match it within 8s or it explodes for 5 damage. Resists fire damage."],
	"imp": ["Drops a 3-wide fiery confusion block. While it is on the board, matches need 4 blocks and you burn for 1 damage every 3s.", "Stabs for 2 damage."],
	"slime": ["Goops 2 random blocks so they can't be swapped.", "Drops a 3-wide slime garbage block and deals 3 damage. Splits into two Slime Jr. at 20 HP."],
	"slime_jr": ["Goops 2 random blocks so they can't be swapped.", "Drops a 3-wide slime garbage block and deals 2 damage. Splits into two Baby Slimes at 10 HP."],
	"baby_slime": ["Goops 2 random blocks so they can't be swapped.", "Drops a 3-wide slime garbage block and deals 1 damage."],
	"goblin_jr": ["Drops a 4-wide garbage block and deals 2 damage."],
	"goblin_boss": ["Drops 2 full garbage rows and deals 4 damage.", "Summons a Little Goblin Jr (up to 4 at once)."],
	"bone_dragon": ["Ignites every fire and moon block. Each ignited block burns you for 1 damage every 3s until it is cleared.", "Turns the bottom row into bone garbage."],
	"dragon": ["Ignites every fire block. Each ignited block burns you for 1 damage every 3s until it is cleared. Resists fire damage; rises as the Bone Dragon when defeated.", "Breathes 1 to 3 rows of fire garbage. You burn for 1 damage every 3s while fire garbage is on the board."],
	"spider_wolf": ["Lays a 2x2 egg that takes 3 adjacent clears to break. If it isn't broken within 15s it hatches a Spiderling. A Wolf joins after every 40 damage taken (twice).", "Webs 3 blocks and forces a switch to your ally. Without an ally, your abilities are locked until you make 3 matches."],
	"spiderling": ["Bites for 1 damage and poisons you with Venom for 60s, making every spell cost 1 more mana."],
	"crab": ["Blocks the sun: the most common block color turns to sand. Sand blocks only match other sand and give no mana.", "Pinches for 6 damage if your cursor is in the outer 3 columns on either side."],
	"shaman": ["Raises a barrier against two elements (shown on the shaman). Damage of those elements is blocked.", "Deals magic damage equal to the number of blocks of the marked color on your board."],
	"trex": ["Sweeps its tail, dropping 3 or 4 full garbage rows.", "Chomps for 8 damage if any block is in the top 3 rows."],
	"blob": ["Flops onto the board, dropping a full garbage row and dealing 1 damage.", "Grows, permanently gaining 1 Strength (+1 damage to every hit)."],
	"giant": ["Stomps for 10 damage and pushes the whole stack, garbage included, down 2 rows; the bottom rows sink out of sight and rise back up first. If any block is in the top row, the stack braces and the Giant takes 5 damage instead.", "Drops 2 full garbage rows and deals 4 damage."],
	"utahraptor": ["Drops a full garbage row and speeds up the rising stack for 12s.", "Swipes for 8 damage if the top 3 rows are empty. While it charges, a line marks row 3: red until a block sits above it, then green."],
	"giant_worm": ["Drops 2 full rows of sand garbage. Revealed blocks are sand, which only matches sand and gives no mana.", "Binds you for 3 damage every 3s until you make 3 matches."],
	"phoenix": ["Deals 5 damage if your cursor is within one column of the marked column.", "Stores sun power: its next hit deals 5 extra damage. Revives once at half HP with +4 Strength."],
	"bull": ["Charges for 6 damage and a searing burn (1 damage every 3s until you match water blocks). Dodge it by matching fire blocks in the last 2s of the charge.", "Drops 3 full garbage rows of lava debris."],
	"sprite": ["Drops a 1-wide, 3-tall garbage column.", "Sprinkles pixie dust, making the stack rise faster for 15s."],
	"flameo": ["Drops a full garbage row.", "Sets the garbage already on the board alight for 60s: you burn for 1 damage every 3s while any ignited piece remains. Garbage dropped later is not ignited."],
	"fire_ant": ["Sets you burning for 1 damage every 3s until you match water blocks.", "Drops a 4-wide garbage block of ash."],
	"magma_snake": ["Bites for 2 damage and sets you burning for 18s (water matches put it out). Hitting the snake also burns you.", "Drops a full garbage row and binds you for 1 damage every 3s until you make a match."],
	"sand_worm": ["Spits a full row of sand garbage. Revealed blocks are sand, which only matches sand and gives no mana.", "Binds you for 1 damage every 3s until you make a match."],
	"velociraptor": ["Drops a 4-wide garbage block.", "Drops a full garbage row and deals 1 damage."],
	"vulture": ["Drops a 4-wide garbage block.", "Pecks for 1 damage. When a vulture falls, the others gain 1 Strength and heal 3 HP."],
	"mantis": ["Destroys the green blocks in your top row. If there are none, deals 5 damage instead.", "Drops a full garbage row."],
	"hyena": ["Pounces for 2 damage. Hitting the hyena resets its charge.", "Bites for 8 damage."],
	"loki": ["Drops a full row of trick garbage that adjacent clears can't break.", "Fires a shadow bolt for 5 magic damage, which ignores armor."],
	"cactadillo": ["Grows a thorn and drops a 4-wide garbage block. Starts with 1 thorn; every hit you land on it pricks you for 1 damage per thorn.", "Fires its thorns for 1 damage each and loses them all. Only used with 2 or more thorns."],
	"sun_sprite": ["Drops two 2-wide garbage blocks that clear into Sun blocks.", "Sprinkles pixie dust, making the stack rise 50% faster for 10s."],
	"fishcrow": ["Pecks 5 times for 1 damage each.", "Sharpens its beak, permanently gaining 1 Strength (+1 damage to every peck)."],
	"troll": ["Clubs you for 5 damage. Every hit you land enrages the Troll for 10s, doubling its damage.", "Drops 2 full garbage rows and stuns you for 3s: you can't swap or move the cursor."],
	"owl_man": ["Rakes you 3 times for 2 damage each. Every third hit you land stuns the Owl Man for 2s and restarts its attack.", "Drops three 3-wide garbage blocks."],
	"bomb": ["Slams into you for 2 damage. Self-destructs after 4 minutes for 20 damage that ignores armor.", "Sets you burning for 1 damage every 3s for 18s (water matches put it out)."],
	"goblin_wizard": ["Deals 2 magic damage and drops 2 full garbage rows. While the Goblin Wizard lives, 3-block matches still clear but give no mana.", "Silences the board for 10s: 3-block matches don't clear, so you need 4 or more. Blocked 3s flash red."],
	"crystal_bat": ["Drops three 1x1 garbage blocks. Every hit you land on a Crystal Bat knocks a 1x1 crystal garbage block onto the board.", "Bites you for 2 damage and heals itself 2 HP."],
	"carnivorous_plant": ["Eats every fly on the board, gaining 1 Strength per fly. Attracts 3 flies every 60s. Only used while a fly is alive.", "Drops 2 full garbage rows and lashes you twice for 2 damage each."],
	"fly": ["Buzzes you for 1 damage."],
	"koala_witch": ["Hits you for 5 and casts Hex on a random colour: for 30s, every block of that colour you clear costs you 1 HP."],
	"raccoon_witch": ["Eats every garbage block on the board, hitting you for 5 per block eaten, then drops 2 garbage blocks."],
	"rabbit_witch": ["Rolls two dice: one picks Attack, Garbage or Luck, the other the amount (1-6). Each point of Luck she gains makes a 4+ 1% likelier."],
	"zombie_raccoon": ["Bites you for 2 damage and gives you 2 Disease (1 HP per stack every 10s until Cleansed). Gets back up with full HP 120s after it falls, while any other foe still stands."],
}
# Wizard spell record: name, mana costs by color, upgrade id. Formulas live in spell_* helpers.
const SPELLS := {
	"fireball": ["Fireball", {0: 3, 3: 3}, "fireball-2"],
	"fireball-2": ["Fireball lv 2", {0: 4, 3: 4}, ""],
	"leaf-shield": ["Leaf Shield", {2: 3, 4: 3}, "leaf-shield-2"],
	"leaf-shield-2": ["Leaf Shield lv 2", {2: 4, 4: 4}, ""],
	"cleanse": ["Cleanse", {1: 4, 5: 3}, "cleanse-2"],
	"cleanse-2": ["Cleanse lv 2", {1: 7, 5: 3}, ""],
	"lightning-ball": ["Lightning Ball", {3: 5, 4: 3}, "lightning-ball-2"],
	"lightning-ball-2": ["Lightning Ball lv 2", {3: 7, 4: 5}, ""],
	"fire-storm": ["Fire Storm", {0: 5, 4: 3}, "fire-storm-2"],
	"fire-storm-2": ["Fire Storm lv 2", {0: 5, 4: 5}, ""],
	"void-out": ["Void Out", {5: 5}, "void-out-2"],
	"void-out-2": ["Void Out lv 2", {5: 7}, ""],
	"slow": ["Slow", {5: 5}, "slow-2"],
	"slow-2": ["Slow lv 2", {5: 7}, ""],
	"rainbow-blast": ["Rainbow Blast", {0: 3, 1: 3, 2: 3, 3: 3, 4: 3, 5: 3}, "rainbow-blast-2"],
	"rainbow-blast-2": ["Rainbow Blast lv 2", {0: 4, 1: 4, 2: 4, 3: 4, 4: 4, 5: 4}, ""],
}
const STARTING_SPELLS := ["fireball", "leaf-shield"]
const LEARNABLE_SPELLS := ["cleanse", "lightning-ball", "fire-storm", "void-out", "slow", "rainbow-blast"]

# Warrior skill record: name, cooldown seconds, upgrade id, description, flags.
const SKILLS := {
	"slash": ["Slash", 40.0, "slash-2", "Deals 2 damage. Attack Power bonus is doubled.", {"base": 2, "power_mult": 2}],
	"slash-2": ["Slash lv 2", 40.0, "", "Deals 2 damage. Attack Power bonus is doubled and the Crit meter is added.", {"base": 2, "power_mult": 2, "add_crit": true}],
	"concussion": ["Concussion", 60.0, "concussion-2", "Deals 1 damage with 3x stun chance.", {"base": 1, "stun_mult": 3}],
	"concussion-2": ["Concussion lv 2", 60.0, "", "Deals 1 damage with 3x stun chance. Stuns last twice as long.", {"base": 1, "stun_mult": 3, "stun_time": 2}],
	"wild-strike": ["Wild Strike", 70.0, "wild-strike-2", "Deals 1 damage to ALL enemies but costs 2 HP. 3x crit chance.", {"base": 1, "self": 2, "crit_mult": 3, "all": true}],
	"wild-strike-2": ["Wild Strike lv 2", 70.0, "", "Deals 1 damage to ALL enemies but costs 2 HP. 3x crit chance. Spends all armor as extra damage.", {"base": 1, "self": 2, "crit_mult": 3, "all": true, "armor": true}],
	"shield-bash": ["Shield Bash", 60.0, "shield-bash-2", "Deals 2 damage plus Power, Shield and equipment defense. Power is not spent.", {"base": 2, "bash": true, "keep_power": true}],
	"shield-bash-2": ["Shield Bash lv 2", 60.0, "", "Deals 2 damage plus Power, Shield and defense, which also add stun chance. Power and Stun are not spent.", {"base": 2, "bash": true, "keep_power": true, "bash_stun": true, "keep_stun": true}],
	"riposte": ["Riposte", 60.0, "riposte-2", "For 60s, Attack Power is added to counterattacks.", {"buff": 60.0}],
	"riposte-2": ["Riposte lv 2", 60.0, "", "For 60s, Attack Power is added to counterattacks, and counters spend no meters.", {"buff": 60.0, "keep": true}],
	"energize": ["Energize", 120.0, "energize-2", "For 60s, meters stop draining and their max rises by 20%.", {"buff": 60.0, "energize": 1.2}],
	"energize-2": ["Energize lv 2", 120.0, "", "For 60s, meters stop draining and their max rises by 50%.", {"buff": 60.0, "energize": 1.5}],
}
# Meters each Warrior skill draws on (0 Crit, 1 Shield, 2 Power, 3 Speed, 4 Counter, 5 Stun), from
# _use_skill: its box glows while any of them is full. Energize affects every meter, so it has none.
const SKILL_METERS := {
	"slash": [2], "slash-2": [2, 0], "concussion": [5], "concussion-2": [5], "wild-strike": [0], "wild-strike-2": [0],
	"shield-bash": [2, 1], "shield-bash-2": [2, 1, 5], "riposte": [4, 2], "riposte-2": [4, 2], "energize": [], "energize-2": [],
}
const STARTING_SKILLS := ["slash", "concussion", "wild-strike"]
const LEARNABLE_SKILLS := ["shield-bash", "riposte", "energize"]


static func speed_reduction(speed: float) -> float:
	var value := maxf(0.0, speed)
	return minf(100.0, minf(value, 50.0) + clampf(value - 50.0, 0.0, 50.0) * 0.5 + maxf(value - 100.0, 0.0) * 0.2)


static func cooldown(base: float, speed: float, minimum := 0.0) -> float:
	return maxf(minimum, roundf(base * 1000.0 * (1.0 - speed_reduction(speed) / 100.0)) / 1000.0)


static func _scaled(base: float, level: int, threshold: int, floor_value: float, after: float) -> float:
	var value := base - (level - 3) if level <= threshold else after - floorf((level - threshold) * 0.3)
	return maxf(floor_value, value)


static func spell_cooldown(id: String, levels: Array) -> float:
	match id.trim_suffix("-2"):
		"fireball":
			return 7.0 if id.ends_with("-2") else ceilf(20.0 / maxi(1, levels[3]))
		"leaf-shield":
			return 10.0
		"cleanse":
			return _scaled(25, levels[5], 18, 5, 10)
		"lightning-ball":
			return _scaled(30, levels[4], 23, 5, 10)
		"fire-storm":
			return _scaled(60, levels[4], 33, 15, 30)
		"void-out":
			return maxf(7.0, 30.0 - floorf((levels[5] - 3) / 2.0))
		"slow":
			return 60.0
	return 120.0


static func spell_text(id: String, levels: Array) -> String:
	var cd := spell_cooldown(id, levels)
	match id:
		"fireball":
			return "Deals %d fire damage. %ds cooldown (Sun lowers it)." % [levels[0], cd]
		"fireball-2":
			return "Deals 5 fire damage; 50% chance to burn for 15s. Fire matches extend burning 3s."
		"leaf-shield":
			return "%d armor for %ds. Wind matches extend it by %ds." % [levels[2], 7 * levels[4], levels[4]]
		"leaf-shield-2":
			return "%d armor for %ds; Wind matches add 3s. Attackers take 2 damage." % [levels[2], 7 * levels[4]]
		"cleanse":
			return "Immune to negative effects for %ds. %ds cooldown." % [25 + levels[1] - 3, cd]
		"cleanse-2":
			return "Immune for %ds; heal 1 HP per Water block cleared. %ds cooldown." % [25 + levels[1] - 3, cd]
		"lightning-ball":
			var damage: int = 5 + levels[3] - 3
			return "%d damage to all. For 10s Sun matches strike a random enemy for %d (2x). %ds cooldown." % [damage, ceili(damage / 2.0), cd]
		"lightning-ball-2":
			return "%d damage to all. For 10s Sun matches strike ALL enemies for 3 (3x). %ds cooldown." % [5 + levels[3] - 3, cd]
		"fire-storm", "fire-storm-2":
			var which := "Fire" if id == "fire-storm" else "Fire or Wind"
			return "For %ds, %s blocks cleared deal 1 damage each to all enemies. %ds cooldown." % [30 + (levels[0] - 3) * 2, which, cd]
		"void-out":
			return "Erase the cursor row. Falling matches start at a 2x combo. %ds cooldown." % cd
		"void-out-2":
			return "Erase the cursor row and gain 2 Moon mana per Moon block erased. %ds cooldown." % cd
		"slow":
			return "Slows board rising and enemy attacks by 50% for 30s."
		"slow-2":
			return "Stops board rising and enemy attacks for 30s."
		"rainbow-blast", "rainbow-blast-2":
			var base := 2 if id == "rainbow-blast" else 3
			return "Six elemental hits on random enemies for %d + half each element level." % base
	return ""

# One enemy's difficulty: a ×N group's listed difficulty is shared by its members (Fishcrow ×3 = 9, so 3 each).
static func difficulty(id: String) -> float:
	return float(ENEMIES[id][2]) / PACKS.get(id, 1)


static func encounter(id: String) -> Array:
	if id == "spider_wolf":
		return [id, "wolf"]
	if id == "goblin_boss":
		return [id, "goblin_jr"]
	var pack := []
	for i in PACKS.get(id, 1):
		pack.append(id)
	return pack
