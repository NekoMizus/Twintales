extends SceneTree
## Run with --headless --fixed-fps 60 --script res://tests/meadow.gd

const MEADOW = preload("res://meadow/Meadow.tscn")
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1

func step(count: int) -> void:
	for i in count:
		await process_frame

func run() -> void:
	for action in InputMap.get_actions():
		InputMap.action_erase_events(action)
	var level = MEADOW.instantiate()
	root.add_child(level)
	var pip = level.pip
	await step(3)
	check(level.ground != null and not level.has_node("Runway"), "Imported meadow missing")
	check(pip.is_on_floor() and absf(pip.position.y) < .001, "Spawn must be on the grass")

	# Sample between as well as along the radial seams of the Blender mesh.
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	for i in 128:
		var direction := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 128.)
		# The new shore fans out around the mill on the northwest side.
		var bearing := absf(angle_difference(.353, TAU * i / 128.))
		var shore := 24. + 21. * (1. - smoothstep(.235, .68, bearing))
		for radius in [4., 12., 23.9, shore - .22, shore + .22]:
			var point: Vector3 = direction * radius
			var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 2., point + Vector3.DOWN, 1)
			var hit := space.intersect_ray(ray)
			if radius < 24.:
				check(not hit.is_empty() and absf(hit.position.y) < .001, "Uneven floor at %s" % point)
			elif radius < shore:
				check(not hit.is_empty() and hit.position.y >= -.001, "Missing bank at %s" % point)
			else:
				check(hit.is_empty(), "Invisible floor at %s" % point)

	Input.action_press("right")
	await step(36)
	Input.action_press("jump")
	await step(18)
	Input.action_release("jump")
	var below := Vector3(pip.position.x, 0., pip.position.z)
	check(pip.position.y > .5 and level.camera.is_position_in_frustum(below), "Landing out of view")
	await step(65)
	check(pip.is_on_floor() and pip.position.x > 9., "Run and land past the old course wall")
	# Release the stick just after crossing the bank, then let the water reset take effect.
	for i in 220:
		if pip.position.y < -.1:
			break
		await process_frame
	Input.action_release("right")
	check(pip.position.x >= 24. and pip.position.y < -.1, "Run off the bank")
	await step(60)
	check(pip.is_on_floor() and pip.position.length() < .002, "Return to spawn")
	await check_apples(level)
	print("Meadow failures ", failures)
	quit(1 if failures else 0)

func check_apples(level) -> void:
	var apples = level.get_node("Apples")
	var trail = apples.get_node("Trail")
	var first = trail.get_child(0)
	var total: int = trail.get_child_count()
	var count: Label = apples.get_node("HUD/Counter/Count")
	var counter: Control = count.get_parent()
	check(not counter.visible, "Hide the counter on spawn")
	check(apples.collected == 0 and total > 0, "No apples awarded on spawn")

	Input.action_press("forward")
	await step(27)
	Input.action_release("forward")
	check(apples.collected == 1 and not first.monitoring, "Run through the first apple")
	level.pip.reset_at(Vector3.DOWN * 3.0)
	await step(25)
	check(apples.collected == 1 and not first.visible, "Keep the apple after a fall")
	for pickup in trail.get_children():
		level.pip.reset_at(pickup.global_position)
		await step(3)
		check(apples.collected == pickup.get_index() + 1, "Collect %s once" % pickup.name)
	check(count.text == str(total), "Complete apple counter")

	# Restart while the last apple is still popping up.
	Input.action_press("reset")
	await step(2)
	Input.action_release("reset")
	await step(24)
	check(count.text == "0" and not counter.visible, "Clear the apple counter")
	for pickup in trail.get_children():
		check(pickup.visible and pickup.monitoring, "Restore %s on restart" % pickup.name)
	level.pip.reset_at(first.global_position)
	await step(3)
	check(apples.collected == 1, "Collect again after restart")
	await step(5)
	check(counter.visible and counter.position.y < 0 and counter.modulate.a > 0.0
			and counter.modulate.a < 1.0, "Slide and fade in")
	await step(150)
	level.pip.reset_at(trail.get_child(1).global_position)
	await step(70)
	check(count.text == "2" and counter.position.y == 0 and counter.modulate.a == 1.0,
			"Another apple extends the display")
	await step(118)
	check(counter.position.y < 0 and counter.modulate.a > 0.0 and counter.modulate.a < 1.0,
			"Slide and fade out")
	level.pip.reset_at(trail.get_child(2).global_position)
	await step(20)
	check(count.text == "3" and counter.visible and counter.modulate.a == 1.0,
			"A pickup during the exit brings the counter back")
	await step(205)
	check(not counter.visible, "Hide after inactivity")
