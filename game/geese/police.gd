extends Node3D

const Player = preload("res://pip/player.gd")
const Officer = preload("res://geese/officer.gd")
const Bill = preload("res://geese/bill.gd")
const ALERT_TIME := 0.28
const BLOW_TIME := 5.0 / 30.0
const GRACE := 2.75

enum State { PATROL, ALERT, CHASE, WHISTLE, RETURN }

@export var player: Player
@export_range(0.5, 5.0, 0.1, "suffix:m") var whistle_radius := 2.65
@export_range(3.0, 15.0, 0.1, "suffix:m") var patrol_limit := 8.5
@export var route := PackedVector3Array([Vector3(2.6, 0, 1.65), Vector3(2.6, 0, -2.1),
		Vector3(-2.6, 0, -2.1), Vector3(-2.6, 0, 1.65)])

@onready var will: Officer = $Will
@onready var bills: Array[Bill] = [$Bill, $Bill2]
@onready var _officers: Array[Officer] = [will, bills[0], bills[1]]
@onready var _meter: ProgressBar = $Escape/Meter
var state := State.PATROL
var _waypoint := 0
var _time := 0.0
var _grace := 0.0
var _flank := Vector3.ZERO

func _ready() -> void:
	_meter.max_value = Player.ESCAPE_PRESSES
	reset()

func reset() -> void:
	if state == State.WHISTLE and player.pinned:
		player.break_free()
	$Escape.hide()
	$Will/Whistle.stop()
	$Will/Waves.hide()
	state = State.PATROL
	_waypoint = 0
	_time = 0.0
	_grace = 0.0
	will.reset()
	will.play(&"walk", 0.0)
	for bill in bills:
		bill.reset()
	bills[1].animation.seek(0.8, true)

func _spots_player() -> bool:
	if not player or not player.read_input or player.health <= 0 or _grace > 0.0:
		return false
	if player.global_position.distance_to(global_position) > patrol_limit:
		return false
	var extra := 2.0 if state in [State.CHASE, State.ALERT] else 0.0
	for bird in _officers:
		if bird.active() and bird.sees(player.global_position, bird.detection_radius + extra):
			return true
	return false

func _enter(next: State) -> void:
	state = next
	_time = 0.0
	for bird in _officers:
		bird.cue.visible = state == State.ALERT and bird.active()
	$Escape.visible = state == State.WHISTLE
	$Will/Waves.visible = state == State.WHISTLE
	if state == State.WHISTLE:
		# Give each Bill his own side of Pip. Choose the nearer assignment
		# once so they never swap stations during the flurry.
		var toward := player.global_position - will.global_position
		_flank = toward.cross(Vector3.UP).normalized()
		if _flank.is_zero_approx():
			_flank = will.global_basis.x
		if _flank.dot(bills[0].global_position - bills[1].global_position) < 0:
			_flank = -_flank
		for bill in bills:
			bill.swing_time = 0.0
		_meter.value = 0

func _physics_process(dt: float) -> void:
	for bird in _officers:
		bird.velocity = Vector3.ZERO
		bird.advance_reaction(dt, player)
	_grace = maxf(0.0, _grace - dt)
	if state == State.WHISTLE:
		# A fireball already in flight can catch Will mid-whistle.
		if will.health == 0 and player.pinned:
			player.break_free()
		if not player.pinned:
			$Will/Whistle.stop()
			_grace = GRACE
			_enter(State.RETURN)
	elif _spots_player():
		if state == State.PATROL or state == State.RETURN:
			_enter(State.ALERT)
		if will.active() and will.sees(player.global_position, whistle_radius) and player.whistle_stop():
			_enter(State.WHISTLE)
		elif state == State.ALERT and _time >= ALERT_TIME:
			_enter(State.CHASE)
	elif state in [State.CHASE, State.ALERT]:
		_enter(State.RETURN)

	if state == State.WHISTLE:
		_meter.value = player.escape_presses
		if _time < BLOW_TIME and _time + dt >= BLOW_TIME:
			$Will/Whistle.play()
			$Will/Waves.restart()
	_time += dt
	if will.active():
		_lead(dt)
	elif state == State.RETURN:
		# Only Will walks the route. The Bills go home in either state.
		_enter(State.PATROL)
	for i in bills.size():
		var bill := bills[i]
		if not bill.active():
			continue
		match state:
			State.PATROL, State.RETURN:
				bill.rest(dt)
			State.ALERT:
				bill.face(player.global_position - bill.global_position, dt)
				bill.play(&"charge", dt, 0.4)
			State.CHASE:
				bill.pursue(player, player.global_position, dt, true)
			State.WHISTLE:
				var goal := player.global_position + _flank * (1.22 if i == 0 else -1.22)
				var other := bills[1 - i].swing_time
				bill.pursue(player, goal, dt, _time >= 0.35 and (other == 0.0 or other >= Bill.CONTACT))

func _lead(dt: float) -> void:
	match state:
		State.PATROL:
			if not route.is_empty() and will.travel(to_global(route[_waypoint]), dt, &"walk", 1.05):
				_waypoint = (_waypoint + 1) % route.size()
		State.RETURN:
			if will.travel(will.home.origin, dt, &"chase", 2.4):
				_waypoint = 0
				_enter(State.PATROL)
		State.ALERT:
			will.face(player.global_position - will.global_position, dt)
			will.play(&"walk", dt)
		State.CHASE:
			will.travel(player.global_position, dt, &"chase", will.chase_speed)
		State.WHISTLE:
			var toward := player.global_position - will.global_position
			toward.y = 0.0
			will.face(toward, dt)
			# Make space for the pointing wing even on a landing directly on Will.
			if toward.length() < 1.9:
				var aim := will.global_basis.z if toward.is_zero_approx() else toward.normalized()
				will.velocity = -aim * minf(3.6, (1.9 - toward.length()) / dt)
				will.move_and_slide()
			if _time < will.animation.get_animation(&"whistle").length:
				will.play(&"whistle", dt)
