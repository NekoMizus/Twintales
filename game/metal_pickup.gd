@tool
extends "res://hero_pickup.gd"

enum Metal { SILVER, GOLD }

## Pip collects silver. Feliday collects gold.
@export var metal: Metal = Metal.SILVER:
	set(value):
		metal = value
		if is_node_ready() and Engine.is_editor_hint():
			card.material_override = silver if metal == Metal.SILVER else gold
@export var silver: ShaderMaterial
@export var gold: ShaderMaterial

func _ready() -> void:
	card.material_override = silver if metal == Metal.SILVER else gold
	super()

static func metal_for(hero: Player.Hero) -> Metal:
	return Metal.SILVER if hero == Player.Hero.PIP else Metal.GOLD

func _eligible() -> bool:
	return metal == metal_for(player.hero)
