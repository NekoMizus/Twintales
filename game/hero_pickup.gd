@tool
extends "res://pickup.gd"

const Player = preload("res://pip/player.gd")

var card: MeshInstance3D
var player: Player

func _ready() -> void:
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	card.set_instance_shader_parameter(&"grayed_out", not Engine.is_editor_hint())

func _eligible() -> bool:
	return false

func refresh(active: Player) -> void:
	player = active
	var eligible := _eligible()
	card.set_instance_shader_parameter(&"grayed_out", not eligible)
	# A switch can make a pickup collectible while the player is already inside.
	if eligible and monitoring and overlaps_body(player):
		_on_body_entered(player)

func _on_body_entered(body: Node3D) -> void:
	if body == player and _eligible():
		super(body)
