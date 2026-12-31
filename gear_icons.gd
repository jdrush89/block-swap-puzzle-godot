extends RefCounted
# Square equipment icons drawn from vector shapes, so every item has its own look on any screen
# (and on the web build) without image assets. The tile is tinted by the item's rarity.

const Data = preload("res://catalog.gd")

# id: [base shape, detail, main colour]. Each combination is unique.
const ICONS := {
	"gnarled-staff": ["staff", "knot", "#8a5a32"],
	"rusty-sword": ["sword", "rust", "#b9b2a6"],
	"sturdy-helmet": ["helmet", "plain", "#a8b0c4"],
	"boots-of-agility": ["boot", "wing", "#9b6b3c"],
	"running-boots": ["boot", "lines", "#c0703a"],
	"breastplate-of-vitality": ["chest", "heart", "#b8c0d4"],
	"tabard-of-wizardry": ["tabard", "star", "#6a4fc8"],
	"rabbits-foot": ["foot", "clover", "#e8dcc8"],
	"wand-of-fire": ["wand", "flame", "#8a5a32"],
	"wand-of-sun": ["wand", "sun", "#8a5a32"],
	"wand-of-water": ["wand", "drop", "#8a5a32"],
	"breastplate-of-thorns": ["chest", "thorns", "#7d8a6a"],
	"fire-sword": ["sword", "flame", "#d8dce8"],
	"frog-boots": ["boot", "frog", "#4fae5a"],
	"ring-of-purity": ["ring", "sparkle", "#e8e4d4"],
	"boots-of-growth": ["boot", "sprout", "#8a6a44"],
	"ring-of-potions": ["ring", "flask", "#d4b45a"],
	"gnarled-fire-staff": ["staff", "flame", "#7a4a2a"],
	"relic-of-peace": ["relic", "leaf", "#d8c48a"],
	"unsquishable-breastplate": ["chest", "brace", "#8d96b0"],
	"necklace-of-regeneration": ["necklace", "cross", "#d4b45a"],
	"spiked-helmet": ["helmet", "spikes", "#9aa2b6"],
	"alpha-crown": ["crown", "gems", "#f0c84a"],
	"dire-axe": ["axe", "plain", "#b8bfcc"],
	"mana-ring-of-3s": ["ring", "three", "#7aa8ff"],
	"boots-of-quickening": ["boot", "bolt", "#5a6a9a"],
	"rainbow-boots": ["boot", "rainbow", "#f4f0ff"],
	"concussive-hammer": ["hammer", "stars", "#a8b0c4"],
	"necklace-of-second-chances": ["necklace", "heart", "#e8e4ff"],
	"breastplate-of-mana-burning": ["chest", "mana_flame", "#5a4a7a"],
	"staff-of-dreams-and-nightmares": ["staff", "sun_moon", "#9a7ad8"],
	"ring-of-repeat": ["ring", "loop", "#5ad4c8"],
	"ring-of-enhancement": ["ring", "twin", "#f0c84a"],
	"pin-of-succession": ["pin", "halo", "#e8d48a"],
	"wings-of-righteousness": ["wings", "halo", "#f4f1e8"],
	"sawtooth-helm": ["helmet", "saw", "#8d96b0"],
	"lucky-7-necklace": ["necklace", "seven", "#d4b45a"],
	"sacrificial-robes": ["tabard", "blood", "#3a2a5a"],
	"sacrificial-breastplate": ["chest", "blood", "#a0a8bc"],
	"boots-of-endless-growth": ["boot", "tree", "#6a8a44"],
	"slippers-of-growth": ["slipper", "sprout", "#7a5ac8"],
	"ring-of-wealth": ["ring", "coin", "#e8b83a"],
	"shrunken-head": ["head", "stitches", "#8a7a4a"],
	"battered-shield": ["shield", "dent", "#8a6a44"],
	"makeshift-shield": ["shield", "planks", "#a07a4a"],
	"ornate-buckler": ["buckler", "gems", "#c9cfdc"],
	"tower-shield": ["tower", "rivets", "#8d96b0"],
	"power-suit": ["chest", "core", "#4a5a7a"],
	"staff-of-the-moon": ["staff", "moon", "#5a6ac8"],
	"strange-shrunken-head": ["head", "eye", "#6a8a5a"],
	"sandworm-scale": ["scale", "ridges", "#d8b46a"],
	"sandworm-reins": ["reins", "bridle", "#a0703a"],
	"boots-of-firewalking": ["boot", "flame", "#5a3a2a"],
	"compass": ["compass", "needle", "#c9a050"],
	"divining-rod": ["rod", "fork", "#8a6a44"],
	"book-of-the-dead": ["book", "runes", "#3b2a4a"],
	"great-skull-helm": ["skull", "horns", "#d9cdb0"],
	"koala-wand": ["wand", "leaf", "#8a9aa8"],
	"witch-cauldron": ["cauldron", "bubbles", "#3a3448"],
	"rabbit-knife": ["knife", "plain", "#c8ccd8"],
	"trash-charm": ["can", "whiskers", "#8a8a98"],
	"rabbit-mask": ["mask", "whiskers", "#e8dcd0"],
}
const BASES := ["staff", "sword", "helmet", "boot", "chest", "tabard", "foot", "wand", "ring", "relic", "necklace", "crown", "axe", "hammer", "pin", "wings", "slipper", "head", "shield", "buckler", "tower", "scale", "reins", "compass", "rod", "book", "skull", "cauldron", "knife", "can", "mask"]
const DETAILS := ["knot", "rust", "plain", "wing", "lines", "heart", "star", "clover", "flame", "sun", "drop", "thorns", "frog",
	"sparkle", "sprout", "flask", "leaf", "brace", "cross", "spikes", "gems", "three", "bolt", "rainbow", "stars", "mana_flame", "sun_moon",
	"loop", "twin", "halo", "saw", "seven", "blood", "tree", "coin", "stitches", "dent", "planks", "rivets", "core", "moon", "eye", "ridges", "bridle", "needle", "fork", "runes", "horns", "bubbles", "whiskers"]
static var tiles := {}
const RAINBOW := ["#ff304c", "#ffce00", "#13c94c", "#128af9", "#be63ee"]


# Draw the icon tile for `id` filling `rect` (keep it square).
static func draw(cv: CanvasItem, id: String, rect: Rect2, dim := false) -> void:
	var rarity: Color = Data.RARITY_COLORS[Data.EQUIPMENT[id].rarity]
	var radius := rect.size.x * 0.18
	var key := [rarity, dim, roundi(rect.size.x)]
	if not tiles.has(key):
		var tile := StyleBoxFlat.new()
		tile.bg_color = rarity.darkened(0.78)
		tile.border_color = rarity if not dim else rarity.darkened(0.45)
		tile.set_border_width_all(maxi(1, roundi(rect.size.x / 28.0)))
		tile.set_corner_radius_all(roundi(radius))
		tile.anti_aliasing = true
		tiles[key] = tile
	cv.draw_style_box(tiles[key], rect)
	# Soft rarity glow behind the motif.
	cv.draw_circle(rect.get_center(), rect.size.x * 0.36, Color(rarity, 0.16), true, -1, true)
	var spec: Array = ICONS[id]
	var u := rect.size.x / 100.0
	var o := rect.position
	var main := Color(spec[2])
	if dim:
		main = main.darkened(0.4)
	_base(cv, spec[0], o, u, main)
	_detail(cv, spec[1], spec[0], o, u, main, rarity)


static func _p(o: Vector2, u: float, x: float, y: float) -> Vector2:
	return o + Vector2(x, y) * u


static func _poly(cv: CanvasItem, o: Vector2, u: float, points: Array, color: Color) -> void:
	var out := PackedVector2Array()
	for p: Array in points:
		out.append(_p(o, u, p[0], p[1]))
	cv.draw_colored_polygon(out, color)
	var closed := out.duplicate()
	closed.append(out[0])
	cv.draw_polyline(closed, color.darkened(0.45), maxf(1.0, u * 1.6), true)


static func _line(cv: CanvasItem, o: Vector2, u: float, a: Vector2, b: Vector2, color: Color, width: float) -> void:
	cv.draw_line(o + a * u, o + b * u, color, width * u, true)


static func _dot(cv: CanvasItem, o: Vector2, u: float, c: Vector2, r: float, color: Color) -> void:
	cv.draw_circle(o + c * u, r * u, color, true, -1, true)


static func _flame(cv: CanvasItem, o: Vector2, u: float, c: Vector2, s: float, outer: Color, inner: Color) -> void:
	var points := PackedVector2Array()
	for i in 13:
		var a := PI * i / 12.0
		points.append(o + (c + Vector2(cos(a), sin(a)) * s * 0.55) * u)
	points.append(o + (c + Vector2(s * 0.15, -s * 0.6)) * u)
	points.append(o + (c + Vector2(-s * 0.1, -s * 1.15)) * u)
	cv.draw_colored_polygon(points, outer)
	var core := PackedVector2Array()
	for p in points:
		core.append(o + c * u + (p - (o + c * u)) * 0.55 + Vector2(0, s * 0.15) * u)
	cv.draw_colored_polygon(core, inner)


static func _star(cv: CanvasItem, o: Vector2, u: float, c: Vector2, r: float, color: Color, points := 5) -> void:
	var out := PackedVector2Array()
	for i in points * 2:
		var a := -PI / 2.0 + PI * i / points
		out.append(o + (c + Vector2.from_angle(a) * (r if i % 2 == 0 else r * 0.45)) * u)
	cv.draw_colored_polygon(out, color)


static func _heart(cv: CanvasItem, o: Vector2, u: float, c: Vector2, s: float, color: Color) -> void:
	_dot(cv, o, u, c + Vector2(-s * 0.5, -s * 0.2), s * 0.55, color)
	_dot(cv, o, u, c + Vector2(s * 0.5, -s * 0.2), s * 0.55, color)
	cv.draw_colored_polygon(PackedVector2Array([o + (c + Vector2(-s * 1.03, -s * 0.05)) * u, o + (c + Vector2(s * 1.03, -s * 0.05)) * u, o + (c + Vector2(0, s * 1.1)) * u]), color)


static func _base(cv: CanvasItem, base: String, o: Vector2, u: float, main: Color) -> void:
	var metal := Color("#c9cfdc")
	var wood := Color("#8a5a32")
	match base:
		"staff":
			var points := PackedVector2Array()
			for p: Vector2 in [Vector2(30, 88), Vector2(36, 72), Vector2(33, 58), Vector2(42, 44), Vector2(40, 32), Vector2(52, 22)]:
				points.append(o + p * u)
			cv.draw_polyline(points, main.darkened(0.35), 9.0 * u, true)
			cv.draw_polyline(points, main, 6.0 * u, true)
			_line(cv, o, u, Vector2(52, 22), Vector2(64, 14), main, 5.0)
			_line(cv, o, u, Vector2(52, 22), Vector2(66, 28), main, 5.0)
		"sword":
			_poly(cv, o, u, [[66, 14], [74, 14], [74, 22], [40, 58], [34, 52]], metal)
			_line(cv, o, u, Vector2(68, 18), Vector2(40, 52), Color(1, 1, 1, 0.5), 2.0)
			_line(cv, o, u, Vector2(24, 50), Vector2(44, 70), Color("#b8923a"), 7.0)
			_line(cv, o, u, Vector2(34, 60), Vector2(20, 76), Color("#6a4424"), 7.0)
			_dot(cv, o, u, Vector2(17, 79), 5.0, Color("#b8923a"))
		"wand":
			_line(cv, o, u, Vector2(26, 80), Vector2(60, 40), main.darkened(0.35), 8.0)
			_line(cv, o, u, Vector2(26, 80), Vector2(60, 40), main, 5.0)
			_line(cv, o, u, Vector2(30, 75), Vector2(36, 68), Color("#d4b45a"), 6.0)
		"helmet":
			_poly(cv, o, u, [[22, 64], [22, 46], [30, 30], [50, 22], [70, 30], [78, 46], [78, 64], [62, 64], [62, 54], [38, 54], [38, 64]], main)
			_line(cv, o, u, Vector2(50, 23), Vector2(50, 52), main.darkened(0.3), 3.0)
			_poly(cv, o, u, [[18, 64], [82, 64], [82, 72], [18, 72]], main.darkened(0.15))
		"boot":
			_poly(cv, o, u, [[32, 20], [56, 20], [56, 58], [80, 66], [82, 80], [28, 80], [28, 60]], main)
			_poly(cv, o, u, [[28, 76], [82, 76], [82, 82], [28, 82]], main.darkened(0.45))
			_line(cv, o, u, Vector2(32, 28), Vector2(56, 28), main.lightened(0.25), 4.0)
		"chest", "tabard":
			if base == "tabard":
				_poly(cv, o, u, [[30, 18], [42, 18], [50, 26], [58, 18], [70, 18], [70, 84], [30, 84]], main)
				_poly(cv, o, u, [[30, 18], [42, 18], [50, 26], [58, 18], [70, 18], [70, 26], [30, 26]], Color("#d4b45a"))
			else:
				_poly(cv, o, u, [[22, 22], [40, 16], [50, 26], [60, 16], [78, 22], [76, 48], [70, 80], [30, 80], [24, 48]], main)
				_line(cv, o, u, Vector2(50, 28), Vector2(50, 78), main.darkened(0.25), 2.5)
		"foot":
			_poly(cv, o, u, [[40, 82], [36, 56], [32, 40], [38, 26], [50, 20], [62, 26], [68, 40], [64, 56], [60, 82]], main)
			for x in [40.0, 50.0, 60.0]:
				_dot(cv, o, u, Vector2(x, 26 if x == 50.0 else 30), 6.0, main.lightened(0.15))
			_poly(cv, o, u, [[38, 80], [62, 80], [62, 88], [38, 88]], Color("#d4b45a"))
		"ring":
			cv.draw_arc(o + Vector2(50, 58) * u, 22.0 * u, 0.0, TAU, 40, main.darkened(0.35), 10.0 * u, true)
			cv.draw_arc(o + Vector2(50, 58) * u, 22.0 * u, 0.0, TAU, 40, main, 6.5 * u, true)
		"necklace":
			cv.draw_arc(o + Vector2(50, 30) * u, 30.0 * u, 0.15 * PI, 0.85 * PI, 24, main, 3.0 * u, true)
			for k in 7:
				var a := (0.15 + 0.7 * k / 6.0) * PI
				_dot(cv, o, u, Vector2(50, 30) + Vector2.from_angle(a) * 30.0, 3.0, main.lightened(0.2))
		"relic":
			_poly(cv, o, u, [[30, 84], [34, 70], [42, 66], [40, 28], [50, 16], [60, 28], [58, 66], [66, 70], [70, 84]], main)
			_line(cv, o, u, Vector2(44, 40), Vector2(56, 40), main.darkened(0.3), 2.5)
		"crown":
			_poly(cv, o, u, [[20, 74], [20, 34], [34, 52], [50, 26], [66, 52], [80, 34], [80, 74]], main)
			_poly(cv, o, u, [[20, 68], [80, 68], [80, 78], [20, 78]], main.darkened(0.2))
		"axe":
			_line(cv, o, u, Vector2(30, 86), Vector2(62, 18), Color("#6a4424"), 7.0)
			_poly(cv, o, u, [[54, 26], [74, 16], [84, 34], [78, 50], [60, 42]], main)
			_poly(cv, o, u, [[54, 26], [36, 22], [28, 38], [36, 50], [50, 42]], main.darkened(0.1))
		"hammer":
			_line(cv, o, u, Vector2(34, 86), Vector2(56, 40), Color("#6a4424"), 7.0)
			_poly(cv, o, u, [[34, 26], [76, 40], [70, 58], [28, 44]], main)
			_poly(cv, o, u, [[28, 44], [34, 26], [26, 22], [20, 40]], main.darkened(0.25))
		"pin":
			_line(cv, o, u, Vector2(22, 70), Vector2(78, 34), Color("#c9cfdc"), 3.0)
			_dot(cv, o, u, Vector2(50, 54), 20.0, main.darkened(0.3))
			_dot(cv, o, u, Vector2(50, 54), 16.0, main)
			_star(cv, o, u, Vector2(50, 54), 10.0, main.lightened(0.4))
		"wings":
			for side: float in [-1.0, 1.0]:
				var points := []
				for q: Array in [[4, 40], [30, 26], [40, 30], [36, 44], [30, 56], [20, 66], [8, 60]]:
					points.append([50.0 + side * q[0], q[1] + 8.0])
				_poly(cv, o, u, points, main)
				for k in 3:
					_line(cv, o, u, Vector2(50 + side * 10, 46 + k * 7), Vector2(50 + side * (28 - k * 4), 44 + k * 9), main.darkened(0.25), 1.5)
		"slipper":
			_poly(cv, o, u, [[20, 62], [30, 48], [52, 46], [72, 54], [86, 66], [84, 78], [22, 78]], main)
			_poly(cv, o, u, [[20, 74], [86, 74], [84, 82], [22, 82]], main.darkened(0.45))
			_poly(cv, o, u, [[84, 64], [92, 56], [90, 68]], main.lightened(0.2))
		"head":
			_poly(cv, o, u, [[32, 40], [38, 24], [50, 18], [62, 24], [68, 40], [66, 62], [58, 76], [42, 76], [34, 62]], main)
			for x in [42.0, 58.0]:
				_line(cv, o, u, Vector2(x - 4, 42), Vector2(x + 4, 46), Color("#2a1f14"), 2.5)
				_line(cv, o, u, Vector2(x - 4, 46), Vector2(x + 4, 42), Color("#2a1f14"), 2.5)
			_poly(cv, o, u, [[32, 30], [50, 12], [68, 30], [60, 25], [50, 21], [40, 25]], Color("#2a1f14"))
		"scale":
			_poly(cv, o, u, [[50, 14], [76, 34], [70, 66], [50, 86], [30, 66], [24, 34]], main)
			_poly(cv, o, u, [[50, 22], [66, 36], [50, 74], [34, 36]], main.lightened(0.18))
		"reins":
			cv.draw_arc(o + Vector2(50, 56) * u, 30.0 * u, PI * 1.05, PI * 1.95, 24, main, 5.0 * u, true)
			_line(cv, o, u, Vector2(22, 62), Vector2(30, 84), main, 5.0)
			_line(cv, o, u, Vector2(78, 62), Vector2(70, 84), main, 5.0)
		"compass":
			_dot(cv, o, u, Vector2(50, 54), 30.0, main)
			_dot(cv, o, u, Vector2(50, 54), 24.0, Color("#f4ead0"))
			_dot(cv, o, u, Vector2(50, 20), 6.0, main)
		"rod":
			_line(cv, o, u, Vector2(50, 86), Vector2(50, 46), main, 7.0)
			_line(cv, o, u, Vector2(50, 48), Vector2(30, 16), main, 6.0)
			_line(cv, o, u, Vector2(50, 48), Vector2(70, 16), main, 6.0)
		"book":
			_poly(cv, o, u, [[24, 18], [76, 18], [76, 84], [24, 84]], main)
			_poly(cv, o, u, [[28, 22], [74, 22], [74, 80], [28, 80]], main.lightened(0.12))
			_poly(cv, o, u, [[24, 18], [32, 18], [32, 84], [24, 84]], main.darkened(0.4))
			_dot(cv, o, u, Vector2(53, 44), 11.0, Color("#e6dcc2"))
			_poly(cv, o, u, [[45, 50], [61, 50], [58, 60], [48, 60]], Color("#e6dcc2"))
			_dot(cv, o, u, Vector2(49, 44), 3.0, main.darkened(0.4))
			_dot(cv, o, u, Vector2(57, 44), 3.0, main.darkened(0.4))
		"cauldron":
			_line(cv, o, u, Vector2(30, 84), Vector2(24, 92), main.darkened(0.3), 5.0)
			_line(cv, o, u, Vector2(70, 84), Vector2(76, 92), main.darkened(0.3), 5.0)
			_poly(cv, o, u, [[18, 44], [82, 44], [80, 62], [70, 80], [50, 86], [30, 80], [20, 62]], main)
			_poly(cv, o, u, [[14, 38], [86, 38], [86, 46], [14, 46]], main.lightened(0.2))
			_poly(cv, o, u, [[20, 40], [80, 40], [80, 44], [20, 44]], Color("#6dff9a"))
		"knife":
			_poly(cv, o, u, [[30, 74], [70, 18], [76, 22], [42, 80]], main)
			_line(cv, o, u, Vector2(66, 26), Vector2(38, 66), Color(1, 1, 1, 0.5), 2.0)
			_line(cv, o, u, Vector2(26, 68), Vector2(44, 82), Color("#6a4424"), 6.0)
			_line(cv, o, u, Vector2(34, 80), Vector2(22, 92), Color("#8a5a34"), 7.0)
		"can":
			_poly(cv, o, u, [[26, 34], [74, 34], [70, 86], [30, 86]], main)
			_poly(cv, o, u, [[22, 26], [78, 26], [78, 34], [22, 34]], main.lightened(0.2))
			_line(cv, o, u, Vector2(42, 26), Vector2(58, 26), main.darkened(0.4), 5.0)
			for x in [40.0, 50.0, 60.0]:
				_line(cv, o, u, Vector2(x, 42), Vector2(x, 78), main.darkened(0.3), 2.5)
		"mask":
			_poly(cv, o, u, [[38, 30], [32, 8], [42, 6], [46, 30]], main)
			_poly(cv, o, u, [[54, 30], [58, 6], [68, 8], [62, 30]], main)
			_poly(cv, o, u, [[36, 16], [40, 26], [42, 14]], Color("#f0a0b0"))
			_poly(cv, o, u, [[58, 14], [60, 26], [64, 16]], Color("#f0a0b0"))
			_poly(cv, o, u, [[22, 48], [34, 30], [66, 30], [78, 48], [72, 68], [50, 80], [28, 68]], main)
			_poly(cv, o, u, [[32, 46], [44, 44], [44, 52], [34, 54]], Color("#2a1f24"))
			_poly(cv, o, u, [[56, 44], [68, 46], [66, 54], [56, 52]], Color("#2a1f24"))
			_poly(cv, o, u, [[46, 60], [54, 60], [50, 66]], Color("#f0a0b0"))
		"skull":
			_poly(cv, o, u, [[18, 50], [24, 30], [40, 20], [60, 20], [76, 30], [82, 50], [76, 66], [64, 72], [62, 84], [38, 84], [36, 72], [24, 66]], main)
			_poly(cv, o, u, [[28, 42], [44, 40], [44, 54], [30, 54]], Color("#2a1f14"))
			_poly(cv, o, u, [[56, 40], [72, 42], [70, 54], [56, 54]], Color("#2a1f14"))
			_poly(cv, o, u, [[46, 60], [54, 60], [50, 68]], Color("#2a1f14"))
			for x in [42.0, 50.0, 58.0]:
				_line(cv, o, u, Vector2(x, 74), Vector2(x, 84), main.darkened(0.45), 2.0)
		"shield":
			_poly(cv, o, u, [[24, 20], [76, 20], [76, 50], [66, 70], [50, 84], [34, 70], [24, 50]], main)
			_line(cv, o, u, Vector2(24, 20), Vector2(76, 20), main.lightened(0.2), 3.0)
		"buckler":
			_dot(cv, o, u, Vector2(50, 52), 32.0, main.darkened(0.35))
			_dot(cv, o, u, Vector2(50, 52), 28.0, main)
			cv.draw_arc(o + Vector2(50, 52) * u, 22.0 * u, 0.0, TAU, 32, Color("#d4b45a"), 3.0 * u, true)
			_dot(cv, o, u, Vector2(50, 52), 7.0, Color("#d4b45a"))
		"tower":
			_poly(cv, o, u, [[26, 10], [74, 10], [74, 80], [50, 92], [26, 80]], main)
			_line(cv, o, u, Vector2(50, 14), Vector2(50, 86), main.darkened(0.3), 3.0)
			_line(cv, o, u, Vector2(30, 44), Vector2(70, 44), main.darkened(0.3), 3.0)
		_:
			push_error("Missing gear icon base %s" % base)


static func _detail(cv: CanvasItem, detail: String, base: String, o: Vector2, u: float, main: Color, rarity: Color) -> void:
	var fire := Color("#ff7a2f")
	var tip := Vector2(62, 36) if base == "wand" else (Vector2(56, 18) if base == "staff" else Vector2(50, 50))
	match detail:
		"plain":
			if base == "helmet":
				_dot(cv, o, u, Vector2(50, 36), 4.0, main.lightened(0.4))
			else:
				_line(cv, o, u, Vector2(62, 22), Vector2(80, 40), Color(1, 1, 1, 0.45), 2.0)
		"knot":
			_dot(cv, o, u, Vector2(37, 64), 5.0, main.darkened(0.4))
			_dot(cv, o, u, Vector2(58, 20), 7.0, Color("#6fdc7a"))
		"rust":
			for p: Vector2 in [Vector2(62, 26), Vector2(54, 36), Vector2(46, 46)]:
				_dot(cv, o, u, p, 3.2, Color("#a0522d"))
		"wing":
			_poly(cv, o, u, [[56, 30], [86, 18], [80, 28], [90, 30], [80, 38], [86, 44], [58, 44]], Color("#f4f1e8"))
		"lines":
			for k in 3:
				_line(cv, o, u, Vector2(4, 40 + k * 12), Vector2(20, 40 + k * 12), Color(1, 1, 1, 0.75), 3.0)
		"heart":
			_heart(cv, o, u, Vector2(50, 48) if base == "chest" else Vector2(50, 72), 10.0, Color("#ff435e"))
		"star":
			_star(cv, o, u, Vector2(50, 54), 13.0, Color("#ffd84a"))
		"clover":
			for a in [-PI / 2.0, PI / 6.0, 5.0 * PI / 6.0]:
				_dot(cv, o, u, Vector2(70, 26) + Vector2.from_angle(a) * 6.0, 5.5, Color("#3ddc71"))
			_line(cv, o, u, Vector2(70, 28), Vector2(74, 40), Color("#2a9a4a"), 2.0)
		"flame":
			var c := tip if base != "sword" else Vector2(56, 40)
			_flame(cv, o, u, c - Vector2(0, 4), 16.0 if base != "sword" else 12.0, fire, Color("#ffe08a"))
			if base == "sword":
				_flame(cv, o, u, Vector2(68, 22), 10.0, fire, Color("#ffe08a"))
		"sun":
			for k in 8:
				var a := TAU * k / 8.0
				_line(cv, o, u, tip + Vector2.from_angle(a) * 10.0, tip + Vector2.from_angle(a) * 16.0, Color("#ffce00"), 3.0)
			_dot(cv, o, u, tip, 8.0, Color("#ffce00"))
		"drop":
			var points := PackedVector2Array()
			for i in 13:
				var a := PI * i / 12.0
				points.append(o + (tip + Vector2(cos(a), sin(a)) * 9.0) * u)
			points.append(o + (tip + Vector2(0, -18)) * u)
			cv.draw_colored_polygon(points, Color("#2f9bff"))
			_dot(cv, o, u, tip + Vector2(-3, 1), 2.5, Color(1, 1, 1, 0.7))
		"thorns":
			for k in 5:
				var y := 32.0 + k * 10.0
				for side in [-1.0, 1.0]:
					var x: float = 50.0 + side * (28.0 - k * 1.2)
					_poly(cv, o, u, [[x, y - 3], [x + side * 10.0, y], [x, y + 3]], Color("#4a6a3a"))
		"frog":
			for x in [40.0, 50.0]:
				_dot(cv, o, u, Vector2(x, 20), 6.0, main.lightened(0.2))
				_dot(cv, o, u, Vector2(x, 20), 3.0, Color.WHITE)
				_dot(cv, o, u, Vector2(x, 20), 1.6, Color.BLACK)
		"sparkle":
			_dot(cv, o, u, Vector2(50, 34), 8.0, Color("#f4f8ff"))
			_star(cv, o, u, Vector2(70, 24), 8.0, Color(1, 1, 1, 0.9), 4)
		"sprout":
			_line(cv, o, u, Vector2(44, 20), Vector2(44, 8), Color("#2a9a4a"), 3.0)
			_poly(cv, o, u, [[44, 12], [32, 4], [30, 12]], Color("#3ddc71"))
			_poly(cv, o, u, [[44, 10], [56, 2], [58, 10]], Color("#3ddc71"))
		"flask":
			_poly(cv, o, u, [[46, 18], [54, 18], [54, 26], [62, 40], [38, 40], [46, 26]], Color("#e8ecff", 0.9))
			_poly(cv, o, u, [[42, 32], [58, 32], [62, 40], [38, 40]], Color("#ff4b8a"))
		"leaf":
			_poly(cv, o, u, [[50, 52], [38, 44], [36, 34], [44, 36], [50, 44]], Color("#3ddc71"))
			_poly(cv, o, u, [[50, 52], [62, 44], [64, 34], [56, 36], [50, 44]], Color("#3ddc71"))
		"brace":
			for y in [40.0, 54.0]:
				_line(cv, o, u, Vector2(30, y), Vector2(70, y), Color("#e8ecff"), 4.0)
			_poly(cv, o, u, [[50, 22], [58, 32], [42, 32]], Color("#e8ecff"))
		"cross":
			_dot(cv, o, u, Vector2(50, 70), 12.0, Color("#e8ecff"))
			_line(cv, o, u, Vector2(50, 62), Vector2(50, 78), Color("#3ddc71"), 5.0)
			_line(cv, o, u, Vector2(42, 70), Vector2(58, 70), Color("#3ddc71"), 5.0)
		"spikes":
			for x in [30.0, 50.0, 70.0]:
				_poly(cv, o, u, [[x - 5, 32 if x != 50.0 else 26], [x, 10 if x == 50.0 else 16], [x + 5, 32 if x != 50.0 else 26]], Color("#e8ecff"))
		"gems":
			for g: Array in [[34.0, "#ff304c"], [50.0, "#128af9"], [66.0, "#13c94c"]]:
				_dot(cv, o, u, Vector2(g[0], 73), 4.5, Color(g[1]))
			_dot(cv, o, u, Vector2(50, 28), 4.0, Color("#ff304c"))
		"three":
			for k in 3:
				_dot(cv, o, u, Vector2(40 + k * 10, 34 - (6 if k == 1 else 0)), 5.5, Color("#5aa8ff").lightened(0.15 * k))
		"bolt":
			_poly(cv, o, u, [[44, 26], [36, 46], [44, 46], [40, 64], [54, 40], [46, 40], [52, 26]], Color("#ffe14d"))
		"rainbow":
			for k in RAINBOW.size():
				_line(cv, o, u, Vector2(30, 30 + k * 9), Vector2(56, 30 + k * 9), Color(RAINBOW[k]), 6.0)
		"stars":
			for p: Vector2 in [Vector2(80, 60), Vector2(70, 72), Vector2(86, 76)]:
				_star(cv, o, u, p, 6.0, Color("#ffe14d"))
		"mana_flame":
			_flame(cv, o, u, Vector2(50, 54), 18.0, Color("#b46cff"), Color("#e8d4ff"))
		"sun_moon":
			_dot(cv, o, u, Vector2(58, 18), 11.0, Color("#ffce00"))
			_dot(cv, o, u, Vector2(66, 30), 9.0, Color("#be63ee"))
			_dot(cv, o, u, Vector2(70, 26), 8.0, Color("#2a1f44"))
		"loop":
			for side: float in [-1.0, 1.0]:
				var c := Vector2(50 + side * 9, 24)
				cv.draw_arc(o + c * u, 9.0 * u, 0.0, TAU * 0.8, 20, Color("#9af0e6"), 3.0 * u, true)
			_poly(cv, o, u, [[66, 18], [72, 26], [62, 26]], Color("#9af0e6"))
		"twin":
			cv.draw_arc(o + Vector2(72, 30) * u, 12.0 * u, 0.0, TAU, 24, Color("#f0c84a", 0.9), 4.0 * u, true)
			_star(cv, o, u, Vector2(50, 34), 7.0, Color("#fff4c8"), 4)
		"halo":
			var center := Vector2(50, 26) if base == "wings" else Vector2(50, 22)
			cv.draw_arc(o + center * u, 12.0 * u, 0.0, TAU, 24, Color("#ffe98a"), 3.0 * u, true)
		"saw":
			for k in 6:
				var x := 22.0 + k * 10.0
				_poly(cv, o, u, [[x, 72], [x + 5, 82], [x + 10, 72]], Color("#e8ecff"))
		"seven":
			_dot(cv, o, u, Vector2(50, 70), 13.0, Color("#3ddc71"))
			_line(cv, o, u, Vector2(43, 63), Vector2(57, 63), Color("#fff8d8"), 3.5)
			_line(cv, o, u, Vector2(57, 63), Vector2(47, 79), Color("#fff8d8"), 3.5)
		"blood":
			var c := Vector2(50, 50)
			var points := PackedVector2Array()
			for i in 13:
				var a := PI * i / 12.0
				points.append(o + (c + Vector2(cos(a), sin(a)) * 10.0) * u)
			points.append(o + (c + Vector2(0, -20)) * u)
			cv.draw_colored_polygon(points, Color("#d0203a"))
			_dot(cv, o, u, c + Vector2(-3, 2), 2.5, Color(1, 1, 1, 0.6))
		"tree":
			_line(cv, o, u, Vector2(44, 22), Vector2(44, 6), Color("#6a4424"), 3.0)
			_dot(cv, o, u, Vector2(38, 8), 6.0, Color("#3ddc71"))
			_dot(cv, o, u, Vector2(50, 6), 6.0, Color("#3ddc71"))
			_dot(cv, o, u, Vector2(44, 2), 5.0, Color("#6fe890"))
			_star(cv, o, u, Vector2(70, 40), 6.0, Color("#ffe14d"), 4)
		"coin":
			_dot(cv, o, u, Vector2(50, 32), 12.0, Color("#b8923a"))
			_dot(cv, o, u, Vector2(50, 32), 9.0, Color("#ffd84a"))
			_line(cv, o, u, Vector2(50, 26), Vector2(50, 38), Color("#b8923a"), 2.5)
		"stitches":
			_line(cv, o, u, Vector2(40, 64), Vector2(60, 64), Color("#2a1f14"), 2.5)
			for x in [43.0, 50.0, 57.0]:
				_line(cv, o, u, Vector2(x, 60), Vector2(x, 68), Color("#2a1f14"), 2.0)
		"dent":
			_line(cv, o, u, Vector2(36, 34), Vector2(48, 48), main.darkened(0.5), 3.0)
			_line(cv, o, u, Vector2(48, 48), Vector2(42, 60), main.darkened(0.5), 3.0)
			_dot(cv, o, u, Vector2(62, 40), 5.0, main.darkened(0.3))
		"planks":
			for x in [37.0, 50.0, 63.0]:
				_line(cv, o, u, Vector2(x, 22), Vector2(x, 76 if x == 50.0 else 66), main.darkened(0.4), 2.0)
			_line(cv, o, u, Vector2(28, 38), Vector2(72, 38), Color("#6a4424"), 4.0)
			_line(cv, o, u, Vector2(30, 56), Vector2(70, 56), Color("#6a4424"), 4.0)
		"rivets":
			for p: Vector2 in [Vector2(32, 18), Vector2(68, 18), Vector2(32, 74), Vector2(68, 74), Vector2(50, 44)]:
				_dot(cv, o, u, p, 3.5, Color("#e8ecff"))
		"core":
			_dot(cv, o, u, Vector2(50, 46), 11.0, Color("#3ae0ff", 0.35))
			_dot(cv, o, u, Vector2(50, 46), 7.0, Color("#9af4ff"))
			for y in [62.0, 70.0]:
				_line(cv, o, u, Vector2(36, y), Vector2(64, y), Color("#3ae0ff"), 2.0)
		"eye":
			_dot(cv, o, u, Vector2(50, 56), 7.0, Color("#be63ee", 0.4))
			_dot(cv, o, u, Vector2(50, 56), 4.0, Color("#f0c8ff"))
		"ridges":
			for y in [34.0, 46.0, 58.0]:
				_line(cv, o, u, Vector2(40, y), Vector2(60, y), main.darkened(0.35), 2.5)
		"bridle":
			_dot(cv, o, u, Vector2(22, 60), 6.0, Color("#c9cfdc"))
			_dot(cv, o, u, Vector2(78, 60), 6.0, Color("#c9cfdc"))
			_line(cv, o, u, Vector2(32, 36), Vector2(68, 36), Color("#c9cfdc"), 3.0)
		"needle":
			_poly(cv, o, u, [[50, 32], [56, 54], [50, 76], [44, 54]], Color("#2a1f14"))
			_poly(cv, o, u, [[50, 32], [56, 54], [44, 54]], Color("#e5384f"))
			_dot(cv, o, u, Vector2(50, 54), 3.0, Color("#f0c84a"))
		"fork":
			for p: Vector2 in [Vector2(30, 16), Vector2(70, 16)]:
				_star(cv, o, u, p, 6.0, Color("#7ad4ff"), 4)
		"runes":
			for p: Vector2 in [Vector2(40, 70), Vector2(53, 70), Vector2(66, 70)]:
				_star(cv, o, u, p, 4.0, Color("#6dff9a"), 4)
		"bubbles":
			for b: Array in [[38, 30, 5.0], [54, 22, 4.0], [62, 32, 6.0], [46, 14, 3.0]]:
				_dot(cv, o, u, Vector2(b[0], b[1]), b[2], Color("#6dff9a", 0.85))
		"whiskers":
			var low := 62.0 if base == "mask" else 58.0
			for side in [-1.0, 1.0]:
				for k in 2:
					_line(cv, o, u, Vector2(50 + side * 10, low + k * 6), Vector2(50 + side * 34, low - 4 + k * 10), Color("#2a2a30") if base == "mask" else Color("#e8dcd0"), 1.6)
		"horns":
			_poly(cv, o, u, [[24, 30], [10, 14], [30, 24]], Color("#8a7458"))
			_poly(cv, o, u, [[76, 30], [90, 14], [70, 24]], Color("#8a7458"))
			_dot(cv, o, u, Vector2(36, 47), 3.0, Color("#ff4a3a"))
			_dot(cv, o, u, Vector2(64, 47), 3.0, Color("#ff4a3a"))
		"moon":
			_dot(cv, o, u, Vector2(58, 18), 11.0, Color("#be63ee"))
			_dot(cv, o, u, Vector2(64, 14), 9.5, Color("#1e1838"))
			_star(cv, o, u, Vector2(74, 30), 4.0, Color("#f4f0ff"), 4)
		_:
			push_error("Missing gear icon detail %s" % detail)
