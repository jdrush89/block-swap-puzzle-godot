extends Node

# Pixel-art look for the procedural HUD icons (Classic HUD style). Queued icon draws run at half
# resolution in one viewport; a second viewport upscales that ×2 with nearest-neighbour filtering,
# so its texture lines up 1:1 with the game's 1280×850 view. The game copies each icon's region of
# that texture where it would have drawn the icon, so draw order is unchanged. Output lags a frame
# or two behind, which is invisible for idle icon animations.

const SCALE := 2

var low: SubViewport
var high: SubViewport
var painter: Node2D
var jobs: Array = []
var pending: Array = []


func _init(view: Vector2) -> void:
	low = _viewport(Vector2i(view / SCALE))
	painter = Node2D.new()
	painter.scale = Vector2.ONE / SCALE
	painter.draw.connect(_paint)
	low.add_child(painter)
	add_child(low)
	high = _viewport(Vector2i(view))
	var upscale := Sprite2D.new()
	upscale.texture = low.get_texture()
	upscale.centered = false
	upscale.scale = Vector2.ONE * SCALE
	upscale.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# A transparent viewport stores premultiplied colour; write it back out as straight alpha so
	# the game's normal blending doesn't darken the icons a second time.
	var straight := Shader.new()
	straight.code = """shader_type canvas_item;
render_mode blend_premul_alpha;
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	COLOR = vec4(t.a > 0.0 ? t.rgb / t.a : vec3(0.0), t.a);
}"""
	var material := ShaderMaterial.new()
	material.shader = straight
	upscale.material = material
	high.add_child(upscale)
	add_child(high)


static func _viewport(size: Vector2i) -> SubViewport:
	var v := SubViewport.new()
	v.size = size
	v.transparent_bg = true
	v.disable_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	return v


# Queue job(canvas) to paint into the low-res layer, then draw `rect` of the upscaled layer onto cv.
func icon(cv: CanvasItem, rect: Rect2, job: Callable) -> void:
	pending.append(job)
	rect = Rect2(rect.position.floor(), rect.size.ceil() + Vector2.ONE)
	cv.draw_texture_rect_region(high.get_texture(), rect, rect)


# Called once per game frame after drawing: hand this frame's jobs to the painter.
func flush() -> void:
	if pending.is_empty() and jobs.is_empty():
		return
	jobs = pending
	pending = []
	painter.queue_redraw()


func _paint() -> void:
	for job: Callable in jobs:
		job.call(painter)
