extends Node3D

@onready var _count: Label = $HUD/Count
@onready var _icon: TextureRect = $HUD/Icon
var collected := 0
var _bounce: Tween

func _ready() -> void:
	for pickup in $Trail.get_children():
		pickup.collected.connect(_on_collected)
	_update_count()

func reset() -> void:
	for pickup in $Trail.get_children():
		pickup.reset()
	collected = 0
	if _bounce:
		_bounce.kill()
	_icon.scale = Vector2.ONE
	_update_count()

func _on_collected() -> void:
	collected += 1
	_update_count()
	if _bounce:
		_bounce.kill()
	_bounce = create_tween()
	_bounce.tween_property(_icon, "scale", Vector2.ONE * 1.35, 0.08)
	_bounce.tween_property(_icon, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _update_count() -> void:
	var total := $Trail.get_child_count()
	_count.text = "%d/%d" % [collected, total]
	_count.modulate = Color("ffdf4b") if collected == total else Color.WHITE
