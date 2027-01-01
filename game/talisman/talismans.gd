extends Node3D

var _taken: Dictionary[NodePath, bool]
var total: int:
	get:
		return _taken.size()

@onready var _counter := $HUD/Counter

func _ready() -> void:
	_counter.set_count(0)
	_register(get_parent())

func arrive_at(marker: Marker3D) -> void:
	_counter.dismiss()
	_register(marker.get_parent())

func _register(level: Node3D) -> void:
	# Use the full route through the doorway so rooms can reuse pickup names.
	var pickups := level.get_node_or_null("Talismans")
	if not pickups:
		return
	for pickup in pickups.find_children("*", "Area3D", true, false):
		if not pickup.is_in_group(&"talismans"):
			continue
		var path := get_parent().get_path_to(pickup)
		if _taken.has(path):
			pickup.queue_free()
		else:
			pickup.collected.connect(_collect.bind(path))

func _collect(path: NodePath) -> void:
	_taken[path] = true
	_counter.set_count(total)
	_counter.reveal()

func reset() -> void:
	for path in _taken:
		var pickup := get_parent().get_node_or_null(path)
		if pickup:
			pickup.reset()
	_taken.clear()
	_counter.set_count(0)
	_counter.dismiss()
