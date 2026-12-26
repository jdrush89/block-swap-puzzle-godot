# Boss emblems for the end of the map, in the spirit of Slay the Spire's boss icons: one symbolic
# part of each boss (not the whole body), drawn in a 176x176 box around the boss node, rasterised at
# quarter resolution and drawn 4x with nearest filtering in an ink style (see pixels()).

const PIXEL := 4
const SIZE := Vector2i(44, 44)
const GLOWS := {"spider_wolf": Color("#ff4040"), "crab": Color("#ffd447"), "dragon": Color("#86ff70"), "shaman": Color("#c49bff")}


static func _poly(points: Array, value := 1) -> Dictionary:
	return {"poly": PackedVector2Array(points), "value": value}


static func _circle(center: Vector2, radius: float, value := 1) -> Dictionary:
	return {"circle": center, "radius": radius, "value": value}


# A jointed limb: thick segments through each point.
static func _limb(points: Array, radius: float, value := 1) -> Array:
	var parts := []
	for i in points.size() - 1:
		parts.append({"from": points[i], "to": points[i + 1], "radius": radius, "value": value})
	return parts


static func _mirror(points: Array) -> Array:
	return points.map(func(p: Vector2) -> Vector2: return Vector2(176.0 - p.x, p.y))


static func shapes(boss: String) -> Array:
	var parts := []
	match boss:
		"spider_wolf":
			# A wolf's head with a spider's cluster of eyes, mandibles, and legs arching behind it.
			for leg: Array in [[Vector2(58, 84), Vector2(24, 30), Vector2(8, 96)], [Vector2(56, 104), Vector2(14, 82), Vector2(6, 148)]]:
				parts.append_array(_limb(leg, 4.5))
				parts.append_array(_limb(_mirror(leg), 4.5))
			for ear: Array in [[Vector2(50, 62), Vector2(44, 12), Vector2(80, 54)]]:
				parts.append(_poly(ear))
				parts.append(_poly(_mirror(ear)))
			parts.append(_poly([Vector2(52, 50), Vector2(88, 60), Vector2(124, 50), Vector2(136, 92), Vector2(112, 130), Vector2(88, 142), Vector2(64, 130), Vector2(40, 92)]))
			parts.append(_poly([Vector2(70, 110), Vector2(106, 110), Vector2(100, 150), Vector2(76, 150)]))
			for fang: Array in [[Vector2(78, 146), Vector2(64, 158), Vector2(74, 172)]]:
				parts.append_array(_limb(fang, 4.0))
				parts.append_array(_limb(_mirror(fang), 4.0))
			for eye: Array in [[Vector2(70, 88), 6.0], [Vector2(80, 74), 4.0], [Vector2(60, 102), 3.5]]:
				parts.append(_circle(eye[0], eye[1], 4))
				parts.append(_circle(Vector2(176.0 - eye[0].x, eye[0].y), eye[1], 4))
		"crab":
			# The Cactus Crab head-on: a wide shell, eye stalks, both claws raised, and a saguaro rising
			# from its back.
			parts.append_array(_limb([Vector2(88, 120), Vector2(88, 18)], 13.0))
			parts.append_array(_limb([Vector2(80, 62), Vector2(62, 62), Vector2(62, 34)], 7.0))
			parts.append_array(_limb([Vector2(96, 48), Vector2(114, 48), Vector2(114, 22)], 7.0))
			for rib in [-5, 5]:
				parts.append_array(_limb([Vector2(88 + rib, 84), Vector2(88 + rib, 20)], 1.0, 5))
			for petal in 5:
				parts.append(_circle(Vector2(88, 8) + Vector2.from_angle(petal * TAU / 5.0 - PI / 2) * 5.0, 4.0, 4))
			var shell := [Vector2(28, 114), Vector2(50, 92), Vector2(88, 86), Vector2(126, 92), Vector2(148, 114), Vector2(140, 134), Vector2(88, 146), Vector2(36, 134)]
			var center := Vector2(88, 116)
			parts.append(_poly(shell.map(func(q: Vector2) -> Vector2: return center + (q - center) * 1.12), 0))
			for side: Array in [[Vector2(44, 128), Vector2(22, 146), Vector2(14, 172)], [Vector2(58, 138), Vector2(44, 156), Vector2(40, 176)]]:
				parts.append_array(_limb(side, 4.0))
				parts.append_array(_limb(_mirror(side), 4.0))
			for arm: Array in [[Vector2(40, 110), Vector2(28, 90), Vector2(24, 74)]]:
				parts.append_array(_limb(arm, 7.0))
				parts.append_array(_limb(_mirror(arm), 7.0))
			for claw: Array in [[Vector2(10, 62), Vector2(2, 26), Vector2(10, 12), Vector2(22, 46)], [Vector2(30, 54), Vector2(42, 28), Vector2(48, 34), Vector2(38, 66)]]:
				parts.append(_poly(claw))
				parts.append(_poly(_mirror(claw)))
			parts.append(_circle(Vector2(24, 64), 14.0))
			parts.append(_circle(Vector2(152, 64), 14.0))
			for eye_x: float in [74.0, 102.0]:
				parts.append(_circle(Vector2(eye_x, 72), 9.0, 0))
				parts.append_array(_limb([Vector2(eye_x, 94), Vector2(eye_x, 74)], 3.0))
				parts.append(_circle(Vector2(eye_x, 70), 5.5, 4))
			parts.append(_poly(shell))
			parts.append(_poly([Vector2(76, 120), Vector2(100, 120), Vector2(96, 127), Vector2(80, 127)], 0))
		"dragon":
			# A rotting dragon skull: horns, an empty socket with a sickly glow, and flesh dripping off.
			parts.append_array(_limb([Vector2(124, 46), Vector2(156, 10)], 7.0))
			parts.append_array(_limb([Vector2(138, 66), Vector2(172, 44)], 6.0))
			parts.append(_circle(Vector2(114, 70), 40.0))
			parts.append(_poly([Vector2(14, 66), Vector2(80, 44), Vector2(112, 56), Vector2(112, 100), Vector2(70, 102), Vector2(20, 92)]))
			parts.append(_poly([Vector2(36, 110), Vector2(114, 112), Vector2(132, 122), Vector2(100, 132), Vector2(40, 124)]))
			for x in range(34, 104, 14):
				parts.append(_poly([Vector2(x, 98), Vector2(x + 10, 98), Vector2(x + 5, 109)]))
			parts.append(_circle(Vector2(104, 70), 14.0, 0))
			parts.append(_circle(Vector2(104, 72), 5.5, 4))
			parts.append(_circle(Vector2(30, 72), 4.5, 0))
			for drip: Array in [[Vector2(50, 124), 30.0], [Vector2(70, 128), 44.0], [Vector2(92, 128), 20.0], [Vector2(124, 104), 40.0], [Vector2(140, 92), 26.0]]:
				var top: Vector2 = drip[0]
				var bottom: Vector2 = top + Vector2(0, drip[1])
				parts.append_array(_limb([top, bottom], 3.5))
				parts.append(_circle(bottom + Vector2(0, 2), 5.5))
		"shaman":
			# The Blind Shaman: a gnoll's head in a hood, eyes bound, ears poking through, beside his staff.
			parts.append_array(_limb([Vector2(160, 176), Vector2(160, 30)], 5.0))
			parts.append(_circle(Vector2(160, 22), 15.0))
			parts.append(_circle(Vector2(167, 15), 11.5, 0))
			parts.append(_circle(Vector2(155, 25), 4.5, 4))
			parts.append(_poly([Vector2(88, 46), Vector2(130, 58), Vector2(146, 110), Vector2(162, 176), Vector2(14, 176), Vector2(30, 110), Vector2(46, 58)]))
			for ear: Array in [[Vector2(50, 66), Vector2(28, 4), Vector2(42, 2), Vector2(74, 50)]]:
				parts.append(_poly(ear))
				parts.append(_poly(_mirror(ear)))
			parts.append(_poly([Vector2(52, 62), Vector2(124, 62), Vector2(134, 96), Vector2(114, 122), Vector2(110, 152), Vector2(66, 152), Vector2(62, 122), Vector2(42, 96)], 0))
			parts.append(_poly([Vector2(60, 68), Vector2(116, 68), Vector2(126, 94), Vector2(106, 116), Vector2(102, 146), Vector2(74, 146), Vector2(70, 116), Vector2(50, 94)]))
			parts.append(_circle(Vector2(88, 140), 6.0, 0))
			parts.append(_poly([Vector2(46, 80), Vector2(130, 80), Vector2(130, 96), Vector2(46, 96)], 3))
			parts.append(_poly([Vector2(48, 84), Vector2(22, 104), Vector2(28, 112), Vector2(52, 94)], 3))
			parts.append(_poly([Vector2(48, 88), Vector2(30, 124), Vector2(38, 128), Vector2(54, 96)], 3))
	return parts


static func _inside(part: Dictionary, p: Vector2) -> bool:
	if part.has("poly"):
		return Geometry2D.is_point_in_polygon(p, part.poly)
	if part.has("circle"):
		return p.distance_to(part.circle) <= part.radius
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, part.from, part.to)) <= part.radius


# Quarter-resolution grid of pixel values; later shapes paint over earlier ones (value 0 cuts holes).
static func _raw(boss: String) -> Array:
	var parts := shapes(boss)
	var rows: Array = []
	for y in SIZE.y:
		var row := PackedByteArray()
		row.resize(SIZE.x)
		for x in SIZE.x:
			var p := Vector2((x + 0.5) * PIXEL, (y + 0.5) * PIXEL)
			for part: Dictionary in parts:
				if _inside(part, p):
					row[x] = part.value
		rows.append(row)
	return rows


static func _hash(a: int, b: int) -> int:
	var h := (a * 73856093) ^ (b * 19349663)
	h = (h ^ (h >> 13)) * 1274126177
	return absi(h ^ (h >> 16))


static func _at(rows: Array, x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= SIZE.x or y >= SIZE.y:
		return 0
	return rows[y][x]


# Slay the Spire style ink emblem. Values: 0 empty, 1 ink fill, 2 dark outline, 3 detail (the
# shaman's blindfold), 4 eyes, 5 light ink line (inner edge and cross-hatching), 6 ink splatter.
static func pixels(boss: String) -> Array:
	var raw := _raw(boss)
	var top := SIZE.y
	var bottom := 0
	var left := SIZE.x
	var right := 0
	for y in SIZE.y:
		for x in SIZE.x:
			if raw[y][x] != 0:
				top = mini(top, y)
				bottom = maxi(bottom, y)
				left = mini(left, x)
				right = maxi(right, x)
	# Distance (in pixels) from each body pixel to the outside, so pen lines only go on thick parts.
	var depth: Array = []
	for y in SIZE.y:
		var row := PackedInt32Array()
		row.resize(SIZE.x)
		for x in SIZE.x:
			row[x] = 0 if raw[y][x] == 0 else 999
		depth.append(row)
	for pass_index in 2:
		for i in SIZE.y:
			var y: int = i if pass_index == 0 else SIZE.y - 1 - i
			for j in SIZE.x:
				var x: int = j if pass_index == 0 else SIZE.x - 1 - j
				if depth[y][x] == 0:
					continue
				var step := -1 if pass_index == 0 else 1
				var best: int = depth[y][x]
				for q: Vector2i in [Vector2i(x + step, y), Vector2i(x, y + step)]:
					var d: int = 0 if q.x < 0 or q.y < 0 or q.x >= SIZE.x or q.y >= SIZE.y else depth[q.y][q.x]
					best = mini(best, d + 1)
				depth[y][x] = best
	var thick := func(x: int, y: int) -> bool:
		for dy in range(-3, 4):
			for dx in range(-3, 4):
				var qx := x + dx
				var qy := y + dy
				if qx >= 0 and qy >= 0 and qx < SIZE.x and qy < SIZE.y and depth[qy][qx] >= 4:
					return true
		return false
	var rows: Array = []
	for y in SIZE.y:
		var row := PackedByteArray()
		row.resize(SIZE.x)
		for x in SIZE.x:
			var value: int = raw[y][x]
			if value == 0:
				for offset: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					if _at(raw, x + offset.x, y + offset.y) != 0:
						value = 2
						break
			elif value == 1 and thick.call(x, y):
				var d: int = depth[y][x]
				# A broken pen line just inside the outline traces the shape.
				if d == 2 and _hash(x / 3, y / 3) % 5 != 0:
					value = 5
				# Loose cross-hatching shades the lower-right of the body.
				var fx := float(x - left) / maxf(1.0, right - left)
				var fy := float(y - top) / maxf(1.0, bottom - top)
				if d >= 4 and fx + fy > 1.15 and (x + y) % 4 == 0:
					value = 5
				if d >= 4 and fx + fy > 1.5 and (x - y + 400) % 4 == 0:
					value = 5
			row[x] = value
		rows.append(row)
	# Ink splatter: drops and flicks scattered around the emblem.
	for k in 14:
		var h := _hash(k, boss.length() * 31 + boss.unicode_at(0))
		var angle := (h % 360) * TAU / 360.0
		var reach := 0.5 + float(h / 360 % 10) / 100.0
		var center := Vector2((left + right) * 0.5, (top + bottom) * 0.5) + Vector2(cos(angle) * (right - left) * reach, sin(angle) * (bottom - top) * reach * 0.9)
		var radius := 0.6 + float(h / 14400 % 3) * 0.5
		for y in range(floori(center.y - radius - 1), ceili(center.y + radius + 1)):
			for x in range(floori(center.x - radius - 1), ceili(center.x + radius + 1)):
				if x >= 0 and y >= 0 and x < SIZE.x and y < SIZE.y and rows[y][x] == 0 and Vector2(x, y).distance_to(center) <= radius:
					rows[y][x] = 6
		# Every third drop trails a flick back toward the body.
		if k % 3 == 0:
			var body := Vector2((left + right) * 0.5, (top + bottom) * 0.5)
			for t in 4:
				var q := Vector2i(center.lerp(body, 0.06 * (t + 1)).round())
				if q.x >= 0 and q.y >= 0 and q.x < SIZE.x and q.y < SIZE.y and rows[q.y][q.x] == 0:
					rows[q.y][q.x] = 6
	return rows


# Ink tinted toward the region's map colour, slightly see-through so the ground shows a little.
static func image(boss: String, tint: Color) -> Image:
	var ink := tint.darkened(0.82).lerp(Color(0.04, 0.03, 0.06), 0.35)
	var palette := [Color(0, 0, 0, 0), Color(ink, 0.84), Color(ink.darkened(0.6), 0.95), Color(tint.lightened(0.2).lerp(Color("#e8dcc4"), 0.5), 0.8),
		Color(GLOWS.get(boss, Color.WHITE).lerp(Color("#f4ead6"), 0.35), 0.95), Color(tint.lightened(0.15).lerp(Color("#e8dcc4"), 0.45), 0.55), Color(ink.darkened(0.3), 0.85)]
	var rows := pixels(boss)
	var result := Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	for y in SIZE.y:
		for x in SIZE.x:
			result.set_pixel(x, y, palette[rows[y][x]])
	return result
