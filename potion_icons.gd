extends RefCounted
# Potion icons drawn from vector shapes, like gear_icons.gd. The liquid colour and emblem show the
# kind (health, mana, time, armor), the bottle shape shows the tier, and the tile is tinted by rarity.

const Data = preload("res://catalog.gd")
const GearIcons = preload("res://gear_icons.gd")

const KINDS := {
	"health": ["#e5384f", "heart"],
	"mana": ["#3d7bff", "sparkle"],
	"time": ["#e8b54a", "hourglass"],
	"armor": ["#9aa7bd", "shield"],
	"shrink": ["#9a5ad8", "shrink"],
}
# Bottle per rarity: common round flask, greater cone flask, rare tall vial, heroic crowned flask.
const SHAPES := {"common": "round", "uncommon": "cone", "rare": "vial", "heroic": "crowned"}

static var tiles := {}


# Kind from the potion's real effects, so the icon always matches what it does.
static func kind(id: String) -> String:
	var effect: Dictionary = Data.POTIONS[id][3]
	if effect.has("heal"):
		return "health"
	if effect.has("mana"):
		return "mana"
	if effect.has("slow"):
		return "time"
	if effect.has("shrink"):
		return "shrink"
	return "armor"


static func shape(id: String) -> String:
	return SHAPES[Data.POTIONS[id][1]]


static func draw(cv: CanvasItem, id: String, rect: Rect2, dim := false) -> void:
	var rarity: Color = Data.RARITY_COLORS[Data.POTIONS[id][1]]
	var key := [rarity, dim, roundi(rect.size.x)]
	if not tiles.has(key):
		var tile := StyleBoxFlat.new()
		tile.bg_color = rarity.darkened(0.78)
		tile.border_color = rarity if not dim else rarity.darkened(0.45)
		tile.set_border_width_all(maxi(1, roundi(rect.size.x / 28.0)))
		tile.set_corner_radius_all(roundi(rect.size.x * 0.18))
		tile.anti_aliasing = true
		tiles[key] = tile
	cv.draw_style_box(tiles[key], rect)
	var u := rect.size.x / 100.0
	var o := rect.position
	var spec: Array = KINDS[kind(id)]
	var liquid := Color(spec[0])
	if dim:
		liquid = liquid.darkened(0.45)
	cv.draw_circle(rect.get_center() + Vector2(0, 8 * u), rect.size.x * 0.34, Color(liquid, 0.16), true, -1, true)
	var form := shape(id)
	var body := _body(form)
	var level: float = {"round": 50.0, "cone": 52.0, "vial": 42.0, "crowned": 50.0}[form]
	var points := PackedVector2Array()
	for p: Vector2 in body:
		points.append(o + p * u)
	cv.draw_colored_polygon(points, Color(liquid.lightened(0.55), 0.22))
	var fill := Geometry2D.intersect_polygons(body, PackedVector2Array([Vector2(0, level), Vector2(100, level), Vector2(100, 100), Vector2(0, 100)]))
	for part: PackedVector2Array in fill:
		var scaled := PackedVector2Array()
		for p: Vector2 in part:
			scaled.append(o + p * u)
		cv.draw_colored_polygon(scaled, liquid)
		cv.draw_line(scaled[0], scaled[1], liquid.lightened(0.45), maxf(1.0, 2.0 * u), true)
	var outline := points.duplicate()
	outline.append(points[0])
	cv.draw_polyline(outline, Color(1, 1, 1, 0.75 if not dim else 0.4), maxf(1.0, 3.0 * u), true)
	# Cork, and a glint on the glass.
	var cork := Color("#a8743f") if form != "crowned" else Color("#f0c84a")
	cv.draw_rect(Rect2(o + Vector2(41, 7) * u, Vector2(18, 10) * u), cork if not dim else cork.darkened(0.4))
	if form == "crowned":
		_poly(cv, o, u, [Vector2(38, 9), Vector2(42, 0), Vector2(46, 6), Vector2(50, -1), Vector2(54, 6), Vector2(58, 0), Vector2(62, 9)], cork)
		for side in [-1, 1]:
			GearIcons._star(cv, o, u, Vector2(50 + side * 36, 34), 6, Color("#fff2b0", 0.9 if not dim else 0.4), 4)
	var glint: Array = {"round": [Vector2(34, 52), Vector2(32, 66)], "cone": [Vector2(40, 46), Vector2(31, 66)], "vial": [Vector2(42, 32), Vector2(42, 70)], "crowned": [Vector2(31, 52), Vector2(29, 68)]}[form]
	GearIcons._line(cv, o, u, glint[0], glint[1], Color(1, 1, 1, 0.55), 4)
	var mark: Vector2 = {"round": Vector2(52, 68), "cone": Vector2(50, 70), "vial": Vector2(50, 64), "crowned": Vector2(52, 68)}[form]
	_emblem(cv, spec[1], o, u, mark, Color("#fffaf0") if not dim else Color("#9a96a8"))


static func _arc(c: Vector2, r: float, from: float, to: float, steps := 20) -> Array:
	var points := []
	for i in steps + 1:
		points.append(c + Vector2.from_angle(lerpf(from, to, float(i) / steps)) * r)
	return points


# Bottle outline in 0-100 icon units, clockwise from the top left of the neck.
static func _body(form: String) -> PackedVector2Array:
	var points := []
	match form:
		"round", "crowned":
			var r := 27.0 if form == "round" else 30.0
			var c := Vector2(50, 100 - r - 8)
			var join := asin(clampf(8.0 / r, -1.0, 1.0))
			points = [Vector2(42, 16), Vector2(58, 16)]
			points.append_array(_arc(c, r, -PI * 0.5 + join, PI * 1.5 - join, 28))
		"cone":
			points = [Vector2(43, 16), Vector2(57, 16), Vector2(57, 40), Vector2(82, 84), Vector2(78, 90), Vector2(22, 90), Vector2(18, 84), Vector2(43, 40)]
		"vial":
			points = [Vector2(40, 16), Vector2(60, 16), Vector2(60, 22), Vector2(65, 27), Vector2(65, 78)]
			points.append_array(_arc(Vector2(50, 78), 15.0, 0.0, PI, 12))
			points.append_array([Vector2(35, 27), Vector2(40, 22)])
	return PackedVector2Array(points)


static func _emblem(cv: CanvasItem, emblem: String, o: Vector2, u: float, c: Vector2, color: Color) -> void:
	match emblem:
		"heart":
			GearIcons._heart(cv, o, u, c, 11, color)
		"sparkle":
			GearIcons._star(cv, o, u, c, 12, color, 4)
		"hourglass":
			_poly(cv, o, u, [c + Vector2(-9, -11), c + Vector2(9, -11), c + Vector2(0, 0)], color)
			_poly(cv, o, u, [c + Vector2(0, 0), c + Vector2(9, 11), c + Vector2(-9, 11)], color)
		"shield":
			_poly(cv, o, u, [c + Vector2(-10, -11), c + Vector2(10, -11), c + Vector2(10, 0), c + Vector2(0, 12), c + Vector2(-10, 0)], color)
		"shrink":
			for side: float in [-1.0, 1.0]:
				_poly(cv, o, u, [c + Vector2(side * 12, -7), c + Vector2(side * 3, 0), c + Vector2(side * 12, 7)], color)


static func _poly(cv: CanvasItem, o: Vector2, u: float, points: Array, color: Color) -> void:
	var out := PackedVector2Array()
	for p: Vector2 in points:
		out.append(o + p * u)
	cv.draw_colored_polygon(out, color)
