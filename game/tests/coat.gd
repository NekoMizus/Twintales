extends SceneTree
## Run with --fixed-fps 60. Exercise the actual pad bindings on the course.

const PADS = preload("res://gamepads.gd")
const PS := 5
const N64 := 6
var failures := 0
var pip

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error("%d tails: %s" % [pip.tail_count, label])
		failures += 1

func send(device: int, down: bool) -> void:
	if down:
		Input.action_press("crouch")
	else:
		Input.action_release("crouch")
	send_up(device, down)

func send_up(device: int, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_Y if device == N64 else JOY_BUTTON_DPAD_UP
	event.pressed = down
	event.device = device
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func step(ticks: int) -> void:
	for i in ticks:
		await process_frame

func check_fur(player, expected: bool) -> void:
	var brushes := {}
	for part in player.motion.skeleton.get_children():
		var offset = part.get_instance_shader_parameter(&"spot_offset")
		var marked: bool = offset != null and offset.x >= 0
		var brush: bool = part.name.begins_with("Brush_")
		var fur: bool = brush or part.name in [&"Head", &"Sleeve and paw_L"]
		check(marked == (expected and fur) and part.is_visible_in_tree(), part.name)
		if brush and marked:
			brushes[offset] = true
	if expected:
		check(brushes.size() == player.tail_count, "distinct brush patterns")

func hold(device: int, ticks: int, start: bool) -> void:
	send(device, true)
	check(Input.is_action_pressed("transform_coat") and Input.get_axis("turn_left", "turn_right") == 0.0,
			"coat without camera input")
	var duration := roundi(pip.transform_hold_duration * 60)
	for t in range(1, ticks + 1):
		await process_frame
		var blink := (10*t >= duration and 5*t < duration) or (2*t >= duration and 4*t < 3*duration)
		var change: bool = pip.tail_count >= 3 and (blink or t >= duration)
		var expected := not start if change else start
		check(pip.motion.face.spotted == expected, "tick %d / %d" % [t, duration])
		if pip.tail_count < 3:
			check(not pip.reaction.active, "locked reaction")
		elif t <= duration:
			check(pip.reaction.active, "reaction through switch")
			if t*10 == duration:
				check(pip.motion.face.channels.slice(0, 2) == [7.,7.], "flinch on first blink")
			if t == duration:
				var peak := [2.,2.,1.,4.,5.] if start else [4.,4.,3.,3.,6.]
				check(pip.motion.face.channels.slice(0, 5) == peak, "switch expression")
				check(pip.motion.face.material.get_shader_parameter("lip_curl") == (0.0 if start else 1.0),
						"fang on takeover only")
			if pip.motion.clip == "idle" and pip.motion.blend == 1.0:
				check_plants()
		elif t > duration + 24:
			check(not pip.reaction.active, "finished while still held")
		if t == ticks or t == duration:
			check_fur(pip, expected)
	send(device, false)
	await process_frame
	var complete: bool = pip.tail_count >= 3 and ticks >= duration
	check_fur(pip, not start if complete else start)
	check(pip._coat_elapsed == 0.0, "progress on release")
	if not complete:
		check(pip.motion.face.material.get_shader_parameter("lip_curl") == 0.0, "cancel clears lip")

func check_plants() -> void:
	var rig: Skeleton3D = pip.motion.skeleton
	for side in ["L", "R"]:
		var foot := rig.find_bone("Foot." + side)
		var pose := rig.get_bone_global_pose(foot)
		var rest := rig.get_bone_global_rest(foot)
		check(pose.origin.distance_to(rest.origin) < .001 and pose.basis.y.distance_to(rest.basis.y) < .001,
				"planted " + side)
	check(rig.get_bone_pose(0).is_equal_approx(rig.get_bone_rest(0)), "stationary root")

func send_axis(device: int, axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = device
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func look_around(level, device: int) -> void:
	var start: Transform3D = pip.model.global_transform
	var camera: Camera3D = level.camera
	send_up(device, true)
	await step(2)
	send_up(device, false)
	check(pip.first_person and not pip.model.visible, "bare Up enters first person")
	check((-camera.basis.z).dot(start.basis.z) > .99, "look along Pip's heading")
	var eye := camera.position
	check(eye.distance_to(pip.position + Vector3.UP) < .1, "eye height")
	for action in ["forward", "right", "jump", "attack"]:
		Input.action_press(action)
	await step(20)
	check(camera.rotation.x > .2 and camera.basis.z.x < -.2, "stick pans and tilts")
	check(camera.position == eye and start.is_equal_approx(pip.model.global_transform)
			and pip.motion.clip == "idle", "no movement or attack")
	send_up(device, true)
	await step(2)
	send_up(device, false)
	check(not pip.first_person and pip.model.visible and camera.position.distance_to(eye) > 1.,
			"Up restores follow camera")
	check(start.is_equal_approx(pip.model.global_transform), "held look stick stays neutral")
	for action in ["forward", "right", "jump", "attack"]:
		Input.action_release(action)
	await step(2)

func chords(level) -> void:
	send_up(PS, true)
	await step(3)
	Input.action_press("crouch")
	await step(10)
	check(not pip.reaction.active, "Up before crouch does not transform")
	send_up(PS, false)
	Input.action_release("crouch")
	await step(2)
	send_up(PS, true)
	await step(1)
	send_up(PS, false)
	Input.action_press("crouch")
	await step(2)
	var pitch: float = level.pitch
	send_axis(N64, JOY_AXIS_RIGHT_Y, -1.0)
	await step(8)
	check(pip._coat_elapsed > 0 and level.pitch == pitch, "adapter C-Up without tilt")
	Input.action_release("crouch")
	await step(1)
	check(pip._coat_elapsed == 0 and not pip._spotted, "releasing crouch cancels")
	send_axis(N64, JOY_AXIS_RIGHT_Y, 0.0)
	await step(15)
	for axis in [JOY_AXIS_TRIGGER_RIGHT, JOY_AXIS_RIGHT_Y]:
		send_axis(N64, axis, 1.0)
		await step(30)
		check(level.distant and level.pitch == pitch, "C-Down zooms out once without tilt")
		send_axis(N64, axis, 0.0)
		await step(2)
		send_axis(N64, axis, 1.0)
		await step(2)
		check(not level.distant and level.pitch == pitch, "C-Down restores close view")
		send_axis(N64, axis, 0.0)
		await step(2)
		send_axis(N64, JOY_AXIS_TRIGGER_LEFT, 1.0)
		await step(20)
		pitch = level.pitch
		send_axis(N64, axis, 1.0)
		await step(5)
		check(pip.motion.clip == "celebrate" and not level.distant and level.pitch == pitch, "C-Down celebrates without tilt")
		send_axis(N64, axis, 0.0)
		send_axis(N64, JOY_AXIS_TRIGGER_LEFT, 0.0)
		await step(100)

func run() -> void:
	PADS.bind_buttons({PS: PADS.layout("DualSense", {}), N64: PADS.layout("Nintendo N64 Controller", {})})
	for count in [2, 3, 4]:
		var level = load("res://Course.tscn").instantiate()
		pip = level.get_node("Pip")
		pip.tail_count = count
		level.get_node("Rat").free()
		root.add_child(level)
		level.restart()
		await step(3)
		check_fur(pip, false)
		for device in [PS, N64]:
			await look_around(level, device)
			send_axis(device, JOY_AXIS_RIGHT_X, -1.0)
			check(Input.is_action_pressed("turn_left" if device == N64 else "pan_left")
					and not Input.is_action_pressed("transform_coat")
					and not Input.is_action_pressed("kitsunebi"), "right stick only pans")
			send_axis(device, JOY_AXIS_RIGHT_X, 0.0)
		await step(15)
		check(is_equal_approx(level.yaw, PI / 4), "adapter C-Left tap completes one step")
		send_axis(N64, JOY_AXIS_RIGHT_X, 1.0)
		await step(30)
		send_axis(N64, JOY_AXIS_RIGHT_X, 0.0)
		check(is_zero_approx(level.yaw), "held adapter C-Right returns to center once")
		if count >= 3:
			await chords(level)
			# Entering the unlocked state while already held needs a fresh edge.
			pip.tail_count = 2
			send(PS, true)
			await step(2)
			pip.tail_count = count
			await step(65)
			check(not pip.reaction.active and not pip.motion.face.spotted and not pip._spotted,
					"unlock is silent and normal")
			send(PS, false)
			await process_frame
		await hold(N64, 9, false)
		await hold(PS, 36, false)
		await hold(N64, 150, false)
		if count >= 3:
			await movement()
			await hold(N64, 9, true)
			await hold(PS, 36, true)
			await hold(PS, 60, true)
			pip.transform_hold_duration = 0.5
			await hold(PS, 30, false)
			await hold(N64, 30, true)
			await step(26)
			check(not pip.reaction.active and not pip.motion.face.spotted, "settled normal")
			await interrupt()
		else:
			await hold(PS, 60, false)
		check(pip.tail_count == count and level.yaw == 0.0, "unchanged rig and camera")
		level.free()
	print("Coat failures ", failures)
	quit(1 if failures else 0)

func interrupt() -> void:
	var rig: Skeleton3D = pip.motion.skeleton
	var ear := rig.find_bone("Ear.R")
	send(PS, true)
	await step(19)
	var pinned := rig.get_bone_pose_rotation(ear)
	send(PS, false)
	await process_frame
	check(not pip.motion.face.spotted, "cancel restores fur")
	check(pinned.angle_to(rig.get_bone_pose_rotation(ear)) < .14, "no cancel snap")
	send(PS, true)
	await process_frame
	check(pinned.angle_to(rig.get_bone_pose_rotation(ear)) < .3, "clean restart")
	await step(18)
	send(PS, false)
	await step(10)
	check(not pip.reaction.active, "pose cleared")
	var channels: Array = pip.motion.face.channels
	var current := rig.get_bone_pose_rotation(ear)
	pip.motion.seek_clip(pip.motion.clip, pip.motion.seconds)
	check(channels == pip.motion.face.channels and current.is_equal_approx(rig.get_bone_pose_rotation(ear)),
			"cancel returns to live pose and face")
	await hold(PS, 29, false)
	check(pip.motion.face.channels[4] == 5, "last tick cancels before snarl")
	await step(12)
	check(not pip._spotted and not pip.reaction.active, "no delayed change")

func compare_moving(twin, rotor: bool) -> void:
	var live: Skeleton3D = pip.motion.skeleton
	var reference: Skeleton3D = twin.motion.skeleton
	twin.motion.seek_clip(pip.motion.clip, pip.motion.seconds)
	for id in live.get_bone_count():
		var bone := live.get_bone_name(id)
		if bone.begins_with("Foot") or bone == "Pelvis" or (rotor and bone.begins_with("Tail")):
			check(live.get_bone_global_pose(id).is_equal_approx(reference.get_bone_global_pose(id)),
					"preserve " + pip.motion.clip + " " + bone)
	var ear := live.find_bone("Ear.L")
	check(live.get_bone_pose_rotation(ear).angle_to(reference.get_bone_pose_rotation(ear)) > 0.3,
			"expressive ears over " + pip.motion.clip)
	check(not twin.reaction.active, "local reaction")

func movement() -> void:
	var twin = load("res://pip/Pip.tscn").instantiate()
	twin.tail_count = pip.tail_count
	twin.read_input = false
	twin.position.x = 3
	root.add_child(twin)
	Input.action_press("forward")
	await step(18)
	check(pip.motion.clip == "run", "run")
	check_fur(pip, true)
	send(PS, true)
	await step(5)
	for i in 3:
		await process_frame
		compare_moving(twin, false)
	Input.action_press("attack")
	await process_frame
	Input.action_release("attack")
	await step(7)
	check(pip.motion.clip == "run", "no melee without a fire target")
	for i in 14:
		await process_frame
		compare_moving(twin, false)
	check_fur(pip, false)
	send(PS, false)
	await step(5)
	check_fur(pip, true)
	send(N64, true)
	Input.action_press("jump")
	await step(20)
	check(pip.motion.clip == "jump", "jump during hold")
	await step(12)
	for i in 3:
		await process_frame
		compare_moving(twin, true)
	check(pip.motion.clip == "flight", "second blink during flight")
	check_fur(pip, false)
	send(N64, false)
	await process_frame
	check(pip.motion.clip == "flight", "release leaves flight active")
	check_fur(pip, true)
	Input.action_release("jump")
	Input.action_release("forward")
	await step(60)
	pip.take_damage()
	send(N64, true)
	await step(9)
	check(pip.motion.clip == "hurt", "hurt during blink")
	twin.motion.seek_clip("hurt", pip.motion.seconds)
	check(pip.motion.face.channels == twin.motion.face.channels, "hurt owns expression")
	var remaining: float = pip._invulnerable_left
	pip.take_damage()
	check(remaining > 0 and pip._invulnerable_left == remaining, "hit immunity unaffected")
	send(N64, false)
	await process_frame
	check_fur(pip, true)
	check_fur(twin, false)
	twin.free()
	await step(36) # Let the full hurt expression finish before the next flinch.
