@tool
extends "res://hero_pickup.gd"

enum Element { FIRE, WATER }

## Pip collects 火. Feliday collects 水.
@export var element: Element = Element.FIRE:
	set(value):
		element = value
		if is_node_ready():
			card.material_override = fire if element == Element.FIRE else water
@export var fire: ShaderMaterial
@export var water: ShaderMaterial

func _ready() -> void:
	card = $Sprite/Talisman/Card
	card.material_override = fire if element == Element.FIRE else water
	super()

func _eligible() -> bool:
	return element == (Element.FIRE if player.hero == Player.Hero.PIP else Element.WATER)
