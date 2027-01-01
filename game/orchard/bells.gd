extends Node3D

const Bell = preload("res://bell/bell.gd")
const Player = preload("res://pip/player.gd")
const SHEETS = [preload("res://bell/Silver.png"), preload("res://bell/Gold.png")]

@onready var _counter := $HUD/Counter
var player: Player
var _bells: Array[Bell] = []
var _collected: Array[int] = [0, 0]
var _total: Array[int] = [0, 0]
var _icon := AtlasTexture.new()
var _taken: Dictionary[NodePath, bool]

func start(active: Player, taken: Dictionary[NodePath, bool]) -> void:
	player = active
	_taken = taken
	# Paths relative to the Orchard survive unloading and re-entering the level.
	var orchard := get_parent()
	for area in orchard.find_children("*", "Area3D", true, false):
		if area is not Bell:
			continue
		var path := orchard.get_path_to(area)
		_total[area.metal] += 1
		if taken.has(path):
			_collected[area.metal] += 1
			area.queue_free()
		else:
			_bells.append(area)
			area.collected.connect(_collect.bind(path, area.metal))
	_icon.region = Rect2(0, 0, 64, 64)
	$HUD/Counter/Icon.texture = _icon
	player.hero_changed.connect(_refresh)
	_refresh()

func _refresh() -> void:
	_counter.dismiss()
	var metal := Bell.metal_for(player.hero)
	_icon.atlas = SHEETS[metal]
	_counter.set_count(_collected[metal], _total[metal])
	for bell in _bells:
		bell.refresh(player)

func _collect(path: NodePath, metal: Bell.Metal) -> void:
	_taken[path] = true
	_collected[metal] += 1
	_counter.set_count(_collected[metal], _total[metal])
	_counter.reveal()
