@tool
extends Area3D

signal collected

@onready var sprite: Node3D = $Sprite
var _pop: Tween

func _on_body_entered(_player: Node3D) -> void:
	# Only the player layer enters this area. Lock it before the physics flush ends.
	if _pop:
		return
	set_deferred("monitoring", false)
	$Shadow.hide()
	_pop = create_tween()
	_pop.tween_property(sprite, "position:y", 1.75, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_pop.parallel().tween_property(sprite, "scale", Vector3.ONE * 1.25, 0.1)
	_pop.parallel().tween_property(sprite, "scale", Vector3.ONE * 0.01, 0.22).set_delay(0.1)
	_pop.tween_callback(hide)
	collected.emit()

func reset() -> void:
	if not _pop:
		return
	_pop.kill()
	_pop = null
	sprite.position = $Reach.position
	sprite.scale = Vector3.ONE
	$Shadow.show()
	show()
	# physics_frame fires before simulation. Leave a full step for the old
	# overlap to clear even if restart was called between physics ticks.
	await get_tree().physics_frame
	await get_tree().physics_frame
	monitoring = true
