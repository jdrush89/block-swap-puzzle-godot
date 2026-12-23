extends RefCounted

const REGIONS := ["Forest", "Desert", "Cave", "Volcano"]
const POOLS := [
	["wolf", "sprite", "hyena", "velociraptor", "mantis"],
	["armadillo", "vulture", "sand_worm", "golem"],
	["bat", "shadow", "slime"],
	["flameo", "fire_ant", "magma_snake", "fire_lizard", "imp"],
]
const ELITES := [["trex", "loki"], ["utahraptor", "giant_worm"], ["blob", "giant"], ["phoenix", "bull"]]
const BOSSES := ["spider_wolf", "crab", "shaman", "dragon"]
const STARTERS := ["wolf", "armadillo", "wolf", "flameo"]
const DIFFICULTIES := ["Very Easy", "Easy", "Medium", "Hard"]
const PLAYER_SCALE := [3.0, 2.0, 1.0, 0.75]
const SPEED_SCALE := [0.5, 0.667, 1.0, 1.25]
const WIZARD_COLORS := ["Fire", "Water", "Leaf", "Sun", "Wind", "Moon"]
const WARRIOR_COLORS := ["Crit", "Shield", "Power", "Speed", "Counter", "Stun"]
const ELEMENT_GLYPHS := ["fire", "water", "leaf", "sun", "wind", "moon"]
const WARRIOR_GLYPHS := ["spark", "shield", "sword", "bolt", "counter", "stun"]
const GEAR := {
	"oak": ["Oak Staff", "weapon", 0, 1],
	"iron": ["Iron Blade", "weapon", 0, 1],
	"cloak": ["Woven Cloak", "armor", 1, 0],
	"shield": ["Round Shield", "armor", 1, 0],
	"sun": ["Sunstone Ring", "trinket", 0, 1],
	"jade": ["Jade Talisman", "trinket", 1, 0],
}

# Enemy record: name, HP, difficulty, XP, gold, art, attack records.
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
}

const PACKS := {"bat": 2, "sprite": 2, "vulture": 3, "velociraptor": 3, "fire_ant": 3}
const WIZARD := [
	["Fireball", 7.0, {0: 3, 3: 3}, "Hurl fire at the selected enemy."],
	["Leaf Shield", 10.0, {2: 3, 4: 3}, "Gain armor. Wind matches extend the shield."],
	["Cleanse", 25.0, {1: 3, 5: 3}, "Remove status effects and protect against new ones."],
	["Lightning Ball", 30.0, {3: 5, 4: 3}, "Strike all enemies; Sun matches call more lightning."],
	["Fire Storm", 35.0, {0: 5, 4: 4}, "Fire matches deal damage to all enemies."],
	["Void Out", 28.0, {5: 5}, "Erase the cursor row, then resolve falling chains."],
	["Slow", 60.0, {1: 5, 5: 5}, "Slow enemy charges and board rise for 30 seconds."],
	["Rainbow Blast", 120.0, {0: 4, 1: 4, 2: 4, 3: 4, 4: 4, 5: 4}, "Six elemental hits across random enemies."],
	["Brambles", 25.0, {2: 5}, "Return damage to attackers."],
	["Storm", 35.0, {1: 5, 4: 4}, "Hit all enemies and recolor blocks to Water."],
	["Hydro Cannon", 40.0, {1: 5}, "Spend all Water for a stronger hit."],
	["Magic Missile", 22.0, {5: 4}, "Random hits scale with Moon blocks on the board."],
]
const WARRIOR := [
	["Slash", 40.0, {}, "Strike for 2 plus double Power."],
	["Concussion", 60.0, {}, "Strike for 1 with triple Stun chance."],
	["Wild Strike", 70.0, {}, "Strike all enemies with triple Crit chance; costs 2 HP."],
	["Shield Bash", 60.0, {}, "Attack using Power and Shield without spending Power."],
	["Riposte", 60.0, {}, "Add Power to counters for 60 seconds."],
	["Energize", 120.0, {}, "Increase meter caps and stop decay for 60 seconds."],
	["Barricade", 90.0, {}, "Reverse rising pressure and prevent ceiling damage."],
]


static func encounter(id: String) -> Array:
	if id == "spider_wolf":
		return [id, "wolf"]
	if id == "goblin_boss":
		return [id, "goblin_jr"]
	var pack := []
	for i in PACKS.get(id, 1):
		pack.append(id)
	return pack
