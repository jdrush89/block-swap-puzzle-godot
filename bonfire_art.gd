extends RefCounted
# The bonfire camp as SNES-style pixel art: a night clearing ringed by pines, a stone fire pit and
# log seats, drawn at low resolution with a small palette and upscaled PIXEL times with nearest
# filtering. The flames are drawn live on top (see flame()) so they can flicker.

const PIXEL := 4
const W := 400
const H := 213
const ORIGIN := Vector2(-160, 0)
# Fire pit centre (image pixels) and where the flames' base sits in view space.
const PIT := Vector2i(200, 176)
const FIRE_BASE := Vector2(640, 694)

const SKY := [Color("#070a1c"), Color("#0d1330"), Color("#16204a"), Color("#22306a")]
const PINE := [Color("#03080a"), Color("#081414"), Color("#0e2020"), Color("#173030")]
const GROUND := [Color("#0d0a08"), Color("#1c1510"), Color("#2b2016"), Color("#3e2e1e")]
const STONE := [Color("#1a1618"), Color("#3a3236"), Color("#5c5058"), Color("#867880")]
const LOG := [Color("#1a0d06"), Color("#3b2112"), Color("#5e3a1c"), Color("#86552a")]
const GLOW := [Color("#5a2a10"), Color("#8a4418"), Color("#c46a22")]
const FLAME := [Color("#a8240c"), Color("#e2531a"), Color("#ff9a2a"), Color("#ffd65a"), Color("#fff4b0")]

var img: Image


static func image() -> Image:
	var art = new()
	art._paint()
	return art.img


static func _hash(x: int, y: int) -> float:
	var h := (x * 374761393 + y * 668265263) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h % 1000) / 1000.0


func _dot(x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < W and y < H:
		img.set_pixel(x, y, c)


func _rect(x0: int, y0: int, x1: int, y1: int, c: Color) -> void:
	for y in range(maxi(y0, 0), mini(y1, H)):
		for x in range(maxi(x0, 0), mini(x1, W)):
			img.set_pixel(x, y, c)


func _paint() -> void:
	img = Image.create(W, H, false, Image.FORMAT_RGBA8)
	_sky()
	_pines(118, 3, 2, 34, 0.0)
	_pines(136, 2, 1, 26, 0.5)
	_ground()
	_glow()
	_pit()
	_logs()


# Banded night sky with dithered steps, stars and a crescent moon.
func _sky() -> void:
	for y in 150:
		var t := y / 150.0
		var band := mini(int(t * 4.0), 3)
		var next := mini(band + 1, 3)
		var frac := t * 4.0 - band
		for x in W:
			var c: Color = SKY[band]
			if frac > 0.7 and (x + y) % 2 == 0:
				c = SKY[next]
			if y < 100 and _hash(x, y) < 0.006:
				c = Color("#d8dcf0") if _hash(y, x) < 0.5 else Color("#8a92c0")
			img.set_pixel(x, y, c)
	for y in range(18, 40):
		for x in range(300, 322):
			var d := Vector2(x - 311, y - 29).length()
			var cut := Vector2(x - 317, y - 25).length()
			if d < 10.5 and cut > 9.0:
				_dot(x, y, Color("#f2ecc8") if d < 9.5 else Color("#b8b090"))


# A row of pine silhouettes along a horizon line.
func _pines(base: int, shade: int, edge: int, height: int, offset: float) -> void:
	var x := int(-12 + offset * 20)
	while x < W + 12:
		var h := int(height * (0.65 + 0.5 * _hash(x, base)))
		var half := int(h * 0.32)
		for y in range(base - h, base + 30):
			var t := float(y - (base - h)) / float(h)
			var w := int(half * clampf(t, 0.0, 1.0)) if y < base else half
			if y >= base - h + 2:
				# Tiers: the outline steps in every few pixels.
				w -= int((y - (base - h)) % 7 * 0.35)
			for dx in range(-w, w + 1):
				var c: Color = PINE[shade]
				if dx == -w or (dx < 0 and (y + dx) % 5 == 0):
					c = PINE[edge]
				_dot(x + dx, y, c)
		_rect(x - 1, base - 2, x + 1, base + 30, PINE[0])
		x += 14 + int(10 * _hash(x, base + 1))


# Packed earth with grass tufts and pebbles.
func _ground() -> void:
	for y in range(150, H):
		var t := float(y - 150) / float(H - 150)
		for x in W:
			var c: Color = GROUND[1] if t < 0.35 else GROUND[2]
			if t > 0.25 and t < 0.45 and (x + y) % 2 == 0:
				c = GROUND[2]
			var h := _hash(x, y)
			if h < 0.05:
				c = GROUND[0]
			elif h > 0.97:
				c = GROUND[3]
			img.set_pixel(x, y, c)
	_rect(0, 150, W, 151, PINE[0])
	for k in 40:
		var gx := int(_hash(k, 3) * W)
		var gy := 152 + int(_hash(k, 7) * 58)
		for g in 3:
			_dot(gx + g - 1, gy - (1 if g == 1 else 0), PINE[3])
			_dot(gx + g - 1, gy + 1, PINE[2])


# Firelight warming the ground around the pit, in dithered rings.
func _glow() -> void:
	for y in range(140, H):
		for x in range(PIT.x - 110, PIT.x + 110):
			var d := Vector2((x - PIT.x) / 1.9, y - PIT.y).length()
			var c := Color()
			if d < 22:
				c = GLOW[2] if (x + y) % 2 == 0 else GLOW[1]
			elif d < 34:
				c = GLOW[1] if (x + y) % 2 == 0 else img.get_pixel(x, y)
			elif d < 48 and (x + y) % 4 == 0:
				c = GLOW[0]
			else:
				continue
			_dot(x, y, c)


# A ring of stones around a bed of embers.
func _pit() -> void:
	for y in range(PIT.y - 6, PIT.y + 7):
		for x in range(PIT.x - 24, PIT.x + 25):
			var d := Vector2((x - PIT.x) / 2.6, y - PIT.y).length()
			if d < 4.0:
				_dot(x, y, Color("#ff7a2a") if _hash(x, y) < 0.35 else Color("#7a1c08"))
	for k in 14:
		var a := TAU * k / 14.0
		var sx := PIT.x + int(cos(a) * 24)
		var sy := PIT.y + int(sin(a) * 7)
		_rect(sx - 4, sy - 3, sx + 4, sy + 3, STONE[0])
		_rect(sx - 3, sy - 2, sx + 3, sy + 2, STONE[2])
		_rect(sx - 3, sy - 2, sx + 2, sy - 1, STONE[3])
		_rect(sx + 1, sy, sx + 3, sy + 2, STONE[1])
	# Crossed firewood in the pit.
	for k in 18:
		_rect(PIT.x - 10 + k, PIT.y - 2 + k / 6, PIT.x - 8 + k, PIT.y + k / 6, LOG[2])
		_rect(PIT.x + 8 - k, PIT.y - 2 + k / 6, PIT.x + 10 - k, PIT.y + k / 6, LOG[1])


# Log seats either side of the fire.
func _logs() -> void:
	for seat: Array in [[104, 172, 40], [256, 180, 44]]:
		var x0: int = seat[0]
		var y0: int = seat[1]
		var length: int = seat[2]
		_rect(x0, y0, x0 + length, y0 + 10, LOG[0])
		_rect(x0 + 1, y0 + 1, x0 + length - 1, y0 + 9, LOG[2])
		_rect(x0 + 1, y0 + 1, x0 + length - 1, y0 + 3, LOG[3])
		_rect(x0 + 1, y0 + 7, x0 + length - 1, y0 + 9, LOG[1])
		for k in range(x0 + 4, x0 + length - 4, 7):
			_rect(k, y0 + 4, k + 3, y0 + 5, LOG[1])
		# Cut end showing rings.
		_rect(x0 + length - 4, y0, x0 + length, y0 + 10, LOG[0])
		_rect(x0 + length - 3, y0 + 1, x0 + length - 1, y0 + 9, Color("#b07a40"))
		_rect(x0 + length - 3, y0 + 4, x0 + length - 1, y0 + 6, LOG[2])


# The live flame for one frame, as pixel cells relative to FIRE_BASE: [x, y, colour index]. Each
# column rises and sways with `t`; a still flame (Reduce motion) uses t = 0.
static func flame(t: float) -> Array:
	var cells := []
	for col in range(-7, 8):
		var reach := 18.0 - absf(col) * 2.1
		reach += 3.0 * sin(t * 9.0 + col * 1.7) + 2.0 * sin(t * 13.0 - col * 0.9)
		var height := int(maxf(2.0, reach))
		var sway := int(round(sin(t * 6.0 + col * 0.5) * 1.2))
		for row in height:
			var heat := 1.0 - float(row) / float(height)
			var core := 1.0 - absf(col) / 8.0
			var level := int(clampf(heat * 2.4 + core * 2.2 - 0.6, 0.0, 4.0))
			# Flicker holes near the tips.
			if row > height - 3 and posmod(int(t * 20.0) + col + row, 3) == 0:
				continue
			cells.append([col + (sway if row > height / 2 else 0), -row - 1, level])
	# A few rising sparks.
	for k in 4:
		var life := fmod(t * 0.7 + k * 0.27, 1.0)
		cells.append([int(round(sin(k * 2.3 + t * 2.0) * (2 + k))), -20 - int(life * 22.0), 3 if life < 0.5 else 2])
	return cells
