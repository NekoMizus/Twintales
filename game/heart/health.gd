extends CanvasLayer

const Player = preload("res://pip/player.gd")
const Piece = preload("res://heart/piece.gd")
const FLIGHT_TIME := 0.36

@export var player: Player

var _pieces: Array[Piece] = []
var _shakes: Dictionary[TextureRect, Tween] = {}
var _last_hp := 0

func _ready() -> void:
	if not player:
		return  # Preview a single full capsule when running the HUD on its own.
	player.health_changed.connect(_refresh)
	player.heart_collected.connect(_collect)
	_refresh()

func reset() -> void:
	_clear_feedback()
	_refresh()

func _clear_feedback() -> void:
	for piece in _pieces:
		piece.queue_free()
	_pieces.clear()
	for heart in _shakes:
		_shakes[heart].kill()
		_impact(1.0, heart)
	_shakes.clear()

func _refresh() -> void:
	# Damage takes precedence over a refill. Also stop shaking before copying an icon.
	if player.health < _last_hp or $Hearts.get_child_count() != player.heart_capsules:
		_clear_feedback()
	_last_hp = player.health
	while $Hearts.get_child_count() < player.heart_capsules:
		$Hearts.add_child($Hearts/Heart.duplicate())
	# Gameplay HP has already changed. Reveal each quarter as its piece lands.
	var shown := player.health if _pieces.is_empty() else _pieces[0].slot
	for heart in $Hearts.get_children():
		var remaining := shown - heart.get_index() * Player.HP_PER_HEART
		heart.set_instance_shader_parameter(&"hp", clampi(remaining, 0, Player.HP_PER_HEART))

func _collect(origin: Vector3, previous_hp: int) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera or camera.is_position_behind(origin):
		return
	for slot in range(previous_hp, player.health):
		var piece := Piece.new()
		piece.slot = slot
		piece.heart = $Hearts.get_child(slot / Player.HP_PER_HEART)
		piece.origin = camera.unproject_position(origin)
		add_child(piece)
		var delay := minf(0.05 * _pieces.size(), 0.2)
		_pieces.append(piece)
		var flight := piece.create_tween()
		flight.tween_method(piece.travel, 0.0, 1.0, FLIGHT_TIME).set_delay(delay)
		flight.tween_callback(_arrive.bind(piece))
		if not _shakes.has(piece.heart):
			piece.heart.pivot_offset = piece.heart.size * 0.5
			var shake := create_tween()
			_shakes[piece.heart] = shake
			shake.tween_method(_anticipate.bind(piece.heart), 0.0, 1.0, FLIGHT_TIME).set_delay(delay)
	_refresh()

func _anticipate(t: float, heart: TextureRect) -> void:
	heart.rotation = sin(t * TAU * 2.0) * 0.12

func _arrive(piece: Piece) -> void:
	if piece.is_queued_for_deletion():
		return
	_pieces.erase(piece)
	piece.queue_free()
	_refresh()
	var heart := piece.heart
	if _shakes.has(heart):
		_shakes[heart].kill()
	var shake := create_tween()
	_shakes[heart] = shake
	shake.tween_method(_impact.bind(heart), 0.0, 1.0, 0.24)
	shake.tween_callback(func(): _shakes.erase(heart))

func _impact(t: float, heart: TextureRect) -> void:
	heart.rotation = sin(t * TAU * 2.5) * 0.32 * (1.0 - t)
	heart.scale = Vector2.ONE * (1.0 + 0.32 * (1.0 - t))
	heart.self_modulate = Color.WHITE.lerp(Color(2.0, 1.8, 1.4), (1.0 - t) ** 4)
