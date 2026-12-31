extends RefCounted
# Purely visual art for enemy moves and for anything that lasts (buffs, debuffs, enemy states).
# Move effects are short-lived records aged by the UI; lasting looks are drawn every frame straight
# from battle state, so they appear and end exactly with the effect. Nothing here touches gameplay.

const Fx = preload("res://ability_fx.gd")

# Every enemy move: [style, colour, extra]. Board styles play over the board, hero styles over the
# hero, and travelling styles fly from the enemy to the hero or the board.
const MOVES := {
	"wolf": {"Bite": ["bite", "#f4f1e8"], "Lunge": ["leap", "#b3a8dd", "beast"]},
	"zombie_raccoon": {"Bite": ["bite", "#a8e05a"]},
	"koala_witch": {"Hex": ["hex", "#d08cff"]},
	"raccoon_witch": {"Eat Garbage": ["jaws", "#b0b0c0"]},
	"rabbit_witch": {"Roll the Dice": ["aura", "#ffd15f"]},
	"bat": {"Leech": ["drain", "#ff3d5e"], "Poison Drop": ["drip", "#7ee04a"]},
	"armadillo": {"Curl": ["shell", "#c9a27a"], "Rollout": ["roll", "#b08a64"]},
	"golem": {"Boulder": ["drop", "#8d8a99", "rock"], "Stomp": ["stomp", "#8d8a99"]},
	"shadow": {"Curse": ["hex", "#a35cff"], "Nightfall": ["shade", "#241a44", "moon"]},
	"fire_lizard": {"Bomb": ["lob", "#2a2a35", "bomb"]},
	"imp": {"Fiery Confusion": ["lob", "#ff7a2f", "swirl"], "Trick Stab": ["claw", "#e8ecff", "stab"]},
	"slime": {"Goop": ["drip", "#5fdc7a"], "Ooze": ["lob", "#5fdc7a", "blob"]},
	"slime_jr": {"Goop": ["drip", "#5fdc7a"], "Ooze": ["lob", "#5fdc7a", "blob"]},
	"baby_slime": {"Goop": ["drip", "#5fdc7a"], "Ooze": ["lob", "#5fdc7a", "blob"]},
	"goblin_jr": {"Quick Strike": ["smash", "#9b6b3c"]},
	"goblin_boss": {"Smash": ["smash", "#7a5530"], "Call Reinforcements": ["summon", "#7fd36b"]},
	"bone_dragon": {"Blight": ["flames", "#8be04a"], "Graveyard": ["rise", "#e8e4d4"]},
	"dragon": {"Ignite": ["flames", "#ff5a2a"], "Fire Breathe": ["breath", "#ff7a2f"]},
	"spider_wolf": {"Lay Egg": ["lob", "#efe6d0", "egg"], "Web": ["web", "#e8ecff"]},
	"crab": {"Block the Sun": ["shade", "#c9a45a", "sun"], "Pinch": ["pinch", "#4fae5a"]},
	"shaman": {"Barrier": ["aura", "#8fd0ff"], "Elemental Blast": ["bolt", "#c18cff"]},
	"spiderling": {"Venom Bite": ["bite", "#8be04a"]},
	"trex": {"Tail Sweep": ["sweep", "#6c8a4a"], "Chomp": ["jaws", "#f4f1e8"]},
	"blob": {"Flop": ["drop", "#5fdc7a", "blob"], "Grow": ["aura", "#7fe07f"]},
	"giant": {"Titan Step": ["stomp", "#9a7a62"], "Cave-In": ["drop", "#7d7486", "rock"]},
	"utahraptor": {"Chase": ["leap", "#a8d07a", "beast"], "Swipe": ["claw", "#ff5a6e", "claws"]},
	"giant_worm": {"Sand Collapse": ["drip", "#e0c27a"], "Crushing Bind": ["coil", "#d6b26a"]},
	"phoenix": {"Feather Burst": ["feathers", "#ffb03a"], "Store Sun Power": ["aura", "#ffd84a"]},
	"bull": {"Charge": ["leap", "#ff6a3a", "beast"], "Lava Debris": ["drop", "#ff6a2a", "rock"]},
	"sprite": {"Flutter": ["dust", "#ff9be8"], "Pixie Dust": ["dust", "#b8f0ff"]},
	"flameo": {"Kindle": ["drop", "#ff7a2f", "flame"], "Ignite": ["flames", "#ff9a2a"]},
	"fire_ant": {"Singe": ["bolt", "#ff6a2a"], "Ash Pile": ["drop", "#6d6875", "ash"]},
	"magma_snake": {"Ember Fang": ["bite", "#ff8a3a"], "Lava Coil": ["coil", "#ff5a2a"]},
	"sand_worm": {"Sand Spit": ["lob", "#e0c27a", "sand"], "Bind": ["coil", "#d6b26a"]},
	"velociraptor": {"Claw": ["claw", "#ff5a6e", "board"], "Pounce": ["leap", "#a8d07a", "beast"]},
	"vulture": {"Swoop": ["leap", "#d8bf94", "bird"], "Peck": ["claw", "#f0d080", "stab"]},
	"mantis": {"Pincer": ["pinch", "#7fd36b"], "Drop": ["drop", "#7fd36b", "rock"]},
	"hyena": {"Pounce": ["leap", "#e0c088", "beast"], "Crushing Bite": ["bite", "#f4f1e8"]},
	"loki": {"Trick Block": ["lob", "#b46cff", "trick"], "Shadow Bolt": ["bolt", "#7a3cff"]},
	"cactadillo": {"Needle Up": ["shell", "#9fdc6a"], "Thorn Volley": ["claw", "#9fdc6a", "stab"]},
	"sun_sprite": {"Flutter": ["dust", "#ffd84a"], "Pixie Dust": ["dust", "#fff0a0"]},
	"fishcrow": {"Peck Flurry": ["claw", "#9fc3ff", "stab"], "Sharpen Beak": ["aura", "#9fc3ff"]},
	"troll": {"Club": ["roll", "#8a7a5a"], "Bonk": ["smash", "#7d8a5a"]},
	"owl_man": {"Talon Flurry": ["claw", "#d8bf94", "claws"], "Pellet Drop": ["drop", "#a8957a", "rock"]},
	"bomb": {"Blast": ["roll", "#4a4a5c"], "Fuse Spark": ["bolt", "#ff7a2f"], "Self-Destruct": ["flames", "#ff5a2a"]},
	"goblin_wizard": {"Hex Bolt": ["bolt", "#a35cff"], "Silence": ["hex", "#c4a0ff"]},
	"carnivorous_plant": {"Consume": ["aura", "#7fd36b"], "Vine Lash": ["coil", "#5fae4a"]},
	"fly": {"Buzz": ["bite", "#c9e86a"]},
	"crystal_bat": {"Cave In": ["drop", "#8fe8ff", "rock"], "Crystal Leech": ["drain", "#8fe8ff"]},
}
const STYLES := ["bite", "claw", "leap", "drop", "drip", "drain", "shell", "roll", "hex", "shade", "lob",
	"smash", "summon", "rise", "flames", "breath", "web", "pinch", "aura", "bolt", "sweep", "jaws", "stomp",
	"coil", "feathers", "dust"]
const LIFE := {"leap": 1.0, "shade": 1.1, "breath": 1.0, "web": 1.0, "rise": 1.0, "flames": 1.0, "dust": 1.0,
	"drop": 0.9, "lob": 0.9, "feathers": 0.9, "sweep": 0.8, "stomp": 0.9, "drain": 0.9, "coil": 1.0}
# Styles that land on the hero; the rest play on the board or on the enemy itself.
const ON_HERO := ["bite", "claw", "coil", "drain", "roll", "bolt"]
const ON_ENEMY := ["shell", "aura", "summon"]

# Lasting look for every timed status (spells, potions, gear actives and enemy debuffs).
const LASTING := {
	"Leaf Shield": "leaves", "Cleanse": "bubbles", "Lightning Ball": "orb", "Fire Storm": "embers",
	"Slow": "clocks", "Time potion": "clocks", "Energize": "sparks", "Riposte": "blades",
	"Armor potion": "guard", "Leap": "afterimage", "Quickening": "arrows", "Burning": "burn",
	"Searing burn": "burn", "Venom": "venom", "Garbage burn": "smoulder", "Crushed": "crushed",
	"Haste": "haste", "Pixie dust": "haste", "Stunned": "dazed", "Sealed": "sealed",
	"Invincible": "barrier", "Repeat": "sparks", "Shrunk": "afterimage", "Skull Fury": "enraged",
}
const LOOKS := ["leaves", "bubbles", "orb", "embers", "clocks", "sparks", "blades", "guard", "afterimage",
	"arrows", "burn", "venom", "smoulder", "crushed", "haste", "bound", "webbed",
	"armor", "barrier", "sun", "aflame", "stunned", "dazed", "sealed", "enraged"]
const TINTS := {
	"leaves": "#3ddc71", "bubbles": "#4fb6ff", "orb": "#ffe14d", "embers": "#ff6a3a", "clocks": "#8fb7ff",
	"sparks": "#ffd84a", "blades": "#f0d080", "guard": "#9fc3ff", "afterimage": "#c9d6ff", "arrows": "#7fe07f",
	"burn": "#ff6a2a", "venom": "#8be04a", "smoulder": "#ff9a2a", "crushed": "#c9b8a0", "haste": "#ffcf5a",
	"bound": "#d6b26a", "webbed": "#e8ecff", "armor": "#c9a27a", "barrier": "#8fd0ff", "sun": "#ffd84a",
	"aflame": "#ff6a2a", "stunned": "#ffe14d", "dazed": "#ffe14d", "sealed": "#c4a0ff", "enraged": "#ff3a3a",
}

# Leaping silhouettes in a 100x50 box, facing right.
const BEAST := [[-50, -16], [-38, -9], [-20, -13], [10, -13], [24, -17], [29, -29], [34, -21], [41, -21],
	[53, -12], [50, -6], [38, -6], [28, 2], [47, 12], [44, 17], [23, 9], [0, 5], [-18, 5], [-39, 17],
	[-43, 14], [-29, 0], [-36, -5], [-47, -9]]
const BIRD := [[-52, -12], [-22, -4], [-9, -9], [0, -14], [9, -9], [22, -4], [52, -12], [25, 6], [9, 4],
	[4, 15], [-4, 15], [-9, 4], [-25, 6]]


static func move(enemy_id: String, move_name: String) -> Array:
	return MOVES.get(enemy_id, {}).get(move_name, [])


static func make(enemy_id: String, move_name: String, enemy: Vector2, hero: Vector2, field: Rect2, column_x: float) -> Dictionary:
	var spec := move(enemy_id, move_name)
	if spec.is_empty():
		push_error("No animation for %s / %s" % [enemy_id, move_name])
		spec = ["aura", "#ffffff"]
	var style: String = spec[0]
	return {"style": style, "color": Color(spec[1]), "extra": spec[2] if spec.size() > 2 else "", "t": 0.0,
		"life": LIFE.get(style, 0.75), "from": enemy, "hero": hero, "field": field, "column": column_x,
		"seed": float(hash(enemy_id + move_name) % 997)}


static func _shape(points: Array, c: Vector2, scale: float, flip: bool) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Array in points:
		out.append(c + Vector2(-p[0] if flip else p[0], p[1]) * scale)
	return out


static func _teeth(cv: CanvasItem, c: Vector2, width: float, depth: float, down: bool, color: Color) -> void:
	var n := 6
	var step := width / n
	var start := c.x - width * 0.5
	var gum := PackedVector2Array([Vector2(start - 6, c.y), Vector2(start + width + 6, c.y),
		Vector2(start + width + 2, c.y + (-8.0 if down else 8.0)), Vector2(start - 2, c.y + (-8.0 if down else 8.0))])
	cv.draw_colored_polygon(gum, Color(Color("#6b1f2e"), color.a))
	for i in n:
		var x := start + i * step
		var tip := depth * (1.25 if i == 0 or i == n - 1 else 1.0)
		cv.draw_colored_polygon(PackedVector2Array([Vector2(x + 1, c.y), Vector2(x + step - 1, c.y),
			Vector2(x + step * 0.5, c.y + (tip if down else -tip))]), color)


static func _flame(cv: CanvasItem, base: Vector2, w: float, h: float, color: Color, t: float, k: float) -> void:
	var sway := sin(t * 9.0 + k * 1.7) * 0.18
	cv.draw_colored_polygon(Fx._drop(base, w, h, sway), color)
	cv.draw_colored_polygon(Fx._drop(base + Vector2(0, w * 0.25), w * 0.55, h * 0.55, sway), Color(color.lightened(0.45), color.a))


static func _rock(cv: CanvasItem, c: Vector2, r: float, color: Color, seed_value: float) -> void:
	var points := PackedVector2Array()
	for i in 7:
		points.append(c + Vector2.from_angle(TAU * i / 7.0 + seed_value) * r * (0.75 + 0.3 * Fx.rand(seed_value + i)))
	cv.draw_colored_polygon(points, color)
	cv.draw_polyline(Fx._close(points), Color(color.darkened(0.4), color.a), 1.5, true)


static func _web(cv: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	for i in 8:
		cv.draw_line(c, c + Vector2.from_angle(TAU * i / 8.0) * r, color, 1.5, true)
	for ring in range(1, 4):
		var points := PackedVector2Array()
		for i in 9:
			points.append(c + Vector2.from_angle(TAU * i / 8.0) * r * ring / 3.5)
		cv.draw_polyline(points, color, 1.2, true)


static func _clock(cv: CanvasItem, c: Vector2, r: float, color: Color, t: float) -> void:
	cv.draw_arc(c, r, 0.0, TAU, 32, color, 2.0, true)
	for k in 4:
		var a := TAU * k / 4.0
		cv.draw_line(c + Vector2.from_angle(a) * r * 0.8, c + Vector2.from_angle(a) * r, color, 1.5, true)
	cv.draw_line(c, c + Vector2.from_angle(t * 1.2 - PI / 2.0) * r * 0.75, color, 2.0, true)


static func _object(cv: CanvasItem, kind: String, c: Vector2, color: Color, t: float) -> void:
	match kind:
		"bomb":
			Fx._circle(cv, c, 11.0, color)
			Fx._circle(cv, c + Vector2(-3, -3), 3.0, Color(1, 1, 1, 0.4))
			cv.draw_line(c + Vector2(6, -8), c + Vector2(10, -14), Color("#c9a27a"), 2.0, true)
			Fx._circle(cv, c + Vector2(11, -15), 3.0 + sin(t * 40.0), Color("#ffd84a"))
		"egg":
			cv.draw_colored_polygon(Fx._ellipse(c, 9.0, 12.0, 0.0), color)
			Fx._circle(cv, c + Vector2(-3, -4), 2.5, Color(1, 1, 1, 0.6))
		"swirl":
			Fx._circle(cv, c, 10.0, Color(color, 0.85))
			for k in 2:
				cv.draw_arc(c, 6.0 + 4.0 * k, t * 12.0 + k * PI, t * 12.0 + k * PI + PI * 1.3, 12, Color("#ffe6a0"), 2.0, true)
		"trick":
			var r := Rect2(c - Vector2(11, 11), Vector2(22, 22))
			cv.draw_rect(r, color)
			cv.draw_rect(r, color.lightened(0.4), false, 2.0)
			cv.draw_string(ThemeDB.fallback_font, c + Vector2(-4, 6), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
		_:
			cv.draw_colored_polygon(Fx._ellipse(c, 11.0, 9.0, t * 3.0), color)


# A move at time fx.t. Reduce motion swaps every animation for a brief flash where it lands.
static func draw_move(cv: CanvasItem, fx: Dictionary, still: bool) -> void:
	var style: String = fx.style
	var p: float = clampf(fx.t / fx.life, 0.0, 1.0)
	var col: Color = fx.color
	var extra: String = fx.extra
	var enemy: Vector2 = fx.from
	var hero: Vector2 = fx.hero
	var field: Rect2 = fx.field
	var seed_value: float = fx.seed
	var fade := 1.0 - p
	if still:
		if style in ON_HERO:
			cv.draw_arc(hero, 46.0, 0.0, TAU, 32, Color(col, 0.75 * fade), 4.0, true)
		elif style in ON_ENEMY:
			cv.draw_arc(enemy, 46.0, 0.0, TAU, 32, Color(col, 0.75 * fade), 4.0, true)
		else:
			cv.draw_rect(field, Color(col, 0.14 * fade))
			cv.draw_rect(field, Color(col, 0.6 * fade), false, 3.0)
		return
	var top := field.position.y
	var bottom := field.end.y
	match style:
		"bite", "jaws":
			var c := hero if style == "bite" else Vector2(field.get_center().x, top + 70.0)
			var width := 108.0 if style == "bite" else field.size.x * 0.82
			var depth := 22.0 if style == "bite" else 34.0
			var gap := 44.0 if style == "bite" else 74.0
			var close := clampf(p / 0.35, 0.0, 1.0)
			close = close * close
			if p > 0.55:
				close = 1.0 - (p - 0.55) / 0.45 * 0.6
			var alpha := minf(1.0, p * 6.0) * (1.0 if p < 0.7 else (1.0 - p) / 0.3)
			var tooth := Color(col, alpha)
			_teeth(cv, c - Vector2(0, gap * (1.0 - close) + depth * 0.3), width, depth, true, tooth)
			_teeth(cv, c + Vector2(0, gap * (1.0 - close) + depth * 0.3), width, depth, false, tooth)
			if p > 0.3 and p < 0.75:
				Fx._burst(cv, c, (p - 0.3) / 0.45, Color("#ff3d5e"), 12, 50.0, seed_value)
		"claw":
			var c := hero if extra != "board" else field.get_center() - Vector2(0, 60)
			var lines := 1 if extra == "stab" else 3
			var size := 70.0 if extra != "board" else 160.0
			for k in lines:
				var reveal := clampf(p * 3.5 - k * 0.35, 0.0, 1.0)
				var a := c + Vector2((k - (lines - 1) * 0.5) * size * 0.28 - size * 0.3, -size * 0.5)
				var b := a + Vector2(size * 0.6, size)
				cv.draw_line(a, a.lerp(b, reveal), Color(col, fade), (6.0 if lines > 1 else 4.0) * fade + 1.0, true)
				if extra == "stab":
					cv.draw_colored_polygon(PackedVector2Array([a.lerp(b, reveal), a.lerp(b, reveal) + Vector2(-10, -4), a.lerp(b, reveal) + Vector2(-4, -10)]), Color(col, fade))
			Fx._burst(cv, c, clampf(p * 1.5 - 0.3, 0.0, 1.0), Color("#ff3d5e"), 10, 45.0, seed_value)
		"leap":
			var q := clampf(p / 0.85, 0.0, 1.0)
			var start := Vector2(field.end.x + 50.0, top + field.size.y * 0.62)
			var finish := Vector2(field.position.x - 30.0, top + field.size.y * 0.5)
			var c := start.lerp(finish, q) + Vector2(0, -sin(PI * q) * field.size.y * 0.3)
			var scale := 1.6 + 0.9 * sin(PI * q)
			var shape: Array = BIRD if extra == "bird" else BEAST
			var alpha := minf(1.0, q * 5.0) * (1.0 if p < 0.85 else (1.0 - p) / 0.15)
			var ground := Vector2(c.x, bottom - 30.0)
			cv.draw_colored_polygon(Fx._ellipse(ground, 40.0 * scale * (0.6 + 0.4 * (1.0 - sin(PI * q))), 8.0, 0.0), Color(0, 0, 0, 0.3 * alpha))
			for k in 3:
				var trail := start.lerp(finish, maxf(0.0, q - 0.06 * (k + 1))) + Vector2(0, -sin(PI * maxf(0.0, q - 0.06 * (k + 1))) * field.size.y * 0.3)
				cv.draw_colored_polygon(_shape(shape, trail, scale, true), Color(col, 0.2 * alpha / (k + 1)))
			var body := _shape(shape, c, scale, true)
			cv.draw_colored_polygon(body, Color(0.02, 0.01, 0.05, 0.82 * alpha))
			cv.draw_polyline(Fx._close(body), Color(col, 0.9 * alpha), 2.5, true)
			if p > 0.8:
				Fx._burst(cv, hero, (p - 0.8) / 0.2, Color("#ff3d5e"), 8, 40.0, seed_value)
		"drop":
			for k in 4:
				var x := field.position.x + (0.15 + 0.7 * Fx.rand(seed_value + k)) * field.size.x
				var local := clampf(p * 1.4 - k * 0.1, 0.0, 1.0)
				var land := bottom - 60.0 - Fx.rand(seed_value + k * 3.0) * 160.0
				var y := lerpf(top - 40.0, land, minf(1.0, local / 0.6) ** 2)
				if local < 0.6:
					var c := Vector2(x, y)
					match extra:
						"flame":
							_flame(cv, c, 15.0, 34.0, col, fx.t, k)
						"blob":
							cv.draw_colored_polygon(Fx._ellipse(c, 22.0, 17.0, 0.0), Color(col, 0.92))
						"ash":
							Fx._circle(cv, c, 18.0, col)
						_:
							_rock(cv, c, 21.0, col, seed_value + k)
				else:
					var q := (local - 0.6) / 0.4
					for d in 6:
						var off := Vector2(cos(d * 1.1) * 30.0 * q, -sin(d * 0.7 + 0.4) * 14.0 * q)
						Fx._circle(cv, Vector2(x, land) + off, 5.0 * (1.0 - q), Color(col.lightened(0.3), 0.7 * (1.0 - q)))
		"drip":
			for k in 7:
				var x := field.position.x + (0.08 + 0.84 * Fx.rand(seed_value + k * 2.3)) * field.size.x
				var local := clampf(p * 1.5 - Fx.rand(seed_value + k) * 0.5, 0.0, 1.0)
				var land := bottom - 40.0 - Fx.rand(seed_value + k * 5.0) * 200.0
				if local < 0.65:
					var y := lerpf(top - 10.0, land, (local / 0.65) ** 2)
					cv.draw_colored_polygon(Fx._drop(Vector2(x, y), 9.0, 21.0, 0.0), Color(col, 0.95))
				elif local < 1.0:
					var q := (local - 0.65) / 0.35
					cv.draw_colored_polygon(Fx._ellipse(Vector2(x, land), 7.0 + 12.0 * q, 3.0 + 2.0 * q, 0.0), Color(col, 0.85 * (1.0 - q)))
		"drain":
			for k in 8:
				var local := clampf(p * 1.6 - k * 0.08, 0.0, 1.0)
				if local <= 0.0 or local >= 1.0:
					continue
				var c := hero.lerp(enemy, local) + Vector2(0, sin(local * PI * 3.0 + k) * 18.0 - sin(PI * local) * 40.0)
				Fx._circle(cv, c, 5.0 * (1.0 - local * 0.4), Color(col, 0.9))
			Fx._circle(cv, enemy, 50.0 * sin(PI * p), Color(col, 0.12 * sin(PI * p)))
		"shell":
			var close := clampf(p / 0.5, 0.0, 1.0)
			for k in 5:
				var a := TAU * k / 5.0 + p * 3.0
				var r := 90.0 - 34.0 * close
				cv.draw_arc(enemy, r, a, a + 0.9, 10, Color(col, fade * 0.95), 10.0, true)
			if p > 0.5:
				cv.draw_arc(enemy, 56.0, 0.0, TAU, 32, Color(Color.WHITE, (1.0 - p) * 1.4), 3.0, true)
		"roll":
			var q := clampf(p / 0.8, 0.0, 1.0)
			var path := Vector2(lerpf(enemy.x, hero.x, q), lerpf(enemy.y, hero.y, q) + sin(PI * q) * 140.0)
			Fx._circle(cv, path, 22.0, Color(col, minf(1.0, fade * 3.0)))
			for k in 4:
				var a := -q * 30.0 + TAU * k / 4.0
				cv.draw_line(path + Vector2.from_angle(a) * 6.0, path + Vector2.from_angle(a) * 20.0, Color(col.darkened(0.4), minf(1.0, fade * 3.0)), 2.5, true)
			for k in 5:
				var back := maxf(0.0, q - 0.05 * (k + 1))
				Fx._circle(cv, Vector2(lerpf(enemy.x, hero.x, back), lerpf(enemy.y, hero.y, back) + sin(PI * back) * 140.0 + 18.0), 5.0 - k * 0.8, Color(col.lightened(0.3), 0.4 * fade))
			if p > 0.75:
				Fx._burst(cv, hero, (p - 0.75) / 0.25, col, 10, 45.0, seed_value)
		"hex":
			cv.draw_rect(field, Color(col, 0.1 * sin(PI * p)))
			for k in 4:
				var c := field.position + Vector2((0.15 + 0.7 * Fx.rand(seed_value + k)) * field.size.x, (0.45 + 0.5 * Fx.rand(seed_value + k * 4.0)) * field.size.y)
				var grow := clampf(p * 3.0 - k * 0.25, 0.0, 1.0)
				var star := Fx._star(c, 26.0 * grow, 10.0 * grow, 5, p * 2.0 + k)
				if grow > 0.05:
					cv.draw_polyline(Fx._close(star), Color(col, fade), 2.0, true)
					cv.draw_arc(c, 30.0 * grow, 0.0, TAU, 24, Color(col, 0.7 * fade), 1.5, true)
		"shade":
			var reach := clampf(p / 0.45, 0.0, 1.0)
			var alpha := 0.55 * (1.0 if p < 0.6 else (1.0 - p) / 0.4)
			cv.draw_rect(Rect2(field.position, Vector2(field.size.x, field.size.y * reach)), Color(col, alpha))
			var orb := Vector2(field.get_center().x, top + 50.0)
			if extra == "sun":
				Fx._circle(cv, orb, 26.0, Color("#ffd84a", alpha * 1.5))
				Fx._circle(cv, orb + Vector2(28.0 * (1.0 - reach), 0), 26.0, Color(col.darkened(0.5), alpha * 1.7))
			else:
				Fx._circle(cv, orb, 24.0, Color("#e8e4ff", alpha * 1.6))
				Fx._circle(cv, orb + Vector2(10, -6), 21.0, Color(col, alpha * 1.8))
		"lob":
			var landing := field.position + Vector2((0.25 + 0.5 * Fx.rand(seed_value)) * field.size.x, field.size.y * 0.72)
			if p < Fx.IMPACT:
				var c := Fx.travel_point(enemy, landing, p, false)
				_object(cv, extra, c, col, fx.t)
			else:
				Fx._burst(cv, landing, (p - Fx.IMPACT) / (1.0 - Fx.IMPACT), col, 14, 55.0, seed_value)
		"smash":
			var c := Vector2(field.position.x + field.size.x * (0.3 + 0.4 * Fx.rand(seed_value)), top + field.size.y * 0.6)
			var swing := clampf(p / 0.4, 0.0, 1.0)
			var angle := lerpf(-1.9, 0.0, swing * swing)
			var pivot := c + Vector2(90, -60)
			var head := pivot + Vector2(-110, 0).rotated(angle)
			var alpha := 1.0 if p < 0.7 else (1.0 - p) / 0.3
			cv.draw_line(pivot, head, Color(col.darkened(0.2), alpha), 7.0, true)
			cv.draw_colored_polygon(Fx._ellipse(head, 20.0, 15.0, angle), Color(col, alpha))
			if p > 0.4:
				var q := (p - 0.4) / 0.6
				cv.draw_arc(head, 20.0 + 80.0 * q, 0.0, TAU, 32, Color(Color.WHITE, 0.7 * (1.0 - q)), 3.0, true)
				Fx._burst(cv, head, q, Color("#c9b8a0"), 10, 60.0, seed_value)
		"summon":
			cv.draw_colored_polygon(Fx._ellipse(enemy + Vector2(0, 50), 50.0 * sin(PI * p), 12.0 * sin(PI * p), 0.0), Color(col, 0.35))
			for k in 12:
				var local := fposmod(p * 1.5 + Fx.rand(seed_value + k), 1.0)
				var c := enemy + Vector2((Fx.rand(seed_value + k * 2.0) - 0.5) * 90.0, 50.0 - local * 110.0)
				cv.draw_colored_polygon(Fx._star(c, 5.0, 2.0, 4), Color(col.lightened(0.3), (1.0 - local) * fade))
		"rise":
			for k in 6:
				var x := field.position.x + (k + 0.5) * field.size.x / 6.0
				var local := clampf(p * 1.6 - Fx.rand(seed_value + k) * 0.4, 0.0, 1.0)
				var y := bottom - 10.0 - 70.0 * sin(PI * local)
				var alpha := sin(PI * local)
				cv.draw_line(Vector2(x - 12, y), Vector2(x + 12, y - 8), Color(col, alpha), 5.0, true)
				Fx._circle(cv, Vector2(x - 12, y), 4.5, Color(col, alpha))
				Fx._circle(cv, Vector2(x + 12, y - 8), 4.5, Color(col, alpha))
				Fx._circle(cv, Vector2(x, y - 26), 9.0, Color(col, alpha * 0.85))
				Fx._circle(cv, Vector2(x - 3, y - 27), 2.0, Color(0, 0, 0, alpha))
				Fx._circle(cv, Vector2(x + 3, y - 27), 2.0, Color(0, 0, 0, alpha))
		"flames":
			cv.draw_rect(field, Color(col, 0.1 * sin(PI * p)))
			for k in 9:
				var x := field.position.x + (k + 0.5) * field.size.x / 9.0
				var h := (30.0 + 40.0 * Fx.rand(seed_value + k)) * sin(PI * p)
				_flame(cv, Vector2(x, bottom - 12.0 - Fx.rand(seed_value + k * 3.0) * 120.0), 10.0 * sin(PI * p) + 0.5, h + 1.0, Color(col, 0.85), fx.t, k)
		"breath":
			var reach := clampf(p / 0.5, 0.0, 1.0)
			var mouth := enemy + Vector2(-40, 10)
			var end := mouth.lerp(Vector2(field.position.x + 20, field.get_center().y + 60), reach)
			var spread := 140.0 * reach
			var alpha := 0.5 * (1.0 if p < 0.7 else (1.0 - p) / 0.3)
			cv.draw_colored_polygon(PackedVector2Array([mouth, end + Vector2(0, -spread), end + Vector2(0, spread)]), Color(col, alpha))
			for k in 18:
				var local := fposmod(p * 2.0 + Fx.rand(seed_value + k), 1.0) * reach
				var c := mouth.lerp(end, local) + Vector2(0, (Fx.rand(seed_value + k * 3.0) - 0.5) * spread * 2.0 * local)
				Fx._circle(cv, c, 4.0 + 6.0 * local, Color(col.lerp(Color("#ffe08a"), Fx.rand(k)), alpha * 1.6))
		"web":
			var grow := clampf(p / 0.4, 0.0, 1.0)
			var alpha := 1.0 if p < 0.7 else (1.0 - p) / 0.3
			_web(cv, field.get_center() + Vector2(0, 60), 170.0 * grow, Color(col, 0.75 * alpha))
			_web(cv, hero, 60.0 * grow, Color(col, 0.75 * alpha))
		"pinch":
			var close := clampf(p / 0.45, 0.0, 1.0)
			var alpha := 1.0 if p < 0.7 else (1.0 - p) / 0.3
			var y := field.get_center().y + 40.0
			for side in [-1.0, 1.0]:
				var edge := Vector2(field.get_center().x + side * (field.size.x * 0.5 + 30.0 - 60.0 * close), y)
				var open := 0.7 * (1.0 - close) + 0.08
				for jaw in [-1.0, 1.0]:
					var arc := PackedVector2Array()
					for i in 8:
						var a: float = PI * (1.0 if side > 0 else 0.0) + jaw * (open + i * 0.09)
						arc.append(edge + Vector2.from_angle(a) * (40.0 - i * 2.0) * Vector2(1.0, 0.9) + Vector2(side * -10.0, 0))
					cv.draw_polyline(arc, Color(col, alpha), 9.0, true)
			if p > 0.45:
				Fx._burst(cv, field.position + Vector2(18, y - field.position.y), (p - 0.45) / 0.55, col, 6, 30.0, seed_value)
				Fx._burst(cv, Vector2(field.end.x - 18, y), (p - 0.45) / 0.55, col, 6, 30.0, seed_value + 3.0)
		"aura":
			for k in 3:
				var q := clampf(p * 1.4 - k * 0.2, 0.0, 1.0)
				cv.draw_arc(enemy, 30.0 + 40.0 * q, 0.0, TAU, 32, Color(col, 1.0 - q), 3.0, true)
			for k in 6:
				var local := fposmod(p * 1.3 + k / 6.0, 1.0)
				var c := enemy + Vector2((k - 2.5) * 16.0, 40.0 - local * 90.0)
				cv.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -7), c + Vector2(6, 2), c + Vector2(-6, 2)]), Color(col.lightened(0.2), (1.0 - local) * fade))
		"bolt":
			if p < Fx.IMPACT:
				for k in 5:
					Fx._circle(cv, Fx.travel_point(enemy, hero, p - k * 0.03, false), 9.0 - k * 1.5, Color(col.lightened(0.1 * k), 0.8 - k * 0.14))
				Fx._circle(cv, Fx.travel_point(enemy, hero, p, false), 5.0, Color.WHITE)
			else:
				Fx._burst(cv, hero, (p - Fx.IMPACT) / (1.0 - Fx.IMPACT), col, 16, 55.0, seed_value)
		"sweep":
			var q := clampf(p / 0.7, 0.0, 1.0)
			var y := bottom - 70.0
			var x := lerpf(field.end.x + 40.0, field.position.x - 40.0, q)
			var alpha := 1.0 if p < 0.75 else (1.0 - p) / 0.25
			var tail := PackedVector2Array()
			for i in 10:
				tail.append(Vector2(x + i * 22.0, y - sin(i * 0.45 + q * 6.0) * 18.0 - i * 3.0))
			cv.draw_polyline(tail, Color(col, alpha), 18.0, true)
			for i in 4:
				cv.draw_line(Vector2(x + 30.0 + i * 30.0, y + 30.0 + i * 4.0), Vector2(x + 110.0 + i * 40.0, y + 30.0 + i * 4.0), Color(Color.WHITE, 0.35 * alpha), 2.0, true)
		"stomp":
			var c := Vector2(field.get_center().x, top + 40.0)
			var fall := clampf(p / 0.35, 0.0, 1.0)
			var alpha := 1.0 if p < 0.6 else (1.0 - p) / 0.4
			var foot := c + Vector2(0, -120.0 * (1.0 - fall * fall))
			cv.draw_colored_polygon(Fx._ellipse(foot, 70.0, 40.0, 0.0), Color(col.darkened(0.5), 0.75 * alpha))
			for k in 4:
				Fx._circle(cv, foot + Vector2(-48.0 + k * 32.0, -34.0), 15.0, Color(col.darkened(0.5), 0.75 * alpha))
			if p > 0.35:
				var q := (p - 0.35) / 0.65
				for k in 2:
					cv.draw_arc(c, 40.0 + 160.0 * clampf(q - k * 0.15, 0.0, 1.0), 0.0, PI, 32, Color(col.lightened(0.3), 0.6 * (1.0 - q)), 4.0, true)
				for k in 5:
					var a := PI * 0.15 + PI * 0.7 * k / 4.0
					cv.draw_polyline(PackedVector2Array([c, c + Vector2.from_angle(a) * 40.0 * q + Vector2(6, 0), c + Vector2.from_angle(a) * 90.0 * q]), Color(Color("#1a1426"), alpha), 2.5, true)
		"coil":
			var tight := clampf(p / 0.5, 0.0, 1.0)
			var alpha := 1.0 if p < 0.75 else (1.0 - p) / 0.25
			for k in 3:
				var r := lerpf(90.0, 52.0, tight)
				var y := hero.y + (k - 1) * 26.0
				cv.draw_arc(Vector2(hero.x, y), r, PI * 0.05 + p * 4.0, PI * 0.95 + p * 4.0, 20, Color(col, alpha), 9.0, true)
			if tight >= 1.0:
				Fx._burst(cv, hero, (p - 0.5) / 0.5, col, 8, 40.0, seed_value)
		"feathers":
			var x: float = fx.column
			cv.draw_rect(Rect2(x - 30.0, top, 60.0, field.size.y), Color(col, 0.15 * sin(PI * p)))
			for k in 7:
				var local := clampf(p * 1.5 - k * 0.07, 0.0, 1.0)
				var start := enemy
				var finish := Vector2(x + (Fx.rand(seed_value + k) - 0.5) * 50.0, top + 60.0 + k * 50.0)
				var c := start.lerp(finish, local) + Vector2(sin(local * 9.0 + k) * 8.0, 0)
				var a := (finish - start).angle() + sin(fx.t * 10.0 + k) * 0.3
				cv.draw_colored_polygon(Fx._ellipse(c, 13.0, 4.0, a), Color(col, minf(1.0, (1.0 - local) * 4.0) * 0.95))
				cv.draw_line(c - Vector2.from_angle(a) * 14.0, c + Vector2.from_angle(a) * 10.0, Color(col.darkened(0.3), minf(1.0, (1.0 - local) * 4.0)), 1.2, true)
		"dust":
			for k in 22:
				var local := fposmod(Fx.rand(seed_value + k) + p * 0.8, 1.0)
				var c := field.position + Vector2(Fx.rand(seed_value + k * 2.0) * field.size.x + sin(fx.t * 3.0 + k) * 20.0, local * field.size.y)
				cv.draw_colored_polygon(Fx._star(c, 6.0, 2.2, 4, fx.t * 3.0 + k), Color(col, sin(PI * p) * (0.4 + 0.6 * Fx.rand(k * 9.0))))
		_:
			push_error("No drawing for enemy move style %s" % style)


# Lasting look around the hero, the board or the enemies while a status or state holds.
# t is UI time (frozen with reduce motion); `share` fades the look in its last second.
static func draw_lasting(cv: CanvasItem, look: String, t: float, hero: Vector2, field: Rect2, enemies: Array, share: float, still: bool) -> void:
	var col := Color(TINTS.get(look, "#ffffff"))
	var alpha := clampf(share, 0.0, 1.0) * (0.6 if still else 1.0)
	col.a = alpha
	match look:
		"leaves":
			for k in 5:
				var a := t * 1.8 + TAU * k / 5.0
				var c := hero + Vector2(cos(a) * 62.0, sin(a) * 58.0)
				var leaf := Fx._ellipse(c, 11.0, 5.0, a + PI / 2.0 + sin(t * 5.0 + k) * 0.4)
				cv.draw_colored_polygon(leaf, col)
				cv.draw_line(c - Vector2.from_angle(a + PI / 2.0) * 8.0, c + Vector2.from_angle(a + PI / 2.0) * 8.0, Color(col.darkened(0.4), alpha), 1.0, true)
		"bubbles":
			for k in 6:
				var local := fposmod(t * 0.5 + k / 6.0, 1.0)
				var c := hero + Vector2(-44.0 + k * 17.0 + sin(t * 2.0 + k) * 5.0, 50.0 - local * 110.0)
				cv.draw_arc(c, 3.0 + 2.0 * local, 0.0, TAU, 12, Color(col, alpha * (1.0 - local)), 1.5, true)
		"orb":
			var c := hero + Vector2(cos(t * 2.4) * 62.0, sin(t * 2.4) * 20.0 - 52.0)
			Fx._circle(cv, c, 10.0, Color(col, 0.35 * alpha))
			Fx._circle(cv, c, 6.0, Color(col.lightened(0.5), alpha))
			var frame := floorf(t * 12.0)
			for k in 2:
				var a := Fx.rand(frame + k) * TAU
				Fx._zigzag(cv, c, c + Vector2.from_angle(a) * 16.0, frame + k * 5.0, Color(col, alpha), 1.2)
		"embers":
			for k in 12:
				var local := fposmod(t * 0.35 + Fx.rand(k), 1.0)
				var c := Vector2(field.position.x + Fx.rand(k * 2.0) * field.size.x + sin(t * 2.0 + k) * 8.0, field.end.y - local * field.size.y * 0.5)
				Fx._circle(cv, c, 2.5 * (1.0 - local) + 0.5, Color(col, alpha * (1.0 - local)))
		"clocks":
			for e: Vector2 in enemies:
				_clock(cv, e + Vector2(36, -36), 11.0, col, t)
		"sparks":
			var frame := floorf(t * 10.0)
			for k in 4:
				var a := Fx.rand(frame * 3.0 + k) * TAU
				var c := hero + Vector2.from_angle(a) * 52.0
				Fx._zigzag(cv, c, c + Vector2.from_angle(a + 0.6) * 14.0, frame + k, col, 1.6)
		"blades":
			var c := hero + Vector2(0, -64)
			Fx._sword(cv, c, 13.0, PI / 4.0 + sin(t * 2.0) * 0.1, col)
			Fx._sword(cv, c, 13.0, -PI / 4.0 - sin(t * 2.0) * 0.1, col)
			var g := fposmod(t * 0.6, 1.0)
			cv.draw_colored_polygon(Fx._star(c + Vector2(-8, -8).lerp(Vector2(8, 8), g), 5.0 * sin(PI * g), 1.5, 4), Color(1, 1, 1, alpha * sin(PI * g)))
		"guard":
			cv.draw_arc(hero, 58.0, 0.0, TAU, 40, Color(col, alpha * (0.5 + 0.25 * sin(t * 3.0))), 3.0, true)
			cv.draw_colored_polygon(Fx._shield(hero + Vector2(44, 40), 9.0), col)
		"afterimage":
			for k in 2:
				var off := Vector2(sin(t * 6.0 + k * PI) * 7.0, 0)
				var r := Rect2(hero - Vector2(49, 49) + off * (k + 1), Vector2(98, 98))
				cv.draw_rect(r, Color(col, alpha * 0.35 / (k + 1)), false, 2.0)
		"arrows":
			for k in 3:
				var local := fposmod(t * 0.7 + k / 3.0, 1.0)
				var c := hero + Vector2(56, 40 - local * 90.0)
				cv.draw_polyline(PackedVector2Array([c + Vector2(-6, 4), c, c + Vector2(6, 4)]), Color(col, alpha * (1.0 - local)), 2.5, true)
		"burn", "venom":
			for k in 5:
				var base := hero + Vector2(-40.0 + k * 20.0, 48.0)
				if look == "burn":
					_flame(cv, base, 5.0, 12.0 + 5.0 * sin(t * 8.0 + k * 2.0), col, t, k)
				else:
					var local := fposmod(t * 0.6 + Fx.rand(k), 1.0)
					Fx._circle(cv, base + Vector2(0, -local * 70.0), 3.5 * (1.0 - local) + 1.0, Color(col, alpha * (1.0 - local)))
		"smoulder":
			for k in 8:
				var base := Vector2(field.position.x + (k + 0.5) * field.size.x / 8.0, field.end.y + 2.0)
				_flame(cv, base, 5.0, 10.0 + 4.0 * sin(t * 7.0 + k * 1.3), Color(col, alpha * 0.8), t, k)
		"crushed":
			for k in 6:
				var x := field.position.x + (k + 0.5) * field.size.x / 6.0
				cv.draw_polyline(PackedVector2Array([Vector2(x - 10, field.position.y), Vector2(x - 2, field.position.y + 10), Vector2(x + 6, field.position.y + 4), Vector2(x + 12, field.position.y + 16)]), col, 2.0, true)
				var local := fposmod(t * 0.8 + Fx.rand(k), 1.0)
				Fx._circle(cv, Vector2(x + sin(k + t) * 6.0, field.position.y + 8.0 + local * 30.0), 3.0 * (1.0 - local), Color(col, alpha * (1.0 - local)))
		"haste":
			for side in [field.position.x - 10.0, field.end.x + 10.0]:
				for k in 3:
					var local := fposmod(t * 1.4 + k / 3.0, 1.0)
					var y := field.end.y - local * field.size.y
					cv.draw_line(Vector2(side, y), Vector2(side, y - 26.0), Color(col, alpha * (1.0 - local)), 2.5, true)
		"bound":
			for k in 2:
				var y := hero.y + (k - 0.5) * 34.0
				cv.draw_arc(Vector2(hero.x, y), 54.0, PI * 0.08 + sin(t * 2.0) * 0.05, PI * 0.92, 18, col, 7.0, true)
		"webbed":
			_web(cv, hero, 56.0, Color(col, alpha * 0.7))
		"dazed":
			for k in 4:
				var a := t * 3.2 + TAU * k / 4.0
				cv.draw_colored_polygon(Fx._star(hero + Vector2(cos(a) * 34.0, -50.0 + sin(a) * 6.0), 7.0, 3.0, 5, t), col)
		"sealed":
			# Padlocked board: a pulsing frame with chain links across the corners.
			var pulse := 0.6 + 0.4 * sin(t * 3.0)
			cv.draw_rect(field.grow(4.0), Color(col, alpha * pulse), false, 3.0)
			for corner: Vector2 in [field.position, Vector2(field.end.x, field.position.y), Vector2(field.position.x, field.end.y), field.end]:
				var inward := (field.get_center() - corner).normalized()
				for k in 3:
					var c := corner + inward * (10.0 + k * 12.0)
					cv.draw_arc(c, 5.0, 0.0, TAU, 12, Color(col, alpha * 0.85), 2.0, true)
		"armor", "barrier", "sun", "aflame", "stunned", "enraged":
			pass
		_:
			push_error("No drawing for lasting look %s" % look)


# Lasting look on one enemy (Curl armor, barrier, stored sun power, burning, stunned).
static func draw_enemy_state(cv: CanvasItem, look: String, rect: Rect2, t: float, colors: Array, still: bool) -> void:
	var c := rect.get_center()
	var r := rect.size.x * 0.5
	var col := Color(TINTS[look])
	if still:
		col.a = 0.6
	match look:
		"armor":
			for k in 6:
				var a := t * 0.8 + TAU * k / 6.0
				cv.draw_arc(c, r + 8.0, a, a + 0.75, 8, col, 6.0, true)
		"barrier":
			for k in colors.size():
				var a := t * 1.5 + TAU * k / maxf(1.0, colors.size())
				var color: Color = colors[k]
				color.a = col.a
				cv.draw_arc(c, r + 10.0, a, a + 1.4, 16, color, 3.0, true)
				Fx._circle(cv, c + Vector2.from_angle(a + 1.4) * (r + 10.0), 4.0, color)
		"sun":
			for k in 10:
				var a := t * 0.5 + TAU * k / 10.0
				var reach := r + 8.0 + 6.0 * sin(t * 4.0 + k)
				cv.draw_line(c + Vector2.from_angle(a) * (r + 2.0), c + Vector2.from_angle(a) * reach, Color(col, col.a * 0.9), 3.0, true)
		"aflame":
			for k in 3:
				_flame(cv, rect.end - Vector2(14.0 + k * 16.0, 4.0), 5.0, 12.0 + 4.0 * sin(t * 8.0 + k), col, t, k)
		"enraged":
			var pulse := 0.5 + 0.5 * sin(t * 6.0)
			cv.draw_arc(c, r + 5.0 + pulse * 3.0, 0.0, TAU, 32, Color(col, col.a * (0.45 + 0.4 * pulse)), 4.0, true)
			for k in 4:
				var a := TAU * k / 4.0 + PI / 4.0
				var p := c + Vector2.from_angle(a) * (r + 2.0)
				cv.draw_line(p, p + Vector2.from_angle(a) * (7.0 + pulse * 4.0), col, 3.0, true)
		"stunned":
			for k in 3:
				var a := t * 3.0 + TAU * k / 3.0
				cv.draw_colored_polygon(Fx._star(Vector2(c.x + cos(a) * r * 0.6, rect.position.y - 4.0 + sin(a) * 5.0), 6.0, 2.5, 5, t), col)
		_:
			push_error("No drawing for enemy state %s" % look)
