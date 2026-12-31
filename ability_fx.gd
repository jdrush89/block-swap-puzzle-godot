extends RefCounted
# Purely visual ability art: a looping "ready" icon for each ability box and a themed effect
# when an ability is used. Everything is drawn from elapsed time, so it holds no gameplay state
# and runs the same on the single-threaded web export.

# How each ability's use effect travels: from the hero to its target(s), over the board, or on the hero.
const KINDS := {
	"fireball": "projectile", "lightning-ball": "chain", "rainbow-blast": "rainbow", "fire-storm": "board",
	"void-out": "row", "slow": "enemies", "leaf-shield": "hero", "cleanse": "hero",
	"slash": "strike", "concussion": "strike", "wild-strike": "strike", "shield-bash": "projectile",
	"riposte": "hero", "energize": "hero", "raccoon-bite": "strike",
}
const LIFE := {
	"fireball": 0.75, "lightning-ball": 0.8, "rainbow-blast": 0.9, "fire-storm": 1.2, "void-out": 0.7,
	"slow": 0.9, "leaf-shield": 0.8, "cleanse": 0.8, "slash": 0.45, "concussion": 0.55,
	"wild-strike": 0.55, "shield-bash": 0.6, "riposte": 0.7, "energize": 0.8, "raccoon-bite": 0.5,
}
# Abilities that hit every enemy, so their effect goes to all of them.
const ALL_TARGETS := ["lightning-ball", "slow", "wild-strike"]
const TINTS := {
	"fireball": Color("#ff7a2f"), "leaf-shield": Color("#3ddc71"), "cleanse": Color("#4fb6ff"),
	"lightning-ball": Color("#ffe14d"), "fire-storm": Color("#ff4b3a"), "void-out": Color("#b46cff"),
	"slow": Color("#8fb7ff"), "rainbow-blast": Color("#ffffff"), "slash": Color("#e8ecff"),
	"concussion": Color("#ffcf5a"), "wild-strike": Color("#ff5a6e"), "shield-bash": Color("#9fc3ff"),
	"riposte": Color("#f0d080"), "energize": Color("#ffd84a"), "raccoon-bite": Color("#a8e05a"),
}
const RAINBOW := [Color("#ff304c"), Color("#128af9"), Color("#13c94c"), Color("#ffce00"), Color("#0bc9d2"), Color("#be63ee")]
const IMPACT := 0.55 # share of a projectile effect spent travelling before it bursts


static func base(id: String) -> String:
	return id.trim_suffix("-2")


# Every ability with its own ready icon (the others fall back to a plain dot).
static func has_icon(id: String) -> bool:
	return TINTS.has(base(id))


static func tint(id: String) -> Color:
	return TINTS.get(base(id), Color.WHITE)


# Deterministic 0..1 noise so particles are stable from frame to frame.
static func rand(n: float) -> float:
	return fposmod(sin(n * 12.9898 + 78.233) * 43758.5453, 1.0)


# Where a travelling effect is at progress p. With reduce motion it sits on the target instead.
static func travel_point(from: Vector2, to: Vector2, p: float, still: bool) -> Vector2:
	if still:
		return to
	var q := clampf(p / IMPACT, 0.0, 1.0)
	var eased := q * q * (3.0 - 2.0 * q)
	return from.lerp(to, eased) + Vector2(0, -sin(PI * eased) * minf(90.0, from.distance_to(to) * 0.18))


static func make(id: String, hero: Vector2, targets: Array, row_y: float, field: Rect2) -> Dictionary:
	var key := base(id)
	return {"id": key, "t": 0.0, "life": LIFE.get(key, 0.7), "from": hero, "to": targets, "row": row_y, "field": field}


static func _circle(cv: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	if r > 0.05 and color.a > 0.004:
		cv.draw_circle(c, r, color, true, -1, true)


static func _ellipse(c: Vector2, rx: float, ry: float, rot: float, n := 14) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		points.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
	return points


# Flame / drop outline: round bottom with a point on top (pointing along -up rotated by rot).
static func _drop(c: Vector2, w: float, h: float, rot := 0.0) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 13:
		var a := PI * i / 12.0
		points.append(c + Vector2(cos(a) * w, sin(a) * w).rotated(rot))
	points.append(c + Vector2(0, -h).rotated(rot))
	return points


static func _shield(c: Vector2, r: float) -> PackedVector2Array:
	return PackedVector2Array([c + Vector2(-r * 0.8, -r * 0.85), c + Vector2(r * 0.8, -r * 0.85), c + Vector2(r * 0.8, 0.0),
		c + Vector2(0, r), c + Vector2(-r * 0.8, 0.0)])


static func _bolt(c: Vector2, r: float) -> PackedVector2Array:
	return PackedVector2Array([c + Vector2(0.15, -1.0) * r, c + Vector2(-0.5, 0.1) * r, c + Vector2(-0.05, 0.1) * r,
		c + Vector2(-0.2, 1.0) * r, c + Vector2(0.5, -0.15) * r, c + Vector2(0.05, -0.15) * r])


static func _star(c: Vector2, r: float, inner: float, points := 5, rot := 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in points * 2:
		var a := rot - PI / 2.0 + PI * i / points
		out.append(c + Vector2.from_angle(a) * (r if i % 2 == 0 else inner))
	return out


static func _zigzag(cv: CanvasItem, a: Vector2, b: Vector2, seed_value: float, color: Color, width := 2.0) -> void:
	var points := PackedVector2Array([a])
	var normal := (b - a).orthogonal().normalized()
	for i in range(1, 6):
		var spread := (rand(seed_value + i) - 0.5) * a.distance_to(b) * 0.25
		points.append(a.lerp(b, i / 6.0) + normal * spread)
	points.append(b)
	cv.draw_polyline(points, color, width, true)


static func _sword(cv: CanvasItem, c: Vector2, r: float, rot: float, color: Color) -> void:
	var tip := c + Vector2(0, -r).rotated(rot)
	var hilt := c + Vector2(0, r * 0.55).rotated(rot)
	cv.draw_line(hilt, tip, color, maxf(2.0, r * 0.16), true)
	cv.draw_line(hilt + Vector2(-r * 0.3, 0).rotated(rot), hilt + Vector2(r * 0.3, 0).rotated(rot), color.darkened(0.2), maxf(2.0, r * 0.12), true)
	cv.draw_line(hilt, c + Vector2(0, r * 0.85).rotated(rot), Color("#8a5a32"), maxf(2.0, r * 0.12), true)


static func _burst(cv: CanvasItem, c: Vector2, q: float, color: Color, count := 18, reach := 60.0, seed_value := 0.0) -> void:
	if q < 0.0 or q > 1.0:
		return
	var fade := 1.0 - q
	cv.draw_arc(c, 8.0 + reach * 0.7 * q, 0.0, TAU, 32, Color(color, 0.6 * fade), 3.0 * fade + 0.5, true)
	_circle(cv, c, 16.0 * (1.0 - q * q), Color(color.lightened(0.5), 0.8 * fade))
	for k in count:
		var angle := TAU * k / count + rand(seed_value + k) * 0.6
		var dist := reach * q * (0.55 + 0.6 * rand(seed_value + k * 3.1))
		var p := c + Vector2.from_angle(angle) * dist + Vector2(0, 30.0 * q * q)
		_circle(cv, p, (2.0 + 2.5 * rand(seed_value + k * 1.7)) * fade, Color(color.lerp(Color.WHITE, rand(seed_value + k * 5.3) * 0.5), fade))


# Looping icon inside an ability box. `lit` = ready to use; `still` = reduce motion (no animation).
static func ready_icon(cv: CanvasItem, id: String, c: Vector2, r: float, t: float, lit: bool, still: bool) -> void:
	var key := base(id)
	var col := tint(key)
	if not lit:
		col = col.darkened(0.55)
		col.a = 0.55
		t = 0.0
	elif still:
		t = 0.0
	var glow := 0.5 + 0.5 * sin(t * 4.0) if lit and not still else 0.6
	if lit:
		_circle(cv, c, r * (0.92 + 0.06 * glow), Color(col, 0.13 + 0.08 * glow))
	var animate := lit and not still
	match key:
		"fireball":
			var flick := 1.0 + (0.1 * sin(t * 17.0) + 0.06 * sin(t * 29.0) if animate else 0.0)
			cv.draw_colored_polygon(_drop(c + Vector2(0, r * 0.18), r * 0.46, r * 0.85 * flick), col)
			cv.draw_colored_polygon(_drop(c + Vector2(0, r * 0.28), r * 0.28, r * 0.5 * flick), col.lightened(0.45))
			_circle(cv, c + Vector2(0, r * 0.32), r * 0.14, Color("#fff4c8", col.a))
			if animate:
				for k in 5:
					var phase := fposmod(t * 0.9 + k / 5.0, 1.0)
					_circle(cv, c + Vector2(sin(k * 2.1 + t * 3.0) * r * 0.4, r * 0.25 - phase * r * 1.05), 2.2 * (1.0 - phase), Color(col.lightened(0.3), 1.0 - phase))
		"leaf-shield":
			cv.draw_colored_polygon(_shield(c, r * 0.62), col.darkened(0.35))
			cv.draw_polyline(_close(_shield(c, r * 0.62)), col, 2.0, true)
			for k in 3:
				var a := t * 1.6 + TAU * k / 3.0
				var p := c + Vector2.from_angle(a) * r * 0.8
				cv.draw_colored_polygon(_ellipse(p, r * 0.2, r * 0.09, a + PI / 2.0), col.lightened(0.25))
		"cleanse":
			var bob := sin(t * 3.0) * r * 0.06 if animate else 0.0
			cv.draw_colored_polygon(_drop(c + Vector2(0, r * 0.2 + bob), r * 0.42, r * 0.8), col)
			_circle(cv, c + Vector2(-r * 0.14, r * 0.28 + bob), r * 0.1, Color(1, 1, 1, 0.7 * col.a))
			if animate:
				for k in 4:
					var phase := fposmod(t * 0.7 + k / 4.0, 1.0)
					cv.draw_arc(c + Vector2((k - 1.5) * r * 0.35, r * 0.7 - phase * r * 1.5), 2.5 + phase * 2.0, 0.0, TAU, 12, Color(col.lightened(0.4), 1.0 - phase), 1.2, true)
		"lightning-ball":
			_circle(cv, c, r * 0.42, col.darkened(0.15))
			_circle(cv, c, r * 0.26, col.lightened(0.5))
			var frame := floorf(t * 10.0)
			for k in 3:
				var a := TAU * k / 3.0 + (rand(frame + k) * 1.5 if animate else 0.3)
				_zigzag(cv, c + Vector2.from_angle(a) * r * 0.4, c + Vector2.from_angle(a + 0.4) * r * 0.95, frame * 7.0 + k, col.lightened(0.3), 1.6)
		"fire-storm":
			cv.draw_colored_polygon(_drop(c + Vector2(0, r * 0.25), r * 0.25, r * 0.5), col)
			for k in 9:
				var a := t * 2.2 + k * 0.7
				var d := r * (0.35 + 0.06 * k)
				_circle(cv, c + Vector2.from_angle(a) * d, 2.4 - k * 0.12, col.lerp(Color("#ffd27a"), rand(k)))
		"void-out":
			_circle(cv, c, r * 0.75, col.darkened(0.6))
			for k in 3:
				var a := (-t * (1.5 + k * 0.6)) + k * 2.0
				cv.draw_arc(c, r * (0.3 + 0.2 * k), a, a + PI * 1.2, 20, col.lightened(0.2 * k), 2.2, true)
			_circle(cv, c, r * 0.16, Color("#1a0d2b", col.a))
		"slow":
			cv.draw_arc(c, r * 0.72, 0.0, TAU, 32, col, 2.5, true)
			for k in 12:
				var a := TAU * k / 12.0
				cv.draw_line(c + Vector2.from_angle(a) * r * 0.58, c + Vector2.from_angle(a) * r * 0.68, Color(col, col.a * 0.7), 1.5, true)
			cv.draw_line(c, c + Vector2.from_angle(t * 0.7 - PI / 2.0) * r * 0.55, col.lightened(0.4), 2.5, true)
			cv.draw_line(c, c + Vector2.from_angle(t * 0.06 - PI / 3.0) * r * 0.35, col.lightened(0.2), 2.5, true)
		"rainbow-blast":
			_circle(cv, c, r * (0.22 + 0.05 * glow), Color(1, 1, 1, col.a))
			for k in 6:
				var a := t * 1.3 + TAU * k / 6.0
				var color: Color = RAINBOW[k]
				if not lit:
					color = Color(color.darkened(0.55), 0.55)
				_circle(cv, c + Vector2.from_angle(a) * r * 0.6, r * 0.15, color)
		"slash":
			_sword(cv, c, r * 0.8, PI / 4.0, col)
			if animate:
				var g := fposmod(t * 0.8, 1.0)
				var glint := c + Vector2(0, r * 0.4 - g * r * 1.2).rotated(PI / 4.0)
				cv.draw_colored_polygon(_star(glint, 6.0 * sin(PI * g), 1.5, 4), Color(1, 1, 1, sin(PI * g)))
		"concussion":
			cv.draw_colored_polygon(_star(c, r * 0.6, r * 0.28, 8, t * 0.4), col.darkened(0.2))
			for k in 3:
				var a := t * 2.5 + TAU * k / 3.0
				cv.draw_colored_polygon(_star(c + Vector2(cos(a) * r * 0.75, sin(a) * r * 0.3 - r * 0.55), r * 0.16, r * 0.07, 5), col.lightened(0.3))
		"wild-strike":
			for k in 3:
				var flash := 1.0
				if animate:
					flash = clampf(1.0 - fposmod(t * 1.4 - k * 0.18, 1.0) * 2.0, 0.55, 1.0)
				var off := Vector2((k - 1) * r * 0.32, 0)
				cv.draw_line(c + off + Vector2(-r * 0.25, -r * 0.6), c + off + Vector2(r * 0.15, r * 0.6), Color(col, col.a * flash), 3.0, true)
		"shield-bash":
			var pulse := 1.0 + 0.08 * sin(t * 5.0) if animate else 1.0
			cv.draw_colored_polygon(_shield(c, r * 0.7 * pulse), col.darkened(0.3))
			cv.draw_polyline(_close(_shield(c, r * 0.7 * pulse)), col.lightened(0.3), 2.0, true)
			_circle(cv, c + Vector2(0, -r * 0.15), r * 0.14, col.lightened(0.5))
		"riposte":
			var swing := sin(t * 3.0) * 0.18 if animate else 0.0
			_sword(cv, c, r * 0.75, PI / 4.0 + swing, col)
			_sword(cv, c, r * 0.75, -PI / 4.0 - swing, col.lightened(0.2))
		"energize":
			for k in 8:
				var a := TAU * k / 8.0
				var reach := r * (0.18 + 0.12 * (0.5 + 0.5 * sin(t * 6.0 + k)))
				cv.draw_line(c + Vector2.from_angle(a) * r * 0.62, c + Vector2.from_angle(a) * (r * 0.62 + reach), Color(col, col.a * 0.8), 2.0, true)
			cv.draw_colored_polygon(_bolt(c, r * 0.55 * (1.0 + 0.06 * glow)), col)
		"raccoon-bite":
			var chomp := 0.5 + 0.5 * sin(t * 5.0) if animate else 0.4
			for side in [-1.0, 1.0]:
				var gum := c + Vector2(0, side * r * (0.22 + 0.2 * chomp))
				cv.draw_rect(Rect2(gum.x - r * 0.62, gum.y - (r * 0.12 if side < 0 else 0.0), r * 1.24, r * 0.12), col.darkened(0.3))
				for k in 4:
					var x0 := -r * 0.6 + k * r * 0.3
					cv.draw_colored_polygon(PackedVector2Array([gum + Vector2(x0, 0), gum + Vector2(x0 + r * 0.3, 0), gum + Vector2(x0 + r * 0.15, -side * r * 0.3)]), Color("#f4f1e8", col.a))
		_:
			_circle(cv, c, r * 0.4, col)


static func _close(points: PackedVector2Array) -> PackedVector2Array:
	var out := points.duplicate()
	out.append(points[0])
	return out


# Use effect at time fx.t. With reduce motion nothing travels or scatters: the target just flashes.
static func draw_effect(cv: CanvasItem, fx: Dictionary, still: bool) -> void:
	var key: String = fx.id
	var p: float = clampf(fx.t / fx.life, 0.0, 1.0)
	var col := tint(key)
	var hero: Vector2 = fx.from
	var targets: Array = fx.to
	var field: Rect2 = fx.field
	if still:
		var fade := 1.0 - p
		for point: Vector2 in (targets if KINDS[key] not in ["hero", "board", "row"] else [hero]):
			cv.draw_arc(point, 46.0, 0.0, TAU, 32, Color(col, 0.7 * fade), 4.0, true)
		if KINDS[key] in ["board", "row"]:
			cv.draw_rect(field, Color(col, 0.12 * fade))
		return
	match KINDS[key]:
		"projectile":
			for to: Vector2 in targets.slice(0, 1):
				if p < IMPACT:
					for k in 6:
						var back := travel_point(hero, to, p - k * 0.025, false)
						_circle(cv, back, (10.0 - k * 1.3), Color(col.lightened(0.25 + 0.08 * k), 0.75 - k * 0.11))
					var head := travel_point(hero, to, p, false)
					if key == "shield-bash":
						cv.draw_colored_polygon(_shield(head, 16.0), col.darkened(0.2))
						cv.draw_polyline(_close(_shield(head, 16.0)), col.lightened(0.4), 2.0, true)
					else:
						cv.draw_colored_polygon(_drop(head, 12.0, 22.0, (to - hero).angle() - PI / 2.0 + PI), col)
						_circle(cv, head, 7.0, Color("#fff0b0"))
				else:
					_burst(cv, to, (p - IMPACT) / (1.0 - IMPACT), col, 22 if key == "fireball" else 14, 70.0 if key == "fireball" else 50.0, hero.x)
		"chain":
			var first: Vector2 = targets[0]
			if p < IMPACT:
				var head := travel_point(hero, first, p, false)
				_circle(cv, head, 13.0, Color(col, 0.5))
				_circle(cv, head, 8.0, col.lightened(0.5))
				_zigzag(cv, head + Vector2(-14, 0), head + Vector2(14, 0), floorf(fx.t * 20.0), col, 1.5)
			else:
				var q := (p - IMPACT) / (1.0 - IMPACT)
				for i in targets.size():
					var to: Vector2 = targets[i]
					if q < 0.6:
						_zigzag(cv, first if i > 0 else hero, to, floorf(fx.t * 25.0) + i * 9.0, Color(col.lightened(0.4), 1.0 - q), 3.0)
					_burst(cv, to, q, col, 12, 45.0, i * 3.0)
		"rainbow":
			for k in 6:
				var to: Vector2 = targets[int(rand(k * 7.0 + hero.y) * targets.size()) % targets.size()]
				var local := (p - k * 0.05) / (1.0 - 0.3)
				if local < 0.0:
					continue
				var color: Color = RAINBOW[k]
				if local < IMPACT:
					var head := travel_point(hero, to + Vector2((k - 2.5) * 6.0, 0), local, false)
					_circle(cv, head, 7.0, color)
					_circle(cv, travel_point(hero, to, local - 0.05, false), 4.0, Color(color, 0.5))
				else:
					_burst(cv, to, (local - IMPACT) / (1.0 - IMPACT), color, 8, 40.0, k * 11.0)
		"board":
			cv.draw_rect(field, Color(col, 0.16 * sin(PI * p)))
			for k in 40:
				var x := field.position.x + rand(k) * field.size.x
				var y := field.position.y + fposmod(rand(k * 3.3) + p * 1.6, 1.0) * field.size.y
				_circle(cv, Vector2(x, y), 2.0 + 2.5 * rand(k * 1.9), Color(col.lerp(Color("#ffd27a"), rand(k * 4.1)), sin(PI * p)))
		"row":
			var y: float = fx.row
			var sweep := field.position.x + field.size.x * minf(1.0, p * 1.6)
			var band := Rect2(field.position.x, y, sweep - field.position.x, 45.0)
			cv.draw_rect(band, Color(col, 0.45 * (1.0 - p)))
			for k in 16:
				var x := field.position.x + rand(k) * (sweep - field.position.x)
				_circle(cv, Vector2(x, y + 22.0 - rand(k * 2.0) * 40.0 * p), 3.0 * (1.0 - p), col.lightened(0.4))
			_circle(cv, Vector2(sweep, y + 22.0), 14.0 * (1.0 - p * 0.5), Color(col.lightened(0.3), 0.8 * (1.0 - p)))
		"enemies":
			for to: Vector2 in targets:
				var r := 30.0 + 30.0 * p
				cv.draw_arc(to, r, 0.0, TAU, 32, Color(col, 1.0 - p), 3.0, true)
				cv.draw_line(to, to + Vector2.from_angle(-PI / 2.0 + p * PI * 1.5) * r * 0.8, Color(col.lightened(0.4), 1.0 - p), 3.0, true)
		"strike":
			for i in targets.size():
				var to: Vector2 = targets[i]
				var fade := 1.0 - p
				match key:
					"slash":
						var arc := PackedVector2Array()
						for k in int(2 + 18 * minf(1.0, p * 2.5)):
							arc.append(to + Vector2.from_angle(-2.4 + k * 0.1) * 48.0)
						if arc.size() > 1:
							cv.draw_polyline(arc, Color(col, fade), 5.0 * fade + 1.0, true)
						_burst(cv, to + Vector2(20, -20), p, col, 8, 30.0, i)
					"concussion":
						cv.draw_colored_polygon(_star(to, 20.0 + 40.0 * p, 10.0 + 14.0 * p, 8, p), Color(col, 0.8 * fade))
						for k in 3:
							var a := p * 6.0 + TAU * k / 3.0
							cv.draw_colored_polygon(_star(to + Vector2(cos(a) * 34.0, sin(a) * 12.0 - 46.0), 8.0, 3.5, 5), Color(col.lightened(0.3), fade))
					"raccoon-bite":
						# Two rows of teeth snap shut on the foe, then a puff of sickly green.
						var shut := minf(1.0, p * 2.2)
						for side in [-1.0, 1.0]:
							var gum := to + Vector2(0, side * (40.0 - 30.0 * shut))
							for k in 4:
								var x0 := -36.0 + k * 18.0
								cv.draw_colored_polygon(PackedVector2Array([gum + Vector2(x0, 0), gum + Vector2(x0 + 18.0, 0), gum + Vector2(x0 + 9.0, -side * 18.0)]), Color("#f4f1e8", fade))
						if p > 0.45:
							_burst(cv, to, (p - 0.45) / 0.55, col, 8, 40.0, i)
					"wild-strike":
						for k in 3:
							var reveal := clampf(p * 3.0 - k * 0.3, 0.0, 1.0)
							var a := to + Vector2((k - 1) * 18.0 - 22.0, -36.0)
							cv.draw_line(a, a.lerp(a + Vector2(36, 72), reveal), Color(col, fade), 5.0, true)
		"hero":
			var fade := 1.0 - p
			match key:
				"leaf-shield":
					cv.draw_arc(hero, 40.0 + 20.0 * p, 0.0, TAU, 40, Color(col, 0.8 * fade), 5.0, true)
					_circle(cv, hero, 40.0 + 20.0 * p, Color(col, 0.12 * fade))
					for k in 6:
						var a := p * 5.0 + TAU * k / 6.0
						cv.draw_colored_polygon(_ellipse(hero + Vector2.from_angle(a) * (30.0 + 35.0 * p), 9.0, 4.0, a + PI / 2.0), Color(col.lightened(0.3), fade))
				"cleanse":
					for k in 3:
						var q := clampf(p * 1.4 - k * 0.2, 0.0, 1.0)
						cv.draw_arc(hero, 20.0 + 50.0 * q, 0.0, TAU, 32, Color(col, 1.0 - q), 3.0, true)
					for k in 10:
						var x := hero.x - 40.0 + rand(k) * 80.0
						_circle(cv, Vector2(x, hero.y + 40.0 - p * (60.0 + rand(k * 2.0) * 40.0)), 3.0, Color(col.lightened(0.4), fade))
				"riposte":
					_sword(cv, hero, 36.0 + 10.0 * p, PI / 4.0 + p * 0.5, Color(col, fade))
					_sword(cv, hero, 36.0 + 10.0 * p, -PI / 4.0 - p * 0.5, Color(col.lightened(0.2), fade))
					_burst(cv, hero + Vector2(0, -20), p, col, 10, 40.0, 5.0)
				"energize":
					for k in 2:
						var q := clampf(p * 1.3 - k * 0.25, 0.0, 1.0)
						cv.draw_arc(hero, 30.0 + 45.0 * q, 0.0, TAU, 32, Color(col, 1.0 - q), 4.0, true)
					cv.draw_colored_polygon(_bolt(hero, 30.0 * (1.0 + 0.3 * sin(PI * p))), Color(col, fade))
