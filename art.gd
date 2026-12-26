extends RefCounted

const Symbols = preload("res://symbols.gd")
const INK := Color("#e9e9fa")
# Enemies without painted art whose portrait shows their garbage symbol ("symbol:<id>"), in this colour.
const SYMBOL_TINTS := {
	"cactadillo": "#8fd46a", "sun_sprite": "#ffd23f", "fishcrow": "#7fb4ff", "troll": "#9bb36a",
	"owl_man": "#d8b48a", "bomb": "#8a8aa8", "goblin_wizard": "#b77cff", "carnivorous_plant": "#5fd07a", "fly": "#c9d0a0", "crystal_bat": "#7fe0ff",
}
const MUTED := Color("#9999b4")
const ACCENT := Color("#a48cff")
const PANEL := Color("#141425")
const BORDER := Color("#303047")
const COLORS := [Color("#ff304c"), Color("#128af9"), Color("#13c94c"), Color("#ffce00"), Color("#0bc9d2"), Color("#be63ee")]
const REGIONS := [Color("#083b2a"), Color("#754707"), Color("#222339"), Color("#5e0812")]
const REGION_LIGHT := [Color("#42e69b"), Color("#ffc465"), Color("#9b9de9"), Color("#ff6869")]

var canvas: CanvasItem
var font: Font
var bold: Font
var mono: Font
# Classic (SNES) HUD style: pixel fonts, beveled window frames, square portraits. Game turns this on
# only while drawing the battle HUD.
var classic := false
var pixel: FontFile
var pixel_bold: FontVariation
var pixel_caps: FontFile

# Classic palette, pulled from the portraits and backgrounds (deep indigo windows, lavender frames).
const WINDOW_TOP := Color("#2c2660")
const WINDOW_BOTTOM := Color("#120f2c")
const FRAME_LIGHT := Color("#e4dcf8")
const FRAME_MID := Color("#8f84c8")
const FRAME_DARK := Color("#06050f")
const CLASSIC_INK := Color("#f6f1e4")
const CLASSIC_MUTED := Color("#aba3cf")
const SHADOW := Color("#06050f")
var styles := {}
var textures := {}


func _init(surface: Control) -> void:
	canvas = surface
	font = ThemeDB.fallback_font
	bold = SystemFont.new()
	bold.font_names = PackedStringArray(["Avenir Next", "DejaVu Sans"])
	bold.font_weight = 700
	mono = SystemFont.new()
	mono.font_names = PackedStringArray(["Menlo", "DejaVu Sans Mono"])
	pixel = _crisp("res://assets/fonts/PixelifySans.ttf")
	pixel_bold = FontVariation.new()
	pixel_bold.base_font = pixel
	pixel_bold.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}
	pixel_caps = _crisp("res://assets/fonts/Silkscreen.ttf")


# Pixel fonts drawn without smoothing; symbols they lack (≤, arrows) fall back to the default font.
static func _crisp(path: String) -> FontFile:
	var face: FontFile = load(path).duplicate()
	face.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	face.hinting = TextServer.HINTING_NONE
	face.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	face.fallbacks = [ThemeDB.fallback_font]
	return face


# Classic text snaps to the pixel font's grid: Pixelify Sans is drawn on a 13-unit em, so only
# multiples of 13px put every font pixel on a screen pixel (other sizes drop or double pixels).
static func pixel_size(height: int) -> int:
	if height <= 19:
		return 13
	return 26 if height <= 32 else 39


# At 13px the pixel font's bold weight smears letters together, so small text stays regular.
func _face(heavy: bool, numeric: bool, height := 16) -> Font:
	if classic:
		return pixel_bold if heavy and pixel_size(height) >= 26 else pixel
	return mono if numeric else (bold if heavy else font)


# Text in a fixed-width slot. Classic uses the 13px pixel font when it fits, then the 8px pixel
# caps, and only falls back to the Modern font (no wider than Modern would draw it) for the longest labels.
func fit_style(value: String, height: int, room: float, heavy := false) -> String:
	if not classic or width_of(value, height, heavy) <= room:
		return "text"
	if pixel_caps.get_string_size(value.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x <= room:
		return "caps"
	return "modern"


func fit_text(value: String, p: Vector2, height: int, room: float, color := INK, center := false, heavy := false) -> void:
	match fit_style(value, height, room, heavy):
		"caps":
			caps(value.to_upper(), p - Vector2(0, 1), CLASSIC_INK if color == INK else (CLASSIC_MUTED if color == MUTED else color), center)
		"modern":
			classic = false
			text(value, p, height, color, center, heavy)
			classic = true
		_:
			text(value, p, height, color, center, heavy)


# Small all-caps headers ("SPELLS", "MANA") in the classic style.
func caps(value: String, p: Vector2, color := CLASSIC_MUTED, center := false) -> void:
	if center:
		p.x -= pixel_caps.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x * 0.5
	p = p.round()
	canvas.draw_string(pixel_caps, p + Vector2(1, 1), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, SHADOW)
	canvas.draw_string(pixel_caps, p, value, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, color)


func box(rect: Rect2, fill: Color, radius := 10, border := Color.TRANSPARENT, width := 1) -> void:
	if classic:
		window(rect, fill, border)
		return
	var key := [fill, radius, border, width]
	if not styles.has(key):
		var style := StyleBoxFlat.new()
		style.bg_color = fill
		style.set_corner_radius_all(radius)
		style.set_border_width_all(width if border.a > 0 else 0)
		style.border_color = border
		styles[key] = style
	canvas.draw_style_box(styles[key], rect)


# Classic window: a dark outline, a light bevel (lit top-left, shaded bottom-right), and a vertical
# gradient fill. Dark panel fills become the palette's indigo window; other fills keep their hue.
# Small boxes (bars, chips) get a single-pixel frame; corners are notched like SNES menus.
func window(rect: Rect2, fill: Color, border := Color.TRANSPARENT) -> void:
	rect = Rect2(rect.position.round(), rect.size.round())
	if rect.size.x < 2.0 or rect.size.y < 2.0:
		return
	var top := fill
	var bottom := fill
	if fill.a > 0.0:
		if fill.v < 0.2 and fill.s < 0.55:
			top = Color(WINDOW_TOP.lerp(fill, 0.3), fill.a)
			bottom = Color(WINDOW_BOTTOM, fill.a)
		else:
			top = fill.lightened(0.14)
			bottom = fill.darkened(0.22)
	var small := rect.size.y < 14.0 or rect.size.x < 14.0
	var framed := border.a > 0.0
	var unit := 1.0 if small or rect.size.y < 40.0 else 2.0
	if fill.a > 0.0:
		var inner := rect.grow(-unit) if framed else rect
		canvas.draw_polygon(PackedVector2Array([inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)]),
			PackedColorArray([top, top, bottom, bottom]))
	if not framed:
		return
	var light := FRAME_LIGHT if border.s < 0.25 else border.lightened(0.35)
	var mid := FRAME_MID if border.s < 0.25 else border.darkened(0.15)
	if border.s < 0.25 and border.v < 0.35:
		light = FRAME_MID
		mid = FRAME_MID.darkened(0.35)
	light.a = border.a
	mid.a = border.a
	var dark := Color(FRAME_DARK, border.a)
	_frame(rect, unit, dark, dark)
	if not small:
		_frame(rect.grow(-unit), unit, light, mid)
		_frame(rect.grow(-unit * 2.0), unit, Color(dark, border.a * 0.6), Color(dark, border.a * 0.6))
	else:
		_frame(rect.grow(-unit), unit, Color(light, border.a * 0.8), Color(mid, border.a * 0.8))


# Chunky segmented bar: a framed dark trough with lit cells (top highlight, darker base); the last
# cell fills partially so small changes still show.
func meter(rect: Rect2, progress: float, tint: Color) -> void:
	rect = Rect2(rect.position.round(), rect.size.round())
	canvas.draw_rect(rect, FRAME_DARK)
	var inner := rect.grow(-1)
	canvas.draw_rect(inner, Color("#1a1636"))
	var cell := 4.0 if inner.size.y <= 6.0 else 5.0
	var step := cell + 1.0
	var count := maxi(1, floori((inner.size.x + 1.0) / step))
	var gap := (inner.size.x - count * step + 1.0) / 2.0
	var lit := clampf(progress, 0.0, 1.0) * count
	for k in count:
		var x := inner.position.x + gap + k * step
		var part := clampf(lit - k, 0.0, 1.0)
		if part <= 0.0:
			canvas.draw_rect(Rect2(x, inner.position.y, cell, inner.size.y), Color("#2a2550"))
			continue
		var w := maxf(1.0, roundf(cell * part))
		canvas.draw_rect(Rect2(x, inner.position.y, w, inner.size.y), tint.darkened(0.25))
		var top := maxf(1.0, floorf(inner.size.y * 0.5))
		canvas.draw_rect(Rect2(x, inner.position.y, w, top), tint)
		if inner.size.y >= 5.0:
			canvas.draw_rect(Rect2(x, inner.position.y, w, 1), tint.lightened(0.45))


# One ring of a frame: lit top and left edges, shaded bottom and right; corners left open (notched).
func _frame(rect: Rect2, unit: float, lit: Color, shade: Color) -> void:
	if rect.size.x <= unit * 2.0 or rect.size.y <= unit * 2.0:
		return
	canvas.draw_rect(Rect2(rect.position.x + unit, rect.position.y, rect.size.x - unit * 2.0, unit), lit)
	canvas.draw_rect(Rect2(rect.position.x, rect.position.y + unit, unit, rect.size.y - unit * 2.0), lit)
	canvas.draw_rect(Rect2(rect.position.x + unit, rect.end.y - unit, rect.size.x - unit * 2.0, unit), shade)
	canvas.draw_rect(Rect2(rect.end.x - unit, rect.position.y + unit, unit, rect.size.y - unit * 2.0), shade)


# Symbols the bundled fallback font (also used by the web build) lacks; drawn as shapes inline.
# Value: [direction, filled triangle?]
const DRAWN := {
	"←": [Vector2.LEFT, false], "→": [Vector2.RIGHT, false], "↑": [Vector2.UP, false], "↓": [Vector2.DOWN, false],
	"▲": [Vector2.UP, true], "▼": [Vector2.DOWN, true], "▶": [Vector2.RIGHT, true],
}


static func has_drawn(value: String) -> bool:
	for c: String in DRAWN:
		if value.contains(c):
			return true
	return false


func _measure(value: String, face: Font, height: int) -> float:
	if classic:
		height = pixel_size(height)
	if not has_drawn(value):
		return face.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x
	var total := 0.0
	var run := ""
	for c in value:
		if DRAWN.has(c):
			total += face.get_string_size(run, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x + height * 0.8
			run = ""
		else:
			run += c
	return total + face.get_string_size(run, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x


func _symbol(c: String, p: Vector2, height: int, color: Color) -> void:
	var spec: Array = DRAWN[c]
	var dir: Vector2 = spec[0]
	var size := height * 0.32
	var center := p + Vector2(height * 0.4, -height * 0.33)
	var side := Vector2(-dir.y, dir.x)
	if spec[1]:
		canvas.draw_colored_polygon(PackedVector2Array([center + dir * size, center - dir * size * 0.8 + side * size, center - dir * size * 0.8 - side * size]), color)
		return
	var width := maxf(1.2, height * 0.1)
	var tip := center + dir * size
	canvas.draw_line(center - dir * size, tip, color, width, true)
	canvas.draw_line(tip, tip - dir * size * 0.75 + side * size * 0.65, color, width, true)
	canvas.draw_line(tip, tip - dir * size * 0.75 - side * size * 0.65, color, width, true)


func text(value: String, p: Vector2, height := 18, color := INK, center := false, heavy := false, numeric := false) -> void:
	var face := _face(heavy, numeric, height)
	if center:
		p.x -= _measure(value, face, height) * 0.5
	if classic:
		height = pixel_size(height)
		p = p.round()
		if color == INK:
			color = CLASSIC_INK
		elif color == MUTED:
			color = CLASSIC_MUTED
		# Hard drop shadow, like SNES menu text.
		if color.a > 0.5 and not has_drawn(value):
			canvas.draw_string(face, p + Vector2(1, 1), value, HORIZONTAL_ALIGNMENT_LEFT, -1, height, Color(SHADOW, color.a * 0.85))
	if not has_drawn(value):
		canvas.draw_string(face, p, value, HORIZONTAL_ALIGNMENT_LEFT, -1, height, color)
		return
	var run := ""
	for c in value + "\n":
		if DRAWN.has(c) or c == "\n":
			if not run.is_empty():
				canvas.draw_string(face, p, run, HORIZONTAL_ALIGNMENT_LEFT, -1, height, color)
				p.x += face.get_string_size(run, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x
				run = ""
			if DRAWN.has(c):
				_symbol(c, p, height, color)
				p.x += height * 0.8
		else:
			run += c


func line(from: Vector2, to: Vector2, color: Color, width := 2.0) -> void:
	canvas.draw_line(from, to, color, width, not classic)


func wrap(value: String, width: float, height := 13, heavy := false) -> PackedStringArray:
	var face := _face(heavy, false, height)
	var lines := PackedStringArray()
	var current := ""
	for word in value.split(" ", false):
		var next := word if current.is_empty() else current + " " + word
		if not current.is_empty() and _measure(next, face, height) > width:
			lines.append(current)
			current = word
		else:
			current = next
	if not current.is_empty():
		lines.append(current)
	return lines


func width_of(value: String, height := 13, heavy := false) -> float:
	return _measure(value, _face(heavy, false, height), height)


func _poly(center: Vector2, scale: float, points: Array, color: Color) -> void:
	var polygon := PackedVector2Array()
	for p: Vector2 in points:
		polygon.append(center + p * scale)
	canvas.draw_colored_polygon(polygon, color)


func glyph(kind: String, p: Vector2, s: float, c := INK) -> void:
	match kind:
		"fire", "water":
			var top := Vector2(0, -0.83)
			var poly := [top, Vector2(0.52, -0.13), Vector2(0.61, 0.33), Vector2(0.34, 0.65), Vector2(0, 0.76), Vector2(-0.4, 0.63), Vector2(-0.62, 0.25), Vector2(-0.47, -0.17)]
			if kind == "fire":
				poly.append(Vector2(-0.28, 0.02))
				poly.append(Vector2(-0.2, -0.55))
			_poly(p, s, poly, c)
			canvas.draw_arc(p + Vector2(0.03, 0.12) * s, s * 0.36, 0.1, 1.37, 10, Color(c, c.a * 0.35).darkened(0.8), 1.7, true)
		"leaf":
			_poly(p, s, [Vector2(-0.67, 0.42), Vector2(-0.62, -0.14), Vector2(-0.3, -0.55), Vector2(0.74, -0.68), Vector2(0.58, 0.09), Vector2(0.32, 0.48), Vector2(-0.14, 0.59)], c)
			line(p + Vector2(-0.72, 0.7) * s, p + Vector2(0.23, -0.16) * s, c.darkened(0.6), 1.6)
		"sun":
			canvas.draw_circle(p, s * 0.44, c, true, -1, true)
			for i in 8:
				var d := Vector2.from_angle(i * TAU / 8.0)
				line(p + d * s * 0.59, p + d * s * 0.84, c, 1.6)
		"wind":
			for i in 3:
				var d := Vector2(0.46 if i != 2 else 0.17, (i - 1) * 0.4) * s
				line(p + Vector2(-0.75 + i * 0.18, (i - 1) * 0.4) * s, p + d, c, 2.0)
				canvas.draw_arc(p + d - Vector2(0, 0.14) * s, s * 0.14, -PI * 0.7, PI * 0.5, 14, c, 2.0, true)
		"moon":
			var crescent := []
			for i in 21:
				crescent.append(Vector2.from_angle(-2.2 - i * 3.98 / 20) * 0.75)
			for i in range(1, 20):
				var t := i / 20.0
				var start: Vector2 = crescent[20]
				var end: Vector2 = crescent[0]
				crescent.append(start.bezier_interpolate(Vector2(-0.18, 0.35), Vector2(-0.55, -0.28), end, t))
			_poly(p, s, crescent, c)
		"sword":
			_poly(p, s, [Vector2(0.63, -0.8), Vector2(0.75, -0.35), Vector2(-0.2, 0.4), Vector2(-0.43, 0.17), Vector2(0.24, -0.66)], c)
			line(p + Vector2(-0.63, 0.66) * s, p + Vector2(-0.21, 0.24) * s, c, s * 0.21)
			line(p + Vector2(-0.57, 0.02) * s, p + Vector2(-0.06, 0.53) * s, c, s * 0.16)
		"shield":
			_poly(p, s, [Vector2(-0.63, -0.66), Vector2(0, -0.84), Vector2(0.63, -0.66), Vector2(0.47, 0.3), Vector2(0, 0.76), Vector2(-0.47, 0.3)], c)
			line(p - Vector2(0, s * 0.58), p + Vector2(0, s * 0.47), c.darkened(0.45), 1.4)
		"bolt":
			_poly(p, s, [Vector2(0.23, -0.84), Vector2(-0.68, 0.15), Vector2(-0.11, 0.15), Vector2(-0.28, 0.83), Vector2(0.66, -0.23), Vector2(0.09, -0.23)], c)
		"counter", "stun":
			canvas.draw_arc(p, s * 0.58, -2.1, TAU * 0.55, 24, c, s * 0.18, true)
			_poly(p, s, [Vector2(-0.45, -0.32), Vector2(-0.35, -0.85), Vector2(0.13, -0.46)], c)
			if kind == "stun":
				canvas.draw_circle(p, s * 0.16, c, true, -1, true)
		"spark":
			_poly(p, s, [Vector2(0, -0.84), Vector2(0.19, -0.23), Vector2(0.8, 0), Vector2(0.19, 0.2), Vector2(0, 0.84), Vector2(-0.19, 0.2), Vector2(-0.8, 0), Vector2(-0.19, -0.23)], c)
		"heart":
			_poly(p, s, [Vector2(0, -0.37), Vector2(0.4, -0.62), Vector2(0.75, -0.33), Vector2(0.72, 0.08), Vector2(0, 0.71), Vector2(-0.72, 0.08), Vector2(-0.75, -0.33), Vector2(-0.4, -0.62)], c)
		_:
			text(kind, p + Vector2(0, s * 0.48), maxi(9, int(s * 1.35)), c, true, true)


func portrait(rect: Rect2, art_id: String, label: String, tint: Color, pose := "normal") -> void:
	box(rect, PANEL, 12, tint, 2)
	var inner := rect.grow(-3)
	var image := _texture(art_id, pose)
	if classic and image != null:
		# Square picture inside the beveled frame.
		inner = rect.grow(-3.0 if rect.size.x < 40.0 else -5.0)
		var side := float(mini(image.get_width(), image.get_height()))
		canvas.draw_texture_rect_region(image, inner, Rect2((Vector2(image.get_size()) - Vector2.ONE * side) * 0.5, Vector2.ONE * side))
		return
	if classic:
		inner = rect.grow(-5)
	if image != null:
		var square := mini(image.get_width(), image.get_height())
		var image_size := image.get_size()
		var points := PackedVector2Array()
		var uv := PackedVector2Array()
		var rounding := inner.size.x * 0.09
		for i in 4:
			var corner := [Vector2(inner.end.x - rounding, inner.position.y + rounding), inner.end - Vector2.ONE * rounding, Vector2(inner.position.x + rounding, inner.end.y - rounding), inner.position + Vector2.ONE * rounding][i] as Vector2
			for j in 6:
				var p := corner + Vector2.from_angle((-1 + i + j / 5.0) * PI / 2.0) * rounding
				points.append(p)
				uv.append(Vector2.ONE * 0.5 + ((p - inner.position) / inner.size - Vector2.ONE * 0.5) * square / image_size)
		canvas.draw_polygon(points, PackedColorArray([Color.WHITE]), uv, image)
	elif art_id.begins_with("symbol:"):
		var id := art_id.trim_prefix("symbol:")
		var hue := Color(SYMBOL_TINTS.get(id, "#c9c9e0"))
		var back := PANEL.lerp(hue.darkened(0.8), 0.6)
		box(inner, back, 9)
		canvas.draw_circle(inner.get_center(), inner.size.x * 0.42, Color(hue, 0.12), true, -1, true)
		var shade := hue.darkened(0.35) if pose == "hurt" else (hue.darkened(0.6) if pose == "defeat" else hue)
		Symbols.draw(canvas, id, inner.get_center(), inner.size.x * 0.33, shade, back)
	else:
		var p := inner.get_center()
		var s := inner.size.x * 0.35
		box(inner, PANEL.lerp(tint.darkened(0.83), 0.55), 9)
		canvas.draw_circle(p, s * 1.2, Color(tint, 0.12), true, -1, true)
		var variant := posmod(label.hash(), 4)
		var horns := [Vector2(-0.86, -0.08), Vector2(-0.95, -0.86), Vector2(-0.35, -0.63), Vector2(0, -0.84), Vector2(0.35, -0.63), Vector2(0.95, -0.86), Vector2(0.86, -0.08), Vector2(0.48, 0.64), Vector2(0, 0.84), Vector2(-0.48, 0.64)]
		if variant == 1:
			horns[1] = Vector2(-1.25, -0.36)
			horns[5] = Vector2(1.25, -0.36)
		elif variant == 2:
			horns[3] = Vector2(0, -1.12)
		elif variant == 3:
			horns[1] = Vector2(-0.45, -1.03)
			horns[5] = Vector2(0.45, -1.03)
		_poly(p, s, horns, tint.darkened(0.46))
		_poly(p, s * 0.7, horns, tint.darkened(0.24))
		for side in [-1, 1]:
			var eye := p + Vector2(0.35 * side, -0.13) * s
			canvas.draw_circle(eye, s * 0.105, tint.lightened(0.63), true, -1, true)
		line(p + Vector2(-0.22, 0.31) * s, p + Vector2(0.22, 0.31) * s, tint.darkened(0.82), 2)


func has_pose(id: String, pose: String) -> bool:
	return not id.is_empty() and (ResourceLoader.exists("res://assets/portraits/%s-%s.jpg" % [id, pose]) or ResourceLoader.exists("res://assets/portraits/%s-%s-small.jpg" % [id, pose]))


func _texture(id: String, pose: String) -> Texture2D:
	if id.is_empty():
		return null
	var key := id + "/" + pose
	if not textures.has(key):
		var path := "res://assets/portraits/%s-%s.jpg" % [id, pose]
		if not ResourceLoader.exists(path):
			path = "res://assets/portraits/%s-%s-small.jpg" % [id, pose]
		if ResourceLoader.exists(path):
			textures[key] = load(path)
		elif pose != "normal":
			textures[key] = _texture(id, "normal")
		else:
			textures[key] = null
	return textures[key]
