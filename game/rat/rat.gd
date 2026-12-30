extends CharacterBody3D

enum State { PATROL, ALERT, CHASE, WINDUP, BITE, RECOVER, HURT, DOWN, RESPAWNING }

const HEART_DROP = preload("res://heart/Drop.tscn")
const STRIDE := 0.4
const REACH := 0.67
const ALERT_TIME := 0.32
const WINDUP := 0.28
const BITE := 0.13
const STUN := 0.36

@export var player: CharacterBody3D
@export_range(0.5, 10.0, 0.1, "suffix:m") var detection_radius := 2.4
## Points relative to spawn. The rat walks this route in order.
@export var patrol := PackedVector3Array([Vector3(0, 0, 1.0), Vector3(2.25, 0, 0.65),
		Vector3(2.25, 0, -1.3), Vector3(0, 0, -1.3)])
@export_range(0.1, 3.0) var walk_speed := 0.75
@export_range(0.1, 6.0) var chase_speed := 1.95
@export_range(1, 100, 1, "or_greater") var max_health := 3
@export_range(0, 100, 1, "or_greater") var bite_damage := 1
@export_range(0.5, 30.0, 0.1, "suffix:s") var respawn_delay := 3.0

@export_group("Heart Drop", "heart_")
## Seconds from the start of the capsule's jump until it disappears.
@export_range(0.5, 120.0, 0.1, "or_greater", "suffix:s") var heart_disappearance_duration := 60.0
@export_range(1, 100, 1, "or_greater") var heart_hp_given := 1

@onready var _home := global_position
@onready var _model: Node3D = $Model
@onready var _fur: ShaderMaterial = $Model/RatRig/Skeleton3D/Pepper.material_override
@onready var _anim: AnimationPlayer = $Model/AnimationPlayer
@onready var _cue: Label3D = $Cue
var health: int
var state := State.PATROL
var _waypoint := 0
var _time := 0.0
var _phase := 0.0
var _knockback := Vector3.ZERO

func _ready() -> void:
	_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_anim.play(&"scurry")
	reset()

func reset() -> void:
	global_position = _home
	velocity = Vector3.ZERO
	health = max_health
	_waypoint = 0
	_phase = 0.0
	rotation.y = atan2(patrol[0].x, patrol[0].z) if not patrol.is_empty() else 0.0
	_model.transform = Transform3D.IDENTITY
	_anim.seek(0.0, true)
	_fur.set_shader_parameter("flash", 0.0)
	collision_layer = 8
	_enter(State.PATROL)
	show()
	reset_physics_interpolation()

func _enter(next: State) -> void:
	state = next
	_time = 0.0
	_cue.visible = state in [State.ALERT, State.WINDUP, State.HURT, State.DOWN]
	if state in [State.ALERT, State.WINDUP]:
		_cue.text = "!"
		_cue.modulate = Color("ffdd42") if state == State.ALERT else Color("ff633c")

func take_damage(amount: int) -> void:
	if amount <= 0 or health == 0:
		return
	health = maxi(0, health - amount)
	_knockback = -basis.z
	if is_instance_valid(player):
		var away := global_position - player.global_position
		away.y = 0.0
		if not away.is_zero_approx():
			_knockback = away.normalized()
	_enter(State.HURT if health else State.DOWN)
	if health == 0:
		collision_layer = 0
	_cue.text = "-%d" % amount
	_cue.modulate = Color.WHITE

func _sees_player(delta: Vector3, reach: float) -> bool:
	if not is_instance_valid(player) or delta.length_squared() > reach * reach:
		return false
	var eye := global_position + Vector3.UP * 0.3
	var ray := PhysicsRayQueryParameters3D.create(eye, eye + delta, collision_mask, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _supported(step: Vector3) -> bool:
	# Look past the next step so the rounded body never rolls over a lip.
	var ahead := global_position + step + step.normalized() * 0.23
	var ray := PhysicsRayQueryParameters3D.create(ahead + Vector3.UP * 0.15,
			ahead + Vector3.DOWN * 0.18, collision_mask, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and hit.normal.y >= cos(floor_max_angle)

func _walk(direction: Vector3, speed: float, dt: float) -> void:
	rotation.y = rotate_toward(rotation.y, atan2(direction.x, direction.z), dt * 10.0)
	velocity = direction.normalized() * speed

func _physics_process(dt: float) -> void:
	_time += dt
	if state == State.DOWN and _time >= STUN:
		hide()
		_enter(State.RESPAWNING)
		if is_instance_valid(player):
			var drop := HEART_DROP.instantiate()
			drop.position = position
			get_parent().add_child(drop)
			drop.launch(player, heart_hp_given, heart_disappearance_duration)
	if state == State.RESPAWNING:
		if _time + STUN >= respawn_delay and (not is_instance_valid(player)
				or player.global_position.distance_to(_home) > REACH):
			reset()
		return

	var delta := Vector3.ZERO
	if is_instance_valid(player):
		delta = player.global_position - global_position
	var flat := Vector3(delta.x, 0, delta.z)
	velocity = Vector3.ZERO
	if state == State.PATROL and _sees_player(delta, detection_radius):
		_enter(State.ALERT)
	match state:
		State.PATROL:
			if not patrol.is_empty():
				_waypoint %= patrol.size()
				var goal := _home + patrol[_waypoint] - global_position
				goal.y = 0.0
				if goal.length() < 0.06:
					_waypoint = (_waypoint + 1) % patrol.size()
				else:
					_walk(goal, walk_speed, dt)
		State.ALERT:
			_walk(flat, 0.0, dt)
			if _time >= ALERT_TIME:
				_enter(State.CHASE)
		State.CHASE:
			# A little extra range on exit prevents flickering at the threshold.
			if not _sees_player(delta, detection_radius + 0.65):
				_enter(State.PATROL)
			elif flat.length() <= 0.61 and absf(delta.y) < 0.4:
				_walk(flat, 0.0, dt)
				_enter(State.WINDUP)
			elif flat.length() > 0.61:
				_walk(flat, chase_speed, dt)
		State.WINDUP:
			if _time >= WINDUP:
				_enter(State.BITE)
				if _sees_player(delta, REACH) and flat.dot(basis.z) >= 0.0:
					player.take_damage(bite_damage, flat)
		State.BITE:
			if _time >= BITE:
				_enter(State.RECOVER)
		State.RECOVER:
			if _time >= 0.67:
				_enter(State.CHASE)
		State.HURT, State.DOWN:
			velocity = _knockback * (3.0 * (1.0 - minf(1.0, _time / STUN)))
			if _time >= STUN:
				_enter(State.CHASE)

	if not velocity.is_zero_approx() and not _supported(velocity * dt):
		velocity = Vector3.ZERO
		if state == State.PATROL:
			_waypoint = (_waypoint + 1) % patrol.size()
	velocity.y = 0.0 if is_on_floor() else -1.0
	move_and_slide()
	if state == State.PATROL and is_on_wall() and not patrol.is_empty():
		_waypoint = (_waypoint + 1) % patrol.size()
	_pose()

func _pose() -> void:
	_model.transform = Transform3D.IDENTITY
	_cue.position.y = 0.74
	var flash := 0.0
	if state in [State.PATROL, State.CHASE]:
		var step := get_position_delta()
		_phase = fposmod(_phase + Vector2(step.x, step.z).length() / STRIDE, 1.0)
		_anim.seek(_phase * _anim.current_animation_length, true)
	else:
		_anim.seek(0.0, true)
	match state:
		State.ALERT:
			_model.position.y = 0.13 * sin(PI * _time / ALERT_TIME)
			_cue.position.y += _model.position.y
		State.WINDUP:
			var lift := sin(PI * _time / WINDUP)
			_model.rotation.x = -0.22 * lift
			_model.position.y = 0.052 * lift
		State.BITE:
			_model.position.z = 0.15 * sin(PI * _time / BITE)
		State.HURT, State.DOWN:
			var t := minf(1.0, _time / STUN)
			flash = 1.0 - smoothstep(0.02, 0.16, _time)
			_cue.position.y += 0.36 * t
			_model.position.y = 0.27 * sin(PI * t)
			_model.rotation.x = -0.5 * sin(PI * t)
			if state == State.DOWN:
				_model.rotation.z = TAU * t
				_model.scale = Vector3.ONE * maxf(0.001, 1.0 - t * t)
	_fur.set_shader_parameter("flash", flash)
