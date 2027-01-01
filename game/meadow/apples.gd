extends Node3D

@onready var _counter := $HUD/Counter
@onready var _icon: TextureRect = $HUD/Counter/Icon
var collected := 0
var _bounce: Tween

func _ready() -> void:
	for pickup in $Trail.get_children():
		pickup.collected.connect(_on_collected)
	_counter.set_count(collected, $Trail.get_child_count())

func reset() -> void:
	for pickup in $Trail.get_children():
		pickup.reset()
	collected = 0
	_counter.dismiss()
	if _bounce:
		_bounce.kill()
	_icon.scale = Vector2.ONE
	_counter.set_count(collected, $Trail.get_child_count())

func _on_collected() -> void:
	collected += 1
	_counter.set_count(collected, $Trail.get_child_count())
	_counter.reveal()
	if _bounce:
		_bounce.kill()
	_bounce = create_tween()
	_bounce.tween_property(_icon, "scale", Vector2.ONE * 1.35, 0.08)
	_bounce.tween_property(_icon, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
