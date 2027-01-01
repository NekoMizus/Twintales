@tool
extends "res://pickup.gd"

const Player = preload("res://pip/player.gd")
enum Metal { SILVER, GOLD }

## Pip collects silver bells. Feliday collects gold bells.
@export var metal: Metal = Metal.SILVER:
	set(value):
		metal = value
		if is_node_ready() and Engine.is_editor_hint():
			card.material_override = silver if metal == Metal.SILVER else gold
@export var silver: ShaderMaterial
@export var gold: ShaderMaterial

@onready var card: MeshInstance3D = $Sprite/Bell/Card
var player: Player

func _ready() -> void:
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	card.material_override = silver if metal == Metal.SILVER else gold
	card.set_instance_shader_parameter(&"grayed_out", not Engine.is_editor_hint())

static func metal_for(hero: Player.Hero) -> Metal:
	return Metal.SILVER if hero == Player.Hero.PIP else Metal.GOLD

func refresh(active: Player) -> void:
	player = active
	var eligible := metal == metal_for(player.hero)
	card.set_instance_shader_parameter(&"grayed_out", not eligible)
	# A switch can make a bell collectible while the player is already inside.
	if eligible and monitoring and overlaps_body(player):
		_on_body_entered(player)

func _on_body_entered(body: Node3D) -> void:
	if body == player and metal == metal_for(player.hero):
		super(body)
