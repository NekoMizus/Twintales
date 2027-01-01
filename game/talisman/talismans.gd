extends Node3D

const Player = preload("res://pip/player.gd")
const Talisman = preload("res://talisman/talisman.gd")
const FIRE = preload("res://talisman/Fire.png")
const WATER = preload("res://talisman/Water.png")

@export var player: Player

var fire := 0
var water := 0
var _taken: Dictionary[NodePath, bool]
var _icon := AtlasTexture.new()
@onready var _counter := $HUD/Counter

func _ready() -> void:
	_icon.region = Rect2(0, 0, 64, 64)
	$HUD/Counter/Icon.texture = _icon
	player.hero_changed.connect(_refresh)
	_refresh()
	_register(get_parent())

func _refresh() -> void:
	_counter.dismiss()
	var pip := player.hero == Player.Hero.PIP
	_icon.atlas = FIRE if pip else WATER
	_counter.set_count(fire if pip else water)

func arrive_at(marker: Marker3D) -> void:
	_counter.dismiss()
	_register(marker.get_parent())

func _register(level: Node3D) -> void:
	# Include the doorway so different worlds can reuse pickup names.
	var pickups := level.get_node_or_null("Talismans")
	if not pickups:
		return
	for pickup in pickups.find_children("*", "Area3D", true, false):
		if pickup is not Talisman:
			continue
		var path := get_parent().get_path_to(pickup)
		if _taken.has(path):
			pickup.queue_free()
			continue
		pickup.collected.connect(_collect.bind(path, pickup.element))
		player.hero_changed.connect(pickup.refresh.bind(player))
		pickup.refresh(player)

func _collect(path: NodePath, element: Talisman.Element) -> void:
	_taken[path] = true
	if element == Talisman.Element.FIRE:
		fire += 1
		_counter.set_count(fire)
		player.celebrate_talisman()
	else:
		water += 1
		_counter.set_count(water)
	_counter.reveal()

func reset() -> void:
	for path in _taken:
		var pickup := get_parent().get_node_or_null(path)
		if pickup:
			pickup.reset()
	_taken.clear()
	fire = 0
	water = 0
	_refresh()
