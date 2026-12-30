extends Area3D

signal collected

@onready var apple: Node3D = $Apple
var _pop: Tween

func _on_body_entered(_player: Node3D) -> void:
	# Only the player layer enters this area. Lock it before the physics flush ends.
	if _pop:
		return
	set_deferred("monitoring", false)
	$Shadow.hide()
	_pop = create_tween()
	_pop.tween_property(apple, "position:y", 1.75, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_pop.parallel().tween_property(apple, "scale", Vector3.ONE * 1.25, 0.1)
	_pop.parallel().tween_property(apple, "scale", Vector3.ONE * 0.01, 0.22).set_delay(0.1)
	_pop.tween_callback(hide)
	collected.emit()

func reset() -> void:
	if not _pop:
		return
	_pop.kill()
	_pop = null
	apple.position = $Reach.position
	apple.scale = Vector3.ONE
	$Shadow.show()
	show()
	# Let the physics server move Pip back to spawn before rearming the area.
	await get_tree().physics_frame
	monitoring = true
