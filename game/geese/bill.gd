extends "res://geese/officer.gd"

const Player = preload("res://pip/player.gd")
# Frame 12 of swing is the downswing contact. Commit to that direction.
const CONTACT := 11.0 / 30.0
const REACH := 1.38

## Time after getting back up before Bill needs two fresh hits.
@export_range(0.1, 5.0, 0.1, "suffix:s") var recovery_time := 1.0

var swing_time := 0.0
var _time_upright := 0.0

func reset() -> void:
	super()
	health = 2
	swing_time = 0.0
	_time_upright = 0.0
	$Stars.hide()
	play(&"sit", 0.0)

func _react() -> void:
	swing_time = 0.0
	_time_upright = 0.0
	animation.play(&"plop" if health > 0 else &"knockout", 0.05)

func advance_reaction(dt: float, player: Node3D) -> void:
	if reacting:
		super(dt, player)
	elif health == 1:
		_time_upright += dt
		if _time_upright >= recovery_time - 0.00001:
			health = 2

func rest(dt: float) -> void:
	swing_time = 0.0
	if global_position.distance_to(home.origin) > 0.06:
		travel(home.origin, dt, &"charge", 2.2)
	else:
		face(home.basis.z, dt)
		play(&"sit", dt)

func pursue(player: Player, goal: Vector3, dt: float, can_swing: bool) -> void:
	var offset := player.global_position - global_position
	var flat := Vector3(offset.x, 0.0, offset.z)
	if swing_time == 0.0:
		var in_place := global_position.distance_to(goal) < 0.12 if player.pinned else flat.length() <= 1.1
		if not in_place:
			travel(goal, dt, &"charge", chase_speed)
			return
		face(flat, dt)
		if not can_swing or not player.is_on_floor() or flat.dot(global_basis.z) < 0.99 * flat.length():
			play(&"charge", dt, 0.2)
			return
		animation.play(&"swing", 0.08)
		animation.seek(0.0)
	var previous := swing_time
	swing_time += dt
	animation.advance(dt)
	if previous < CONTACT and swing_time >= CONTACT:
		if player.is_on_floor() and flat.dot(global_basis.z) >= 0.8 * flat.length() and sees(player.global_position, REACH):
			player.take_damage(1, flat)
			$Bonk.play()
			$Stars.global_position = player.global_position + Vector3.UP * 0.38
			$Stars.show()
			$Stars.restart()
	if swing_time >= animation.get_animation(&"swing").length - 0.00001:
		swing_time = 0.0
