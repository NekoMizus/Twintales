extends CanvasLayer

const Player = preload("res://pip/player.gd")

@export var player: Player

func _ready() -> void:
	if not player:
		return  # Preview a single full capsule when running the HUD on its own.
	player.health_changed.connect(_refresh)
	_refresh()

func _refresh() -> void:
	while $Hearts.get_child_count() < player.heart_capsules:
		$Hearts.add_child($Hearts/Heart.duplicate())
	for heart in $Hearts.get_children():
		var remaining := player.health - heart.get_index() * Player.HP_PER_HEART
		heart.set_instance_shader_parameter(&"hp", clampi(remaining, 0, Player.HP_PER_HEART))
