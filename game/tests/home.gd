extends SceneTree
## Quick start with two-tailed Pip. Run with --path game --script res://tests/home.gd

func _initialize() -> void:
	var level = preload("res://meadow/Meadow.tscn").instantiate()
	var den: Node3D = level.get_node("Den")
	var pip = level.get_node("Pip")
	pip.tail_count = 2
	pip.position = den.transform * den.get_node("Outside").position
	root.add_child(level)
	current_scene = level
