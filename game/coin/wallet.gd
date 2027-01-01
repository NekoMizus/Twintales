extends Node3D

const Coin = preload("res://coin/coin.gd")
const Player = preload("res://pip/player.gd")
const SHEETS = [preload("res://coin/Silver.png"), preload("res://coin/Gold.png")]

@export var player: Player
@onready var _counter := $HUD/Counter
var _icon := AtlasTexture.new()
var _balance: Array[int] = [0, 0]
var _taken: Dictionary[NodePath, bool]

func _ready() -> void:
	_icon.region = Rect2(0, 0, 64, 64)
	$HUD/Counter/Icon.texture = _icon
	player.hero_changed.connect(_refresh)
	_refresh()
	_register(get_parent())

func arrive_at(marker: Marker3D) -> void:
	_counter.dismiss()
	_register(marker.get_parent())

func _register(level: Node3D) -> void:
	var coins := level.get_node_or_null("Coins")
	if not coins:
		return
	for area in coins.find_children("*", "Area3D", true, false):
		if area is not Coin:
			continue
		# Include the doorway in the path so different levels can reuse coin names.
		var path := get_parent().get_path_to(area)
		if _taken.has(path):
			area.queue_free()
			continue
		area.collected.connect(_collect.bind(path, area.metal))
		player.hero_changed.connect(area.refresh.bind(player))
		area.refresh(player)

func _refresh() -> void:
	_counter.dismiss()
	var metal := Coin.metal_for(player.hero)
	_icon.atlas = SHEETS[metal]
	_counter.set_count(_balance[metal])

func _collect(path: NodePath, metal: Coin.Metal) -> void:
	_taken[path] = true
	_balance[metal] += 1
	_counter.set_count(_balance[metal])
	_counter.reveal()

func reset() -> void:
	for path in _taken:
		var coin := get_parent().get_node_or_null(path) as Coin
		if coin:
			coin.reset()
	_taken.clear()
	_balance.fill(0)
	_refresh()
