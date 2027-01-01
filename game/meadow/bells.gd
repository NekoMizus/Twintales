extends Node3D

const Bell = preload("res://bell/bell.gd")
const Player = preload("res://pip/player.gd")
const SHEETS = [preload("res://bell/Silver.png"), preload("res://bell/Gold.png")]

@export var player: Player

var collected: Array[int] = [0, 0]
var _total: Array[int] = [0, 0]
var _icon := AtlasTexture.new()

func _ready() -> void:
	if not player:
		return
	for bell: Bell in $Trail.get_children():
		_total[bell.metal] += 1
		bell.collected.connect(_collect.bind(bell.metal))
	_icon.region = Rect2(0, 0, 64, 64)
	$HUD/Icon.texture = _icon
	player.hero_changed.connect(_refresh)
	_refresh()

func reset() -> void:
	for bell: Bell in $Trail.get_children():
		bell.reset()
	collected.fill(0)
	_update_count()

func _refresh() -> void:
	for bell: Bell in $Trail.get_children():
		bell.refresh(player)
	_icon.atlas = SHEETS[Bell.metal_for(player.hero)]
	_update_count()

func _collect(metal: Bell.Metal) -> void:
	collected[metal] += 1
	_update_count()

func _update_count() -> void:
	var metal := Bell.metal_for(player.hero)
	$HUD/Count.text = "%d/%d" % [collected[metal], _total[metal]]
	$HUD/Count.modulate = Color("ffdf4b") if collected[metal] == _total[metal] else Color.WHITE
