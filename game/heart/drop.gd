extends Node3D

const Player = preload("res://pip/player.gd")
const RISE_TIME := 0.3

@export var fizzle: ShaderMaterial

@onready var _pickup: Area3D = $Pickup
@onready var _card: MeshInstance3D = $Pickup/Heart/Card
var _arc: Tween
var _player: Player
var _hp: int
var _lifetime: float
var _age := 0.0

func launch(player: Player, hp: int, lifetime: float) -> void:
	_player = player
	_hp = hp
	_lifetime = lifetime
	_player.health_changed.connect(_refresh)
	_refresh()

	var rest := _pickup.position.y
	var bounce := _card.get_aabb().size.y * 0.25
	_arc = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_trans(Tween.TRANS_QUAD)
	_arc.tween_property(_pickup, "position:y", rest + 1.0, RISE_TIME).set_ease(Tween.EASE_OUT)
	_arc.tween_property(_pickup, "position:y", rest, RISE_TIME).set_ease(Tween.EASE_IN)
	_arc.tween_property(_pickup, "position:y", rest + bounce, 0.115).set_ease(Tween.EASE_OUT)
	_arc.tween_property(_pickup, "position:y", rest, 0.115).set_ease(Tween.EASE_IN)

func _refresh() -> void:
	_card.set_instance_shader_parameter(&"grayed_out", _player.health == _player.max_health)

func _physics_process(dt: float) -> void:
	_age += dt
	if _age >= _lifetime or not is_instance_valid(_player):
		queue_free()
		return
	# Show the launch even on a point-blank kill. Check ongoing overlaps too,
	# since Pip can lose HP while standing inside a gray capsule.
	if _age >= RISE_TIME and _player.health > 0 and _player.health < _player.max_health:
		if _pickup.overlaps_body(_player):
			_collect()

func _collect() -> void:
	set_physics_process(false)
	_pickup.monitoring = false
	_player.health_changed.disconnect(_refresh)
	_arc.kill()
	$Shadow.hide()
	_card.material_override = fizzle
	_player.collect_heart(_hp, _card.global_position)
	var burst := create_tween()
	burst.tween_method(func(t: float): _card.set_instance_shader_parameter(&"progress", t), 0.0, 1.0, 0.22)
	burst.tween_callback(queue_free)
