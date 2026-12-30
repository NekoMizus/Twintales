extends Node2D

const SHEET = preload("res://heart/Turn.png")
const GOLD := Color("ffbe36")
const LIGHT := Color("fff7bb")

var slot: int
var heart: TextureRect
var origin: Vector2
var progress := 0.0
var _cell: Vector2

func _ready() -> void:
	# Same fill order as quarters.gdshader, starting at the lower left.
	_cell = Vector2(slot % 2, 1 if slot % 4 < 2 else 0)

func travel(t: float) -> void:
	progress = t
	queue_redraw()

func _point(t: float, end: Vector2) -> Vector2:
	# Bow away from Pip's silhouette before homing in on the empty quarter.
	var side := -1.0 if _cell.x == 0 else 1.0
	return origin.lerp(end, t) + Vector2(side * 38.0, -8.0) * (4.0 * t * (1.0 - t))

func _draw() -> void:
	if progress <= 0.0:
		return
	var end := heart.get_global_transform() * (heart.size * (Vector2(0.25, 0.25) + _cell * 0.5))
	for i in range(5, 0, -1):
		var t := progress - i * 0.032
		if t < 0.0:
			continue
		var p := _point(t, end).round()
		var r := 3 - int((i - 1) / 2)
		draw_rect(Rect2(p - Vector2(r, 1), Vector2(2 * r, 2)), GOLD)
		draw_rect(Rect2(p - Vector2(1, r), Vector2(2, 2 * r)), LIGHT)
	var size := heart.size.x * 0.5 * (1.0 + 0.55 * sin(PI * progress))
	var angle := (0.5 - _cell.x) * sin(TAU * progress)
	draw_set_transform(_point(progress, end), angle)
	draw_texture_rect_region(SHEET, Rect2(-size / 2., -size / 2., size, size),
			Rect2(_cell * 32., Vector2(32, 32)))
