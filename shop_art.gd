extends RefCounted
# The shop interior as SNES-style pixel art: drawn at low resolution with a small palette, then
# upscaled PIXEL times with nearest filtering. Image pixel (0, 0) sits at ORIGIN in view space, and
# the image is wider than the 1280-wide view so wide windows still see wall.

const PIXEL := 4
const W := 400
const H := 213
const ORIGIN := Vector2(-160, 0)
# Where stock sits, in view space: the top surface of each shelf and the centre of each slot.
const SHELF_TOPS := [304.0, 496.0]
const SLOT_X := [370.0, 640.0, 910.0]
const SIGN := Rect2(540, 24, 200, 64)
const COUNTER_TOP := 608.0

# Wood ramp from outline to highlight.
const WOOD := [Color("#1c0e07"), Color("#3b2112"), Color("#5a3419"), Color("#7a4a24"), Color("#9c6633"), Color("#c48a4a"), Color("#e0b070")]
const STONE := [Color("#16121a"), Color("#2b2530"), Color("#3d3540"), Color("#524852")]
const SKY := [Color("#121a3c"), Color("#1c2a5c"), Color("#2a3d7a")]
const METAL := [Color("#3a3d48"), Color("#8a8f9e"), Color("#c7ccd6")]
const RED := [Color("#5a1418"), Color("#9c2a2a"), Color("#d04a3a")]
const GOLD := [Color("#7a5310"), Color("#d09a2a"), Color("#ffd55f")]
const GREEN := [Color("#123a24"), Color("#2a7a46"), Color("#6ad08a")]
const BLUE := [Color("#1a2a6c"), Color("#3a5ad0"), Color("#8ab0ff")]

var img: Image


static func view_x(ix: int) -> float:
	return ORIGIN.x + ix * PIXEL


static func image() -> Image:
	var art = new()
	art._paint()
	return art.img


static func _hash(x: int, y: int) -> float:
	var h := (x * 374761393 + y * 668265263) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h % 1000) / 1000.0


func _rect(x0: int, y0: int, x1: int, y1: int, color: Color) -> void:
	for y in range(maxi(y0, 0), mini(y1, H)):
		for x in range(maxi(x0, 0), mini(x1, W)):
			img.set_pixel(x, y, color)


# Checkerboard dither between two colours: the SNES way of blending shades.
func _dither(x0: int, y0: int, x1: int, y1: int, a: Color, b: Color) -> void:
	for y in range(maxi(y0, 0), mini(y1, H)):
		for x in range(maxi(x0, 0), mini(x1, W)):
			img.set_pixel(x, y, a if (x + y) % 2 == 0 else b)


# A bevelled block: lit top-left edge, shaded bottom-right edge, outline around.
func _bevel(x0: int, y0: int, x1: int, y1: int, ramp: Array, base: int) -> void:
	_rect(x0, y0, x1, y1, ramp[0])
	_rect(x0 + 1, y0 + 1, x1 - 1, y1 - 1, ramp[base])
	_rect(x0 + 1, y0 + 1, x1 - 1, y0 + 2, ramp[mini(base + 2, ramp.size() - 1)])
	_rect(x0 + 1, y0 + 1, x0 + 2, y1 - 1, ramp[mini(base + 1, ramp.size() - 1)])
	_rect(x0 + 1, y1 - 2, x1 - 1, y1 - 1, ramp[maxi(base - 1, 1)])
	_rect(x1 - 2, y0 + 1, x1 - 1, y1 - 1, ramp[maxi(base - 1, 1)])


func _paint() -> void:
	img = Image.create(W, H, false, Image.FORMAT_RGBA8)
	_wall()
	_floor()
	_window(50, 44, 86, 96)
	_window(314, 44, 350, 96)
	_bookcase()
	_counter()
	_sign()
	_props()


# Vertical plank wall with a beam along the top and a rail at waist height.
func _wall() -> void:
	for x in W:
		var plank := floori(x / 12.0)
		var base: int = 2 if plank % 2 == 0 else 3
		if _hash(plank, 7) < 0.25:
			base = 2
		for y in range(6, 190):
			var c: Color = WOOD[base]
			var grain := _hash(x, y + plank * 31)
			if x % 12 == 0:
				c = WOOD[0]
			elif x % 12 == 1:
				c = WOOD[base + 1]
			elif grain < 0.07:
				c = WOOD[base - 1]
			elif grain > 0.992:
				c = WOOD[base + 1]
			img.set_pixel(x, y, c)
		# Knots, a few per wall.
		if _hash(plank, 3) < 0.3:
			var ky := 20 + floori(_hash(plank, 9) * 120)
			_rect(x - x % 12 + 5, ky, x - x % 12 + 8, ky + 2, WOOD[1])
	_bevel(0, 0, W, 7, WOOD, 3)
	_bevel(0, 146, W, 152, WOOD, 4)


# Stone floor tiles in front of the counter.
func _floor() -> void:
	for y in range(186, H):
		for x in W:
			var row := floori((y - 186) / 7.0)
			var tx := (x + (row % 2) * 9) % 18
			var shade: int = 2 if _hash(floori((x + (row % 2) * 9) / 18.0), row) < 0.6 else 3
			var c: Color = STONE[shade]
			if (y - 186) % 7 == 0 or tx == 0:
				c = STONE[0]
			elif (y - 186) % 7 == 1 or tx == 1:
				c = STONE[shade + 1] if shade < 3 else STONE[3]
			elif _hash(x, y) < 0.08:
				c = STONE[1]
			img.set_pixel(x, y, c)
	_rect(0, 186, W, 187, STONE[0])


# A night window with a cross mullion and a few stars.
func _window(x0: int, y0: int, x1: int, y1: int) -> void:
	_bevel(x0 - 3, y0 - 3, x1 + 3, y1 + 3, WOOD, 4)
	for y in range(y0, y1):
		var t := float(y - y0) / float(y1 - y0)
		for x in range(x0, x1):
			var c: Color = SKY[0] if t < 0.4 else SKY[1]
			if t > 0.35 and t < 0.45 and (x + y) % 2 == 0:
				c = SKY[1]
			if t > 0.75 and (x + y) % 2 == 0:
				c = SKY[2]
			if _hash(x, y) < 0.015 and t < 0.6:
				c = Color("#e8e0b0")
			img.set_pixel(x, y, c)
	var mx := floori((x0 + x1) / 2.0)
	var my := floori((y0 + y1) / 2.0)
	_rect(mx - 1, y0, mx + 1, y1, WOOD[3])
	_rect(x0, my - 1, x1, my + 1, WOOD[3])
	_bevel(x0 - 5, y1 + 2, x1 + 5, y1 + 6, WOOD, 5)


# The tall shelf unit the stock sits on.
func _bookcase() -> void:
	_bevel(92, 40, 308, 47, WOOD, 5)
	for y in range(47, 152):
		for x in range(102, 298):
			var c: Color = WOOD[1]
			if (x - 102) % 20 == 0:
				c = WOOD[0]
			elif _hash(x, y) < 0.12:
				c = WOOD[2]
			img.set_pixel(x, y, c)
	_bevel(96, 47, 103, 152, WOOD, 4)
	_bevel(297, 47, 304, 152, WOOD, 4)
	for top: float in SHELF_TOPS:
		var iy := int((top - ORIGIN.y) / PIXEL)
		# Shadow cast on the back panel above and below the plank.
		_dither(103, iy - 3, 297, iy, WOOD[1], WOOD[0])
		_dither(103, iy + 5, 297, iy + 8, WOOD[0], WOOD[1])
		_rect(102, iy, 298, iy + 5, WOOD[0])
		_rect(102, iy, 298, iy + 1, WOOD[6])
		_rect(102, iy + 1, 298, iy + 3, WOOD[5])
		_rect(102, iy + 3, 298, iy + 4, WOOD[4])
		# Brackets under the plank.
		for bx: int in [110, 200, 290]:
			_rect(bx - 2, iy + 5, bx + 2, iy + 9, WOOD[3])
			_rect(bx - 1, iy + 9, bx + 1, iy + 11, WOOD[3])
			_rect(bx - 2, iy + 5, bx - 1, iy + 9, WOOD[4])
	# Odds and ends on top of the shelf unit.
	_bottle(116, 40, GREEN)
	_bottle(124, 40, RED)
	_jar(134, 40)
	_books(260, 40)
	_bottle(284, 40, BLUE)


func _bottle(x: int, base: int, ramp: Array) -> void:
	_rect(x - 3, base - 9, x + 4, base, WOOD[0])
	_rect(x - 2, base - 8, x + 3, base - 1, ramp[1])
	_rect(x - 2, base - 8, x - 1, base - 1, ramp[2])
	_rect(x + 2, base - 8, x + 3, base - 1, ramp[0])
	_rect(x - 1, base - 13, x + 2, base - 9, WOOD[0])
	_rect(x, base - 12, x + 1, base - 9, ramp[1])
	_rect(x - 1, base - 14, x + 2, base - 13, WOOD[4])


func _jar(x: int, base: int) -> void:
	_rect(x - 5, base - 9, x + 6, base, WOOD[0])
	_rect(x - 4, base - 8, x + 5, base - 1, STONE[3])
	_rect(x - 4, base - 8, x - 3, base - 1, Color("#8a8090"))
	_rect(x - 4, base - 6, x + 5, base - 5, GOLD[1])
	_rect(x - 3, base - 11, x + 4, base - 9, WOOD[0])
	_rect(x - 2, base - 11, x + 3, base - 10, WOOD[4])


func _books(x: int, base: int) -> void:
	var ramps := [RED, BLUE, GREEN, GOLD]
	for i in 4:
		var h := 10 + (i * 3) % 4
		var bx := x + i * 4
		_rect(bx, base - h, bx + 4, base, WOOD[0])
		_rect(bx + 1, base - h + 1, bx + 3, base, ramps[i][1])
		_rect(bx + 1, base - h + 3, bx + 3, base - h + 4, ramps[i][2])


# The serving counter: a lit top surface and a front of raised panels.
func _counter() -> void:
	var top := int((COUNTER_TOP - ORIGIN.y) / PIXEL)
	_rect(80, top, 320, 190, WOOD[0])
	_rect(81, top + 1, 319, top + 2, WOOD[6])
	_rect(81, top + 2, 319, top + 4, WOOD[5])
	_rect(81, top + 4, 319, top + 5, WOOD[4])
	_rect(81, top + 6, 319, 189, WOOD[3])
	for px in range(84, 316, 40):
		_bevel(px, top + 9, px + 36, 185, WOOD, 2)
		_dither(px + 3, top + 12, px + 33, top + 14, WOOD[2], WOOD[3])
	_rect(80, 186, 320, 190, WOOD[1])
	_rect(80, 189, 320, 190, WOOD[0])
	# A bell and a ledger on the counter top.
	_rect(287, top - 5, 296, top, WOOD[0])
	_rect(288, top - 4, 295, top, GOLD[1])
	_rect(288, top - 4, 290, top - 2, GOLD[2])
	_rect(291, top - 7, 292, top - 5, GOLD[0])
	_rect(286, top - 1, 297, top, GOLD[0])
	_rect(104, top - 3, 122, top, WOOD[0])
	_rect(105, top - 3, 121, top - 1, Color("#e9d8a6"))
	_rect(105, top - 1, 121, top, RED[1])


# A wooden board hanging from two chains; the game writes the shop's name on it.
func _sign() -> void:
	var x0 := int((SIGN.position.x - ORIGIN.x) / PIXEL)
	var x1 := int((SIGN.end.x - ORIGIN.x) / PIXEL)
	var y0 := int(SIGN.position.y / PIXEL)
	var y1 := int(SIGN.end.y / PIXEL)
	for cx: int in [x0 + 6, x1 - 7]:
		for y in range(7, y0):
			_rect(cx, y, cx + 1, y + 1, METAL[2] if y % 2 == 0 else METAL[0])
	_bevel(x0, y0, x1, y1, WOOD, 3)
	_rect(x0 + 2, y0 + 2, x1 - 2, y0 + 3, WOOD[5])
	for x in range(x0 + 3, x1 - 3):
		if _hash(x, y0) < 0.2:
			_rect(x, y1 - 4, x + 1, y1 - 3, WOOD[2])


# A barrel and crates on the floor either side of the counter.
func _props() -> void:
	_rect(52, 160, 76, 190, WOOD[0])
	_rect(53, 161, 75, 189, WOOD[3])
	_rect(56, 161, 58, 189, WOOD[4])
	_rect(70, 161, 72, 189, WOOD[2])
	for y: int in [165, 182]:
		_rect(53, y, 75, y + 2, METAL[0])
		_rect(53, y, 75, y + 1, METAL[1])
	_rect(52, 158, 76, 161, WOOD[0])
	_rect(54, 158, 74, 160, WOOD[4])
	for crate: Array in [[326, 166, 352, 190], [330, 146, 350, 166]]:
		_bevel(crate[0], crate[1], crate[2], crate[3], WOOD, 4)
		for k in range(crate[2] - crate[0] - 4):
			var t := float(k) / float(crate[2] - crate[0] - 4)
			var y := int(lerpf(crate[1] + 2, crate[3] - 3, t))
			_rect(crate[0] + 2 + k, y, crate[0] + 3 + k, y + 1, WOOD[2])
			_rect(crate[0] + 2 + k, crate[3] - 3 - (y - crate[1] - 2), crate[0] + 3 + k, crate[3] - 2 - (y - crate[1] - 2), WOOD[2])
