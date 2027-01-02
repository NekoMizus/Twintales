extends CharacterBody3D

## Once per collider per move, including targets without a take_damage method.
signal attack_hit(target: CollisionObject3D, attack: StringName, damage: int)
signal tail_whip_hit(target: CollisionObject3D)
signal aerial_attack_requested
signal health_changed
signal heart_collected(origin: Vector3, previous_hp: int)
signal hero_changed

enum Hero { PIP, FELIDAY }

const FELIDAY_WORLD := 3
var feliday_joined := false
var hero: Hero = Hero.PIP:
	set(value):
		if value == Hero.FELIDAY and not feliday_joined:
			return
		if hero != value:
			hero = value
			hero_changed.emit()

const HP_PER_HEART := 4
const Kitsunebi = preload("res://pip/kitsunebi.gd")
const FLAME = preload("res://pip/Kitsunebi.tscn")
# Frame 5.5 of the 30 fps action, sampled at 60 Hz.
const RELEASE := 4.5 / 30.0
const GLANCE_DELAY := 4.0
const JUMP_BUFFER := 0.10
const BANK_LIMIT := deg_to_rad(65.0)
const BANK_RECOVERY := deg_to_rad(20.0)
const KNOCKBACK_SPEED := 4.0
const HIT_INVULNERABILITY := 1.25
const HIT_RECOIL := 0.26
const ESCAPE_PRESSES := 8
const STRAIN_TIME := 0.14
const COLLAPSE_TIME := 0.36
# Time to coast to a stop from a full run, with no extra push from the stick.
const CROUCH_STOP := 0.45
# At rest a quarter turn takes one six-frame step.
const CROUCH_TURN_RATE := deg_to_rad(450.0)
# Distance between repeated plants of the same paw in Blender.
const CRAWL_STRIDE := 0.36
# The nose reaches 0.481 m from the pivot on all fours.
const CRAWL_REACH := 0.27
# At full extension the head reaches 0.61 m from the pivot, beyond the 0.215 m capsule.
const DIVE_REACH := 0.40
# The roll carries the dive through frame 9, then slows into the plant on 13.
const ROLL_BRAKE := 8.0 / 30.0
const ROLL_PLANT := 12.0 / 30.0
# Build up to full steering over two animation frames.
const ROLL_TURN_RATE := deg_to_rad(480.0)
const ROLL_TURN_ACCEL := ROLL_TURN_RATE / (2.0 / 30.0)
# Blender frame 13 releases the tuck. The shoes plant on landing frame 8.
const POUND_DROP := 12.0 / 30.0
const POUND_PLANT := 7.0 / 30.0
const POUND_SPEED := 7.5
# Both shoes stay planted through frame 6 of the somersault landing.
const SOMERSAULT_PLANT := 5.0 / 30.0
const SOMERSAULT_TURN := deg_to_rad(35.0)
const SOMERSAULT_TURN_RATE := deg_to_rad(120.0)
# Tail whip frames 5–15 carry Pip forward. The brushes strike on frames 7–14.
const SWEEP_HEIGHT := 0.32
const WHIP_PUSH := 4.0 / 30.0
const WHIP_PLANT := 14.0 / 30.0
const WHIP_RECOVER := 15.0 / 30.0
const WHIP_HIT_START := 6.0 / 30.0
const WHIP_HIT_END := 13.0 / 30.0
# The left sneaker snaps forward halfway to frame 4 and hooks back on frame 10.
const KICK_HIT_START := 2.5 / 30.0
const KICK_HIT_END := 9.0 / 30.0

## Applied on scene entry. One tail disables flight, including held jumps.
@export_enum("1:1", "2:2", "3:3", "4:4") var tail_count: int = 2
@export_range(1, 8, 1, "or_greater") var starting_hearts := 1
@export_range(0.2, 3.0) var walk_speed := 1.0
@export_range(0.1, 2.0) var crawl_speed := 0.54
@export_range(1.0, 7.0) var run_speed := 2.8
@export_range(1.0, 9.0) var dive_speed := 4.8
@export_range(0.0, 2.0) var somersault_speed := 0.8
@export_range(0.0, 1.5) var tail_whip_distance := 0.5
## Maximum turn rate at full sideways stick while holding L or R.
@export_range(0.0, 720.0, 1.0, "suffix:°/s") var shoulder_turn_rate := 180.0
@export var acceleration := 19.0
@export var braking := 13.5
@export var gravity := 9.0
@export var launch_speed := 4.05
@export var read_input := true

@export_group("Coat")
## Hold T, C-Left or Triangle to change coats once Pip has at least three tails.
@export_range(0.05, 5.0, 0.05, "or_greater", "suffix:s") var transform_hold_duration := 1.0
## Gameplay seconds after the coat switches, excluding the entry windup.
@export_range(0.05, 120.0, 0.05, "or_greater", "suffix:s") var black_form_duration := 60.0

@export_group("Kitsunebi", "kitsunebi_")
@export_range(0, 100, 1, "or_greater") var kitsunebi_damage := 1
@export_range(0.1, 30.0, 0.1, "or_greater", "suffix:m") var kitsunebi_range := 9.0
@export_range(0.1, 30.0, 0.1, "or_greater", "suffix:m/s") var kitsunebi_speed := 6.0
@export_range(1.0, 1440.0, 1.0, "or_greater", "suffix:°/s") var kitsunebi_turn_rate := 320.0
@export_range(0.05, 10.0, 0.05, "or_greater", "suffix:s") var kitsunebi_lifetime := 2.5

@export_group("Tail Flight")
## Powered time after the jump apex. Set to zero to disable flight.
@export_range(0.0, 5.0, 0.05, "or_greater", "suffix:s") var flight_duration := 2.0
## Extra rise above the jump apex for a full hold.
@export_range(0.0, 10.0, 0.1, "or_greater", "suffix:m") var flight_height := 2.4
## Travel during a full hold with the stick fully tilted in one direction.
@export_range(0.0, 20.0, 0.1, "or_greater", "suffix:m") var flight_distance := 8.0

@export_group("Air Kick", "air_kick_")
## Total rise during the flip. Zero holds the starting height, even on descent.
@export_range(0.0, 2.0, 0.01, "or_greater", "suffix:m") var air_kick_height := 0.25
## Extra travel in the direction Pip faces. Zero keeps just her existing momentum.
@export_range(0.0, 2.0, 0.01, "or_greater", "suffix:m") var air_kick_forward_distance := 0.08

@export_group("Attack Damage")
@export_range(0, 100, 1, "or_greater") var tail_whip_damage := 1
@export_range(0, 100, 1, "or_greater") var tail_sweep_damage := 1
@export_range(0, 100, 1, "or_greater") var air_kick_damage := 1
## Applies at the face on descent and at touchdown.
@export_range(0, 100, 1, "or_greater") var dive_damage := 2
## Only targets untouched by this dive can be hit in the roll.
@export_range(0, 100, 1, "or_greater") var roll_damage := 1
@export_range(0, 100, 1, "or_greater") var ground_pound_damage := 2

@onready var heart_capsules := starting_hearts
var max_health: int:
	get: return heart_capsules * HP_PER_HEART
@onready var health := max_health
@onready var motion := $Motion
@onready var reaction := preload("res://pip/coat_reaction.gd").new($Motion)
@onready var model: Node3D = $Model
@onready var _trails := $BrushTrails
@onready var _skid_dust: Array[CPUParticles3D] = [$Model/HeelDust, $Model/ToeDust]
@onready var _jump_dust: CPUParticles3D = $JumpDust
@onready var _land_dust: CPUParticles3D = $LandDust
@onready var _default_snap := floor_snap_length
var first_person := false:
	set(active):
		if first_person == active:
			return
		first_person = active
		model.visible = not active

var camera_yaw := 0.0
## A nearby readable object can consume a standing attack before combat starts.
var inspect: Callable
var shoulder_view := &""
var _release_stick := Vector2.ZERO
var _release_brake := false
var speed := 0.0
var _heading := PI
var _somersault_heading := PI
var _braking := false
var _bank := Vector3.ZERO
var _bank_velocity := Vector3.ZERO
var _buffer := 0.0
var _idle := 0.0
var _dance_pending := false
var _dance_turn := 0.0
var _recoil := 0.0
var _invulnerable_left := 0.0
var pinned := false
var escape_presses := 0
var _down_time := 0.0
var _straining := 0.0
var _spotted := false
var _coat_elapsed := 0.0
var _black_left := 0.0
var _cast_time := 0.0
var _cast_target: Kitsunebi.Target
var _cast_from := 0.0
var _cast_yaw := 0.0
var _airborne := false
var _jump_spent := false
var _kick_spent := false
var _flight_left := 0.0
var _pound_from_run := false
var _dive_held := false
var _roll_turn_rate := 0.0
var _sweep_held := false
var _crawl_ready := false
var _strike := PhysicsShapeQueryParameters3D.new()
var _band := CylinderShape3D.new()
var _face := SphereShape3D.new()
var _shoe := SphereShape3D.new()
var _torso := CapsuleShape3D.new()
var _hit := {}

func _enter_tree() -> void:
	# Select the imported scene before Motion resolves its skeleton. Preserve
	# the wrapper's particle emitters and leave the shared resources alone.
	if tail_count == 2 or is_node_ready():
		return
	const VARIANTS := {
		1: preload("res://pip/Pip-1T.glb"),
		3: preload("res://pip/Pip-3T.glb"),
		4: preload("res://pip/Pip-4T.glb"),
	}
	var scene: PackedScene = VARIANTS[tail_count]
	var variant := scene.instantiate()
	var original := $Model
	var index := original.get_index()
	remove_child(original)
	variant.name = "Model"
	for dust in [original.get_node("HeelDust"), original.get_node("ToeDust")]:
		dust.reparent(variant, false)
	original.free()
	add_child(variant)
	move_child(variant, index)

func _ready() -> void:
	model.rotation.y = _heading
	_strike.collision_mask = 8
	_strike.collide_with_areas = true
	_strike.exclude = [get_rid()]
	_torso.radius = 0.23
	_shoe.radius = 0.22

func enter_world(number: int) -> void:
	if number == FELIDAY_WORLD:
		feliday_joined = true

func reset_party() -> void:
	feliday_joined = false
	hero = Hero.PIP

func _stop_actions() -> void:
	pinned = false
	escape_presses = 0
	_dance_pending = false
	first_person = false
	velocity = Vector3.ZERO
	speed = 0.0
	shoulder_view = &""
	_release_stick = Vector2.ZERO
	_braking = false
	_idle = 0.0
	_buffer = 0.0
	_recoil = 0.0
	_airborne = false
	_jump_spent = false
	_kick_spent = false
	_flight_left = 0.0
	_pound_from_run = false
	_dive_held = false
	_sweep_held = false
	_crawl_ready = false
	_hit.clear()
	_trails.clear()
	_coat_elapsed = 0.0
	_cast_time = 0.0
	_cast_target = null
	reaction.reset()
	motion.face.set_spotted(_spotted)

func reset_at(point: Vector3, yaw := 0.0, arrival := false) -> void:
	_stop_actions()
	_bank = Vector3.ZERO
	floor_snap_length = _default_snap
	global_position = point
	_heading = yaw + PI
	model.rotation.y = _heading
	if arrival:
		# Use the same neutral/change-of-direction guard as a shoulder release.
		_release_stick = Input.get_vector("left", "right", "forward", "back").normalized()
		_release_brake = true
	else:
		_invulnerable_left = 0.0
	for child in get_children():
		if child is Kitsunebi:
			child.queue_free()
	# Restarting particles emits immediately, so defer it until the next action.
	for puff in _skid_dust + [_jump_dust, _land_dust]:
		puff.emitting = false
		puff.hide()
	motion.face.set_dialogue({})
	motion.seek_clip(&"idle", 0.0)
	reset_physics_interpolation()

func _physics_process(dt: float) -> void:
	_invulnerable_left = maxf(0.0, _invulnerable_left - dt)
	if pinned:
		_struggle(dt)
		return
	if (_dance_pending or motion.clip == &"talisman_dance") and _dance(dt):
		return
	# Bare Up looks around. Crouch + Up remains the coat command.
	if not read_input:
		first_person = false
	elif Input.is_action_just_pressed("transform_coat") and not Input.is_action_pressed("crouch"):
		if first_person:
			first_person = false
			hold_heading()
			_release_brake = true
		elif is_on_floor() and _recoil <= 0.0 and _bank.is_zero_approx() and motion.clip in [
				&"idle", &"idle_fidget", &"walk", &"run", &"skid", &"land"]:
			first_person = true
			velocity = Vector3.ZERO
			speed = 0.0
			_braking = false
			_buffer = 0.0
			_release_stick = Vector2.ZERO
			shoulder_view = &""
			motion.seek_clip(&"idle", 0.0)
	if not first_person:
		_update_shoulder_view()
	var cast := false
	if read_input and not first_person:
		var incoming := velocity
		var attack := Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("tail_whip")
		if attack and is_on_floor() and inspect.is_valid():
			attack = not inspect.call()
		cast = attack and _spotted
		_move(dt, attack and not _spotted)
		_update_bank(incoming)
	# Resolve expiry before testing this tick's release.
	_update_coat(dt)
	_update_kitsunebi(dt, cast)
	# The shoes keep the skid pose long after they stop sliding.
	var sliding: bool = read_input and motion.clip == &"skid" and _braking and speed > 0.04
	for puff in _skid_dust:
		if sliding and not puff.visible:
			puff.show()
			puff.restart()
		else:
			puff.emitting = sliding

func whistle_stop() -> bool:
	if pinned or not read_input or health == 0 or _dance_pending or motion.clip == &"talisman_dance":
		return false
	# Will's whistle outranges melee. Let a committed attack connect before
	# he can catch Pip on a miss or during recovery.
	if motion.clip in motion.MOVING_ATTACKS or motion.clip in [&"tail_whip", &"tail_sweep"]:
		if motion.seconds <= WHIP_HIT_END:
			return false
	if motion.clip == &"air_kick" and motion.seconds <= KICK_HIT_END:
		return false
	if motion.clip in [&"dive", &"ground_pound"] or (motion.clip == &"roll" and motion.seconds < ROLL_PLANT):
		return false
	_stop_actions()
	for puff in _skid_dust:
		puff.emitting = false
	_bank = Vector3.ZERO
	pinned = true
	_down_time = 0.0
	_straining = 0.0
	return true

func break_free() -> void:
	pinned = false
	_recoil = 0.0
	_invulnerable_left = HIT_INVULNERABILITY
	motion.seek_clip(&"land" if is_on_floor() else &"fall", 0.0)

func _struggle(dt: float) -> void:
	_recoil = maxf(0.0, _recoil - dt)
	_straining = maxf(0.0, _straining - dt)
	if health > 0 and read_input:
		var taps := int(Input.is_action_just_pressed("jump"))
		taps += int(Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("tail_whip"))
		if taps:
			escape_presses = mini(ESCAPE_PRESSES, escape_presses + taps)
			_straining = STRAIN_TIME

	# Cut flight and horizontal momentum immediately. Stay on the real floor
	# even if Will catches Pip in midair. The dive pose never runs its attack.
	if not is_on_floor():
		velocity.y -= gravity * dt
		move_and_slide()
	if is_on_floor():
		if _down_time < COLLAPSE_TIME and _down_time + dt >= COLLAPSE_TIME:
			_touch_down(launch_speed)
		_down_time += dt
	var down := smoothstep(0.16, COLLAPSE_TIME, _down_time)
	var kick := sin(PI * _straining / STRAIN_TIME)
	motion.struggle(dt, down, kick if escape_presses % 2 else -kick, sin(PI * _recoil / HIT_RECOIL))
	if down == 1.0 and escape_presses == ESCAPE_PRESSES and health > 0:
		break_free()

func celebrate_talisman() -> void:
	# Award the paper immediately, but let Pip finish her jump or slide.
	_dance_pending = hero == Hero.PIP

func _dance(dt: float) -> bool:
	if hero != Hero.PIP:
		_dance_pending = false
		model.rotation.y = _heading
		return false
	if _dance_pending:
		if not read_input or not is_on_floor() or not _bank.is_zero_approx() or _recoil > 0.0:
			return false
		if _planting() or (motion.clip == &"roll" and motion.seconds < ROLL_PLANT):
			return false
		_stop_actions()
		_dance_turn = angle_difference(_heading, camera_yaw)
		for puff in _skid_dust:
			puff.emitting = false
	elif motion.finished():
		return false

	motion.tick(&"talisman_dance", dt, 1.0, 0.0, 0.10)
	motion.clear_floor()
	# Rotate only the model during the two airborne arcs, leaving the
	# original travel heading and the camera controls intact.
	var tick: float = motion.seconds * 30.0
	var turn := smoothstep(5.0, 15.0, tick) - smoothstep(60.0, 71.0, tick)
	model.rotation.y = _heading + _dance_turn * turn
	return true

func _update_coat(dt: float) -> void:
	if _spotted:
		_black_left -= dt
		if _black_left < 1e-9:
			_black_left = 0.0
	# On timeout, finish any return already in progress, even if released.
	var expired := _spotted and _black_left == 0.0
	if (not read_input and not expired) or tail_count < 3:
		if tail_count < 3 and _spotted:
			_black_left = 0.0
			_spotted = false
			motion.face.set_spotted(false)
		if reaction.active:
			reaction.reset()
			motion.seek_clip(motion.clip, motion.seconds)
			motion.face.set_spotted(_spotted)
			_coat_elapsed = 0.0
		return
	var holding := not first_person and Input.is_action_pressed("crouch") and Input.is_action_pressed("transform_coat")
	if not expired and not holding:
		if _coat_elapsed > 0.0:
			reaction.cancel(_coat_elapsed, transform_hold_duration)
			_coat_elapsed = 0.0
			motion.face.set_spotted(_spotted)
		reaction.recover(dt)
		return
	if expired:
		if _coat_elapsed == 0.0:
			reaction.begin(true)
	elif Input.is_action_just_pressed(&"transform_coat"):
		_coat_elapsed = 0.0
		reaction.begin(_spotted)
	elif _coat_elapsed == 0.0:
		reaction.recover(dt)
		return  # Already completed, or the button was down when unlocked.
	_coat_elapsed += dt
	# Allow for rounding when a physics tick lands exactly on a boundary.
	var progress := _coat_elapsed / transform_hold_duration + 1e-9
	reaction.hold(minf(progress, 1.0))
	if progress >= 1.0:
		_spotted = not _spotted
		_black_left = black_form_duration if _spotted else 0.0
		_coat_elapsed = 0.0
	var blink := (progress >= 0.1 and progress < 0.2) or (progress >= 0.5 and progress < 0.75)
	motion.face.set_spotted(not _spotted if blink else _spotted)

func _update_kitsunebi(dt: float, attack: bool) -> void:
	if first_person or not read_input or not _spotted or _black_left <= 0.0:
		_cast_target = null
		_cast_time = 0.0
		return
	if _cast_time == 0.0:
		if not attack and not Input.is_action_just_pressed(&"kitsunebi"):
			return
		_cast_target = Kitsunebi.nearest(self, kitsunebi_range)
		if not _cast_target:
			return
		var offset := _cast_target.center() - global_position
		offset.y = 0.0
		_cast_from = _heading
		_cast_yaw = _heading if offset.is_zero_approx() else atan2(offset.x, offset.z)
	if _cast_target and not _cast_target.alive():
		_cast_target = null
		_cast_time = 0.0
		return

	_cast_time += dt
	if _cast_time >= motion.duration(&"kitsunebi") - 1e-9:
		_cast_time = 0.0
		return
	# Aim once. The stick still accelerates the body and the camera stays live.
	if _cast_target:
		_heading = lerp_angle(_cast_from, _cast_yaw, smoothstep(0.0, RELEASE, _cast_time))
		model.rotation.y = _heading
	motion.point(_cast_time, not reaction.active)
	if _cast_target and _cast_time >= RELEASE - 1e-9:
		var fire := FLAME.instantiate()
		add_child(fire)
		fire.hit.connect(_apply_hit.bind(&"kitsunebi", kitsunebi_damage), CONNECT_ONE_SHOT)
		fire.launch(self, _cast_target, _bone_point("Paw.R", Vector3.UP * 0.21))
		_cast_target = null

func _burst(puff: CPUParticles3D, forward := 0.0) -> void:
	# Keep the burst at the point of contact as Pip moves away.
	puff.global_transform = model.global_transform.translated_local(Vector3(0.0, 0.055, forward))
	puff.show()
	puff.restart()

func _touch_down(fall_speed: float, forward := 0.0) -> void:
	_airborne = false
	_jump_spent = false
	_kick_spent = false
	_flight_left = 0.0
	_trails.clear()
	# Kick dust farther on a long drop or a ground pound.
	var impact := smoothstep(launch_speed, POUND_SPEED, fall_speed)
	_land_dust.initial_velocity_max = lerpf(3.7, 5.4, impact)
	_land_dust.initial_velocity_min = lerpf(2.4, 3.8, impact)
	_burst(_land_dust, forward)

func _planting() -> bool:
	return (motion.clip == &"ground_pound_land" and motion.seconds < POUND_PLANT - 0.00001
			or motion.clip == &"somersault_land" and motion.seconds < SOMERSAULT_PLANT - 0.00001)

## Keep any existing damage when adding a full capsule.
func unlock_heart() -> void:
	heart_capsules += 1
	heal(HP_PER_HEART)

func heal(amount: int) -> void:
	if amount <= 0 or health == max_health:
		return
	health = mini(max_health, health + amount)
	health_changed.emit()

func collect_heart(amount: int, origin: Vector3) -> void:
	var previous := health
	heal(amount)
	if health > previous:
		heart_collected.emit(origin, previous)

func is_defeated() -> bool:
	# Let the last hit play out before the course returns Pip to spawn.
	return health == 0 and (_recoil <= 0.0 or not read_input)

func take_damage(amount := 1, push_direction := Vector3.ZERO) -> void:
	if amount <= 0 or health == 0 or _invulnerable_left > 0.0:
		return
	if not is_on_floor() or _planting() or motion.clip in [&"roll", &"talisman_dance"]:
		return
	_trails.clear()
	first_person = false
	_recoil = HIT_RECOIL
	_invulnerable_left = HIT_INVULNERABILITY
	push_direction.y = 0.0
	if push_direction.is_zero_approx():
		push_direction = -model.basis.z
	if not pinned:
		velocity = push_direction.normalized() * KNOCKBACK_SPEED
	_braking = false
	health = maxi(0, health - amount)
	health_changed.emit()

func _update_shoulder_view() -> void:
	# Course follows after Pip moves. The last shoulder pressed wins until released.
	var front := Input.is_action_pressed("camera_front")
	var rear := Input.is_action_pressed("recenter")
	if front and (not rear or Input.is_action_just_pressed("camera_front")):
		shoulder_view = &"camera_front"
	elif rear and (not front or Input.is_action_just_pressed("recenter")):
		shoulder_view = &"recenter"
	elif not front and not rear:
		shoulder_view = &""

func hold_heading() -> void:
	# An automatic camera turn must not reverse a held approach.
	if shoulder_view == &"" and _release_stick.is_zero_approx():
		_release_stick = Input.get_vector("left", "right", "forward", "back").normalized()
		_release_brake = false

func _movement_aim(stick: Vector2, dt: float) -> Vector3:
	if shoulder_view != &"":
		var side := 1.0 if shoulder_view == &"camera_front" else -1.0
		_release_stick = stick.normalized()
		_release_brake = stick.y * side < -absf(stick.x)
		if _release_brake:
			return Vector3.ZERO
		var turn := side * stick.x * deg_to_rad(shoulder_turn_rate) * dt
		return Vector3.BACK.rotated(Vector3.UP, _heading + turn) * stick.length()

	# Carry the last heading through release. Allow small stick jitter and speed changes.
	if not _release_stick.is_zero_approx():
		var unchanged := _release_stick.dot(stick.normalized()) > cos(deg_to_rad(3.0))
		if unchanged and Input.get_axis("pan_left", "pan_right") == 0.0:
			return Vector3.ZERO if _release_brake else model.basis.z * stick.length()
		_release_stick = Vector2.ZERO
	return Vector3(stick.x, 0, stick.y).rotated(Vector3.UP, camera_yaw)

func _update_bank(incoming: Vector3) -> void:
	# Godot classifies the first steep triangle as a wall and removes the
	# incoming speed. Recover it only on terrain explicitly marked for sliding.
	var normal := Vector3.ZERO
	# Once sliding, carry through the rounded foot of the bank. Otherwise a
	# held uphill input repeatedly catches and slips on the first steep face.
	var threshold := cos(BANK_RECOVERY if _braking and not _bank.is_zero_approx() else floor_max_angle)
	# At run speed the drop along an ordinary hill can exceed the short snap
	# used for platforms. Keep that extra reach only while on the same terrain.
	if not is_on_floor():
		floor_snap_length = _default_snap
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var n := hit.get_normal()
		if n.y < cos(BANK_LIMIT):
			continue
		if hit.get_collider().is_in_group(&"slide_terrain"):
			floor_snap_length = .14
			if n.y < threshold:
				normal = n
		elif n.y >= cos(floor_max_angle):
			floor_snap_length = _default_snap
	if not _bank.is_zero_approx() and is_on_floor() and get_floor_normal().y < threshold:
		normal = get_floor_normal()
	if not normal.is_zero_approx() and _bank.is_zero_approx():
		_bank_velocity = Vector3(incoming.x, 0, incoming.z)
	_bank = normal

func _move_bank(dt: float, target: Vector3) -> void:
	var down := Vector3(_bank.x, 0, _bank.z)
	var side := down.cross(Vector3.UP).normalized()
	# Gravity takes over along the fall line. The stick can still steer across it.
	_bank_velocity += down * gravity * dt
	var lateral := _bank_velocity.dot(side)
	_bank_velocity += side * (move_toward(lateral, target.dot(side), acceleration * dt) - lateral)
	velocity = _bank_velocity
	var angle := floor_max_angle
	var snap := floor_snap_length
	var constant_speed := floor_constant_speed
	floor_max_angle = BANK_LIMIT
	floor_constant_speed = true
	floor_snap_length = .24
	move_and_slide()
	floor_max_angle = angle
	floor_constant_speed = constant_speed
	floor_snap_length = snap
	speed = get_position_delta().length() / dt
	_braking = _bank_velocity.dot(down) > 0.0
	if is_on_floor():
		if _airborne:
			_touch_down(0.0)
		if not target.is_zero_approx():
			_face_direction(target, dt)
		motion.tick(&"skid" if _braking else _gait(speed), dt, 1.0, 0., .07)
		motion.clear_floor()
	else:
		_airborne = true
		motion.tick(&"fall", dt, 1.0, 0., .07)

func _move(dt: float, attack: bool) -> void:
	var stick := Input.get_vector("left", "right", "forward", "back")
	var aim := _movement_aim(stick, dt)
	var target := aim * (walk_speed if Input.is_action_pressed("walk") else run_speed)
	var flat := Vector3(velocity.x, 0, velocity.z)
	var grounded := is_on_floor()
	var turn := 0.0
	var pose: StringName = motion.clip
	var crouch_held := Input.is_action_pressed("crouch")
	var celebrate := crouch_held and Input.is_action_just_pressed("celebrate")
	# Let the full-body emote finish and keep the coat reaction over live movement.
	if celebrate or (pose == &"celebrate" and not motion.finished()) or (
			tail_count >= 3 and (Input.is_action_just_pressed("transform_coat") or _coat_elapsed > 0.0)):
		crouch_held = false
	if not crouch_held:
		_dive_held = false
	# Holding the sweep chord must not start a crouch slide on recovery.
	if not crouch_held or stick.is_zero_approx():
		_sweep_held = false
	var tucked: bool = pose in [&"crouch_down", &"crouch", &"crawl", &"tail_sweep"] or pose in motion.CROUCH_TURNS
	if not tucked or not crouch_held or Input.is_action_just_pressed("crouch"):
		_crawl_ready = false
	var pound := _airborne and not tucked and crouch_held and Input.is_action_just_pressed("crouch")
	_buffer = JUMP_BUFFER if Input.is_action_just_pressed("jump") else maxf(0.0, _buffer - dt)
	# A fall or dive keeps the jump until Pip actually uses it.
	var jump := health > 0 and _buffer > 0.0 and not _jump_spent and (grounded or _airborne)
	if not _bank.is_zero_approx() and not jump and _recoil <= 0.0 and not _planting():
		_move_bank(dt, target)
		return
	var can_leap := grounded and pose == &"run" and _recoil <= 0.0
	if grounded and tucked:
		can_leap = speed > lerpf(walk_speed, run_speed, 0.25) and _recoil <= 0.0
	elif pose == &"fall":
		# Knockback can carry Pip opposite the direction she's trying to run.
		can_leap = _gait(maxf(speed, target.length())) == &"run"
	elif pose == &"ground_pound":
		# Z also starts a pound. Allow Z slightly before jump on a running fall.
		can_leap = _pound_from_run and motion.seconds < JUMP_BUFFER
	if jump and can_leap and crouch_held:
		# The trigger used to dive should not interrupt the run out of the roll.
		_dive_held = true
		if not grounded and not target.is_zero_approx():
			_heading = atan2(target.x, target.z)
			model.rotation.y = _heading
		_recoil = 0.0
		_dive(dt)
		return
	if grounded and pose == &"roll" and _recoil <= 0.0:
		if motion.seconds < ROLL_PLANT - 0.00001:
			_roll(dt, target, stick.length())
			return
		# Repeat only at the shoe plant, with enough speed to run out of the roll.
		if _dive_held and Input.is_action_pressed("jump") and _gait(speed) == &"run":
			_dive(dt)
			return
	if pose == &"ground_pound" or pound:
		if pose != &"ground_pound":
			_flight_left = 0.0
			_trails.clear()
			_pound_from_run = can_leap
			_hit.clear()
		_ground_pound(dt)
		return
	if _airborne and attack:
		aerial_attack_requested.emit()
	# A kick can stop a fall once per landing. Keep any unused recovery jump.
	var start_kick := _airborne and attack and not _kick_spent
	if not jump and (start_kick or (pose == &"air_kick" and not motion.finished())):
		_air_kick(dt)
		return
	if pose == &"somersault":
		_somersault(dt, aim)
		return
	if pose == &"dive" and not jump:
		_dive(dt)
		return
	if grounded and _planting():
		move_and_slide()
		motion.tick(pose, dt, 1.0, 0.0, 0.0)
		return
	var moving_attack: StringName = &""
	if grounded and _recoil <= 0.0 and (
			pose in motion.MOVING_ATTACKS or pose in [&"tail_whip", &"tail_sweep"]):
		if _buffer > 0.0:
			_trails.clear()
		elif motion.seconds < WHIP_RECOVER - 0.00001:
			if pose in motion.MOVING_ATTACKS:
				moving_attack = pose
			else:
				_tail_attack(dt, pose)
				return
		elif pose == &"tail_sweep" and crouch_held and stick.is_zero_approx() and not motion.finished():
			# Let the tips curl back up if the player stays in the crouch.
			_tail_attack(dt, pose)
			return
	elif grounded and _recoil <= 0.0 and _buffer <= 0.0 and attack:
		_dive_held = false
		_braking = false
		_idle = 0.0
		_hit.clear()
		# Allow crouch a few ticks before attack, while still sliding into the dip.
		if speed >= 0.04 and (pose in [&"walk", &"run"] or (crouch_held and pose == &"crouch_down")):
			var running := _gait(speed) == &"run"
			if crouch_held:
				moving_attack = &"tail_sweep_run" if running else &"tail_sweep_walk"
				_sweep_held = not stick.is_zero_approx()
			else:
				moving_attack = &"tail_whip_run" if running else &"tail_whip_walk"
		else:
			_tail_attack(dt, &"tail_sweep" if crouch_held else &"tail_whip")
			return
	# Require a neutral stick and a stopped body, including after a crouch slide.
	if grounded and jump and crouch_held and stick.is_zero_approx() and speed < 0.04 and _recoil <= 0.0:
		_somersault(dt, aim)
		return
	# A crouched slide stays tucked through touchdown, even after release.
	if not jump and _recoil <= 0.0 and moving_attack == &"" and (
			(grounded and crouch_held and not _dive_held and not _sweep_held) or (_airborne and tucked)):
		_crouch(dt, aim, stick.is_zero_approx())
		return
	# Only a normal launch arms flight. A second press cannot restore the hold.
	var held := tail_count > 1 and Input.is_action_pressed("jump")
	if not held or Input.is_action_just_released("jump") or flight_duration <= 0.0:
		_flight_left = 0.0
	var flying := false
	if jump:
		if grounded:
			_burst(_jump_dust)
		_jump_spent = true
		_flight_left = flight_duration if held else 0.0
		velocity.y = launch_speed
		_buffer = 0.0
		_recoil = 0.0
		_braking = false
		grounded = false
	elif _flight_left > 0.0 and (pose == &"flight" or
			(pose == &"jump" and velocity.y <= gravity * dt + 0.00001)):
		# Take over on the first non-rising tick, even if launch or gravity changes.
		flying = true
		var fraction := minf(dt, _flight_left) / flight_duration
		_flight_left = maxf(0.0, _flight_left - dt)
		if _flight_left < 0.000001:
			_flight_left = 0.0
		velocity.y = flight_height * fraction / dt
		target = aim * (flight_distance * fraction / dt)
		flat = target
	else:
		if pose == &"flight":
			velocity.y = 0.0
			flat = flat.limit_length(target.length())
			_trails.clear()
		velocity.y = 0.0 if grounded else velocity.y - gravity * dt

	if _recoil > 0.0:
		_recoil -= dt
		flat = flat.move_toward(Vector3.ZERO, 9.5 * dt)
	else:
		if grounded and flat.length() > run_speed * 0.72 and (
				target.is_zero_approx() or flat.normalized().dot(target.normalized()) < -0.6):
			_braking = true
		if not grounded or flat.dot(target) > 0.0:
			_braking = false
		if _braking:
			flat = flat.move_toward(Vector3.ZERO, braking * dt)
			_braking = not flat.is_zero_approx()
		else:
			flat = flat.move_toward(target, (acceleration if grounded else 8.0) * dt)
		if not target.is_zero_approx() and not _braking and (_cast_time == 0.0 or _cast_time >= 8.0 / 30.0):
			turn = _face_direction(target, dt)
	velocity.x = flat.x
	velocity.z = flat.z
	var fall_speed := -velocity.y
	move_and_slide()
	var change := get_position_delta()
	speed = Vector2(change.x, change.z).length() / dt
	var resting := is_on_floor() and target.is_zero_approx() and pose == &"idle"
	_idle = _idle + dt if resting and not reaction.active and _cast_time == 0.0 else 0.0
	if is_on_ceiling():
		_flight_left = 0.0
		flying = false
		_trails.clear()
	# Travel and steering use the normal ground controller. The strike clock
	# always advances at authored speed, even while braking or against a wall.
	if moving_attack != &"":
		if is_on_floor():
			motion.tick(moving_attack, dt, 1.0, turn, 0.067)
			_tail_contact(motion.MOVING_ATTACKS[moving_attack])
			return
		_trails.clear()
	if flying and not is_on_floor():
		pose = &"flight"
	elif not is_on_floor():
		pose = &"jump" if velocity.y > 0.0 else &"fall"
		_airborne = true
	elif _airborne:
		_touch_down(fall_speed)
		pose = &"land"
	elif _recoil > 0.0:
		pose = &"hurt"
	elif _braking or (pose == &"skid" and speed < 0.04 and not is_on_wall() and not motion.finished()):
		pose = &"skid"
	elif not target.is_zero_approx():
		# Very brief compression over moving feet. Input and travel always stay live.
		if pose != &"land" or motion.seconds >= 1.0/30.0 - 0.00001:
			pose = _gait(speed)
	elif celebrate:
		pose = &"celebrate"
	elif _idle > GLANCE_DELAY:
		pose = &"idle_fidget"
	elif pose in [&"hurt", &"celebrate", &"idle_fidget", &"land", &"ground_pound_land", &"somersault_land",
			&"roll", &"tail_whip", &"skid"] and not motion.finished():
		pass
	else:
		pose = &"walk" if speed > 0.05 else &"idle"

	var rate := 1.0
	var start := 0.0
	var fade := 0.10
	if pose in [&"run", &"walk"]:
		rate = speed / (run_speed if pose == &"run" else walk_speed)
		if motion.clip in [&"walk", &"run"]:
			start = motion.seconds / motion.duration(motion.clip) * motion.duration(pose)
		elif motion.clip in motion.MOVING_ATTACKS:
			# Catch the left support foot on walk frame 8 or run frame 3.
			start = (7.0 if pose == &"walk" else 2.0) / 30.0
			fade = 0.067
		elif motion.clip in [&"land", &"ground_pound_land", &"somersault_land", &"roll"]:
			start = 2.0/30.0
			fade = 0.055
		elif motion.clip == &"skid":
			start = 4.0/30.0
		else:
			start = 5.0/30.0 if pose == &"walk" else 2.0/30.0
	elif pose == &"land":
		fade = 0.025
	elif pose == &"flight" or motion.clip == &"flight":
		fade = 0.067
	elif pose in [&"jump", &"hurt", &"skid"]:
		fade = 0.05
	motion.tick(pose, dt, rate, turn, fade, start)
	if pose == &"flight":
		_trails.trace(motion.skeleton, 0.72, collision_mask)
	if is_on_floor():
		motion.clear_floor()

func _face_direction(direction: Vector3, dt: float, rate := 15.0) -> float:
	var next := rotate_toward(_heading, atan2(direction.x, direction.z), rate * dt)
	var turn := angle_difference(_heading, next)
	_heading = next
	model.rotation.y = next
	return turn

func _crouch(dt: float, aim: Vector3, centered: bool) -> void:
	_idle = 0.0
	_braking = false
	var turn := 0.0
	var crawling := false
	var stepping: bool = motion.clip in motion.CROUCH_TURNS
	var low: bool = stepping or motion.clip == &"crouch" or (
			motion.clip == &"crouch_down" and motion.finished())
	if is_on_floor():
		# Only a centered stick during this crouch unlocks travel. A held
		# direction can turn Pip while her original momentum runs out.
		if centered:
			_crawl_ready = true
		elif not aim.is_zero_approx():
			crawling = _crawl_ready
			var pivot := low and not crawling and speed < 0.04
			turn = _face_direction(aim, dt, CROUCH_TURN_RATE if pivot else 15.0)
		velocity.y = 0.0
		if crawling:
			velocity = aim * crawl_speed
		elif motion.clip == &"crawl":
			velocity = Vector3.ZERO
		else:
			velocity = velocity.move_toward(Vector3.ZERO, run_speed * dt / CROUCH_STOP)
	else:
		velocity.y -= gravity * dt
	if crawling:
		_move_extended(dt, CRAWL_REACH, crawl_speed, true)
	else:
		move_and_slide()
		var change := get_position_delta()
		speed = Vector2(change.x, change.z).length() / dt
	if not is_on_floor():
		_airborne = true
	elif _airborne:
		# Safe landing at any height. Reset the jump and emit only soft dust.
		_touch_down(0.0)

	if crawling and is_on_floor():
		var rate: float = speed * motion.duration(&"crawl") / CRAWL_STRIDE
		motion.tick(&"crawl", dt, rate, turn, 0.15)
	elif motion.clip in [&"crawl", &"tail_sweep"]:
		motion.tick(&"crouch", dt, 1.0, turn, 0.15)
	elif low and is_on_floor() and speed < 0.04 and (stepping or not is_zero_approx(turn)):
		_crouch_turn(dt, turn)
	elif low:
		# Frame 10 of the dip already showed the first pose of the loop.
		motion.tick(&"crouch", dt, 1.0, turn, 0.0, dt)
	else:
		motion.tick(&"crouch_down", dt, 1.0, turn, 0.065)
	if is_on_floor():
		motion.clear_floor()

func _crouch_turn(dt: float, turn: float) -> void:
	# Both loops plant on frames 1 and 7. Rotation belongs to the controller,
	# so on release only the current half of the animation advances.
	var step: float = motion.duration(&"crouch_turn_left") * 0.5
	if is_zero_approx(turn):
		var plant := step if motion.seconds < step else 2.0 * step
		if is_zero_approx(motion.seconds) or is_equal_approx(motion.seconds, step):
			motion.tick(&"crouch", dt, 1.0, 0.0, 0.083)
		else:
			motion.tick(motion.clip, dt, minf(1.0, (plant - motion.seconds) / dt), 0.0, 0.0)
		return
	var pose := &"crouch_turn_left" if turn > 0.0 else &"crouch_turn_right"
	var start := 0.0 if turn > 0.0 else step
	if motion.clip in motion.CROUCH_TURNS:
		start = motion.seconds
	motion.tick(pose, dt, 1.0, turn, 0.067, start + dt)

func _somersault(dt: float, aim: Vector3) -> void:
	var turn := 0.0
	if motion.clip != &"somersault":
		_burst(_jump_dust)
		_somersault_heading = _heading
		_idle = 0.0
		_braking = false
		_buffer = 0.0
		_jump_spent = true
		_airborne = true
		# Match the airborne clip on level ground, with the inversion at the apex.
		velocity.y = gravity * motion.duration(&"somersault") * 0.5
	else:
		velocity.y -= gravity * dt
		if not aim.is_zero_approx():
			# Steer the back within a cone around the original launch direction.
			# A neutral stick keeps the last heading, even if the camera orbits.
			var sideways := aim.dot(Vector3.LEFT.rotated(Vector3.UP, _somersault_heading))
			var desired := _somersault_heading + SOMERSAULT_TURN * sideways
			var next := rotate_toward(_heading, desired, SOMERSAULT_TURN_RATE * dt)
			turn = angle_difference(_heading, next)
			_heading = next
			model.rotation.y = next
	velocity.x = -model.basis.z.x * somersault_speed
	velocity.z = -model.basis.z.z * somersault_speed
	var fall_speed := -velocity.y
	move_and_slide()
	var change := get_position_delta()
	speed = Vector2(change.x, change.z).length() / dt
	if is_on_floor():
		velocity = Vector3.ZERO
		speed = 0.0
		_touch_down(fall_speed)
		motion.seek_clip(&"somersault_land", 0.0)
	elif is_on_ceiling():
		motion.tick(&"fall", dt, 1.0, turn, 0.1)
	else:
		motion.tick(&"somersault", dt, 1.0, turn, 0.05)

func _crawl_supported(offset: Vector3) -> bool:
	# Probe under the next pivot, before the rounded capsule can roll over the lip.
	var floor_normal := get_floor_normal()
	var point := global_position + offset
	point.y -= floor_normal.dot(offset) / floor_normal.y
	var snap := Vector3.UP * floor_snap_length
	var ray := PhysicsRayQueryParameters3D.create(point + snap, point - snap, collision_mask, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and hit.normal.y >= cos(floor_max_angle)

func _guard_crawl(dt: float) -> void:
	if _crawl_supported(velocity * dt):
		return
	# Keep the supported part of diagonal input along a platform edge.
	if velocity.x != 0.0 and velocity.z != 0.0:
		if _crawl_supported(Vector3.RIGHT * velocity.x * dt):
			velocity.z = 0.0
			return
		if _crawl_supported(Vector3.BACK * velocity.z * dt):
			velocity.x = 0.0
			return
	velocity = Vector3.ZERO

func _move_extended(dt: float, extension: float, push_speed: float, guard_edge := false) -> KinematicCollision3D:
	# Sweep ahead with the existing capsule so the head and paws clear walls.
	var start := global_position
	var reach := model.basis.z * extension
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var wall := move_and_collide(reach + flat * dt, true)
	var hit_wall := wall != null and absf(wall.get_normal().y) < 0.01
	if hit_wall:
		var normal := wall.get_normal()
		var clearance := (wall.get_travel() - reach).dot(-normal)
		# Ignore sub-millimeter sweep noise so stationary paws stay planted.
		if absf(clearance) < 2.0 * safe_margin:
			clearance = 0.0
		if clearance < 0.0:
			# Give Pip space to unfold if she starts right against the wall.
			var push := normal * minf(-clearance, push_speed * dt)
			if not guard_edge or _crawl_supported(push):
				move_and_collide(push)
		velocity = velocity.slide(normal) - normal * maxf(0.0, clearance / dt)
	if guard_edge:
		_guard_crawl(dt)
	move_and_slide()
	var change := global_position - start
	speed = Vector2(change.x, change.z).length() / dt
	return wall if hit_wall and flat.dot(wall.get_normal()) < 0.0 else null

func _dive(dt: float) -> void:
	if motion.clip != &"dive":
		_hit.clear()
		if is_on_floor():
			_burst(_jump_dust)
		_buffer = 0.0
		_airborne = true
		velocity = model.basis.z * dive_speed
		# Time the arc to reach the last pose at runway height. Longer drops hold it.
		velocity.y = gravity * motion.duration(&"dive") * 0.5
	else:
		velocity.y -= gravity * dt
	var fall_speed := -velocity.y
	_move_extended(dt, DIVE_REACH, dive_speed)
	if is_on_floor():
		# Both paws reach the floor 26 cm ahead of the pivot on roll frame 1.
		_touch_down(fall_speed, 0.26)
		_roll_turn_rate = 0.0
		motion.seek_clip(&"roll", 0.0)
	else:
		motion.tick(&"dive", dt, 1.0, 0.0, 0.05)
	if fall_speed > 0.00001:
		# The last dive and first roll poses match. Enlarge only on contact.
		_face.radius = 0.31 if is_on_floor() else 0.245
		var center := _bone_point("Head_2", Vector3(0, 0.16, -0.14))
		_check_hit(_face, Transform3D(Basis.IDENTITY, center), &"dive", dive_damage)

func _steer_roll(dt: float, target: Vector3, strength: float) -> float:
	if target.is_zero_approx():
		_roll_turn_rate = 0.0
		return 0.0
	var angle := angle_difference(_heading, atan2(target.x, target.z))
	# Slow the turn when the remaining angle is just enough to brake.
	var stop_rate := sqrt(2.0 * ROLL_TURN_ACCEL * absf(angle))
	var desired := signf(angle) * minf(ROLL_TURN_RATE * strength, stop_rate)
	_roll_turn_rate = move_toward(_roll_turn_rate, desired, ROLL_TURN_ACCEL * dt)
	var turn := _roll_turn_rate * dt
	if turn * angle >= 0.0 and absf(turn) >= absf(angle):
		turn = angle
		_roll_turn_rate = 0.0
	_heading += turn
	model.rotation.y = _heading
	return turn

func _roll(dt: float, target: Vector3, strength: float) -> void:
	velocity.y = 0.0
	var turn := _steer_roll(dt, target, strength)
	if not target.is_zero_approx():
		# Steer the momentum left after impact without restoring speed lost to walls.
		velocity = model.basis.z * velocity.length()
	if motion.seconds >= ROLL_BRAKE - 0.00001:
		var forward := model.basis.z
		var exit_speed := maxf(0.0, target.dot(forward))
		velocity = velocity.lerp(forward * exit_speed, minf(1.0, dt / (ROLL_PLANT - motion.seconds)))
	var wall := _move_extended(dt, DIVE_REACH, dive_speed)
	if is_on_floor():
		motion.tick(&"roll", dt, 1.0, turn, 0.0)
		if wall:
			_hit_solid(wall, &"roll", roll_damage)
		# Follow the tucked trunk through the inversion, excluding the fanned tails.
		var hips := _bone_point("Pelvis")
		var neck := _bone_point("Head_2")
		var axis := neck - hips
		_torso.height = axis.length() + 2.0 * _torso.radius
		var orientation := Basis(Quaternion(Vector3.UP, axis.normalized()))
		_check_hit(_torso, Transform3D(orientation, (hips + neck) * 0.5), &"roll", roll_damage)
	else:
		_airborne = true
		motion.tick(&"fall", dt, 1.0, 0.0, 0.1)

func _air_kick(dt: float) -> void:
	var previous := 0.0
	if motion.clip == &"air_kick":
		previous = motion.seconds
	else:
		_kick_spent = true
		_flight_left = 0.0
		_recoil = 0.0
		_dive_held = false
		_trails.clear()
		_hit.clear()
	# The flip suspends gravity. Add its travel without building up speed each tick.
	var drift := Vector3(velocity.x, 0, velocity.z)
	motion.tick(&"air_kick", dt, 1.0, 0.0, 0.05, dt)
	var duration: float = motion.duration(&"air_kick")
	var advance := smoothstep(0.0, duration, motion.seconds) - smoothstep(0.0, duration, previous)
	var travel := Vector3.UP * air_kick_height + model.basis.z * air_kick_forward_distance
	velocity = drift + travel * (advance / dt)
	move_and_slide()
	# Keep the slide along a wall without restoring momentum into it.
	for i in get_slide_collision_count():
		var normal := get_slide_collision(i).get_normal()
		if drift.dot(normal) < 0.0:
			drift = drift.slide(normal)
	velocity = Vector3(drift.x, 0, drift.z)
	var change := get_position_delta()
	speed = Vector2(change.x, change.z).length() / dt
	if is_on_floor():
		_touch_down(0.0)
		motion.seek_clip(&"land", 0.0)
	elif motion.seconds >= KICK_HIT_START - 0.00001 and motion.seconds <= KICK_HIT_END + 0.00001:
		var center := _bone_point("Foot.L", Vector3(-0.005, 0.018, -0.11))
		_check_hit(_shoe, Transform3D(Basis.IDENTITY, center), &"air_kick", air_kick_damage)

func _tail_attack(dt: float, clip: StringName) -> void:
	# The crouching spin pivots in place. Only a whip from rest lunges.
	var previous: float = motion.seconds if motion.clip == clip else 0.0
	motion.tick(clip, dt, 1.0, 0.0, 0.05)
	velocity = Vector3.ZERO
	if clip == &"tail_whip":
		var advance := (smoothstep(WHIP_PUSH, WHIP_PLANT, motion.seconds)
				- smoothstep(WHIP_PUSH, WHIP_PLANT, previous))
		velocity = model.basis.z * (advance * tail_whip_distance / dt)
	move_and_slide()
	speed = get_position_delta().length() / dt
	if not is_on_floor():
		_trails.clear()
		_airborne = true
		motion.tick(&"fall", dt, 1.0, 0.0, 0.1)
		return
	_tail_contact(clip)

func _tail_contact(clip: StringName) -> void:
	motion.clear_floor()
	if motion.seconds >= WHIP_RECOVER - 0.00001:
		_trails.clear()
	elif motion.seconds >= WHIP_PUSH:
		var strength := 1.0 - smoothstep(WHIP_HIT_END, WHIP_RECOVER, motion.seconds)
		_trails.trace(motion.skeleton, strength, collision_mask)
	if motion.seconds >= WHIP_HIT_START - 0.00001 and motion.seconds <= WHIP_HIT_END + 0.00001:
		var low := clip == &"tail_sweep"
		# Follow the arc horizontally. Flat caps keep the enlarged whip above ankle height.
		_band.radius = 0.36 if low else 0.40
		_band.height = SWEEP_HEIGHT if low else 0.62
		for bone in ["Tail04.L", "Tail04.R"]:
			var center := global_position.lerp(_bone_point(bone), 0.8 if low else 0.9)
			center.y = global_position.y + _band.height * 0.5 + (0.0 if low else SWEEP_HEIGHT)
			_check_hit(_band, Transform3D(Basis.IDENTITY, center), clip,
					tail_sweep_damage if low else tail_whip_damage)

func _bone_point(bone: String, offset := Vector3.ZERO) -> Vector3:
	var skeleton: Skeleton3D = motion.skeleton
	return skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone(bone)) * offset)

func _check_hit(shape: Shape3D, placement: Transform3D, attack: StringName, damage: int) -> void:
	var space := get_world_3d().direct_space_state
	_strike.shape = shape
	_strike.transform = placement
	for contact in space.intersect_shape(_strike):
		var target: CollisionObject3D = contact.collider
		if _hit.has(contact.collider_id) or not is_instance_valid(target):
			continue
		# A character pivot can lie on the floor. Sight the actual hurtbox
		# so the floor under a grounded target never blocks the attack.
		var owner_id := target.shape_find_owner(contact.shape)
		var center := target.to_global(target.shape_owner_get_transform(owner_id).origin)
		var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.55,
				center, collision_mask, [target.get_rid()])
		if not space.intersect_ray(ray).is_empty():
			continue
		_hit[contact.collider_id] = true
		_apply_hit(target, attack, damage)

# Wall clearance and floor separation can stop an attack just short of a
# solid target. Count the actual impact in the same set as shape overlaps.
func _hit_solid(contact: KinematicCollision3D, attack: StringName, damage: int) -> void:
	var target := contact.get_collider() as CollisionObject3D
	var id := contact.get_collider_id()
	if target and (target.collision_layer & _strike.collision_mask) != 0 and not _hit.has(id):
		_hit[id] = true
		_apply_hit(target, attack, damage)

func _apply_hit(target: CollisionObject3D, attack: StringName, damage: int) -> void:
	attack_hit.emit(target, attack, damage)
	if attack == &"tail_whip":
		tail_whip_hit.emit(target)
	if damage > 0 and is_instance_valid(target) and target.has_method("take_damage"):
		target.take_damage(damage)

func _ground_pound(dt: float) -> void:
	# Stop over the chosen spot. Hold the last air pose on longer drops.
	motion.tick(&"ground_pound", dt, 1.0, 0.0, 0.05)
	_recoil = 0.0
	velocity = Vector3.ZERO
	speed = 0.0
	if motion.seconds < POUND_DROP - 0.00001:
		return
	velocity.y = -POUND_SPEED
	move_and_slide()
	if is_on_floor():
		velocity = Vector3.ZERO
		_touch_down(POUND_SPEED)
		motion.seek_clip(&"ground_pound_land", 0.0)
		for i in get_slide_collision_count():
			var contact := get_slide_collision(i)
			if contact.get_normal().y >= cos(floor_max_angle):
				_hit_solid(contact, &"ground_pound", ground_pound_damage)
		# Match the course's shock ring at full spread.
		_band.radius = 1.14
		_band.height = 0.36
		var center := global_position + Vector3.UP * 0.18
		_check_hit(_band, Transform3D(Basis.IDENTITY, center), &"ground_pound", ground_pound_damage)

func _gait(travel_speed: float) -> StringName:
	if travel_speed < 0.04:
		return &"idle"
	var running: bool = motion.clip in [&"run", &"tail_sweep_run", &"tail_whip_run"]
	var threshold := lerpf(walk_speed, run_speed, 0.25 if running else 0.4)
	return &"run" if travel_speed > threshold else &"walk"
